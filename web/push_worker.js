// Le SEUL service worker de l'application, a la portee « ./ » (un navigateur
// n'en accepte qu'un par portee). Deux metiers, dans ce meme fichier :
//
// 1. PUSH-1 (07/11/2026, DECISION-PUSH-2026-11-01 §3.5) : il affiche un push
//    recu et, au toucher, ouvre la page concernee de l'application. Inchange.
// 2. OUVERTURE-HORS-LIGNE (directeur, 30/11/2026) : il garde le code de
//    l'application sur l'appareil, pour une deuxieme ouverture quasi
//    instantanee et une ouverture sans reseau. Detail, preuves et
//    interrupteurs : docs/current/OUVERTURE-HORS-LIGNE.md.
//
// Regles de la mise en cache (verifiees par test/web/worker_ouverture_test.dart) :
// - seulement des fichiers statiques de l'application, de la MEME origine, en
//   GET, sans parametre (sauf version.json), sans en-tete Range ni
//   Authorization : jamais Supabase, LiveKit, R2, Turnstile, Sentry ni un
//   autre site, jamais une reponse qui depend du compte ; le site public
//   servi par le meme deploiement (/fr/, /ar/, ...) n'est jamais touche ;
// - la page (index.html) et version.json : reseau d'abord, cache si le
//   reseau ne repond pas dans DELAI_RESEAU ; le reste : cache d'abord ;
// - une version par cache (« rewayah-ouverture-v-<version+build> », lue dans
//   version.json) ; chaque onglet garde la version avec laquelle il s'est
//   ouvert, jusqu'a sa fermeture (un morceau differe d'une autre version
//   casserait l'ecran) ; une nouvelle mise en production est servie des la
//   premiere ouverture en ligne qui la voit, jamais de rechargement force ;
// - il ne supprime que ses propres caches (prefixe « rewayah-ouverture- ») :
//   jamais celui du moteur des livres (« rewayah-livres-v1 ») ni un autre ;
// - il ne lit ni n'ecrit rien du compte : ni cookie, ni localStorage, ni
//   reponse de l'API. La connexion, la deconnexion, le lien de connexion
//   (?code= ou fragment) et le changement de compte passent tels quels.
//
// Charge utile du push (fonction Edge push-envoi, chiffree pour cet appareil) :
//   { titre, texte, destination, tag }
// Le texte ne contient jamais de nom, de montant ni de motif (garde-cap,
// 07/11) : le detail se lit dans l'application, apres connexion.
'use strict';

// INTERRUPTEUR DOUX : `false` coupe toute mise en cache (les caches de ce
// worker sont vides a son activation, plus aucune requete n'est servie par
// lui) et garde les notifications push. L'interrupteur total, qui desinscrit
// aussi le worker : web/push_worker_arret.js.
var MISE_EN_CACHE = true;

var PREFIXE = 'rewayah-ouverture-';
var PREFIXE_VERSION = PREFIXE + 'v-';
var CACHE_ETAT = PREFIXE + 'etat';
// Le reseau a ce temps pour rendre la page et version.json, puis le cache
// repond (reseau lent ou absent).
var DELAI_RESEAU = 3000;
// Pour remplir une version en arriere-plan, un reseau lent a plus de temps.
var DELAI_PREPARATION = 15000;
// Une version lue sur le reseau sert encore ce temps (une lecture par ouverture).
var MEMO_VERSION = 60000;
var SIMULTANES = 3;
// Un onglet garde sa version tant qu'il est ouvert ; tout juste ouvert, le
// navigateur ne le liste pas encore : son epingle tient ce temps sans lui.
var DUREE_NAISSANCE = 60000;

self.addEventListener('install', function (event) {
  self.skipWaiting();
  if (!MISE_EN_CACHE) return;
  if (event.addRoutes) {
    // Chromium : les requetes vers un autre site ou autres que GET ne
    // reveillent meme pas le worker (API de routage statique). Ailleurs, ou
    // si le navigateur refuse ces regles, le filtre de `fetch` fait le meme
    // tri.
    try {
      event.waitUntil(event.addRoutes(routesDirectes()).catch(function () {}));
    } catch (e) { /* le filtre de fetch suffit */ }
  }
  // Une installation par version (web/push_client.js inscrit
  // « push_worker.js?v=<version>&m=<moteur> ») : la version se range PENDANT
  // l'installation. Chromium ne prepare le code compile d'un script (cache de
  // code V8) en arriere-plan que pour un script range a ce moment-la ; sinon,
  // la premiere ouverture servie par le cache le compile et le range, plus
  // lentement (mesure : 5,2 s contre 3,0 s, processeur ralenti 4 fois). Jamais
  // d'echec : sans reseau, le worker s'installe quand meme (le push en depend).
  event.waitUntil(preparer(moteurDeLAdresse(), true).catch(function () {}));
});

