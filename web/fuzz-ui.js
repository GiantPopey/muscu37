// Saisies hostiles dans le navigateur (node web/fuzz-ui.js) : on tape des pièges dans les vrais champs
// (prénom, nouvel exercice, répétitions, import) puis on parcourt les écrans.
// Échec si un piège s'exécute (injection de code), si la page lève une erreur ou si un champ n'a pas pu être atteint.
// FUZZ_UI_RUNS règle le nombre de textes aléatoires ajoutés aux pièges connus (8 par défaut : moins d'une minute).
const { chromium } = require('playwright');
const fc = require('fast-check');
const http = require('http'), fs = require('fs'), path = require('path');

const ROOT = __dirname;
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml', '.mp3': 'audio/mpeg', '.m4a': 'audio/mp4', '.wav': 'audio/wav' };
const server = http.createServer((q, r) => {
  const f = path.join(ROOT, decodeURIComponent(new URL(q.url, 'http://x').pathname));
  if (!f.startsWith(ROOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(f === ROOT + '/' ? 302 : 404, { Location: '/index.html' }); return r.end(); }
  r.writeHead(200, { 'Content-Type': TYPES[path.extname(f)] ?? 'application/octet-stream' }); fs.createReadStream(f).pipe(r);
});

const PIEGES = ['"><img src=x onerror=__pwn()>', "'><b onclick=__pwn()>", '<img src=x onerror=__pwn()>', '"><svg onload=__pwn()>', "' onmouseover='__pwn()' x='", '</textarea><script>__pwn()</script>',
  '${__pwn()}', 'javascript:__pwn()', '<a href="javascript:__pwn()">x</a>', '%@ %lld %n %s %%', '\u202Egnp.exe', '👨‍👩‍👧‍👦🏋🏽‍♀️🇧🇪',
  'Z̴̡̛͓a̷l̸g̵o', 'مرحبا 日本語', '\u0000\n\t', '__proto__', 'A'.repeat(500), '   '];
const runs = Number(process.env.FUZZ_UI_RUNS) || 8;
const tirage = () => fc.sample(fc.string({ unit: 'grapheme', minLength: 1, maxLength: 50 }), { numRuns: runs, seed: Number(process.env.FUZZ_SEED) || 37 });

(async () => {
  const alea = await tirage();
  await new Promise(ok => server.listen(0, '127.0.0.1', ok));
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  const browser = await chromium.launch(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {});
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  const erreurs = [], atteints = { prenom: 0, exercice: 0, reps: 0, import: 0, ecrans: 0 };
  await page.exposeFunction('__signal', s => erreurs.push('INJECTION exécutée : ' + s));
  await page.addInitScript(() => { window.__pwn = () => window.__signal(document.activeElement?.outerHTML?.slice(0, 80) ?? '?'); window.alert = window.__pwn; });
  page.on('pageerror', e => erreurs.push('Erreur JavaScript : ' + e.message));
  await page.goto(url);
  await page.waitForSelector('[data-act=profile]');

  const tap = async sel => { const el = page.locator(sel).first(); if (!(await el.count())) return false; await el.click({ timeout: 3000 }); return true; };
  const fermer = async () => { for (let i = 0; i < 3 && await tap('[data-act=sheet-close]'); i++) await page.waitForTimeout(50); };
  const saisir = async (sel, v) => { const el = page.locator(sel).first(); if (!(await el.count())) return false; await el.fill(v); await el.dispatchEvent('change'); return true; };

  for (const v of [...PIEGES, ...alea]) {
    try {
      // Prénom
      await tap('[data-act=profile]');
      if (await saisir('#pname', v)) atteints.prenom++;
      // Import d'une sauvegarde aux champs piégés
      if (await tap('[data-act=import]')) {
        const id = 'c_' + Math.random().toString(36).slice(2, 8);
        const json = JSON.stringify({ v: 2, customEx: { [id]: v }, logs: [{ id: 'x', date: '2026-12-07', day: 'lun', week: 'A', entries: [{ ex: id, fmt: 'cl', kg: 20, ok: false, res: 'skip', why: v }] }] });
        if (await saisir('#impTxt', json) && await tap('[data-act=do-import]')) atteints.import++;
      }
      await fermer();
      // Nouvel exercice et répétitions, depuis le programme
      await tap('[data-tab="0"]');
      if (await tap('[data-act=program]')) {
        if (await tap('[data-chx="0|0"]') && await saisir('#newex', v)) { await tap('[data-act=addex]'); atteints.exercice++; }
        for (const sel of ['[data-num$="|reps"]', '[data-num$="|sets"]']) if (await saisir(sel, v)) atteints.reps++;
        await fermer();
      }
      // Parcours des écrans
      for (const tab of ['0', '1', '2']) { await tap(`[data-tab="${tab}"]`); await page.waitForTimeout(30); }
      await tap('[data-tab="0"]'); await tap('[data-act=muscles]'); await fermer();
      await tap('[data-act=profile]'); await tap('[data-act=export]'); await fermer();
      atteints.ecrans++;
      const injecte = await page.evaluate(() => [...document.querySelectorAll('*')].flatMap(el => [...el.attributes]
        .filter(a => /^on/i.test(a.name) || /^\s*javascript:/i.test(a.value)).map(a => `<${el.tagName.toLowerCase()} ${a.name}="${a.value.slice(0, 30)}">`)));
      if (injecte.length) erreurs.push('Balise injectée dans la page : ' + injecte.join(' '));
    } catch (e) { erreurs.push(`Piège ${JSON.stringify(v).slice(0, 40)} : ${e.message.split('\n')[0]}`); await fermer().catch(() => {}); }
  }
  const html = await page.content();
  if (/data-pwn|<script>__pwn/.test(html)) erreurs.push('Balise injectée présente dans la page');
  for (const [k, n] of Object.entries(atteints)) if (!n) erreurs.push(`Champ ou écran jamais atteint : ${k}`);
  await browser.close(); server.close();
  console.log(`${PIEGES.length + alea.length} textes piégés tapés · atteints : ${JSON.stringify(atteints)}`);
  if (erreurs.length) { console.error([...new Set(erreurs)].slice(0, 15).join('\n')); process.exit(1); }
  console.log('ok  aucune injection, aucune erreur');
})().catch(e => { console.error(e); process.exit(1); });
