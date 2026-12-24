import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import { chromium } from 'playwright-core';
import { RoomServiceClient } from 'livekit-server-sdk';

async function connect(browser, grant) {
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:7880');
  await page.addScriptTag({ path: 'node_modules/livekit-client/dist/livekit-client.umd.js' });
  await page.evaluate(async ({ url, token }) => {
    window.room = new LivekitClient.Room();
    window.tracks = {};
    room.on(LivekitClient.RoomEvent.TrackSubscribed, track => {
      tracks[track.kind] = track;
      document.body.appendChild(track.attach());
    });
    await room.connect(url, token);
  }, grant);
  return page;
}

async function verifyMedia(page) {
  await page.waitForFunction(async () => {
    if (!tracks.video || !tracks.audio) return false;
    const received = async (track, metric) => {
      const stats = await track.getRTCStatsReport();
      return stats && [...stats.values()].some(s => s.type === 'inbound-rtp' && s[metric] > 0);
    };
    return await received(tracks.video, 'framesDecoded') &&
      await received(tracks.audio, 'totalAudioEnergy');
  }, null, { timeout: 15000 });
}

export async function checkStream(api, id, seller, buyer, admin) {
  assert.equal(process.env.LIVEKIT_URL, 'ws://127.0.0.1:7880');
  const path = '/live/' + id;
  const grant = (user, status = 201) => api(path + '/token', {token: user.token, body: {}, status});
  await grant({}, 401);
  const host = await grant(seller), viewer = await grant(buyer);
  for (const [result, user, publish] of [[host, seller, true], [viewer, buyer, false]]) {
    const claims = jwt.verify(result.token, process.env.LIVEKIT_API_SECRET, {
      issuer: process.env.LIVEKIT_API_KEY, algorithms: ['HS256'],
    });
    assert.equal(result.url, process.env.LIVEKIT_URL);
    assert.equal(result.host, publish);
    assert.equal(claims.sub, (await api('/me', {token: user.token})).id);
    assert.equal(claims.video.room, id);
    assert.equal(claims.video.roomJoin, true);
    assert.equal(claims.video.canPublish, publish);
    assert.equal(claims.video.canSubscribe, true);
    assert.equal(claims.video.canPublishData, false);
    assert.deepEqual(claims.video.canPublishSources, publish ? ['camera', 'microphone'] : undefined);
    assert.ok(claims.exp <= Math.floor(Date.now() / 1000) + 60);
  }

  const browser = await chromium.launch({
    executablePath: process.env.CHROME_BIN,
    args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream',
      '--autoplay-policy=no-user-gesture-required'],
  });
  try {
    const sender = await connect(browser, host);
    const receiver = await connect(browser, viewer);
    const service = new RoomServiceClient('http://127.0.0.1:7880');
    const identity = await receiver.evaluate(() => room.localParticipant.identity);
    const participant = await service.getParticipant(id, identity);
    assert.equal(participant.permission.canPublish, false);
    assert.equal(participant.permission.canSubscribe, true);
    await sender.evaluate(() => room.localParticipant.enableCameraAndMicrophone());
    await verifyMedia(receiver);
    console.log('Viewer decoded video and received audio with subscribe-only permissions');

    await receiver.evaluate(() => room.disconnect());
    const fresh = await grant(buyer);
    const rejoined = await connect(browser, fresh);
    await verifyMedia(rejoined);
    await api(path + '/end', {token: admin.token, body: {}, status: 201});
    await Promise.all([sender, rejoined].map(page =>
      page.waitForFunction(() => room.state === 'disconnected', null, {timeout: 10000})));
    await grant(seller, 404);
    await grant(buyer, 404);
    // The same short-lived token must not recreate the room with auto_create=false.
    const rejected = await rejoined.evaluate(async ({ url, token }) => {
      try {
        await new LivekitClient.Room().connect(url, token, { maxRetries: 0 });
        return false;
      } catch { return true; }
    }, fresh);
    assert.ok(rejected);
    assert.equal((await service.listRooms([id])).length, 0);
    console.log('Rejoin, moderator disconnect and ended-room checks passed');
  } finally {
    await browser.close();
  }
}
