# V1-FAMILLE-GESTES : progrès (29/11/2026)

Directeur, 29/11/2026 : une titulaire voulait être tutrice seulement ; l'arbre de sa famille la montrait « Apprend
aussi » avec, dessous, une carte « Adulte qui apprend » sans nom. « Le système ne permet pas de changer son statut. Il
faut ajouter cette fonction […] et vois ce qui manque pour que la direction puisse bien tout gérer. Et attention au
bricolage par-ci par-là. » Ajout du pilote dans la journée : le geste « Profil en double » (décision K11), pour de
vraies familles facturées deux fois.

Branche `claude/student-management-redesign-c8uhaq-famille-gestes`, sur `main` 58e0a9b442.

## Ce qui est faux, non prouvé ou bloqué

- **Rien n'est prouvé en production.** Les deux migrations ne sont pas installées ; « fait » attend la preuve du directeur.
- Rejeu sur **Postgres 16** nu (le seul présent sur la machine ; pas de démon Docker), pas sur le Postgres 17 de la CI.
- `ci.yml` ne rejoue pas `scenarios_ge_famille_gestes.sql` (comme les autres scénarios GE : dette connue de la ligne,
  `.github/` hors de portée). La liste blanche des volatiles, elle, est rejouée par la CI.
- K5 (« Changer le type ») est aussi proposé pour un adulte **de rôle élève** sur la page Famille (le cahier ne le
  listait pas pour lui ; le dossier le proposait déjà) ; il n'est plus proposé à un **tuteur** qui apprend (le serveur
  refuse toujours qu'un titulaire devienne un enfant). Choix le plus sûr : une seule règle pour les deux écrans.
- Un troisième tuteur d'une famille **sans** profil d'élève reste invisible dans l'arbre (comportement d'avant :
  `lire_famille` ne rend qu'un second adulte). Seuls les adultes qui apprennent ou dont le profil d'élève adulte a été
  retiré y sont ajoutés.
- Profil en double, **K11 précisé par le pilote après relecture** : une facture non financée du double pour un mois M
  n'est annulée que si le profil gardé a une facture non annulée pour M (double facturation) ou si M est à venir ;
  sinon (mois passé ou courant) refus `facture_sans_equivalent` avec les mois : une vraie dette ne disparaît jamais.
  Les places des séances **à venir** de ses classes sont rendues par l'aide commune (`ge_sortir_de_classe`) ; les
  séances passées et leurs présences restent intactes ; les places dans des séances à venir **hors classe** sont
  comptées dans l'aperçu et non touchées. Le rang de fratrie n'est pas recalculé : l'aperçu et la réponse disent les
  mois où la remise du gardé reste à revoir.
- Relecture indépendante (pilote, 29/11), deux défauts bloquants corrigés : (1) le rôle du double n'était pas
  contrôlé (un compte de la direction rattaché à un foyer, ou un second tuteur ayant reçu un profil par K7, pouvait
  être désactivé et banni) : seul un compte de rôle élève, hors `comptes_officiels`, jamais la personne qui agit ; (2)
  une commande de recharge Stripe en cours portant une part pour le double faisait échouer le webhook ensuite : elle
  compte dans l'historique (`paiementsEnCours`) et les commandes du double sont verrouillées (`FOR UPDATE`, le même
  verrou que `recharge_evenement_stripe`) avant la vérification ; la facturation de chaque mois touché aussi
  (`facturation:<foyer>:<mois>`, le verrou de `fac_emettre_facture`).
- Le verrou du webhook n'est pas prouvé par un scénario de concurrence (deux sessions) : seul le refus l'est.
- « Profil en double… » n'est proposé que sur la page Famille (le choix du profil gardé se fait parmi les élèves de la
  famille ; après le retrait, le dossier du double ne s'ouvre plus).

## Fait, avec preuve

