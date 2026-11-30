// Mesure de l'ouverture du Mushaf (lot LIVRES-2, 30/11/2026) sur un build web
// release de `tool/mesure/mushaf_ouverture.dart`, servi par un serveur LOCAL
// qui imite Vercel (Cache-Control « public, max-age=0, must-revalidate »,
// ETag, 304, brotli) et, pour la mesure « avant », un PostgREST local qui
// rend les lignes de la migration 0013 (sourate, verset, page_mushaf,
// mushaf). Chrome, 390 x 844, processeur ralenti 4 fois, « 4G lent » (150 ms,
// 1,6 Mbit/s), comme `docs/current/OUVERTURE-RAPIDE-2026-10-29.md`.
//
// Pour chaque passage : un profil vide, l'ouverture (premiere visite), puis
// un rechargement dans le meme profil (deuxieme ouverture : ce qui est garde
// sur l'appareil). Mesure : `mushafPret - mushafDebut` (du debut du chargement
// du morceau differe a la premiere image de la page de Medine) et les octets
// recus pendant ce temps (taille encodee, en-tetes compris), par categorie.
//
// Usage : node tool/mesure/mushaf_ouverture.mjs <build/web> <etiquette> [passages]
//         node tool/mesure/mushaf_ouverture.mjs <build/web> <etiquette> 1 --precharger
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import { createRequire } from 'node:module';

const require = createRequire('/opt/node-tools/node_modules/');
const { chromium } = require('playwright');

const [, , racineTexte, etiquette = 'mesure', passagesTexte = '3'] = process.argv;
const racine = path.resolve(racineTexte);
const PASSAGES = Number(passagesTexte);
const DEPOT = path.resolve(new URL('../..', import.meta.url).pathname);
const PORT = 8097;
const BASE = `http://127.0.0.1:${PORT}`;
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.wasm': 'application/wasm', '.json': 'application/json', '.svg': 'image/svg+xml',
  '.png': 'image/png', '.ttf': 'font/ttf', '.otf': 'font/otf', '.bin': 'application/octet-stream',
};

// Le corpus de la migration 0013, rendu comme PostgREST (mesure « avant »).
const sql = fs.readFileSync(path.join(DEPOT, 'supabase/migrations/0013_corpus_coranique.sql'), 'utf8');
const section = (a, b) => sql.slice(sql.indexOf(a), sql.indexOf(b));
const chaine = (s) => s.replace(/''/g, "'");
const sourates = [...section('-- 1. Les 114 sourates', '-- 2. Les 30 juz')
  .matchAll(/^ {2}\((\d+), '((?:[^']|'')*)', '((?:[^']|'')*)', '(\w+)', (\d+)\)/gm)]
  .map((m) => ({ numero: +m[1], nom_arabe: chaine(m[2]), nom_translittere: chaine(m[3]), lieu_revelation: m[4], nombre_versets: +m[5] }));
const pages = new Map([...section('-- 3. Les 604 pages', '-- 4. Les 6236 versets')
  .matchAll(/^ {2}\((\d+), (\d+)\)/gm)].map((m) => [+m[1], +m[2]]));
const versets = [...section('-- 4. Les 6236 versets', '-- 5. Controles')
  .matchAll(/^ {2}\((\d+), (\d+), '((?:[^']|'')*)', (\d+)\)/gm)]
  .map((m) => ({ mushaf_id: 'm1', sourate_numero: +m[1], numero: +m[2], texte: chaine(m[3]), page_numero: +m[4], ligne: null }));
if (sourates.length !== 114 || pages.size !== 604 || versets.length !== 6236) throw new Error('corpus incomplet');

function postgrest(u) {
  const table = u.pathname.slice('/rest/v1/'.length);
  const eq = (cle) => { const v = u.searchParams.get(cle); return v && v.startsWith('eq.') ? v.slice(3) : null; };
  if (table === 'mushaf') return { id: 'm1' };
  if (table === 'sourate') return sourates;
  if (table === 'page_mushaf') return [{ juz_numero: pages.get(+eq('numero')) }];
  if (table === 'verset') {
    const p = eq('page_numero');
    return versets.filter((v) => p === null || v.page_numero === +p);
  }
  if (table === 'juz') return null;
  return [];
}

