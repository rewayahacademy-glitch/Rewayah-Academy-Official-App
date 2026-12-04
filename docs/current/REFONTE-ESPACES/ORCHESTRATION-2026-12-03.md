# Refonte des espaces et chantiers du 03/12/2026 : plan d'orchestration

Ordre du directeur, 03/12/2026 (message vocal + PDF « programme du jeudi 01/12 », 35 pages) : refaire les
interfaces de l'élève, de la famille et de l'enseignant ; réduire le coût de LiveKit ; simplifier l'espace des
candidats (guide) ; réparer les photos du chat ; lancer les icônes, les écrans de chargement avec Praxis et les
en-têtes. « C'est toi qui dispatches, qui écris les mandats, qui vérifies, qui dis que c'est terminé. »

## Ce qui est vrai avant de commencer (vérité d'abord)

- Depuis trois mois, les maquettes du directeur (Accueil famille, Famille, Classe, Historique) n'ont pas été
  appliquées : c'est la faute du pilote, pas une question de goût.
- La règle « quatre agents de construction au plus » (`DECISION-QUATRE-AGENTS-2026-11-02.md`) est dépassée sur
  ordre explicite du directeur du 03/12 (« lance autant d'agents que tu peux gérer »). Le pilote garde les autres
  règles de cette décision (zones, numéros de migration, ajout seulement dans les fichiers partagés).
- Flutter n'était pas installé dans le conteneur au démarrage : installé par le pilote (3.47.9, comme la CI).
- Rien de la refonte des espaces n'est codé avant que le directeur ait vu les maquettes.

## Méthode (orchestrateur et exécutants, recommandée par Anthropic pour Claude Code)

1. Un orchestrateur (le pilote) découpe, écrit un mandat complet par agent (but, sources, zone, livrable,
   critère de fin), ne construit pas lui-même, relit tout et décide « terminé » ou « à reprendre ».
2. Un agent = un lot = une branche `claude/jolly-turing-urmofs-<lot>` = un worktree isolé = une PR brouillon.
3. Conception avant code : les lots d'interface passent par une maquette vue par le directeur.
4. **Modèles, révisé le 03/12 au soir par le directeur** (« Quand fable aura fini ses tâches préliminaires tu changes de modèles car en 30 minutes vous avez consommé presque 15% de tokens hebdo ») : Fable termine seulement les reprises des maquettes D1 à D4 déjà en cours ; aucun nouvel agent Fable ensuite. Construction : Sonnet par défaut, Opus seulement pour un lot délicat (connexion, salle, argent) ; Haiku pour le mécanique (recherches, captures, relevés). Mandats courts, pas de relecture en double, pas de grandes recherches multi-agents sans nécessité. Règle d'origine : Fable pour la conception (maquettes, architecture de l'information) et les audits sensibles
   (connexion, sécurité) ; Opus pour la construction ; un petit modèle pour les tâches mécaniques.
5. Vérification indépendante : le pilote rejoue les vérifications et regarde les captures ; un test vert n'est
   pas une preuve ; « fait » = prouvé par le directeur en production.

## Les lots

