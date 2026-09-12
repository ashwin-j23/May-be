FROM node:22-alpine AS builder

RUN apk add --no-cache python3 make g++ openssl

WORKDIR /app

COPY backend/package*.json ./
# Not --only=production: this stage needs devDependencies too, since
# `npm run build` below runs `tsc`, which only exists as a dev dependency.
# The final stage still only ships dist/ + this stage's node_modules, so
# devDependencies do end up in the runtime image — a real but minor
# size/surface trade-off, not a correctness issue; a leaner fix would split
# this into a separate production-only install stage for the final COPY.
RUN npm ci

COPY backend/tsconfig.json ./
COPY backend/src ./src
COPY backend/prisma ./prisma

RUN npx prisma generate
RUN npm run build

FROM node:22-alpine

RUN apk add --no-cache openssl

WORKDIR /app

COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package*.json ./
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/prisma ./prisma

EXPOSE 3000

CMD ["node", "dist/index.js"]
