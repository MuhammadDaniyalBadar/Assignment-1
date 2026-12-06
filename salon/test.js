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

test('my bookings: needs number + booked name, view-only, throttled', async () => {
  process.env.DB_FILE = ':memory:';
  const { createBooking, lookupBookings } = require('./server');
  const now = at(11);
  const orig = console.log; console.log = () => {};
  const [made] = await createBooking({ barberId: 2, serviceId: 'beard', start: at(21, 30), name: 'Zain  Raza', phone: '03117654321' }, now);
  console.log = orig;
  assert.strictEqual(made, 201);
  const [ok, list] = lookupBookings({ phone: '+92 311 7654321', name: ' zain raza ' }, 'ip1', now);
  assert.strictEqual(ok, 200);
  assert.strictEqual(list.length, 1);
  assert.strictEqual(list[0].barber, 'Bilal');
  assert.ok(!('token' in list[0]) && !('id' in list[0]) && !('phone' in list[0]));
  assert.deepStrictEqual(lookupBookings({ phone: '03117654321', name: 'Ali' }, 'ip1', now)[1], []); // wrong name looks like no bookings
  for (let i = 0; i < 8; i++) lookupBookings({ phone: '03117654321', name: 'x' + i }, 'ip1', now);
  assert.strictEqual(lookupBookings({ phone: '03117654321', name: 'zain raza' }, 'ip1', now)[0], 429);
  assert.strictEqual(lookupBookings({ phone: '03117654321', name: 'zain raza' }, 'ip1', now + 11 * M)[0], 200);
});
