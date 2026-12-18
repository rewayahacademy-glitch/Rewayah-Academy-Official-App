// OUVERTURE-HORS-LIGNE (30/11/2026) : le VRAI web/push_worker.js (et
// web/push_worker_arret.js) charge dans un environnement de service worker
// simule (Node, sans dependance) : caches, onglets, reseau et horloge factices.
// Lance par test/web/worker_ouverture_test.dart ; seul : `node <ce fichier>`.
// Sortie 0 si tout est vert.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const DEPOT = path.resolve(new URL('../..', import.meta.url).pathname);
const ORIGINE = 'https://app.exemple';
let rouges = 0;
const ok = (c, t) => { console.log((c ? 'OK    ' : 'ROUGE ') + t); if (!c) rouges++; };

class ReponseBasique extends Response {
  get type() { return 'basic'; }
}

function reponse(corps, { status = 200, type = 'application/javascript', etag = null } = {}) {
  const h = { 'content-type': type, 'cache-control': 'public, max-age=0, must-revalidate' };
  if (etag) h.etag = etag;
  return new ReponseBasique(status === 304 ? null : corps, { status, headers: h });
}

// Un faux CacheStorage, fidele a ce que le worker utilise.
function fauxCaches() {
  const magasins = new Map();
  const poses = [];
  const cleDe = (q) => (typeof q === 'string' ? new URL(q, ORIGINE).href : q.url).split('#')[0];
  async function figer(r) {
    return { corps: await r.arrayBuffer(), status: r.status, entetes: [...r.headers] };
  }
  const rendre = (e) => new ReponseBasique(e.corps, { status: e.status, headers: e.entetes });
  function cache(nom) {
    const m = magasins.get(nom);
    return {
      match: async (q) => (m.has(cleDe(q)) ? rendre(m.get(cleDe(q))) : undefined),
      put: async (q, r) => { poses.push(cleDe(q)); m.set(cleDe(q), await figer(r)); },
      keys: async () => [...m.keys()].map((url) => ({ url })),
      delete: async (q) => m.delete(cleDe(q)),
    };
  }
  return {
    magasins,
    poses,
    open: async (nom) => { if (!magasins.has(nom)) magasins.set(nom, new Map()); return cache(nom); },
    has: async (nom) => magasins.has(nom),
    keys: async () => [...magasins.keys()],
    delete: async (nom) => magasins.delete(nom),
    match: async (q, opts = {}) => {
      if (opts.cacheName) return magasins.has(opts.cacheName) ? cache(opts.cacheName).match(q) : undefined;
      for (const nom of magasins.keys()) { const r = await cache(nom).match(q); if (r) return r; }
      return undefined;
    },
  };
}

// Le serveur : un dictionnaire de fichiers d'une « mise en production ».
function deploiement(build, { partieChangee = null } = {}) {
  const empreintes = ['AAAA1111aaaa=', 'BBBB2222bbbb=', 'CCCC3333cccc='];
  if (partieChangee !== null) empreintes[partieChangee] = 'ZZZZ9999zzzz=';
  const uris = ['main.dart.js_1.part.js', 'main.dart.js_2.part.js', 'main.dart.js_3.part.js'];
  const main = `/*main ${build}*/var x={deferredPartUris:${JSON.stringify(uris)},deferredPartHashes:${JSON.stringify(empreintes)},deferredLibraryParts:{l_ar:[0],d_page_a:[1],d_page_b:[2]}};`;
  const fichiers = {
    'index.html': ['<!doctype html><title>app ' + build + '</title>', 'text/html; charset=utf-8'],
    'version.json': [JSON.stringify({ app_name: 'r', version: '0.2.0', build_number: String(build) }), 'application/json'],
    'flutter_bootstrap.js': ['/*bootstrap*/', 'application/javascript'],
    'main.dart.js': [main, 'application/javascript'],
    'manifest.json': ['{}', 'application/json'],
    'assets/FontManifest.json': [JSON.stringify([{ family: 'A', fonts: [{ asset: 'assets/fonts/A.ttf' }] }, { family: 'M', fonts: [{ asset: 'fonts/M.otf' }] }]), 'application/json'],
    'assets/AssetManifest.bin.json': ['""', 'application/json'],
    'assets/assets/fonts/A.ttf': ['police A', 'font/ttf'],
    'assets/fonts/M.otf': ['police M', 'font/otf'],
    'assets/assets/fonts/Livre.ttf': ['police du livre', 'font/ttf'],
    'canvaskit/chromium/canvaskit.js': ['/*ck*/', 'application/javascript'],
    'canvaskit/chromium/canvaskit.wasm': ['wasm', 'application/wasm'],
    'assets/assets/flags/fr.png': ['png', 'image/png'],
  };
  uris.forEach((u, i) => {
    fichiers[u] = [`/*part ${i}*/\n(a=>{a["${empreintes[i]}"]=a.current})($__dart_deferred_initializers__);`, 'application/javascript'];
  });
  return fichiers;
}