const compresses = new Map();
function corps(cle, brut) {
  if (!compresses.has(cle)) {
    compresses.set(cle, {
      br: zlib.brotliCompressSync(brut, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 5 } }),
      etag: `"${crypto.createHash('md5').update(brut).digest('hex')}"`,
    });
  }
  return compresses.get(cle);
}

const serveur = http.createServer((req, res) => {
  const u = new URL(req.url, BASE);
  if (u.pathname.startsWith('/rest/v1/')) {
    const objet = (req.headers.accept ?? '').includes('vnd.pgrst.object');
    let r = postgrest(u);
    if (objet && Array.isArray(r)) r = r[0] ?? null;
    const brut = Buffer.from(JSON.stringify(r));
    res.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8', 'Content-Encoding': 'br',
      'Access-Control-Allow-Origin': '*',
    });
    res.end(zlib.brotliCompressSync(brut, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 5 } }));
    return;
  }
  let chemin = decodeURIComponent(u.pathname);
  if (chemin === '/') chemin = '/index.html';
  let fichier = path.join(racine, chemin);
  if (!fichier.startsWith(racine) || !fs.existsSync(fichier) || fs.statSync(fichier).isDirectory()) {
    fichier = path.join(racine, 'index.html');
  }
  const brut = fs.readFileSync(fichier);
  const { br, etag } = corps(fichier, brut);
  const entetes = {
    'Content-Type': TYPES[path.extname(fichier)] ?? 'application/octet-stream',
    'Cache-Control': 'public, max-age=0, must-revalidate', ETag: etag,
  };
  if (req.headers['if-none-match'] === etag) { res.writeHead(304, entetes); res.end(); return; }
  if ((req.headers['accept-encoding'] ?? '').includes('br')) {
    res.writeHead(200, { ...entetes, 'Content-Encoding': 'br' });
    res.end(br);
  } else {
    res.writeHead(200, entetes);
    res.end(brut);
  }
});

function categorie(url) {
  const p = new URL(url).pathname;
  if (p.startsWith('/rest/v1/')) return 'base';
  if (p.startsWith('/livres/')) return 'livres';
  if (/\.part\.js$/.test(p)) return 'morceaux';
  return 'autre';
}

async function passage(navigateur, n) {
  const contexte = await navigateur.newContext({ viewport: { width: 390, height: 844 } });
  await contexte.addInitScript(() => performance.setResourceTimingBufferSize(5000));
  const page = await contexte.newPage();
  const client = await contexte.newCDPSession(page);
  await client.send('Network.enable');
  await client.send('Network.emulateNetworkConditions', {
    offline: false, latency: 150, downloadThroughput: 200000, uploadThroughput: 93750,
  });
  await client.send('Emulation.setCPUThrottlingRate', { rate: 4 });
  const resultats = [];
  for (const visite of ['premiere', 'deuxieme']) {
    if (visite === 'premiere') await page.goto(BASE, { waitUntil: 'commit' });
    else await page.reload({ waitUntil: 'commit' });
    await page.waitForFunction(() => typeof window.mushafPret === 'number', null, { timeout: 180000, polling: 100 });
    await page.waitForTimeout(500);
    const { debut, pret, journal } = await page.evaluate(() => ({
      debut: window.mushafDebut,
      pret: window.mushafPret,
      journal: performance.getEntriesByType('resource')
        .map((e) => ({ url: e.name, debut: e.startTime, transfert: e.transferSize })),
    }));
    // Les requetes parties pendant l'ouverture (du debut a la page prete).
    const octets = { base: 0, livres: 0, morceaux: 0, autre: 0 };
    const requetes = { base: 0, livres: 0, morceaux: 0, autre: 0 };
    for (const e of journal) {
      if (e.debut < debut || e.debut > pret) continue;
      const c = categorie(e.url);
      octets[c] += e.transfert;
      requetes[c] += 1;
      if (process.env.DETAIL) console.log(`  ${c} ${e.transfert} ${new URL(e.url).pathname}`);
    }
    console.log(`${etiquette} passage ${n} ${visite} : ${(pret - debut).toFixed(0)} ms, octets ${JSON.stringify(octets)}, requetes ${JSON.stringify(requetes)}`);
    resultats.push({ visite, ms: pret - debut, octets, requetes });
  }
  await contexte.close();
  return resultats;
}

