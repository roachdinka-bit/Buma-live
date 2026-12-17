# BUMA Live engineering instructions
Build an Android-first Mongolian live-commerce marketplace. Use Flutter mobile, NestJS API, PostgreSQL, LiveKit (mandatory), Docker Compose and a web admin dashboard. No Lovable. Use Mongolian UI and integer MNT prices. Keep credentials server-side and out of git. Google Stitch designs may be imported when available; do not block implementation on them.

## MVP acceptance criteria
- Buyer browses products and live rooms, watches a real LiveKit stream, chats, adds pinned products to cart and places orders.
- Approved seller manages inventory, starts/ends broadcast and pins own products. Server issues short-lived room-scoped LiveKit tokens after authorization; viewers cannot publish media.
- Orders use server-calculated prices, transactional stock decrement and idempotency. QPay integration behind an adapter; never simulate successful payment in production. Verify payment server-side.
- Admin approves sellers and moderates rooms. Enforce role and resource ownership on API endpoints.
- Provide migrations, local development instructions, environment example without secrets, automated tests and Android build instructions. Label demo data clearly. Do not deploy publicly or activate paid services without approval.

## Workflow
Implement in small tested commits. Report actual build/test outcomes and blockers. Never claim an APK or integration works without verification.
