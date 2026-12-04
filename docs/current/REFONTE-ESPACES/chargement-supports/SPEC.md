# Les états de chargement des supports : spécification proposée (lot CHARGEMENT-SUPPORTS)

03/12/2026, révisée le 03/12/2026 après la revue indépendante de la PR #809. Ordre du directeur : « il faut aussi des
états de chargement pour les supports y compris le Moushaf surtout côté élève ». **Conception seulement : aucun code,
rien n'est modifié dans l'application.** Maquettes : `maquettes/index.html`. Images : `captures/`. Code lu sur
`origin/main` au commit `59d36aec`.

Consigne n° 34 du directeur (03/12, nuit) : plus aucune question. Les points ouverts sont arbitrés au §6, chacun
daté, justifié en pensant d'abord à l'élève, et réversible.

**D'où viennent les sources (dit en premier).** `DECISION-ANTI-GENERIQUE-2026-12-03.md` est, à la date de cette
révision, sur la branche `claude/jolly-turing-urmofs` ; elle entre dans `main` avec la PR #795. Je la cite pour cette
raison et pas autrement. **D4 (cadre fermé, papier blanc, languette) est sur `claude/jolly-turing-urmofs-d4-mushaf` et
n'est pas validée** : le dessin principal des maquettes n'en dépend donc plus. Il montre le mushaf **qui est dans
l'application aujourd'hui** (`cadre_ornement.dart` : un ornement en haut et en bas entre deux filets, sans bords
latéraux ; la carte `AppCard` autour). La variante sur le cadre de D4 existe à côté, marquée « si D4 est validé »
(captures `*_d4`).

## 0. Ce qui est faux, bloqué ou non prouvé

1. **BLOCAGE, à annoncer au directeur le jour même : `supportsDeSalleProvider` est vide en production.**
   (`lecteur_support.dart:199-207` ; `PLAYGROUND=false` dans `flutter-deploy.yml:158` ; aucune surcharge dans `lib/`.)
   La salle ne partage donc que le Coran : un PDF ou une image de la Bibliothèque ne se partage pas aujourd'hui dans la
   salle, et les états de document partagé (`PageImageSupport`, `lecteur_support.dart:341-412`) sont écrits mais sans
   donnée. Ce n'est pas un état normal : c'est une capacité « indisponible » sans date. Ce lot **ne le débloque pas** ;
   il est dit ici, et au §9, pour que le directeur tranche. Je n'ai pas vérifié l'état de la Bibliothèque en base.
2. **« La page arrive… » n'existe pas en production.** L'état `EtatSupportRecu.enChargement`
   (`vue_seance.dart:323-337`, texte `vue_seance.dart:1619-1642`, recouvrement `surface_page_fixe.dart:519-545`)
   n'est alimenté que par la démonstration (`demo/seance_demo.dart:729`) ; `DepuisSalle.vue` ne passe jamais
   `supportRecu`, donc la valeur par défaut `pret` s'applique, et `PorteeSupportRecu` (« Réessayer ») ne s'affiche
   jamais. BR-1 est « un lot sans date » : c'est un blocage, annoncé ici. **Nuance (revue) :** l'élève n'est pas devant
   rien. Au **premier** partage il voit un squelette (`page_coran_salle.dart:215-228`), et un `EmptyState` avec
   « Réessayer » en cas d'échec (`:196-210`). Le trou est au **tour de page** : l'ancienne page reste, sans aucun signe, et
   il manque la phrase « arrive », le voile, l'état lent et « Réessayer ». Le §5 le contourne sans serveur.
   (La note de `depuis_salle.dart:6-7`, « support est nul ici », est dépassée : `supportPresente` est rempli,
   `salle_page.dart:3201-3203`. Seul `supportRecu` reste vide.)
