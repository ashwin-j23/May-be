import { FastifyInstance } from 'fastify';
import { PrismaClient } from '@prisma/client';
import crypto from 'node:crypto';

// `crypto.timingSafeEqual` throws on a length mismatch instead of just
// returning false, and a naive `!==` string compare leaks timing
// information an attacker can use to guess a signature byte-by-byte — this
// wraps both concerns in one safe helper used by every handler below.
function timingSafeEqualStrings(a: string, b: string): boolean {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

export function registerWebhookRoutes(fastify: FastifyInstance, prisma: PrismaClient) {
  // Patreon webhook
  fastify.post('/webhooks/patreon', async (request, reply) => {
    // Fail closed: `process.env.X || ''` used to fall back to an empty-string
    // HMAC key when the secret wasn't configured — a key anyone can compute,
    // making the signature check below pass for a forged payload. An unset
    // secret must reject the request, not verify against a guessable key.
    const secret = process.env.PATREON_WEBHOOK_SECRET;
    if (!secret) {
      return reply.status(503).send({ error: 'Webhook not configured' });
    }

    const signature = request.headers['x-patreon-signature'] as string;
    const payload = JSON.stringify(request.body);

    const expectedSignature = crypto.createHmac('md5', secret).update(payload).digest('hex');

    if (!signature || !timingSafeEqualStrings(signature, expectedSignature)) {
      return reply.status(401).send({ error: 'Invalid signature' });
    }

    const event = request.body as any;

    // Handle different event types
    switch (event.type) {
      case 'pledge_created':
      case 'pledge_updated':
        await handlePatreonPledge(event.data, prisma);
        break;
      case 'pledge_deleted':
        await handlePatreonCancellation(event.data, prisma);
        break;
    }

    return { received: true };
  });

  // GitHub Sponsors webhook
  fastify.post('/webhooks/github', async (request, reply) => {
    // Same fail-closed reasoning as the Patreon handler above.
    const secret = process.env.GITHUB_WEBHOOK_SECRET;
    if (!secret) {
      return reply.status(503).send({ error: 'Webhook not configured' });
    }

    const signature = request.headers['x-hub-signature-256'] as string;
    const payload = JSON.stringify(request.body);

    const expectedSignature =
      'sha256=' + crypto.createHmac('sha256', secret).update(payload).digest('hex');

    if (!signature || !timingSafeEqualStrings(signature, expectedSignature)) {
      return reply.status(401).send({ error: 'Invalid signature' });
    }

    const event = request.body as any;

    if (event.action === 'created' || event.action === 'changed') {
      await handleGitHubSponsorship(event.sponsorship, prisma);
    } else if (event.action === 'cancelled') {
      await handleGitHubCancellation(event.sponsorship, prisma);
    }

    return { received: true };
  });

  // Open Collective webhook
  fastify.post('/webhooks/opencollective', async (request, reply) => {
    // UNVERIFIED — unlike the two handlers above, this endpoint performs no
    // authentication of the request at all ("simpler verification" was
    // never actually implemented, just commented). OPENCOLLECTIVE_WEBHOOK_SECRET
    // is declared in .env.example but nothing here reads it. Anyone who
    // finds this URL can POST a fabricated ORDER_CREATED/ORDER_UPDATED event
    // and it will be processed as real. Flagging rather than inventing an
    // unverified fix: confirm Open Collective's actual webhook signing
    // scheme (their docs, not a guess) before wiring real verification here.
    const event = request.body as any;

    if (event.type === 'ORDER_CREATED' || event.type === 'ORDER_UPDATED') {
      await handleOpenCollectiveOrder(event.data, prisma);
    }

    return { received: true };
  });
}

async function handlePatreonPledge(data: any, prisma: PrismaClient) {
  const patreonId = data.relationships?.patron?.data?.id;
  const tierId = data.relationships?.reward?.data?.id;
  
  if (!patreonId) return;

  // Map Patreon tier to our tiers
  const tier = mapPatreonTierToTier(tierId);
  
  // Find or create user by Patreon ID (would need a mapping table in production)
  // For now, we'll use email if available
  const email = data.attributes?.email;
  if (!email) return;

  let user = await prisma.appUser.findUnique({ where: { email } });
  if (!user) {
    user = await prisma.appUser.create({
      data: { username: `patreon_${patreonId}`, email },
    });
  }

  await prisma.supporterStatus.upsert({
    where: { userId: user.id },
    update: {
      tier,
      active: true,
      expiresAt: calculateExpiry(data.attributes?.last_charge_date),
      benefits: getBenefitsForTier(tier, true),
    },
    create: {
      userId: user.id,
      tier,
      active: true,
      expiresAt: calculateExpiry(data.attributes?.last_charge_date),
      benefits: getBenefitsForTier(tier, true),
    },
  });

  await prisma.donationEvent.create({
    data: {
      userId: user.id,
      amountCents: data.attributes?.amount_cents || 0,
      currency: data.attributes?.currency || 'USD',
      provider: 'patreon',
      eventType: 'subscription_created',
      metadata: JSON.stringify(data),
    },
  });
}

async function handlePatreonCancellation(data: any, prisma: PrismaClient) {
  const patreonId = data.relationships?.patron?.data?.id;
  if (!patreonId) return;

  const email = data.attributes?.email;
  if (!email) return;

  const user = await prisma.appUser.findUnique({ where: { email } });
  if (!user) return;

  await prisma.supporterStatus.update({
    where: { userId: user.id },
    data: {
      tier: 'free',
      active: false,
      expiresAt: null,
      benefits: getBenefitsForTier('free', true),
    },
  });

  await prisma.donationEvent.create({
    data: {
      userId: user.id,
      amountCents: 0,
      currency: 'USD',
      provider: 'patreon',
      eventType: 'subscription_cancelled',
      metadata: JSON.stringify(data),
    },
  });
}

async function handleGitHubSponsorship(data: any, prisma: PrismaClient) {
  const sponsorLogin = data.sponsor?.login;
  const tierName = data.tier?.name;
  
  if (!sponsorLogin) return;

  const tier = mapGitHubTierToTier(tierName);
  
  let user = await prisma.appUser.findUnique({ where: { username: sponsorLogin } });
  if (!user) {
    user = await prisma.appUser.create({
      data: { username: sponsorLogin, email: `${sponsorLogin}@github.local` },
    });
  }

  await prisma.supporterStatus.upsert({
    where: { userId: user.id },
    update: {
      tier,
      active: true,
      expiresAt: calculateExpiry(data.tier?.createdAt),
      benefits: getBenefitsForTier(tier, true),
    },
    create: {
      userId: user.id,
      tier,
      active: true,
      expiresAt: calculateExpiry(data.tier?.createdAt),
      benefits: getBenefitsForTier(tier, true),
    },
  });

  await prisma.donationEvent.create({
    data: {
      userId: user.id,
      amountCents: data.tier?.monthlyPriceInCents || 0,
      currency: 'USD',
      provider: 'github',
      eventType: 'subscription_created',
      metadata: JSON.stringify(data),
    },
  });
}

async function handleGitHubCancellation(data: any, prisma: PrismaClient) {
  const sponsorLogin = data.sponsor?.login;
  if (!sponsorLogin) return;

  const user = await prisma.appUser.findUnique({ where: { username: sponsorLogin } });
  if (!user) return;

  await prisma.supporterStatus.update({
    where: { userId: user.id },
    data: {
      tier: 'free',
      active: false,
      expiresAt: null,
      benefits: getBenefitsForTier('free', true),
    },
  });

  await prisma.donationEvent.create({
    data: {
      userId: user.id,
      amountCents: 0,
      currency: 'USD',
      provider: 'github',
      eventType: 'subscription_cancelled',
      metadata: JSON.stringify(data),
    },
  });
}

async function handleOpenCollectiveOrder(data: any, prisma: PrismaClient) {
  // Open Collective order handling
  const email = data.fromAccount?.email || data.fromAccount?.slug;
  if (!email) return;

  const amount = data.totalAmount?.valueInCents || 0;
  const tier = tierForAmount(amount);

  let user = await prisma.appUser.findUnique({ where: { email } });
  if (!user) {
    user = await prisma.appUser.create({
      data: { username: `oc_${data.fromAccount?.slug || Date.now()}`, email },
    });
  }

  if (tier !== 'free') {
    await prisma.supporterStatus.upsert({
      where: { userId: user.id },
      update: {
        tier,
        active: true,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        benefits: getBenefitsForTier(tier, true),
      },
      create: {
        userId: user.id,
        tier,
        active: true,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        benefits: getBenefitsForTier(tier, true),
      },
    });
  }

  await prisma.donationEvent.create({
    data: {
      userId: user.id,
      amountCents: amount,
      currency: data.totalAmount?.currency || 'USD',
      provider: 'opencollective',
      eventType: 'donation',
      metadata: JSON.stringify(data),
    },
  });
}

function mapPatreonTierToTier(patreonTierId: string | undefined): string {
  // In production, this would map actual Patreon tier IDs
  return 'supporter';
}

function mapGitHubTierToTier(tierName: string | undefined): string {
  if (!tierName) return 'supporter';
  const name = tierName.toLowerCase();
  if (name.includes('patron') || name.includes('10')) return 'patron';
  return 'supporter';
}

function calculateExpiry(lastChargeDate: string | undefined): Date | null {
  if (!lastChargeDate) return null;
  return new Date(new Date(lastChargeDate).getTime() + 35 * 24 * 60 * 60 * 1000); // 35 days grace
}

function getBenefitsForTier(tier: string, active: boolean): string[] {
  if (!active && tier !== 'free') return getBenefitsForTier('free', true);

  switch (tier) {
    case 'patron':
      return [
        'unlimited_storage',
        'custom_themes',
        'early_access',
        'developer_chat',
        'credits_name',
        'priority_support',
        'exclusive_visualizers',
      ];
    case 'supporter':
      return [
        'fifty_gb_storage',
        'exclusive_themes',
        'beta_access',
        'supporter_badge',
        'priority_support',
      ];
    default:
      return [
        'basic_streaming',
        'offline_downloads_10gb',
        'adaptive_theming',
      ];
  }
}

// Open Collective amounts are in cents: $10+ is Patron, $3+ is Supporter.
function tierForAmount(amountInCents: number): 'patron' | 'supporter' | 'free' {
  if (amountInCents >= 1000) return 'patron';
  if (amountInCents >= 300) return 'supporter';
  return 'free';
}
