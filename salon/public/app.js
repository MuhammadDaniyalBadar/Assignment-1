// Tiny shared helpers for the customer pages and the dashboard.
const $ = (s) => document.querySelector(s);
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const time = (ms) => new Date(ms).toLocaleTimeString('en-PK', { timeZone: 'Asia/Karachi', hour: 'numeric', minute: '2-digit' });
const dayLabel = (d) => new Date(d + 'T12:00:00+05:00').toLocaleDateString('en-PK', { timeZone: 'Asia/Karachi', weekday: 'short', day: 'numeric', month: 'short' });
const mins = (m) => (m <= 0 ? t('now') : m < 60 ? `${m} min` : `${Math.floor(m / 60)}h ${m % 60}m`);
const STATUS = { booked: 'Booked', arrived: 'Arrived', in_chair: 'In chair', done: 'Done', no_show: 'No-show', cancelled: 'Cancelled' };
const badge = (s) => `<span class="badge ${s}">${t(STATUS[s])}</span>`;
async function api(path, opts = {}) {
  const r = await fetch(path, { ...opts, headers: { 'Content-Type': 'application/json', ...opts.headers } });
  const body = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(t(body.error || 'Something went wrong'));
  return body;
}

// ---- English / Roman Urdu. English is the key; a phrase missing from UR simply stays English.
let LANG = 'en'; // every visit opens in English (owner's choice); the button switches for this visit only
const t = (en, vars = {}) => ((LANG === 'ur' && UR[en]) || en).replace(/\{(\w+)\}/g, (_, k) => vars[k] ?? '');
// Static text: mark an element with data-t and its English inner HTML becomes the key.
const EN_HTML = new WeakMap();
function applyLang() {
  document.documentElement.lang = LANG === 'ur' ? 'ur-Latn' : 'en';
  document.querySelectorAll('[data-t]').forEach((el) => {
    if (!EN_HTML.has(el)) EN_HTML.set(el, el.innerHTML.trim());
    el.innerHTML = t(EN_HTML.get(el));
  });
  const b = $('#lang');
  if (b) { b.textContent = LANG === 'en' ? 'Roman Urdu' : 'English'; b.setAttribute('aria-label', LANG === 'en' ? 'Switch to Roman Urdu' : 'Switch to English'); }
}
document.addEventListener('DOMContentLoaded', () => {
  const head = document.querySelector('header');
  if (head && !$('#lang')) head.insertAdjacentHTML('afterbegin', '<button type="button" id="lang" class="lang"></button>');
  $('#lang')?.addEventListener('click', () => {
    LANG = LANG === 'en' ? 'ur' : 'en';
    applyLang();
    window.onLang?.(); // each page redraws its live parts
  });
  applyLang();
});

