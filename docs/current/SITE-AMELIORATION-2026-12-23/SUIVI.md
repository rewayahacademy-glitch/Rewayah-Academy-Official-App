# Le site public : où en est chaque lot

Relevé du 24/12/2026, sur `main` à 746c20c5b. Il se met à jour à chaque fusion et à chaque ordre du pilote. L'audit (`00-AUDIT.md`)
et les fiches des lots 1 à 5 sont encore sur les branches ; ici, il n'y a que les fiches des lots en ligne (`06`, `07`) et de celui qui arrive (`08`).

## D'abord, ce qui est encore faux ou difficile à lire en ligne

Cinq lots sont écrits et contrôlés, mais aucune famille ne les voit. En attendant, il reste en ligne :

- **Des enseignants qui « se comptent par centaines »** (Cours, et presque les mêmes mots sur Académie) : le lot 1 porte une formule
  plus juste.
- **Des mots qui se touchent** dans tout le texte courant, sauf en arabe. C'est la première cause des textes difficiles à lire. Corrigé
  dans le lot 1.

## Les lots

| Lot | Demande et branche | Ce que la famille y gagne | État |
| :--- | :--- | :--- | :--- |
| En classe, et le cours individuel | #1088, `claude/site-classe` | Elle sait qu'elle demande une place en classe ; le cours individuel vient après, avec son prix | **En ligne** depuis le 23/12 (fiche `06`) |
| La suite, et les cinq livres | #1092, `claude/site-individuel-suite` | Contact nomme la demande d'un cours individuel ; « Autres chemins » dit que Rewayah en propose ; Cours nomme les cinq livres | **En ligne** depuis le 24/12, 6 h 48 UTC, lu en ligne par le pilote (fiche `07`) |
| Deux phrases fausses | #1099, `claude/site-registre` | L'accueil et Google n'annoncent plus « le paiement d'avance » : on paie mois par mois (H22, 18/12). L'accueil ne laisse plus croire au parent qu'il n'arrive plus à suivre, en anglais et en français | **En ligne** depuis le 24/12, relu en français et en anglais |
| Séance reportée, cours individuel dans les Conditions | `claude/site-seance-reportee` | Une séance annulée par l'académie est « reportée à une autre date », jamais « remplacée ». Les Conditions nomment le cours individuel | En brouillon, au pilote de relire (fiche `08`) |
| 1. Lire sans effort, ne rien promettre de faux | #1062, `claude/site-lecture` | Des textes lisibles, plus aucune promesse fausse | Écrit, en brouillon. Attend l'ordre du pilote |
| 2. Les images | #1069, `claude/site-images` | Des images qui disent ce que dit la page, et de vrais écrans de l'application | Écrit, en brouillon. Attend **l'accord du directeur** sur les images |
| 3. Convaincre | #1073, `claude/site-textes` | Combien de temps, qui enseigne, comment suivre son enfant, ce que coûte une séance | Écrit, en brouillon. Attend l'ordre du pilote |
| 4. Chaque langue dans sa langue | #1077, `claude/site-dans-sa-langue` | Un arabe et un anglais qui ne sentent plus la traduction | Écrit, en brouillon. Attend l'ordre du pilote |
| 5. Être trouvé, bien partagé | #1081, `claude/site-trouver` | Elle arrive dans sa langue, plus vite ; un lien partagé montre une image dans sa langue | Écrit, en brouillon. Attend l'ordre du pilote |
| Pages juridiques | #1078, `claude/site-juridique` | Rien : ce n'est qu'un relevé de défauts | **Ne pas fusionner** (pilote, 23/12). Ces pages attendent #1068, et ne sont pas de mon ressort |
| 6. Nouvelles pages de recherche | Aucune | Une réponse à « cours pour adultes », « en poular », « prix d'un cours »… | Pas commencé, sur ordre seulement |
| 7. Présence extérieure | Aucune | Le site est connu ailleurs | Pas commencé, sur ordre seulement. Une liste d'actions, que le pilote décide |

