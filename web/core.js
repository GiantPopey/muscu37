/* Muscu 3/7 · logique (portée de l'app iPhone : Program.swift, Store.swift, Rewards.swift, Anatomy.swift).
   Aucune dépendance au navigateur : testée sous Node par web/tests.js. */
(function (G) {
'use strict';

/* ---------- Langue ---------- */
const I18N = { lang: 'fr', en: {} };
/** Texte traduit ; %lld, %@ et %% comme dans l'app iPhone */
function t(key, ...a) {
  let s = I18N.lang === 'en' ? (I18N.en[key] ?? key) : key;
  let i = 0;
  return s.replace(/%(\d+\$)?(lld|ld|d|@|%)/g, (m, pos, k) => {
    if (k === '%') return '%';
    const v = pos ? a[parseInt(pos) - 1] : a[i++];
    return v === undefined ? '' : String(v);
  });
}
const L = k => t(k);

/* ---------- Dates (format de l'app : aaaa-mm-jj, et secondes depuis le 1er janvier 2001 pour les instants) ---------- */
const REF = 978307200;
const D = {
  now: () => Date.now() / 1000 - REF,
  toJS: s => new Date((s + REF) * 1000),
  fromJS: d => d.getTime() / 1000 - REF,
  string(d) { const p = n => String(n).padStart(2, '0'); return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()); },
  date(s) { const [y, m, d] = s.split('-').map(Number); return new Date(y, m - 1, d); },
  today() { return D.string(new Date()); },
  addDays(s, n) { const d = D.date(s); d.setDate(d.getDate() + n); return D.string(d); },
  diffDays(a, b) { return Math.round((D.date(b) - D.date(a)) / 86400000); },
  /** Semaine ISO : « année-semaine » */
  isoWeek(d) {
    const x = new Date(d.getFullYear(), d.getMonth(), d.getDate());
    const day = (x.getDay() + 6) % 7;
    x.setDate(x.getDate() - day + 3);
    const y = x.getFullYear();
    const first = new Date(y, 0, 4);
    const w = 1 + Math.round(((x - first) / 86400000 - 3 + ((first.getDay() + 6) % 7)) / 7);
    return { y, w, key: y + '-' + w };
  },
  /** Lundi de la semaine */
  monday(d) { const x = new Date(d.getFullYear(), d.getMonth(), d.getDate()); x.setDate(x.getDate() - (x.getDay() + 6) % 7); return x; },
  label(s) { return D.date(s).toLocaleDateString(I18N.lang === 'en' ? 'en-GB' : 'fr-BE', { weekday: 'short', day: 'numeric', month: 'short' }); },
  validDate(s) {
    if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
    const d = D.date(s); return D.string(d) === s;
  }
};

const nf = v => {
  const r = Math.round(v * 10) / 10;
  const s = Number.isInteger(r) ? String(r) : r.toFixed(1);
  return I18N.lang === 'en' ? s : s.replace('.', ',');
};
const mmss = secs => { const s = Math.max(0, Math.ceil(secs)); const r = s % 60; return Math.floor(s / 60) + ':' + (r < 10 ? '0' : '') + r; };
const hms = secs => { const s = Math.max(0, Math.floor(secs)); const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), r = s % 60; const p = n => String(n).padStart(2, '0'); return h ? h + ':' + p(m) + ':' + p(r) : m + ':' + p(r); };
/** Texte saisi ou importé : sans caractères de contrôle ni d'inversion du sens d'écriture, jamais coupé au milieu d'un émoji
 *  (longueur comptée en caractères visibles, comme sur l'iPhone). */
const SEG = typeof Intl !== 'undefined' && Intl.Segmenter ? new Intl.Segmenter() : null;
const glyphs = s => SEG ? Array.from(SEG.segment(s), x => x.segment) : Array.from(s);
const cleanText = (v, max = Infinity) => {
  if (typeof v !== 'string') return '';
  const s = (v.toWellFormed ? v.toWellFormed() : v).replace(/[\u0000-\u001F\u007F-\u009F\u200E\u200F\u202A-\u202E\u2066-\u2069\uFEFF\uFFF9-\uFFFB]/g, '').trim();
  const g = glyphs(s);
  return g.length > max ? g.slice(0, max).join('').trim() : s;
};
const uid = () => (crypto?.randomUUID?.() ?? (Date.now().toString(36) + Math.random().toString(36).slice(2))).toUpperCase();

/* ---------- Programme ---------- */
const NAMES = {
  devInc: 'Développé incliné haltères', pouHaut: 'Poulie haut du dos', devMach: 'Développé machine',
  rowing: 'Rowing haut du dos', poulPecs: 'Poulie pecs', biceps: 'Biceps', elevLat: 'Élévation latérale 1 bras',
  triceps: 'Triceps', poulAbdos: 'Poulie abdos', releves: 'Relevés de jambes', shrugs: 'Shrugs', machAbdos: 'Machine abdos',
  squat: 'Squat', legExt: 'Leg extension', legCurl: 'Leg curl', poulFess: 'Poulie fessiers', mollets: 'Mollets',
  basDos: 'Bas du dos', devEp: 'Développé épaules assis', machEp: 'Machine épaules coude plié', facePull: 'Face pull',
  rdl: 'Soulevé de terre roumain', presse: 'Presse à cuisses', hipThrust: 'Hip thrust', avantBras: 'Avant-bras',
  relevesPointes: 'Relevés de pointes', adduct: 'Adducteurs (machine ou poulie)', rotPoulie: 'Rotation à la poulie'
};
const DEFAULTS = { devInc: 20, pouHaut: 45, devMach: 40, rowing: 25, poulPecs: 7.5, biceps: 20, elevLat: 8, triceps: 12, poulAbdos: 12,
  machAbdos: 15, squat: 60, legExt: 50, poulFess: 8, basDos: 25, machEp: 8, avantBras: 10, adduct: 20, rotPoulie: 10 };
const UNI = new Set(['elevLat', 'poulFess']);
const BIG = new Set(['squat', 'rdl', 'presse', 'legExt', 'legCurl', 'hipThrust']);
const BODYWEIGHT = new Set(['releves', 'relevesPointes']);
const GROUPS = [['Pecs', ['devInc', 'devMach', 'poulPecs']], ['Dos', ['pouHaut', 'rowing', 'facePull', 'basDos', 'shrugs']],
  ['Épaules', ['devEp', 'machEp', 'elevLat']], ['Bras', ['biceps', 'triceps', 'avantBras']],
  ['Jambes', ['squat', 'presse', 'legExt', 'legCurl', 'rdl', 'hipThrust', 'poulFess', 'adduct', 'mollets', 'relevesPointes']], ['Abdos', ['poulAbdos', 'releves', 'machAbdos', 'rotPoulie']]];

