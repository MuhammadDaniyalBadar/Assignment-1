# Dukaan: pharmacy app, Marhala 1

Bill, stock, wapsi aur maal ki entry. Net ke baghair chalti hai, net aane par khud Sync karti hai.

## Demo (server ke baghair)

    flutter run

Do keys na dein to app demo mein khulti hai: namoona dawaiyan, Sync band.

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
- `lib/sync.dart`: bhejna, lena, aur server ke stock se milana.
- `supabase/migrations/0001_init.sql`: server. Har entry apni ID se ek hi dafa ginti hai. Larke ko khareed ki qeemat server bhejta hi nahi.

## Tests

    tool/test_db.sh   # Postgres 16 chahiye
    flutter test
