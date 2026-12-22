// Pure business logic: pricing, queue estimates, slots, no-shows. No I/O, so it is unit-tested in test.js.
const MIN = 60_000;
// Atif waits 15 min past the turn, then the next customer moves up. GRACE_MINUTES=2 shortens it for demos.
const GRACE_MIN = Number(process.env.GRACE_MINUTES) || 15;
const TZ_OFFSET_MIN = 300; // shortcut: Pakistan has no DST so fixed +05:00; switch to Intl if you open a branch abroad

// Atif's Hair Studio rate list (Dec 2026). price = everyone; atif = Atif's own price where it differs;
// max = top of a price range ("2000/ to 5000/"); book:false = menu only (multi-day wedding packages).
// minutes are estimates for slot length: shortcut: confirm with Atif and adjust here.
const S = (cat, id, name, minutes, price, extra = {}) => ({ cat, id, name, minutes, price, ...extra });
const config = {
  salonName: "Atif's Hair Studio",
  phone: '0312-3625703',
  landline: '(021) 36405634',
  open: 11 * 60, // 11:00
  close: 23 * 60, // 23:00
  slotStep: 15,
  barbers: [
    { id: 1, name: 'Atif', level: 'Owner · Master Barber', owner: true },
    { id: 2, name: 'Basit', level: 'Senior Barber' },
    { id: 3, name: 'Hasham', level: 'Senior Barber' },
    { id: 4, name: 'Umer', level: 'Senior Barber' },
    { id: 5, name: 'Ayan', level: 'Mid-level Barber' },
    { id: 6, name: 'Sajid', level: 'Mid-level Barber' },
  ],
  services: [
    S('Hair cut', 'cut', 'Hair Cut', 30, 400, { atif: 500 }),
    S('Deal', 'deal', 'Grooming Deal: cut, beard/shave, face cleanser, mask, head wash, styling', 75, 999),
    S('Beard', 'beard', 'Beard', 15, 250, { atif: 300 }),
    S('Beard', 'beard_razor', 'Beard (disposable razor)', 15, 300),
    S('Beard', 'shave', 'Shaving (disposable razor)', 15, 250),
    S('Hair styling', 'style_dryer', 'Styling with Dryer', 15, 200),
    S('Hair styling', 'style_iron', 'Styling with Iron', 20, 400, { max: 800 }),
    S('Hair treatment', 'protein', 'Protein Treatment', 60, 1500),
    S('Hair treatment', 'thickness', 'Hair Thickness', 45, 1000),
    S('Hair treatment', 'straight', 'Hair Straightening', 90, 2000, { max: 5000 }),
    S('Hair treatment', 'keratin', 'Hair Keratin', 120, 3500, { max: 8000 }),
    S('Hair treatment', 'rebond', 'Hair Rebonding', 120, 4000, { max: 8000 }),
    S('Hair treatment', 'xtenso', 'Hair Xtenso', 120, 5000, { max: 10000 }),
    S('Hair treatment', 'perm', 'Hair Perming', 90, 5000, { max: 8000 }),
    S('Hair dye', 'dye_direct', 'Dye Direct Lifting', 45, 1000),
    S('Hair dye', 'dye_process', 'Dye with Process', 60, 2000),
    S('Hair dye', 'streak_direct', 'Direct Lifting Streaking', 60, 2500),
    S('Hair dye', 'streak_process', 'Streaking with Process', 90, 5000),
    S('Hair dye', 'beard_dye', 'Beard Dye', 20, 300, { max: 500 }),
    S('Hair dye', 'streak_partial', 'Partial Hair Streaking', 60, 1500, { max: 3500 }),
    S('Skin care', 'face_massage', 'Face Massage', 15, 300),
    S('Skin care', 'face_polish', 'Face Polish', 20, 500),
    S('Skin care', 'black_mask', 'Black Mask', 15, 250),
    S('Skin care', 'facial', 'Normal Facial', 30, 1200),
    S('Skin care', 'facial_white', 'Whitening Facial', 45, 1500),
    S('Skin care', 'facial_charcoal', 'Charcoal Facial', 45, 1800),
    S('Skin care', 'facial_silver', 'Silver Facial', 45, 2500),
    S('Skin care', 'facial_dermacos', 'Dermacos Facial', 45, 2200),
    S('Skin care', 'facial_dreame', 'Dreame Pure Facial', 60, 3500),
    S('Skin care', 'facial_johnson', 'Johnson Facial', 60, 5000),
    S('Skin care', 'facial_becute', 'Be Cute Facial', 60, 4500),
    S('Skin care', 'facial_hydra', 'Hydra Facial', 60, 7000),
    S('Hand & foot care', 'mani_pedi', 'Manicure & Pedicure', 60, 2000),
    S('Relaxing massage', 'head_massage', 'Head Massage', 15, 300),
    S('Relaxing massage', 'body_massage', 'Half Body Massage', 30, 500),
    S('Waxing', 'wax_ear', 'Ear Wax', 10, 300),
    S('Waxing', 'wax_cheeks', 'Cheeks Wax', 10, 300),
    S('Waxing', 'wax_nose', 'Nose Wax', 10, 300),
    S('Waxing', 'wax_forehead', 'Forehead Wax', 10, 400),
    S('Waxing', 'wax_face', 'Full Face Wax', 20, 800),
    S('Waxing', 'wax_hand', 'Hand Wax', 30, 1800),
    S('Threading', 'thread_face', 'Full Face Threading', 15, 500),
    S('Threading', 'thread_cheeks', 'Cheeks Threading', 10, 250),
    S('Threading', 'thread_ear', 'Ear Threading', 10, 250),
    S('Threading', 'thread_brow', 'Eyebrow Threading', 10, 250),
    S('Packages', 'pkg_gentleman', "Gentleman's Package: hair cutting, styling, beard trim, whitening facial, make up", 120, 3500),
    S('Packages', 'pkg_engagement', 'Engagement Package: cutting, styling, beard trim, groom facial, manicure & pedicure, make up', 150, 6000),
    S('Packages', 'pkg_2day', '2 Day Package (Barat, Walima)', 0, 12000, { book: false }),
    S('Packages', 'pkg_3day', '3 Day Package (Nikah, Barat, Walima)', 0, 15000, { book: false }),
  ],
};
// DEMO_BRAND=1: the same app under a made-up salon, for showing to new clients. Atif's site never sets it.
if (process.env.DEMO_BRAND === '1') Object.assign(config, {
  salonName: 'Demo Salon', phone: '0300-0000000', landline: '(021) 0000000',
  barbers: ['Ali', 'Bilal', 'Danish', 'Faisal', 'Hamza', 'Kashif'].map((name, i) => ({ ...config.barbers[i], name })),
});