self.addEventListener('activate', function (event) {
  event.waitUntil(
    Promise.all([
      self.clients.claim(),
      MISE_EN_CACHE ? prechargementNavigation(true) : couperMiseEnCache()
    ]).then(function () {
      return MISE_EN_CACHE ? nettoyer() : undefined;
    }).catch(function () {})
  );
});

// Une destination de l'application : un chemin interne, jamais une adresse
// d'un autre site.
function cheminSur(destination) {
  if (typeof destination !== 'string') return '/';
  if (!/^\/[A-Za-z0-9\-_/]*$/.test(destination) || destination.indexOf('//') === 0) return '/';
  return destination;
}

// L'application route sur le fragment : /#/chemin.
function adresseDe(destination) {
  return new URL('./#' + cheminSur(destination), self.registration.scope).href;
}

self.addEventListener('push', function (event) {
  var donnees = {};
  try {
    donnees = event.data ? event.data.json() : {};
  } catch (e) {
    donnees = {};
  }
  var titre = typeof donnees.titre === 'string' && donnees.titre ? donnees.titre : 'Rewayah Academy';
  var options = {
    body: typeof donnees.texte === 'string' ? donnees.texte : '',
    icon: new URL('icons/Icon-192.png', self.registration.scope).href,
    badge: new URL('icons/Icon-maskable-192.png', self.registration.scope).href,
    data: { destination: cheminSur(donnees.destination) }
  };
  // Une etiquette remplace l'alerte precedente du meme sujet (« N nouvelles
  // candidatures a examiner ») et la fait de nouveau sonner.
  if (typeof donnees.tag === 'string' && donnees.tag) {
    options.tag = donnees.tag;
    options.renotify = true;
  }
  event.waitUntil(self.registration.showNotification(titre, options));
});

// H19-E (18/12/2026, rapport H19 enseignant S1-1) : l'application deja
// ouverte recoit l'adresse de l'alerte ; elle l'ouvre comme un geste
// volontaire (sonde de push_client.js), dans l'espace de la cible. Si la
// fenetre ne peut pas naviguer (focus refuse ou sans fenetre rendue, pas de
// navigate, navigation refusee), on lui ecrit l'adresse : elle y va seule.
// Avant, un focus sans fenetre rendue laissait le toucher sans effet.
self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  var destination = (event.notification.data && event.notification.data.destination) || '/';
  var adresse = adresseDe(destination);
  function prevenir(fenetre) {
    try {
      fenetre.postMessage({ type: 'rewayah-push-ouvrir', destination: cheminSur(destination) });
    } catch (e) {
      // La fenetre s'est fermee entre-temps : rien a faire.
    }
  }
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (fenetres) {
      for (var i = 0; i < fenetres.length; i++) {
        var f = fenetres[i];
        if (new URL(f.url).origin === self.location.origin && 'focus' in f) {
          return f.focus().then(function (ouverte) {
            var cible = ouverte || f;
            if ('navigate' in cible) {
              return cible.navigate(adresse).then(function (apres) {
                if (!apres) prevenir(cible);
              }, function () {
                prevenir(cible);
              });
            }
            prevenir(cible);
            return undefined;
          }, function () {
            prevenir(f);
          });
        }
      }
      return self.clients.openWindow(adresse);
    })
  );
});


// ---------------------------------------------------------------------------
// OUVERTURE-HORS-LIGNE : la mise en cache.
// ---------------------------------------------------------------------------

var PORTEE = self.registration.scope;
var BASE = new URL(PORTEE).pathname;
var CLE_ETAT = new URL('__rewayah_ouverture_etat', PORTEE).href;

