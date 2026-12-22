const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');
const C = require('./core');
const push = require('./push');

const PORT = Number(process.env.PORT) || 3000;
const BASE_URL = process.env.BASE_URL || `http://localhost:${PORT}`;
const REMINDER_MIN = Number(process.env.REMINDER_MINUTES) || 30;
const REBOOK_DAYS = Number(process.env.REBOOK_DAYS) || 21;
const ADMIN_PIN = process.env.ADMIN_PIN || '1234';
if (!process.env.ADMIN_PIN) console.warn('!! ADMIN_PIN not set, using 1234. Set it before going live.');

const db = new DatabaseSync(process.env.DB_FILE || path.join(__dirname, 'salon.db'));
db.exec(`CREATE TABLE IF NOT EXISTS bookings (
  id INTEGER PRIMARY KEY, token TEXT NOT NULL, barber_id INTEGER NOT NULL, service_id TEXT NOT NULL,
  name TEXT NOT NULL, phone TEXT NOT NULL, start INTEGER NOT NULL, minutes INTEGER NOT NULL, price INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'booked', started_at INTEGER, finished_at INTEGER, reminded INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL);
  CREATE INDEX IF NOT EXISTS bookings_day ON bookings(barber_id, start);
  CREATE TABLE IF NOT EXISTS standby (
  id INTEGER PRIMARY KEY, token TEXT NOT NULL, barber_id INTEGER NOT NULL, service_id TEXT NOT NULL, date TEXT NOT NULL,
  name TEXT NOT NULL, phone TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'waiting', best INTEGER, created_at INTEGER NOT NULL);`);
db.exec('CREATE TABLE IF NOT EXISTS days_off (barber_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY (barber_id, date))');
db.exec('CREATE TABLE IF NOT EXISTS push_subs (endpoint TEXT PRIMARY KEY, p256dh TEXT NOT NULL, auth TEXT NOT NULL, created_at INTEGER NOT NULL)');
const PUSH_KEYS = push.keys(db);
// added after first release: databases created earlier lack this column
if (!db.prepare('PRAGMA table_info(bookings)').all().some((c) => c.name === 'nudged'))
  db.exec('ALTER TABLE bookings ADD COLUMN nudged INTEGER NOT NULL DEFAULT 0');

const ACTIVE = `status IN ('booked','arrived','in_chair')`;
const barberById = (id) => C.config.barbers.find((b) => b.id === Number(id));
const serviceById = (id) => C.combine(id);
// bookings made before a menu change keep working (name shown as-is); bookable() is what customers may pick now
const serviceOf = (id) => serviceById(id) || { id, name: id, minutes: 30, price: 0 };
const bookable = (id) => { const s = serviceById(id); return s && s.book !== false ? s : undefined; };
const fmtTime = (ms) => new Date(ms).toLocaleTimeString('en-PK', { timeZone: 'Asia/Karachi', hour: 'numeric', minute: '2-digit' });
const fmtDay = (ms) => new Date(ms).toLocaleDateString('en-PK', { timeZone: 'Asia/Karachi', weekday: 'short', day: 'numeric', month: 'short' });

function timeline(barberId, date, now = Date.now()) {
  const from = C.dayStart(date);
  const rows = db
    .prepare(`SELECT * FROM bookings WHERE barber_id=? AND start>=? AND start<? AND ${ACTIVE}`)
    .all(barberId, from, from + 24 * 60 * C.MIN);
  return C.estimate(rows, now);
}
// A barber marked off for a day (dashboard) has no bookable time that day.
const isOff = (barberId, date) => Boolean(db.prepare('SELECT 1 FROM days_off WHERE barber_id=? AND date=?').get(Number(barberId), date));
const openSlots = (barberId, date, minutes, now = Date.now(), est = timeline(barberId, date, now)) =>
  isOff(barberId, date) ? [] : C.slots(est, date, minutes, now);

// WhatsApp Cloud API. Messages outside a 24h customer window must use an approved template in production.
const DEMO_MODE = process.env.DEMO_MODE === '1';
const DEMO_PHONE = '9239999999'; // sample-day customers: never messaged, so no stranger gets WhatsApp

// Real customers haven't messaged the salon first, so production (WA_TEMPLATES=1) must send Meta-approved templates.
// tpl = [templateName, [body params in order]]; the template texts to create in WhatsApp Manager are in WHATSAPP.md.
const waBody = (phone, text, tpl) => process.env.WA_TEMPLATES === '1' && tpl
  ? { messaging_product: 'whatsapp', to: phone, type: 'template', template: { name: tpl[0], language: { code: process.env.WA_LANG || 'en' },
      components: [{ type: 'body', parameters: tpl[1].map((p) => ({ type: 'text', text: String(p).replace(/\s+/g, ' ').trim() })) }] } }
  : { messaging_product: 'whatsapp', to: phone, type: 'text', text: { body: text } };

