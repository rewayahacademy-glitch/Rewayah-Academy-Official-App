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

## Accord du directeur, et ce qui reste (22/12/2026, au soir)

« **Oui, il faut mettre les corrections en ligne sur le site, le numéro et tout.** » Livraison à part, avec le dossier du site seulement : PR 1054, branche
`claude/site-paiement-whatsapp-1222`. La même phrase et le même numéro que ci-dessus, posés sur `main` `093072b11`.

**Restent deux phrases dans les textes juridiques** (`legal/conditions`, section 1 ; `legal/annulation-remboursement`, section 3). Elles disent encore que rien
n'est facturé avant l'ouverture. Ce sont les mêmes textes dans l'application (`assets/i18n`, `juridique.conditions` et `juridique.annulation`) : les deux se changent
ensemble, après l'accord du directeur. Le contrat de la famille (`CONTRATS-1222`, partie 4) dit déjà la vérité. Proposition, à relire :

| Langue | Conditions | Annulation et remboursement |
| :--- | :--- | :--- |
| Français | Une Classe ouvre quand assez d'élèves sont inscrits. Le premier mois se paie avec la demande ; il vous est rendu en entier si la Classe n'ouvre pas, ou si vous retirez votre demande avant le premier cours. | Si la Classe n'ouvre pas faute d'inscrits, le premier mois vous est rendu en entier. |
| Arabe | يُفتتح الفصل متى اكتمل فيه عدد كافٍ من المسجَّلين. ويُدفع الشهر الأول مع الطلب، ويُردّ إليكم كاملًا إن لم يُفتتح الفصل، أو إن سحبتم طلبكم قبل أول درس. | وإذا لم يُفتتح الفصل لقلّة المسجَّلين، يُردّ إليكم الشهر الأول كاملًا. |
| Anglais | A Class opens when enough students are enrolled. The first month is paid with your request; it is refunded in full if the Class does not open, or if you withdraw your request before the first lesson. | If the Class does not open because not enough students have enrolled, the first month is refunded in full. |
| Espagnol | Una Clase se abre cuando hay suficientes alumnos inscritos. El primer mes se paga con la solicitud; se le devuelve íntegro si la Clase no se abre, o si usted retira su solicitud antes de la primera sesión. | Si la Clase no se abre por falta de inscritos, el primer mes se le devuelve íntegro. |
| Portugais | Uma Turma abre quando há alunos inscritos suficientes. O primeiro mês paga-se com o pedido; é-lhe devolvido por inteiro se a Turma não abrir, ou se retirar o pedido antes da primeira aula. | Se a Turma não abrir por falta de inscritos, o primeiro mês é-lhe devolvido por inteiro. |

Version : changer « 2026-11-v2 » demande aussi le réglage serveur `candidatures.confidentialite_version`, le même jour (voir `textes_juridiques.dart`). La livraison 6
a corrigé ces mêmes textes sans changer la version ; faire pareil, ou décider d'une nouvelle version pour les six textes à la fois.

## Fusionnée, pas en ligne : GitHub est bloqué (22/12/2026, 22 h 03 UTC)

- La correction est dans `main` (`f494f93c6`, PR 1054, fusion permise par le directeur). **La mise en ligne n'a pas démarré** : « The job was not started because recent
  account payments have failed or your spending limit needs to be increased. » Le site et l'application servent toujours la livraison 6 ; rien n'est cassé.
- **Tant que ce n'est pas réglé, rien ne peut partir en ligne**, ni site ni application, pour aucune session. Seul le directeur peut le régler :
  https://github.com/settings/billing, « Budgets and alerts », budget pour « Actions » (ou la carte, si un paiement a échoué).
- Ensuite, relancer la mise en ligne : exécution 51181537946, « Re-run failed jobs » (le garde-fou l'interdit aux agents), ou la prochaine fusion dans `main`, qui
  emporte tout.
- **Cause probable, et leçon.** Passer la PR en « prête » a lancé tous les contrôles : 236 minutes (environ 1,40 $ au tarif de 0,006 $ la minute), alors que le
  pilote joue les tests sur sa machine pour épargner ces minutes. Le blocage est arrivé juste après. Pour une correction du site, les tests de `site-public/`
  suffisent, et la mise en ligne les rejoue : ne pas relancer les contrôles entiers sans raison. Une mise en ligne coûte 13 minutes (0,08 $).
- Quand elle est faite : relire les cinq langues (`/fr/tarifs`, `/fr/contact`), puis `calendrier.py --plan`, la page des vidéos et le tableau du Drive : les vidéos 9,
  11 et 52 deviennent libres, 96 et 108 attendent encore « Je garde ».

## En ligne (22/12/2026, 23 h 04 UTC)

Le directeur a débloqué GitHub et relancé la mise en ligne. Relu le 23/12 à 0 h 03 UTC sur le vrai site, dans les cinq langues : accueil, tarifs, « Comment ça marche »,
familles et contact disent la phrase vraie et donnent le numéro. L'application répond normalement. **Il ne reste que les deux phrases juridiques** ci-dessus, qui attendent
son accord. Un navigateur automatique voit parfois une image refusée (403, `x-vercel-mitigated: challenge`) : c'est la protection contre les robots, pas un défaut du site.
