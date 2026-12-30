package com.maeenalmuzn.screen;

import android.app.NotificationManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** زر «إيقاف الأذان». */
public class Stop extends BroadcastReceiver {
  @Override public void onReceive(Context c, Intent i) { c.getSystemService(NotificationManager.class).cancel(i.getStringExtra("tag"), i.getIntExtra("id", 0)); }
}
