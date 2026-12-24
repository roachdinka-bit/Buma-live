import { ServiceUnavailableException } from '@nestjs/common';
import { AccessToken, RoomServiceClient, ServerError, TrackSource } from 'livekit-server-sdk';

function connection() {
  const url = URL.parse(process.env.LIVEKIT_URL ?? '');
  const key = process.env.LIVEKIT_API_KEY?.trim();
  const secret = process.env.LIVEKIT_API_SECRET?.trim();
  const local = process.env.NODE_ENV !== 'production' && url?.protocol === 'ws:';
  if (!url || (!local && url.protocol !== 'wss:') || url.username || url.password ||
      url.search || url.hash || url.pathname !== '/' || !key || !secret) {
    throw new ServiceUnavailableException('Streaming is not configured');
  }
  const service = new RoomServiceClient(url.origin.replace(/^ws/, 'http'), key, secret,
    { requestTimeout: 5 });
  return { url: url.origin, key, secret, service };
}

// Explicit provisioning supports self-hosted LiveKit with room.auto_create=false.
// A token issued before moderation then cannot recreate a deleted room.
export async function prepareStream(id: string) {
  const { service } = connection();
  try {
    await service.createRoom({ name: id, emptyTimeout: 300, departureTimeout: 60 });
  } catch {
    throw new ServiceUnavailableException('Could not start LiveKit room');
  }
}

export async function disconnectStream(id: string) {
  const { service } = connection();
  try {
    await service.deleteRoom(id);
  } catch (error) {
    if (error instanceof ServerError && error.code === 'not_found') return;
    throw new ServiceUnavailableException('Room ended in catalog; streaming disconnect must be retried');
  }
}

export async function streamAccess(id: string, identity: string, host: boolean) {
  const { url, key, secret } = connection();
  const token = new AccessToken(key, secret, { identity, ttl: '60s' });
  token.addGrant({
    room: id, roomJoin: true, canSubscribe: true, canPublish: host,
    ...(host ? { canPublishSources: [TrackSource.CAMERA, TrackSource.MICROPHONE] } : {}),
    canPublishData: false, canUpdateOwnMetadata: false,
  });
  return { url, token: await token.toJwt(), host };
}
