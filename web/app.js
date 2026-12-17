/* Muscu 3/7 · interface web (portée de l'app iPhone). La logique est dans core.js. */
{
const { I18N, t, L, D, nf, mmss, hms, uid, GROUPS, DEFAULT_DAYS, FAMILY, AMAP, UNI, muscles, families, volume, PORTION_NAMES, P, S, Rewards, Ranks, Skins, skinProgress, emptyData } = Core;
const $ = s => document.querySelector(s);
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

/* ---------- Réglages (sur cet appareil) ---------- */
const LS = {
  get(k, d) { try { const v = localStorage.getItem(k); return v == null ? d : JSON.parse(v); } catch { return d; } },
  set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} }
};
const Prefs = Object.assign({ lang: 'auto', sound: true, rewardSound: true, rewardAnim: true, countdown: true, warmup: true, warmupMinutes: 5, haptics: true, memo: true, localOnly: false }, LS.get('m37prefs', {}));
const savePrefs = () => LS.set('m37prefs', Prefs);
function applyLang() {
  const nav = (navigator.language || 'fr').slice(0, 2);
  I18N.lang = Prefs.lang === 'auto' ? (nav === 'fr' ? 'fr' : 'en') : Prefs.lang;
  document.documentElement.lang = I18N.lang;
}

/* ---------- Stockage : compte Claude (privé, synchronisé) ou cet appareil ---------- */
const Store = {
  mode: 'local', db: null, base: '', synced: {}, timer: null, busy: false,
  docs() {
    const d = S.data, out = {};
    for (const l of d.logs) out['logs/' + l.id] = l;
    for (const w of d.weights) out['poids/' + w.id] = w;
    out['conf/main'] = { v: 3, flip: d.flip, program: d.program, customEx: d.customEx, profile: d.profile, skin: d.skin, absences: d.absences,
      cycleWeek: d.cycleWeek, pauseAsked: d.pauseAsked, ramps: d.ramps, seenLevel: d.seenLevel, summary: d.summary ?? null };
    out['conf/drafts'] = { drafts: d.drafts };
    return out;
  },
  saveLocal() { LS.set('m37data', S.data); },
  schedule() {
    Store.saveLocal();
    if (Store.mode !== 'db') return;
    clearTimeout(Store.timer);
    Store.timer = setTimeout(Store.push, 600);
  },
  async push() {
    if (Store.busy) { Store.schedule(); return; }
    Store.busy = true;
    try {
      const want = Store.docs(), db = Store.db;
      for (const [p, v] of Object.entries(want)) {
        const j = JSON.stringify(v);
        if (Store.synced[p] === j) continue;
        await db.doc(Store.base + p).set(JSON.parse(j));
        Store.synced[p] = j;
      }
      for (const p of Object.keys(Store.synced)) if (!(p in want)) { await db.doc(Store.base + p).delete(); delete Store.synced[p]; }
      setSync('');
    } catch (e) { setSync(L('Synchronisation en attente')); } finally { Store.busy = false; }
  },
  async connect() {
    try {
      if (!window.claude?.use || Prefs.localOnly) return;
      const [db, u] = await Promise.all([claude.use('db'), claude.use('user')]);
      if (!db || !u) return;
      const id = await u.id();
      if (!id) return;
      const base = 'data/users/' + id + '/lists/';
      const timeout = p => Promise.race([p, new Promise((_, r) => setTimeout(() => r(new Error('délai')), 10000))]);
      const [ls, ws, conf, dr] = await timeout(Promise.all([db.collection(base + 'logs').get(), db.collection(base + 'poids').get(), db.doc(base + 'conf/main').get(), db.doc(base + 'conf/drafts').get()]));
      if (ls.metadata?.fromCache && !ls.docs.length) return;
      Store.db = db; Store.base = base; Store.mode = 'db';
      // Ce qui est sur le compte fait foi ; ce qui n'existe que sur cet appareil y est ajouté
      const remote = { logs: ls.docs.map(x => x.data()), weights: ws.docs.map(x => x.data()) };
      for (const l of remote.logs) Store.synced['logs/' + l.id] = JSON.stringify(l);
      for (const w of remote.weights) Store.synced['poids/' + w.id] = JSON.stringify(w);
      const logs = new Map(S.data.logs.map(l => [l.id, l]));
      for (const l of remote.logs) { const c = S.cleanLog(l); if (c) logs.set(c.id, { ...l, ...c }); }
      S.data.logs = [...logs.values()];
      const wm = new Map(S.data.weights.map(w => [w.id, w]));
      for (const w of remote.weights) { const c = S.cleanWeight(w); if (c) wm.set(c.id, c); }
      S.data.weights = [...wm.values()];
      if (conf.exists) {
        const c = conf.data();
        Store.synced['conf/main'] = JSON.stringify(c);
        if (c.v >= 3) Object.assign(S.data, { flip: !!c.flip, program: c.program ?? null, customEx: S.cleanCustom(c.customEx), profile: { ...S.data.profile, ...(c.profile ?? {}) },
          skin: c.skin ?? 'acier', absences: Array.isArray(c.absences) ? c.absences : [], cycleWeek: c.cycleWeek ?? null, pauseAsked: c.pauseAsked ?? null,
          ramps: c.ramps ?? {}, seenLevel: c.seenLevel ?? 0 });
        else S.data.flip = !!c.flip;
      }
      if (dr.exists) { Store.synced['conf/drafts'] = JSON.stringify(dr.data()); S.data.drafts = { ...(dr.data().drafts ?? {}), ...S.data.drafts }; }
      S.applyProgram();
      S.closeStaleDrafts(false);
      Store.schedule();
      render();
    } catch (e) { Store.mode = 'local'; }
  },
  load() {
    let d = LS.get('m37data', null);
    if (!d) {
      // Ancienne version web : séances, pesées et semaine
      d = emptyData();
      d.logs = LS.get('m37logs', []).map(S.cleanLog).filter(Boolean);
      d.weights = LS.get('m37poids', []).map(S.cleanWeight).filter(Boolean);
      d.flip = !!LS.get('m37conf', {})?.flip;
    }
    S.data = Object.assign(emptyData(), d);
    S.data.profile = Object.assign({ name: '', sex: 'h' }, S.data.profile);
    S.applyProgram();
  }
};
let syncMsg = '';
function setSync(m) { syncMsg = m; }
S.onSave = () => Store.schedule();

/* ---------- Sons et vibrations ---------- */
const Sound = {
  play(id) { const a = document.getElementById(id); if (!a) return; try { a.currentTime = 0; a.play()?.catch(() => {}); } catch {} },
  bip() { if (Prefs.sound && Prefs.countdown) Sound.play('sBip'); },
  end() { if (Prefs.sound) Sound.play('sFin'); },
  win() { if (Prefs.rewardSound) Sound.play('sWin'); },
  level() { if (Prefs.rewardSound) Sound.play('sLvl'); }
};
const buzz = p => { if (Prefs.haptics) try { navigator.vibrate?.(p); } catch {} };

/* ---------- État de l'interface ---------- */
const UI = { volWeek: null, volAll: false, tab: LS.get('m37tab', 0), dayId: null, missing: new Set(), msg: '', wave: null, calView: 2, calAnchor: D.today(), calSel: D.today(), chartEx: null };
function setTab(i) { UI.tab = i; LS.set('m37tab', i); render(); scrollTo(0, 0); }

/* ---------- Coach : même déroulé que l'app ---------- */
const E = {
  active: false, minimized: false, free: false, dayId: '', week: 'A', block: 0, title: '', steps: [], at: 0, end: null, paused: null,
  restTotal: 0, withWarm: false, warmRegion: null, warmTips: [], stepStart: 0, lastSec: -1, pauseStart: null, turning: false, queued: 0,
  get step() { return E.steps[E.at] ?? null; },
  get isRest() { return E.step ? !E.step.work : false; },
  get inWarmup() { return !!E.step?.warm; },
  get nextWork() { return E.steps.slice(E.at + 1).find(s => s.work) ?? null; },
  remaining() { if (E.paused != null) return E.paused; return E.end ? Math.max(0, E.end - Date.now() / 1000) : 0; },
  start(dayId, week, block, at = 0, end = null, paused = null, warm = null) {
    const d = P.day(dayId), blocks = P.blocks(d, week);
    if (!blocks.length) return;
    const i = Math.min(Math.max(block, 0), blocks.length - 1), b = blocks[i], f = P.fmt(b, d.upper, week), dr = S.draft(dayId, week);
    let list = P.steps(b, f).map(s => s.work ? { ...s, ex: S.actual(s.ex, dr) } : s);
    const region = P.region(b, d.upper);
    const started = dr.times.some(m => m.b === i && !m.warm) || b.ex.some(x => dr.res[x + '|' + f] != null);
    const useWarm = region != null && (warm ?? (Prefs.warmup && at === 0 && !dr.warmed.includes(region) && !started));
    E.warmRegion = useWarm ? region : null; E.warmTips = [];
    if (useWarm) {
      const x = b.ex[0] ? S.actual(b.ex[0], dr) : null;
      const kg = dr.kg[b.ex[0] + '|' + f] ?? (x ? S.startKg(x, f) : null);
      list = [...P.warmup(region, Prefs.warmupMinutes), ...list];
      const part = blocks.filter(x => P.region(x, d.upper) === region).flatMap(x => x.ex).map(x => S.actual(x, dr));
      E.warmTips = P.warmupTips(region, part, x, kg);
    }
    Object.assign(E, { steps: list, withWarm: useWarm, title: b.ex.map(x => P.name(S.actual(x, dr))).join(' ↔ '), dayId, week, block: i, free: false,
      at: Math.min(Math.max(at, 0), list.length), end, paused, minimized: false, active: true, turning: false, queued: 0 });
    E.markStarted(); E.closeMark(false);
    E.enter(end != null || paused != null);
    E.startTimer(); renderCoach();
  },
  startFree(secs) {
    Object.assign(E, { steps: [{ work: false, ex: '', label: L('Minuteur'), secs, warm: false }], title: L('Minuteur'), free: true, withWarm: false, at: 0, end: null, paused: null, minimized: false, active: true });
    E.enter(false); E.startTimer(); renderCoach();
  },
  restore() {
    const c = LS.get('m37coach', null);
    if (E.active || !c || c.free) return;
    if (!(c.date === D.today() || S.isOpen(S.draft(c.day, c.week)))) return;
    E.start(c.day, c.week, c.block, c.at, c.end, c.paused, c.warm ?? false);
    E.minimized = true; renderCoach();
  },
  advance() { E.addPausedNow(); E.end = null; E.paused = null; E.at++; E.enter(false); },
  jump(i) {
    if (i < 0 || i >= E.steps.length || i === E.at) return;
    E.addPausedNow(); E.closeMark(false);
    if (i < E.at) E.forget(i, E.at - 1);
    E.end = null; E.paused = null; E.at = i; E.enter(false);
  },
  get seriesIdx() { return E.steps.map((s, i) => (s.work || s.warm) ? i : -1).filter(i => i >= 0); },
  get currentSeries() {
    const w = E.seriesIdx;
    if (E.isRest && !E.step?.warm) return w.find(i => i > E.at) ?? (w.at(-1) ?? 0) + 1;
    return [...w].reverse().find(i => i <= E.at) ?? 0;
  },
  skipWarmup() { const i = E.steps.findIndex(s => !s.warm); if (i < 0) return; E.end = null; E.paused = null; E.at = i; E.enter(false); },
  togglePause() {
    if (!E.isRest) return;
    if (E.paused != null) { E.end = Date.now() / 1000 + E.paused; E.paused = null; E.addPausedNow(); }
    else { E.paused = E.remaining(); E.end = null; E.pauseStart = Date.now() / 1000; }
    E.lastSec = -1; E.persist(); renderCoach();
  },
  addTime(s) { if (!E.isRest) return; if (E.paused != null) E.paused += s; else if (E.end) E.end += s; E.restTotal += s; E.lastSec = -1; E.persist(); renderCoach(); },
  quit() { E.closeMark(false); E.stopTimer(); LS.set('m37coach', null); E.active = false; E.minimized = false; renderCoach(); },
  finishSession() {
    const day = P.day(E.dayId), wk = E.week, free = E.free;
    E.quit();
    if (free) return;
    const log = S.finishSession(day, wk);
    if (log) { UI.dayId = S.nextDayId(); showDone(log); }
    render();
  },
  abandonSession() { const d = E.dayId, w = E.week, free = E.free; E.quit(); if (!free) S.abandonSession(d, w); render(); },
  addPausedNow() { if (E.pauseStart != null) { E.addPaused(Date.now() / 1000 - E.pauseStart); E.pauseStart = null; } },
  enter(keepEnd) {
    E.closeMark(true);
    const s = E.step;
    if (!s) { E.complete(); return; }
    if (E.withWarm && !s.warm) E.markWarmDone();
    E.openMark(s);
    E.stepStart = Date.now() / 1000;
    if (s.work) { E.end = null; E.paused = null; E.restTotal = 0; }
    else {
      E.restTotal = Math.max(s.secs, E.paused ?? 0, E.end ? E.end - Date.now() / 1000 : 0);
      if (!keepEnd) { E.end = Date.now() / 1000 + s.secs; E.paused = null; E.restTotal = s.secs; }
    }
    E.lastSec = -1; E.persist(); renderCoach();
  },
  complete() {
    E.stopTimer(); LS.set('m37coach', null);
    const done = !E.free ? E.block : null;
    E.active = false; E.minimized = false; renderCoach();
    if (done != null) { buzz([30, 60, 30]); askFeel(E.dayId, E.week, done); }
  },
  markStarted() { if (E.free) return; const d = S.draft(E.dayId, E.week); if (d.started == null) { d.started = D.now(); S.setDraft(d, E.dayId, E.week); } },
  markWarmDone() { const r = E.warmRegion; if (!r) return; const d = S.draft(E.dayId, E.week); if (!d.warmed.includes(r)) { d.warmed.push(r); S.setDraft(d, E.dayId, E.week); } },
  openMark(s) { if (E.free) return; const d = S.draft(E.dayId, E.week); d.times.push({ b: E.block, x: s.ex, l: s.label, w: s.work, warm: !!s.warm, s: D.now(), e: null }); if (d.times.length > 600) d.times.splice(0, d.times.length - 600); S.setDraft(d, E.dayId, E.week); },
  closeMark(done) {
    if (E.free || !E.dayId) return;
    const d = S.draft(E.dayId, E.week);
    let i = -1; for (let k = d.times.length - 1; k >= 0; k--) if (d.times[k].e == null) { i = k; break; }
    if (i < 0) return;
    if (!done && d.times[i].w) d.times.splice(i, 1); else d.times[i].e = D.now();
    S.setDraft(d, E.dayId, E.week);
  },
  forget(a, b) {
    if (E.free) return;
    const d = S.draft(E.dayId, E.week);
    for (const s of E.steps.slice(a, b + 1)) if (s.work) {
      for (let k = d.times.length - 1; k >= 0; k--) { const m = d.times[k]; if (m.b === E.block && m.x === s.ex && m.l === s.label && m.w) { d.times.splice(k, 1); break; } }
    }
    S.setDraft(d, E.dayId, E.week);
  },
  addPaused(secs) { if (E.free || !(secs > 0)) return; const d = S.draft(E.dayId, E.week); d.pausedSecs += secs; S.setDraft(d, E.dayId, E.week); },
  persist() {
    LS.set('m37coach', E.free ? null : { date: D.today(), day: E.dayId, week: E.week, block: E.block, at: E.at, end: E.end, paused: E.paused, warm: E.withWarm });
  },
  startTimer() { E.stopTimer(); E.timer = setInterval(E.tick, 200); },
  stopTimer() { clearInterval(E.timer); E.timer = null; },
  tick() {
    if (!E.active) return;
    if (!E.isRest || E.paused != null || !E.end) return;
    const left = E.end - Date.now() / 1000, sec = Math.ceil(left);
    if (sec !== E.lastSec) {
      E.lastSec = sec;
      if (sec >= 1 && sec <= 5 && Prefs.countdown) { Sound.bip(); buzz(25); }
      updateRing();
    }
    if (left <= 0) { if (left > -3) { Sound.end(); buzz([60, 40, 60]); } E.advance(); }
  },
  target(forward) {
    if (forward) { if (E.inWarmup) return E.steps.findIndex(s => !s.warm); return E.at + 1 < E.steps.length ? E.at + 1 : null; }
    return E.at > 0 ? E.at - 1 : null;
  },
  /** Tourne la page ; un toucher pendant l'animation attend son tour */
  turn(forward) {
    if (E.turning) { E.queued += forward ? 1 : -1; return; }
    if (E.target(forward) == null) return;
    E.turning = true; buzz(10);
    const pg = $('#cpage');
    if (pg && !matchMedia('(prefers-reduced-motion:reduce)').matches) { pg.style.transform = `translateX(${forward ? -520 : 520}px) rotate(${forward ? -6 : 6}deg)`; pg.style.opacity = '0'; }
    setTimeout(() => {
      if (forward) { if (E.inWarmup) E.skipWarmup(); else E.advance(); }
      else { const i = E.target(false); if (i != null) E.jump(i); }
      E.turning = false;
      if (E.queued) { const f = E.queued > 0; E.queued += f ? -1 : 1; if (E.target(f) != null) E.turn(f); else E.queued = 0; }
    }, 160);
  }
};

