# V1-S-MOTEURS : les moteurs de conseil et de regroupement (29/11/2026)

Branche `claude/student-management-redesign-c8uhaq-s-moteurs`. Plage `20261210150000` à `20261210159999`. Spécification : `../../MOTEURS.md`.
Aucun fichier Dart. Aucune donnée supprimée. Les quatre fonctions publiques sont `STABLE`, sans écriture.

## Fait

| Fichier | Contenu |
| :--- | :--- |
| `20261210150000_ge_moteurs_reglages.sql` | 30 réglages `moteur.*` (semis `ON CONFLICT DO NOTHING`), déclencheur de validation `app_config_moteur`, version, empreinte, minutes de semaine, ressemblance d'horaire, curseur, garde |
| `20261210151000_ge_moteurs_noyau.sql` | sujet normalisé (élève et apprenant), classes, notation, ordre et bandes, prérequis, clé de regroupement |
| `20261210152000_ge_moteurs_classes.sql` | `public.classes_conseillees` |
| `20261210153000_ge_moteurs_enseignants.sql` | `public.enseignants_conseilles` (création, réaffectation, remplacement) |
| `20261210154000_ge_moteurs_semblables.sql` | `public.profils_semblables`, groupage, `private.moteur_groupe_membres` |
| `20261210155000_ge_moteurs_regroupements.sql` | `public.regroupements_conseilles`, 4 index, lignes du catalogue des gestes (si le socle est là) |
| `supabase/tests/scenarios_moteurs_reference.sql` (+ `_moteurs_fixtures.sql`, `_moteurs_cas_*.sql`) | les 44 cas de référence |
| `supabase/tests/scenarios_moteurs_parite.sql` | parité moteur et portes (§8.4) |
| `supabase/tests/scenarios_moteurs_droits.sql` | droits, erreurs nommées, validation des réglages, lecture seule |
| `supabase/tests/mesure_moteurs.sql` | mesure des temps (5 000 élèves, 500 classes, 200 enseignants) ; outil, pas un scénario de CI |

## Écarts assumés entre le contrat et MOTEURS.md

1. Signatures : `MOTEURS.md` §7.1 prévaut (la tâche dit « à la lettre »). Noms de paramètres `p_eleve_id`, `p_apprenant_id` (le contrat §3.4 écrit `p_eleve`, `p_apprenant`) ; `p_mode`, `p_options` ajoutés.
2. Capacités : `classes.voir` pour les quatre lectures (CONTRAT §3.4) ; `profils_semblables` exige en plus `eleves.voir` et, selon l'action, `messages.ecrire_familles`, `classes.placer` ou `evaluation.organiser` ; `regroupements_conseilles` exige `classes.gerer` (`classes.creer` n'existe pas au catalogue du socle).
3. Chevauchements d'enseignant : comparés en minutes de semaine aux quatre semaines de référence (pas sur 52 semaines réelles) ; limite P3 de `MOTEURS.md` (un pays qui change d'heure hors de ces périodes n'est pas vu).
4. D9 (`CHEVAUCHE_UNE_AUTRE_SEANCE`) n'est pas évaluée : les classes d'évaluation (V3) n'existent pas.
5. `minimum_lancement` : la base le sème à 4 ; `MOTEURS.md` suppose 3. Les cas 35 à 39 et 44 le fixent à 3 dans leur transaction.
6. Tranches d'âge : la base a `enfant_6_9`, `enfant_10_13`, `ado_14_17` (ordres 1, 2, 3), pas les tranches « 5-7, 8-10, 11-14 » de la table des cas ; les cas 13 et 14 utilisent 6-9, 10-13 et 14-17 (écarts 0, 1, 2 inchangés).
7. Langues : la base a `english`, pas `anglais`.
