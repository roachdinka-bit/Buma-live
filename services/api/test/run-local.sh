#!/usr/bin/env bash
# Run only with a disposable, migrated test database and a loopback LiveKit server.
set -euo pipefail
: "${LIVEKIT_BIN:?Set LIVEKIT_BIN to the LiveKit server executable}"
: "${DATABASE_URL:?Set DATABASE_URL to an isolated test database}"
export LIVEKIT_URL=ws://127.0.0.1:7880
export LIVEKIT_API_KEY="test-$(openssl rand -hex 8)"
export LIVEKIT_API_SECRET="$(openssl rand -hex 32)"
export NODE_ENV=test
export CHROME_BIN="${CHROME_BIN:-$(command -v google-chrome || command -v chromium)}"
export PORT=4000
export BUMA_TEST_URL=http://127.0.0.1:4000
LIVEKIT_KEYS="$LIVEKIT_API_KEY: $LIVEKIT_API_SECRET"
LIVEKIT_CONFIG='room:
  auto_create: false
rtc:
  use_external_ip: false
  enable_loopback_candidate: true'
LIVEKIT_CONFIG="$LIVEKIT_CONFIG" LIVEKIT_KEYS="$LIVEKIT_KEYS" "$LIVEKIT_BIN" --bind 127.0.0.1 --node-ip 127.0.0.1 --udp-port 7882 >livekit-test.log 2>&1 &
lk_pid=$!
node dist/main.js >api-test.log 2>&1 &
api_pid=$!
trap 'kill "$api_pid" "$lk_pid" 2>/dev/null || true' EXIT
for origin in "$LIVEKIT_URL" "$BUMA_TEST_URL/health"; do
  for i in {1..30}; do
    kill -0 "$lk_pid" "$api_pid"
    if curl -fs "${origin/ws:/http:}" >/dev/null; then break; fi
    sleep 1
  done
done
kill -0 "$lk_pid" "$api_pid"
node scripts/check-staging.mjs "$BUMA_TEST_URL"
node test/smoke.mjs
