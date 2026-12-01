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

test('Atif charges more than juniors', () => {
  const cut = C.config.services[0];
  const [atif, , usman] = C.config.barbers;
  assert.ok(C.price(cut, atif) > C.price(cut, usman));
  assert.strictEqual(C.price(cut, usman), 800);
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
