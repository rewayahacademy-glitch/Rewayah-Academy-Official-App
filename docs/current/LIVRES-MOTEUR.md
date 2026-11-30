# Le moteur des livres (lot LIVRES-1, 30/11/2026)

Demande du directeur, 30/11/2026 : « ne supprime pas le mushaf. en plus il va y'avoir d'autres livres dans l'app, alors
il faut penser dès maintenant à un algo ou moteur qui permettra d'optimiser tout cela. [...] pourquoi pas télécharger tout
cela sur l'appareil du user ? mais au bon moment [...] tout ce que je veux c'est que l'app marche bien, rapidement, sans
surcharger la base, et qu'elle soit adaptée à des milliers de users. »

## D'abord : ce qui est faux, bloqué ou non prouvé

1. **Le gain au démarrage n'arrive pas avec cette PR seule.** Il faut le changement de `pubspec.yaml` du §3, que seul le
   directeur peut faire (zone interdite aux agents). Sans lui, l'application fait exactement ce qu'elle faisait.
2. **L'essai « pubspec modifié » n'a pas pu être fait par un vrai build.** Le garde-fou refuse l'écriture de tout fichier
   nommé `pubspec.yaml`, même dans un dossier jetable hors du dépôt ; je ne l'ai pas contourné. Preuves à la place :
   les tests du chargeur et des polices avec un manifeste sans les polices du Coran (le chemin exact de l'après) ; les
   captures « après », où c'est le moteur qui donne les polices ; et un build de l'état actuel dont seul
   `assets/FontManifest.json` est retouché comme le produira le pubspec modifié (c'est le seul fichier du build qui
   change : `AssetManifest.bin` liste déjà les deux polices aujourd'hui).
3. **Rien n'est prouvé en production.** Les mesures viennent de builds locaux servis avec les en-têtes de Vercel.
4. **Le hors-ligne du web ne vaut que pendant une visite ouverte.** Une police gardée s'ouvre sans réseau, mais
   l'application elle-même ne s'ouvre pas sans réseau : il n'y a plus de service worker depuis le 29/10, et Vercel sert
   tout en `max-age=0, must-revalidate`, que le navigateur ne sert pas hors ligne (§5, point 4).
5. **Application installée (Android, iOS) : le dépôt reste en mémoire.** Les fichiers de l'application y sont déjà sur
   l'appareil, rien n'est à garder pour eux. Un document de R2 gardé sur le disque demandera `path_provider` en
   dépendance directe (`pubspec.yaml`). Seule l'application web est servie en production.
6. **Documents de la Bibliothèque et pages : le moteur sait les servir** (source R2, version, intégrité, place), **mais
   rien n'est branché** : seules les deux polices du Coran passent par lui aujourd'hui.
7. **Hors de la page du Mushaf, une fois le pubspec modifié, un texte arabe de contenu peut changer de police une fois.**
   Titres arabes de la Bibliothèque, couvertures, hadith de la carte de partage : s'ils s'affichent avant que les polices
   soient prêtes (première visite, ou mode économie de données), ils sortent d'abord dans une police de repli, puis se
   redessinent dans la police du Coran dès qu'elle est chargée (le style la demande au moteur). Non vu dans un navigateur.
   Cas limite à surveiller : une carte de partage exportée en image dans la seconde qui suit l'ouverture de sa page.
   Seule la page du Mushaf (et le Coran de la salle, le verset agrandi) attend la police avant de s'afficher.

## 1. État des lieux, mesuré

Build local de `main` (`f2684335`), mêmes options que `.github/workflows/flutter-deploy.yml` (Flutter 3.47.9,
`--release`, mêmes `--dart-define`, valeurs factices). Brotli : qualité 11, une estimation (Vercel compresse à sa
propre qualité).

| Ce qui est servi | Brut | Brotli |
| :-- | --: | --: |
| `main.dart.js` | 11,97 Mo | 2,46 Mo |
| 261 morceaux différés (`main.dart.js_*.part.js`), au total | 14,78 Mo | non mesuré |
| Moteur de rendu `canvaskit/chromium/canvaskit.wasm` (Chrome, Edge) | 5,43 Mo | 1,54 Mo |
| Moteur de rendu `canvaskit/canvaskit.wasm` (Safari, Firefox) | 7,28 Mo | 2,26 Mo |
| Polices du manifeste, attendues avant la première image | 0,96 Mo | 396 Ko |
| dont les deux polices du Coran (UthmanicHafs 301 Ko, UthmanTahaNaskh 165 Ko) | 0,47 Mo | 203 Ko |

**Quand.** `web/index.html` lit `main.dart.js` par `fetch` (priorité haute), précharge le moteur de rendu et les
polices de l'interface, et précharge les deux polices du Coran en priorité basse. Le moteur web de Flutter attend
**toutes** les polices de `assets/FontManifest.json` avant sa première image : les polices du Coran sont donc sur le
chemin de l'ouverture de **tout le monde**, direction et candidats compris, alors qu'elles ne servent qu'au Coran et
aux livres. Les écrans lourds (salle, Coran, direction, comptabilité, candidatures) sont chargés à la demande
(82 `import ... deferred as`).

**Le Mushaf et ses données.**

- Polices : section `fonts` de `pubspec.yaml`, donc au démarrage (ci-dessus).
- Mise en page de Médine en 15 lignes : **compilée dans le code Dart** (`lib/core/tc_coran/donnees/layout_madina_15_p1`
  à `_p6.g.dart`, 1,50 Mo de texte UTF-8). Elle vit dans le morceau différé `main.dart.js_24.part.js` : **4,04 Mo brut**
  (l'arabe y est écrit `\uXXXX`, 6 octets par lettre), 269 Ko brotli, chargé à l'ouverture du Coran ou de la salle.
- Texte des versets (Tanzil) et juz : **Postgres**. `ServiceCoranSupabase.page` fait deux lectures PostgREST par page
  (`verset`, `page_mushaf`) ; la salle précharge en plus les pages voisines (`_prechargerVoisines`). Lecture de la liste
  des sourates une fois, position de lecture lue et écrite (`student_reading_position`).
- R2 : rien du Coran.

**La Bibliothèque.** Les documents sont dans R2 (seau `supports`), privés. Chaque ouverture : fonction Edge
`bibliotheque-lecture`, qui appelle `autoriser_lecture_version` (une lecture en base), puis rend une URL signée de
60 s ; un PDF s'ouvre dans un nouvel onglet, une image ou une copie est téléchargée par l'application
(`TelechargementSupabase.octets`). Vignettes : URL signées de 300 s, par lots de 100. **Aucun cache durable côté
client** : `CacheMediaFichiers` (`flutter_cache_manager`) garde en mémoire seulement sur le web (`MemoryCacheSystem`),
donc le « hors ligne » de la Bibliothèque (`EtatOfflineCache`) est perdu à chaque rechargement de la page.

**Ce qui existe déjà pour le hors-ligne et le cache.** Aucun service worker (retiré le 29/10, `web/flutter_bootstrap.js`).
En-têtes Vercel `max-age=0, must-revalidate` (un 304 à chaque visite, rien hors ligne). Base locale drift
(`lib/core/cache/db/app_database.dart` : profils du foyer, séances sur 7 jours, file des rapports). `CacheMedia` (photos,
Bibliothèque), mémoire seule sur le web. `horsLigneProvider` (état du réseau). `localStorage` : version de
`main.dart.js` (ouverture), préférences.

## 2. Le moteur, une seule fois : `lib/core/livres/`

| Fichier | Rôle |
| :-- | :-- |
| `ressource_livre.dart` | Une ressource lourde : identité, nature (police, page, document), source (fichier de l'application, ou adresse R2 rendue au moment du téléchargement : un lien signé ne se garde jamais), empreinte sha256 (sa version), taille, « à garder ». Le dépôt de l'appareil (interface et version en mémoire). |
| `catalogue_livres.dart` | Le catalogue. Aujourd'hui : les deux polices du Coran. Empreinte et taille relues sur le fichier par un test. |
| `chargeur_livres.dart` | Donne une ressource à la demande. Gardée et intacte : servie sans réseau (hors ligne compris). Sinon téléchargée **une fois par version** (la clé porte l'empreinte), vérifiée (taille et sha256 ; `crypto.subtle` natif dans le navigateur), gardée ; les anciennes versions retirées ; au-delà de 150 Mo, les moins récemment servies partent, jamais celles « à garder ». Deux demandes en même temps : un seul téléchargement. Un fichier de R2 qui n'est pas celui du catalogue est refusé ; un fichier de l'application en avance sur le catalogue est affiché mais jamais gardé. |
| `plateforme_livres_web.dart` | Navigateur : Cache Storage (`rewayah-livres-v1`) pour les octets, l'inventaire (taille, dernier usage) dans `localStorage`, réconciliés à la première lecture ; mode économie de données (`navigator.connection.saveData`, ou 2G). |
| `plateforme_livres_autre.dart` | Application installée : fichiers de l'application lus dans le paquet, jamais recopiés. |
| `polices_livres.dart` | Une famille déclarée par le manifeste : rien n'est chargé une seconde fois. Sinon le chargeur la donne et elle est enregistrée (`FontLoader`), une fois pour toute l'application. Un échec rend « faux » ; « Réessayer » retente. `demanderPolicesLivres` : appelé par les trois styles qui nomment ces polices (`AppTypography.mushaf15L`, `arabeContenu`, `document`), il les charge en arrière-plan, à la demande, sans rien bloquer. |
| `prechargement_livres.dart` | Le bon moment : jamais avant le premier écran, ni avant 8 s après lui ; quand Flutter n'anime rien (tâche `idle`) ; jamais pendant un appel vidéo (de la connexion à la sortie de la salle) ni hors ligne (relance chaque minute, 30 fois au plus) ; jamais en mode économie de données (chargement à la demande seulement). |
| `moteur_livres.dart` | Les providers ; `prechargerLivresAvantSeance`, posé sur la Journée de l'enseignant et l'accueil de l'élève quand une séance est prévue. |

**Aucune charge sur la base de données** : les fichiers viennent des fichiers statiques de l'application ou de R2.

**Branché.** `policeMushafDisponibleProvider` (page du Mushaf, Coran de la salle, verset agrandi) demande les polices
au moteur. Pendant le chargement : le squelette de la page, ou l'indicateur du verset agrandi, jamais le texte dans une
autre police. En échec : la phrase existante (« L'écriture de l'édition de Médine n'a pas pu se charger. Réessayez ; si
rien ne change, prévenez la direction. ») et « Réessayer ». `web/index.html` ne précharge plus les polices du Coran que
si le manifeste les déclare encore. Le Mushaf n'est pas supprimé et s'affiche comme avant (captures §4).

**Réutilisé, écarté.** Réutilisés : `polices_differees.dart` (garde la police arabe d'interface ; son chargement des
polices du Coran après la première image, inactif tant que le pubspec ne changeait pas, est remplacé par le moteur),
`horsLigneProvider`, `moteurSalleProvider`, l'état d'attente et d'échec des écrans du Mushaf. Écartés : `CacheMedia`
comme dépôt (mémoire seule sur le web, ni taille ni éviction) ; `EtatOfflineCache` n'est pas touché (il pourra s'appuyer
sur le dépôt du moteur, §5).

## 3. Ce que le directeur change lui-même : `pubspec.yaml`

Le diff exact, à appliquer sur cette branche (ou après la fusion) :

```diff
--- pubspec.yaml
+++ pubspec.yaml
@@ -107,25 +107,20 @@
     # Arabe d'interface, chargee a la demande en arabe seulement (lot 22 a,
     # regle du directeur du 05/11) : lib/core/theme/polices_differees.dart.
     - assets/fonts/NotoSansArabic-Variable.ttf
+    # Polices du Coran (lot LIVRES-1, directeur, 30/11/2026) : hors du
+    # demarrage, chargees a la demande par le moteur des livres et gardees sur
+    # l'appareil, hors ligne compris : lib/core/livres/catalogue_livres.dart.
+    - assets/fonts/UthmanTahaNaskh-Regular.otf
+    - assets/fonts/UthmanicHafs-v-3.0.ttf
 
   # Quatre familles de texte, pas une de plus : deux arabes, deux francaises
   # (decision du coordinateur du 24/09/2026, chantier Tuteur V1), plus les deux
   # graisses d'icones Phosphor. La liste est fermee et verifiee par
   # test/theme/typographie_test.dart.
-  # Fichiers versionnes dans le depot : aucune police n'est chargee au reseau,
-  # sinon le budget de demarrage a froid et le mode hors ligne tombent.
+  # Fichiers versionnes dans le depot : aucune police ne vient d'un autre
+  # site. Les polices du Coran ne sont plus ici (section assets plus haut) :
+  # le moteur des livres les charge a la demande et les garde sur l'appareil.
   fonts:
-    # Arabe, documents : Coran, hadiths, livres, lettres.
-    - family: UthmanTahaNaskh
-      fonts:
-        - asset: assets/fonts/UthmanTahaNaskh-Regular.otf
-
-    # Coran, mise en page du Mushaf de Medine en 15 lignes (MUSHAF-15L) : la
-    # police KFGQPC qui porte tous les codepoints du texte et ses signes de pause.
-    - family: UthmanicHafs
-      fonts:
-        - asset: assets/fonts/UthmanicHafs-v-3.0.ttf
-
     # Francais, corps : texte, libelles, navigation, boutons, champs, legendes,
     # statuts, et tous les chiffres (horaires, codes, PIN, chronometre).
```

Rien d'autre à toucher : `web/index.html`, `tool/verifier_jetons.dart`, les tests et le chargement des tests acceptent
déjà les deux états. Le commentaire « aucune police n'est chargée au réseau, sinon [...] le mode hors ligne tombent »
reste vrai dans l'esprit : les polices restent des fichiers du dépôt, servis par l'application, et le moteur les garde
sur l'appareil après leur premier usage.

Effet attendu : 0,47 Mo brut (203 Ko brotli) de moins avant la première image, pour tout le monde. Une personne qui
n'ouvre jamais le Coran ne les télécharge jamais ; un enseignant ou un élève qui a une séance prévue les reçoit en tâche
de fond avant la séance, puis ne les retélécharge qu'à une nouvelle version.

## 4. Mesures et preuves

Builds locaux avec les options de `flutter-deploy.yml` : **avant** = `main` (`f2684335`) ; **après, état 1** = cette
branche, pubspec inchangé ; **après, état 2** = le même build, dont seul `assets/FontManifest.json` est retouché comme le
produira le pubspec du §3 (simulation, faute de pouvoir écrire un `pubspec.yaml`, voir « D'abord », point 2).

**Tailles.**

| | Avant | Après, état 1 | Après, état 2 |
| :-- | --: | --: | --: |
| `main.dart.js`, brut | 11 965 512 o | 11 984 758 o (+19,2 Ko, le code du moteur) | idem état 1 |
| `main.dart.js`, brotli | 2 456 Ko | 2 460 Ko | idem état 1 |
| Polices du manifeste (avant la première image), brut | 0,96 Mo | 0,96 Mo | **0,50 Mo** |
| Polices du manifeste, brotli | 396 Ko | 396 Ko | **193 Ko** |

**Ouverture**, mesurée comme le 29/10 (`OUVERTURE-RAPIDE-2026-10-29.md`) : Chrome, 390 x 844, processeur ralenti 4 fois,
« 4G lent » (150 ms, 1,6 Mbit/s), cache vide, aucune session, serveur local qui imite Vercel (`max-age=0,
must-revalidate`, ETag, brotli), trois ouvertures chacune, médiane.

| | Avant | Après, état 1 | Après, état 2 |
| :-- | --: | --: | --: |
| Première image de Flutter (3 ouvertures) | 33,57 / 33,55 / 33,68 s | 33,43 / 33,55 / 33,35 s | **32,80 / 32,67 / 32,68 s** |
| Médiane | 33,57 s | 33,43 s | **32,68 s** |
| Octets reçus avant la première image (médiane) | 5 819 439 | 5 823 297 | **5 606 051** (−213 Ko) |
| Polices du Coran demandées | 1 fois chacune, avant la première image | 1 fois chacune, avant la première image (aucun double chargement) | **aucune**, ni avant ni dans les 10 s qui suivent |

Mesures refaites sur le build du dernier commit de la branche, machine au repos (un premier tour, sur un commit
intermédiaire, avait donné 33,45 / 33,44 / 32,54 s). Gain mesuré : environ 0,9 s sur un téléphone lent en 4G lente, et 213 Ko de moins pour chaque ouverture, pour tout le
monde. Le gros de l'attente reste `main.dart.js` (2,46 Mo brotli) et le moteur de rendu (1,54 Mo brotli), hors de ce
lot.

**Le Mushaf s'affiche exactement comme avant** (`docs/current/captures/E2E/LIVRES-1/`, verdict vert) : page 544 à 390 et
à 1440, avant (police chargée par le harnais, comme quand le manifeste la déclare) et après (manifeste sans les polices du
Coran, polices données par le moteur, lues, vérifiées, gardées) : **0 pixel différent** aux deux tailles. Plus l'attente
(squelette, jamais le texte dans une autre police) et l'échec (« Réessayer ») en 390.

**Tests** (`test/core/livres/`, 28) : téléchargée une fois puis servie depuis l'appareil ; hors ligne, une ressource
gardée s'ouvre et une autre échoue ; nouvelle version retéléchargée, l'ancienne retirée ; deux demandes, un seul
téléchargement ; copie abîmée retéléchargée ; fichier de R2 faux refusé et jamais gardé ; place limitée (les moins
récentes partent, une police « à garder » reste) ; application installée (rien n'est recopié) ; les vraies polices du
Coran passent la vérification ; manifeste qui les déclare, rien n'est chargé ; manifeste sans elles, chargées une seule
fois, et le texte se dessine vraiment dans la police chargée ; échec puis nouvel essai ; les styles du Coran les
demandent une fois, en arrière-plan ; préchargement : rien avant le
premier écran, une seule fois après le délai, rien pendant un appel puis relance après l'appel, rien en économie de
données, relances bornées hors ligne ; catalogue relu sur les fichiers.

**Vérifications du dépôt** (30/11/2026, sur la branche) : `dart run slang` et `build_runner` sans diff ;
`dart analyze --fatal-infos` sans remarque ; `flutter test` complet : 23 785 réussis, 9 819 sautés (captures sans
`CAPTURE_DIR`), 0 échec ; `verifier_jetons` sans violation ; `verifier_branchement` : aucun fichier nouveau non atteint ;
`verifier_conversations` sans écart. Les scénarios SQL ne sont pas concernés (aucune migration).

## 5. Autres gains repérés, non faits

1. **Le texte du Coran vient de Postgres, page par page.** Deux lectures par page, plus les pages voisines dans la
   salle : avec des milliers d'élèves qui lisent en même temps, c'est la plus grosse charge du Coran sur la base, pour
   un texte qui ne change jamais. Le texte de l'édition (KFGQPC) est déjà dans le code ; la base ne sert qu'au texte
   Tanzil et au juz. Un fichier statique versionné, servi et gardé par ce moteur, ramènerait la lecture d'une page à
   zéro requête en base.
2. **La mise en page de Médine pèse 4,04 Mo de JavaScript** (arabe échappé). En fichier de données UTF-8 servi par le
   moteur : 1,50 Mo brut, gardé sur l'appareil, et autant de JavaScript en moins à lire par le téléphone.
3. **Le « hors ligne » de la Bibliothèque est perdu à chaque rechargement sur le web** (`CacheMediaFichiers`, mémoire
   seule). Le brancher sur le dépôt du moteur le rendrait durable. Décision à prendre avant : un document gardé reste
   lisible sur l'appareil après un retrait de droit.
4. **Ouvrir l'application sans réseau** demande un service worker minimal (la coquille et le cache du moteur). Retiré le
   29/10 parce que celui de Flutter rechargeait la page ; c'est une décision du directeur.
5. `web/vercel.json` (zone interdite) : garder un jour en cache le moteur de rendu et les polices, déjà proposé le 29/10
   (`OUVERTURE-RAPIDE-2026-10-29.md`), facultatif.
