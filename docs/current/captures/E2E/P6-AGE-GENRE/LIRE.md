# P6-AGE-GENRE : pour qui est la classe, sous son nom

Lot serveur P6 (`docs/current/REPRISE-2026-12-11/LIRE-EN-PREMIER.md` §5), demandé par les `LIRE.md` de
`ECARTS-DOSSIER-CLASSE`, `ECARTS-AUJOURDHUI` et `ECARTS-ACCUEIL-FAMILLE` (« public et étape de la classe »). Rien n'est
prouvé en production. La migration n'est pas installée : c'est le pilote qui l'installe.

## Inventaire (fait avant d'écrire)

| Cherché | Trouvé | Conclusion |
| :--- | :--- | :--- |
| Public de la classe | `groupes.type_public` (`enfant`, `adulte`), déjà lu par `mes_groupes_v`, `mes_groupes_famille_v`, `mes_seances_enseignant_v` ; absent de `mes_seances_v` | Déjà là ; ajouté à `mes_seances_v` (`groupe_type_public`) |
| Genre de la classe | `groupes.genre_public` (`hommes`, `femmes`, `indetermine`, migration 0077) et `groupes.mixte` (D1, 29/10/2026). La liste de la direction les rend déjà sous la forme `genre` : `mixte` si `mixte`, sinon `genre_public`, sinon `indetermine` | Existe, **n'était exposé par aucune des quatre vues** des écrans enseignant et famille |
| Âge minimum ou maximum d'une classe | **Aucun.** `cohortes_age` (`age_min`, `age_max_inclus`) décrit les tranches des profils d'élèves (`student_profiles.cohorte`) et des demandes, pas la classe ; aucune colonne de `groupes` ni d'`offres_horaires` ne porte de tranche | **Non exposé, non inventé.** Dire « 14-17 ans » demanderait une décision (tranche portée par la classe, ou déduite des membres) : à trancher par le directeur |
| Ce que l'application affiche | `TypePublicGroupe`, `t.admin.groupes.typeEnfant` / `typeAdulte`, et `libelleGenreClasse` (`admin.groupes.formulaire.genreGarcons`, `genreFilles`, `genreHommes`, `genreFemmes`, `genreMixte`) | Libellés existants réutilisés : **aucun texte nouveau**, rien à déclarer dans `tool/libelles_sources.json` |
| Écrans qui disaient déjà le public | Classes de l'enseignant (« Enfants », « Adultes ») et dossier de classe | Remplacés par la même ligne enrichie du genre |

## Règle (serveur)

`genre` (`groupe_genre` pour une séance) = `mixte` si la classe est mixte, sinon `genre_public`, sinon `indetermine` ;
**NULL pour une séance hors classe**. Le libellé est composé côté application (`libellePublicClasse`) : « Filles »,
« Garçons », « Femmes », « Hommes » (disent déjà le public), « Enfants · Mixte », « Adultes · Mixte », sinon le public
seul (« Enfants », « Adultes ») ; rien quand le serveur ne dit rien.

## Migration

`supabase/migrations/20261213200100_age_genre_classe.sql`. Strictement additive : `CREATE OR REPLACE VIEW` de quatre
vues, corps relus sur un Postgres rejoué avec toutes les migrations (`pg_get_viewdef`), colonnes ajoutées en
**dernière position** : `mes_groupes_v.genre`, `mes_groupes_famille_v.genre`, `mes_seances_v.groupe_type_public` et
`groupe_genre`, `mes_seances_enseignant_v.groupe_genre`. Options (`security_barrier`) et droits (ACL) vérifiés
identiques avant et après ; RLS inchangée. Seule nuance de forme : `g.id` entre dans le `GROUP BY` de
`mes_seances_enseignant_v` (une ligne par séance, rien ne change).

**DELETE : 0. DROP : 0. TRUNCATE : 0.**

Vérifié en local (Postgres 16 neuf, `stub_auth.sql`, toutes les migrations, puis les 253 scénarios de `ci.yml` et le
nouveau `supabase/tests/scenarios_age_genre_classe.sql`, tous sans erreur). Le nouveau scénario couvre les quatre vues
(filles, mixte, non déterminé, séance hors classe, ordre des colonnes, `security_barrier`, refus d'`anon`). Adaptés :
`scenarios_drapeaux.sql` et `scenarios_historique_classe_seance.sql` (ordre des colonnes, comme pour `seance_numero`).

**Non fait** : le scénario n'est pas dans `.github/workflows/ci.yml` (le garde-fou interdit aux agents d'y écrire). Le
pilote ajoute, après `scenarios_seance_numero.sql` :

```yaml
      - name: Scenario SQL age_genre_classe
        shell: bash
        run: psql -h postgres -U postgres -v ON_ERROR_STOP=1 -f supabase/tests/scenarios_age_genre_classe.sql
```

## Écrans

| Écran | Où |
| :--- | :--- |
| Aujourd'hui de l'enseignant (`journee_page.dart`) | Ligne sous le nom de la classe, sur la carte de la prochaine séance |
| Classes de l'enseignant (`mes_classes_page.dart`) | La ligne « Enfants » / « Adultes » dit le genre quand il est connu |
| Dossier de classe (`fiche_groupe_page.dart`) | Idem, sous le nom, dans l'identité de la classe |
| Accueil de la famille (`bloc_seance.dart`) | Ligne sous la date, avant « Séance N » |
| Classe, côté tuteur (`carte_seance_classe.dart`) | Ligne sous le nom de la classe |

Lecture : `GenreClasse.depuisSql`, `Seance` (`classePublic`, `classeGenre`), `SeanceEnseignant.groupeGenre`,
`GroupeEnseignant.genre`, `GroupSummaryVM.genre`. Aucun paramètre n'entre dans la ligne (libellés existants, sans texte variable) ; elle est isolée par `isolerSens` (U+2068 … U+2069) sauf dans l'identité du dossier de classe, où elle est jointe au cours et au niveau comme avant.

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette |
| :--- | :--- | :--- |
| Sous le nom d'une classe (enseignant, famille) | « Enfants » ou rien → « Filles », « Hommes », « Enfants · Mixte »… quand le serveur le dit | Maquette Classes de l'enseignant : « Garçons 14-17 ans » sous « Classe Ar-Rahma » ; `REPRISE-2026-12-11` §5 P6 |

Rien d'autre ne se déplace. **Écart à la maquette** : la tranche d'âge (« 14-17 ans ») n'est pas affichée, le serveur ne la
porte pas (voir l'inventaire).

## Captures

`enseignant_aujourdhui_*`, `enseignant_classes_*` (démonstration, classes de filles) et `famille_*` (bloc séance de
l'Accueil), 390 et 1440, clair et sombre (`test/capture/p6_age_genre_capture_test.dart`, sautée sans `CAPTURE_DIR`).
Non capturée : la carte de la classe du tuteur et le dossier de classe (code identique, **non vu**).
