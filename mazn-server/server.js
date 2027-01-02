'use strict';
/*
  خادم موقع مقرأة مزن — بلا أي اعتماديات (Node 18+).
  - يخدم الموقع (public/index.html)
  - GET  /api/zad               روابط زاد المزن (عامة)
  - POST /api/login             دخول الإدارة (التحقق هنا على الخادم فقط)
  - GET  /api/me, POST /api/logout
  - POST/PUT/DELETE /api/zad/links   تعديل الروابط (للإدارة فقط)
*/
const http = require('http'), fs = require('fs'), path = require('path'), crypto = require('crypto'), zlib = require('zlib');
const { derive } = require('./lib');

const PORT = Number(process.env.PORT) || 3000;
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, 'data');
// عدد الوسطاء الموثوقين أمام الخادم: 1 خلف وسيط واحد (Nginx وغيره)، و0 عند الاتصال المباشر
const TRUST_PROXY = Math.max(0, Math.floor(Number(process.env.TRUST_PROXY)) || 0);
const SEED = path.join(__dirname, 'seed.json');
const ZAD_FILE = path.join(DATA_DIR, 'zad.json');
const SESSION_MS = 2 * 60 * 60 * 1000;
fs.mkdirSync(DATA_DIR, { recursive: true });

/* ---------- بيانات الإدارة (بصمة فقط) ---------- */
function loadAdmin() {
  if (process.env.ADMIN_SALT && process.env.ADMIN_HASH) return { salt: process.env.ADMIN_SALT, hash: process.env.ADMIN_HASH };
  try { const a = JSON.parse(fs.readFileSync(path.join(DATA_DIR, 'admin.json'), 'utf8')); if (a.salt && a.hash) return a; } catch (e) {}
  return null;
}
let ADMIN = loadAdmin();
if (!ADMIN) console.warn('⚠ لم تُضبط بيانات الإدارة بعد. شغّلي:  node set-admin.js');

/* ---------- تخزين الروابط ---------- */
const validZad = z => !!z && Array.isArray(z.sections) && Array.isArray(z.links);
function readZad(file) { const z = JSON.parse(fs.readFileSync(file, 'utf8')); if (!validZad(z)) throw new SyntaxError('zad shape'); return z; }
function loadZad() {
  try { return readZad(ZAD_FILE); }
  catch (e) {
    // خطأ قراءة (صلاحيات أو قرص) ليس تلفًا: نتوقف بدل الكتابة فوق الروابط المحفوظة
    if (e.code && e.code !== 'ENOENT') throw e;
    if (!e.code) {
      const bad = ZAD_FILE + '.corrupt-' + Date.now();
      fs.renameSync(ZAD_FILE, bad);
      console.error('⚠ ملف الروابط تالف. حُفظت نسخته في ' + bad);
    }
    let z;
    try { z = readZad(ZAD_FILE + '.bak'); console.error('استُعيدت الروابط من النسخة الاحتياطية.'); }
    catch (e2) { z = readZad(SEED); }
    saveZad(z); return z;
  }
}
function saveZad(z) {
  const tmp = ZAD_FILE + '.' + process.pid + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(z, null, 1));
  if (fs.existsSync(ZAD_FILE)) fs.copyFileSync(ZAD_FILE, ZAD_FILE + '.bak');
  fs.renameSync(tmp, ZAD_FILE);
}
let ZAD = loadZad();
// الذاكرة لا تتغير إلا بعد نجاح الحفظ على القرص
function setLinks(links) { const z = Object.assign({}, ZAD, { links }); saveZad(z); ZAD = z; }
const publicZad = () => ({ sections: ZAD.sections.map(s => ({ k: s.k, i: s.i, t: s.t, links: ZAD.links.filter(l => l.k === s.k).map(l => ({ id: l.id, t: l.t, u: l.u, d: l.d || '' })) })) });

