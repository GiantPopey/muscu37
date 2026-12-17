// Tests de la logique web (node web/tests.js) : mêmes règles que les tests Swift de l'app.
require('./core.js');
const Core = globalThis.Core;
const { P, S, D, Rewards, DEFAULT_DAYS, muscles, emptyData, t, I18N } = globalThis.Core;
const assert = require('assert');
let n = 0;
const test = (name, f) => { S.data = emptyData(); S.applyProgram(); S.onSave = null; f(); n++; console.log('ok  ' + name); };

test('format Force selon la semaine', () => {
  const b = { kind: 'heavy' };
  assert.equal(P.fmt(b, true, 'A'), '4×5'); assert.equal(P.fmt(b, false, 'A'), '4×8');
  assert.equal(P.fmt(b, true, 'B'), '4×8'); assert.equal(P.fmt(b, false, 'B'), '4×5');
});
test('étapes 3/7 superset : 4 cycles de 5 séries, 3 changements de poste', () => {
  const s = P.steps(DEFAULT_DAYS[0].plan[1], '37');
  assert.equal(s.filter(x => x.work).length, 20);
  assert.equal(s.filter(x => x.label === 'Change de poste').length, 3);
  assert.equal(s.filter(x => !x.work && x.secs === 15).length, 16);
});
test('étapes 3/7 seul avec unilatéral : gauche et droite, 2:30 entre les cycles', () => {
  const s = P.steps({ kind: 'k37', ex: ['poulFess'], sets: 3, reps: '12', rest: 60, sw: 15 }, '37');
  assert.equal(s.filter(x => x.work).length, 20);
  assert.ok(s.some(x => x.secs === 150));
});
test('Force en superset : repos 90 s, 4 séries', () => {
  const s = P.steps(DEFAULT_DAYS[0].plan[0], '4×5');
  assert.equal(s.filter(x => x.work).length, 8);
  assert.ok(s[0].label.includes('5 rép.'));
});
test('semaine B : hip thrust absent, poulie fessiers présente', () => {
  const d = DEFAULT_DAYS[3];
  assert.ok(!P.blocks(d, 'B', '2026-01-01').some(b => b.ex.includes('hipThrust')));
  assert.ok(P.blocks(d, 'B', '2026-01-01').some(b => b.ex.includes('poulFess')));
});
test('prochaine séance dans l’ordre du programme', () => {
  assert.equal(S.nextDayId(), 'lun');
  S.data.logs.push({ id: '2026-12-01-lun', date: '2026-12-01', day: 'lun', week: 'A', entries: [{ ex: 'devInc', fmt: '4×5', kg: 20, ok: true, res: 'ok', step: 0 }] });
  assert.equal(S.nextDayId(), 'mar');
});
test('XP : étape réussie 40, en partie 20, sautée 0 ; record +30 ; 2 séances payées par 24 h', () => {
  const e = (ex, kg, res, step) => ({ ex, fmt: '37', kg, ok: res === 'ok', res, step });
  const logs = [
    { id: '2026-12-01-lun', date: '2026-12-01', day: 'lun', week: 'A', start: 100, entries: [e('devMach', 40, 'ok', 1), e('rowing', 25, 'ok', 1), e('biceps', 20, 'part', 2)] },
    { id: '2026-12-03-lun', date: '2026-12-03', day: 'lun', week: 'A', start: 200000, entries: [e('devMach', 42.5, 'ok', 1), e('rowing', 25, 'ok', 1)] }
  ];
  const p = Rewards.compute(logs);
  assert.equal(p.perLog['2026-12-01-lun'], 60);
  assert.equal(p.perLog['2026-12-03-lun'], 70);
  assert.equal(p.records, 1);
  const third = { id: '2026-12-03-mar', date: '2026-12-03', day: 'mar', week: 'A', start: 200100, entries: [e('legExt', 50, 'ok', 1)] };
  const fourth = { id: '2026-12-03-jeu', date: '2026-12-03', day: 'jeu', week: 'A', start: 200200, entries: [e('biceps', 20, 'ok', 2)] };
  const q = Rewards.compute([...logs, third, fourth]);
  assert.equal(q.perLog['2026-12-03-jeu'], 0, '3e séance en 24 h : pas d’XP d’étape');
});
test('XP plafonnée par séance enregistrée', () => {
  const l = { id: 'x', date: '2026-12-01', day: 'lun', week: 'A', xpCap: 10, entries: [{ ex: 'devMach', fmt: '37', kg: 40, ok: true, res: 'ok', step: 1 }] };
  assert.equal(Rewards.compute([l]).perLog.x, 10);
});
test('niveaux : 100 XP pour le niveau 2, puis +18', () => {
  assert.equal(Rewards.xpAt(2), 100); assert.equal(Rewards.xpAt(3), 218);
});
test('conseil de charge : trop facile → +2,5 kg ; 2 fois très difficile → baisse', () => {
  const h = [{ date: '2026-12-01', e: { ex: 'biceps', fmt: '37', kg: 20, ok: true, res: 'ok', feel: 0 } }];
  assert.equal(S.advise('biceps', '37', h).to, 22.5);
  const h2 = [{ date: '2026-12-01', e: { ex: 'squat', fmt: '4×5', kg: 100, ok: false, res: 'part', feel: 3 } },
    { date: '2026-12-08', e: { ex: 'squat', fmt: '4×5', kg: 100, ok: true, res: 'ok', feel: 4 } }];
  assert.equal(S.advise('squat', '4×5', h2).to, 90);
});
test('brouillon → séance enregistrée, semaine suivante après Bas B', () => {
  S.data.cycleWeek = 'A';
  const sam = P.day('sam');
  const d = S.draft('sam', 'A');
  d.started = D.now() - 3000; d.res['rdl|4×8'] = { state: 'ok', feel: 2 }; d.kg['rdl|4×8'] = 80;
  S.setDraft(d, 'sam', 'A');
  const log = S.finishSession(sam, 'A');
  assert.equal(log.entries[0].kg, 80);
  assert.equal(log.entries[0].fast, true, 'cochée sans coach : trop vite');
  assert.equal(S.week, 'B');
  assert.equal(S.last('rdl', '4×8').entry.kg, 80);
});
test('séance faite sur le coach (chronos) : pas « trop vite »', () => {
  const d = S.draft('lun', 'A'), now = D.now();
  d.started = now - 2000;
  d.times.push({ b: 4, x: 'poulAbdos', l: 'Série 1/3', w: true, warm: false, s: now - 1900, e: now - 1000 });
  d.res['poulAbdos|cl'] = { state: 'ok' }; d.res['releves|cl'] = { state: 'ok' };
  S.setDraft(d, 'lun', 'A');
  const log = S.finishSession(P.day('lun'), 'A');
  assert.ok(!log.entries.some(e => e.fast));
});
test('import d’un export de l’app iPhone (dates en secondes depuis 2001)', () => {
  const exp = JSON.stringify({ v: 2, logs: [{ id: '2026-12-10-mar', date: '2026-12-10', day: 'mar', week: 'B', start: 787000000.5, end: 787003600,
    entries: [{ ex: 'squat', fmt: '4×5', kg: 70, ok: true, res: 'ok', step: 0, feel: 2 }, { ex: 'inconnu', fmt: '37', kg: 1, ok: true }] }],
    weights: [{ id: '2026-12-10', date: '2026-12-10', kg: 95.42 }, { id: 'x', date: 'nope', kg: 3 }],
    absences: [{ id: 'A1', start: '2026-12-20', end: '2026-12-27', kind: 'vacances' }] });
  assert.equal(S.importJSON(exp), 1);
  assert.equal(S.data.logs[0].entries.length, 1);
  assert.equal(S.data.weights[0].kg, 95.4);
  assert.equal(S.data.weights.length, 1);
  assert.equal(S.absence('2026-12-24').kind, 'vacances');
  assert.equal(S.importJSON('{pas du json'), null);
  const back = JSON.parse(S.exportJSON());
  assert.equal(back.logs[0].start, 787000000.5);
});
test('pas de séance prévue pendant une absence', () => {
  const tomorrow = D.addDays(D.today(), 1);
  S.saveAbsence({ id: 'a', start: D.today(), end: D.addDays(D.today(), 30), kind: 'blessure' });
  assert.equal(S.plannedDay(tomorrow), null);
});
test('muscles du jour : principal puis soutien sans doublon', () => {
  const m = muscles(['devInc', 'devMach']);
  assert.deepEqual(m.primary, ['pec_haut', 'pec_mil']);
  assert.ok(!m.support.includes('pec_haut'));
});
test('traductions avec format de l’app', () => {
  I18N.lang = 'en'; I18N.en = { 'Étape %lld · ': 'Step %lld · ', 'Réduction : %lld %%': 'Reduction: %lld%%' };
  assert.equal(t('Étape %lld · ', 3), 'Step 3 · ');
  assert.equal(t('Réduction : %lld %%', 10), 'Reduction: 10%');
  I18N.lang = 'fr';
  assert.equal(t('Réduction : %lld %%', 10), 'Réduction : 10 %');
});
test('volume fractionnel et programme qui couvre chaque muscle', () => {
  const { volume } = globalThis.Core;
  const v = Object.fromEntries(volume([{ id: 'x', plan: [{ kind: 'classic', ex: ['legCurl'], sets: 3 }, { kind: 'k37', ex: ['legExt'] }] }], 'A').map(l => [l.muscle, l]));
  assert.equal(v.ischios.sets, 3); assert.equal(v.mollets.sets, 1.5); assert.equal(v.quad.sets, 4);
  for (const w of ['A', 'B']) for (const l of volume(DEFAULT_DAYS, w)) assert.ok(l.primaryDays >= 1 || (l.muscle === 'peroniers' && l.sets > 0), l.muscle + ' semaine ' + w);
  const a = Object.fromEntries(volume(DEFAULT_DAYS, 'A').map(l => [l.muscle, l]));
  assert.equal(a.tibial.primaryDays, 2); assert.equal(a.pec_haut.primaryDays, 2);
});
test('import piégé : objets à la place de nombres, clés de prototype, émojis coupés', () => {
  const log = { id: 'x', date: '2026-12-07', day: 'lun', week: 'A', entries: [{ ex: 'squat', fmt: '4×5', kg: { toString: false }, ok: true }, { ex: '__proto__', fmt: '4×5', kg: 50, ok: true }, { ex: 'squat', fmt: '4×5', kg: 60, ok: true, last: [{ toString: false }], why: '\u202Eabc\u0000' }] };
  const prog = DEFAULT_DAYS.map(d => ({ id: d.id, plan: [{ kind: 'classic', ex: 'squat', reps: { toString: false } }] }));
  assert.equal(S.importJSON(JSON.stringify({ logs: [log], weights: [{ date: '2026-12-07', kg: { toString: false } }], program: prog, customEx: { c_1: '💪'.repeat(41), c_2: '\ud800x' } })), 1);
  const e = S.data.logs[0].entries; assert.equal(e.length, 1); assert.deepEqual(e[0].last, [0]); assert.equal(e[0].why, 'abc');
  assert.equal(S.data.weights.length, 0); assert.equal(P.known('constructor'), false);
  assert.equal(Core.glyphs(S.data.customEx.c_1).length, 40); assert.ok(S.data.customEx.c_2.isWellFormed());
});
console.log(n + ' tests réussis');
