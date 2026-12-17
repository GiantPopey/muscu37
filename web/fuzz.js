// Fuzzing de la logique web (node web/fuzz.js) : propriétés vérifiées sur des milliers d'entrées
// aléatoires ou piégées. FUZZ_RUNS règle le nombre d'essais (300 par défaut : quelques secondes).
const fc = require('fast-check');
require('./core.js');
const { S, emptyData, cleanText, glyphs, t } = globalThis.Core;
const runs = Number(process.env.FUZZ_RUNS) || 300;
const fresh = () => { S.data = emptyData(); S.applyProgram(); S.onSave = null; };
let n = 0;
const props = [];
const prop = (name, p) => props.push([name, p]);

const PIEGES = ['', ' ', '\u0000', '\n\t\r', '%@ %lld %n %s %%', '\\', '"', "'", '<script>alert(1)</script>', '<img src=x onerror=alert(1)>',
  '${7*7}', "'; DROP TABLE logs;--", '\u202Egnp.exe', '\u2066a\u2069', '\u200B\u200D\uFEFF', '👨‍👩‍👧‍👦', '🏋🏽‍♀️', '🇧🇪', 'e\u0301\u0301\u0301',
  'مرحبا', '日本語', 'Z̴̡̛͓a̷l̸g̵o', '\uD800', '\uDFFF', '\u{10FFFF}', 'A'.repeat(5000), '💪'.repeat(41), '__proto__', 'constructor', 'NaN', '1e309'];
const hostile = fc.array(fc.oneof(fc.constantFrom(...PIEGES), fc.string({ unit: 'binary' }), fc.string({ unit: 'grapheme' })), { minLength: 1, maxLength: 4 }).map(a => a.join(''));
const sain = (s, max) => typeof s === 'string' && glyphs(s).length <= max && s === s.trim() && s.isWellFormed()
  && !/[\u0000-\u001F\u202A-\u202E\u2066-\u2069]/.test(s);
const weird = fc.oneof(fc.jsonValue(), hostile, fc.constantFrom(NaN, Infinity, -0, 1e309, null, undefined, [], {}));

prop('un texte nettoyé est toujours propre (prénom 30, exercice 40)', fc.property(hostile, s => {
  sain(cleanText(s, 30), 30) || fail(s); sain(cleanText(s, 40), 40) || fail(s);
}));
prop('un nouvel exercice au nom piégé est refusé ou enregistré propre', fc.property(hostile, s => {
  fresh(); const id = S.addCustom(s);
  if (id) { const v = S.data.customEx[id]; if (!v || !sain(v, 40)) fail(s); }
}));
prop("l'import ne plante jamais, quel que soit le texte collé", fc.property(fc.oneof(hostile, fc.json(), fc.string()), s => {
  fresh(); const r = S.importJSON(s); if (!(r === null || Number.isInteger(r))) fail(s); invariants();
}));
prop("l'import d'une sauvegarde aux champs piégés garde des données saines", fc.property(
  fc.record({ name: hostile, why: hostile, kg: weird, w: weird, date: weird, day: weird, key: fc.oneof(fc.constant('c_1'), hostile), kind: weird, prog: weird }),
  x => {
    fresh();
    const e = { v: 2, customEx: { [x.key]: x.name, c_2: x.name },
      logs: [{ id: 'x', date: '2026-12-07', day: 'lun', week: 'A', entries: [{ ex: 'squat', fmt: '4×5', kg: x.kg, ok: true, res: 'skip', why: x.why }] },
             { id: x.why, date: x.date, day: x.day, week: 'A', entries: x.prog }],
      weights: [{ date: '2026-12-07', kg: x.w }], absences: [{ id: x.name, start: x.date, end: '2026-12-31', kind: x.kind }], program: x.prog };
    let txt; try { txt = JSON.stringify(e); } catch { return; }
    S.importJSON(txt); invariants();
  }));
prop('aller-retour export → import : les noms (émojis, accents, guillemets) sont conservés', fc.property(
  fc.array(fc.string({ unit: 'grapheme', minLength: 1, maxLength: 40 }), { minLength: 1, maxLength: 8 }), noms => {
    fresh(); const gardes = noms.map(x => S.addCustom(x)).filter(Boolean).map(id => S.data.customEx[id]);
    const json = S.exportJSON(); fresh(); S.importJSON(json);
    const apres = Object.values(S.data.customEx);
    if (gardes.some(g => !apres.includes(g))) fail(noms);
  }));
prop('les phrases traduites acceptent tout texte inséré', fc.property(hostile, s => { t('Séance en cours · %@', s); t('%lld séances importées.', s); }));

function invariants() {
  for (const [k, v] of Object.entries(S.data.customEx)) if (!k.startsWith('c_') || !v || !sain(v, 40)) fail({ k, v });
  for (const l of S.data.logs) for (const e of l.entries) { if (!(e.kg >= 0 && e.kg <= 500)) fail(e); if (e.why != null && !sain(e.why, 40)) fail(e); }
  for (const w of S.data.weights) if (!(w.kg > 20 && w.kg < 300)) fail(w);
  if (Object.getPrototypeOf(S.data.customEx) !== Object.prototype || {}.polluted !== undefined) fail('prototype modifié');
}
function fail(x) { throw new Error('Entrée fautive : ' + JSON.stringify(x)); }
(async () => {
  for (const [name, p] of props) { await fc.assert(p, { numRuns: runs, seed: Number(process.env.FUZZ_SEED) || undefined }); n++; console.log('ok  ' + name); }
  console.log(`${n} propriétés vérifiées (${runs} essais chacune)`);
})().catch(e => { console.error(e.message); process.exit(1); });