| Lot | Agent | Zone d'écriture | Livrable |
| :-- | :-- | :-- | :-- |
| D1 FAMILLE | Fable | `docs/current/REFONTE-ESPACES/famille/` | inventaire, architecture, maquettes HTML |
| D2 ENSEIGNANT | Fable | `docs/current/REFONTE-ESPACES/enseignant/` | idem, avec l'en-tête commun |
| D3 SALLE | Fable | `docs/current/REFONTE-ESPACES/salle/` | barre dynamique, île, réseau, Praxis, bibliothèque |
| D4 MUSHAF | Fable | `docs/current/REFONTE-ESPACES/mushaf/` | page, cadre, bornes, une/deux pages, sommaire |
| A1 AUDIT-AUTH | Fable | `docs/current/AUDIT-AUTH-EMAILS-2026-12/` | diagnostic production (lecture), spec P0-P3 |
| C1 FENETRE | Opus | migrations `20261210211000`-`…211900`, avant-salle | 5 min avant, 15 après, test caméra/micro |
| C2 VIDEO | Opus | `lib/core/video/`, abonnements de `lib/features/salle/` | ~500p, coupures automatiques |
| C3 PHOTOS | Opus | messagerie ; migrations `20261210212000`-`…212900` | photos du chat réparées |
| C4 CANDIDATS | Opus | espace candidat, courriels ; migrations `20261210213000`-`…213900` | guide visible et partageable |
| C5 ICONES | Opus | `lib/core/icones/` (ou l'existant) | PE-F1 |
| C6 CHARGEMENT | Opus | écrans de démarrage et de mise à jour | PE-F8 |
| C7 BUGS | Opus | fichiers des bugs nommés ; migrations `20261210214000`-`…214900` | thème, éclair, halo, étirement, ombre |

## Coordination avec l'autre pilote (session « Refonte gestion des élèves »)

Il occupe les migrations `20261210208000`-`…210900` et les zones `creer_classe*`, `offres_horaires`, `vitrine_*`, fonctions CY,
`push/textes.ts`, `parcours_offres`, `admin_demandes_creneaux`, `champ_heure.dart`. Il a remis la vidéo sobre à ce chantier (03/12) ;
réponses du directeur relayées : caméra de l'élève fermée par défaut ; taille « 300 c'est petit, à toi de voir » (ici : vers 500p,
consigne directe du 03/12). Chacun fusionne ses seules PR.

## Règles communes (copiées dans chaque mandat)

Celles de `DECISION-QUATRE-AGENTS-2026-11-02.md` §3, plus : aucune page neuve à côté d'une ancienne (invariant
du 29/11) ; jamais une carte de téléphone étirée sur ordinateur (vérifier à 1280 et 1440) ; une seule barre de
défilement ; états chargement, contenu, vide, erreur, hors ligne ; aucun nom réel ni adresse dans le dépôt
(public) ; bilan en `spécifié / présent dans le code / testé localement / déployé`.

Règles ajoutées le 03/12/2026 au soir. Trois lots sur quatre les avaient oubliées, ce qui a mis leur CI au rouge.
- **Arabe** : tout nouveau domaine i18n a sa tranche arabe complète, et sa ligne dans `_domaines` de `test/i18n/ar_domaines_test.dart` (AR-COMPLET-1).
- **Typographie française** : une espace insécable U+00A0 avant « : ? ! ; », jamais U+202F.
- **Captures** : tout changement dans `lib/` a ses captures dans `docs/current/captures/E2E/<lot>/` (R3).
- **CI** : une fonction VOLATILE ouverte à `authenticated` entre dans la liste blanche de `scenarios_af_liste_blanche_volatiles.sql`. Tout nouveau scénario SQL est signalé au pilote pour `ci.yml`.

## Relance des comptes bloqués (directeur, 03/12/2026)

> « Pour les comptes bloqués alors il faudra les relancer quand le problème sera réglé »

