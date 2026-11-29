import Lenis from 'lenis';
import { scroll, inView, animate as mAnimate } from 'motion';
import { animate, stagger, splitText } from 'animejs';

const $ = <T extends Element = HTMLElement>(s: string, r: ParentNode = document) => r.querySelector(s) as T;
const $$ = <T extends Element = HTMLElement>(s: string, r: ParentNode = document) => [...r.querySelectorAll(s)] as T[];
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

// ---------- smooth scroll ----------
if (!reduce) {
  const lenis = new Lenis({ autoRaf: true, lerp: 0.09 });
  $$<HTMLAnchorElement>('a[href^="#"]').forEach((a) =>
    a.addEventListener('click', (e) => {
      const el = document.querySelector(a.getAttribute('href')!);
      if (el) { e.preventDefault(); lenis.scrollTo(el as HTMLElement, { offset: -20 }); }
    }),
  );
}

// ---------- hero ----------
let heroP = 0;
// three.js is most of the bundle, so load it after first paint
let orbit = { setTheme() {} };
import('./orbit').then(({ initOrbit }) => (orbit = initOrbit($<HTMLCanvasElement>('#orbit'), () => heroP)));
const heroCopy = $('.hero-copy');
const tags = $$('.htag');
scroll((p: number) => {
  heroP = p;
  if (reduce) return;
  heroCopy.style.transform = `translateY(${p * -120}px) scale(${1 - p * 0.12})`;
  heroCopy.style.opacity = String(1 - p * 1.6);
  tags.forEach((t, i) => {
    const show = Math.min(1, Math.max(0, (p - 0.08 - i * 0.05) * 6)) * (1 - Math.max(0, p - 0.75) * 4);
    t.style.opacity = String(show);
    t.style.transform = `translateY(${(1 - show) * 30}px)`;
  });
}, { target: $('.hero'), offset: ['start start', 'end end'] });

if (!reduce) {
  const { chars } = splitText('.hero-copy h1', { chars: { class: 'ch' } });
  animate(chars, { y: ['110%', '0%'], rotate: [8, 0], opacity: [0, 1], duration: 1100, delay: stagger(28, { start: 500 }), ease: 'outExpo' });
  animate('.hero-copy p, .hero-cta', { y: [24, 0], opacity: [0, 1], duration: 1000, delay: stagger(120, { start: 1200 }), ease: 'outExpo' });
}

// nav hides on scroll down, returns on scroll up
const nav = $('.nav');
let lastY = scrollY;
addEventListener('scroll', () => {
  nav.classList.toggle('hide', scrollY > lastY && scrollY > 400);
  lastY = scrollY;
}, { passive: true });

// ---------- generic reveals ----------
inView('.reveal', (el) => {
  // explicit end transform: Motion interpolates to 'none' as a zero matrix
  mAnimate(el, { opacity: [0, 1], transform: ['translateY(40px)', 'translateY(0px)'] }, { duration: 1, ease: [0.16, 1, 0.3, 1] });
}, { margin: '0px 0px -12% 0px' });

// ---------- story: pinned phone flips through a shared day ----------
const chaps = $$('.chap');
const screens = $$('.live-scr');
const bars = $$('.rail b i');
const railLbl = $('.rail small');
const phone = $('.phone');
let active = -1;
scroll((p: number) => {
  const n = chaps.length;
  const idx = Math.min(n - 1, Math.floor(p * n));
  bars.forEach((b, i) => (b.style.transform = `scaleX(${Math.min(1, Math.max(0, p * n - i))})`));
  if (idx !== active) {
    active = idx;
    chaps.forEach((c, i) => c.classList.toggle('on', i === idx));
    screens.forEach((s, i) => s.classList.toggle('on', i === idx));
    railLbl.textContent = chaps[idx].dataset.prayer ?? '';
  }
  if (reduce) return;
  // enter tilted, settle flat in the middle, lean the other way as it leaves
  const k = Math.min(1, p * 4);
  const out = Math.max(0, p - 0.85) / 0.15;
  phone.style.setProperty('--rx', `${(1 - k) * 24 + out * -10}deg`);
  phone.style.setProperty('--ry', `${(1 - k) * -28 + Math.sin(p * Math.PI * 4) * 6 + out * 22}deg`);
  phone.style.setProperty('--rz', `${(1 - k) * 6}deg`);
  phone.style.setProperty('--s', `${0.9 + k * 0.1 - out * 0.08}`);
}, { target: $('.story'), offset: ['start start', 'end end'] });
if (reduce) { chaps.forEach((c) => c.classList.add('on')); screens[0].classList.add('on'); }