/* ---------- En-tête et onglets ---------- */
const ICON = {
  today: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M4 9h2v6H4zM7 7h2v10H7zM10 11h4v2h-4zM15 7h2v10h-2zM18 9h2v6h-2z"/></svg>',
  ranks: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 3h10v2h3v3a4 4 0 0 1-4 4 5 5 0 0 1-3 2.9V17h3v3H8v-3h3v-2.1A5 5 0 0 1 8 12a4 4 0 0 1-4-4V5h3zm-1 4v1a2 2 0 0 0 1.2 1.8A5 5 0 0 1 7 8V7zm11 0v1a5 5 0 0 1-.2 1.8A2 2 0 0 0 18 8V7z"/></svg>',
  prog: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 3v18h18"/><path d="M7 15l4-5 3 3 5-6"/></svg>'
};
function avatarHTML(size = 56, withBadge = true) {
  const p = S.progression, r = Ranks.get(p.rank), name = S.data.profile.name || '';
  const R = size / 2 - 3, C = 2 * Math.PI * R, prog = Math.max(0.02, p.levelProgress);
  const photo = LS.get('m37photo', null);
  return `<span class="ava" style="width:${size}px;height:${size}px"><svg viewBox="0 0 ${size} ${size}"><defs><linearGradient id="rg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${r.c1}"/><stop offset="1" stop-color="${r.c2}"/></linearGradient></defs>
    <circle cx="${size / 2}" cy="${size / 2}" r="${R}" fill="none" stroke="var(--line)" stroke-width="4.5"/>
    <circle cx="${size / 2}" cy="${size / 2}" r="${R}" fill="none" stroke="url(#rg)" stroke-width="4.5" stroke-linecap="round" stroke-dasharray="${C * prog} ${C}" transform="rotate(-90 ${size / 2} ${size / 2})"/></svg>
    <span class="in">${photo ? `<img src="${esc(photo)}" alt="">` : esc((name.trim()[0] ?? '').toUpperCase()) || '<svg width="60%" viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="8" r="4.5"/><path d="M3 22c1-5 5-7.5 9-7.5s8 2.5 9 7.5z"/></svg>'}</span>
    ${withBadge ? `<span class="lvl" style="background:linear-gradient(${r.c1},${r.c2})">${p.level}</span>` : ''}</span>`;
}
function renderHead() {
  const titles = [L("Aujourd'hui"), L('Rangs'), L('Progrès')];
  const over = UI.tab === 0 ? new Date().toLocaleDateString(I18N.lang === 'en' ? 'en-GB' : 'fr-BE', { weekday: 'long', day: 'numeric', month: 'short' }) + t(' · Semaine %@', S.week) : '';
  $('#head').innerHTML = `<div class="t">${over ? `<div class="lab">${esc(over)}</div>` : ''}<h1>${esc(titles[UI.tab])}</h1></div>
    ${UI.tab === 0 && Prefs.memo ? `<button class="ibtn" data-act="memo" aria-label="${esc(L('Mémo de la méthode'))}">?</button>` : ''}
    <button data-act="profile" aria-label="${esc(L('Profil'))}" style="min-height:56px">${avatarHTML(56)}</button>`;
  $('#tabs').innerHTML = [['today', L("Aujourd'hui")], ['ranks', L('Rangs')], ['prog', L('Progrès')]].map(([k, l], i) =>
    `<button data-tab="${i}" ${UI.tab === i ? 'aria-current="page"' : ''}>${ICON[k]}<span>${esc(l)}</span></button>`).join('');
}

/* ---------- Aujourd'hui ---------- */
function renderToday() {
  const week = S.week;
  if (!UI.dayId) { const o = S.openSession(); UI.dayId = o ? o.day : S.nextDayId(); }
  const day = P.day(UI.dayId), blocks = P.blocks(day, week), dr = S.draft(day.id, week);
  const open = S.openSession();
  const saved = open?.day === day.id ? null : S.todayLog(day.id);
  const doneDraft = blocks.filter(b => S.stepDone(b, P.fmt(b, day.upper, week), dr)).length;
  const done = saved ? Math.min(new Set(saved.entries.map(e => e.step)).size, blocks.length) : doneDraft;
  const advices = S.advices(day, week);
  const heavy = (week === 'A') === day.upper ? '4×5' : '4×8';
  const m = muscles(blocks.flatMap(b => b.ex).map(x => S.actual(x, dr)));
  const allDone = doneDraft === blocks.length || S.data.logs.some(l => l.day === day.id && l.date === D.today());
  let h = '';
  if (open && !E.active) {
    const od = P.day(open.day);
    const total = P.blocks(od, open.week).reduce((n, b) => n + P.steps(b, P.fmt(b, od.upper, open.week)).filter(s => s.work).length, 0);
    const pct = total ? Math.min(100, Math.round(S.doneSets(open.draft) / total * 100)) : 0;
    h += `<div class="card row2"><span class="ic" style="background:var(--accS);color:var(--acc)">⏱</span><div class="tx"><b>${esc(t('Séance en cours · %@', P.title(od)))}</b><span class="cap">${esc(t('%lld %% fait', pct))}</span></div>
      <button class="link" data-act="ongoing-menu" style="min-width:44px;flex:none" aria-label="${esc(L('Plus'))}">•••</button><button class="go" style="min-height:40px;padding:0 14px;font-size:13px;flex:none" data-act="resume">${esc(L('Reprendre'))}</button></div>`;
  }
  h += `<section class="hero"><span class="big disp" aria-hidden="true">3/7</span>
    <div class="top"><button class="wk" data-act="week">${esc(t('Semaine %@', week))}</button><span class="chip force">${esc(t('Force %@', heavy))}</span></div>
    <h2 class="disp">${esc(P.title(day))}</h2>
    <div class="row"><div class="stat"><b class="disp">${P.dayMinutes(day, week)}</b><span>min</span></div><div class="stat"><b class="disp">${done}/${blocks.length}</b><span>${esc(L('étapes'))}</span></div>
    <button class="go" data-act="start">▶ ${esc(saved ? L('Refaire') : (done === 0 ? L('Démarrer') : L('Continuer')))}</button></div></section>`;
  h += `<button class="card mus" data-act="muscles"><div style="flex:1"><b>${esc(allDone ? L("Muscles travaillés aujourd'hui") : L("Muscles à travailler aujourd'hui"))}</b>
    <div class="tags">${families(m.primary).map(f => `<span class="tag">${esc(f)}</span>`).join('')}${families(m.support).filter(f => !families(m.primary).includes(f)).map(f => `<span class="tag s">${esc(f)}</span>`).join('')}</div></div><span class="cap">›</span></button>`;
  h += `<div class="seg" role="group" aria-label="${esc(L('Séance'))}">${P.days.map(d => `<button data-day="${d.id}" aria-pressed="${d.id === day.id}">${esc(P.title(d))}</button>`).join('')}</div>`;
  if (advices.length && !dr.advised)
    h += `<button class="card row2" data-act="advice" style="text-align:left"><span class="ic" style="color:var(--acc);font-size:22px">⇅</span><div class="tx"><b>${esc(t('%lld charge%@ à revoir', advices.length, advices.length > 1 ? 's' : ''))}</b><span class="cap">${esc(L("D'après tes ressentis des dernières séances"))}</span></div><span class="cap">›</span></button>`;
  if (saved)
    h += `<button class="card row2" data-act="editlog" data-id="${esc(saved.id)}" style="text-align:left"><span class="ic" style="background:var(--ok);color:#fff">✓</span><div class="tx"><b>${esc(L('Séance enregistrée'))}</b><span class="cap">${esc(L('%lld exercices faits · toucher pour modifier').replace('%lld', saved.entries.filter(e => S.result(e) !== 'skip').length))}</span></div><span class="link">✎</span></button>`;
  h += `<div style="display:flex;justify-content:space-between;align-items:center;margin:4px 4px -6px"><span class="lab">${esc(L('Au programme'))}</span><button class="link" data-act="program">${esc(L('Modifier'))}</button></div>`;
  blocks.forEach((b, i) => {
    const f = P.fmt(b, day.upper, week), res = b.ex.map(x => dr.res[x + '|' + f]?.state ?? null);
    const isDone = res.length && res.every(r => r != null), sk = res.filter(r => r === 'skip').length;
    const [txt, fg, bg] = !isDone ? [L('À faire'), 'var(--sub)', 'var(--line)'] : sk === 0 ? [L('Validé'), 'var(--ok)', 'var(--okS)'] : sk === res.length ? [L('Non faite'), 'var(--sub)', 'var(--line)'] : [t('Terminé · %lld non fait', sk), 'var(--part)', 'var(--partS)'];
    h += `<section class="step"><div class="hd"><span class="lab">${esc(P.stepTitle(b, i))}</span><span class="chip" style="color:${fg};background:${bg}">${esc(txt)}</span></div><div class="card">`;
    for (const x of b.ex) h += exLine(day, week, i, x, f, dr);
    if (!isDone) h += `<button class="coachl" data-act="coach" data-b="${i}">▶ ${esc(L('Lancer le coach'))}</button>`;
    h += `<p class="sub">${esc(P.subtitle(b, f))}</p></div></section>`;
  });
  h += `<button class="pbtn ink" data-act="finish">${esc(L('Terminer et enregistrer'))}</button>`;
  if (UI.msg) h += `<p class="cap">${esc(UI.msg)}</p>`;
  h += `<button class="sbtn" data-act="timer">⏱ ${esc(L('Minuteur'))}</button>`;
  if (syncMsg) h += `<p class="cap">${esc(syncMsg)}</p>`;
  return h;
}
function exLine(day, week, i, x, f, dr) {
  const key = x + '|' + f, real = S.actual(x, dr), last = S.last(real, f), r = dr.res[key];
  const kg = dr.kg[key] ?? S.startKg(real, f);
  const mid = day.id + '|' + week + '|' + key, miss = UI.missing.has(mid);
  let note;
  if (r?.state === 'ok') note = L('Toutes les séries réussies');
  else if (r?.state === 'part') note = L('En partie') + (r.last ? ' · ' + r.last.join(' / ') : '');
  else if (r?.state === 'skip') note = L('Non fait') + (r.why ? ' · ' + L(r.why).toLowerCase() : '');
  else if (last) note = t('Dernière fois (%@) : %@ kg', D.label(last.date), nf(last.entry.kg));
  else if (Core.DEFAULTS[x] != null) note = L('Charge de départ, à ajuster');
  else note = L('Pas encore de charge notée');
  if (real !== x) note = t('Remplace %@ · ', P.name(x)) + note;
  if (UNI.has(x) && !r) note += L(' · 1 côté à la fois');
  const wave = UI.wave === mid ? ' wave' : '';
  return `<div class="ex"><button class="dot${wave}" data-act="result" data-b="${i}" data-x="${esc(x)}" aria-label="${esc(t('Résultat de %@', P.name(real)))}"><i class="${r?.state ?? ''}">${r?.state === 'ok' ? '✓' : r?.state === 'part' ? '−' : r?.state === 'skip' ? '✕' : ''}</i></button>
    <div class="nm"><b style="${r?.state === 'skip' ? 'color:var(--sub)' : ''}">${esc(P.name(real))}</b><span style="${r?.state === 'part' ? 'color:var(--part)' : ''}">${esc(note)}</span>${miss ? `<span style="color:var(--acc);font-weight:700;display:block">${esc(L('Indique la charge pour lancer le coach'))}</span>` : ''}</div>
    <label class="kg"><input class="${miss ? 'miss' : ''}" inputmode="decimal" data-kg="${esc(key)}" data-mid="${esc(mid)}" value="${kg != null ? esc(nf(kg)) : ''}" aria-label="${esc(t('Charge de %@', P.name(real)))}">kg</label></div>`;
}

