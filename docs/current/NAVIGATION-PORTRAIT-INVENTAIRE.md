# Navigation en portrait : inventaire (PORTRAIT-LIENS, 30/11/2026)

Ordre du directeur (29/11/2026) : « pourquoi dans tout le système, à chaque fois, il y a des liens qui disparaissent en mode vertical, pas que les opérations ».

## Ce qui est faux, non prouvé ou bloqué

- **Non prouvé** : je n'ai pas reproduit « tous les liens d'Opérations disparaissent » sur les pages d'Opérations elles-mêmes. En démonstration, à 390 en portrait, chacune des sept pages d'Opérations montre un menu de pages qui les contient toutes. Ce que le directeur voit s'explique par deux faits prouvés ci-dessous : le menu est **replié** (une seule page visible sur sept, règle ONGLETS-1), et deux pages du domaine ne portaient **pas** la liste du domaine.
- **Bloqué / hors de cette PR** : seule la coquille de la direction (`AdminShell`) est corrigée. Les autres coquilles sont auditées par lecture, pas par un test de rendu par rôle (voir plus bas).
- **Décision à demander au directeur** : en portrait, sept pages dans un menu replié, c'est la règle ONGLETS-1 (5 sections et plus : menu déroulant). Si « tous les liens visibles » est attendu, c'est une autre règle (par exemple une page d'entrée de domaine qui liste les pages), à trancher ; je ne l'ai pas changée.

## Cause de fond (prouvée)

Au téléphone (`ChromeNavigation.barreBasse`), `AdminShell` ne pose ni panneau ni rail : la navigation de second niveau n'existe que dans le panneau, au-delà de 600 de large. Chaque page devait donc **poser elle-même** une sous-navigation (`SousNavigationDomaine`), avec **sa propre liste recopiée**. Toute page dont la liste diverge de la table du panneau (`sousLiensAdmin()`) ou qui n'en pose pas perd des liens en portrait, et les retrouve en paysage (844 de large : rail et panneau).

Preuve : le test `test/router/sous_navigation_chaque_page_test.dart`, lancé sur le code d'avant la correction (`4d0a5b5cf3`), tombait sur :

| Page, 390 portrait | Lien absent |
| :--- | :--- |
| `/admin/operations/groupes` (Classes) | « Séances reportées » (la page lisait `pagesOperations()`, qui retire toute adresse à requête) |
| `/admin/operations/communications` (Opérations) | **toutes** les pages d'Opérations (la page ne montrait que Annonces et Messages) |

(Les cas Finance et Configuration qui tombaient aussi dans la première passe venaient de mon harnais, interrupteurs de Finance fermés en démonstration : pas comptés.)

Lot qui a introduit la régression : la pose page par page date de NAV-SOUS-LIENS (14/11/2026) ; V1-MENAGE (#753) a ajouté `SousNavigationDuDomaine` sur cinq pages seulement et son test ne mesurait que la **page d'entrée** de chaque domaine.

## Correction (direction)

- `lib/core/admin/sous_liens_coquille.dart` : `SousNavigationCoquille`, posé par `AdminShell` au téléphone, porte la table du panneau (mêmes interrupteurs) et l'adresse courante ; `domaineDe` rend les pages du domaine (ou des deux domaines qu'une page réunit).
- `lib/core/widgets/sous_navigation_domaine.dart` : sous cette coquille, la liste de la coquille remplace la liste recopiée par la page. Une seule source. À 1440, rien ne change (le panneau couvre, la page ne répète pas).
- `lib/features/com_annonces/administration_communications_page.dart` : au téléphone, les pages d'Opérations au-dessus de ses fonctions Annonces / Messages.
- **Non fait** : retirer les poses manuelles dans une quarantaine de pages (elles passent maintenant leurs onglets pour rien). Ce n'est pas faisable sans les sortir de `PageShell.entete` (la sous-navigation défile avec la page) ; lot suivant à décider.

## Table par coquille (premier niveau)

| Coquille | Rôles | Destinations à 1440 / 844 x 390 / 390 portrait | Verdict |
| :--- | :--- | :--- | :--- |
| `NavShell` (`nav_shell.dart:144`) | élève, élève adulte, tuteur, enseignant, contrôleur, comptable | une seule liste (4 au plus) pour barre basse, rail et barre latérale : identique à toutes les largeurs. Seul le Mode Accessibilité retire les destinations `essentielle: false` (aucune aujourd'hui) | voulu, par construction ; non testé au rendu dans cette PR |
| `AdminShell` direction | admin | à 1440 et 844 : panneau ou rail avec les sous-liens ; 390 : tiroir des domaines, sous-liens par la page | **corrigé** |
| `AdminShell` bureau restreint, associé | collaborateur invité, associé | table filtrée par capacités (`sousLiensDuBureau`, `sousLiensDeLAssocie`) et `PagesOuvertesCoquille` | la coquille de téléphone lit maintenant la même table filtrée ; **non testé par rôle** |
| Candidat | candidat enseignant | parcours à écrans propres, sans coquille de domaine | non audité |
| Comptable, second niveau | comptable | onglets dans la page (`SousNavigationDomaine.depuis`), toutes largeurs, sans panneau | voulu |

## Endroits où quelque chose n'existe qu'au-delà d'une largeur

Relevé par lecture des `if (bureau)` des pages de la direction. Il y a 154 usages de `Gabarit.*` dans `lib/` ; **seuls ces huit ont été lus**, le reste n'est pas audité.

| Fichier:ligne | Ce qui dépend de la largeur | Verdict |
| :--- | :--- | :--- |
| `admin_eleves/eleves_page.dart:428` | menus de filtres sur la ligne du titre au bureau | voulu : au téléphone ils sont dans `_commandes` |
| `admin_groupes/groupes_page.dart:407` | bascule des filtres et « Nouvelle classe » dans le titre au bureau | voulu : au téléphone, recherche et filtres en tête, « Nouvelle classe » flottant (ligne 499) |
| `admin_groupes/groupes_page.dart:365`, `admin_regroupements/regroupements_page.dart:364` | recherche et filtres visibles au téléphone, derrière une bascule au bureau | voulu |
| `admin_inscriptions/inscriptions_page.dart:379, 620` | recherche et filtres en panneau, colonne « Responsable » au bureau | voulu pour les filtres ; la colonne n'a pas d'équivalent en carte : **à vérifier** |
| `admin_comptes/comptes_page.dart:660` | vues sur une rangée au bureau | non vérifié côté téléphone |
| `com_annonces/administration_communications_page.dart:270` | deux colonnes au bureau | voulu |
| Sous-navigation de Configuration à 1440 | garde son menu, le panneau ne porte pas la politique KYC (`app_router.dart`, NAV-SOUS-LIENS) | voulu, écarté du test à 1440 |

## Test

`test/router/sous_navigation_chaque_page_test.dart` : pour chaque domaine de `sousLiensAdmin()` et chaque page, à 390 portrait un menu de pages porte toutes les pages du domaine ; à 1440 aucun menu ne répète les pages du panneau. Il tombait avant la correction (tableau ci-dessus).

## Mise à jour du 30/11/2026 (arbitrage du pilote)

- **Tiroir Menu du téléphone** : `AdminShell` passe la même table que le panneau au tiroir (`admin_shell.dart`, branche `barreBasse`). D'un toucher sur Menu : les pages du domaine ouvert, comme à l'ordinateur. Test : `test/router/sous_navigation_chaque_page_test.dart` (« le tiroir Menu ... »), qui échoue si on retire ces trois paramètres.
- **Communications** : les pages d'Opérations passent dans le contenu, sous la rangée du retour et d'Annonces / Messages, qu'elles ne décalent plus (capture `apres/operations-communications_390.png`).
- **Autres rôles, tests de rendu** : `test/widgets/nav_shell_roles_portrait_test.dart` (élève, élève adulte, tuteur, enseignant, contrôleur, comptable : chaque destination atteignable à 390, 844 x 390 et 1440, 18 cas) et `test/widgets/admin_shell_tables_portrait_test.dart` (direction, associé, bureau restreint complet et à capacité d'équipe seule : le tiroir à 390 et le panneau à 1440 montrent les mêmes pages, 46 cas). **Le candidat n'est pas couvert** : je n'ai pas trouvé de coquille de domaine à tester pour lui, et je ne l'ai pas audité.
- Une capture par rôle à 390 : `docs/current/captures/E2E/PORTRAIT-LIENS/apres/role-*_390.png` et `tiroir-*_390.png`.
- **`verifier_revue` rejoué sur `main`** (`4d0a5b5cf3`, `lib/` de `main` dans ce même arbre) : 1358 violations, sortie 1, identique à la branche (1337 `libelle-sans-source`, 16 `affirmation-reseau`, 5 autres). Pas une régression de cette PR.

## Poses manuelles de la sous-navigation (liste exacte pour un lot suivant)

Elles ne sont **pas retirées** dans cette PR : les retirer suppose de sortir la sous-navigation de `PageShell.entete` (elle défile avec la page) et de réécrire une cinquantaine de pages. Mais aucune ne peut plus montrer une liste qui diverge de la table au téléphone : sous la coquille, la table remplace la liste de la page quand une de ses adresses est une page du domaine ; les communications gardent en plus leurs trois fonctions propres.

| Fichier:ligne | Pose |
| :--- | :--- |
| `features/admin_pedagogie_bibliotheque/attribution/attribution_page.dart:55` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_bibliotheque/publication/publication_page.dart:66` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_bibliotheque/import/import_page.dart:78` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_bibliotheque/catalogue/catalogue_page.dart:72` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_bibliotheque/fiche/fiche_page.dart:83` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_configuration_politique_kyc/politique_revue_kyc_page.dart:117` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_programmes/programmes_page.dart:70` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_observations/observations_admin_page.dart:277` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_journal/journal_page.dart:203` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_candidatures/candidatures_page.dart:879` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_guide/commentaires_guide_page.dart:206` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_invitations/invitations_page.dart:254` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_eleves/eleves_page.dart:418` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_eleves/eleves_page.dart:457` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_chiffres/chiffres_academie_page.dart:150` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_tirage/tirage_page.dart:146` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_regroupements/regroupements_page.dart:388` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_demandes/demandes_page.dart:117` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_inscriptions/inscriptions_page.dart:237` | table seule (`SousNavigationDuDomaine`) |
| `features/com_annonces/administration_communications_page.dart:169` | liste recopiée, remplacée par la table sous la coquille |
| `features/com_annonces/administration_communications_page.dart:191` | table seule (`SousNavigationDuDomaine`) |
| `features/com_messages/messages_admin.dart:117` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_avis/avis_page.dart:500` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_groupes/groupes_page.dart:396` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_configuration_regles/regles_page.dart:45` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_equipe_direction/contacts_masques_page.dart:141` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_equipe_direction/equipe_direction_page.dart:169` | table seule (`SousNavigationDuDomaine`) |
| `features/priere_serveur/lieux_priere_page.dart:142` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_courriels/courriels_page.dart:441` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_configuration_fonctionnalites/fonctionnalites_page.dart:39` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_progression/progression_page.dart:57` | liste recopiée, remplacée par la table sous la coquille |
| `features/comptable/beneficiaires/beneficiaires_page.dart:88` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/comptable/paiements/paiements_page.dart:300` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/comptable/encaissements/encaissements_page.dart:113` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/comptable/encaissements/rapprochement_page.dart:44` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/comptable/tresorerie/tresorerie_page.dart:100` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/comptable/contractuels/contractuels_page.dart:159` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/comptable/graphiques/rapports_page.dart:36` | liste du comptable (`ongletsComptable*`), hors coquille de la direction |
| `features/admin_enseignants/enseignants_page.dart:857` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_offres/admin_offres_page.dart:127` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_familles/familles_page.dart:278` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_familles/familles_page.dart:317` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_configuration_protection_enfants/protection_enfants_page.dart:84` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_evaluations/evaluations_page.dart:64` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_calendrier/calendrier_page.dart:40` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pilotage/pilotage_page.dart:224` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_reprises/reprises_page.dart:137` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_finance/finance_page.dart:121` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_acces_agents/acces_agents_page.dart:245` | table seule (`SousNavigationDuDomaine`) |
| `features/admin_configuration_conservation_donnees/conservation_donnees_page.dart:41` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_qualite/qualite_page.dart:80` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_pedagogie_diagnostics/diagnostics_page.dart:133` | liste recopiée, remplacée par la table sous la coquille |
| `features/admin_planning/planning_page.dart:108` | table seule (`SousNavigationDuDomaine`) |

## Balayage outillé des usages de largeur (`Gabarit.*`, `ChromeNavigation.*`, `AppGabarit.*`)

Produit par `grep` puis classement par script (heuristique sur les lignes voisines) : **ce n'est pas une lecture une à une**. Le classement « mise en page » est un verdict par défaut (aucun lien retiré) non vérifié ligne à ligne ; « navigation ou actions » et « autre » restent **à lire** : je ne prétends pas qu'elles ne perdent rien.

Trouvés par une seconde recherche ciblée (un usage qui retire un contenu sur téléphone) :

| Fichier:ligne | Ce qui est retiré au téléphone | Verdict |
| :--- | :--- | :--- |
| `features/admin_import_formulaires/import_formulaires_page.dart:97, 338` | le sous-titre d'introduction | perte de texte, aucun lien : à décider |
| `features/salle_seance/chrome_seance.dart:240` | la barre du haut de la salle | voulu : les commandes sont dans la barre du bas (`CLAUDE.md`, salle) |
| `features/salle_seance/dock_seance.dart:572` | le nom sous l'icône d'une commande non nommée | voulu : l'icône reste |
| `core/widgets/bascule_montants.dart:85` | le mot d'état à côté du bouton | voulu : le bouton et son état restent |
| `features/comptable/aujourdhui/aujourdhui_page.dart:141` | une présentation distincte (`_Telephone`) | non lu : à vérifier |

263 usages (hors _dev, demo, app_gabarit) : navigation ou actions 65, autre 66, mise en page 129, contenu conditionnel 3

| Fichier:ligne | Classement | Verdict |
| :--- | :--- | :--- |
| `core/apprendre/planche_documents.dart:389` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/apprendre/planche_documents.dart:458` | autre | a lire |
| `core/apprendre/planche_documents.dart:460` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/apprendre/planche_documents.dart:461` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/apprendre/planche_documents.dart:469` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/apprendre/planche_documents.dart:470` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/communications/titre_administration.dart:30` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/finance/formulaire_stripe_web.dart:236` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/mouvement/app_transitions.dart:58` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/router/app_router.dart:4076` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/router/app_router.dart:4109` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/action_principale.dart:293` | autre | a lire |
| `core/widgets/admin_shell.dart:227` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/admin_shell.dart:275` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:276` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:391` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:406` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:432` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:444` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:455` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:458` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:502` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:522` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/admin_shell.dart:655` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/admin_shell.dart:715` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/admin_shell.dart:1226` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/admin_shell.dart:1313` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/app_bottom_sheet.dart:113` | autre | a lire |
| `core/widgets/app_bottom_sheet.dart:114` | autre | a lire |
| `core/widgets/app_bottom_sheet.dart:246` | autre | a lire |
| `core/widgets/app_bottom_sheet.dart:410` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/app_bottom_sheet.dart:427` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/app_card.dart:157` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/bascule_montants.dart:85` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/comptable/ligne_activite.dart:83` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/comptable/ligne_activite.dart:90` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/data_collection.dart:359` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/entete_page.dart:76` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/entete_page.dart:671` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/espace_travail_adaptatif.dart:10` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/espace_travail_adaptatif.dart:135` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/espace_travail_adaptatif.dart:140` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/espace_travail_adaptatif.dart:158` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/espace_travail_adaptatif.dart:165` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/espace_travail_adaptatif.dart:169` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/espace_travail_adaptatif.dart:173` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/fil_discussion.dart:1824` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/grille_visages.dart:24` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/grille_visages.dart:31` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/grille_visages.dart:37` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/ligne_cle_valeur.dart:19` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/ligne_cle_valeur.dart:136` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/nav_shell.dart:620` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/nav_shell.dart:621` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/nav_shell.dart:1889` | contenu conditionnel | a lire : un contenu n'existe que d'un cote de la largeur |
| `core/widgets/nav_shell.dart:2092` | contenu conditionnel | a lire : un contenu n'existe que d'un cote de la largeur |
| `core/widgets/nav_shell.dart:2113` | contenu conditionnel | a lire : un contenu n'existe que d'un cote de la largeur |
| `core/widgets/nav_shell.dart:2178` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/page_etape.dart:103` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/page_immersive.dart:114` | autre | a lire |
| `core/widgets/page_parcours.dart:89` | autre | a lire |
| `core/widgets/page_shell.dart:229` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/page_shell.dart:262` | autre | a lire |
| `core/widgets/page_shell.dart:273` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/page_shell.dart:314` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/page_shell.dart:332` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/page_shell.dart:361` | navigation ou actions | a lire : une action ou un lien change de place |
| `core/widgets/page_shell.dart:574` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/page_shell.dart:583` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/selecteur_profils.dart:123` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/selecteur_section.dart:126` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/signal_row.dart:91` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `core/widgets/signal_row.dart:98` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/accueil_adulte/accueil_adulte_page.dart:636` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/accueil_adulte/accueil_adulte_page.dart:675` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/accueil_eleve/accueil_accessibilite.dart:403` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/accueil_eleve/apres_seance_accessibilite.dart:169` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/accueil_eleve/coran_accessibilite.dart:395` | autre | a lire |
| `features/accueil_eleve/coran_accessibilite.dart:643` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/accueil_famille/accueil_famille_page.dart:444` | autre | a lire |
| `features/accueil_famille/accueil_famille_page.dart:445` | autre | a lire |
| `features/accueil_famille/liste_preparation.dart:46` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_candidature/candidature_page.dart:217` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_candidature/candidature_page.dart:283` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_candidature/candidature_page.dart:464` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_candidature/candidature_page.dart:466` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_candidature/candidature_page.dart:560` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_candidature/feuille_geste.dart:682` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_chiffres/chiffres_academie_page.dart:544` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_dossiers/detail_dossier.dart:161` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_dossiers/revue_dossier.dart:433` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/admin_dossiers/surfaces_decision.dart:351` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_finance/politiques_commerciales.dart:1712` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_finance/politiques_commerciales.dart:1713` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_finance/reserve_delegation/composants_politique.dart:213` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_finance/vue_globale_finance.dart:244` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_groupes/bas_de_feuille.dart:71` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/admin_import_formulaires/import_formulaires_page.dart:97` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_import_formulaires/import_formulaires_page.dart:297` | autre | a lire |
| `features/admin_import_formulaires/import_formulaires_page.dart:301` | autre | a lire |
| `features/admin_import_formulaires/import_formulaires_page.dart:338` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/admin_import_formulaires/import_formulaires_page.dart:341` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/admin_import_formulaires/import_formulaires_page.dart:345` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_observations/observations_admin_page.dart:356` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/admin_pedagogie_bibliotheque/fiche/fiche_page.dart:497` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/admin_pedagogie_bibliotheque/fiche/fiche_page.dart:1537` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/admin_regroupements/feuille_classe_regroupement.dart:590` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/appareils/appairage_page.dart:798` | autre | a lire |
| `features/appareils/appairage_page.dart:838` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/appareils/appareils_eleve_page.dart:235` | autre | a lire |
| `features/appareils/appareils_page.dart:134` | autre | a lire |
| `features/bienvenue_enseignant/bienvenue_page.dart:319` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/cahier/cahier_page.dart:732` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/cahier/cahier_page.dart:1066` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/candidature/coquille_parcours.dart:88` | autre | a lire |
| `features/classe_tuteur/classe_tuteur_page.dart:141` | autre | a lire |
| `features/classe_tuteur/classe_tuteur_page.dart:148` | autre | a lire |
| `features/com_annonces/administration_communications_page.dart:179` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/com_annonces/administration_communications_page.dart:186` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/com_annonces/administration_communications_page.dart:235` | autre | a lire |
| `features/com_annonces/administration_communications_page.dart:236` | autre | a lire |
| `features/com_annonces/publieur_annonce.dart:412` | autre | a lire |
| `features/com_annonces/publieur_annonce.dart:413` | autre | a lire |
| `features/com_communaute/communaute_page.dart:217` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/com_communaute/composer_publication.dart:338` | autre | a lire |
| `features/com_communaute/publication_detail.dart:389` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/com_messages/fil_contextuel.dart:352` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/com_messages/messages_admin.dart:105` | autre | a lire |
| `features/com_messages/messages_page.dart:183` | autre | a lire |
| `features/com_studio/aujourdhui_page.dart:335` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/com_studio/focus/sortie_focus.dart:55` | autre | a lire |
| `features/com_studio/liste_canaux.dart:114` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/com_studio/studio_page.dart:396` | autre | a lire |
| `features/comptable/aujourdhui/aujourdhui_page.dart:140` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/aujourdhui/aujourdhui_page.dart:141` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/aujourdhui/aujourdhui_page.dart:148` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/aujourdhui/zones_aujourdhui.dart:67` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/beneficiaires/beneficiaires_page.dart:84` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/comptable/beneficiaires/beneficiaires_page.dart:98` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/comptable/beneficiaires/profil_paiement_page.dart:346` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/beneficiaires/profil_paiement_page.dart:522` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/beneficiaires/profil_paiement_page.dart:525` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/contractuels/contractuels_page.dart:98` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/comptable/contractuels/contractuels_page.dart:169` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/contractuels/nouvelle_obligation_page.dart:478` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/contractuels/obligation_contractuel_page.dart:145` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/comptable/contractuels/obligation_contractuel_page.dart:375` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/contractuels/obligation_contractuel_page.dart:564` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/encaissements/commun_encaissements.dart:29` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/encaissements/commun_encaissements.dart:34` | autre | a lire |
| `features/comptable/paiements/detail_paiement_page.dart:225` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/comptable/paiements/paiements_page.dart:207` | autre | a lire |
| `features/compte/espaces_compte.dart:434` | autre | a lire |
| `features/connexion/coquille_entree.dart:47` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/connexion/coquille_entree.dart:122` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/connexion/coquille_praxis.dart:351` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/controleur/compte_rendu_controle_page.dart:231` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/controleur/controle_page.dart:285` | autre | a lire |
| `features/controleur/echanges_controleur_page.dart:152` | autre | a lire |
| `features/creneaux/creneaux_page.dart:40` | autre | a lire |
| `features/creneaux/feuille_plage.dart:324` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/creneaux/plages_disponibilite.dart:135` | autre | a lire |
| `features/dossier/accords_page.dart:516` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/dossier/attente_page.dart:284` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/dossier/attente_page.dart:291` | autre | a lire |
| `features/eleve_connexion/eleve_connexion_page.dart:462` | autre | a lire |
| `features/eleve_connexion/eleve_connexion_page.dart:519` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/eleve_connexion/saisie_code_page.dart:257` | autre | a lire |
| `features/eleve_connexion/scanner_page.dart:226` | autre | a lire |
| `features/eleve_connexion/scanner_page.dart:425` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/fiche_groupe/fiche_groupe_page.dart:411` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/foyer/acceptation_invitation.dart:332` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/foyer/carte_dette_famille.dart:96` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/foyer/fiche/finances_page.dart:226` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/foyer/fiche/finances_page.dart:586` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/foyer/fiche/mouvements_page.dart:289` | autre | a lire |
| `features/foyer/fiche_eleve_page.dart:144` | autre | a lire |
| `features/foyer/fiche_eleve_page.dart:221` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/foyer/fiche_eleve_page.dart:383` | autre | a lire |
| `features/foyer/finances_foyer.dart:156` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/foyer/foyer_page.dart:165` | autre | a lire |
| `features/foyer/foyer_page.dart:223` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/foyer/foyer_page.dart:843` | autre | a lire |
| `features/foyer/recharge_foyer.dart:782` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/inscription/inscription_page.dart:384` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/inscription/questionnaire/coquille_onboarding.dart:69` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/mfa_controleur/mfa_controleur_page.dart:38` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/notifications/cloche/contenu_cloche.dart:638` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/notifications/cloche/ouvrir_cloche.dart:40` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/partage_offre/partage_offre_page.dart:482` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/revenus_enseignant/revenus_enseignant_page.dart:302` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle/salle_page.dart:3213` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle/salle_page.dart:4275` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle/salle_page.dart:4396` | autre | a lire |
| `features/salle/salle_page.dart:4492` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle/salle_page.dart:4641` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle/salle_page.dart:4671` | autre | a lire |
| `features/salle/salle_page.dart:4702` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/chrome_seance.dart:61` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/chrome_seance.dart:122` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/chrome_seance.dart:237` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/chrome_seance.dart:240` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/chrome_seance.dart:509` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/commandes_pedagogiques.dart:669` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/composition_salle.dart:46` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/dock_seance.dart:203` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/dock_seance.dart:572` | autre | a lire |
| `features/salle_seance/dock_seance.dart:589` | autre | a lire |
| `features/salle_seance/panneau_seance.dart:68` | autre | a lire |
| `features/salle_seance/panneau_seance.dart:69` | autre | a lire |
| `features/salle_seance/resultat_seance.dart:97` | autre | a lire |
| `features/salle_seance/resultat_seance.dart:284` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/resultat_seance.dart:308` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/resultat_seance.dart:401` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/resultat_seance.dart:435` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/resultat_seance.dart:618` | autre | a lire |
| `features/salle_seance/salle_ordinateur.dart:82` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/salle_ordinateur.dart:203` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/salle_seance.dart:135` | autre | a lire |
| `features/salle_seance/salle_seance.dart:538` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/salle_seance.dart:539` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/salle_seance.dart:662` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/salle_seance.dart:724` | autre | a lire |
| `features/salle_seance/salle_seance.dart:1052` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/salle_seance.dart:1316` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/salle_seance.dart:1652` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/salle_seance.dart:1682` | autre | a lire |
| `features/salle_seance/telephone_plein_ecran.dart:79` | autre | a lire |
| `features/salle_seance/telephone_plein_ecran.dart:87` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/telephone_plein_ecran.dart:114` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/telephone_plein_ecran.dart:117` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/telephone_plein_ecran.dart:119` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/telephone_plein_ecran.dart:916` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/salle_seance/vignette_video.dart:67` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/vignette_video.dart:68` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/vignette_video.dart:73` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/vignette_video.dart:74` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/vignette_video.dart:84` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/zone_support.dart:105` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/zone_support.dart:129` | autre | a lire |
| `features/salle_seance/zone_support.dart:423` | autre | a lire |
| `features/salle_seance/zone_support.dart:759` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/zone_support.dart:779` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/zone_support.dart:834` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/zone_support.dart:875` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/salle_seance/zone_support.dart:917` | autre | a lire |
| `features/salle_seance/zone_support.dart:918` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/suivi_foyer/composants_historique.dart:347` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_catalogue/carte_ressource.dart:71` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_espace_groupe/carte_session.dart:496` | autre | a lire |
| `features/tc_espace_groupe/emplacements_groupe.dart:151` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_espace_groupe/espace_groupe_page.dart:554` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_mes_groupes/mes_groupes_page.dart:163` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/tc_mushaf/mushaf_page.dart:281` | autre | a lire |
| `features/tc_mushaf/mushaf_page.dart:303` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_mushaf/mushaf_page.dart:448` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_mushaf/mushaf_page.dart:505` | autre | a lire |
| `features/tc_mushaf/mushaf_page.dart:805` | autre | a lire |
| `features/tc_mushaf/mushaf_page.dart:1113` | navigation ou actions | a lire : une action ou un lien change de place |
| `features/tc_mushaf/texte_continu_mushaf.dart:55` | autre | a lire |
| `features/tc_mushaf/vue_page_mushaf.dart:68` | autre | a lire |
| `features/tc_mushaf/vue_verset_agrandi.dart:172` | mise en page | voulu : taille, colonnes ou espacement, rien n'est retire |
| `features/tc_observation_ui/barre_commandes_observation.dart:242` | autre | a lire |