3. **Un squelette générique existe déjà partout** : `Skeleton.texte(6)`, six barres sans cadre, après `delaiSquelette`
   (lecteur : `vue_page_mushaf.dart:343-358`, `:427`, `:490` ; détail d'un document : `detail_ressource_page.dart:92`).
   Il est pauvre (pas d'ornement, six lignes sur quinze), mais ce n'est pas « aucun squelette ».
4. **Tout échec de page est dit « réseau », et la cause est perdue avant l'écran.** `chargeur_livres.dart:15-18,153-154` range
   dans `MotifEchecLivre.reseau` toute exception du téléchargement, refus du serveur compris ; `moteur_mushaf.dart:89-99`
   écrase ensuite la cause en un booléen ; `corpus_service_coran.dart:59-62`, `vue_lecteur.dart:98-101`. Résultat :
   `eleve.coran.indisponibleDetail` (« Dès que le réseau revient… »), `salle.support.pageIllisibleDetail` (« la connexion
   a peut-être été coupée »), `tc.bibliotheque.erreurDetail` et l'icône hors ligne (`vue_page_mushaf.dart:428-436`,
   `vue_focus_classe.dart:47`, `vue_verset_agrandi.dart:147`, `panneau_enseignant.dart:370-377`) s'affichent quelle que
   soit la cause, contre K-59 et contre LOT-DEPOT-SIMPLE (« jamais « connexion » pour un refus du serveur »). Le refus
   d'**intégrité** de la page (`chargeur_livres.dart:59-62,161`, `livre_tranches.dart:141-143`) n'a aucune phrase propre.
5. **Quatre chemins de partage de l'enseignant échouent sans rien dire** : `salle_page.dart:2592` (`_presenterPage`,
   Reprendre / Partager la page), `:2689` (flèches et choix du support), `:2726` (reprise de la page retenue),
   `:2737` (`_ouvrirCoran`, choix d'un verset). Le `SortPresentation` rendu par `presentation_coran.dart:116-137` est jeté.
   Seuls les boutons du panneau lisent le sort (`panneau_enseignant.dart:182`), et leur phrase parle d'un « verset » quand
   c'est une page qui a échoué (`enseignant.salle.echecPresentation`, `fr.i18n.json:11082`).
6. **Aucun état « hors ligne » propre au mushaf ni aux supports de la salle** (`grep horsLigne` dans `tc_mushaf/`,
   `page_coran_salle.dart`, `lecteur_support.dart` : aucun usage, hors l'icône). Seules la Bibliothèque
   (`rendu_ressource.dart:149,290`, `surface_bibliotheque.dart:133`, `onglet_bibliotheque.dart:68-130`) et l'île de la
   salle le disent.
7. **Rien n'est prouvé en production.** Les maquettes sont du HTML rendu par Chromium, pas Flutter ; les seuils
   (180 ms, 8 s, 20 s) sont ceux du code ; la forme de la page (quinze lignes, huit pour les pages 1 et 2) vient du code
   (`layout_madina_15.dart:31-34,211-213`) et de la géométrie de D4 pour la largeur de ligne, pas de l'application
   lancée. Les textes arabes sont une proposition à relire. Aucune de ces affirmations n'est une preuve du directeur.
8. **Règle d'origine du seau pour les images sur le web : non vérifiée** (`LOT-DEPOT-SIMPLE.md:125-126`). Tant qu'elle ne
   l'est pas, un blocage de navigateur échoue comme une coupure : les maquettes **n'accusent donc pas le réseau pour une
   image** (§3.5).
9. **Le lot C6 (écrans de chargement avec Praxis) n'existe sur aucune branche** : `git branch -r | grep c6` ne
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
| Élève | L'enseignant vient de partager | `PageCoranSalle(numero)` : s'il y a déjà une page, elle reste (`_montree`) ; sinon un seul bloc plein `Skeleton(hauteur, largeur)` (c'est le squelette générique de la salle), sans cadre ni ornement ni numéro | `page_coran_salle.dart:182-232` (`_squelette` `:215-228`) | **saut** (la page arrive avec son cadre) ; au tour de page, l'ancienne page reste sans aucun signe : l'élève ne sait pas que la suivante arrive (§0.2) |
| Élève | Partage très lent | Idem, indéfiniment | | **vide** de phrase |
| Élève | Échec | `EmptyState` « La page du Coran ne s'affiche pas sur cet appareil » (+ police), « Réessayer » | `page_coran_salle.dart:196-210` | **faux** (une phrase pour tout) |
| Élève | Hors ligne | L'île de la salle et un bandeau de secours disent le réseau de l'appel (`salle_seance.dart:3132`) ; rien sur la page | | page sans phrase propre |
| Enseignant | Il touche « Partager page N » | Le bouton du panneau n'a pas d'état ; une barre fine indéterminée en haut de la page (`_BarrePreparation`, `page_coran_salle.dart:289-303`) ; l'ancienne page reste ; la classe ne reçoit la page qu'une fois lue (`presentation_coran.dart:105-140`) | | **roue** (barre sans mot) |
| Enseignant | Les voisines | `_prechargerVoisines` lit n-1 et n+1 (`page_coran_salle.dart:153-157`, `moteur_mushaf.dart:42`) : le tour suivant est immédiat | | bon, **à garder** |
| Enseignant | Échec de lecture | Les boutons du panneau : « Ce verset n'a pas pu être situé… » (`panneau_enseignant.dart:165-186`, `fr.i18n.json:11082`), alors que c'est une **page** qui a échoué. Quatre chemins de `salle_page.dart` n'affichent rien : `:2592`, `:2689`, `:2726`, `:2737` (§0.5) | | **faux** (le mot « verset ») et **vide** (quatre chemins, §0.5) |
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

- `Skeleton` (`lib/core/widgets/skeleton.dart`) : le délai de 180 ms, le reflet, la phrase « rien d'inventé », l'exclusion de
  la sémantique. **Le lot ne crée pas un second squelette et n'y touche pas** (DECISION-FLUIDITE : une seule animation, dans
  `lib/core/`). Il y ajoute seulement une forme, `Skeleton.pageMushaf` (quinze lignes de mots, huit pour les pages 1 et 2).
  Les maquettes montrent des barres **sans bande de reflet** : c'est l'instantané du `Skeleton` partagé, dont le reflet
  actuel n'est ni modifié ni redessiné ici (le retrait de son dégradé relève du lot anti-générique, §5 de cette décision).
- `CadreMushaf` (`lib/features/tc_mushaf/cadre_ornement.dart`) : l'ornement en haut et en bas entre deux filets, sans bords
  latéraux, 2 % de la hauteur par bande. **C'est le cadre des maquettes.**
- `ChargementAvecDelais` et `BlocAsynchrone` (`lib/core/widgets/`) : les seuils 8 s (`chargementProlonge`) et 20 s
  (`requeteMax`) de `AppDelais`, la borne de réessais. Le lot s'y branche ; il n'invente aucun minuteur côté écran.
- `EmptyState` et `EtatSansTexteLecteur` : l'état d'échec (message, invitation, « Réessayer »). On les garde.
- `OfflineBanner` et `horsLigneProvider` (`lib/core/reseau/service_reseau.dart`) : la source du fait « hors ligne ».
- `PageCoranSalle` : l'ancienne page qui reste, le fondu (`FonduAuChangement`), la barre `_BarrePreparation`, les voisines
  préchargées (PAGES-FLUIDES, directeur 12/11/2026). **On garde tout.**
- `_SupportRecu`, `PorteeSupportRecu` (`surface_page_fixe.dart:519-544,993-1008`, `vue_seance.dart:645,1619-1629`) : le texte
  posé sur la page et son « Réessayer ». Câblés ici pour la première fois en production (§5).
- `ActionPrincipale(enCours:)` : le bouton qui dit lui-même son état.
- Le panneau de l'enseignant (`panneau_enseignant.dart`) : il porte déjà le message de partage (A9).
- `DECISION-FLUIDITE-2026-11-07.md` : voir §4.
- D4 (mushaf) : **seulement pour la variante** « si D4 est validé ». Ses feuilles de style sont copiées sans changement dans
  `maquettes/base-d4-*.css` ; le dessin principal les surcharge pour retrouver le cadre de l'application. D3 (salle) :
  l'habillage (barre d'appel, ruban, colonne), schématique et sans proposition.

## 3. Les états, support par support

Les captures sont dans `captures/`, nommées `<scène>_<largeur>_<thème>[_ar|_tu|_d4].png`, à **412, 1280 et 1440**,
clair, et sombre pour un échantillon à chaque largeur ; chacune a été regardée. `_ar` : arabe (le mushaf) ; `_tu` :
Interface guidée (tutoiement, textes plus grands) ; `_d4` : variante « si D4 est validé ». Sauf mention, le texte est à
l'écran en français.

### 3.1 Le principe commun

1. **La page ne s'efface jamais.** Le cadre de la page (l'ornement du haut et du bas) est posé dès la première image
   (0 ms) ; il ne dépend d'aucune donnée. Le numéro de la page est celui de la demande : dans le lecteur, c'est l'en-tête
   « Page 467 sur 604 » (déjà là, avec « · chargement » en plus) ; en salle, il vient avec la pastille. Aucun logo sur la page
   du Coran ; l'ornement est celui de l'application.