/* ---------- Feuilles ---------- */
let sheetClose = null;
function openSheet({ title, body, left = L('Fermer'), right = null, foot = '', onRight = null, onClose = null }) {
  const lay = $('#layer');
  lay.innerHTML = `<div class="sheet-bg" data-act="sheet-bg"><div class="sheet" role="dialog" aria-modal="true" aria-label="${esc(title)}">
    <div class="bar"><button data-act="sheet-close">${esc(left)}</button><h3>${esc(title)}</h3>${right ? `<button data-act="sheet-right">${esc(right)}</button>` : '<span style="min-width:72px"></span>'}</div>
    <div class="body" id="sbody">${body}</div>${foot ? `<div class="foot">${foot}</div>` : ''}</div></div>`;
  sheetClose = () => { lay.innerHTML = ''; sheetClose = null; onClose?.(); };
  lay._right = onRight;
  document.body.style.overflow = 'hidden';
}
function closeSheet() { document.body.style.overflow = ''; sheetClose?.(); }
function dialog(title, msg, actions) {
  const el = document.createElement('div');
  el.className = 'dlg';
  el.innerHTML = `<div role="alertdialog" aria-modal="true"><b style="font-size:17px">${esc(title)}</b>${msg ? `<p class="cap">${esc(msg)}</p>` : ''}<div class="acts">${actions.map((a, i) => `<button data-i="${i}" class="${a.style ?? ''}">${esc(a.label)}</button>`).join('')}</div></div>`;
  el.addEventListener('click', e => {
    const b = e.target.closest('button[data-i]');
    if (b) { el.remove(); actions[+b.dataset.i].run?.(); } else if (e.target === el) el.remove();
  });
  document.body.append(el);
  el.querySelector('button')?.focus();
}

/* Résultat d'un exercice */
function openResult(dayId, week, block, ex) {
  const day = P.day(dayId), b = P.blocks(day, week)[block];
  if (!b) return;
  const f = P.fmt(b, day.upper, week), key = ex + '|' + f;
  const st = { state: 'ok', last: [], why: null, feel: null };
  const dr0 = S.draft(dayId, week), r0 = dr0.res[key];
  Object.assign(st, { state: r0?.state ?? 'ok', feel: r0?.feel ?? null, why: r0?.why ?? null, last: r0?.last ?? (b.kind === 'k37' ? [7, 6] : [b.kind === 'heavy' ? 3 : Math.max(b.sets - 1, 0)]) });
  const draw = () => {
    const dr = S.draft(dayId, week), real = S.actual(ex, dr), kg = dr.kg[key] ?? S.startKg(real, f) ?? 0;
    const opt = (s, ti, sub) => `<button class="opt" data-st="${s}" aria-pressed="${st.state === s}"><span class="r"></span><span><b>${esc(ti)}</b><span>${esc(sub)}</span></span></button>`;
    let h = `<div><h2 style="font-size:22px">${esc(P.name(real))}</h2><p class="cap">${esc(t('Étape %lld · %@ · %@ kg', block + 1, P.fmtLabel(f), nf(kg)))}</p></div>`;
    h += opt('ok', L('Toutes les séries réussies'), f === '37' ? L('3-4-5-6-7 sur les 2 cycles') : L('Toutes les séries prévues'));
    h += opt('part', L('En partie'), L("Tu indiques où tu t'es arrêté"));
    h += opt('skip', L("Pas fait aujourd'hui"), L("L'étape reste enregistrable, la charge ne change pas"));
    if (st.state === 'part') {
      if (b.kind === 'k37') {
        h += `<b>${esc(L('Dernière série réussie, par cycle'))}</b>`;
        for (let c = 0; c < 2; c++) h += `<div class="cyc"><span class="cap" style="width:64px">${esc(t('Cycle %lld', c + 1))}</span>${[3, 4, 5, 6, 7].map(n => `<button data-cyc="${c}" data-n="${n}" class="${n <= (st.last[c] ?? 0) ? 'on' : ''}">${n}</button>`).join('')}</div>`;
      } else {
        const n = b.kind === 'heavy' ? 4 : b.sets;
        h += `<div class="card" style="display:flex;align-items:center;gap:10px;padding:10px 14px"><span style="flex:1">${esc(t('Séries réussies : %lld sur %lld', st.last[0] ?? 0, n))}</span><button class="ibtn" data-sets="-1">−</button><button class="ibtn" data-sets="1" data-max="${n}">+</button></div>`;
      }
    }
    if (st.state === 'skip') h += `<b>${esc(L('Pourquoi ? (facultatif)'))}</b><div class="pills">${['Machine prise', 'Douleur', 'Manque de temps', 'Autre'].map(r => `<button data-why="${esc(r)}" aria-pressed="${st.why === r}">${esc(L(r))}</button>`).join('')}</div>`;
    if (st.state !== 'skip') {
      h += `<b>${esc(L("Comment c'était ?"))}</b>` + feelHTML(st.feel);
      if (st.feel != null) {
        const hist = [...S.history(real, f), { date: D.today(), e: { ex: real, fmt: f, kg, ok: st.state === 'ok', res: st.state, feel: st.feel } }];
        const a = S.advise(real, f, hist);
        h += `<p class="cap">${esc(a ? t('Prochaine fois : %@ kg. %@', nf(a.to), a.reason) : L('La charge reste la même tant que ce n\'est pas facile plusieurs fois de suite.'))}</p>`;
      }
    }
    h += `<button class="coachl" data-act="swap">⇄ ${esc(L('Remplacer par un autre exercice'))}</button>`;
    if (real !== ex) h += `<button class="coachl" style="color:var(--ink)" data-act="unswap">${esc(t('Revenir à %@', P.name(ex)))}</button>`;
    $('#sbody').innerHTML = h;
  };
  const has = dr0.res[key] != null;
  openSheet({ title: L('Résultat'), body: '', right: has ? L('Effacer') : null, foot: `<button class="pbtn" data-act="res-save">${esc(L('Enregistrer'))}</button>`,
    onRight: () => { S.clearResult(dayId, week, block, ex, key); closeSheet(); render(); } });
  draw();
  const body = $('#sbody');
  body.onclick = e => {
    const o = e.target.closest('[data-st]'); if (o) { st.state = o.dataset.st; draw(); return; }
    const c = e.target.closest('[data-cyc]'); if (c) { const i = +c.dataset.cyc, n = +c.dataset.n; while (st.last.length < 2) st.last.push(7); st.last[i] = st.last[i] === n ? n - 1 : n; draw(); return; }
    const s = e.target.closest('[data-sets]'); if (s) { const max = b.kind === 'heavy' ? 4 : b.sets; st.last = [Math.min(Math.max((st.last[0] ?? 0) + +s.dataset.sets, 0), max)]; draw(); return; }
    const w = e.target.closest('[data-why]'); if (w) { st.why = st.why === w.dataset.why ? null : w.dataset.why; draw(); return; }
    const fe = e.target.closest('[data-feel]'); if (fe) { st.feel = +fe.dataset.feel; draw(); return; }
    if (e.target.closest('[data-act=swap]')) { pickExercise(L('Remplacer pour cette séance'), x => { const d = S.draft(dayId, week); if (x === ex) delete d.swap[ex]; else d.swap[ex] = x; S.setDraft(d, dayId, week); openResult(dayId, week, block, ex); }); return; }
    if (e.target.closest('[data-act=unswap]')) { const d = S.draft(dayId, week); delete d.swap[ex]; S.setDraft(d, dayId, week); draw(); }
  };
  $('#layer')._save = () => {
    const d = S.draft(dayId, week);
    if (d.started == null) d.started = D.now();
    const r = { state: st.state };
    if (st.state === 'part') r.last = st.last;
    if (st.state === 'skip' && st.why) r.why = st.why;
    if (st.state !== 'skip' && st.feel != null) r.feel = st.feel;
    d.res[key] = r;
    S.setDraft(d, dayId, week);
    buzz(10);
    closeSheet();
    UI.wave = dayId + '|' + week + '|' + key;
    render();
    setTimeout(() => { UI.wave = null; }, 800);
    setTimeout(() => celebrateAfter(dayId, week, block, b, f, S.draft(dayId, week), P.name(S.actual(ex, d)), st.state), 400);
  };
}
function feelHTML(sel) {
  const labels = ['Trop facile', 'Facile', 'Normal', 'Difficile', 'Très difficile'];
  const hints = ["J'aurais pu en faire 4 de plus", '2 ou 3 de plus', '1 ou 2 de plus, bonne technique', 'Plus rien dans le réservoir', 'Technique dégradée ou série ratée'];
  const cols = ['#2F7DD1', '#1E8E4A', '#9AA0A6', '#E08A00', '#D7193F'];
  return `<div style="display:grid;gap:6px">${labels.map((l, i) => `<button class="feel" data-feel="${i}" aria-pressed="${sel === i}"><i style="background:${cols[i]}"></i><span style="flex:1"><b style="display:block;font-size:15px">${esc(L(l))}</b><span class="cap">${esc(L(hints[i]))}</span></span>${sel === i ? '<span class="link">✓</span>' : ''}</button>`).join('')}</div>`;
}
/* Ressenti demandé à la fin d'une étape faite avec le coach */
function askFeel(dayId, week, block) {
  const day = P.day(dayId), b = P.blocks(day, week)[block];
  if (!b) return;
  const f = P.fmt(b, day.upper, week), dr = S.draft(dayId, week);
  const st = Object.fromEntries(b.ex.map(x => [x, dr.res[x + '|' + f]?.feel ?? null]));
  const draw = () => { $('#sbody').innerHTML = `<p class="cap">${esc(L('Ton ressenti aide l\'app à ajuster tes charges.'))}</p>` + b.ex.map(x => `<b>${esc(P.name(S.actual(x, dr)))}</b><div data-fx="${esc(x)}">${feelHTML(st[x])}</div>`).join(''); };
  const save = () => {
    const d = S.draft(dayId, week);
    for (const x of b.ex) {
      const k = x + '|' + f;
      const r = d.res[k] ?? S.partial(d.times, block, S.actual(x, d), b) ?? { state: 'ok' };
      if (st[x] != null) r.feel = st[x];
      d.res[k] = r;
    }
    if (!d.rewarded.includes(block)) d.rewarded.push(block);
    S.setDraft(d, dayId, week);
    closeSheet(); render();
    setTimeout(() => celebrateAfter(dayId, week, block, b, f, S.draft(dayId, week), '', 'ok'), 300);
  };
  openSheet({ title: L('Étape terminée'), body: '', left: L('Plus tard'), foot: `<button class="pbtn" data-act="feel-save">${esc(L('Enregistrer'))}</button>`, onClose: null });
  $('#layer')._save = save;
  draw();
  $('#sbody').onclick = e => { const fe = e.target.closest('[data-feel]'), g = e.target.closest('[data-fx]'); if (fe && g) { st[g.dataset.fx] = +fe.dataset.feel; draw(); } };
}