## Le jour de l'ordre

- **Les lots 1 à 5 sont empilés** : chaque branche contient la précédente. Ils se fusionnent dans l'ordre. Si le directeur refuse les
  images, les lots 3, 4 et 5 sont à reprendre sans le lot 2.
- **Tous sont en conflit avec `main`** depuis #1088 : 9 fichiers pour le lot 1, 14 pour le lot 5. On fusionne `main` dans la branche du
  lot 1, puis chaque branche dans la suivante. Jamais d'envoi forcé.
- **Les phrases de #1088, de #1092 et de la fiche `08` gagnent** partout où un lot touche au même texte : la classe près des prix, la carte du cours
  individuel, Contact, « Autres chemins », les cinq livres, les trois phrases arabes sur les taxes, la séance « reportée à une autre date ».
- **Les deux phrases de #1099 peuvent céder** à celles des lots 1 à 5, justes elles aussi. Garder leurs deux tests.
- **Les images de partage du lot 5 reprennent le titre de l'accueil** : les refaire avec `site-public/partage.py`.
- **Les tests se passent tous ensemble**, avec la vraie base puis sans, comme à la mise en ligne : depuis `site-public/`,
  `python3 -m unittest discover -s tests -p 'test_*.py'`.

## Ce que le directeur doit trancher (le pilote lui pose les questions)

| Question | Ce qu'elle retient |
| :--- | :--- |
| Les images et les dessins du lot 2, et l'encre des silhouettes | Les lots 2 à 5 |
| « Hors taxes », ou « le prix affiché est le prix que vous payez » ? Le site et l'application ne disent pas la même chose (fiche `07`) | Une phrase sous chaque prix |
| Un bouton WhatsApp près des prix ? Il craint les messages indésirables (M-36) | Rien : WhatsApp reste sur Contact seulement |
| Les 14 jours pour changer d'avis : à partir du premier paiement, ou de chacun ? | Les pages juridiques |
| Les phrases des Conditions sur le premier mois payé avec la demande | #1068 |
| La version et la date des Conditions et d'Annulation, dont le texte change (fiche `08`) | L'en-tête de ces deux pages |
| Un détail de son article « Apprendre seul » (« an'amti ») : fiche du lot 4 | Rien : l'article reste mot pour mot |

## À reprendre plus tard, hors lot

- **Les adresses e-mail se coupent au milieu sur les petits téléphones** (« .co / m »). Vu par le pilote le 24/12, sur Contact en arabe, à
  360 de large. Mesuré ensuite : dans les cinq langues, sur Contact, Aide, Recrutement et « Comment ça marche », et encore un peu à 412.
  Les lots 1 à 5 le corrigent sur Contact et Recrutement à partir de 360 ; il reste Aide (360) et « Comment ça marche » (360 et 375).
  Cause : `styles/site.css` permet de couper un mot trop long n'importe où. Piste : permettre la coupure juste après l'arobase.
- **À 320 de large, la page déborde** de 5 points en anglais et de 11 en portugais. Les lots 1 à 5 le corrigent.
- **`tests/test_langues.py` lancé seul échoue**, sur `main` aussi. Dans la suite entière, il passe : la mise en ligne n'est pas touchée.
- **Le jour où l'application permet de demander un cours individuel à l'inscription** : passer `demande_individuel` à `inscription` dans
  `content/direction.json`, et changer dans le même lot la phrase près des boutons.
- **Le jour où la direction ouvre plusieurs mois** (réglage « Mois payables en une fois ») : la page Tarifs affiche les remises
  d'elle-même, et les tests passent (essayé le 24/12 avec une base simulée). « Vous payez mois par mois », sur l'accueil, reste vrai ; la
  phrase de Tarifs que Google affiche peut de nouveau nommer le paiement d'avance.
- **Le jour où les cinq livres existent en anglais** : corriger la phrase sur leur langue dans les cinq fichiers et dans
  `tests/test_livres_de_classe.py`.
