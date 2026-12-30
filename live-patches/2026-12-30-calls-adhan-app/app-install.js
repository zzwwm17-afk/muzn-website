
/* تطبيق أندرويد: يرنّ عند المكالمة ويؤذّن كاملًا والجوال مقفل. المتصفح وحده لا يستطيع إلا صوت إشعار قصير */
var APPN={K:'mz_appn',F:'maeen-almuzn.apk',
 droid:function(){var u=navigator.userAgent;return /Android/i.test(u)||/Linux x86_64/.test(u)&&navigator.maxTouchPoints>1},
 on:function(){var y=0;try{y=localStorage.getItem(this.K)}catch(e){}return !!y&&this.droid()&&SLP.standalone()},
 mark:function(){if(/^android-app:\/\/com\.maeenalmuzn\.screen/.test(document.referrer||''))try{localStorage.setItem(this.K,'1')}catch(e){}},
 can:function(){return this.droid()&&!this.on()&&!window.__MZ_PREVIEW},
 get:function(){var a=el('a');a.href=this.F;a.download=this.F;a.style.display='none';document.body.appendChild(a);a.click();a.remove();toast('يُنزَّل التطبيق. افتح الملف من إشعار التنزيل.',5000)},
 lnk:function(d){var s=this;HQ.bt(d,'نسخ رابط ملف التطبيق','',function(){cpy(location.origin+'/'+s.F,'نُسخ رابط الملف. افتحه في أي متصفح لينزل.')})},
 open:function(){var s=this;sheet('تثبيت مَعين المزن',function(d,cl){d.appendChild(el('p','hs-p2','نزّله ملفًا (APK) وثبّته. يعمل على الأجهزة القديمة أيضًا، من أندرويد ٦، ويرنّ عند المكالمة ويؤذّن كاملًا والجوال مقفل. مجاني، وبحسابك نفسه.'));
  HQ.bt(d,'تنزيل ملف التطبيق','pr big',function(){s.get()});
  var o=el('ol','hs-ol');['افتح الملف من إشعار التنزيل أو من «التنزيلات»، واضغط «تثبيت».','إن منعك الجوال فوافق على السماح بالتثبيت من هذا المصدر. في الأجهزة القديمة: الإعدادات، ثم الأمان، ثم «مصادر غير معروفة».','احذف أيقونة مَعين القديمة إن كانت على شاشتك، ثم افتح التطبيق ووافق على الإشعارات.'].forEach(function(x){o.appendChild(el('li',null,x))});d.appendChild(o);
  s.lnk(d);if(!SLP.standalone())HQ.bt(d,'إضافة أيقونة فقط، دون تنزيل ملف','',function(){cl();setTimeout(function(){INS.easy()},40)})})},
 card:function(){var c=el('section','st-in'),i=el('span','st-ic');i.innerHTML=ic2('dwn');c.appendChild(i);var t=el('span','td-t');t.appendChild(el('b',null,'الرنين والأذان والجوال مقفل'));t.appendChild(el('small',null,'بتطبيق مَعين لأندرويد، مجانًا.'));c.appendChild(t);var b=el('button',null,'تنزيل');b.type='button';b.onclick=function(){APPN.open()};c.appendChild(b);return c}};
APPN.mark();
NB.sets=(function(o){return function(){var r=o.apply(this,arguments);try{var v=$('setview'),q=v.querySelector('.st-in'),f=q||v.querySelector('.st-s');if(APPN.can()&&f&&!v.querySelector('.st-app')){var c=APPN.card();c.classList.add('st-app');f.parentNode.insertBefore(c,f);if(q)q.remove()}}catch(e){}return r}})(NB.sets);
NT.draw=(function(o){return function(p){var r=o.apply(this,arguments);try{if(NT.cfg().at===2){var w=[].filter.call(p.querySelectorAll('.nt-w'),function(x){return /يشتغل وحده والشاشة مقفلة/.test(x.textContent)})[0];if(w){if(APPN.on())w.remove();else if(APPN.can()){var n=el('button','nt-w');n.type='button';var g=el('span');g.appendChild(el('b',null,'الأذان والموقع مغلق'));g.appendChild(el('small',null,'يحتاج تطبيق مَعين. اضغط لتنزيله.'));n.appendChild(g);n.onclick=function(){APPN.open()};w.parentNode.insertBefore(n,w.nextSibling)}}}}catch(e){}return r}})(NT.draw);
/* داخل التطبيق: الأذان والرنين من التطبيق حين يكون الموقع في الخلفية، فلا يُسمع الصوت مرتين */
KA.want=(function(o){return function(){return !APPN.on()&&o.apply(this,arguments)}})(KA.want);
NT.show=(function(o){return function(e){if(document.hidden&&APPN.on()&&SLP.on())return;return o.apply(this,arguments)}})(NT.show);
RNG.play=(function(o){return function(k){if(k===2&&document.hidden&&APPN.on()&&SLP.on()){this.k=2;return}return o.apply(this,arguments)}})(RNG.play);
document.addEventListener('visibilitychange',function(){if(document.hidden)return;if(RNG.k===2&&CL.c&&!CL.c.out&&!CL.c.st&&APPN.on())RNG.play(2);try{navigator.serviceWorker.ready.then(function(r){return r.getNotifications()}).then(function(N){N.forEach(function(n){if(/^mzn-(call$|g\.|cv)/.test(n.tag||''))n.close()})}).catch(function(){})}catch(e){}});
INS.go=(function(o){return function(){if(APPN.can()&&!SLP.standalone()&&!this.wv()){var B=$('insB');if(B)B.remove();APPN.open();return Promise.resolve()}return o.apply(this,arguments)}})(INS.go);
RNG.clr=(function(o){return function(){try{navigator.serviceWorker.getRegistration().then(function(r){return r?r.getNotifications({tag:'mzn-cv'}):[]}).then(function(L){L.forEach(function(n){n.close()})}).catch(function(){})}catch(e){}return o.apply(this,arguments)}})(RNG.clr);
/* من لا يظهر له «تثبيت» في متصفحه ينزّل الملف */
INS.can=(function(o){return function(){return APPN.can()||o.apply(this,arguments)}})(INS.can);
INS.list=(function(o){return function(){var r=o.apply(this,arguments);if(!SLP.ios()&&!SLP.standalone()){var d=document.querySelector('#hsx .hs-b');if(d){d.appendChild(el('p','hs-p2','لا يظهر لك خيار التثبيت؟ نزّل ملف التطبيق (APK) لأندرويد وثبّته مباشرة.'));HQ.bt(d,'تنزيل ملف التطبيق','pr',function(){APPN.get()});APPN.lnk(d)}}return r}})(INS.list);
INS.easy=(function(o){return function(){var w=this.wv()&&APPN.droid()&&!this.ev,r=o.apply(this,arguments);if(w){var d=document.querySelector('#hsx .hs-b');if(d)APPN.lnk(d)}return r}})(INS.easy);
window.__MZ.APPN=APPN;