function environnement({ source, reseau, alive = [], adresse = '/push_worker.js', fenetresOuvertes = null }) {
  const ecouteurs = {};
  const appels = { fetch: [], notifications: [], fenetres: [], desinscrit: 0, prechargement: null };
  const horloge = { t: 1_000_000 };
  class FausseDate extends Date { static now() { return horloge.t; } }
  const caches = fauxCaches();
  const vivants = new Set(alive);
  const contexte = {
    addEventListener: (type, f) => { (ecouteurs[type] ||= []).push(f); },
    caches,
    Response: ReponseBasique,
    Request, Headers, URL, JSON, Promise, Array, Object, String, Error, Date: FausseDate,
    setTimeout, clearTimeout, console,
    navigator: {},
    location: new URL(ORIGINE + adresse),
    skipWaiting: () => Promise.resolve(),
    registration: {
      scope: ORIGINE + '/',
      navigationPreload: {
        enable: async () => { appels.prechargement = true; },
        disable: async () => { appels.prechargement = false; },
      },
      unregister: async () => { appels.desinscrit++; return true; },
      showNotification: async (titre, options) => { appels.notifications.push({ titre, options }); },
    },
    clients: {
      claim: async () => {},
      matchAll: async () => fenetresOuvertes || [...vivants].map((id) => ({ id, url: ORIGINE + '/' })),
      openWindow: async (u) => { appels.fenetres.push(u); },
    },
    fetch: async (q, init = {}) => {
      const url = typeof q === 'string' ? q : q.url;
      const methode = (typeof q === 'string' ? init.method : q.method) || 'GET';
      appels.fetch.push({ url, methode });
      if (!reseau.enLigne) throw new TypeError('Failed to fetch');
      const u = new URL(url);
      if (u.origin !== ORIGINE) throw new TypeError('autre origine');
      let rel = u.pathname.slice(1) || 'index.html';
      const f = reseau.fichiers[rel] || reseau.fichiers['index.html'];
      const etag = 'W/"' + crypto.createHash('md5').update(f[0]).digest('hex') + '"';
      const inm = init.headers && (init.headers['If-None-Match'] || init.headers['if-none-match']);
      if (inm && inm === etag) { appels.fetch[appels.fetch.length - 1].statut = 304; return reponse(null, { status: 304, etag }); }
      return reponse(f[0], { type: f[1], etag });
    },
  };
  contexte.self = contexte;
  vm.createContext(contexte);
  vm.runInContext(source, contexte, { filename: 'push_worker.js' });

  async function evenement(type, champs = {}) {
    const attentes = [];
    let repondu = null;
    const ev = {
      ...champs,
      waitUntil: (p) => attentes.push(Promise.resolve(p)),
      respondWith: (p) => { repondu = Promise.resolve(p); },
    };
    for (const f of ecouteurs[type] || []) f(ev);
    const r = repondu ? await repondu : null;
    // waitUntil peut etre appele pendant la reponse : on attend jusqu'au calme.
    for (let n = 0; n < attentes.length; n++) await attentes[n];
    return r;
  }
  function requete(chemin, { mode = 'cors', methode = 'GET', entetes = {}, origine = ORIGINE } = {}) {
    return { url: new URL(chemin, origine).href, method: methode, mode, headers: new Headers(entetes) };
  }
  return { ecouteurs, appels, caches, horloge, vivants, evenement, requete };
}

