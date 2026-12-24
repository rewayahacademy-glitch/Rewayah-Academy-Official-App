# Le site public : où en est chaque lot

Relevé du 24/12/2026, 12 h UTC. Il se met à jour à chaque fusion et à chaque ordre du pilote. L'audit est dans `00-AUDIT.md`, une fiche par lot à côté.

## D'abord, ce qui est encore faux ou pas prouvé

- **Les Conditions et l'Annulation disent encore « rien n'est facturé »** avant l'ouverture de la classe, sur le site et dans l'application. C'est faux depuis le
  22/12 : le premier mois se paie avec la demande, et il est rendu en entier si la classe n'ouvre pas. Corrigé par la demande des pages juridiques, ci-dessous.
- **Tant que la demande des lots 1 à 5 n'est pas fusionnée**, il reste en ligne : des mots qui se touchent dans tout le texte courant (sauf en arabe), des
  enseignants qui « se comptent par centaines », et une barre violette sur les versets et les hadiths des articles, interdite par le directeur.
- **Personne d'arabophone n'a relu l'ensemble**, et rien n'a été vu sur un vrai téléphone.

## Les lots

| Lot | Demande et branche | Ce que la famille y gagne | État |
| :--- | :--- | :--- | :--- |
| En classe, et le cours individuel | #1088 | Elle sait qu'elle demande une place en classe ; le cours individuel vient après, avec son prix | **En ligne** depuis le 23/12 (fiche `06`) |
| La suite, et les cinq livres | #1092 | Contact nomme la demande d'un cours individuel ; Cours nomme les cinq livres | **En ligne** depuis le 24/12 (fiche `07`) |
| Deux phrases fausses | #1099 | L'accueil et Google n'annoncent plus « le paiement d'avance » | **En ligne** depuis le 24/12 |
| Séance reportée | #1104 | Une séance annulée par l'académie est « reportée à une autre date » ; les Conditions nomment le cours individuel | **En ligne** depuis le 24/12 (fiche `08`) |
| 1 à 5 : lire, images, convaincre, langues, être trouvé | `claude/site-lots-1-a-5`, qui remplace #1062, #1069, #1073, #1077 et #1081 | Des textes lisibles, des images qui parlent de la page, des réponses avant de s'inscrire, un arabe et un anglais écrits dans leur langue, des pages deux fois plus légères | **Accepté par le pilote** le 24/12 (« plus rien n'attend son goût »). À relire, puis à fusionner (fiche `09`) |
| Pages juridiques | #1068 et #1078 | Des Conditions vraies et claires, les mêmes sur le site et dans l'application, version 2026-12-v1 du 24/12 | **Accepté par le pilote** le 24/12. En cours, posé sur la demande précédente |
| 6. Nouvelles pages de recherche | Aucune | Une réponse à « cours pour adultes », « en poular », « prix d'un cours »… | Pas commencé, sur ordre seulement |
| 7. Présence extérieure | Fiche `10` | Le site est connu ailleurs | **Liste rendue** : vingt sites, un geste chacun. Rien n'est envoyé, le pilote décide |

## Arbitré par le pilote, le 24/12

Les images et les dessins du lot 2, avec l'encre pleine des silhouettes ; les textes des lots 1 à 5 ; les phrases des Conditions (#1068).

## Deux questions qui avaient déjà leur réponse

Le contrat des familles, version 2026-12-24, répond à deux questions que ce suivi gardait ouvertes. Le site s'y range dans la demande des pages juridiques :

- **Les 14 jours pour changer d'avis** : « Ce délai commence le lendemain de votre premier paiement. » (article 7). Tarifs le dit déjà ; les autres pages disent
  « les 14 jours qui suivent le paiement », ce qui se lit comme chaque paiement.
- **Les taxes** : « Aujourd'hui, aucune taxe n'est ajoutée : le prix affiché est le prix que vous payez. » (article 5). Le site dit « hors taxes », qui laisse
  croire qu'un montant s'ajoutera.

## Ce qui reste à décider

| Question | Ce que le site fait en attendant |
| :--- | :--- |
| Un bouton WhatsApp près des prix ? Le directeur craint les messages indésirables (M-36) | WhatsApp reste sur Contact seulement |
| Un détail de l'article du directeur « Apprendre seul » (« an'amti ») : fiche du lot 4 | L'article reste mot pour mot |

## À reprendre plus tard

- **Le jour où l'application permet de demander un cours individuel à l'inscription** : passer `demande_individuel` à `inscription` dans
  `content/direction.json`, et changer dans le même lot la phrase près des boutons.
- **Le jour où la direction ouvre plusieurs mois** (réglage « Mois payables en une fois ») : la page Tarifs affiche les remises d'elle-même, et les tests passent
  (essayé le 24/12 avec une base simulée).
- **Le jour où les cinq livres existent en anglais** : corriger la phrase sur leur langue dans les cinq fichiers et dans `tests/test_livres_de_classe.py`.
- **`tests/test_langues.py` lancé seul échoue**, sur `main` aussi. Dans la suite entière, il passe : la mise en ligne n'est pas touchée.

## Pour le prochain agent

- Les tests se passent tous ensemble, avec la vraie base puis sans, comme à la mise en ligne : depuis `site-public/`,
  `python3 -m unittest discover -s tests -p 'test_*.py'`.
- Une image de partage par langue porte le titre de l'accueil : s'il change, `python3 site-public/partage.py`.