// "New booking" alert to every phone/laptop that turned on alerts in the dashboard. Fire-and-forget like WhatsApp.
async function notifyOwner(payload) {
  // push services want a contact URL or mailto; the site's own https address works on Render
  const subject = BASE_URL.startsWith('https://') ? BASE_URL : 'mailto:owner@localhost';
  for (const sub of db.prepare('SELECT * FROM push_subs').all()) {
    try {
      const status = await push.send(sub, payload, PUSH_KEYS, subject);
      if (status === 404 || status === 410) db.prepare('DELETE FROM push_subs WHERE endpoint=?').run(sub.endpoint); // phone unsubscribed
      else if (status >= 400) console.error('[push] failed', status, new URL(sub.endpoint).host);
    } catch (e) { console.error('[push] error', e.message); }
  }
}

async function whatsapp(phone, text, tpl) {
  if (phone.startsWith(DEMO_PHONE)) return;
  const { WA_TOKEN, WA_PHONE_ID } = process.env;
  if (!WA_TOKEN || !WA_PHONE_ID) return console.log(`[whatsapp:dev] -> +${phone}\n${text}\n`);
  try {
    const r = await fetch(`https://graph.facebook.com/v21.0/${WA_PHONE_ID}/messages`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${WA_TOKEN}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(waBody(phone, text, tpl)),
    });
    if (!r.ok) console.error('[whatsapp] failed', r.status, await r.text());
    else console.log(`[whatsapp] sent to +${phone}`);
  } catch (e) {
    console.error('[whatsapp] error', e.message);
  }
}
const sendNoShow = (b) =>
  whatsapp(b.phone, `Assalam o Alaikum ${b.name}, ${barberById(b.barber_id).name} waited ${C.GRACE_MIN} minutes past your turn, so the next customer has been called. You can book again anytime: ${BASE_URL}`,
    ['no_show', [b.name, barberById(b.barber_id).name, BASE_URL]]);
const trackLink = (b) => `${BASE_URL}/track.html?id=${b.id}&t=${b.token}`;
const DAY = 24 * 60 * C.MIN;
const activeOn = (phone, date) =>
  db.prepare(`SELECT * FROM bookings WHERE phone=? AND start>=? AND start<? AND ${ACTIVE}`).get(phone, C.dayStart(date), C.dayStart(date) + DAY);
const firstSlot = (barberId, serviceId, date, now = Date.now()) =>
  openSlots(barberId, date, serviceOf(serviceId).minutes, now)[0];

// A booking was freed (cancel, no-show, finished early): offer the new earliest slot to that barber's standby list.
// "best" = the earliest time each person already had, so they only hear about slots that are actually earlier.
function offerGaps(barberId, date, now = Date.now()) {
  const barber = barberById(barberId);
  for (const s of db.prepare(`SELECT * FROM standby WHERE barber_id=? AND date=? AND status='waiting'`).all(barberId, date)) {
    const slot = firstSlot(barberId, s.service_id, date, now);
    const mine = activeOn(s.phone, date);
    const best = Math.min(s.best ?? Infinity, mine ? mine.start : Infinity);
    if (!slot || slot >= best || (mine && mine.status !== 'booked')) continue;
    db.prepare('UPDATE standby SET best=? WHERE id=?').run(slot, s.id);
    whatsapp(s.phone, `Good news ${s.name}! ${barber.name} just got free at ${fmtTime(slot)} (${fmtDay(slot)}). First to tap gets it:\n${BASE_URL}/standby.html?id=${s.id}&t=${s.token}`,
      ['slot_open', [s.name, barber.name, `${fmtTime(slot)} (${fmtDay(slot)})`, `${BASE_URL}/standby.html?id=${s.id}&t=${s.token}`]]);
  }
}

// ~3 weeks after a finished visit with no booking since: one "time for a trim?" message with the next free slot.
function nudgeRebook(now) {
  const minuteOfDay = (now - C.dayStart(C.dateOf(now))) / C.MIN;
  if (minuteOfDay < C.config.open || minuteOfDay > C.config.close - 60) return; // no messages at night
  const due = db.prepare(`SELECT * FROM bookings b WHERE status='done' AND nudged=0 AND finished_at BETWEEN ? AND ?
    AND NOT EXISTS (SELECT 1 FROM bookings x WHERE x.phone=b.phone AND x.start>b.start)`)
    .all(now - (REBOOK_DAYS + 14) * DAY, now - REBOOK_DAYS * DAY); // 2-week window so old history is never mass-messaged
  for (const b of due) {
    db.prepare('UPDATE bookings SET nudged=1 WHERE id=?').run(b.id);
    const barber = barberById(b.barber_id);
    let slot;
    for (let i = 0; i < 7 && !slot; i++) slot = firstSlot(b.barber_id, b.service_id, C.dateOf(now + i * DAY), now);
    whatsapp(b.phone, `Assalam o Alaikum ${b.name}! It's been ${REBOOK_DAYS >= 7 ? `${Math.round(REBOOK_DAYS / 7)} weeks` : REBOOK_DAYS >= 1 ? `${REBOOK_DAYS} days` : 'a while'} since your ${serviceOf(b.service_id).name} with ${barber.name}. Time for a fresh look?` +
      (slot ? ` ${barber.name} is free ${fmtDay(slot)}, ${fmtTime(slot)}.` : '') +
      `\nBook in one tap: ${BASE_URL}/?barber=${b.barber_id}&service=${b.service_id}`,
      ['come_back', [b.name, serviceOf(b.service_id).name, barber.name, `${BASE_URL}/?barber=${b.barber_id}&service=${b.service_id}`]]);
  }
}

