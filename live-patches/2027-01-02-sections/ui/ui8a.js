// ===== الدروس وحدها، والدورات وحدها =====
(function(){
var LS=/^[mnobfgr]$/,KN={l:['lessons','الدروس'],c:['courses','الدورات']},TB={l:0,c:0},QQ={l:'',c:''};
function kd(c){return LS.test(c.src||'')||c.sh?'l':'c'}
function of(k){return CRS.L().filter(function(c){return kd(c)===k})}
function sum(A){var n=0;A.forEach(function(c){n+=c.v.length});return n}
function sr(n){return n===1?'سلسلة واحدة':n===2?'سلسلتان':ar(n)+(n<11?' سلاسل':' سلسلة')}
function cnt(k,A){return k==='l'?sr(A.length):CRS.nc(A.length)}
function row(l,o){var b=el('button','lc-r'),i=el('span','lc-i'),t=el('span','lc-t');b.type='button';if(o.c)b.style.setProperty('--lc',o.c);if(o.ic)i.innerHTML=RW.svg(o.ic);else i.textContent=o.a;b.appendChild(i);t.appendChild(el('b',null,o.t));if(o.s)t.appendChild(el('small',null,o.s));b.appendChild(t);b.appendChild(el('span','hm-chev','‹'));b.onclick=o.f;l.appendChild(b);return b}
function go(h){return function(){location.hash=h}}
var WHO=[['m','المسجد الحرام','ح','#1F6E8C'],['n','المسجد النبوي','ن','#2B7A5F'],['b','الشيخ عبد العزيز بن باز','ب','#8A5A2B'],['o','الشيخ محمد بن عثيمين','ع','#3286C7'],['f','الشيخ صالح الفوزان','ف','#6D79C4'],['g','الشيخ جمال بن سعيد','ج','#0E9390'],['r','الشيخ راشد الحليبة','ر','#B56184']],
 PRG=[['z','أكاديمية زاد','ز','#3286C7','أربعة مستويات بالترتيب'],['q','شرح متون طالب العلم','ق','#1F6E8C','الشيخ د. عبد المحسن القاسم'],['j','المتون العلمية بنجران','م','#8A5A2B','حفظ المتون وشرحها'],['u','معهد ابن عثيمين','ع','#2B7A5F','دورات المعهد']];
var FI={'العقيدة':'star','التفسير':'book','الحديث':'cap2'};
function find(k,q){var W=SRX.nn(q).split(/\s+/).filter(Boolean);return of(k).filter(function(c){var t=SRX.nn(c.t+' '+c.f+' '+(c.s||'')+' '+(c.d||'')+(c.src?' '+CRSS[c.src].n:''));return W.every(function(x){return t.indexOf(x)>=0||x.length>3&&x.slice(0,2)==='ال'&&t.indexOf(x.slice(2))>=0})})}
function last(k){var l=CRS.last();return l&&kd(l.c)===k?l:null}
function hub(v,k){var s=RW,L=of(k),o=CRS.d(),z=KN[k];
 s.head(v,z[1],k==='l'?'دروس العلماء من قنواتهم المعتمدة.':'دورات مرتبة من أولها إلى آخرها.');
 var ls=last(k);if(ls){var b=el('button','rw-cn1'),t=el('span');b.type='button';b.innerHTML=s.svg('play');t.appendChild(el('small',null,ME.t('أكمل من حيث وقفت','أكملي من حيث وقفتِ')));t.appendChild(el('b',null,ls.c.t+'، '+CRS.nm(ls.c,ls.i)));b.appendChild(t);b.onclick=go('courses/'+ls.c.k+'/'+(ls.i+1));v.appendChild(b)}
 var sf=el('label','rw-sf'),i=el('input'),R=el('div'),H=el('div');sf.innerHTML=s.svg('srch');i.type='search';i.placeholder=k==='l'?'ابحث عن درس أو شيخ':'ابحث عن دورة أو متن';i.setAttribute('aria-label',i.placeholder);i.value=QQ[k];sf.appendChild(i);v.appendChild(sf);v.appendChild(R);v.appendChild(H);
 function sq(){QQ[k]=i.value;R.innerHTML='';var q=i.value.trim();H.hidden=!!q;if(!q)return;var A=find(k,q),n=k==='l'?'c':'l',B=find(n,q);if(A.length)CRS.list(R,A.slice(0,60),o,1);if(B.length){R.appendChild(el('h3','rw-g','في '+KN[n][1]));CRS.list(R,B.slice(0,20),o,1)}if(!A.length&&!B.length){R.appendChild(el('p','rw-e','لا شيء بهذا الاسم.'));s.bt(R,'اطلب إضافته','',function(){BKR.ask('c',q)})}}
 i.oninput=sq;
 var tb=el('div','lc-tb'),BD=el('div'),T=[k==='l'?'المشايخ':'البرامج','العلوم','إنجازي'];tb.setAttribute('role','tablist');
 T.forEach(function(x,n){var b=el('button',null,x);b.type='button';b.setAttribute('role','tab');b.onclick=function(){TB[k]=n;dr()};tb.appendChild(b)});H.appendChild(tb);H.appendChild(BD);
 function dr(){[].forEach.call(tb.children,function(b,n){b.setAttribute('aria-selected',String(n===TB[k]))});BD.innerHTML='';var l=el('div','lc-l');
  if(TB[k]===0){(k==='l'?WHO:PRG).forEach(function(x){var A=L.filter(function(c){return c.src===x[0]||x[0]==='q'&&!c.src&&CRS.B.indexOf(c)>=0});if(!A.length)return;row(l,{a:x[2],c:x[3],t:x[1],s:x[4]||CRS.nl(sum(A))+' في '+cnt(k,A),f:go(x[0]==='z'?'courses/zad':'courses/src/'+x[0])})});
   var X=L.filter(function(c){return !CRSS[c.src||'q']||!c.src&&CRS.B.indexOf(c)<0});if(X.length)row(l,{ic:'cap',t:'أضافتها إدارة الموقع',s:cnt(k,X),f:go(z[0]+'/adm')});BD.appendChild(l);
   if(k==='c'){var d=el('details','lc-d'),w=el('div','rw-ac');d.appendChild(el('summary',null,'الشهادات الرسمية'));d.appendChild(el('p',null,'التسجيل والاختبار والشهادة في موقع كل جهة، لا في هذا الموقع.'));[['برنامج المتون',CRSS.q.w],['أكاديمية زاد',CRSS.z.w]].forEach(function(x){s.bt(w,x[0],'',function(){window.open(x[1],'_blank','noopener')})});d.appendChild(w);BD.appendChild(d)}
   s.bt(BD,k==='l'?'اطلب إضافة درس':'اطلب إضافة دورة','cr-rq',function(){BKR.ask('c')})}
  else if(TB[k]===1){CRS.fs(L).forEach(function(f,n){var A=L.filter(function(c){return c.f===f});row(l,{a:f.replace(/^ال/,'').charAt(0),c:['#3286C7','#0E9390','#8A5A2B','#2B7A5F','#6D79C4','#B56184'][n%6],t:f,s:cnt(k,A)+'، '+CRS.nl(sum(A)),f:go(z[0]+'/in/'+(n+1))})});BD.appendChild(l)}
  else{var on=L.filter(function(c){var n=CRS.dn(c,o);return n&&n<c.v.length}),dn=L.filter(function(c){return CRS.dn(c,o)===c.v.length});
   if(!on.length&&!dn.length)BD.appendChild(el('p','rw-e',k==='l'?'لم تبدأ درسًا بعد. اختر شيخًا أو علمًا، ويظهر تقدمك هنا.':'لم تبدأ دورة بعد. اختر برنامجًا، ويظهر تقدمك هنا.'));
   if(on.length){BD.appendChild(el('h3','rw-g','بدأتها'));CRS.list(BD,on,o)}if(dn.length){BD.appendChild(el('h3','rw-g','أتممتها'));CRS.list(BD,dn,o)}
   s.bt(BD,'تقدمي اليومي والمحفوظ والملاحظات','cr-rq',go('courses/me'))}}
 dr();sq()}
function sci(v,k,p){var L=of(k),o=CRS.d(),F=CRS.fs(L),f=p[1]==='adm'?'':F[p[2]-1],z=KN[k],s=RW;if(p[1]!=='adm'&&!f){location.replace('#'+z[0]);return}
 var A=p[1]==='adm'?L.filter(function(c){return !CRSS[c.src||'q']||!c.src&&CRS.B.indexOf(c)<0}):L.filter(function(c){return c.f===f}),S=[],cur=p[3]||'',w=el('div');A.forEach(function(c){var q=c.src||'';if(S.indexOf(q)<0)S.push(q)});
 s.head(v,f||'أضافتها إدارة الموقع',cnt(k,A),z[1],go(z[0]));if(f&&S.length>1&&A.length>6)s.chips(v,[['','الكل']].concat(S.map(function(q){return[q||'-',q?CRSS[q].c:'أخرى']})),cur,function(q){location.replace('#'+z[0]+'/in/'+p[2]+(q?'/'+q:''))},'الشارح');v.appendChild(w);CRS.list(w,A.filter(function(c){return!cur||(c.src||'-')===cur}),o)}
function bk(v,k){var h=v.querySelector('.rw-bk');if(!h)return;var x=h.querySelector('span');if(x)x.textContent=KN[k][1];h.onclick=go(KN[k][0])}
RW.P.lessons=function(v,p){if(p[1]==='in'||p[1]==='adm')return sci(v,'l',p);return hub(v,'l')};
RW.P.courses=(function(old){return function(v,p){if(!p[1])return hub(v,'c');if(p[1]==='in'||p[1]==='adm')return sci(v,'c',p);var r=old.apply(this,arguments);
 try{if(p[1]==='src')bk(v,LS.test(p[2])?'l':'c');else if(p[1]==='me')bk(v,'l');else if(p[1]==='zad')bk(v,'c');else if(!p[2]||!/^\d/.test(p[2])&&p[2]!=='q'){var c=CRS.one(p[1]);if(c&&!/^zl/.test(c.k)){var k=kd(c);bk(v,k);if(c.src&&CRSS[c.src]){var h=v.querySelector('.rw-bk');h.querySelector('span').textContent=CRSS[c.src].c;h.onclick=go('courses/src/'+c.src)}}}}catch(e){}return r}})(RW.P.courses);

// ===== الأغلفة: صورة غلاف الكتاب نفسه، ومن لا غلاف له يُرسم اسمه =====
var CVM={},CVS={'القرآن والتجويد':1,'التفسير':2,'العقيدة':3,'الحديث':4,'الفقه':5,'السيرة':6,'اللغة العربية':7,'الآداب والتزكية':8};
function cvm(n){return CVM[n]||(CVM[n]=import(new URL('tl/bk2/'+n+'.js',location.href).href).then(function(m){return m.default}).catch(function(){delete CVM[n];return{}}))}
var IO=window.IntersectionObserver?new IntersectionObserver(function(E){E.forEach(function(e){if(e.isIntersecting){IO.unobserve(e.target);e.target._ld&&e.target._ld()}})},{rootMargin:'300px'}):null;
function cover(b){var c=el('span','bc-c bc-'+(CVS[b.c]||9)),t=el('span','bc-n');t.appendChild(el('b',null,b.t));t.appendChild(el('i',null,(b.a||'').replace(/^(الشيخ|الإمام) (أ\. |د\. )*/,'')));c.appendChild(t);function img(u){var m=el('img');m.alt='';m.decoding='async';m.onload=function(){c.classList.add('ok')};m.onerror=function(){m.remove()};m.src=u;c.appendChild(m)}
 c._ld=function(){if(b.cv)return img(b.cv);var n=CVS[b.c];if(n)cvm(n).then(function(C){if(C[b.k])img('data:image/webp;base64,'+C[b.k])})};if(IO)IO.observe(c);else c._ld();return c}
BKL.cover=cover;
var row0=BKL.row;
BKL.row=function(l,b){if(l.dataset&&l.dataset.gr==='0')return row0.apply(this,arguments);var r=el('button','bc-b'),z=el('small',null,b.f?['يُقرأ هنا',b.n?MPH.pn(b.n):''].filter(Boolean).join('، '):'في موقعه');l.classList.add('bc-g');r.type='button';r.setAttribute('aria-label',b.t+(b.a?'، '+b.a:''));r.appendChild(cover(b));r.appendChild(el('b',null,b.t));r.appendChild(z);r.onclick=function(){BKL.go(b,z)};l.appendChild(r)};

// ===== الفتاوى: نص الفتوى ومصدرها كما نُشرا =====
var FWP={q:'',r:null,b:0},FWX=['ما حكم قراءة القرآن للحائض؟','نسيت التشهد الأول، ماذا أفعل؟','كم نصاب زكاة الذهب؟','ما علاج الوسواس في الوضوء؟'];
var FWL=[['الرئاسة العامة للبحوث العلمية والإفتاء','اللجنة الدائمة وهيئة كبار العلماء','https://www.alifta.gov.sa/'],['د. هيا بنت سلمان الصباح','فتاوى وأسئلة النساء','https://drhayaalsabah.com/'],['الشيخ عبد العزيز بن باز','الموقع الرسمي','https://binbaz.org.sa/'],['الشيخ محمد بن عثيمين','الموقع الرسمي','https://binothaimeen.net/'],['الشيخ صالح الفوزان','الموقع الرسمي','https://www.alfawzan.af.org.sa/']];
function cp(t){try{navigator.clipboard.writeText(t).then(function(){toast('نُسخ')},function(){toast('تعذّر النسخ')})}catch(e){toast('تعذّر النسخ')}}
function ftx(f){return f.t+'\n'+f.n+':\n'+f.a+(f.m?' …':'')+'\nالمصدر: '+f.u}
function card(f){var c=el('article','fw-c'),h=el('div','fw-h');h.appendChild(el('b',null,f.n));h.appendChild(el('small',null,f.t));c.appendChild(h);
 if(f.q&&f.q.length>8){var d=el('details','fw-q');d.appendChild(el('summary',null,'سؤال الفتوى'));d.appendChild(el('p',null,f.q));c.appendChild(d)}
 var a=el('p','fw-a',f.a+(f.m?' …':''));c.appendChild(a);if(f.f&&f.m){var m=el('button','fw-m','النص كاملًا');m.type='button';m.onclick=function(){var x=m._o=!m._o;a.textContent=x?f.f:f.a+' …';m.textContent=x?'اختصر':'النص كاملًا'};c.appendChild(m)}
 if(f.yt)c.appendChild(el('small','fw-n','تفريغ لكلام مسموع، وقد يقع في كتابته خطأ. استمع للأصل من المصدر.'));
 var r=el('div','fw-r'),s=el('a','fw-s','المصدر');s.href=/^https:\/\//.test(f.u)?f.u:'https://www.alifta.gov.sa/';s.target='_blank';s.rel='noopener noreferrer';r.appendChild(s);
 [['نسخ',function(){cp(ftx(f))}],['مشاركة',function(){if(navigator.share)navigator.share({text:ftx(f)}).catch(function(){});else cp(ftx(f))}]].forEach(function(x){var b=el('button',null,x[0]);b.type='button';b.onclick=x[1];r.appendChild(b)});c.appendChild(r);return c}
function box(L){var w=el('div','fw-w');L.forEach(function(f){if(f&&f.a&&f.u)w.appendChild(card(f))});return w}
window.__mzFw={box:box,tx:function(L){return L.map(ftx).join('\n\n')}};
function gid(){var k='mz_gd_id',v='';try{v=localStorage.getItem(k)||'';if(!v&&crypto.randomUUID)localStorage.setItem(k,v=crypto.randomUUID())}catch(e){}return v}
RW.P.fatwa=function(v){var s=RW;s.head(v,'الفتاوى','اكتب سؤالك، ونبحث في فتاوى كبار العلماء ونعرض نص الفتوى ومصدرها.');
 var F=el('form','fw-f'),i=el('textarea'),b=el('button','fw-go','ابحث'),O=el('div'),E=el('div');i.rows=2;i.maxLength=380;i.placeholder='مثال: ما حكم الضحك في الصلاة؟';i.setAttribute('aria-label','سؤالك');i.value=FWP.q;i.oninput=function(){FWP.q=i.value};b.type='submit';F.appendChild(i);F.appendChild(b);v.appendChild(F);v.appendChild(O);O.setAttribute('aria-live','polite');v.appendChild(E);
 i.onkeydown=function(e){if(e.key==='Enter'&&!e.shiftKey){e.preventDefault();run()}};F.onsubmit=function(e){e.preventDefault();run()};
 function show(){O.innerHTML='';E.hidden=!!(FWP.b||FWP.r);b.disabled=!!FWP.b;if(FWP.b){var p=el('p','rw-s fw-ld','نبحث في فتاوى العلماء ونقرأ نصوصها، لحظات…');O.appendChild(p);return}var r=FWP.r;if(!r)return;
  if(r.e){O.appendChild(el('p','rw-e',r.e));return}
  if(r.fw&&r.fw.length){O.appendChild(box(r.fw));O.appendChild(el('p','fw-nt','هذه نصوص الفتاوى كما نُشرت. وإن كان في حالتك تفصيل، أو كانت في طلاق أو خصومة أو ميراث، فاسأل المفتي مباشرة.'))}
  else{O.appendChild(el('p','rw-e',r.text));(r.src||[]).forEach(function(x){if(!x||!/^https:\/\//.test(x.u))return;var a=el('a','fw-lk',x.n);a.href=x.u;a.target='_blank';a.rel='noopener noreferrer';O.appendChild(a)})}
  s.bt(O,'سؤال آخر','cr-rq',function(){FWP.r=null;FWP.q=i.value='';show();i.focus()})}
 function run(){var q=i.value.trim();if(FWP.b)return;if(q.length<4){i.focus();return}FWP.b=1;FWP.r=null;show();var g=Cloud.cfg(),ab=new AbortController(),tm=setTimeout(function(){ab.abort()},50000);
  fetch(window.__MZ_GD||g.url+'/functions/v1/mzn-guide',{method:'POST',signal:ab.signal,headers:{'content-type':'application/json',apikey:g.key},body:JSON.stringify({q:q,fw:1,i:gid()})}).then(function(r){return r.json()}).then(function(j){if(!j||!j.text){FWP.r={e:j&&j.error==='limit'?'انتهى حد اليوم من الأسئلة. يعود غدًا بإذن الله، والمواقع الرسمية في الأسفل متاحة دائمًا.':'تعذر البحث الآن. أعد المحاولة بعد قليل.'};return}FWP.r=j}).catch(function(){FWP.r={e:'تعذر الاتصال. تحقق من الإنترنت ثم أعد المحاولة.'}}).then(function(){clearTimeout(tm);FWP.b=0;if(O.isConnected)show()})}
 E.appendChild(el('h3','rw-g','أمثلة'));var x=el('div','fw-x');FWX.forEach(function(q){var c=el('button',null,q);c.type='button';c.onclick=function(){i.value=FWP.q=q;run()};x.appendChild(c)});E.appendChild(x);
 v.appendChild(el('h3','rw-g','المواقع الرسمية'));var l=el('div','lc-l');FWL.forEach(function(x){row(l,{ic:'cap2',t:x[0],s:x[1],f:function(){window.open(x[2],'_blank','noopener')}})});v.appendChild(l);show()};
if(/^#(lessons|fatwa|courses|books)/.test(location.hash))setTimeout(function(){try{RW.re()}catch(e){}},0);
})();