async function etatDe(env) {
  const r = await env.caches.match(ORIGINE + '/__rewayah_ouverture_etat', { cacheName: 'rewayah-ouverture-etat' });
  return r ? r.json() : null;
}
async function texte(r) { return r ? r.text() : null; }

const SOURCE = fs.readFileSync(path.join(DEPOT, 'web/push_worker.js'), 'utf8');
const SOURCE_ARRET = fs.readFileSync(path.join(DEPOT, 'web/push_worker_arret.js'), 'utf8');
// La version = « version+build » de version.json et l'ETag de main.dart.js.
const md5 = (t) => crypto.createHash('md5').update(t).digest('hex');
const cleVersion = (build, options) => `0.2.0+${build}-${md5(deploiement(build, options)['main.dart.js'][0])}`;
const VER1 = cleVersion(1);
const VER2 = cleVersion(2, { partieChangee: 1 });
const V1 = 'rewayah-ouverture-v-' + VER1;
const V2 = 'rewayah-ouverture-v-' + VER2;
const ETRANGERS = ['rewayah-livres-v1', 'flutter-app-cache', 'autre-cache'];

// ------------------------------------------------------------------- routage
{
  const reseau = { enLigne: true, fichiers: deploiement(1) };
  const env = environnement({ source: SOURCE, reseau });
  const pas = async (q, t) => ok((await env.evenement('fetch', { request: q, clientId: 'x' })) === null, t);
  await pas(env.requete('https://projet.supabase.co/rest/v1/profils'), 'Supabase (autre origine) : pas servi par le worker');
  await pas(env.requete('https://cdn.livekit.exemple/x.js'), 'autre origine : pas servi');
  await pas(env.requete('/version.json', { methode: 'POST' }), 'POST : pas servi');
  await pas(env.requete('/main.dart.js', { methode: 'HEAD' }), 'HEAD : pas servi');
  await pas(env.requete('/main.dart.js', { entetes: { range: 'bytes=0-10' } }), 'requete Range : pas servie');
  await pas(env.requete('/main.dart.js', { entetes: { authorization: 'Bearer x' } }), 'requete avec Authorization : pas servie');
  await pas(env.requete('/fr/tarifs', { mode: 'navigate' }), 'page du site public /fr/ : pas servie');
  await pas(env.requete('/langue', { mode: 'navigate' }), 'page du site public /langue : pas servie');
  await pas(env.requete('/robots.txt', { mode: 'navigate' }), 'robots.txt : pas servi');
  await pas(env.requete('/rest/v1/x'), 'chemin hors application : pas servi');
  await pas(env.requete('/assets/assets/flags/fr.png?v=2'), 'fichier avec parametre : pas servi');
  await pas(env.requete('/push_worker.js'), 'le fichier du worker : pas servi');
  await pas(env.requete('/livres/coran/medine.json'), 'donnees du moteur des livres (/livres/) : pas servies, laissees au reseau');
  await pas(env.requete('/livres/coran/texte.bin', { mode: 'navigate' }), 'adresse /livres/ ouverte comme page : pas servie');
  await pas(env.requete('/livres/coran', { mode: 'navigate' }), 'adresse /livres/ sans extension ouverte comme page : pas servie');
  ok(env.appels.fetch.length === 0, 'rien de tout cela n\'a declenche de requete du worker');
}

