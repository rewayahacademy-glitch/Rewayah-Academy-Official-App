// ECRAN-CHARGEMENT-LOGO (directeur, 16/12/2026 : « j'ai bien dit RIEN SUR LE
// LOGO, oui, rien ») : la vraie page web/index.html dans Chromium
// (Playwright), aux tailles 390x844, 360x640, 1024x600, 1280x800, 1440x900,
// en francais et en arabe, a la premiere ouverture (etat `premiere`) et au
// retour (etat `meme` : 'rewayah.ouverture.version' deja posee). A chaque
// cas, pendant 3,2 s (souffle, rebond, clignement compris), on mesure :
// - rien au-dessus du logo, rien dessus : le dessin de Praxis (chacun de ses
//   elements, lumiere comprise) et la boite de son SVG sont entierement sous
//   le logo, 64 points au moins ;
// - la barre sous Praxis, la phrase sous la barre ;
// - le logo et le pied dans l'ecran.
// Ecrit « TOUT VERT » quand tout tient ; sinon la liste des fautes, et sort
// en erreur. Lance par test/web/ouverture_logo_seul_test.dart.

import { createRequire } from 'node:module';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
let chromium;
try {
  ({ chromium } = require('playwright'));
} catch (e) {
  console.log('SANS PLAYWRIGHT');
  process.exit(0);
}

const racine = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const web = path.join(racine, 'web');

function servir() {
  const serveur = http.createServer((req, res) => {
    let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    if (p.endsWith('/')) p += 'index.html';
    const f = path.join(web, path.normalize(p));
    if (!f.startsWith(web) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) {
      res.writeHead(404); res.end(); return;
    }
    res.writeHead(200, { 'content-type': f.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' });
    fs.createReadStream(f).pipe(res);
  });
  return new Promise((ok) => serveur.listen(0, '127.0.0.1', () => ok(serveur)));
}

const TAILLES = [[390, 844], [360, 640], [1024, 600], [1280, 800], [1440, 900]];
const jamais = () => {};

function mesurer() {
  const r = (el) => { const b = el.getBoundingClientRect(); return { l: b.left, t: b.top, r: b.right, b: b.bottom }; };
  const logo = r(document.getElementById('ouverture-logo'));
  const svgs = Array.from(document.querySelectorAll('#ouverture .ouverture-praxis'))
    .filter((s) => getComputedStyle(s).display !== 'none');
  const svg = r(svgs[0]);
  let dessinHaut = Infinity;
  for (const el of svgs[0].querySelectorAll('*')) {
    if (el.closest('defs')) continue;
    const b = el.getBoundingClientRect();
    if (b.width === 0 && b.height === 0) continue;
    dessinHaut = Math.min(dessinHaut, b.top);
  }
  const barre = r(document.querySelector('#ouverture .ouverture-barre'));
  const phrase = r(document.getElementById('ouverture-phrase'));
  return {
    logo, svg, dessinHaut, barre, phrase, svgs: svgs.length,
    etat: document.getElementById('ouverture').getAttribute('data-etat'),
    h: window.innerHeight, w: window.innerWidth,
  };
}

async function main() {
  const serveur = await servir();
  const base = 'http://127.0.0.1:' + serveur.address().port;
  const navigateur = await chromium.launch();
  const fautes = [];
  let cas = 0;
  for (const [w, h] of TAILLES) {
    for (const langue of ['fr', 'ar']) {
      for (const etat of ['premiere', 'meme']) {
        const contexte = await navigateur.newContext({
          viewport: { width: w, height: h },
          locale: langue === 'ar' ? 'ar' : 'fr-FR',
        });
        const page = await contexte.newPage();
        if (etat === 'meme') {
          await page.addInitScript(() => { window.localStorage.setItem('rewayah.ouverture.version', 'deja-vue'); });
        }
        await page.route('**/main.dart.js', jamais);
        await page.route('**/flutter_bootstrap.js', jamais);
        await page.route('**/canvaskit/**', jamais);
        await page.route('**/challenges.cloudflare.com/**', (rt) => rt.abort());
        await page.goto(base + '/index.html', { waitUntil: 'domcontentloaded' });
        await page.waitForSelector('#ouverture.place');
        const nom = `${w}x${h} ${langue} ${etat}`;
        const vu = await page.evaluate(() => document.getElementById('ouverture').getAttribute('data-etat'));
        if (vu !== etat) fautes.push(`${nom} : etat ${vu}`);
        for (let i = 0; i < 16; i++) {
          const m = await page.evaluate(mesurer);
          const ecart = Math.min(m.svg.t, m.dessinHaut) - m.logo.b;
          if (m.svgs !== 1) fautes.push(`${nom} : ${m.svgs} Praxis visibles`);
          if (ecart < 64 - 0.5) fautes.push(`${nom} [${i}] : Praxis a ${ecart.toFixed(1)} du logo (64 au moins)`);
          if (m.logo.t < -0.5) fautes.push(`${nom} : logo hors de l'ecran (${m.logo.t})`);
          if (m.barre.t < m.svg.b + 24 - 0.5) fautes.push(`${nom} : barre a ${(m.barre.t - m.svg.b).toFixed(1)} sous Praxis`);
          if (m.phrase.t < m.barre.b - 0.5) fautes.push(`${nom} : phrase au-dessus de la barre`);
          if (m.phrase.b > m.h + 0.5) fautes.push(`${nom} : phrase hors de l'ecran`);
          await new Promise((ok) => setTimeout(ok, 200));
        }
        cas++;
        await contexte.close();
      }
    }
  }
  await navigateur.close();
  serveur.close();
  if (fautes.length) {
    console.log(fautes.slice(0, 40).join('\n'));
    process.exit(1);
  }
  console.log(`TOUT VERT (${cas} cas)`);
}

main().catch((e) => { console.error(e); process.exit(1); });
