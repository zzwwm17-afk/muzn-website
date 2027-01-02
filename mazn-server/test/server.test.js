'use strict';
const test = require('node:test'), assert = require('node:assert'), http = require('http'), net = require('net'), fs = require('fs'), os = require('os'), path = require('path'), zlib = require('zlib');
const { spawn } = require('child_process'), { derive } = require('../lib');
const ROOT = path.join(__dirname, '..'), SALT = '00'.repeat(16), WHO = { name: 'اختبار', email: 'test@example.com', code: 'abc1234567' };
let port = 34100;
async function start(t, opt = {}) {
  const dir = opt.dir || fs.mkdtempSync(path.join(os.tmpdir(), 'mzn-')), p = port++;
  const hash = (await derive(WHO.name, WHO.email, WHO.code, SALT)).toString('hex');
  const c = spawn(process.execPath, [path.join(ROOT, 'server.js')], { env: { ...process.env, PORT: p, DATA_DIR: dir, ADMIN_SALT: SALT, ADMIN_HASH: hash, ...opt.env }, stdio: ['ignore', 'pipe', 'pipe'] });
  t.after(() => c.kill());
  await new Promise((ok, no) => { c.stdout.once('data', ok); c.once('exit', () => no(new Error('exit'))); });
  return { dir, p, c };
}
function call(p, method, url, { headers = {}, body } = {}) {
  return new Promise((ok, no) => {
    const r = http.request({ port: p, method, path: url, headers: { ...(body ? { 'X-Requested-With': 'mazn', 'Content-Type': 'application/json' } : {}), ...headers } }, s => { const b = []; s.on('data', x => b.push(x)); s.on('end', () => ok({ s: s.statusCode, h: s.headers, b: Buffer.concat(b) })); });
    r.on('error', no); r.end(body && JSON.stringify(body));
  });
}
const login = (p, code, headers) => call(p, 'POST', '/api/login', { body: { ...WHO, code }, headers });
const raw = (p, line) => new Promise(ok => { const s = net.connect(p, '127.0.0.1', () => s.write(line + '\r\nHost: x\r\nConnection: close\r\n\r\n')); let d = ''; s.on('data', x => d += x); s.on('close', () => ok(d)); });

test('عنوان غير صالح لا يوقف الخادم', async t => {
  const { p } = await start(t);
  for (const l of ['GET // HTTP/1.1', 'GET //[ HTTP/1.1', 'GET http://[ HTTP/1.1', 'OPTIONS * HTTP/1.1']) assert.match(await raw(p, l), /^HTTP\/1\.1 [234]/);
  assert.equal((await call(p, 'GET', '/healthz')).s, 200);
});
test('الصفحة: ضغط وETag وHEAD', async t => {
  const { p } = await start(t), a = await call(p, 'GET', '/'), g = await call(p, 'GET', '/', { headers: { 'accept-encoding': 'gzip' } }), b = await call(p, 'GET', '/', { headers: { 'accept-encoding': 'gzip, br' } });
  assert.equal(a.s, 200); assert.ok(zlib.gunzipSync(g.b).equals(a.b)); assert.ok(zlib.brotliDecompressSync(b.b).equals(a.b)); assert.ok(b.b.length < a.b.length);
  assert.equal((await call(p, 'GET', '/', { headers: { 'if-none-match': a.h.etag } })).s, 304);
  const h = await call(p, 'HEAD', '/'); assert.equal(h.s, 200); assert.equal(h.b.length, 0); assert.equal(+h.h['content-length'], a.b.length);
  for (const u of ['/robots.txt', '/favicon.ico', '/icon-192.png']) assert.equal((await call(p, 'GET', u)).s, 200);
  for (const u of ['/data/admin.json', '/../server.js', '/constructor', '/__proto__']) assert.equal((await call(p, 'GET', u)).s, 404);
});
test('المحاولات المتزامنة لا تتجاوز حد الدخول', async t => {
  const { p } = await start(t), r = await Promise.all(Array.from({ length: 30 }, () => login(p, 'wrong')));
  assert.equal(r.filter(x => x.s === 401).length, 5); assert.equal(r.filter(x => x.s === 429).length, 25);
  assert.equal((await login(p, WHO.code)).s, 429);
});
test('تزوير X-Forwarded-For لا يتجاوز الحد', async t => {
  const { p } = await start(t, { env: { TRUST_PROXY: '1' } }), s = [];
  for (let i = 0; i < 7; i++) s.push((await login(p, 'wrong', { 'x-forwarded-for': `10.0.0.${i}, 9.9.9.9` })).s);
  assert.deepEqual(s, [401, 401, 401, 401, 401, 429, 429]);
});
test('كثرة الفشل من عناوين أخرى لا تقفل الدخول على الإدارة', async t => {
  const { p } = await start(t, { env: { TRUST_PROXY: '1' } });
  for (let k = 0; k < 6; k++) await Promise.all(Array.from({ length: 8 }, (_, i) => login(p, 'wrong', { 'x-forwarded-for': `10.1.${k}.${i}` })));
  assert.equal((await login(p, WHO.code, { 'x-forwarded-for': '8.8.8.8' })).s, 200);
});
test('الدخول ثم إضافة رابط وتعديله وحذفه، والمنع بلا دخول', async t => {
  const { p } = await start(t), k = JSON.parse((await call(p, 'GET', '/api/zad')).b).sections[0].k, L = { k, t: 'رابط', u: 'https://example.com/', d: '' };
  assert.equal((await call(p, 'POST', '/api/zad/links', { body: L })).s, 401);
  const cookie = (await login(p, WHO.code)).h['set-cookie'][0].split(';')[0], H = { headers: { cookie } };
  const add = await call(p, 'POST', '/api/zad/links', { ...H, body: L }); assert.equal(add.s, 201);
  const id = JSON.parse(add.b).sections[0].links.at(-1).id;
  assert.equal((await call(p, 'PUT', '/api/zad/links/' + id, { ...H, body: { ...L, t: 'جديد' } })).s, 200);
  assert.match(String((await call(p, 'GET', '/api/zad')).b), /جديد/);
  assert.equal((await call(p, 'POST', '/api/zad/links', { ...H, body: { ...L, u: 'javascript:alert(1)' } })).s, 400);
  assert.equal((await call(p, 'DELETE', '/api/zad/links/' + id, { headers: { cookie, 'X-Requested-With': 'mazn', origin: 'http://evil.example' } })).s, 403);
  assert.equal((await call(p, 'DELETE', '/api/zad/links/' + id, { headers: { cookie, 'X-Requested-With': 'mazn' } })).s, 200);
});
test('ملف الروابط التالف يُحفظ وتُستعاد النسخة الاحتياطية', async t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'mzn-')), seed = JSON.parse(fs.readFileSync(path.join(ROOT, 'seed.json')));
  seed.links.push({ id: 'keep', k: seed.sections[0].k, t: 'محفوظ', u: 'https://example.com/', d: '' });
  fs.writeFileSync(path.join(dir, 'zad.json.bak'), JSON.stringify(seed)); fs.writeFileSync(path.join(dir, 'zad.json'), '{"sections": [');
  const { p } = await start(t, { dir });
  assert.match(String((await call(p, 'GET', '/api/zad')).b), /محفوظ/);
  const bad = fs.readdirSync(dir).find(f => f.includes('.corrupt-')); assert.equal(fs.readFileSync(path.join(dir, bad), 'utf8'), '{"sections": [');
});
