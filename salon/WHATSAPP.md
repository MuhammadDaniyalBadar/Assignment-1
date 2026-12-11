# WhatsApp go-live (real customers)

The free test number only reaches 5 verified phones. For the trial, real customers need:
**a real number + 7 approved templates + `WA_TEMPLATES=1`**.

## 1. Number
Best: a **new SIM** (or any number **not** on WhatsApp) used only for bookings.
If you pick a number already on WhatsApp, delete that WhatsApp account first (Settings → Account → Delete), or it cannot be added.

Meta app → Use cases → Customize → **Step 2. Production setup** → Add phone number → display name **Atif Salon** → verify by SMS/call.
Then copy the new **Phone number ID** and, if Meta asks, register it with a 6-digit PIN (same `/register` call as the test number).
Add a payment card: WhatsApp Manager → Settings → Payment methods.

## 2. Templates
WhatsApp Manager → **Message templates → Create template**. Language **English**, names exactly as below, add the sample values Meta asks for.
The app fills `{{1}}`, `{{2}}`… in this order. Approval usually takes minutes to a day.

**booking_confirmed** (Utility)
```
Assalam o Alaikum {{1}}! Your booking at Atif Salon is confirmed: {{2}}, {{3}}. Price: Rs {{4}}. We hold your turn for 15 minutes. Track your turn live or cancel here: {{5}} Thank you!
```
Samples: Ali · Haircut with Atif · Thu, 10 Dec, 1:15 pm · 1200 · https://atif-salon.onrender.com/track.html?id=1&t=abc

**turn_reminder** (Utility)
```
Reminder: your {{1}} with {{2}} is at about {{3}}. Please arrive on time; we hold your turn for 15 minutes. Live status: {{4}} See you soon!
```
Samples: Haircut · Atif · 1:15 pm · https://atif-salon.onrender.com/track.html?id=1&t=abc

**no_show** (Utility)
```
Assalam o Alaikum {{1}}, {{2}} waited 15 minutes past your turn, so the next customer has been called. You can book again anytime here: {{3}} Thank you.
```
Samples: Ali · Atif · https://atif-salon.onrender.com

**standby_joined** (Utility)
```
You are on {{1}}'s standby list for {{2}}, {{3}}. If an earlier slot opens we will WhatsApp you a link, and the first person to tap it gets the slot.
```
Samples: Atif · Thu, 10 Dec · Ali

**slot_open** (Utility)
```
Good news {{1}}! {{2}} just got free at {{3}}. The first person to tap this link gets the slot: {{4}} Thank you.
```
Samples: Ali · Atif · 1:15 pm (Thu, 10 Dec) · https://atif-salon.onrender.com/standby.html?id=1&t=abc

**come_back** (Marketing)
```
Assalam o Alaikum {{1}}! It has been a while since your {{2}} with {{3}}. Time for a fresh look? Book in one tap: {{4}} See you soon!
```
Samples: Ali · Haircut · Atif · https://atif-salon.onrender.com/?barber=1&service=cut

**barber_off** (Utility)
```
Assalam o Alaikum {{1}}, sorry: {{2}} is not available on {{3}}, so your {{4}} booking has been cancelled. Please book another barber or day here: {{5}} Thank you.
```
Samples: Ali · Basit · Fri, 11 Dec · Hair Cut · https://atif-salon.onrender.com/?service=cut

If Meta changes a category (e.g. Utility → Marketing), that's fine; it only changes the price per message.

## 3. Render
Environment: set `WA_PHONE_ID` = the new number's ID, add `WA_TEMPLATES` = `1`, then Save, rebuild and deploy.
Until all 7 are **Active**, leave `WA_TEMPLATES` unset (the site works; only WhatsApp is held back).

## 4. Check
Book with your own phone (it has never messaged the new number) → the confirmation arrives.
Render Logs: `[whatsapp] sent` is good; `132001` = template name/language mismatch; `132000` = wrong number of params.
