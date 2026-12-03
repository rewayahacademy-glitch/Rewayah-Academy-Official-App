# V1-INVENTAIRE-SURCOUCHES (29/11/2026, lecture seule, `origin/main` @ 4e178fcd73)

Cause : le directeur, 29/11 : « Pourquoi vous créez une surcouche ? Presque tous les écrans de l'administration ont des surcouches […] une page au-dessus d'une autre qui est déjà au-dessus d'une autre. » Règle : décision G3 bis, une refonte **remplace la page elle-même** ; aucune page morte ni en double.

Méthode : lecture de `lib/core/router/{routes,app_router,routes_gestion_eleves}.dart`, `lib/core/admin/admin_domaine.dart`, `lib/features/admin_*` ; liens comptés par grep de `Routes.<nom>` hors du routeur ; tests comptés par grep du nom de fichier dans `test/`. Part de `V0-INVENTAIRE-PAGES.md`. **Non vérifié** : le contenu des tuiles de `bento_vivant.dart` ligne à ligne, l'effet réel au clic (aucune exécution), les gardes de capacité de chaque page. PR en cours **non reprises ici** : #736 (Élèves, Familles), #742 (dossier de l'élève dans `fiche_eleve_direction_page.dart`), #740 (Équipe de la direction) ; quand elles sont citées, c'est seulement pour dire ce qu'elles doivent faire disparaître.

Chiffres (main) : environ 81 `GoRouteSure` dans le bloc `/admin`, dont 18 portent une redirection ; environ 62 écrans distincts ; **2 pages mortes**, **7 doublons actifs**, **6 surcouches**, plus 1 lien en double dans la barre et 7 anciennes adresses plates (§0).

## 0. En tête

### (1) Pages mortes (la route existe, aucun chemin utile n'y mène)
| # | Page | Fait |
|---|---|---|
| M1 | `admin_admissions/admissions_page.dart` (909 l.), route `/admin/personnes/demandes` | La route a une `redirect` qui renvoie **toujours** vers `/admin/inscriptions` : son `builder` (`AdmissionsPage`) ne s'exécute jamais. Le commentaire du routeur dit « la page reste jusqu'à V1-MENAGE ». 1 test (`admissions_page_test`) la tient en vie. L'import différé `d_admissions_page` ne sert qu'à ce builder. |
| M2 | `ongletsPersonnes()` (9 onglets dans `admin_domaine.dart`) et le domaine `personnes` | Les onglets ne sont plus montrés que par des pages elles-mêmes surcouchées (candidatures, invitations, suppressions, comptes, équipe, admissions). Le domaine `personnes` est « retiré de la barre » mais **reste porté par 17 routes** (`_CoquilleAdmin(domaine: personnes)`) : une coquille fantôme. |

Pages quasi mortes (atteintes seulement par une adresse que la barre ne montre pas) : `/admin/securite-audit/incidents` (un seul lien : une tuile de `bento_vivant`), `/admin/operations/demandes` (réaffectation, ADM-06 : ni barre ni lien direct de l'Accueil ; atteinte par l'Espace de traitement, `bento_vivant`, `aujourdhui_page`), `/admin/personnes/reprises` (seul lien : menu « Autres pages » de Personnes).

### (2) Doublons actifs (deux pages visibles pour la même chose)
| # | La même chose | Page A | Page B |
|---|---|---|---|
| D1 | Liste des élèves / familles | `/admin/personnes/comptes` (`comptes_page.dart`, 1588 l., 26 tests) ; cibles de la barre `cibleEleves` et `cibleFamilles` | `/admin/personnes?onglet=eleves|familles` (`personnes_page.dart`, 2270 l.) ; avec #736 (`/admin/eleves`, `/admin/familles`) : **trois pages pour la même liste** |
| D2 | Pièces d'identité à valider | `/admin/personnes/dossiers` (`dossiers_page.dart`, ADM-02A) | « Pièces » dans Comptes et dans Personnes, et la file de l'Espace de traitement (`/admin/operations/traitement`, dossiers + demandes) |
| D3 | Demandes qui attendent la direction | `/admin/inscriptions` (nouvelle) | `/admin/operations/demandes` (ADM-06) **et** `/admin/operations/traitement` (file réunie) : trois files |
| D4 | Liste des enseignants | `/admin/personnes/enseignants` (barre Équipe) | l'onglet « Enseignants » de `/admin/personnes` (menu « Listes d'avant ») |
| D5 | L'équipe de la direction | `/admin/personnes/equipe` (`admin_equipe/equipe_page.dart`) | l'onglet « Équipe » de `/admin/personnes` ; #740 la remplace par `/admin/equipe` |
| D6 | Invitations | `/admin/personnes/invitations` (barre Inscriptions) | « Inviter » dans Candidatures (`outils_candidatures`) ; la page porte invitations d'enseignant et de famille ensemble |
| D7 | Horaires de la semaine | `/admin/operations/pilotage` (tableau par horaire) | `/admin/operations/planning` (semaine) + bloc « Classes » de l'Accueil : trois entrées « horaires » |

