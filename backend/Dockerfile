FROM node:22-alpine AS builder

RUN apk add --no-cache g++ make openssl python3

WORKDIR /app

COPY backend/package*.json ./
# Not --only=production: this stage needs devDependencies too, since
# `npm run build` below runs `tsc`, which only exists as a dev dependency.
# The final stage still only ships dist/ + this stage's node_modules, so
# devDependencies do end up in the runtime image — a real but minor
# size/surface trade-off, not a correctness issue; a leaner fix would split
# this into a separate production-only install stage for the final COPY.
# --ignore-scripts: blocks arbitrary postinstall/preinstall code from any
# dependency (supply-chain hardening — SonarCloud's Security Rating flags
# this) without breaking anything here: `prisma generate`/`migrate deploy`
# below fetch their own engine binaries independently of npm's install
# hooks, verified by actually running both with this flag before adding it.
RUN npm ci --ignore-scripts

COPY backend/tsconfig.json ./
COPY backend/src ./src
COPY backend/prisma ./prisma

RUN npx prisma generate
RUN npm run build

FROM node:22-alpine

RUN apk add --no-cache openssl

WORKDIR /app

COPY --from=builder --chown=node:node /app/node_modules ./node_modules
COPY --from=builder --chown=node:node /app/package*.json ./
COPY --from=builder --chown=node:node /app/dist ./dist
COPY --from=builder --chown=node:node /app/prisma ./prisma

# Without this the container runs as root — the node:22-alpine base image
# already ships a non-root `node` user (uid 1000) for exactly this.
USER node

EXPOSE 3000

# Without this, the committed migrations only exist as files — the schema
# never actually gets applied to a fresh DATABASE_URL, so /health passes
# while every real request 500s on missing tables. `prisma` (the CLI, a
# devDependency) is present in node_modules because the builder stage above
# installs devDependencies; `migrate deploy` (not `migrate dev`) is the
# non-interactive form meant for exactly this — applying already-committed
# migrations in production, not generating new ones.
CMD ["sh", "-c", "npx prisma migrate deploy && node dist/index.js"]