2. **Le squelette a la forme de ce qui arrive** : quinze lignes de « mots » justifiés (huit pour les pages 1 et 2), de
   largeurs variées mais déterministes, jamais un texte inventé. C'est le `Skeleton` de `lib/core`.
3. **Rien ne s'affiche avant 180 ms** (`AppMouvement.delaiSquelette`) : ni barres, ni pastille, ni voile, ni phrase. Un
   élève qui tourne vite les pages ne voit aucun clignotement. Puis, sous 8 s : les barres et « · chargement » ; à 8 s : une
   pastille dit que c'est long ; à 20 s sans réponse : « La page N n'est pas arrivée. » **sans cause** (A8).
4. **Une phrase vraie par cause**, jamais devinée. Causes connues du chargeur et du moteur (A5) : hors ligne
   (`horsLigneProvider`), réseau (exception de transport), refus du serveur (réponse d'erreur), intégrité (empreinte
   différente), écriture du Coran absente. « Connexion » et « réseau » ne servent qu'aux deux premières.
5. **« Réessayer » est le seul bouton plein de l'état, au même rang partout** (K-56), pour une page, un document et le
   panneau de la Bibliothèque ; jamais grisé ; la page garde son cadre. **Exception : hors ligne, il n'y a pas de bouton**,
   parce que la page se rouvre d'elle-même au retour du réseau (A4, A13).
6. **Mouvement réduit** : aucun arc qui tourne ; la forme seule, la phrase reste.
7. **Un seul indicateur par attente** : les barres, ou l'arc du bouton, ou la barre fine de l'enseignant ; jamais deux.

### 3.2 Mushaf, lecture hors salle (élève, puis enseignant : même écran)

