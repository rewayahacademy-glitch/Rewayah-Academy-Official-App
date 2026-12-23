# « 8 élèves sur 6 places » : chaque élève compte une fois (23/12/2026)

**Pas installé en production, pas prouvé par le directeur.** Joué sur une copie locale complète.

- **Ce qu'une famille voyait.** Deux personnes du même foyer dans la même classe : l'accueil disait « 8 élèves sur 6 places » pour
  une classe de 4.
- **La cause.** Le serveur comptait chaque élève autant de fois que le foyer a de membres dans la classe.
- **La correction.** Chaque élève compte une fois. Un élève parti ne compte pas, comme avant. Une famille avec un seul enfant dans la
  classe lit le même nombre qu'avant. Un autre foyer ne lit toujours rien.

## Pour la session qui installe

- Migration : `supabase/migrations/20261226220000_famille_compte_eleves.sql`. Une vue réécrite (`CREATE OR REPLACE`), un mot ajouté.
- **Compte des mots, commentaires compris : DELETE 0, DROP 0, TRUNCATE 0, INSERT 0, UPDATE 0.** Aucune donnée écrite.
- Empreinte de la vue avant : `c4b4452199f4eda991833677c0b0277a`, lue en production le 23/12 (lecture seule), la même que sur la copie
  locale. Après : `e192aa711e7620bcb960adfe7cc063f8`. Toute autre empreinte arrête l'installation.
- Rejouable. Aucun ordre à respecter avec les autres migrations en attente.
- Scénario : `supabase/tests/scenarios_famille_compte_eleves.sql`, rouge avant (lu 8, attendu 4), vert après ; ajouté à la liste que
  rejoue la CI.