/* ---------- Retour visuel : bandeau, son, confettis ---------- */
function celebrateAfter(dayId, week, i, b, f, snap, name, state) {
  if (!S.stepDone(b, f, snap)) { banner(t('%@ validé', name), state === 'ok' ? L('Toutes les séries réussies') : state === 'part' ? L('En partie') : L('Non fait'), state !== 'skip'); return; }
  const started = snap.times.some(m => m.b === i && !m.warm), fast = S.tooFast(snap.times, i, b, f), capped = S.xpCapped();
  const results = b.ex.map(x => snap.res[x + '|' + f]?.state ?? 'ok');
  const xp = fast || capped ? 0 : Rewards.stepXPFor(results);
  const why = capped ? L('déjà 2 séances récompensées en 24 h') : started ? L('étape faite trop vite') : L('étape cochée sans le coach');
  banner(t('Étape %lld terminée', i + 1), xp > 0 ? (xp >= 40 ? t('+%lld XP · tout réussi', xp) : t('+%lld XP', xp)) : t("Pas d'XP : %@", why), xp > 0);
}
let bannerT = null;
function banner(title, sub, earned) {
  document.querySelector('.banner')?.remove();
  const el = document.createElement('div');
  el.className = 'banner'; el.setAttribute('role', 'status');
  el.innerHTML = `<b>${esc(title)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}`;
  document.body.append(el);
  buzz(earned ? [20, 40, 20] : 15);
  if (earned) { Sound.win(); if (Prefs.rewardAnim) confetti(); }
  clearTimeout(bannerT); bannerT = setTimeout(() => el.remove(), 3200);
}
function confetti() {
  if (matchMedia('(prefers-reduced-motion:reduce)').matches) return;
  const cv = $('#confetti'), ctx = cv.getContext('2d');
  cv.classList.remove('hide'); cv.width = innerWidth * devicePixelRatio; cv.height = innerHeight * devicePixelRatio;
  const cols = ['#D7193F', '#FFD54A', '#4FC39A', '#4D8DF0', '#F59AAE', '#ffffff'];
  const bits = Array.from({ length: 42 }, () => ({ x: innerWidth / 2 + (Math.random() - .5) * 120, y: 50, vx: (Math.random() - .5) * 7, vy: Math.random() * -5 - 1, r: Math.random() * 6, c: cols[Math.floor(Math.random() * cols.length)], w: 5 + Math.random() * 5 }));
  const t0 = performance.now();
  const frame = now => {
    const k = (now - t0) / 1600;
    ctx.setTransform(devicePixelRatio, 0, 0, devicePixelRatio, 0, 0); ctx.clearRect(0, 0, innerWidth, innerHeight);
    for (const b of bits) { b.vy += .25; b.x += b.vx; b.y += b.vy; b.r += .15; ctx.save(); ctx.globalAlpha = Math.max(0, 1 - k); ctx.translate(b.x, b.y); ctx.rotate(b.r); ctx.fillStyle = b.c; ctx.fillRect(-b.w / 2, -2, b.w, 4); ctx.restore(); }
    if (k < 1) requestAnimationFrame(frame); else { ctx.clearRect(0, 0, innerWidth, innerHeight); cv.classList.add('hide'); }
  };
  requestAnimationFrame(frame);
}

/* Séance terminée : résumé */
function showDone(log) {
  const before = Rewards.compute(S.data.logs.filter(l => l.id !== log.id)), after = S.progression;
  const gained = after.xp - before.xp;
  const ok = log.entries.filter(e => S.result(e) === 'ok').length, doneN = log.entries.filter(e => S.result(e) !== 'skip').length;
  let body = `<div style="text-align:center;display:grid;gap:8px;padding:10px 0"><span class="disp" style="font-size:56px;color:var(--acc)">+${gained} XP</span>
    <b id="seance-enregistree">${esc(L('Séance enregistrée'))}</b><p class="cap">${esc(t('%lld exercices faits · %lld réussis', doneN, ok))}${log.active ? ' · ' + hms(log.active) : ''}</p>
    ${after.level > before.level ? `<p class="link">${esc(t('Niveau %lld', after.level))} !</p>` : ''}</div>`;
  if (gained === 0) body += `<p class="cap">${esc(L("Pas d'XP : étapes cochées sans le coach ou trop vite, ou déjà 2 séances récompensées en 24 h."))}</p>`;
  openSheet({ title: L('Bravo'), body, left: L('Terminé') });
  if (after.level > before.level) Sound.level(); else if (gained > 0) Sound.win();
  if (gained > 0 && Prefs.rewardAnim) confetti();
}

/* Conseils de charge */
function openAdvice() {
  const day = P.day(UI.dayId), week = S.week, list = S.advices(day, week), dec = {};
  const draw = () => {
    $('#sbody').innerHTML = `<p class="cap">${esc(L("D'après tes ressentis des dernières séances"))}</p>` + list.map((a, i) => `<div class="card" style="padding:14px;display:grid;gap:8px">
      <b>${esc(P.name(a.ex))} · ${esc(P.fmtLabel(a.fmt))}</b><span class="disp" style="font-size:28px">${nf(a.from)} → <span style="color:var(--acc)">${nf(a.to)} kg</span></span><span class="cap">${esc(a.reason)}</span>
      <div class="seg"><button data-adv="${i}" data-v="1" aria-pressed="${dec[i] === true}">${esc(L('Changer pour aujourd\'hui'))}</button><button data-adv="${i}" data-v="0" aria-pressed="${dec[i] === false}">${esc(L('Garder'))}</button></div></div>`).join('');
  };
  openSheet({ title: L('Charges à revoir'), body: '', foot: `<button class="pbtn" data-act="adv-save">${esc(L('Valider'))}</button>` });
  draw();
  $('#sbody').onclick = e => { const b = e.target.closest('[data-adv]'); if (b) { dec[+b.dataset.adv] = b.dataset.v === '1'; draw(); } };
  $('#layer')._save = () => {
    const d = S.draft(day.id, week);
    list.forEach((a, i) => { if (dec[i]) d.kg[a.key] = a.to; });
    d.advised = true; S.setDraft(d, day.id, week); closeSheet(); render();
  };
}

/* Bibliothèque d'exercices */
function pickExercise(title, done) {
  let body = GROUPS.map(([g, xs]) => `<span class="lab">${esc(L(g))}</span><div class="lst">${xs.map(x => `<button data-pick="${x}"><span class="grow">${esc(P.name(x))}</span></button>`).join('')}</div>`).join('');
  const custom = Object.keys(S.data.customEx);
  if (custom.length) body += `<span class="lab">${esc(L('Mes exercices'))}</span><div class="lst">${custom.map(x => `<button data-pick="${esc(x)}"><span class="grow">${esc(P.name(x))}</span></button>`).join('')}</div>`;
  body += `<div class="field"><span class="lab">${esc(L('Nouvel exercice'))}</span><input id="newex" maxlength="40" placeholder="${esc(L('Nom'))}"><button class="sbtn" data-act="addex">${esc(L('Créer'))}</button></div>`;
  openSheet({ title, body });
  $('#sbody').onclick = e => {
    const p = e.target.closest('[data-pick]');
    if (p) { closeSheet(); done(p.dataset.pick); return; }
    if (e.target.closest('[data-act=addex]')) { const id = S.addCustom($('#newex').value); if (id) { closeSheet(); done(id); } }
  };
}

/* Planche des muscles */
function boardHTML(primary, support) {
  const sx = S.data.profile.sex === 'f' ? 'f' : 'h';
  const has = () => true;
  const layer = (g, col) => has(g) ? `<i class="m" style="background:${col};-webkit-mask-image:url(img/mg_${sx}_${g}.png);mask-image:url(img/mg_${sx}_${g}.png)"></i>` : '';
  return `<div class="board" role="img" aria-label="${esc(t('Muscles travaillés : %@', families(primary).join(', ')))}"><img src="img/anat_fb_${sx}.png" alt="">${support.map(g => layer(g, '#F59AAE')).join('')}${primary.map(g => layer(g, '#D7193F')).join('')}</div>
    <div class="legend"><span><i style="background:#D7193F"></i>${esc(L('Principal'))}</span><span><i style="background:#F59AAE"></i>${esc(L('En soutien'))}</span></div>
    <div class="tags" style="display:flex;flex-wrap:wrap;gap:6px">${families(primary).map(f => `<span class="tag">${esc(f)}</span>`).join('')}${families(support).filter(f => !families(primary).includes(f)).map(f => `<span class="tag s">${esc(f)}</span>`).join('')}</div>`;
}
function openMuscles(title, exs) { const m = muscles(exs); openSheet({ title, body: boardHTML(m.primary, m.support) }); }

/* Mémo de la méthode */
function openMemo() {
  const card = (ti, inner) => `<div class="card" style="padding:16px;display:grid;gap:10px"><span class="lab">${esc(L(ti))}</span>${inner}</div>`;
  const md = s => esc(s).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>');
  let h = `<h2 class="disp" style="font-size:44px">${esc(L('La méthode 3/7'))}</h2><p>${esc(L('Beaucoup de répétitions avec très peu de repos : plus de travail utile en moins de temps.'))}</p>`;
  h += card('1 · Un cycle 3/7', `<div style="display:flex;align-items:flex-end;gap:10px;height:120px">${[3, 4, 5, 6, 7].map(n => `<div style="flex:1;text-align:center"><b class="disp" style="font-size:22px">${n}</b><div style="height:${n * 12}px;background:var(--acc);border-radius:8px"></div></div>`).join('')}</div><p>${md(L('5 séries de **3, 4, 5, 6 puis 7** répétitions, **même charge**, **15 s** de repos entre chaque. Soit 25 répétitions.'))}</p>`);
  h += card('2 · Une étape superset', [['≈ 2 min', 'Cycle 1 · exercice A', 0], ['30 s', 'Change de poste', 2], ['≈ 2 min', 'Cycle 1 · exercice B', 1], ['30 s', 'Change de poste', 2], ['≈ 2 min', 'Cycle 2 · exercice A', 0], ['30 s', 'Change de poste', 2], ['≈ 2 min', 'Cycle 2 · exercice B', 1]]
    .map(([a, b, k]) => `<div style="display:flex;gap:10px;align-items:center"><span class="cap" style="width:64px;text-align:right">${esc(L(a))}</span><b style="flex:1;padding:7px 12px;border-radius:10px;background:${k === 0 ? 'var(--accS)' : k === 1 ? 'var(--ink)' : 'var(--line)'};color:${k === 0 ? 'var(--accD)' : k === 1 ? 'var(--bg)' : 'inherit'}">${esc(L(b))}</b></div>`).join('') + `<p>${md(L('On alterne des **cycles complets**, jamais série par série. Le changement de poste sert de repos.'))}</p>`);
  h += card('3 · Quelle charge ?', `<b class="disp" style="font-size:36px;color:var(--acc)">${esc(L('≈ 70 % du max'))}</b><p>${md(L("Une charge que tu pourrais soulever **10 à 12 fois** d'affilée. La série de 7 doit être dure mais propre. Ton ressenti après chaque exercice aide l'app à ajuster."))}</p>`);
  h += card('4 · L\'étape Force', `<p>${esc(L('Un exercice lourd en début de séance. Le format alterne à chaque tour du programme (semaine A, puis semaine B) :'))}</p><div class="lst" style="display:grid;grid-template-columns:repeat(3,1fr)"><b></b><b>${esc(L('Haut'))}</b><b>${esc(L('Bas'))}</b><b>${esc(L('Semaine A'))}</b><span style="color:var(--acc);font-weight:800">4 × 5</span><span>4 × 8</span><b>${esc(L('Semaine B'))}</b><span>4 × 8</span><span style="color:var(--acc);font-weight:800">4 × 5</span></div>`);
  h += card('5 · Les repos', [['Entre deux séries 3/7', '15 s'], ['Superset, changement de poste', '30 s'], ['Un seul exercice, entre deux cycles', '2 min 30'], ['Force, entre deux séries', '1 min 30 à 2 min 30']].map(([a, b]) => `<div style="display:flex;gap:10px"><span style="flex:1">${esc(L(a))}</span><b class="num">${esc(L(b))}</b></div>`).join(''));
  h += `<p class="cap">${esc(L("Pas d'échec volontaire : la dernière série est dure, pas ratée."))}</p>`;
  openSheet({ title: L('Mémo'), body: h });
}

/* Séance enregistrée : modifier */
function openLogEditor(id) {
  const orig = S.log(id);
  if (!orig) return;
  const l = structuredClone(orig);
  const day = P.day(l.day);
  const draw = () => {
    const blocks = P.blocks(day, l.week, l.date);
    let h = '';
    blocks.forEach((b, i) => {
      const f = P.fmt(b, day.upper, l.week);
      h += `<span class="lab">${esc(P.stepTitle(b, i))}</span><div class="lst">`;
      const list = [...b.ex.map(x => ({ x, extra: false })), ...l.entries.filter(e => e.step === i && e.extra).map(e => ({ x: e.ex, extra: true }))];
      for (const { x, extra } of list) {
        const e = l.entries.find(en => en.step === i && (extra ? en.extra && en.ex === x : !en.extra && (en.ex === x || (!b.ex.includes(en.ex) && b.ex.indexOf(x) === 0))));
        const on = e && S.result(e) !== 'skip';
        h += `<div><button class="dot" data-tog="${i}|${esc(x)}|${extra ? 1 : 0}"><i class="${on ? 'ok' : ''}">${on ? '✓' : ''}</i></button><span class="grow">${esc(P.name(e?.ex ?? x))}${extra ? ` <span class="cap">${esc(L('(en plus)'))}</span>` : ''}</span>
          <label class="kg"><input inputmode="decimal" data-ekg="${i}|${esc(x)}|${extra ? 1 : 0}" value="${e ? esc(nf(e.kg)) : ''}">kg</label></div>`;
      }
      h += `<button data-addx="${i}" class="link">＋ ${esc(L('Ajouter un exercice en plus'))}</button></div>`;
      void f;
    });
    h += `<button class="sbtn" style="color:var(--acc)" data-act="dellog">${esc(L('Supprimer la séance'))}</button>`;
    h += `<p class="cap">${esc(L("Une séance enregistrée garde au plus l'XP qu'elle avait : décocher en retire, cocher ou corriger n'en ajoute pas. (Avant l'enregistrement, le rattrapage proposé au retour en rapporte encore.) Un exercice ajouté en plus compte dans l'historique et les charges, sans XP."))}</p>`;
    $('#sbody').innerHTML = h;
  };
  const find = (i, x, extra) => l.entries.findIndex(en => en.step === i && (extra ? en.extra && en.ex === x : !en.extra && (en.ex === x || P.blocks(day, l.week, l.date)[i]?.ex.indexOf(x) === 0 && !P.blocks(day, l.week, l.date)[i]?.ex.includes(en.ex))));
  openSheet({ title: D.label(l.date) + ' · ' + P.title(day), body: '', left: L('Annuler'), right: L('Enregistrer'),
    onRight: () => { S.updateLog(l); closeSheet(); render(); } });
  draw();
  const sb = $('#sbody');
  sb.onclick = e => {
    const tg = e.target.closest('[data-tog]');
    if (tg) {
      const [i, x, ex] = tg.dataset.tog.split('|'), k = find(+i, x, ex === '1');
      const b = P.blocks(day, l.week, l.date)[+i], f = b ? P.fmt(b, day.upper, l.week) : '37';
      if (k >= 0) { const en = l.entries[k]; if (S.result(en) === 'skip') { en.res = 'ok'; en.ok = true; } else l.entries.splice(k, 1); }
      else l.entries.push({ ex: x, fmt: f, kg: S.startKg(x, f) ?? 0, ok: true, res: 'ok', step: +i, ...(ex === '1' ? { extra: true } : {}) });
      draw(); return;
    }
    const ad = e.target.closest('[data-addx]');
    if (ad) { const i = +ad.dataset.addx, b = P.blocks(day, l.week, l.date)[i], f = P.fmt(b, day.upper, l.week); pickExercise(L('Ajouter à cette étape'), x => { l.entries.push({ ex: x, fmt: f, kg: S.startKg(x, f) ?? 0, ok: true, res: 'ok', step: i, extra: true }); openLogEditorWith(l); }); return; }
    if (e.target.closest('[data-act=dellog]')) dialog(L('Supprimer cette séance ?'), L("L'XP gagnée avec cette séance sera retirée."), [{ label: L('Supprimer'), style: 'danger', run: () => { S.deleteLog(l.id); closeSheet(); render(); } }, { label: L('Annuler') }]);
  };
  sb.onchange = e => {
    const inp = e.target.closest('[data-ekg]'); if (!inp) return;
    const [i, x, ex] = inp.dataset.ekg.split('|'), k = find(+i, x, ex === '1'), v = S.clampKg(String(inp.value).replace(',', '.'));
    if (k >= 0 && v != null) l.entries[k].kg = v;
  };
  function openLogEditorWith(cur) { S.data.logs = S.data.logs.map(x => x.id === cur.id ? orig : x); openLogEditorDraft(cur); }
  function openLogEditorDraft(cur) { openSheet({ title: D.label(cur.date) + ' · ' + P.title(day), body: '', left: L('Annuler'), right: L('Enregistrer'), onRight: () => { S.updateLog(cur); closeSheet(); render(); } }); draw(); $('#sbody').onclick = sb.onclick; $('#sbody').onchange = sb.onchange; }
}

