# Les listes sans fin (25/12/2026)

Ordre du directeur, 25/12/2026, sur la page Historique de la famille : « la forme de cette page-là est une bombe à
retardement parce qu'elle ne se finit jamais. […] Et c'est presque partout sur cette interface. »

La règle est écrite dans `DECISION-LISTES-2026-10-23.md`, §5 quinquies. Ce document dit où elle n'est pas tenue, ce que
la personne voit aujourd'hui, et dans quel ordre on corrige. Une ligne sort d'ici quand sa correction est en production.

## Deux défauts différents

- **La liste sans fin** : tout est demandé et tout est affiché. La page s'allonge à chaque cours.
- **La coupe muette** : la lecture s'arrête à 50, 100 ou 200 lignes et l'écran ne le dit pas. La personne croit avoir
  tout vu. C'est le plus trompeur des deux.

Un troisième vient s'y ajouter : le serveur ne rend jamais plus de 1 000 lignes d'une table, d'une vue ou d'une fonction
à lignes (`supabase/config.toml`, `max_rows`). Une liste « sans limite » est donc elle aussi coupée sans le dire. Une
fonction qui rend un seul objet n'est pas concernée.

## Ce que donne une année de cours (essai, trois enfants)

Mesuré sur des écrans d'essai, téléphone de 390 points de large, 457 cours :

| Page | Avant | Par mois (validé par le directeur, 25/12) | Le mois le plus haut de l'année |
| :--- | :--- | :--- | :--- |
| Famille | 9,8 hauteurs d'écran, 20,2 en ouvrant tout | 1,8 | 1,9 |
| Élève | 32,9 | 1,5 | 1,6 |
| Adulte | 13,2 | 0,9 | 1,0 |

Quand l'heure montrée est celle de l'appareil, une phrase le dit sous le calendrier : 28 points de plus (0,03 écran).

L'épreuve reste dans les essais (`test/features/suivi_foyer/historique_d_un_an_test.dart`) : un an de cours et onze cours
donnent la même hauteur, au point près.

Le nombre de cours affiché devient faux : la famille lit 67 cours pour un enfant qui en a 153, parce que l'écran compte
les lignes reçues.

## Relevé

« Coupe muette » : s'arrête sans le dire. « Sans fin » : tout est lu, tout est affiché.

| Qui | Écran | Aujourd'hui | Où | Point |
| :--- | :--- | :--- | :--- | :-: |
| Famille, élève, adulte | Historique des cours | Sans fin par paquets, puis coupe à 200 ; écrit, à mettre en ligne | `suivi_foyer/cours_du_mois.dart` | 11, 12 |
| Famille | Observations | S'arrêtait à 200 visites sans le dire, et « Période » ne cherchait que dans ces 200 ; écrit, à mettre en ligne | `suivi_foyer/observations_page.dart`, `mes_observations_page` | 3 |
| Famille, élève adulte | Messages de l'académie | S'arrêtait à 20 sans le dire, compteur compris ; écrit, à mettre en ligne | `suivi_foyer/carte_messages_academie.dart`, `messages_academie_page` | 4 |
| Famille, élève, enseignant | Annonces de la classe | Sans fin ; écrit, à mettre en ligne | `com_annonces/annonces_de_classe.dart`, `com_annonces_classe_page` | 4 |
| Enseignant | « À terminer » | Tout d'un coup, aucun total ; écrit, à mettre en ligne | `journee/journee_page.dart`, `enseignant_a_terminer_page` | 5 |
| Direction | E-mails, « Envois » | S'arrêtait à 100 sans le dire ; écrit, à mettre en ligne | `admin_courriels/courriels_page.dart`, `admin_courriels_page` | 6 |
| Direction | Qualité | Tout était demandé, la plus ancienne d'abord : au-delà de 1 000 lignes, les plus récentes auraient manqué ; écrit, à mettre en ligne | `admin_pedagogie_qualite/qualite_page.dart`, `qualite_page` | 7 |
| Contrôleur | Rapports | Sans fin | `controleur/historique_controleur_page.dart`, `controleur_lister_rapports` | 8 |
| Contrôleur | Échanges | Sans fin, tous les messages de tous les fils d'un coup | `controleur/echanges_controleur_page.dart`, `controleur_lister_fils` | 8 |
| Famille, élève adulte | Mouvements | Coupe muette à 50 | `foyer/fiche/mouvements_page.dart`, `mouvements_profil_foyer`, `mes_mouvements_eleve` | 9 |
| Famille | Paiements | Coupe muette à 200 | `compte/paiements_page.dart`, `paiements_foyer` | 9 |
| Direction | Séances à reprogrammer | Coupe muette à 100 | `admin_planning/section_seances_reportees.dart`, `lister_seances_reportees` | 10 |
| Direction | Suppressions | Coupe muette à 200 | `admin_suppressions/suppressions_page.dart`, `demandes_suppression_lister` | 10 |
| Direction | « À valider » (finance), évaluations, avis | Sans fin | `a_valider_page.dart`, `evaluations_page.dart`, `avis_page.dart` | 10 |