// ---------- distance: two live clocks ----------
const myTz = Intl.DateTimeFormat().resolvedOptions().timeZone;
let theirTz = 'Asia/Dhaka';
const fmtT = (tz: string) => new Intl.DateTimeFormat('en-GB', { hour: '2-digit', minute: '2-digit', timeZone: tz, hour12: false }).format(new Date());
const fmtD = (tz: string) => new Intl.DateTimeFormat('en-GB', { weekday: 'long', day: 'numeric', month: 'short', timeZone: tz }).format(new Date());
const city = (tz: string) => tz.split('/').pop()!.replace(/_/g, ' ');
function offsetMin(tz: string) {
  const d = new Date();
  const parts = new Intl.DateTimeFormat('en-US', { timeZone: tz, hourCycle: 'h23', year: 'numeric', month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric' }).formatToParts(d);
  const g = (t: string) => +parts.find((x) => x.type === t)!.value;
  return (Date.UTC(g('year'), g('month') - 1, g('day'), g('hour'), g('minute')) - Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), d.getUTCHours(), d.getUTCMinutes())) / 60000;
}
function tick() {
  $('#c-you .city b').textContent = city(myTz);
  $('#c-you .t span').textContent = fmtT(myTz);
  $('#c-you .day').textContent = fmtD(myTz);
  $('#c-them .city b').textContent = city(theirTz);
  $('#c-them .t span').textContent = fmtT(theirTz);
  $('#c-them .day').textContent = fmtD(theirTz);
  const diff = (offsetMin(theirTz) - offsetMin(myTz)) / 60;
  $('#c-them .t small').textContent = diff === 0 ? 'same time' : `${diff > 0 ? '+' : '−'}${Math.abs(diff)}h`;
}
tick();
setInterval(tick, 15000);
$$<HTMLButtonElement>('.tzpick button').forEach((b) =>
  b.addEventListener('click', () => {
    theirTz = b.dataset.tz!;
    $$('.tzpick button').forEach((x) => x.setAttribute('aria-pressed', String(x === b)));
    tick();
    if (!reduce) animate('#c-them .t span', { scale: [0.9, 1], opacity: [0, 1], duration: 700, ease: 'outExpo' });
  }),
);

// ---------- bento: spotlight + tilt ----------
$$('.tile').forEach((t) => {
  t.addEventListener('pointermove', (e) => {
    const r = t.getBoundingClientRect();
    const x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
    t.style.setProperty('--mx', `${x * 100}%`);
    t.style.setProperty('--my', `${y * 100}%`);
    if (!reduce) t.style.transform = `perspective(900px) rotateX(${(0.5 - y) * 5}deg) rotateY(${(x - 0.5) * 6}deg)`;
  });
  t.addEventListener('pointerleave', () => (t.style.transform = ''));
});