const B = (id, kind, ex, o = {}) => ({ id, kind, ex, sets: o.sets ?? 3, reps: o.reps ?? '12', rest: o.rest ?? 60, sw: o.sw ?? 15, week: o.week ?? null, only: null });
const DEFAULT_DAYS = [
  { id: 'lun', name: 'Lundi', short: 'Lun', title: 'Haut A', upper: true, plan: [
    B('lun1', 'heavy', ['devInc', 'pouHaut']), B('lun2', 'k37', ['devMach', 'rowing']), B('lun3', 'k37', ['poulPecs', 'biceps']),
    B('lun4', 'k37', ['elevLat', 'triceps']), B('lun5', 'classic', ['poulAbdos', 'releves'], { reps: '12-15' }), B('lun6', 'classic', ['shrugs', 'machAbdos'])] },
  { id: 'mar', name: 'Mardi', short: 'Mar', title: 'Bas A', upper: false, plan: [
    B('mar1', 'heavy', ['squat']), B('mar2', 'k37', ['legExt', 'legCurl']), B('mar3', 'k37', ['poulFess', 'adduct']), B('mar4', 'k37', ['mollets']),
    B('mar6', 'classic', ['relevesPointes'], { reps: '15-25', rest: 45 }), B('mar5', 'classic', ['basDos'], { reps: '12-15', rest: 90 })] },
  { id: 'jeu', name: 'Jeudi', short: 'Jeu', title: 'Haut B', upper: true, plan: [
    B('jeu1', 'k37', ['devInc', 'pouHaut'], { week: 'A' }), B('jeu6', 'k37', ['devMach', 'pouHaut'], { week: 'B' }), B('jeu2', 'heavy', ['devEp', 'rowing']), B('jeu3', 'k37', ['biceps', 'triceps']),
    B('jeu4', 'k37', ['machEp', 'facePull']), B('jeu5', 'classic', ['rotPoulie', 'releves'], { reps: '12-15' })] },
  { id: 'sam', name: 'Samedi', short: 'Sam', title: 'Bas B', upper: false, plan: [
    B('sam1', 'heavy', ['rdl']), B('sam2', 'k37', ['presse']), B('sam3', 'k37', ['legCurl', 'legExt']),
    B('sam4', 'classic', ['hipThrust'], { reps: '8-12', rest: 120, week: 'A' }), B('sam5', 'k37', ['poulFess'], { week: 'B' }),
    B('sam6', 'k37', ['mollets']), B('sam8', 'classic', ['relevesPointes'], { reps: '15-25', rest: 45 }), B('sam7', 'k37', ['avantBras'])] }
];

/* ---------- Anatomie ---------- */
const PORTIONS = ['pec_haut', 'pec_mil', 'pec_bas', 'delt_ant', 'delt_lat', 'delt_post', 'traps', 'dorsaux', 'infra', 'biceps', 'triceps',
  'avantbras', 'abdos', 'obliques', 'lombaires', 'fess_max', 'fess_moy', 'quad', 'adducteurs', 'ischios', 'mollets', 'tibial', 'peroniers'];
const FAMILY = { pec_haut: 'Pectoraux', pec_mil: 'Pectoraux', pec_bas: 'Pectoraux', delt_ant: 'Épaules', delt_lat: 'Épaules', delt_post: 'Épaules',
  traps: 'Trapèzes', dorsaux: 'Grand dorsal', infra: 'Coiffe des rotateurs', biceps: 'Biceps', triceps: 'Triceps', avantbras: 'Avant-bras',
  abdos: 'Abdos', obliques: 'Obliques', lombaires: 'Lombaires', fess_max: 'Fessiers', fess_moy: 'Fessiers', quad: 'Quadriceps',
  adducteurs: 'Adducteurs', ischios: 'Ischio-jambiers', mollets: 'Mollets', tibial: 'Jambier antérieur', peroniers: 'Péroniers' };
const AMAP = {
  devInc: [['pec_haut'], ['pec_mil', 'delt_ant', 'triceps']], pouHaut: [['dorsaux'], ['biceps', 'delt_post', 'traps']],
  devMach: [['pec_mil'], ['pec_haut', 'pec_bas', 'delt_ant', 'triceps']], rowing: [['traps', 'dorsaux', 'delt_post'], ['biceps', 'infra']],
  poulPecs: [['pec_mil', 'pec_bas'], ['pec_haut', 'delt_ant']], biceps: [['biceps'], ['avantbras']], elevLat: [['delt_lat'], ['traps', 'delt_ant']],
  triceps: [['triceps'], ['avantbras']], poulAbdos: [['abdos'], ['obliques']], releves: [['abdos'], ['obliques']], shrugs: [['traps'], ['avantbras']],
  machAbdos: [['abdos'], ['obliques']], squat: [['quad', 'fess_max'], ['lombaires', 'ischios']], legExt: [['quad'], []],
  legCurl: [['ischios'], ['mollets']], poulFess: [['fess_max', 'fess_moy'], ['ischios']], mollets: [['mollets'], ['peroniers']],
  basDos: [['lombaires'], ['fess_max', 'ischios']], devEp: [['delt_ant', 'delt_lat'], ['triceps', 'traps']], machEp: [['delt_lat'], ['delt_ant', 'traps']],
  facePull: [['delt_post', 'infra'], ['traps']], rdl: [['ischios', 'fess_max'], ['lombaires', 'avantbras']], presse: [['quad', 'fess_max'], ['ischios']],
  hipThrust: [['fess_max'], ['ischios', 'fess_moy']], avantBras: [['avantbras'], []],
  relevesPointes: [['tibial'], []], adduct: [['adducteurs'], []], rotPoulie: [['obliques'], ['abdos']]
};
function muscles(exs) {
  const p = new Set(), s = new Set();
  for (const e of exs) { const m = AMAP[e]; if (m) { m[0].forEach(x => p.add(x)); m[1].forEach(x => s.add(x)); } }
  p.forEach(x => s.delete(x));
  return { primary: PORTIONS.filter(x => p.has(x)), support: PORTIONS.filter(x => s.has(x)) };
}
function families(groups) { const seen = new Set(), out = []; for (const g of groups) { const f = L(FAMILY[g]); if (f && !seen.has(f)) { seen.add(f); out.push(f); } } return out; }

/* ---------- Volume par muscle (méthode fractionnelle) : principal 1, soutien 0,5 ; un cycle 3/7 = 2 séries ---------- */
const PORTION_NAMES = { pec_haut: 'Pectoral, faisceau haut (claviculaire)', pec_mil: 'Pectoral, faisceau milieu (sternal)', pec_bas: 'Pectoral, faisceau bas (abdominal)',
  delt_ant: 'Deltoïde avant', delt_lat: 'Deltoïde côté', delt_post: 'Deltoïde arrière', biceps: 'Biceps', triceps: 'Triceps', avantbras: 'Avant-bras', traps: 'Trapèzes',
  infra: 'Coiffe des rotateurs (infra-épineux)', dorsaux: 'Grand dorsal', lombaires: 'Lombaires', abdos: "Grand droit de l'abdomen", obliques: 'Obliques',
  fess_max: 'Grand fessier', fess_moy: 'Moyen fessier', quad: 'Quadriceps', adducteurs: 'Adducteurs', ischios: 'Ischio-jambiers', mollets: 'Mollets',
  tibial: 'Jambier antérieur et extenseurs des orteils', peroniers: 'Péroniers' };
