package com.maeenalmuzn.screen;

import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.EOFException;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Arrays;
import android.util.Base64;

/** قناة داخل الجوال فقط (127.0.0.1): لا تقبل إلا صفحة موقع مَعين ومعها رمز هذه المرة. */
final class Link extends Thread {
  interface Source { byte[] next(long[] seen, long wait) throws InterruptedException; void gone(); }
  static final String SITE = "https://maeen-almuzn.vercel.app";
  private final ServerSocket ss = new ServerSocket(); private final String token; private final Source src;
  private volatile Socket cur; private volatile boolean off;

  Link(int port, String token, Source src) throws IOException {
    super("link"); this.token = token; this.src = src;
    ss.setReuseAddress(true); ss.bind(new InetSocketAddress(InetAddress.getByAddress(new byte[]{127, 0, 0, 1}), port), 4);
  }

  @Override public void run() {
    long idle = System.currentTimeMillis();
    while (!off && System.currentTimeMillis() - idle < 45000) { // لا صفحة متصلة: يتوقف وحده
      try { ss.setSoTimeout(5000); Socket s = ss.accept(); if (serve(s)) idle = System.currentTimeMillis() - 30000; } catch (IOException e) { /* مهلة انتظار */ }
    }
    if (!off) { shut(); src.gone(); }
  }

  void shut() { off = true; try { ss.close(); } catch (IOException e) { } Socket c = cur; if (c != null) try { c.close(); } catch (IOException e) { } }

  private static String line(InputStream in) throws IOException {
    StringBuilder b = new StringBuilder(); int c;
    while ((c = in.read()) != '\n') { if (c < 0 || b.length() > 4000) throw new EOFException(); if (c != '\r') b.append((char) c); }
    return b.toString();
  }

  private boolean serve(Socket s) {
    boolean ok = false;
    try {
      s.setSoTimeout(4000); s.setTcpNoDelay(true); InputStream in = new BufferedInputStream(s.getInputStream()); OutputStream out = new BufferedOutputStream(s.getOutputStream(), 65536);
      String q = line(in), l, key = null, org = null, up = null; int n = 0;
      while (!(l = line(in)).isEmpty()) {
        if (++n > 60) throw new EOFException(); int i = l.indexOf(':'); if (i < 1) continue; String k = l.substring(0, i).trim().toLowerCase(java.util.Locale.ROOT), v = l.substring(i + 1).trim();
        if (k.equals("sec-websocket-key")) key = v; else if (k.equals("origin")) org = v; else if (k.equals("upgrade")) up = v;
      }
      boolean t = MessageDigest.isEqual(q.getBytes(StandardCharsets.UTF_8), ("GET /" + token + " HTTP/1.1").getBytes(StandardCharsets.UTF_8));
      if (!t || !SITE.equals(org) || key == null || !"websocket".equalsIgnoreCase(up)) { out.write("HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".getBytes(StandardCharsets.UTF_8)); out.flush(); return false; }
      String a = Base64.encodeToString(MessageDigest.getInstance("SHA-1").digest((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").getBytes(StandardCharsets.UTF_8)), Base64.NO_WRAP);
      out.write(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + a + "\r\n\r\n").getBytes(StandardCharsets.UTF_8)); out.flush();
      cur = s; ok = true; s.setSoTimeout(20000); long[] seen = {0}; long at = 0;
      // الصفحة تطلب كل صورة بنفسها «n<مهلة>»، فلا تتراكم الصور إن كانت الشبكة بطيئة
      while (!off) {
        String m = frame(in, out); if (m == null) break; if (!m.matches("n[0-9]{1,4}")) continue;
        long d = at + Math.max(60, Integer.parseInt(m.substring(1))) - System.currentTimeMillis(); if (d > 0) Thread.sleep(d);
        byte[] j = src.next(seen, 1500); at = System.currentTimeMillis();
        if (off) break; if (j == null) send(out, 1, new byte[]{'k'}); else send(out, 2, j);
      }
      if (off) send(out, 8, new byte[]{3, (byte) 232});
    } catch (Exception e) { /* انقطع الاتصال */ } finally { cur = null; try { s.close(); } catch (IOException e) { } }
    return ok;
  }

  private static void full(InputStream in, byte[] b) throws IOException { int o = 0, r; while (o < b.length) { r = in.read(b, o, b.length - o); if (r < 0) throw new EOFException(); o += r; } }

  private static String frame(InputStream in, OutputStream out) throws IOException {
    while (true) {
      byte[] h = new byte[2]; full(in, h); int op = h[0] & 15, n = h[1] & 127; if ((h[1] & 128) == 0 || n > 125) throw new IOException("frame");
      byte[] k = new byte[4], d = new byte[n]; full(in, k); full(in, d); for (int i = 0; i < n; i++) d[i] ^= k[i & 3];
      if (op == 8) return null; if (op == 9) { send(out, 10, d); continue; } if (op == 1) return new String(d, StandardCharsets.UTF_8);
    }
  }

  private static void send(OutputStream o, int op, byte[] d) throws IOException {
    int n = d.length; o.write(128 | op);
    if (n < 126) o.write(n); else if (n < 65536) { o.write(126); o.write(n >> 8); o.write(n); } else { o.write(127); for (int i = 7; i >= 0; i--) o.write(i > 3 ? 0 : n >> (8 * i)); }
    o.write(d); o.flush();
  }
}
