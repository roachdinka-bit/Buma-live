# BUMA Live development

This Android pilot uses NestJS, PostgreSQL 16, Flutter 3.50.4, Node 22 and LiveKit. Use synthetic accounts only. See [the staging pilot guide](staging-pilot.md) for Render, signed debug artifact verification and the two-phone checklist.

## Local API

Copy `.env.example` to `.env`. Generate a unique URL-safe PostgreSQL password and a random JWT secret of at least 32 characters. Set `DATABASE_URL` to the local PostgreSQL connection string for Node. Compose builds its own internal connection. Start from the repository root.

```sh
docker compose up -d --build postgres api
node services/api/scripts/check-staging.mjs http://127.0.0.1:4000
```

Wait until the API has started. Compose uses the numbered SQL scripts on a fresh database volume. If an existing development volume only has migration 001, apply 002 once with `psql` and `ON_ERROR_STOP=1`. Do not run the hosted migration runner against an untracked, previously initialized Compose schema. Never reset a volume to apply changes.

For local development without the API container, start just PostgreSQL. From `services/api` run `npm ci --include=dev`, `npm run build`, then `node --env-file=../../.env dist/main.js`. Create a synthetic account through the app. On a private, disposable Compose database only, an operator can designate the initial admin in psql before using the normal admin approval flow.

```sql
UPDATE accounts SET role='admin', approved=true
WHERE email='your-local-admin@example.test' AND role='buyer';
```

For streaming configure the three `LIVEKIT_*` variables on the API and restart it. Use a private test server reachable by both phones and the API. Self-hosted LiveKit should disable automatic room creation. Plain WS is accepted only outside production. The catalog works without LiveKit, but room creation fails closed.

## Verification

For the API suite use a **separate empty test database** with `DATABASE_URL`, `JWT_SECRET`, `BUMA_ADMIN_EMAIL` and `BUMA_ADMIN_PASSWORD` exported. It creates synthetic data and approves an account. Install Chrome or Chromium, OpenSSL, curl and LiveKit Server 1.14.1. See the pinned download and checksum in the Actions workflow. From `services/api` run the following.

```sh
npm ci --include=dev
npm run build
node scripts/migrate.mjs
node scripts/migrate.mjs
LIVEKIT_BIN=/path/to/livekit-server bash test/run-local.sh
```

The test binds API port 4000 and LiveKit ports 7880–7882 locally. Stop any conflicting development services first. Override `CHROME_BIN` if necessary. Never use this script on staging or production.

## Android

Install Flutter 3.50.4 with its bundled Dart, JDK 17 and the Android SDK. The platform project is checked in. From `apps/mobile` run the following.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
```

Find the APK at `build/app/outputs/flutter-apk/app-debug.apk`. Configure the backend in the app or add `--dart-define=BUMA_API_URL=https://YOUR_VERIFIED_HOST` to the build. An emulator reaches the development host with `flutter run --dart-define=BUMA_API_URL=http://10.0.2.2:4000`.

On Windows with Docker Desktop, run `.\scripts\start-local.ps1` from the root. To reach the API from a phone on trusted private Wi-Fi, supply `-LanIp` and the computer's private IPv4 address. Only debug builds accept local HTTP. Keep port 4000 private. Never forward it through a router.

## Release gates

The app stores the verified server address and unresolved order details on the device. Login credentials and session tokens are not persisted. Chat and product details poll every three seconds. QPay sandbox transport remains isolated from checkout. Production requires physical-device verification, payment reconciliation, order expiration, seller settlement, inventory editing, web administration, rate limiting, account recovery, security and regulatory review, release signing, backups and monitoring.
