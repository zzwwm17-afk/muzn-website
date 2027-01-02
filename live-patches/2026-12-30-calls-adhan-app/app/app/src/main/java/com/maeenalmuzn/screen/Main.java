package com.maeenalmuzn.screen;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.drawable.GradientDrawable;
import android.media.projection.MediaProjectionConfig;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

/** يشرح ما سيظهر، ثم يطلب إذن أندرويد الرسمي. لا يبدأ شيء دون ضغط المستخدم. */
public class Main extends Activity {
  private String token; private int port;

  @Override protected void onCreate(Bundle b) { super.onCreate(b); read(getIntent()); }
  @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); read(i); }

  private void read(Intent i) {
    token = null; port = 0;
    Uri u = i == null ? null : i.getData();
    if (u != null && "maeenscreen".equals(u.getScheme()) && u.isHierarchical()) {
      String t = u.getQueryParameter("t"), p = u.getQueryParameter("p");
      if (t != null && t.matches("[0-9a-f]{32}") && p != null && p.matches("[2-5][0-9]{4}")) { token = t; port = Integer.parseInt(p); }
    }
    ui();
  }

  private TextView text(String s, int sp, int color) {
    TextView v = new TextView(this); v.setText(s); v.setTextSize(sp); v.setTextColor(color); v.setLineSpacing(0, 1.3f);
    v.setTextDirection(View.TEXT_DIRECTION_RTL); v.setPadding(0, dp(8), 0, dp(8)); return v;
  }
  private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }

  private void ui() {
    LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setGravity(Gravity.CENTER_VERTICAL);
    l.setLayoutDirection(View.LAYOUT_DIRECTION_RTL); l.setPadding(dp(26), dp(26), dp(26), dp(26));
    if (token == null) {
      l.addView(text("شاشة مَعين", 24, 0xFF174058));
      l.addView(text("التطبيق جاهز. لعرض شاشتك: افتح مكالمة في موقع مَعين المزن، ثم «عرض»، ثم «شاشتي».", 17, 0xFF37474F));
      setContentView(l); return;
    }
    l.addView(text("عرض شاشتك في المكالمة", 24, 0xFF174058));
    l.addView(text("سيرى المشاركون كل ما يظهر على جوالك، ومنه الإشعارات والرسائل. أغلق ما لا تريد أن يُرى قبل البدء.", 17, 0xFF37474F));
    l.addView(text("صوت الجوال لا يُنقل. توقف العرض من الإشعار أو من المكالمة متى شئت.", 15, 0xFF607D8B));
    Button go = new Button(this); go.setText("ابدأ العرض"); go.setTextSize(18); go.setTextColor(0xFFFFFFFF); go.setAllCaps(false);
    GradientDrawable g = new GradientDrawable(); g.setColor(0xFF174058); g.setCornerRadius(dp(14)); go.setBackground(g);
    LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, dp(54)); p.topMargin = dp(18); l.addView(go, p);
    Button no = new Button(this); no.setText("إلغاء"); no.setTextSize(16); no.setTextColor(0xFF174058); no.setBackgroundColor(0); no.setAllCaps(false);
    l.addView(no, new LinearLayout.LayoutParams(-1, dp(50)));
    no.setOnClickListener(v -> finish());
    go.setOnClickListener(v -> {
      if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
        requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1);
      else ask();
    });
    setContentView(l);
  }

  @Override public void onRequestPermissionsResult(int r, String[] p, int[] g) { if (token != null) ask(); }

  private void ask() {
    MediaProjectionManager m = (MediaProjectionManager) getSystemService(MEDIA_PROJECTION_SERVICE);
    // أندرويد 14 فأحدث يسأل «تطبيق واحد أم الشاشة»؛ نطلب الشاشة كاملة مباشرة حتى لا يتوقف العرض عند الانتقال بين التطبيقات
    startActivityForResult(Build.VERSION.SDK_INT >= 34 ? m.createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay()) : m.createScreenCaptureIntent(), 7);
  }

  @Override protected void onActivityResult(int q, int r, Intent d) {
    super.onActivityResult(q, r, d);
    if (q != 7 || r != RESULT_OK || d == null || token == null) return;
    Intent c = new Intent(this, Cast.class).putExtra("r", r).putExtra("d", d).putExtra("t", token).putExtra("p", port);
    if (Build.VERSION.SDK_INT >= 26) startForegroundService(c); else startService(c);
    token = null; finish(); // يعود إلى صفحة المكالمة
  }
}