Relevées aussi, sans point attribué, parce qu'aucune n'approche de sa limite : notifications (100 non lues, 50
« À faire »), questions posées à Praxis (100), objectifs (50), enseignants possibles pour un créneau (20), journal d'une
famille (20), comptes rendus d'un élève (200), versements d'un enseignant (sans limite), dossiers à valider (page
suivante par curseur, mais aucun total). Celles qui se coupent sans le dire sont comptées comme dettes dans
`tool/listes_bornees.txt`.

Déjà bien faites, à prendre pour modèle : `nos_enseignants_page`, `admin_classes/classes_page`, `inscriptions_page`,
`comptes_page`, `messages_page` (toutes avec `PiedDeListe`), et les notifications lues (« Voir plus »).

## Le contrôle

`test/garde/listes_bornees_test.dart` a d'abord laissé passer la page même que le directeur a critiquée (relecture du
25/12). Il voit maintenant toute lecture sans page suivante, et tombe sur les deux lectures de cette ancienne page. Le
registre, `tool/listes_bornees.txt`, dit pour chacune pourquoi elle a une fin, ou ce que la personne ne voit pas.

En apprenant à voir, il a trouvé d'autres listes demandées tout d'un coup, qui ne sont pas dans le relevé ci-dessus. Aucune
ne gêne aujourd'hui ; toutes grandissent avec l'académie :

- **Direction** : comptes, classes (fermées comprises), élèves à placer, progression, diagnostics, dossiers en attente et à
  valider, reprises de famille, demandes à regrouper, offres, lieux de prière, accès des agents, classes d'un filtre.
- **Enseignant** : les travaux d'une classe, ses signalements.

Comptes, classes et dossiers montrent déjà une page à la fois, mais l'application reçoit tout pour la montrer.

**Ce qu'il ne voit toujours pas**, accepté par le pilote le 25/12 :

- les fonctions du serveur d'avant le 25/12, quand l'application les appelle sans dire qu'elles rendent une liste.
  L'application en nomme 150 qui rendent des lignes sans curseur. La plupart ne peuvent pas grandir (les élèves d'une classe,
  un réglage) ; elles n'ont pas été relues une par une ;
- un nombre que l'écran calcule sur les lignes reçues, comme les « 67 cours » de l'ancien Historique.

## Découpage

