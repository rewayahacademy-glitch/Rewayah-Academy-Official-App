# Ouverture rapide et hors ligne : le worker unique (OUVERTURE-HORS-LIGNE, 30/11/2026)

Ordre du directeur (30/11/2026) : une application « qui marche bien, rapidement, sans surcharger la base,
adaptée à des milliers de users », avec le retour d'un service worker ; condition : **changer de compte sur le
même appareil marche exactement comme aujourd'hui**.

Branche `claude/student-management-redesign-c8uhaq-ouverture`. Fichiers : `web/push_worker.js`,
`web/push_client.js`, `web/push_worker_arret.js` (nouveau), `test/web/` (nouveau), `tool/e2e/ouverture_hors_ligne.mjs`
(nouveau). Aucun fichier de `lib/`, aucune migration, aucune zone interdite (`.github/`, `vercel.json`,
`pubspec.yaml` intouchés et pas nécessaires).

## D'abord : ce qui est faux, bloqué ou non prouvé

1. **Rien n'est prouvé en production.** Toutes les mesures viennent d'un build release local (`main`
   `0c7b47e2ce`, LIVRES-1 compris, plus ce lot), servi par un serveur qui imite Vercel, dans Chromium 158. La
   preuve, c'est le directeur, après fusion (dernière section).
2. **Safari (iPhone, iPad) et Firefox ne sont pas essayés** : ce banc n'a que Chromium. Ce qui est connu : sans
   l'API de routage statique, le filtre de `fetch` fait le même tri ; si un navigateur ne donne pas l'identifiant
   de l'onglet qui s'ouvre, l'onglet n'a pas de version épinglée et tout va au réseau comme avant, le cache ne
   servant qu'en cas d'échec du réseau.
3. **La première ouverture après une mise en production n'est pas plus rapide** : 19,7 s avant comme après (le
   cache du navigateur reprenait déjà en 304 les fichiers inchangés). Le gain est sur les ouvertures suivantes,
   et hors ligne. Servir l'ancienne version à cette ouverture, puis la nouvelle à la suivante (ce que permet « au
   plus tard à l'ouverture suivante »), la ramènerait vers 4 s ; mais le directeur, qui essaie en production
   juste après chaque fusion, verrait d'abord l'ancienne version. **Non fait : à décider par le directeur.**
4. **La deuxième ouverture n'est pas « instantanée » sur un téléphone lent** : 3,8 s au lieu de 5,0 s
   (processeur ralenti 4 fois, 4G lent). Le réseau n'y pèse plus (cinq petites requêtes, 0,1 ko) ; le reste,
   c'est Flutter qui démarre sur le processeur.
5. **Abonnement push** : quand l'adresse du worker change (une par version), l'enregistrement reste le même et
   la spécification garde son abonnement ; **non prouvé avec un vrai service de push** (ce Chromium n'y a pas
   accès, comme pour PUSH-1). L'affichage d'un push et son étiquette sont prouvés sur le worker fondu, et le
   test du toucher est rejoué dans le harnais.
6. **L'interrupteur total retire aussi l'abonnement push** de chaque appareil (un worker désinscrit perd son
   abonnement). L'interrupteur doux, non.
7. **Changement de compte** : prouvé avec la démonstration (`?demo=admin`, puis `?demo=tuteur`, puis retour, dans
   le même onglet) et avec le lien de connexion (`?code=`, fragment) qui arrive intact à la page ; **pas avec de
   vrais comptes** (aucun compte de staging sur ce banc).
8. **Première visite : 0,5 Mo de plus, en arrière-plan, après l'affichage** (base locale `sqlite3.wasm`,
   `drift_worker.js`, icônes), pour pouvoir ouvrir hors ligne ; une fois, puis seulement s'ils changent.
9. **Chaque ouverture en ligne attend `version.json` et un HEAD de `main.dart.js`**, en même temps que la page,
   3 s au plus : sur un réseau qui ne répond plus, 3 s d'attente avant le cache.
10. Aucune requête à Supabase, aucune migration, aucun fichier de `lib/`, aucune zone interdite : rien à faire par
    le directeur avant la fusion.

## Ce que fait le lot

