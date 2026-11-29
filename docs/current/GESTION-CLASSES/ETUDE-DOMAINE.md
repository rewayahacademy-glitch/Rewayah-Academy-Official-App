# GESTION DES CLASSES : étude du domaine (29/11/2026)

Demande du directeur, 29/11/2026 : « On doit commencer à créer les classes, leur gestion et leur interface. »

**Statut : proposition de l'agent d'étude pour le pilote, relue par Fable le 29/11/2026 pour la vitrine, le moteur
d'offre, les tranches et l'ordre des lots (dernière section), non validée par le directeur.**
Même chemin que la gestion des élèves (`docs/current/GESTION-ELEVES/ETUDE-DOMAINE.md`) : l'étude, puis les
maquettes, puis les lots. Aucun code, aucune écriture en base. Le dépôt est public : aucun nom réel ici.

Deux fichiers : celui-ci (l'existant, les objets, les situations, la console, l'ordre, les décisions) et
**`MOTEUR-OFFRE.md`** (demande du directeur du 29/11, 19 h UTC) : la vitrine arbitrée (§V), le moteur d'offre et de
suggestion (§M), la carte de la vitrine et ses points de vérité (§C), la carte des rôles (§R), les tranches d'âge et
les contraintes de groupe (§T).

Sources : code de `origin/main` au 29/11 (`d10a1172e7`, après #756), migrations du dépôt, documents de
`docs/current/`, et production (projet `gggmtelinlpseweouyav`) lue le 29/11 par des `SELECT` de comptage et de
catalogue seulement (aucune fonction appelée, aucune écriture). Ce qui n'a pas été vérifié est écrit « non vérifié ».

## Ce qui est faux, bloqué, inconnu ou non prouvé (à lire d'abord)

1. **La porte d'affectation d'un enseignant et le moteur jugent éligible tout compte enseignant dont la pièce est
   approuvée et l'accès valide : 448 comptes en production, alors que 4 candidatures d'enseignant seulement sont
   confirmées** (682 sont encore en cours, en préqualification ou en vérifications). Un candidat pas encore recruté
   peut donc recevoir une classe. Source : `app_private.verifier_affectation_enseignant`
   (`20261022000400_classes_affectation_couvre_toute_la_duree.sql`, lignes 53 à 55 : accès et pièce seulement) ;
   moteur `20261210153000_ge_moteurs_enseignants.sql` (même lecture) ; la phase d'un enseignant existe pourtant déjà
   (`private.lp_phase`, `20261129400000_lp1_liste_enseignants.sql`).
2. **Le moteur et la porte du placement ne lisent pas la même photo.** Le moteur lit
   `student_profiles.avatar_storage_key` (`20261210151000_ge_moteurs_noyau.sql:230`), la porte lit
   `profiles.photo_storage_key` (`20261210140000_ge_placement_refus.sql:140`). En production, 12 enfants sur 12 sont
   refusés par la porte (`photo_manquante`) ; le moteur en dit 2 « placement possible ». Le test de parité du
   moteur (`MOTEURS.md` §8.4) ne l'a pas vu.
3. **Aucune classe ouverte n'a de langue de cours, et aucun geste ne permet d'en poser une.** La création à la main
   (`creer_classe_creneaux_admin`, `20261030100000`) ne prend ni langue ni niveau ; seules la création depuis un
   regroupement (langue et niveau, `creer_classe_depuis_regroupement`) et la publication depuis une offre (langue,
   `publier_groupe_depuis_offre`, `0043`, ligne 1276) les écrivent, et aucune n'a servi. Conséquences : le critère de langue du moteur est
   « inconnu » partout, la vitrine ne peut pas cacher une classe d'une autre langue (`20261210190200_ge_vitrine_coeur.sql:259`
   ne bloque que si les deux langues sont connues), et la règle de langue de l'enseignant ne s'applique pas.
4. **7 séances non tenues par l'académie attendent une nouvelle date, la plus ancienne depuis le 20/11 ; aucune n'en
   a reçu.** Le compteur « Séances reportées » de la barre n'est pas servi : `compteurs_gestion_eleves` rend `NULL`
   pour `classes.aOuvrir` et `classes.seancesReportees` (`20261210130000_ge_personnes.sql`, vers la ligne 1307).
5. **5 signaux de familles « l'horaire ne me convient pas » attendent depuis le 23/11** dans une page hors de la barre
   (`/admin/operations/demandes`, ADM-06), construite pour l'ancien appariement individuel (`matching_requests`).
6. **Les gestes de classe hors placement ne suivent pas le socle de la gestion des élèves** : créer, clore, changer
   d'enseignant, désigner un remplaçant, fixer une nouvelle date, changer un créneau, poser l'étape gardent la garde
   « rôle admin » (relue dans chaque migration), n'écrivent pas au journal des gestes (`private.ge_journal` : 15
   lignes, aucune sur une classe) et ne sont pas appelables par un agent IA (décision G4). Un collaborateur ne peut
   rien faire sur une classe, sauf placer, transférer et fusionner.
7. **Doublons de portes sur la même chose** : 4 fonctions créent une classe, 3 affectent un enseignant, 6 lectures
   proposent des enseignants, 4 lectures regroupent des demandes, 2 portes placent et 2 retirent un élève (§1.3). Le
   moteur `enseignants_conseilles`, le moteur `regroupements_conseilles` et `profils_semblables` sont installés en
   production mais **aucun écran ne les appelle** (recherche des appels dans `lib/`).
8. **Contradictions d'argent et de règles non tranchées** : minimum d'une classe 3 ou 4 (`REGLES-NOUVELLES.md` L2 ;
   le réglage de production vaut 4) ; facture d'une classe sans enseignant (A8 du 28/11 : aucune facture avant la
   première séance) contre la règle du 23/11 (payer avant le premier cours) ; A8 n'a aucune trace dans la
   facturation (recherche de `en_attente_enseignant` dans les migrations de facture et de paiement : rien).
9. **L'écran de la vitrine côté famille est bloqué** : `lib/features/parcours_offres` reste une zone interdite du
   garde-fou (`.claude/hooks/zones_apres.sh`, ligne 20). Le directeur a ordonné la levée le 29/11 à 19 h UTC ; le
   garde-fou refuse toute écriture dans `.claude/hooks`, le directeur modifie la ligne lui-même, puis VT-F reprend
   (`GESTION-ELEVES/DECISIONS-ARBITREES-2026-11-28.md`, dernière section).
10. **L'offre d'enseignants est surtout faite de candidats, et le moteur ne la voit pas** : aucun entretien n'a jamais
    été planifié (`entretien_creneaux` = 0) ; 369 candidats attendent l'entretien (63 femmes, 306 hommes) ; les 4
    recrutés sont des hommes ; les langues et les heures des 369 ne sont que dans leurs réponses de candidature, que
    `enseignants_conseilles` ne lit pas (`MOTEUR-OFFRE.md` §0).
11. **L'arabe est « actif » dans `langues_cours`** malgré la décision du 22/10 ; la seconde langue des familles
    (`candidature_apprenants.langue_secours`) n'est lue par aucun moteur ; le moteur admet deux tranches d'âge voisines
    dans une même classe d'enfants (un enfant de 6 ans avec un de 13 ans), ce que le directeur veut éviter
    (`MOTEUR-OFFRE.md` §T).
12. Non vérifié : la naissance des factures au placement (déclencheurs de `groupe_membres`), la règle R5 (aucun
    chevauchement pour l'élève) quand un créneau de classe change, le sort des séances pendant une fermeture du
    calendrier, la baisse de capacité sous l'effectif, l'historique daté des enseignants titulaires, la paie du
    remplaçant séance par séance.
13. **Au volume d'aujourd'hui, la vitrine ne peut faire ouvrir aucune classe avec un minimum de 4** : les 11 élèves
    sans classe tombent dans 9 segments (langue, côté, tranche), le plus gros en compte 2, et les enfants d'un même
    foyer sont séparés (R4 du 10/10). Ce n'est pas un défaut d'écran ni de créneau : c'est le seuil (§7 D13,
    `MOTEUR-OFFRE.md` §V.3).
14. **Aucune classe de filles ou de femmes ne peut ouvrir avant un entretien de candidate**, et là où les familles
    demandent (français, peul) il y a 4 candidates prêtes en français et aucune en peul. Les 4 enseignants recrutés,
    eux, ont des langues et des disponibilités saisies (3 parlent peul, 3 français).
15. **Les 4 classes ouvertes ont 1 ou 2 créneaux par semaine, pas 3**, alors que le réglage
    `groupe.seances_par_semaine` vaut 3 et que le formulaire des candidats dit « trois fois par semaine » : écart entre
    la règle et le réel, à dire au directeur avant de bâtir l'offre sur le motif de trois jours.

## 0. Volumes réels en production (29/11/2026, comptages anonymes)