Quand L1 (et, si besoin, L2 et L3 de l'audit A1) est fusionné et que le directeur a prouvé la connexion en production :
1. Le pilote dresse la liste en lisant la production (lecture seule) : les comptes créés depuis le 01/12 qui sont connectés sans profil, confirmés sans connexion, ou jamais confirmés, sans les doublons ni les adresses mal tapées. La liste ne va jamais dans le dépôt.
2. Il écrit un message court dans la langue de la personne : excuse, ce qui a été réparé, le lien pour reprendre, et « ouvrez le lien dans Chrome ou Safari ». Le texte suit `voix-directeur` et `mots-rewayah`, et ne promet aucun délai.
3. Il l'envoie par le canal de courriel existant de l'application, puis rend compte : nombre de personnes relancées, et combien finissent leur inscription dans les 48 heures.

## Après toutes les tâches : harmonisation globale (directeur, 03/12/2026, nuit)

> « quand tu auras fini toutes tâches, tu lances une harmonisation globales des parties enseingants et famille, sans oublié l'interface guidé qui a été laissé pour compte depuis le début et l'interface qui permet de scanner un autre appareil via la page de connexion... »

Lot H (harmonisation), lancé quand les lots du 03/12 sont rendus. Modèles : Sonnet ou Opus, pas Fable.
- Une seule grammaire pour les espaces enseignant et famille : en-tête, actions d'en-tête, cartes, piles « À faire » ou « À terminer », pastilles, drapeaux, états, à partir des maquettes D1 et D2 reprises.
- **L'Interface guidée**, laissée de côté depuis le début : chaque écran de la famille et de l'élève a sa version guidée, avec un inventaire de ce qui existe dans le code (`interfaceGuidee`).
- **L'écran qui permet de scanner un autre appareil depuis la page de connexion** (connexion par un second appareil) : inventaire de l'existant, parcours complet, états.
- Règles : `DECISION-ANTI-GENERIQUE-2026-12-03.md` (aucune lèvre, rien ne bouge sans source), une seule page par chose, vérification à 412, 1280 et 1440.

## Réponses du directeur, 03/12/2026 au soir

- **Le mot « classe » devant le nom** (maquette D1 : « classe Nour ») : validé. « Bien vu, c'est très bien parce que actuellement c'est difficile les noms sans le mot classe. » À appliquer partout où le nom d'une classe s'affiche, dans le lot H.
- **Paie** : 45 % pour un enfant, 47 % pour un adulte, et la moitié pour un élève absent à une séance (`DECISION-TARIFS` §03/12). Reste à coder dans le lot PAIE, sur ordre.
- **Cahier de transmission** (Point de fin de séance) : précisé. La page des versets faits montre le numéro et les deux ou trois premiers mots de chaque verset ; un clic confirme. Un moteur de révision dynamique propose la nouvelle leçon, puis le « un peu ancien » et le « très ancien », sur le modèle d'az-Zarnūjī à vérifier. Le pilote arbitre deux choix après étude : demander le dernier verset seul ou le début et la fin ; ouvrir la révision dans le mushaf avec les versets marqués ou la donner en numéros. « C'est pour ce système qu'on a créé l'application. » Transmis à l'agent PFS.

## Arbitrages du pilote, nuit du 03/12/2026 (consigne 34 : le pilote tranche, décisions réversibles)

**Famille d'icônes (PE-F1, Q7) : on garde Phosphor.** Régulier au repos, plein à l'état actif. Trois juges indépendants ont voté : Phosphor 2, Tabler 1, Lucide 0.
- Phosphor a une version pleine pour 165 des 165 états actifs.
- Le cahier visuel l'impose déjà (A.5 et C.5, « Phosphor uniquement »).
- Lucide est la famille de tous les gabarits génériques.
- Le changement ne coûte rien.

Le lot C5 ne fait donc que fermer PE-F1 :
- il ajoute l'icône dans les quatre boutons du tableau de bord qui n'en ont pas (Accueillir, Écrire, Planifier l'entretien, Épingler) ;
- il contrôle la barre du bas (plein si actif, 20 px au moins) ;
- il retire la lèvre de la planche (`.reco{border-inline-start:4px …}`).

Rien ne change de place. Retour possible vers Tabler : une PR séparée, qui touche `pubspec.yaml`, avec l'accord du directeur.

**Questions encore ouvertes des lots, tranchées le 03/12/2026 au soir.** Chaque décision est datée et réversible. Elle s'écrit dans la source de chaque lot au moment de sa reprise.

- **A1, connexion et courriels** (08-SPEC-ET-PLAN §5) :
  - Q1 : le code à usage unique figure dans l'objet du courriel. C'est ce qui débloque les personnes venues du navigateur de Facebook ou d'Instagram (P0-B).
  - Q2 : on garde la traduction automatique des messages libres, dans les deux sens. Le plafond existant reste (DECISION-ANNONCES-NOTIFS du 21/11).
  - Q3 : on garde les courriels en espagnol et en portugais. Le peul reste une langue de compte ; ses courriels partent en français tant qu'il n'a pas de modèles. Rien n'est supprimé.
  - Q4 : aucun délai chiffré. La phrase est : « nous lisons chaque candidature ; la réponse arrive par courriel et dans l'application ».
  - Q5 : rien n'est ajouté pour l'instant.
  - Q6 : le pilote lit en lecture seule ce qu'il peut ; le reste figure « non vérifié » dans le bilan.
- **D4, mushaf** (SPEC §10) :
  - encre normale, renforcée seulement quand le système demande d'« augmenter le contraste » ;
  - étirement des mots de 4 % au plus (justification arabe usuelle) ; les polices QCF viendront plus tard, après vérification écrite de leur licence ;
  - un seul marque-page ; le menu du verset est retenu, il servira au marquage des versets du point de fin de séance ;
  - pas d'écoute dans ce lot (pas de récitation sans licence écrite) ;
  - tablette tenue debout : une page seule ;
  - cadre : deux filets simples et l'ornement de la marque.
- **D3, salle** :
  - un petit témoin du micro reste visible à sa place actuelle quand la barre s'efface (comme iOS et Android ; WCAG 4.1.3) ;
  - pas de « +1 » chez l'élève ; le décompte reste dans le détail ;
  - « Ajouter 2 min » est hors lot : le contrat serveur ne le prévoit pas ;
  - l'appui long reste un raccourci, mais chaque action existe aussi dans le menu visible de la capsule.
- **D2, enseignant** :
  - pas d'onglet « Élèves » (Material 3 : de 3 à 5 destinations) ;
  - la Communauté reste à sa place actuelle, `/enseignant/communaute`.
- **C2, vidéo** : sur le web, quand l'enseignant change d'onglet, sa caméra s'éteint, puis revient seule à son retour (règle 6 du 30/11). Ce sera dit au directeur dans le bilan.
- **Icônes** : l'adjoint proposait Tabler. Le jury de trois juges a choisi Phosphor : c'est Phosphor qui est retenu.

- **Entretiens et fenêtre de la salle** (C1, PR #813). Rien ne change pour les entretiens : l'ordre du directeur vise les classes. Un enseignant entre dans la salle à T-5, même pour s'installer. Dès T-20, il a l'avant-salle pour essayer sa caméra et son micro.
- **Conversation ouverte** (LÈVRE, PR #811). Le fond « choisi » est distinct du fond « appuyé » ou « survolé », et le titre passe en graisse moyenne. Toujours sans barre (Material 3, élément choisi dans une liste).

- **Fermeture de la salle (directeur, 03/12/2026, vers minuit)** : « la fermeture ne marche pas. Les 15 minutes, on les atteint. Mais la salle continue. […] Il faut que le chrono et la coupure coïncident. Mais avant la coupure, il faut peut-être un compte à rebours ou bien un signal fort pour signaler à l'enseignant que c'est bon. Il faut aussi la cloche qui sonne. On l'a promis sur le guide des enseignants. »
  - Cause dans le code : la règle 5 de D-018 interdisait de couper une séance où l'enseignant est encore présent (`FERMER_A_LA_CLOTURE_MEME_AVEC_ENSEIGNANT = false`). Et la tâche planifiée ne passait que sur les salles observées par un tuteur.
  - Arbitrage du pilote :
    - à la fin prévue, une cloche pour tous, avec « La séance est finie. La salle ferme à HH:MM. » ;
    - à la fin + 10 minutes, un bandeau pour l'enseignant ;
    - pendant les 60 dernières secondes, un compte à rebours visible de tous ;
    - à la fin + 15 minutes, la coupure faite par le serveur, même si l'enseignant est là, en même temps que la fin du chrono.
  - Ce travail est le lot FERMETURE-15. Il remplace l'arbitrage A3 de C1.

- **Observation à T-5** (C1, PR #813, revue adversariale du 03/12). Un tuteur ou la direction qui observe entre aussi à T-5 : personne n'est dans la salle avant. Si on essaie trop tôt, l'écran dit « La salle ouvre à HH:MM », avec l'heure donnée par le serveur, et jamais un refus sec.
- **Halo du compte** (C7, PR #806). Tant que le halo n'a qu'une destination, un toucher y mène directement, quel que soit le nombre de nouveautés. La feuille « En ce moment » ne s'ouvre que si les destinations sont différentes.
- **FERMETURE-15, exigences de l'adjoint retenues.**
  - Après une coupure par le serveur, l'enseignant arrive directement sur son point de fin de séance, pour que sa paie ne reste pas en attente.
  - Une seule horloge : la grâce rendue par le serveur, sans aucune constante dans l'application.
  - La coupure s'applique à toutes les salles et arrête vraiment la salle de vidéo.
  - La raison « fermée par l'académie » est annoncée avant la coupure.
  - Aucune minute de présence n'est perdue.

- **Ciel en dégradé de l'écran de chargement** (C6, PR #810).
  - Exception à DECISION-ANTI-GENERIQUE (aucun dégradé sur un fond) : le ciel fait partie de la scène de Praxis, déjà en production sur la page de connexion (lumière validée le 20/11). Il ne vaut que derrière Praxis, nulle part ailleurs.
  - Le logo vertical reste à sa place à l'ouverture (même décision, ligne 49).
  - Limite connue : une application installée en thème sombre montre un instant un fond lilas au lancement à froid (couleur fixe du manifeste).
  - Correction du 04/12/2026 : le manifeste garde la couleur d'avant (#6538E4). Rien ne change à cet endroit sans ordre, et l'éclair clair-sombre disparaît.
  - Mise à jour pendant le cahier : le cahier de transmission est protégé par une garde que pose sa page, et non par le chemin lu dans l'adresse. Une page ouverte par-dessus une autre n'apparaît pas dans ce chemin.
  - Démarrage : une phrase vraie par cause (fichier refusé, erreur de code, hors ligne). « Votre connexion » n'est citée que si l'appareil est hors ligne.
- **Icônes : une icône, un sens dans toute l'application** (C5, PR #797). Le Coran garde le livre ouvert, « Apprendre » prend le crayon (pencil-line) et « Pédagogie » la copie notée (exam). La tentative précédente a été écartée : student se confondait avec la toque de « Ma classe », chalkboard-teacher était déjà l'icône de « cours », chalkboard-simple se lisait comme un ordinateur, et books était déjà la bibliothèque. Un test interdit qu'un même glyphe porte deux sens. « Équipe » prend le badge d'identité (identification-badge) : sa silhouette se confondait avec celle de « Mon compte ». Reste à montrer au directeur sur la planche : à 24 px, « Inscriptions » et « Équipe » se ressemblent encore.
- **Bornes de la salle et durée minimale d'un jeton vidéo** (FERMETURE-15 #816 et C1 #813, arbitrage du 04/12/2026).
  - La salle vit sur un intervalle semi-ouvert [ouverture, coupure[ : elle est fermée à l'instant même de la coupure.
  - Un jeton est accordé jusqu'à coupure − 1 s ; il est refusé (« salle fermee ») à la coupure et après.
  - Aucun jeton de moins d'une seconde entière, ni en base ni dans la fonction qui le signe. La bibliothèque LiveKit (livekit-server-sdk 2.13.1, `AccessToken.js`, ligne 29 : `options?.ttl || '6h'`) transforme une durée de 0 en jeton de 6 heures, ce qui rouvrirait la salle après la coupure. Constaté dans le paquet par le pilote le 04/12.
- **Fin de séance : horloge, sortie locale, bandeau** (FERMETURE-15 #816, arbitrage du 04/12/2026).
  - Sortie locale : sans heure du serveur, personne n'est sorti de la salle par l'horloge de son appareil. Seuls la vérification auprès du serveur et la coupure du serveur font foi.
  - Bandeau et compte à rebours : ils ne recouvrent jamais l'en-tête ni le chrono. Ils se placent dessous, et rien d'autre ne bouge.
  - Avertissement : il dit le temps qui reste vraiment, jamais un « 5 minutes » figé.
  - Cloche : elle sonne une fois par séance, même après un rechargement.
- **Rebond en fin de page** (FLUIDITE-1, PR #819, arbitrage du 04/12/2026).
  - Le rebond se limite au défilement principal d'une page sur Android, la seule chose dont le directeur s'est plaint. Le mushaf (pages et défilements intérieurs), les champs de saisie et les PageView restent exactement comme avant.
  - Seule la butée change : la vitesse des lancers enchaînés, le seuil d'un lancer et le début du glissé gardent les valeurs d'avant.
  - Ce lot ne corrige pas l'arrivée en fin de page en une ou deux images. Le directeur juge le résultat sur son téléphone.
- **Feuille modale avec recherche, défilement** (FLUIDITE-2, PR #821, arbitrage du 04/12/2026). DECISION-DEFILEMENT ne parle pas des feuilles. Le pilote tranche dans ce sens :
  - une feuille modale du bas est sa propre page, avec un seul défilement, le sien, et aucun cadre de hauteur fixe à l'intérieur ;
  - ce qui reste fixe au-dessus de ce défilement se limite au titre de la feuille et à une ligne de recherche ou de filtres (la « barre fine » de la règle 3) ;
  - la règle ne vaut ni sur ordinateur, où la feuille devient une boîte, ni pour un contenu de page.
  
  Le code cite cet arbitrage, pas DECISION-DEFILEMENT. Le directeur peut le renverser.
- **Entrée dans la salle à T-5, dernière revue** (C1, PR #813, arbitrage du 04/12/2026).
  - L'instant de l'appareil est pris au moment où l'heure du serveur est lue, pas au premier dessin. Ce changement a d'abord été écrit dans #816 (commit a655a522). C1 le reprend tel quel, sans le réécrire. Ordre de fusion : #828, puis #813, puis #816 remise à jour sur main.
  - De T-20 à T-5, chaque écran propose « Essayer la caméra et le micro », Journée et Mes classes compris. « Rejoindre la salle » n'apparaît qu'à T-5.
  - Sans heure du serveur, l'appareil ne décide jamais l'entrée : c'est le contrôle du serveur qui tranche.
  - L'Interface guidée tutoie aussi dans l'avant-salle.
  - Un seul mot pour cet instant : « La salle est ouverte ».
  - La règle des 5 minutes reste écrite en base et dans le Dart, chaque endroit renvoyant à l'autre. Les horloges du serveur ne changent pas dans ce lot.
- **Fusions en série et fichiers de traduction générés** (pilote, 04/12/2026, 02:40). #828 retire le compteur de l'en-tête, mais les fichiers par langue (`strings_*.g.dart`) entrent encore en conflit quand deux PR ajoutent des clés au même endroit. Règle : juste avant chaque fusion, la PR reprend `main` ; les quatre `.g.dart` sont pris de `main` puis régénérés par `dart run slang`, et la fusion n'a lieu que si la CI est verte sur cette tête-là. Le pilote le fait pour chaque PR prête, une par une.
- **Le pilote fusionne (directeur, 04/12/2026, 04:45).** Citation : « Je ne vais plus rien fusionner, tu es un pilote orchestrateur, alors tu as toutes les autorisations pour gérer le projet. » Confirme la consigne 27. Le pilote fusionne lui-même une PR quand trois conditions sont réunies : sa CI est entièrement verte sur le `main` du moment, sa revue adverse finale ne garde aucun défaut important, et, pour une migration, la relecture la dit installable. Ensuite il installe la migration et déploie les fonctions Edge (`supabase/CLAUDE.md`), vérifie en production et rend compte. Garde-fous qui restent : jamais de push direct sur `main`, jamais de push forcé ; s'arrêter si une migration contient un DELETE, un DROP ou un TRUNCATE (sauf la réécriture d'un CHECK) ; « fait » veut toujours dire prouvé par le directeur en production. Le 04/12 à 04:33, une fusion de #828 avait été refusée par le classement automatique de l'environnement, avant cette phrase.
- **Le registre des lots est tenu par le pilote seul** (proposition de l'adjoint, arbitrage du pilote, 04/12/2026, 03:15, consigne 34). `docs/current/REGISTRE-LOTS.md` entrait en conflit dans toutes les PR de lots à chaque fusion (#831 : conflits sur #797 et #829). Règle : une PR de lot ne modifie plus ce fichier ; l'agent écrit dans son rapport la ligne qu'il propose, et le pilote la reporte sur sa branche (#795) ou juste après la fusion. Une PR qui le modifie déjà remet la version de `main`. Fait sur #797 (747fd2f305) ; demandé sur #829 et #814. Réversible.
- **`tool/libelles_sources.json` trié par clé** (proposition de l'adjoint, arbitrage du pilote, 04/12/2026, 03:55, consigne 34). Chaque PR ajoute ses sources juste avant le « } » final, et deux PR y sont donc toujours en conflit : dix PR l'étaient après #822. Simulation de l'adjoint sur main b2c4aeed : une fois les versions triées, #818, #813, #816, #814 et #810 n'ont plus aucun conflit, et le contenu reste identique clé pour clé. Décision : une PR dédiée, juste après la fusion de #828. Elle apporte `tool/trier_libelles_sources.dart`, qui trie les lignes brutes par clé sans réencoder le JSON, avec une option `--verifier`. Elle trie le fichier une fois, ajoute à `test/i18n/cles_uniques_test.dart` un test de l'ordre, et une ligne à `lib/CLAUDE.md`. Petit modèle, tâche mécanique. Transition : chaque PR ouverte reprend le fichier de main, y ajoute ses propres lignes, puis lance l'outil. D'ici là, le pilote garde les deux côtés avec un script contrôlé (virgules, pas de doublon). Option écartée : `merge=union` (pas appliqué à coup sûr par GitHub, et la virgule de la dernière ligne casse). Réversible.
- **Alerte urgente et compte au téléphone** (C7, PR #806). Quand une alerte urgente est allumée, l'avatar ouvre une feuille de deux lignes : l'alerte, puis « Mon compte ». Pour une simple nouveauté, un toucher y mène directement.

## Blocages à annoncer au directeur (règle « Vérité d'abord »)

- **03/12, en production, seul le Coran se partage en salle.** Aucun document de la Bibliothèque ne peut y être partagé : `supportsDeSalleProvider` est vide hors démonstration (`lib/features/salle_seance/lecteur_support.dart:199-207`). L'élève ne voit pas non plus qu'une page arrive au moment où l'on tourne la page (`EtatSupportRecu` n'est branché que dans la démonstration). Source : revue de la PR #809. La correction est prévue dans le lot de code de CHARGEMENT-SUPPORTS.
- **03/12, toute page du mushaf qui échoue est affichée comme une panne de réseau**, même quand c'est le serveur qui refuse : c'est contraire à K-59. De plus, quatre chemins de partage de l'enseignant échouent sans aucun message. Même source, même lot.
- **03/12 et 04/12, quatre scénarios SQL ne sont pas rejoués par la CI.** Ce sont `scenarios_c4_guide_lectures.sql` (#805), `scenarios_c1_fenetre_salle.sql` (#813), `scenarios_fermeture_15.sql` (#816) et `scenarios_c3_photos_octets_debit.sql` (#814). Chacun a passé en local sur Postgres, mais rien n'empêche une régression future. Il faut les ajouter à `.github/workflows/ci.yml`, zone interdite aux agents : cela demande l'accord du directeur, ou qu'il l'écrive lui-même (une ligne par scénario, sur le modèle des lignes « Scenario SQL » existantes).

## Suivi

La liste de suivi vit dans la session du pilote (visible par le directeur) ; chaque lot livré est écrit ici avec
sa PR le jour même.

| Lot | État | PR |
| :-- | :-- | :-- |
| Orchestration et décisions du 03/12 | documents, en attente de fusion | #795 |
| D1 FAMILLE | maquettes reprises (rien ne bouge sans source, aucune lèvre, aucun drapeau sur avatar, vrai logo) ; à montrer au directeur | #801 |
| D2 ENSEIGNANT | maquettes reprises ; à montrer au directeur | #799 |
| D3 SALLE | maquettes reprises : disposition actuelle remise, table « Ce qui bouge » avec citations du PDF ; 6 questions | #798 |
| D4 MUSHAF | maquettes reprises ; borne dans la marge extérieure, hors du cadre ; ornement de la marque rétabli ; non vérifié sur un exemplaire imprimé | #802 |
| A1 AUDIT-AUTH | spec P0-P3 rendue, CI verte | #800 |
| C5 ICONES | attend le choix du jeu d'icônes par le directeur | #797 |
| LÈVRE | lot lancé (3 lèvres confirmées par l'audit) | à venir |
| L1, C1, C2, C3, C4, C6, C7, PFS | en cours ou en vérification par le pilote | à venir |
