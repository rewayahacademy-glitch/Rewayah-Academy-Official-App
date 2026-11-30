# Ouverture rapide et hors ligne : le worker unique (OUVERTURE-HORS-LIGNE, 30/11/2026)

Ordre du directeur (30/11/2026) : une application « qui marche bien, rapidement, sans surcharger la base,
adaptée à des milliers de users », avec le retour d'un service worker ; condition : **changer de compte sur le
même appareil marche exactement comme aujourd'hui**.

Branche `claude/student-management-redesign-c8uhaq-ouverture`. Fichiers : `web/push_worker.js`,
`web/push_client.js`, `web/push_worker_arret.js` (nouveau), `test/web/` (nouveau), `tool/e2e/ouverture_hors_ligne.mjs`
(nouveau). Aucun fichier de `lib/`, aucune migration, aucune zone interdite (`.github/`, `vercel.json`,
`pubspec.yaml` intouchés et pas nécessaires).

## D'abord : ce qui est faux, bloqué ou non prouvé

MESURES_ICI_D_ABORD

## Ce que fait le lot

1. **Un seul worker, à la portée `./`.** Un navigateur n'en accepte qu'un par portée, et `push_worker.js` y est
   déjà (PUSH-1). La mise en cache est donc **fondue dans `web/push_worker.js`** ; le code du push
   (`push`, `notificationclick`) est inchangé, octet pour octet. `flutter_bootstrap.js` n'inscrit toujours aucun
   worker de Flutter (le double chargement du 29/10 ne revient pas).
2. **Inscription après la première image.** `web/push_client.js` inscrit `push_worker.js` 5 s après
   l'événement `flutter-first-frame` : la première ouverture ne partage pas son réseau avec lui et **rien ne se
   recharge**. L'inscription ne demande aucune autorisation ; la demande de notifications reste dans `activer()`,
   après le geste de la personne. Puis la page envoie au worker la liste des fichiers qu'elle a chargés et la
   variante du moteur de rendu (même test que `web/index.html`).
3. **Ce qui est gardé** : uniquement des fichiers statiques de l'application, de la **même origine**, en
   **GET**, sans paramètre (sauf `version.json`), sans en-tête `Range` ni `Authorization` : `index.html`,
   `flutter_bootstrap.js`, `main.dart.js`, ses morceaux différés `main.dart.js_N.part.js`, `canvaskit/`,
   `assets/`, `icons/`, `manifest.json`, `version.json`, favicons, `push_client.js`, `drift_worker.js`,
   `sqlite3.wasm`. **Jamais** Supabase, LiveKit, R2, Turnstile, Sentry ni un autre site (dans Chromium, ces
   requêtes ne réveillent même pas le worker : API de routage statique) ; jamais une page du site public servi par
   le même déploiement (`/fr/`, `/ar/`, `/en/`, `/es/`, `/pt/`, `/langue`, `robots.txt`, `sitemap.xml`,
   `/.well-known/`) ; jamais une réponse de navigation (la page n'est rangée que par une demande explicite de
   `index.html`). Le worker n'a accès ni aux cookies, ni à `localStorage`, ni à la session.
4. **La page (`index.html`) et `version.json` : réseau d'abord**, 3 s au plus, puis le cache. Le reste : **cache
   d'abord** pour la version de l'onglet.
