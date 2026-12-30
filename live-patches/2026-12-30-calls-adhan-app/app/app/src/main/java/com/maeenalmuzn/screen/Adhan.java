package com.maeenalmuzn.screen;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import java.io.File;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.HashSet;
import java.util.Set;

/** صوت الأذان: يُنزَّل مرة واحدة من المصدر الذي يستخدمه الموقع، ويقرؤه النظام من هنا للقراءة فقط. */
public class Adhan extends ContentProvider {
  static final String DEFAULT = "a11-mansour-al-zahrani", OK = "[a-z0-9]{1,8}(-[a-z0-9]{1,16}){0,4}";
  private static final Set<String> busy = new HashSet<>();

  static File file(Context c, String v) { return new File(new File(c.getFilesDir(), "adhan"), v + ".mp3"); }
  static boolean has(Context c, String v) { return v.matches(OK) && file(c, v).isFile(); }
  static Uri uri(String v) { return Uri.parse("content://com.maeenalmuzn.screen.adhan/" + v + ".mp3"); }

  static void fetch(Context x, String v) {
    Context c = x.getApplicationContext();
    if (!v.matches(OK) || has(c, v)) return;
    synchronized (busy) { if (!busy.add(v)) return; }
    new Thread(() -> {
      File t = new File(c.getCacheDir(), v + ".part");
      try {
        HttpURLConnection h = (HttpURLConnection) new URL("https://cdn.aladhan.com/audio/adhans/" + v + ".mp3").openConnection();
        h.setConnectTimeout(15000); h.setReadTimeout(20000);
        long n = 0;
        try (InputStream in = h.getInputStream(); FileOutputStream o = new FileOutputStream(t)) {
          byte[] b = new byte[65536]; int k; while ((k = in.read(b)) > 0) { n += k; if (n > 20_000_000) throw new Exception("size"); o.write(b, 0, k); }
        }
        long want = h.getContentLength(); File f = file(c, v); f.getParentFile().mkdirs();
        if (h.getResponseCode() == 200 && n > 100_000 && (want < 0 || want == n)) t.renameTo(f);
      } catch (Exception e) { /* يُعاد في المرة القادمة */ } finally { t.delete(); synchronized (busy) { busy.remove(v); } }
    }).start();
  }

  @Override public ParcelFileDescriptor openFile(Uri u, String mode) throws FileNotFoundException {
    String p = u.getLastPathSegment();
    if (!"r".equals(mode) || p == null || !p.endsWith(".mp3") || u.getPathSegments().size() != 1 || !has(getContext(), p.substring(0, p.length() - 4))) throw new FileNotFoundException();
    return ParcelFileDescriptor.open(file(getContext(), p.substring(0, p.length() - 4)), ParcelFileDescriptor.MODE_READ_ONLY);
  }
  @Override public boolean onCreate() { return true; }
  @Override public String getType(Uri u) { return "audio/mpeg"; }
  @Override public Cursor query(Uri u, String[] a, String b, String[] c, String d) { return null; }
  @Override public Uri insert(Uri u, ContentValues v) { return null; }
  @Override public int delete(Uri u, String a, String[] b) { return 0; }
  @Override public int update(Uri u, ContentValues v, String a, String[] b) { return 0; }
}
