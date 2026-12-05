// Pure business logic: pricing, queue estimates, slots, no-shows. No I/O, so it is unit-tested in test.js.
const MIN = 60_000;
// Atif waits 15 min past the turn, then the next customer moves up. GRACE_MINUTES=2 shortens it for demos.
const GRACE_MIN = Number(process.env.GRACE_MINUTES) || 15;
const TZ_OFFSET_MIN = 300; // shortcut: Pakistan has no DST so fixed +05:00; switch to Intl if you open a branch abroad

const config = {
  salonName: 'Atif Salon',
  open: 11 * 60, // 11:00
  close: 23 * 60, // 23:00
  slotStep: 15,
  barbers: [
    { id: 1, name: 'Atif', level: 'Owner · Master Barber', factor: 1.5 },
    { id: 2, name: 'Bilal', level: 'Senior Barber', factor: 1.2 },
    { id: 3, name: 'Usman', level: 'Junior Barber', factor: 1 },
  ],
  services: [
    { id: 'cut', name: 'Haircut', minutes: 30, price: 800 },
    { id: 'shave', name: 'Shave', minutes: 20, price: 500 },
    { id: 'cut_shave', name: 'Haircut + Shave', minutes: 45, price: 1200 },
    { id: 'beard', name: 'Beard Trim & Style', minutes: 15, price: 400 },
    { id: 'kids', name: 'Kids Haircut', minutes: 20, price: 500 },
  ],
};

const price = (service, barber) => Math.round((service.price * barber.factor) / 50) * 50;

// "YYYY-MM-DD" in salon time -> epoch ms of that day's midnight
const dayStart = (date) => {
  const [y, m, d] = date.split('-').map(Number);
  return Date.UTC(y, m - 1, d) - TZ_OFFSET_MIN * MIN;
};
const dateOf = (ms) => new Date(ms + TZ_OFFSET_MIN * MIN).toISOString().slice(0, 10);

// Accepts 03001234567, +92 300 1234567, 923001234567 -> "923001234567" (WhatsApp format), else null
const normalizePhone = (raw) => {
  const d = String(raw || '').replace(/[^\d]/g, '');
  const local = d.startsWith('92') ? d.slice(2) : d.startsWith('0') ? d.slice(1) : d;
  return /^3\d{9}$/.test(local) ? '92' + local : null;
};

/**
 * Projects one barber's chair timeline for one day.
 * list: active bookings (status booked | arrived | in_chair). Returns them in chair order with
 * due (when the turn is reserved from), estStart (realistic start, never in the past), estEnd.
 * A late "booked" customer keeps the chair until due + GRACE, which pushes everyone behind them.
 */
function estimate(list, now) {
  const sorted = [...list].sort(
    (a, b) => (b.status === 'in_chair') - (a.status === 'in_chair') || a.start - b.start,
  );
  let cursor = 0;
  return sorted.map((b) => {
    const dur = b.minutes * MIN;
    let due, estStart, estEnd;
    if (b.status === 'in_chair') {
      due = estStart = b.started_at;
      estEnd = Math.max(b.started_at + dur, now);
    } else {
      due = Math.max(b.start, cursor);
      estStart = Math.max(due, now);
      estEnd = estStart + dur;
    }
    cursor = estEnd;
    return { ...b, due, estStart, estEnd };
  });
}

const noShows = (est, now) => est.filter((b) => b.status === 'booked' && now > b.due + GRACE_MIN * MIN);

// Minutes until the barber has a real gap (chains back-to-back bookings, 5 min tolerance)
function freeIn(est, now) {
  let t = now;
  for (const b of est) if (b.estStart <= t + 5 * MIN) t = Math.max(t, b.estEnd);
  return Math.round((t - now) / MIN);
}

function slots(est, date, minutes, now) {
  const base = dayStart(date);
  const dur = minutes * MIN;
  const blocks = est.map((b) => [Math.min(b.start, b.due), b.estEnd]);
  const out = [];
  for (let t = base + config.open * MIN; t + dur <= base + config.close * MIN; t += config.slotStep * MIN) {
    if (t >= now && blocks.every(([a, z]) => t + dur <= a || t >= z)) out.push(t);
  }
  return out;
}

// Suggest another barber when the chosen one has no slot or one 30+ min later. firsts: { barberId: firstSlotMs | undefined }
function alternative(firsts, chosenId, minGainMin = 30) {
  let best = null;
  for (const [id, at] of Object.entries(firsts))
    if (Number(id) !== Number(chosenId) && at && (!best || at < best.at)) best = { barberId: Number(id), at };
  const mine = firsts[chosenId];
  return best && (!mine || best.at <= mine - minGainMin * MIN) ? best : null;
}

module.exports = { MIN, GRACE_MIN, config, alternative, price, dayStart, dateOf, normalizePhone, estimate, noShows, freeIn, slots };