### Serveur (2 migrations, 0 DELETE / DROP / TRUNCATE, ASCII seul)
- `20261210198000_ge_famille_gestes.sql`
  - **K7** `public.ajouter_profil_eleve_adulte(p_profil, p_langue_cours, p_niveau, p_motif, p_cle)` : profil d'élève
    `autonomous`, `adulte_18_plus`, `interface_mode standard`, `camera_policy forbidden`, `titulaire_profile_id = la
    personne` (seule valeur non nulle permise par le CHECK `student_profiles_titulaire_meme_profil`, celle de
    `creer_profil_eleve_titulaire()` et des 7 profils adultes actifs en production). Langue : une langue active de
    `langues_cours` (celles que publie `langues_cours_publiques`, donc l'inscription) ; niveau facultatif. Refus :
    `a_retablir` (profil retiré : l'écran propose « Rétablir »), `deja_fait` / `deja_decide` (déjà élève), `pas_adulte`,
    `etat_incompatible` (rôle, compte désactivé, sans foyer), `parametre_invalide` (langue, niveau), `motif_requis`.
    Socle K1-K5 : `ge_ouvrir`, verrous foyer puis élève, idempotence, `corrections_comptes` avant/après, journal,
    audit, notification `compte_corrige` nature `profil_eleve_ajoute`, ligne au catalogue (agent `jamais`).
  - `apercu_correction` connaît K7 (ancre, reste STABLE et sans écriture).
  - `lire_famille` (ancres, reste VOLATILE) : titulaire `role`, `profilRetire` ; second adulte `matricule`, `genre`,
    `role`, `apprend`, `eleve`, `profilRetire` ; autres adultes `role`, `apprend`, `eleve`, `profilRetire`, et les
    adultes au profil adulte retiré restent dans l'arbre (sans phase ; aucun filtre de rôle ajouté). Une aide unique `private.ge_famille_eleve_adulte` construit le
    profil d'élève d'un adulte (le bloc du titulaire est remplacé par elle).
- `20261210198100_ge_profil_double.sql`
  - `public.retirer_profil_double(p_double, p_garde, p_motif, p_cle)` et `public.retablir_profil_double(p_double,
    p_motif, p_cle)`. Refus `historique_a_fusionner` (avec les nombres) pour facture financée, paiement saisi ou
    soumis, ligne de portefeuille, bourse, évaluation, sourate validée, résumé, observation, travail à préparer, note
    interne, plus d'une ligne de progression, message écrit, part d'une commande de recharge en cours ;
    `facture_sans_equivalent` ; `etat_incompatible` (rôle autre qu'élève ou compte de l'équipe, personne qui agit,
    autre famille) ; `double_titulaire`, `garde_pas_eleve`, `seance_en_cours`, même profil. Effets : factures
    `a_financer` annulables annulées (`profil_double`), `ge_comptes_sortir`, profil
    et profil d'élève datés, compte désactivé, accès fermé, connexion bannie (date finie) ; l'avant garde statut, accès,
    bannissement. Aucune ligne de `retraits_comptes` : vérifié en production qu'aucun déclencheur ni invariant ne
    l'exige (fonctions lectrices : `suppr_retirer`, `suppr_anonymiser`, `suppr_anonymiser_echus`,
    `direction_restaurer_comptes`, `retraits_comptes_lister`, `invitation_compte_ancien_a_liberer`, qui admet un profil
    daté sans ligne). L'inverse remet tout ; les factures, les classes et les pauses ne reviennent pas et la réponse le
    dit (`facturesRestentAnnulees`, `classesNonRetablies`, `pausesNonRetablies`). Journal sur le double, sur le profil
    gardé et sur la famille ; notification au titulaire.
  - `apercu_correction` : classes quittées, chaque facture (mois, montant, devise), mois de remise à revoir, séances
    gardées, places hors classe à venir.
  - `lire_famille.doublesRetires` (id, prénom, nom, retiré le, gardé, nom du gardé).
- Liste blanche des volatiles : les trois gestes, avec leur relecture.
- Preuve : Postgres 16 nu, `stub_auth.sql` puis les 635 migrations de `main`, puis les deux migrations du lot :
  `scenarios_ge_famille_gestes.sql` **158 contrôles verts** (après la relecture) ; puis les **202 scénarios de
  `ci.yml`** et les scénarios GE comptes, personnes, noms doubles : **206 verts, 0 rouge**.

### Écrans
- **Une personne, une carte** (`arbre_famille.dart`) : la carte « Adulte qui apprend » sans nom n'existe plus ; le
  profil d'élève d'un adulte se lit dans sa carte (« Apprend aussi », classe, phase, signaux) ; « Profil d'élève
  retiré » sur la carte d'un adulte retiré. Une carte qui apprend ouvre `RoutesGestionEleves.elevePour(id)` ; celle
  d'un adulte qui n'apprend pas n'ouvre rien. Le menu « Corriger » est posé à côté de la carte, jamais dedans.
- **Une seule règle** `gestesCorrection(cible, origine)` (`port_corrections_comptes.dart`), **un seul menu**
  `MenuCorrections`, **une seule feuille** `FeuilleCorrection` généralisée à une `CibleCorrection` (id, prénom, nom,
  mineur, rôle, apprend, profil retiré, titulaire, foyer, autres élèves). Le dossier (`MenuCorrectionsDossier`) appelle
  le même menu et la même feuille : plus de K1 pour un tuteur, plus de K2 pour un mineur, pas de « Rétablir ».
- En-tête de la famille : « Ajouter un enfant à cette famille » à côté de « Supprimer ce compte ».
- Trouvé en cherchant « ce qui manque » : la tête du dossier (`tete_dossier.dart`) listait le profil d'élève de la
  titulaire parmi les autres élèves **sans nom** (lien vide : la même personne fantôme) et oubliait le second adulte
  qui apprend. Elle lit désormais la même liste nommée que la feuille (`elevesDeFamille`).
- Sous l'arbre : « Profil en double retiré : X (gardé : Y) » et « Rétablir le profil retiré ».
- Rien sans `comptes.corriger`, rien hors ligne. Après un geste : la famille et le dossier sont relus.
- Textes fr, en, ar (mots-rewayah relue), déclarés dans `tool/libelles_sources.json`. « Chaque carte ouvre la
  personne » devient « La carte d'une personne qui apprend ouvre son dossier » (l'ancienne phrase devenait fausse).