/// `--precharger` : le reste du livre se telecharge en tache de fond apres
/// l'ouverture (appareil libre, 8 s apres la premiere image), se garde dans
/// Cache Storage, puis une autre tranche s'ouvre sans aucun fichier du site.
async function precharger(navigateur) {
  const contexte = await navigateur.newContext({ viewport: { width: 390, height: 844 } });
  await contexte.addInitScript(() => performance.setResourceTimingBufferSize(5000));
  const page = await contexte.newPage();
  await page.goto(`${BASE}/?precharger=1`, { waitUntil: 'commit' });
  await page.waitForFunction(() => typeof window.mushafPret === 'number', null, { timeout: 120000 });
  const pret = await page.evaluate(() => window.mushafPret);
  const livres = () => page.evaluate(() => performance.getEntriesByType('resource')
    .filter((e) => new URL(e.name).pathname.startsWith('/livres/')).map((e) => e.startTime));
  const debut = Date.now();
  while ((await livres()).length < 64 && Date.now() - debut < 120000) await page.waitForTimeout(500);
  const temps = await livres();
  const gardes = await page.evaluate(async () => (await (await caches.open('rewayah-livres-v1')).keys()).length);
  const apres = temps.filter((t) => t > pret);
  console.log(`precharger : ${temps.length} fichiers du livre demandes (${temps.length - apres.length} pour la page ouverte, ` +
    `${apres.length} en tache de fond, le premier ${((Math.min(...apres) - pret) / 1000).toFixed(1)} s apres la page prete) ; ` +
    `${gardes} entrees dans Cache Storage (rewayah-livres-v1, polices comprises)`);
  let refuses = 0;
  await page.route('**/livres/**', (r) => { refuses++; return r.abort(); });
  await page.goto(`${BASE}/?page=300`, { waitUntil: 'commit' });
  await page.waitForFunction(() => typeof window.mushafPret === 'number', null, { timeout: 120000 });
  const reseau = await page.evaluate(() => performance.getEntriesByType('resource')
    .filter((e) => new URL(e.name).pathname.startsWith('/livres/')).length);
  console.log(`precharger : page 300 (tranche jamais ouverte) composee sans le site : ${refuses} demande(s) a /livres/ bloquee(s), ${reseau} servie(s) par le reseau`);
  await contexte.close();
}

await new Promise((r) => serveur.listen(PORT, '127.0.0.1', r));
const navigateur = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] });
if (process.argv.includes('--precharger')) {
  try { await precharger(navigateur); } finally { await navigateur.close(); serveur.close(); }
  process.exit(0);
}
const tous = [];
try {
  for (let n = 1; n <= PASSAGES; n++) tous.push(...await passage(navigateur, n));
} finally {
  await navigateur.close();
  serveur.close();
}
const mediane = (v) => { const t = [...v].sort((a, b) => a - b); return t[Math.floor(t.length / 2)]; };
for (const visite of ['premiere', 'deuxieme']) {
  const l = tous.filter((r) => r.visite === visite);
  const total = l.map((r) => Object.values(r.octets).reduce((a, b) => a + b, 0));
  console.log(`${etiquette} ${visite} : mediane ${mediane(l.map((r) => r.ms)).toFixed(0)} ms (${l.map((r) => r.ms.toFixed(0)).join(' / ')}), octets mediane ${mediane(total)}`);
}
