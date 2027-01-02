'use strict';
const crypto = require('crypto');

// توحيد المدخلات حتى لا يفشل الدخول بسبب التشكيل أو الأرقام العربية أو حالة الأحرف
function nName(x) {
  return String(x).trim()
    .replace(/[\u064B-\u0652\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي')
    .toLowerCase().replace(/\s+/g, ' ');
}
function nCode(x) {
  return String(x)
    .replace(/[\u0660-\u0669]/g, c => String(c.charCodeAt(0) - 0x660))
    .replace(/[\u06F0-\u06F9]/g, c => String(c.charCodeAt(0) - 0x6F0))
    .replace(/\s+/g, '');
}
function combine(name, email, code) {
  return nName(name) + '\u0001' + String(email).trim().toLowerCase() + '\u0001' + nCode(code);
}
// scrypt: بطيء عمدًا لإبطاء أي تخمين، ويعمل خارج المسار الرئيسي فلا يتوقف الموقع أثناءه
function derive(name, email, code, saltHex) {
  return new Promise((ok, no) => crypto.scrypt(combine(name, email, code), Buffer.from(saltHex, 'hex'), 32, { N: 16384, r: 8, p: 1 }, (e, k) => e ? no(e) : ok(k)));
}
module.exports = { derive };
