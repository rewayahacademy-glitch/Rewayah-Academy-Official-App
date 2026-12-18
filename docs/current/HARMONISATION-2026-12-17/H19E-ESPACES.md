# H19-E : passer d'un espace à l'autre, sans s'y perdre (18/12/2026)

Lot H19-E du pilote. Défauts graves des rapports H19 : enseignant S1-1, S1-2, S1-3 et STU-3 au téléphone ;
direction S1-1, S1-2 (les mêmes, côté collaborateur) ; famille S1-01 et S1-03 (ajoutés par le pilote le 18/12).
Branche `claude/h19e-espaces`, PR brouillon #1026 vers `main`. Aucune migration, rien dans `supabase/`.

## 0. Faux, bloqué, non prouvé (à lire en premier)

- **Rien n'est prouvé en production.** Tout ce qui suit est « présent dans le code, testé localement » ; la preuve
  est celle du directeur, après fusion.
- **L'alerte du téléphone touchée (S1-1) n'est pas prouvée sur un vrai téléphone.** Le test simule l'arrivée de
  l'adresse dans l'application et le travailleur du push est vérifié dans un faux navigateur (Node). Personne n'a
  touché une vraie alerte sur Android ni sur iPhone. Sur iPhone en particulier, je ne sais pas si l'application
  installée laisse le travailleur mener la fenêtre ouverte à une autre adresse ; c'est pourquoi, en cas d'échec,
  il lui écrit l'adresse et la page y va seule (secours testé dans le faux navigateur, pas sur l'appareil).
- **Un téléphone qui garde l'ancienne version** (application pas rouverte depuis la mise en production) garde
  l'ancien comportement : l'alerte touchée dans l'autre espace reste sans effet, et sur iPhone le toucher peut ne
  rien ouvrir. Tout change à la première ouverture qui installe la nouvelle version (§6).
- **Le nom écrit en haut de l'espace enseignant est « Enseignant »**, le même mot qu'au pied du panneau sur
  ordinateur depuis H5-H6 (`libelleEspace`). Les avis disent « votre espace enseignant ». Le nom définitif des
  espaces est le S3-1 du rapport, hors lot : je ne l'ai pas changé.
- **L'icône ⇄ d'en-tête (raccourci vers les espaces) est retirée pour l'enseignant et le comptable**, gardée
  pour le contrôleur (décision CT-9, zone hors lot). Raison au §4.
- **Captures** : faites avec les vraies polices du dépôt, dans un faux navigateur de test, pas sur un appareil.
- Les cibles du serveur ne changent pas : aucune demande à H19-D (§7).

## 1. LA RÈGLE (pour tous les rôles, et pour l'agent H19-F)

Un « espace » est un contexte de l'application : le bureau de la direction (`/admin`), l'espace enseignant
(`/enseignant`), comptable (`/comptable`), de contrôle (`/controleur`), l'espace de la famille (`/tuteur`) et
l'espace élève (`/eleve`) (`racinesDesContextes`, `lib/core/navigation/retour_ferme_feuille.dart`). Une page hors
de ces racines (le Compte, la salle, la recherche, la Bibliothèque) est une page commune.

1. **Le retour ne change jamais d'espace** (flèche, geste du bord, bouton du navigateur, Échap). Inchangé depuis H5.
   Nouveau : un retour refusé ne se tait plus. L'avis du haut dit où l'on est et porte « Revenir à … », le geste
   volontaire qui y mène.
2. **Ouvrir une page d'un autre espace est un geste volontaire** : lien, bouton, ligne de la cloche, alerte du
   téléphone touchée. Il ouvre la page en remplaçant (`go`, jamais `push`), sous la barre de cet espace.
   **L'application l'annonce elle-même**, une fois, dans le routeur : avis du haut « Vous êtes dans l'espace de la
   famille. » avec le bouton « Revenir à votre espace élève », qui ramène à la dernière page de l'espace quitté.
   Aucun écran n'a à l'écrire ; un écran qui empile (`push`) une page d'un autre espace crée une impasse.
   Un **renvoi du routeur** (l'élève adulte renvoyé de l'accueil de la famille à son espace, une page refusée)
   n'est pas un geste de la personne : il ne s'annonce pas.
3. **Un geste qui mène dans un autre espace le dit sur son libellé** quand il le peut : la cloche écrit
   « Ouvrir dans le bureau de la direction », « Ouvrir dans l'espace de la famille ». Toucher le reste de la ligne
   ouvre le détail sur place ; on ne quitte pas l'espace sans le bouton qui le dit.
