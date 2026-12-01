const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');
const C = require('./core');

const PORT = Number(process.env.PORT) || 3000;
const BASE_URL = process.env.BASE_URL || `http://localhost:${PORT}`;
const REMINDER_MIN = Number(process.env.REMINDER_MINUTES) || 30;
const ADMIN_PIN = process.env.ADMIN_PIN || '1234';
if (!process.env.ADMIN_PIN) console.warn('!! ADMIN_PIN not set, using 1234. Set it before going live.');

const db = new DatabaseSync(process.env.DB_FILE || path.join(__dirname, 'salon.db'));
db.exec(`CREATE TABLE IF NOT EXISTS bookings (
  id INTEGER PRIMARY KEY, token TEXT NOT NULL, barber_id INTEGER NOT NULL, service_id TEXT NOT NULL,
  name TEXT NOT NULL, phone TEXT NOT NULL, start INTEGER NOT NULL, minutes INTEGER NOT NULL, price INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'booked', started_at INTEGER, finished_at INTEGER, reminded INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL);
  CREATE INDEX IF NOT EXISTS bookings_day ON bookings(barber_id, start);`);

const ACTIVE = `status IN ('booked','arrived','in_chair')`;
const barberById = (id) => C.config.barbers.find((b) => b.id === Number(id));
const serviceById = (id) => C.config.services.find((s) => s.id === id);
const fmtTime = (ms) => new Date(ms).toLocaleTimeString('en-PK', { timeZone: 'Asia/Karachi', hour: 'numeric', minute: '2-digit' });
const fmtDay = (ms) => new Date(ms).toLocaleDateString('en-PK', { timeZone: 'Asia/Karachi', weekday: 'short', day: 'numeric', month: 'short' });

function timeline(barberId, date, now = Date.now()) {
  const from = C.dayStart(date);
  const rows = db
    .prepare(`SELECT * FROM bookings WHERE barber_id=? AND start>=? AND start<? AND ${ACTIVE}`)
    .all(barberId, from, from + 24 * 60 * C.MIN);
  return C.estimate(rows, now);
}

// WhatsApp Cloud API. Messages outside a 24h customer window must use an approved template in production.
async function whatsapp(phone, text) {
  const { WA_TOKEN, WA_PHONE_ID } = process.env;
  if (!WA_TOKEN || !WA_PHONE_ID) return console.log(`[whatsapp:dev] -> +${phone}\n${text}\n`);
  try {
    const r = await fetch(`https://graph.facebook.com/v21.0/${WA_PHONE_ID}/messages`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${WA_TOKEN}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ messaging_product: 'whatsapp', to: phone, type: 'text', text: { body: text } }),
    });
    if (!r.ok) console.error('[whatsapp] failed', r.status, await r.text());
  } catch (e) {
    console.error('[whatsapp] error', e.message);
  }
}
const trackLink = (b) => `${BASE_URL}/track.html?id=${b.id}&t=${b.token}`;