Un commit par point. Une première demande porte 1, 2, 11 et 12 (#1185) ; une seconde, qui part d'elle, 7, 3, 4, 5, 6 et le
contrôle renforcé (#1191) ; une troisième, qui part de la seconde, 9, 10, 8, la ligne des e-mails et 13 (#1196) ; une quatrième,
qui part de la troisième, 14, la fin de 8, et deux défauts trouvés en chemin, 15 et 16 (`claude/listes-lignes`).

| Point | Ce qui change | État |
| :-: | :--- | :--- |
| 1 | La règle vaut pour tous les rôles ; un essai refuse une nouvelle lecture sans page suivante. Il tombe sur l'ancienne page Historique ; ce qu'il ne voit pas encore est écrit plus bas (« Le contrôle ») | Règle relue ; contrôle renforcé, à relire |
| 2 | La lecture d'un mois et le nombre de cours par enfant, côté serveur (398920) ; les vues lentes corrigées (398910). Aucun effet à l'écran, sinon la vitesse | Écrit et essayé, à installer : 398920 avec l'application, 398910 seule, à une heure calme (`01-PROTECTION-DES-VUES.md`) |
| 3 | Observations de la famille : vingt séances à la fois, les filtres cherchent partout, les nombres sont ceux du serveur | Écrit et essayé, à mettre en ligne : installer 398945 avant l'application |
| 4 | Annonces de la classe et messages de l'académie : trois à la fois, avec le nombre de tous | Écrit et essayé, à mettre en ligne : installer 398955 avant l'application |
| 5 | « À terminer » de l'enseignant : vingt séances à la fois, avec le nombre de toutes | Écrit et essayé, à mettre en ligne : installer 398960 avant l'application |
| 6 | E-mails de la direction : vingt envois à la fois, avec le nombre de tous ; puis une ligne par e-mail, qui s'ouvre au toucher | Écrit et essayé, à mettre en ligne : installer 398965 avant l'application ; la ligne n'installe rien |
| 7 | Une seule règle pour la paie, « À terminer », Qualité et le tableau de bord ; Qualité vingt lignes à la fois, la plus récente d'abord | Écrit et essayé, à mettre en ligne : installer 398930, puis 398935 et 398940, avant l'application |
| 8 | Historique et Échanges du contrôleur : vingt à la fois, avec le nombre de tous | Écrit et essayé, à mettre en ligne : installer 398980 avant l'application ; 400310, avec la quatrième demande, vérifie le droit une seule fois |
| 9 | Mouvements et paiements de la famille : vingt à la fois, avec le nombre de tous | Écrit et essayé, à mettre en ligne : installer 398970 avant l'application |
| 10 | Séances à reprogrammer (trois à la fois), suppressions, avis et évaluations (vingt) | Écrit et essayé, à mettre en ligne : installer 398975 avant l'application. « À valider » de la finance : après les versements des enseignants, qui changent la même page (pilote, 25/12) |
| 11 | Le mois chez la famille | Écrit et essayé, à mettre en ligne |
| 12 | Le mois chez l'élève et l'adulte ; « Afficher la suite » disparaît | Écrit et essayé, à mettre en ligne |
| 13 | Un geste réussi se lit tout de suite sur sa ligne, même quand la liste n'a pas pu se relire (pilote, 25/12) | Écrit et essayé, à mettre en ligne ; rien à installer |
| 14 | Avis et suppressions : une ligne chacun, tout se décide dans l'élément ouvert ; les comptes supprimés vingt à la fois (pilote, 25/12) | Écrit et essayé, à mettre en ligne : installer 398985 avant l'application |
| 15 | Le retour du navigateur referme d'abord ce qui est posé sur la page : boîte, calendrier, image en grand (pilote, 26/12) | Écrit et essayé, à mettre en ligne ; rien à installer |
| 16 | Une réponse perdue se vérifie : trois écrans disaient « Rien n'est parti » alors que l'envoi était peut-être arrivé (pilote, 26/12) | Écrit et essayé, à mettre en ligne ; rien à installer |

## Point 2 : les temps de lecture

La vue qui rend les cours demandait le rôle, le foyer et le droit du contrôleur sur chaque couple cours-élève de toute
l'académie, puis gardait ceux de la personne. Elle les demande maintenant une fois par lecture. Personne ne lit une ligne
de plus ou de moins : 64 comptes et 18 450 lignes comparés avant et après, sur 60 jours de cours et des cas difficiles
(élève parti, classe fermée, remplaçant, rôles masqués, compte suspendu, direction sans seconde étape), aucune différence.

Académie d'essai d'un an : 20 classes, 3 127 cours, 12 508 présences attendues.

| Lecture | Avant | Après |
| :--- | :--- | :--- |
| Accueil d'une famille (30 jours) | 256 ms | 5 ms |
| Accueil d'un enseignant (30 jours) | 238 ms | 4 ms |
| Historique d'une famille : les cours, puis les classes | 3 164 ms, puis 3 205 ms | 8 ms, puis 7 ms |
| Historique d'une famille : les présences | 1 207 ms | 601 ms ; les écrans du point 11 ne la font plus |
| Un mois d'un enfant, présences et points compris | n'existait pas | 40 à 50 ms, au premier mois comme au dernier |
| Le nombre de cours de chaque enfant | compté sur les lignes reçues | 4 ms |

Trois fonctions neuves lisent l'historique : `historique_du_mois` (un élève, un mois), `historique_par_eleve` (les nombres)
et, en commun avec l'ancienne lecture, `private.historique_lignes`. Le scénario :
`supabase/tests/scenarios_historique_du_mois.sql`.

## Point 7 : une seule règle pour ce qui reste à terminer

Trois endroits comptaient chacun à leur façon. Accord du pilote, 25/12 : la règle de la paie et de « À terminer », lue partout ;
les entretiens et les réunions n'y sont plus ; ce que la direction a marqué traité reste.

| Qui | Avant | Maintenant |
| :--- | :--- | :--- |
| Enseignant, « À terminer » | La bonne règle, coupée à 200 points ; un entretien de recrutement pouvait y demander un cahier | La même règle, sans coupe, les séances de classe seulement |
| Direction, Qualité | Cherchait l'ancien cahier : une séance dont le point est envoyé y passait pour un manque | Les mêmes séances que chez l'enseignant ; les trois nombres viennent du serveur |
| Direction, tableau de bord | Comptait comme Qualité, séances traitées comprises | Le nombre qu'on trouve en l'ouvrant, dans « Ouvertes » |

- **La règle** : `private.seances_a_terminer`. Elle appelle ce que la paie appelle déjà (`private.point_seance_attendu`,
  `private.cahier_semaine_couvert`) et n'ajoute rien. La paie n'est pas touchée. Elle lit « un point envoyé », rien de plus fin :
  le cahier par élève agrandit le point sans la changer.
- **L'essai qui les tient ensemble** : `supabase/tests/scenarios_seances_a_terminer.sql`, 67 contrôles avec ceux du point 5.
  Les trois comptes portent sur les mêmes séances, une par une ; quatorze fautes posées exprès sont refusées.
- **Les mots** : « Points de fin de séance manquants » remplace « Cahiers manquants » et « Rapports de séance manquants ». Une
  vue « Traitées » vide ne dit plus que tout est à jour.
- **Le temps**, sur l'académie d'essai d'un an : Qualité 268 ms, puis 16 à 21 ; « À terminer » 15, puis 4 à 6 ; le tableau de
  bord 5,6, puis 19 (il lit maintenant la vraie règle).

**Où la règle et le relevé de paie ne disent pas la même chose** (relecture du pilote, 25/12 ; aucun argent en jeu) :

- une séance « élève absent » reste « À terminer » tant que son cahier manque ; le relevé de paie ne la liste pas ;
- avant le 12/11, un cahier valait pour la semaine : « À terminer » montre une ligne pour la semaine, le relevé marque chaque
  séance en attente ;
- un cahier déposé sans point : la séance est payée, et « À terminer » demande encore le point.

**À revoir plus tard** : la lecture pour toute l'académie demanderait 4 à 5 secondes si 3 000 séances étaient en retard en même
temps.

`ListeParPages` (`lib/core/widgets/liste_par_pages.dart`) tient la page, l'attente, l'échec, le retour et la page vidée, une
fois pour toutes les listes : les points 3 à 10 s'en servent. Une page déjà lue reste à l'écran quand sa relecture échoue, en
ligne comme hors ligne, même quittée puis rouverte sans réseau (paiements, messages, annonces, « À terminer », séances à
reprogrammer) ; seul un refus du serveur la remplace. Une panne de plus de trois minutes, ou un geste resté sans réponse
(tirer la page, « Actualiser »), dit « Lu à 14:05 » en haut de l'écran, comme partout. Au retour du réseau, une seule demande.
Images : `docs/current/captures/E2E/listes-par-pages/`.

## Point 3 : les observations de la famille

- **Ce qui change pour un parent** : la page montre vingt séances observées, puis « 1-20 sur 47 » et les flèches. « Classe »,
  « Période » et « Statut » cherchent dans toutes ses observations, plus seulement dans les 200 dernières visites.
- **Une classe fermée garde son nom** ; elle s'affichait « Classe non disponible ».
- **« 7 derniers jours » commence à minuit**, à l'heure que l'écran montre.
- **La classe choisie pour un enfant ne filtre plus son frère** ; la période et le statut restent, comme avant.
- **Chacun lit ses propres visites**, comme avant : ni celles de l'autre parent, ni celles d'un contrôleur.
- Scénario : `supabase/tests/scenarios_observations_par_pages.sql`, 30 contrôles ; dix fautes posées exprès sont refusées.

## Point 4 : les annonces de la classe et les messages de l'académie

Les deux sont une section au milieu d'une autre page (la classe, l'Historique) : trois à la fois, puis « 1-3 sur 8 » et les
flèches. La page qui les porte ne s'allonge plus annonce après annonce.

- **Messages** : l'écran en lisait 20 et son compteur s'arrêtait à 20. Il dit le nombre de tous, et mène au dernier.
- **Une annonce ou un message qui arrive se voit** quand on ouvre sa notification. La liste déjà lue une fois restait figée
  jusqu'à la relance de l'application.
- **Un adulte qui suit aussi ses enfants** ne lit sur sa page à lui que les messages qui le concernent ; ceux de ses enfants s'y
  mêlaient, sans leur nom. Ils restent dans l'Historique, enfant par enfant.
- **Une personne inscrite pour elle-même, puis qui ajoute un enfant**, n'avait sur son accueil aucune carte vers celui de sa
  famille. Elle l'a dès que le foyer compte un enfant ; l'Historique est à un onglet de là.
- **Le temps**, avec 20 000 messages et 20 000 annonces dans l'académie : l'adulte 354 ms, puis 0,5 ; un enfant 1 ms ; une
  classe 3 ms.
- **Le droit de lire n'a pas changé** : celui des annonces (`private.com_lit_classe`) et celui de la vue `concern_famille_v`,
  qui ne rend ni la note interne ni la sécurité d'un enfant. L'essai lit les champs un par un, et la table elle-même.
- **Un message d'une catégorie que l'appareil ne connaît pas** se lit, sous « Autre ». Il disparaissait, et la carte avec lui
  quand il était seul.
- **La page tournée se lit depuis le haut de l'écran**, même quand la section commence plus bas (`ListeParPages`).
- Scénario : `supabase/tests/scenarios_annonces_et_messages_par_pages.sql`, 24 contrôles. Dix-sept fautes posées dans la base et
  onze dans l'écran, toutes refusées.

## Point 5 : « À terminer » de l'enseignant

Vingt séances à la fois, « 1-20 sur 46 », puis les flèches. L'accueil en montre toujours trois, avec « Voir tout ».

- **Une lecture au lieu de trois** (`enseignant_a_terminer_page`) : les points à écrire, les cahiers en attente et leurs
  échéances. Les mêmes séances dans le même ordre : les points d'abord, puis les cahiers, la plus ancienne en tête.
- **Ce que la première page ne porte pas reste su** : « Mes classes » dit toujours quelles classes attendent, et la grande
  carte de l'accueil sait qu'une séance du jour est déjà rappelée dans la liste.
- **Un cahier ancien, ouvert par son adresse**, garde le nom de sa classe.
- **Une lecture ratée se dit en une phrase**, « Ce qui reste à terminer n'a pas pu être chargé », au lieu d'une pour les points
  et une pour les cahiers.
- **Le temps**, sur l'académie d'essai d'un an : 18 ms, puis 9. L'enseignant le plus en retard d'une académie où personne
  n'écrit ses points (33 séances) : 231, puis 80.
- Scénario : `supabase/tests/scenarios_seances_a_terminer.sql`, 67 contrôles avec ceux du point 7. Quinze fautes posées dans
  la base et quinze dans l'écran, toutes refusées.

Les trois anciennes lectures restent sur le serveur pour les applications déjà ouvertes.

## Point 6 : les e-mails de la direction

Dans « Envois », vingt e-mails à la fois, « 1-20 sur 156 », jusqu'au plus ancien. La page s'arrêtait à cent sans le dire.

- **Chaque filtre dit son nombre** : « Non envoyés », « Annulés ». Changer de filtre repart de la première page.
- **Remettre un e-mail en file** depuis la quatrième page : on y reste, et sa ligne dit « En file ».
- **Une annonce met cinquante e-mails en file au même instant** : aucun ne se perd entre deux pages.
- **Le droit et les colonnes n'ont pas changé** ; le texte d'un e-mail n'est toujours pas rendu.
- **Le temps**, avec 60 000 e-mails : 11 ms au plus. Aucun index ajouté.
- Scénario : `supabase/tests/scenarios_courriels.sql`, seize contrôles de plus. Dix-huit fautes posées dans la base et neuf dans
  l'écran, toutes refusées.

**Une ligne par e-mail** (pilote, 25/12) : de quoi il parle, à qui, et quand. Vingt e-mails faisaient treize écrans de
téléphone, en cartes de huit lignes ; il en faut trois (mesuré).

- **Une pastille seulement si l'e-mail n'est pas parti** : « En file », « Non envoyé », « Annulé ». Un e-mail envoyé dit sa date.
- **La date est courte** (pilote, 25/12) : « Hier, 18:13 », « 23 déc., 18:13 » ; l'année quand ce n'est pas celle-ci. La date
  entière est dans l'e-mail ouvert.
- **La toucher l'ouvre** : destinataire, catégorie, langue, origine, dates, essais, dernière erreur, et « Remettre en file ».
  Rien de ce que disait la carte n'a disparu. Au retour, par la flèche, le bouton du téléphone ou celui du navigateur, la page
  et la place sont gardées ; le retour suivant quitte la page.
- **« Remettre en file » dit son résultat en haut de l'écran**, comme partout. Revenir à la liste, ou ouvrir un autre e-mail,
  avant la réponse : on y reste. Résultat inconnu, réseau coupé compris : « La remise en file n'est pas confirmée », jamais
  « Rien n'est parti », et retour à la liste, relue, qui dit où en est l'e-mail.
- **Un message automatique porte le nom de sa catégorie** (« Facturation »), au lieu de « Message automatique » vingt fois.

**Reste** : la ligne montre l'adresse, pas le nom, et la catégorie, pas l'objet réel. Le nom est connu de la base, mais la lecture
ne le rend pas ; l'objet d'un message automatique est composé à l'envoi et n'est gardé nulle part. Les deux demandent une
migration et la fonction d'envoi.

## Point 8 : l'Historique et les Échanges du contrôleur

- **Historique** : vingt contrôles, « Contrôles trouvés : 45 », « 1-20 sur 45 » et les flèches. « Période », « Classe » et
  « État » cherchent dans tous les contrôles ; les classes du menu et le nombre de chaque état viennent du serveur.
- **Ouvrir un contrôle, puis revenir** : la même page, à la même place, sans relire (`ListeSousDetail`, partagé avec les e-mails).
- **Échanges** : la liste recevait tous les messages de tous les fils pour n'en montrer que la date du dernier. Elle reçoit la
  date ; un fil lit ses messages quand on l'ouvre. Arrivé par une notification, on ne lit que ce fil. Le retour du téléphone
  et celui du navigateur ferment le fil, comme celui de l'écran ; ils quittaient la page.
- **« Écrire à l'administration »**, depuis un contrôle, ouvre toujours la conversation de ce contrôle : dès qu'on avait déjà
  visité Échanges, c'était la liste. Le retour du navigateur rend le contrôle ; « Avancer » rouvre la conversation, et le
  contrôle reste ouvert dessous.
- **La fin d'une visite** lisait tous les rapports pour en trouver un ; elle lit celui de sa séance.
- **Les mêmes personnes, le même journal d'accès** : un contrôleur ne lit que les siens, connecté en deux étapes.
- **Le temps** : ce qui voyage passe de 370 et 1 180 Ko à 12 et 5, avec 645 contrôles. Le droit se vérifiait contrôle par
  contrôle ; il se vérifie une fois (400310, 26/12) : 800 ms puis 20, avec 5 000 contrôles. Le scénario compare l'ancienne règle
  et la nouvelle pour chaque sorte de personne.
- Scénarios : `supabase/tests/scenarios_controleur_par_pages.sql`, 26 contrôles, et `scenarios_controleur_droit_une_fois.sql`, 6.
  Quarante-cinq fautes posées dans la base et vingt et une dans l'écran, toutes refusées.

## Point 9 : les mouvements et les paiements de la famille

- **« Mouvements »** s'arrêtait à cinquante lignes sans le dire. Vingt à la fois, « 1-20 sur 156 », jusqu'au premier, pour la
  famille comme pour l'élève adulte.
- **« Paiements »** en montrait jusqu'à deux cents d'un coup : la même page, les mêmes reçus, vingt à la fois.
- **L'accueil des finances** garde ses trois derniers mouvements.
- **Ce qu'est un paiement de la famille s'écrit une seule fois** : l'ancienne lecture et la nouvelle rendent les mêmes lignes.
- **Le temps**, avec 40 000 mouvements dans l'académie : un enfant qui en a 400, 11 ms, puis 1 ; les paiements d'une famille,
  98 ms, puis 12. Un index, celui des mouvements d'un portefeuille.
- Scénario : `supabase/tests/scenarios_mouvements_et_paiements_par_pages.sql`, 27 contrôles.

## Point 10 : quatre listes de la direction

- **Séances à reprogrammer** : trois à la fois en tête du planning, avec le nombre de toutes. La lecture s'arrêtait à cent sans
  le dire, et cherchait une date à proposer pour chacune ; elle la cherche pour les trois montrées.
- **Suppressions d'un compte et avis** : vingt à la fois ; « N attendent votre décision » compte toute la liste.
- **Évaluations** : vingt à la fois ; les nombres des cinq vues viennent du serveur, et la page défile entière.
- **Décider sur la page 2 laisse sur la page 2.**
- **Le temps** : 6 000 évaluations, 536 ms puis 7 ; 3 000 avis, 50 puis 2 ; 400 séances à reprogrammer, 60 puis 3 ;
  3 200 demandes de suppression, 11 puis 7.
- Scénario : `supabase/tests/scenarios_listes_direction_par_pages.sql`, 30 contrôles. Trente-cinq fautes posées dans la base et
  dix-huit dans l'écran, toutes refusées.

## Point 13 : un geste se lit tout de suite sur sa ligne

Après « Marquer traité », si la liste n'arrivait pas à se relire, la ligne restait « Ouverte », avec son bouton : on refaisait le
geste. Demande du pilote, 25/12, au nom du contrat du 13/12 : la vérité d'un geste s'écrit sur l'objet.

- **La ligne et les nombres changent dès que le serveur a confirmé** ; la liste se relit ensuite, et c'est elle qui parle.
- **Le geste reste écrit sur sa page** quand on en montre une autre et qu'on revient, jusqu'à ce que le serveur rende cette page
  de nouveau. Une date fixée ne se redemande plus : ni après une relecture ratée, ni au planning rouvert, ni quand la feuille
  s'est fermée avant la réponse.
- **Le nombre ne baisse qu'une fois**, même quand on change de page avant la réponse.
- **Un geste refusé ou non confirmé ne change rien** : la ligne reste ce qu'elle était, et la phrase dit pourquoi. Le réseau
  coupé pendant l'attente ne fait plus dire « Rien n'est parti » : le serveur a peut-être déjà tout écrit. La page qu'une
  coupure a empêché de relire se relit à son retour.
- **Sept listes** : Qualité, avis, suppressions d'un compte, évaluations (résultat, annulation), séances à reprogrammer,
  e-mails, Historique du contrôleur.
- Écrit une fois, dans `ListeParPages` (`PageApresGestes`). Trente-quatre fautes posées exprès, gestes et ligne des e-mails,
  puis quarante autres à la relecture du 26/12, toutes refusées.

**Reste** : « À terminer » de l'enseignant. Au retour du point de fin de séance, si la liste ne se relit pas, la séance y reste
jusqu'à la lecture suivante ; l'ouvrir montre le point envoyé. Le point appartient à un autre lot.

## Joué dans la version compilée, la même que celle en ligne (26/12)

La relecture du pilote a trouvé un écran faux que les essais ordinaires ne voient pas : « Remettre en file » réussissait, et un
voile gris couvrait la page (défaut du compilateur web, `../COMPILATEUR-WEB-2026-12-23.md`). Chaque geste de ce lot a donc été
joué dans Chromium, sur l'application entière, avec un serveur d'essai qui répond oui, non, ou dont la réponse se perd :

- **seize gestes**, la bonne phrase à chaque issue et rien dans la console : remettre un e-mail en file, en écrire un, publier un
  avis, créer un lien, le fermer, supprimer un compte, le restaurer, planifier une évaluation, écrire son résultat, l'annuler,
  marquer une anomalie traitée, fixer la nouvelle date d'une séance ; et chez la famille, demander la suppression de son compte,
  y renoncer, supprimer le profil d'un enfant, déposer un avis sur le site ;
- **« Fixer cette date »** avait le même défaut : la date était fixée, la ligne ne le disait pas ;
- **une réponse perdue relit la liste** aussi dans Évaluations et Qualité : la phrase invite à vérifier, la liste gardait l'état
  d'avant ;
- **le retour, puis « Avancer »**, avec un contrôle ouvert ou une boîte posée sur la page, ordinateur et téléphone ; **les
  paiements rouverts sans réseau**, au téléphone.

## Retouches sur ces pages, vues en relisant les images (26/12)

- **Évaluations et Qualité** : le menu d'une ligne va dans la colonne prévue par le tableau commun (`actionsLigne`). Il élargissait
  sa seule ligne, et les colonnes des lignes sans menu tombaient à côté ; au téléphone, il ouvrait une ligne vide sous chaque carte.
- **Mouvements** : le montant prend sa place, le libellé tout le reste. « Mensualité décembre 2026 » passait sur trois lignes à
  côté d'un vide.
- **Une date d'une autre année dit son année** : contrôleur, avis, suppressions. Ces listes vont maintenant jusqu'au début.
- **« jusqu'au Samedi 2 janvier »** perd sa majuscule (suppressions, liens d'avis).
- **Une date courte dit « 1er janv. »**, jamais « 1 janv. ».
- **Avis** : la direction lisait « Vous êtes : Parent ou tuteur » ; elle lit « Auteur ».