const blockSets = b => b.kind === 'classic' ? b.sets : 4;
function volume(days, week) {
  const sets = {}, prim = {}, any = {};
  for (const d of days) for (const b of d.plan) {
    if ((b.week != null && b.week !== week) || b.only != null || !b.ex.length) continue;
    const n = blockSets(b);
    for (const x of b.ex) {
      const m = AMAP[x]; if (!m) continue;
      for (const p of m[0]) { sets[p] = (sets[p] ?? 0) + n; (prim[p] ??= new Set()).add(d.id); (any[p] ??= new Set()).add(d.id); }
      for (const q of m[1]) if (!m[0].includes(q)) { sets[q] = (sets[q] ?? 0) + n / 2; (any[q] ??= new Set()).add(d.id); }
    }
  }
  return PORTIONS.map(m => ({ muscle: m, sets: sets[m] ?? 0, primaryDays: prim[m]?.size ?? 0, anyDays: any[m]?.size ?? 0 }));
}

/* ---------- Le Store : mêmes règles que l'app ---------- */
const OPEN_WINDOW = 6 * 3600;
const FMTS = new Set(['37', 'cl', '4×5', '4×8']);
const RESULTS = new Set(['ok', 'part', 'skip']);

function emptyData() {
  return { logs: [], weights: [], flip: false, drafts: {}, program: null, customEx: {}, profile: { name: '', sex: 'h' }, skin: 'acier',
    absences: [], cycleWeek: null, pauseAsked: null, ramps: {}, seenLevel: 0 };
}

const P = {
  custom: {}, program: DEFAULT_DAYS,
  validId: x => typeof x === 'string' && x.length > 0 && x.length <= 40 && /^[\p{L}\p{N}_-]+$/u.test(x),
  known(x) { return typeof x === 'string' && (Object.hasOwn(NAMES, x) || Object.hasOwn(P.custom, x)); },
  name(x) { return Object.hasOwn(NAMES, x) ? L(NAMES[x]) : Object.hasOwn(P.custom, x) ? P.custom[x] : x; },
  step: x => BIG.has(x) ? 5 : 2.5,
  get days() { return P.program; },
  day(id) { return P.days.find(d => d.id === id) ?? P.days[0] ?? DEFAULT_DAYS[0]; },
  title: d => L(d.title),
  fmt(b, upper, week) { return b.kind === 'heavy' ? ((week === 'A') === upper ? '4×5' : '4×8') : (b.kind === 'k37' ? '37' : 'cl'); },
  fmtLabel(f) { return f === '37' ? '3/7' : (f === 'cl' ? L('classique') : L('Force ') + f); },
  minutes(b) {
    if (b.kind === 'k37') return b.ex.length > 1 ? (b.ex.some(x => UNI.has(x)) ? 11 : 10.5) : (UNI.has(b.ex[0]) ? 7.5 : 7);
    if (b.kind === 'heavy') return b.ex.length > 1 ? 14 : (b.ex[0] === 'squat' ? 15 : 14);
    if (b.ex.length > 1) return b.ex.includes('shrugs') ? 7 : 8;
    return b.rest >= 120 ? 8 : 5;
  },
  subtitle(b, f) {
    const m = nf(P.minutes(b)) + L(' min');
    if (b.kind === 'k37') return L('3/7 × 2 cycles · ') + (b.ex.length > 1 ? L('superset') : L('seul')) + ' · ' + m;
    if (b.kind === 'heavy') return t('Force %@ · ', f) + (b.ex.length > 1 ? L('série par série') : L('repos 2:30')) + ' · ' + m;
    const r = b.rest >= 120 ? '2:00' : (b.rest >= 90 ? '1:30' : '1:00');
    return t('%lld × %@ · repos %@ · ', b.sets, b.reps, r) + m;
  },
  stepTitle(b, i) {
    return t('Étape %lld · ', i + 1) + (b.kind === 'heavy' ? L('Force') : (b.ex.length > 1 ? L('Superset') : (b.kind === 'k37' ? '3/7' : L('Classique'))));
  },
  blocks(day, week, date) {
    const d = date ?? S.draftDate(day.id, week);
    return day.plan.filter(b => (b.week == null || b.week === week) && (b.only == null || b.only === d) && b.ex.length > 0);
  },
  dayMinutes(d, week) { return Math.round(P.blocks(d, week).reduce((s, b) => s + P.minutes(b) + 1, 0) + (d.upper ? 10 : 15)); },
  region(b, dayUpper) {
    const lower = new Set(['quad', 'ischios', 'fess_max', 'fess_moy', 'mollets', 'adducteurs', 'lombaires', 'tibial', 'peroniers']), core = new Set(['abdos', 'obliques']);
    let up = 0, low = 0;
    for (const x of b.ex) {
      const m = AMAP[x]?.[0];
      if (!m) { if (dayUpper) up++; else low++; continue; }
      if (m.every(y => core.has(y))) continue;
      if (m.some(y => lower.has(y))) low++; else up++;
    }
    if (!up && !low) return null;
    return low > up ? 'bas' : 'haut';
  },
  warmup(region, minutes) {
    return [{ work: false, ex: '', label: region === 'bas' ? L('Échauffement · bas du corps') : L('Échauffement · haut du corps'), secs: minutes * 60, warm: true }];
  },
  warmupTips(region, exercises, first, kg) {
    const fam = { pec_haut: 'pecs', pec_mil: 'pecs', pec_bas: 'pecs', dorsaux: 'dos', traps: 'dos', delt_post: 'dos', infra: 'dos', delt_ant: 'epaules',
      delt_lat: 'epaules', biceps: 'bras', triceps: 'bras', avantbras: 'bras', quad: 'jambes', fess_max: 'jambes', fess_moy: 'jambes', adducteurs: 'jambes',
      ischios: 'ischios', lombaires: 'ischios', mollets: 'mollets', tibial: 'mollets', peroniers: 'mollets', abdos: 'abdos', obliques: 'abdos' };
    const count = {}, order = [];
    for (const x of exercises) for (const m of AMAP[x]?.[0] ?? []) { const f = fam[m]; if (f) { if (count[f] === undefined) order.push(f); count[f] = (count[f] ?? 0) + 1; } }
    const ranked = order.filter(f => f !== 'abdos').sort((a, b) => count[b] - count[a]);
    const tip = { pecs: L('Pompes inclinées, 1 × 10'), dos: L("Tirage à l'élastique vers la poitrine, 1 × 15"),
      epaules: L("Élastique : rotations et élévations d'épaules, 1 × 15"), bras: L("Curls et extensions à l'élastique, 1 × 15"),
      jambes: L('Squats au poids du corps, 1 × 15'), ischios: L('Flexions du buste à vide, dos droit, 1 × 12'), mollets: L('Montées sur la pointe des pieds, 1 × 20') };
    let out = ranked.map(f => tip[f]).filter(Boolean);
    if (!out.length) out = [region === 'bas' ? tip.jambes : tip.epaules];
    out = out.slice(0, first == null ? 3 : 2);
    if (first != null && kg > 0) {
      const st = P.step(first), r = p => nf(Math.max(0, Math.round((kg * p) / st) * st));
      out.push(t('%@ : 8 rép. à ~%@ kg, puis 4 à ~%@ kg', P.name(first), r(0.5), r(0.7)));
    } else if (first != null) out.push(t('%@ : 2 séries légères avant la vraie', P.name(first)));
    return out;
  },
  steps(b, f) {
    const s = [];
    const first = b.ex[0];
    if (!first) return s;
    const w = (x, l) => s.push({ work: true, ex: x, label: l, secs: 0, warm: false });
    const r = (sec, l) => s.push({ work: false, ex: '', label: l, secs: sec, warm: false });
    const cycle = x => [3, 4, 5, 6, 7].forEach((n, i) => {
      if (UNI.has(x)) { w(x, t('%lld rép. · côté gauche', n)); w(x, t('%lld rép. · côté droit', n)); }
      else { w(x, t('%lld répétitions', n)); if (i < 4) r(15, L('Repos')); }
    });
    if (b.kind === 'k37') {
      if (b.ex.length > 1) {
        const a = first, c = b.ex[1];
        cycle(a); r(30, L('Change de poste')); cycle(c); r(30, L('Change de poste'));
        cycle(a); r(30, L('Change de poste')); cycle(c);
      } else { cycle(first); r(150, L('Repos entre les cycles')); cycle(first); }
      return s;
    }
    const heavy = b.kind === 'heavy';
    const n = heavy ? 4 : b.sets;
    const reps = heavy ? (f.split('×')[1] ?? '') : b.reps;
    const rest = heavy ? (b.ex.length > 1 ? 90 : 150) : b.rest;
    for (let i = 1; i <= Math.max(n, 1); i++) {
      const lab = t('Série %lld/%lld · %@ rép.', i, n, reps);
      if (b.ex.length > 1) {
        w(first, lab); r(heavy ? 90 : b.sw, heavy ? L('Repos') : L('Change de poste')); w(b.ex[1], lab);
        if (i < n) r(rest, L('Repos'));
      } else { w(first, lab); if (i < n) r(rest, L('Repos')); }
    }
    return s;
  }
};