// Every 30s: auto no-show after the grace period, and send the "your turn is coming" reminder.
function tick(now = Date.now()) {
  const today = C.dateOf(now);
  for (const barber of C.config.barbers) {
    const est = timeline(barber.id, today, now);
    for (const b of C.noShows(est, now)) {
      db.prepare(`UPDATE bookings SET status='no_show' WHERE id=? AND status='booked'`).run(b.id);
      whatsapp(b.phone, `Assalam o Alaikum ${b.name}, ${barber.name} waited ${C.GRACE_MIN} minutes past your turn, so the next customer has been called. You can book again anytime: ${BASE_URL}`);
    }
    for (const b of timeline(barber.id, today, now)) {
      if (b.status === 'booked' && !b.reminded && b.estStart - now <= REMINDER_MIN * C.MIN) {
        db.prepare('UPDATE bookings SET reminded=1 WHERE id=?').run(b.id);
        whatsapp(b.phone, `Reminder: your ${serviceById(b.service_id).name} with ${barber.name} is at about ${fmtTime(b.estStart)}. Please arrive on time; we hold your turn for ${C.GRACE_MIN} minutes.\nLive status: ${trackLink(b)}`);
      }
    }
  }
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
      nextSlot: C.slots(est, date, 30, now)[0] || null,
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
    barber: barberById(b.barber_id).name, service: serviceById(b.service_id).name,
    estStart: idx >= 0 ? est[idx].estStart : null, ahead: idx >= 0 ? idx : null,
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

async function createBooking(body, now = Date.now()) {
  const barber = barberById(body.barberId);
  const service = serviceById(body.serviceId);
  const phone = C.normalizePhone(body.phone);
  const name = String(body.name || '').trim().slice(0, 40);
  const start = Number(body.start);
  if (!barber || !service) return [400, { error: 'Choose a barber and a service.' }];
  if (name.length < 2) return [400, { error: 'Please enter your name.' }];
  if (!phone) return [400, { error: 'Enter a valid Pakistani mobile number, e.g. 0300 1234567.' }];
  const date = C.dateOf(start);
  if (!C.slots(timeline(barber.id, date, now), date, service.minutes, now).includes(start))
    return [409, { error: 'That slot was just taken. Please pick another.' }];
  const from = C.dayStart(date);
  if (db.prepare(`SELECT 1 FROM bookings WHERE phone=? AND start>=? AND start<? AND ${ACTIVE}`).get(phone, from, from + 24 * 60 * C.MIN))
    return [409, { error: 'You already have a booking that day. Cancel it first to rebook.' }];

  const token = crypto.randomBytes(12).toString('hex');
  const { lastInsertRowid } = db
    .prepare('INSERT INTO bookings (token,barber_id,service_id,name,phone,start,minutes,price,created_at) VALUES (?,?,?,?,?,?,?,?,?)')
    .run(token, barber.id, service.id, name, phone, start, service.minutes, C.price(service, barber), now);
  const b = db.prepare('SELECT * FROM bookings WHERE id=?').get(lastInsertRowid);
  whatsapp(phone, `Assalam o Alaikum ${name}! Your booking at ${C.config.salonName} is confirmed.\n${service.name} with ${barber.name}\n${fmtDay(start)}, ${fmtTime(start)} · Rs ${b.price}\nWe hold your turn for ${C.GRACE_MIN} minutes. Track your turn live or cancel: ${trackLink(b)}`);
  return [201, { id: b.id, token }];
}

const ADMIN_ACTIONS = {
  arrive: [`'booked'`, `status='arrived'`],
  start: [`'booked','arrived'`, `status='in_chair', started_at=:now`],
  done: [`'in_chair'`, `status='done', finished_at=:now`],
  no_show: [`'booked','arrived'`, `status='no_show'`],
  cancel: [`'booked','arrived'`, `status='cancelled'`],
};

function ics(barberId) {
  const stamp = (ms) => new Date(ms).toISOString().replace(/[-:]/g, '').slice(0, 15) + 'Z';
  const esc = (s) => String(s).replace(/[\\;,]/g, (c) => '\\' + c);
  const rows = db
    .prepare(`SELECT * FROM bookings WHERE barber_id=? AND start>=? AND status NOT IN ('cancelled','no_show')`)
    .all(barberId, Date.now() - 7 * 24 * 60 * C.MIN);
  const events = rows.map((b) =>
    ['BEGIN:VEVENT', `UID:booking-${b.id}@salon`, `DTSTAMP:${stamp(b.created_at)}`, `DTSTART:${stamp(b.start)}`,
      `DTEND:${stamp(b.start + b.minutes * C.MIN)}`, `SUMMARY:${esc(serviceById(b.service_id).name + ' - ' + b.name)}`,
      `DESCRIPTION:${esc(`+${b.phone} · Rs ${b.price} · ${b.status}`)}`, 'END:VEVENT'].join('\r\n'));
  return ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Salon//Bookings//EN', `X-WR-CALNAME:${barberById(barberId).name} bookings`, ...events, 'END:VCALENDAR'].join('\r\n');
}

const STATIC = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript' };
const PUBLIC = path.join(__dirname, 'public');

async function handle(req, res) {
  const url = new URL(req.url, 'http://x');
  const p = url.pathname;
  const q = Object.fromEntries(url.searchParams);
  const date = validDate(q.date) ? q.date : C.dateOf(Date.now());
  let m;

  if (p === '/api/menu') {
    return send(res, 200, {
      salonName: C.config.salonName, open: C.config.open, close: C.config.close, graceMin: C.GRACE_MIN, today: C.dateOf(Date.now()),
      barbers: C.config.barbers.map(({ id, name, level }) => ({ id, name, level })),
      services: C.config.services.map((s) => ({ ...s, prices: Object.fromEntries(C.config.barbers.map((b) => [b.id, C.price(s, b)])) })),
    });
  }
  if (p === '/api/status') return send(res, 200, publicStatus(date));
  if (p === '/api/slots') {
    const barber = barberById(q.barber), service = serviceById(q.service);
    if (!barber || !service) return send(res, 400, { error: 'bad barber or service' });
    return send(res, 200, C.slots(timeline(barber.id, date), date, service.minutes, Date.now()));
  }
  if (p === '/api/bookings' && req.method === 'POST') {
    const [code, body] = await createBooking(await readJson(req));
    return send(res, code, body);
  }
  if ((m = p.match(/^\/api\/bookings\/(\d+)$/))) {
    const b = findBooking(m[1], q.t);
    return b ? send(res, 200, bookingView(b)) : send(res, 404, { error: 'Booking not found' });
  }
  if ((m = p.match(/^\/api\/bookings\/(\d+)\/cancel$/)) && req.method === 'POST') {
    const b = findBooking(m[1], q.t);
    if (!b) return send(res, 404, { error: 'Booking not found' });
    const r = db.prepare(`UPDATE bookings SET status='cancelled' WHERE id=? AND status IN ('booked','arrived')`).run(b.id);
    return r.changes ? send(res, 200, { ok: true }) : send(res, 409, { error: 'This booking can no longer be cancelled.' });
  }
  if ((m = p.match(/^\/api\/calendar\/(\d+)\.ics$/))) {
    if (!pinOk(q.pin) || !barberById(m[1])) return send(res, 403, { error: 'forbidden' });
    return send(res, 200, ics(Number(m[1])), 'text/calendar; charset=utf-8');
  }
  if (p.startsWith('/api/admin/')) {
    if (!pinOk(req.headers['x-pin'])) return send(res, 401, { error: 'Wrong PIN' });
    if (p === '/api/admin/day') {
      return send(res, 200, C.config.barbers.map((barber) => {
        const from = C.dayStart(date);
        const est = new Map(timeline(barber.id, date).map((b) => [b.id, b]));
        const all = db.prepare('SELECT * FROM bookings WHERE barber_id=? AND start>=? AND start<? ORDER BY start').all(barber.id, from, from + 24 * 60 * C.MIN);
        return { id: barber.id, name: barber.name, bookings: all.map(({ token, ...b }) => ({ ...b, estStart: est.get(b.id)?.estStart ?? null })) };
      }));
    }
    if ((m = p.match(/^\/api\/admin\/bookings\/(\d+)\/(\w+)$/)) && req.method === 'POST' && ADMIN_ACTIONS[m[2]]) {
      const [from, set] = ADMIN_ACTIONS[m[2]];
      const r = db.prepare(`UPDATE bookings SET ${set} WHERE id=:id AND status IN (${from})`).run({ id: Number(m[1]), ...(set.includes(':now') && { now: Date.now() }) });
      return r.changes ? send(res, 200, { ok: true }) : send(res, 409, { error: 'Not allowed from the current status' });
    }
    return send(res, 404, { error: 'not found' });
  }

  // static files
  const file = path.normalize(path.join(PUBLIC, p === '/' ? 'index.html' : p));
  if (!file.startsWith(PUBLIC + path.sep) || !STATIC[path.extname(file)] || !fs.existsSync(file)) return send(res, 404, 'Not found', 'text/plain');
  send(res, 200, fs.readFileSync(file), STATIC[path.extname(file)]);
}

if (require.main === module) {
  http
    .createServer((req, res) => handle(req, res).catch((e) => (console.error(e), send(res, 400, { error: 'Bad request' }))))
    .listen(PORT, () => console.log(`${C.config.salonName} running on ${BASE_URL}  (admin: ${BASE_URL}/admin.html)`));
  setInterval(tick, 30_000);
  tick();
}

module.exports = { tick, createBooking, db };
