package com.maeenalmuzn.screen;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Person;
import android.content.Intent;
import android.media.AudioAttributes;
import android.media.AudioManager;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import com.google.androidbrowserhelper.trusted.DelegationService;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** يستلم إشعارات الموقع من كروم: المكالمة ترنّ حتى يُرد عليها، والأذان يُسمع كاملًا، والباقي كما هو. */
public class Note extends DelegationService {
  private static final Pattern AD = Pattern.compile("mzn-(ad|pa)\\.(" + Adhan.OK + ")\\.(\\d{10,16})$");
  static final boolean O = Build.VERSION.SDK_INT >= 26; // قبل أندرويد 8 لا قنوات للإشعارات، فالصوت في الإشعار نفسه
  private boolean on() { return Build.VERSION.SDK_INT < 24 || nm().areNotificationsEnabled(); }
  private NotificationManager nm() { return getSystemService(NotificationManager.class); }

  @Override public boolean onNotifyNotificationWithChannel(String tag, int id, Notification n, String channel) {
    try {
      if (tag != null && (tag.endsWith("mzn-call") || tag.contains("mzn-g."))) return call(tag, id, n);
      Matcher m = AD.matcher(tag == null ? "" : tag);
      if (m.find()) { Adhan.fetch(this, m.group(2)); if ("ad".equals(m.group(1))) return adhan(tag, id, n, m.group(2)); }
    } catch (RuntimeException e) { android.util.Log.w("maeen", "note", e); }
    return super.onNotifyNotificationWithChannel(tag, id, n, channel);
  }

  @Override public void onCancelNotification(String tag, int id) { super.onCancelNotification(tag, id); Call.close(tag); }

  private Notification.Builder base(Notification n, String ch) {
    CharSequence t = n.extras.getCharSequence(Notification.EXTRA_TITLE), b = n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT);
    if (b == null) b = n.extras.getCharSequence(Notification.EXTRA_TEXT);
    return (O ? new Notification.Builder(this, ch) : new Notification.Builder(this).setPriority(Notification.PRIORITY_MAX)).setSmallIcon(R.drawable.m).setColor(0xFF174058).setContentTitle(t == null ? getString(R.string.app) : t).setContentText(b)
        .setContentIntent(n.contentIntent).setDeleteIntent(n.deleteIntent).setVisibility(Notification.VISIBILITY_PUBLIC).setShowWhen(true);
  }

  private boolean call(String tag, int id, Notification n) {
    if (!on()) return false;
    Uri tone = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE); long[] buzz = {0, 800, 700, 800, 700};
    AudioAttributes at = new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build();
    if (O) { NotificationChannel c = new NotificationChannel("ring", "المكالمات", NotificationManager.IMPORTANCE_HIGH); c.setSound(tone, at);
    c.enableVibration(true); c.setVibrationPattern(buzz); c.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC); nm().createNotificationChannel(c); }
    Notification.Builder b = base(n, "ring").setCategory(Notification.CATEGORY_CALL).setOngoing(true).setOnlyAlertOnce(true);
    if (O) b.setTimeoutAfter(60000); else { b.setSound(tone, at).setVibrate(buzz); expire(tag, id, 60000); }
    PendingIntent yes = n.contentIntent, no = null;
    if (n.actions != null) { if (n.actions.length > 0) yes = n.actions[0].actionIntent; if (n.actions.length > 1) no = n.actions[1].actionIntent; }
    CharSequence who = n.extras.getCharSequence(Notification.EXTRA_TITLE); String name = who == null ? getString(R.string.app) : who.toString();
    Intent i = new Intent(this, Call.class).setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_USER_ACTION).putExtra("tag", tag).putExtra("id", id).putExtra("who", name).putExtra("yes", yes).putExtra("no", no).putExtra("g", tag.contains("mzn-g."));
    PendingIntent full = PendingIntent.getActivity(this, tag.hashCode(), i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    b.setFullScreenIntent(full, true);
    if (Build.VERSION.SDK_INT >= 31 && yes != null && no != null) b.setStyle(Notification.CallStyle.forIncomingCall(new Person.Builder().setName(name).setImportant(true).build(), no, yes));
    else { if (no != null) b.addAction(new Notification.Action.Builder(null, tag.contains("mzn-g.") ? "تجاهل" : "رفض", no).build()); if (yes != null) b.addAction(new Notification.Action.Builder(null, "رد", yes).build()); }
    Notification o = b.build(); o.flags |= Notification.FLAG_INSISTENT; nm().notify(tag, id, o); return true;
  }

  private boolean adhan(String tag, int id, Notification n, String voice) {
    if (!on()) return false;
    String v = Adhan.has(this, voice) ? voice : Adhan.has(this, Adhan.DEFAULT) ? Adhan.DEFAULT : null;
    boolean quiet = getSystemService(AudioManager.class).getRingerMode() != AudioManager.RINGER_MODE_NORMAL; // الجوال على الصامت: يظهر الإشعار دون صوت
    String ch = quiet ? "adhan-quiet" : v == null ? "adhan-tone" : "adhan-" + v;
    Uri u = v == null ? RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION) : Adhan.uri(v);
    AudioAttributes at = new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build();
    if (O) { NotificationChannel c = new NotificationChannel(ch, quiet ? "الأذان والجوال صامت" : "الأذان", NotificationManager.IMPORTANCE_HIGH);
      if (quiet) c.setSound(null, null); else c.setSound(u, at);
      c.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC); nm().createNotificationChannel(c); }
    PendingIntent stop = PendingIntent.getBroadcast(this, tag.hashCode(), new Intent(this, Stop.class).putExtra("tag", tag).putExtra("id", id), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    Notification.Builder b = base(n, ch).setCategory(Notification.CATEGORY_ALARM).setAutoCancel(true).setOnlyAlertOnce(true).addAction(new Notification.Action.Builder(null, "إيقاف الأذان", stop).build());
    if (O) b.setTimeoutAfter(20 * 60000); else if (!quiet) b.setSound(u, at);
    nm().notify(tag, id, b.build()); return true;
  }

  private void expire(String tag, int id, long ms) {
    PendingIntent p = PendingIntent.getBroadcast(this, tag.hashCode(), new Intent(this, Stop.class).setAction("end").putExtra("tag", tag).putExtra("id", id), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    getSystemService(android.app.AlarmManager.class).set(android.app.AlarmManager.ELAPSED_REALTIME_WAKEUP, android.os.SystemClock.elapsedRealtime() + ms, p);
  }
}