Lien en double dans la barre : le domaine **Opérations** montre deux fois « Pilotage des horaires » (`admin_domaine.dart`, `sousLiensAdmin`, deux entrées identiques `outilsPilotage` vers `adminOperationsPilotage`). Correction en une ligne.

### (3) Surcouches (une page qui en enveloppe ou en recouvre une autre)
| # | Surcouche | Ce qu'elle recouvre |
|---|---|---|
| S1 | `PersonnesPage` (« page unique », 21/11) | Posée **au-dessus** de Comptes, Dossiers, Candidatures, Enseignants, Reprises, Équipe, Admissions : son menu « Outils / Autres pages » (`personnes_page.dart` ~1392-1450) ré-ouvre ces anciennes pages sous « liste d'avant ». Une page au-dessus de sept pages encore vivantes. |
| S2 | `/admin/inscriptions` (G3) | Au-dessus de `AdmissionsPage` (morte, M1), sans l'avoir supprimée. |
| S3 | `cibleEleves`, `cibleFamilles`, `cibleEquipe`, `cibleEquipeDirection` (`admin_domaine.dart`) | Cibles **provisoires** de la barre vers Comptes, Personnes, Équipe, en attendant #736 / #740. Chaque PR doit les remplacer, sinon la barre garde deux chemins. |
| S4 | `FicheEleveDirectionPage` (`/admin/personnes/eleves/:id`) | Au-dessus de `apercu_compte.dart` (feuille de Comptes et de Personnes) et `section_paiement_fiche` : le dossier élève a trois formes. #742 doit n'en garder qu'une : la fiche en page. |
| S5 | `AdminDomaine.personnes` + `domaineAffiche` | Une couche de **traduction** : la route dit « personnes », la barre affiche « inscriptions », « élèves » ou « équipe ». À retirer quand chaque route porte son vrai domaine (ex. `/admin/personnes/dossiers` est rangée sous « Équipe », ce qui est faux). |
| S6 | `/admin/operations/traitement` (ADM-18) | File « réunie » posée au-dessus de Dossiers (ADM-02A) et Demandes (ADM-06) : elle ne décide rien, elle renvoie vers elles. Une page de renvoi à deux étages. |

Anciennes adresses plates (redirections, pas des pages) : `/admin/tableau-de-bord`, `/admin/dossiers`, `/admin/comptes`, `/admin/attribution`, `/admin/demandes`, `/admin/journal`, `/admin/acces-agents`. Aucune n'est référencée par le code Dart ; mais `notifications_supabase.dart` (l.116-141) liste des adresses stockées côté serveur (`/admin/personnes/demandes`, `/dossiers`, `/candidatures`, `/suppressions`, `/operations/demandes`...) : **aucune redirection ne se supprime sans avoir migré ces adresses dans les notifications existantes**.

## 1. Tableau par domaine de la barre

Décision : **G** garder, **S** supprimer (avec redirection vers), **F** fusionner (dans). « Barre » = sous-lien de `sousLiensAdmin()`.

