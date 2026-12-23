# Dukaan: pharmacy app

Bill, stock, wapsi, maal, udhaar, checks, kharcha, expiry aur raat ki summary. Net ke baghair chalti hai.

## Demo (server ke baghair)

    flutter run

Do keys na dein to app demo mein khulti hai: namoona dukaan, 40 din ka hisaab, saari screens.
Demo mein camera, AI aur phone notification nahi hain, aur asli Sync band hai ("Net band test" screen ek hi device par dikhati hai).

Udhaar, tasveer, order, expiry, checks, kharcha aur summary abhi **sirf demo** mein hain. Server ka `push()` in entries ko abhi nahi leta,
is liye asli build mein ye screens chhupi rehti hain (`demoOnly` in `lib/main.dart`).

## Asli dukaan

1. supabase.com par naya project banayein (client ke naam par).
2. SQL Editor mein `supabase/migrations/0001_init.sql` ka poora text chalayein, ek dafa.
3. Authentication > Email mein "Confirm email" band karein.
4. Project Settings > API Keys se URL aur **publishable** key lein. Secret key app mein kabhi na daalein.
5. Build:

       flutter build apk --release --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_xxx
       flutter build windows --release (wohi do --dart-define)

   Windows wali build sirf Windows computer par banti hai (Flutter aur Visual Studio "Desktop development with C++").
6. Maalik app mein "Nayi dukaan" chune. Phir Settings > "Larka shamil karein" se code de.

Dukaan mein dene se pehle Android ki apni signing key lagayein: abhi release build debug key se sign hoti hai.
Key badalne par purani app uninstall karni parti hai, aur us device ke bina Sync wale bill mit jate hain.

## Kaise kaam karti hai

- `lib/store.dart`: device ka register (SQLite). Stock kahin number ki tarah save nahi hota, wo `moves` ka jor hai. Entry aur us ke moves ek hi transaction mein jate hain.
- `docs/manual/build.js`: user manual ki PDF. Pehle `SHOTS=/folder flutter test tool/manual_shots.dart`, phir `node docs/manual/build.js /folder manual.pdf`.
- `lib/lang.dart`: English, Roman Urdu aur Urdu. Naya jumla code mein `tr('Roman jumla')` likhein aur yahan dono tarjume daalein.
- `lib/khata.dart`: udhaar, checks, kharcha, order, expiry aur messages ka hisaab.
- `lib/demo.dart`: namoona dukaan.
- `lib/sync.dart`: bhejna, lena, aur server ke stock se milana.
- `supabase/migrations/0001_init.sql`: server. Har entry apni ID se ek hi dafa ginti hai. Larke ko khareed ki qeemat server bhejta hi nahi.

## Tests

    tool/test_db.sh   # Postgres 16 chahiye
    flutter test