// tasbih: tap the bead
const DHIKR = [
  { ar: 'سُبْحَانَ ٱللَّٰهِ', en: 'SubhanAllah' },
  { ar: 'ٱلْحَمْدُ لِلَّٰهِ', en: 'Alhamdulillah' },
  { ar: 'ٱللَّٰهُ أَكْبَرُ', en: 'Allahu Akbar' },
];
let count = 0, round = 0;
const bead = $<HTMLButtonElement>('.bead');
const ringFg = $<SVGCircleElement>('.bead-ring .fg');
const CIRC = 2 * Math.PI * 140;
ringFg.style.strokeDasharray = `${CIRC}`;
ringFg.style.strokeDashoffset = `${CIRC}`;
bead.addEventListener('click', () => {
  count++;
  if (count > 33) { count = 1; round = (round + 1) % 3; $('.dhikr .ar').textContent = DHIKR[round].ar; $('.dhikr .en').textContent = DHIKR[round].en; }
  $('.bead .n').textContent = String(count);
  bead.setAttribute('aria-label', `${DHIKR[round].en}, count ${count} of 33`);
  ringFg.style.strokeDashoffset = `${CIRC * (1 - count / 33)}`;
  navigator.vibrate?.(8);
  if (reduce) return;
  animate(bead, { scale: [0.92, 1], duration: 600, ease: 'outElastic(1, .5)' });
  const rp = document.createElement('span');
  rp.className = 'ripple';
  const r = bead.getBoundingClientRect(), w = bead.parentElement!.getBoundingClientRect();
  Object.assign(rp.style, { width: `${r.width}px`, height: `${r.height}px`, left: `${r.left - w.left}px`, top: `${r.top - w.top}px` });
  bead.parentElement!.appendChild(rp);
  animate(rp, { scale: [1, 1.6], opacity: [0.7, 0], duration: 900, ease: 'outExpo', onComplete: () => rp.remove() });
});

// end-to-end: plaintext ↔ ciphertext
const PLAIN = 'I made du’a for you at Fajr. Call me after work? ❤';
const GLYPHS = 'ABCDEFabcdef0123456789+/=';
const cipher = $('.cipher');
const lockBtn = $<HTMLButtonElement>('.lockrow .sw');
let locked = false, scrambleId = 0;
function scrambleTo(target: string) {
  const id = ++scrambleId;
  const len = Math.max(target.length, cipher.textContent!.length);
  let frame = 0;
  const step = () => {
    if (id !== scrambleId) return;
    frame++;
    let out = '';
    for (let i = 0; i < len; i++) out += i < frame * 1.6 ? (target[i] ?? '') : GLYPHS[(Math.random() * GLYPHS.length) | 0];
    cipher.textContent = out;
    if (frame * 1.6 < len) requestAnimationFrame(step);
  };
  reduce ? (cipher.textContent = target) : step();
}
const fakeCipher = () => Array.from({ length: 64 }, () => GLYPHS[(Math.random() * GLYPHS.length) | 0]).join('');
lockBtn.addEventListener('click', () => {
  locked = !locked;
  lockBtn.setAttribute('aria-pressed', String(locked));
  $('.lockrow span').textContent = locked ? 'What the server sees' : 'What your spouse sees';
  scrambleTo(locked ? fakeCipher() : PLAIN);
});
inView('.t-e2e', () => { setTimeout(() => !locked && lockBtn.click(), 1400); });

// qibla: real great-circle bearing to the Kaaba once the visitor shares location
const KAABA = { lat: 21.4225, lon: 39.8262 };
function qiblaBearing(lat: number, lon: number) {
  const r = Math.PI / 180, f1 = lat * r, f2 = KAABA.lat * r, dl = (KAABA.lon - lon) * r;
  const y = Math.sin(dl), x = Math.cos(f1) * Math.tan(f2) - Math.sin(f1) * Math.cos(dl);
  return (Math.atan2(y, x) / r + 360) % 360;
}
if (import.meta.env.DEV) console.assert(Math.abs(qiblaBearing(43.6532, -79.3832) - 54.6) < 1, 'qibla bearing self-check (Toronto ≈ 54.6°)');
const needle = $('.needle');
const qbtn = $<HTMLButtonElement>('.t-qibla button');
let fixed = false;
$('.t-qibla').addEventListener('pointermove', (e) => {
  if (fixed) return;
  const c = $('.compass').getBoundingClientRect();
  const ang = (Math.atan2(e.clientY - (c.top + c.height / 2), e.clientX - (c.left + c.width / 2)) * 180) / Math.PI + 90;
  needle.style.transform = `rotate(${ang}deg)`;
});
qbtn.addEventListener('click', () => {
  if (!navigator.geolocation) return;
  qbtn.textContent = 'Locating…';
  navigator.geolocation.getCurrentPosition(
    ({ coords }) => {
      const b = qiblaBearing(coords.latitude, coords.longitude);
      fixed = true;
      needle.style.transform = `rotate(${b}deg)`;
      qbtn.textContent = `Qibla ${Math.round(b)}° from north`;
    },
    () => (qbtn.textContent = 'Location blocked, try in the app'),
    { maximumAge: 600000, timeout: 8000 },
  );
});