1. **Un seul worker, à la portée `./`.** Un navigateur n'en accepte qu'un par portée, et `push_worker.js` y est
   déjà (PUSH-1). La mise en cache est donc **fondue dans `web/push_worker.js`** ; le code du push
   (`push`, `notificationclick`) est inchangé, octet pour octet. `flutter_bootstrap.js` n'inscrit toujours aucun
   worker de Flutter (le double chargement du 29/10 ne revient pas).
2. **Inscription après la première image, une installation par version.** `web/push_client.js` inscrit le
   worker 5 s après l'événement `flutter-first-frame` : la première ouverture ne partage pas son réseau avec lui
   et **rien ne se recharge**. L'adresse porte la version servie et le moteur de rendu de l'appareil
   (`push_worker.js?v=<version+build>-<ETag de main.dart.js>&m=chromium|complet`, lus dans `version.json` et par
   une requête HEAD) : une nouvelle version donne une nouvelle adresse, donc une nouvelle installation, **pendant
   laquelle le worker range cette version**. C'est voulu : Chromium ne prépare le code compilé d'un script (cache
   de code V8) en arrière-plan que pour un script rangé pendant l'installation ; rangé plus tard, c'est la
   première ouverture servie par le cache qui le compile et le range, plus lentement (mesuré : 5,2 s contre 3,0 s
   au téléphone ralenti). Les scripts déjà rangés pendant que la page tournait sont rangés de nouveau, depuis le
   cache, pendant l'installation. L'inscription ne demande aucune autorisation ; la demande de notifications
   reste dans `activer()`, après le geste de la personne, qui garde le worker déjà inscrit. Puis la page envoie au
   worker la liste des fichiers qu'elle a chargés.
3. **Ce qui est gardé** : uniquement des fichiers statiques de l'application, de la **même origine**, en
   **GET**, sans paramètre (sauf `version.json`), sans en-tête `Range` ni `Authorization` : `index.html`,
   `flutter_bootstrap.js`, `main.dart.js`, ses morceaux différés `main.dart.js_N.part.js`, `canvaskit/`,
   `assets/`, `icons/`, `manifest.json`, `version.json`, favicons, `push_client.js`, `drift_worker.js`,
   `sqlite3.wasm`. **Jamais** Supabase, LiveKit, R2, Turnstile, Sentry ni un autre site (dans Chromium, ces
   requêtes ne réveillent même pas le worker : API de routage statique) ; jamais une page du site public servi par
   le même déploiement (`/fr/`, `/ar/`, `/en/`, `/es/`, `/pt/`, `/langue`, `robots.txt`, `sitemap.xml`,
   `/.well-known/`) ; jamais les données du moteur des livres (`/livres/`, LIVRES-2), qu'il garde lui-même dans
   `rewayah-livres-v1`, ni ses polices hors manifeste ; jamais une réponse de navigation (la page n'est rangée que
   par une demande explicite de `index.html`). Le worker ne lit ni cookie, ni `localStorage` (qu'un worker n'a
   pas), ni la session.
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
7. **Remplir une version en arrière-plan** (pendant l'installation ; priorité basse, trois à la fois) : la page, l'amorce, le code, le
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

Build release (options du workflow, `SUPABASE_URL` factice en `.invalid` : aucune requête ne sort), servi avec
les en-têtes de Vercel ; Chromium 158, écran 390 x 844, langue française, **processeur ralenti 4 fois** et
**« 4G lent »** (150 ms par requête, 1,6 Mbit/s partagés), simulés par le serveur pour la page **et** le worker ;
**médiane de 3** contextes neufs. Temps : de la navigation à la première image de Flutter.

| | Avant (`main`, aucun worker) | Après (ce lot) |
| :-- | --: | --: |
| Première ouverture (appareil neuf) | 30,06 s | 30,00 s |
| Rechargements à la première ouverture | aucun | aucun |
| Octets jusqu'à la première image | 5,05 Mo | 5,05 Mo |
| **Deuxième ouverture** | 5,03 s | **3,81 s** |
| Troisième ouverture | 5,21 s | 3,82 s |
| Quatrième ouverture | 4,88 s | 3,68 s |
| **Ouverture hors ligne** | rien (`must-revalidate` interdit au navigateur sa copie sans le serveur ; non mesuré) | **3,30 s**, avec « Pas de réseau. Ce qui est déjà affiché reste consultable. » |
| Première ouverture après une mise en production | 19,65 s | 19,76 s |
| Deuxième ouverture de la nouvelle version | 5,40 s | 3,72 s |

Valeurs brutes : 2e ouverture avant 5,03 / 4,90 / 5,40 s, après 3,81 / 3,27 / 3,95 s ; hors ligne 3,51 / 3,30 /
2,91 s ; après une mise en production, 2e ouverture avant 8,69 / 5,40 / 5,18 s, après 3,31 / 3,72 / 4,18 s.

Pourquoi la deuxième ouverture gagne alors que le réseau pesait peu : avant, chaque fichier était revalidé
(`max-age=0, must-revalidate`, 304) et un fichier revalidé perd son code compilé ; les ouvertures ne
s'accélèrent jamais (5,0, 5,2, 4,9 s). Rangés par le worker pendant son installation, `main.dart.js` et ses
morceaux gardent leur code compilé. Sans le rangement pendant l'installation (premier essai de ce lot), la
deuxième ouverture était **plus lente** qu'avant (5,2 s contre 4,2 s, même jour, build d'avant la fusion de
LIVRES-1, une seule série), puis 4,1, 3,7, 3,6 s :
c'est ce qui a fait choisir une installation par version.

