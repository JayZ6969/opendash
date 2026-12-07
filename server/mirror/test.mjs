// node --test server/mirror/test.mjs
import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import worker from './src/index.js';

const ORIGIN = 'https://opendash-releases.example.workers.dev';
const release = (tag) => ({
  tag_name: tag,
  prerelease: false,
  assets: [
    { name: 'opendash-release.json', browser_download_url: `https://github.com/x/releases/download/${tag}/opendash-release.json` },
    { name: `opendash-${tag}.apk`, browser_download_url: `https://github.com/x/releases/download/${tag}/opendash-${tag}.apk` },
  ],
});

let calls;
let upstream;
const store = new Map();
globalThis.caches = {
  default: {
    match: async (r) => store.get(r.url)?.clone(),
    put: async (r, res) => void store.set(r.url, res),
  },
};
globalThis.fetch = async (url, init) => {
  calls.push({ url: String(url), init });
  return upstream(String(url), init);
};
const ctx = { waitUntil: (p) => p };
const get = (path, headers = {}, env = {}) => worker.fetch(new Request(ORIGIN + path, { headers }), env, ctx);

beforeEach(() => {
  calls = [];
  store.clear();
  upstream = () => new Response(JSON.stringify(release('v0.6.0')), { status: 200 });
});

test('latest is GitHub with asset urls pointing back here', async () => {
  const r = await get('/gh/repos/abhijithvijayan/opendash/releases/latest');
  assert.equal(r.status, 200);
  assert.equal(calls[0].url, 'https://api.github.com/repos/abhijithvijayan/opendash/releases/latest');
  const body = await r.json();
  assert.equal(body.tag_name, 'v0.6.0');
  assert.equal(body.assets[1].browser_download_url, `${ORIGIN}/gh/asset/abhijithvijayan/opendash/v0.6.0/opendash-v0.6.0.apk`);
  assert.ok(r.headers.get('ETag'));
});

