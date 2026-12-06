# Salon booking system

Customers see each barber's live queue, book a slot and get WhatsApp messages. Atif and the barbers run the day from a dashboard and their phone calendar.

## Run

```bash
cd salon
ADMIN_PIN=4821 npm start      # http://localhost:3000  ·  dashboard: /admin.html
npm test
```

Requires Node 22.13+. There are no npm dependencies; it uses Node's built-in HTTP server and SQLite.

| Env var | Purpose |
|---|---|
| `ADMIN_PIN` | Dashboard and calendar PIN (defaults to `1234` with a warning) |
| `WA_TOKEN`, `WA_PHONE_ID` | WhatsApp Cloud API credentials. Without them, messages are printed to the console. |
| `BASE_URL` | Public URL used in WhatsApp links |
| `REMINDER_MINUTES` | How long before the turn the reminder is sent (default 30) |
| `GRACE_MINUTES` | How long a late customer's turn is held before auto no-show (default 15). Set `2` only for a demo, then delete it |
| `REBOOK_DAYS` | Days after a visit to send the "time for a trim?" message (default 21) |
| `DB_FILE`, `PORT` | Storage file and port |

Barbers, prices, services and opening hours live in `config` at the top of `core.js`.

## How it works

```
Customer site (index.html) ──► /api/status  live board: in chair, waiting, free in, next slot
           │                ──► /api/slots   free times for barber + service + day
           └─ book ────────► /api/bookings  validates → SQLite → WhatsApp confirmation (+ track link)
Track page (track.html)    ──► position in queue, estimated time, cancel
My bookings (mine.html)    ──► /api/lookup  number + booked name → upcoming bookings, view-only, 10 tries / 10 min
Dashboard (admin.html)     ──► Arrived / Start / Done / No-show / Cancel, daily earnings
                           ──► /api/admin/new every 10 s: new booking → chime (repeats every 30 s) + banner + desktop notification until "Got it"
                           ──► 📱 button: Web Push (push.js, sw.js) → "New booking for <barber>" on the owner's phone even when locked
Phone calendar             ──► /api/calendar/:barber.ics?pin=…  (subscribe in Google/Apple Calendar)
Ticker (every 30s)         ──► reminder before the turn; auto no-show 15 min after the turn
```

**Queue estimate (`core.js › estimate`).** For each barber, the customer in the chair finishes at `started + duration` (or later if they're running over). Everyone behind starts at the later of their booked time and the previous customer's end. A late customer keeps their turn for 15 minutes. After that the ticker marks them no-show, sends them a WhatsApp message, and everyone behind moves up. The 15 minutes count from the customer's *real* turn, so if Atif is running behind, nobody gets marked no-show unfairly.

**Pricing.** Each service has a base price. Each barber has a factor (Atif 1.5×, senior 1.2×, junior 1×), and the result is rounded to Rs 50.

**Status flow.** `booked → arrived → in_chair → done`, with `booked/arrived → no_show | cancelled`.

## Growth features

1. **Suggest another barber.** When the chosen barber's first free time is 30+ minutes later than another barber's (or he's fully booked), the booking form shows: "Atif is next free at 6:00 pm. Basit (Senior Barber) is free at 3:45 pm for Rs 950", with a one-tap switch.
2. **Standby list for empty slots.** Customers tap "Get a WhatsApp alert if an earlier slot opens". When a booking is cancelled, marked no-show, or Atif finishes early, everyone on that barber's standby list for that day gets a link, but only if the new slot is earlier than what they already have. The first to tap **Book this slot** gets it, and their later booking is moved in one transaction (it's never lost). Their old slot is then offered to the rest of the list.
3. **Rebooking reminder.** `REBOOK_DAYS` after a finished visit, if the customer hasn't booked since, they get one WhatsApp message with that barber's next free slot and a link that opens the form with barber and service already selected. It's sent only during opening hours, only once per visit, and only for visits from the last 2 weeks of that window, so turning it on never mass-messages old customers.

Measure them with chair utilisation, slots recovered from standby, and the repeat-visit rate.

## Roman Urdu mein

Customer website khol kar har barber ka live haal dekhta hai: chair mein kaun hai, kitne log waiting mein hain, Atif kitni der mein free hoga aur agla khali time kya hai. Slot book karte hi WhatsApp par confirmation aur ek link jata hai. Us link par customer apna number aur andaazan time live dekh sakta hai, aur booking cancel bhi kar sakta hai. Turn se pehle reminder jata hai. Agar customer apne turn ke 15 minute baad tak nahi aata to system usay no-show kar deta hai aur agla customer aage aa jata hai. Atif dashboard se Arrived/Start/Done dabata hai, aur uska phone calendar (.ics) khud update hota rehta hai.

## Before going live

- **WhatsApp:** Messages sent outside a 24h customer conversation need Meta-approved *templates*. Register templates for confirm, reminder, no-show, standby offer and rebooking, then switch `type: 'text'` to `type: 'template'` in `server.js`. The rebooking message counts as *marketing*: it needs customer opt-in and costs more per message.
- **Calendar subscriptions:** Google refreshes subscribed `.ics` feeds slowly (every few hours). The dashboard is the real-time view.
- Run behind HTTPS (Caddy/Nginx) and back up `salon.db`.
- There is no rate limiting yet. Put Cloudflare or a reverse-proxy limit in front before public launch.

## Roadmap ideas (not built)

1. **Advance deposit (JazzCash/Easypaisa)** for Atif's slots, to cut no-shows.
2. **Two-way WhatsApp:** customer replies `CANCEL` or `LATE 10`.
3. **Walk-in kiosk / QR at the door** that joins the same queue.
4. **Loyalty:** every 10th haircut free, tracked by phone number.
5. **Reviews** after `done`, plus a Google review link.
6. **Owner analytics:** revenue per barber, peak hours, no-show rate.
7. **Urdu UI toggle** and a TV screen in the shop showing the live board.
8. **Barber leave / break blocking** and per-barber working hours.