// Every 30s: auto no-show after the grace period, and send the "your turn is coming" reminder.
function tick(now = Date.now()) {
  const today = C.dateOf(now);
  for (const barber of C.config.barbers) {
    const est = timeline(barber.id, today, now);
    for (const b of C.noShows(est, now)) {
      db.prepare(`UPDATE bookings SET status='no_show' WHERE id=? AND status='booked'`).run(b.id);
      offerGaps(barber.id, today, now);
      sendNoShow(b);
    }
    for (const b of timeline(barber.id, today, now)) {
      if (b.status === 'booked' && !b.reminded && b.estStart - now <= REMINDER_MIN * C.MIN) {
        db.prepare('UPDATE bookings SET reminded=1 WHERE id=?').run(b.id);
        whatsapp(b.phone, `Reminder: your ${serviceOf(b.service_id).name} with ${barber.name} is at about ${fmtTime(b.estStart)}. Please arrive on time; we hold your turn for ${C.GRACE_MIN} minutes.\nLive status: ${trackLink(b)}`,
          ['turn_reminder', [serviceOf(b.service_id).name, barber.name, fmtTime(b.estStart), trackLink(b)]]);
      }
    }
  }
  nudgeRebook(now);
}

function publicStatus(date, now = Date.now()) {
  return C.config.barbers.map((barber) => {
    const est = timeline(barber.id, date, now);
    const inChair = est.find((b) => b.status === 'in_chair');
    const isToday = date === C.dateOf(now);
    return {
      id: barber.id,
      inChairMin: inChair ? Math.round((inChair.estEnd - now) / C.MIN) : null,
      waiting: est.filter((b) => b.status !== 'in_chair' && b.estStart <= now + 60 * C.MIN).length,
      bookedToday: est.length,
      freeIn: isToday ? C.freeIn(est, now) : null,
      nextSlot: openSlots(barber.id, date, 30, now, est)[0] || null,
      off: isOff(barber.id, date),
      // first name initial only: customers see the queue, not each other's details
      queue: est.map((b) => ({ who: b.name[0].toUpperCase() + '.', status: b.status, at: b.estStart, end: b.estEnd })),
    };
  });
}

function bookingView(b, now = Date.now()) {
  const est = timeline(b.barber_id, C.dateOf(b.start), now);
  const idx = est.findIndex((x) => x.id === b.id);
  return {
    id: b.id, name: b.name, status: b.status, price: b.price, start: b.start,
    barber: barberById(b.barber_id).name, service: serviceOf(b.service_id).name,
    estStart: idx >= 0 ? est[idx].estStart : null, ahead: idx >= 0 ? idx : null, graceMin: C.GRACE_MIN,
  };
}

// ---------- HTTP ----------
const send = (res, code, body, type = 'application/json') => {
  res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store' });
  res.end(type === 'application/json' ? JSON.stringify(body) : body);
};
const readJson = (req) =>
  new Promise((resolve, reject) => {
    let data = '';
    req.on('data', (c) => {
      data += c;
      if (data.length > 10_000) reject(new Error('too large')), req.destroy();
    });
    req.on('end', () => {
      try { resolve(JSON.parse(data || '{}')); } catch { reject(new Error('bad json')); }
    });
  });
const pinOk = (given) => {
  const a = Buffer.from(String(given || '')), b = Buffer.from(ADMIN_PIN);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
};
const validDate = (d) => /^\d{4}-\d{2}-\d{2}$/.test(d || '');
const findBooking = (id, token) => {
  const b = db.prepare('SELECT * FROM bookings WHERE id=?').get(Number(id));
  return b && token && b.token === token ? b : null;
};