Sans ralentissement (Chromium seul) : deuxième ouverture, première image à 1,0 s ; hors ligne, 1,1 s.

Après une mise en production, la page télécharge la nouvelle version comme avant (2,9 Mo de `main.dart.js`) ;
le worker la range au passage et reprend en 304 les fichiers inchangés (30 réponses 304) : rien n'est téléchargé
deux fois.

## Preuves et commandes

- `flutter test test/web/worker_ouverture_test.dart` : règles lues dans les fichiers (un seul worker, GET, même
  origine, ni `Range` ni `Authorization`, rien du compte, préfixe des caches, pages du site public alignées sur
  `site-public/langues.py`) et **harnais** : le vrai `web/push_worker.js` chargé dans un service worker simulé
  (Node 18 ou plus ; le test se déclare sauté sans Node) : routage, versions, hors ligne, morceaux à la mauvaise
  empreinte refusés, réutilisation sur 304, mise en production pendant le remplissage, ménage, push, deux
  interrupteurs.
- `node tool/e2e/ouverture_hors_ligne.mjs --apres <build> --avant <build de main> --demo <build staging>
  --suivantes 3 --repetitions 3` (37 contrôles verts le 30/11 ; `--sans-mesures` pour les contrôles seuls) :
  Chromium réel, build release, serveur local aux en-têtes de Vercel (relevés sur la production le 30/11 :
  `public, max-age=0, must-revalidate`, ETag faible `W/"md5"` en brotli, chemin inconnu réécrit en
  `index.html` 200).

## Ce que le directeur fait pour prouver le lot, après fusion

1. Sur le téléphone, ouvrir https://app.rewayahacademy.com, attendre l'écran, rester 30 s, fermer.
2. Rouvrir : l'écran arrive un peu plus vite qu'avant (mesuré au téléphone ralenti : un quart de temps en moins)
   et sans attente du réseau. Faux s'il est plus lent qu'avant : capture.
3. Mode avion, rouvrir : l'application s'ouvre et dit « Pas de réseau ». Faux si page blanche ou erreur du
   navigateur : capture.
4. Couper le mode avion. Après la mise en production suivante, rouvrir : la nouvelle version est là dès cette
   ouverture (ce qui a changé se voit). Faux si l'ancienne revient : capture. En cas de doute sur une version,
   Ctrl+Maj+R sur ordinateur contourne le worker ; et les interrupteurs ci-dessus coupent tout.
5. Se déconnecter, se connecter avec un autre compte (lien reçu par courriel), puis revenir au premier : tout
   marche comme avant. Faux sinon : capture.
6. Les notifications push activées avant le lot arrivent toujours.
