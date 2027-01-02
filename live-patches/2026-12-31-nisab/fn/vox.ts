// تفريغ رسالة صوتية إلى كتابة، عند ضغط الزر فقط.
// قاعدة البيانات تتحقق أن الطالب عضو يحق له سماع الرسالة، وتحسب السقف اليومي. الصوت يذهب إلى Workers AI ولا يُحفظ فيه، ويُحفظ النص وحده.
const H = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'content-type, apikey, authorization', 'access-control-allow-methods': 'POST, OPTIONS', 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' };
const out = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: H });
const CF = 'https://mzn-ai.maeen-almuzn.workers.dev/';
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: H });
  if (req.method !== 'POST') return out({ error: 'method' }, 405);
  if (+(req.headers.get('content-length') || 0) > 2000) return out({ error: 'size' }, 413);
  let b: Record<string, unknown>; try { b = await req.json(); } catch { return out({ error: 'json' }, 400); }
  const k = b.k === 'c' ? 'c' : 'h', i = Number(b.i);
  if (!Number.isSafeInteger(i) || i < 1 || k === 'h' && (!/^[0-9a-f-]{36}$/i.test(String(b.mem)) || !/^[0-9a-z]{20,100}$/i.test(String(b.sec)))) return out({ error: 'bad' }, 400);
  const srv = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';
  const call = (f: string, a: unknown) => fetch(Deno.env.get('SUPABASE_URL') + '/rest/v1/rpc/' + f, { method: 'POST', headers: { apikey: srv, authorization: 'Bearer ' + srv, 'content-type': 'application/json' }, body: JSON.stringify(a), signal: AbortSignal.timeout(12000) });
  // يُختصر عنوان الشبكة إلى بصمة، فلا يُحفظ العنوان نفسه
  const ip = (req.headers.get('x-forwarded-for') || '').split(',')[0].trim(), hs = [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(ip + srv.slice(-24))))].slice(0, 12).map((x) => x.toString(16).padStart(2, '0')).join('');
  let j: Record<string, string>;
  try {
    const r = await call('hr_vtxg', { p_k: k, p_mem: k === 'h' ? b.mem : null, p_sec: k === 'h' ? b.sec : null, p_i: i, p_ip: hs }); j = await r.json();
    if (!r.ok) { const m = String(j.message || ''); const e = ['who', 'mem', 'gone', 'limit', 'arc', 'wait'].find((x) => m.startsWith(x)) || 'net'; return out({ error: e, message: e }, e === 'limit' ? 429 : 400); }
  } catch { return out({ error: 'net', message: 'net' }, 502); }
  if (j.t != null) return out({ t: j.t });
  try {
    const r = await fetch(CF, { method: 'POST', headers: { 'content-type': 'application/json', authorization: 'Bearer ' + j.k }, body: JSON.stringify({ m: 'stt', audio: j.d, lang: b.l === 'auto' ? '' : 'ar' }), signal: AbortSignal.timeout(75000) });
    const x = await r.json(); if (!r.ok || typeof x.text !== 'string') { console.log('stt', r.status, String(x.error || '').slice(0, 80)); return out({ error: 'busy', message: 'busy' }, 502); }
    const w = await call('hr_vtxw', { p_k: k, p_i: i, p_t: x.text }); return out({ t: w.ok ? await w.json() : x.text });
  } catch (e) { console.log('stt', String(e).slice(0, 80)); return out({ error: 'busy', message: 'busy' }, 502); }
});
