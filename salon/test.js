const test = require('node:test');
const assert = require('node:assert');
const C = require('./core');

const M = C.MIN;
const day = '2026-12-01';
const at = (hh, mm = 0) => C.dayStart(day) + (hh * 60 + mm) * M;
const bk = (id, start, minutes, status = 'booked', extra = {}) => ({ id, start, minutes, status, ...extra });

test('dates are in Pakistan time', () => {
  assert.strictEqual(new Date(at(11)).toISOString(), '2026-12-01T06:00:00.000Z');
  assert.strictEqual(C.dateOf(at(23, 59)), day);
});

test("prices follow Atif's rate list: he charges more for cut and beard only", () => {
  const svc = (id) => C.config.services.find((s) => s.id === id);
  const [atif, , usman] = C.config.barbers;
  assert.deepStrictEqual([C.price(svc('cut'), atif), C.price(svc('cut'), usman)], [500, 400]);
  assert.deepStrictEqual([C.price(svc('beard'), atif), C.price(svc('beard'), usman)], [300, 250]);
  assert.strictEqual(C.price(svc('facial_hydra'), atif), C.price(svc('facial_hydra'), usman));
});

test('phone normalisation', () => {
  assert.strictEqual(C.normalizePhone('0300 1234567'), '923001234567');
  assert.strictEqual(C.normalizePhone('+92-300-1234567'), '923001234567');
  assert.strictEqual(C.normalizePhone('12345'), null);
});

test('running late pushes the queue back', () => {
  const now = at(12, 10);
  const est = C.estimate([bk(2, at(12, 30), 30), bk(1, at(12), 45, 'in_chair', { started_at: at(12) })], now);
  assert.deepStrictEqual(est.map((b) => b.id), [1, 2]);
  assert.strictEqual(est[1].estStart, at(12, 45)); // 12:30 booking now starts at 12:45
  assert.strictEqual(C.freeIn(est, now), 65); // busy until 13:15
});

test('late customer is held 15 min, then marked no-show', () => {
  const list = [bk(1, at(12), 30)];
  assert.strictEqual(C.noShows(C.estimate(list, at(12, 15)), at(12, 15)).length, 0);
  assert.strictEqual(C.noShows(C.estimate(list, at(12, 16)), at(12, 16)).length, 1);
});

test('grace counts from the real turn, not the booked time, when the barber is behind', () => {
  const now = at(12, 40);
  const list = [bk(1, at(12), 50, 'in_chair', { started_at: at(12) }), bk(2, at(12, 15), 30)];
  assert.strictEqual(C.noShows(C.estimate(list, now), now).length, 0);
});

test('slots skip taken and delayed time', () => {
  const now = at(10);
  const est = C.estimate([bk(1, at(11), 30)], now);
  const s = C.slots(est, day, 30, now);
  assert.strictEqual(s[0], at(11, 30));
  assert.ok(!s.includes(at(11, 15)));
  assert.strictEqual(s.at(-1), at(22, 30));
});

test('server: book, remind before turn, auto no-show after grace', async () => {
  process.env.DB_FILE = ':memory:';
  const logs = [];
  const orig = console.log;
  console.log = (m) => logs.push(String(m));
  const { tick, createBooking, db } = require('./server');
  const now = at(11, 50);
  const [code, { id }] = await createBooking({ barberId: 1, serviceId: 'cut', start: at(12), name: 'Ali', phone: '03001234567' }, now);
  assert.strictEqual(code, 201);
  tick(at(11, 50)); // 10 min before -> reminder (default 30 min lead)
  tick(at(12, 14)); // inside grace -> still booked
  assert.strictEqual(db.prepare('SELECT status FROM bookings WHERE id=?').get(id).status, 'booked');
  tick(at(12, 16)); // past grace -> no-show
  console.log = orig;
  assert.strictEqual(db.prepare('SELECT status FROM bookings WHERE id=?').get(id).status, 'no_show');
  assert.strictEqual(logs.filter((l) => l.includes('Reminder')).length, 1);
  assert.ok(logs.some((l) => l.includes('next customer has been called')));
});