## Point 14 : les avis et les suppressions, une ligne chacun

Demande du pilote, 25/12, sur le modèle des e-mails : la liste se parcourt, l'élément s'ouvre, et c'est là qu'on décide.

- **Avis** : l'auteur, le début du texte, l'état. « Publier », « Refuser » et « Retirer » sont dans l'avis ouvert, sous le texte
  entier : on ne peut plus décider sans l'avoir eu sous les yeux. Ce texte est écrit à la taille d'une lecture, un peu plus grand.
- **Demandes de suppression** : la personne, « Suppression du compte », son rôle, la date et l'état. Aucun geste sur la ligne : le
  motif, ce qui reste dû et les enfants du foyer se lisent dans le dossier, avec « Traiter la demande ».
- **Comptes supprimés** : la même ligne, vingt à la fois, avec leur nombre. « Afficher plus de comptes supprimés » disparaît. Une
  fois un élève restauré, son dossier dit combien de classes il a quittées : elles se reprennent à la main.
- **Un nom effacé** laisse son matricule sur la ligne, pour distinguer deux demandes traitées.
- **Le résultat d'un geste** se lit en haut de l'écran, comme partout, et l'élément ouvert dit son nouvel état. Résultat inconnu, ou
  état changé entre-temps : retour à la liste relue, qui dit la vérité. Refus de droit, ou hors ligne : l'élément reste ouvert.
