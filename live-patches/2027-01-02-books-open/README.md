# 2027-01-02-books-open

Base index.html: db73aa24f9bf… (2027-01-02-fixes2). Result: see patch.json (fin).

What it changes (only the library books):
- Tapping a library book opens it in the reader straight away. The PDF is read in parts (HTTP Range) through `/ihb/` for Dar al-Islam books, instead of downloading the whole file first.
- The reader shows a download button for such a book. Downloading saves it in «كتبي على هذا الجهاز» (IndexedDB), keeps the reading page, and moves any highlights, notes and pen marks to the saved copy.
- Reading position of books not yet downloaded is kept in localStorage `mzn_bkst`.
- If a streamed book can't be opened, the reader offers «افتح الكتاب في موقعه».
- Books already downloaded open from the device as before.

The deployed vercel.json must keep the rewrite `/ihb/data/:path*` → `https://d1.islamhouse.com/data/:path*`.