4. **Une page commune reste dans l'espace d'où on l'a ouverte**, y compris après un rechargement de la page :
   l'espace ouvert est gardé dans l'onglet (stockage de l'onglet, jamais le serveur), pour la même personne
   seulement. Le Compte ouvert depuis l'espace élève par « Profil » reste sous la barre de l'élève (famille S1-01).
5. **Ce qui reste dans son espace ne change pas** : une notification de son propre espace s'ouvre comme avant
   (empilée sous la page, flèche et retour la retirent).

Pour H19-F (S1-02 recharge, S1-04 sortie de salle, S1-05, S1-06) : d'abord **rester dans l'espace** (l'origine
voyage en `?retour=` ou `?depuis=`, comme les autres entrées) ; si la page vit forcément dans l'autre espace,
l'ouvrir par `go` : l'annonce et « Revenir à … » viennent seules (règle 2). Les mots sont dans
`lib/core/navigation/retour_ferme_feuille.dart` (`vousEtesDans`, `revenirA`, `ouvrirDans`, `espaceAilleurs`) : ne pas
les réécrire dans un écran.

## 2. La chaîne de chaque geste (écrite avant le code, vérifiée maillon par maillon)

### S1-1 : alerte touchée, application ouverte dans l'autre espace

Cas qui compte : un enseignant collaborateur travaille dans le bureau ; il reçoit « La séance vous est confiée,
entrez dans la salle » (`remplacement_pris`, portée `remplacant_maintenant`, cible `/enseignant/journee`, H17).

| Maillon | Avant | Après |
| :--- | :--- | :--- |
| Geste | toucher l'alerte | idem |
| Travailleur du push | met la fenêtre au premier plan, la mène à la cible ; si la fenêtre n'est pas rendue (fréquent sur iPhone) ou ne sait pas naviguer : rien | mène la fenêtre (celle rendue, sinon celle trouvée) à la cible ; en cas d'échec ou d'impossibilité, lui écrit l'adresse (la page y va seule) |
| Arrivée dans l'application | l'adresse arrive comme un retour du navigateur ; la garde des espaces la refuse : **rien ne se passe** | la sonde de l'historique (`web/push_client.js`) voit que l'adresse vient d'ailleurs : c'est un geste volontaire ; une feuille ouverte se ferme, et la cible s'ouvre |
| Affichage | la page du bureau, inchangée | la journée de l'enseignant ; en haut, « Vous êtes dans votre espace enseignant. » et le bouton « Revenir au bureau de la direction » (6 s) ; au téléphone, « Enseignant » écrit en haut |
| Adresse | celle du bureau | `/enseignant/journee` |
| Coquille | bureau | celle de l'enseignant |
| Retour (navigateur, geste du bord) | — | refusé (règle 1) : l'avis dit « Vous êtes dans votre espace enseignant » avec « Revenir au bureau de la direction » |
| Où l'on atterrit par « Revenir … » | — | la dernière page du bureau |

Le bureau n'a pas de cloche : décision, on ne lui en ajoute pas. L'alerte y est « visible » par son effet :
toucher l'alerte ouvre la cible et l'annonce dit dans quel espace on est. Rien de l'existant n'a bougé (barre,
cercle Compte).

### S1-2 (et direction S1-1, S1-2) : cloche et page Notifications d'un enseignant collaborateur

Notifications dont l'objet vit dans le bureau : `dossier_attribue` (`/admin/familles/<foyer>`),
`capacites_changees` (`/admin`), `fuite_signalee` (`/admin/equipe/signalements-contact`).

| Maillon | Avant | Après |
| :--- | :--- | :--- |
| Ligne de la cloche | toucher la ligne empile la page du bureau sur la page de l'enseignant | la ligne porte le bouton « Ouvrir dans le bureau de la direction » ; toucher le reste de la ligne ouvre le détail sur place ; le détail porte le même bouton |
| Page Notifications | toute adresse `/admin/…` est empilée | une page d'un autre espace remplace (`go`) |
| Affichage | la page du bureau dans la coquille du bureau, l'enseignant dessous | la page du bureau, rien dessous ; avis « Vous êtes dans le bureau de la direction. » et « Revenir à votre espace enseignant » |
| Retour (flèche, navigateur, bord, Échap) | **impasse** : la flèche et le retour visaient la page de l'enseignant, que la garde refuse | règle 1 : le retour ne quitte pas le bureau, et le dit ; le bouton de l'avis ramène à la page de l'enseignant d'où l'on venait (la journée, ou la page Notifications) |

Une notification de son propre espace s'ouvre comme avant. Une personne de la direction (rôle direction) n'a
qu'un espace : rien ne change pour elle.

### Famille S1-03 : la cloche de l'espace élève de l'adulte liste les avis de la famille

Même règle, même code : la ligne dit « Ouvrir dans l'espace de votre famille », l'ouverture remplace, l'avis dit
« Vous êtes dans l'espace de votre famille. » avec « Revenir à votre espace élève ».

### S1-3 : rechargement sur une page commune ouverte depuis le bureau

| Maillon | Avant | Après |
| :--- | :--- | :--- |
| Geste | depuis le bureau, ouvrir le Compte (ou la recherche) ; recharger la page, ou le téléphone réveille l'onglet | idem |
| Ce qui est gardé | l'espace ouvert, en mémoire seulement : perdu au rechargement | l'espace ouvert est écrit dans le stockage de l'onglet (« personne + espace »), jamais sur le serveur ; relu au rechargement, seulement pour la même personne |
| Affichage après rechargement | le Compte dans la coquille de l'enseignant, sans le dire | le Compte dans le bureau, « Bureau de la direction » écrit |
| Déconnexion, autre compte | — | l'espace gardé est effacé à la connexion ; une autre personne ne le lit jamais |

### Famille S1-01 : « Profil » dans l'espace élève de l'adulte qui est aussi responsable de famille

| Maillon | Avant | Après |
| :--- | :--- | :--- |
| Geste | toucher « Profil » dans la barre de l'élève | idem |
| Adresse | `/compte`, renvoyée à `/tuteur/compte` | `/compte` (les profils du foyer, `/compte/profils`, restent ceux de la famille) |
| Coquille | celle de la famille, sans le dire ; le retour vers l'espace élève est refusé | la barre de l'élève adulte, « Profil » allumé |
| Ligne « Bibliothèque » de ce Compte | (on n'y arrivait pas) | ouvre la Bibliothèque de l'élève, dans Apprendre, sous sa barre ; jamais l'ancienne liste de l'espace famille ; le retour ramène au Compte |

### STU-3 au téléphone

- L'espace de l'enseignant (ou du comptable) qui a aussi le bureau écrit son nom en haut de l'écran, comme le
  bureau écrit « Bureau de la direction ». Rien n'a bougé dans la barre du bas.
- **Un seul geste pour changer d'espace : le cercle Compte**, sur la ligne qui écrit la cible. Au téléphone, il n'y
  a pas de menu au pied d'un panneau : c'est l'onglet « Profil » de l'enseignant, qui porte maintenant le même
  sélecteur d'espaces que le Compte (« Bureau de la direction », l'espace actif marqué « Actif »).
- Les autres chemins (§4).

## 3. Ce qui a changé dans le code

| Fichier | Changement |
| :--- | :--- |
| `web/push_client.js` | sonde de l'historique : un `popstate` sans la marque de Flutter (`serialCount`) est une adresse venue d'ailleurs (`window.rewayahNavigation`) |
| `web/push_worker.js` | `notificationclick` : navigue avec la fenêtre trouvée quand `focus()` n'en rend pas ; message de secours (`rewayah-push-ouvrir`) si la navigation échoue ou n'existe pas, ou si le focus est refusé |
| `lib/core/router/historique_navigateur*.dart` | lecture de la sonde (web), `false` ailleurs, dans le fichier qui parle déjà à l'historique du navigateur (aucun fichier nouveau) |
| `lib/core/navigation/retour_ferme_feuille.dart` | les mots d'un changement d'espace, une fois, à côté des contextes qu'ils nomment ; adresse venue d'ailleurs = geste volontaire ; annonce d'un changement d'espace ; retour refusé annoncé ; renvoi du routeur non annoncé ; espace gardé dans l'onglet par personne |
| `lib/core/router/app_router.dart` | pose l'annonce (avis du haut, « Revenir à … ») ; note les renvois ; coquille du Compte de l'élève adulte ; ⇄ d'en-tête au seul contrôleur |
| `lib/core/router/redirection.dart` | `espaceEleveOuvert` : le Compte de l'élève adulte reste dans son espace ; l'ancienne liste de la Bibliothèque le mène à Apprendre, comme l'élève |
| `lib/core/widgets/nav_shell.dart` | au téléphone, le nom de l'espace écrit en haut (personne à plusieurs espaces) |
| `lib/features/compte/espaces_compte.dart` | l'espace ouvert se relit de l'onglet après un rechargement |
| `lib/features/profil_enseignant/profil_enseignant_page.dart` | le sélecteur d'espaces dans « Profil » |
| `lib/features/notifications/cloche/*.dart`, `notifications_page.dart`, `detail_notification.dart` | « Ouvrir dans … » et ouverture qui remplace pour une page d'un autre espace |
| `assets/i18n/*.i18n.json`, `tool/libelles_sources.json` | `nav.espaces.dans / revenir / ouvrir` (fr, en, ar) |

## 4. Chemin supprimé, et pourquoi

- **L'icône ⇄ de l'en-tête (« Espaces ») pour l'enseignant et le comptable.** Elle ouvrait le même sélecteur
  dans une feuille, mais c'était une icône sans mot, à un autre endroit que le cercle Compte : deux gestes pour la
  même chose, dont un qui n'écrit pas la cible. Décision du pilote du 18/12 : un seul geste, au même endroit
  partout. Rien n'est perdu : le sélecteur est au cercle Compte (menu du pied du panneau sur tablette et
  ordinateur, onglet « Profil » au téléphone, page Compte). Aucun écran supprimé.