- **Au retour, même par le bouton du téléphone**, la page et la place sont gardées.
- Scénario : `supabase/tests/scenarios_comptes_supprimes_par_pages.sql`, 13 contrôles, quinze fautes posées dans la base.
  Quarante-deux fautes posées dans les deux pages, toutes refusées. Images : `docs/current/captures/E2E/listes-par-pages/`
  (`direction_avis`, `avis_ouvert`, `direction_suppressions`, `suppression_ouverte`, `comptes_supprimes`).

## Point 15 : le retour du navigateur et ce qui est posé sur la page

Sur ordinateur, une boîte, un calendrier ou une image en grand couvre la fenêtre entière. Le retour du navigateur changeait la
page dessous, et la boîte restait à l'écran, sur une autre page. Au téléphone, une feuille du bas se refermait déjà ; un
calendrier, une image en grand ou une page posée par un geste, non.

- **Une règle, écrite une fois** (`lib/core/navigation/retour_ferme_feuille.dart`) : ce qui est posé sur la page sans adresse à
  lui se referme d'abord, la page reste, le retour suivant la quitte. Rien à inscrire pour un écran à venir.
- **Une question posée depuis une boîte** se ferme la première, et répond non. Une surface qui interdit sa fermeture reste, comme
  avec le retour d'Android.