test('suggests another barber only when meaningfully earlier', () => {
  assert.deepStrictEqual(C.alternative({ 1: at(19), 2: at(15), 3: at(16) }, 1), { barberId: 2, at: at(15) });
  assert.deepStrictEqual(C.alternative({ 1: undefined, 2: at(15) }, 1), { barberId: 2, at: at(15) }); // Atif full
  assert.strictEqual(C.alternative({ 1: at(15), 2: at(14, 45) }, 1), null); // only 15 min earlier
});

const captureWhatsapp = () => {
  const logs = [], orig = console.log;
  console.log = (m) => logs.push(String(m));
  return { logs, stop: () => (console.log = orig) };
};

test('standby: freed slot is offered, first tap moves the later booking earlier', () => {
  const { tick, createBooking, joinStandby, claimStandby, db } = require('./server');
  const w = captureWhatsapp();
  const t0 = at(10, 50);
  createBooking({ barberId: 1, serviceId: 'facial_white', start: at(11), name: 'Hamza', phone: '03111111111' }, t0); // 11:00-11:45
  const [, sara] = createBooking({ barberId: 1, serviceId: 'cut', start: at(12), name: 'Sara', phone: '03222222222' }, t0);
  assert.strictEqual(joinStandby({ barberId: 1, serviceId: 'cut', date: day, name: 'Sara', phone: '03222222222' }, t0)[0], 201);
  assert.strictEqual(joinStandby({ barberId: 1, serviceId: 'cut', date: day, name: 'Sara', phone: '03222222222' }, t0)[0], 409);

  tick(at(11, 16)); // Hamza no-show frees 11:30
  w.stop();
  assert.ok(w.logs.some((l) => l.includes('just got free at') && l.includes('standby.html')));

  const s = db.prepare(`SELECT * FROM standby WHERE phone='923222222222'`).get();
  assert.strictEqual(claimStandby(s, at(11, 17))[0], 201);
  assert.strictEqual(db.prepare('SELECT status FROM bookings WHERE id=?').get(sara.id).status, 'cancelled');
  const moved = db.prepare(`SELECT * FROM bookings WHERE phone='923222222222' AND status='booked'`).get();
  assert.strictEqual(moved.start, at(11, 30));
  assert.strictEqual(claimStandby(db.prepare('SELECT * FROM standby WHERE id=?').get(s.id), at(11, 18))[0], 409); // can't reuse
});

test('rebooking nudge: once, ~3 weeks after a visit, never for old history', () => {
  const { tick, db } = require('./server');
  const now = at(14);
  const ins = db.prepare(`INSERT INTO bookings (token,barber_id,service_id,name,phone,start,minutes,price,status,finished_at,created_at)
    VALUES ('x',2,'cut',?,?,?,30,400,'done',?,0)`);
  ins.run('Recent', '923333333333', now - 22 * 864e5, now - 22 * 864e5);
  ins.run('Ancient', '923444444444', now - 90 * 864e5, now - 90 * 864e5);
  const w = captureWhatsapp();
  tick(now);
  tick(now + 60_000);
  w.stop();
  const nudges = w.logs.filter((l) => l.includes('Book in one tap'));
  assert.strictEqual(nudges.length, 1);
  assert.ok(nudges[0].includes('Recent') && nudges[0].includes('?barber=2&service=cut'));
});

test('demo sample day: fills the queue, never messages its fake customers', () => {
  const { seedDemo, tick, db } = require('./server');
  const before = db.prepare('SELECT COUNT(*) n FROM bookings').get().n;
  const now = at(15);
  assert.strictEqual(seedDemo(now), 12);
  assert.strictEqual(db.prepare('SELECT COUNT(*) n FROM bookings').get().n, before + 12);
  assert.strictEqual(db.prepare(`SELECT COUNT(*) n FROM bookings WHERE status='in_chair' AND phone LIKE '9239999999%'`).get().n, 2);
  const w = captureWhatsapp();
  tick(now + 6 * 3600_000); // hours later: sample customers get no-showed, but no WhatsApp goes to them
  w.stop();
  assert.ok(!w.logs.some((l) => l.includes('+9239999999')));
  assert.ok(db.prepare(`SELECT COUNT(*) n FROM bookings WHERE status='no_show' AND phone LIKE '9239999999%'`).get().n > 0);
});