### Accueil
| Page | Route(s) | Fichiers | Qui y mène | Doublon / surcouche | Décision |
|---|---|---|---|---|---|
| Tableau de bord | `/admin` | `admin_tableau/tableau_de_bord_page.dart` (441 l.), `bento_vivant.dart` | barre, retours | tuiles vers Comptes, Dossiers, Regroupements (anciennes adresses) | **G**, re-pointer les tuiles ; **S** `/admin/tableau-de-bord` (redirection sans appelant) |
| Alertes | `/admin/alertes` | `core/alertes`, `AlertesPage` | Accueil, cloche | aucun | G |
| Notifications | `/admin/notifications` | `features/notifications` | cloche | aucun | G |
| Studio et canaux | `/admin/studio`, `/canaux`, `/canaux/:canalId` | `com_studio/*` | cloche, `aujourdhui_page` | `/canaux` n'est qu'une redirection | G |

### Inscriptions
| Page | Route(s) | Fichiers | Qui y mène | Doublon / surcouche | Décision |
|---|---|---|---|---|---|
| Inscriptions (files) | `/admin/inscriptions?vue=` | `admin_inscriptions/inscriptions_page.dart` (619 l.) | barre (4 liens de vue) | S2 | **G** (livré #738) |
| Dossier d'une demande | `/admin/inscriptions/:reference` | `dossier_inscription_page.dart` (220 l.) | la file | aucun | G |
| Demandes d'admission (ancienne) | `/admin/personnes/demandes` | `admin_admissions/admissions_page.dart` (909 l.) | notifications serveur, `gestes_compte.dart`, Personnes | **M1 morte** | **S** fichier, builder, import différé ; **garder la redirection** ; garder `reponses_admission.dart`, `ligne_whatsapp_direction.dart`, le port ; porter 1 test |
| Invitations | `/admin/personnes/invitations` | `admin_invitations/*` | barre Inscriptions, outils de Candidatures | D6, S5 | **F** : famille vers Inscriptions, enseignant vers Candidatures ; puis S la page (redirection vers Inscriptions) ; 1 test |
| Import des inscriptions actuelles | `/admin/personnes/import` | `admin_import_inscriptions/*` (1138 l.) | menu Outils de Personnes | hors barre ; domaine `personnes` | **G**, ranger sous Inscriptions (`/admin/inscriptions/import`) avec redirection |
| Suppressions de compte | `/admin/personnes/suppressions` | `admin_suppressions/*` (496 l.) | menu Outils de Personnes ; notification | hors barre | **G**, ranger sous Élèves et familles, avec redirection |

### Élèves et familles
| Page | Route(s) | Fichiers | Qui y mène | Doublon / surcouche | Décision |
|---|---|---|---|---|---|
| Comptes | `/admin/personnes/comptes` (`?filtre=echus`, `?vue=`) | `admin_comptes/comptes_page.dart` (1588 l.), `changements_heure.dart` | barre (via S3), Personnes, Accueil, finance, recherche | **D1, S3** | **S** quand #736 est fusionnée : `?vue=eleves` vers `/admin/eleves`, `?vue=familles` vers `/admin/familles`, `?filtre=echus` vers la vue « accès échus » d'Élèves ; la vue Direction (admin, compta, contrôle) vers Équipe (#740) ; 26 tests |
| Personnes (page unique) | `/admin/personnes` | `admin_personnes/personnes_page.dart` (2270 l.) | `cibleEquipe`, menus, retours | **S1, D1, D4, D5** | **S** après #736, #740 et le rangement de Candidatures et Enseignants dans Équipe ; la racine redirige vers `/admin/eleves` ; 10 tests |
| Dossier de l'élève | `/admin/personnes/eleves/:eleveId` | `fiche_eleve_direction_page.dart` (668 l.), `section_paiement_fiche.dart` | Personnes | S4 | **G** (cible de #742) ; adresse finale `/admin/eleves/:id`, ancienne adresse redirigée |
| Aperçu de compte (feuille) | aucune | `admin_comptes/apercu_compte.dart` | Comptes, Personnes | S4 | **S** avec Comptes, quand le dossier de #742 sert ; 4 tests |
| Reprises de foyer | `/admin/personnes/reprises` | `admin_reprises/reprises_page.dart` (317 l.) | menu de Personnes seulement | quasi morte | **F** dans la page Famille de #736 (changement de titulaire) ; S la page, redirection |
| Dossiers à valider (pièces) | `/admin/personnes/dossiers` (`/admin/dossiers` redirige) | `admin_dossiers/dossiers_page.dart` (536 l., 11 tests) | Personnes, Accueil, Traitement, `aujourdhui_page`, notification | **D2**, S5 (rangée à tort sous Équipe) | **F** : la pièce se valide dans le dossier de l'élève ou du candidat ; S la file, redirection vers la vue d'Élèves « à vérifier » (nom à fixer avec #736) |

### Classes
| Page | Route(s) | Fichiers | Qui y mène | Doublon / surcouche | Décision |
|---|---|---|---|---|---|
| Classes (liste) | `/admin/operations/groupes` | `admin_groupes/groupes_page.dart` (2711 l.) | barre, Accueil, finance, Studio | route de domaine `operations`, rangée sous Classes par `domaineAffiche` (S5) | **G**, donner à la route son vrai domaine |
| Fiche d'une classe | `/admin/operations/groupes/:groupeId` | `groupes_page.dart` (`FicheClasseAdminPage`) | la liste | aucun | G |
| Classes à ouvrir | `/admin/operations/regroupements` (`/admin/attribution` redirige) | `admin_regroupements/*` (725 l.) | barre, Accueil | aucun | G |
| Planning | `/admin/operations/planning` (`?section=reportees`) | `admin_planning/*` (387 l.) | barre, Accueil | D7 | G ; voir Pilotage |

### Équipe
| Page | Route(s) | Fichiers | Qui y mène | Doublon / surcouche | Décision |
|---|---|---|---|---|---|
| Équipe de la direction (ancienne) | `/admin/personnes/equipe` | `admin_equipe/equipe_page.dart` (437 l.) | barre (`cibleEquipeDirection`), Personnes | D5, S3 | **S** quand #740 est fusionnée, redirection vers `/admin/equipe` ; réutiliser `core/equipe` |
| Candidatures | `/admin/personnes/candidatures`, `/:reference`, `/creneaux`, `/praxis`, `/import` | `admin_candidatures/*`, `admin_candidature/*`, `admin_import_formulaires/*` | barre, Personnes, notifications | domaine `personnes` (S5), `ongletsPersonnes()` | **G**, domaine `equipe`, adresses sous `/admin/equipe/candidatures` avec redirections ; 17 tests |
| Enseignants | `/admin/personnes/enseignants` | `admin_enseignants/enseignants_page.dart` (1073 l.) | barre, Personnes | D4 | **G** (refonte de l'équipe enseignante plus tard) ; redirection vers `/admin/equipe/enseignants` |
| Travail de Praxis | `/admin/personnes/candidatures/praxis` | `travail_praxis_page.dart` (504 l.) | menu de Personnes, marque Praxis | seul lien : menu de Personnes | **G**, rattacher à Candidatures |
| Créneaux d'entretien | `/admin/personnes/candidatures/creneaux` | `creneaux_entretien_page.dart` | outils de candidatures, Accueil | aucun | G |
| Import des formulaires | `/admin/personnes/candidatures/import` | `import_formulaires_page.dart` | outils de candidatures | aucun | G |

### Opérations
| Page | Route(s) | Fichiers | Qui y mène | Doublon / surcouche | Décision |
|---|---|---|---|---|---|
| Espace de traitement | `/admin/operations` redirige vers `/traitement` | `admin_traitement/traitement_page.dart` (532 l.) | barre, Accueil | **S6, D3** | **S** quand Inscriptions et le dossier élève portent « à décider » (compteurs de la barre) ; redirection vers `/admin/inscriptions?vue=a_decider` ; 2 tests |
| Demandes (réaffectation) | `/admin/operations/demandes` (`/admin/demandes` redirige) | `admin_demandes/demandes_page.dart` (799 l.) | Traitement, Accueil, Studio | D3, quasi morte (pas dans la barre) | **F** : demandes des familles vers le dossier de la classe ou de l'élève ; **à trancher avec le directeur** ; 11 tests ; ne pas supprimer avant que la capacité existe ailleurs |
| Offres | `/admin/operations/offres`, `/offres/nouvelle` | `admin_offres/*` | barre, Accueil | aucun | G |
| Pilotage des horaires | `/admin/operations/pilotage` | `admin_pilotage/pilotage_page.dart` (637 l.) | barre (**deux fois**), Accueil | D7 | **G** ; supprimer l'entrée en double ; envisager F avec Planning |
| Communications | `/admin/operations/communications` redirige vers `/annonces` ; `/moderation` redirige ; `/messages`, `/messages/:filId` | `com_*` | barre, cloche | `/moderation` n'est qu'une redirection | G ; S `/moderation` si aucun lien |
| Courriels | `/admin/operations/courriels` | `admin_courriels/*` (980 l.) | barre, Accueil | aucun | G |
| Avis | `/admin/operations/avis` | `admin_avis/*` (1175 l.) | barre, Accueil | aucun | G |
| Chiffres de l'académie | `/admin/operations/chiffres` | `admin_chiffres/*` | barre, Accueil | aucun | G |
| Commentaires du guide | `/admin/operations/guide` | `admin_guide/*` | barre | aucun | G |

### Pédagogie
| Page | Route(s) | Fichiers | Qui y mène | Décision |
|---|---|---|---|---|
| Diagnostics, Progression, Évaluations, Programmes, Qualité, Calendrier (deux sections) | `/admin/pedagogie/{diagnostics,progression,evaluations,programmes,qualite,calendrier}` ; la racine redirige | `admin_pedagogie_*` | barre | G (aucun doublon trouvé) |
| Bibliothèque : catalogue, nouveau, fiche, publication, attribution | `/admin/pedagogie/bibliotheque`, `/nouveau`, `/:id`, `/:id/publication`, `/:id/attribution` | `admin_pedagogie_bibliotheque/*` | barre, liens internes | G |

### Finance
| Page | Route(s) | Fichiers | Qui y mène | Décision |
|---|---|---|---|---|
| Vue globale, Politiques, Réserve et délégation, À valider, Paiements, Paie (+ `/paie/obligation/:id`) | `/admin/finance`, `/politiques`, `/reserve-delegation`, `/a-valider`, `/paiements`, `/paie`, `/paie/obligation/:obligationId` | `admin_finance/*` ; `FinancePage` unique à onglets | barre (filtrée par interrupteurs), comptable (`espace_paiements`) | G. Page « pas encore disponible » : `/admin/finance` et `/reserve-delegation` **redirigent vers Politiques** tant que le serveur n'est pas ouvert, et les onglets disent « Pas encore disponible » (`CapaciteIndisponible`). C'est un blocage à annoncer au directeur (règle de vérité), pas un état normal. Doublon possible avec l'espace du comptable : non tranché ici. |

### Configuration
| Page | Route(s) | Fichiers | Décision |
|---|---|---|---|
| Règles, Fonctionnalités, Conservation des données, Politique de revue KYC, Protection des enfants, Lieux de prière | `/admin/configuration/{regles,fonctionnalites,conservation-donnees,politique-revue-kyc,protection-enfants,priere}` ; la racine redirige | `admin_configuration_*` | G. Lieux de prière n'est lié que depuis `regles_priere.dart` : à confirmer |

### Sécurité et audit
| Page | Route(s) | Fichiers | Qui y mène | Décision |
|---|---|---|---|---|
| Journal | `/admin/securite-audit/journal` (`/admin/journal` redirige) | `admin_journal/journal_page.dart` | barre, `activite_recente` | G |
| Incidents | `/admin/securite-audit/incidents` | `admin_journal/incidents_page.dart` (129 l., 2 tests) | une tuile de `bento_vivant`, pas la barre | G ou F dans le Journal (filtre) ; à trancher |
| Observations, Tirages, Accès des agents | `/observations`, `/tirages`, `/acces-agents` (`/admin/acces-agents` redirige) | `admin_observations`, `admin_tirage` (1026 l.), `admin_acces_agents` | barre | G |

## 2. Ce que je ne peux pas affirmer
- Les interrupteurs de la Finance (`vueGlobaleFinanceOuverteProvider`, `reserveDelegationOuverteProvider`) : valeur de production non lue.
- `admin_fusion` (feuilles `feuilles_fusion.dart`, aucune page) : branchement non vérifié ; `tool/verifier_branchement` le dirait.
- Les tuiles exactes de l'Accueil et la garde de capacité de chaque page ne sont pas relues.
- Les chiffres (81 routes, 62 écrans) sont des comptages par grep, à une ou deux unités près.
