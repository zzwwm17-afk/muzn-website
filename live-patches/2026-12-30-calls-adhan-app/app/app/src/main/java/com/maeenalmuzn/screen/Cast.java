package com.maeenalmuzn.screen;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.PixelFormat;
import android.graphics.Point;
import android.hardware.display.DisplayManager;
import android.hardware.display.VirtualDisplay;
import android.media.Image;
import android.media.ImageReader;
import android.media.projection.MediaProjection;
import android.media.projection.MediaProjectionManager;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.view.Display;
import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;

/** يلتقط الشاشة ما دام الإشعار ظاهرًا، ويسلّم الصور لصفحة مَعين على الجوال نفسه. لا يحفظ شيئًا. */
public class Cast extends Service implements Link.Source {
  private static final int MAX = 1440;
  private MediaProjection mp; private VirtualDisplay vd; private ImageReader ir; private HandlerThread th; private Handler h; private Link link;
  private int w, ht; private final Object lock = new Object(); private Bitmap last; private long seq; private boolean dead;

  @Override public IBinder onBind(Intent i) { return null; }

  @Override public int onStartCommand(Intent i, int f, int id) {
    if (i == null || "stop".equals(i.getAction())) { end(); return START_NOT_STICKY; }
    if (mp != null) close();
    dead = false;
    Notification n = note();
    if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION); else startForeground(1, n);
    Intent d = i.getParcelableExtra("d");
    mp = ((MediaProjectionManager) getSystemService(MEDIA_PROJECTION_SERVICE)).getMediaProjection(i.getIntExtra("r", 0), d);
    if (mp == null) { end(); return START_NOT_STICKY; }
    th = new HandlerThread("cap"); th.start(); h = new Handler(th.getLooper());
    final MediaProjection me = mp;
    mp.registerCallback(new MediaProjection.Callback() {
      @Override public void onStop() { new Handler(getMainLooper()).post(() -> { if (mp == me) end(); }); }
      @Override public void onCapturedContentResize(int a, int b) { h.post(() -> size(a, b)); }
    }, h);
    Point p = screen(); set(p.x, p.y); ir = reader();
    vd = mp.createVirtualDisplay("maeen", w, ht, getResources().getDisplayMetrics().densityDpi, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, ir.getSurface(), null, h);
    try { link = new Link(i.getIntExtra("p", 0), i.getStringExtra("t"), this); link.start(); } catch (Exception e) { end(); }
    return START_NOT_STICKY;
  }

  private Point screen() { Point p = new Point(); getSystemService(DisplayManager.class).getDisplay(Display.DEFAULT_DISPLAY).getRealSize(p); return p; }
  private void set(int a, int b) { float k = Math.min(1f, (float) MAX / Math.max(a, b)); w = Math.max(2, Math.round(a * k) & ~1); ht = Math.max(2, Math.round(b * k) & ~1); }

  private ImageReader reader() {
    ImageReader r = ImageReader.newInstance(w, ht, PixelFormat.RGBA_8888, 2);
    r.setOnImageAvailableListener(this::grab, h); return r;
  }

  private void size(int a, int b) {
    if (vd == null || a < 2 || b < 2) return;
    int ow = w, oh = ht; set(a, b); if (ow == w && oh == ht) return;
    ImageReader old = ir; ir = reader(); vd.resize(w, ht, getResources().getDisplayMetrics().densityDpi); vd.setSurface(ir.getSurface()); old.close();
  }
  @Override public void onConfigurationChanged(Configuration c) { super.onConfigurationChanged(c); if (h != null && Build.VERSION.SDK_INT < 34) h.post(() -> { Point p = screen(); size(p.x, p.y); }); }

  private void grab(ImageReader r) {
    Image im = null;
    try {
      im = r.acquireLatestImage(); if (im == null) return;
      Image.Plane p = im.getPlanes()[0]; int full = p.getRowStride() / p.getPixelStride(); ByteBuffer b = p.getBuffer();
      synchronized (lock) {
        if (last == null || last.getWidth() != full || last.getHeight() != im.getHeight()) last = Bitmap.createBitmap(full, im.getHeight(), Bitmap.Config.ARGB_8888);
        last.copyPixelsFromBuffer(b); cw = im.getWidth(); seq++; lock.notifyAll();
      }
    } catch (Exception e) { /* الصورة التالية تعوّضها */ } finally { if (im != null) im.close(); }
  }
  private int cw;

  /** صورة أحدث من seen، أو null إن لم تتغير الشاشة خلال المهلة. */
  @Override public byte[] next(long[] seen, long wait) throws InterruptedException {
    synchronized (lock) {
      long t = System.currentTimeMillis() + wait, k;
      while (seq == seen[0]) { k = t - System.currentTimeMillis(); if (k <= 0 || dead) return null; lock.wait(k); }
      seen[0] = seq; Bitmap b = cw == last.getWidth() ? last : Bitmap.createBitmap(last, 0, 0, cw, last.getHeight());
      ByteArrayOutputStream o = new ByteArrayOutputStream(120000); b.compress(Bitmap.CompressFormat.JPEG, 72, o); return o.toByteArray();
    }
  }
  @Override public void gone() { new Handler(getMainLooper()).post(this::end); }

  private Notification note() {
    NotificationManager m = getSystemService(NotificationManager.class);
    if (Build.VERSION.SDK_INT >= 26) m.createNotificationChannel(new NotificationChannel("s", "عرض الشاشة", NotificationManager.IMPORTANCE_LOW));
    PendingIntent s = PendingIntent.getService(this, 0, new Intent(this, Cast.class).setAction("stop"), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    return (Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, "s") : new Notification.Builder(this)).setSmallIcon(R.drawable.n).setColor(0xFF174058).setContentTitle("شاشتك ظاهرة في مكالمة مَعين").setContentText("كل ما يظهر على جوالك يراه المشاركون.").setOngoing(true)
      .addAction(new Notification.Action.Builder(null, "إيقاف العرض", s).build()).build();
  }

  private void close() {
    dead = true; synchronized (lock) { lock.notifyAll(); }
    MediaProjection m = mp; mp = null;
    if (link != null) { link.shut(); link = null; }
    if (vd != null) { vd.release(); vd = null; }
    if (m != null) m.stop();
    if (ir != null) { ir.close(); ir = null; }
    if (th != null) { th.quitSafely(); th = null; h = null; }
    synchronized (lock) { last = null; seq = 0; }
  }
  private void end() { close(); stopForeground(true); stopSelf(); }
  @Override public void onDestroy() { close(); super.onDestroy(); }
}