- **Gardée pour le contrôleur** : décision CT-9 propre à l'espace de contrôle, hors du parcours de l'enseignant ;
  la changer est au pilote.

## 5. Preuves (testé localement)

`test/router/h19e_espaces_test.dart`, sur le vrai routeur, avec la couche des avis du haut : 13 tests verts.

| Défaut | Test | Échoue sans la correction (correction retirée, test relancé) |
| :--- | :--- | :--- |
| S1-1 | « dans le bureau, La séance vous est confiée ouvre la journée… » (390 et 1440) ; « une alerte touchée feuille ouverte ferme la feuille ET ouvre sa cible » | oui, les 3 |
| Retour refusé muet | « le retour du navigateur ne change toujours pas d'espace, et il le dit » | oui |
| S1-2 | « cloche de l'enseignant : Ouvrir dans le bureau… » ; « page Notifications de l'enseignant » (avec `canPop` faux : rien d'empilé) | oui, les 2 |
| Famille S1-03 | « dans l'espace élève de l'adulte, une notification de la famille… » | oui |
| Renvoi annoncé à tort | même test (aucun avis à l'arrivée de l'élève adulte) | oui |
| S1-3 | « le Compte ouvert depuis le bureau se rouvre dans le bureau » (rechargement simulé par l'adresse de départ du navigateur) ; « l'espace gardé ne passe jamais à une autre personne » | oui (le premier) |
| Famille S1-01 | redirection pure + « le Compte s'ouvre sous la barre de l'élève, Profil allumé » | oui, les 2 |
| STU-3 | « l'espace de l'enseignant écrit son nom en haut ; on change d'espace par Profil » ; « sans autre espace : rien n'est écrit » | oui (nom retiré ; sélecteur retiré) |

La colonne de droite a été vérifiée en retirant chaque correction une à une dans le code (script de mutation,
fichiers rendus à l'identique ensuite), puisque le test ne compile pas sur l'ancien code (il lit des noms
nouveaux).

Travailleur du push et sonde (Node, faux navigateur) : `test/web/worker_ouverture_harnais.mjs` (5 cas H19-E) et
`test/web/sonde_navigation_harnais.mjs`, lancés par `test/web/worker_ouverture_test.dart`. Avec l'ancien
`push_worker.js` : 2 cas rouges (focus sans fenêtre rendue ; fenêtre sans `navigate`) ; avec l'ancien
`push_client.js` : la sonde n'existe pas. Avec les nouveaux : tout vert.

Tests existants mis à jour (la navigation, jamais ce qu'ils vérifient) :
- `test/core/communications/routes_communications_test.dart` : l'enseignant n'a plus l'icône ⇄ ; il a la cloche
  et le nom de l'espace écrit.
- `test/features/apprendre/espace_apprendre_test.dart` (« double casquette : le Profil de la barre élève… ») : il
  attendait `/tuteur/compte` pour garder l'élève loin de l'ancienne liste de la Bibliothèque. Il attend
  maintenant `/compte` sous la barre de l'élève, et garde son intention : depuis ce Compte, la ligne
  « Bibliothèque » ouvre la Bibliothèque unique de l'élève (Apprendre, onglet Bibliothèque), jamais
  `BibliothequePage` ; le retour ramène au Compte, « Profil » allumé. Sans la nouvelle règle de
  `redirection.dart`, il échoue (`/tc/bibliotheque` au lieu de `/eleve/apprendre`, vérifié).
- `test/features/accueil_adulte/accueil_adulte_route_test.dart` (« lot B2 : barre Aujourd'hui… ») : il notait
  comme « écart connu » que « Profil » menait au Compte du tuteur ; H19-E ferme cet écart, il attend `/compte`,
  « Profil » allumé. Navigation et contextes existants : verts (H5-H6,
FAM-6, NAV-FAMILLE-ENSEIGNANT, une porte, cloche, notifications, Compte, Profil de l'enseignant).

Vérifications du dépôt : `dart run slang`, `build_runner` (aucune différence), `dart analyze --fatal-infos`
(aucun problème), `verifier_jetons`, `verifier_branchement`, `verifier_conversations`,
`trier_libelles_sources --verifier`, `verifier_revue` (règles de la CI et `bouton-grise` : aucune violation ; les
violations listées sans filtre sont celles du socle, aucune dans les fichiers du lot),
`flutter test test/tool/garde_fous_test.dart` : verts. Suite complète `flutter test` : §9.

## 6. Un téléphone qui garde l'ancienne version

- L'application et `push_client.js` arrivent ensemble, dans la même version. Tant que le téléphone garde
  l'ancienne version, il n'a pas la sonde : l'application lit « pas venue d'ailleurs » et garde l'ancien
  comportement (une alerte touchée qui mène dans l'autre espace reste sans effet). Aucune erreur.
- Le travailleur du push est inscrit avec l'adresse de la version (`push_worker.js?v=…`) : l'ancien reste actif
  jusqu'à ce que la nouvelle version soit ouverte une fois. Avec l'ancien, sur iPhone, toucher une alerte
  quand l'application est ouverte peut seulement la remettre au premier plan, sans ouvrir la cible.
- Ce qu'il faut dire aux enseignants si besoin : ouvrir l'application une fois après la mise en production.

## 7. Pour H19-D (serveur)

Aucune cible de notification ne doit changer : le passage d'un espace à l'autre se fait dans l'application, à
partir de l'adresse actuelle (`/enseignant/journee`, `/admin/familles/<foyer>`, `/admin`,
`/admin/equipe/signalements-contact`, `/tuteur/…`). Une cible nouvelle doit seulement rester dans les racines
connues (`/admin`, `/enseignant`, `/comptable`, `/controleur`, `/tuteur`, `/eleve`) ou être une page commune.

## 8. Captures

`docs/current/captures/E2E/h19e-espaces/` : alerte touchée depuis le bureau, cloche avec « Ouvrir dans le bureau
de la direction », « Profil » de l'enseignant avec le sélecteur (téléphone) ; 390, 1280, 1440 ; français et
arabe. Commande en tête de `test/router/h19e_espaces_test.dart`.

## 9. État

- PR brouillon **#1026** (branche `claude/h19e-espaces`), non fusionnée, non prouvée en production.
- CI de la tête `1f5175e0fa` : construction web, captures R3, migrations, Deno, lots de tests 1, 4 et 5 verts ;
  lots 2 et 3 rouges, un test chacun, tous deux corrigés ensuite (§5, tests mis à jour). CI de la tête
  `fc05017cd9` (après correction) : tout vert, les six lots de tests compris.
- `main` fusionné trois fois dans la branche. Conflits rencontrés : `docs/current/REGISTRE-LOTS.md` (les deux
  lignes gardées, chaque fois) ; aux fusions de H19-F et de H21, les textes générés `strings_*.g.dart` (version
  de `main` reprise, puis régénérés). Fusions automatiques relues : `app_router.dart` (la recharge de l'élève
  adulte de H19-F et les coquilles de H19-E présentes), `profil_enseignant_page.dart` (le sélecteur d'espaces
  de H19-E et la légende de la bio de H21 présents).
- « Corriger, pas recréer » : les quatre fichiers que j'avais ajoutés dans `lib/` sont repliés dans des fichiers
  existants (§3) ; aucun fichier nouveau dans `lib/`.
