# V1-FACTURE-APRES-VERROU : progrès (29/11/2026)

Très petit lot serveur demandé par le pilote après une relecture indépendante : `private.fac_emettre_facture` lisait
l'admissibilité du profil avant son verrou de facturation et ne la relisait pas après. Branche
`claude/student-management-redesign-c8uhaq-facture-apres-verrou`, sur `main` 937007024f. Migration
`20261210198300_fac_emettre_apres_verrou.sql` ; aucun écran touché ; aucune règle d'argent créée.

## Ce qui est faux, non prouvé ou bloqué

- **Rien n'est installé ni prouvé en production.** Le pilote installe ; « fait » attend la preuve du directeur.
- **K2 (`public.retirer_profil_eleve`) ne prend pas le verrou de facturation** (relu dans `20261210120000`) : il date
  le profil d'élève et annule les factures à venir sous les seuls verrous du foyer et de l'élève. La relecture après le
  verrou refuse une émission qui voit K2 validé à ce moment (cas 2 du script, rouge avant, vert après), mais un K2 qui
  valide **entre** cette relecture et l'écriture de la facture n'est pas couvert. Le fermer demande que K2 prenne le
  verrou de facturation des mois qu'il annule : autre fonction, hors de ce lot, à décider par le pilote.
- **Même remarque pour `public.rattacher_enfant_famille`** (change le foyer, annule les factures à venir, sans le
  verrou de facturation) : hors de ce lot ; le foyer n'est pas relu après le verrou (consigne : profil et profil
  d'élève seulement).
- **Non relu après le verrou, par consigne** : l'adhésion et l'essai.
- Le script de concurrence n'est pas rejoué par la CI (`.github/` hors de portée des agents) : le pilote le rejoue.

## Fait, avec preuve (Postgres 16 nu, stub, puis les 639 migrations de main)

- md5(prosrc) de `private.fac_emettre_facture` : production (lu le 29/11, lecture seule)
  `86c816942fd3f56ccef8cf70326617aa` = Postgres nu après main (même md5 de `pg_get_functiondef`, mêmes droits
  `{postgres=X/postgres}`, aucun commentaire F86). Après la migration : `625bd43b12d1a8d2179a4bdda309c5e4`.
- Diff de la définition : trois lignes de commentaire et `OR NOT EXISTS (profil et profil d'élève non datés)` dans la
  requête du contrôle « pas de facture non annulée », juste après le verrou. Rien d'autre.
- `supabase/tests/concurrence_fac_emettre_apres_verrou.sh` : avant la migration, cas 1 et 2 ROUGES (« COURSE : le
  profil daté reçoit une facture ») ; après, 3 cas VERTS, trois passages.
- Rejeu de la migration une seconde fois : arrêtée par le préflight (attendu).
- Rejeu avec la migration : les 202 scénarios de `ci.yml`, dans leur ordre, sur une seule base : 202 verts, 0 rouge.
  Hors CI, chacun sur sa base neuve : `fac_e_tarifs_v2`, `ge_comptes`, `ge_famille_gestes`, `paiement_famille`,
  `paiement_famille_acces`, `paiement_plusieurs_mois`, `paiement_suite`, `paiement_unifie`, `rattrapage_paiement` :
  9 verts. `concurrence_ge_double_verrous.sh` : 4 cas verts. Bases de test supprimées.
- PR #759 (brouillon).
