// OUVERTURE-HORS-LIGNE (directeur, 30/11/2026) : preuve du worker unique
// (web/push_worker.js : push + mise en cache) dans un vrai Chromium, sur un
// serveur LOCAL qui imite Vercel (Cache-Control « public, max-age=0,
// must-revalidate », ETag faible W/"md5" sur les fichiers compresses en
// brotli, reecriture de tout chemin inconnu vers index.html en 200).
//
// Ce qu'il prouve, sur un build reel (`flutter build web --release`) :
//   1. premiere ouverture : un seul chargement de la page (aucun
//      rechargement), puis la version est rangee en arriere-plan ;
//   2. deuxieme ouverture en ligne : servie par le cache (temps, requetes) ;
//   3. ouverture hors ligne (serveur arrete et contexte hors ligne) : Flutter
//      dessine sa premiere image ;
//   4. nouvelle mise en production : servie des l'ouverture suivante en
//      ligne, rangee, l'ancienne version supprimee ; un onglet reste ouvert
//      garde SA version ; un morceau differe d'une autre version n'entre
//      jamais dans un cache ;
//   5. le lien de connexion (?code=, fragment) arrive intact a la page ;
//   6. aucune reponse d'une autre origine ni d'une requete non GET n'est
//      servie par le worker, et le worker ne demande rien a une autre origine ;
//   7. push : un push livre par le protocole DevTools s'affiche toujours ;
//   8. interrupteur doux (MISE_EN_CACHE = false) : caches vides, push garde ;
//      interrupteur total (web/push_worker_arret.js) : caches vides, worker
//      desinscrit ; un cache etranger (moteur des livres) n'est jamais touche ;
//   9. mesures avant / apres, processeur ralenti 4 fois et « 4G lent »
//      (150 ms, 1,6 Mbit/s, simules par le serveur pour la page ET le
//      worker), mediane de 3.
//
// Usage :
//   node tool/e2e/ouverture_hors_ligne.mjs --apres <build/web> --avant <build/web de main> \
//     [--sortie <dossier>] [--demo <build/web staging>] [--sans-mesures]
// `--avant` : le meme build avec web/push_worker.js et web/push_client.js de
// main (aucun worker inscrit) ; `--apres` : le build de cette branche. Les
// variantes (nouvelle version, interrupteurs) sont fabriquees dans un dossier
// temporaire a partir de `--apres`.
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import { createRequire } from 'node:module';

const require = createRequire('/opt/node-tools/node_modules/');
const { chromium } = require('playwright');

const args = process.argv.slice(2);
const arg = (nom, defaut = null) => {
  const i = args.indexOf(nom);
  return i >= 0 ? args[i + 1] : defaut;
};
const DEPOT = path.resolve(new URL('../..', import.meta.url).pathname);
const APRES = path.resolve(arg('--apres', path.join(DEPOT, 'build/web')));
const AVANT = arg('--avant') ? path.resolve(arg('--avant')) : null;
const DEMO = arg('--demo') ? path.resolve(arg('--demo')) : null;
const SORTIE = path.resolve(arg('--sortie', fs.mkdtempSync(path.join(os.tmpdir(), 'ouverture-'))));
const MESURES = !args.includes('--sans-mesures');
const SEULEMENT_MESURES = args.includes('--seulement-mesures');
// Seulement les ouvertures apres une mise en production (sans les series).
const SANS_SERIES = args.includes('--sans-series');
// Nombre d'ouvertures mesurees apres la premiere (2e, 3e...), et de contextes neufs.
const SUIVANTES = Number(arg('--suivantes', '1'));
const REPETITIONS = Number(arg('--repetitions', '3'));
fs.mkdirSync(SORTIE, { recursive: true });

const PORT = 8097;
const ORIGINE = `http://127.0.0.1:${PORT}`;
const journal = [];
const dire = (t) => { console.log(t); journal.push(t); };
let rouges = 0;
const ok = (c, t) => { dire((c ? 'OK    ' : 'ROUGE ') + t); if (!c) rouges++; };
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));
const mediane = (l) => { const s = [...l].sort((a, b) => a - b); return s[Math.floor(s.length / 2)]; };

// ---------------------------------------------------------------- variantes
const VARIANTES = path.join(SORTIE, 'variantes');
fs.rmSync(VARIANTES, { recursive: true, force: true });
fs.mkdirSync(VARIANTES, { recursive: true });

function copier(source, nom) {
  const cible = path.join(VARIANTES, nom);
  fs.mkdirSync(cible, { recursive: true });
  for (const f of fs.readdirSync(source)) {
    const de = path.join(source, f);
    // Les gros dossiers immuables sont partages par lien.
    if (['canvaskit', 'assets'].includes(f)) fs.symlinkSync(de, path.join(cible, f));
    else if (fs.statSync(de).isDirectory()) fs.cpSync(de, path.join(cible, f), { recursive: true });
    else fs.copyFileSync(de, path.join(cible, f));
  }
  return cible;
}