| État | Captures (1280 / 1440 / 412) | Ce qui est à l'écran |
| :-- | :-- | :-- |
| Chargement | `m-charge_*` (clair, sombre, arabe) ; `m-fatiha_*` (page 1, huit lignes) ; `m-charge-deux_*` | Le cadre (ornement haut et bas), quinze lignes de mots. En-tête : « Page 467 sur 604 · chargement » |
| Lent, 8 s | `m-lent_*` | Pastille au milieu de la page : « La page 467 met du temps à arriver / Patientez : elle s'affichera dès qu'elle est là. Si elle n'arrive pas, vous pourrez réessayer ici. » Les barres continuent |
| Échec, réseau | `m-reseau_*` | Les barres cèdent la place au message dans le cadre : « La page 467 n'est pas arrivée / Votre appareil n'a pas pu la recevoir : le réseau est peut-être lent ou coupé. Réessayez. » |
| Échec, refus du serveur | `m-serveur_*` | « La page 467 ne s'ouvre pas pour l'instant / L'académie a reçu votre demande mais n'a pas pu donner la page. Ce n'est pas votre réseau. Réessayez dans un instant ; si rien ne change, prévenez la direction. » |
| Échec, intégrité | `m-integrite_*` | « La page 467 n'a pas pu être vérifiée / Le fichier reçu n'est pas celui attendu ; il n'a pas été utilisé. Réessayez ; si rien ne change, prévenez la direction. » |
| Sans réponse à 20 s | `m-inconnue_*` | « La page 467 n'est pas arrivée / Réessayez. » : aucune cause, on ne la connaît pas |
| Écriture du Coran absente | `m-ecriture_*` | « L'écriture du Coran n'est pas installée sur cet appareil / Son téléchargement n'a pas abouti. Réessayez. » (phrase propre à la police, déjà existante) |
| Hors ligne | `m-hors_*` | Icône hors ligne (sans fond), « La page 467 n'est pas encore gardée sur cet appareil / Vous êtes hors ligne. Les pages déjà ouvertes restent lisibles. Celle-ci s'ouvrira d'elle-même quand le réseau reviendra. » **Sans bouton** |
| Lecture agrandie | `m-agrandie_*`, `m-agrandie-reseau_*` | Texte continu sans cadre aujourd'hui : il n'en prend pas, pas de cadre violet, pas de coupure : la page défile. Quatre paragraphes de mots, mêmes phrases. Remplace la roue seule |
| Page suivante | `m-tour_*` | Trois situations : lue à l'avance (rien à voir), pas encore lue (cadre, puis barres à 180 ms), hors ligne non gardée (la phrase) |
| Le temps d'une attente | `m-temps_*` | 0 ms (le cadre seul), 180 ms (les barres), 8 s (la pastille), 20 s (sans cause) |

Les mêmes phrases en **tutoiement** pour l'élève de l'**Interface guidée** (convention du dépôt : la clé de base
tutoie, la clé `…Vous` vouvoie), montrées par `m-reseau_*_tu`, `m-serveur_*_tu`, `m-hors_*_tu`, `m-inconnue_*_tu` et
`se-serveur_*_tu`, avec des textes plus grands : « Ton appareil n'a pas pu la recevoir : le réseau est peut-être lent ou
coupé. Réessaie. » ; « L'académie n'a pas pu donner la page. Ce n'est pas ton réseau. Réessaie dans un instant ; si rien
ne change, dis-le à ton enseignant. » ; « Tu es hors ligne. Les pages déjà ouvertes restent lisibles. Celle-ci s'ouvrira
d'elle-même quand le réseau reviendra. »

**Variante « si D4 est validé »** : `m-charge_*_d4`, `m-reseau_*_d4`, `se-arrive_1440_clair_d4`, `m-temps_1440_clair_d4`.
Cadre fermé, papier blanc, tête et pied avec le numéro ; les barres de tête n'apparaissent ni avant 180 ms ni sous un
échec. Si D4 est validé, la même construction (la géométrie de `Skeleton.pageMushaf` suit `PageMadina15`) la donne ;
sinon, les captures sans suffixe font foi.

### 3.3 Mushaf partagé dans la salle : élève d'abord

| État | Captures | Ce qui est à l'écran |
| :-- | :-- | :-- |
| L'enseignant vient de partager | `se-arrive_*` (clair, sombre, arabe) | Le cadre de la page aussitôt ; **à 180 ms**, les barres et la pastille « La page 468 arrive… » (le numéro vient de `ContenuPresente`, déjà reçu) |
| Une page était déjà lue | `se-suivante_*` | L'ancienne page reste ; **à 180 ms**, elle se voile (mécanisme existant, `surface_page_fixe.dart:519-526`) et la pastille dit « La page 469 arrive… » |
| Lent (8 s) | `se-lent_*` | « La page 468 met du temps à arriver / Le cours continue. Elle s'affichera dès qu'elle est là. » |
| Échec réseau | `se-reseau_*` | « La page 468 n'est pas arrivée / Votre appareil n'a pas pu la recevoir. Le cours continue. Réessayez. » |
| Échec serveur | `se-serveur_*` | « La page 468 ne s'ouvre pas / L'académie n'a pas pu la donner. Ce n'est pas votre réseau. Le cours continue. Réessayez ; si rien ne change, dites-le à votre enseignant. » |
| Hors ligne | `se-hors_*` | « Vous êtes hors ligne / La page 468 s'affichera d'elle-même quand le réseau reviendra. » Sans bouton |

L'habillage de la salle (barre d'appel, ruban, capsule) est un schéma : il ne propose rien et ne bouge pas.

### 3.4 Mushaf partagé dans la salle : enseignant

Le message de l'enseignant va **dans son panneau du Coran**, qui existe déjà (A9) : aucune languette, aucun élément ajouté
à la salle, rien ne recouvre la page.