// ------------------------------------------------- parcours complet, versions
{
  const reseau = { enLigne: true, fichiers: deploiement(1) };
  const env = environnement({ source: SOURCE, reseau, alive: ['c1'] });
  for (const n of ETRANGERS) await (await env.caches.open(n)).put(ORIGINE + '/temoin', new ReponseBasique('t'));
  await env.evenement('install', {});
  await env.evenement('activate', {});
  ok(env.appels.prechargement === true, 'activation : prechargement de navigation actif');

  // Premiere visite : l'onglet c1 est ouvert sans worker, il n'a pas de version.
  let r = await env.evenement('fetch', { request: env.requete('/main.dart.js'), clientId: 'c1' });
  ok((await texte(r)).includes('main 1'), 'onglet sans version : le reseau, comme avant');

  // La page demande le remplissage.
  await env.evenement('message', { data: { type: 'rewayah-ouverture-preparer', moteur: 'canvaskit/chromium/', fichiers: [ORIGINE + '/main.dart.js_2.part.js', ORIGINE + '/assets/assets/fonts/Livre.ttf', ORIGINE + '/livres/coran/medine.json', 'https://autre.exemple/x.js', ORIGINE + '/main.dart.js?v=1'] } });
  let etat = await etatDe(env);
  ok(etat && etat.pret === VER1, `version 1 prete (${JSON.stringify(etat && etat.pret)})`);
  const v1 = env.caches.magasins.get(V1);
  const dans = (rel) => v1.has(ORIGINE + '/' + rel);
  ok(['index.html', 'flutter_bootstrap.js', 'main.dart.js', 'version.json', 'manifest.json', 'assets/FontManifest.json', 'canvaskit/chromium/canvaskit.wasm', 'canvaskit/chromium/canvaskit.js'].every(dans), 'essentiels ranges (page, amorce, code, moteur de cet appareil)');
  ok(dans('assets/assets/fonts/A.ttf') && dans('assets/fonts/M.otf'), 'polices du manifeste rangees');
  ok(!dans('assets/assets/fonts/Livre.ttf'), 'police hors manifeste (moteur des livres) jamais rangee par le worker');
  ok(![...v1.keys()].some((k) => k.includes('/livres/')) && !env.appels.fetch.some((f) => f.url.includes('/livres/')), 'donnees /livres/ annoncees par la page : ni telechargees ni rangees');
  ok(dans('main.dart.js_2.part.js'), 'morceau charge par la page range (empreinte verifiee)');
  ok(!dans('main.dart.js_3.part.js'), 'morceau jamais ouvert : pas telecharge');
  ok(env.appels.fetch.every((f) => new URL(f.url).origin === ORIGINE && (f.methode === 'GET' || (f.methode === 'HEAD' && new URL(f.url).pathname === '/main.dart.js'))), 'le worker n\'a demande que des fichiers de la meme origine, en GET (et HEAD main.dart.js pour la version)');

  // Deuxieme ouverture en ligne : la page au reseau, le reste au cache.
  env.vivants.add('c2');
  const avant = env.appels.fetch.length;
  r = await env.evenement('fetch', { request: env.requete('/?code=abc123', { mode: 'navigate' }), resultingClientId: 'c2', preloadResponse: Promise.resolve(undefined) });
  ok((await texte(r)).includes('app 1'), 'navigation en ligne : la page du reseau');
  ok(env.appels.fetch.slice(avant).some((f) => f.url === ORIGINE + '/?code=abc123'), 'lien ?code= : la navigation part au reseau telle quelle');
  const avant2 = env.appels.fetch.length;
  r = await env.evenement('fetch', { request: env.requete('/main.dart.js'), clientId: 'c2' });
  ok((await texte(r)).includes('main 1') && env.appels.fetch.length === avant2, 'onglet c2 : main.dart.js du cache, sans reseau');

  // Hors ligne : la page et le code du cache.
  reseau.enLigne = false;
  env.vivants.add('c3');
  r = await env.evenement('fetch', { request: env.requete('/connexion', { mode: 'navigate' }), resultingClientId: 'c3', preloadResponse: Promise.resolve(undefined) });
  ok((await texte(r)).includes('app 1'), 'hors ligne : la page vient du cache');
  r = await env.evenement('fetch', { request: env.requete('/canvaskit/chromium/canvaskit.wasm'), clientId: 'c3' });
  ok(r && r.status === 200, 'hors ligne : le moteur vient du cache');
  r = await env.evenement('fetch', { request: env.requete('/version.json?v=123'), clientId: 'c3' });
  ok((await texte(r)).includes('"1"'), 'hors ligne : version.json (avec parametre) du cache');

  // Nouvelle mise en production (2), le morceau 2 change.
  reseau.enLigne = true;
  reseau.fichiers = deploiement(2, { partieChangee: 1 });
  env.vivants.add('c4');
  r = await env.evenement('fetch', { request: env.requete('/', { mode: 'navigate' }), resultingClientId: 'c4', preloadResponse: Promise.resolve(undefined) });
  etat = await etatDe(env);
  ok(etat.clients.c4 && etat.clients.c4.v === VER2, 'nouvelle mise en production : le nouvel onglet prend la 2 des cette ouverture');
  r = await env.evenement('fetch', { request: env.requete('/main.dart.js'), clientId: 'c4' });
  ok((await texte(r)).includes('main 2'), 'onglet c4 : le code de la 2');
  r = await env.evenement('fetch', { request: env.requete('/main.dart.js'), clientId: 'c2' });
  ok((await texte(r)).includes('main 1'), 'onglet c2, reste ouvert : toujours le code de la 1');
  // c2 (version 1) demande un morceau absent de son cache : le reseau rend
  // celui de la 2, qui ne doit pas entrer dans la 1.
  await env.evenement('fetch', { request: env.requete('/main.dart.js_3.part.js'), clientId: 'c2' });
  ok(env.caches.magasins.get(V1).has(ORIGINE + '/main.dart.js_3.part.js'), 'morceau identique dans les deux versions (meme empreinte) : accepte dans la 1');
  r = await env.evenement('fetch', { request: env.requete('/main.dart.js_2.part.js'), clientId: 'c4' });
  ok((await texte(r)).includes('ZZZZ9999zzzz='), 'onglet c4 : le morceau change de la 2');
  ok(env.caches.magasins.get(V2).has(ORIGINE + '/main.dart.js_2.part.js'), 'morceau de la 2 range dans la 2 (empreinte attendue)');
  ok((await texte(await env.caches.match(ORIGINE + '/main.dart.js_2.part.js', { cacheName: V1 }))).includes('BBBB2222bbbb='), 'la 1 garde son propre morceau, jamais celui de la 2');
  // Un morceau d'une autre version qui arrive pour un onglet de la 1 : refuse.
  reseau.fichiers['main.dart.js_1.part.js'][0] = '/*x*/\n(a=>{a["MAUVAISE0000="]=a.current})($__dart_deferred_initializers__);';
  env.caches.magasins.get(V1).delete(ORIGINE + '/main.dart.js_1.part.js');
  await env.evenement('fetch', { request: env.requete('/main.dart.js_1.part.js'), clientId: 'c2' });
  ok(!env.caches.magasins.get(V1).has(ORIGINE + '/main.dart.js_1.part.js'), 'morceau a la mauvaise empreinte : jamais range');
  reseau.fichiers = deploiement(2, { partieChangee: 1 });

  // Remplissage de la 2 depuis la 1 : les fichiers inchanges ne sont pas retelecharges (304).
  const avantRemplir = env.appels.fetch.length;
  await env.evenement('message', { data: { type: 'rewayah-ouverture-preparer', moteur: 'canvaskit/chromium/', fichiers: [] } });
  etat = await etatDe(env);
  ok(etat.pret === VER2, 'version 2 prete');
  ok(env.caches.magasins.get(V2).has(ORIGINE + '/main.dart.js_2.part.js'), 'les ecrans deja ouverts dans la 1 sont repris dans la 2');
  ok(env.caches.has(V1) && (await env.caches.has(V1)), 'la 1 est gardee tant que ses onglets sont ouverts');
  const remplissage = env.appels.fetch.slice(avantRemplir);
  const reutilises = remplissage.filter((f) => f.statut === 304).map((f) => new URL(f.url).pathname);
  ok(reutilises.includes('/canvaskit/chromium/canvaskit.wasm') && reutilises.includes('/assets/assets/fonts/A.ttf'), `remplissage de la 2 : ${remplissage.length} requetes, fichiers inchanges repris de la 1 sans les retelecharger (304 : ${reutilises.join(' ')})`);
  ok((await texte(await env.caches.match(ORIGINE + '/canvaskit/chromium/canvaskit.wasm', { cacheName: V2 }))) === 'wasm', 'le moteur repris est bien dans la 2');

  // Les onglets de la 1 se ferment ; apres le delai de naissance, la 1 part.
  env.vivants.delete('c1'); env.vivants.delete('c2'); env.vivants.delete('c3');
  env.horloge.t += 120000;
  env.vivants.add('c5');
  await env.evenement('fetch', { request: env.requete('/', { mode: 'navigate' }), resultingClientId: 'c5', preloadResponse: Promise.resolve(undefined) });
  const noms = await env.caches.keys();
  ok(!noms.includes(V1), `ancienne version supprimee (${noms.join(', ')})`);
  ok(noms.includes(V2), 'version courante gardee');
  ok(ETRANGERS.every((n) => noms.includes(n)), 'caches etrangers (livres, Flutter, autre) jamais supprimes');
  etat = await etatDe(env);
  ok(!etat.clients.c1 && !etat.clients.c2 && etat.clients.c5, 'epingles des onglets fermes retirees, celle du nouvel onglet gardee');
  ok(!JSON.stringify(etat).match(/code|abc123|token|@/), 'l\'etat garde ne contient rien du lien ni de la personne');

  // Mise en production pendant le remplissage : rien n'est declare pret.
  env.horloge.t += 61000;
  reseau.fichiers = deploiement(3);
  const fetchOrig = env.appels.fetch.length;
  let bascule = false;
  const reseauAvant = reseau.fichiers;
  // Apres le premier version.json, on bascule sur la 4.
  const vjson = reseau.fichiers['version.json'];
  Object.defineProperty(reseau.fichiers, 'version.json', {
    get() { if (!bascule) { bascule = true; return vjson; } return deploiement(4)['version.json']; },
  });
  await env.evenement('message', { data: { type: 'rewayah-ouverture-preparer', moteur: 'canvaskit/chromium/', fichiers: [] } });
  etat = await etatDe(env);
  ok(etat.pret === VER2, `mise en production pendant le remplissage : la 3 n'est pas declaree prete (pret = ${etat.pret})`);
  ok(!(await env.caches.keys()).some((n) => n.startsWith('rewayah-ouverture-v-0.2.0+3-')), 'et son cache incomplet est jete');
  void reseauAvant; void fetchOrig;
}

