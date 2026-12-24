# BUMA Live staging pilot

Use only synthetic accounts and inventory. The debug APK is for testing. There is no payment collection or release signing. Keep the staging environment separate from production.

## Confirm the existing Render service

1. In the owner's Render workspace, inspect the existing Blueprint, web service `buma-live-api-mn-1501108825` and PostgreSQL instance `buma-live-staging-db` in Singapore. Check whether the service was renamed, suspended or assigned a different hostname. Confirm that the database is available. Do not create a duplicate, replace a database, or switch plans.
2. Record the service's assigned HTTPS origin, connected repository and branch, deploy ID, exact Git SHA, event status and first failing log line with secrets redacted. Verify the service runs from the repository root. Compare its actual build and start commands against `render.yaml`. A Render `no-server` response does not identify a running service. A `no-deploy` response calls for checking the last deploy event.
3. Configure server variables in Render only. Use its internal database connection, a strong `JWT_SECRET` of at least 32 characters, and both `BUMA_ADMIN_EMAIL` and `BUMA_ADMIN_PASSWORD` for the first bootstrap (16–128 characters). Bootstrap never promotes a pre-existing buyer or resets an existing admin password. Remove both bootstrap variables after verifying login. Never paste credentials into issues, build inputs, source, screenshots or app settings.
4. Revoke previously exposed LiveKit credentials. Use a fresh, isolated staging key pair for `LIVEKIT_API_KEY` and `LIVEKIT_API_SECRET`. Set `LIVEKIT_URL` to the project's bare `wss://` origin. The API must reach its matching HTTPS RoomService endpoint. Both phones need network access to LiveKit. The Render web service runs the API only.
5. For a self-hosted server configure `room.auto_create: false`. The API explicitly provisions rooms. This prevents a previously issued join token from recreating a deleted room. For a managed project, verify its revocation and recreation behavior separately before accepting moderation. New grants expire after 60 seconds. Expiry alone does not disconnect an established participant.
6. After owner approval for a public staging deploy, deploy the reviewed revision to the existing service. Check for `Database migrations complete` before the app starts. Migrations run under a transactional advisory lock. Stop on a checksum or legacy-schema conflict and inspect backups and history before reconciliation. Do not delete tables or reset the database.
7. With Node 22 and the assigned HTTPS origin in `BUMA_API_URL`, run the following from the repository root. A bare origin has no trailing slash. The check follows no redirects and performs only reads.

```sh
node services/api/scripts/check-staging.mjs "$BUMA_API_URL"
```

Require HTTP 200 and valid JSON on `/health`, `/products`, and `/live`. Empty catalog arrays are valid. These checks do not establish that LiveKit works. A 503 when creating a room warrants checking the LiveKit project, WSS origin, API access and credential rotation.

## Android pilot build

Use GitHub Actions **Verify BUMA prototype** on the intended commit. With no URL, the APK opens server setup and an isolated, labeled sample storefront. For an embedded endpoint, supply the verified origin as the manual workflow input `api_url` or repository variable `BUMA_API_URL`. CI validates a configured HTTPS origin before building. Never embed secrets.

Download **buma-live-android-debug** from a successful run. Extract it, compare `commit.txt` to the desired commit and run `sha256sum -c app-debug.apk.sha256` in the extracted folder. Install the same APK on both test phones. Different CI workers may sign debug builds with different keys. If Android reports a signature conflict, use a separate test profile to preserve existing app data.

Use **Сервер холбох** or the settings icon to enter the verified origin on each device. Allow for a Render cold start. The app checks the health and catalog endpoints before saving the address. Switching servers clears the session and cart. The separate **Загварын үзүүлэн** never posts orders or opens LiveKit.

## Two-phone acceptance checklist

Record phone models, Android versions, build hash, deploy SHA and pass/fail per step. Do not record credentials, tokens or private chat.

- [ ] Create separate synthetic seller and buyer accounts. In a separate session, sign in as the bootstrapped admin. In **Удирдлага**, find only the synthetic seller email and select **Худалдагч болгох**. Sign out of admin. Reopen the approved account and check seller controls.
- [ ] On phone A create two products with integer MNT prices and stock. Start a room, open **Дамжуулах** and explicitly enable camera and microphone. Check both permission prompts. Deny access once, verify neither device keeps publishing, grant permissions and retry.
- [ ] On phone B use the buyer account, refresh **Шууд** and open the same room. Confirm moving video and audible speech, no publish button or camera request, and no feedback when using headphones.
- [ ] On A switch pinned products while broadcasting. Within a polling interval B should see the new price and stock. Send chat in both directions. Toggle camera and microphone off, then on. Verify audio and video stop and resume.
- [ ] On B interrupt Wi-Fi temporarily, reconnect and verify audio, video, chat and product recovery. If the session drops, use **Дахин холбогдох** to request a new grant.
- [ ] Add the pinned product on B, return to the cart, change quantity and submit once. Verify a pending order, server-calculated total and a single stock decrement. Never send money. Test a lost response by reopening the app, signing into the same buyer account and opening **Миний бүртгэл**. Explicit retry must reuse the same order. Cancel once and verify stock returns.
- [ ] End the room from A. Repeat in a second room using an admin to end the broadcast. Check both participants disconnect, the room disappears from the catalog and a new join is denied. On a disconnect error retry the end action and verify LiveKit has no remaining participants.

The automated suite uses two isolated Chromium sessions with synthetic camera and microphone input on a local LiveKit server. Physical permission dialogs, cellular connectivity, real device camera/audio behavior and hosted moderation require the checks above.
