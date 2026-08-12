# May~be — Deployment Guide

## Overview

Deploy May~be in two parts:
1. Backend — Fastify + TypeScript + Prisma + PostgreSQL
2. Flutter client — Web, Android, iOS

Use this guide for local testing, staging, and production deployment.

---

## 1. Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| Flutter SDK | 3.24+ | Mobile/web client |
| Dart SDK | 3.5+ | Flutter tooling |
| Node.js | 22+ | Backend runtime |
| PostgreSQL | 16+ | Backend database |
| Git | latest | Source control |
| Android Studio / Xcode | latest | Platform SDKs |
| CocoaPods | latest | iOS dependencies |

---

## 2. Backend Setup

### 2.1 Install dependencies

```bash
cd backend
npm install
```

### 2.2 Configure environment

```bash
cp .env.example .env
```

Edit `backend/.env`:

```env
DATABASE_URL="postgresql://user:password@localhost:5432/maybe?schema=public"

JWT_SECRET="replace-with-a-32-char-minimum-random-string"

PATREON_CLIENT_ID="your-patreon-client-id"
PATREON_CLIENT_SECRET="your-patreon-client-secret"
PATREON_WEBHOOK_SECRET="your-patreon-webhook-secret"

GITHUB_WEBHOOK_SECRET="your-github-webhook-secret"
OPENCOLLECTIVE_WEBHOOK_SECRET="your-opencollective-webhook-secret"

POSTHOG_API_KEY="your-posthog-api-key"
POSTHOG_HOST="https://app.posthog.com"

PORT=3000
HOST=0.0.0.0
NODE_ENV=development
LOG_LEVEL=debug
```

### 2.3 Database setup

```bash
cd backend
npm run prisma:generate
npm run prisma:migrate
```

Optional — open Prisma Studio to inspect data:

```bash
npm run prisma:studio
```

### 2.4 Run backend

```bash
# Development with auto-reload
npm run dev

# Production
npm run build
npm start
```

Verify:

```bash
curl http://localhost:3000/health
# Expected: {"status":"ok","timestamp":...,"version":"1.0.0"}
```

---

## 3. Flutter Client Setup

### 3.1 Install dependencies

```bash
flutter pub get
```

### 3.2 Generate code

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

### 3.3 Configure platform credentials

Create or edit `lib/shared/constants/platforms.dart` with real credentials:
- Spotify client ID
- YouTube Music client ID
- Apple Music developer token / team ID / key ID

Configure redirect URIs in each provider dashboard to match the app’s callback scheme.

### 3.4 Run the app

```bash
# Development
flutter run --flavor development

# Chrome
flutter run -d chrome --web-renderer canvaskit
```

---

## 4. Environment Configuration

### 4.1 Backend secrets

Store these in your deployment platform:
- `DATABASE_URL`
- `JWT_SECRET`
- Webhook secrets for Patreon, GitHub Sponsors, Open Collective

### 4.2 Flutter flavors

Supported flavors:
- `development`
- `staging`
- `production`

Example:

```bash
flutter run --flavor staging --dart-define=FLUTTER_ENV=staging
```

### 4.3 Backend base URL

The Flutter app calls the backend through `AppConfig.current.baseUrl`. Make sure this points to the deployed backend in non-development environments.

---

## 5. Real-Time Testing

### 5.1 Backend checks

```bash
# Health
curl http://localhost:3000/health

# Auth flow test
curl -X POST http://localhost:3000/auth/register/start \
  -H "Content-Type: application/json" \
  -d '{"username":"tester"}'
```

### 5.2 Flutter checks

```bash
# Static analysis
flutter analyze

# Tests
flutter test --coverage
```

### 5.3 Live environment testing checklist

1. Start backend in `development` or `staging`
2. Run Flutter app on device or emulator
3. Connect at least one music service
4. Verify:
   - token storage in secure storage
   - metadata fetching
   - stream playback
   - offline download and playback
   - adaptive theme changes
   - background playback and notifications

---

## 6. Deployment Targets

### 6.1 Backend

Recommended hosts:
- Render
- Fly.io
- AWS ECS / Fargate
- DigitalOcean App Platform

Minimum runtime requirements:
- Node.js 22+
- PostgreSQL 16+
- Outbound HTTPS enabled

### 6.2 Flutter

| Platform | Output | Notes |
|----------|--------|-------|
| Android | `app-release.apk`, `app-release.aab` | Upload to Play Console |
| iOS | `Runner.app` | Upload via Xcode / App Store Connect |
| Web | `build/web/` | Deploy to Firebase Hosting, Vercel, or Netlify |

Build commands:

```bash
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols
flutter build ios --release --no-codesign --obfuscate --split-debug-info=build/ios/symbols
flutter build web --release --web-renderer canvaskit
```

---

## 7. CI/CD

GitHub Actions workflow is already configured in `.github/workflows/ci-cd.yml`. It builds Android, iOS, and web on every push to `main` or `develop`, runs backend tests, and creates releases.

Required repository secrets:
- Play Store / App Store credentials
- Hosting provider tokens
- Webhook secrets

---

## 8. Troubleshooting

| Issue | Fix |
|-------|-----|
| `flutter pub get` fails on Linux | Install `cmake` and platform SDKs |
| iOS build fails | Run `cd ios && pod install` |
| Web audio errors | Build with `--web-renderer canvaskit` |
| Backend 500 on `/health` | Check `DATABASE_URL` and Prisma migration status |
| OAuth callback not opening | Verify redirect URI in provider dashboard matches app config |
| Analyzer shows undefined identifier for providers | Run `flutter pub run build_runner build` after schema changes |
