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

## Preuves (Postgres 16 nu : stub_auth, toutes les migrations de la branche fusionnée avec socle, PERSONNES, PLACEMENT et `main`)

- `scenarios_moteurs_reference.sql` : 44 cas verts sur 44 (rang 1 attendu, raison, présence de toutes les lignes valides, blocages nommés).
- `scenarios_moteurs_droits.sql` : D1 à D6 verts (EXECUTE, 42501 / 22023 / P0002 / P0001, validation des réglages, aucune écriture).
- `scenarios_moteurs_parite.sql` : **0 divergence** (30/11, après fusion de `main` avec PLACEMENT #734) : 100 paires enseignant x classe, 53 paires élève x classe, y compris la classe d'enfants mixte vide (porte D4, `mixite_enfants_fermee`) et les classes vides non réglées c7 et c9 (M4 bis). Le test ne tolère plus aucune divergence : la liste des « divergences connues » est supprimée.
- `scenarios_af_liste_blanche_volatiles.sql` : passe (les quatre fonctions publiques sont STABLE, hors de la liste des volatiles).

## Temps mesurés (`mesure_moteurs.sql`, temps CPU du processus, minimum de 5 appels ; machine partagée, charge 20 sur 4 cœurs)

| Moteur | CPU | Budget | Verdict |
| :--- | :-: | :-: | :--- |
| `classes_conseillees` (500 classes) | 410 ms | 150 ms | **hors budget** |
| `enseignants_conseilles` (200 enseignants) | 300 ms | 400 ms | dans le budget |
| `profils_semblables` (3 500 sans classe) | 470 ms | 500 ms | dans le budget |
| `regroupements_conseilles` (3 500 sans classe) | 550 ms | 800 ms | dans le budget |

`classes_conseillees` : environ 100 ms sont `app_private.classes_numerotees` (fonction existante, réutilisée) et `moteur_classes` ; le reste est la boucle par classe.
Piste si le budget doit être tenu : une fonction de ligne par classe agrégée en SQL (au lieu de la boucle) et le numéro de classe calculé pour la page seulement.

## M4 bis (arbitrage du 29/11, 3 h 35 UTC)

D3 (`GENRE_CLASSE_A_REGLER`) ne bloque plus une classe VIDE dont le genre n'est pas réglé : `classes_conseillees` la rend « possible » (réserve et raison `GENRE_FIXE_PAR_LE_PREMIER_ELEVE`, poids 0), jamais « conseillée ». Une classe non vide non réglée reste bloquée. `MOTEURS.md` §3.3 D3 mis à jour. Cas 10 étendu (classe vide possible, classe non vide bloquée). Parité : classes c7 (vide) et c9 (adultes vide) ajoutées ; la porte de PLACEMENT (#734, sur `main`) applique M4 bis, donc aucune divergence ne subsiste et le test n'en tolère aucune. `profils_semblables` et `regroupements_conseilles` ne lisent pas D3 (aucun changement).
La divergence « classe d'enfants mixte » est fermée : la porte de PLACEMENT l'a alignée (D4, `mixite_enfants_fermee`).

Fusion du 30/11 : les copies des migrations PLACEMENT portées par la branche (`20261210140000`, `20261210140200`, `concurrence_ge_placement.sh`, `scenarios_ge_placement.sql`) sont remplacées par celles de `main`, qui font foi.

Décision du pilote (30/11) : le déclencheur `app_config_moteur` ne protège plus contre l'effacement (`BEFORE INSERT OR UPDATE`, branche `TG_OP = 'DELETE'` retirée ; le refus du renommage et la validation restent). Toute lecture d'un réglage `moteur.%` passe par `private.moteur_reglage`, qui retombe sur `private.moteur_defauts()` ; l'empreinte fait de même. Le cas D5 « effacement refusé » est remplacé par « clés effacées : le moteur lit le défaut et le classement est identique à celui des défauts ». Ce changement d'attente est voulu et décidé par le pilote. Les six fichiers ne contiennent plus aucun mot DROP, DELETE, TRUNCATE.
