# 2027-01-02-audio-gap

Base index.html: c6d5919e… (2027-01-02-books-open). Result: see patch.json (fin).

- Recitation ayah by ayah (EveryAyah): the next two ayahs are fetched ahead as blobs, and with no pause set the next ayah starts in the `ended` handler itself, not in a timer (timers are throttled when the screen is locked, which made the recitation stop until the phone was unlocked).
- Quran.com ayah audio: the next two ayahs are warmed in the browser cache.
- A pause the user didn't ask for (a call, an alarm, the system) is retried every few seconds for up to 30 minutes, and again when the page comes back to the front. A pause by the user (in the site or on the lock screen) is never resumed. Three quick bounces stop the retries.
- Sign-up / password change: the server now answers `pwcheck` when the leaked-password check can't run; the site shows a clear message.
