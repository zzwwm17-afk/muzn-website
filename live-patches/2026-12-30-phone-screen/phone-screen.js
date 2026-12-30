/* عرض شاشة الجوال (أندرويد): متصفحات أندرويد لا تلتقط الشاشة، فيلتقطها تطبيق «شاشة مَعين» بإذن النظام ويسلّمها لهذه الصفحة على الجوال نفسه */
var PHS={
 is:function(){return /Android/i.test(navigator.userAgent)},
 open:function(x){var s=this,ok=0;try{ok=localStorage.getItem('mz_phs')}catch(e){}if(ok){s.go(x);return}s.sh(x)},
 sh:function(x){var s=this;sheet('عرض شاشة الجوال',function(d,cl){d.appendChild(el('p','hs-p2','متصفحات أندرويد لا تسمح للمواقع بعرض الشاشة، فيتولى ذلك تطبيق صغير مجاني من مَعين. ثبّته مرة واحدة.'));
  shRow(d,'dwn','١. تنزيل التطبيق','افتح الملف بعد تنزيله واضغط «تثبيت». إن سألك الجوال فاسمح بالتثبيت من المتصفح.',function(){var a=el('a');a.href='maeen-screen.apk';a.download='maeen-screen.apk';a.style.display='none';document.body.appendChild(a);a.click();a.remove();toast('يُنزَّل التطبيق. ثبّته ثم عُد إلى المكالمة.',5000)});
  shRow(d,'scr','٢. ابدأ العرض','وإن سألك المتصفح عن الاتصال بتطبيقات الجهاز فاختر «سماح».',function(){cl();s.go(x)});
  d.appendChild(el('p','hs-p2','يرى المشاركون كل ما يظهر على جوالك، ومنه الإشعارات. وصوت الجوال لا يُنقل.'))})},
 bad:function(){var q=navigator.permissions&&navigator.permissions.query;if(!q)return Promise.resolve(0);var t=function(n){return navigator.permissions.query({name:n}).then(function(r){return r.state==='denied'})};return t('loopback-network').catch(function(){return t('local-network-access')}).catch(function(){return 0})},
 go:function(x){var s=this;if(SHW.C()!==x)return;if(s.k)s.k.end();var a=new Uint8Array(20),t='',k=s.k={x:x,hid:0,at:Date.now(),off:0};crypto.getRandomValues(a);for(var i=0;i<16;i++)t+=('0'+a[i].toString(16)).slice(-2);k.p=20000+((a[16]<<8|a[17])%39999);k.u='ws://127.0.0.1:'+k.p+'/'+t;
  k.end=function(){if(k.off)return;k.off=1;clearTimeout(k.t);document.removeEventListener('visibilitychange',vis);if(k.w)try{k.w.close()}catch(e){}if(s.k===k)s.k=null};
  function vis(){if(document.hidden)k.hid=1;else if(k.hid&&!k.b){k.b=Date.now();clearTimeout(k.t);k.t=setTimeout(function(){s.con(k)},350)}}
  document.addEventListener('visibilitychange',vis);k.t=setTimeout(function(){if(k.hid||k.off)return;k.end();try{localStorage.removeItem('mz_phs')}catch(e){}toast('لم يُفتح التطبيق. ثبّته أولًا.',4000);s.sh(x)},4000);
  location.href='intent://share?t='+t+'&p='+k.p+'#Intent;scheme=maeenscreen;end'},
 con:function(k){var s=this,w;if(k.off||SHW.C()!==k.x){k.end();return}k.n=(k.n||0)+1;
  function no(){if(k.off)return;s.bad().then(function(b){if(k.off)return;if(b){k.end();toast('المتصفح يمنع الاتصال بالتطبيق. من القفل بجانب عنوان الموقع اسمح بالوصول إلى «التطبيقات على الجهاز»، ثم أعد المحاولة.',8000);return}if(k.n<30)k.t=setTimeout(function(){s.con(k)},700);else{k.end();toast('لم يبدأ العرض. أعد المحاولة ووافق على عرض الشاشة.',4500)}})}
  try{w=k.w=new WebSocket(k.u)}catch(e){no();return}var c=document.createElement('canvas'),z=c.getContext('2d',{willReadFrequently:true}),m=null,f=null,up=0,S={cv:c,ph:1,nx:function(d,g){f=g;if(m)m.to=1;try{w.send('n'+Math.min(2000,d))}catch(e){}}};
  w.binaryType='arraybuffer';w.onopen=function(){up=1;w.send('n60')};
  w.onclose=function(){if(!up){no();return}k.end();if(m&&SHW.me===m)SHW.stop()};
  w.onmessage=function(e){if(k.off)return;function run(){if(f){var g=f;f=null;g()}else if(!m)w.send('n200')}
   if(typeof e.data==='string'){run();return}
   createImageBitmap(new Blob([e.data],{type:'image/jpeg'})).then(function(b){if(k.off)return;if(c.width!==b.width||c.height!==b.height){c.width=b.width;c.height=b.height}c.videoWidth=b.width;c.videoHeight=b.height;z.drawImage(b,0,0);if(b.close)b.close();
    if(!m){if(SHW.C()!==k.x){k.end();return}m={k:'s',ph:k};SHW.begin(m);try{localStorage.setItem('mz_phs','1')}catch(q){}toast('شاشة جوالك ظاهرة للجميع. افتح ما تريد عرضه.',5000);SHW.cast(k.x,S)}else run()}).catch(function(){if(f)run();else if(!k.off)w.send('n300')})}}};
SHW.stop=(function(o){return function(){var m=this.me,r=o.apply(this,arguments);if(m&&m.ph)m.ph.end();return r}})(SHW.stop);
SHW.clear=(function(o){return function(){if(PHS.k)PHS.k.end();return o.apply(this,arguments)}})(SHW.clear);
window.__MZ.PHS=PHS;
/* انتهت مدة الدخول أو أُلغيت من الخادم: خروج نظيف برسالة واضحة بدل أخطاء صامتة */
Cloud.token=(function(o){return function(){var s=this,a=s.st().ses;return o.apply(s,arguments).catch(function(e){if(a&&!s.st().ses)toast('انتهت مدة دخولك. سجّل الدخول من جديد، وبياناتك محفوظة.',6000);throw e})}})(Cloud.token);
/* المكالمات والبث بلا مدة محددة: يتجدد إذن الوصل أثناء المكالمة الطويلة، فإن تبدّلت الشبكة عادت وحدها */
setInterval(function(){var x=GC.c||CL.c;if(!x||!x.c)return;ICE.go().then(function(){var L=[x.pc,x.sub,x.pub];Object.keys(x.P||{}).forEach(function(i){L.push(x.P[i]&&x.P[i].pc)});L.forEach(function(p){if(p&&p.setConfiguration&&p.signalingState!=='closed')try{var c=p.getConfiguration();c.iceServers=CL.ICE;p.setConfiguration(c)}catch(e){}})})},6e5);