/* Programme modifiable */
function openProgram() {
  const days = structuredClone(P.days);
  let di = Math.max(0, days.findIndex(d => d.id === UI.dayId));
  const kinds = [['k37', '3/7'], ['heavy', L('Force')], ['classic', L('Classique')]];
  const draw = () => {
    const d = days[di];
    let h = `<div class="seg">${days.map((x, i) => `<button data-pd="${i}" aria-pressed="${i === di}">${esc(P.title(x))}</button>`).join('')}</div>`;
    d.plan.forEach((b, i) => {
      h += `<div class="card" style="padding:12px;display:grid;gap:8px"><div style="display:flex;align-items:center;gap:6px"><b style="flex:1">${esc(t('Étape %lld', i + 1))}</b>
        <button class="ibtn" data-mv="${i}|-1" aria-label="${esc(L('Monter'))}">↑</button><button class="ibtn" data-mv="${i}|1" aria-label="${esc(L('Descendre'))}">↓</button><button class="ibtn" data-rm="${i}" aria-label="${esc(L('Supprimer'))}">✕</button></div>
        <div class="seg">${kinds.map(([k, l]) => `<button data-kind="${i}|${k}" aria-pressed="${b.kind === k}">${esc(l)}</button>`).join('')}</div>
        <div class="lst">${b.ex.map((x, j) => `<div><span class="grow">${esc(P.name(x))}</span><button class="link" data-chx="${i}|${j}">${esc(L('Changer'))}</button>${b.ex.length > 1 ? `<button class="link" data-rmx="${i}|${j}">✕</button>` : ''}</div>`).join('')}
        ${b.ex.length < 2 ? `<button class="link" data-addsup="${i}">＋ ${esc(L('Superset'))}</button>` : ''}</div>
        <div class="seg"><button data-wk="${i}|" aria-pressed="${!b.week}">${esc(L('Toutes les semaines'))}</button><button data-wk="${i}|A" aria-pressed="${b.week === 'A'}">A</button><button data-wk="${i}|B" aria-pressed="${b.week === 'B'}">B</button></div>
        ${b.kind === 'classic' ? `<div style="display:flex;gap:8px;align-items:center" class="cap">${esc(L('Séries'))} <input class="kgi" data-num="${i}|sets" value="${b.sets}" inputmode="numeric" style="width:48px;border:0;border-radius:8px;padding:6px;background:var(--bg)"> ${esc(L('Répétitions'))} <input data-num="${i}|reps" value="${esc(b.reps)}" style="width:64px;border:0;border-radius:8px;padding:6px;background:var(--bg)"> ${esc(L('Repos (s)'))} <input data-num="${i}|rest" value="${b.rest}" inputmode="numeric" style="width:56px;border:0;border-radius:8px;padding:6px;background:var(--bg)"></div>` : ''}</div>`;
    });
    h += `<button class="sbtn" data-addstep>＋ ${esc(L('Ajouter une étape'))}</button><button class="sbtn" data-reset style="color:var(--acc)">${esc(L('Revenir au programme de départ'))}</button>`;
    $('#sbody').innerHTML = h;
  };
  openSheet({ title: L('Programme'), body: '', left: L('Annuler'), right: L('Enregistrer'), onRight: () => { S.setProgram(days); closeSheet(); render(); } });
  draw();
  const sb = $('#sbody');
  sb.onclick = e => {
    const g = s => e.target.closest('[' + s + ']')?.getAttribute(s);
    const plan = days[di].plan;
    let v;
    if ((v = g('data-pd')) != null) { di = +v; draw(); return; }
    if ((v = g('data-mv'))) { const [i, d] = v.split('|').map(Number), j = i + d; if (j >= 0 && j < plan.length) [plan[i], plan[j]] = [plan[j], plan[i]]; draw(); return; }
    if ((v = g('data-rm'))) { plan.splice(+v, 1); draw(); return; }
    if ((v = g('data-kind'))) { const [i, k] = v.split('|'); plan[+i].kind = k; draw(); return; }
    if ((v = g('data-wk')) != null) { const [i, w] = v.split('|'); plan[+i].week = w || null; draw(); return; }
    if ((v = g('data-rmx'))) { const [i, j] = v.split('|').map(Number); plan[i].ex.splice(j, 1); draw(); return; }
    if ((v = g('data-chx'))) { const [i, j] = v.split('|').map(Number); pickExercise(L('Choisir un exercice'), x => { plan[i].ex[j] = x; reopen(); }); return; }
    if ((v = g('data-addsup'))) { const i = +v; pickExercise(L('Choisir un exercice'), x => { plan[i].ex.push(x); reopen(); }); return; }
    if (e.target.closest('[data-addstep]')) { pickExercise(L('Nouvelle étape'), x => { plan.push({ id: uid(), kind: 'k37', ex: [x], sets: 3, reps: '12', rest: 60, sw: 15, week: null, only: null }); reopen(); }); return; }
    if (e.target.closest('[data-reset]')) dialog(L('Revenir au programme de départ ?'), '', [{ label: L('Revenir au départ'), style: 'danger', run: () => { S.resetProgram(); closeSheet(); render(); } }, { label: L('Annuler') }]);
  };
  sb.onchange = e => {
    const n = e.target.closest('[data-num]'); if (!n) return;
    const [i, k] = n.dataset.num.split('|'), b = days[di].plan[+i];
    if (k === 'reps') b.reps = n.value.slice(0, 10); else { const x = parseInt(n.value); if (Number.isFinite(x)) b[k] = k === 'sets' ? Math.min(Math.max(x, 1), 10) : Math.min(Math.max(x, 10), 600); }
  };
  function reopen() { openSheet({ title: L('Programme'), body: '', left: L('Annuler'), right: L('Enregistrer'), onRight: () => { S.setProgram(days); closeSheet(); render(); } }); draw(); $('#sbody').onclick = sb.onclick; $('#sbody').onchange = sb.onchange; }
}

/* Retour après une pause */
function openReturn(days) {
  const pct = S.detrainPct(days), day = P.day(S.nextDayId()), week = S.week;
  const adv = pct ? S.detrainAdvices(day, week, pct) : [];
  let h = `<h2 class="disp" style="font-size:40px">${esc(t('%lld jours sans séance', days))}</h2>`;
  if (pct) h += `<p>${esc(t("Après %lld semaines d'arrêt, la force baisse un peu. On te conseille de reprendre %lld %% plus léger, puis de remonter en %lld séance(s).", Math.floor(days / 7), pct, Math.max(1, Math.floor(days / 14))))}</p><b>${esc(t('Réduction : %lld %%', pct))}</b>`;
  else h += `<p>${esc(L('Content de te revoir ! On reprend là où tu en étais.'))}</p>`;
  h += `<div class="lst"><button data-ret="keep"><span class="grow">${esc(t('Continuer avec %@', P.title(day)))}</span></button><button data-ret="restart"><span class="grow">${esc(L('Recommencer le programme (Haut A, semaine A)'))}</span></button></div>`;
  openSheet({ title: L('Reprise'), body: h, foot: adv.length ? `<button class="pbtn" data-act="ret-apply">${esc(L('Appliquer la baisse'))}</button>` : '' });
  $('#sbody').onclick = e => {
    const r = e.target.closest('[data-ret]'); if (!r) return;
    if (r.dataset.ret === 'restart') { S.restartCycle(); UI.dayId = P.days[0].id; }
    closeSheet(); render();
  };
  $('#layer')._save = () => { S.applyDetrain(adv, day.id, week, days); UI.dayId = day.id; closeSheet(); render(); };
}

/* ---------- Coach : affichage ---------- */
function renderCoach() {
  let el = $('#coach');
  const mini = $('#mini');
  if (!E.active) { el?.remove(); mini?.remove(); document.body.style.overflow = ''; return; }
  if (E.minimized) {
    el?.remove(); document.body.style.overflow = '';
    const s = E.step;
    const txt = E.isRest ? (s?.warm ? s.label : (E.free ? L('Minuteur') : L('Repos'))) + ' · ' + mmss(E.remaining()) : P.name(s?.ex ?? '') + ' · ' + (s?.label ?? '');
    if (!mini) { const m = document.createElement('button'); m.id = 'mini'; m.className = 'mini'; m.dataset.act = 'coach-open'; m.setAttribute('aria-label', L('Rouvrir le coach')); document.body.append(m); }
    $('#mini').innerHTML = `<span style="color:var(--acc);font-weight:900">▶</span><b>${esc(txt)}</b><span class="cap">${esc(E.title)}</span>`;
    return;
  }
  mini?.remove();
  if (!el) { el = document.createElement('div'); el.id = 'coach'; el.setAttribute('role', 'dialog'); el.setAttribute('aria-modal', 'true'); document.body.append(el); bindCoachGestures(el); }
  document.body.style.overflow = 'hidden';
  const s = E.step;
  if (!s) return;
  const w = E.seriesIdx, cur = E.currentSeries;
  const prog = E.free ? '' : `<div class="prog" aria-hidden="true">${w.map(i => `<i class="${i < cur ? 'd' : i === cur ? 'c' : E.steps[i].warm ? 'w' : ''}"></i>`).join('')}</div>`;
  let page;
  if (s.work) {
    const day = P.day(E.dayId), b = P.blocks(day, E.week)[E.block], f = b ? P.fmt(b, day.upper, E.week) : '37';
    const dr = S.draft(E.dayId, E.week), plan = b?.ex.find(x => S.actual(x, dr) === s.ex) ?? s.ex;
    const kg = dr.kg[plan + '|' + f] ?? S.startKg(s.ex, f);
    page = `<div class="page" id="cpage"><span class="lab">${esc(P.stepTitle(b ?? { kind: 'k37', ex: [] }, E.block))}</span><h2 class="disp exn">${esc(P.name(s.ex))}</h2><div class="rep">${esc(s.label)}</div>${kg != null ? `<div class="kgv num">${esc(nf(kg))} kg</div>` : ''}
      <button class="link" data-act="coach-muscles" data-x="${esc(s.ex)}">${esc(L('Muscles travaillés'))}</button></div>`;
  } else {
    const nx = E.nextWork;
    page = `<div class="page" id="cpage"><span class="lab">${esc(s.warm ? s.label : E.free ? L('Minuteur') : s.label)}</span>
      <div class="ring"><svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="45" fill="none" stroke="var(--fill)" stroke-width="6"/><circle id="arc" cx="50" cy="50" r="45" fill="none" stroke="var(--acc)" stroke-width="6" stroke-linecap="round" pathLength="100" stroke-dasharray="100 100"/></svg><div class="tm disp num" id="tm"></div></div>
      ${s.warm && E.warmTips.length ? `<ul class="tips" data-testid="conseils-echauffement">${E.warmTips.map(x => `<li>${esc(x)}</li>`).join('')}</ul>` : ''}
      ${!E.free && nx ? `<p class="cap">${esc(L('Ensuite : '))}<b>${esc(P.name(nx.ex))}</b> · ${esc(nx.label)}</p>` : ''}</div>`;
  }
  el.innerHTML = `<div class="ctop"><button data-act="coach-min" aria-label="${esc(L('Réduire'))}">⌄</button><span class="t">${esc(E.title)}</span><button data-act="coach-end" aria-label="${esc(L('Terminer la séance'))}">✕</button></div>${prog}
    <div class="stage" id="stage">${page}${E.free ? '' : `<button class="edge l" data-act="edge-prev" aria-label="${esc(L('Page précédente'))}"></button><button class="edge r" data-act="edge-next" aria-label="${esc(L('Page suivante'))}"></button>`}</div>
    ${E.isRest ? `<div class="crow"><button class="c" style="background:var(--fill)" data-act="${E.free ? 'coach-quit' : 'coach-min'}">${esc(E.free ? L('Annuler') : L('Réduire'))}</button><button class="p15" style="min-height:44px" data-act="plus15">+15 s</button><button class="c" style="background:var(--accS);color:var(--acc)" data-act="pause">${esc(E.paused != null ? L('Reprendre') : L('Pause'))}</button></div>` : ''}
    <div class="cfoot"><button class="pbtn ${E.isRest ? 'ink' : ''}" data-act="fait">${esc(E.inWarmup ? L("Passer l'échauffement") : E.isRest ? L('Passer le repos') : L('Fait'))}</button></div>`;
  updateRing();
}
function updateRing() {
  const tm = $('#tm'), arc = $('#arc');
  if (!tm || !E.isRest) { if (E.minimized && E.isRest) renderCoach(); return; }
  const left = E.remaining(), p = Math.min(1, left / Math.max(E.restTotal, 1));
  tm.textContent = mmss(left);
  tm.classList.toggle('end', left <= 5.5);
  arc.setAttribute('stroke-dasharray', (p * 100).toFixed(2) + ' 100');
}
/* Glisser à gauche ou à droite pour changer de page, vers le bas pour réduire ; toucher un bord pour tourner la page */
function bindCoachGestures(el) {
  let sx = 0, sy = 0, dir = null, down = false, onEdge = null;
  el.addEventListener('pointerdown', e => {
    if (e.target.closest('button:not(.edge)')) return;
    down = true; sx = e.clientX; sy = e.clientY; dir = null; onEdge = e.target.closest('.edge')?.dataset.act ?? null;
  });
  el.addEventListener('pointermove', e => {
    if (!down || E.free) return;
    const dx = e.clientX - sx, dy = e.clientY - sy;
    if (!dir && Math.hypot(dx, dy) > 16) dir = Math.abs(dx) > Math.abs(dy) ? 'h' : 'v';
    const pg = $('#cpage');
    if (dir === 'h' && pg) { const can = E.target(dx < 0) != null; const x = can ? dx : dx / 4; pg.style.transition = 'none'; pg.style.transform = `translateX(${x}px) rotate(${x / 22}deg)`; pg.style.opacity = String(1 - Math.min(Math.abs(x) / 260, 1) * .85); }
    if (dir === 'v' && dy > 0) el.style.transform = `translateY(${dy}px)`;
  });
  const up = e => {
    if (!down) return;
    down = false;
    const dx = e.clientX - sx, dy = e.clientY - sy, pg = $('#cpage');
    if (!dir) { if (onEdge) E.turn(onEdge === 'edge-next'); return; }
    if (dir === 'h') {
      if (Math.abs(dx) > 110 && E.target(dx < 0) != null) { if (pg) pg.style.transition = ''; E.turn(dx < 0); }
      else if (pg) { pg.style.transition = 'transform .3s, opacity .3s'; pg.style.transform = ''; pg.style.opacity = ''; }
    } else {
      el.style.transform = '';
      if (dy > 140) { E.minimized = true; renderCoach(); render(); }
    }
    dir = null;
  };
  el.addEventListener('pointerup', up);
  el.addEventListener('pointercancel', () => { down = false; dir = null; el.style.transform = ''; const pg = $('#cpage'); if (pg) { pg.style.transform = ''; pg.style.opacity = ''; } });
  // Clavier : flèches pour changer de page
  el.addEventListener('keydown', e => { if (e.key === 'ArrowRight') E.turn(true); if (e.key === 'ArrowLeft') E.turn(false); });
}

