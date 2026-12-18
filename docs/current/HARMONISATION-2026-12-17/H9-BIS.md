# H9-BIS : lectures lentes de la base (harmonisation du 17/12/2026)

Branche `claude/h9-bis`, PR brouillon. **Aucun fichier Dart.** Statut : À LIVRER, non prouvé en production.

## Ce qui est faux, bloqué ou non prouvé (d'abord)

- **Les documents cités par la consigne n'existent pas dans le dépôt** : `00-LIRE-D-ABORD.md`, `H9-BASE.md`, `RUNBOOK-SUPPLEMENT.md` (seuls H1-ETUDE-SCENARIOS, H5-DIAGNOSTIC, H8-MESURES sont présents). La méthode a été prise sur la migration `20261217900000_h9_messagerie_lot.sql` et son scénario.
- **Les temps de production ne sont pas reproductibles ici.** Je n'ai fait que des lectures en production (EXPLAIN y est refusé). La production coûte 10 à 16 fois plus par page de tampon que ce bac à sable (≈19 µs contre 1,5 µs), parce que la requête de réplication Realtime (`realtime.list_changes`, 4,6 M appels, 39 489 s cumulées) tient la base (hors lot : la publication attend l'accord du directeur). **Le p95 < 150 ms n'est donc pas mesurable ici ni prouvé.** La mesure fiable est le nombre de tampons par appel (indépendant de la machine), comparé aux tampons par appel de `pg_stat_statements` en production.
- **Seules 3 familles sont réécrites** sur 8 demandées. `vitrine_pour_eleve` (priorité 1) et `lister_candidatures` (priorité 2) ne sont PAS améliorées : voir plus bas.
- Corps de production = corps du dépôt pour toutes les fonctions visées (md5 de `prosrc` identiques) ; aucune dérive.

## Fonctions réécrites (ordre d'installation)

Aucune migration ne contient DROP, DELETE ni TRUNCATE (0/0/0), ni BEGIN/COMMIT de premier niveau. Chacune : préflight md5 du corps de production, `CREATE OR REPLACE` (même signature, propriétaire, SECURITY DEFINER, volatilité, search_path, droits), postflight des attributs et droits, rafraîchissement du md5 F86 dans le commentaire de la fonction (`COMMENT ON FUNCTION`). Rejouables.

| # | Migration | Fonctions | Préflight md5(prosrc) production |
|---|---|---|---|
| 1 | `20261218900000_h9bis_direction_dossiers.sql` | `indicateurs_admin()`, `dossiers_en_attente()` | `9cc044eb…b7`, `c4ae2264…89` |
| 2 | `20261218900100_h9bis_villes_proposees.sql` | `villes_proposees(int,int)` | `0828009b…09` |
| 3 | `20261218900200_h9bis_lister_enseignants.sql` | `lister_enseignants(jsonb,text,int)` | `ee0aaf21…02` |

### Mesures locales (volume de production et au-delà), tampons / ms

| Fonction | Avant | Après | Production (tampons/appel, ms) |
|---|---|---|---|
| `villes_proposees(60,12)` | 18 966 / 31 ms | **585 / 5 ms** | ≈10 800 / 235 ms |
| `dossiers_en_attente()` | 29 427 / 195 ms | **566 / 7 ms** | 6 898 / 247 ms |
| `indicateurs_admin()` | 70 620 / 288 ms | 43 206 / 75 ms | 9 114 / 342 ms |
| `lister_enseignants('{}','activite',1)` | 15 304 / 106 ms | 10 051 / 91 ms (−34 % tampons) | 10 739 / 711 ms |

Causes : appels de fonctions SECURITY DEFINER par ligne dans un WHERE (rôle, exception super-administrateur, genre du lecteur) ramenés à une valeur calculée une fois, agrégation par compte ; dans `villes_proposees`, le filtre de décalage s'évaluait sur 34 215 villes au lieu de 356 fuseaux (barrière `OFFSET 0`) ; dans `lister_enseignants`, la phase était calculée deux fois (second parcours des candidatures supprimé). Le coût restant d'`indicateurs_admin` en local vient de `ge_familles_etats` sur 5 000 élèves de la fixture (51 en production) : non représentatif. Le gain de `lister_enseignants` est modeste (−34 % de tampons), ce qui ne suffit pas à garantir <150 ms.