test('the list is rewritten too and per_page is bounded', async () => {
  upstream = () => new Response(JSON.stringify([release('v0.6.0-beta.9'), release('v0.5.0')]), { status: 200 });
  const r = await get('/gh/repos/abhijithvijayan/opendash-companion/releases?per_page=5');
  assert.equal(calls[0].url, 'https://api.github.com/repos/abhijithvijayan/opendash-companion/releases?per_page=5');
  const body = await r.json();
  assert.match(body[0].assets[0].browser_download_url, /^https:\/\/opendash-releases.example.workers.dev\/gh\/asset\/abhijithvijayan\/opendash-companion\/v0.6.0-beta.9\//);
  assert.equal((await get('/gh/repos/abhijithvijayan/opendash/releases?per_page=50')).status, 400);
});

test('a matching ETag is a 304 and the upstream answer is cached', async () => {
  const first = await get('/gh/repos/abhijithvijayan/opendash/releases/latest');
  const again = await get('/gh/repos/abhijithvijayan/opendash/releases/latest', { 'If-None-Match': first.headers.get('ETag') });
  assert.equal(again.status, 304);
  assert.equal(calls.length, 1);
});

test('GitHub refusing becomes 502 so apps try the next source; 404 stays 404', async () => {
  upstream = () => new Response('rate limited', { status: 403 });
  assert.equal((await get('/gh/repos/abhijithvijayan/opendash/releases/latest')).status, 502);
  store.clear();
  upstream = () => new Response('{}', { status: 404 });
  assert.equal((await get('/gh/repos/abhijithvijayan/opendash/releases/latest')).status, 404);
});

test('only the two repositories and only apk/json assets', async () => {
  assert.equal((await get('/gh/repos/someone/else/releases/latest')).status, 404);
  assert.equal((await get('/gh/asset/someone/else/v1/x.apk')).status, 404);
  assert.equal((await get('/gh/asset/abhijithvijayan/opendash/v0.6.0/run.sh')).status, 404);
  assert.equal((await get('/gh/repos/abhijithvijayan/opendash/contents')).status, 404);
  assert.equal((await get('/')).status, 404);
  assert.equal(calls.length, 0);
});

test('an asset streams from the release download, cached at the edge', async () => {
  upstream = () => new Response('APKBYTES', { status: 200, headers: { 'Content-Length': '8' } });
  const r = await get('/gh/asset/abhijithvijayan/opendash/v0.6.0/opendash-v0.6.0.apk');
  assert.equal(r.status, 200);
  assert.equal(await r.text(), 'APKBYTES');
  assert.equal(r.headers.get('Content-Length'), '8');
  assert.equal(calls[0].url, 'https://github.com/abhijithvijayan/opendash/releases/download/v0.6.0/opendash-v0.6.0.apk');
  assert.equal(calls[0].init.cf.cacheEverything, true);
});

test('a token, when set, goes upstream; nothing from the client does', async () => {
  await get('/gh/repos/abhijithvijayan/opendash/releases/latest', { 'User-Agent': 'OpenDash', 'X-Anything': 'scooter' }, { GITHUB_TOKEN: 't' });
  const h = calls[0].init.headers;
  assert.equal(h.Authorization, 'Bearer t');
  assert.deepEqual(Object.keys(h).sort(), ['Accept', 'Authorization', 'User-Agent']);
});

test('only GET', async () => {
  const r = await worker.fetch(new Request(ORIGIN + '/gh/repos/abhijithvijayan/opendash/releases/latest', { method: 'POST' }), {}, ctx);
  assert.equal(r.status, 405);
});

test('an IP front door gets links through itself; anything else is ignored', async () => {
  const path = '/gh/repos/abhijithvijayan/opendash/releases/latest';
  let body = await (await get(path, { 'X-Mirror-Origin': 'https://203.0.113.5' })).json();
  assert.match(body.assets[0].browser_download_url, /^https:\/\/203\.0\.113\.5\/gh\/asset\//);
  body = await (await get(path, { 'X-Mirror-Origin': 'https://[2001:db8::5]:8443' })).json();
  assert.match(body.assets[0].browser_download_url, /^https:\/\/\[2001:db8::5\]:8443\/gh\/asset\//);
  for (const bad of ['http://203.0.113.5', 'https://evil.example', 'https://203.0.113.5/x']) {
    body = await (await get(path, { 'X-Mirror-Origin': bad })).json();
    assert.ok(body.assets[0].browser_download_url.startsWith(ORIGIN), bad);
  }
});

test('the IP front door forwards only /gh/ GETs and nothing of the caller but If-None-Match', async () => {
  const { handler } = await import('./front/front.mjs');
  const seen = [];
  const h = handler('https://203.0.113.5', 'https://up.example', async (url, init) => {
    seen.push({ url, init });
    return new Response(null, { status: 304, headers: { ETag: '"x"', 'Set-Cookie': 'no' } });
  });
  const res = () => {
    const r = { status: 0, headers: null, writeHead(s, hd) { r.status = s; r.headers = hd; return r; }, end() { return r; } };
    return r;
  };
  let r = res();
  await h({ method: 'GET', url: '/gh/repos/abhijithvijayan/opendash/releases/latest', headers: { 'if-none-match': '"x"', 'x-forwarded-for': '10.0.0.9', cookie: 'c' } }, r);
  assert.equal(r.status, 304);
  assert.deepEqual(r.headers, { etag: '"x"' });
  assert.equal(seen[0].url, 'https://up.example/gh/repos/abhijithvijayan/opendash/releases/latest');
  assert.deepEqual(seen[0].init.headers, { 'X-Mirror-Origin': 'https://203.0.113.5', 'User-Agent': 'opendash-releases-front', 'If-None-Match': '"x"' });
  for (const [method, url] of [['GET', '/'], ['POST', '/gh/repos/x'], ['GET', '/admin'], ['GET', '/catalog/v2/x']]) {
    r = res();
    await h({ method, url, headers: {} }, r);
    assert.equal(r.status, 404);
  }
  assert.equal(seen.length, 1);
});

test('the signed catalogue and its signature come from Pages, cached; nothing else there', async () => {
  upstream = (url) => new Response(url.endsWith('.sig') ? 'SIG' : '{"schema":1}', { status: 200 });
  const r = await get('/catalog/v1/catalog.json');
  assert.equal(r.status, 200);
  assert.equal(await r.text(), '{"schema":1}');
  assert.equal(calls[0].url, 'https://abhijithvijayan.github.io/opendash/catalog/v1/catalog.json');
  assert.equal(await (await get('/catalog/v1/catalog.json.sig')).text(), 'SIG');
  await get('/catalog/v1/catalog.json');
  assert.equal(calls.length, 2);
  assert.equal((await get('/catalog/v1/index.html')).status, 404);
  assert.equal((await get('/catalog/v2/catalog.json')).status, 404);
  store.clear();
  upstream = () => new Response('', { status: 503 });
  assert.equal((await get('/catalog/v1/catalog.json')).status, 502);
});