5. **Une version par cache**, `rewayah-ouverture-v-<version+build>-<ETag de main.dart.js>` (la même empreinte
   que `lib/core/version/nouvelle_version.dart` : un build qui garderait son numéro change quand même de version).
   À chaque ouverture en ligne, le worker lit `version.json` (et l'ETag de `main.dart.js` par une requête HEAD)
   **en même temps** que la page, et choisit la version de l'onglet **avant** de rendre la page :
   - en ligne : la version en ligne ; si elle est déjà rangée, tout vient du cache ; sinon tout vient du réseau
     comme aujourd'hui et se range au passage ;
   - hors ligne (ou réseau muet 3 s) : la dernière version complète.
   **Une nouvelle mise en production est donc servie dès la première ouverture en ligne qui la voit**, sans
   rechargement forcé ; le bandeau « nouvelle version » et son « Recharger » chargent bien la nouvelle.
6. **Chaque onglet garde sa version jusqu'à sa fermeture.** Un écran chargé à la demande après une mise en
   production n'arrive jamais d'une autre version dans un onglet ouvert depuis le cache. Les morceaux différés
   portent une empreinte (`deferredPartHashes` dans `main.dart.js`, `a["<empreinte>"]=a.current` à la fin du
   morceau) : **un morceau n'entre dans un cache que si son empreinte est celle qu'attend le `main.dart.js` de
   cette version**.
7. **Remplir une version en arrière-plan** (priorité basse, trois à la fois) : la page, l'amorce, le code, le
   moteur de cet appareil, les polices du manifeste, puis les écrans que la personne a déjà ouverts (une
   bibliothèque différée, `deferredLibraryParts`, dont tous les morceaux étaient dans l'ancienne version est reprise
   dans la nouvelle). **Jamais les 261 morceaux pour tout le monde.** Un fichier inchangé n'est pas retéléchargé :
   le worker redemande avec l'ETag de l'ancienne version et réutilise son fichier sur un 304. La version n'est
   déclarée prête que si `version.json` est le même avant et après ; une mise en production pendant le
   remplissage jette tout.
8. **Ménage.** Une version dont plus aucun onglet ne se sert, et qui n'est ni la dernière complète ni la version en
   ligne, est supprimée. **Le worker ne supprime que ses caches** (`rewayah-ouverture-*`) : jamais
   `rewayah-livres-v1` (moteur des livres, PR 771), ni un cache de Flutter, ni un autre.
9. **Ce qui ne change pas** : connexion, déconnexion, lien de connexion (`?code=` ou fragment : la navigation part
   au réseau telle quelle, l'adresse arrive intacte à la page), changement de compte (la session et les
   préférences par compte vivent dans `localStorage`, que le worker ne voit pas ; le lien de connexion ouvre une
   page, servie comme toute ouverture). Un rechargement forcé (Ctrl+Maj+R) contourne le worker.

## Interrupteurs

### Doux : couper la mise en cache, garder le push

Dans `web/push_worker.js`, remplacer `var MISE_EN_CACHE = true;` par `var MISE_EN_CACHE = false;`, puis mettre
en production. À sa prochaine ouverture en ligne, chaque appareil reçoit ce worker (le navigateur relit le fichier
du worker à chaque navigation, sans son cache HTTP) : il vide les caches `rewayah-ouverture-*`, coupe le
préchargement de navigation et n'écoute plus aucune requête. Le push continue.

### Total : tout nettoyer et désinscrire le worker

```
cp web/push_worker_arret.js web/push_worker.js
```

puis mettre en production. À sa prochaine ouverture en ligne, chaque appareil reçoit ce worker : il vide les caches
`rewayah-ouverture-*` (et seulement eux) puis se désinscrit. La page ouverte n'est pas rechargée ; ses requêtes
vont au réseau. **Effet de bord : se désinscrire retire aussi l'abonnement aux notifications push de l'appareil**
(la personne devra le réactiver). Tant que ce fichier remplace le worker, la page l'inscrit encore à chaque
ouverture et il se désinscrit aussitôt (quelques octets, rien de gardé). Pour revenir : remettre le vrai
`web/push_worker.js` (git) et mettre en production.

Les deux interrupteurs sont prouvés : harnais `test/web/worker_ouverture_harnais.mjs` et Chromium réel
(`tool/e2e/ouverture_hors_ligne.mjs`).

## Mesures

MESURES_ICI

## Preuves et commandes

- `flutter test test/web/worker_ouverture_test.dart` : règles lues dans les fichiers (un seul worker, GET, même
  origine, ni `Range` ni `Authorization`, rien du compte, préfixe des caches, pages du site public alignées sur
  `site-public/langues.py`) et **harnais** : le vrai `web/push_worker.js` chargé dans un service worker simulé
  (Node 18 ou plus ; le test se déclare sauté sans Node) : routage, versions, hors ligne, morceaux à la mauvaise
  empreinte refusés, réutilisation sur 304, mise en production pendant le remplissage, ménage, push, deux
  interrupteurs.
- `node tool/e2e/ouverture_hors_ligne.mjs --apres <build> --avant <build de main> --demo <build staging>` :
  Chromium réel, build release, serveur local aux en-têtes de Vercel (relevés sur la production le 30/11 :
  `public, max-age=0, must-revalidate`, ETag faible `W/"md5"` en brotli, chemin inconnu réécrit en
  `index.html` 200).

## Ce que le directeur fait pour prouver le lot, après fusion

1. Sur le téléphone, ouvrir https://app.rewayahacademy.com, attendre l'écran, rester 30 s, fermer.
2. Rouvrir : l'écran arrive nettement plus vite qu'avant (le logo ne reste presque plus). Faux si l'attente est la
   même : capture.
3. Mode avion, rouvrir : l'application s'ouvre et dit « Pas de réseau ». Faux si page blanche ou erreur du
   navigateur : capture.
4. Couper le mode avion. Après la mise en production suivante, rouvrir : la nouvelle version est là dès cette
   ouverture (le bandeau « nouvelle version » ne reste pas). Faux si l'ancienne revient : capture.
5. Se déconnecter, se connecter avec un autre compte (lien reçu par courriel), puis revenir au premier : tout
   marche comme avant. Faux sinon : capture.
6. Les notifications push activées avant le lot arrivent toujours.
