// Captures de l'ecran d'ouverture (web/index.html), lot ECRAN-CHARGEMENT-1216
// (directeur, 16/12/2026). La page est servie telle quelle depuis web/, sans
// construire Flutter ; les fichiers de Flutter sont simules par Playwright
// (main.dart.js qui n'arrive jamais : l'etat normal, puis « conseil » : le
// premier conseil de Praxis apres la phrase de l'etat ; « lent » : la derniere
// activite reculee de 40 s ; « echec » : window.__ouverture.echouer).
//
// Usage, depuis la racine du depot :
//   node tool/captures_ecran_chargement.mjs <avant|apres>
// Ecrit dans docs/current/captures/E2E/ECRAN-CHARGEMENT-1216/<avant|apres>/.

import { createRequire } from 'node:module';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const racine = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const web = path.join(racine, 'web');
const dossier = process.argv[2] || 'apres';
const sortie = path.join(racine, 'docs/current/captures/E2E/ECRAN-CHARGEMENT-1216', dossier);
fs.mkdirSync(sortie, { recursive: true });

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.json': 'application/json',
  '.png': 'image/png', '.svg': 'image/svg+xml',
};

function servir() {
  const serveur = http.createServer((req, res) => {
    let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    if (p.endsWith('/')) p += 'index.html';
    const f = path.join(web, path.normalize(p));
    if (!f.startsWith(web) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) {
      res.writeHead(404); res.end(); return;
    }
    res.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' });
    fs.createReadStream(f).pipe(res);
  });
  return new Promise((ok) => serveur.listen(0, '127.0.0.1', () => ok(serveur)));
}

const attendre = (ms) => new Promise((ok) => setTimeout(ok, ms));
const jamais = () => {};

const TAILLES = [
  { nom: '390x844', w: 390, h: 844, echelle: 2 },
  { nom: '1440x900', w: 1440, h: 900, echelle: 1 },
  { nom: '1280x800', w: 1280, h: 800, echelle: 1 },
];

async function ouvrir(navigateur, base, t, langue, retour = false) {
  const contexte = await navigateur.newContext({
    viewport: { width: t.w, height: t.h },
    deviceScaleFactor: t.echelle,
    colorScheme: 'light',
    locale: langue === 'ar' ? 'ar' : langue === 'en' ? 'en-US' : 'fr-FR',
  });
  const page = await contexte.newPage();
  // « retour » : la meme version deja gardee (etat `meme`, le cas le plus
  // courant) ; la phrase de l'etat est alors deja celle du HTML.
  if (retour) await page.addInitScript(() => { window.localStorage.setItem('rewayah.ouverture.version', 'deja-vue'); });
  await page.route('**/main.dart.js', jamais);
  await page.route('**/flutter_bootstrap.js', jamais);
  await page.route('**/canvaskit/**', jamais);
  await page.route('**/challenges.cloudflare.com/**', (r) => r.abort());
  await page.goto(base + '/index.html', { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#ouverture.place');
  await page.addStyleTag({ content: '#ouverture .ouverture-barre span { animation: none !important; transition: none !important; }' });
  await attendre(700);
  return { contexte, page };
}

async function main() {
  const serveur = await servir();
  const base = 'http://127.0.0.1:' + serveur.address().port;
  const navigateur = await chromium.launch();
  const ecrites = [];
  for (const t of TAILLES) {
    for (const langue of ['fr', 'ar']) {
      if (langue === 'ar' && t.nom === '1280x800') continue;
      const suffixe = langue === 'fr' ? '' : '-arabe';
      for (const etat of (dossier === 'avant' ? ['normal', 'lent', 'echec'] : ['normal', 'conseil', 'retour-conseil', 'lent', 'echec'])) {
        const { contexte, page } = await ouvrir(navigateur, base, t, langue, etat === 'retour-conseil');
        if (etat === 'conseil') {
          // La phrase de l'etat (un tour, 2,5 s), puis le premier conseil.
          await page.waitForFunction(() => document.getElementById('ouverture-phrase').textContent.indexOf('…') < 0, null, { timeout: 6000 });
          await attendre(400);
        } else if (etat === 'retour-conseil') {
          // Etat `meme` : la phrase de l'etat (« Ouverture de l'application »),
          // puis le premier conseil ; la barre ne doit pas remonter.
          await page.waitForFunction(() => document.getElementById('ouverture').getAttribute('data-etat') === 'meme', null, { timeout: 6000 });
          await attendre(3200);
        } else if (etat === 'lent') {
          await page.evaluate(() => { window.__ouverture.derniereActivite -= 40000; });
          await page.waitForSelector('#ouverture.lent');
          await attendre(700);
        } else if (etat === 'echec') {
          await page.evaluate(() => window.__ouverture.echouer('fichier'));
          await page.waitForSelector('#ouverture.echec');
          await attendre(700);
        }
        const nom = `ouverture-${etat}-${t.nom}${suffixe}.png`;
        await page.screenshot({ path: path.join(sortie, nom) });
        ecrites.push(nom);
        await contexte.close();
      }
    }
  }
  await navigateur.close();
  serveur.close();
  console.log(ecrites.join('\n'));
}

main().catch((e) => { console.error(e); process.exit(1); });