// ---------- themes ----------
const swatches = $$<HTMLButtonElement>('.sw-btn');
function applyTheme(name: string, x = innerWidth / 2, y = innerHeight / 2, instant = false) {
  const set = () => {
    document.documentElement.dataset.theme = name;
    swatches.forEach((s) => s.setAttribute('aria-pressed', String(s.dataset.theme === name)));
    $('.theme-big').textContent = swatches.find((s) => s.dataset.theme === name)?.dataset.label ?? name;
    orbit.setTheme();
  };
  // lovinity-theme is the key the live app screens (iframes) listen to
  try { localStorage.setItem('lov-theme', name); localStorage.setItem('lovinity-theme', name); } catch {}
  type VT = { ready: Promise<void>; finished: Promise<void> };
  const doc = document as Document & { startViewTransition?: (cb: () => void) => VT };
  if (!doc.startViewTransition || reduce || instant || document.hidden) return set();
  document.documentElement.style.setProperty('--vx', `${x}px`);
  document.documentElement.style.setProperty('--vy', `${y}px`);
  document.documentElement.classList.add('theme-vt');
  const vt = doc.startViewTransition(set);
  // an aborted transition (tab hidden, rapid clicks) still applies the theme; just clean up
  vt.ready.catch(() => {});
  vt.finished.catch(() => {}).then(() => document.documentElement.classList.remove('theme-vt'));
}
swatches.forEach((s) => s.addEventListener('click', (e) => applyTheme(s.dataset.theme!, e.clientX, e.clientY)));
let saved: string | null = null;
try { saved = localStorage.getItem('lov-theme'); } catch {}
if (saved && swatches.some((s) => s.dataset.theme === saved)) applyTheme(saved, 0, 0, true);

// ---------- promise: words light up as you read ----------
const words = $$('.promise .w');
scroll((p: number) => {
  const lit = Math.floor(p * 1.25 * words.length);
  words.forEach((w, i) => w.classList.toggle('lit', i < lit));
}, { target: $('.promise'), offset: ['start 0.85', 'end 0.4'] });

// ---------- waitlist ----------
// shortcut: no backend yet; set PUBLIC_WAITLIST_ENDPOINT (e.g. a Cloudflare Pages Function + D1) to store sign-ups.
const endpoint = import.meta.env.PUBLIC_WAITLIST_ENDPOINT as string | undefined;
$<HTMLFormElement>('.form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const form = e.currentTarget as HTMLFormElement;
  const input = form.querySelector('input')!;
  const msg = $('.form-msg');
  if (!input.checkValidity()) { msg.textContent = 'Please enter a valid email.'; return; }
  if (!endpoint) { msg.textContent = 'The waitlist isn’t open yet. Check back soon.'; return; }
  msg.textContent = 'Joining…';
  try {
    const res = await fetch(endpoint, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email: input.value.trim() }) });
    if (!res.ok) throw new Error(String(res.status));
    msg.textContent = 'You’re on the list. We’ll write when Lovinity opens.';
    form.reset();
  } catch {
    msg.textContent = 'Something went wrong. Please try again.';
  }
});

