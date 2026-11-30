// INTERRUPTEUR D'URGENCE de OUVERTURE-HORS-LIGNE (30/11/2026,
// docs/current/OUVERTURE-HORS-LIGNE.md). Ce fichier ne sert a rien tant qu'il
// porte ce nom.
//
// En cas d'urgence : copier ce fichier SUR web/push_worker.js
// (`cp web/push_worker_arret.js web/push_worker.js`), puis mettre en
// production. A sa prochaine ouverture en ligne, chaque appareil recoit ce
// worker (le navigateur relit le fichier du worker a chaque ouverture, sans
// cache) : il vide les caches de l'ouverture (« rewayah-ouverture-* », et
// seulement eux : jamais le moteur des livres) puis se desinscrit. La page
// deja ouverte n'est pas rechargee ; ses requetes vont au reseau. Plus rien
// n'est servi par un worker, comme avant le 30/11/2026.
//
// Effet de bord connu : se desinscrire retire aussi l'abonnement aux
// notifications push de l'appareil. Pour couper la mise en cache SANS couper
// le push, l'interrupteur doux suffit : `var MISE_EN_CACHE = false;` dans
// web/push_worker.js.
//
// Tant que ce fichier remplace le worker, la page l'inscrit encore a chaque
// ouverture (web/push_client.js) et il se desinscrit aussitot : quelques
// octets par ouverture, rien de garde. Pour revenir, remettre le vrai
// web/push_worker.js (git) et mettre en production.
'use strict';

self.addEventListener('install', function () {
  self.skipWaiting();
});

self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (noms) {
      return Promise.all(noms.filter(function (n) {
        return n.indexOf('rewayah-ouverture-') === 0;
      }).map(function (n) {
        return caches.delete(n);
      }));
    }).then(function () {
      var p = self.registration.navigationPreload;
      return p ? p.disable().catch(function () {}) : undefined;
    }).catch(function () {}).then(function () {
      return self.registration.unregister();
    })
  );
});
