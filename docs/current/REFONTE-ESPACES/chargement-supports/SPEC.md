# Les états de chargement des supports : spécification proposée (lot CHARGEMENT-SUPPORTS)

03/12/2026. Ordre du directeur : « il faut aussi des états de chargement pour les supports y compris le Moushaf surtout
côté élève ». **Conception seulement : aucun code, rien n'est modifié dans l'application.** Maquettes :
`maquettes/index.html`. Images : `captures/`. Code lu sur `origin/main` au commit `59d36aec`.

Consigne n° 34 du directeur (03/12, nuit) : plus aucune question. Les points ouverts sont arbitrés au §6, chacun
daté, justifié en pensant d'abord à l'élève, et réversible.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **« Le document arrive… » n'existe pas en production.** L'état `EtatSupportRecu.enChargement`
   (`vue_seance.dart:323-337`, texte `vue_seance.dart:1619-1642`, recouvrement `surface_page_fixe.dart:519-545`)
   n'est alimenté que par la démonstration (`demo/seance_demo.dart:729`). Aucune ligne de production ne met
   `supportRecu` à autre chose que `pret` ; `depuis_salle.dart:7` le dit : « BR-1 ne les a pas câblés ». Chez l'élève,
   quand l'enseignant partage, rien ne dit que quelque chose arrive. BR-1 est « un lot sans date » : c'est un blocage,
   annoncé ici. Le §5 le contourne sans serveur : l'état se déduit de la lecture de la page sur l'appareil de l'élève.
2. **La salle ne partage que le Coran.** `supportsDeSalleProvider` rend une liste vide hors démonstration
   (`lecteur_support.dart:197-206` ; « la Bibliothèque de production ne contient aucun support le 11/11/2026 »).
   Un PDF ou une image de la Bibliothèque ne se partage donc pas aujourd'hui dans la salle ; les états ci-dessous
   pour un document partagé reposent sur `PageImageSupport` (`lecteur_support.dart:341-412`), écrit mais sans donnée.
   Je n'ai pas vérifié l'état de la Bibliothèque en base aujourd'hui.
3. **Un refus du serveur est dit « connexion » ou « réseau » à la personne.** `eleve.coran.indisponibleDetail`
   (« Dès que le réseau revient… »), `salle.support.pageIllisibleDetail` (« la connexion a peut-être été coupée »),
   `tc.bibliotheque.erreurDetail` (« La connexion a peut-être été coupée ») et l'icône hors ligne
   (`vue_page_mushaf.dart:433`, `vue_focus_classe.dart:47`, `vue_verset_agrandi.dart:147`) s'affichent quelle que soit la
   cause. Le moteur connaît pourtant deux causes pour la police (`EchecLivre`, motifs `reseau` et `integrite`,
   `chargeur_livres.dart:15-24`), qu'il écrase en un booléen (`police_mushaf.dart:29-31`, `polices_livres.dart:51`).
4. **Un tour de page de l'enseignant peut échouer en silence.** `salle_page.dart:2592`, `:2689`, `:2726` jettent le
   `SortPresentation` ; seul le panneau (`panneau_enseignant.dart:182`) le lit, et son texte
   (`enseignant.salle.echecPresentation`) parle d'un « verset » alors qu'on partageait une page.