| Sujet | Nombre | Détail |
| :--- | :--- | :--- |
| Classes créées | 23 | 4 ouvertes, 19 fermées ; les 4 ouvertes sont « active », toutes avec un enseignant |
| Publics des classes ouvertes | 2 + 2 | 2 classes d'enfants garçons, 2 classes d'adultes mixtes ; aucune classe de filles ni de femmes |
| Élèves par classe ouverte | 0, 1, 1, 3 | capacités 5, 5, 6, 4 ; 5 élèves en classe ; 15 sorties de classe gardées dans l'historique |
| Sous le minimum | 3 sur 4 sous 3 élèves ; 4 sur 4 sous 4 | aucune alerte servie aujourd'hui |
| Champs des classes ouvertes | langue 0/4, niveau déclaré 0/4, étape 4/4, nom de la banque 2/4, `offre_id` 0/4 (et 0/23) | |
| Créneaux hebdomadaires | 5 | 1, 1, 1 et 2 par classe ; séances générées jusqu'au 26/12 |
| Séances des 7 prochains jours | 6 | 5 prévues, 1 annulée |
| Séances des 28 derniers jours (classes ouvertes) | 21 | 11 tenues, 7 enseignant absent, 3 annulées |
| Séances depuis le début | 138 | 86 annulées (82 sans motif, toutes dans des classes fermées), 23 tenues, 20 prévues, 9 enseignant absent |
| Séances reportées | 7 | sur les 4 classes ouvertes ; 0 avec nouvelle date ; la classe vide en porte 2 |
| Remplacements | 7 événements | 5 absences déclarées, 2 remplacements pris |
| Enseignants | 705 comptes de rôle enseignant | presque tous candidats ; 450 pièces approuvées (448 avec accès valide) ; **4 candidatures confirmées, 4 hommes** ; 5 ont déclaré des disponibilités dans l'application ; 2 enseignants ont tenu une classe depuis le début (l'un sans candidature) |
| Candidats enseignants | 682 en cours | 369 attendent l'entretien (63 femmes, 306 hommes), 309 en préqualification ; 0 entretien jamais planifié ; détail de leurs langues, heures et publics : `MOTEUR-OFFRE.md` §M.2 |
| Langues demandées par les familles | 10 apprenants en demande | peul 5, français 4, arabe 1 ; une seconde langue donnée par 5 ; élèves : français 7, peul 6, arabe 1, sans langue 2 |
| Tranches des élèves | 16 | 6-9 : 4, 10-13 : 7, 14-17 : 1, adultes : 4 ; 2 enfants sans genre ; 0 année de naissance |
| Élèves | 16 fiches sur des comptes vivants | 5 en classe ; **11 acceptés sans classe**, aucun parti (9 enfants, 2 adultes) ; 4 départs enregistrés |
| Photos d'enfants | 12 enfants | 12 sans photo pour la porte, 10 pour le moteur |
| Demandes d'admission | 1 attend une décision | 7 autres « en cours » sont déjà acceptées (le serveur n'a pas d'état « acceptée ») |
| Demandes d'horaire, créneaux personnalisés, choix « classe » de la vitrine | 0, 0, 0 | la chaîne vitrine, demande, regroupement n'a jamais servi |
| Offres (créneaux vitrines) | 1 | en brouillon ; 0 publiée |
| Signaux « horaire ne convient pas » | 5 en attente | 10 refusés ; plus ancien du 23/11 |
| Fermetures du calendrier, pauses d'élèves, évaluations | 0, 0, 0 | `classes_evaluation` n'existe pas en production |
| Mouvements de fusion ou de transfert | 0 | `classe_mouvements` vide |
| Collaborateurs de la direction | 0 | rôle `associe` : 0 compte |

Réglages lus dans `app_config` : `groupe.capacite_enfant` 5, `groupe.capacite_adulte` 6, `groupe.capacite_debutant`
4, `groupe.minimum_lancement` **4**, `groupe.seances_par_semaine` 3, `enseignant.classes_max` **6** (défaut 3 du
22/10, changé depuis, journal non relu), `classes.mixite_enfants` faux, `placement.photo_enfant_obligatoire` vrai,
`vitrine.placement_direct_famille` faux, `remplacement.*` (3, 8, 11 minutes, fenêtre 8 s, préférences genre puis
langue), 30 clés `moteur.*`.

Conséquence : comme pour les élèves, il y a très peu de données à reprendre. Le vrai goulot n'est pas l'écran : ce
sont les enseignants recrutés (4) et la photo des enfants (0 sur 12).

## 1. Ce qui existe déjà

### 1.1 Les pages de la direction

