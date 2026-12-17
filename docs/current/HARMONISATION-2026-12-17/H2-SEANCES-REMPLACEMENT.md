# H2 : la présence réelle de l'enseignant (faille « entrer quelques secondes, ressortir »)

Directeur, 17/12/2026 : « quand un enseignant est absent ou bien en retard, le système propose de le remplacer, mais il y a
une faille. Il peut rentrer, quelques secondes ressortir, et c'est bon, le système n'envoie plus une autre alerte. Et
ensuite, il peut revenir quand il veut. »

Règle unique du remplacement : `DECISION-REMPLACEMENT-2026-11-07.md` (alerte à toute l'équipe, rang, fenêtre). Ce lot ne
crée **aucun second circuit** : il corrige la notion de présence et rend le circuit existant répétable.

## 1. Le défaut, prouvé en production (17/12/2026)

- `private.remplacement_titulaire_entre(session)` = `EXISTS` d'une ligne `session_events` `joined` du titulaire, sans
  regarder s'il est ressorti.
- Utilisée par `private.remplacement_auto_passer` (étapes a, b, c, d), par `remplacement_auto_a_faire` et voisines ;
  `private.snt_enseignant_entre` (étape e, séance non tenue) passe par `private.a3bis_premier_entre` (même défaut : « est
  entré une fois »).
- Étape b : dès cette première entrée, une ligne `remplacement_inutile` est écrite ; l'index unique
  `remplacements_preparation_unique (session_id, evenement)` interdit toute nouvelle pré-alerte pour la séance : **le
  circuit est fermé pour toujours**.
- `private.as_sorties_enseignant` (tâche minute) voit bien la sortie de plus de `salle.sorties.delai_secondes` (60 s en
  production) mais ne fait qu'un push à la direction.
- Réglages en production : `remplacement.avertissement_minutes` 3, `perte_acces_minutes` 8,
  `debut_remplacant_minutes` 11, `alerte_direction_minutes` 3, `seance_non_tenue_minutes` 30,
  `fenetre_priorite_secondes` 8, `salle.sorties.delai_secondes` 60. **Aucune valeur en dur** : tout se lit par
  `private.remplacement_reglage` ou `public.app_config_int`.

## 2. La règle, en une phrase

**Un enseignant est présent quand sa dernière connexion à la salle est ouverte, ou fermée depuis moins de
`salle.sorties.delai_secondes` ; dès qu'il ne l'est plus pendant son cours, la classe redevient « sans enseignant » et
le circuit unique du remplacement repart, autant de fois qu'il le faut.**

## 3. Ce qu'il faut construire (serveur seulement, plage `20261217200000`–`20261217299999`)

1. `private.enseignant_present(p_session uuid, p_enseignant uuid, p_maintenant timestamptz) returns boolean`, `STABLE`,
   `SECURITY DEFINER`, `search_path = ''` : dernière ligne `joined`/`left` de cette personne pour cette séance à
   `p_maintenant` (index `session_events_session_profile_ts_ix` déjà là) ; `joined` → vrai ; `left` depuis moins du délai
   → vrai ; sinon faux ; aucune ligne → faux.
   - Lire d'abord `supabase/functions/livekit-webhook/` : si une sortie due à une **identité en double** (même personne,
     second appareil : `create-room-token` remplace la première connexion de la même identité) est écrite comme `left`
     après le `joined` du nouvel appareil, la présence serait fausse. Le prouver ou l'écarter par un scénario, et
     corriger à l'endroit juste (webhook ou fonction), une seule fois.
2. `remplacements_preparation` : colonne `cycle smallint NOT NULL DEFAULT 1` ; nouvel index unique
   `(session_id, evenement, cycle)` créé **avant** de retirer l'ancien `remplacements_preparation_unique` (le seul `DROP`
   admis du lot : un index remplacé, aucune donnée touchée). Les lignes existantes restent au cycle 1.
3. Cycle courant d'une séance = `max(cycle)`. Toutes les fonctions qui lisent ou écrivent `remplacements_preparation`
   (`remplacement_auto_passer`, `remplacement_auto_a_faire`, `remplacement_fenetres_passer`, `remplacement_choisir_pret`,
   `se_declarer_pret_remplacement`, `offres_remplacement`, et toute autre trouvée par `grep`) raisonnent sur le cycle
   courant. Recopier chaque corps depuis la **production** (`pg_get_functiondef`) avant de le modifier : le dépôt peut être
   en retard d'une version.