/* ---------- أدوات ---------- */
const sessions = new Map();               // token -> expiry
const fails = new Map();                  // ip -> {n, first, until}
let gFails = { n: 0, first: Date.now() };
let busy = 0;                             // محاولات دخول قيد التحقق الآن
const MAX_BUSY = 8;
// نأخذ العنوان الذي أضافه الوسيط الموثوق (من آخر القائمة)، فأولها يكتبه الزائر كما يشاء
const clientIp = req => {
  if (TRUST_PROXY && req.headers['x-forwarded-for']) { const l = String(req.headers['x-forwarded-for']).split(',').map(x => x.trim()).filter(Boolean); if (l.length) return l[Math.max(0, l.length - TRUST_PROXY)]; }
  return req.socket.remoteAddress || 'x';
};
const isHttps = req => req.socket.encrypted || (TRUST_PROXY && req.headers['x-forwarded-proto'] === 'https');
const sleep = ms => new Promise(r => setTimeout(r, ms));
function send(res, code, obj, extra) {
  const body = JSON.stringify(obj);
  res.writeHead(code, Object.assign({ 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' }, extra || {}));
  res.end(body);
}
function readBody(req, limit = 20000) {
  return new Promise((resolve, reject) => {
    let n = 0; const chunks = [];
    req.on('data', c => { n += c.length; if (n > limit) { reject(new Error('big')); req.destroy(); } else chunks.push(c); });
    req.on('end', () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}')); } catch (e) { reject(new Error('json')); } });
    req.on('error', reject);
  });
}
function cookieToken(req) {
  const m = /(?:^|;\s*)mz_admin=([a-f0-9]{64})/.exec(req.headers.cookie || ''); return m ? m[1] : null;
}
function isAdmin(req) {
  const t = cookieToken(req); if (!t) return false;
  const exp = sessions.get(t); if (!exp) return false;
  if (exp < Date.now()) { sessions.delete(t); return false; }
  return true;
}
setInterval(() => { const n = Date.now(); for (const [t, e] of sessions) if (e < n) sessions.delete(t); for (const [k, v] of fails) if (v.until < n && n - v.first > 900000) fails.delete(k); }, 60000).unref();

function lockedFor(ip) {
  const n = Date.now(), f = fails.get(ip);
  if (f && f.until > n) return Math.ceil((f.until - n) / 1000);
  return 0;
}
// تُحسب المحاولة قبل التحقق، فلا تتجاوز الطلبات المتزامنة الحد. ويُمسح العدّ عند نجاح الدخول
function countTry(ip) {
  const n = Date.now();
  let f = fails.get(ip); if (!f || n - f.first > 900000) f = { n: 0, first: n, until: 0 };
  f.n++; if (f.n >= 5) { f.until = n + 15 * 60000; f.n = 0; f.first = n; } fails.set(ip, f);
}
// كثرة الفشل من عناوين مختلفة تُبطئ الرد ولا تقفل الدخول على الإدارة
function slowMs() { return gFails.n >= 40 && Date.now() - gFails.first < 600000 ? 3000 : 400; }
function countFail() { const n = Date.now(); if (n - gFails.first > 600000) gFails = { n: 0, first: n }; gFails.n++; }

/* ---------- الملفات الثابتة ---------- */
const STATIC = {
  '/': { file: 'index.html', type: 'text/html; charset=utf-8', cache: 'no-cache', zip: true },
  '/icon-192.png': { file: 'icon-192.png', type: 'image/png', cache: 'public, max-age=86400' },
};
STATIC['/index.html'] = STATIC['/']; STATIC['/favicon.ico'] = STATIC['/icon-192.png'];
const ROBOTS = 'User-agent: *\nDisallow: /api/\n';
function loadStatic(s) {
  const f = path.join(__dirname, 'public', s.file), m = fs.statSync(f).mtimeMs;
  if (s.m !== m) {
    const raw = fs.readFileSync(f);
    s.v = { raw, tag: crypto.createHash('sha256').update(raw).digest('hex').slice(0, 24) };
    if (s.zip) { s.v.gzip = zlib.gzipSync(raw, { level: 9 }); s.v.br = zlib.brotliCompressSync(raw, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } }); }
    s.m = m;
  }
  return s.v;
}
function sendStatic(req, res, s) {
  const v = loadStatic(s), ae = String(req.headers['accept-encoding'] || '');
  const enc = s.zip ? (/\bbr\b/.test(ae) ? 'br' : /\bgzip\b/.test(ae) ? 'gzip' : '') : '';
  const tag = '"' + v.tag + (enc ? '-' + enc : '') + '"', body = enc ? v[enc] : v.raw;
  const h = { 'Content-Type': s.type, 'Cache-Control': s.cache, ETag: tag };
  if (s.zip) h.Vary = 'Accept-Encoding';
  if (String(req.headers['if-none-match'] || '').split(',').some(x => x.trim().replace(/^W\//, '') === tag)) { res.writeHead(304, h); return res.end(); }
  if (enc) h['Content-Encoding'] = enc;
  h['Content-Length'] = body.length;
  res.writeHead(200, h); res.end(req.method === 'HEAD' ? undefined : body);
}
loadStatic(STATIC['/']);

/* ---------- التحقق من الروابط ---------- */
function cleanLink(b) {
  if (!b || typeof b !== 'object') return null;
  const t = String(b.t || '').trim(), d = String(b.d || '').trim(), k = String(b.k || '');
  let u = String(b.u || '').trim();
  if (!t || t.length > 80 || d.length > 200 || u.length > 500) return null;
  if (!ZAD.sections.some(s => s.k === k)) return null;
  try { const x = new URL(u); if (x.protocol !== 'https:' && x.protocol !== 'http:') return null; u = x.href; } catch (e) { return null; }
  return { k, t, u, d };
}

/* ---------- المعالج الرئيسي ---------- */
const server = http.createServer(async (req, res) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Content-Security-Policy', "frame-ancestors 'none'; object-src 'none'; base-uri 'self'");
  if (isHttps(req)) res.setHeader('Strict-Transport-Security', 'max-age=31536000');
  try {
    let p; try { p = new URL('http://x' + (req.url.startsWith('/') ? req.url : '/')).pathname; } catch (e) { return send(res, 400, { error: 'طلب غير صالح' }); }
    const get = req.method === 'GET' || req.method === 'HEAD';
    if (get && Object.hasOwn(STATIC, p)) return sendStatic(req, res, STATIC[p]);
    if (get && p === '/robots.txt') { res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' }); return res.end(ROBOTS); }
    if (get && p === '/healthz') { res.writeHead(200); return res.end('ok'); }
    if (!p.startsWith('/api/')) { res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' }); return res.end('غير موجود'); }

    if (req.method === 'GET' && p === '/api/zad') return send(res, 200, publicZad());
    if (req.method === 'GET' && p === '/api/me') return send(res, 200, { admin: isAdmin(req), configured: !!ADMIN });

    // كل ما عدا GET يتطلب ترويسة مخصصة (تمنع الطلبات من مواقع أخرى) + نفس الأصل
    if (req.method !== 'GET') {
      if (req.headers['x-requested-with'] !== 'mazn') return send(res, 403, { error: 'طلب غير مسموح' });
      const o = req.headers.origin;
      if (o) { try { if (new URL(o).host !== req.headers.host) return send(res, 403, { error: 'طلب غير مسموح' }); } catch (e) { return send(res, 403, { error: 'طلب غير مسموح' }); } }
    }

    if (req.method === 'POST' && p === '/api/login') {
      if (!ADMIN) return send(res, 503, { error: 'لم يتم إعداد الإدارة بعد.' });
      const ip = clientIp(req), left = lockedFor(ip);
      if (left) return send(res, 429, { error: 'محاولات كثيرة. حاولي بعد ' + Math.ceil(left / 60) + ' دقيقة.' }, { 'Retry-After': String(left) });
      let b; try { b = await readBody(req, 4000); } catch (e) { return send(res, 400, { error: 'طلب غير صالح' }); }
      const name = String(b.name || ''), email = String(b.email || ''), code = String(b.code || '');
      // قراءة الطلب تنتظر الشبكة، فنفحص القفل مرة أخرى ثم نحسب المحاولة فورًا بلا انتظار بينهما
      const again = lockedFor(ip);
      if (again) return send(res, 429, { error: 'محاولات كثيرة. حاولي بعد ' + Math.ceil(again / 60) + ' دقيقة.' }, { 'Retry-After': String(again) });
      if (busy >= MAX_BUSY) return send(res, 429, { error: 'الخادم مشغول. حاولي بعد لحظات.' }, { 'Retry-After': '5' });
      countTry(ip);
      const started = Date.now();
      let ok = false;
      busy++; try {
      if (name.length && name.length <= 100 && email.length && email.length <= 200 && code.length && code.length <= 50) {
        const got = await derive(name, email, code, ADMIN.salt), want = Buffer.from(ADMIN.hash, 'hex');
        ok = got.length === want.length && crypto.timingSafeEqual(got, want);
      }
      } finally { busy--; }
      const wait = slowMs() - (Date.now() - started); if (wait > 0) await sleep(wait);   // زمن ثابت تقريبًا
      if (!ok) { countFail(); return send(res, 401, { error: 'بيانات الدخول غير صحيحة.' }); }
      fails.delete(ip);
      const token = crypto.randomBytes(32).toString('hex');
      sessions.set(token, Date.now() + SESSION_MS);
      const cookie = 'mz_admin=' + token + '; HttpOnly; SameSite=Strict; Path=/; Max-Age=' + (SESSION_MS / 1000) + (isHttps(req) ? '; Secure' : '');
      return send(res, 200, { ok: true }, { 'Set-Cookie': cookie });
    }
    if (req.method === 'POST' && p === '/api/logout') {
      const t = cookieToken(req); if (t) sessions.delete(t);
      return send(res, 200, { ok: true }, { 'Set-Cookie': 'mz_admin=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0' });
    }

    // ---- من هنا للإدارة فقط ----
    if (p.startsWith('/api/zad/links')) {
      if (!isAdmin(req)) return send(res, 401, { error: 'يلزم تسجيل الدخول.' });
      const idm = /^\/api\/zad\/links\/([A-Za-z0-9_-]{1,40})$/.exec(p);
      if (req.method === 'POST' && p === '/api/zad/links') {
        let b; try { b = await readBody(req); } catch (e) { return send(res, 400, { error: 'طلب غير صالح' }); }
        const l = cleanLink(b); if (!l) return send(res, 400, { error: 'تأكدي من القسم والاسم والرابط (https://).' });
        if (ZAD.links.length >= 500) return send(res, 400, { error: 'تجاوزتِ الحد الأعلى للروابط.' });
        l.id = 'u' + crypto.randomBytes(6).toString('hex'); setLinks(ZAD.links.concat(l));
        return send(res, 201, publicZad());
      }
      if (req.method === 'PUT' && idm) {
        let b; try { b = await readBody(req); } catch (e) { return send(res, 400, { error: 'طلب غير صالح' }); }
        const i = ZAD.links.findIndex(x => x.id === idm[1]); if (i < 0) return send(res, 404, { error: 'الرابط غير موجود.' });
        const l = cleanLink(b); if (!l) return send(res, 400, { error: 'تأكدي من القسم والاسم والرابط (https://).' });
        l.id = idm[1]; setLinks(ZAD.links.map((x, n) => n === i ? l : x)); return send(res, 200, publicZad());
      }
      if (req.method === 'DELETE' && idm) {
        const i = ZAD.links.findIndex(x => x.id === idm[1]); if (i < 0) return send(res, 404, { error: 'الرابط غير موجود.' });
        setLinks(ZAD.links.filter((x, n) => n !== i)); return send(res, 200, publicZad());
      }
    }
    return send(res, 404, { error: 'غير موجود' });
  } catch (e) {
    console.error(e); if (!res.headersSent) send(res, 500, { error: 'خطأ في الخادم' });
  }
});
server.listen(PORT, () => console.log('مقرأة مزن تعمل على المنفذ ' + PORT));
