# Le site doit dire quand on paie vraiment : à mettre en ligne (pour le pilote)

**Le fait.** L'application débite le premier mois **avec la demande** et le rend en entier si la classe n'ouvre pas ou si la demande est retirée. Le site en
ligne dit : « rien n'est facturé avant l'ouverture ». Le directeur, le 22/12/2026 : « Mais tu peux changer pour être plus claire. »

**Prêt**, sur la branche `claude/peaceful-babbage-kw51qm`, dossier `site-public/` seulement :

- `1e4ac5309` : la phrase du paiement, dans les cinq langues. Vérifié le 22/12 sur la version en production (`d756cdc39`) : mêmes résultats de tests avant et
  après, site construit, phrase relue à l'écran en français et en arabe ;
- la page de contact avec le WhatsApp officiel, +44 20 4620 6465 (partie `site-public` de `a342c362b`), donné par le directeur le 22/12.

Le reste de la branche (vidéos, marque, supports) ne touche pas l'application.

**Reste à faire par le pilote** (cette session n'y a pas touché) :

1. Une nouvelle version des textes juridiques (conditions, annulation et remboursement), qui gardent l'ancienne phrase. Proposition : « Avant, votre demande
   attend, et le premier mois payé est gardé : il vous est rendu en entier si la Classe n'ouvre pas ou si vous retirez la demande. » et « Si la Classe n'ouvre
   pas faute d'inscrits, le premier mois payé vous est rendu en entier. »
2. « Une classe ouvre dès trois inscrits » sur le site, alors que le réglage `groupe.minimum_lancement` vaut 4.

**À vérifier après** : `https://rewayahacademy.com/fr/tarifs` dit « Le premier mois se paie avec la demande ».

**Ce que cela débloque** : cinq vidéos d'inscription (9, 11, 52, 96, 108). `outils/video/serie-voix/publication/calendrier.py --suite` lit le site en ligne et les
laisse partir dès que la phrase y est.

**Décidé par le directeur, le 22/12/2026.** À la question « La carte doit-elle être débitée dès la demande, ou seulement au premier cours ? », il a répondu :
« **Dès la demande, sinon on peut pas affecter un prof** ». L'application ne change pas ; ce sont les textes qui changent. Ne plus reposer la question.

**Qui le fait** : la session « Lancement final DY Academy », qui fait les mises en ligne depuis le 22/12 (cette session-ci n'a pas pu lui écrire, essayé deux fois,
à 17 h 11 et à 20 h 25 UTC : « resource was not found » ; ne pas réessayer, le directeur lui donne la consigne, ou dit oui à cette session-ci). Vérifié de nouveau sur la version en ligne `23f8b7f97` : les deux
changements s'appliquent sans conflit, 203 tests réussis avant et après, la phrase est sur l'accueil, les tarifs, « Comment ça marche » et la page des familles.
Les textes juridiques sont aussi dans l'application (`textes_juridiques.dart`, version 2026-11-v2) : nouvelle version à faire relire par le directeur.

**Relu le 22/12 à 20 h 10 UTC** : le site en ligne dit toujours « Rien n'est facturé avant l'ouverture de la classe ». Le dossier du site n'a pas changé entre
`23f8b7f97` et `945d6baa2` (`main`) : la correction s'y pose telle quelle.