function customer(body) {
  const barber = barberById(body.barberId);
  const service = bookable(body.serviceId);
  const phone = C.normalizePhone(body.phone);
  const name = String(body.name || '').trim().slice(0, 40);
  if (!barber || !service) return { error: 'Choose a barber and a service.' };
  if (name.length < 2) return { error: 'Please enter your name.' };
  if (!phone) return { error: 'Enter a valid Pakistani mobile number, e.g. 0300 1234567.' };
  return { barber, service, phone, name };
}

function createBooking(body, now = Date.now()) {
  const { error, barber, service, phone, name } = customer(body);
  if (error) return [400, { error }];
  const start = Number(body.start);
  const date = C.dateOf(start);
  if (!openSlots(barber.id, date, service.minutes, now).includes(start))
    return [409, { error: 'That slot was just taken. Please pick another.' }];
  if (activeOn(phone, date)) return [409, { error: 'You already have a booking that day. Cancel it first to rebook.' }];

  const token = crypto.randomBytes(12).toString('hex');
  const { lastInsertRowid } = db
    .prepare('INSERT INTO bookings (token,barber_id,service_id,name,phone,start,minutes,price,created_at) VALUES (?,?,?,?,?,?,?,?,?)')
    .run(token, barber.id, service.id, name, phone, start, service.minutes, C.price(service, barber), now);
  const b = db.prepare('SELECT * FROM bookings WHERE id=?').get(lastInsertRowid);
  whatsapp(phone, `Assalam o Alaikum ${name}! Your booking at ${C.config.salonName} is confirmed.\n${service.name} with ${barber.name}\n${fmtDay(start)}, ${fmtTime(start)} · Rs ${b.price}\nWe hold your turn for ${C.GRACE_MIN} minutes. Track your turn live or cancel: ${trackLink(b)}`,
    ['booking_confirmed', [name, `${service.name} with ${barber.name}`, `${fmtDay(start)}, ${fmtTime(start)}`, b.price, trackLink(b)]]);
  notifyOwner({ title: `New booking for ${barber.name}`, body: `${name} · ${service.name} · ${fmtDay(start)}, ${fmtTime(start)} · Rs ${b.price}`, tag: `booking-${b.id}` });
  return [201, { id: b.id, token }];
}

function joinStandby(body, now = Date.now()) {
  const { error, barber, service, phone, name } = customer(body);
  if (error) return [400, { error }];
  const date = validDate(body.date) ? body.date : C.dateOf(now);
  if (date < C.dateOf(now)) return [400, { error: 'Pick today or a future day.' }];
  if (db.prepare(`SELECT 1 FROM standby WHERE phone=? AND barber_id=? AND date=? AND status='waiting'`).get(phone, barber.id, date))
    return [409, { error: `You are already on ${barber.name}'s standby list for that day.` }];
  const mine = activeOn(phone, date);
  const best = Math.min(firstSlot(barber.id, service.id, date, now) ?? Infinity, mine ? mine.start : Infinity);
  db.prepare('INSERT INTO standby (token,barber_id,service_id,date,name,phone,best,created_at) VALUES (?,?,?,?,?,?,?,?)')
    .run(crypto.randomBytes(12).toString('hex'), barber.id, service.id, date, name, phone, Number.isFinite(best) ? best : null, now);
  whatsapp(phone, `You're on ${barber.name}'s standby list for ${fmtDay(C.dayStart(date) + 12 * 60 * C.MIN)}, ${name}. If an earlier slot opens we'll WhatsApp you a link; the first person to tap it gets the slot.`,
    ['standby_joined', [barber.name, fmtDay(C.dayStart(date) + 12 * 60 * C.MIN), name]]);
  return [201, { ok: true }];
}

// First tap wins: books the earliest slot, moving the person's later booking (if any) in one transaction.
function claimStandby(s, now = Date.now()) {
  if (s.status !== 'waiting') return [409, { error: 'This standby offer has already been used.' }];
  const slot = firstSlot(s.barber_id, s.service_id, s.date, now);
  const mine = activeOn(s.phone, s.date);
  if (mine && (mine.status !== 'booked' || (slot && mine.start <= slot))) return [409, { error: 'Your current booking is already the earliest available.' }];
  if (!slot) return [409, { error: 'Sorry, someone else just took that slot. You are still on the standby list.' }];
  let code, body;
  db.exec('BEGIN');
  try {
    if (mine) db.prepare(`UPDATE bookings SET status='cancelled' WHERE id=?`).run(mine.id);
    [code, body] = createBooking({ barberId: s.barber_id, serviceId: s.service_id, name: s.name, phone: s.phone, start: slot }, now);
    if (code !== 201) throw 0;
    db.prepare(`UPDATE standby SET status='booked' WHERE id=?`).run(s.id);
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK'); // never lose the customer's original booking
    if (code && code !== 201) return [code, body];
    throw e;
  }
  if (mine) offerGaps(mine.barber_id, s.date, now); // their old slot is now free for someone else
  return [201, body];
}