### Réutilisé
`FeuilleCorrection` et `MenuActions` (aucune seconde feuille ni second menu), `apercu_correction`, `ChoiceCardGroup`
compact (langues, niveaux, profil gardé), `languesCoursProvider` (les langues de l'inscription), `NiveauDeclare` et
`libelleNiveau`, `formaterMontant`, `nomDuMois`, le modèle de menu superposé hors de la carte d'`enseignants_page`,
`private.ge_comptes_sortir`, `ge_comptes_etat`, `ge_comptes_deja`, `ge_comptes_conclure`, `retablir_profil_eleve`.

### Écarté, et pourquoi
- `private.suppr_retirer` pour le double : n'annule aucune facture et anonymise après 30 jours.
- Retoucher `ge_comptes_sortir` pour le motif `profil_double` : les factures du double sont annulées avant l'appel,
  l'aide n'en trouve plus ; aucune fonction d'un autre lot n'est réécrite.
- Une seconde carte ou un écran à part pour le double ou K7 : refusé par le cahier (« aucune nouvelle page »).

## Tests
- `test/features/admin_familles/famille_gestes_test.dart` : 21 tests (une carte par personne ; menus selon le rôle ;
  rien sans capacité ; rien hors ligne ; la feuille depuis la famille ; K7 ; double ; historique ; double retiré ;
  en-tête ; 320 x2, 390, 1280, 1440, arabe) et 8 captures.
- `dossier_eleve_test.dart` : trois tests ajoutés (règle du dossier, autres élèves nommés, hors ligne) ; la navigation
  de « un refus du serveur est traduit » passe par un adulte (K2 n'est plus proposé à un mineur).
- `eleves_familles_pages_test.dart` : l'attente « la fiche d'élève d'un adulte est sous sa carte » est **inversée** sur
  ordre du directeur (une personne, une carte).

## Captures R3
`docs/current/captures/E2E/V1-FAMILLE-GESTES/` : famille avant (titulaire qui apprend, une seule carte) et après
« Ne suit pas de cours », menu d'une carte, feuille du double à l'aperçu ; à 390 et 1280.