// Les fichiers de l'application ; tout le reste de l'origine passe sans lui.
var FICHIERS = [
  'index.html', 'flutter_bootstrap.js', 'main.dart.js', 'manifest.json',
  'version.json', 'favicon.png', 'favicon.svg', 'push_client.js',
  'drift_worker.js', 'sqlite3.wasm'
];
// Le site public, construit dans le meme deploiement (site-public/langues.py,
// NOMS ; site-public/build_site.py) : ses pages ne sont jamais servies par ce
// worker, meme hors ligne.
var RACINES_SITE = [
  'fr', 'ar', 'en', 'es', 'pt', 'langue', 'langue.html', 'robots.txt',
  'sitemap.xml', '.well-known', '404.html'
];
// Ce qu'une ouverture hors ligne exige, avec les polices de
// assets/FontManifest.json (sans elles, Flutter ne dessine pas sa premiere
// image) et le moteur de rendu de cet appareil.
var ESSENTIELS = [
  'index.html', 'flutter_bootstrap.js', 'main.dart.js', 'manifest.json',
  'version.json', 'assets/FontManifest.json', 'assets/AssetManifest.bin.json'
];
var UTILES = [
  'favicon.png', 'favicon.svg', 'push_client.js', 'drift_worker.js',
  'sqlite3.wasm', 'icons/Icon-192.png', 'icons/Icon-512.png',
  'icons/Icon-maskable-192.png', 'icons/Icon-maskable-512.png'
];
var MORCEAU = /^main\.dart\.js_\d+\.part\.js$/;

// La variante du moteur de rendu de cet appareil, donnee par la page dans
// l'adresse du worker (« m=chromium » ou « m=complet »).
function moteurDeLAdresse() {
  var m = new URL(self.location.href).searchParams.get('m');
  var base = m === 'chromium' ? 'canvaskit/chromium/' : m === 'complet' ? 'canvaskit/' : null;
  return base ? [base + 'canvaskit.js', base + 'canvaskit.wasm'] : [];
}

function routesDirectes() {
  var ici = new URL(PORTEE);
  return [
    {
      condition: { not: { urlPattern: new URLPattern({ protocol: ici.protocol.replace(':', ''), hostname: ici.hostname, port: ici.port }) } },
      source: 'network'
    },
    { condition: { not: { requestMethod: 'GET' } }, source: 'network' }
  ];
}

function prechargementNavigation(activer) {
  var p = self.registration.navigationPreload;
  if (!p) return Promise.resolve();
  return (activer ? p.enable() : p.disable()).catch(function () {});
}

// Interrupteur doux : plus rien en cache, plus rien de servi.
function couperMiseEnCache() {
  return Promise.all([
    prechargementNavigation(false),
    caches.keys().then(function (noms) {
      return Promise.all(noms.filter(estCacheAMoi).map(function (n) { return caches.delete(n); }));
    })
  ]);
}

function estCacheAMoi(nom) {
  return typeof nom === 'string' && nom.indexOf(PREFIXE) === 0;
}

function nomCache(version) {
  return PREFIXE_VERSION + version;
}

// Le chemin dans la portee (« », « main.dart.js », « assets/... »), ou null.
function relatif(url) {
  if (url.origin !== self.location.origin) return null;
  if (url.pathname.indexOf(BASE) !== 0) return null;
  var rel = url.pathname.substring(BASE.length);
  try {
    rel = decodeURIComponent(rel);
  } catch (e) {
    return null;
  }
  if (rel.indexOf('..') >= 0 || rel.indexOf('//') >= 0) return null;
  return rel;
}

// Les donnees du moteur des livres (web/livres/ : texte du Coran, mise en
// page ; LIVRES-2) ne sont jamais prechargees ni gardees par ce worker : le
// moteur les garde lui-meme (« rewayah-livres-v1 »), au bon moment. Elles
// passent au reseau sans lui.
var RACINES_HORS = ['livres'];