/* Store : `S.data` est la même structure que le fichier de l'app (DataFile) */
const S = {
  data: emptyData(),
  onSave: null,
  save(what) { S.sealXP(); S.onSave?.(what); },

  applyProgram() {
    P.custom = S.data.customEx ?? {};
    const p = (S.data.program ?? DEFAULT_DAYS).filter(d => DEFAULT_DAYS.some(x => x.id === d.id));
    P.program = p.length === DEFAULT_DAYS.length ? p : DEFAULT_DAYS;
  },
  setProgram(days) { S.data.program = days; S.applyProgram(); S.save('conf'); },
  resetProgram() { S.data.program = null; S.applyProgram(); S.save('conf'); },
  addCustom(name) {
    const n = cleanText(String(name ?? ''));
    if (!n || glyphs(n).length > 40 || Object.keys(S.data.customEx).length >= 200) return null;
    const id = 'c_' + uid().slice(0, 8);
    S.data.customEx[id] = n; S.applyProgram(); S.save('conf'); return id;
  },

  get week() {
    if (S.data.cycleWeek) return S.data.cycleWeek;
    const w = D.isoWeek(new Date()).w;
    return ((w % 2 === 1) !== !!S.data.flip) ? 'A' : 'B';
  },
  toggleWeek() { S.data.cycleWeek = S.week === 'A' ? 'B' : 'A'; S.save('conf'); },

  result: e => e.res ?? (e.ok ? 'ok' : 'part'),
  recordKg: e => Math.min(e.kg, e.kg0 ?? e.kg),
  get doneLogs() { return S.data.logs.filter(l => l.entries.some(e => S.result(e) !== 'skip')).sort((a, b) => a.id < b.id ? -1 : 1); },
  get sortedLogs() { return [...S.data.logs].sort((a, b) => a.id > b.id ? -1 : 1); },
  nextDayId() {
    const days = P.days, last = S.doneLogs.at(-1);
    const i = last ? days.findIndex(d => d.id === last.day) : -1;
    return i < 0 ? (days[0]?.id ?? 'lun') : days[(i + 1) % days.length].id;
  },
  daysSinceLast(now = new Date()) { const l = S.doneLogs.at(-1); return l ? D.diffDays(l.date, D.string(now)) : null; },
  get needsReturnPrompt() { return (S.daysSinceLast() ?? 0) > 7 && S.data.pauseAsked !== D.today() && !S.openSession(); },
  markReturnAsked() { S.data.pauseAsked = D.today(); S.save('conf'); },
  restartCycle() { S.data.cycleWeek = 'A'; S.save('conf'); },
  detrainPct: days => days < 14 ? null : Math.min(40, Math.max(10, 2 * Math.floor(days / 7))),
  detrainAdvices(day, week, pct) {
    const out = [];
    for (const b of P.blocks(day, week)) {
      const f = P.fmt(b, day.upper, week);
      for (const x of b.ex) {
        const from = S.last(x, f)?.entry.kg;
        if (!(from > 0)) continue;
        const st = P.step(x), to = Math.max(st, Math.floor((from * (1 - pct / 100)) / st) * st);
        if (to < from) out.push({ key: x + '|' + f, ex: x, fmt: f, from, to, reason: t('Reprise : −%lld %% pour retrouver tes sensations.', pct), feels: [] });
      }
    }
    return out;
  },
  applyDetrain(advices, day, week, days) {
    const d = S.draft(day, week), n = Math.max(1, Math.floor(days / 14));
    for (const a of advices) {
      d.kg[a.key] = a.to;
      const st = P.step(a.ex), inc = Math.max(st, Math.ceil(((a.from - a.to) / n) / st) * st);
      S.data.ramps[a.key] = { target: a.from, inc, since: D.today() };
    }
    d.advised = true; S.setDraft(d, day, week);
  },

  /* Brouillons : clé « date + jour + semaine » */
  newDraft: () => ({ started: null, kg: {}, res: {}, swap: {}, rewarded: [], advised: false, times: [], pausedSecs: 0, warmDone: false, warmed: [], declared: [], declaredAt: null, confirmed: false }),
  fixDraft(d) { return Object.assign(S.newDraft(), d ?? {}); },
  lastActivity(d) { const a = [...d.times.map(m => m.s), ...d.times.map(m => m.e).filter(x => x != null), d.started, d.declaredAt].filter(x => x != null); return a.length ? Math.max(...a) : null; },
  startedAt(d) { return d.started ?? (d.times.length ? Math.min(...d.times.map(m => m.s)) : S.lastActivity(d)); },
  isOpen(d, now = D.now()) { const s = S.startedAt(d); return s != null && now - s < OPEN_WINDOW; },
  doneSets: d => d.times.filter(m => m.w && !m.warm && m.e != null).length,
  draftKey(day, week) {
    const k = D.today() + day + week;
    if (S.data.drafts[k]) return k;
    const hit = Object.keys(S.data.drafts).find(x => x.length === 10 + day.length + week.length && x.endsWith(day + week) && S.isOpen(S.fixDraft(S.data.drafts[x])));
    return hit ?? k;
  },
  draftDate(day, week) { return S.draftKey(day, week).slice(0, 10); },
  isLive(k, d) { return S.startedAt(d) == null ? k.startsWith(D.today()) : S.isOpen(d); },
  draft(day, week) { return S.fixDraft(structuredClone(S.data.drafts[S.draftKey(day, week)] ?? null)); },
  setDraft(d, day, week) {
    if (Object.entries(S.data.drafts).some(([k, v]) => !S.isLive(k, S.fixDraft(v)))) S.closeStaleDrafts(false);
    S.data.drafts[S.draftKey(day, week)] = d;
    S.save('drafts');
  },
  closeStaleDrafts(doSave = true) {
    let changed = false;
    for (const [k, raw] of Object.entries(S.data.drafts)) {
      const d = S.fixDraft(raw);
      if (S.isLive(k, d) || k.length <= 11) continue;
      const date = k.slice(0, 10), rest = k.slice(10), day = rest.slice(0, -1), wk = rest.slice(-1);
      if (!D.validDate(date) || !DEFAULT_DAYS.some(x => x.id === day) || !['A', 'B'].includes(wk)) continue;
      const log = S.buildLog(P.day(day), wk, d, date, false);
      if (!log.entries.length) continue;
      log.id = S.uniqueLogId(log.id); log.auto = true;
      S.data.logs.push(log); S.data.summary = log.id; S.advanceCycle(log); changed = true;
    }
    const before = Object.keys(S.data.drafts).length;
    S.data.drafts = Object.fromEntries(Object.entries(S.data.drafts).filter(([k, v]) => S.isLive(k, S.fixDraft(v))));
    if (Object.keys(S.data.drafts).length !== before) changed = true;
    if (changed && doSave) S.save('all');
  },
  advanceCycle(log) { if (log.day === P.days.at(-1)?.id) S.data.cycleWeek = log.week === 'A' ? 'B' : 'A'; },
  finishSession(day, week) {
    const d = S.draft(day.id, week);
    const log = S.buildLog(day, week, d, S.draftDate(day.id, week));
    if (!log.entries.length) return null;
    log.id = S.uniqueLogId(log.id);
    S.data.logs.push(log);
    S.advanceCycle(log);
    S.clearDraft(day.id, week);
    S.save('all');
    return log;
  },
  abandonSession(day, week) { S.clearDraft(day, week); S.save('drafts'); },
  clearDraft(day, week) { delete S.data.drafts[S.draftKey(day, week)]; },
  openSession() {
    const keys = Object.keys(S.data.drafts).sort().reverse();
    for (const k of keys) {
      const d = S.fixDraft(S.data.drafts[k]);
      if (!S.isLive(k, d) || d.started == null || (!Object.keys(d.res).length && !S.doneSets(d))) continue;
      const date = k.slice(0, 10), rest = k.slice(10);
      if (rest.length < 2) continue;
      const day = rest.slice(0, -1), wk = rest.slice(-1);
      if (S.data.logs.some(l => l.date === date && l.day === day && (l.start ?? -Infinity) >= d.started)) continue;
      return { day, week: wk, draft: d };
    }
    return null;
  },
  xpCapped(now = D.now()) {
    return S.data.logs.filter(l => now - (l.start ?? D.fromJS(D.date(l.date))) < 86400 && l.entries.some(e => e.fast !== true && S.result(e) !== 'skip')).length >= Rewards.maxPaidPer24h;
  },
  clearResult(day, week, block, ex, key) {
    const d = S.draft(day, week), real = S.actual(ex, d);
    delete d.res[key];
    d.times = d.times.filter(m => !(m.b === block && m.x === real && !m.warm));
    d.rewarded = d.rewarded.filter(x => x !== block);
    S.setDraft(d, day, week);
  },
  missingKg(day, week, i) {
    const blocks = P.blocks(day, week);
    if (i >= blocks.length) return [];
    const b = blocks[i], f = P.fmt(b, day.upper, week), d = S.draft(day.id, week);
    return b.ex.filter(x => { const real = S.actual(x, d); return !BODYWEIGHT.has(real) && d.kg[x + '|' + f] == null && S.startKg(real, f) == null; }).map(x => x + '|' + f);
  },
  actual: (x, d) => d.swap[x] ?? x,
  stepDone: (b, f, d) => b.ex.length > 0 && b.ex.every(x => d.res[x + '|' + f] != null),
  last(ex, f) {
    for (const l of S.sortedLogs) { const e = l.entries.find(e => e.ex === ex && e.fmt === f && S.result(e) !== 'skip'); if (e) return { entry: e, date: l.date }; }
    return null;
  },
  startKg(ex, f) {
    const l = S.last(ex, f);
    if (!l) return DEFAULTS[ex] ?? null;
    const kg = l.entry.kg, r = S.data.ramps[ex + '|' + f];
    if (!r || !(kg < r.target) || !(l.date >= r.since)) return kg;
    if (l.entry.feel === 0) return r.target;
    if (l.entry.feel === 4 || S.result(l.entry) === 'part') return kg;
    return Math.min(r.target, kg + r.inc);
  },
  partial(marks, block, ex, b) {
    const done = marks.filter(m => m.b === block && m.w && !m.warm && m.x === ex && m.e != null);
    if (!done.length) return null;
    if (b.kind === 'k37') {
      const cycles = []; let prev = 0;
      for (const m of done) { const n = parseInt(m.l) || 0; if (!cycles.length || n < prev) cycles.push(n); else cycles[cycles.length - 1] = n; prev = n; }
      const full = cycles.length >= 2 && cycles.slice(0, 2).every(n => n >= 7);
      return { state: full ? 'ok' : 'part', last: full ? null : cycles.slice(0, 2) };
    }
    const n = b.kind === 'heavy' ? 4 : b.sets, sets = UNI.has(ex) ? Math.floor(done.length / 2) : done.length;
    return sets >= n ? { state: 'ok' } : { state: 'part', last: [sets] };
  },
  timing(marks) {
    const real = marks.filter(m => !m.warm && m.e != null);
    return [...new Set(real.map(m => m.b))].sort((a, b) => a - b).map(b => {
      const m = real.filter(x => x.b === b), start = Math.min(...m.map(x => x.s)), end = Math.max(...m.map(x => x.e));
      const secs = x => Math.round((x.e ?? x.s) - x.s);
      return { step: b, total: Math.round(end - start), work: m.filter(x => x.w).map(secs), rest: m.filter(x => !x.w).map(secs) };
    });
  },
  plannedSecs: (b, f) => P.steps(b, f).reduce((s, x) => s + (x.work ? 25 : x.secs), 0),
  tooFast(times, i, b, f, now = D.now()) {
    const spent = times.filter(m => m.b === i && !m.warm).reduce((s, m) => s + Math.max(0, (m.e ?? now) - m.s), 0);
    return spent < S.plannedSecs(b, f) * 0.5;
  },
  buildLog(day, week, d, date = D.today(), live = true) {
    const entries = [];
    P.blocks(day, week, date).forEach((b, i) => {
      const f = P.fmt(b, day.upper, week), declared = d.declared.includes(i), fast = !declared && S.tooFast(d.times, i, b, f);
      for (const x of b.ex) {
        const k = x + '|' + f, real = S.actual(x, d);
        const r = d.res[k] ?? S.partial(d.times, i, real, b);
        if (!r) continue;
        const kg = d.kg[k] ?? S.startKg(real, f) ?? 0;
        const e = { ex: real, fmt: f, kg, ok: r.state === 'ok', step: i, res: r.state };
        if (r.last) e.last = r.last; if (r.why) e.why = r.why; if (r.feel != null) e.feel = r.feel;
        if (fast && r.state !== 'skip') e.fast = true;
        if (declared && !d.confirmed) e.decl = true;
        entries.push(e);
      }
    });
    const log = { id: date + '-' + day.id, date, day: day.id, week, entries };
    const steps = new Set(entries.map(e => e.step));
    log.order = [...d.rewarded.filter(x => steps.has(x)), ...[...steps].filter(x => !d.rewarded.includes(x)).sort((a, b) => a - b)];
    const real = d.times.filter(m => !m.warm);
    log.start = d.started ?? (d.times.length ? Math.min(...d.times.map(m => m.s)) : null);
    log.end = live ? D.now() : (S.lastActivity(d) ?? log.start);
    if (log.start != null && log.end != null && log.end > log.start) log.active = Math.max(0, log.end - log.start - d.pausedSecs);
    if (real.length) log.timing = S.timing(d.times);
    if (log.start == null) delete log.start;
    return log;
  },
  log: id => S.data.logs.find(l => l.id === id),
  uniqueLogId(base) { let id = base, n = 2; while (S.data.logs.some(l => l.id === id)) id = base + '-' + n++; return id; },
  saveLog(l) { S.data.logs = S.data.logs.filter(x => x.id !== l.id); S.data.logs.push(l); S.save('log:' + l.id); },
  updateLog(l) {
    if (!l.entries.length) { S.deleteLog(l.id); return; }
    const old = S.log(l.id);
    if (l.xpCap == null) l.xpCap = old?.xpCap;
    for (const e of l.entries) {
      const o = old?.entries.find(x => x.step === e.step && x.ex === e.ex && (x.extra ?? null) === (e.extra ?? null));
      if (o) { e.kg0 = o.kg0 ?? o.kg; if (o.late) e.late = true; }
      else if (!e.extra) e.late = true;
    }
    S.saveLog(l);
  },
  deleteLog(id) { S.data.logs = S.data.logs.filter(l => l.id !== id); S.save('dellog:' + id); },
  todayLog(day) { return S.data.logs.filter(l => l.day === day && l.date === D.today()).sort((a, b) => (a.start ?? 0) - (b.start ?? 0)).at(-1) ?? null; },
  plannedDay(date) {
    const today = D.today();
    if (date < today || !P.days.length) return null;
    const slots = new Set([1, 2, 4, 6]);
    let idx = Math.max(0, P.days.findIndex(d => d.id === S.nextDayId()));
    let cur = today;
    if (S.data.logs.some(l => l.date === today)) cur = D.addDays(cur, 1);
    for (let n = 0; n < 800; n++) {
      if (cur > date) return null;
      const wd = (D.date(cur).getDay() + 6) % 7 + 1;
      if (slots.has(wd) && !S.data.absences.some(a => cur >= a.start && cur <= a.end)) {
        if (cur === date) return P.days[idx];
        idx = (idx + 1) % P.days.length;
      }
      cur = D.addDays(cur, 1);
    }
    return null;
  },
  absence(date) { return S.data.absences.find(a => date >= a.start && date <= a.end) ?? null; },
  saveAbsence(a) { S.data.absences = S.data.absences.filter(x => x.id !== a.id); S.data.absences.push(a); S.data.absences.sort((x, y) => x.start < y.start ? -1 : 1); S.save('conf'); },
  removeAbsence(id) { S.data.absences = S.data.absences.filter(x => x.id !== id); S.save('conf'); },
  sealXP() {
    if (!S.data.logs.some(l => l.xpCap == null)) return;
    const per = Rewards.compute(S.data.logs).perLog;
    for (const l of S.data.logs) if (l.xpCap == null) l.xpCap = per[l.id] ?? 0;
  },
  addWeight(kg, date) { S.data.weights = S.data.weights.filter(w => w.id !== date); S.data.weights.push({ id: date, date, kg }); S.save('weight:' + date); },
  deleteWeight(id) { S.data.weights = S.data.weights.filter(w => w.id !== id); S.save('delweight:' + id); },
  weekly() {
    const g = {};
    for (const w of S.data.weights) { const m = D.string(D.monday(D.date(w.date))); (g[m] ??= []).push(w.kg); }
    return Object.entries(g).map(([d, v]) => ({ date: d, kg: Math.round(v.reduce((a, b) => a + b, 0) / v.length * 10) / 10 })).sort((a, b) => a.date < b.date ? -1 : 1);
  },
  get exerciseKeys() {
    const seen = [];
    for (const l of S.sortedLogs) for (const e of l.entries) if (S.result(e) !== 'skip') { const k = e.ex + '|' + e.fmt; if (!seen.includes(k)) seen.push(k); }
    return seen;
  },
  advise(ex, f, history) {
    const h = history.filter(x => S.result(x.e) !== 'skip');
    const lastOne = h.at(-1);
    if (!lastOne) return null;
    const kg = lastOne.e.kg, step = P.step(ex), key = ex + '|' + f;
    const run = []; for (let i = h.length - 1; i >= 0 && h[i].e.kg === kg; i--) run.unshift(h[i]);
    const feels = run.slice(-4).map(x => x.e.feel ?? null);
    if (S.result(lastOne.e) === 'ok' && lastOne.e.feel === 0)
      return { key, ex, fmt: f, from: kg, to: kg + step, reason: L('Tout réussi et jugé trop facile la dernière fois.'), feels };
    const last3 = run.slice(-3);
    if (last3.length === 3 && last3.every(x => S.result(x.e) === 'ok' && (x.e.feel ?? 2) <= 1) && D.diffDays(run[0].date, lastOne.date) >= 13)
      return { key, ex, fmt: f, from: kg, to: kg + step, reason: t('À %@ kg depuis plus de 2 semaines, tout réussi et jugé facile 3 fois de suite.', nf(kg)), feels };
    const last2 = h.slice(-2);
    if (last2.length === 2 && last2.every(x => x.e.kg === kg && (x.e.feel === 4 || S.result(x.e) === 'part'))) {
      const down = Math.max(step, Math.floor((kg * 0.9) / step) * step);
      return { key, ex, fmt: f, from: kg, to: Math.min(down, Math.max(kg - step, 0)), reason: L('Très difficile ou séries ratées 2 séances de suite.'), feels };
    }
    return null;
  },
  history(ex, f) { return [...S.data.logs].sort((a, b) => a.id < b.id ? -1 : 1).flatMap(l => l.entries.filter(e => e.ex === ex && e.fmt === f).map(e => ({ date: l.date, e }))); },
  advices(day, week) {
    const out = [];
    for (const b of P.blocks(day, week)) { const f = P.fmt(b, day.upper, week); for (const x of b.ex) { const a = S.advise(x, f, S.history(x, f)); if (a) out.push(a); } }
    return out;
  },
  get progression() { return Rewards.compute(S.data.logs); },

  /* Sauvegarde : même format que l'export de l'app iPhone */
  exportJSON(parts = ['seances', 'pesees', 'programme', 'absences']) {
    const e = { v: 2 };
    if (parts.includes('seances')) e.logs = S.data.logs;
    if (parts.includes('pesees')) e.weights = S.data.weights.filter(w => w.source !== 'sante').map(({ id, date, kg }) => ({ id, date, kg }));
    if (parts.includes('programme')) { e.customEx = S.data.customEx; if (S.data.program) e.program = S.data.program; }
    if (parts.includes('absences')) e.absences = S.data.absences;
    return JSON.stringify(e);
  },
  clampKg(v) { v = typeof v === 'string' ? Number(v) : v; if (typeof v !== 'number') return null; return Number.isFinite(v) && v >= 0 && v <= 500 ? Math.round(v * 10) / 10 : null; },
  cleanCustom(m) {
    const out = {};
    for (const [k, v] of Object.entries(m ?? {}).slice(0, 200)) { const n = cleanText(v, 40); if (P.validId(k) && k.startsWith('c_') && n) out[k] = n; }
    return out;
  },
  cleanLog(l) {
    if (!l || !D.validDate(l.date) || !DEFAULT_DAYS.some(d => d.id === l.day) || !['A', 'B'].includes(l.week) || !Array.isArray(l.entries)) return null;
    const entries = l.entries.slice(0, 60).map(e => {
      if (!e || !P.known(e.ex) || !FMTS.has(e.fmt)) return null;
      const kg = S.clampKg(e.kg); if (kg == null) return null;
      const res = RESULTS.has(e.res) ? e.res : null;
      const o = { ex: e.ex, fmt: e.fmt, kg, ok: res ? res === 'ok' : e.ok === true };
      if (Number.isInteger(e.step) && e.step >= 0 && e.step <= 30) o.step = e.step;
      if (res) o.res = res;
      if (Array.isArray(e.last)) o.last = e.last.slice(0, 4).map(n => Math.min(Math.max(Number.isFinite(n) ? Math.trunc(n) : 0, 0), 10));
      const why = cleanText(e.why, 40); if (why) o.why = why;
      if (Number.isInteger(e.feel) && e.feel >= 0 && e.feel <= 4) o.feel = e.feel;
      for (const b of ['fast', 'decl', 'extra', 'late']) if (e[b] === true) o[b] = true;
      if (Number.isFinite(e.kg0)) o.kg0 = S.clampKg(e.kg0) ?? undefined;
      return o;
    }).filter(Boolean);
    const id = typeof l.id === 'string' && /^\d{4}-\d{2}-\d{2}-[a-z]+(-\d+)?$/.test(l.id) && l.id.startsWith(l.date + '-' + l.day) ? l.id : l.date + '-' + l.day;
    const out = { id, date: l.date, day: l.day, week: l.week, entries };
    for (const k of ['start', 'end', 'active']) if (Number.isFinite(l[k])) out[k] = l[k];
    if (Number.isInteger(l.xpCap) && l.xpCap >= 0) out.xpCap = l.xpCap;
    if (Array.isArray(l.order)) out.order = l.order.filter(n => Number.isInteger(n) && n >= 0 && n <= 30).slice(0, 30);
    if (l.auto === true) out.auto = true;
    return out;
  },
  cleanWeight(w) { const kg = typeof w?.kg === 'number' ? w.kg : NaN; return w && D.validDate(w.date) && Number.isFinite(kg) && kg > 20 && kg < 300 ? { id: w.date, date: w.date, kg: Math.round(kg * 10) / 10 } : null; },
  cleanBlock(b) {
    if (!b || !['k37', 'heavy', 'classic'].includes(b.kind)) return null;
    const ex = (Array.isArray(b.ex) ? b.ex : []).filter(x => P.validId(x) && P.known(x)).slice(0, 2);
    const num = (v, a, z, d) => Number.isInteger(v) ? Math.min(Math.max(v, a), z) : d;
    return { id: typeof b.id === 'string' ? b.id.slice(0, 60) : uid(), kind: b.kind, ex, sets: num(b.sets, 1, 10, 3), reps: typeof b.reps === 'string' || typeof b.reps === 'number' ? String(b.reps).slice(0, 10) : '12',
      rest: num(b.rest, 10, 600, 60), sw: num(b.sw, 5, 120, 15), week: b.week === 'A' || b.week === 'B' ? b.week : null, only: D.validDate(b.only) ? b.only : null };
  },
  /** Importe un export de l'app (ou de la version web). Renvoie le nombre de séances, ou null si le fichier est illisible. */
  importJSON(s) {
    if (typeof s !== 'string' || s.length > 2_000_000) return null;
    let e; try { e = JSON.parse(s); } catch { return null; }
    if (!e || typeof e !== 'object') return null;
    if (e.customEx) { for (const [k, v] of Object.entries(S.cleanCustom(e.customEx))) if (Object.keys(S.data.customEx).length < 200) S.data.customEx[k] = v; S.applyProgram(); }
    const logs = (Array.isArray(e.logs) ? e.logs : []).slice(0, 5000).map(S.cleanLog).filter(Boolean);
    const weights = (Array.isArray(e.weights) ? e.weights : []).slice(0, 5000).map(S.cleanWeight).filter(Boolean);
    for (const l of logs) { S.data.logs = S.data.logs.filter(x => x.id !== l.id); S.data.logs.push(l); }
    for (const w of weights) { S.data.weights = S.data.weights.filter(x => x.id !== w.id); S.data.weights.push(w); }
    for (const a of (Array.isArray(e.absences) ? e.absences : []).slice(0, 500))
      if (a && D.validDate(a.start) && D.validDate(a.end) && a.start <= a.end && ['vacances', 'blessure'].includes(a.kind)) {
        const id = typeof a.id === 'string' ? a.id.slice(0, 60) : uid();
        S.data.absences = S.data.absences.filter(x => x.id !== id); S.data.absences.push({ id, start: a.start, end: a.end, kind: a.kind });
      }
    S.data.absences.sort((x, y) => x.start < y.start ? -1 : 1);
    if (Array.isArray(e.program) && e.program.length === DEFAULT_DAYS.length && e.program.every(d => d && DEFAULT_DAYS.some(x => x.id === d.id) && Array.isArray(d.plan) && d.plan.length <= 20)) {
      const p = e.program.map(d => { const def = DEFAULT_DAYS.find(x => x.id === d.id); return { ...def, plan: d.plan.map(S.cleanBlock).filter(Boolean) }; });
      if (e.program.every(d => d.plan.every(b => b && (b.ex == null || (Array.isArray(b.ex) && b.ex.every(x => P.known(x))))))) { S.data.program = p; S.applyProgram(); }
    }
    S.save('all');
    return logs.length;
  },
  reset(parts) {
    if (parts.includes('seances')) { S.data.logs = []; S.data.ramps = {}; S.data.summary = null; S.data.seenLevel = 0; S.data.cycleWeek = null; }
    if (parts.includes('enCours')) S.data.drafts = {};
    if (parts.includes('pesees')) S.data.weights = [];
    if (parts.includes('programme')) { S.data.program = null; S.data.customEx = {}; S.data.flip = false; S.applyProgram(); }
    if (parts.includes('absences')) S.data.absences = [];
    if (parts.includes('profil')) { S.data.profile = { name: '', sex: 'h' }; S.data.skin = 'acier'; }
    S.save('reset');
  }
};