| État | Captures | Ce qui est à l'écran |
| :-- | :-- | :-- |
| Il partage ou tourne la page | `en-partage_*` | L'ancienne page reste (aucun saut). La barre fine `_BarrePreparation` (existante) est le seul indicateur. Dans le panneau : « Lecture de la page 469 pour la classe… » |
| La lecture échoue | `en-refus_*` | Dans le panneau : « La page 469 n'a pas pu être lue. Rien n'a été envoyé à la classe. » puis la cause et « Réessayer » (bouton plein du panneau). Remplace le silence des **quatre** chemins de `salle_page.dart` et la phrase du « verset ». La phrase dit la cause (K-59), par les mêmes causes que l'élève |

Sur téléphone, le panneau est celui du tiroir de l'enseignant : même texte, même bouton.

### 3.5 Un document de la Bibliothèque

| État | Captures | Ce qui est à l'écran |
| :-- | :-- | :-- |
| Image, chargement | `d-image_*` | Un bloc à la forme d'une image (4/3 par défaut, A6), et la légende « Chargement de l'image… » (le bloc est l'indicateur, sans arc en plus). Sous-titre : « Image » (et non « Document PDF ») |
| Image, lent | `d-image-lent_*` | « L'image met du temps à arriver. Patientez ou réessayez. » |
| Image, échec | `d-image-echec_*` | « L'image n'a pas pu s'afficher. Réessayez ; si rien ne change, prévenez la direction. » **Aucune cause** : la règle d'origine du seau n'est pas vérifiée (§0.8) |
| Image, hors ligne | `d-image-hors_*` | « Vous êtes hors ligne. L'image s'affichera quand le réseau reviendra. » (le fait vient de `horsLigneProvider`, pas d'une supposition) |
| PDF, ouverture | `d-pdf_*` | Le bouton garde sa place et dit « Ouverture du document… » avec son arc (même modèle que la Bibliothèque de la salle) |
| PDF, lent | `d-pdf-lent_*` | Sous le bouton : « Le lien de lecture met du temps à arriver. Patientez ou réessayez. » |
| PDF, échec réseau / refus / hors ligne | `d-pdf-reseau_*`, `d-pdf-serveur_*`, `d-pdf-hors_*` | Phrase de la cause + « Réessayer » (bouton plein, même rang que partout). La phrase hors ligne existe déjà (« L'ouverture pourra se faire quand la connexion reviendra. ») : conservée |
| Salle, panneau (enseignant) : ouverture | `b-ouverture_*` | Inchangé : le bouton du pied dit « Ouverture du document… » |
| … lent / échec / hors ligne | `b-lent_*`, `b-reseau_*`, `b-serveur_*`, `b-hors_*` | La phrase de la cause est **juste sous** « Fichier non ouvert. » ; « Réessayer » au pied |

Le schéma du détail d'un document n'est pas redessiné : seule la zone du rendu est proposée.

## 4. Fluidité (`DECISION-FLUIDITE-2026-11-07.md`)

La décision sépare les actions courantes, affichées tout de suite, et les actions sensibles (argent, compte, droits,
suppression), attendues avec une belle animation. **Tourner une page, ouvrir un document, partager une page sont des
actions courantes.** Donc : le tour de page se fait tout de suite vers le cadre de la page voisine (jamais « attendre
d'avoir la page pour tourner ») ; l'enseignant voit sa demande prise en compte à l'instant (la barre fine existante, et la phrase dans son panneau) ;
si la lecture échoue, il revient en arrière avec la phrase (l'ancienne page n'a jamais été quittée côté classe, car la
classe ne reçoit rien tant que la page n'est pas lue : `presentation_coran.dart:105-140`). Aucune des actions de ce lot
n'est sensible : pas d'attente bloquante, pas d'animation de cérémonie.

## 5. Comment l'élève sait que ça arrive, sans serveur (contournement de BR-1)

L'état « arrive / lent / échec » de la page reçue se **déduit sur l'appareil de l'élève**, et **le calcul se fait dans
`salle_page.dart`**, pas dans `depuis_salle.dart` (fonction statique pure, qui ne lit que ce que `SallePage` a déjà lu et
n'ouvre aucun appel : K-28).

- `SallePage` connaît déjà la page présentée (`presentee`, `salle_page.dart:3196-3203`) ; il lit `pageMushafProvider(n)` et
  `policeMushafDisponibleProvider` pour ce numéro, et tient un **minuteur à état** (180 ms, 8 s, 20 s, lus dans
  `AppMouvement.delaiSquelette` et `AppDelais`), remis à zéro à chaque nouvelle page présentée. Il passe le résultat à
  `DepuisSalle.vue` en paramètre : `supportRecu`.
- **Un seul endroit pour la logique « lisible / en lecture / indisponible »** : aujourd'hui `PageCoranSalle` la porte seule
  (`page_coran_salle.dart:182-232`). On l'extrait en une fonction pure de `lib/core/tc_coran`, lue par `PageCoranSalle`
  (lecture pour soi de l'enseignant) et par `SallePage` (élève). Pas de seconde copie.
- **Le doublon `EmptyState` / `_SupportRecu` est tranché ainsi** : chez l'élève, la page garde son cadre et c'est
  `_SupportRecu` + `PorteeSupportRecu` qui parlent (pastille, voile, « Réessayer ») ; l'`EmptyState` de `PageCoranSalle` ne
  sert plus que pour la lecture que l'enseignant fait pour lui-même. La relecture de « Réessayer » est **la même** que celle
  de `page_coran_salle.dart:205-208` : `ref.invalidate(policeMushafDisponibleProvider)` puis `relireSourcesDeLaPage(ref, n)`.
- Pas de voile ni de pastille avant 180 ms ; la cause (§3.1, 4) vient du chargeur et du moteur (A5), jamais du seul temps.
- Rien n'est ajouté au serveur, aucun appel nouveau.

## 6. Arbitrages (consigne n° 34 : plus de question ; décisions réversibles)

Chaque arbitrage pense d'abord à l'élève : ce qui le rassure vite, ce qui lui dit vrai, ce qui ne l'oblige à aucun geste
pendant le cours. Tous datés du 03/12/2026. Révisés après la revue de la PR #809 : A1, A2, A3, A4, A5, A7, A9, A12 changent ;
A13 à A15 sont nouveaux.

| N° | Point ouvert | Arbitrage du 03/12/2026 | Pourquoi (l'élève d'abord) | Pour revenir en arrière |
| :-- | :-- | :-- | :-- | :-- |
| A1 | Le reflet du `Skeleton` est un dégradé (`skeleton.dart:308`) ; `DECISION-ANTI-GENERIQUE` (PR #795) interdit les dégradés ; `DECISION-FLUIDITE` §2 impose une seule animation, dans `lib/core/` | **Réutiliser `Skeleton` tel quel.** Aucune bande de reflet propre à ce lot, aucune nouvelle animation. Le retrait du dégradé du `Skeleton` relève du lot anti-générique | Une seule attente se ressemble partout : l'élève la reconnaît. Une bande à bords nets ressemblait à un défaut d'affichage | Ajouter une animation locale : une ligne, mais jamais hors de `lib/core/` |
| A2 | Cadre de la page : l'application dessine un ornement en haut et en bas (`CadreMushaf`) ; D4 propose un cadre fermé, non validé | Le dessin principal est **le cadre de l'application**, sans cadre fermé ; la variante D4 est dessinée à côté, marquée « si D4 est validé » | Rien ne saute à l'arrivée : l'élève qui mémorise par la position garde ses repères | `Skeleton.pageMushaf` suit la géométrie de `PageMadina15` : un seul réglage |
| A3 | Papier de la page en salle | Le squelette prend **le papier de la page lue au même endroit** (jamais un autre fond) | Un changement de fond à l'arrivée se lit comme un clignotement | Même règle, une variable |
| A4 | Relecture au retour du réseau, et Riverpod 3 qui relance un provider en échec (`moteur_mushaf.dart:80-82`) | **Une seule relecture automatique, au retour du réseau, de la page demandée**, portée par un drapeau par page (jamais en boucle). On ne compte pas ni ne coupe la relance interne de Riverpod : l'écran lit `hasValue` / `hasError` / `isLoading`, et montre l'échec tant que la page n'a pas de valeur. Si cette relecture échoue, la cause connue et « Réessayer » s'affichent | L'élève en cours de cours n'a rien à faire, et la phrase est vraie | Retirer l'écouteur du retour de réseau |
| A5 | Le client range tout dans `reseau` (`chargeur_livres.dart:17-18,153-154`) | **La distinction se fait dans le chargeur et dans le moteur** : un motif `serveur` (réponse d'erreur) s'ajoute à `reseau` (exception de transport) et `integrite` ; le moteur garde la cause (`MotifEchecLivre`) au lieu d'un booléen ; la police a déjà sa phrase. **À 20 s sans réponse : « La page N n'est pas arrivée. », aucune cause.** Une phrase pour l'intégrité (`m-integrite`). Une image ne dit aucune cause (§0.8) | Ne jamais accuser le réseau d'un élève quand le serveur a refusé, ni le serveur quand on ne sait pas | Le motif `serveur` est une valeur de plus : la retirer rend l'ancien comportement |
| A6 | Forme du bloc d'une image | Les dimensions de l'artefact si le port les donne (non vérifié), sinon **4/3** | Évite le saut ; 4/3 est la forme la plus courante, pas une promesse | Une constante |
| A7 | Pages 1 et 2 de l'édition | **Huit lignes** (`lignesPagesDebutMadina15 = 8`, `layout_madina_15.dart:34,211-213`), quinze pour les autres : la maquette `m-fatiha` le montre | Le squelette a déjà la forme de la page qui arrive | Un paramètre du nombre de lignes |
| A8 | Texte de l'état lent | **Aucune cause dite avant 20 s, ni à 20 s sans réponse** | On ne sait pas ; dire « réseau » serait peut-être faux | |
| A9 | Où dit-on l'état à l'enseignant | **Dans son panneau du Coran existant**, pas dans une languette | Rien ne recouvre la page ni l'ornement ; rien n'est ajouté à la salle | Une languette est possible si D4 est validé |
| A10 | Salle : élève hors ligne | La page dit sa propre phrase en plus de l'île de la salle ; elle ne répète pas l'île | L'élève doit savoir pourquoi la page manque, pas seulement que le réseau est mauvais | |
| A11 | « Support » est un mot interdit (`mots-rewayah`) | Les textes disent « page », « document », « Bibliothèque » ; « support » reste dans le code. **« L'académie », jamais « Rewayah » seul** (aligné sur l'arabe « الأكاديمية ») | Vocabulaire du dépôt | |
| A12 | Ordre de construction | **La salle d'abord**, parce que c'est elle qui a le trou le plus grave (§0.2 : le tour de page de l'élève, et le silence de l'enseignant, §0.5). Puis les causes, puis le lecteur hors salle, puis les documents. Une étape, une PR (§9) | L'élève ne sait pas qu'une page arrive : c'est là que l'on perd un cours | |
| A13 | Hors ligne : un bouton ou non | **Pas de bouton** pour une page : elle se rouvre d'elle-même au retour du réseau (A4). Pour un document (PDF, image), « Réessayer » reste : rien ne se relance seul | Un bouton qui ne sert à rien est un faux contrôle (`lib/CLAUDE.md`) | Ajouter le bouton : une ligne |
| A14 | Rang de « Réessayer » | **Un seul bouton plein, partout** (K-56), y compris dans les documents (qui avaient un bouton secondaire) | Un même geste, un même aspect | |
| A15 | Image : cause dite ? | **Non**, tant que la règle d'origine du seau n'est pas vérifiée ; hors ligne seulement si `horsLigneProvider` le dit | Ne pas accuser un réseau qui marche | Dès la règle vérifiée : ajouter `d-image-reseau` et `d-image-serveur` |

## 7. Ce qui bouge par rapport à l'application actuelle

Source commune des lignes d'ajout : « il faut aussi des états de chargement pour les supports y compris le Moushaf
surtout côté élève » (directeur, 03/12/2026). Rien d'autre ne bouge ; toute autre chose reste à sa place actuelle.
`DECISION-ANTI-GENERIQUE-2026-12-03` (qui entre dans `main` avec la PR #795) demande une source par ligne.

| Élément | Avant → après | Source |
| :-- | :-- | :-- |
| Squelette de la page du Coran (lecteur) | Carte de six barres en haut d'un cadre sans ornement (`vue_page_mushaf.dart:343`) → le cadre de l'application (ornement haut et bas) et quinze lignes de mots (huit pour les pages 1 et 2), par le `Skeleton` de `lib/core` | Directeur, 03/12 : « états de chargement pour les supports y compris le Moushaf » ; pilote, 03/12 : le chargement garde son cadre et son ornement |
| Lecture agrandie en chargement | Roue seule (`vue_verset_agrandi.dart:55,109`) → paragraphes de mots | Directeur, 03/12, idem |
| En-tête du lecteur pendant le chargement | « Page 467 sur 604 » (+ juz) → « Page 467 sur 604 · chargement » ; même place, même police | Directeur, 03/12, idem |
| Chargement lent | Rien → une pastille au milieu de la page, à 8 s | Directeur, 03/12, idem ; seuil `AppDelais.chargementProlonge` |
| Échec, hors ligne | Une carte `EmptyState` à icône hors ligne pour tout → un message dans le cadre, une phrase par cause ; hors ligne, plus de bouton | Directeur, 03/12 ; K-59 (`lib/CLAUDE.md`) ; LOT-DEPOT-SIMPLE (« jamais « connexion » pour un refus du serveur ») |
| Élève en salle, à l'arrivée d'un partage | Aucun signe au tour de page → voile et « La page N arrive… » à 180 ms | Directeur, 03/12 : « surtout côté élève » |
| Élève en salle, échec ou lent | Phrase unique → une phrase par cause, « Réessayer » sans quitter la séance | Directeur, 03/12, idem ; K-59 |
| Enseignant qui partage | Barre fine sans mot → la barre reste ; une phrase dans son panneau existant | Directeur, 03/12, idem ; A9 |
| Enseignant, lecture échouée | Silence (quatre chemins) et phrase du « verset » → une phrase juste dans le panneau, avec la cause et « Réessayer » | Directeur, 03/12, idem ; K-59 |
| Image d'un document | Quatre barres de texte → un bloc à la forme d'une image, sa légende, un sous-titre « Image » | Directeur, 03/12, idem |
| Bouton « Ouvrir » (PDF) | Tourne sans changer de mot → « Ouverture du document… » (modèle de la salle) | Directeur, 03/12, idem |
| Phrases d'échec des documents | « pas pu être obtenu pour le moment » → une phrase par cause ; « Réessayer » plein | Directeur, 03/12, idem ; K-56, K-59 |
| Panneau de la Bibliothèque de la salle | La cause tout en bas → la cause juste sous « Fichier non ouvert. » | Directeur, 03/12, idem ; K-59 |

Rien n'est retiré de la liste des éléments : flèches, en-tête, choix de l'affichage, île, colonne, ruban, pilule.

## 8. Contrôle avant de dire que c'est fini

- Recherche dans les fichiers de ce lot (`chargement.css`, `chargement.html`, `index.html`) : `border-left`,
  `border-inline-start`, `gradient`, `box-shadow`, `text-transform`, `drop-shadow`, emoji. Résultat du 03/12/2026, après
  révision : aucun `border-left`, `border-inline-start`, `gradient`, `text-transform`, `drop-shadow`, aucun emoji, aucun tiret long ;
  les six `box-shadow` restants sont tous des filets de 1 px (`0 0 0 1px`, un contour et non une ombre), aucune ombre portée
  (la languette de l'enseignant, seule ombre de la première version, est supprimée). `base-d4-*.css` est la copie de D4, non
  modifiée ; ses règles (ombre de `.la-papier`, cadre `::before`) sont surchargées par `chargement.css` pour le dessin
  principal, et ne servent que pour la variante D4.
- Un regard sur chaque capture, à 412, 1280 et 1440, clair et sombre, arabe pour le mushaf, tutoiement et variante D4.
- Une seule barre de défilement : la page défile, jamais un cadre (les planches `m-tour` et `m-temps` et la lecture
  agrandie défilent avec la page).
- Pas de carte de téléphone étirée : à 1280 et 1440, le contenu des documents est une colonne de 760 au plus.
- Aucun logo sur la page du Coran : seul l'ornement.
- Mots : « page », « document », « Bibliothèque » ; « l'académie », jamais « Rewayah » seul ; pas de mot « support ».
- Les nouveaux libellés sont à déclarer dans `tool/libelles_sources.json` avec cette décision pour source, au codage.

## 9. Lot de code (pour après la validation du directeur : rien n'est codé ici)

**Ordre d'après A12 : la salle d'abord.** Une PR par ligne, chacune avec ses tests et sa capture `docs/current/captures/E2E/<lot>/`
(règle R3). Les trois premières sont les bugs P1 de la revue ; les trois suivantes, les P2.

| PR | Priorité | Ce que corrige la PR | Fichiers concernés |
| :-- | :-- | :-- | :-- |
| 1 | P1 | **La salle n'annonce pas l'arrivée d'une page chez l'élève** : états « arrive », « lent », voile et « Réessayer » au tour de page, calculés dans `SallePage` (§5) | `lib/features/salle/salle_page.dart`, `lib/features/salle_seance/depuis_salle.dart`, `lib/features/salle_seance/vue_seance.dart:645,1619-1629`, `surface_page_fixe.dart:519-544,993-1008`, `lib/features/salle_enseignant/page_coran_salle.dart` |
| 2 | P1 | **Quatre chemins de partage de l'enseignant échouent sans message** (Reprendre / Partager la page, flèches, choix du support, ouvrir le Coran) : le sort est lu et dit dans le panneau | `lib/features/salle/salle_page.dart:2592,2689,2726,2737`, `lib/features/salle_enseignant/presentation_coran.dart:116-137`, `panneau_enseignant.dart` |
| 3 | P1 | **Tout échec de page est présenté comme réseau (K-59)** : motif `serveur` dans le chargeur, cause gardée par le moteur, phrase par cause à l'écran | `lib/core/livres/chargeur_livres.dart:15-18,153-154`, `lib/core/tc_coran/moteur_mushaf.dart:89-99`, `lib/core/tc_coran/corpus_service_coran.dart:59-62`, `lib/core/coran/vue_lecteur.dart:98-101`, `lib/features/tc_mushaf/vue_page_mushaf.dart:428-436`, `panneau_enseignant.dart:370-377`, `assets/i18n/fr.i18n.json:10395-10396,1810,11078-11079` |
| 4 | P2 | Le panneau dit « Ce verset n'a pas pu être situé » quand c'est une page qui a échoué | `lib/features/salle_enseignant/panneau_enseignant.dart:165-186`, `fr.i18n.json:11082` |
| 5 | P2 | `PageCoranSalle` affiche la phrase et l'icône de la police quand c'est la page qui a échoué | `lib/features/salle_enseignant/page_coran_salle.dart:196-210` |
| 6 | P2 | Aucune phrase pour un refus d'intégrité de la page | `lib/core/livres/chargeur_livres.dart:59-62,161`, `lib/core/livres/livre_tranches.dart:141-143` |
| 7 | suite | Le lecteur hors salle : `Skeleton.pageMushaf`, en-tête « · chargement », lecture agrandie sans roue, pastille à 8 s, relecture au retour du réseau (A4) | `lib/core/widgets/skeleton.dart`, `lib/features/tc_mushaf/vue_page_mushaf.dart`, `vue_verset_agrandi.dart`, `vue_focus_classe.dart` |
| 8 | suite | Les documents : bloc d'image, « Ouverture du document… », phrases par cause, panneau de la Bibliothèque | `lib/features/bibliotheque/rendu_ressource.dart`, `detail_ressource_page.dart`, `lib/features/salle_seance/bibliotheque_seance.dart` |

**À décider par le directeur, hors de ces PR :**

- **BLOCAGE `supportsDeSalleProvider`** (§0.1) : aucun document de la Bibliothèque ne se partage en salle, seul le Coran.
  Annoncé le 03/12/2026. Le débloquer est un lot à part, qui demande un ordre.
- **À vérifier** : la règle d'origine du seau pour les images sur le web (`LOT-DEPOT-SIMPLE.md:125-126`), avant de nommer
  une cause pour une image (A15).

**Non prouvé** : aucune de ces affirmations n'a été vérifiée en production ; toutes reposent sur la lecture du code de
`origin/main` au commit `59d36aec`.