// ---------- moments: capture → reveal → relive, auto-advancing while on screen ----------
const moSteps = $$<HTMLButtonElement>('.mo-steps button');
const moViews = $$('.mo-view');
const STEP_MS = 6000;
let moStep = 0, moTimers: number[] = [], moAuto = !reduce;
const later = (ms: number, fn: () => void) => moTimers.push(window.setTimeout(fn, ms));
function runMoStep(i: number) {
  moTimers.forEach(clearTimeout);
  moTimers = [];
  moStep = i;
  moSteps.forEach((b, j) => {
    b.setAttribute('aria-selected', String(j === i));
    b.querySelector('i')!.style.animation = 'none';
    void (b.querySelector('i') as HTMLElement).offsetWidth; // restart the progress bar
    b.querySelector('i')!.style.animation = '';
  });
  moViews.forEach((v, j) => v.classList.toggle('on', j === i));
  const view = moViews[i];
  if (i === 0) {
    const vf = $('.viewfinder', view), n = $('.rec-n', view);
    vf.classList.remove('recording');
    n.textContent = '0';
    if (reduce) return;
    later(700, () => vf.classList.add('recording'));
    [1, 2, 3].forEach((s) => later(700 + s * 1000, () => (n.textContent = String(s))));
    later(3900, () => {
      vf.classList.remove('recording');
      const f = document.createElement('div');
      f.className = 'flash';
      vf.appendChild(f);
      animate(f, { opacity: [0.9, 0], duration: 700, ease: 'outQuad', onComplete: () => f.remove() });
    });
  } else if (i === 1) {
    view.classList.remove('shared');
    reduce ? view.classList.add('shared') : later(1300, () => view.classList.add('shared'));
  } else {
    const slots = $$('.vlog-slot', view), bars = $$('.vlog-bars i', view);
    const per = STEP_MS / slots.length;
    bars.forEach((b) => (b.style.transform = 'scaleX(0)'));
    slots.forEach((s, k) => {
      later(k * per, () => {
        slots.forEach((x, m) => x.classList.toggle('on', m === k));
        if (!reduce) animate(bars[k], { scaleX: [0, 1], duration: per, ease: 'linear' });
      });
    });
  }
  if (moAuto) later(STEP_MS, () => runMoStep((moStep + 1) % moSteps.length));
}
moSteps.forEach((b, i) => b.addEventListener('click', () => runMoStep(i)));
inView('.moments', () => {
  runMoStep(moStep);
  return () => { moTimers.forEach(clearTimeout); moTimers = []; };
}, { amount: 0.3 });

// ---------- everything inside: accessible tabs ----------
// Same behaviour as the app's Home switcher: sliding thumb, tiles enter from the side you moved toward.
const insideTabs = $$<HTMLButtonElement>('.segbar .seg');
const segThumb = $('.segbar .thumb');
let segIdx = 0;
function selectTab(tab: HTMLButtonElement) {
  const idx = insideTabs.indexOf(tab);
  const dir = Math.sign(idx - segIdx);
  segIdx = idx;
  segThumb.style.transform = `translateX(calc(${idx} * (100% + 4px)))`;
  insideTabs.forEach((t) => {
    const on = t === tab;
    t.setAttribute('aria-selected', String(on));
    t.tabIndex = on ? 0 : -1;
    $(`#${t.getAttribute('aria-controls')}`).hidden = !on;
  });
  if (!reduce && dir) animate(`#${tab.getAttribute('aria-controls')} .app-tile`, { opacity: [0, 1], x: [dir * 28, 0], duration: 500, delay: stagger(30), ease: 'outExpo' });
}
insideTabs.forEach((t, i) => {
  t.addEventListener('click', () => selectTab(t));
  t.addEventListener('keydown', (e) => {
    const d = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0;
    if (!d) return;
    const next = insideTabs[(i + d + insideTabs.length) % insideTabs.length];
    next.focus();
    selectTab(next);
  });
});

$('#year').textContent = String(new Date().getFullYear());