// Demo tools (only with DEMO_MODE=1): fill today with a realistic queue around "now", or wipe everything.
function seedDemo(now = Date.now()) {
  const q = Math.ceil(now / (15 * C.MIN)) * 15 * C.MIN; // next quarter hour
  const rows = [
    // barber, service, name, start (min from q), status, started (min ago, for in_chair)
    [1, 'deal', 'Kamran', -30, 'in_chair', 10], [1, 'cut', 'Saad', 15, 'arrived'], [1, 'facial_white', 'Hamza', 45, 'booked'],
    [1, 'cut', 'Fahad', 75, 'booked'], [1, 'beard', 'Shoaib', 105, 'booked'],
    [2, 'cut', 'Imran', -15, 'in_chair', 15], [2, 'beard', 'Omer', 30, 'booked'], [3, 'facial', 'Hassan', 60, 'booked'],
    [1, 'deal', 'Zain', -180, 'done'], [1, 'cut', 'Ahmed', -120, 'done'], [2, 'cut', 'Danish', -150, 'done'], [3, 'cut', 'Waqas', -90, 'done'],
  ];
  const ins = db.prepare(`INSERT INTO bookings (token,barber_id,service_id,name,phone,start,minutes,price,status,started_at,finished_at,reminded,created_at)
    VALUES (?,?,?,?,?,?,?,?,?,?,?,1,?)`);
  rows.forEach(([bid, sid, name, off, status, ago], i) => {
    const service = serviceOf(sid), start = q + off * C.MIN;
    const started = status === 'in_chair' ? now - ago * C.MIN : status === 'done' ? start : null;
    ins.run(crypto.randomBytes(12).toString('hex'), bid, sid, name, DEMO_PHONE + String(i).padStart(2, '0'), start, service.minutes,
      C.price(service, barberById(bid)), status, started, status === 'done' ? start + service.minutes * C.MIN : null, now - 3600_000);
  });
  return rows.length;
}

const ADMIN_ACTIONS = {
  arrive: [`'booked'`, `status='arrived'`],
  start: [`'booked','arrived'`, `status='in_chair', started_at=:now`],
  done: [`'in_chair'`, `status='done', finished_at=:now`],
  no_show: [`'booked','arrived'`, `status='no_show'`],
  cancel: [`'booked','arrived'`, `status='cancelled'`],
};

// Dashboard: mark a barber off (or back on) for today or a later day. Their bookings that day are only
// cancelled when the counter presses "Cancel and WhatsApp" (cancel: true), so a mis-tap loses nothing.
function setOff({ barberId, date, off, cancel }, now = Date.now()) {
  const barber = barberById(barberId);
  if (!barber || !validDate(date)) return [400, { error: 'Choose a barber and a day.' }];
  if (date < C.dateOf(now)) return [400, { error: 'Past days cannot be changed.' }];
  if (off === false) {
    db.prepare('DELETE FROM days_off WHERE barber_id=? AND date=?').run(barber.id, date);
    return [200, { ok: true }];
  }
  db.prepare('INSERT OR IGNORE INTO days_off (barber_id, date) VALUES (?,?)').run(barber.id, date);
  if (!cancel) return [200, { ok: true }];
  const rows = db.prepare(`SELECT * FROM bookings WHERE barber_id=? AND start>=? AND start<? AND status IN ('booked','arrived')`)
    .all(barber.id, C.dayStart(date), C.dayStart(date) + DAY);
  for (const b of rows) {
    db.prepare(`UPDATE bookings SET status='cancelled' WHERE id=?`).run(b.id);
    const link = `${BASE_URL}/?service=${b.service_id}`;
    whatsapp(b.phone, `Assalam o Alaikum ${b.name}, sorry: ${barber.name} is not available on ${fmtDay(b.start)}, so your ${serviceOf(b.service_id).name} booking has been cancelled. Please book another barber or day here: ${link}`,
      ['barber_off', [b.name, barber.name, fmtDay(b.start), serviceOf(b.service_id).name, link]]);
  }
  return [200, { ok: true, cancelled: rows.length }];
}

function ics(barberId) {
  const stamp = (ms) => new Date(ms).toISOString().replace(/[-:]/g, '').slice(0, 15) + 'Z';
  const esc = (s) => String(s).replace(/[\\;,]/g, (c) => '\\' + c);
  const rows = db
    .prepare(`SELECT * FROM bookings WHERE barber_id=? AND start>=? AND status NOT IN ('cancelled','no_show')`)
    .all(barberId, Date.now() - 7 * 24 * 60 * C.MIN);
  const events = rows.map((b) =>
    ['BEGIN:VEVENT', `UID:booking-${b.id}@salon`, `DTSTAMP:${stamp(b.created_at)}`, `DTSTART:${stamp(b.start)}`,
      `DTEND:${stamp(b.start + b.minutes * C.MIN)}`, `SUMMARY:${esc(serviceOf(b.service_id).name + ' - ' + b.name)}`,
      `DESCRIPTION:${esc(`+${b.phone} · Rs ${b.price} · ${b.status}`)}`, 'END:VEVENT'].join('\r\n'));
  return ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Salon//Bookings//EN', `X-WR-CALNAME:${barberById(barberId).name} bookings`, ...events, 'END:VCALENDAR'].join('\r\n');
}