### Preuve d'équivalence (ancien corps recopié dans le scénario, rôles comparés)

- `supabase/tests/scenarios_h9bis_direction.sql` : 24 appels identiques (super-administrateur homme, direction femme, direction homme, direction sans genre, comptable, compte désactivé ; file vide et pleine) + droits.
- `scenarios_h9bis_villes.sql` : 920 appels identiques (décalages −840..840, NULL, 841, limites 1/12/20/99, avec et sans authentification) + droits.
- `scenarios_h9bis_enseignants.sql` : 165 appels identiques (5 appelants × 33 filtres, tris, pages) + droits.
- Rejoués avec succès après les trois migrations : af_liste_blanche_volatiles, b18_security_definer, cand_l1b_forme_compte, dispense_entretien, etape3, etape4, f86_dossiers_en_attente, ge_personnes, horloge_lieu_b, lp1_liste_enseignants, mfa_admin, personnes_lectures, r2, salle1_tout_ici, sec1_praxis.
- Limite : `dossiers_en_attente` ordonne par date seule ; l'ordre des ex æquo n'est pas défini, avant comme après. Le scénario utilise des dates distinctes.

## Fonctions non touchées, et pourquoi

- **`vitrine_pour_eleve` (2 087 ms en production).** Avec des données à l'échelle de la production (3 classes, 4 enseignants, 6 demandes) : ≈8 300 tampons (production : 10 223), 108 ms à chaud en local. L'essentiel passe dans `private.vitrine_cellules` → `private.of_nombres_profil` (par élément : `moteur_fuseau_valide`, `moteur_minutes_ref`, 1 635 appels pour 168 triplets distincts). J'ai écrit et prouvé équivalent un raccourci pour `private.moteur_fuseau_valide` (nom présent dans `app_private.fuseaux_connus`, 1 196 noms en production, accepté sans sous-transaction), puis **mesuré : aucun gain réel** (108 ms avant, 110 ms après, sortie identique). Abandonné, non livré. Piste restante, non engagée (preuve d'équivalence du moteur trop large pour ce lot) : mémoriser `moteur_minutes_ref` par triplet distinct dans `of_nombres_profil`, ou calculer les nombres de profil une fois par enseignant. Le 2 087 ms de production est surtout de la contention (Realtime), pas du calcul seul.
- **`lister_candidatures` (636 ms, 4 722 appels).** 32 195 tampons en local dont 25 492 pour la requête des compteurs : fonctions par ligne inhérentes (`candidature_complement_en_cours`, `perf_bloquee_salle3`, `cand_indisponible`, `be_nouvelle`, recherches d'événements), déjà optimisées par PERSONNES-PERF. Aucun gain sûr à équivalence prouvable sans changer le schéma (drapeaux stockés par candidat) : hors lot.
- **`demandes_creneaux_direction`** (2 293 tampons, 27 ms local), **`com_non_lus_par_objet`** (3 933 tampons, 5 ms local), **`etat_dossier`** (15 tampons, 0,4 ms), `photos_personnes`, `com_conversations_pour_objet` : à l'échelle locale la fonction est déjà rapide ; le temps de production vient de la contention, pas du plan. Gain non réel : non touchées.

## Ce qui reste

1. La contention Realtime (publication) : probablement le plus gros levier de « pages lentes ».
2. `lister_candidatures` : drapeaux calculés et stockés par candidat (migration de schéma à décider).
3. `vitrine_pour_eleve` : mémoïsation du moteur de minutes (voir ci-dessus).
4. Après installation : relire `pg_stat_statements` par le pilote pour comparer les tampons par appel à ceux de cette page.
