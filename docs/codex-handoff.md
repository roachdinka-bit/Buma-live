# Codex handoff — BUMA Live (2026-12-24)
## Mission
Continue the existing repository; do not start a replacement. Read AGENTS.md. Prioritize a working two-phone live-commerce staging pilot in Mongolia over new features. Use Flutter, NestJS, PostgreSQL and LiveKit. No Lovable. Mongolian UI and MNT. Preserve the existing data and user work.

## Verified checkpoint
- Main before handoff: 86d8f40d547f5e9f9c1f0682bc49a2f6c2ed234a (Fix Render TypeScript module resolution).
- GitHub Actions run 50433223364 (#28) reports success for this commit. Inspect job details/artifacts and rerun checks for any new change. Prior Android debug build succeeded; physical-device operation is unverified.
- See docs/local-development.md for implementation status. Core catalog, auth, role controls, transactional orders, inventory, chat polling, LiveKit token and client code exist. QPay transport is sandbox-only and not wired to checkout.

## P0 — staging deployment and real streaming
1. Inspect current main and recent history, open issues, CI and actual Render service state where access permits. Blueprint render.yaml uses existing free Singapore database buma-live-staging-db and web service buma-live-api-mn-1501108825. Previous name collision was fixed; later changes addressed Render TypeScript installation/resolution. Do not create duplicate resources, delete databases or assume deployment is live.
2. Verify the actual HTTPS backend /health and catalog endpoints. If deployment access is unavailable, identify precise manual action and required dashboard evidence. Keep Render secrets only in hosting environment; use rotated LiveKit credentials (prior secret was exposed). Never put secrets in git, client bundles, logs or this issue.
3. Validate database migrations and admin bootstrap; authorize a seller using existing admin flow. Use synthetic accounts/data only.
4. Produce an Android test APK that connects to the verified staging backend, with configurable HTTPS endpoint. Ensure downloadable CI artifact; report build ID, commit and limitations.
5. Test seller broadcasts and buyer views on separate devices (camera/microphone, subscribe permissions, reconnect, pin product, chat, place/cancel order). If devices/credentials unavailable, provide a reproducible test checklist and mark unverified rather than claim success.

## P1 — pilot quality
Fix defects with tests. Harden authentication/rate limits, durable checkout idempotency, LiveKit termination/rejoin authorization, seller inventory editing and moderation. Improve premium mobile UI, localization, empty/loading/error states. Google Stitch is optional; do not block on connector access. Preserve API compatibility or document migration.

## P2 — release gates
QPay verified sandbox integration, reconciliation, inventory expiration, security/privacy and Mongolian regulatory review, seller settlement, admin web UI, release signing, backups, monitoring and production readiness. No real payments or paid hosting activation without approval. Do not publish publicly or change the Rohan/Weber Go repository.

## Execution and evidence
Work in small commits on a dedicated branch and open a PR. Run API build/tests, Flutter analysis and Android build. Use dependency lockfiles and avoid unrelated refactors. Report actual test outcomes, artifact links and exact external blockers. Continue autonomously within available tools; request owner action only for external credentials, permissions, costs or device checks.