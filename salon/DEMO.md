# Demo day checklist: Atif Salon

## The morning of the demo (15 min, at home)

1. **Meta → WhatsApp → API Setup:** click **Generate access token** (yesterday's has expired) and copy it.
2. **Render → atif-salon → Environment:** check these, then **Save, rebuild and deploy**:
   - `WA_TOKEN` = today's token
   - `WA_PHONE_ID` = the Phone number ID from Meta
   - `BASE_URL` = `https://<your-service>.onrender.com` (no `/` at the end)
   - `DEMO_MODE` = `1`
   - `ADMIN_PIN` = your PIN
3. Wait for **Live**, then open the site on your phone. It should be black, red and silver.
4. Open `/admin.html`, enter the PIN, click **Clear all bookings**, then **Load sample day**. The home page now shows a busy, realistic queue.
5. From your WhatsApp, send **"Hi"** to the Meta test number.
6. Do one test booking with your own number. Check the confirmation arrives and that **Logs** shows `[whatsapp] sent to +92…`. Then cancel it from the "my turn" page.
7. Keep the demo video on your phone as a backup in case the internet is bad.

## At the salon (about 10 min)

1. **Live board** (home page on Atif's phone): "This is what customers see: who's in your chair, how many are waiting, when you're free."
2. **Atif sends "Hi"** to the test number from his WhatsApp. His number must already be in Meta's **To** list.
3. **Book with Atif's number:** pick Atif and Haircut, and point out the "Basit / Hasham is free sooner" suggestion. Book the **nearest** time. Within seconds he gets the **confirmation**, and within about 30 seconds the **reminder** (because the turn is less than 30 minutes away).
4. **The "my turn" page** (link in the WhatsApp message): live time, people ahead, cancel button.
5. **Dashboard** (`/admin.html` on a laptop or his phone): show **Arrived → Start → Done** on his booking, and the earnings going up.
6. **Standby:** on the booking form, with Atif's number, tap "Get a WhatsApp alert if an earlier slot opens". Then on the dashboard **Cancel** an earlier sample booking of Atif's. He gets "Atif just got free at …" with a **Book this slot** button.
7. **No-show:** press **No-show** on one of his bookings and he gets the "waited 15 minutes" message. Explain that it happens automatically after 15 minutes.
8. Close: "Pehla mahina free. Aap chala kar dekhein, phir faisla karein."

## After the demo, before the real trial

- [ ] Dashboard → **Clear all bookings**
- [ ] Render → Environment → **delete `DEMO_MODE`** (hides the demo buttons) and delete `REBOOK_DAYS` and `GRACE_MINUTES` if you set them
- [ ] Render → Environment → set a **new `ADMIN_PIN`** that only Atif knows
- [ ] Real WhatsApp setup: salon number, permanent token, approved templates (ask Claude for the template code change)

## If something goes wrong

| Problem | Fix |
|---|---|
| Site takes a minute to open | Free plan waking up. Wait, or use the Starter plan |
| No WhatsApp, log says `401` / `190` | Token expired: generate a new one (morning step 1) |
| Log says `131030` | That number isn't in Meta's **To** list |
| Log says `131047` | That phone hasn't sent "Hi" in the last 24 hours |
| Log says `133010` "Account not registered" | One-time: Graph API Explorer → POST `<WA_PHONE_ID>/register` with body `{"messaging_product":"whatsapp","pin":"<6 digits>"}` |
| `131030` right after adding a number | Wait 2–3 minutes for Meta to activate it, then book again |
| Log says "sent" but nothing on WhatsApp | Wait a minute; check the chat isn't archived. Meta's API Setup → "Check test webhooks" shows the delivery status |
| "You already have a booking that day" | One booking per phone per day: cancel it on the dashboard, or pick another day |
| WhatsApp link opens `localhost` | `BASE_URL` not set in Render |
| Demo buttons missing | `DEMO_MODE=1` not set, or not redeployed |