// ------------------------------------------------ installation par version
{
  const reseau = { enLigne: true, fichiers: deploiement(1) };
  const env = environnement({ source: SOURCE, reseau, alive: ['c1'], adresse: '/push_worker.js?v=0.2.0%2B1-abc&m=chromium' });
  // Un script deja range pendant que la page tournait (hors installation).
  await (await env.caches.open(V1)).put(ORIGINE + '/main.dart.js', reponse(deploiement(1)['main.dart.js'][0]));
  const avant = env.caches.poses.length;
  await env.evenement('install', {});
  const etat = await etatDe(env);
  ok(etat && etat.pret === VER1, `installation de « push_worker.js?v=...&m=chromium » : la version est prete a la fin de l'installation (${etat && etat.pret})`);
  const v1 = env.caches.magasins.get(V1);
  ok(v1.has(ORIGINE + '/canvaskit/chromium/canvaskit.wasm') && v1.has(ORIGINE + '/canvaskit/chromium/canvaskit.js'), 'le moteur de l\'adresse (m=chromium) est range pendant l\'installation');
  const reposes = env.caches.poses.slice(avant).filter((u) => u === ORIGINE + '/main.dart.js');
  ok(reposes.length === 1, `le script deja range est range de nouveau pendant l'installation, une fois (cache de code de Chromium) (${reposes.length})`);
  const env2 = environnement({ source: SOURCE, reseau: { enLigne: false, fichiers: deploiement(1) }, adresse: '/push_worker.js?v=x&m=chromium' });
  let echec = null;
  try { await env2.evenement('install', {}); } catch (e) { echec = e; }
  ok(echec === null, 'installation sans reseau : jamais d\'echec (le push en depend)');
}