function estFichierApplication(rel) {
  if (RACINES_HORS.indexOf(rel.split('/')[0]) >= 0) return false;
  if (FICHIERS.indexOf(rel) >= 0 || MORCEAU.test(rel)) return true;
  return /^(assets|canvaskit|icons)\/[^?#]+$/.test(rel);
}

function estPageApplication(rel) {
  if (rel === '' || rel === 'index.html') return true;
  var morceaux = rel.split('/');
  if (RACINES_SITE.indexOf(morceaux[0]) >= 0 || RACINES_HORS.indexOf(morceaux[0]) >= 0) return false;
  return morceaux[morceaux.length - 1].indexOf('.') < 0;
}

function estPolice(rel) {
  return /\.(ttf|otf|woff2?)$/i.test(rel);
}

function cle(rel) {
  return new URL(rel, PORTEE).href;
}

// Une reponse qu'on peut garder : un fichier statique entier de la meme
// origine. Le serveur rend index.html (200, text/html) pour un fichier
// absent : refuse, sauf pour la page elle-meme.
function gardable(rel, reponse) {
  if (!reponse || reponse.status !== 200 || reponse.type !== 'basic' || reponse.redirected) return false;
  if (/no-store|private/i.test(reponse.headers.get('cache-control') || '')) return false;
  if ((reponse.headers.get('vary') || '').indexOf('*') >= 0) return false;
  var type = reponse.headers.get('content-type') || '';
  if (rel === 'index.html') return /text\/html/i.test(type);
  return !/text\/html/i.test(type);
}

function avecDelai(promesse, ms) {
  return new Promise(function (resoudre, rejeter) {
    var minuterie = setTimeout(function () { rejeter(new Error('delai')); }, ms);
    promesse.then(function (v) {
      clearTimeout(minuterie);
      resoudre(v);
    }, function (e) {
      clearTimeout(minuterie);
      rejeter(e);
    });
  });
}

// La version servie, comme lib/core/version/nouvelle_version.dart
// (empreinteServie) : « version+build_number » de version.json ET l'ETag de
// main.dart.js. Un build qui garderait le meme numero (vu en production
// jusqu'au 03/11/2026, RECHARGE-1) change quand meme de version des que son
// code change.
function empreinteVersion(texte, etag) {
  try {
    var j = JSON.parse(texte);
    if (!j || typeof j !== 'object') return null;
    if (j.version == null && j.build_number == null) return null;
    var code = String(etag || '').replace(/[^A-Za-z0-9]/g, '').slice(-32);
    if (!code) return null;
    var v = String(j.version == null ? '' : j.version) + '+' + String(j.build_number == null ? '' : j.build_number) + '-' + code;
    return /^[A-Za-z0-9._+-]{1,80}$/.test(v) ? v : null;
  } catch (e) {
    return null;
  }
}

var memoVersion = null;

// La version en ligne, ou null (hors ligne, lent, illisible).
function lireVersionReseau(delai, fraiche) {
  if (!fraiche && memoVersion && Date.now() - memoVersion.quand < MEMO_VERSION) {
    return Promise.resolve(memoVersion.valeur);
  }
  return avecDelai(
    Promise.all([
      fetch(cle('version.json'), { cache: 'no-store', credentials: 'same-origin' }).then(function (r) {
        return r.ok ? r.text() : null;
      }),
      fetch(cle('main.dart.js'), { method: 'HEAD', cache: 'no-store', credentials: 'same-origin' }).then(function (r) {
        return r.ok ? r.headers.get('etag') : null;
      })
    ]),
    delai
  ).then(function (r) {
    var v = r[0] == null ? null : empreinteVersion(r[0], r[1]);
    if (v) memoVersion = { valeur: v, quand: Date.now() };
    return v;
  }, function () {
    return null;
  });
}

// L'etat partage par les versions successives du worker : la derniere
// version complete (`pret`), la derniere vue en ligne (`reseau`) et la
// version de chaque onglet ouvert (`clients` : l'identifiant d'onglet donne
// par le navigateur, rien de la personne).
var etat = null;
var etatLu = null;
var ecriture = Promise.resolve();

function lireEtat() {
  if (!etatLu) {
    etatLu = caches.open(CACHE_ETAT).then(function (c) {
      return c.match(CLE_ETAT);
    }).then(function (r) {
      return r ? r.json() : null;
    }).catch(function () {
      return null;
    }).then(function (brut) {
      etat = {
        pret: brut && typeof brut.pret === 'string' ? brut.pret : null,
        reseau: brut && typeof brut.reseau === 'string' ? brut.reseau : null,
        clients: {}
      };
      var lus = brut && brut.clients && typeof brut.clients === 'object' ? brut.clients : {};
      Object.keys(lus).forEach(function (id) {
        var p = lus[id];
        if (p && typeof p.v === 'string' && typeof p.t === 'number') etat.clients[id] = p;
      });
      return etat;
    });
  }
  return etatLu;
}

function ecrireEtat() {
  ecriture = ecriture.then(function () {
    return caches.open(CACHE_ETAT).then(function (c) {
      return c.put(CLE_ETAT, new Response(JSON.stringify(etat), { headers: { 'content-type': 'application/json' } }));
    });
  }).catch(function () {});
  return ecriture;
}

function versionDe(e, idClient) {
  var p = idClient ? e.clients[idClient] : null;
  return p ? p.v : null;
}

function epingler(idClient, version) {
  if (!idClient || !version || versionDe(etat, idClient) === version) return Promise.resolve();
  etat.clients[idClient] = { v: version, t: Date.now() };
  return ecrireEtat();
}

// Supprime les versions dont plus aucun onglet ne se sert. Ne touche qu'aux
// caches « rewayah-ouverture-v-* ». Un onglet tout juste ouvert n'est pas
// encore dans la liste du navigateur : son epingle a DUREE_NAISSANCE de
// grace.
function nettoyer() {
  return Promise.all([lireEtat(), self.clients.matchAll({ includeUncontrolled: true, type: 'all' })]).then(function (r) {
    var e = r[0];
    var vivants = {};
    r[1].forEach(function (c) { vivants[c.id] = true; });
    var change = false;
    var maintenant = Date.now();
    Object.keys(e.clients).forEach(function (id) {
      if (!vivants[id] && maintenant - e.clients[id].t > DUREE_NAISSANCE) {
        delete e.clients[id];
        change = true;
      }
    });
    var gardees = {};
    if (e.pret) gardees[nomCache(e.pret)] = true;
    if (e.reseau) gardees[nomCache(e.reseau)] = true;
    Object.keys(e.clients).forEach(function (id) { gardees[nomCache(e.clients[id].v)] = true; });
    return caches.keys().then(function (noms) {
      return Promise.all(noms.filter(function (n) {
        return n.indexOf(PREFIXE_VERSION) === 0 && !gardees[n];
      }).map(function (n) {
        delete plans[n];
        return caches.delete(n);
      }));
    }).then(function () {
      return change ? ecrireEtat() : undefined;
    });
  }).catch(function () {});
}

// Le plan des morceaux differes d'une version, lu dans son main.dart.js
// (dart2js) : l'empreinte attendue de chaque morceau, et les morceaux de
// chaque bibliotheque differee (« d_candidatures_page », « l_ar »...), noms
// stables d'une version a l'autre.
var plans = {};

function lireTexte(nom, rel) {
  return caches.match(cle(rel), { cacheName: nom, ignoreVary: true }).then(function (r) {
    return r ? r.text() : '';
  }).catch(function () { return ''; });
}

function tableauApres(texte, marque) {
  var i = texte.indexOf(marque);
  if (i < 0) return null;
  var debut = texte.indexOf('[', i);
  var fin = texte.indexOf(']', debut);
  if (debut < 0 || fin < 0) return null;
  try {
    var t = JSON.parse(texte.substring(debut, fin + 1));
    return Array.isArray(t) ? t : null;
  } catch (e) {
    return null;
  }
}

function analyserPlan(texte) {
  var adresses = tableauApres(texte, 'deferredPartUris:');
  var empreintes = tableauApres(texte, 'deferredPartHashes:');
  if (!adresses || !empreintes || adresses.length !== empreintes.length) return null;
  var plan = { empreintes: {}, bibliotheques: {} };
  adresses.forEach(function (a, i) { plan.empreintes[a] = empreintes[i]; });
  var bloc = /deferredLibraryParts:\{([^}]*)\}/.exec(texte);
  if (bloc) {
    var re = /([A-Za-z0-9_$]+):\[([0-9,]*)\]/g;
    var m;
    while ((m = re.exec(bloc[1])) !== null) {
      plan.bibliotheques[m[1]] = m[2] ? m[2].split(',').map(function (n) { return adresses[+n]; }).filter(Boolean) : [];
    }
  }
  return plan;
}

