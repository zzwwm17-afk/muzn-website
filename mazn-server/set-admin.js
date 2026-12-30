'use strict';
// تشغيل:  node set-admin.js
// يطلب الاسم والبريد ورمز التحقق، ثم يحفظ "بصمة" مشفّرة فقط (لا يُحفظ الرمز نفسه).
const fs = require('fs'), path = require('path'), crypto = require('crypto'), readline = require('readline');
const { derive } = require('./lib');
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, 'data');

function ask(q, hidden) {
  return new Promise(res => {
    const rl = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: true });
    if (hidden) {
      rl._writeToOutput = s => { if (s.includes(q)) rl.output.write(s); else rl.output.write(''); };
    }
    rl.question(q, a => { rl.close(); if (hidden) process.stdout.write('\n'); res(a); });
  });
}
(async () => {
  const name = process.env.ADMIN_NAME || await ask('الاسم: ');
  const email = process.env.ADMIN_EMAIL || await ask('البريد الإلكتروني: ');
  const code = process.env.ADMIN_CODE || await ask('رمز التحقق (يُفضّل 10 خانات فأكثر): ', true);
  if (!name.trim() || !email.trim() || !code.trim()) { console.error('يجب إدخال الحقول الثلاثة.'); process.exit(1); }
  if (nCodeLen(code) < 6) { console.error('رمز التحقق قصير جدًا.'); process.exit(1); }
  const salt = crypto.randomBytes(16).toString('hex');
  const hash = (await derive(name, email, code, salt)).toString('hex');
  fs.mkdirSync(DATA_DIR, { recursive: true });
  fs.writeFileSync(path.join(DATA_DIR, 'admin.json'), JSON.stringify({ salt, hash }), { mode: 0o600 });
  console.log('\n✓ تم حفظ بيانات الإدارة في ' + path.join(DATA_DIR, 'admin.json'));
  console.log('\nإن كانت الاستضافة لا تحفظ الملفات (مثل Render المجاني) فضعي هذين المتغيرين في إعدادات البيئة بدل الملف:');
  console.log('ADMIN_SALT=' + salt);
  console.log('ADMIN_HASH=' + hash);
})();
function nCodeLen(c) { return String(c).replace(/\s+/g, '').length; }