function marquer(dossier, version) {
  fs.appendFileSync(path.join(dossier, 'main.dart.js'), `\n;window.__versionTest=${JSON.stringify(version)};\n`);
  const v = JSON.parse(fs.readFileSync(path.join(dossier, 'version.json'), 'utf8'));
  v.build_number = version;
  fs.writeFileSync(path.join(dossier, 'version.json'), JSON.stringify(v));
}

function plan(dossier) {
  const t = fs.readFileSync(path.join(dossier, 'main.dart.js'), 'utf8');
  const tab = (m) => JSON.parse(t.slice(t.indexOf('[', t.indexOf(m)), t.indexOf(']', t.indexOf(m)) + 1));
  const uris = tab('deferredPartUris:');
  const hashes = tab('deferredPartHashes:');
  return Object.fromEntries(uris.map((u, i) => [u, hashes[i]]));
}

const v101 = copier(APRES, 'v101');
marquer(v101, '101');
const v102 = copier(APRES, 'v102');
marquer(v102, '102');
// Un morceau qui « change » dans la 102 : meme code, autre empreinte (dans le
// morceau et dans main.dart.js), comme apres une vraie modification.
const plan101 = plan(v101);
const MORCEAU_CHANGE = Object.keys(plan101).find((u) => fs.statSync(path.join(v102, u)).size < 60000 && fs.statSync(path.join(v102, u)).size > 2000);
function changerMorceau(dossier) {
  const h = plan101[MORCEAU_CHANGE];
  const h2 = (h[0] === 'A' ? 'B' : 'A') + h.slice(1);
  const pm = path.join(dossier, 'main.dart.js');
  fs.writeFileSync(pm, fs.readFileSync(pm, 'utf8').replace(`"${h}"`, `"${h2}"`));
  const pp = path.join(dossier, MORCEAU_CHANGE);
  fs.writeFileSync(pp, fs.readFileSync(pp, 'utf8').replace(`["${h}"]`, `["${h2}"]`));
}
changerMorceau(v102);
const doux = copier(v102, 'doux');
{
  const p = path.join(doux, 'push_worker.js');
  const t = fs.readFileSync(p, 'utf8');
  if (!t.includes('var MISE_EN_CACHE = true;')) throw new Error('interrupteur doux introuvable');
  fs.writeFileSync(p, t.replace('var MISE_EN_CACHE = true;', 'var MISE_EN_CACHE = false;'));
}
const arret = copier(v102, 'arret');
fs.copyFileSync(path.join(DEPOT, 'web/push_worker_arret.js'), path.join(arret, 'push_worker.js'));

