// Captures de l'ouverture HTML (web/index.html), lot C6-CHARGEMENT.
//
// Refait les captures html-ouverture-*, comparaison-html-flutter-* et
// praxis-svg-html.png de docs/current/captures/E2E/C6-CHARGEMENT, sans
// construire Flutter : la page est servie telle quelle depuis web/, et les
// fichiers de Flutter sont simules par Playwright (main.dart.js recu tout de
// suite, ou jamais ; flutter_bootstrap.js jamais, ou absent).
//
// Usage, depuis la racine du depot :
//   node tool/captures_ouverture_html.mjs
// Prerequis : Playwright et Chromium (require('playwright')).
// Les comparaisons lisent flutter-demarrage-0ms-<taille>.png, que produit
// test/capture/c6_chargement_capture_test.dart (CAPTURE_DIR=...) : le refaire
// d'abord si la scene Flutter a change.

import { createRequire } from 'node:module';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const racine = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const web = path.join(racine, 'web');
const sortie = path.join(racine, 'docs/current/captures/E2E/C6-CHARGEMENT');

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.json': 'application/json',
  '.png': 'image/png', '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.wasm': 'application/wasm',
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
const jamais = () => {}; // une route qui ne repond jamais : le fichier « arrive encore »

// main : 'recu' (code recu, l'ouverture attend le moteur) ou 'attente' (rien n'arrive)
// bootstrap : 'jamais', 'absent' (404 : le script ne se charge pas) ou
// 'rejete' (le script se charge, le chargeur de Flutter refuse le demarrage)
async function ouvrir(navigateur, base, { w, h, theme, langue = 'fr', main = 'recu', bootstrap = 'jamais', miseAJour = false }) {
  const contexte = await navigateur.newContext({
    viewport: { width: w, height: h },
    colorScheme: theme === 'sombre' ? 'dark' : 'light',
    locale: langue === 'ar' ? 'ar' : langue === 'en' ? 'en-US' : 'fr-FR',
  });
  // Le demarrage qui suit « Mettre a jour » : la marque posee avant le
  // rechargement (lib/core/version/marque_mise_a_jour_web.dart).
  if (miseAJour) {
    await contexte.addInitScript(() => window.sessionStorage.setItem('rewayah.ouverture.miseAJour', '1'));
  }
  const page = await contexte.newPage();
  await page.route('**/main.dart.js', (route) => {
    if (main === 'attente') return jamais();
    return route.fulfill({ status: 200, contentType: 'text/javascript', body: 'void 0;\n', headers: { etag: '"capture"' } });
  });
  await page.route('**/flutter_bootstrap.js', (route) => {
    if (bootstrap === 'absent') return route.fulfill({ status: 404, body: '' });
    if (bootstrap !== 'rejete') return jamais();
    // Le vrai web/flutter_bootstrap.js, avec un chargeur de Flutter dont le
    // demarrage est refuse : son `.catch` appelle `__ouverture.echouer`.
    const corps = fs.readFileSync(path.join(web, 'flutter_bootstrap.js'), 'utf8')
      .replace('{{flutter_js}}', "window._flutter = { loader: { load: function () { return Promise.reject(new Error('demarrage refuse')); } } };")
      .replace('{{flutter_build_config}}', '');
    return route.fulfill({ status: 200, contentType: 'text/javascript', body: corps });
  });
  await page.route('**/canvaskit/**', jamais);
  await page.route('**/flutter.js', jamais);
  await page.goto(base + '/index.html', { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#ouverture.place');
  // La barre qui va et vient est figee a son depart : une capture stable.
  await page.addStyleTag({ content: '#ouverture .ouverture-barre span { animation: none !important; transition: none !important; }' });
  return { contexte, page };
}

async function etatRecu(page) {
  await page.waitForFunction(() => document.getElementById('ouverture').getAttribute('data-etat') === 'recue');
  await attendre(500);
}

// L'attente longue sans attendre 30 s : la derniere activite recule de 40 s,
// la veille (une fois par seconde) pose la classe « lent ».
async function etatLent(page) {
  await attendre(800);
  await page.evaluate(() => { window.__ouverture.derniereActivite -= 40000; });
  await page.waitForSelector('#ouverture.lent');
  await attendre(600);
}

async function echouer(page, cause) {
  await page.evaluate((c) => window.__ouverture.echouer(c), cause);
  await page.waitForSelector('#ouverture.echec');
  await attendre(600);
}

// La zone sure du bas d'un iPhone installe (34 points) : Chromium ne sait
// pas la simuler ; le pied prend le bord que lui donnerait env() (34 + 8).
async function zone34(page) {
  await page.addStyleTag({ content: '#ouverture .ouverture-pied { bottom: 42px !important; }' });
  await page.evaluate(() => { window.rewayahZoneSureBas = 34; window.__placerOuverture(); });
  await attendre(600);
}

const ecrites = [];
async function capturer(page, nom) {
  await page.screenshot({ path: path.join(sortie, nom + '.png') });
  ecrites.push(nom + '.png');
}

async function comparer(navigateur, nom, html, flutter) {
  const page = await navigateur.newPage();
  const a = 'data:image/png;base64,' + fs.readFileSync(path.join(sortie, html)).toString('base64');
  const b = 'data:image/png;base64,' + fs.readFileSync(path.join(sortie, flutter)).toString('base64');
  const donnees = await page.evaluate(async ([a, b]) => {
    const charger = (src) => new Promise((ok, ko) => { const i = new Image(); i.onload = () => ok(i); i.onerror = ko; i.src = src; });
    const [ia, ib] = await Promise.all([charger(a), charger(b)]);
    const w = ia.width, h = ia.height, ENTETE = 40, ECART = 16;
    if (ib.width !== w || ib.height !== h) throw new Error('tailles differentes');
    const lire = (img) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const x = c.getContext('2d'); x.drawImage(img, 0, 0); return x.getImageData(0, 0, w, h); };
    const da = lire(ia), db = lire(ib);
    const diff = new ImageData(w, h);
    let somme = 0;
    for (let i = 0; i < da.data.length; i += 4) {
      for (let k = 0; k < 3; k++) {
        const d = Math.abs(da.data[i + k] - db.data[i + k]);
        somme += d;
        diff.data[i + k] = Math.min(255, d * 4);
      }
      diff.data[i + 3] = 255;
    }
    const moyenne = somme / (w * h * 3);
    const c = document.createElement('canvas');
    c.width = 3 * w + 2 * ECART; c.height = h + ENTETE;
    const x = c.getContext('2d');
    x.fillStyle = '#FFFFFF'; x.fillRect(0, 0, c.width, c.height);
    x.drawImage(ia, 0, ENTETE);
    x.drawImage(ib, w + ECART, ENTETE);
    x.putImageData(diff, 2 * (w + ECART), ENTETE);
    x.fillStyle = '#000000'; x.font = '11px sans-serif'; x.textBaseline = 'middle';
    x.fillText('HTML (recue)', 8, 18);
    x.fillText('Flutter, premiere image', w + ECART + 8, 18);
    x.fillText('difference x4, moyenne ' + moyenne.toFixed(2) + ' / 255', 2 * (w + ECART) + 8, 18);
    return { png: c.toDataURL('image/png'), moyenne };
  }, [a, b]);
  fs.writeFileSync(path.join(sortie, nom + '.png'), Buffer.from(donnees.png.split(',')[1], 'base64'));
  ecrites.push(nom + '.png (moyenne ' + donnees.moyenne.toFixed(2) + ' / 255)');
  await page.close();
}

async function praxisSeul(navigateur, base) {
  const { contexte, page } = await ouvrir(navigateur, base, { w: 412, h: 915, theme: 'clair' });
  const svg = await page.evaluate(() => document.getElementById('ouverture-praxis').outerHTML);
  await contexte.close();
  const seul = await navigateur.newPage({ viewport: { width: 600, height: 587 } });
  await seul.setContent('<!DOCTYPE html><html><body style="margin:0;background:#E6DAFB">' +
    svg.replace('<svg ', '<svg style="display:block;width:600px;height:587px" ') + '</body></html>');
  await capturer(seul, 'praxis-svg-html');
  await seul.close();
}

const serveur = await servir();
const base = 'http://127.0.0.1:' + serveur.address().port;
const navigateur = await chromium.launch();
try {
  const TAILLES = [[390, 844], [412, 915], [1280, 800], [1440, 900]];
  // 1. L'ouverture, code recu (« Ouverture de l'application »), et sa
  //    comparaison avec la premiere image de la scene Flutter.
  for (const [w, h] of TAILLES) {
    const variantes = [['clair', 'fr'], ['sombre', 'fr']];
    variantes.push(['clair', 'ar'], ['sombre', 'ar']);
    if (w === 412) variantes.push(['clair', 'en']);
    for (const [theme, langue] of variantes) {
      const { contexte, page } = await ouvrir(navigateur, base, { w, h, theme, langue });
      await etatRecu(page);
      const suffixe = `${w}x${h}-${theme}` + (langue === 'ar' ? '-arabe' : langue === 'en' ? '-anglais' : '');
      await capturer(page, 'html-ouverture-' + suffixe);
      await contexte.close();
      if (langue === 'en') continue; // la scene Flutter n'est capturee qu'en fr et en ar
      await comparer(navigateur, 'comparaison-html-flutter-' + suffixe, 'html-ouverture-' + suffixe + '.png',
        `flutter-demarrage-0ms-${w}x${h}-${theme}` + (langue === 'ar' ? '-arabe' : '') + '.png');
    }
  }
  // 1 bis. Seconde reprise du pilote (04/12/2026) : l'ouverture qui suit
  //    « Mettre a jour » (« Mise a jour de l'application »), et sa
  //    comparaison avec la premiere image Flutter dans le meme etat.
  for (const [w, h] of [[390, 844], [1280, 800], [1440, 900]]) {
    for (const [theme, langue] of [['clair', 'fr'], ['sombre', 'fr'], ['clair', 'ar'], ['sombre', 'ar']]) {
      const { contexte, page } = await ouvrir(navigateur, base, { w, h, theme, langue, miseAJour: true });
      await etatRecu(page);
      const suffixe = `${w}x${h}-${theme}` + (langue === 'ar' ? '-arabe' : '');
      await capturer(page, 'html-ouverture-mise-a-jour-' + suffixe);
      await contexte.close();
      await comparer(navigateur, 'comparaison-html-flutter-mise-a-jour-' + suffixe,
        'html-ouverture-mise-a-jour-' + suffixe + '.png', 'flutter-demarrage-mise-a-jour-0ms-' + suffixe + '.png');
    }
  }
  // 2. L'attente longue (30 s sans rien recevoir) : une seule phrase,
  //    « Ouverture plus longue que d'habitude », hors ligne « Vous etes hors ligne ».
  for (const [w, h] of [[740, 360], [915, 412], [1280, 600]]) {
    for (const theme of ['clair', 'sombre']) {
      const { contexte, page } = await ouvrir(navigateur, base, { w, h, theme, main: 'attente' });
      await etatLent(page);
      await capturer(page, `html-ouverture-lent-${w}x${h}-${theme}`);
      await contexte.close();
    }
  }
  // Reprise du pilote du 04/12/2026 : l'attente longue et les echecs a 390,
  // 1280 et 1440, en clair, en sombre et en arabe ; l'attente longue en
  // ligne (« Ouverture plus longue que d'habitude ») et hors ligne
  // (« Vous etes hors ligne »), les echecs par cause : fichier en ligne,
  // fichier hors ligne, erreur du code.
  const REPRISE = [[390, 844], [1280, 800], [1440, 900]];
  const VARIANTES = [['clair', 'fr'], ['sombre', 'fr'], ['clair', 'ar'], ['sombre', 'ar']];
  for (const [w, h] of REPRISE) {
    for (const [theme, langue] of VARIANTES) {
      const suffixe = `${w}x${h}-${theme}` + (langue === 'ar' ? '-arabe' : '');
      for (const reseau of ['en-ligne', 'hors-ligne']) {
        const { contexte, page } = await ouvrir(navigateur, base, { w, h, theme, langue, main: 'attente' });
        if (reseau === 'hors-ligne') await contexte.setOffline(true);
        await etatLent(page);
        await capturer(page, `html-ouverture-lent-${suffixe}-${reseau}`);
        await contexte.close();
      }
      for (const [cause, horsLigne] of [['fichier', false], ['fichier', true], ['code', false]]) {
        const { contexte, page } = await ouvrir(navigateur, base, { w, h, theme, langue, main: horsLigne ? 'attente' : 'recu' });
        if (horsLigne) await contexte.setOffline(true);
        await echouer(page, cause);
        const nom = cause === 'code' ? 'code' : horsLigne ? 'fichier-hors-ligne' : 'fichier';
        await capturer(page, `html-ouverture-echec-${nom}-${suffixe}`);
        await contexte.close();
      }
    }
  }
  // 3. L'echec, une phrase vraie par cause.
  const echecs = [
    ['html-ouverture-echec-412x915-clair', { w: 412, h: 915, theme: 'clair' }, 'fichier'],
    ['html-ouverture-echec-740x360-clair', { w: 740, h: 360, theme: 'clair' }, 'fichier'],
    ['html-ouverture-echec-740x360-sombre-arabe', { w: 740, h: 360, theme: 'sombre', langue: 'ar' }, 'fichier'],
    ['html-ouverture-echec-390x844-zone34', { w: 390, h: 844, theme: 'clair' }, 'fichier', 'zone34'],
    ['html-ouverture-echec-740x360-zone34', { w: 740, h: 360, theme: 'clair' }, 'fichier', 'zone34'],
    ['html-ouverture-echec-erreur-code-sans-image-fr', { w: 412, h: 915, theme: 'clair' }, 'code'],
    ['html-ouverture-echec-erreur-code-sans-image-en', { w: 412, h: 915, theme: 'clair', langue: 'en' }, 'code'],
    ['html-ouverture-echec-hors-ligne-fr', { w: 412, h: 915, theme: 'clair', main: 'attente' }, 'fichier', 'hors-ligne'],
    ['html-ouverture-echec-loader-rejete-fr', { w: 412, h: 915, theme: 'clair', bootstrap: 'rejete' }, null],
    ['html-ouverture-echec-script-absent-fr', { w: 412, h: 915, theme: 'clair', bootstrap: 'absent' }, null],
    ['html-ouverture-echec-script-absent-ar', { w: 412, h: 915, theme: 'clair', langue: 'ar', bootstrap: 'absent' }, null],
  ];
  for (const [nom, options, cause, cas] of echecs) {
    const { contexte, page } = await ouvrir(navigateur, base, options);
    if (cas === 'zone34') await zone34(page);
    if (cas === 'hors-ligne') await contexte.setOffline(true);
    if (cause) {
      await echouer(page, cause);
    } else {
      // Le vrai chemin : flutter_bootstrap.js repond 404 (son onerror
      // echoue), ou son chargeur refuse le demarrage (son `.catch` echoue).
      await page.waitForSelector('#ouverture.echec');
      await attendre(600);
    }
    await capturer(page, nom);
    await contexte.close();
  }
  // 4. Praxis seul, tel que le SVG de la page le dessine.
  await praxisSeul(navigateur, base);
} finally {
  await navigateur.close();
  serveur.close();
}
console.log(ecrites.join('\n'));