// ------------------------------------------------------------ push inchange
{
  const env = environnement({ source: SOURCE, reseau: { enLigne: true, fichiers: deploiement(1) } });
  await env.evenement('push', { data: { json: () => ({ titre: 'Rewayah Academy', texte: '3 nouvelles candidatures.', destination: '/admin/personnes/candidatures', tag: 'candidatures' }) } });
  const n = env.appels.notifications[0];
  ok(n && n.titre === 'Rewayah Academy' && n.options.body === '3 nouvelles candidatures.' && n.options.tag === 'candidatures' && n.options.renotify === true, 'push : titre, texte, etiquette');
  ok(n && n.options.data.destination === '/admin/personnes/candidatures', 'push : destination gardee');
  await env.evenement('push', { data: { json: () => ({ texte: 'x', destination: 'https://ailleurs.exemple/piege' }) } });
  ok(env.appels.notifications[1].options.data.destination === '/' && env.appels.notifications[1].titre === 'Rewayah Academy', 'push : adresse hors application ramenee a « / », titre par defaut');
  await env.evenement('notificationclick', { notification: { close() {}, data: { destination: '/messages' } } });
  ok(env.appels.fenetres[0] === ORIGINE + '/#/messages', `toucher sans fenetre ouverte : ouvre ${env.appels.fenetres[0]}`);
}