4. `remplacement_auto_passer` :
   - a (cycle 1, inchangé sauf la présence) : à `T + avertissement`, titulaire **non présent** → pré-alerte cycle 1.
   - b : titulaire présent pendant une pré-alerte ouverte du cycle courant → `remplacement_inutile` **du cycle courant**.
   - **a-bis (nouveau)** : séance en cours (entre `started_at` et `ended_at`), pas de remplaçant pris, cycle courant clos
     par `remplacement_inutile`, l'enseignant effectif **non présent** (sorti depuis plus du délai) → pré-alerte du cycle
     suivant aux enseignants candidats (même requête que a), notification `remplacement_avertissement` au titulaire
     (« revenez dans N minutes »), journal `replacement_pre_alert` avec `cycle`.
   - c : absence automatique à `T + perte` pour le cycle 1 ; pour un cycle n ≥ 2, à `pré-alerte du cycle n + (perte −
     avertissement)`. Même rang, même fenêtre, même enseignant prêt (cycle courant).
   - d, e : « entré » devient « présent » là où il le faut ; une séance où l'enseignant n'a été présent que quelques
     secondes **n'est pas tenue**. Lire `docs/current/paie/COMPTAGE-DES-MINUTES.md` et la paie (`c29_*`) : la paie suit les
     minutes de présence réelles, pas « est entré une fois » ; si elle suit l'entrée seule, le corriger dans ce lot.
5. Le titulaire qui revient **après** qu'un remplaçant a pris le cours n'enseigne plus cette séance : vérifier
   `motif_refus_salle` et `create-room-token` (enseignant effectif) ; il lit une phrase vraie (« Un remplaçant a pris votre
   cours »), jamais une erreur technique. Corriger seulement si le comportement est faux.
6. Remplaçant qui sort à son tour : même règle sur l'enseignant effectif (cycle suivant, alerte à l'équipe sauf les
   deux personnes déjà passées). À faire après 1 à 5 ; s'il ne tient pas dans le lot, l'écrire « NON FAIT » avec la
   raison.
7. `remplacement_auto_a_faire` (sortie rapide de la tâche minute) inclut le cas a-bis par un `EXISTS` indexé : rien ne
   tourne quand aucune séance n'est en cours.
8. Les canaux (courriel, push) **ne sont pas** de ce lot : H3 les règle (H3 bloque dans `courriel_enfiler` les
   courriels de la direction des étapes d et e). Ce lot écrit dans `public.notifications` comme aujourd'hui, mêmes
   événements, avec **une seule addition** : à l'étape e, un push `seance_reportee_direction` à chaque compte de la
   direction (`private.push1_ajouter`, même forme qu'à l'étape d), pour que la direction ne l'apprenne plus par le seul
   courriel.

## 4. Carte des conséquences (à recopier dans la PR, chaque maillon coché avec sa preuve)

| Maillon | Attendu |
| :- | :- |
| Enseignant sort 3 s puis revient | Rien ne change (délai de grâce) |
| Enseignant sort plus de 60 s pendant son cours | Une minute plus tard au plus : pré-alerte du cycle suivant à l'équipe, avertissement au titulaire, push à la direction (existant) |
| Il revient avant qu'un remplaçant accepte | `remplacement_inutile` du cycle ; les enseignants prêts sont prévenus ; il enseigne |
| Personne ne revient, un remplaçant accepte | Rang, fenêtre, `remplacement_pris` ; le remplaçant entre ; la paie de la séance va au remplaçant |
| Le titulaire revient après | Refusé comme enseignant de la séance, avec une phrase vraie |
| Personne n'est présent à `T + 30 min` | Séance non tenue, reportée (circuit SNT existant) |
| Élève et famille | Ce que montre `mes_seances_v` (ou la vue qui porte l'état de la séance) : le dire dans le rapport, ligne par ligne |
| Tâche minute | Sortie immédiate sans séance en cours (EXPLAIN dans le rapport) |

## 5. Preuves exigées

- `supabase/tests/scenarios_h2_presence.sql`, qui rejoue avec des instants fixés (`p_maintenant`) : passage de 3 s ;
  sortie de 61 s ; retour pendant la pré-alerte ; deuxième sortie (cycle 3) ; remplaçant pris ; titulaire qui revient
  après ; identité en double ; séance non tenue malgré une entrée de 5 s ; aucune pré-alerte hors des heures de cours.
- La migration passe sur la base modèle locale (`createdb -T base_nue h2`) puis les scénarios existants du remplacement :
  `scenarios_snt_seance_non_tenue.sql` et tout `scenarios_*rempla*`, `scenarios_a3bis*`, `scenarios_*sortie*` : sorties
  collées dans le rapport.
- Mots d'effacement comptés (`DELETE`, `DROP`, `TRUNCATE`) et écrits en tête de la migration.