function planDe(nom) {
  if (plans[nom]) return plans[nom];
  var p = lireTexte(nom, 'main.dart.js').then(function (t) { return t ? analyserPlan(t) : null; });
  plans[nom] = p;
  p.then(function (plan) { if (!plan) delete plans[nom]; });
  return p;
}

// L'empreinte qu'un morceau declare en derniere ligne
// (`a["<empreinte>"]=a.current`).
function empreinteMorceau(texte) {
  var m = /\["([A-Za-z0-9+/=]+)"\]=[A-Za-z_$][\w$]*\.current\}\)\(\$__dart_deferred_initializers__\);?\s*$/.exec(texte.slice(-400));
  return m ? m[1] : null;
}

// Range `reponse` dans la version `nom`. Un morceau differe n'y entre que si
// son empreinte est celle qu'attend le main.dart.js de cette version : un
// morceau d'une autre mise en production n'y entre jamais.
function ranger(nom, rel, reponse) {
  var verifie = MORCEAU.test(rel)
    ? Promise.all([planDe(nom), reponse.clone().text()]).then(function (r) {
      return !!(r[0] && r[0].empreintes[rel] && r[0].empreintes[rel] === empreinteMorceau(r[1]));
    })
    : Promise.resolve(true);
  return verifie.then(function (ok) {
    if (!ok) return false;
    return caches.open(nom).then(function (c) { return c.put(cle(rel), reponse); }).then(function () { return true; });
  }).catch(function () { return false; });
}

