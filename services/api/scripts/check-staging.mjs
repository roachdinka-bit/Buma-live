// Deliberately read-only. Do not follow redirects or print response bodies.
import { parseArgs } from 'node:util';

const { positionals: [origin] } = parseArgs({ allowPositionals: true });
const url = URL.parse(origin);
const local = url?.protocol === 'http:' && ['localhost', '127.0.0.1'].includes(url.hostname);
if (!url || (url.protocol !== 'https:' && !local) || url.origin !== origin) {
  throw new Error('Supply a bare HTTPS origin without a path, credentials or trailing slash');
}

const checks = {
  health: data => data?.status === 'ok',
  products: data => Array.isArray(data) && data.every(p =>
    typeof p.id === 'string' && typeof p.name === 'string' &&
    Number.isInteger(p.price_mnt) && p.price_mnt > 0 && Number.isInteger(p.stock)),
  live: data => Array.isArray(data) && data.every(r =>
    typeof r.id === 'string' && typeof r.title === 'string'),
};
for (const [path, valid] of Object.entries(checks)) {
  const response = await fetch(new URL(path, url), {
    redirect: 'error', signal: AbortSignal.timeout(90000),
  });
  if (response.status !== 200 || !valid(await response.json())) {
    throw new Error(`Unexpected /${path} response (HTTP ${response.status})`);
  }
  console.log(`/${path} OK`);
}