test('production sends approved templates with params in order; dev sends plain text', () => {
  const { waBody } = require('./server');
  const tpl = ['booking_confirmed', ['Ali  Khan', 'Haircut with Atif', 'Thu, 10 Dec, 1:15 pm', 1200, 'https://x/track.html?id=1&t=a']];
  assert.strictEqual(waBody('923001234567', 'hi', tpl).type, 'text');
  process.env.WA_TEMPLATES = '1';
  const b = waBody('923001234567', 'hi', tpl);
  delete process.env.WA_TEMPLATES;
  assert.strictEqual(b.template.name, 'booking_confirmed');
  assert.deepStrictEqual(b.template.components[0].parameters.map((p) => p.text), ['Ali Khan', 'Haircut with Atif', 'Thu, 10 Dec, 1:15 pm', '1200', 'https://x/track.html?id=1&t=a']);
});

test('multi-day wedding packages are on the menu but cannot be booked as a slot', () => {
  const { createBooking } = require('./server');
  const [code] = createBooking({ barberId: 1, serviceId: 'pkg_3day', start: at(13), name: 'Ali', phone: '03005556667' }, at(12));
  assert.strictEqual(code, 400);
});

test('several services in one booking: prices and minutes add up, deals and packages go alone', () => {
  const combo = C.combine('cut,beard');
  assert.strictEqual(combo.name, 'Hair Cut + Beard');
  assert.strictEqual(combo.minutes, 45);
  assert.strictEqual(C.price(combo, C.config.barbers[1]), 650); // 400 + 250
  assert.strictEqual(C.price(combo, C.config.barbers[0]), 800); // Atif: 500 + 300
  assert.strictEqual(C.price(C.combine('cut,face_massage'), C.config.barbers[0]), 800); // Atif rate only where he has one
  assert.strictEqual(C.combine('cut,keratin').max, 8400);
  for (const bad of ['deal,beard', 'cut,deal', 'cut,pkg_gentleman', 'cut,cut', 'cut,nope', 'cut,beard,shave,style_dryer,protein,facial'])
    assert.strictEqual(C.combine(bad), undefined, bad);
  assert.strictEqual(C.combine('deal').id, 'deal');
  const { createBooking } = require('./server');
  const { db } = require('./server');
  const [code, { id }] = createBooking({ barberId: 2, serviceId: 'cut,beard', start: at(14), name: 'Ali', phone: '03005550001' }, at(12));
  assert.strictEqual(code, 201);
  assert.deepStrictEqual({ ...db.prepare('SELECT price, minutes FROM bookings WHERE id=?').get(id) }, { price: 650, minutes: 45 });
  assert.strictEqual(createBooking({ barberId: 2, serviceId: 'deal,beard', start: at(16), name: 'Ali', phone: '03005550002' }, at(12))[0], 400);
});