// Le reseau, en reutilisant le fichier d'une version precedente quand le
// serveur dit qu'il n'a pas change (meme ETag, 304) : une mise a jour ne
// telecharge que ce qui a change.
function telecharger(rel, ancienCache, priorite) {
  var adresse = cle(rel);
  var ancien = ancienCache ? caches.match(adresse, { cacheName: ancienCache, ignoreVary: true }) : Promise.resolve(undefined);
  return ancien.then(function (a) {
    var etag = a && a.headers.get('etag');
    if (etag) {
      return fetch(adresse, {
        headers: { 'If-None-Match': etag },
        cache: 'no-store',
        credentials: 'same-origin',
        priority: priorite
      }).then(function (r) {
        return r.status === 304 ? a : r;
      });
    }
    return fetch(adresse, { cache: 'no-cache', credentials: 'same-origin', priority: priorite });
  });
}

// Reseau d'abord ; le cache de `version` si le reseau echoue, rend une
// erreur du serveur ou, quand `delai` est donne (la page, version.json :
// petits fichiers), tarde plus que lui.
function reseauDAbord(reseau, rel, version, delai) {
  function secours() {
    if (!version) return Promise.resolve(undefined);
    return caches.match(cle(rel), { cacheName: nomCache(version), ignoreVary: true });
  }
  return (delai ? avecDelai(reseau, delai) : reseau).then(function (r) {
    if (r.status >= 500) return secours().then(function (c) { return c || r; });
    return r;
  }, function () {
    return secours().then(function (c) { return c || reseau; });
  });
}

// La page de l'application. Elle part au reseau en meme temps que
// version.json ; la version qui servira tout cet onglet est choisie avant de
// rendre la page : celle en ligne, sinon la derniere complete (hors ligne).
function surNavigation(event) {
  var reseau = Promise.resolve(event.preloadResponse).then(function (r) {
    return r || fetch(event.request);
  });
  var choix = Promise.all([lireEtat(), lireVersionReseau(DELAI_RESEAU, true)]).then(function (r) {
    var e = r[0];
    var enLigne = r[1];
    if (enLigne && e.reseau !== enLigne) {
      e.reseau = enLigne;
      ecrireEtat();
    }
    var version = enLigne || e.pret;
    return epingler(event.resultingClientId, version).then(function () { return version; });
  });
  event.respondWith(choix.then(function (version) {
    return reseauDAbord(reseau, 'index.html', version, DELAI_RESEAU);
  }, function () {
    return reseau;
  }));
  event.waitUntil(choix.then(nettoyer, function () {}));
}

// Un fichier de l'application demande par un onglet (ou par son worker).
function surFichier(event, rel) {
  event.respondWith(lireEtat().then(function (e) {
    var version = versionDe(e, event.clientId);
    // Le worker d'un onglet (drift_worker.js) garde la version de l'onglet.
    if (event.resultingClientId && version) epingler(event.resultingClientId, version);
    if (rel === 'version.json' || rel === 'index.html') {
      return reseauDAbord(fetch(event.request), rel, version || e.pret, DELAI_RESEAU);
    }
    // Onglet ouvert avant ce worker (premiere visite) : le reseau, comme
    // avant, sans delai (un gros fichier peut etre long), et la derniere
    // version complete seulement si le reseau echoue.
    if (!version) return reseauDAbord(fetch(event.request), rel, e.pret, 0);
    return cacheDAbord(event, rel, version, e);
  }).catch(function () {
    return fetch(event.request);
  }));
}

