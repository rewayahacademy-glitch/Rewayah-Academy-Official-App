# P6-SEANCE-NUMERO : « Séance 14 » dans la classe

Lot serveur P6 (`docs/current/REPRISE-2026-12-11/LIRE-EN-PREMIER.md` §5), demandé par les `LIRE.md` de
`ECARTS-DOSSIER-CLASSE` (ligne 8) et `ECARTS-AUJOURDHUI`. Rien n'est prouvé en production. La migration n'est pas
installée : c'est le pilote qui l'installe.

## Inventaire (fait avant d'écrire)

| Cherché | Trouvé | Conclusion |
| :--- | :--- | :--- |
| Colonne ou vue qui numérote les séances d'une classe | Aucune. `sessions` n'a ni rang ni numéro ; `mes_seances_v`, `mes_seances_enseignant_v`, `mes_groupes_famille_v` n'en portent pas | À créer |
| `rang_seance`, `numero`, `seance_numero` | `rang_seance` existe seulement dans `doit_demander_feedback` (migration `0033`) : le rang des séances d'UN élève, pour la cadence des avis. Sans rapport, non réutilisable | Écarté |
| Nombre total de séances prévu (programme, classe) | Aucun. `nb_seances` n'existe que pour la prière et l'horloge du lieu (autre sujet) | **Pas de « sur y »** : le serveur ne l'invente pas, l'écran n'affiche que le rang |
| Vues lues par les écrans | Enseignant : `mes_seances_enseignant_v` (une ligne par séance). Famille et élève : `mes_seances_v` (une ligne par séance et élève). Dossier de classe : horloge de la classe, séance retrouvée par son identifiant dans les séances de l'enseignant | Le rang s'ajoute à ces deux vues |

## Règle (serveur seulement)

`seance_numero` = nombre de séances de la même classe, non supprimées et ni `canceled` ni `canceled_late`, dont le
début est antérieur ou égal à celui de la séance (égalité départagée par l'identifiant). `NULL` pour une séance hors
classe et pour une séance annulée elle-même. Les autres états (tenue, prévue, enseignant ou élève absent, incident
technique) comptent : la séance a eu sa place dans la suite de la classe. **À confirmer par le directeur** : une séance
« non tenue » compte-t-elle dans le rang ?

## Migration

`supabase/migrations/20261213100000_seance_numero.sql`. Strictement additive : `CREATE OR REPLACE VIEW` de
`mes_seances_v` (corps de `20261129800000`) et de `mes_seances_enseignant_v` (corps de `20261107500000`), une seule
colonne ajoutée **en dernière position**, `seance_numero`. RLS, options (`security_barrier`) et droits inchangés ; aucune
donnée personnelle dans le fichier.

**DELETE : 0. DROP : 0. TRUNCATE : 0.** (Compté par `grep -ciE "\b(delete|drop|truncate)\b"`, résultat 0.)

Vérifié en local : Postgres 16 neuf, `supabase/tests/stub_auth.sql`, puis toutes les migrations dont la nouvelle, sans
erreur ; puis `supabase/tests/scenarios_seance_numero.sql` (une classe, trois séances dont une annulée : rangs 1 et 2 pour
l'enseignant et pour la famille, rien pour l'annulée) : 6 contrôles verts.

**Non fait** : le scénario n'est pas ajouté à la liste de `.github/workflows/ci.yml`. Le garde-fou du dépôt interdit aux
agents d'écrire dans `.github/`. Le pilote doit ajouter, après le scénario `raccordement_1016` :

```yaml
      - name: Scenario SQL seance_numero
        shell: bash
        run: psql -h postgres -U postgres -v ON_ERROR_STOP=1 -f supabase/tests/scenarios_seance_numero.sql
```

## Écrans

Le champ est lu par `Seance` (`service_planning.dart`) et `SeanceEnseignant` (`modeles_enseignant.dart`), passe par
`SeanceFamille` puis `AffichageSeance`. Affichage, sans rang : rien (jamais « Séance 0 ») ; une valeur absente, nulle ou
inférieure à 1 est ignorée (`numeroDeSeance`).

| Écran | Où |
| :--- | :--- |
| Aujourd'hui de l'enseignant (`journee_page.dart`) | Une ligne « Séance 14 » sous le nom de la classe |
| Dossier de classe de l'enseignant (`fiche_groupe_page.dart`, via `CarteSession`, `HeuresSeance`) | Une ligne « Séance : 14 » au-dessus de la durée |
| Accueil de la famille (`bloc_seance.dart`) | Une ligne « Séance 14 » sous le titre du bloc |
| Classe, côté tuteur (`carte_seance_classe.dart`) | Une ligne « Séance 14 » sous l'état |

Textes : `tc.groupe.carte.seanceLibelle` et `seanceRang` (fr « Séance », en « Session », ar « الحصة »), déclarés dans
`tool/libelles_sources.json`. Non branché : l'Espace Classe de l'élève (`espace_groupe_page.dart`) et l'Accueil du Mode
Accessibilité n'ont pas reçu le rang (la lecture y passe par l'horloge, pas par les séances) ; à faire sur ordre.

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette |
| :--- | :--- | :--- |
| Carte de séance (enseignant, famille) | Pas de rang → une ligne « Séance N » quand le serveur le rend | Maquettes classe et Aujourd'hui : « Séance 14 » ; `REPRISE-2026-12-11` §5 P6 |

Rien d'autre ne se déplace.

## Captures

`enseignant_*` (Aujourd'hui, démonstration) et `famille_*` (bloc séance de l'Accueil, une séance fabriquée de rang 14),
390 et 1440, clair et sombre, vraies polices (`test/capture/p6_seance_numero_capture_test.dart`, sautée sans
`CAPTURE_DIR`). Non capturés : le dossier de classe (la ligne « Séance : 14 » de `HeuresSeance` n'apparaît pas dans la
démonstration de l'écran, dont l'horloge ne porte pas la séance) et la classe du tuteur ; leur code est identique en
principe mais **non vu**.