// Atif charges more only where the rate list says so (hair cut, beard); everything else is one price.
const price = (service, barber) => (barber.owner && service.atif) || service.price;

// Deals and packages already bundle several services, so they are booked on their own.
const SOLO = ['Deal', 'Packages'];
const MAX_SERVICES = 5;
// 'cut,beard' -> one service with the names joined and minutes and prices added; undefined if not allowed
const combine = (ids) => {
  const list = String(ids).split(',');
  const parts = list.map((id) => config.services.find((s) => s.id === id));
  if (parts.some((s) => !s) || new Set(list).size !== list.length || list.length > MAX_SERVICES) return undefined;
  if (parts.length === 1) return parts[0];
  if (parts.some((s) => SOLO.includes(s.cat) || s.book === false)) return undefined;
  const sum = (f) => parts.reduce((a, s) => a + f(s), 0);
  return {
    cat: 'Combo', id: list.join(','), name: parts.map((s) => s.name).join(' + '),
    minutes: sum((s) => s.minutes), price: sum((s) => s.price),
    ...(parts.some((s) => s.atif) && { atif: sum((s) => s.atif || s.price) }),
    ...(parts.some((s) => s.max) && { max: sum((s) => s.max || s.price) }),
  };
};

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

module.exports = { MIN, GRACE_MIN, config, alternative, price, combine, SOLO, MAX_SERVICES, dayStart, dateOf, normalizePhone, estimate, noShows, freeIn, slots };