function cacheDAbord(event, rel, version, e) {
  var nom = nomCache(version);
  return caches.match(cle(rel), { cacheName: nom, ignoreVary: true }).then(function (trouve) {
    if (trouve) return trouve;
    // Absent de la version de l'onglet : le reseau. Ce qui se range : un
    // morceau differe dont l'empreinte est verifiee ; et, seulement dans la
    // version en ligne, tout le reste du code tant qu'elle se construit
    // (verifie a la fin de `preparer`), puis seulement images, sons et
    // moteur. Jamais une police (assets/FontManifest.json les donne a
    // `preparer` ; les autres sont au moteur des livres, qui les garde).
    var garder = !estPolice(rel) && (MORCEAU.test(rel) ||
      (version === e.reseau && (version !== e.pret || /^(assets|canvaskit)\//.test(rel))));
    if (!garder) return fetch(event.request);
    var ancien = e.pret && e.pret !== version ? nomCache(e.pret) : null;
    return telecharger(rel, ancien, 'auto').then(function (r) {
      if (gardable(rel, r)) event.waitUntil(ranger(nom, rel, r.clone()));
      return r;
    });
  });
}

if (MISE_EN_CACHE) {
  self.addEventListener('fetch', function (event) {
    var requete = event.request;
    if (requete.method !== 'GET') return;
    if (requete.headers.has('range') || requete.headers.has('authorization')) return;
    var url = new URL(requete.url);
    var rel = relatif(url);
    if (rel === null) return;
    if (requete.mode === 'navigate') {
      if (estPageApplication(rel)) surNavigation(event);
      return;
    }
    if (!estFichierApplication(rel)) return;
    if (url.search && rel !== 'version.json') return;
    surFichier(event, rel);
  });
}

// ---------------------------------------------------------------------------
// Remplir une version en arriere-plan : pendant l'installation du worker
// (une par version), puis au message de web/push_client.js, avec les fichiers
// que la page a charges. La version n'est « prete » (servie hors ligne) que
// si version.json et l'ETag de main.dart.js sont les memes avant et apres :
// une mise en production pendant le remplissage jette tout, on recommencera.
// ---------------------------------------------------------------------------

var preparation = null;

self.addEventListener('message', function (event) {
  var d = event.data;
  if (!MISE_EN_CACHE || !d || d.type !== 'rewayah-ouverture-preparer') return;
  var indices = [];
  if (d.moteur === 'canvaskit/chromium/' || d.moteur === 'canvaskit/') {
    indices.push(d.moteur + 'canvaskit.js', d.moteur + 'canvaskit.wasm');
  }
  if (Array.isArray(d.fichiers)) {
    d.fichiers.slice(0, 1000).forEach(function (f) {
      if (typeof f !== 'string') return;
      try {
        var u = new URL(f, PORTEE);
        var rel = relatif(u);
        if (rel !== null && !u.search && estFichierApplication(rel) && indices.indexOf(rel) < 0) indices.push(rel);
      } catch (e) { /* adresse ignoree */ }
    });
  }
  event.waitUntil(preparer(indices));
});

function remplir(nom, ancien, liste, poses) {
  var rang = 0;
  function suivant() {
    if (rang >= liste.length) return Promise.resolve();
    var rel = liste[rang++];
    return caches.match(cle(rel), { cacheName: nom, ignoreVary: true }).then(function (deja) {
      if (deja) return undefined;
      return telecharger(rel, ancien, 'low').then(function (r) {
        return gardable(rel, r) ? ranger(nom, rel, r) : false;
      }).then(function (range) {
        if (range && poses) poses[rel] = true;
      });
    }).catch(function () {}).then(suivant);
  }
  var fils = [];
  for (var i = 0; i < SIMULTANES; i++) fils.push(suivant());
  return Promise.all(fils);
}

function sansDoublon(liste) {
  return liste.filter(function (r, i) { return r && liste.indexOf(r) === i; });
}

// Les polices du manifeste de la version.
function polices(nom) {
  return lireTexte(nom, 'assets/FontManifest.json').then(function (t) {
    var liste = [];
    try {
      JSON.parse(t).forEach(function (famille) {
        (famille.fonts || []).forEach(function (p) {
          if (p && typeof p.asset === 'string') liste.push('assets/' + p.asset);
        });
      });
    } catch (e) { /* manifeste illisible : rien de plus */ }
    return liste;
  });
}

// Les morceaux de la nouvelle version pour les ecrans que la personne a deja
// ouverts : une bibliotheque differee dont tous les morceaux sont dans
// l'ancienne version est reprise dans la nouvelle. Jamais les 261 morceaux de
// tout le monde : une mise a jour ne coute que ce qui sert a cette personne.
function morceauxUtiles(nom, ancien) {
  if (!ancien) return Promise.resolve([]);
  return Promise.all([
    planDe(ancien),
    planDe(nom),
    caches.open(ancien).then(function (c) { return c.keys(); })
  ]).then(function (r) {
    var avant = r[0];
    var apres = r[1];
    if (!avant || !apres) return [];
    var presents = {};
    r[2].forEach(function (q) { presents[relatif(new URL(q.url))] = true; });
    var liste = [];
    Object.keys(avant.bibliotheques).forEach(function (b) {
      var morceaux = avant.bibliotheques[b];
      if (!morceaux.length || !morceaux.every(function (m) { return presents[m]; })) return;
      liste = liste.concat(apres.bibliotheques[b] || []);
    });
    return liste;
  }).catch(function () { return []; });
}

function anciensFichiers(ancien) {
  if (!ancien) return Promise.resolve([]);
  return caches.open(ancien).then(function (c) { return c.keys(); }).then(function (requetes) {
    return requetes.map(function (q) { return relatif(new URL(q.url)); }).filter(function (r) {
      return r !== null && /^(assets|canvaskit)\//.test(r) && !estPolice(r);
    });
  }).catch(function () { return []; });
}

// Pendant l'installation, les scripts deja ranges hors installation (pendant
// que la page tournait) sont ranges de nouveau, depuis le cache, sans
// reseau : Chromium prepare alors leur code compile en arriere-plan.
function recoder(nom, poses) {
  return caches.open(nom).then(function (c) {
    return c.keys().then(function (requetes) {
      var scripts = requetes.map(function (q) { return relatif(new URL(q.url)); }).filter(function (r) {
        return r !== null && /\.js$/.test(r) && !poses[r];
      });
      return scripts.reduce(function (suite, rel) {
        return suite.then(function () {
          return c.match(cle(rel), { ignoreVary: true }).then(function (r) {
            return r ? c.put(cle(rel), r) : undefined;
          }).catch(function () {});
        });
      }, Promise.resolve());
    });
  }).catch(function () {});
}

function preparer(indices, installation) {
  if (preparation) return preparation;
  var poses = {};
  preparation = lireEtat().then(function (e) {
    return lireVersionReseau(DELAI_PREPARATION, !!installation).then(function (v1) {
      if (!v1) return undefined;
      if (e.reseau !== v1) e.reseau = v1;
      var nom = nomCache(v1);
      if (e.pret === v1) {
        // Deja prete : seulement les fichiers que la page vient d'utiliser.
        return remplir(nom, null, indices.filter(function (r) { return !estPolice(r); }), poses).then(function () {
          return installation ? recoder(nom, poses) : undefined;
        }).then(ecrireEtat);
      }
      var ancien = e.pret ? nomCache(e.pret) : null;
      return anciensFichiers(ancien).then(function (anciens) {
        var moteur = indices.concat(anciens).filter(function (r) { return /^canvaskit\//.test(r); });
        var essentiels = sansDoublon(ESSENTIELS.concat(moteur));
        return remplir(nom, ancien, essentiels, poses).then(function () {
          return polices(nom);
        }).then(function (p) {
          essentiels = sansDoublon(essentiels.concat(p));
          return remplir(nom, ancien, p, poses);
        }).then(function () {
          return morceauxUtiles(nom, ancien);
        }).then(function (morceaux) {
          var autres = UTILES.concat(indices, anciens, morceaux).filter(function (r) { return !estPolice(r); });
          return remplir(nom, ancien, sansDoublon(autres), poses);
        }).then(function () {
          return installation ? recoder(nom, poses) : undefined;
        }).then(function () {
          return Promise.all(essentiels.map(function (rel) {
            return caches.match(cle(rel), { cacheName: nom, ignoreVary: true });
          }));
        }).then(function (trouves) {
          var complet = trouves.every(Boolean) && essentiels.some(function (r) { return /^canvaskit\/.*\.wasm$/.test(r); });
          return lireVersionReseau(DELAI_PREPARATION, true).then(function (v2) {
            if (v2 && v2 !== v1) {
              delete plans[nom];
              return caches.delete(nomCache(v1));
            }
            if (!v2 || !complet) return undefined;
            e.pret = v1;
            return ecrireEtat();
          });
        });
      });
    });
  }).then(nettoyer).catch(function () {}).then(function () {
    preparation = null;
  });
  return preparation;
}
