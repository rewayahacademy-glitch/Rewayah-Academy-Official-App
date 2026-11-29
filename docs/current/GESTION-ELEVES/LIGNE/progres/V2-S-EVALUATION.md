# Progrès V2-S-EVALUATION (lots EV-S0 et EV-S1)

Branche `claude/student-management-redesign-c8uhaq-ev-s1`, 29/11/2026. Rien n'est installé en production.

## Fait, avec preuve (Postgres nu 16, toutes les migrations dans l'ordre, puis les scénarios)

| Objectif | Preuve |
| :--- | :--- |
| EV-S0 : inventaire (`rapports/EV-S0-INVENTAIRE.md`) | 67 fonctions lisent `session_participants`, 130 lisent `sessions` ; 4 retouches d'argent, 6 autres retouches, 4 inconnus nommés (I1 à I4) |
| Migration `20261210170000_ev_socle.sql` | CHECK `sessions_session_type_check` (+ `evaluation`), 4 tables en RLS sans droit, colonnes de `evaluations`, 2 CHECK réécrits, capacité `evaluation.attester`, 13 réglages, 6 fonctions privées `ev_*` ; postflight intégré |
| Migration `20261210171000_ev_exclusions.sql` | 10 objets retouchés par ancrage (ancres vérifiées avant toute écriture, droits/propriétaire/options comparés avant/après) |
| Edge `_shared/fermeture_salle.ts` | `TYPES_DE_COURS` + `evaluation`, un test Deno ajouté (Deno absent du poste : non exécuté) |
| `scenarios_ev_etancheite.sql` | 17 tables d'argent, de report, de remplacement, de classe, de notifications : 0 écart après une évaluation tenue, une sans évaluateur, une en cours, tâches planifiées jouées ; le témoin (mêmes gestes sur des séances de classe) écrit 2 lignes de trésorerie, 1 report, 5 notifications. Sans la migration d'exclusions, le même scénario échoue (`tresorerie_a_reprendre : 0 -> 1`) |
| `scenarios_ev_salle.sql` | jeton `teacher` pour celui qui mène (sans ligne de participant), `student`, `admin_visible` ; refus : enseignant non désigné, élève non inscrit, tuteur, élève suspendu (D4), candidat ; le tuteur n'observe pas (`entrer_observation` : `lien_tuteur_absent`) |
| `scenarios_ev_droits.sql` | RLS/ACL, 43 capacités, `ev_peut_evaluer` (12 cas), `ev_ouvrir` (parité avec `ge_ouvrir`, rejeu, clé réutilisée, motif, agent), `ev_calculer_resultat` (33 cas de la charte) |

## Ce qui n'est pas fait ou pas prouvé

- `private.ev_inscription_refus` : **non écrite**. Elle lit `private.ge_eleves_base` et `private.ge_placement_refus`
  (lots PERSONNES et PLACEMENT, absents de `main`). À écrire dans `EV-S2`, quand ils y sont.
- Tests Deno de `fermeture_salle` : **non exécutés** (Deno n'est pas installé ici).
- Aucun essai en production, aucune installation : `EV-S1` n'est « fait » qu'après l'essai du directeur
  (`EVALUATION.md` §7).
- La salle ouvre-t-elle pour une séance absente de `mes_seances_v` ? Non prouvé : essai `EV-E2` (EV-S0 §0.4).
- Inconnus I1 à I4 de l'inventaire : corps non relu, à lire par `EV-S2` (I4, effacement légal, avant tout).
- `scenarios_ge_socle.sql` a été mis à jour (43 capacités, 5 non délégables) : une conséquence de `evaluation.attester`.
- `ci.yml` ne rejoue pas ces scénarios (`.github/` hors de portée) : à ajouter par le directeur ou sur son ordre.

## Mots DROP
3, tous `DROP CONSTRAINT` pour réécrire un CHECK (`sessions_session_type_check`, `evaluations_statut_check`,
`evaluations_realisation_coherente`). Aucun `DELETE`, aucun `TRUNCATE`.
