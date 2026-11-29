# V1-S-PLACEMENT : progres

Branche `claude/student-management-redesign-c8uhaq-s-placement`, plage `20261210140000` a `20261210149999`.

## Fait (29/11/2026)

- `private.ge_placement_refus(eleve, classe) -> text[]` (`…140000`) : les dix raisons dures, une seule source. Poussee tot.
- PL-0 (`…140100`) : `admission_garde(uuid, text)` par capacite, `contacter_admission` et `demander_precisions_admission`
  par `inscriptions.contacter`, `mission_acteur` (troisieme branche), `mission_droit`, et `candidature_geste_ouvrir`
  (le vrai point : le contrat ne la nommait pas, voir la PR). Liste blanche de gestes dans `private.ge_admission_droit`.
- Portes (`…140200`) : `ajouter_eleve_groupe`, `retirer_eleve_groupe`, `transferer_eleve`, `fusionner_classes` par capacite
  et par `ge_placement_refus`.
- Gestes (`…141000`) : `placer_eleve`, `placer_plusieurs`, `accepter_et_placer`, `retirer_de_classe`, `enregistrer_depart`,
  `annuler_depart`, `regler_mixite_enfants`, `lire_reglages_placement`, tache `private.ge_departs_echus` (pg_cron 02:17 UTC).
- Scenarios `supabase/tests/scenarios_ge_placement.sql` (A PL-0, B regles, C gestes, D et E portes) et
  `supabase/tests/concurrence_ge_placement.sh` (vraies sessions simultanees, hors CI).
- Tests existants adaptes (fixtures : photo, genre) : audit_famille, contrats_classes, d5, salle_groupe ; liste blanche des volatiles.

## Reste / bloque

Voir la description de la PR (ce qui est faux, non prouve ou bloque).