const STATIC = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webmanifest': 'application/manifest+json' };
const PUBLIC = path.join(__dirname, 'public');
// "My bookings": phone + the name used when booking. View-only (no token, so no cancel), and the same
// answer for a wrong number or a wrong name, so it doesn't reveal who has booked.
const lookups = new Map(); // ip -> [count, windowStart]
function lookupBookings(body, ip, now = Date.now()) {
  const [n, since] = lookups.get(ip) || [0, now];
  const fresh = now - since > 10 * C.MIN;
  if (!fresh && n >= 10) return [429, { error: 'Too many tries. Please wait 10 minutes and try again.' }];
  lookups.set(ip, fresh ? [1, now] : [n + 1, since]);
  if (lookups.size > 5000) lookups.clear(); // shortcut: crude memory cap, fine for one salon
  const phone = C.normalizePhone(body.phone);
  const name = String(body.name || '').trim().toLowerCase().replace(/\s+/g, ' ');
  if (!phone || name.length < 2) return [400, { error: 'Enter your WhatsApp number and the name you booked with.' }];
  const same = (b) => b.name.trim().toLowerCase().replace(/\s+/g, ' ') === name;
  const from = C.dayStart(C.dateOf(now));
  const upcoming = db.prepare(`SELECT * FROM bookings WHERE phone=? AND start>=? AND ${ACTIVE} ORDER BY start`).all(phone, from).filter(same);
  const past = db.prepare(`SELECT * FROM bookings WHERE phone=? AND NOT (start>=? AND ${ACTIVE}) ORDER BY start DESC LIMIT 200`).all(phone, from).filter(same).slice(0, 20);
  return [200, {
    upcoming: upcoming.map((b) => { const { id, name: _, ...v } = bookingView(b, now); return v; }),
    past: past.map((b) => ({ start: b.start, status: b.status, price: b.price, barber: barberById(b.barber_id).name, service: serviceOf(b.service_id).name })),
  }];
}

// Owner's history: per-day and per-barber totals between two dates (inclusive). Earnings count only finished ("done") bookings.
function report(from, to) {
  const rows = db.prepare('SELECT barber_id, start, status, price FROM bookings WHERE start>=? AND start<?').all(C.dayStart(from), C.dayStart(to) + 24 * 60 * C.MIN);
  const blank = () => ({ done: 0, earned: 0, noShow: 0, cancelled: 0 });
  const add = (t, b) => { if (b.status === 'done') { t.done++; t.earned += b.price; } else if (b.status === 'no_show') t.noShow++; else if (b.status === 'cancelled') t.cancelled++; };
  const days = new Map(), barbers = new Map(C.config.barbers.map((b) => [b.id, { id: b.id, name: b.name, ...blank() }])), totals = blank();
  for (const b of rows) {
    const d = C.dateOf(b.start);
    if (!days.has(d)) days.set(d, { date: d, ...blank() });
    add(days.get(d), b); add(totals, b);
    if (barbers.has(b.barber_id)) add(barbers.get(b.barber_id), b);
  }
  return { from, to, totals, barbers: [...barbers.values()], days: [...days.values()].sort((a, b) => b.date.localeCompare(a.date)) };
}

