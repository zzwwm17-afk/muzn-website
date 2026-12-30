package com.maeenalmuzn.screen;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationManager;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;

/** أول تشغيل: يطلب ما يلزم للرنين والأذان والجوال مقفل، ثم يفتح الموقع. بعدها يفتح الموقع مباشرة. */
public class Start extends Activity {
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b); Adhan.fetch(this, Adhan.DEFAULT);
    if (getPreferences(0).getBoolean("ok", false) || notif() && full()) { go(); return; }
    LinearLayout l = Ui.column(this, Gravity.CENTER_VERTICAL);
    l.addView(Ui.text(this, "مَعين المزن", 30, 0xFFFFFFFF, false));
    l.addView(Ui.text(this, "ليرنّ جوالك عند المكالمة ويؤذّن عند دخول الوقت وهو مقفل، يحتاج التطبيق إلى إذن الإشعارات وإظهار شاشة الرد فوق القفل.", 18, 0xFFE3EDF2, false));
    Button ok = Ui.button(this, "السماح والمتابعة", 0xFFFFFFFF, 0xFF174058); LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, Ui.dp(this, 56)); p.topMargin = Ui.dp(this, 22); l.addView(ok, p);
    Button no = Ui.button(this, "لاحقًا", 0, 0xFFE3EDF2); l.addView(no, new LinearLayout.LayoutParams(-1, Ui.dp(this, 52)));
    ok.setOnClickListener(v -> { if (Build.VERSION.SDK_INT >= 33 && !notif()) requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1); else next(); });
    no.setOnClickListener(v -> done());
    setContentView(l);
  }
  private NotificationManager nm() { return getSystemService(NotificationManager.class); }
  private boolean notif() { return Build.VERSION.SDK_INT >= 33 ? checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED : Build.VERSION.SDK_INT < 24 || nm().areNotificationsEnabled(); }
  private boolean full() { return Build.VERSION.SDK_INT < 34 || nm().canUseFullScreenIntent(); }
  @Override public void onRequestPermissionsResult(int r, String[] p, int[] g) { super.onRequestPermissionsResult(r, p, g); next(); }
  private void next() {
    if (Build.VERSION.SDK_INT >= 34 && !full()) try { startActivityForResult(new Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:" + getPackageName())), 2); return; } catch (Exception e) { /* لا توجد هذه الصفحة في هذا الجوال */ }
    done();
  }
  @Override protected void onActivityResult(int q, int r, Intent d) { super.onActivityResult(q, r, d); if (q == 2) done(); }
  private void done() { getPreferences(0).edit().putBoolean("ok", true).apply(); go(); }
  private void go() { startActivity(new Intent(this, Site.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); finish(); }
}
