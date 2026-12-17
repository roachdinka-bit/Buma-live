# BUMA Live local development (prototype)
This is an unverified development foundation, not a production release.

1. Install Node.js 22, Docker Compose, Flutter with Dart 3.10 or newer and Android SDK.
2. Copy .env.example to .env. Set a unique PostgreSQL password and DATABASE_URL (postgresql://buma:<URL-encoded password>@localhost:5432/buma). Set JWT_SECRET to a securely generated random value of at least 32 characters.
3. Run docker compose up -d postgres from repository root. The initial SQL is applied on a fresh database volume only. Do not remove an existing database volume to apply updates.
4. From services/api run npm install, npm run build, then load the root .env into the environment and run npm start. Node 22 alternative: node --env-file=../../.env dist/main.js.
5. GET http://localhost:4000/health checks database access. GET /products and /live return real database rows, not fabricated data.
6. From apps/mobile run flutter create --platforms=android --project-name buma_live . to generate the platform wrapper, flutter pub get, flutter analyze, then flutter run --dart-define=BUMA_API_URL=http://10.0.2.2:4000 on Android emulator. Configure Android debug-only cleartext access for local HTTP and use HTTPS for production. Check generated files into git after verification.
7. LiveKit token issuance requires valid LIVEKIT_URL, LIVEKIT_API_KEY and LIVEKIT_API_SECRET. No paid account has been created. Use an isolated test deployment, HTTPS/WSS in production. The Flutter room screen now requests authorized room tokens and renders subscribed video; approved room hosts explicitly enable camera and microphone. Configure Android INTERNET, CAMERA, RECORD_AUDIO and required SDK permissions per https://docs.livekit.io/transport/sdk-platforms/flutter/. Verify with two devices before release.

Implemented source: database schema, buyer authentication, catalog, approved seller product and room creation, pinning, seller approval API, LiveKit token issuance and Flutter room UI, cart, transactional order creation and cancellation. Payment stays pending; no real payment integration exists.

Verification: GitHub Actions verify.yml builds the API, runs smoke.mjs against disposable PostgreSQL, and analyzes Flutter. Do not run smoke.mjs against a real customer database. Tests cover authorization, duplicate checkout, insufficient stock, cancellation and stock restoration. CI configuration does not establish that tests have passed.

Remaining: rate limiting, email verification and recovery, seller mobile controls and room termination, live product refresh and chat, payment verification, order expiry, durable cart and checkout retry state, admin UI, Flutter Android wrapper and APK, dependency lockfiles, real LiveKit device tests, privacy/legal review and production hardening. Do not use with real customers yet.