/* ---------- Rangs ---------- */
function renderRanks() {
  const p = S.progression, r = Ranks.get(p.rank);
  let h = `<section class="card lvcard"><div style="display:flex;align-items:center;gap:14px">${avatarHTML(72)}<div style="flex:1"><span class="lab">${esc(L(r.name))}</span><h2 class="disp" style="font-size:44px">${esc(t('Niveau %lld', p.level))}</h2></div></div>
    <div class="bar2"><i style="width:${Math.round(p.levelProgress * 100)}%"></i></div><span class="cap num">${p.xp - p.levelStart} / ${p.levelEnd - p.levelStart} XP · ${esc(t('%lld XP au total', p.xp))}</span></section>
    <div class="stats"><div><b class="disp">${p.records}</b><span class="cap">${esc(L('Records'))}</span></div><div><b class="disp">${p.perfect}</b><span class="cap">${esc(L('Séances parfaites'))}</span></div><div><b class="disp">${p.weeksStreak}</b><span class="cap">${esc(L("Semaines d'affilée"))}</span></div></div>
    <span class="lab">${esc(L('Les rangs'))}</span><div class="ranks">`;
  for (const k of Ranks.list) {
    const unlocked = k.id <= p.rank, near = k.id === p.rank + 1;
    const img = unlocked ? `img/rang${k.id}.webp` : near ? `img/rang${k.id}_near.webp` : `img/rang${k.id}_shadow.webp`;
    h += `<button class="rk ${k.id === p.rank ? 'cur' : ''}" data-rank="${k.id}" ${unlocked ? '' : 'aria-disabled="true"'}><div class="med" style="background:radial-gradient(circle at 50% 35%,${k.c1},${k.c2})"><img src="${img}" alt="" loading="lazy" data-img="rang${k.id}"></div>
      <b>${esc(unlocked || near ? L(k.name) : '???')}</b><span class="cap">${esc(t('Niveaux %lld à %lld', k.from, k.to))}</span>${unlocked ? `<span class="cap">${esc(L(k.pose))}</span>` : ''}</button>`;
  }
  h += `</div><p class="cap">${esc(L("XP : +20 par étape terminée, +20 si tout est réussi, +30 par record, +100 par semaine de 4 séances. Au plus 2 séances récompensées par 24 h et 8 étapes par séance."))}</p>`;
  return h;
}
/* Toucher un rang débloqué : il prend sa pose */
function pose(btn) {
  const id = +btn.dataset.rank, p = S.progression;
  if (id > p.rank) return;
  const img = btn.querySelector('img');
  if (id < 4) { img.animate?.([{ transform: 'scale(1)' }, { transform: 'scale(1.12)' }, { transform: 'scale(1)' }], { duration: 500 }); return; }
  const frames = ['_mid1', '_mid2', '_pose'].map(s => `img/rang${id}${s}.webp`);
  frames.forEach((f, i) => setTimeout(() => { img.src = f; }, i * 90));
  setTimeout(() => { img.src = `img/rang${id}.webp`; }, 1800);
  buzz(15);
}

