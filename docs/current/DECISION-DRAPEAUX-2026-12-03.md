# Décision du 03/12/2026, vers 21h40 : un seul drapeau, et seulement dans le détail d'un profil

Cette décision remplace celle du même jour à 21h05 (« pays d'origine obligatoire, deux drapeaux quand
l'origine et la résidence diffèrent ») et la précédente (« chacun doit avoir son drapeau affiché à côté de
lui dans toute l'app »).

> « OK on va limiter un peu l'affichage des drapeaux je pense que c'est les avatars ça marche pas, il faut
> peut-être les laisser dans les détails des profils, et aussi se limiter à un seul pays (celui du fuseau
> horaire du user) car l'interface commence à être polluer. » (directeur, 03/12/2026)

## La règle

1. **Aucun drapeau sur un avatar, nulle part** : listes, vignettes de la salle, en-têtes, piles, messagerie,
   barre latérale.
2. **Un drapeau seulement dans le détail d'un profil** (dossier d'une personne, fiche d'un élève, fiche d'un
   enseignant), à côté du pays écrit en toutes lettres.
3. **Un seul pays : celui du fuseau horaire de la personne** (sa résidence). Plus de second drapeau ; le
   pays d'origine n'est plus affiché et n'est plus demandé dans l'interface (la pile « À faire » ne le
   réclame plus).

## Arbitrage du pilote (standards internationaux)

- Le fuseau horaire est un identifiant IANA (par exemple `Europe/Paris`). Il se traduit en pays (ISO 3166-1
  alpha-2) par la table `zone1970.tab` de la base IANA, puis `zone.tab` pour les anciens identifiants.
- Un fuseau partagé par plusieurs pays, un fuseau absent ou un identifiant générique (`UTC`, `Etc/*`)
  n'affichent **aucun** drapeau : on n'invente pas un pays.
- Le pays est toujours écrit en toutes lettres à côté du drapeau. Le drapeau seul ne suffit ni pour
  l'accessibilité (WCAG 1.1.1, texte de remplacement) ni pour les pays aux drapeaux voisins.

## Qui fait quoi

- Le composant commun du drapeau et la lecture groupée `drapeaux_personnes` sont dans la zone de l'autre
  pilote (refonte de la gestion des élèves), prévenu le 03/12. Il adapte le composant : plus de drapeau dans
  l'avatar, un drapeau dans le détail du profil.
- Les maquettes D1 à D3 de la refonte des espaces sont corrigées dans ce sens avant d'être présentées.

## Autocritique du pilote

Le pilote a laissé les maquettes mettre un ou deux drapeaux sur chaque avatar sans arbitrer. Il voyait
pourtant sur les captures que l'interface se chargeait. Le directeur le rappelle : « tu as l'obligation
d'arbitrer quand tu sais qu'une chose ne va pas bien (utilise les standards internationaux) c'est pour cela
que tu es là. »

## Amendement du 12/12/2026 : le drapeau aussi dans la liste « Nos enseignants »

Le directeur, le 12/12/2026 (vu sur son téléphone) : le drapeau du pays doit apparaître aussi dans la liste de
« Nos enseignants » en défilant, pas seulement dans la fiche. Cet amendement ne change qu'un point de la
décision ci-dessus (« seulement dans le détail d'un profil ») : **la liste « Nos enseignants » est le seul
écran de liste qui montre le drapeau**. Tout le reste tient : jamais sur un avatar, un seul drapeau, celui du
pays du fuseau horaire (`PaysEnseignant.duFuseau`, `paysDuFuseau`), le nom du pays écrit en toutes lettres à
côté, aucun pays pour un fuseau générique ou partagé. Il se pose sur la ligne de légende de la personne, avant
les langues. Pour cela le serveur ajoute `fuseau` à chaque ligne de `nos_enseignants` (migration
`20261212100000_nos_enseignants_photos_fuseau.sql`). Le test de garde
(`test/features/drapeaux_enseignants/pays_du_fuseau_profil_test.dart`) nomme cette page parmi les usages
autorisés ; toute autre liste reste refusée.
