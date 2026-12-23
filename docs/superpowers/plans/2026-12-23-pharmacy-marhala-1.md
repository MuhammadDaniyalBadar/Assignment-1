# Pharmacy Marhala 1 Implementation Plan

**Goal:** Login, dawaiyan, shuru ki ginti, bill, wapsi, haath se distributor bill, stock aur Sync, jo light ya net jane par stock kharab na kare.

**Architecture:** Every change is an immutable *entry* (uuid + JSON body). A device writes the entry and its stock moves in one SQLite transaction, then pushes it. Stock is always `sum(moves.qty)`, never a stored number. The server keeps the same log, numbered per shop, ignores an id it already has, and withholds `owner_only` entries (costs) from staff.

**Tech Stack:** Flutter 3.50, `sqlite3`, Supabase (Postgres RPC + Auth). Tests run the real SQL migration on local Postgres 16.

**Spec:** https://claude.ai/artifact/AoenumvFuVZyHEpPgiRtZL (Pharmacy app ka design document)

## Global Constraints
- Quantities are integers in the smallest unit (goli, bottle). Money is integer paisa. No doubles.
- Sale price is per dabba (`pack_size` units); a line is rounded once, and its returns add up to exactly the line.
- "Bill save ho gaya" shows only after commit (`journal_mode=WAL`, `synchronous=FULL`).
- A sale can only lower stock. Expired batches are not sold; earliest expiry goes first.
- Staff devices never receive purchase cost.
- UI text is Roman Urdu.

## Review Focus
- Two purchases of a medicine at different costs: profit uses each batch's own cost.
- Partial returns in several steps: refunds add up to the original amount, never more.
- Same bill returned on two offline devices: both kept, owner alerted.
- One bad entry in the queue: it is marked, later bills still sync.
- Owner logs in after staff on one device: older costs arrive; after logout none remain on disk.

## Tasks
- [ ] 1. `supabase/migrations/0001_init.sql`: tables, `push`, `pull`, `stock_check`, `register_device`, members and join codes.
- [ ] 2. `lib/store.dart`: local database, entries, stock rules, sale, return, purchase, count, profit.
- [ ] 3. `lib/sync.dart`: push, pull, compare with server. `test/sync_test.dart` against Postgres.
- [ ] 4. `test/crash_test.dart`: kill -9 a process during saves, then check every bill against its moves.
- [ ] 5. `lib/main.dart`, `lib/session.dart`, `lib/screens/*`: login, PIN, bill, stock, maal, today, settings.
- [ ] 6. Run the app, README with Supabase setup, Android build.
