package com.maeenalmuzn.screen;

import android.app.Activity;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

/** عناصر الشاشات القليلة في التطبيق. */
final class Ui {
  static int dp(Activity a, int n) { return Math.round(n * a.getResources().getDisplayMetrics().density); }
  static TextView text(Activity a, String s, int sp, int color, boolean center) {
    TextView v = new TextView(a); v.setText(s); v.setTextSize(sp); v.setTextColor(color); v.setLineSpacing(0, 1.3f); v.setPadding(0, dp(a, 8), 0, dp(a, 8));
    v.setTextDirection(View.TEXT_DIRECTION_RTL); v.setGravity(center ? Gravity.CENTER : Gravity.START); return v;
  }
  static Button button(Activity a, String s, int bg, int fg) {
    Button b = new Button(a); b.setText(s); b.setTextSize(18); b.setTextColor(fg); b.setAllCaps(false); b.setStateListAnimator(null);
    GradientDrawable g = new GradientDrawable(); g.setColor(bg); g.setCornerRadius(dp(a, 16)); b.setBackground(g); return b;
  }
  static LinearLayout column(Activity a, int gravity) {
    LinearLayout l = new LinearLayout(a); l.setOrientation(LinearLayout.VERTICAL); l.setGravity(gravity); l.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
    int p = dp(a, 28); l.setPadding(p, p, p, p); return l;
  }
}