- **« Avancer », ou une alerte touchée**, ouvre une autre page : tout ce qui est posé sur celle-ci part, sans animation. Dans un
  onglet de la famille, une boîte à moitié refermée restait dessous et se voyait un instant au retour. Le détail d'une liste, lui,
  reste ouvert dessous.
- Essais : `test/router/retour_surface_posee_test.dart`, 60, sur le vrai routeur, au bureau et dans un onglet de la famille, à 390
  et à 1440. Onze fautes posées, toutes refusées. Et dans un vrai navigateur, Chromium, à 390 et à 1280 : la boîte « Refuser
  l'avis » ouverte, le retour la referme et l'avis reste ; puis la liste, à sa place ; puis la page d'avant.

## Point 16 : une réponse perdue se vérifie

L'envoi part, le réseau se coupe, la réponse n'arrive pas : l'académie a peut-être tout enregistré. « Rien n'est parti » ne se dit
plus qu'avant l'envoi.

- **Demande de suppression d'un compte, ou son annulation** (« Mes données ») : la page ne montre plus l'ancienne situation. Elle
  dit que la réponse n'est pas arrivée et ne propose qu'un geste, « Vérifier ma demande ». Au retour du réseau elle le fait seule,
  puis dit si la demande est enregistrée. Images : `demande_sans_reponse`, `demande_verifiee`.