test('day off: no slots that day, bookings kept until the counter cancels them, then customers are told', async () => {
  const { setOff, isOff, createBooking, db } = require('./server');
  const day = C.dateOf(at(12)), now = at(11, 30);
  const [, { id }] = createBooking({ barberId: 4, serviceId: 'cut', start: at(15), name: 'Omar', phone: '03005550010' }, now);
  assert.deepStrictEqual(setOff({ barberId: 4, date: day, off: true }, now), [200, { ok: true }]);
  assert.ok(isOff(4, day) && !isOff(3, day));
  assert.strictEqual(createBooking({ barberId: 4, serviceId: 'cut', start: at(17), name: 'Ali', phone: '03005550011' }, now)[0], 409);
  assert.strictEqual(db.prepare('SELECT status FROM bookings WHERE id=?').get(id).status, 'booked'); // marking off alone cancels nothing
  const logs = []; const log = console.log; console.log = (m) => logs.push(String(m));
  const [, r] = setOff({ barberId: 4, date: day, cancel: true }, now);
  console.log = log;
  assert.strictEqual(r.cancelled, 1);
  assert.strictEqual(db.prepare('SELECT status FROM bookings WHERE id=?').get(id).status, 'cancelled');
  assert.ok(logs.some((m) => m.includes('Umer is not available') && m.includes('/?service=cut')));
  setOff({ barberId: 4, date: day, off: false }, now);
  assert.strictEqual(createBooking({ barberId: 4, serviceId: 'cut', start: at(17), name: 'Ali', phone: '03005550011' }, now)[0], 201);
  assert.strictEqual(setOff({ barberId: 4, date: C.dateOf(at(12) - 864e5), off: true }, now)[0], 400); // yesterday
});

test('my bookings: needs number + booked name, view-only, throttled', async () => {
  process.env.DB_FILE = ':memory:';
  const { createBooking, lookupBookings } = require('./server');
  const now = at(11);
  const orig = console.log; console.log = () => {};
  const [made] = await createBooking({ barberId: 2, serviceId: 'beard', start: at(21, 30), name: 'Zain  Raza', phone: '03117654321' }, now);
  console.log = orig;
  assert.strictEqual(made, 201);
  const [ok, { upcoming: list, past }] = lookupBookings({ phone: '+92 311 7654321', name: ' zain raza ' }, 'ip1', now);
  assert.strictEqual(ok, 200);
  assert.strictEqual(list.length, 1);
  assert.strictEqual(past.length, 0);
  assert.strictEqual(list[0].barber, 'Basit');
  assert.ok(!('token' in list[0]) && !('id' in list[0]) && !('phone' in list[0]));
  assert.deepStrictEqual(lookupBookings({ phone: '03117654321', name: 'Ali' }, 'ip1', now)[1], { upcoming: [], past: [] }); // wrong name looks like no bookings
  // the next day, the same booking shows under past visits once finished
  const { db } = require('./server');
  db.prepare("UPDATE bookings SET status='done' WHERE phone='923117654321'").run();
  const later = lookupBookings({ phone: '03117654321', name: 'Zain Raza' }, 'ip9', now + 24 * 60 * M)[1];
  assert.strictEqual(later.upcoming.length, 0);
  assert.deepStrictEqual(later.past.map((b) => [b.status, b.barber]), [['done', 'Basit']]);
  assert.ok(!('token' in later.past[0]) && !('phone' in later.past[0]) && !('name' in later.past[0]));
  for (let i = 0; i < 8; i++) lookupBookings({ phone: '03117654321', name: 'x' + i }, 'ip1', now);
  assert.strictEqual(lookupBookings({ phone: '03117654321', name: 'zain raza' }, 'ip1', now)[0], 429);
  assert.strictEqual(lookupBookings({ phone: '03117654321', name: 'zain raza' }, 'ip1', now + 11 * M)[0], 200);
});