/* ---------- Récompenses ---------- */
const Rewards = {
  stepXP: 20, perfectStepXP: 20, recordXP: 30, fullWeekXP: 100, maxPaidPer24h: 2, maxPaidSteps: 8,
  cost: n => 100 + 18 * (n - 1),
  xpAt(n) { let s = 0; for (let i = 1; i < n; i++) s += Rewards.cost(i); return s; },
  stepXPFor(results) {
    if (!results.length || !results.some(r => r !== 'skip')) return 0;
    return Rewards.stepXP + (results.every(r => r === 'ok') ? Rewards.perfectStepXP : 0);
  },
  compute(logs, nowDate = new Date()) {
    const p = { xp: 0, level: 1, levelStart: 0, levelEnd: 100, records: 0, perfect: 0, weeksStreak: 0, sessions: 0, perLog: {} };
    const best = {}, weeks = {}, paid = [];
    const when = l => l.start ?? D.fromJS(D.date(l.date));
    const sorted = [...logs].sort((a, b) => (when(a) - when(b)) || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
    for (const l of sorted) {
      p.sessions++;
      let lx = 0;
      const tt = when(l);
      if (paid.filter(x => tt - x < 86400).length < Rewards.maxPaidPer24h) {
        const byStep = new Map(), declared = new Set();
        l.entries.forEach((e, i) => {
          if (e.fast === true || e.extra === true) return;
          const k = e.step ?? 1000 + i;
          if (!byStep.has(k)) byStep.set(k, []);
          byStep.get(k).push(S.result(e));
          if (e.decl === true) declared.add(k);
        });
        const order = l.order ?? [];
        const rank = k => { const i = order.indexOf(k); return i >= 0 ? i : 10000 + k; };
        const ranked = [...byStep.keys()].sort((a, b) => rank(a) - rank(b));
        for (const k of ranked.slice(0, Rewards.maxPaidSteps)) {
          const r = byStep.get(k);
          lx += declared.has(k) ? (r.some(x => x !== 'skip') ? Rewards.stepXP : 0) : Rewards.stepXPFor(r);
        }
        if (byStep.size) paid.push(tt);
      }
      const planned = l.entries.filter(e => e.extra !== true);
      if (planned.length && planned.every(e => S.result(e) === 'ok' && e.decl !== true)) p.perfect++;
      for (const e of l.entries) {
        if (S.result(e) !== 'ok' || e.fast === true || e.decl === true) continue;
        const k = e.ex + '|' + e.fmt, rk = S.recordKg(e);
        if (e.extra !== true && e.late !== true && best[k] !== undefined && rk > best[k]) { lx += Rewards.recordXP; p.records++; }
        best[k] = Math.max(best[k] ?? 0, rk);
      }
      if (l.xpCap != null) lx = Math.min(lx, l.xpCap);
      p.perLog[l.id] = lx;
      p.xp += lx;
      const w = D.isoWeek(D.date(l.date)).key;
      weeks[w] = (weeks[w] ?? 0) + 1;
    }
    p.xp += Object.values(weeks).filter(n => n >= 4).length * Rewards.fullWeekXP;
    let streak = 0; const day = new Date(nowDate);
    for (let i = 0; i < 260; i++) {
      if (weeks[D.isoWeek(day).key] !== undefined) streak++; else if (i > 0) break;
      day.setDate(day.getDate() - 7);
    }
    p.weeksStreak = streak;
    let lv = 1; while (lv < 100 && p.xp >= Rewards.xpAt(lv + 1)) lv++;
    p.level = lv; p.levelStart = Rewards.xpAt(lv); p.levelEnd = Rewards.xpAt(lv + 1);
    p.rank = Ranks.forLevel(lv);
    p.levelProgress = (p.xp - p.levelStart) / Math.max(p.levelEnd - p.levelStart, 1);
    return p;
  }
};
const Ranks = {
  list: [
    [1, 'Recrue', 1, 3, 'Double biceps de bébé', '#8E8A84', '#55514C'], [2, 'Apprenti', 4, 6, 'Premier biceps', '#9C7A5B', '#5A4230'],
    [3, 'Régulier', 7, 9, 'Relâché de face', '#C07A3A', '#6E4220'], [4, 'Solide', 10, 14, 'Écarté des dorsaux', '#E4E8EC', '#7D8790'],
    [5, 'Costaud', 15, 19, 'Poitrine de profil', '#4FC39A', '#1C7556'], [6, 'Athlète', 20, 29, 'Triceps de profil', '#4D8DF0', '#1A3C96'],
    [7, 'Élite', 30, 39, 'Abdos et cuisse', '#B46BF5', '#5420A6'], [8, 'Champion', 40, 59, 'Most muscular', '#FFD54A', '#A86F00'],
    [9, 'Légende', 60, 79, 'Double biceps de dos', '#FF4D6D', '#940C2A'], [10, 'Titan', 80, 100, 'Double biceps du champion', '#FFC400', '#FF1E00']
  ].map(([id, name, from, to, pose, c1, c2]) => ({ id, name, from, to, pose, c1, c2 })),
  forLevel(l) { return [...Ranks.list].reverse().find(r => r.from <= l)?.id ?? 1; },
  get(id) { return Ranks.list[Math.min(Math.max(id, 1), Ranks.list.length) - 1]; }
};
const Skins = [
  ['acier', 'Acier', 'Commun', null], ['bois', 'Bois', 'Commun', ['level', 3]], ['chrome', 'Chrome', 'Rare', ['level', 5]],
  ['framboise', 'Framboise', 'Rare', ['weeks', 4]], ['titane', 'Titane', 'Épique', ['level', 10]], ['neon', 'Néon', 'Épique', ['records', 10]],
  ['marbre', 'Marbre', 'Épique', ['perfect', 20]], ['or', 'Or 24 carats', 'Légendaire', ['levelRecords', 15, 3]],
  ['volcan', 'Volcan', 'Légendaire', ['weeks', 26]], ['aurore', 'Aurore', 'Mythique', ['weeks', 52]]
].map(([id, name, rarity, need]) => ({ id, name, rarity, need }));
function skinProgress(s, p) {
  if (!s.need) return [];
  const [k, a, b] = s.need;
  if (k === 'level') return [[L('Niveau'), p.level, a]];
  if (k === 'records') return [[L('Records personnels'), p.records, a]];
  if (k === 'perfect') return [[L('Séances parfaites'), p.perfect, a]];
  if (k === 'weeks') return [[L("Semaines d'affilée"), p.weeksStreak, a]];
  return [[L('Niveau'), p.level, a], [L('Records personnels'), p.records, b]];
}

G.Core = { cleanText, glyphs, I18N, t, L, D, nf, mmss, hms, uid, NAMES, DEFAULTS, UNI, BIG, BODYWEIGHT, GROUPS, DEFAULT_DAYS, PORTIONS, FAMILY, AMAP,
  muscles, families, volume, PORTION_NAMES, P, S, Rewards, Ranks, Skins, skinProgress, emptyData, OPEN_WINDOW };
})(typeof window !== 'undefined' ? window : globalThis);