const UR = {
  // shared
  'now': 'abhi',
  'Booked': 'Booked', 'Arrived': 'Pohanch gaye', 'In chair': 'Kursi par', 'Done': 'Ho gaya', 'No-show': 'Nahi aaye', 'Cancelled': 'Cancel',
  'Something went wrong': 'Kuch ghalat ho gaya',
  '← Back to salon': '← Salon par wapas',
  'Back to salon': 'Salon par wapas',
  'Loading…': 'Load ho raha hai…',
  'WhatsApp number': 'WhatsApp number',
  'Today': 'Aaj', 'Tomorrow': 'Kal',
  // home page
  'Open daily {open} – {close}': 'Rozana {open} – {close} khula hai',
  'My bookings': 'Meri bookings',
  'Call {phone}': 'Call {phone}',
  "Who's free now": 'Abhi kaun free hai',
  'Live, updates by itself.': 'Live hai, khud update hota hai.',
  'Book your turn': 'Apni baari book karein',
  'Takes 30 seconds. No payment now.': '30 second lagte hain. Abhi koi payment nahi.',
  'Barber': 'Barber',
  'Service': 'Service',
  'Day': 'Din',
  'Pick a time': 'Time chunein',
  'Your name': 'Aap ka naam',
  'Rate list': 'Rate list',
  'Tap a section to open it.': 'Kholne ke liye section par tap karein.',
  'No time suits you? Get an alert if an earlier slot opens': 'Koi time theek nahi? Pehle ka slot khulne par alert payein',
  'Free now': 'Abhi free', 'Busy · free in {time}': 'Busy · {time} mein free',
  '{n} waiting': '{n} intezar mein', 'No one waiting': 'Koi intezar mein nahi',
  'next slot {time}': 'agla slot {time}', 'fully booked today': 'aaj poori tarah booked',
  'Closed': 'Band hai', 'Opens at {time}': '{time} par khulega',
  'opens tomorrow at {time}': 'kal {time} par khulega', 'opens today at {time}': 'aaj {time} par khulega',
  "We're closed now.": 'Salon abhi band hai.',
  'We open tomorrow at {time}. You can book for tomorrow now.': 'Kal {time} se khulega. Abhi kal ki booking kar lein.',
  'We open today at {time}.': 'Salon aaj {time} par khulega.',
  'You can already book your turn for today.': 'Aaj ki booking abhi se kar sakte hain.',
  'Book': 'Book', 'Book {time}': '{time} book karein', 'Choose a time': 'Time chunein',
  'Rs {price} · about {min} min': 'Rs {price} · taqriban {min} min',
  'Total Rs {price} · about {min} min': 'Kul Rs {price} · taqriban {min} min',
  '+ Add another service': '+ Aik aur service shamil karein',
  'Another service': 'Aik aur service',
  'Remove': 'Hatayen',
  'Our work': 'Hamara kaam',
  'Sample photos': 'Namoona tasveerein',
  'Fresh from the chair. Tap a photo to see it big.': 'Seedha chair se. Tasveer bari dekhne ke liye tap karein.',
  'Book this look': 'Yeh look book karein',
  'Skin fade': 'Skin fade',
  'Beard sculpt': 'Darhi shape',
  'Razor line-up': 'Ustray line-up',
  'Textured quiff': 'Textured quiff',
  'Groom look': 'Dulha look',
  'Keratin shine': 'Keratin chamak',
  'Charcoal facial': 'Charcoal facial',
  'Taper + design': 'Taper + design',
  'Prices': 'Qeemat',
  "Who's free": 'Kaun free hai',
  'Skip the queue. <em>Book your barber online.</em>': 'Line se bachein. <em>Apna barber online book karein.</em>',
  'Pick your barber and service': 'Apna barber aur service chunein',
  'Choose a free time': 'Khali time chunein',
  'Walk in at your time. We hold your turn for {min} minutes.': 'Apne time par aayen. Hum aap ki baari {min} minute rokte hain.',
  'Groom packages': 'Dulha packages',
  'Visit us': 'Pata',
  'Book now': 'Book karein',
  'Book this': 'Yeh book karein',
  'Call to plan': 'Plan ke liye call karein',
  'about {min} min': 'taqriban {min} min',
  'Look your best for every function. Book early: wedding dates fill up weeks ahead.': 'Har function par behtareen dikhein. Jaldi book karein: shaadi ki tareekhein hafton pehle bhar jati hain.',
  'Hair Cut': 'Hair Cut',
  'Beard': 'Daarhi',
  'Grooming Deal': 'Grooming Deal',
  'Facial': 'Facial',
  'Keratin': 'Keratin',
  'Groom': 'Dulha',
  'Sharp every time': 'Har dafa sharp',
  'Shape and line-up': 'Shape aur line-up',
  'Best value': 'Sab se behtar qeemat',
  'Skin care': 'Skin care',
  'Hair treatment': 'Baalon ka treatment',
  'Shaadi season': 'Shaadi season',
  'Fades, tapers and classic cuts, finished with a clean line-up.': 'Fade, taper aur classic cut, saaf line-up ke saath.',
  'Trim, shape and a razor-sharp line-up.': 'Trim, shape aur bilkul sharp line-up.',
  'Cut, beard or shave, face cleanser, mask, head wash and styling in one visit.': 'Cut, daarhi ya shave, face cleanser, mask, head wash aur styling, aik hi visit mein.',
  'Deep clean and glow for weddings, events or a fresh week.': 'Shaadi, function ya naye hafte ke liye gehri safai aur chamak.',
  'Smooth, frizz-free hair that stays easy for weeks.': 'Mulayam, frizz-free baal jo hafton aasan rehte hain.',
  'Cutting, styling, beard trim, whitening facial and make up for the big day.': 'Bare din ke liye cutting, styling, beard trim, whitening facial aur make up.',
  'Off today': 'Aaj chhutti',
  'Off on this day': 'Is din chhutti',
  'Not in today. Book another barber, or {name} on another day.': 'Aaj nahi hain. Kisi aur barber se book karein, ya {name} se kisi aur din.',
  '{name} is off on this day. Try another day or barber.': '{name} ki is din chhutti hai. Koi aur din ya barber chunein.',
  '{name} is off on this day.': '{name} ki is din chhutti hai.',
  'customers cannot book {name}.': 'customers {name} ko book nahi kar sakte.',
  '{n} booking(s) still on this day. Call the customers, or:': 'Is din abhi {n} booking(s) hain. Customers ko call karein, ya:',
  'Cancel them and WhatsApp customers': 'Cancel karein aur customers ko WhatsApp bhejein',
  'Back on, take bookings': 'Wapas aa gaye, bookings lein',
  'Mark off today': 'Aaj chhutti lagayen',
  'Mark off this day': 'Is din chhutti lagayen',
  'Mark {name} off? Customers will not be able to book {name} on this day.': '{name} ki chhutti lagayen? Customers is din {name} ko book nahi kar sakenge.',
  "Cancel all of {name}'s remaining bookings on this day? Each customer gets a WhatsApp to rebook.": 'Is din {name} ki baqi sab bookings cancel karein? Har customer ko dobara book karne ke liye WhatsApp jayega.',
  '{n} booking(s) cancelled.': '{n} booking(s) cancel ho gayin.',
  'Past days cannot be changed.': 'Guzre hue din badle nahi ja sakte.',
  '{name} is next free at {time}.': '{name} agli dafa {time} par free hain.',
  '{name} is fully booked this day.': '{name} is din poori tarah booked hain.',
  '<strong>{name}</strong> ({level}) is free at <strong>{time}</strong> for Rs {price}.': '<strong>{name}</strong> ({level}) <strong>{time}</strong> par free hain, Rs {price} mein.',
  'Book {name} instead': '{name} ke saath book karein',
  'No free time on this day. Try another day or barber.': 'Is din koi time khali nahi. Koi aur din ya barber chunein.',
  'You are on the standby list. We will WhatsApp you if an earlier slot opens.': 'Aap standby list par hain. Pehle ka slot khula to hum WhatsApp karenge.',
  'With {name}: Rs {price}': '{name} ke saath: Rs {price}',
  'We hold your turn for {min} minutes after your time.': 'Aap ke time ke baad {min} minute tak aap ki baari hold rehti hai.',
  'Landline {phone}': 'Landline {phone}',
  // Your turn page
  'Your <span>turn</span>': 'Aap ki <span>baari</span>',
  'Hi {name}': 'Assalam o Alaikum {name}',
  '{service} with {barber}': '{service}, {barber} ke saath',
  'Your turn at about': 'Aap ki baari taqriban',
  'Enjoy!': 'Enjoy karein!',
  "You're next": 'Agli baari aap ki hai',
  '1 person ahead of you': 'Aap se pehle 1 shakhs hai',
  '{n} people ahead of you': 'Aap se pehle {n} log hain',
  "You've arrived": 'Aap pohanch gaye', 'In the chair ✂': 'Kursi par ✂', 'Done, thank you!': 'Ho gaya, shukriya!', 'Missed': 'Nahi aaye',
  'Booked time': 'Booking ka time', 'Price': 'Qeemat',
  'We hold your turn for {min} minutes after your time. This page updates by itself.': 'Aap ke time ke baad {min} minute tak aap ki baari hold rehti hai. Ye page khud update hota hai.',
  'Cancel booking': 'Booking cancel karein', 'Book again': 'Dobara book karein',
  'Cancel this booking?': 'Ye booking cancel karni hai?',
  // Earlier slot page
  'Earlier <span>slot</span>': 'Pehle ka <span>slot</span>',
  'Already used': 'Istemal ho chuka',
  'This offer has already been used. Check your WhatsApp for your booking link.': 'Ye offer istemal ho chuki hai. Booking ka link apne WhatsApp mein dekhein.',
  'Slot taken': 'Slot le liya gaya',
  'Sorry, someone else took that slot. You are still on the standby list and will get another message if a slot opens.': 'Maazrat, ye slot kisi aur ne le liya. Aap abhi bhi standby list par hain, slot khula to phir message aayega.',
  'Good news, {name}!': 'Khushkhabri, {name}!',
  'Free slot at': 'Khali slot',
  'Book this slot': 'Ye slot book karein',
  'The first person to tap gets it. If you already have a later booking, it will move to this time.': 'Jo pehle tap karega usay milega. Agar aap ki baad ki booking hai to woh is time par aa jayegi.',
  // My bookings page
  'My <span>bookings</span>': 'Meri <span>bookings</span>',
  'Open my last booking': 'Meri aakhri booking kholein',
  'Enter your number and name to see your upcoming bookings and past visits.': 'Apni aane wali bookings aur pichle visits dekhne ke liye number aur naam likhein.',
  'Name you booked with': 'Booking wala naam',
  'Find my bookings': 'Meri bookings dhoondein',
  'Upcoming ({n})': 'Aane wali ({n})',
  'No upcoming bookings.': 'Koi aane wali booking nahi.',
  'Past visits': 'Pichle visits',
  'running late, about {time}': 'thori der, taqriban {time}',
  'To cancel, use the link in your booking message or call {call}.': 'Cancel karne ke liye booking message wala link istemal karein ya {call} par call karein.',
  'the salon': 'salon',
  'No bookings found. Check the number, and spell the name the way you wrote it when booking.': 'Koi booking nahi mili. Number check karein, aur naam waise hi likhein jaise booking mein likha tha.',
  'Visited': 'Aaye the',
  // server messages
  'Booking not found': 'Booking nahi mili',
  'Choose a barber and a service.': 'Barber aur service chunein.',
  'Choose a barber and a day.': 'Barber aur din chunein.',
  'Enter a valid Pakistani mobile number, e.g. 0300 1234567.': 'Sahi Pakistani mobile number likhein, masalan 0300 1234567.',
  'Enter your WhatsApp number and the name you booked with.': 'Apna WhatsApp number aur booking wala naam likhein.',
  'Not allowed from the current status': 'Is waqt ye nahi ho sakta',
  'Pick a range of one year or less': 'Ek saal ya us se kam ki dates chunein',
  'Pick a valid From and To date': 'Sahi From aur To date chunein',
  'Pick today or a future day.': 'Aaj ya aage ka din chunein.',
  'Please enter your name.': 'Apna naam likhein.',
  'Sorry, someone else just took that slot. You are still on the standby list.': 'Maazrat, ye slot abhi kisi aur ne le liya. Aap abhi bhi standby list par hain.',
  'Standby entry not found': 'Standby entry nahi mili',
  'That slot was just taken. Please pick another.': 'Ye slot abhi kisi ne le liya. Koi aur time chunein.',
  'This booking can no longer be cancelled.': 'Ye booking ab cancel nahi ho sakti.',
  'This standby offer has already been used.': 'Ye standby offer istemal ho chuki hai.',
  'Too many tries. Please wait 10 minutes and try again.': 'Bohat zyada koshishein. 10 minute baad dobara try karein.',
  'Wrong PIN': 'Ghalat PIN',
  'You already have a booking that day. Cancel it first to rebook.': 'Us din aap ki booking pehle se hai. Nayi booking se pehle usay cancel karein.',
  'Your current booking is already the earliest available.': 'Aap ki maujooda booking pehle hi sab se jaldi wali hai.',
  'Bad request': 'Ghalat request',
  // dashboard
  'Salon <span>dashboard</span>': 'Salon <span>dashboard</span>',
  'Enter PIN': 'PIN likhein', 'Open dashboard': 'Dashboard kholein',
  '📊 Reports': '📊 Reports', 'Lock': 'Lock',
  'Past day': 'Guzra hua din', 'Upcoming day': 'Aane wala din',
  'Earned': 'Kamai', 'Customers done': 'Customers mukammal', 'Still to come': 'Abhi aane hain', 'No-shows': 'Nahi aaye',
  'Busy · free ≈ {time}': 'Busy · taqriban {time} par free', 'Free now · next at {time}': 'Abhi free · agla {time} par',
  'In the chair': 'Kursi par', 'Up next ({n})': 'Agle ({n})',
  'Finished, no-show &amp; cancelled ({n})': 'Mukammal, nahi aaye aur cancel ({n})',
  '{n} done · {money}': '{n} mukammal · {money}', '{n} done · {money} today': '{n} mukammal · aaj {money}',
  'Phone calendar:': 'Phone calendar:', 'subscribe (.ics)': 'subscribe (.ics)',
  'Start': 'Shuru', 'Cancel': 'Cancel',
  'Mark as no-show? The customer gets a WhatsApp.': 'No-show lagana hai? Customer ko WhatsApp jayega.',
  'Delete ALL bookings and standby entries? This cannot be undone.': 'SARI bookings aur standby entries delete karni hain? Ye wapas nahi hoga.',
  'Last 7 days': 'Pichle 7 din', 'Last 30 days': 'Pichle 30 din', 'This month': 'Is mahine', 'Last month': 'Pichle mahine',
  'to': 'se', 'Show': 'Dikhayein', '← Back to day view': '← Din ke view par wapas',
  'By barber': 'Barber ke hisaab se', 'By day': 'Din ke hisaab se',
  "Tap a date to open that day's bookings.": 'Us din ki bookings dekhne ke liye date par tap karein.',
  'Customers': 'Customers', 'Date': 'Date', 'Total': 'Total',
  'No bookings in these dates.': 'In dates mein koi booking nahi.',
  'New booking for {barber}': '{barber} ke liye nayi booking',
  'New booking': 'Nayi booking', '{n} new bookings': '{n} nayi bookings', 'Got it': 'Theek hai',
  '🔔 Booking sound on': '🔔 Booking ki awaaz on', '🔕 Turn on booking sound': '🔕 Booking ki awaaz on karein',
  '📱 Alerts on this device ✓': '📱 Is device par alerts on ✓', '📱 Turn on alerts on this device': '📱 Is device par alerts on karein',
  'Turn off booking alerts on this device?': 'Is device par booking alerts band karne hain?',
  'Could not turn on alerts: {msg}': 'Alerts on nahi ho sake: {msg}',
  'Notifications are blocked. Allow notifications for this site in the browser settings, then try again.': 'Notifications band hain. Browser settings mein is site ke notifications allow karein, phir dobara try karein.',
  'This browser cannot show alerts. Please use Chrome.': 'Ye browser alerts nahi dikha sakta. Chrome istemal karein.',
  'On iPhone: tap Share → "Add to Home Screen", open the dashboard from that new icon, then tap this button again. (Needs iOS 16.4 or newer.)': 'iPhone par: Share → "Add to Home Screen" dabayein, us naye icon se dashboard kholein, phir ye button dobara dabayein. (iOS 16.4 ya naya chahiye.)',
  'Demo tools': 'Demo tools', 'Load sample day': 'Sample din load karein', 'Clear all bookings': 'Sari bookings clear karein',
};