test('phone alerts: new booking is pushed encrypted + signed; dead phones are removed', async () => {
  process.env.DB_FILE = ':memory:';
  const crypto = require('node:crypto');
  const http = require('node:http');
  const { createBooking, db } = require('./server');
  const phone = crypto.createECDH('prime256v1'); phone.generateKeys(); // the receiving browser's keys
  const authSecret = crypto.randomBytes(16);
  const got = [];
  let reply = 201;
  const srv = http.createServer((req, res) => {
    const parts = [];
    req.on('data', (c) => parts.push(c)).on('end', () => { got.push({ url: req.url, headers: req.headers, body: Buffer.concat(parts) }); res.writeHead(reply).end(); });
  });
  await new Promise((r) => srv.listen(0, r));
  const ep = (n) => `http://127.0.0.1:${srv.address().port}/sub/${n}`;
  for (const n of [1, 2]) db.prepare('INSERT INTO push_subs VALUES (?,?,?,?)').run(ep(n), phone.getPublicKey('base64url'), authSecret.toString('base64url'), 0);
  const orig = console.log; console.log = () => {};
  const [code] = createBooking({ barberId: 3, serviceId: 'cut', start: at(22), name: 'Imran Shah', phone: '03215556667' }, at(11));
  console.log = orig;
  assert.strictEqual(code, 201);
  for (let i = 0; i < 50 && got.length < 2; i++) await new Promise((r) => setTimeout(r, 20));
  assert.strictEqual(got.length, 2);
  const { headers, body } = got[0];
  assert.strictEqual(headers['content-encoding'], 'aes128gcm');
  // decrypt as the phone would (RFC 8291, receiver side)
  const hmac = (k, d) => crypto.createHmac('sha256', k).update(d).digest();
  const salt = body.subarray(0, 16), idlen = body[20], asPub = body.subarray(21, 21 + idlen), ct = body.subarray(21 + idlen);
  const ikm = hmac(hmac(authSecret, phone.computeSecret(asPub)), Buffer.concat([Buffer.from('WebPush: info\0'), phone.getPublicKey(), asPub, Buffer.from([1])]));
  const prk = hmac(salt, ikm);
  const d = crypto.createDecipheriv('aes-128-gcm', hmac(prk, Buffer.from('Content-Encoding: aes128gcm\0\x01')).subarray(0, 16), hmac(prk, Buffer.from('Content-Encoding: nonce\0\x01')).subarray(0, 12));
  d.setAuthTag(ct.subarray(-16));
  const plain = Buffer.concat([d.update(ct.subarray(0, -16)), d.final()]);
  assert.strictEqual(plain.at(-1), 2); // last-record padding delimiter
  const msg = JSON.parse(plain.subarray(0, -1));
  assert.strictEqual(msg.title, 'New booking for Hasham');
  assert.match(msg.body, /^Imran Shah · Hair Cut · .*10:00 pm · Rs 400$/);
  // VAPID: signed by the server key, for this push service, not expired
  const [, t, k] = headers.authorization.match(/^vapid t=([^,]+), k=(.+)$/);
  const [h64, c64, s64] = t.split('.');
  const raw = Buffer.from(k, 'base64url');
  const pub = crypto.createPublicKey({ key: { kty: 'EC', crv: 'P-256', x: raw.subarray(1, 33).toString('base64url'), y: raw.subarray(33).toString('base64url') }, format: 'jwk' });
  assert.ok(crypto.verify('sha256', Buffer.from(`${h64}.${c64}`), { key: pub, dsaEncoding: 'ieee-p1363' }, Buffer.from(s64, 'base64url')));
  const claims = JSON.parse(Buffer.from(c64, 'base64url'));
  assert.strictEqual(claims.aud, new URL(ep(1)).origin);
  assert.ok(claims.exp > Date.now() / 1000 && claims.sub);
  // a phone that turned alerts off answers 410 -> removed
  reply = 410;
  const { notifyOwner } = require('./server');
  await notifyOwner({ title: 't', body: 'b' });
  srv.close();
  assert.strictEqual(db.prepare('SELECT COUNT(*) n FROM push_subs').get().n, 0);
});