5. **Aucun état « hors ligne » propre au mushaf ni aux supports de la salle** (`grep horsLigne` dans `tc_mushaf/`,
   `page_coran_salle.dart`, `lecteur_support.dart` : aucun usage, hors l'icône). Seules la Bibliothèque
   (`rendu_ressource.dart:149,290`, `surface_bibliotheque.dart:133`, `onglet_bibliotheque.dart:68-130`) et l'île de
   la salle le disent.
6. **Rien n'est prouvé en production.** Les maquettes sont du HTML rendu par Chromium, pas Flutter ; les seuils
   (180 ms, 8 s, 20 s) sont ceux du code ; la forme de la page (largeur de ligne, 15 lignes) vient de D4 et d'une
   mesure sur ses captures, pas de l'application lancée. Les textes arabes sont une proposition à relire.
7. **Le lot C6 (écrans de chargement avec Praxis) n'existe sur aucune branche** : `git branch -r | grep c6` ne
   rend rien. Je ne duplique rien ; ces écrans sont ceux du démarrage de l'application, pas ceux d'un support.

## 1. Inventaire : ce que voit aujourd'hui l'élève, puis l'enseignant

Légende des trous : **vide** (rien, écran blanc ou page vide), **roue** (indicateur sans mot), **saut** (la mise en
page change à l'arrivée), **faux** (phrase inexacte).

### 1.1 La page du Coran, lecture hors salle (« Apprendre », route `eleveCoran`) : élève et enseignant, même écran

| Moment | Ce qu'on voit | Source | Trou |
| :-- | :-- | :-- | :-- |
| Ouverture, une ou deux pages, page pas encore lue | Une carte (`AppCard`) avec `Skeleton.texte(6)` : six barres en haut d'un cadre de la hauteur de l'édition. Ni ornement, ni numéro de page, ni tête | `vue_page_mushaf.dart:343-358`, appelé `:253` | **saut** (le cadre et l'ornement n'arrivent qu'avec la page), six lignes au lieu de quinze |
| Les 180 premières ms | Carte vide : `Skeleton` ne s'affiche qu'après `delaiSquelette` | `skeleton.dart:177`, `app_mouvement.dart:401` | **vide** (180 ms) |
| Ouverture en deux pages | Le lecteur attend les deux pages avant de poser l'ouverture « d'un seul tenant » | `vue_page_mushaf.dart:196-215` | volontaire, bon |
| Police de l'écriture en lecture | `Skeleton.texte(6)` | `vue_page_mushaf.dart:488-490` | idem |
| Page en chargement dans le VM | `Skeleton.texte(6)` | `vue_page_mushaf.dart:427` | idem |
| Lecture agrandie, vue « focus » | `CircularProgressIndicator.adaptive()` seul, centré, sans mot, sans cadre | `vue_verset_agrandi.dart:55,109`, `vue_focus_classe.dart:38` | **roue** |
| Lecture agrandie, page lue mais composition en cours | `Skeleton.texte(6)` | `vue_verset_agrandi.dart:134` | idem |
| Chargement lent (> 8 s) | Rien de plus. `ChargementAvecDelais` / `BlocAsynchrone` ont le seuil de 8 s (`app_delais.dart:21`) mais ne sont pas utilisés ici | `chargement_avec_delais.dart:78` | **vide** |
| Échec de la page | `EmptyState` « Le texte n'a pas pu être chargé », icône hors ligne, « Dès que le réseau revient, ta page se rouvre ici », « Réessayer » | `vue_page_mushaf.dart:428-437`, i18n `eleve.coran.indisponible*` | **faux** si le serveur a refusé ; « se rouvre ici » promet une relecture qui n'existe pas |
| Police absente | `EmptyState` « La page du Coran ne s'affiche pas sur cet appareil » | `vue_page_mushaf.dart:494-500` | une seule phrase pour réseau et intégrité |
| Page vide en base | « Cette page est vide / Le texte n'a pas été installé… » | `vue_page_mushaf.dart:439-444` | bon, inchangé |
| Hors ligne | Même `EmptyState` que l'échec, icône hors ligne | idem | **faux** (ne distingue pas hors ligne et refus) |
| Page suivante | `allowImplicitScrolling` fait construire les feuillets voisins (`vue_page_mushaf.dart:149-152`) ; `prechargerLivresALaLecture` lit le livre en tâche de fond (`mushaf_page.dart:186`, `prechargement_livres.dart:100`). Un « Aller à » qui saute loin retombe sur la ligne 1 | | rien de visible : bon quand c'est prêt, **saut** sinon |
| Changement de page (flèches) | Les flèches existent (`fleches_page_mushaf.dart`) ; aucune n'indique qu'une page se lit | | **vide** |

### 1.2 La page du Coran partagée dans la salle (`/salle`)

| Qui | Moment | Ce qu'on voit | Source | Trou |
| :-- | :-- | :-- | :-- | :-- |
| Élève | L'enseignant vient de partager | `PageCoranSalle(numero)` : s'il y a déjà une page, elle reste (`_montree`) ; sinon un seul bloc plein `Skeleton`, à la forme d'une page entière, sans cadre ni ornement ni numéro | `page_coran_salle.dart:182-232` | **saut** (la page arrive avec son cadre), aucun mot : l'élève ne sait pas que ça arrive (§0.1) |
| Élève | Partage très lent | Idem, indéfiniment | | **vide** de phrase |
| Élève | Échec | `EmptyState` « La page du Coran ne s'affiche pas sur cet appareil » (+ police), « Réessayer » | `page_coran_salle.dart:196-210` | **faux** (une phrase pour tout) |
| Élève | Hors ligne | L'île de la salle et un bandeau de secours disent le réseau de l'appel (`salle_seance.dart:3132`) ; rien sur la page | | page sans phrase propre |
| Enseignant | Il touche « Partager page N » | Le bouton du panneau n'a pas d'état ; une barre fine indéterminée en haut de la page (`_BarrePreparation`, `page_coran_salle.dart:289-303`) ; l'ancienne page reste ; la classe ne reçoit la page qu'une fois lue (`presentation_coran.dart:105-140`) | | **roue** (barre sans mot) |
| Enseignant | Les voisines | `_prechargerVoisines` lit n-1 et n+1 (`page_coran_salle.dart:153-157`, `moteur_mushaf.dart:42`) : le tour suivant est immédiat | | bon, **à garder** |
| Enseignant | Échec de lecture | Panneau : « Ce verset n'a pas pu être situé… » ; flèches et « Reprendre » : rien (§0.4) | `panneau_enseignant.dart:182`, `salle_page.dart:2592` | **faux** et **vide** |
| Enseignant | Hors ligne | Comme l'élève | | idem |
| Enseignant | « Afficher » (lecture pour soi) | `PageCoranSalle(numero)` du `LecteurSupport`, sans clé : la page lue reste pendant la lecture, puis fondu (`salle_page.dart:2580-2586`) | | bon ; même trou de phrase au premier affichage |

### 1.3 Un document de la Bibliothèque (PDF, image)

| Où | Moment | Ce qu'on voit | Source | Trou |
| :-- | :-- | :-- | :-- | :-- |
| Détail d'un document (élève et enseignant) | Lecture du détail | `Skeleton.texte(6)` | `detail_ressource_page.dart:92` | forme de texte, pas de document |
| | Échec du détail | `EmptyState`, « Réessayer » | `:84-91` | une phrase, « connexion » |
| PDF | Ouvrir | Le PDF ne s'affiche pas dans l'application : « Ouvrir » demande un lien court et l'ouvre dans un nouvel onglet. Pendant la demande, le bouton tourne (`enCours`) sans changer son libellé ; aucun seuil lent | `rendu_ressource.dart:140-170,200-222` | **roue** ; aucune phrase si c'est lent |
| PDF | Échec | Trois phrases : hors ligne, bloqué par le navigateur, « n'a pas pu être obtenu pour le moment » ; ouverture indisponible | `rendu_ressource.dart:181-191`, i18n `tc.bibliotheque.rendu.*` | la 3e ne dit pas la cause |
| Image | Chargement | `Skeleton.texte(4)` : quatre barres, pas la forme d'une image | `rendu_ressource.dart:428` | **saut** |
| Image | Échec | « L'image n'a pas pu être chargée pour le moment » ou « ne peut pas être affichée » | `:407-426` | la 1re ne dit pas la cause |
| Liste (Apprendre, Bibliothèque) | Chargement, vide, échec, hors ligne | `Skeleton.liste(4)` ; échec distingué du hors ligne | `onglet_bibliotheque.dart:64-131`, `surface_bibliotheque.dart:252` | bon, inchangé |
| Vignettes de couverture | Image par `Image.network` ; la couverture par défaut reste dessous | `vignette_ressource.dart:232-253` | bon (aucun trou : rien de blanc) |
| Salle, panneau de la Bibliothèque (enseignant) | Il ouvre un document | Le bouton du pied dit « Ouverture du document… » avec son indicateur ; échec : « Fichier non ouvert. » + « Le fichier de ce document est indisponible. Réessayez… » | `bibliotheque_seance.dart:135-146,281-287,364` | bon pour l'ouverture ; la phrase d'échec ne dit pas la cause ; pas de phrase si lent |
| Salle, support à pages d'images | Chargement : `Skeleton.texte(6)` ; échec : « Cette page ne s'affiche pas… la connexion a peut-être été coupée » + « Réessayer » | `lecteur_support.dart:372-412`, i18n `salle.support.*` | forme de texte ; **faux** (connexion) |

**La fiche de séance** (`features/salle/fiche_seance.dart`) n'est pas un support chargé : c'est une carte de
l'enseignant. Hors périmètre.

## 2. Ce qui existe déjà et que ce lot réutilise

- `Skeleton` (`lib/core/widgets/skeleton.dart`) : le délai de 180 ms, la phrase « rien d'inventé », l'exclusion de la
  sémantique. Le lot ne crée pas un second squelette. Il y ajoute la forme `Skeleton.pageMushaf` (15 lignes de mots).
- `ChargementAvecDelais` et `BlocAsynchrone` (`lib/core/widgets/`) : les seuils 8 s (`chargementProlonge`) et 20 s
  (`requeteMax`) de `AppDelais`, la borne de réessais. Le lot s'y branche ; il n'invente aucun minuteur.
- `EmptyState` et `EtatSansTexteLecteur` : l'état d'échec (message, invitation, « Réessayer »). On les garde.
- `OfflineBanner` et `horsLigneProvider` (`lib/core/reseau/service_reseau.dart`) : la source du fait « hors ligne ».
- `PageCoranSalle` : l'ancienne page qui reste, le fondu (`FonduAuChangement`), la barre `_BarrePreparation`, les voisines
  préchargées (PAGES-FLUIDES, directeur 12/11/2026). **On garde tout.**
- `_SupportRecu` (`surface_page_fixe.dart`) : le texte posé sur la page par-dessus. Il sert à l'élève.
- `ActionPrincipale(enCours:)` : le bouton qui dit lui-même son état.
- `DECISION-FLUIDITE-2026-11-07.md` : voir §4.
- D4 (mushaf) : papier, cadre, ornement, tête, pied, en-tête du lecteur, flèches. D3 (salle) : l'habillage. Leurs feuilles
  de style sont copiées sans changement dans `maquettes/base-d4-*.css`.

## 3. Les états, support par support

Les captures sont dans `captures/` ; chacune a été regardée. Sauf mention, le texte est à l'écran en français ; l'arabe est
montré pour le mushaf.

### 3.1 Le principe commun

1. **La page ne s'efface jamais.** Le cadre, l'ornement, la tête (deux barres), le pied et **le numéro de la page demandée**
   sont posés dès la première image (0 ms). Ils ne dépendent d'aucune donnée : le numéro est celui de la demande. Seules
   les lignes attendent les 180 ms de `Skeleton`. Aucun logo sur la page du Coran ; l'ornement est celui de l'application.
2. **Le squelette a la forme de ce qui arrive** : quinze lignes de « mots » justifiés, de largeurs variées mais
   déterministes (pas de jitter), jamais un texte inventé.
3. **Le mot vient avec l'état, pas avant** : sous 8 s, la ligne de position de l'en-tête dit « chargement » ; à 8 s une
   pastille dit que c'est long ; à 20 s ou sur échec connu, la phrase de la cause avec « Réessayer ».
4. **Une phrase vraie par cause.** Hors ligne, réseau, refus du serveur, écriture absente, page vide. « Connexion » et
   « réseau » ne servent que pour les deux premières. Cause inconnue : « La page N n'est pas arrivée », sans cause.
5. **« Réessayer » est le seul bouton plein** de l'état (K-56), jamais grisé, et la page garde son cadre.
6. **Mouvement réduit** : aucun reflet, aucun arc qui tourne ; la forme seule, la phrase reste.

### 3.2 Mushaf, lecture hors salle (élève, puis enseignant : même écran)

| État | Captures (élève 1440 / 412) | Ce qui est à l'écran |
| :-- | :-- | :-- |
| Chargement | `m-charge_1440_clair`, `m-charge_412_clair`, sombre 1280 / 1440 / 412, arabe clair et sombre | Cadre, ornement, tête, numéro, 15 lignes de mots, reflet. En-tête : « Page 467 sur 604 · chargement » |
| Ouverture en deux pages | `m-charge-deux_1440_clair` | Les deux pages attendent ensemble, ouverture d'un seul tenant (déjà le comportement, `vue_page_mushaf.dart:207-215`) |
| Lent, 8 s | `m-lent_*` | Pastille au milieu de la page : « La page 467 met du temps à arriver / Patientez : elle s'affichera dès qu'elle est là. Si elle n'arrive pas, vous pourrez réessayer ici. » Les barres continuent |
| Échec, réseau | `m-reseau_*` | Les barres cèdent la place au message dans le cadre : « La page 467 n'est pas arrivée / Votre appareil n'a pas pu la recevoir : le réseau est peut-être lent ou coupé. Réessayez. » |
| Échec, refus du serveur | `m-serveur_*` | « La page 467 ne s'ouvre pas pour l'instant / Rewayah a reçu votre demande mais n'a pas pu donner la page. Ce n'est pas votre réseau. Réessayez dans un instant ; si rien ne change, prévenez la direction. » |
| Écriture du Coran absente | `m-ecriture_*` | « L'écriture du Coran n'est pas installée sur cet appareil / Son téléchargement n'a pas abouti. Réessayez. » (si l'intégrité a échoué : « Le fichier reçu n'est pas celui attendu ; il n'a pas été utilisé. Réessayez ; si rien ne change, prévenez la direction. ») |
| Hors ligne | `m-hors_*` | Icône hors ligne (sans fond), « La page 467 n'est pas encore gardée sur cet appareil / Vous êtes hors ligne. Les pages déjà ouvertes restent lisibles. Réessayez quand le réseau est revenu. » |
| Lecture agrandie | `m-agrandie_*`, `m-agrandie-reseau_1280_clair` | Texte continu sans cadre aujourd'hui : il n'en prend pas. Quatre paragraphes de mots, le numéro au pied, mêmes phrases. Remplace la roue seule |
| Page suivante | `m-tour_*` | Trois situations : lue à l'avance (rien à voir), pas encore lue (cadre + barres), hors ligne non gardée (la phrase) |
| Le temps d'une attente | `m-temps_*` | 0 ms, 180 ms, 8 s, 20 s côte à côte |

Les mêmes phrases en **tutoiement** pour l'élève de l'Interface guidée (convention du dépôt : la clé de base tutoie, la
clé `…Vous` vouvoie) : « Ta page n'est pas arrivée : ton appareil n'a pas pu la recevoir, le réseau est peut-être lent ou
coupé. Réessaie. » ; « Rewayah n'a pas pu donner la page. Ce n'est pas ton réseau. Réessaie dans un instant ; si rien ne
change, dis-le à ton enseignant. » ; « Tu es hors ligne. Les pages déjà ouvertes restent lisibles. Réessaie quand le
réseau est revenu. »

### 3.3 Mushaf partagé dans la salle : élève d'abord

| État | Captures | Ce qui est à l'écran |
| :-- | :-- | :-- |
| L'enseignant vient de partager | `se-arrive_*` (clair, sombre, arabe) | Aussitôt : la page (cadre, ornement, numéro 468, barres) et la pastille « La page 468 arrive… » : c'est le message `ContenuPresente` qui porte le numéro, donc l'élève le sait avant d'avoir lu la page |
| Une page était déjà lue | `se-suivante_*` | L'ancienne page reste, voilée (mécanisme existant `Opacity(1 - opaciteVoile)`, `surface_page_fixe.dart:519-526`) ; la pastille dit « La page 469 arrive… » |
| Lent (8 s) | `se-lent_*` | « La page 468 met du temps à arriver / Le cours continue. Elle s'affichera dès qu'elle est là. » |
| Échec réseau | `se-reseau_*` | « La page 468 n'est pas arrivée / Votre appareil n'a pas pu la recevoir. Le cours continue. Réessayez. » |
| Échec serveur | `se-serveur_*` | « La page 468 ne s'ouvre pas / Rewayah n'a pas pu la donner. Ce n'est pas votre réseau. Le cours continue. Réessayez ; si rien ne change, dites-le à votre enseignant. » |
| Hors ligne | `se-hors_*` | « Vous êtes hors ligne / La page 468 s'affichera quand le réseau reviendra. Réessayez à ce moment-là. » |

L'habillage (barre d'appel, ruban, capsule) est le schéma de D4 : il ne propose rien et ne bouge pas.

### 3.4 Mushaf partagé dans la salle : enseignant

| État | Captures | Ce qui est à l'écran |
| :-- | :-- | :-- |
| Il partage ou tourne la page | `en-partage_*` | L'ancienne page reste (aucun saut). La flèche touchée devient un arc dans le même disque. La barre fine `_BarrePreparation` reste. Une notice, la languette sombre de D4 à sa place, dit « Lecture de la page 469 pour la classe… » |
| La lecture échoue | `en-refus_*` | Même languette : « La page 469 n'a pas pu être lue. Rien n'a été envoyé à la classe. » et « Réessayer ». Remplace le silence de `salle_page.dart:2592/2689/2726` et la phrase du « verset » |

### 3.5 Un document de la Bibliothèque

| État | Captures | Ce qui est à l'écran |
| :-- | :-- | :-- |
| Image, chargement | `d-image_*` | Un bloc à la forme d'une image (4/3 par défaut, §6) avec le reflet, et la légende « Chargement de l'image… » |
| Image, lent | `d-image-lent_*` | « L'image met du temps à arriver. Patientez ou réessayez. » |
| Image, échec réseau / serveur | `d-image-reseau_*`, `d-image-serveur_*` | Une phrase avec l'icône d'avertissement (sans fond), « Réessayer » en bouton secondaire |
| PDF, ouverture | `d-pdf_*` | Le bouton garde sa place et dit « Ouverture du document… » avec son arc (même modèle que la Bibliothèque de la salle) |
| PDF, lent | `d-pdf-lent_*` | Sous le bouton : « Le lien de lecture met du temps à arriver. Patientez ou réessayez. » |
| PDF, échec réseau / serveur / hors ligne | `d-pdf-reseau_*`, `d-pdf-serveur_*`, `d-pdf-hors_*` | Phrase de la cause + « Réessayer ». La phrase hors ligne existe déjà (« L'ouverture pourra se faire quand la connexion reviendra. ») : conservée |
| Salle, panneau (enseignant) : ouverture | `b-ouverture_*` | Inchangé : le bouton du pied dit « Ouverture du document… » |
| … lent / échec / hors ligne | `b-lent_*`, `b-reseau_*`, `b-serveur_*`, `b-hors_*` | Une phrase de la cause sous « Fichier non ouvert. » ; « Réessayer » au pied |

Le schéma du détail d'un document n'est pas redessiné : seule la zone du rendu est proposée.

## 4. Fluidité (`DECISION-FLUIDITE-2026-11-07.md`)

La décision sépare les actions courantes, affichées tout de suite, et les actions sensibles (argent, compte, droits,
suppression), attendues avec une belle animation. **Tourner une page, ouvrir un document, partager une page sont des
actions courantes.** Donc : le tour de page se fait tout de suite vers le cadre de la page voisine (jamais « attendre
d'avoir la page pour tourner ») ; l'enseignant voit sa demande prise en compte à l'instant (arc dans la flèche, notice) ;
si la lecture échoue, il revient en arrière avec la phrase (l'ancienne page n'a jamais été quittée côté classe, car la
classe ne reçoit rien tant que la page n'est pas lue : `presentation_coran.dart:105-140`). Aucune des actions de ce lot
n'est sensible : pas d'attente bloquante, pas d'animation de cérémonie.

## 5. Comment l'élève sait que ça arrive, sans serveur (contournement de BR-1)

L'état « arrive / lent / échec » du support reçu se **déduit sur l'appareil de l'élève** : le message de partage
(`ContenuPresente`, déjà reçu) donne le numéro de page ; `pageMushafProvider(n)` et `policeMushafDisponibleProvider`
donnent la lecture. On remplit `VueSeance.supportRecu` depuis ces deux fournisseurs dans `depuis_salle.dart`, au lieu
d'attendre BR-1. Le temps (8 s, 20 s) vient de `AppDelais`. Rien n'est ajouté au serveur, aucun appel nouveau.

## 6. Arbitrages (consigne n° 34 : plus de question ; décisions réversibles)

Chaque arbitrage pense d'abord à l'élève : ce qui le rassure vite, ce qui lui dit vrai, ce qui ne l'oblige à aucun geste
pendant le cours.

| N° | Point ouvert | Arbitrage du 03/12/2026 | Pourquoi (l'élève d'abord) | Pour revenir en arrière |
| :-- | :-- | :-- | :-- | :-- |
| A1 | Le reflet du `Skeleton` est un dégradé (`skeleton.dart:308`) ; `DECISION-ANTI-GENERIQUE` interdit les dégradés ; `DECISION-FLUIDITE` §2 impose le reflet | Dans ces états : **une bande pleine à bords nets, en translation seule, sans dégradé**. Le `Skeleton` partagé n'est pas touché par ce lot ; le retrait de son dégradé est du lot anti-générique (§5 de cette décision) | L'élève qui attend veut un signe de vie ; il n'a pas besoin d'un effet. Une bande pleine le donne sans tic générique | Reprendre `Skeleton` tel quel : une ligne |
| A2 | Cadre de la page : l'application dessine un ornement en haut et en bas ; D4 propose un cadre fermé | L'état d'attente **dessine exactement le cadre de la page lue**, quel qu'il soit. Les maquettes montrent celui de D4 ; si D4 n'est pas retenu, la même construction donne le cadre actuel | Rien ne doit sauter à l'arrivée : un élève qui mémorise par la position garde ses repères | Le squelette partage la géométrie de `PageMadina15` : un seul réglage |
| A3 | Papier de la page en salle : l'application la pose sur `surfaceQuran` ; D3 sur crème ; D4 sur blanc | Le squelette prend **le papier de la page lue au même endroit** (jamais un autre fond) ; les maquettes montrent celui de D4 partout | Un changement de fond à l'arrivée se lit comme un clignotement | Même règle, une variable |
| A4 | Relecture au retour du réseau | **Une relecture automatique, une seule, au retour du réseau, de la page demandée** ; « Réessayer » reste visible. La phrase hors ligne ne promet donc rien d'autre que ce qui est fait | Un élève en cours ne doit pas chercher un bouton ; et la phrase est vraie | Retirer l'écouteur ; la phrase dit déjà « Réessayez quand le réseau est revenu » |
| A5 | Sans type d'erreur du serveur | Le client classe lui-même : hors ligne si `horsLigneProvider`, réseau si aucune réponse en 20 s ou `EchecLivre.reseau`, serveur si une réponse d'erreur est reçue, intégrité si `EchecLivre.integrite`. **Cause inconnue : « La page N n'est pas arrivée », jamais « connexion »** | Ne jamais accuser le réseau d'un élève quand le serveur a refusé | La classification est une fonction pure |
| A6 | Forme du bloc d'une image | Les dimensions de l'artefact si le port les donne (non vérifié), sinon **4/3** | Évite le saut ; 4/3 est la forme la plus courante, pas une promesse | Une constante |
| A7 | Pages 1 et 2 de l'édition (moins de lignes) | Quinze lignes pour toutes en attendant la vérification dans `moteur_mushaf`, au plus tard le jour du codage | Une page de plus ou de moins n'est pas un trou ; l'erreur inverse (garder un réglage faux) n'existe pas ici | Paramètre du nombre de lignes |
| A8 | Texte de l'état lent | **Aucune cause dite avant 20 s** | On ne sait pas encore ; dire « réseau » serait peut-être faux | |
| A9 | Notice de l'enseignant | **La languette sombre de D4**, à sa place, plutôt qu'un nouvel élément | Rien ne se déplace (§3 de DECISION-ANTI-GENERIQUE) | |
| A10 | Salle : élève hors ligne | La page dit sa propre phrase en plus de l'île de la salle ; elle ne répète pas l'île | L'élève doit savoir pourquoi la page manque, pas seulement que le réseau est mauvais | |
| A11 | « Support » est un mot interdit (`mots-rewayah`) | Les textes disent « page », « document », « Bibliothèque » ; « support » reste dans le code | Vocabulaire du dépôt | |
| A12 | Ordre de construction | (1) cause et seuils dans `lib/core/` ; (2) lecteur hors salle ; (3) salle, élève puis enseignant ; (4) documents. Une étape, une PR | Le lecteur hors salle est le plus utilisé par l'élève | |

## 7. Ce qui bouge par rapport à l'application actuelle

Source commune des lignes d'ajout : « il faut aussi des états de chargement pour les supports y compris le Moushaf
surtout côté élève » (directeur, 03/12/2026). Rien d'autre ne bouge ; toute autre chose reste à sa place actuelle.

| Élément | Avant → après | Phrase du directeur, ou source |
| :-- | :-- | :-- |
| Squelette de la page du Coran (lecteur) | Carte de six barres en haut d'un cadre sans ornement (`vue_page_mushaf.dart:343`) → le cadre, l'ornement, la tête, le numéro et quinze lignes de mots | « états de chargement pour les supports y compris le Moushaf » ; ordre du pilote : le chargement du mushaf garde son cadre et son ornement |
| Lecture agrandie en chargement | Roue seule (`vue_verset_agrandi.dart:55,109`) → paragraphes de mots et le numéro en pied | « états de chargement pour les supports y compris le Moushaf » |
| En-tête du lecteur pendant le chargement | « Page 467 sur 604 » (+ juz) → « Page 467 sur 604 · chargement » ; même place, même police | idem |
| Chargement lent | Rien → une pastille au milieu de la page | idem |
| Échec, hors ligne | Une carte `EmptyState` à icône hors ligne pour tout → un message dans le cadre, une phrase par cause | idem ; règle K-59 (`lib/CLAUDE.md`) |
| Élève en salle, à l'arrivée d'un partage | Aucun signe → la page (cadre, numéro) et « La page N arrive… » | « surtout côté élève » |
| Élève en salle, échec ou lent | Phrase unique → une phrase par cause, « Réessayer » sans quitter la séance | idem |
| Enseignant qui partage | Barre fine sans mot → la barre reste ; l'arc dans la flèche touchée ; la languette de D4 dit l'état | idem |
| Enseignant, lecture échouée | Silence (3 chemins) et phrase du « verset » → la languette et « Réessayer » | idem |
| Image d'un document | Quatre barres de texte → un bloc à la forme d'une image et sa légende | idem |
| Bouton « Ouvrir » (PDF) | Tourne sans changer de mot → « Ouverture du document… » (modèle de la salle) | idem |
| Phrases d'échec des documents | « pas pu être obtenu pour le moment » → une phrase par cause | idem ; K-59 |

Rien n'est retiré de la liste des éléments : flèches, en-tête, choix de l'affichage, île, colonne, ruban, pilule.

## 8. Contrôle avant de dire que c'est fini

- Recherche dans les fichiers de ce lot : `border-left`, `border-inline-start`, `gradient`, `box-shadow`,
  `text-transform`, emoji. Résultat (03/12/2026, relevé sur `chargement.css` et `chargement.html`) : aucun `border-left`, `border-inline-start`, `gradient`, `text-transform`, aucun emoji ; les `box-shadow` restants sont des filets de 1 px (`0 0 0 1px`, un contour et non une ombre) et une seule ombre portée, celle de la languette de l'enseignant (`.notice-ens`, élément qui flotte, copiée de D4). Les ombres restantes sont celles des éléments qui flottent
  (languette, pastille de D4 copiées sans changement), et `base-d4-*.css` est la copie de D4, non modifiée.
- Un regard sur chaque capture, à 412, 1280 et 1440, clair et sombre, et arabe pour le mushaf.
- Une seule barre de défilement : la page défile, jamais un cadre (les planches `m-tour` et `m-temps` défilent avec la page).
- Pas de carte de téléphone étirée : à 1280 et 1440, le contenu des documents est une colonne de 760 au plus.
- Aucun logo sur la page du Coran : seul l'ornement.
- Les nouveaux libellés sont à déclarer dans `tool/libelles_sources.json` avec cette décision pour source, au codage.
