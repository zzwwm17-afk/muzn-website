import fs from 'fs';import path from 'path';import {createHash} from 'crypto';
const O='https://maeen-almuzn.vercel.app/',D=JSON.parse(fs.readFileSync('patch.json','utf8')),H=b=>createHash('sha256').update(b).digest('hex');
const g=async u=>{const r=await fetch(u,{cache:'no-store'});if(!r.ok)throw new Error(r.status+' '+u);return Buffer.from(await r.arrayBuffer())};
const ap=(b,P)=>{if(H(b)!==P.base)throw new Error('base '+H(b));let s=b.toString('utf8');for(const [a,c] of P.r){if(s.split(a).length!==2)throw new Error('count '+a.slice(0,60));s=s.replace(a,()=>c)}return s};
const inl=s=>[...new Set([...s.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m=>"'sha256-"+createHash('sha256').update(m[1]).digest('base64')+"'"))].join(' ');
// ملفات هذا التعديل بجوار السكربت، والباقي يُجلب من الموقع الحي وتُطابَق بصمته
const L={'robots.txt':'robots.txt'};
for(const l of fs.readFileSync('sums.txt','utf8').trim().split('\n')){const h=l.slice(0,64),n=l.slice(66),f='public/'+n;
 const N=D[n]&&D[n].n!=null;let b=N?Buffer.from(D[n].n):L[n]?fs.readFileSync(L[n]):await g(n==='index.html'?O+'?b='+Date.now():O+n);
 if(D[n]&&!N){const x=n==='index.html',o=x?inl(b.toString('utf8')):'';let s=ap(b,D[n]);if(x){if(s.split(o).length!==2)throw new Error('csp');s=s.replace(o,()=>inl(s))}b=Buffer.from(s)}
 if(H(b)!==h)throw new Error('changed: '+n+' '+H(b));
 fs.mkdirSync(path.dirname(f),{recursive:true});fs.writeFileSync(f,b);console.log('ok',n,b.length)}
