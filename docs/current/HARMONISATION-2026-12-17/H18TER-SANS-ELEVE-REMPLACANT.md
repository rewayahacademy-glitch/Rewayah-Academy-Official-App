# H18-TER : une séance où aucun élève ne peut entrer est annulée, même si un remplaçant l'a prise (18/12/2026)

Lot du pilote, écrit le 18/12 vers 21 h UTC. Branche `claude/h18ter-sans-eleve-remplacant`.
Migration `20261220600000_h18ter_sans_eleve_remplacant.sql`, à installer **après H23** : le préflight de H23 lit
`private.remplacement_auto_passer` tel qu'H18-BIS l'a laissé.

## 0. D'abord ce qui est faux, bloqué ou non prouvé

- Rien n'est installé ni prouvé en production.
- J'avais dit au directeur, le 18/12 au soir, que la séance d'essai du 19/12 (16 h UTC, classe sans élève), dont il a pris le remplacement, serait annulée seule à T + 30. **C'était faux** avec H18-BIS seul : H18-BIS n'annule pas une séance qu'un remplaçant a prise. Elle aurait été reportée (une nouvelle date pour une classe sans élève), et la direction alertée que ni le titulaire ni le remplaçant n'étaient dans la salle. Ce lot corrige la règle. Il doit être installé avant le 19/12 à 16 h UTC.
- Le remplaçant d'une séance ainsi annulée ne reçoit aucun message. Il lit l'annulation et sa phrase sur la séance, comme le titulaire. Le cas n'arrive plus qu'avec un remplacement pris avant H23, ou pris avant qu'un élève perde son accès.

## 1. Ce qui change

Le seul changement est dans `private.remplacement_auto_passer` : le corps d'H18-BIS est recopié, son md5 vérifié, et deux conditions changent.

- **d.** À T + `remplacement.alerte_direction_minutes`, quand aucun élève ne peut entrer, l'alerte « personne dans la salle » ne part pas à la direction, qu'un remplaçant ait pris la séance ou non.
- **e.** À T + `remplacement.seance_non_tenue_minutes`, une séance non tenue où aucun élève ne peut entrer est annulée, avec sa phrase et sa trace (`seances_sans_eleve`), sans report, qu'un remplaçant l'ait prise ou non. Une séance tenue (le remplaçant est venu) n'est jamais annulée.

Rien d'autre ne change. La paie ne compte jamais une séance annulée.

## 2. Preuves locales

Postgres nu : `stub_auth.sql`, puis toutes les migrations de la branche, puis les douze scénarios qui passent par `private.remplacement_auto_passer`. Tous sont verts :

- `h18bis_sans_eleve` : K3 (« remplaçant en route, élève suspendu ») est maintenant annulée, n'est pas alertée à la direction et n'est pas reportée ;
- `h18_nouvelle_date`, `h17_bout_en_bout`, `harmonisation_a_fuseau_sortie`, `regles_a3_ordre`, `calendrier_pauses`, `seance_ouverte_jeton`, `h2_presence`, `remplacement_auto`, `a3bis_remplacement`, `harmonisation_a_pret_par_rang` ;
- `snt_seance_non_tenue` : K3 (« remplaçant pris mais pas entré, la séance est reportée ») reçoit un élève qui peut entrer, comme K4 l'avait reçu avec H18-BIS. Ce que le scénario vérifie ne change pas.

Mots d'effacement (DROP, DELETE, TRUNCATE) : 0.