// ------------------------------------- H19-E : alerte touchee, appli ouverte
{
  // Une fenetre qui ne sait que recevoir un message : focus sans fenetre
  // rendue (null), ou focus refuse.
  function fenetre({ focus, navigate } = {}) {
    const f = { url: ORIGINE + '/#/admin', messages: [], navigations: [] };
    f.postMessage = (m) => { f.messages.push(m); };
    f.focus = focus || (async () => f);
    if (navigate !== undefined) f.navigate = navigate(f);
    return f;
  }
  const alerte = { notification: { close() {}, data: { destination: '/enseignant/journee' } } };

  let f = fenetre({ navigate: (f) => async (u) => { f.navigations.push(u); return f; } });
  let env = environnement({ source: SOURCE, reseau: { enLigne: true, fichiers: deploiement(1) }, fenetresOuvertes: [f] });
  await env.evenement('notificationclick', alerte);
  ok(f.navigations[0] === ORIGINE + '/#/enseignant/journee' && f.messages.length === 0, 'H19-E : la fenetre ouverte navigue vers la cible, sans message en double');

  f = fenetre({ focus: async () => null, navigate: (f) => async (u) => { f.navigations.push(u); return f; } });
  env = environnement({ source: SOURCE, reseau: { enLigne: true, fichiers: deploiement(1) }, fenetresOuvertes: [f] });
  await env.evenement('notificationclick', alerte);
  ok(f.navigations[0] === ORIGINE + '/#/enseignant/journee', 'H19-E : focus sans fenetre rendue : la fenetre trouvee navigue quand meme');

  f = fenetre({ navigate: () => async () => { throw new TypeError('non controlee'); } });
  env = environnement({ source: SOURCE, reseau: { enLigne: true, fichiers: deploiement(1) }, fenetresOuvertes: [f] });
  await env.evenement('notificationclick', alerte);
  ok(f.messages.length === 1 && f.messages[0].type === 'rewayah-push-ouvrir' && f.messages[0].destination === '/enseignant/journee', 'H19-E : navigation refusee : la fenetre recoit l adresse par message');

  f = fenetre({});
  env = environnement({ source: SOURCE, reseau: { enLigne: true, fichiers: deploiement(1) }, fenetresOuvertes: [f] });
  await env.evenement('notificationclick', alerte);
  ok(f.messages.length === 1 && f.messages[0].destination === '/enseignant/journee', 'H19-E : fenetre sans navigate : l adresse par message');

  f = fenetre({ focus: async () => { throw new Error('refuse'); } });
  env = environnement({ source: SOURCE, reseau: { enLigne: true, fichiers: deploiement(1) }, fenetresOuvertes: [f] });
  await env.evenement('notificationclick', alerte);
  ok(f.messages.length === 1 && env.appels.fenetres.length === 0, 'H19-E : focus refuse : l adresse par message, aucune seconde fenetre');
}

