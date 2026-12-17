# H9 : une base rapide, sûre et économe

Directeur, 17/12/2026 : « la base de données aussi, tu dois aller chercher les standards pour la rendre très efficace,
très performante, rapide et surtout économe […] qui ne fait pas tout tourner à l'infini ou bien pour juste trouver une
petite info. » Et : « Les pages se chargent très difficilement. »

## 1. Mesures en production (17/12/2026, `extensions.pg_stat_statements`, depuis la dernière remise à zéro)

| Rang | Ce qui coûte | Appels | Moyenne | Temps total |
| :- | :- | -: | -: | -: |
| 1 | Lecture du journal par Realtime (`postgres_changes`, requête `wal->>...`) | 4 589 571 | 8,6 ms | 39 440 s |
| 2 | `public.com_lister_fils()` (liste des conversations) | 35 510 | **1 032 ms** | 36 630 s |
| 3 | `lister_candidatures` | 4 722 | 636 ms | 3 001 s |
| 4 | `tache_minute` | 46 584 | 41 ms | 1 911 s |
| 5 | `com_non_lus_par_objet` | 12 694 | 101 ms | 1 277 s |
| 6 | `photos_personnes` | 38 821 | 24 ms | 916 s |
| 7 | `etat_dossier` | 19 080 | 36 ms | 686 s |
| 8 | `com_conversations_pour_objet` | 21 434 | 28 ms | 607 s |
| — | `vitrine_pour_eleve` (2 087 ms), `lister_enseignants` (711 ms), `indicateurs_admin` (342 ms), `dossiers_en_attente` (247 ms), `villes_proposees` (235 ms), `com_lister_fils_resume` (165 ms), `demandes_creneaux_direction` (113 ms) | | | |

Publication `supabase_realtime` : 9 tables (`annotation_layer`, `com_signaux`, `demande_evenements`, `groupe_creneaux`,
`groupe_membres`, `groupes`, `notifications`, `session_shared_content`, `sessions`).

## 2. Objectifs

BAS-1, BAS-2, BAS-3 (00-LIRE-D-ABORD §2), et en chiffres :
- `com_lister_fils` sous 50 ms en moyenne pour le compte qui a le plus de conversations ; ses appels divisés par 10 (pas
  de lecture périodique : la liste se relit sur un signal, pas sur une horloge) ;
- chaque fonction du tableau ci-dessus sous 150 ms au 95e centile, preuve par `EXPLAIN (ANALYZE, BUFFERS)` sur la
  base modèle remplie au volume de la production (ou par la lecture du plan en production, en `EXPLAIN` sans `ANALYZE`) ;
- le coût du rang 1 divisé par 5 : chaque table de la publication justifiée par un écran qui l'écoute ; ce qui peut
  passer par un signal léger (`realtime.broadcast_changes` déclenché en base, ou `com_signaux`) y passe ; aucune table
  écoutée par tous les clients quand quelques-uns seulement en ont besoin ; vérifier par la documentation Supabase
  (Context7) avant de changer ;
- `tache_minute` : sortie immédiate quand rien n'est à faire (chaque bloc précédé de son `EXISTS` indexé) ;
- conseiller Supabase (`get_advisors`, performance et sécurité) : 0 « unindexed foreign key » et 0
  « auth_rls_initplan » sur les tables lues par l'application ; les vues `SECURITY DEFINER` signalées passées en
  `security_invoker` quand c'est possible (lot VUES-DEFINER de `REPRISE-2026-12-11/LIRE-EN-PREMIER.md`).

## 3. Règles

- Lecture seule en production ; le pilote installe. Recopier chaque corps de fonction depuis la production.
- Une fonction réécrite rend **exactement** les mêmes colonnes, dans le même ordre, et les mêmes lignes : un scénario
  SQL compare l'ancienne et la nouvelle sur la base modèle remplie (jeu de données synthétique, aucun nom réel).
- Ajouter un index : `CREATE INDEX IF NOT EXISTS` (pas `CONCURRENTLY` dans une migration transactionnelle) ; vérifier
  la taille des tables en production d'abord (petites aujourd'hui : un index se crée en millisecondes).
- Pas de `DROP` de table, de colonne ni de donnée. Retirer une table de la publication est permis s'il est prouvé
  qu'aucun écran ne l'écoute (grep de `.stream(`, `.channel(`, `onPostgresChanges` dans `lib/`), et nommé en tête de la
  migration.
- Côté Flutter, seulement ce qui supprime une lecture périodique ou une double lecture des fonctions ci-dessus (fichiers
  `*_supabase.dart` et fournisseurs qui les appellent) ; aucun écran redessiné (lot H7).

## 4. Zone

Migrations `20261217900000`–`20261217999999` ; fonctions de la messagerie (`com_lister_fils*`, `com_non_lus*`,
`com_conversations_pour_objet`), de la liste des candidatures et des enseignants, `photos_personnes`, `etat_dossier`,
`vitrine_pour_eleve`, `indicateurs_admin`, `dossiers_en_attente`, `villes_proposees`, `demandes_creneaux_direction`,
publication Realtime, index. **Pas** les fonctions du remplacement (H2), des notifications et des annonces (H3), du
paiement (H1), ni `tache_minute` tant que H2 et H3 ne sont pas fusionnés (ils y ajoutent des blocs).

## 5. Preuves

`supabase/tests/scenarios_h9_equivalence.sql` (mêmes sorties avant et après, pour chaque fonction réécrite) ; plans
avant et après dans le rapport ; liste des tables de la publication avant et après, avec l'écran qui écoute chacune.
