// Tiny shared helpers for the three pages.
const $ = (s) => document.querySelector(s);
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const time = (ms) => new Date(ms).toLocaleTimeString('en-PK', { timeZone: 'Asia/Karachi', hour: 'numeric', minute: '2-digit' });
const dayLabel = (d) => new Date(d + 'T12:00:00+05:00').toLocaleDateString('en-PK', { timeZone: 'Asia/Karachi', weekday: 'short', day: 'numeric', month: 'short' });
const mins = (m) => (m <= 0 ? 'now' : m < 60 ? `${m} min` : `${Math.floor(m / 60)}h ${m % 60}m`);
const STATUS = { booked: 'Booked', arrived: 'Arrived', in_chair: 'In chair', done: 'Done', no_show: 'No-show', cancelled: 'Cancelled' };
const badge = (s) => `<span class="badge ${s}">${STATUS[s]}</span>`;
async function api(path, opts = {}) {
  const r = await fetch(path, { ...opts, headers: { 'Content-Type': 'application/json', ...opts.headers } });
  const body = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(body.error || 'Something went wrong');
  return body;
}