/* ---------- Progrès ---------- */
function renderProgress() {
  let h = `<div class="seg">${[L('Jour'), L('Semaine'), L('Mois'), L('Année')].map((l, i) => `<button data-cv="${i}" aria-pressed="${UI.calView === i}">${esc(l)}</button>`).join('')}</div>`;
  h += `<section class="card" style="padding:14px;display:grid;gap:10px">${calendarHTML()}</section>`;
  h += dayDetail(UI.calSel);
  // Volume par muscle
  const vw = UI.volWeek ?? S.week, lines = volume(P.days, vw), shown = UI.volAll ? lines : lines.filter(l => l.sets < 10);
  h += `<span class="lab">${esc(L('Volume par muscle · séries par semaine'))}</span><section class="card" style="padding:14px;display:grid;gap:10px">
    <div class="seg"><button data-vw="A" aria-pressed="${vw === 'A'}">${esc(t('Semaine %@', 'A'))}</button><button data-vw="B" aria-pressed="${vw === 'B'}">${esc(t('Semaine %@', 'B'))}</button></div>`;
  if (!shown.length) h += `<p class="cap">${esc(L('Tous les muscles ont au moins 10 séries par semaine.'))}</p>`;
  for (const l of shown) {
    const col = l.sets < 10 ? '#E08A00' : l.sets <= 20 ? 'var(--ok)' : 'var(--acc)', k = 100 / 30;
    h += `<div style="display:grid;gap:4px"><div style="display:flex;gap:8px"><b style="flex:1;font-size:15px">${esc(L(PORTION_NAMES[l.muscle]))}</b><b class="num" style="color:${col}">${nf(l.sets)}</b></div>
      <div style="position:relative;height:8px;border-radius:4px;background:var(--line);overflow:hidden"><i style="position:absolute;left:${10 * k}%;width:${10 * k}%;top:0;bottom:0;background:var(--okS)"></i><i style="position:absolute;left:0;top:0;bottom:0;width:${Math.max(1.5, Math.min(l.sets, 30) * k)}%;background:${col};border-radius:4px"></i></div>
      <span class="cap" style="${l.primaryDays >= 2 ? '' : 'color:var(--part)'}">${esc(l.primaryDays ? t('Principal %lld fois par semaine', l.primaryDays) : l.anyDays ? t('Seulement en soutien, %lld séance(s)', l.anyDays) : L('Jamais travaillé'))}</span></div>`;
  }
  h += `<button class="link" data-act="vol-all" style="justify-self:start">${esc(UI.volAll ? L('Voir seulement les muscles à renforcer') : L('Voir tous les muscles'))}</button>
    <p class="cap">${esc(L('Prévu par ton programme. Une série compte 1 pour un muscle principal et 0,5 pour un muscle en soutien ; un cycle 3/7 vaut 2 séries. Repère des études : 10 à 20 séries par muscle et par semaine, réparties sur au moins 2 séances.'))}</p></section>`;
  // Pesées
  const wk = S.weekly(), ws = [...S.data.weights].sort((a, b) => a.date < b.date ? 1 : -1);
  h += `<span class="lab">${esc(L('Poids'))}</span><section class="card" style="padding:14px;display:grid;gap:10px">`;
  if (wk.length >= 2) { const d = wk.at(-1).kg - wk.at(-2).kg; h += `<b class="disp" style="font-size:36px">${nf(wk.at(-1).kg)} kg</b><span class="cap">${(d >= 0 ? '+' : '') + nf(d)}${esc(L(' kg vs semaine précédente'))}</span>${lineChart(wk.map(x => x.kg), wk.map(x => x.date))}`; }
  else if (wk.length === 1) h += `<b class="disp" style="font-size:36px">${nf(wk[0].kg)} kg</b>`;
  else h += `<p class="cap">${esc(L('Note ta première pesée pour voir ta courbe.'))}</p>`;
  h += `<form id="wform" style="display:flex;gap:8px"><input id="wkg" inputmode="decimal" placeholder="${esc(L('Poids en kg'))}" aria-label="${esc(L('Poids en kg'))}" style="flex:1;border:0;border-radius:12px;background:var(--bg);padding:0 12px;min-height:46px;font-size:16px"><input id="wdate" type="date" value="${D.today()}" style="border:0;border-radius:12px;background:var(--bg);padding:0 8px;min-height:46px;font-size:16px"><button class="go" style="margin:0">${esc(L('Ajouter'))}</button></form>`;
  if (ws.length) h += `<div class="lst">${ws.slice(0, 6).map(w => `<div><span class="grow">${esc(D.label(w.date))}</span><b class="num">${nf(w.kg)} kg</b><button class="link" data-delw="${esc(w.id)}" aria-label="${esc(L('Supprimer'))}">✕</button></div>`).join('')}</div>`;
  h += `</section>`;
  // Charges par exercice
  const keys = S.exerciseKeys;
  h += `<span class="lab">${esc(L('Charges'))}</span><section class="card" style="padding:14px;display:grid;gap:10px">`;
  if (!keys.length) h += `<p class="cap">${esc(L('Tes charges apparaîtront ici après ta première séance.'))}</p>`;
  else {
    const k = keys.includes(UI.chartEx) ? UI.chartEx : keys[0], [ex, f] = k.split('|'), hist = S.history(ex, f).filter(x => S.result(x.e) !== 'skip');
    h += `<select id="exsel" style="border:0;border-radius:12px;background:var(--bg);padding:0 12px;min-height:46px;font-size:16px">${keys.map(x => { const [a, b] = x.split('|'); return `<option value="${esc(x)}" ${x === k ? 'selected' : ''}>${esc(P.name(a) + ' · ' + P.fmtLabel(b))}</option>`; }).join('')}</select>`;
    h += hist.length >= 2 ? lineChart(hist.map(x => x.e.kg), hist.map(x => x.date)) : '';
    h += `<div class="lst">${hist.slice(-5).reverse().map(x => `<div><span class="grow">${esc(D.label(x.date))}</span><span class="cap">${esc(S.result(x.e) === 'ok' ? L('Réussi') : L('En partie'))}</span><b class="num">${nf(x.e.kg)} kg</b></div>`).join('')}</div>`;
  }
  h += `</section>`;
  // Absences
  h += `<span class="lab">${esc(L('Vacances et blessures'))}</span><section class="card" style="padding:14px;display:grid;gap:10px"><p class="cap">${esc(L("Pendant une absence, aucune séance n'est prévue : le programme reprend après."))}</p>`;
  if (S.data.absences.length) h += `<div class="lst">${S.data.absences.map(a => `<div><span class="grow">${esc(a.kind === 'blessure' ? L('Blessure') : L('Vacances'))} · ${esc(D.label(a.start))} → ${esc(D.label(a.end))}</span><button class="link" data-dela="${esc(a.id)}" aria-label="${esc(L('Supprimer'))}">✕</button></div>`).join('')}</div>`;
  h += `<form id="aform" style="display:grid;gap:8px;grid-template-columns:minmax(0,1fr) minmax(0,1fr)"><select id="akind" style="grid-column:1/-1;border:0;border-radius:12px;background:var(--bg);min-height:46px;padding:0 10px;font-size:16px"><option value="vacances">${esc(L('Vacances'))}</option><option value="blessure">${esc(L('Blessure'))}</option></select>
    <input id="astart" type="date" value="${D.today()}" aria-label="${esc(L('Début'))}" style="border:0;border-radius:12px;background:var(--bg);min-height:46px;padding:0 8px;font-size:16px"><input id="aend" type="date" value="${D.addDays(D.today(), 7)}" aria-label="${esc(L('Fin'))}" style="border:0;border-radius:12px;background:var(--bg);min-height:46px;padding:0 8px;font-size:16px">
    <button class="sbtn" style="grid-column:1/-1">${esc(L('Ajouter une absence'))}</button></form></section>`;
  return h;
}
function lineChart(vals, dates) {
  const W = 320, H = 150, pad = 26, min = Math.min(...vals), max = Math.max(...vals), span = Math.max(max - min, 1);
  const x = i => pad + i * (W - pad * 2) / Math.max(vals.length - 1, 1), y = v => H - 20 - (v - min) / span * (H - 40);
  const pts = vals.map((v, i) => x(i).toFixed(1) + ',' + y(v).toFixed(1)).join(' ');
  return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(L('Courbe'))}"><polyline points="${pts}" fill="none" stroke="#D7193F" stroke-width="2.5" stroke-linejoin="round"/>${vals.map((v, i) => `<circle cx="${x(i)}" cy="${y(v)}" r="3.2" fill="#D7193F"/>`).join('')}
    <text x="${pad}" y="${H - 4}" font-size="10" fill="currentColor" opacity=".6">${esc(D.label(dates[0]))}</text><text x="${W - pad}" y="${H - 4}" font-size="10" text-anchor="end" fill="currentColor" opacity=".6">${esc(D.label(dates.at(-1)))}</text>
    <text x="4" y="${y(max) + 4}" font-size="10" fill="currentColor" opacity=".6">${nf(max)}</text><text x="4" y="${y(min) + 4}" font-size="10" fill="currentColor" opacity=".6">${nf(min)}</text></svg>`;
}
function dayInfo(date) {
  const logs = S.data.logs.filter(l => l.date === date && l.entries.some(e => S.result(e) !== 'skip'));
  const abs = S.absence(date), plan = logs.length ? null : S.plannedDay(date);
  return { logs, abs, plan };
}
function calendarHTML() {
  const loc = I18N.lang === 'en' ? 'en-GB' : 'fr-BE', a = D.date(UI.calAnchor), today = D.today();
  const letters = I18N.lang === 'en' ? ['M', 'T', 'W', 'T', 'F', 'S', 'S'] : ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  const cell = ds => {
    const { logs, abs, plan } = dayInfo(ds), up = logs[0] ? P.day(logs[0].day).upper : plan?.upper;
    const col = logs.length ? (up ? '#D7193F' : 'var(--ink)') : abs ? '#2F7DD1' : plan ? '#A8A8A3' : '';
    return `<button data-ds="${ds}" class="${ds === today ? 'today' : ''} ${ds === UI.calSel ? 'sel' : ''}"><span>${D.date(ds).getDate()}</span>${col ? `<i style="background:${col}"></i>` : ''}</button>`;
  };
  const nav = (title, k) => `<div style="display:flex;align-items:center;gap:6px"><b style="flex:1;font-size:18px;text-transform:capitalize;color:var(--acc)">${esc(title)}</b><button class="ibtn" data-calnav="-${k}" aria-label="${esc(L('Précédent'))}">‹</button><button class="ibtn" data-calnav="${k}" aria-label="${esc(L('Suivant'))}">›</button></div>`;
  const legend = `<div class="legend"><span><i style="background:#D7193F"></i>${esc(L('Haut'))}</span><span><i style="background:var(--ink)"></i>${esc(L('Bas'))}</span><span><i style="background:#A8A8A3"></i>${esc(L('Prévue'))}</span><span><i style="background:#2F7DD1"></i>${esc(L('Absence'))}</span></div>`;
  const today2 = UI.calAnchor !== today ? `<button class="link" data-act="cal-today" style="justify-self:start">${esc(L("Revenir à aujourd'hui"))}</button>` : '';
  if (UI.calView === 0) return nav(D.label(UI.calAnchor), 'd') + today2;
  if (UI.calView === 1) {
    const m = D.monday(a), days = Array.from({ length: 7 }, (_, i) => { const x = new Date(m); x.setDate(m.getDate() + i); return D.string(x); });
    return nav(t('Semaine du %@', D.label(days[0])), 'w') + today2 + `<div class="cal">${letters.map(l => `<span class="h">${l}</span>`).join('')}${days.map(cell).join('')}</div>` + legend;
  }
  if (UI.calView === 2) {
    const first = new Date(a.getFullYear(), a.getMonth(), 1), n = new Date(a.getFullYear(), a.getMonth() + 1, 0).getDate(), lead = (first.getDay() + 6) % 7;
    const cells = [...Array(lead).fill('<span></span>'), ...Array.from({ length: n }, (_, i) => cell(D.string(new Date(a.getFullYear(), a.getMonth(), i + 1))))];
    return nav(first.toLocaleDateString(loc, { month: 'long', year: 'numeric' }), 'm') + today2 + `<div class="cal">${letters.map(l => `<span class="h">${l}</span>`).join('')}${cells.join('')}</div>` + legend;
  }
  const y = a.getFullYear();
  let out = nav(String(y), 'y') + today2 + '<div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px">';
  for (let mo = 0; mo < 12; mo++) {
    const n = new Date(y, mo + 1, 0).getDate(), lead = (new Date(y, mo, 1).getDay() + 6) % 7;
    let g = '';
    for (let i = 0; i < lead; i++) g += '<i></i>';
    for (let d = 1; d <= n; d++) { const ds = D.string(new Date(y, mo, d)), { logs, abs } = dayInfo(ds); g += `<i style="background:${logs.length ? (P.day(logs[0].day).upper ? '#D7193F' : 'var(--ink)') : abs ? '#2F7DD1' : 'var(--line)'}"></i>`; }
    out += `<button data-month="${mo}" style="text-align:left;display:grid;gap:4px"><b style="font-size:13px;text-transform:capitalize">${esc(new Date(y, mo, 1).toLocaleDateString(loc, { month: 'short' }))}</b><span style="display:grid;grid-template-columns:repeat(7,1fr);gap:2px">${g.replace(/<i/g, '<i style="aspect-ratio:1;border-radius:2px;display:block"').replace(/" style="background/g, ';background')}</span></button>`;
  }
  return out + '</div>' + legend;
}
function dayDetail(ds) {
  const { logs, abs, plan } = dayInfo(ds);
  let h = `<section style="display:grid;gap:8px"><span class="lab">${esc(D.label(ds))}</span>`;
  if (abs) h += `<div class="card row2"><span class="ic" style="background:#E3EEFB;color:#2F7DD1">✈</span><div class="tx"><b>${esc(abs.kind === 'blessure' ? L('Blessure') : L('Vacances'))}</b><span class="cap">${esc(D.label(abs.start))} → ${esc(D.label(abs.end))}</span></div></div>`;
  for (const l of logs) {
    const ok = l.entries.filter(e => S.result(e) === 'ok').length, n = l.entries.filter(e => S.result(e) !== 'skip').length, xp = Rewards.compute(S.data.logs).perLog[l.id] ?? 0;
    h += `<button class="card row2" data-act="editlog" data-id="${esc(l.id)}" style="text-align:left"><span class="ic" style="background:var(--ok);color:#fff">✓</span><div class="tx"><b>${esc(P.title(P.day(l.day)))} · ${esc(t('Semaine %@', l.week))}</b><span class="cap">${esc(t('%lld exercices faits · %lld réussis', n, ok))} · +${xp} XP${l.active ? ' · ' + hms(l.active) : ''}</span></div><span class="link">✎</span></button>`;
  }
  if (!logs.length && plan) h += `<div class="card row2"><span class="ic" style="background:var(--line)">•</span><div class="tx"><b>${esc(t('Prévue : %@', P.title(plan)))}</b><span class="cap">${esc(L("D'après l'ordre du programme"))}</span></div></div>`;
  if (!logs.length && !plan && !abs) h += `<p class="cap">${esc(L('Rien ce jour-là.'))}</p>`;
  return h + '</section>';
}

/* ---------- Profil et réglages ---------- */
function openProfile() {
  const p = S.progression;
  const sw = (k, l, sub = '') => `<label><span class="grow">${esc(l)}${sub ? `<br><span class="cap">${esc(sub)}</span>` : ''}</span><input type="checkbox" class="sw" data-pref="${k}" ${Prefs[k] ? 'checked' : ''}></label>`;
  let h = `<div style="display:flex;align-items:center;gap:14px">${avatarHTML(84)}<div><b style="font-size:20px">${esc(S.data.profile.name || L('Ton profil'))}</b><p class="cap">${esc(t('Niveau %lld', p.level))} · ${esc(L(Ranks.get(p.rank).name))} · ${esc(t('%lld séances', p.sessions))}</p></div></div>`;
  h += `<div class="field"><span class="lab">${esc(L('Prénom'))}</span><input id="pname" maxlength="30" value="${esc(S.data.profile.name)}"></div>`;
  h += `<div class="field"><span class="lab">${esc(L('Photo'))}</span><input id="pphoto" type="file" accept="image/*"></div>`;
  h += `<div class="field"><span class="lab">${esc(L('Planche des muscles'))}</span><div class="seg"><button data-sex="h" aria-pressed="${S.data.profile.sex !== 'f'}">${esc(L('Homme'))}</button><button data-sex="f" aria-pressed="${S.data.profile.sex === 'f'}">${esc(L('Femme'))}</button></div></div>`;
  h += `<span class="lab">${esc(L('Entraînement'))}</span><div class="lst">${sw('warmup', L('Échauffement au début du haut et du bas'))}<label><span class="grow">${esc(L("Durée de l'échauffement"))}</span><select data-prefn="warmupMinutes">${[3, 5, 8, 10].map(n => `<option ${Prefs.warmupMinutes === n ? 'selected' : ''} value="${n}">${n} min</option>`).join('')}</select></label>${sw('memo', L('Bouton du mémo (?)'))}</div>`;
  h += `<span class="lab">${esc(L('Sons et vibrations'))}</span><div class="lst">${sw('sound', L('Son du minuteur'))}${sw('countdown', L('Décompte des 5 dernières secondes'))}${sw('rewardSound', L('Son des récompenses'))}${sw('rewardAnim', L('Animations et confettis'))}${sw('haptics', L('Vibrations'), L('Sur les téléphones qui le permettent'))}</div>`;
  h += `<span class="lab">${esc(L('Langue'))}</span><div class="seg">${[['auto', L('Auto')], ['fr', 'Français'], ['en', 'English']].map(([k, l]) => `<button data-lang="${k}" aria-pressed="${Prefs.lang === k}">${esc(l)}</button>`).join('')}</div>`;
  h += `<span class="lab">${esc(L('Barres à débloquer'))}</span><div class="lst">${Skins.map(s => { const pr = skinProgress(s, p), ok = pr.every(([, v, n]) => v >= n); return `<div><span class="grow"><b>${esc(L(s.name))}</b> <span class="cap">${esc(L(s.rarity))}</span><br><span class="cap">${pr.length ? pr.map(([l, v, n]) => `${esc(l)} ${Math.min(v, n)}/${n}`).join(' · ') : esc(L('Offerte'))}</span></span>${ok ? `<span class="chip" style="background:var(--okS);color:var(--ok)">${esc(L('Débloquée'))}</span>` : ''}</div>`; }).join('')}</div>`;
  h += `<span class="lab">${esc(L('Mes données'))}</span><div class="lst"><button data-act="export"><span class="grow">${esc(L('Exporter (copier la sauvegarde)'))}</span>›</button><button data-act="import"><span class="grow">${esc(L('Importer une sauvegarde'))}</span>›</button><button data-act="reset" style="color:var(--acc)"><span class="grow">${esc(L('Réinitialiser'))}</span>›</button></div>`;
  h += `<div class="lst">${sw('localOnly', L('Garder mes données sur cet appareil seulement'), L('Pour un téléphone partagé : rien n\'est envoyé sur le compte Claude connecté.'))}</div>`;
  h += `<p class="cap">${esc(Store.mode === 'db' ? L('Données gardées sur ton compte Claude, privées : toi seul les vois.') : L('Données gardées dans ce navigateur. Exporte-les de temps en temps.'))}</p>`;
  h += `<p class="cap">${esc(L("Version web de Muscu 3/7. Santé, rappels et Live Activity sont réservés à l'app iPhone."))}</p>`;
  openSheet({ title: L('Profil'), body: h, left: L('Terminé'), onClose: () => render() });
  const sb = $('#sbody');
  sb.onchange = e => {
    const pf = e.target.closest('[data-pref]'); if (pf) { Prefs[pf.dataset.pref] = pf.checked; savePrefs(); if (pf.dataset.pref === 'localOnly') { if (pf.checked) { Store.mode = 'local'; Store.db = null; Store.synced = {}; } else Store.connect(); openProfile(); } return; }
    const pn = e.target.closest('[data-prefn]'); if (pn) { Prefs[pn.dataset.prefn] = +pn.value; savePrefs(); return; }
    if (e.target.id === 'pname') { S.data.profile.name = e.target.value.trim().slice(0, 30); S.save('conf'); renderHead(); }
    if (e.target.id === 'pphoto') loadPhoto(e.target.files?.[0]);
  };
  sb.onclick = e => {
    const sx = e.target.closest('[data-sex]'); if (sx) { S.data.profile.sex = sx.dataset.sex; S.save('conf'); openProfile(); return; }
    const lg = e.target.closest('[data-lang]'); if (lg) { Prefs.lang = lg.dataset.lang; savePrefs(); applyLang(); openProfile(); render(); }
  };
}
function loadPhoto(file) {
  if (!file || !file.type.startsWith('image/')) return;
  const img = new Image(), url = URL.createObjectURL(file);
  img.onload = () => {
    const c = document.createElement('canvas'), s = 240, k = Math.min(img.width, img.height);
    c.width = c.height = s;
    c.getContext('2d').drawImage(img, (img.width - k) / 2, (img.height - k) / 2, k, k, 0, 0, s, s);
    LS.set('m37photo', c.toDataURL('image/jpeg', .85)); URL.revokeObjectURL(url); openProfile(); renderHead();
  };
  img.src = url;
}
function openExport() {
  const json = S.exportJSON();
  openSheet({ title: L('Exporter'), body: `<p class="cap">${esc(L("Même format que l'app iPhone : tu peux l'importer dans l'une ou l'autre."))}</p><textarea id="expTxt" readonly>${esc(json)}</textarea><button class="pbtn" data-act="copy">${esc(L('Copier'))}</button><p class="cap" id="copied"></p>` });
}
function openImport() {
  openSheet({ title: L('Importer'), body: `<p class="cap">${esc(L("Colle une sauvegarde de l'app iPhone (Profil › Mes données › Exporter) ou choisis le fichier."))}</p><input type="file" id="impFile" accept=".json,application/json,text/plain"><textarea id="impTxt" placeholder="{ … }"></textarea><button class="pbtn" data-act="do-import">${esc(L('Importer'))}</button><p class="cap" id="impMsg"></p>` });
  $('#impFile').onchange = async e => { const f = e.target.files?.[0]; if (f && f.size < 2e6) $('#impTxt').value = await f.text(); };
}
function openReset() {
  const parts = [['seances', 'Séances, charges et XP'], ['enCours', 'Séance en cours'], ['pesees', "Pesées saisies dans l'app"], ['programme', 'Programme modifié'], ['absences', 'Vacances et blessures'], ['profil', 'Profil, photo et barre']];
  openSheet({ title: L('Réinitialiser'), body: `<p class="cap">${esc(L('Coche ce qui doit être effacé. Pense à exporter avant.'))}</p><div class="lst">${parts.map(([k, l]) => `<label><span class="grow">${esc(L(l))}</span><input type="checkbox" class="sw" data-part="${k}"></label>`).join('')}</div><button class="pbtn" style="background:#8A0F28" data-act="do-reset">${esc(L('Effacer'))}</button>` });
}

/* ---------- Rendu général ---------- */
function render() {
  applyLang();
  renderHead();
  const m = $('#main');
  const keep = document.activeElement?.dataset?.kg;
  m.innerHTML = UI.tab === 0 ? renderToday() : UI.tab === 1 ? renderRanks() : renderProgress();
  if (keep) m.querySelector(`[data-kg="${CSS.escape(keep)}"]`)?.focus();
  renderCoach();
}

/* Lancer le coach : charge obligatoire, une seule séance ouverte à la fois */
function launch(dayId, week, block) {
  const day = P.day(dayId), miss = S.missingKg(day, week, block);
  if (miss.length) {
    miss.forEach(k => UI.missing.add(dayId + '|' + week + '|' + k));
    buzz([40, 30, 40]); render();
    document.querySelector('.kg input.miss')?.scrollIntoView({ block: 'center', behavior: 'smooth' });
    return;
  }
  const open = E.active && !E.free ? { day: E.dayId, week: E.week } : S.openSession();
  if (open && (open.day !== dayId || open.week !== week)) {
    dialog(L('Une séance est déjà en cours'), t("%@ n'est pas terminée. Avant de commencer %@, tu veux l'enregistrer ou l'effacer ?", P.title(P.day(open.day)), P.title(day)), [
      { label: L("L'enregistrer"), style: 'main', run: () => { if (E.active) E.quit(); const l = S.finishSession(P.day(open.day), open.week); if (l) showDone(l); E.start(dayId, week, block); render(); } },
      { label: L("L'effacer"), style: 'danger', run: () => { if (E.active) E.quit(); S.abandonSession(open.day, open.week); E.start(dayId, week, block); render(); } },
      { label: L('Annuler') }]);
    return;
  }
  E.start(dayId, week, block);
}
function firstUndone(dayId, week) {
  const day = P.day(dayId), blocks = P.blocks(day, week), dr = S.draft(dayId, week);
  return Math.max(0, blocks.findIndex(b => !S.stepDone(b, P.fmt(b, day.upper, week), dr)));
}
function resume() {
  const o = S.openSession();
  if (!o) return;
  if (E.active) { E.minimized = false; renderCoach(); return; }
  UI.dayId = o.day;
  const c = LS.get('m37coach', null);
  if (c && c.day === o.day && (c.date === D.today() || S.isOpen(o.draft))) { E.start(c.day, c.week, c.block, c.at, c.end, c.paused, c.warm ?? false); return; }
  E.start(o.day, o.week, firstUndone(o.day, o.week), 0, null, null, false);
}

/* ---------- Événements ---------- */
document.addEventListener('click', e => {
  const tab = e.target.closest('[data-tab]'); if (tab) { setTab(+tab.dataset.tab); return; }
  const dy = e.target.closest('[data-day]'); if (dy) { UI.dayId = dy.dataset.day; UI.msg = ''; render(); return; }
  const cv = e.target.closest('[data-cv]'); if (cv) { UI.calView = +cv.dataset.cv; render(); return; }
  const ds = e.target.closest('[data-ds]'); if (ds) { UI.calSel = ds.dataset.ds; render(); return; }
  const mo = e.target.closest('[data-month]'); if (mo) { const y = D.date(UI.calAnchor).getFullYear(); UI.calAnchor = D.string(new Date(y, +mo.dataset.month, 1)); UI.calView = 2; render(); return; }
  const cn = e.target.closest('[data-calnav]'); if (cn) {
    const v = cn.dataset.calnav, s = v.startsWith('-') ? -1 : 1, k = v.replace('-', ''), d = D.date(UI.calAnchor);
    if (k === 'd') d.setDate(d.getDate() + s); else if (k === 'w') d.setDate(d.getDate() + 7 * s); else if (k === 'm') d.setMonth(d.getMonth() + s, 1); else d.setFullYear(d.getFullYear() + s);
    UI.calAnchor = D.string(d); if (k === 'd') UI.calSel = UI.calAnchor; render(); return;
  }
  const rk = e.target.closest('[data-rank]'); if (rk) { pose(rk); return; }
  const vwb = e.target.closest('[data-vw]'); if (vwb) { UI.volWeek = vwb.dataset.vw; render(); return; }
  const dw = e.target.closest('[data-delw]'); if (dw) { S.deleteWeight(dw.dataset.delw); render(); return; }
  const da = e.target.closest('[data-dela]'); if (da) { S.removeAbsence(da.dataset.dela); render(); return; }
  const a = e.target.closest('[data-act]');
  if (!a) return;
  const act = a.dataset.act, week = S.week;
  switch (act) {
    case 'sheet-bg': if (e.target === a) closeSheet(); break;
    case 'sheet-close': closeSheet(); break;
    case 'sheet-right': $('#layer')._right?.(); break;
    case 'res-save': case 'feel-save': case 'adv-save': case 'ret-apply': $('#layer')._save?.(); break;
    case 'memo': openMemo(); break;
    case 'profile': openProfile(); break;
    case 'week': dialog(t('Passer en semaine %@ ?', week === 'A' ? 'B' : 'A'), L("Le format de la Force change (4×5 ↔ 4×8). D'habitude, la semaine change toute seule à la fin du programme."), [{ label: t('Passer en semaine %@', week === 'A' ? 'B' : 'A'), style: 'main', run: () => { S.toggleWeek(); render(); } }, { label: L('Annuler') }]); break;
    case 'start': launch(UI.dayId, week, firstUndone(UI.dayId, week)); break;
    case 'coach': launch(UI.dayId, week, +a.dataset.b); break;
    case 'result': {
      const saved = S.todayLog(UI.dayId);
      if (saved && S.openSession()?.day !== UI.dayId) { openLogEditor(saved.id); break; }
      openResult(UI.dayId, week, +a.dataset.b, a.dataset.x); break;
    }
    case 'muscles': { const day = P.day(UI.dayId), dr = S.draft(UI.dayId, week); openMuscles(L("Muscles du jour"), P.blocks(day, week).flatMap(b => b.ex).map(x => S.actual(x, dr))); break; }
    case 'advice': openAdvice(); break;
    case 'editlog': openLogEditor(a.dataset.id); break;
    case 'program': openProgram(); break;
    case 'finish': {
      const day = P.day(UI.dayId);
      if (E.active && E.dayId === day.id) E.quit();
      const log = S.finishSession(day, week);
      if (!log) { UI.msg = L('Rien à enregistrer : indique au moins un exercice fait ou non fait (touche son rond).'); render(); break; }
      UI.msg = ''; UI.dayId = S.nextDayId(); buzz([20, 40, 20]); render(); showDone(log); break;
    }
    case 'timer': dialog(L('Minuteur'), '', [60, 90, 120, 150].map(s => ({ label: mmss(s), run: () => E.startFree(s) })).concat([{ label: L('Annuler') }])); break;
    case 'resume': resume(); break;
    case 'ongoing-menu': { const o = S.openSession(); if (!o) break; dialog(t('Séance en cours · %@', P.title(P.day(o.day))), '', [
      { label: L('Terminer et enregistrer'), style: 'main', run: () => { const l = S.finishSession(P.day(o.day), o.week); render(); if (l) showDone(l); } },
      { label: L('Recommencer la séance'), style: 'danger', run: () => { E.quit(); S.abandonSession(o.day, o.week); render(); } }, { label: L('Annuler') }]); break; }
    case 'coach-open': E.minimized = false; renderCoach(); break;
    case 'coach-min': E.minimized = true; renderCoach(); render(); break;
    case 'coach-quit': E.quit(); render(); break;
    case 'coach-end': if (E.free) { E.quit(); break; } dialog(L('Terminer la séance ?'), L('Les séries faites sont enregistrées. La série en cours ne compte pas.'), [
      { label: L('Terminer et enregistrer'), style: 'main', run: () => E.finishSession() },
      { label: L('Abandonner sans enregistrer'), style: 'danger', run: () => dialog(L('Abandonner la séance ?'), L('Rien de cette séance ne sera enregistré.'), [{ label: L('Abandonner'), style: 'danger', run: () => E.abandonSession() }, { label: L('Annuler') }]) },
      { label: L('Continuer la séance') }]); break;
    case 'coach-muscles': openMuscles(P.name(a.dataset.x), [a.dataset.x]); break;
    case 'fait': buzz(10); if (E.inWarmup) E.skipWarmup(); else E.advance(); break;
    case 'pause': E.togglePause(); break;
    case 'plus15': E.addTime(15); break;
    case 'edge-next': case 'edge-prev': if (e.detail === 0) E.turn(act === 'edge-next'); break;
    case 'vol-all': UI.volAll = !UI.volAll; render(); break;
    case 'cal-today': UI.calAnchor = D.today(); UI.calSel = D.today(); render(); break;
    case 'export': openExport(); break;
    case 'import': openImport(); break;
    case 'reset': openReset(); break;
    case 'copy': navigator.clipboard?.writeText($('#expTxt').value).then(() => { $('#copied').textContent = L('Copié.'); }, () => { $('#expTxt').select(); $('#copied').textContent = L('Sélectionné : copie-le avec le menu.'); }); break;
    case 'do-import': { const n = S.importJSON($('#impTxt').value); $('#impMsg').textContent = n == null ? L('Fichier illisible.') : t('%lld séances importées.', n); render(); break; }
    case 'do-reset': { const parts = [...document.querySelectorAll('[data-part]:checked')].map(x => x.dataset.part); if (!parts.length) break; dialog(L('Effacer ces données ?'), L('Impossible de revenir en arrière.'), [{ label: L('Effacer'), style: 'danger', run: () => { if (parts.includes('enCours')) E.quit(); S.reset(parts); if (parts.includes('profil')) LS.set('m37photo', null); closeSheet(); render(); } }, { label: L('Annuler') }]); break; }
  }
});
document.addEventListener('change', e => {
  const k = e.target.closest('[data-kg]');
  if (k) {
    const week = S.week, d = S.draft(UI.dayId, week), raw = k.value.trim().replace(',', '.');
    const v = raw === '' ? null : S.clampKg(raw);
    if (v == null) delete d.kg[k.dataset.kg]; else d.kg[k.dataset.kg] = v;
    S.setDraft(d, UI.dayId, week);
    if (v != null && UI.missing.delete(k.dataset.mid)) render();
    return;
  }
  if (e.target.id === 'exsel') { UI.chartEx = e.target.value; render(); }
});
document.addEventListener('submit', e => {
  e.preventDefault();
  if (e.target.id === 'wform') {
    const v = Number(String($('#wkg').value).replace(',', '.')), d = $('#wdate').value;
    if (Number.isFinite(v) && v > 20 && v < 300 && D.validDate(d)) { S.addWeight(Math.round(v * 10) / 10, d); render(); }
  }
  if (e.target.id === 'aform') {
    const s = $('#astart').value, en = $('#aend').value;
    if (D.validDate(s) && D.validDate(en) && s <= en) { S.saveAbsence({ id: uid(), start: s, end: en, kind: $('#akind').value }); render(); }
  }
});
document.addEventListener('keydown', e => { if (e.key === 'Escape') { if (document.querySelector('.dlg')) document.querySelector('.dlg').remove(); else if (sheetClose) closeSheet(); else if (E.active && !E.minimized) { E.minimized = true; renderCoach(); render(); } } });
document.addEventListener('visibilitychange', () => { if (!document.hidden) { S.closeStaleDrafts(); if (E.active) { E.tick(); renderCoach(); } } });
setInterval(() => { if (E.active && E.minimized) renderCoach(); }, 1000);

/* ---------- Démarrage ---------- */
async function boot() {
  try { const r = await fetch('en.json'); if (r.ok) I18N.en = await r.json(); } catch {}
  Store.load();
  S.closeStaleDrafts(false);
  applyLang();
  render();
  E.restore();
  if (S.needsReturnPrompt) { const d = S.daysSinceLast(); S.markReturnAsked(); openReturn(d); }
  Store.connect();
}
window.claude?.hot?.ready?.(() => {});
boot();
}
