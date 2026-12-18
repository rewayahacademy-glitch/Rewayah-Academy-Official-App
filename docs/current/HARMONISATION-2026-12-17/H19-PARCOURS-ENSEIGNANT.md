# H19 : parcours de l'enseignant, du remplaçant, du collaborateur et du candidat (18/12/2026)

Inventaire et diagnostic seulement : rien n'est corrigé dans l'application ni dans la base. Source : le code de `main`
au 18/12/2026 (fusion de la PR #1015, `475ab3ff77`). Grille : `docs/current/PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md`
(§1 à §10), `docs/current/CONTRAT-COMPORTEMENT-2026-12-13.md`, objectifs ENS-1 à 5, CAN-1 et 2, STU-1 à 3 et E8 de
`00-LIRE-D-ABORD.md`. Relevé mécanique : l'outil commun `tool/inventaire_parcours.py` de la branche `claude/h19-famille`
(commit `e82e6f4902`, non fusionné), lancé par `--role enseignant` et `--role candidat`, puis chaque geste relu à la main.

## 4. Pour le directeur (à lire en premier)

J'ai relu 289 gestes de l'enseignant et du candidat enseignant (boutons, retours, alertes, cloche, courriels), avec les quatre façons de revenir en arrière : 4 défauts graves, 11 moyens, 7 de cohérence. Rien n'est corrigé, rien n'est essayé sur un téléphone.

Votre exemple : la flèche, le retour du téléphone ou du navigateur, le geste du bord et la touche Échap ne font plus sortir l'enseignant collaborateur du bureau de la direction. Mais il en sort encore sans le savoir par deux autres chemins (points 2 et 3 ci-dessous).

Au téléphone, il lit « Bureau de la direction » en haut du bureau ; dans son espace d'enseignant, rien n'est écrit. Il change d'espace par une petite icône sans mot en haut de ses quatre pages principales, ou, depuis le bureau, par « Mon compte » puis « Espaces ».

Les trois défauts les plus graves :
1. Il travaille dans le bureau et touche l'alerte « La séance vous est confiée, entrez dans la salle » : l'application s'ouvre, rien ne bouge ; le bureau n'a pas de cloche, et la classe attend.
2. Dans son espace, il touche dans la cloche « Un dossier vous est confié » : il passe dans le bureau sans l'avoir choisi, et ni la flèche ni le retour du téléphone ne l'en font revenir.
3. Il est sur « Mon compte » dans le bureau ; le téléphone met l'application en veille : elle se rouvre dans son espace d'enseignant, sans le lui dire.

## 0. Ce qui est faux, bloqué, inconnu ou non prouvé, d'abord

- **Tout est lu dans le code.** Rien n'a été essayé sur un téléphone ni en production (consigne du cahier). Chaque
  défaut ci-dessous porte son fichier et sa ligne ; aucun n'est « prouvé » au sens du directeur.
- **S1-1 (alerte touchée sans effet)** : le chemin est lu de bout en bout dans le code : service de notification
  (`web/push_worker.js:126-148`), repli de la page (`web/push_client.js:221-228`), moteur Flutter (toute adresse
  changée de l'extérieur arrive comme un « retour » : `onPopState` de `flutter_web_sdk/.../navigation/history.dart`,
  commentaire « May be a result of direct url access while the flutter application is already running »), puis la garde
  des contextes (`lib/core/navigation/retour_ferme_feuille.dart:99-118`). Ce n'est pas reproduit sur un appareil. Pour
  le prouver : un compte de collaborateur dans le bureau ; une absence déclarée sur une de ses classes ou une séance qui
  lui est confiée ; il touche l'alerte.
- **S1-3 (réveil)** : suppose que le téléphone recharge l'application en veille, ce qu'Android et iOS font couramment
  pour une application installée depuis le navigateur. Non reproduit.
- **Inconnu** : quand l'application est installée, un lien de courriel s'ouvre-t-il dans la même fenêtre (alors la garde
  des contextes s'applique comme pour une alerte) ou dans une nouvelle ? Cela dépend du téléphone ; non vérifié.
- **Inconnu** : il reste peut-être des « cours individuels » (séance sans classe) en base. S1-4 n'existe que pour eux ;
  sans appel à Supabase (interdit ici), je ne sais pas s'il en reste. S'il n'en reste aucun, S1-4 est dormant.
- **Inconnu** : après « Assurer ce remplacement », la carte « Rejoindre la salle » de la Journée dépend de la relecture
  en temps réel des séances (`lib/core/fraicheur/veille_fraicheur.dart:126`). Non vérifié.
- **Déjà connu, pas nouveau** : le contexte écrit au téléphone dans l'espace de l'enseignant (STU-3) « attend son ordre »
  (`00-LIRE-D-ABORD.md`, ligne de H5-H6). Je le garde dans la liste (S2-4) pour que la liste soit complète.
- `cahier_en_retard` (« Remplir le cahier ») est déclaré, et ses textes existent (alerte, résumé quotidien :
  `supabase/functions/_shared/courriel/modeles_quotidien.ts:94-97`), mais aucune migration ne pose cette notification
  (`supabase/migrations/20261112000200_push1_notifications_par_role.sql:33`, « type seul, sans émetteur ») : lu dans le
  dépôt, l'enseignant n'est prévenu d'un cahier en retard que par sa Journée. Non vérifié en base.
- Aucun test existant ne rejoue une alerte touchée ni un rechargement : `test/widgets/retour_ferme_feuille_test.dart`
  ne simule que le retour du navigateur et d'Android ; `test/core/contextes_h5_test.dart` ne teste que des fonctions
  pures. Je n'ai lancé aucun test : aucun ne couvre ces chemins.

## L'exemple du directeur : l'enseignant collaborateur change d'espace et revient sans le savoir

### Les quatre façons de revenir, espace par espace

| Où il est | Flèche de l'écran | Geste du bord (iPhone, application installée) | Retour du navigateur ou d'Android | Échap (ordinateur) |
| :--- | :--- | :--- | :--- | :--- |
| Bureau, page d'arrivée (la première de ses missions) | Aucune flèche (`app_router.dart:4645-4647`, `4709`) | Aucun geste dans le bureau | Refusé : rien ne se passe, il reste dans le bureau (`retour_ferme_feuille.dart:106-118`) | Rien |
| Bureau, page plus profonde (un dossier) | Page précédente du bureau (`retour_bureau.dart:24-30`) | Aucun geste dans le bureau | Page précédente ; refusé si elle est dans son espace d'enseignant | Rien (Échap ne ferme que les feuilles et volets, §9) |
| « Mon compte » ou la recherche ouverts depuis le bureau | Première page du bureau, pas la page d'où il vient (`app_router.dart:4001-4016`, ouverture par remplacement `4701`) : S2-6 | Aucun | La page d'où il vient (dans le bureau) | Rien |
| Même page après un réveil ou un rechargement | Aucune flèche ; la barre du bas est celle de l'enseignant, « Profil » allumé : **il est sorti du bureau** (S1-3) | Aucun | Revient à la page du bureau (la garde est oubliée au rechargement) | Rien |
| Bureau ouvert par la cloche depuis son espace (« Un dossier vous est confié ») | **Ne fait rien** (S1-2) | Aucun | **Refusé, rien ne se passe** (S1-2) | Rien |
| Son espace d'enseignant, une page principale (Aujourd'hui, Classes, Messages, Profil) | Racine de l'onglet, puis Aujourd'hui | Comme la flèche (`app_router.dart:4345-4410`) | Page précédente de son espace ; refusé si elle est dans le bureau | Rien |
| Son espace, une page de classe, de séance ou le cahier | Voir S2-1 et S2-9 : la flèche remplace parfois au lieu de reculer | **Aucun geste** sur ces pages (S2-7) | Page précédente ; parfois la page qu'il vient de fermer (S2-1) | Rien |

Ce qui est tenu depuis le lot H5-H6 (#988) : aucun des quatre moyens ne fait passer d'un espace à l'autre. Ce qui ne
l'est pas : un espace change encore par la cloche (S1-2) et par le réveil (S1-3), et une alerte qui devrait changer
d'espace est avalée (S1-1).

### Au téléphone : voit-il dans quel espace il est ? Par quel geste en change-t-il ?

- **Dans le bureau** : oui. « Bureau de la direction » est écrit dans la barre du haut, entre « Menu » et la loupe
  (`lib/core/widgets/admin_shell.dart:2017-2027`).
- **Dans son espace d'enseignant** : non. Rien n'est écrit. La barre du bas reçoit le contexte mais ne l'affiche pas
  (`lib/core/widgets/nav_shell.dart:633-650` : `_CoquilleBarreBasse` sans `contexte`) ; seul indice, les quatre onglets
  de l'enseignant. Sur tablette, la colonne repliée ne l'écrit pas non plus.
- **Changer vers le bureau** : une icône sans mot (deux flèches), en haut à droite des quatre pages principales
  seulement (`lib/features/compte/espaces_compte.dart:505-540`, lue « Espaces » par le lecteur d'écran) ; absente des
  pages de classe, de séance, du cahier. Elle ouvre la feuille « Espaces ». Son propre Compte (onglet « Profil ») n'a
  pas ce choix (`lib/features/profil_enseignant/profil_enseignant_page.dart`, aucun `SelecteurEspaces`).
- **Changer vers son espace** : « Mon compte » en haut à droite, puis la rubrique « Espaces », ligne « Enseignant »
  (`lib/features/compte/compte_page.dart:158-163`). Sur ordinateur, la même chose s'appelle « Mon espace enseignant »
  dans le menu du compte (S3-1).

## 1. Carte des gestes

Abréviations de la colonne retour : F = flèche, G = geste du bord, N = navigateur ou Android, É = Échap. « Remplace » :
l'adresse change sans empiler (`go`) ; « Empile » : la page s'ajoute (`push`).

### 1.1 Coquille de l'enseignant et passage d'un espace à l'autre

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Barre du bas / colonne | « Aujourd'hui », « Classes », « Messages », « Profil » | La racine de l'onglet | Remplace (onglet) | F, G : Aujourd'hui ; N : onglet précédent ; É : rien | L'onglet | - | `lib/core/router/app_router.dart:1739-1960`, `lib/core/widgets/nav_shell.dart:246` |
| En-tête des 4 pages principales | Icône « Espaces » (sans mot) | Feuille « Espaces » | Feuille | F, G, N : ferment la feuille ; É : ferme | Feuille | - | `lib/features/compte/espaces_compte.dart:505-540` |
| Feuille « Espaces » | « Bureau de la direction » | Première page de ses missions | Remplace | F : aucune (racine) ; N : refusé ; G : aucun ; É : rien | Le bureau | - | `espaces_compte.dart:447` ; `lib/core/gestion_eleves/porte_bureau.dart` (`premierePageBureau`) |
| Menu du compte (ordinateur, tablette) | « Bureau de la direction » | Idem | Remplace | Idem | Le bureau | - | `nav_shell.dart` (`PiedComptePanneau`), `app_router.dart:4305-4310` |
| Bureau, menu du compte (ordinateur) | « Mon espace enseignant » | Aujourd'hui | Remplace | N : refusé vers le bureau | Son espace | - | `app_router.dart:4816` |
| Bureau, en-tête (téléphone) | « Mon compte » | `/compte`, dans la coquille du bureau | Remplace | F : première page du bureau (S2-6) ; N : page d'où il vient | Compte | - | `app_router.dart:4701`, `4001-4016` |
| Compte (`/compte`) | « Espaces », ligne « Enseignant » | Aujourd'hui | Remplace | N : refusé vers le bureau | Son espace | - | `compte_page.dart:158-163`, `espaces_compte.dart:447` |
| Partout | Cloche, ligne d'une notification | Sa destination | Empile si `/enseignant/…` ou `/admin/…` ; remplace sinon (`/admin`, `/compte/…`) | Voir S1-2 | Destination | - | `lib/features/notifications/cloche/ouvrir_cloche.dart:28-43` |
| Page « Notifications » | Ligne | Sa destination | Empile si `/admin/…`, remplace sinon | F : Aujourd'hui (`app_router.dart:1786`) | Destination | - | `lib/features/notifications/notifications_page.dart:99-106` |
| Hors de l'application | Alerte du téléphone | Sa destination | Changement d'adresse de l'extérieur | Avalée si elle change d'espace (S1-1) ou si une feuille est ouverte (S2-8) | Rien, ou la destination | - | `web/push_worker.js:126-148`, `web/push_client.js:221-228`, `retour_ferme_feuille.dart:99-118` |

### 1.2 Aujourd'hui (la Journée)

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Carte de la séance | « Rejoindre la salle » | La salle | Remplace (billet, retour = Aujourd'hui) | N : quitte l'écran, l'appel continue | Salle | Élèves : l'enseignant arrive | `lib/features/journee/journee_page.dart:1224-1226`, `2339-2382` |
| Carte de la séance, séance sans classe | « Rejoindre la salle » | **La liste des classes** (S1-4) | Remplace | F : Aujourd'hui | Classes | Élèves : personne n'arrive | `journee_page.dart:1219-1222`, `2345-2347` |
| Carte de la séance | « Préparer la séance » | Fiche de la classe | Empile | « Retour » dans la page : Aujourd'hui ; G : aucun | Fiche | - | `journee_page.dart:1229` |
| Carte de la séance | « Remplir le cahier de transmission » | Cahier | Empile | F : **remplace** par Aujourd'hui (S2-1) | Cahier | Famille : non relu | `journee_page.dart:1211-1216` |
| Carte de la séance | « Voir le cahier de transmission … » | Cahier | Empile | Idem | Cahier | - | `journee_page.dart:1130` |
| Carte de la séance | « Déclarer l'absence de … » | Feuille de confirmation, puis « Déclarer » | Feuille | F, G, N : ferment la feuille | Aujourd'hui, carte marquée | Équipe : « remplacement proposé » (alerte et cloche) | `journee_page.dart:1150-1172`, `lib/features/journee/absence_remplacement_vue.dart:99-130`, `supabase/migrations/20261219200000_h17_remplacant_prevenu.sql:100-128` |
| Bandeau urgent | Touche le bandeau | Remplacements | Empile | F : Aujourd'hui | Remplacements | - | `journee_page.dart:2102` |
| Alertes utiles | Touche l'alerte de remplacement | Remplacements | Empile | F : Aujourd'hui | Remplacements | - | `journee_page.dart:1983` |
| Alertes utiles | « Voir les N autres alertes » | Alertes | Empile | F : Aujourd'hui | Alertes | - | `journee_page.dart:2034` |
| À terminer | « Voir tout » | À terminer | Empile | F : Aujourd'hui | Liste | - | `journee_page.dart:1545` |
| À terminer | Ligne « Séance du … » (point de fin) | Point de séance | Empile | F : `pop` (pas un recul du navigateur, S2-1) | Point | - | `journee_page.dart:1881` |
| À terminer | Ligne de cahier en retard | Cahier | Empile | F : **Aujourd'hui, pas la liste** (S2-2) | Cahier | - | `journee_page.dart:1917` |
| Remplacements confirmés | « Voir tout : les N remplacements confirmés » | Remplacements | Empile | F : Aujourd'hui | Liste | - | `journee_page.dart:642`, `653` |
| Revenus | « Voir vos revenus estimés du mois » | Revenus (`?depuis=journee`) | Empile | F : Aujourd'hui ; **onglet « Profil » allumé** (S3-2) | Revenus | - | `lib/features/revenus_enseignant/entree_revenus.dart:60`, `app_router.dart:1947-1950` |
| Séance annulée | « Voir la classe … » | Fiche de la classe (sans classe : liste des classes) | Empile (sans classe : remplace) | F : Aujourd'hui | Fiche | - | `journee_page.dart:2198-2214` |
| Carte de bienvenue de l'équipe | Touche la carte | Bienvenue | Empile | F : Aujourd'hui | Bienvenue | - | `lib/features/bienvenue_enseignant/carte_bienvenue_equipe.dart:114` |

### 1.3 Remplacement

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Remplacements | « Assurer ce remplacement » | Reste sur place ; le bouton attend le serveur | - | - | Même page : « C'est confirmé : vous assurez cette séance… », avec seulement « Voir la classe » (S2-3) | Équipe : « remplacement pris » ; titulaire et famille : non relu | `lib/features/remplacements/remplacements_page.dart:164-208` ; `h17_remplacant_prevenu.sql:110-147` |
| Carte « Remplacement » confirmée | « Voir la classe » | Fiche de la classe | Empile | « Retour » dans la page | Fiche | - | `absence_remplacement_vue.dart:334-363` |
| Remplacements | Flèche | Aujourd'hui | Recul | F, G : Aujourd'hui ; N : page précédente | - | - | `remplacements_page.dart:210`, `243` |
| (aucun appelant) | Feuille « Assurer ce remplacement ? » | - | - | - | - | - | `absence_remplacement_vue.dart:132` : défini, jamais appelé (S2-3) |

### 1.4 Classes, fiche de la classe, salle, cahier, point de séance

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Classes | Ligne d'une classe | Fiche de la classe | Empile | « Retour » : Classes | Fiche | - | `lib/features/enseignant_classes/mes_classes_page.dart:265` |
| Classes | « Rejoindre la salle » | Salle | Remplace | N : quitte l'écran | Salle | Élèves | `mes_classes_page.dart:1171-1182` |
| Classes | « Me présenter aux familles » | Me présenter | Empile | F : Classes | Page | Familles : le message, une fois envoyé | `lib/features/attente_classe/entree_presentation_classes.dart:75`, `me_presenter_page.dart:175` |
| Fiche de la classe | « Retour » (bouton dans la page, pas de flèche d'en-tête) | Page précédente ; sinon **Aujourd'hui** | Recul | G : aucun (S2-7) ; après un rechargement : Aujourd'hui, pas Classes (S2-9) | - | - | `lib/features/fiche_groupe/fiche_groupe_page.dart:128-160` |
| Fiche de la classe | Revue de la classe | Revue | Empile | « Retour » dans la page | Revue | - | `fiche_groupe_page.dart:329` |
| Fiche de la classe | « Rejoindre la salle » | Salle | Remplace | N : quitte l'écran | Salle | Élèves | `fiche_groupe_page.dart:708` |
| Salle | « Quitter » | La page d'où il est entré ; sinon la fiche de la classe | Remplace | - | Page d'origine | Élèves : l'enseignant sort ; plus de `salle.sorties.delai_secondes` relance le remplacement | `lib/features/salle/salle_page.dart:2041-2053` |
| Salle, fin de séance | Fin | Cahier ou point de séance, avec `?retour=` | Remplace | - | Cahier | - | `salle_page.dart:2010-2034` |
| Partout, salle quittée en cours d'appel | Barre « Séance toujours en direct » | Salle | Remplace (retour = page courante) | - | Salle | - | `lib/features/salle_seance/barre_seance_en_direct.dart:216` |
| Cahier | « Retourner dans la salle » | Salle | Remplace | - | Salle | - | `lib/features/cahier/cahier_page.dart:143-152` |
| Cahier | Flèche, « Envoyer » puis sortie | `?retour=` sinon Aujourd'hui | **Remplace** (S2-1) | N : rouvre le cahier fermé | Aujourd'hui | Famille : non relu | `cahier_page.dart:614-617`, `319-405` |
| Point de séance | Flèche | `?retour=` (remplace), sinon `pop`, sinon Aujourd'hui | Remplace ou retire | N : peut rouvrir le point (S2-1) | - | - | `lib/features/point_seance/point_seance_page.dart:56-70` |

### 1.5 Profil (le Compte de l'enseignant), revenus, absences, disponibilités, messages

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Profil | Revenus, identité, présentation aux familles, disponibilités, heures de prière, absences, contrats, informations, sécurité | La sous-page | Empile | F, G : Profil (`profil_enseignant_page.dart:545`) | Sous-page | - | `lib/features/profil_enseignant/profil_enseignant_page.dart:161-468` |
| Profil | Double vérification, mes données | `/compte/securite`, `/compte/mes-donnees` | Empile | F : page précédente ; G : aucun (coquille secondaire) | Page | - | `profil_enseignant_page.dart:399`, `408` |
| Profil | « Le guide de l'enseignant » | Guide | Empile | F : Profil | Guide | - | `profil_enseignant_page.dart:421` |
| Profil, fuseau | Ville | `/ville` | Empile | F : Profil | Ville | - | `profil_enseignant_page.dart:803` |
| Revenus | Ligne « Séance du … » | Point de séance | Empile | F : Revenus (`pop`) | Point | - | `lib/features/revenus_enseignant/revenus_enseignant_page.dart:405` |
| Absences (période) | Feuille « Prévenir » | Feuille | Feuille | F : Profil | Page | Direction : non relu | `lib/features/absences_periode/absences_periode_page.dart:82` |
| Disponibilités | « Choisir ma ville » | `/ville` | Empile | F : Profil | Ville | - | `lib/features/creneaux/creneaux_page.dart:56`, `plages_disponibilite.dart:215` |
| Messages | Ouvrir une conversation | La conversation | **Remplace** (S2-1) | F : la liste ou la page d'origine, par remplacement | Conversation | L'autre personne | `lib/features/com_messages/messages_page.dart:138-156` |
| Bienvenue (enseignant accepté) | « Aller à ma journée » | Aujourd'hui | Remplace | - | Aujourd'hui | - | `lib/features/bienvenue_enseignant/bienvenue_page.dart:348-358` |
| Bienvenue | Lignes « Reste à régler » | Paiements reçus (empile) ; langues, fuseau → Profil, disponibilités (**remplace**, S2-10) | Mixte | La liste est perdue | Profil | - | `lib/features/bienvenue_enseignant/reste_a_configurer.dart:108-123` |

### 1.6 Bureau de la direction (l'enseignant collaborateur)

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Bureau | Rubriques de ses missions (colonne, menu) | Rubrique | Remplace | F : racine sans flèche ; N : page précédente du bureau, jamais hors du bureau ; G : aucun ; É : rien | Rubrique | - | `app_router.dart:4541-4853` |
| Bureau | (pas de cloche, pas de messages) | - | - | - | - | Ses alertes d'enseignant n'arrivent que par le téléphone, avalées (S1-1) | `app_router.dart:4598-4608`, `4720-4770` |
| Bureau | Pages de l'enseignant ouvertes dans le bureau (cahier, point, après la salle) | Coquille du bureau, « Bureau de la direction » écrit (S3-5) | - | - | - | - | `app_router.dart:3994-4017`, `salle_page.dart:2010-2034` |

### 1.7 Candidat enseignant

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (F, G, N, É) mène à | Après l'action, on atterrit sur | Ce que voit l'autre rôle concerné | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Dossier (`/attente`) | Étape suivante | L'étape | Remplace | F : Dossier, **par remplacement** (S2-1) | Étape | - | `lib/features/dossier/attente_page.dart:288` |
| Dossier | « Relire ma candidature » | Candidature | Remplace | F : Dossier, par remplacement | - | - | `attente_page.dart:306`, `lib/features/candidature/candidature_page.dart:402-407` |
| Dossier | Tuiles talents, partage, entretien | La page | Remplace | F : Dossier, par remplacement ; N : rouvre la page quittée | Page | - | `lib/features/talents/tuile_talents.dart:68`, `lib/features/partage_offre/tuile_partage.dart:72`, `lib/features/candidature/carte_entretien_proche.dart:167`, `portail_candidature.dart:325` |
| Dossier | « À accepter », « Lire et accepter nos conditions » | Nos conditions | Empile | F : Dossier, par remplacement | Conditions | - | `portail_candidature.dart:430`, `recapitulatif_etape.dart:511`, `lib/features/dossier/accords_page.dart:229`, `512` |
| Nos conditions | Accepter | Pièce d'identité, sinon Dossier | Remplace | N : rouvre les conditions acceptées | Pièce | - | `accords_page.dart:803` |
| Pièce d'identité | « Envoyer » | Dossier | Remplace | N : **rouvre le formulaire de la pièce déjà envoyée** (S2-1) | Dossier | Direction : « Vérifier la pièce » | `lib/features/dossier/depot_piece_page.dart:118`, `153` |
| Entretien | « Rejoindre » | Salle de l'entretien | Remplace | - | Salle | Direction, dans la salle | `lib/features/candidature/entretien_candidat_page.dart:129`, `carte_entretien_proche.dart:82` |
| Talents, partage, signature, lecture | Flèche, « Retour à mon dossier » | Dossier | Remplace | N : rouvre la page | Dossier | - | `talents_page.dart:81`, `225`, `273` ; `partage_offre_page.dart:98`, `605` ; `signature_contrat_page.dart:219`, `385` ; `dossier/signature_page.dart:271`, `297` ; `lecture_page.dart:42` |
| Toutes les pages | Cloche (panneau ou feuille, pas de page entière) | Destination | Voir §3 | - | - | - | `lib/features/candidature/accueil_candidat.dart:292-299` |

## 2. Défauts

### S1 : graves

**S1-1. L'alerte du téléphone touchée par l'enseignant collaborateur ne change pas d'espace : elle est avalée.**
- Scénario : il travaille dans le bureau, l'application ouverte. Son téléphone affiche « La séance vous est confiée :
  entrez dans la salle maintenant » (ou « Un remplacement est proposé »). Il touche l'alerte : l'application revient
  devant, l'adresse change de l'extérieur, la garde des contextes la prend pour un retour en arrière vers un autre
  espace et la refuse. Il reste sur la page du bureau, sans message. Le bureau n'a pas de cloche
  (`app_router.dart:4598-4608`) : il ne voit l'alerte nulle part. Même chose dans l'autre sens (dans son espace,
  l'alerte « Un dossier vous est confié » vers le bureau).
- Loi violée : ENS-3 (« J'accepte » puis dans la salle en 60 s ; la séance confiée par le serveur ne trouve pas son
  remplaçant) ; CONTRAT-COMPORTEMENT (une notification informe et mène à son objet) ; CONTRAT-NAVIGATION §4 (la garde
  est faite pour le retour, elle bloque un aller).
- Fichiers : `lib/core/navigation/retour_ferme_feuille.dart:99-118` ; `web/push_worker.js:126-148` ;
  `web/push_client.js:221-228`.
- Correction proposée : l'alerte touchée parvient à l'application comme un message « ouvrir » (et non comme un
  changement d'adresse), que l'application traite par le même passage que le sélecteur d'espace, en écrivant l'espace
  rejoint en haut de l'écran ; la garde ne juge plus que les vrais retours.
- Zone : `web/`, `lib/core/navigation/`, `lib/core/push/`.

**S1-2. La cloche fait passer de l'espace de l'enseignant au bureau, puis le retour ne fait rien.**
- Scénario : dans son espace d'enseignant, il ouvre la cloche et touche « Un dossier vous est confié »
  (`dossier_attribue`, destination `/admin/familles/<foyer>`). La page s'empile dans la coquille du bureau ; le contexte
  bascule en « Bureau de la direction » sans qu'il l'ait choisi. Il touche la flèche : elle recule dans l'historique du
  navigateur, la garde refuse le retour vers son espace, rien ne se passe ; le retour d'Android pareil. Seule sortie :
  le menu du compte ou « Mon compte », puis « Espaces ». Même chose depuis la page « Notifications ».
- Loi violée : STU-3 (« on en change par un seul sélecteur ») ; E8 (« jamais par accident ») ; CONTRAT-NAVIGATION §4
  (le retour retire la page empilée) ; impasse (retour qui ne fait rien).
- Fichiers : `lib/features/notifications/cloche/ouvrir_cloche.dart:28-43` ;
  `lib/features/notifications/notifications_page.dart:99-106` ; `lib/core/router/retour_bureau.dart:24-30` ;
  `retour_ferme_feuille.dart:106-118` ; destination posée par
  `supabase/migrations/20261210117000_ge_equipe_dossiers.sql:110-111`.
- Correction proposée : une notification dont la page est dans l'autre espace passe par le sélecteur (remplace, écrit
  « Vous êtes dans le bureau de la direction »), jamais par un empilement.
- Zone : `lib/features/notifications/`.

**S1-3. Un réveil ou un rechargement ramène dans l'espace de l'enseignant sans le dire (l'exemple du directeur).**
- Scénario : dans le bureau, il ouvre « Mon compte » (ou la recherche, ou la Bibliothèque). Le téléphone met
  l'application en veille et la recharge à son retour. L'espace ouvert n'est gardé qu'en mémoire : il revient à
  l'espace principal. La page se rouvre dans la coquille de l'enseignant (barre du bas de l'enseignant, onglet
  « Profil » allumé, rien d'écrit au téléphone). Le moindre onglet le laisse dans son espace d'enseignant.
- Loi violée : STU-3 (« le contexte est toujours écrit ; le retour n'en sort jamais ») ; E8 ; CONTRAT-NAVIGATION §5
  (« recharger la page rend le même écran »).
- Fichiers : `lib/features/compte/espaces_compte.dart:261-268` (mémoire seule), `218-228` (espace actif) ;
  `app_router.dart:3994-4017` (coquille choisie par l'espace actif).
- Correction proposée : l'espace ouvert est porté par l'adresse des pages communes ouvertes depuis le bureau (ou gardé
  dans la session du navigateur), pour qu'un rechargement rende la même coquille.
- Zone : `lib/features/compte/`, `lib/core/router/`.

**S1-4. « Rejoindre la salle » mène à la liste des classes quand la séance n'a pas de classe.**
- Scénario : une séance sans classe (cours individuel de l'ancien modèle). L'enseignant touche « Rejoindre la salle »
  sur sa Journée : il arrive sur « Classes », par remplacement, et n'entre pas en salle. Même chose pour « Voir la
  classe » d'une séance annulée. Dormant s'il ne reste aucun cours individuel en base (§0).
- Loi violée : un bouton mène à l'écran de son verbe (CONTRAT-COMPORTEMENT, cinq questions) ; CTA-FIN-1.
- Fichiers : `journee_page.dart:1219-1222`, `2204-2208`, `2345-2347`.
- Correction proposée : la salle s'ouvre par la séance elle-même (le billet ne demande pas de classe), et le bouton
  n'est pas rendu si la séance ne peut pas être rejointe.
- Zone : `lib/features/journee/`.

### S2 : moyens

| N° | Scénario | Loi violée | Fichier:ligne | Correction proposée (une phrase) | Zone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S2-1 | La flèche ramène « par remplacement » au lieu de reculer : ensuite le retour d'Android ou du navigateur rouvre la page qu'on vient de fermer (le cahier envoyé, la pièce d'identité envoyée, l'étape du dossier quittée, la conversation fermée). | §4 « ce qu'on vient de fermer ne se rouvre jamais par un geste de retour » | `cahier_page.dart:614-617` ; `point_seance_page.dart:56-70` ; `messages_page.dart:138-156` ; candidat : `depot_piece_page.dart:118`, `153`, `accords_page.dart:229`, `512`, `803`, `candidature_page.dart:70`, `207`, `402`, `407`, `talents_page.dart:81`, `225`, `273`, `partage_offre_page.dart:98`, `605`, `signature_contrat_page.dart:219`, `385`, `dossier/signature_page.dart:271`, `297`, `lecture_page.dart:42`, `majorite_etape.dart:237`, `nom_latin_etape.dart:178`, `cadre_religieux_page.dart:201` | Chaque flèche passe par le retour commun (recul de l'historique quand il y a une page dessous, parent logique sinon), et les tuiles du dossier empilent. | `lib/features/cahier/`, `point_seance/`, `com_messages/`, `candidature/`, `dossier/`, `talents/`, `partage_offre/`, `recrutement/` |
| S2-2 | Cahier ouvert depuis la liste « À terminer » : la flèche ramène à Aujourd'hui, pas à la liste. | §4 (page précédente, même position) | `journee_page.dart:1917` ; `cahier_page.dart:614-617` | Même correction que S2-1. | `lib/features/cahier/` |
| S2-3 | Après « Assurer ce remplacement », la carte confirmée ne propose que « Voir la classe » ; pour entrer, il faut revenir à Aujourd'hui puis « Rejoindre la salle » (si la carte s'est relue). Une seconde feuille de confirmation existe sans être appelée. | ENS-3 (« J'accepte » puis dans la salle en 60 s) ; deux chemins pour la même chose | `remplacements_page.dart:164-208` ; `absence_remplacement_vue.dart:132`, `334-363` | Quand la séance acceptée est ouverte ou commence bientôt, la carte confirmée porte « Rejoindre la salle » ; la feuille non appelée est supprimée. | `lib/features/remplacements/`, `lib/features/journee/` |
| S2-4 | Au téléphone, dans son espace d'enseignant, rien n'écrit l'espace (déjà connu, attend l'ordre du directeur). | STU-3 | `nav_shell.dart:633-650` | La barre du haut de l'enseignant écrit l'espace, comme le bureau. | `lib/core/widgets/` |
| S2-5 | Trois façons différentes de changer d'espace selon le sens et l'appareil (icône sans mot sur 4 pages, menu du compte, « Mon compte » puis « Espaces ») ; le Compte de l'enseignant (« Profil ») n'a pas le sélecteur. | STU-3 (« un seul sélecteur ») | `espaces_compte.dart:505-562` ; `profil_enseignant_page.dart` ; `compte_page.dart:158-163` | Le même sélecteur, au même endroit (le cercle du compte), dans les deux espaces et sur toutes les pages. | `lib/features/compte/`, `lib/features/profil_enseignant/` |
| S2-6 | Dans le bureau, « Mon compte » remplace la page : sa flèche ramène à la première page du bureau, pas au dossier qu'il regardait ; le retour du navigateur, lui, y ramène. Deux retours différents. | §4 (flèche et retour font la même chose) ; §5 (empiler ce qui descend) | `app_router.dart:4701`, `4001-4016` | « Mon compte » s'empile. | `lib/core/router/` |
| S2-7 | Pas de geste du bord dans le bureau, ni sur les pages de l'enseignant hors des quatre onglets (fiche et revue de classe, annonce, cahier, point de séance, Compte, Bibliothèque, recherche) ; sur iPhone, l'application installée n'a pas d'autre retour que la flèche. | §4 (« le glissement depuis le bord et la flèche font exactement la même chose ») | `app_router.dart:4345-4410` (seule coquille avec le geste) ; `3920-4139`, `4541-4853` (sans) | Le geste du bord est posé une fois pour toutes les coquilles. | `lib/core/router/` |
| S2-8 | Une feuille est ouverte (n'importe quel rôle) quand on touche une alerte du téléphone : la feuille se ferme, l'alerte n'ouvre rien. | CONTRAT-COMPORTEMENT (la notification mène à son objet) | `retour_ferme_feuille.dart:102` | Même correction que S1-1 : l'alerte n'est plus un changement d'adresse. | `web/`, `lib/core/navigation/` |
| S2-9 | Fiche de la classe : son seul retour est un bouton « Retour » dans la page (pas la flèche d'en-tête) ; après un rechargement, ou en sortant de la salle, il mène à Aujourd'hui alors que la page appartient à « Classes ». | §4 (parent logique) ; §6 | `fiche_groupe_page.dart:128-160` ; `salle_page.dart:2041-2053` | La fiche prend la flèche d'en-tête, avec « Classes » pour parent. | `lib/features/fiche_groupe/` |
| S2-10 | Bienvenue de l'enseignant accepté : « Reste à régler » empile une ligne, remplace les autres ; après avoir réglé ses langues, il ne retrouve plus la liste. | §5 (empiler ce qui descend) | `reste_a_configurer.dart:108-123` | Toutes les lignes empilent. | `lib/features/bienvenue_enseignant/` |
| S2-11 | La notification « Vos missions ont changé » (`capacites_changees`, destination `/admin`) fait passer dans le bureau par remplacement, sans le sélecteur. | STU-3 | `ouvrir_cloche.dart:41-42` ; `supabase/migrations/20261210116000_ge_equipe_capacites.sql:496-499`, `593-594` | Même correction que S1-2. | `lib/features/notifications/` |

### S3 : cohérence

| N° | Scénario | Loi violée | Fichier:ligne | Correction proposée | Zone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S3-1 | Le même espace s'appelle « Mon espace enseignant » (menu du compte), « Enseignant » (sélecteur, Compte) ; le compte s'appelle « Mon compte » ou « Profil ». | `mots-rewayah` (un mot par chose) | `lib/core/gestion_eleves/porte_bureau.dart` (`entreeMonEspace`) ; `espaces_compte.dart:393-399` | Un seul nom par espace, partout. | `lib/features/compte/`, `assets/i18n/` |
| S3-2 | Revenus ouverts depuis Aujourd'hui : l'onglet « Profil » s'allume. | §3 (l'onglet allumé est celui d'où l'on vient) | `entree_revenus.dart:60` | L'onglet de la page d'origine reste allumé. | `lib/core/router/` |
| S3-3 | Candidat : « Candidature refusée », « Candidature en pause » et l'essai d'alerte portent `/attente` côté serveur, mais l'application efface cette destination : la ligne de la cloche ne mène nulle part (l'alerte du téléphone, elle, ouvre le dossier). | CONTRAT-COMPORTEMENT (une même vérité partout) | `lib/core/capacites/notifications_supabase.dart:155-209`, `638-643` ; `supabase/migrations/20261218200100_h4bis_refus_pause_canaux.sql:129-133`, `190-192` ; `20261218800100_h14_push_candidats_moments.sql:370` | Ajouter `/attente` à la liste admise par l'application. | `lib/core/capacites/` |
| S3-4 | Un retour refusé par la garde ne dit rien : on appuie, rien ne bouge (et l'historique recule d'un cran à chaque appui). | §8 (états visibles), règle 9 (tout geste se voit) | `retour_ferme_feuille.dart:117` | Un avis bref en haut : « Vous êtes dans le bureau de la direction ; pour changer, touchez votre compte ». | `lib/core/navigation/` |
| S3-5 | Le cahier ou le point de séance ouverts après la salle, quand il était dans le bureau, s'affichent sous « Bureau de la direction ». | STU-3 (le contexte écrit est le vrai) | `app_router.dart:3994-4017` ; `salle_page.dart:2010-2034` ; `barre_seance_en_direct.dart:216` | Une page de l'enseignant prend toujours la coquille de l'enseignant. | `lib/core/router/` |
| S3-6 | Une notification vers `/enseignant/journee` (bienvenue de l'équipe, séance confiée, annonce) touchée depuis Aujourd'hui empile Aujourd'hui sur elle-même. | §5 | `ouvrir_cloche.dart:32-40` | Une destination égale à la page courante ne s'empile pas. | `lib/features/notifications/` |
| S3-7 | L'alerte « Rejoindre la salle » (`remplacement_avertissement`) ouvre la Journée, pas la salle. | Un bouton mène à l'écran de son verbe | `notifications_page.dart:318` ; `supabase/migrations/20261102500000_remplacement_auto.sql:676`, `20261217200000_h2_presence_reelle.sql:559` | Libellé « Voir ma journée », ou destination vers la séance. | `lib/features/notifications/` |

## 3. Notifications et courriels du périmètre

Règle de l'application : la cloche n'ouvre une destination que si elle figure dans sa liste
(`notifications_supabase.dart:155-262`) ; l'alerte du téléphone ouvre toujours `/#<destination>` (`push_worker.js:92-101`),
puis passe par la garde des contextes (S1-1). Un courriel ouvre `https://app…/#<destination>` (`supabase/functions/
_shared/courriel/outils.ts:79-83`), une page neuve ; sans session, la connexion garde la destination
(`lib/core/router/redirection.dart:146-156`).

| Événement | Destinataire | Destination posée | Ce qui s'ouvre | Juste ? |
| :--- | :--- | :--- | :--- | :--- |
| `remplacement_propose`, `remplacement_pre_alerte` (« Prendre la séance ») | Équipe éligible | `/enseignant/journee/remplacements` | Remplacements, empilé | Oui dans son espace ; **avalé dans le bureau** (S1-1) |
| `remplacement_pris` (équipe) | Équipe | `/enseignant/journee/remplacements` | Remplacements | Idem |
| `remplacement_pris`, portée `remplacant` / `remplacant_maintenant` (« entrez dans la salle maintenant ») | Le remplaçant | `/enseignant/journee` | Aujourd'hui, puis « Rejoindre la salle » | Un toucher de plus ; **avalé dans le bureau** (S1-1) |
| `remplacement_avertissement` (« Rejoindre la salle ») | Titulaire sorti | `/enseignant/journee` | Aujourd'hui | Libellé faux (S3-7) |
| `paie_*` (H13 : paie décidée, contestation) | Enseignant | `/enseignant/revenus` | Revenus | Oui ; avalé dans le bureau |
| `versement_coordonnees_validees`, `…_a_valider` | Enseignant | `/compte/paiements-recus` | Paiements reçus, par remplacement (pas empilé) | Oui, sauf le retour (la page d'origine est perdue) |
| `bienvenue_equipe`, annonces, essai d'alerte | Enseignant | `/enseignant/journee` | Aujourd'hui | Oui (S3-6 si déjà sur Aujourd'hui) |
| `dossier_attribue` | Collaborateur responsable | `/admin/familles/<foyer>` | Dossier, empilé dans le bureau depuis son espace | **Non** (S1-2) |
| `capacites_changees` | Collaborateur | `/admin` | Le bureau, par remplacement | Change d'espace sans sélecteur (S2-11) |
| `cahier_en_retard` (« Remplir le cahier ») | Enseignant | - | - | **Aucun envoi trouvé dans le dépôt** (§0) |
| `entretien_reserve`, `entretien_rappel`, `entretien_a_replanifier`, `entretien_tenu` | Candidat | `/attente/entretien` | Entretien | Oui |
| `candidature_refusee`, `candidature_en_pause`, essai d'alerte du candidat | Candidat | `/attente` | Alerte : le dossier ; cloche : rien | S3-3 |

Courriels relus (`supabase/functions/_shared/courriel/modeles_fr.ts` et ses langues) : liens vers `/attente`,
`/attente/entretien`, `/enseignant/journee`, `/enseignant/classes`, `/enseignant/journee/remplacements` (repli sans
alerte, H15), `/compte/paiements-recus`, `/lire/guide-enseignant`, `/connexion?mode=creer`. Tous mènent à une page qui
existe et que le destinataire peut ouvrir (le candidat en attente peut lire le guide :
`redirection.dart:207-222`). Inconnu : si l'application installée ouvre ces liens dans sa fenêtre déjà ouverte, la garde
des contextes s'applique comme pour S1-1 (§0).

## Annexe : méthode et chiffres

- Gestes relevés par l'outil commun : 190 pour l'enseignant, 99 pour le candidat (289) ; relus à la main : les
  coquilles (enseignant, secondaire, bureau), la garde des contextes, le retour commun, la cloche, la page des
  notifications, l'alerte du téléphone, et chaque geste des tableaux §1.
- Défauts : S1 = 4, S2 = 11, S3 = 7.
- Rien n'a été écrit en production ; aucun appel à Supabase ; aucun fichier de `lib/` ni de `supabase/` modifié.
