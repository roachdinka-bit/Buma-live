# BUMA Live local development (prototype)
This is a development prototype, not a production release. Earlier API and Flutter analysis checks passed in Actions run 50137687366; subsequent changes must pass fresh checks.

1. Install Node.js 22, Docker Compose, Flutter with Dart 3.10 or newer and Android SDK.
2. Copy .env.example to .env. Set a unique PostgreSQL password and DATABASE_URL (postgresql://buma:<URL-encoded password>@localhost:5432/buma). Set JWT_SECRET to a securely generated random value of at least 32 characters.
3. Run docker compose up -d postgres from repository root. SQL initialization scripts run on a fresh database volume only. On an existing volume that already has migration 001, apply database/002_live_chat.sql once using psql with ON_ERROR_STOP=1. Do not remove an existing database volume to apply updates.
4. From services/api run npm install, npm run build, then load the root .env into the environment and run npm start. Node 22 alternative: node --env-file=../../.env dist/main.js.
5. GET http://localhost:4000/health checks database access. GET /products and /live return real database rows, not fabricated data.
6. From apps/mobile run flutter create --platforms=android --project-name buma_live . to generate the platform wrapper, flutter pub get, flutter analyze, then flutter run --dart-define=BUMA_API_URL=http://10.0.2.2:4000 on Android emulator. Configure Android debug-only cleartext access for local HTTP and use HTTPS for production. Check generated files into git after verification.
7. LiveKit token issuance requires valid LIVEKIT_URL, LIVEKIT_API_KEY and LIVEKIT_API_SECRET. No paid account has been created. Use an isolated test deployment, HTTPS/WSS in production. The Flutter room screen now requests authorized room tokens and renders subscribed video; approved room hosts explicitly enable camera and microphone. Configure Android INTERNET, CAMERA, RECORD_AUDIO and required SDK permissions per https://docs.livekit.io/transport/sdk-platforms/flutter/. Verify with two devices before release.

Implemented source: catalog, buyer authentication, orders and cancellation, role-authorized seller studio and initial admin controls, live room token issuance, video and camera controls, polled live chat and product updates, chat moderation endpoint. QPay sandbox transport is isolated in services/api/src/qpay.ts and is not wired to order state or mobile checkout. Do not request real payments.

Verification: Actions builds and tests the API, analyzes Flutter and attempts an Android debug APK build. Download the artifact named buma-live-android-debug only from a successful run. The APK targets the Android emulator host (10.0.2.2:4000), not a publicly deployed server. For a physical device, rebuild with an accessible HTTPS API endpoint. Do not expose the development API to the public internet.

Remaining release gates: successful current CI and two-device streaming test, production hosting and TLS, QPay sandbox credentials and payment/cancellation reconciliation, verified seller settlement and eBarimt requirements, email verification/recovery and authentication rate limiting, privacy/legal review, order expiration, durable checkout retry state, seller inventory editing, standalone admin web UI, security hardening and release signing. Chat uses 3-second polling, not WebSocket. Do not use this prototype with real customers.

## Physical Android test (debug only)
From Windows PowerShell in the repository, start Docker Desktop and run:
```powershell
.\scripts\start-local.ps1
```
For phone testing, use ipconfig to find your computer's private Wi-Fi IPv4 address. On a trusted isolated Wi-Fi network, run the script with -LanIp followed by that address. Use only synthetic accounts and no real payments. Allow port 4000 on the private network only if necessary; do not forward the port on the router. On the new debug build, tap the settings icon, enter http://YOUR_PRIVATE_IP:4000, and connect. The settings verify /health and clear the previous session/cart when switching. The address resets after app restart. Existing debug builds before this change do not have the settings screen.

For LiveKit testing, follow https://docs.livekit.io/transport/self-hosting/local/ or use an isolated LiveKit Cloud test project. Configure LIVEKIT_URL, LIVEKIT_API_KEY and LIVEKIT_API_SECRET in .env, then recreate the API container. The URL must be reachable from both phones and the API. Do not expose LiveKit development credentials to the internet. Test with separate seller and buyer accounts. Production requires HTTPS/WSS and security review.

### Chinese supplier references (seller-only)
In the seller screen, add a product and optionally paste the Share link or Share text from Pinduoduo, 1688 or Taobao. The seller still enters the BUMA name, MNT resale price and actual stock. The seller list displays the source platform and lets the owning seller copy the reference. The public catalog and livestream do not include it.

This does not import listings or catalog images, check Chinese prices/stock, place purchases, or connect to a marketplace API. Use only shareable product links; do not paste account or session links. The backend does not make outbound requests for these links.

On a new Docker database all three migrations load from the mounted SQL files. For a previously created local database not managed by the cloud migration runner, apply `database/003_supplier_sources.sql` once with `psql -v ON_ERROR_STOP=1` after the earlier migrations, without resetting the database. The Render migration runner applies it automatically on its next successful deploy.
