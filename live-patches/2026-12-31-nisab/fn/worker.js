// نماذج احتياطية لمساعد مزن. لا يقبل إلا طلب دالة الموقع: المفتاح لا يُحفظ هنا، بل بصمته فقط
const H='5df70c1bbbc0cc176fc9a11c6e5135e994d4cec4d0b07a070354bed9633bdb48';
const NT={chat_template_kwargs:{enable_thinking:false}};
const G={gpt:['@cf/openai/gpt-oss-120b',{reasoning_effort:'low'}],gemma:['@cf/google/gemma-4-26b-a4b-it',NT],qwen:['@cf/qwen/qwen3.8-27b',NT],llama:['@cf/meta/llama-3.3-70b-instruct-fp8-fast',{}],mistral:['@cf/mistralai/mistral-small-3.1-24b-instruct',{}]};
// «llama» اسم المجموعة الثانية: يبدأ أولها، وإن تأخر أو أخفق بدأ الذي بعده
const M={gpt:['gpt'],llama:['gemma','qwen','llama','mistral']};
const J=(o,s=200)=>new Response(JSON.stringify(o),{status:s,headers:{'content-type':'application/json; charset=utf-8','cache-control':'no-store'}});
// أسئلة الأحكام تُترك للنموذج الأساسي وحده، فهو أثبت على قاعدة «لا يفتي»
const N=s=>s.replace(/[\u064B-\u0652\u0640]/g,'').replace(/[أإآ]/g,'ا').replace(/ى/g,'ي').replace(/ة/g,'ه');
const F=/يجوز|(^|\s)(ما |وش |ايش )?حكم(\s|$)|حلال|حرام|محرم|مكروه|يبطل|تبطل|ينقض|فتوي|افتني|كفاره|علي(ه|ها|نا)? (اثم|ذنب|قضاء)|افطر|طلاق|تصح صلا|يصح (صوم|صلا|وضو)/;
export default{async fetch(req,env){
 if(req.method!=='POST')return J({error:'method'},405);
 const k=(req.headers.get('authorization')||'').replace(/^Bearer /,'');
 const d=[...new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(k)))].map(x=>x.toString(16).padStart(2,'0')).join('');
 if(d!==H)return J({error:'auth'},401);
 let b;try{const t=await req.text();if(t.length>1300000)return J({error:'size'},413);b=JSON.parse(t);if(b.m!=='stt'&&t.length>40000)return J({error:'size'},413)}catch{return J({error:'json'},400)}
 // تفريغ رسالة صوتية: لا يُحفظ الصوت ولا النص هنا، ولا يُكتبان في السجل
 if(b.m==='stt'){if(typeof b.audio!=='string'||b.audio.length<200||!/^[A-Za-z0-9+/=]+$/.test(b.audio.slice(0,400)))return J({error:'audio'},400);
  try{const r=await env.AI.run('@cf/openai/whisper-large-v3-turbo',{audio:b.audio,task:'transcribe',vad_filter:true,condition_on_previous_text:false,...(/^[a-z]{2}$/.test(b.lang||'')?{language:b.lang}:{})});const S=(r.segments||[]).filter(x=>!((x.no_speech_prob||0)>.7&&(x.avg_logprob||0)<-.8));return J({text:String(r.segments?S.map(x=>String(x.text||'').trim()).join(' '):r.text||'').trim(),lg:r.transcription_info&&r.transcription_info.language})}catch(e){return J({error:'ai',d:String(e).slice(0,120)},502)}}
 const L=M[b&&b.m];if(!L||!Array.isArray(b.messages))return J({error:'m'},400);
 const ms=b.messages.slice(0,12).map(x=>({role:x.role==='system'?'system':x.role==='assistant'?'assistant':'user',content:String(x.content||'').slice(0,14000)}));
 const q=ms.length?N(ms[ms.length-1].content):'';if(F.test(q))return J({error:'fatwa'},409);
 const mx=Math.min(1400,Math.max(200,+b.max||700)),one=async n=>{const m=G[n],r=await env.AI.run(m[0],{messages:ms,max_tokens:mx,temperature:.4,...m[1]}),c=r.choices&&r.choices[0],text=String((c&&c.message&&c.message.content)||r.response||'').trim();
  if(!text||c&&c.finish_reason==='length')throw new Error('empty');
  if(/[\u0400-\u04FF\u3040-\u30FF\u3400-\u9FFF\uAC00-\uD7AF]/.test(text))throw new Error('mixed');
  return{text,by:n,u:r.usage&&r.usage.neurons}};
 const x=await new Promise(res=>{let i=0,live=0,done=0,tm;const e=[],next=()=>{if(done)return;clearTimeout(tm);if(i>=L.length){if(!live){done=1;res({error:'ai',d:e})}return}const n=L[i++];live++;one(n).then(v=>{if(!done){done=1;clearTimeout(tm);res(v)}}).catch(z=>{live--;e.push(n+' '+String(z).slice(0,80));next()});tm=setTimeout(next,3000)};next()});
 return J(x,x.error?502:200)
}};