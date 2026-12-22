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

**Ce que cela débloque** : cinq vidéos d'inscription (9, 11, 52, 96, 108). `outils/video/serie-voix/publication/calendrier.py --suite` lit le site en ligne et les
laisse partir dès que la phrase y est.

**Autre lecture possible.** Le directeur a écrit : « on paye mais rien n'est prélevé avant le début des cours ». Si c'est ce qu'il veut vraiment, il faut changer
l'application (garder la carte et ne débiter qu'à l'ouverture), pas le site. À lui faire trancher avant de changer quoi que ce soit au paiement.