test('reports: per-day and per-barber totals count only finished bookings', () => {
  process.env.DB_FILE = ':memory:';
  const { report, db } = require('./server');
  db.exec('DELETE FROM bookings');
  const ins = db.prepare('INSERT INTO bookings (barber_id, service_id, name, phone, start, minutes, price, status, token, created_at) VALUES (?,?,?,?,?,?,?,?,?,?)');
  const d1 = Date.parse('2026-03-02T15:00:00+05:00'), d2 = Date.parse('2026-03-03T23:30:00+05:00'); // 11:30 pm still belongs to the 3rd in Karachi
  [[1, d1, 500, 'done'], [2, d1, 400, 'done'], [2, d1 + 3600e3, 400, 'no_show'], [1, d2, 1500, 'done'], [3, d2, 400, 'cancelled'], [3, d2, 999, 'booked']]
    .forEach(([b, t, p, st], i) => ins.run(b, 'hair', 'C' + i, '92300000000' + i, t, 30, p, st, 'tk' + i, t));
  const r = report('2026-03-01', '2026-03-03');
  assert.deepStrictEqual(r.totals, { done: 3, earned: 2400, noShow: 1, cancelled: 1 });
  assert.deepStrictEqual(r.days.map((d) => [d.date, d.done, d.earned]), [['2026-03-03', 1, 1500], ['2026-03-02', 2, 900]]);
  const by = Object.fromEntries(r.barbers.map((b) => [b.id, [b.done, b.earned, b.noShow, b.cancelled]]));
  assert.deepStrictEqual([by[1], by[2], by[3]], [[2, 2000, 0, 0], [1, 400, 1, 0], [0, 0, 0, 1]]);
  assert.strictEqual(report('2026-03-03', '2026-03-03').totals.earned, 1500);
});

test('roman urdu: every on-screen phrase has a translation with the same {placeholders}', () => {
  const fs = require('node:fs');
  const app = fs.readFileSync(__dirname + '/public/app.js', 'utf8');
  const UR = new Function(app.slice(app.indexOf('const UR = {')).replace('const UR =', 'return'))();
  const html = ['index', 'track', 'standby', 'mine', 'admin'].map((f) => fs.readFileSync(`${__dirname}/public/${f}.html`, 'utf8')).join('\n') + app;
  const keys = new Set();
  // t('…') / t("…") calls, including t(cond ? 'a' : 'b')
  for (const m of html.matchAll(/\bt\(([^()]*?(?:\([^()]*\)[^()]*?)*)\)/g)) for (const q of m[1].matchAll(/'((?:[^'\\]|\\.)*)'|"([^"]*)"/g)) keys.add(q[1] ?? q[2]);
  // static text marked data-t, and the labels passed through t() from arrays
  for (const m of html.matchAll(/<(\w+)[^>]*\sdata-t(?:\s[^>]*)?>([\s\S]*?)<\/\1>/g)) keys.add(m[2].trim());
  ['Start', 'Arrived', 'No-show', 'Cancel', 'Done', 'Earned', 'Customers done', 'Still to come', 'No-shows', 'Cancelled', 'Booked', "You've arrived", 'In the chair', 'Missed', 'Visited', 'In chair'].forEach((k) => keys.add(k));
  const ignore = new Set(['cancel', 'ur', 'en', 'Roman Urdu', 'English', 'Switch to Roman Urdu', 'Switch to English', 'lang', 'Something went wrong']);
  const holes = (s) => [...s.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort().join();
  const missing = [...keys].filter((k) => k && !ignore.has(k) && !k.startsWith('#') && /[A-Za-z]{2}/.test(k) && !(k in UR));
  assert.deepStrictEqual(missing, []);
  for (const [en, ur] of Object.entries(UR)) assert.strictEqual(holes(ur), holes(en), `placeholders differ: ${en}`);
  // every message the server can send has a translation
  const server = fs.readFileSync(__dirname + '/server.js', 'utf8');
  const errs = [...server.matchAll(/error: '([^']+)'/g)].map((m) => m[1]).filter((e) => !/^(bad barber|forbidden|not found|Bad subscription|Demo tools)/.test(e));
  assert.deepStrictEqual(errs.filter((e) => !(e in UR)), []);
});

test('page scripts parse (catches quoting slips in the HTML pages)', () => {
  const fs = require('node:fs');
  for (const f of ['index', 'track', 'standby', 'mine', 'admin']) {
    const s = fs.readFileSync(`${__dirname}/public/${f}.html`, 'utf8');
    assert.doesNotThrow(() => new Function([...s.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]).join('\n')), f);
  }
  assert.doesNotThrow(() => new Function(fs.readFileSync(`${__dirname}/public/app.js`, 'utf8')));
});
