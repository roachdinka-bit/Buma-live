# BUMA Live local development (prototype)
This is an unverified development foundation, not a production release.

1. Install Node.js 22, Docker Compose, Flutter and Android SDK.
2. Copy .env.example to .env. Set a unique PostgreSQL password and DATABASE_URL (postgresql://buma:<URL-encoded password>@localhost:5432/buma). Set JWT_SECRET to a securely generated random value of at least 32 characters.
3. Run docker compose up -d postgres from repository root. The initial SQL is applied on a fresh database volume only. Do not remove an existing database volume to apply updates.
4. From services/api run npm install, npm run build, then load the root .env into the environment and run npm start. Node 22 alternative: node --env-file=../../.env dist/main.js.
5. GET http://localhost:4000/health checks database access. GET /products and /live return real database rows, not fabricated data.
6. From apps/mobile run flutter create --platforms=android --project-name buma_live . to generate the platform wrapper, flutter pub get, flutter analyze, then flutter run --dart-define=BUMA_API_URL=http://10.0.2.2:4000 on Android emulator. Configure Android debug-only cleartext access for local HTTP and use HTTPS for production. Check generated files into git after verification.
7. LiveKit token issuance requires valid LIVEKIT_URL, LIVEKIT_API_KEY and LIVEKIT_API_SECRET. No paid account has been created. Use an isolated test deployment, HTTPS/WSS in production. The mobile stream playback/broadcast UI is not implemented yet.

Implemented source: database schema, buyer registration/login, catalog and live-room discovery, approved seller creation of products/rooms and product pinning, server-side LiveKit tokens, mobile read-only feed.
Remaining: rate limiting, email verification and account recovery, seller approval workflow, room termination and moderation, real Flutter LiveKit playback and broadcasting, chat, atomic order placement and payment verification, admin UI, automated tests, Android build, dependency lockfiles, privacy/legal review and production security hardening. Do not use with real customers yet.
