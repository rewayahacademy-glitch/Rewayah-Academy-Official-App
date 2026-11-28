# V0-DIAG-COMPTES (28/11/2026, Sonnet, lecture seule du code et de la production)

Identifiants techniques des cas retirés de ce fichier (dépôt public) ; le pilote les garde pour l'essai.

## Qui est qui
- Rôle de fait : `profiles.role`, `account_status`. Jeton : `custom_access_token_hook` (0038 et suivantes) porte
  `app_metadata.role`, `household_id`, `authorization_version` ; `app_role()` lit le jeton.
- Déclencheur `profiles_bump_authorization_version` (RECH-BACK-1) : tout changement de `role`, `household_id`,
  `account_status`, `access_until`, `deleted_at` rejette les anciens jetons (la session ouverte est expulsée, la
  personne se reconnecte et voit son nouvel espace).
- Élève : `student_profiles` (`student_type`, `interface_mode`, `titulaire_profile_id`, `deleted_at`). Enfant =
  `role='student'`, `minor`, titulaire nul. **Adulte qui apprend = le même compte que le tuteur** (`role='guardian'`,
  profil `autonomous`, `titulaire_profile_id` = lui-même).
- Famille : `households.primary_guardian_id` ; tuteurs et enfants partagent `profiles.household_id`.
- Matricule : `private.person_registrations`, survit à tout, jamais réattribué.
- Demandes : `candidatures`, `candidature_apprenants` (`est_titulaire`, âge, genre, `profil_eleve_id`).
- Classe et argent : `groupe_membres`, `factures_mensuelles` (statut, mois), crédit par élève, `devices`,
  `notifications` (`foyer_id`).
- Messagerie : `com_fils` (parties profil ou foyer) ; `private.com_est_mineur` lit `student_type`.
- **Précédent à réutiliser** : `private.convertir_compte_en_candidat_enseignant` (PE-A4, 20261130984000) : change le
  rôle, retire la fiche élève par `deleted_at`, clôt la demande, journalise par `log_sensitive_access`, refuse avec
  des codes nommés.

## Tables et ordre par geste (une transaction chacun)
- K1 élève adulte vers tuteur (le compte est déjà `guardian`) : `student_profiles.deleted_at` ; fin des
  `groupe_membres` actifs ; factures futures `a_financer` annulées (jamais supprimées) ; `primary_guardian_id` ;
  puis K4 pour l'enfant. Refuser pendant une séance en cours.
- K2 retirer le profil d'élève : comme K1 sans le titulaire ; le jeton ne change pas.
- K3 identité : `profiles.first_name`, `last_name`, `gender`, plus les noms dérivés de la demande
  (`candidatures.nom_complet`, `genre`, `candidature_apprenants.prenom`, `age`, `genre`). Jamais le matricule.
  L'année de naissance n'a pas de colonne : à créer (décision V4).
- K4 enfant vers la bonne famille : `profiles.household_id` (le jeton de l'enfant change), rattacher
  `candidature_apprenants.profil_eleve_id` ; notifications non lues à re-pointer ; refuser si dette (règle existante).
  Ajouter un enfant : compte `student`, profil `minor`, matricule.
- K5 mineur ou adulte : `student_type`, `interface_mode`, cohérence `role` et `titulaire_profile_id` ; mineur exige
  un tuteur actif.

## Pièges
Jeton (reconnexion), `groupe_membres` sans `left_at`, factures émises jamais réécrites, fils de messagerie d'un
enfant qui change de foyer, `com_est_mineur` qui change après K5, appareils appairés et interface guidée après K1,
K2, K5, `notifications.foyer_id`.

## Cas trouvés en production (28/11)
677 enseignants en attente, 5 enseignants actifs, 11 tuteurs, 13 enfants actifs.
- Tuteur avec profil mineur à son nom : 0. Mineur sans tuteur : 0. Foyer sans titulaire : 0.
- **Tuteur qui s'est aussi déclaré élève adulte alors que sa demande est « famille » avec des enfants : 3** (motif
  « tutrice qui apparaît comme élève » / « tutrice et enfant en même temps » : corrigé par K2).
- **Titulaire au même prénom qu'un enfant du foyer : 2** (candidats « compte tuteur au nom de l'enfant » : K3).
- Demande famille avec titulaire marqué élève sans profil d'élève : 1 (à examiner).
- Adultes qui apprennent, normaux : 4 (ne pas toucher).