- **Suppression du profil d'un enfant** : le foyer est relu. Le profil n'y est plus : c'est fait, la page y revient. Sinon, la
  phrase dit de rouvrir le foyer avant de réessayer.
- **Avis déposé sur le site** : « n'a pas pu être confirmé ».
- Onze essais neufs, treize fautes posées, toutes refusées.

Relecture du pilote, 26/12 : et quand la relecture échoue aussi, sur un réseau qui se croit bon ?

- **Le résultat se lit en haut de l'écran**, même si la page a été quittée. Pour le profil d'un enfant, toute la fiche devenait
  « Impossible de charger ces informations » et la phrase ne se lisait jamais. La fiche reste, avec l'heure où elle a été lue.
  Image, prise dans la version compilée : `enfant_suppression_sans_reponse`.
- **Demande acceptée, relecture en échec** : la page montre la demande telle que l'académie vient de la confirmer, avec ses dates.
  Elle disait « Aucune demande en cours » et « Votre demande est enregistrée » ensemble.
- **Évaluations et qualité** : « n'a pas pu être confirmé, vérifiez la liste », et plus « n'a pas abouti ». Un refus se dit en
  clair : l'évaluation a déjà un résultat, l'élève ou le niveau n'est plus disponible, le geste est réservé à la direction.
