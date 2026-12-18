import { BadRequestException } from '@nestjs/common';

const providersByHost = new Map<string, 'pinduoduo' | '1688' | 'taobao'>([
  ['p.pinduoduo.com', 'pinduoduo'],
  ['mobile.pinduoduo.com', 'pinduoduo'],
  ['mobile.yangkeduo.com', 'pinduoduo'],
  ['detail.1688.com', '1688'],
  ['m.1688.com', '1688'],
  ['qr.1688.com', '1688'],
  ['item.taobao.com', 'taobao'],
  ['h5.m.taobao.com', 'taobao'],
  ['m.tb.cn', 'taobao'],
]);

// Seller-only reference. Never fetch, resolve, redirect to, or publish this URL.
export function supplierSource(input: unknown) {
  if (input === undefined || input === null || input === '') return null;
  const invalid = () => new BadRequestException('Use one HTTPS product share link from Pinduoduo, 1688 or Taobao');
  if (typeof input !== 'string' || input.length > 2048) throw invalid();
  const links = input.match(/https:\/\/[^\s<>"'`，。！？；（）《》【】]+/gi);
  if (!links || links.length !== 1) throw invalid();
  const candidate = links[0];
  if (/[\\]/.test(candidate)) throw invalid();
  let url: URL;
  try { url = new URL(candidate); } catch { throw invalid(); }
  const provider = providersByHost.get(url.hostname);
  if (!provider || url.username || url.password || url.protocol !== 'https:' || url.port) throw invalid();
  if (url.pathname === '/' && !url.search) throw invalid();
  url.hash = '';
  if (url.href.length > 2048) throw invalid();
  return { provider, url: url.href };
}