| Page | Adresse | Fichiers (lignes) | Lit, écrit | État | Doublon ou surcouche |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Classes (liste) | `/admin/operations/groupes` | `admin_groupes/groupes_page.dart` (2711) | `classes_admin_page` (page et décalage, 25 par page, filtres serveur : type, état, jour, heure, fuseau, genre, enseignant, sans enseignant, remplissage) | branchée, barre Classes, refondue au format des listes le 01/11 (L1) | route rangée sous « operations », affichée sous Classes par traduction (`domaineAffiche`, surcouche S5 de l'inventaire) |
| Fiche d'une classe | `/admin/operations/groupes/:id` | même fichier, `FicheClasseAdminPage` | `groupes_admin` (toutes les classes, sans page) et `groupe_detail` ; gestes : ajouter (`ajouter_eleve_groupe` avec la liste `eleves_proposables_classe`), retirer (`retirer_eleve_groupe`), capacité et nom (`modifier_groupe`), créneaux et genre (`ajouter/modifier/retirer_creneau_classe_admin`, `regler_genre_classe_admin`, `feuille_reglages_classe.dart`), étape (`donner_niveau_classe`, `niveau_classe.dart`), observation, fusion, transfert et historique (`admin_fusion/feuilles_fusion.dart`), clôture (`cloturer_groupe`) ; blocs cahiers, prière, sourates, partage | branchée | **n'a ni séances, ni enseignant à changer, ni journal, ni signaux, ni lien vers le dossier d'un élève** (la ligne d'un élève n'a que « dater l'entrée d'étape » et « retirer ») ; deux lectures pour la même liste (`classes_admin_page` et `groupes_admin`) |
| Créer une classe | feuille `_FeuilleCreation` de la liste | `groupes_page.dart`, `core/capacites/creation_classe_supabase.dart` | `creer_classe_creneaux_admin` ; enseignants proposés par `enseignants_pour_public` | branchée | ne demande ni langue ni niveau ; l'ancien chemin `creer_groupe` reste en repli (`CreationClasseParServiceGroupes`) |
| Classes à ouvrir | `/admin/operations/regroupements` | `admin_regroupements/` : `regroupements_page.dart` (750), `feuille_classe_regroupement.dart` (694), `file_choix_classe.dart` (442), `apercu_vitrine_feuille.dart` (252), `publier_creneau.dart` (154) | `regroupements_c11bis_admin`, `creer_classe_depuis_regroupement`, `affecter_enseignant_classe_c11bis` ; file des choix de la vitrine (VT-D) : `choix_classe_vitrine`, `placer_choix_classe`, `classes_conseillees`, `apercu_vitrine_eleve` | branchée, barre Classes | lit l'ancien regroupement, pas `regroupements_conseilles` |
| Planning | `/admin/operations/planning` (`?section=reportees`) | `admin_planning/` : `planning_page.dart` (387), `feuille_nouvelle_date.dart`, `feuille_reaffectation.dart`, `feuille_remplacant.dart`, `section_seances_reportees.dart` | `lister_planning_direction`, `lister_seances_reportees`, `fixer_nouvelle_date_seance`, `reaffecter_enseignant_classe` (liste `enseignants_pour_reaffectation`), `designer_remplacant_admin` (liste `remplacants_possibles_seance`), regarder la salle | branchée, barre Classes (deux liens) | doublon D7 avec Pilotage et l'Accueil ; c'est **le seul endroit** où l'on change l'enseignant d'une classe |
| Pilotage des horaires | `/admin/operations/pilotage` | `admin_pilotage/pilotage_page.dart` (637) | `pilotage_admin_page` ; « Choisir l'enseignant » ouvre la feuille de regroupement | branchée, barre Opérations **deux fois** (`admin_domaine.dart`, lignes 731 à 736) | doublon D7 |
| Offres (créneaux vitrines) | `/admin/operations/offres`, `/nouvelle` | `admin_offres/` (≈ 880) | `offres_admin`, `creer_offre_horaire`, `publier_offre_horaire`, `retirer_offre_horaire` | branchée, barre Opérations | rangée hors du domaine Classes |
| Demandes (ADM-06) | `/admin/operations/demandes` | `admin_demandes/demandes_page.dart` (799) | `demandes_en_attente`, `decider_demande` sur `matching_requests` et `teacher_student_assignments` (0 ligne) ; feuille des règles d'un élève (`poser_regle`) | hors barre, atteinte par l'Espace de traitement | quasi morte, mais porte 5 signaux en attente |
| Dossier de l'élève, placement | `/admin/eleves/:id` | `admin_personnes/dossier/section_placement_dossier.dart` | `classes_conseillees`, `placer_eleve`, `retirer_de_classe`, lien « Ouvrir la classe » | branchée (#742) | seconde porte de placement, face à celle de la fiche de classe |
| Inscriptions : accepter et placer, placer plusieurs | `/admin/inscriptions` | `admin_inscriptions/selecteur_classes.dart`, `panneau_decision.dart`, `panneaux_groupes.dart` | `accepter_et_placer`, `placer_plusieurs`, `classes_conseillees` | branchée (#738) | aucun |
| Fermetures du calendrier | `/admin/pedagogie/calendrier` | `admin_pedagogie_calendrier/` | `calendrier_ecole_*` ; une fermeture peut viser une classe (`portee = 'classe'`) | branchée | c'est la seule « pause de classe » qui existe, et elle ne se voit pas depuis la classe |
| Réglages de placement | Configuration › Fonctionnalités | `admin_configuration_fonctionnalites/ligne_placement_direct.dart` et voisins | mixité des enfants, photo obligatoire, placement direct par la famille | branchée | aucun |

Les tuiles de l'Accueil (`admin_tableau/bento_vivant.dart`) pointent encore vers d'anciennes adresses (inventaire des
surcouches) ; leur contenu exact n'est pas relu ici.

### 1.2 Les tables et les fonctions serveur

| Objet | Tables, fonctions | Ce qui marche | Ce qui manque ou fait doublon |
| :--- | :--- | :--- | :--- |
| Classe | `groupes` : `etat` ∈ {`en_attente_enseignant`, `active`}, fermeture par `ended_at` + `end_reason` obligatoire, `seuil_max` 1 à 6, `type_public`, `genre_public` (`hommes`, `femmes`, `indetermine`), `mixte`, `langue_code`, `niveau`, `programme_niveau_id`, `offre_id`, `nom_banque_id` (contraintes lues en production) | créer, fermer, capacité, nom automatique (`private.nom_classe_choisir`, 83 noms, `20261121100000`), numéro dans la famille de classes (`app_private.classes_numerotees`), N classes simultanées (aucune unicité sur l'horaire, R1) | aucun état « en pause », « complète », « pas encore commencée » ; aucune lecture de phase ni de signaux ; langue et niveau jamais saisis à la main |
| Créneaux | `groupe_creneaux` (jour, heure, durée 15 à 240, l'ancre comprise) ; `modifier_creneau_classe_admin` annule les séances à venir avec motif et les régénère (décision Q3 du 29/10) | plusieurs créneaux par classe (D2 du 29/10) | aucun contrôle de nuit à la création (non vérifié) |
| Appartenance | `groupe_membres` (`joined_at`, `left_at`, `left_by`, `left_reason`), une classe active par élève, plafond par déclencheur `groupe_membres_cap` | | aucun statut |
| Placement | `private.ge_placement_refus` (une seule règle : officiel, fermée, pleine, déjà en classe, public, genre, genre à régler, mixité des enfants, fratrie, photo, horaire) ; gestes `placer_eleve`, `placer_plusieurs`, `accepter_et_placer`, `retirer_de_classe`, `enregistrer_depart`, `annuler_depart` (socle : capacité, motif, clé, journal) ; anciennes portes `ajouter_eleve_groupe`, `retirer_eleve_groupe` retouchées pour lire la même règle (#734) ; le premier élève d'une classe vide fixe son genre (M4 bis, `20261210140000:201`) | en production | **deux portes pour placer, deux pour retirer** ; `enregistrer_depart` sans écran |
| Transfert, fusion | `transferer_eleve`, `fusionner_classes`, `membres_transferables`, `classes_cibles_fusion`, `apercu_fusion`, `historique_classe`, table `classe_mouvements` (`20261016100100`) ; gardes par capacité depuis #734 | atomiques, idempotentes, familles notifiées | **limités à la même famille de classes** (même instant, public, genre, langue, niveau) : aucun changement vers un autre horaire ou un autre niveau ; aucune scission |
| Création | `creer_groupe` (2 signatures), `creer_classe_creneaux_admin`, `creer_classe_depuis_regroupement`, `publier_groupe_depuis_offre` (aucun écran) | | 4 portes, garde rôle admin, aucune au socle |
| Enseignant | `affecter_enseignant_classe`, `affecter_enseignant_classe_c11bis`, `reaffecter_enseignant_classe` ; porte `app_private.verifier_affectation_enseignant` (genre, langue si la classe en a une, disponibilités, plafond d'heures, plafond de classes, chevauchement sur 52 semaines) | | 3 portes ; éligibilité sans la phase de recrutement (constat 1) |
| Propositions d'enseignants | `enseignants_pour` (ancien appariement), `enseignants_pour_classe`, `enseignants_pour_public`, `enseignants_pour_reaffectation`, `remplacants_possibles_seance`, `enseignants_conseilles` (moteur, 3 modes) | | 6 lectures pour une question ; le moteur n'est pas branché |
| Regroupements | `regroupements_c11bis_admin`, `regroupements_demandes_horaires_admin`, `classes_a_confirmer_admin`, `regroupements_conseilles` (moteur) | | 4 lectures ; l'écran lit la plus ancienne |
| Conseil de classes | `classes_conseillees` (moteur, élève vers classes), `profils_semblables` | branché pour le dossier, les inscriptions et la file vitrine | aucun moteur dans l'autre sens (« quels élèves pour cette classe ? ») ; `eleves_proposables_classe` sert encore à la fiche |
| Vitrine | `offres_horaires`, `demandes_horaires_famille` (source `offre`, `personnalisee`, `classe`), `vitrine_pour_eleve`, `choisir_carte_vitrine`, `choix_classe_vitrine`, `placer_choix_classe` | installées (#748, #749) | écran famille bloqué (constat 9) ; 0 donnée |
| Séance | `sessions` (états `planned`, `preflight`, `in_progress`, `ended`, `teacher_absent`, `student_absent`, `tech_failure`, `canceled_late`, `canceled` ; `motif_annulation`), `materialiser_seances_groupe`, clôture automatique | | aucun geste « annuler cette séance » ou « ajouter une séance » ; la clôture d'une classe annule ses séances sans motif |
| Report | `seances_reportees` (séance non tenue, nouvelle date fixée par la direction), `fixer_nouvelle_date_seance` | | aucun délai, aucun rappel, compteur non servi |
| Remplacement | `remplacements_seance`, `private.remplacement_rang`, alerte à toute l'équipe, fenêtre de 8 s, déroulé T+3, T+8, T+11 (`20261102500000`), `designer_remplacant_admin` (choix hors genre tracé), pré-alerte `se_declarer_pret_remplacement` | conforme à `DECISION-REMPLACEMENT-2026-11-07.md` | la pré-alerte « prêt » est encore un second circuit (dette du 07/11) |
| Pause, vacances | `calendrier_ecole` (portée école, tranche ou classe), `seances_fermees`, `pauses_eleve` (`20261123910000`) | | rien côté classe |
| Notifications | `private.notifier_classe` et déclencheurs différés (`20261027120000`) : `classe_creee`, `eleve_inscrit`, `eleve_retire`, `enseignant_affecte`, `enseignant_change`, `creneau_change`, `seance_annulee`, `seance_deplacee`, `seance_reportee`, `classe_supprimee`, `classe_changee`, `remplacement_*` | élèves, tuteurs du foyer, enseignant (et l'ancien pour un changement) | |
| Journal | `private.ge_journal` (`cible_type`, `cible_id`) ; `classe_mouvements` | | les gestes de classe hors socle n'y écrivent pas |
| Capacités | `classes.voir`, `classes.placer`, `classes.transferer`, `classes.gerer` (`20261210115000_ge_socle.sql`, lignes 195 à 198) | | aucune capacité pour les séances (reprogrammer, désigner un remplaçant) |
| Évaluation | `classes_evaluation` (décision E1 : objet à part) | | PR #739 ouverte, rien en production |

### 1.3 Doublons et surcouches à faire disparaître dans ce chantier

| # | La même chose | Aujourd'hui | Ce qui reste |
| :- | :--- | :--- | :--- |
| C1 | Placer un élève | `placer_eleve` (dossier) et `ajouter_eleve_groupe` + `eleves_proposables_classe` (fiche de classe) | un geste, `placer_eleve`, depuis le dossier de l'élève et depuis le dossier de la classe |
| C2 | Retirer un élève | `retirer_de_classe` et `retirer_eleve_groupe` | `retirer_de_classe` |
| C3 | Créer une classe | `creer_groupe`, `creer_classe_creneaux_admin`, `creer_classe_depuis_regroupement`, `publier_groupe_depuis_offre` | un geste `creer_classe` au socle, avec une origine (main, regroupement, proposition du moteur, offre) |
| C4 | Affecter ou changer l'enseignant | 3 fonctions, 2 écrans (Classes à ouvrir et Pilotage, Planning) | un geste `changer_enseignant_classe` ; depuis le dossier de la classe |
| C5 | Proposer des enseignants | 6 lectures | `enseignants_conseilles` (création, réaffectation, remplacement) |
| C6 | Regrouper les demandes | 4 lectures | `regroupements_conseilles` |
| C7 | Horaires de la semaine | Planning, Pilotage, bloc de l'Accueil | une liste de classes avec une vue « par horaire », une page Séances |
| C8 | Liste des classes | `classes_admin_page` (liste) et `groupes_admin` (fiche) | une lecture à curseur |
| C9 | Demandes des familles sur l'horaire | ADM-06 hors barre | un signal sur le dossier de l'élève et de la classe |

Les fonctions serveur remplacées **ne sont pas supprimées** : elles ne sont plus appelées par aucun écran, et leur
liste attend une décision (règle : un `DROP` s'arrête et se présente au directeur).

## 2. Les objets et leurs états

Même règle que pour l'élève : **une phase** (une seule valeur, calculée par le serveur, qui range la classe dans une
liste) et **des signaux** (plusieurs à la fois, chacun avec le geste qui le lève). L'erreur à ne pas refaire : une
pastille qui mélange « où en est la classe » et « ce qui demande une action ». « Complète » n'est pas une phase : une
classe pleine est une classe active qui a un signal.

### 2.1 Phase d'une classe

| Phase | Sens | Calcul proposé (serveur) | Entrée | Sortie |
| :--- | :--- | :--- | :--- | :--- |
| À ouvrir | une proposition, pas encore une classe : regroupement prêt, proposition du moteur, créneau vitrine qui atteint le minimum | `regroupements_conseilles` (état `prete`, `prete_avec_ecarts`) ; ce n'est **pas** une ligne de `groupes` | demandes | « Créer la classe » |
| Sans enseignant | classe créée, personne pour enseigner | `etat = 'en_attente_enseignant'` | création | affectation |
| Pas encore commencée | enseignant affecté, aucune séance tenue | `active` et aucune séance `ended` | affectation | première séance tenue |
| Active | la classe vit | `active` et au moins une séance tenue | première séance | pause, fermeture |
| En pause | une fermeture du calendrier vise la classe aujourd'hui (vacances de la classe, Ramadan, absence longue) | `private.jour_ferme_pour_classe` (existe) | fermeture | fin de la fermeture |
| Fermée | sortie de la vie, avec une nature et un motif : fusionnée, faute d'élèves, scindée, fin, erreur | `ended_at` posé | geste daté | aucune (§7 bis, AR7) |

Priorité quand deux faits se superposent : Fermée, puis En pause, puis Sans enseignant, puis Pas encore commencée,
puis Active.

### 2.2 Signaux d'une classe

Pleine · Places libres (n) · Vide · Sous le minimum · Sans enseignant depuis n jours · Enseignant absent aujourd'hui,
remplacement non pourvu · Séances à reprogrammer (n) · Genre à régler (classe non vide, genre indéterminé, non mixte) ·
Le premier élève fixera le genre (classe vide) · Classe d'enfants mixte fermée (réglage éteint) · Langue de cours à
poser · Étape à poser, élèves sans étape · Choix de familles en attente (n demandes « classe ») · Une famille dit que
l'horaire ne convient pas (n) · Enseignant hors des enseignants recrutés (constat 1, pour les classes déjà
attribuées).

Jamais dans un signal de classe : l'argent d'une famille, un motif d'absence, un signalement sur un enfant, une note
interne (règle du moteur, `MOTEURS.md` §1.5).

### 2.3 Séance (couche de lecture sur les états existants)

| Phase de la séance | États du serveur | Signaux |
| :--- | :--- | :--- |
| Prévue | `planned`, `preflight` | remplacement en cours, remplaçant désigné, fermée par le calendrier |
| En cours | `in_progress` | remplacée |
| Tenue | `ended` | présents (n), point de fin de séance manquant |
| Non tenue par l'académie | `teacher_absent`, `tech_failure` | à reprogrammer, puis reprogrammée le … |
| Annulée | `canceled`, `canceled_late` | motif (obligatoire désormais, AR6) |

`student_absent` n'est jamais posé (étude des élèves, §2) : l'absence d'un élève se lit sur la présence, pas sur
l'état de la séance.

### 2.4 Place

Une place = capacité de la classe moins ses élèves actifs. Elle n'est **jamais réservée** : un choix de famille dans
la vitrine ne garde pas de place, le verrou se prend au placement (VT-1, VT-4). La famille ne voit jamais un nombre de
places (R11, VT-4) ; la direction le voit.

### 2.5 Enseignant attitré

Un par classe (`groupes.teacher_id`). Éligible si la porte le dit (genre, langue, disponibilités, plafonds,
chevauchement) **et, proposé ici, s'il n'est pas un candidat encore en recrutement** (§7 bis, AR2). Le changement
est daté, motivé, notifié à l'ancien, au nouveau et aux familles. L'historique daté des titulaires n'existe pas
comme table (non vérifié ailleurs) : le journal des gestes en tiendra lieu.

### 2.6 Remplaçant

Par séance seulement ; la règle unique est `DECISION-REMPLACEMENT-2026-11-07.md` (toute l'équipe alertée, rang
genre puis langue, fenêtre de 8 s, une minute jusqu'à la classe). Le dossier de la classe montre les remplacements ;
il ne crée aucun second circuit.

### 2.7 Classe d'évaluation

Objet à part (`classes_evaluation`, décision E1 du 29/11), avec sa salle, ses outils et ses évaluateurs. Pour la
direction, elle apparaît dans le domaine Classes comme une vue de la même liste ; ses gestes et ses écrans
appartiennent aux lots `V2-S-EVALUATION` et `V2-E-EVALUATION` (`GESTION-ELEVES/EVALUATION.md`), pas à ce chantier.

## 3. Les situations : déclencheur, geste, conséquences

Légende « Serveur » : **oui** = geste en production ; **partiel** = existe avec un trou nommé ; **non** = rien.
« Famille et enseignant » dit ce qu'ils reçoivent aujourd'hui (notifications de `20261027120000` et écrans).

| # | Situation | Qui décide | Serveur | Conséquences (classe, élèves, argent) | Famille et enseignant | Trou principal |
| :- | :--- | :--- | :- | :--- | :--- | :--- |
| 1 | Créer une classe depuis un regroupement de demandes | direction | oui (`creer_classe_depuis_regroupement`, clé d'idempotence, demandeurs intégrés, fratrie vérifiée) | classe sans enseignant ; demandes passées à « classe validée » | famille : « Votre classe a été validée » ; enseignant : rien avant l'affectation | lit l'ancien regroupement ; garde rôle admin ; aucun journal |
| 2 | Créer une classe depuis une proposition du moteur (prête, prête avec écarts, compléments) | direction | **non** (lecture installée, aucun écran, aucun geste ; prévu dans `V2-VITRINE-SUITE`) | | | geste avec aperçu ajustable avant création (F12 de la stratégie du 12/11) |
| 3 | Une famille choisit dans la vitrine une carte « Une place vous attend » | famille demande, direction place | oui côté direction (`placer_choix_classe`, VT-D) | ce n'est pas une création : la demande vise une classe existante ; sur un créneau sans classe, la demande va au regroupement (1 ou 2) | famille : écran bloqué (VT-F) | levée de la zone `parcours_offres` |
| 4 | Créer une classe à la main (sans demande) | direction | partiel (`creer_classe_creneaux_admin` : public, genre, fuseau, créneaux, durées, capacité, nom de la banque) | **ni langue ni niveau** ; « exactement 4 pour des débutants » (réglage `groupe.capacite_debutant`) n'est lu par aucune création | aucune notification tant qu'il n'y a ni élève ni enseignant | langue et niveau à la création ; capacité des débutants |
| 5 | Ouvrir une classe depuis une offre publiée qui atteint le minimum | direction | partiel (`publier_groupe_depuis_offre`, aucun écran) | `groupes.offre_id` jamais posé (0 sur 23) | | une seule porte de création (C3) |
| 6 | Fixer l'horaire et le fuseau | direction | oui (créneaux dans le fuseau de la classe ; aperçu chez la famille et heure de La Mecque) | l'heure de la famille suit les saisons (`apercu_offre_horaire`) | famille : heure chez elle | contrôle de nuit à la création non vérifié (le moteur, lui, l'applique : D8) |
| 7 | Changer un créneau d'une classe qui a des élèves | direction | oui (`modifier_creneau_classe_admin`, motif ; séances à venir annulées puis régénérées) | chevauchement de l'enseignant vérifié ; R5 pour les élèves non vérifié | famille et enseignant : `creneau_change` | aucun aperçu des familles qui ne pourront plus venir ; aucun journal |
| 8 | Attribuer un enseignant à une classe sans enseignant | direction | oui, par deux portes (`affecter_enseignant_classe_c11bis`, `affecter_enseignant_classe`) et une liste ancienne (`enseignants_pour_public`) | la classe passe à « active » | famille : « enseignant affecté » et début des cours ; enseignant : notification et « Me présenter » (`attente_classe`) | **448 comptes éligibles pour 4 recrutés** ; moteur non branché |
| 9 | Changer l'enseignant attitré (départ, faute, demande) | direction | oui (`reaffecter_enseignant_classe`, motif) | séances futures au nouvel enseignant | familles : `enseignant_change` ; ancien et nouvel enseignant prévenus | seulement depuis Planning ; pas d'historique daté ; avertissements avant perte de la classe absents (A2 de `REGLES-NOUVELLES.md`) |
| 10 | Remplacer l'enseignant pour une séance (absence prévenue) | enseignant déclare ; règle ; direction peut désigner | oui | remplaçant pour cette séance seulement | familles prévenues ; cahier du remplaçant | paie du remplaçant (P4, P5) : ne pas toucher sans décision |
| 11 | Titulaire absent au début de la séance | automatique (T+3, T+8, T+11) | oui | la séance n'est jamais annulée pour cela | familles : « restez dans la salle » | — |
| 12 | Séance non tenue (personne n'a remplacé) | automatique, puis direction fixe la nouvelle date | oui (`fixer_nouvelle_date_seance`) | 7 en attente, aucune datée | famille : `seance_reportee`, puis `seance_deplacee` | compteur non servi, aucun délai, aucun rappel |
| 13 | L'enseignant quitte la classe pour de bon | direction | partiel (réaffectation à la main) | | | retrait automatique après 14 jours non codé (étude des élèves, n° 19) |
| 14 | Remplir la classe depuis le dossier d'un élève (classes conseillées) | direction | oui (`placer_eleve`, `classes_conseillees`) | premier élève d'une classe vide : il fixe son genre (M4 bis) | famille et enseignant : `eleve_inscrit` | **parité de la photo** (constat 2) ; 12 enfants sur 12 refusés aujourd'hui |
| 15 | Remplir la classe depuis la classe (« Placer un élève ») | direction | partiel (ancienne porte `ajouter_eleve_groupe` et liste `eleves_proposables_classe`) | | idem | aucun moteur « élèves conseillés pour cette classe » ; aucun journal ; doublon C1 |
| 16 | Placer plusieurs élèves semblables d'un coup | direction | oui (`placer_plusieurs`, depuis Inscriptions) | chaque placement refusé n'annule pas les autres | idem | `profils_semblables` non branché dans la classe |
| 17 | Retirer un élève d'une classe (sans départ) | direction | oui, par deux portes | l'élève redevient « accepté, sans classe » ; argent : A2 et A3 du 28/11 (mois commencé dû) | famille : `eleve_retire` | doublon C2 |
| 18 | Transférer vers une classe parallèle (même famille de classes) | direction | oui (`transferer_eleve`, fratrie, genre, photo vérifiés depuis #734) | même prix (A3) | famille : écran de résultat (`suivi_demandes`) | aucun journal de geste |
| 19 | Changer de classe vers un autre horaire ou un autre niveau | direction, ou demande de la famille | **non** (le transfert exige la même famille de classes) | contournement : retirer puis placer, deux notifications contradictoires | | geste `changer_de_classe` (A3 : même prix, aucune nouvelle facture) |
| 20 | Fusionner deux classes | direction | oui (`fusionner_classes` : même famille de classes, source fermée, séances futures annulées, refus si fratrie ou genre) | l'enseignant de la source est libéré | familles : `classe_changee` | seulement à l'identique de clé |
| 21 | Scinder une classe (âges trop éloignés, trop d'élèves pour un horaire) | direction | **non** | | | geste atomique : créer une classe et y transférer une sélection |
| 22 | Classe sous le minimum, dissolution | direction | **non** (aucun signal) | 3 classes sur 4 sous 3 élèves | | signal ; minimum à trancher (§7, D1) |
| 23 | Classe vide | — | partiel | la classe vide génère encore des séances : elle porte 2 séances non tenues reportées | l'enseignant se connecte pour personne | §7 bis, AR5 |
| 24 | Mettre une classe en pause (vacances de la classe, absence longue de l'enseignant) | direction | partiel (fermeture du calendrier de portée « classe », dans Pédagogie ; 0 saisie) | aucune phase « en pause » ; facture et paie pendant la fermeture : non décidées pour une classe | famille : non vérifié | geste depuis la classe ; §7, D3 |
| 25 | Vacances de l'académie (Aïd, fermeture générale) | direction | oui (portée école ou tranche ; `calendrier_seances_concernees`) | séances fermées (sort exact non vérifié) | | preuve du directeur (lot 2 du programme) |
| 26 | Ramadan | direction | un interrupteur seulement (étude des élèves, n° 25) | aucun horaire de Ramadan | | hors de ce chantier |
| 27 | Fermer une classe (fin, faute d'élèves, erreur) | direction | oui (`cloturer_groupe`, motif) | élèves sortis de la classe ; séances à venir annulées **sans motif** (82 en production) ; séances reportées perdues pour les partis (V7) | famille : `classe_supprimee` | nature de la fermeture ; motif sur les séances ; argent du mois (§7, D4) |
| 28 | Rouvrir une classe fermée par erreur | direction | **non** | | | §7 bis, AR7 (on ne rouvre pas) |
| 29 | Classes simultanées (N classes de même horaire et catégorie) | règle | oui (R1, numéro R16, remplissage d'abord R2) | | famille : un créneau, jamais le nombre de classes parallèles | — |
| 30 | Mixité des enfants | super administrateur | oui (réglage éteint ; une classe d'enfants mixte refuse tout placement) | aucune classe d'enfants mixte ouverte | | — |
| 31 | Le premier élève fixe le genre d'une classe vide | règle (M4 bis) | oui | **le nom de la banque, choisi à la création dans les deux listes, n'est pas revu** : une classe de filles peut porter un nom masculin | | §7 bis, AR3 |
| 32 | Nommer, renommer une classe | serveur nomme, direction renomme | oui (banque de 83 noms installée le 08/11 ; refus `nom_classe_deja_pris` ; repli « Classe N ») | | le nom et le titre de l'enseignant (R16) | la liste se dit encore « proposition » alors que le directeur dit l'avoir validée (`ALERTE-LOTS-NON-LIVRES-2026-11-08.md`) : écrire la validation |
| 33 | Ouvrir une classe d'évaluation | direction, évaluateurs délégués | non en production (PR #739) | objet à part, aucune facture ni paie automatique (E3) | | lots `EV-*` |
| 34 | Une famille dit que l'horaire ne lui convient pas | famille (`signaler_horaire_insatisfait`) | partiel (arrive dans ADM-06) | 5 en attente depuis le 23/11 | | signal sur les dossiers, geste n° 19 |
| 35 | Classe sans enseignant qui a déjà des élèves (pénurie, R7) | direction | oui (état) | A8 (aucune facture avant la première séance) sans trace dans la facturation | famille prévenue sans délai inventé | §7, D2 |
| 36 | Un enfant de la classe atteint 18 ans | direction (V5) | **non** | l'élève devient adulte : la classe d'enfants le refuse ensuite (`type_incompatible`) | | geste n° 19 |
| 37 | Changer la capacité d'une classe | direction | oui (`modifier_groupe`) | baisse sous l'effectif : non vérifié | | — |
| 38 | Un candidat pas encore recruté reçoit une classe | direction, par erreur | **permis aujourd'hui** | | la famille reçoit un enseignant qui n'a pas fini son recrutement | §7 bis, AR2 |

## 4. La console

### 4.1 La barre latérale : le domaine Classes, pas un domaine de plus

Le domaine Classes existe déjà (capacité `classes.voir` ; sous-liens Classes, Classes à ouvrir, Planning, Séances
reportées). Proposition, chaque sous-lien avec son compteur servi par le serveur :

| Sous-lien | Ouvre | Compteur | Remplace |
| :--- | :--- | :--- | :--- |
| Classes | la liste, vue « Ouvertes » | classes à surveiller (au moins un signal) | `/admin/operations/groupes` ; Pilotage devient sa vue « Par horaire » |
| À ouvrir | propositions du moteur, regroupements, choix des familles | propositions prêtes + choix en attente | `/admin/operations/regroupements` |
| Séances | la semaine, à reprogrammer, remplacements | séances à reprogrammer + remplacements non pourvus | `/admin/operations/planning` et le lien « Séances reportées » |
| Créneaux vitrine | les offres | créneaux en brouillon | `/admin/operations/offres` (sort d'Opérations) |

Toucher « Classes » ouvre toujours la liste, barre réduite comprise. Les classes d'évaluation sont une vue de la liste
quand leur lot existe. L'entrée « Pilotage des horaires » en double disparaît d'Opérations.

Adresses proposées : `/admin/classes`, `/admin/classes/:id`, `/admin/classes/a-ouvrir`, `/admin/classes/seances`,
`/admin/classes/creneaux`. Chaque ancienne adresse redirige vers la nouvelle **pour toujours** : des notifications déjà
écrites en base portent les anciennes adresses (`notifications_supabase.dart`, lignes 116 à 141, relevé de
l'inventaire). La route prend son vrai domaine : la traduction `domaineAffiche` disparaît pour les classes.

### 4.2 La page Classes (liste d'abord)

Format des listes de bureau déjà adopté par Classes le 01/11 (`DECISION-LISTES-2026-10-23.md` §5 quater) : pleine
largeur, lignes en cartes, tête réduite (titre, icône filtre, une action pleine « Créer une classe »), filtres repliés
en panneau, puces des filtres actifs, en-têtes de colonnes seuls collés, une seule barre de défilement, au moins 10
lignes visibles à 1440 × 900.

- **Colonnes** : nom et numéro (R16) avec la pastille de phase dessous ; public et genre (« Garçons », « Filles »,
  « Femmes », « Hommes », « Mixte ») ; jours et heure (heure de la classe, et chez la personne qui regarde) ;
  enseignant (ou « Sans enseignant ») ; élèves « 3 / 5 » ; étape ; signaux en mots courts.
- **Vues** : Ouvertes (par défaut), Sans enseignant, Places libres, Sous le minimum, À surveiller, Par horaire (ex-Pilotage :
  par horaire et catégorie, classes, remplissage, demandes en attente, enseignants libres ou manquants, R19), Fermées,
  Toutes.
- **Filtres** (panneau) : public, genre, langue, jour, heure, fuseau, enseignant, étape, remplissage.
- **Recherche serveur** : nom, numéro, titre ou nom de l'enseignant.
- **Sélection multiple** : aucune tant qu'aucune opération groupée serveur n'existe sur des classes (règle 6 des
  listes).
- Pagination par curseur, compteur « 1-50 sur n », retour d'un dossier à la même position.

### 4.3 Le dossier d'une classe (une page, jamais une fenêtre par-dessus)

Au bureau, une page de la coquille ; au téléphone, une page entière avec retour au même endroit de la liste. Aucune
feuille du bas au-dessus de 840 px (règle du chantier des élèves). De haut en bas :

1. **En-tête** : nom et numéro, pastille de phase, public, genre, langue, étape, jours et heures (heure de la classe,
   heure de La Mecque, heure de la personne qui regarde), enseignant attitré (lien vers son dossier), élèves « n /
   capacité », date de création. Action principale : « Placer un élève ». Menu « … » : les autres gestes.
2. **Signaux**, chacun avec son geste : « 2 séances à reprogrammer · Fixer les dates », « Sous le minimum · Voir les
   classes de même horaire », « Langue de cours à poser · Poser », « Genre fixé par le premier élève ».
3. **Élèves** : photo, prénom et nom (lien vers le dossier de l'élève), marque de famille (« Famille X · 3 », lien vers
   la page Famille), phase, présence des quatre dernières séances, étape. Gestes de ligne : ouvrir le dossier,
   changer de classe, retirer de la classe, dater l'entrée d'étape. Sous la liste : « Élèves conseillés pour cette
   classe » (moteur inverse, §6), chacun avec « Placer ».
4. **Enseignant** : titulaire, depuis quand, charge (classes sur le maximum), prochaine séance, remplacements
   récents. Gestes : « Changer d'enseignant » (moteur `enseignants_conseilles`, mode réaffectation), « Écrire ».
5. **Séances** : en tête, les séances à reprogrammer ; puis les quatre prochaines semaines ; puis les passées (tenue,
   non tenue, annulée, remplacée, présents). Gestes par séance : désigner un remplaçant, regarder la salle (pendant
   la séance), fixer la nouvelle date, annuler (motif).
6. **Pédagogie** : étape et lien vers le plan (lot 5 du programme, hors de ce chantier), cahiers et comptes rendus,
   partage, prière, sourates : les blocs existants, déplacés, pas recopiés.
7. **Demandes et vitrine** : choix de familles qui visent cette classe, signaux « horaire ne convient pas ».
8. **Journal** : un seul fil daté (geste, auteur, motif) lu dans `private.ge_journal` (cible « classe »),
   `classe_mouvements` et `remplacements_seance`.
9. **Réglages**, en dernier : capacité, nom, créneaux et genre, langue, mixité, observation ; « Fermer la classe »,
   destructif, séparé.

### 4.4 Ce que ce chantier remplace (aucune page à côté d'une ancienne)

| Ancien | Nouveau | Dans quel lot |
| :--- | :--- | :--- |
| Liste de `groupes_page.dart` | page Classes | CL-6 |
| `FicheClasseAdminPage`, feuilles `_FeuilleAjout`, `_FeuilleCreation` | dossier d'une classe, « Placer un élève », « Créer une classe » | CL-7 |
| `admin_pilotage/pilotage_page.dart`, `pilotage_libelles.dart` | vue « Par horaire » de la liste | CL-6 |
| `admin_planning/planning_page.dart`, `section_seances_reportees.dart` (les feuilles sont réutilisées) | page Séances | CL-8 |
| `admin_regroupements/regroupements_page.dart` (la file des choix VT-D est réutilisée) | page À ouvrir | CL-9 |
| `admin_offres/` sous Opérations | Créneaux vitrine sous Classes (déplacement, même écran) | CL-10 |
| `admin_demandes/demandes_page.dart` (ADM-06) | signaux sur les dossiers ; la feuille des règles d'un élève va au dossier de l'élève d'abord | CL-11 |

L'agent de chaque lot choisit entre corriger le fichier sur place et écrire une page neuve (invariant du 29/11) ; s'il
écrit une page neuve, il supprime l'ancien fichier et redirige l'adresse dans la même PR, avec la liste des fichiers
supprimés, et met à jour la navigation des tests.

## 5. Ce que voient l'enseignant et la famille (seulement ce qui change)

**La famille** ne voit jamais un autre enfant, un effectif, un nombre de places, le nombre de classes parallèles ni
son rang (R11, R16, VT-4). Un enfant de 6 à 9 ans ne reçoit aucune notification. Ce qui change pour elle :
- un **changement de classe** vers un autre horaire (geste nouveau) se lit sur l'écran de résultat qui existe pour le
  transfert et la fusion (`suivi_demandes`) : nouvelle classe, titre de l'enseignant, nouvel horaire chez elle, date
  d'effet ; une seule notification, jamais « retiré » puis « inscrit » ;
- une **pause de classe** se dit « Pas de cours du … au … » dans la classe de l'enfant (`classe_tuteur`) ;
- une **séance reprogrammée** dit sa nouvelle date (existe : `seance_deplacee`) ;
- une **classe fermée** dit que l'enfant attend une nouvelle classe et rouvre le choix de créneau (vitrine, quand
  VT-F sera levé).

**L'enseignant** ne voit ni l'argent des familles ni ses montants (décision du 22/10 : pourcentages seulement). Ce qui
change pour lui :
- il ne reçoit une classe que s'il est recruté (AR2) ;
- une classe vide ne le convoque plus devant une salle vide (AR5) ;
- une scission ou un changement de classe d'un élève lui arrive par les notifications existantes (`eleve_inscrit`,
  `eleve_retire`) ; un changement d'enseignant par `enseignant_change`.

## 6. Ordre des chantiers

Serveur d'abord, puis écrans ; une étape, une PR ; quatre agents au plus, zones séparées
(`DECISION-QUATRE-AGENTS-2026-11-02.md`) ; les agents ouvrent les PR, le pilote fusionne et installe.

| # | Lot | Contenu | Zone | Dépend de | Supprime ou redirige | Modèle | Relecture Fable |
| :- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 0 | CL-DECISIONS | Réponses du directeur au §7 ; le pilote retient ou change le §7 bis ; la validation de la liste des noms est écrite dans `NOMS-CLASSES-LISTE-A-VALIDER-2026-11-08.md` | directeur, pilote | — | — | — | — |
| 1 | CL-S1 CORRECTIFS | (a) le moteur lit la même photo que la porte, test de parité étendu à la photo ; (b) un candidat en recrutement n'est éligible ni dans la porte ni dans le moteur (AR2) ; (c) nom de la banque revu quand le premier élève fixe le genre (AR3) | serveur | AR2, AR3 | — | Sonnet | non |
| 2 | CL-S2 LECTURES | phase et signaux (§2), `lister_classes` à curseur (recherche, filtres, vues, « par horaire » en relisant `pilotage_admin_page`), `dossier_classe` (une lecture), compteurs de la barre (remplit les `NULL`), moteur inverse `eleves_conseilles_classe` (le cœur `private.moteur_classer` appelé pour chaque élève sans classe, une seule classe cible ; aucune règle nouvelle) | serveur | CL-S1 | — | Sonnet | non |
| 3 | CL-S3 GESTES | gestes au socle (capacité, motif, clé, journal, notification, réponse uniforme, catalogue IA) qui enveloppent l'existant : `creer_classe` (origines main, regroupement, proposition, offre ; langue et niveau ; capacité des débutants), `changer_enseignant_classe`, `regler_classe` (nom, capacité, langue, genre, mixité), `modifier_creneaux_classe`, `fermer_classe` (nature, motif posé sur chaque séance annulée), `fixer_date_seance`, `designer_remplacant` ; capacité `seances.gerer` (AR12) ; les anciennes fonctions continuent de répondre | serveur | CL-S2 | — | Sonnet | **oui** (gestes irréversibles, séances) |
| 4 | CL-M MAQUETTES | liste, dossier, séances, à ouvrir ; 390, 1280, 1440 ; arabe | pilote | §7 bis | — | pilote | — |
| 5 | CL-E1 BARRE | §4.1 ; compteurs ; Créneaux vitrine sous Classes ; entrée Pilotage en double retirée ; routes `/admin/classes…` et redirections | écran | CL-S2 | cibles de barre vers les anciennes adresses | Haiku ou Sonnet | non |
| 6 | CL-E2 LISTE | page Classes (§4.2), vue « Par horaire » | écran | CL-S2, CL-E1, CL-M | liste de `groupes_page.dart`, `pilotage_page.dart`, `pilotage_libelles.dart` ; `/admin/operations/groupes` et `/admin/operations/pilotage` redirigées | Sonnet | non |
| 7 | CL-E3 DOSSIER | dossier d'une classe (§4.3), « Placer un élève » par le moteur inverse, gestes de CL-S3 | écran | CL-S3, CL-E2, CL-M | `FicheClasseAdminPage`, `_FeuilleAjout`, `_FeuilleCreation`, `core/admin/personnes_proposables.dart` s'il n'a plus d'appelant, repli `CreationClasseParServiceGroupes` ; `/admin/operations/groupes/:id` redirigée | Sonnet | non |
| 8 | CL-E4 SÉANCES | page Séances : semaine, à reprogrammer, remplacements | écran | CL-S3, CL-M | `planning_page.dart`, `section_seances_reportees.dart` ; `/admin/operations/planning` redirigée | Sonnet | non |
| 9 | CL-E5 À OUVRIR | = `V2-VITRINE-SUITE` élargi (même lot, pas un second) : `regroupements_conseilles`, création depuis une proposition avec aperçu ajustable, file des choix existante | serveur + écran | CL-S3 | lecture `regroupements_c11bis_admin` par l'écran, `regroupements_page.dart` ; `/admin/operations/regroupements` redirigée | Sonnet | non |
| 10 | CL-E6 CRÉNEAUX | déplacement de `admin_offres/` sous Classes, redirections | écran | CL-E1 | `/admin/operations/offres` redirigée | Haiku | non |
| 11 | CL-S4 GESTES NOUVEAUX | `changer_de_classe` (tout horaire ou niveau, A3), `scinder_classe` (créer et transférer une sélection, atomique), `annuler_seance` (motif), pause de classe depuis la classe (enveloppe de la fermeture du calendrier), classe vide sans séance (AR5) | serveur | CL-S3, **§7 D3, D4** | — | Sonnet | **oui** |
| 12 | CL-MENAGE ET PREUVES | ADM-06 retirée (après le déplacement de la feuille des règles d'un élève) ; tuiles de l'Accueil repointées ; liste des fonctions serveur sans appelant (sans `DROP`) ; mesures 1280, 1366, 1440 et 390, captures `docs/current/captures/E2E/CL-n/`, cinq états, arabe | pilote | tous | `demandes_page.dart`, `/admin/operations/demandes` redirigée | Haiku | — |

Ce qui peut commencer sans réponse du directeur : CL-S1 (sur le feu vert du pilote pour AR2 et AR3), CL-S2, CL-S3,
CL-M, CL-E1 à CL-E3. CL-S4 attend D3 et D4. Rien ne touche la paie.

La vitrine et le moteur d'offre ont leurs propres lots (VT-F, OF-S1 à OF-S4, OF-E1, OF-E2), décrits à la fin de
`MOTEUR-OFFRE.md`. Ils partagent la zone serveur avec CL-S1 à CL-S4 : un seul agent serveur à la fois sur
`supabase/**`, dans cet ordre conseillé (refait à la relecture) : CL-S1, **OF-S1** (l'offre et la liste « Entretiens à
faire en premier » : seul moyen d'ouvrir une classe de filles ou de femmes), **OF-S3** (les vœux précis : 0 vœu
d'horaire pour 11 élèves, le moteur range du vide), CL-S2, OF-S4, CL-S3, CL-S4, et OF-S2 (performance) en dernier, sauf
si une mesure réelle dépasse le budget : avec 4 classes et aucun créneau publié, les 290 ms ne se voient que sur 500
classes fictives. VT-F peut partir dès la levée de la zone, en parallèle (zone écran séparée).

Ce qui était trop tôt ou trop tard dans la première version : la performance passait avant toute donnée réelle ; la
liste des entretiens attendait OF-E1, après quatre lots serveur ; les vœux précis venaient après le moteur qui en a
besoin. Une chose risquée reste tôt, et c'est voulu : CL-S1 (b) retire l'éligibilité aux candidats non recrutés ; elle
ne touche aucune classe déjà tenue (un seul recruté en tient une, les autres classes gardent leur enseignant et
reçoivent un signal). Et AR15 change la porte du placement : c'est du code, à livrer avec le réglage du moteur, dans
CL-S1, pas à part.

Aux petits modèles (Haiku) : CL-E1 si le pilote fournit le contrat de barre, CL-E6, le ménage, les clés de traduction
(français, arabe, anglais, compétence `mots-rewayah`), les captures et les mesures. Sonnet pour la construction ; le
pilote pour les contrats serveur-écrans et la vérification ; Fable pour CL-S3 et CL-S4 seulement.

Articulation avec l'existant : ce chantier contredit la règle « aucune nouvelle règle » du plan Boucle 1, jamais clos ;
la demande du directeur du 29/11 prévaut, et c'est dit ici. Il ne relance rien de `REPRISE-PROGRAMME-PEDAGOGIQUE.md`
(le plan daté d'une classe est le lot 5 du programme) et ne touche pas aux lots d'évaluation.

## 7. Décisions qui attendent le directeur

Seulement l'argent, la paie, les règles pédagogiques, et ce qu'une décision datée interdit de trancher seul. Le
directeur peut répondre « d'accord » ou changer une ligne.

- **D1. Le minimum d'une classe** (`REGLES-NOUVELLES.md` L2 : 3 dans les tarifs et le guide, 4 dans le programme ; le
  réglage de production vaut 4 ; V8 du 28/11 parle d'alerte sous 3). *Recommandé : 4 reste la cible et la valeur du
  guide ; alerte de maintien sous 3 (V8) ; mais le seuil auquel on **ouvre** est une autre question, D13.*
- **D2. Le premier mois d'une classe pas encore commencée ou sans enseignant** (A8 du 28/11 : aucune facture avant la
  première séance ; règle du 23/11 : payer avant le premier cours ; A8 n'est pas codé). *Recommandé : le paiement peut
  être demandé avant (23/11), mais le mois facturé commence à la première séance tenue de la classe.*
- **D3. La pause d'une classe** (fermeture qui vise une classe : vacances de la classe, absence longue de
  l'enseignant) : facture des familles et paie de l'enseignant. *Recommandé : les séances fermées ne sont ni
  facturées ni payées (comme la pause d'un élève, A1, et les fermetures, P9) ; le prorata compte les séances prévues
  du mois.*
- **D4. La fermeture d'une classe en cours de mois** (faute d'élèves, enseignant parti sans successeur). *Recommandé :
  les séances non tenues du mois sont rendues selon la règle unique de remboursement du 23/11
  (`private.fn115c_montant_propose`) ; aucune règle nouvelle.*
- **D5. Changement d'enseignant et remplacement, lignes ouvertes de `REGLES-NOUVELLES.md`** : avertissements avant la
  perte d'une classe (A2), absence prévenue et non-retour (A3), perte d'une classe sans perte de l'accès (A4), paie du
  remplaçant (P4), montant minimum versé au remplaçant (P5), classe reçue en cours de mois (P6). Ce chantier n'écrit
  aucune ligne de paie. *Recommandé : garder les règles écrites (47 %, par élève présent et par heure, versée par
  séance) et corriger le guide ; A2 : une alerte à la direction au troisième remplacement non prévenu en 30 jours,
  jamais de retrait automatique ; A3 : remplaçant temporaire, la direction décide au non-retour ; A4 : conforme.*
- **D6. L'arabe comme langue de cours** (`REGLES-NOUVELLES.md` L1), à trancher avant que la langue de cours d'une classe
  devienne obligatoire (AR4). *Recommandé : garder la décision du 22/10 (l'arabe n'est pas une langue de cours) et
  corriger le guide.*
- **D7. Lever la zone interdite `lib/features/parcours_offres`.** *Décidé par le directeur le 29/11 à 19 h UTC
  (« oui ») ; reste à faire par lui : la ligne de `zones_apres.sh` (le garde-fou refuse qu'un agent la change).*
- **D8. La classe de débutants à exactement 4 élèves** (stratégie du 12/11, F10, « arbitré » par l'architecte, réglage
  présent mais lu par personne). *Recommandé : oui, appliqué à la création et dans le moteur.*
- **D9. Compter les candidats qui attendent l'entretien sur la carte de la vitrine** (point de vérité, `MOTEUR-OFFRE.md`
  §C.2). Aucun entretien n'a eu lieu ; les compter comme « disponibles » serait faux. *Recommandé : les compter, avec
  les mots « peuvent enseigner à ce créneau » (jamais « disponibles ») ; **si aucun n'est recruté, la carte elle-même
  dit « en fin de recrutement »**, pas seulement le détail ; un nombre montré à partir de 3, plafonné à « Plus de
  20 ». À savoir avant de décider : ce nombre n'existe aujourd'hui qu'en anglais et en arabe ; pour les filles et les
  femmes en français il y a 4 candidates en tout, aucune en peul. La ligne ne vendra rien aux familles actuelles avant
  des entretiens dans ces langues.*
  **Décidé par le directeur le 29/11/2026 à 19 h 22 UTC** (commentaire sur la maquette des classes, mot pour mot) :
  « personne ne t'a demandé de parler de ces candidats. je t'ai juste dit de permettre à la carte [de montrer] le
  nombre de candidats confirmés "qui n'attendent que l'entretien" ; c'est une instruction que je te donne. ces
  personnes sont acceptées, c'est à cause de nos chantiers que je les laisse encore comme candidats car une fois
  acceptées elles verront l'interface enseignants et pourront commencer à remplacer, alors je ne suis pas encore prêt
  pour ça. » Règle : la carte dit « N enseignants pour ce créneau » (« enseignantes » pour les filles et les femmes),
  en comptant ensemble les recrutés et les candidatures d'enseignant à l'étape `verifications` en cours ; aucun mot
  « candidat », « recrutement » ou « fin de recrutement » côté famille ; plus d'état « Ouvre après le recrutement ».
  Ce qui reste vrai et que le pilote a dit au directeur le même jour : une classe ne s'ouvre qu'avec un enseignant
  recruté (porte du placement, AR2) ; une carte de filles ou de femmes peut donc rester « En formation » jusqu'à ce
  que la direction fasse passer une candidate en enseignante ; la file du quatorzième jour (règle 6) la lui rappelle.
- **D10. « N langues possibles » sur la carte** (point de vérité, §C.3). *Recommandé : dans le détail, par leurs noms
  (« Ce créneau existe aussi en anglais et en peul ») ; sur la carte, seulement la ligne de la seconde langue quand elle
  ouvre plus vite.* **Décidé par le directeur le 29/11/2026** (même commentaire, et sa demande d'origine : « affiche
  aussi le nombre des langues possibles pour ce créneau ») : « N langues possibles » sur la carte, les noms dans le
  détail ; la langue du cours reste celle de la famille (l'arabe n'est jamais une langue de cours, D6).
- **D11. Choisir son créneau avant d'être accepté** (amende VT-3 et touche le principe du 28/11 « pas encore accepté,
  pas dans une liste officielle »). *Recommandé : oui, sur les mêmes cartes, un premier choix et deux de rechange rangés
  sur la demande et non dans les demandes d'horaire ; ils deviennent la demande d'horaire à l'acceptation
  (`MOTEUR-OFFRE.md` §V.3, règle 4).*
- **D12. Mixité des enfants par tranche** (question religieuse et pédagogique). *Recommandé : garder le réglage unique
  éteint ; si le directeur veut l'ouvrir, l'ouvrir d'abord pour la tranche 6-9 seulement, par un réglage par tranche.*
- **D13. Ouvrir une classe avant d'avoir 4 élèves** (ajouté à la relecture ; touche le revenu de l'enseignant et la
  pédagogie). Fait : 11 élèves sans classe dans 9 segments, aucun ne peut atteindre 4. Une petite classe ne coûte rien
  en argent à l'académie (paie par élève présent et par heure), mais l'enseignant y gagne peu : 2 enfants, 3,98 $ de
  l'heure ; 2 adultes, 3,14 $. *Recommandé : un seuil d'ouverture à 2 tant qu'un bloc (public, langue) compte moins de
  8 personnes en attente, 4 ensuite ; la classe ouverte devient une carte « Une place vous attend » et se remplit
  d'abord ; au plus 2 petites classes par enseignant ; fusion proposée dès qu'elle est possible. Sans cette décision,
  la vitrine ne fera ouvrir aucune classe au volume actuel. La question d'un montant minimum par séance pour
  l'enseignant d'une petite classe est de la paie : elle reste entière, au directeur.*
- **D14. Âges et jours d'une classe d'enfants** (ajouté à la relecture ; pédagogie). (a) Réunir deux tranches voisines
  par exception : *recommandé seulement si l'écart d'âge réel est d'au plus 2 ans (9 et 10 ans oui, 6 et 12 jamais) ;
  âge inconnu, pas d'exception.* (b) Les jours : *recommandé lundi-mercredi-vendredi, mardi-jeudi-samedi et
  mercredi-samedi-dimanche, pas trois jours de suite.* (c) Les 4 classes ouvertes ont 1 ou 2 séances par semaine :
  *dire si « trois fois par semaine » est la règle pour toute nouvelle classe.*
- Rappel, hors de ce chantier : la paie d'un évaluateur (E3 de l'évaluation) reste au directeur.

## 7 bis. Arbitrages proposés au pilote (hors argent et pédagogie)

Le directeur a dit le 29/11 : « Il n'y a rien qui est bloqué par ma réponse. Je t'ai dit de choisir. » Le pilote retient
ou change chaque ligne, puis l'écrit daté dans le registre des décisions du chantier.

- **AR1.** « Complète » est un signal, pas une phase (§2).
- **AR2.** N'est éligible comme enseignant d'une classe que celui qui n'a pas de candidature en cours avant la
  confirmation (`private.lp_phase` : « disponible » ou « en poste ») ; un enseignant sans candidature (importé) reste
  éligible. Aucune classe déjà tenue n'est retirée (G1) : un signal la montre.
- **AR3.** Quand le premier élève fixe le genre d'une classe vide (M4 bis), un nom de la banque d'un autre genre est
  remplacé dans la même transaction par le premier nom libre du bon genre, au journal ; un nom choisi par la direction
  n'est jamais touché.
- **AR4.** Langue de cours obligatoire à la création d'une classe (liste `langues_cours`) ; les 4 classes ouvertes
  reçoivent le signal « Langue de cours à poser » et un geste, sans migration qui modifie leurs données (G1).
- **AR5.** Une classe vide ne génère pas de séance ; quand elle se vide, ses séances à venir sont annulées avec le motif
  « classe sans élève » et régénérées au premier placement ; l'enseignant n'y est jamais compté absent.
- **AR6.** Toute séance annulée porte un motif ; la fermeture d'une classe a une nature (fusionnée, faute d'élèves,
  scindée, fin, erreur).
- **AR7.** Une classe fermée ne se rouvre pas : on crée une classe et on replace, au journal (un geste « rouvrir »
  devrait défaire des factures et des séances, au risque de se tromper).
- **AR8.** Le signal « l'horaire ne convient pas » passe sur le dossier de l'élève et de la classe ; ADM-06 disparaît
  au ménage. C'est la ligne « à trancher » de l'inventaire des surcouches.
- **AR9.** Pilotage devient la vue « Par horaire » de la liste ; Planning devient la page Séances ; Offres devient
  « Créneaux vitrine » sous Classes.
- **AR10.** Nouvelles adresses `/admin/classes…`, anciennes redirigées pour toujours.
- **AR11.** Le moteur inverse n'est pas un quatrième moteur : il appelle le cœur existant pour chaque élève sans classe,
  avec la même règle de photo, de genre et de fratrie.
- **AR12.** Capacité nouvelle `seances.gerer` (reprogrammer, désigner un remplaçant, annuler une séance), donnée par
  défaut aux collaborateurs : les 7 séances en attente montrent que le directeur seul ne suffit pas. `classes.gerer`
  garde la création, la fermeture, la fusion, le changement d'enseignant et de créneau.
- **AR13.** La fusion reste limitée à la même famille de classes ; la scission est un geste atomique (créer et
  transférer une sélection) ; le changement de classe vers tout horaire ou niveau est un geste distinct du transfert.
- **AR14.** Vitrine : le modèle mixte « le créneau qui devient classe » (`MOTEUR-OFFRE.md` §V.3), corrigé à la
  relecture : concentration **calculée** par bloc (public, langue), `K = max(1, min(3, ⌊D / s⌋))`, au lieu de 3 fixes
  par langue, côté et tranche ; « Ouvre bientôt » seulement quand le seuil est atteint et qu'un enseignant recruté est
  libre ; à 14 jours, un geste obligatoire de la direction, pas « garder son vœu » ; une carte « Dites-nous vos heures »
  quand aucune carte n'existe. Le seuil lui-même est D13.
- **AR15.** Une classe d'enfants = une tranche : `moteur.classes.ecart_tranches_bloquant` passe de 2 à 1 et la porte du
  placement suit, **dans le même lot** (la porte est du code) ; réunir deux tranches voisines reste une exception de
  la direction, motivée, mesurée en années (D14) (application directe du mot du directeur du 29/11 : « on évite de
  mélanger un tout petit de 6 ans à un autre de 12 ans »).
- **AR16.** Les créneaux de l'offre se calculent sur une liste courte de motifs de jours réglée par la direction
  (`offre.motifs_jours`, proposé : lundi-mercredi-vendredi, mardi-jeudi-samedi, mercredi-samedi-dimanche), pas sur les
  35 triplets possibles ; l'heure d'un créneau a un fuseau d'ancrage (par défaut l'heure de La Mecque).
- **AR17.** Le choix entre les deux langues de la famille suit des rangs d'état, sans probabilité inventée, et ne bascule
  jamais seul (`MOTEUR-OFFRE.md` §M.6). Corrigé à la relecture : un choix dans la seconde langue n'efface pas la
  première et compte comme demande latente de la première ; la seconde langue entre aussi dans le regroupement de la
  direction, avec l'accord de la famille.
- **AR18.** Pas d'hystérésis sur l'état d'une carte : un état est une fonction pure des données ; seules les
  propositions refusées ont une mémoire.
- **AR19.** L'offre déclarée des candidats est précalculée et rafraîchie sur événement ; la capacité des enseignants
  recrutés, la demande et les places sont toujours lues en direct.

## 8. Risques et règles qui s'appliquent

**Risques, du plus grave au moins grave**
1. Une classe confiée à un candidat non recruté (constat 1).
2. Un enfant présenté « placement possible » puis refusé (parité de la photo, constat 2).
3. Une famille qui voit une classe d'une autre langue, un enseignant qui reçoit une classe dont il ne parle pas la
   langue (constat 3).
4. Des promesses aux familles qui se perdent en silence : 7 séances non reprogrammées, 5 demandes sans réponse,
   compteurs non servis (constats 4 et 5).
5. Des règles qui divergent entre portes doublons (§1.3) : une règle corrigée dans une porte et pas dans l'autre.
6. Une contradiction d'argent codée sans décision (D2 à D4).
7. Des collaborateurs qui ne peuvent pas aider (gestes au rôle admin) et un agent IA qui ne peut pas agir (G4).
8. La performance de la vitrine : 290 ms à 500 classes et 200 créneaux, critère de 150 ms non tenu (`taches.json`,
   VT-S1).
9. Les lots d'évaluation (PR #739) retouchent des fonctions qui lisent les séances : ordre de fusion à coordonner.
10. Une vitrine qui promet des classes de filles et de femmes alors qu'aucune enseignante n'est recrutée et qu'aucun
    entretien n'est planifié : le goulot est l'entretien, et le moteur d'offre doit le dire à la direction
    (« entretiens à faire en premier », `MOTEUR-OFFRE.md` §M.7).
11. Une vitrine livrée avec le minimum de 4 et sans seuil d'ouverture : des cartes « En formation » pour toujours, et
    toutes les familles au quatorzième jour (D13).
12. Une langue rare (le peul) qui ne s'ouvre jamais parce que la carte oriente toujours vers la seconde langue
    (`MOTEUR-OFFRE.md` §M.6, point 8).

**Règles en vigueur pour tout lot de ce chantier**
- `REGLES-NOUVELLES.md` : le premier agent qui touche à la paie, aux langues, au remplacement ou au guide pose la
  question au directeur avant toute autre chose ; ce chantier ne tranche rien sur la paie (D5, D6).
- `DECISION-REMPLACEMENT-2026-11-07.md` : une seule règle, jamais de second circuit ; le mode remplacement du moteur
  suit `private.remplacement_rang`.
- `DECISION-TARIFS-2026-10-18.md` : lu, jamais modifié ici ; aucun calcul d'argent côté écran.
- Une refonte ne laisse jamais deux pages pour la même chose (invariant du 29/11, G3 bis) ; `tool/verifier_branchement`
  et le détecteur de pages mortes de V1-MENAGE.
- `DECISION-LISTES-2026-10-23.md` et `DECISION-DEFILEMENT-2026-11-01.md` : la liste est la page, une seule barre de
  défilement, au moins 10 lignes à 1440, jamais une colonne de téléphone étirée sur ordinateur, mesures à 1280, 1366,
  1440 et 390.
- G1 : aucune donnée existante n'est supprimée ; migrations additives ; compter `DELETE`, `DROP`, `TRUNCATE` avant
  toute installation (0, sauf réécriture d'un CHECK).
- Protection des mineurs : aucune notification à un enfant de 6 à 9 ans, jamais d'argent devant un enfant, jamais de
  message privé à un mineur.
- La famille ne voit ni les autres familles, ni les effectifs, ni le nombre de classes parallèles (R11, R16) ; tests
  de cloisonnement négatifs (R13).
- Un widget lit une capacité, jamais un rôle ; cinq états par écran ; vocabulaire de `mots-rewayah` (« classe », jamais
  « groupe » dans un texte visible ; « la direction »).
- Pousser sur `main` déploie : une PR par lot, fusion par le pilote, preuve par le directeur en production.

## Ce que la relecture de Fable a corrigé (29/11/2026)

Périmètre : la vitrine, le moteur d'offre, les deux langues, la carte, les tranches, l'ordre des lots. Le détail est à
la fin de `MOTEUR-OFFRE.md`. Les §1 à §5 (existant, états, situations, console) n'ont pas été relus ligne à ligne.

- **Constats ajoutés (13 à 15)** : la demande est dans 9 segments de 2 personnes au plus ; aucune enseignante
  recrutée, 4 candidates en français et aucune en peul ; les classes ouvertes n'ont pas trois séances par semaine.
  Raison : le verdict de la vitrine dépend de ces trois faits, et ils manquaient.
- **AR14 corrigé** : la concentration fixe ne réglait que la dispersion des heures ; le modèle échouait sur la
  dispersion des personnes. Raison : aucun segment n'atteint 4.
- **D13 ajouté** : le seuil d'ouverture. Raison : c'est la seule façon de faire ouvrir une classe aujourd'hui, et elle
  touche le revenu de l'enseignant ; ce n'est pas à un agent de la trancher.
- **D1 précisé** : 4 reste la cible ; le seuil d'ouverture est une question séparée.
- **D9 précisé** : la mention « en fin de recrutement » se lit sur la carte ; le nombre n'existe que dans des langues
  sans demande. Raison : une précision au toucher ne corrige pas une phrase qui trompe.
- **AR15 précisé, D14 ajouté** : la porte du placement est du code, livré avec le réglage ; l'exception entre tranches
  se mesure en années. Raison : la tranche sépare 9 et 10 ans et réunit 10 et 13.
- **AR16 corrigé** : mercredi-samedi-dimanche au lieu de vendredi-samedi-dimanche ; fuseau d'ancrage. Raison : l'offre
  ne distingue pas les motifs, trois jours de suite laissent quatre jours sans cours, et une classe garde son heure
  locale, pas son heure UTC.
- **AR17 corrigé, AR18 et AR19 ajoutés** : la langue préférée n'est plus effacée ; pas d'hystérésis ; précalcul réduit
  à l'offre déclarée. Raisons : la langue rare ne s'ouvrait jamais ; l'hystérésis contredisait le déterminisme ; une
  capacité figée dix minutes donnait des cartes fausses.
- **Ordre des lots refait (§6)** : entretiens d'abord, vœux précis ensuite, performance en dernier. Raison : le goulot
  est l'entretien et l'absence de vœux, pas les millisecondes.
- **Risques 11 et 12 ajoutés.**

## Annexe : requêtes de comptage du 29/11/2026

Toutes en lecture seule (`SELECT`), sur `groupes`, `groupe_membres`, `groupe_creneaux`, `sessions`, `seances_reportees`,
`remplacements_seance`, `offres_horaires`, `demandes_horaires_famille`, `demandes_creneau_personnalise`,
`intentions_horaire`, `matching_requests`, `teacher_student_assignments`, `student_profiles`, `profiles`,
`teacher_profiles`, `candidatures`, `eleve_departs`, `calendrier_ecole`, `pauses_eleve`, `seances_fermees`,
`evaluations`, `classe_mouvements`, `private.ge_journal`, `private.noms_classes`, `app_config`, `candidature_reponses`
(clés et comptes de valeurs fermées seulement : codes de langue, publics, jours, durées), `candidature_apprenants`,
`cohortes_age`, `langues_cours`, `entretien_creneaux`, `entretien_creneau_participants`, `weekly_availability` ; et sur le catalogue
(`information_schema.columns`, `information_schema.tables`, `pg_constraint`, `pg_enum`, `pg_proc` : noms, signatures
et présence d'une garde dans la définition). Aucun nom, aucun identifiant de personne n'a été lu ni recopié.