- **Avis, e-mails, suppressions, évaluations, qualité** : une liste qui ne se relit pas après le geste dit aussitôt l'heure où elle
  a été lue. La phrase ne prétend plus « La liste est relue ».
- Vingt-neuf essais neufs, trente-deux fautes posées, toutes refusées. Chaque geste de ces pages est rejoué dans la version
  compilée : réussi, refusé, réponse perdue, puis réponse perdue et plus rien ne se lit.

## Point 17 : un droit retiré ne laisse rien à l'écran

Une page déjà lue reste à l'écran quand sa relecture échoue ; seul un refus du serveur la remplace. Mais certains refus étaient pris
pour des pannes, ceux que l'application met en mots avant de les montrer : la personne à qui on retirait un droit gardait les
anciennes lignes. Trouvé par les contrôles de #1202, puis par le pilote, le 26/12.

- **Un refus mis en mots reste un refus** (`RefusDuServeur`) : candidatures, dossier d'un candidat, entretiens à faire,
  enseignants, dossiers à valider, chiffres de l'académie, équipe, contacts masqués, invitations, publication retirée.
- **Ce qui entoure la liste part avec elle** : le nom du candidat et WhatsApp au-dessus de son dossier, les nombres et les filtres
  des candidatures, les cases du recrutement et les noms des dossiers sur l'accueil de la direction.
- **Une panne garde tout, à sa place.** Le nombre d'enseignants disparaissait et la liste remontait ; une publication de la
  communauté recevait un second en-tête.
- **Les listes par pages** (relecture du 26/12) : « 1-20 sur 42 » et le nombre de chaque vue partent avec les lignes. La phrase dit
  « Ce contenu n'est pas ouvert à votre compte. », sans « Réessayer » : un nouvel essai ne rend pas un droit.
- Huit essais, huit fautes posées, toutes refusées.

## Points 11 et 12 : le calendrier des cours

La page validée par le directeur le 25/12 (« Le calendrier, c'est joli aussi ») est le modèle ; les images de la version
écrite sont dans `docs/current/captures/E2E/historique-mois/`.

- **Un seul composant** pour la famille, l'élève et l'élève adulte : `CoursDuMois`, sur `CalendrierMois`.
- **Un mois lu à la fois.** Les flèches vont du premier cours au mois en cours ; les cours à venir restent sur l'Accueil.
- **Jamais la couleur seule** : chaque jour porte une couleur, un signe et un mot, et la légende compte.
- **Le jour touché** dit l'heure, la classe, l'enseignant, la présence, « À renforcer », la page, ce que l'enseignant a écrit
  à la classe et la raison d'une annulation. Deux cours le même jour : les deux, chacun avec sa classe.
- **Les bornes du mois suivent l'heure montrée** : en voyage, l'écran montre l'heure de l'appareil, et le mois aussi. Sans
  cela, un cours du 30 se serait affiché le 30 du mois suivant.
- **Un enfant ne voit jamais l'autre** : changer de cours ou d'enfant vide la page tout de suite, sans fondu.
- **Rien ne saute** : pendant la lecture d'un mois, la légende et le jour touché gardent leur place, vides ; la carte perdait
  161 points. Au bas de la page, la flèche ne glisse plus sous le doigt (270 points avant) : la page garde juste le vide qu'il
  faut, jusqu'à ce qu'on remonte (`HauteurUtile`). La première version gardait toute la hauteur d'un mois chargé, jusqu'à
  1 100 points de vide sous le mois suivant (relecture du 25/12).
- **Un petit téléphone** : à 320 points de large, une case fait 39 points sur 52. Le doigt posé juste à côté, sur un jour sans
  cours, compte pour elle : 48 points, sans rien changer au dessin.
- **L'heure de l'appareil se dit aux trois** : « Heures affichées à l'heure de cet appareil. », en voyage ou sans ville
  choisie, comme chez la famille avant.
- **Avant le premier cours, une seule phrase**, celle du calendrier ; et tant qu'aucun point n'est envoyé, aucun cadre vide
  au-dessus du mois.
- Un enfant de 6 à 9 ans voit ses jours de cours, comme avant ; la carte de sa progression reste sans date, et le serveur ne
  lui rend aucun « À renforcer ».

## Pour la suite

La leçon coloriée (cahier par élève, autre lot) s'ouvrira depuis le jour touché du calendrier (`CoursDuMois.lecon`). Le
passage lu par l'élève (support, début, fin) s'ajoute à la ligne d'un cours, dans `private.historique_lignes` : la lecture
du mois et l'ancienne le rendent toutes les deux, sans changer de forme.
