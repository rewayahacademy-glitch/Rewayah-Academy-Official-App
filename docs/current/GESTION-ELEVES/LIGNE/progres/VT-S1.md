# VT-S1 : serveur de la vitrine (30/11/2026)

Branche `claude/student-management-redesign-c8uhaq-vt-s1`. Cahier : `../../VITRINE.md` §6. Plage `20261210190000` à `20261210190300`.
Aucun fichier Dart. Aucune donnée supprimée. Rien n'est installé en production (le pilote le fait).

## Ce qui est faux, non prouvé ou bloqué

1. **Critère 9 (volume) non tenu** : à 500 classes et 200 créneaux, `vitrine_pour_eleve` coûte 300 à 340 ms de CPU (cible 150 ms).
   À l'échelle de la production du 29/11 (4 classes, 1 créneau) : 20 ms. À 60 classes et 10 créneaux : 40 ms. Détail et piste en bas.
2. **Le placement direct par la famille n'est pas branché** : `public.ajouter_eleve_groupe`, seule écriture de `groupe_membres`, exige
   `classes.placer`. Le réglage `vitrine.placement_direct_famille` est semé (faux) et validé, mais `regler_placement_direct_famille(true)`
   répond `non_branche`. Choisir une carte écrit toujours une demande.
3. **`choisir_offre_horaire` n'est pas retouchée** (fonction de production, écran actuel) ; **`groupes.offre_id` n'est pas posé** à la
   création d'une classe depuis un regroupement (`creer_classe_depuis_regroupement` n'est pas retouchée). Aucun critère du lot ne les demande.
4. **Une réécriture de CHECK** : la migration `20261210190100` contient les deux seuls mots d'effacement du lot (deux `DROP CONSTRAINT`), seule
   exception admise. Table à 0 ligne en production au 29/11.
5. **Production non relue** : le corps installé de `classes_conseillees` et de `moteur_ordonner` doit avoir l'empreinte attendue (les
   migrations s'arrêtent sinon). Le pilote le vérifie avant d'installer (`md5(prosrc)` : voir les deux préambules).
6. **Une demande « classe » dans l'écran actuel des regroupements** : `regroupements_c11bis_admin` la montre comme un regroupement d'un seul
   élève, sans classe (`peut_creer_classe` faux). Rien ne casse, mais la direction ne peut pas « Placer » avant VT-D.

## Fait

| Fichier | Contenu |
| :--- | :--- |
| `20261210190000_ge_vitrine_reglages.sql` | colonne `demandes_horaires_famille.groupe_souhaite_id` + index, réglages `vitrine.placement_direct_famille` et `vitrine.cartes_max` (semés sans écraser), déclencheur de validation (INSERT et UPDATE) |
| `20261210190100_ge_vitrine_source_classe.sql` | **seule** réécriture des deux CHECK de `source` : ajoute `'classe'` (exige `groupe_souhaite_id`) |
| `20261210190200_ge_vitrine_coeur.sql` | `private.moteur_classer` (le coeur extrait), `moteur_candidats`, `moteur_creneaux_json`, retouche de `moteur_ordonner` (clé `_hors`), `classes_conseillees` reprise sur le coeur |
| `20261210190300_ge_vitrine_portes.sql` | `vitrine_pour_eleve`, `choisir_carte_vitrine`, `regler_placement_direct_famille`, `lire_reglages_vitrine`, aides `private.vitrine_*`, catalogue des gestes |
| `supabase/tests/scenarios_vitrine_*.sql`, `_vitrine_*.sql`, `concurrence_vitrine.sh`, `mesure_vitrine.sql` | preuves (voir la PR) |
| `supabase/tests/scenarios_af_liste_blanche_volatiles.sql` | deux lignes de plus : `choisir_carte_vitrine`, `regler_placement_direct_famille` |

## Décisions de ce lot (à relire)

* Une carte = un créneau (VT-2) ; le jeton `carte` est le md5 de `type | langue | signature des quatre semaines` : jamais un identifiant.
* Une classe sans enseignant en place et avec une place est montrée « Ouvre bientôt » et le choix la vise (source `classe`).
* Une classe vide dont le genre n'est pas fixé n'est jamais montrée à la famille (son côté serait inconnu).
* `moteur_ordonner` : un créneau publié (`_hors`) ne compte pas dans le meilleur score qui fixe la bande des classes. Sans cela, un créneau
  parfait pouvait faire passer une classe de « conseillée » à « possible » et changer l'ordre des classes (critère 6).
* La photo du prérequis est celle que lit la porte du placement (`profiles.photo_storage_key`), pas celle du moteur
  (`student_profiles.avatar_storage_key`) : la famille ne lit jamais « photo présente » quand la porte répond `photo_manquante`.
* `choisir_carte_vitrine` remplace une demande **en attente** (retrait avec motif, écrit au journal) ; une demande déjà validée par la
  direction n'est pas remplacée (`demande_en_cours`) ; la même carte avec une autre clé répond `deja_fait`.
* Le créneau personnalisé passe aussi par `choisir_carte_vitrine` (`p_carte = 'personnalise'`, `p_voeu`) : une seule porte d'écriture.

## Volume (critère 9)

Mesure : `supabase/tests/mesure_vitrine.sql` (CPU du processus, minimum de 5 appels). Machine partagée.

| Appel | 500 classes, 200 créneaux | 60 classes, 10 créneaux | 4 classes, 1 créneau |
| :--- | :-: | :-: | :-: |
| `vitrine_pour_eleve` | 290 ms | 40 ms | 20 ms |
| `classes_conseillees` (comparaison) | 240 ms | 60 ms | 20 ms |

Avant la retouche de ce lot, `classes_conseillees` coûtait 370 ms à 500 classes : le sous-SELECT des créneaux de chaque ligne en coûtait
les deux tiers (relancé à chaque tour de boucle) ; le compte des demandes par créneau publié, fait une fois et non plus par carte, a
retiré une centaine de millisecondes de la vitrine. Il reste : lecture des 500 classes (`moteur_classes`, 70 ms, dont `classes_numerotees`), boucle de
notation (environ 0,2 ms par candidat), tri de 700 lignes de 1,9 Ko (45 ms), regroupement en cartes. Piste si le budget doit être tenu à 500 :
séparer la ligne de tri (score, bande, clés) de la charge utile (critères, classe) et ne construire la charge que pour les lignes rendues ; ne
pas calculer `numero` pour la famille.
