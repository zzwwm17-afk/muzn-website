package com.maeenalmuzn.screen;

import android.app.Activity;
import android.app.ActivityOptions;
import android.app.KeyguardManager;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Intent;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.Space;

/** شاشة المكالمة الواردة فوق قفل الجوال: رد أو رفض. الرد يفتح القفل ثم المكالمة في الموقع. */
public class Call extends Activity {
  private static Call now; private String tag; private int id; private boolean done;
  private final Handler h = new Handler(Looper.getMainLooper());

  static void close(String t) { Call c = now; if (c != null && t != null && t.equals(c.tag)) c.runOnUiThread(() -> { if (!c.done) c.finishAndRemoveTask(); }); }

  @Override protected void onCreate(Bundle b) {
    super.onCreate(b); now = this;
    if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); } else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
    getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); draw(getIntent());
  }
  @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); draw(i); }
  @Override protected void onDestroy() { if (now == this) now = null; h.removeCallbacksAndMessages(null); super.onDestroy(); }

  private void draw(Intent i) {
    tag = i.getStringExtra("tag"); id = i.getIntExtra("id", 0); done = false; boolean g = i.getBooleanExtra("g", false);
    h.removeCallbacksAndMessages(null); h.postDelayed(this::finishAndRemoveTask, 60000);
    h.postDelayed(new Runnable() { public void run() { if (done) return; if (!live()) { finishAndRemoveTask(); return; } h.postDelayed(this, 1500); } }, 2500);
    LinearLayout l = Ui.column(this, Gravity.CENTER_HORIZONTAL); l.setBackgroundColor(0xFF174058); l.setPadding(Ui.dp(this, 28), Ui.dp(this, 96), Ui.dp(this, 28), Ui.dp(this, 64));
    l.addView(Ui.text(this, g ? "مكالمة جماعية" : "مكالمة واردة", 18, 0xFFCFE0E9, true)); l.addView(Ui.text(this, i.getStringExtra("who"), 32, 0xFFFFFFFF, true));
    l.addView(new Space(this), new LinearLayout.LayoutParams(1, 0, 1));
    LinearLayout r = new LinearLayout(this); r.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
    Button yes = Ui.button(this, "رد", 0xFF1E8E5A, 0xFFFFFFFF), no = Ui.button(this, g ? "تجاهل" : "رفض", 0xFFC0392B, 0xFFFFFFFF);
    LinearLayout.LayoutParams a = new LinearLayout.LayoutParams(0, Ui.dp(this, 64), 1), b = new LinearLayout.LayoutParams(0, Ui.dp(this, 64), 1); b.setMarginStart(Ui.dp(this, 14)); r.addView(yes, a); r.addView(no, b); l.addView(r, new LinearLayout.LayoutParams(-1, -2));
    PendingIntent y = i.getParcelableExtra("yes"), n = i.getParcelableExtra("no");
    yes.setOnClickListener(v -> { if (done) return; done = true; hush(); KeyguardManager k = getSystemService(KeyguardManager.class);
      if (!k.isKeyguardLocked()) { send(y); return; }
      if (Build.VERSION.SDK_INT < 26) { getWindow().addFlags(WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD); h.postDelayed(() -> send(y), 400); return; }
      k.requestDismissKeyguard(this, new KeyguardManager.KeyguardDismissCallback() { @Override public void onDismissSucceeded() { send(y); } @Override public void onDismissCancelled() { done = false; } @Override public void onDismissError() { send(y); } }); });
    no.setOnClickListener(v -> { if (done) return; done = true; hush(); send(n); });
    setContentView(l);
  }
  private NotificationManager nm() { return getSystemService(NotificationManager.class); }
  private boolean live() { for (android.service.notification.StatusBarNotification s : nm().getActiveNotifications()) if (tag != null && tag.equals(s.getTag())) return true; return false; }
  private void hush() { nm().cancel(tag, id); }
  private void send(PendingIntent p) {
    try { if (p != null) { ActivityOptions o = ActivityOptions.makeBasic(); if (Build.VERSION.SDK_INT >= 34) o.setPendingIntentBackgroundActivityStartMode(ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED); p.send(this, 0, null, null, null, null, o.toBundle()); } }
    catch (PendingIntent.CanceledException e) { startActivity(new Intent(this, Site.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); }
    h.postDelayed(this::finishAndRemoveTask, 700);
  }
}