// ------------------------------------------------------------------ serveur
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8', '.wasm': 'application/wasm',
  '.json': 'application/json; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png',
  '.ttf': 'font/ttf', '.otf': 'font/otf', '.bin': 'application/octet-stream', '.frag': 'text/plain',
  '.symbols': 'text/plain', '.txt': 'text/plain',
};
const COMPRESSE = new Set(['.html', '.js', '.mjs', '.wasm', '.json', '.svg', '.ttf', '.otf', '.frag', '.symbols', '.txt', '.bin']);
const serveurEtat = { dossier: v101, latence: 0, debit: 0, journal: [] };
const memo = new Map();
function corps(fichier) {
  const st = fs.statSync(fichier);
  const k = fichier + ':' + st.mtimeMs + ':' + st.size;
  if (!memo.has(k)) {
    const brut = fs.readFileSync(fichier);
    const md5 = crypto.createHash('md5').update(brut).digest('hex');
    const ext = path.extname(fichier);
    memo.set(k, COMPRESSE.has(ext)
      ? { donnees: zlib.brotliCompressSync(brut, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 5 } }), etag: `W/"${md5}"`, br: true }
      : { donnees: brut, etag: `"${md5}"`, br: false });
  }
  return memo.get(k);
}
// Un seul lien partage (1,6 Mbit/s) : un seau de jetons commun.
let prochainLibre = 0;
async function envoyer(res, donnees) {
  if (!serveurEtat.debit) { res.end(donnees); return; }
  const morceau = 16 * 1024;
  for (let i = 0; i < donnees.length; i += morceau) {
    const part = donnees.subarray(i, Math.min(donnees.length, i + morceau));
    const maintenant = Date.now();
    const debut = Math.max(maintenant, prochainLibre);
    prochainLibre = debut + (part.length / serveurEtat.debit) * 1000;
    await attendre(prochainLibre - maintenant);
    if (res.destroyed) return;
    res.write(part);
  }
  res.end();
}
const sockets = new Set();
let serveur = null;
function demarrer() {
  serveur = http.createServer(async (req, res) => {
    const u = new URL(req.url, ORIGINE);
    let chemin = decodeURIComponent(u.pathname);
    if (chemin.endsWith('/')) chemin += 'index.html';
    let fichier = path.join(serveurEtat.dossier, chemin);
    let reecrit = false;
    if (!fichier.startsWith(serveurEtat.dossier) || !fs.existsSync(fichier) || fs.statSync(fichier).isDirectory()) {
      fichier = path.join(serveurEtat.dossier, 'index.html');
      reecrit = true;
    }
    if (serveurEtat.latence) await attendre(serveurEtat.latence);
    const entree = { chemin: u.pathname + u.search, methode: req.method, statut: 200, octets: 0, sw: req.headers['service-worker'] === 'script', t: Date.now() };
    serveurEtat.journal.push(entree);
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      entree.statut = 405;
      res.writeHead(405);
      res.end();
      return;
    }
    const { donnees, etag, br } = corps(fichier);
    const entetes = {
      'content-type': TYPES[path.extname(fichier)] ?? 'application/octet-stream',
      'cache-control': 'public, max-age=0, must-revalidate',
      etag,
    };
    const inm = (req.headers['if-none-match'] || '').replace(/^W\//, '');
    if (inm && inm === etag.replace(/^W\//, '')) {
      entree.statut = 304;
      res.writeHead(304, entetes);
      res.end();
      return;
    }
    if (br) entetes['content-encoding'] = 'br';
    if (reecrit) entree.reecrit = true;
    res.writeHead(200, entetes);
    if (req.method === 'HEAD') { res.end(); return; }
    entree.octets = donnees.length;
    await envoyer(res, donnees);
  });
  serveur.on('connection', (s) => { sockets.add(s); s.on('close', () => sockets.delete(s)); });
  return new Promise((r) => serveur.listen(PORT, '127.0.0.1', r));
}
function arreter() {
  return new Promise((r) => {
    for (const s of sockets) s.destroy();
    serveur.close(() => r());
  });
}
await demarrer();

// ---------------------------------------------------------------- navigateur
const navigateur = await chromium.launch({ channel: 'chromium' });
const REPONSES_SW = [];
const REQUETES_DU_WORKER = [];

async function nouveauContexte() {
  // En francais, comme la plupart des familles : aucun morceau de langue a
  // l'ouverture (l_ar et l_en sont differes).
  const ctx = await navigateur.newContext({ viewport: { width: 390, height: 844 }, locale: 'fr-FR' });
  await ctx.grantPermissions(['notifications'], { origin: ORIGINE });
  ctx.on('request', (q) => { if (q.serviceWorker()) REQUETES_DU_WORKER.push({ url: q.url(), methode: q.method() }); });
  await ctx.addInitScript(() => {
    window.__adresseInitiale = { search: location.search, hash: location.hash };
    window.addEventListener('flutter-first-frame', () => { window.__ff = performance.now(); }, { once: true });
  });
  return ctx;
}

async function ouvrir(ctx, adresse = '/', { lent = false, attendreImage = true } = {}) {
  const page = await ctx.newPage();
  // Un chargement de document (un rechargement en ferait un second) ; les
  // changements de fragment du routeur ne comptent pas.
  let navigations = 0;
  page.on('domcontentloaded', () => { navigations++; });
  page.on('response', (r) => { if (r.fromServiceWorker()) REPONSES_SW.push({ url: r.url(), methode: r.request().method() }); });
  if (lent) {
    const cdp = await ctx.newCDPSession(page);
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
  }
  const debut = Date.now();
  await page.goto(ORIGINE + adresse, { waitUntil: 'commit', timeout: 120000 });
  let image = null;
  if (attendreImage) {
    await page.waitForFunction(() => typeof window.__ff === 'number', null, { timeout: 180000, polling: 100 });
    image = await page.evaluate(() => window.__ff);
  }
  return { page, image, ms: Date.now() - debut, navigations: () => navigations };
}

async function etatWorker(page) {
  return page.evaluate(async () => {
    const noms = await caches.keys();
    let etat = null;
    try {
      // Ouvrir un cache le cree : on ne lit l'etat que s'il existe.
      if (!noms.includes('rewayah-ouverture-etat')) throw new Error('absent');
      const c = await caches.open('rewayah-ouverture-etat');
      const r = await c.match(new URL('__rewayah_ouverture_etat', location.href).href);
      etat = r ? await r.json() : null;
    } catch (e) { etat = null; }
    const regs = navigator.serviceWorker ? await navigator.serviceWorker.getRegistrations() : [];
    return {
      caches: noms,
      etat,
      inscrits: regs.map((r) => (r.active || r.waiting || r.installing || {}).scriptURL || '?'),
      controle: !!(navigator.serviceWorker && navigator.serviceWorker.controller),
    };
  });
}

async function attendrePret(page, version, maxMs = 240000) {
  const fin = Date.now() + maxMs;
  while (Date.now() < fin) {
    const e = await etatWorker(page);
    if (e.etat && e.etat.pret === version) return e;
    await attendre(1000);
  }
  return etatWorker(page);
}

// Attend qu'un etat du worker soit vrai (le navigateur relit le fichier du
// worker apres la navigation, une fois le worker au calme) ; rend l'etat et
// le temps mis.
async function attendreEtat(page, predicat, maxMs = 60000) {
  const debut = Date.now();
  let e = await etatWorker(page);
  while (!predicat(e) && Date.now() - debut < maxMs) {
    await attendre(500);
    e = await etatWorker(page);
  }
  return { e, ms: Date.now() - debut };
}

function octets(depuis) {
  return serveurEtat.journal.slice(depuis).reduce((s, e) => s + e.octets, 0);
}

function lent(oui) {
  serveurEtat.latence = oui ? 150 : 0;
  serveurEtat.debit = oui ? 200 * 1024 : 0;
}

// La version vue par le worker : « version+build » et l'ETag de main.dart.js.
function cleVersion(dossier) {
  const v = JSON.parse(fs.readFileSync(path.join(dossier, 'version.json'), 'utf8'));
  const md5 = crypto.createHash('md5').update(fs.readFileSync(path.join(dossier, 'main.dart.js'))).digest('hex');
  return `${v.version}+${v.build_number}-${md5}`;
}
const V101 = cleVersion(v101);
const V102 = cleVersion(v102);
const resultats = {};

// ------------------------------------------------------------- 1. parcours
dire(`Build : ${APRES}`);
dire(`Morceau qui change dans la 102 : ${MORCEAU_CHANGE}`);
if (!SEULEMENT_MESURES) {
  const ctx = await nouveauContexte();
  serveurEtat.dossier = v101;
  // Un cache etranger, comme celui du moteur des livres : jamais touche.
  let j0 = serveurEtat.journal.length;
  const p1 = await ouvrir(ctx, '/');
  await p1.page.evaluate(async () => { const c = await caches.open('rewayah-livres-v1'); await c.put('/livres/temoin', new Response('temoin')); });
  dire(`1re ouverture : premiere image a ${Math.round(p1.image)} ms`);
  const e1 = await attendrePret(p1.page, V101);
  await attendre(2000);
  ok(p1.navigations() === 1, `1re ouverture : un seul chargement de la page (${p1.navigations()})`);
  ok(e1.etat && e1.etat.pret === V101, `version ${V101} rangee et prete (${JSON.stringify(e1.etat && { pret: e1.etat.pret, reseau: e1.etat.reseau })})`);
  ok(e1.inscrits.length === 1 && /\/push_worker\.js\?v=[^&]+&m=chromium$/.test(e1.inscrits[0]), `un seul worker, push_worker.js a l'adresse de sa version (${e1.inscrits.join(', ')})`);
  ok(e1.caches.includes('rewayah-livres-v1'), 'le cache etranger est la');
  const reqPremiere = serveurEtat.journal.slice(j0);
  dire(`   requetes de la 1re ouverture et du remplissage : ${reqPremiere.length}, ${(octets(j0) / 1e6).toFixed(2)} Mo envoyes (dont ${reqPremiere.filter((e) => e.statut === 304).length} reponses 304)`);
  await p1.page.close();

  // 2. Deuxieme ouverture en ligne.
  j0 = serveurEtat.journal.length;
  const p2 = await ouvrir(ctx, '/');
  await attendre(1500);
  const req2 = serveurEtat.journal.slice(j0).filter((e) => e.t < Date.now());
  ok(await p2.page.evaluate(() => window.__versionTest) === '101', '2e ouverture : version 101');
  dire(`2e ouverture en ligne : premiere image a ${Math.round(p2.image)} ms ; requetes au serveur : ${req2.map((e) => e.methode + ' ' + e.chemin + ' ' + e.statut).join(', ')} ; ${(octets(j0) / 1e3).toFixed(1)} ko`);
  ok(!req2.some((e) => e.methode === 'GET' && /main\.dart\.js|canvaskit|\.part\.js|\.ttf|\.otf/.test(e.chemin)), '2e ouverture : le code, le moteur et les polices viennent du cache (aucun GET au serveur)');
  await p2.page.close();

  // 3. Hors ligne : serveur arrete ET contexte hors ligne.
  await arreter();
  await ctx.setOffline(true);
  const p3 = await ouvrir(ctx, '/');
  ok(typeof p3.image === 'number', `ouverture hors ligne : premiere image a ${Math.round(p3.image)} ms`);
  await attendre(12000);
  await p3.page.screenshot({ path: path.join(SORTIE, 'hors_ligne_390.png') });
  dire(`   capture : ${path.join(SORTIE, 'hors_ligne_390.png')}`);
  await p3.page.close();
  await ctx.setOffline(false);
  await demarrer();

  // 5. Lien de connexion : la requete et le fragment arrivent intacts (lus
  // au tout debut du document, avant Flutter et Supabase).
  let j5 = serveurEtat.journal.length;
  const p5 = await ouvrir(ctx, '/?code=abc123');
  ok((await p5.page.evaluate(() => window.__adresseInitiale.search)) === '?code=abc123', 'lien ?code= : l\'adresse arrive intacte a la page');
  ok(serveurEtat.journal.slice(j5).some((e) => e.chemin === '/?code=abc123'), 'lien ?code= : la navigation est allee au serveur telle quelle');
  ok(!(await etatWorker(p5.page)).caches.some((n) => /code|abc123/.test(n)), 'lien ?code= : rien du lien dans les noms de cache');
  await p5.page.close();
  const p5b = await ouvrir(ctx, '/#access_token=jeton-factice&type=magiclink');
  const hash = await p5b.page.evaluate(() => window.__adresseInitiale.hash);
  ok(hash === '#access_token=jeton-factice&type=magiclink', `lien a fragment : fragment recu tel quel par la page (${hash})`);
  await p5b.page.close();

  // 4. Onglet A reste ouvert sur la 101, nouvelle mise en production (102).
  const pA = await ouvrir(ctx, '/');
  ok(await pA.page.evaluate(() => window.__versionTest) === '101', 'onglet A : version 101');
  serveurEtat.dossier = v102;
  j0 = serveurEtat.journal.length;
  const pB = await ouvrir(ctx, '/');
  ok(await pB.page.evaluate(() => window.__versionTest) === '102', 'nouvelle mise en production : la 102 des la premiere ouverture en ligne');
  ok(pB.navigations() === 1, `nouvelle version : un seul chargement (${pB.navigations()})`);
  const versionA = await pA.page.evaluate(async () => (await (await fetch('main.dart.js')).text()).includes('__versionTest="101"'));
  ok(versionA, 'onglet A, reste ouvert : son main.dart.js est toujours la 101 (sa version tient)');
  const versionB = await pB.page.evaluate(async () => (await (await fetch('main.dart.js')).text()).includes('__versionTest="102"'));
  ok(versionB, 'onglet B : main.dart.js de la 102');
  // Le morceau change, demande par A (101) : le reseau rend celui de la 102,
  // qui ne doit jamais entrer dans le cache de la 101.
  await pA.page.evaluate(async (m) => { await (await fetch(m)).text(); }, MORCEAU_CHANGE);
  await pB.page.evaluate(async (m) => { await (await fetch(m)).text(); }, MORCEAU_CHANGE);
  await attendre(1500);
  const dans = await pB.page.evaluate(async ({ m, a, b }) => ({
    v101: !!(await caches.match(new URL(m, location.href).href, { cacheName: a })),
    v102: !!(await caches.match(new URL(m, location.href).href, { cacheName: b })),
  }), { m: MORCEAU_CHANGE, a: 'rewayah-ouverture-v-' + V101, b: 'rewayah-ouverture-v-' + V102 });
  ok(!dans.v101, 'le morceau de la 102 n\'entre pas dans le cache de la 101 (empreinte refusee)');
  ok(dans.v102, 'le meme morceau entre dans le cache de la 102 (empreinte attendue)');
  const e4 = await attendrePret(pB.page, V102);
  ok(e4.etat && e4.etat.pret === V102, `version ${V102} rangee et prete`);
  ok(e4.caches.includes('rewayah-ouverture-v-' + V101), 'la 101 est gardee tant que l\'onglet A est ouvert');
  dire(`   remplissage de la 102 : ${(octets(j0) / 1e6).toFixed(2)} Mo envoyes, ${serveurEtat.journal.slice(j0).filter((e) => e.statut === 304).length} reponses 304`);
  await pA.page.close();
  await pB.page.close();
  await attendre(61000); // l'epingle d'un onglet ferme tombe apres DUREE_NAISSANCE
  const pC = await ouvrir(ctx, '/');
  await attendre(3000);
  const e5 = await etatWorker(pC.page);
  ok(!e5.caches.includes('rewayah-ouverture-v-' + V101), `ancienne version supprimee (${e5.caches.join(', ')})`);
  ok(e5.caches.includes('rewayah-livres-v1'), 'le cache etranger est toujours la');
  ok(await pC.page.evaluate(() => window.__versionTest) === '102', 'ouverture suivante : 102');

  // 6. Autres origines et requetes non GET : jamais servies par le worker.
  await pC.page.evaluate(async () => {
    try { await fetch('version.json', { method: 'POST' }); } catch (e) { /* refus attendu */ }
    try { await fetch('https://exemple.invalid/x.js'); } catch (e) { /* hors ligne attendu */ }
  });
  await attendre(1000);
  await pC.page.close();

  // 7. Push, sur le worker fondu.
  const pP = await ouvrir(ctx, '/');
  const cdp = await ctx.newCDPSession(pP.page);
  let reg = null;
  cdp.on('ServiceWorker.workerRegistrationUpdated', (ev) => { for (const r of ev.registrations) if (!r.isDeleted) reg = r; });
  await cdp.send('ServiceWorker.enable');
  for (let i = 0; i < 20 && !reg; i++) await attendre(200);
  await cdp.send('ServiceWorker.deliverPushMessage', { origin: ORIGINE, registrationId: reg.registrationId, data: JSON.stringify({ titre: 'Rewayah Academy', texte: 'Essai.', destination: '/notifications', tag: 'essai' }) });
  await attendre(1200);
  const notes = await pP.page.evaluate(async () => (await (await navigator.serviceWorker.ready).getNotifications()).map((n) => ({ t: n.title, d: n.data && n.data.destination })));
  ok(notes.length === 1 && notes[0].d === '/notifications', `push sur le worker fondu : alerte affichee (${JSON.stringify(notes)})`);
  await pP.page.close();

  // 8a. Interrupteur doux.
  serveurEtat.dossier = doux;
  const pD = await ouvrir(ctx, '/');
  const { e: eD, ms: msD } = await attendreEtat(pD.page, (e) => !e.caches.some((n) => n.startsWith('rewayah-ouverture-')));
  ok(!eD.caches.some((n) => n.startsWith('rewayah-ouverture-')), `interrupteur doux : caches de l'ouverture vides, ${msD} ms apres l'image (${eD.caches.join(', ')})`);
  ok(eD.inscrits.length === 1, 'interrupteur doux : le worker reste inscrit (push garde)');
  ok(eD.caches.includes('rewayah-livres-v1'), 'interrupteur doux : cache etranger intact');
  const cdp2 = await ctx.newCDPSession(pD.page);
  await cdp2.send('ServiceWorker.enable');
  await cdp2.send('ServiceWorker.deliverPushMessage', { origin: ORIGINE, registrationId: reg.registrationId, data: JSON.stringify({ titre: 'Rewayah Academy', texte: 'Essai 2.', destination: '/messages', tag: 'essai2' }) });
  await attendre(1200);
  const notes2 = await pD.page.evaluate(async () => (await (await navigator.serviceWorker.ready).getNotifications()).map((n) => n.data && n.data.destination));
  ok(notes2.includes('/messages'), 'interrupteur doux : le push marche');
  await pD.page.close();

  // 8b. Interrupteur total : on remet d'abord la mise en cache, puis l'arret.
  serveurEtat.dossier = v102;
  const pR = await ouvrir(ctx, '/');
  await attendrePret(pR.page, V102);
  await pR.page.close();
  serveurEtat.dossier = arret;
  const pK = await ouvrir(ctx, '/');
  const { e: eK, ms: msK } = await attendreEtat(pK.page, (e) => !e.caches.some((n) => n.startsWith('rewayah-ouverture-')) && e.inscrits.length === 0);
  ok(!eK.caches.some((n) => n.startsWith('rewayah-ouverture-')), `interrupteur total : caches de l'ouverture vides, ${msK} ms apres l'image (${eK.caches.join(', ')})`);
  ok(eK.inscrits.length === 0, `interrupteur total : aucun worker inscrit (${eK.inscrits.join(', ')})`);
  // La page reinscrit le worker (premiere image + 5 s) : c'est encore
  // l'interrupteur, qui se desinscrit ; aucun cache de l'ouverture ne revient.
  await attendre(12000);
  const eK2 = await etatWorker(pK.page);
  ok(!eK2.caches.some((n) => n.startsWith('rewayah-ouverture-')), `interrupteur total, 12 s plus tard : toujours aucun cache de l'ouverture (${eK2.caches.join(', ')}) ; inscrit : ${eK2.inscrits.join(', ') || 'aucun'}`);
  ok(eK.caches.includes('rewayah-livres-v1'), 'interrupteur total : cache etranger intact');
  await pK.page.close();
  await ctx.close();
}

// Bilan des origines.
const app = (u) => { try { return new URL(u).origin === ORIGINE; } catch (e) { return false; } };
if (!SEULEMENT_MESURES) {
const etrangeres = REPONSES_SW.filter((r) => !app(r.url) || r.methode !== 'GET');
ok(etrangeres.length === 0, `reponses servies par le worker : ${REPONSES_SW.length}, toutes de la meme origine et en GET (${etrangeres.slice(0, 3).map((r) => r.url).join(', ')})`);
const versionCode = (r) => r.methode === 'HEAD' && new URL(r.url).pathname === '/main.dart.js';
const sorties = REQUETES_DU_WORKER.filter((r) => !app(r.url) || (r.methode !== 'GET' && !versionCode(r)));
ok(sorties.length === 0, `requetes envoyees par le worker : ${REQUETES_DU_WORKER.length}, toutes vers la meme origine, en GET (HEAD main.dart.js seulement, pour lire la version) (${sorties.slice(0, 3).map((r) => r.methode + ' ' + r.url).join(', ')})`);
const cheminsSW = [...new Set(REPONSES_SW.map((r) => new URL(r.url).pathname.replace(/main\.dart\.js_\d+\.part\.js/, 'main.dart.js_N.part.js')))].sort();
dire(`   chemins servis par le worker : ${cheminsSW.join(' ')}`);
}

// ------------------------------------------------- 2. changement de compte
if (DEMO && !SEULEMENT_MESURES) {
  const demo = copier(DEMO, 'demo');
  fs.copyFileSync(path.join(DEPOT, 'web/push_worker.js'), path.join(demo, 'push_worker.js'));
  fs.copyFileSync(path.join(DEPOT, 'web/push_client.js'), path.join(demo, 'push_client.js'));
  serveurEtat.dossier = demo;
  const ctx = await nouveauContexte();
  const a = await ouvrir(ctx, '/?demo=admin');
  await attendre(8000);
  await a.page.screenshot({ path: path.join(SORTIE, 'demo_admin_1.png') });
  const ed = await attendrePret(a.page, cleVersion(demo));
  ok(ed.etat && ed.etat.pret, `demonstration : version rangee (${ed.etat && ed.etat.pret})`);
  // Changer de compte dans le meme onglet : une autre demonstration.
  await a.page.goto(ORIGINE + '/?demo=tuteur', { waitUntil: 'commit' });
  await a.page.waitForFunction(() => typeof window.__ff === 'number', null, { timeout: 120000 });
  // La demonstration tuteur met une quinzaine de secondes a remplir son
  // accueil, avec ou sans worker (verifie le 30/11).
  await attendre(20000);
  ok(await a.page.evaluate(() => location.search) === '?demo=tuteur', 'changement de compte (demonstration) : la page charge le compte demande');
  await a.page.screenshot({ path: path.join(SORTIE, 'demo_tuteur_2.png') });
  await a.page.goto(ORIGINE + '/?demo=admin', { waitUntil: 'commit' });
  await a.page.waitForFunction(() => typeof window.__ff === 'number', null, { timeout: 120000 });
  await attendre(6000);
  await a.page.screenshot({ path: path.join(SORTIE, 'demo_admin_3.png') });
  ok(await a.page.evaluate(() => location.search) === '?demo=admin', 'retour au premier compte (demonstration)');
  dire(`   captures : demo_admin_1.png, demo_tuteur_2.png, demo_admin_3.png dans ${SORTIE}`);
  await ctx.close();
}

// ---------------------------------------------------------------- 3. mesures
// Le detail d'une ouverture : fin de reception de main.dart.js et du moteur
// (depuis le reseau, le cache HTTP ou le worker), premiere image.
async function detail(page) {
  return page.evaluate(() => {
    const fin = (re) => {
      const e = performance.getEntriesByType('resource').find((x) => re.test(x.name));
      return e ? Math.round(e.responseEnd) : null;
    };
    return { code: fin(/\/main\.dart\.js$/), moteur: fin(/canvaskit\.wasm$/), image: Math.round(window.__ff) };
  });
}

async function serie(dossier, nom) {
  serveurEtat.dossier = dossier;
  const premieres = [];
  const suivantes = Array.from({ length: SUIVANTES }, () => []);
  const details = Array.from({ length: SUIVANTES }, () => []);
  const horsLigne = [];
  const octetsPremiere = [];
  const octetsDeuxieme = [];
  for (let i = 0; i < REPETITIONS; i++) {
    const ctx = await nouveauContexte();
    lent(true);
    let j0 = serveurEtat.journal.length;
    const p = await ouvrir(ctx, '/', { lent: true });
    premieres.push(p.image);
    octetsPremiere.push(octets(j0));
    // Laisse le worker s'inscrire et ranger la version (comme une vraie
    // personne qui reste sur l'application).
    if (nom === 'apres') await attendrePret(p.page, V101);
    else await attendre(10000);
    await p.page.close();
    for (let k = 0; k < SUIVANTES; k++) {
      j0 = serveurEtat.journal.length;
      const q = await ouvrir(ctx, '/', { lent: true });
      suivantes[k].push(q.image);
      details[k].push(await detail(q.page));
      if (k === 0) octetsDeuxieme.push(octets(j0));
      await attendre(3000);
      await q.page.close();
    }
    if (nom === 'apres') {
      await arreter();
      await ctx.setOffline(true);
      const h = await ouvrir(ctx, '/', { lent: true });
      horsLigne.push(h.image);
      await h.page.close();
      await ctx.setOffline(false);
      await demarrer();
    }
    lent(false);
    await ctx.close();
  }
  const r = {
    premiere: Math.round(mediane(premieres)),
    suivantes: suivantes.map((l) => Math.round(mediane(l))),
    horsLigne: horsLigne.length ? Math.round(mediane(horsLigne)) : null,
    octetsPremiere: mediane(octetsPremiere), octetsDeuxieme: mediane(octetsDeuxieme),
    brutes: { premieres, suivantes, horsLigne, details },
  };
  dire(`Mesures ${nom} (CPU x4, 4G lent, mediane de ${REPETITIONS}) : 1re ouverture ${r.premiere} ms ; ouvertures suivantes ${r.suivantes.map((t, k) => (k + 2) + 'e ' + t + ' ms').join(', ')} ; hors ligne ${r.horsLigne ?? '-'} ms ; octets 1re ${(r.octetsPremiere / 1e6).toFixed(2)} Mo, 2e ${(r.octetsDeuxieme / 1e6).toFixed(2)} Mo`);
  dire(`   valeurs : ${JSON.stringify(r.brutes)}`);
  return r;
}

// Premiere et deuxieme ouvertures apres une mise en production : la 101
// ouverte (et rangee, avec le worker), puis la 102 en ligne.
async function apresMiseAJour(d101, d102, nom, avecWorker) {
  const premiere = [];
  const deuxieme = [];
  for (let i = 0; i < REPETITIONS; i++) {
    const ctx = await nouveauContexte();
    serveurEtat.dossier = d101;
    const p = await ouvrir(ctx, '/');
    if (avecWorker) await attendrePret(p.page, cleVersion(d101));
    else await attendre(10000);
    await p.page.close();
    serveurEtat.dossier = d102;
    lent(true);
    const q = await ouvrir(ctx, '/', { lent: true });
    premiere.push(q.image);
    ok(await q.page.evaluate(() => window.__versionTest) === '102', `${nom}, mesure ${i + 1} : la 102 est chargee des cette ouverture`);
    // La 102 se range (installation de son worker), puis 2e ouverture de la 102.
    if (avecWorker) await attendrePret(q.page, cleVersion(d102));
    else await attendre(10000);
    await q.page.close();
    const q2 = await ouvrir(ctx, '/', { lent: true });
    deuxieme.push(q2.image);
    await q2.page.close();
    lent(false);
    await ctx.close();
  }
  const r = { premiere: Math.round(mediane(premiere)), deuxieme: Math.round(mediane(deuxieme)), brutes: { premiere, deuxieme } };
  dire(`Apres une mise en production, ${nom} (CPU x4, 4G lent, mediane de ${REPETITIONS}) : 1re ouverture de la nouvelle version ${r.premiere} ms, 2e ${r.deuxieme} ms ; valeurs ${JSON.stringify(r.brutes)}`);
  return r;
}

if (MESURES) {
  let avant = null;
  let avant102 = null;
  if (AVANT) {
    avant = copier(AVANT, 'avant');
    marquer(avant, '101');
    avant102 = copier(AVANT, 'avant102');
    marquer(avant102, '102');
    changerMorceau(avant102);
  }
  if (!SANS_SERIES) {
    if (avant) resultats.avant = await serie(avant, 'avant');
    resultats.apres = await serie(v101, 'apres');
  }
  if (avant) resultats.avantMiseAJour = await apresMiseAJour(avant, avant102, 'avant', false);
  resultats.apresMiseAJour = await apresMiseAJour(v101, v102, 'apres', true);
}

await navigateur.close();
await arreter();
fs.writeFileSync(path.join(SORTIE, 'journal.txt'), journal.join('\n') + '\n');
fs.writeFileSync(path.join(SORTIE, 'resultats.json'), JSON.stringify({ rouges, resultats }, null, 2));
dire(`\n${rouges === 0 ? 'TOUT VERT' : rouges + ' ROUGE(S)'} ; journal : ${path.join(SORTIE, 'journal.txt')}`);
process.exit(rouges === 0 ? 0 : 1);
