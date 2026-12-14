-- PlatformConnection was in schema.prisma but never got a Prisma migration,
-- so the old /oauth routes failed on a freshly migrated database.

DO $$ BEGIN
    CREATE TYPE "PlatformType" AS ENUM ('SPOTIFY', 'YOUTUBE_MUSIC', 'APPLE_MUSIC', 'JIO_SAAVN');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS "platform_connections" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "platform" "PlatformType" NOT NULL,
    "accessToken" TEXT NOT NULL,
    "refreshToken" TEXT,
    "expiresAt" TIMESTAMP(3),
    "metadata" TEXT,
    "connectedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "lastSyncAt" TIMESTAMP(3),
    CONSTRAINT "platform_connections_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "platform_connections_userId_platform_key"
    ON "platform_connections"("userId", "platform");

DO $$ BEGIN
    ALTER TABLE "platform_connections" ADD CONSTRAINT "platform_connections_userId_fkey"
        FOREIGN KEY ("userId") REFERENCES "app_users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