// ------------------------------------------------------- interrupteur doux
{
  const env = environnement({ source: SOURCE.replace('var MISE_EN_CACHE = true;', 'var MISE_EN_CACHE = false;'), reseau: { enLigne: true, fichiers: deploiement(1) } });
  for (const n of [...ETRANGERS, V1, V2, 'rewayah-ouverture-etat']) await (await env.caches.open(n)).put(ORIGINE + '/temoin', new ReponseBasique('t'));
  await env.evenement('install', {});
  await env.evenement('activate', {});
  const noms = await env.caches.keys();
  ok(!noms.some((n) => n.startsWith('rewayah-ouverture-')), `interrupteur doux : caches de l'ouverture vides (${noms.join(', ')})`);
  ok(ETRANGERS.every((n) => noms.includes(n)), 'interrupteur doux : caches etrangers intacts');
  ok(!env.ecouteurs.fetch, 'interrupteur doux : aucun ecouteur fetch (aucune requete ne passe par le worker)');
  ok(env.appels.prechargement === false, 'interrupteur doux : prechargement de navigation coupe');
  ok(env.appels.desinscrit === 0 && env.ecouteurs.push, 'interrupteur doux : le worker reste, le push aussi');
}

// ------------------------------------------------------ interrupteur total
{
  const env = environnement({ source: SOURCE_ARRET, reseau: { enLigne: true, fichiers: deploiement(1) } });
  for (const n of [...ETRANGERS, V1, V2, 'rewayah-ouverture-etat']) await (await env.caches.open(n)).put(ORIGINE + '/temoin', new ReponseBasique('t'));
  await env.evenement('install', {});
  await env.evenement('activate', {});
  const noms = await env.caches.keys();
  ok(!noms.some((n) => n.startsWith('rewayah-ouverture-')), `interrupteur total : caches de l'ouverture vides (${noms.join(', ')})`);
  ok(ETRANGERS.every((n) => noms.includes(n)), 'interrupteur total : caches etrangers intacts');
  ok(env.appels.desinscrit === 1, 'interrupteur total : le worker se desinscrit');
  ok(!env.ecouteurs.fetch, 'interrupteur total : aucun ecouteur fetch');
}

console.log(rouges === 0 ? 'TOUT VERT' : `${rouges} ROUGE(S)`);
process.exit(rouges === 0 ? 0 : 1);