async function handle(req, res) {
  const url = new URL(req.url, 'http://x');
  const p = url.pathname;
  const q = Object.fromEntries(url.searchParams);
  const date = validDate(q.date) ? q.date : C.dateOf(Date.now());
  let m;

  if (p === '/api/menu') {
    return send(res, 200, {
      salonName: C.config.salonName, whatsapp: Boolean(process.env.WA_TOKEN && process.env.WA_PHONE_ID), phone: C.config.phone, landline: C.config.landline, demo: DEMO_MODE, open: C.config.open, close: C.config.close, graceMin: C.GRACE_MIN, today: C.dateOf(Date.now()), solo: C.SOLO, maxServices: C.MAX_SERVICES,
      owner: C.config.barbers.find((b) => b.owner).name, barbers: C.config.barbers.map(({ id, name, level }) => ({ id, name, level })),
      services: C.config.services.map((s) => ({ ...s, prices: Object.fromEntries(C.config.barbers.map((b) => [b.id, C.price(s, b)])) })),
    });
  }
  if (p === '/api/status') return send(res, 200, publicStatus(date));
  if (p === '/api/slots') {
    const barber = barberById(q.barber), service = bookable(q.service);
    if (!barber || !service) return send(res, 400, { error: 'bad barber or service' });
    const firsts = Object.fromEntries(C.config.barbers.map((b) => [b.id, firstSlot(b.id, service.id, date)]));
    const alt = C.alternative(firsts, barber.id);
    return send(res, 200, {
      slots: openSlots(barber.id, date, service.minutes),
      off: isOff(barber.id, date),
      alt: alt && { ...alt, name: barberById(alt.barberId).name, level: barberById(alt.barberId).level, price: C.price(service, barberById(alt.barberId)) },
    });
  }
  if (p === '/api/lookup' && req.method === 'POST') {
    // Render adds the real client address as the last X-Forwarded-For entry; earlier entries can be faked
    const ip = String(req.headers['x-forwarded-for'] || '').split(',').pop().trim() || req.socket.remoteAddress;
    const [code, body] = lookupBookings(await readJson(req), ip);
    return send(res, code, body);
  }
  if (p === '/api/bookings' && req.method === 'POST') {
    const [code, body] = createBooking(await readJson(req));
    return send(res, code, body);
  }
  if (p === '/api/standby' && req.method === 'POST') {
    const [code, body] = joinStandby(await readJson(req));
    return send(res, code, body);
  }
  if ((m = p.match(/^\/api\/standby\/(\d+)(\/claim)?$/))) {
    const s = db.prepare('SELECT * FROM standby WHERE id=?').get(Number(m[1]));
    if (!s || !q.t || s.token !== q.t) return send(res, 404, { error: 'Standby entry not found' });
    if (m[2] && req.method === 'POST') {
      const [code, body] = claimStandby(s);
      return send(res, code, body);
    }
    return send(res, 200, { name: s.name, status: s.status, barber: barberById(s.barber_id).name, service: serviceOf(s.service_id).name,
      slot: s.status === 'waiting' ? firstSlot(s.barber_id, s.service_id, s.date) ?? null : null });
  }
  if ((m = p.match(/^\/api\/bookings\/(\d+)$/))) {
    const b = findBooking(m[1], q.t);
    return b ? send(res, 200, bookingView(b)) : send(res, 404, { error: 'Booking not found' });
  }
  if ((m = p.match(/^\/api\/bookings\/(\d+)\/cancel$/)) && req.method === 'POST') {
    const b = findBooking(m[1], q.t);
    if (!b) return send(res, 404, { error: 'Booking not found' });
    const r = db.prepare(`UPDATE bookings SET status='cancelled' WHERE id=? AND status IN ('booked','arrived')`).run(b.id);
    if (r.changes) offerGaps(b.barber_id, C.dateOf(b.start));
    return r.changes ? send(res, 200, { ok: true }) : send(res, 409, { error: 'This booking can no longer be cancelled.' });
  }
  if ((m = p.match(/^\/api\/calendar\/(\d+)\.ics$/))) {
    if (!pinOk(q.pin) || !barberById(m[1])) return send(res, 403, { error: 'forbidden' });
    return send(res, 200, ics(Number(m[1])), 'text/calendar; charset=utf-8');
  }
  if (p.startsWith('/api/admin/')) {
    if (!pinOk(req.headers['x-pin'])) return send(res, 401, { error: 'Wrong PIN' });
    if ((m = p.match(/^\/api\/admin\/demo\/(seed|clear)$/)) && req.method === 'POST') {
      if (!DEMO_MODE) return send(res, 403, { error: 'Demo tools are off (set DEMO_MODE=1 to use them).' });
      if (m[1] === 'seed') return send(res, 200, { added: seedDemo() });
      db.exec('DELETE FROM bookings; DELETE FROM standby;');
      return send(res, 200, { ok: true });
    }
    if (p === '/api/admin/push/key') return send(res, 200, { key: push.b64u(PUSH_KEYS.publicRaw) });
    if (p === '/api/admin/push/subscribe' && req.method === 'POST') {
      const { endpoint, keys } = await readJson(req);
      if (!/^https:\/\//.test(endpoint || '') || !keys?.p256dh || !keys?.auth) return send(res, 400, { error: 'Bad subscription' });
      db.prepare('INSERT OR REPLACE INTO push_subs (endpoint,p256dh,auth,created_at) VALUES (?,?,?,?)').run(endpoint, keys.p256dh, keys.auth, Date.now());
      return send(res, 200, { ok: true });
    }
    if (p === '/api/admin/push/unsubscribe' && req.method === 'POST') {
      db.prepare('DELETE FROM push_subs WHERE endpoint=?').run(String((await readJson(req)).endpoint));
      return send(res, 200, { ok: true });
    }
    if (p === '/api/admin/push/test' && req.method === 'POST') {
      await notifyOwner({ title: 'Booking alerts are on ✅', body: 'You will get a notification like this for every new booking.', tag: 'test' });
      return send(res, 200, { ok: true });
    }
    if (p === '/api/admin/new') { // bookings made since the dashboard last checked, any day, for the new-booking alert
      const since = Number(q.since) || Date.now();
      const rows = db.prepare('SELECT * FROM bookings WHERE created_at>? ORDER BY created_at LIMIT 50').all(since);
      return send(res, 200, { now: Date.now(), items: rows.map((b) => ({ id: b.id, name: b.name, start: b.start, price: b.price, created_at: b.created_at,
        barber: barberById(b.barber_id).name, service: serviceOf(b.service_id).name })) });
    }
    if (p === '/api/admin/report') {
      if (!validDate(q.from) || !validDate(q.to) || q.from > q.to) return send(res, 400, { error: 'Pick a valid From and To date' });
      if (C.dayStart(q.to) - C.dayStart(q.from) > 366 * 24 * 60 * C.MIN) return send(res, 400, { error: 'Pick a range of one year or less' });
      return send(res, 200, report(q.from, q.to));
    }
    if (p === '/api/admin/day') {
      return send(res, 200, C.config.barbers.map((barber) => {
        const from = C.dayStart(date);
        const est = new Map(timeline(barber.id, date).map((b) => [b.id, b]));
        const all = db.prepare('SELECT * FROM bookings WHERE barber_id=? AND start>=? AND start<? ORDER BY start').all(barber.id, from, from + 24 * 60 * C.MIN);
        return { id: barber.id, name: barber.name, off: isOff(barber.id, date), bookings: all.map(({ token, ...b }) => ({ ...b, estStart: est.get(b.id)?.estStart ?? null })) };
      }));
    }
    if (p === '/api/admin/off' && req.method === 'POST') {
      const [code, body] = setOff(await readJson(req));
      return send(res, code, body);
    }
    if ((m = p.match(/^\/api\/admin\/bookings\/(\d+)\/(\w+)$/)) && req.method === 'POST' && ADMIN_ACTIONS[m[2]]) {
      const [from, set] = ADMIN_ACTIONS[m[2]];
      const r = db.prepare(`UPDATE bookings SET ${set} WHERE id=:id AND status IN (${from})`).run({ id: Number(m[1]), ...(set.includes(':now') && { now: Date.now() }) });
      const b = db.prepare('SELECT * FROM bookings WHERE id=?').get(Number(m[1]));
      if (r.changes) offerGaps(b.barber_id, C.dateOf(b.start)); // cancel, no-show or finishing early can free time
      if (r.changes && m[2] === 'no_show') sendNoShow(b);
      return r.changes ? send(res, 200, { ok: true }) : send(res, 409, { error: 'Not allowed from the current status' });
    }
    return send(res, 404, { error: 'not found' });
  }

  // static files
  const file = path.normalize(path.join(PUBLIC, p === '/' ? 'index.html' : p));
  if (!file.startsWith(PUBLIC + path.sep) || !STATIC[path.extname(file)] || !fs.existsSync(file)) return send(res, 404, 'Not found', 'text/plain');
  send(res, 200, process.env.DEMO_BRAND === '1' && /\.(html|webmanifest)$/.test(file) ? demoBrand(fs.readFileSync(file, 'utf8')) : fs.readFileSync(file), STATIC[path.extname(file)]);
}

// Swap Atif's name, links and preview picture out of the pages, and mark every page as a demo.
const demoBrand = (html) => html
  .replace(`ATIF'S <span>HAIR STUDIO</span>`, 'DEMO <span>SALON</span>')
  .replace(`<span class="a">Atif's</span><span class="b">Hair Studio</span>`, '<span class="a">Demo</span><span class="b">Salon</span>')
  .replace(/Atif's Hair Studio|Atif Salon/g, 'Demo Salon')
  .replace(/https:\/\/atif-salon\.onrender\.com\//g, `${BASE_URL}/`)
  .replace(/<meta property="og:image"[^>]*>/, '')
  .replace(/<body([^>]*)>/, '<body$1><div style="position:fixed;bottom:12px;left:12px;z-index:99;padding:4px 10px;border-radius:999px;background:#c8102e;color:#fff;font:600 12px system-ui">DEMO · sample data</div>');

if (require.main === module) {
  http
    .createServer((req, res) => handle(req, res).catch((e) => (console.error(e), send(res, 400, { error: 'Bad request' }))))
    .listen(PORT, () => console.log(`${C.config.salonName} running on ${BASE_URL}  (admin: ${BASE_URL}/admin.html)`));
  setInterval(tick, 30_000);
  tick();
}

module.exports = { setOff, isOff, report, notifyOwner, lookupBookings, waBody, tick, createBooking, joinStandby, claimStandby, seedDemo, whatsapp, db };
