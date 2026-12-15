# SALLE-FIN-ET-ENTREE : captures (15/12/2026)

Donnees fictives, vraies polices, densite 1, 390 et 1440. Produites par
`CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-FIN-ENTREE flutter test test/features/salle_fin_entree/salle_fin_entree_capture_test.dart`.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `*-01-avant-salle-enseignant.png` | L'avant-salle, salle deja ouverte : apercu, niveau du micro, interrupteurs camera et micro, « Changer de camera », « Rejoindre la salle ». Aucune entree sans ce bouton. |
| `*-02-apres-fin-enseignant-seul.png` | Enseignant seul, fin + 6 min, avant la coupure : la scene « Ecrire le point de fin de seance », et la barre garde Micro, Camera, Quitter. |
| `*-03-apres-fin-eleve.png` | Eleve, fin + 6 min : micro, camera, quitter restent. |
| `390-04-page-commandes.png` | Page partagee, ile et barre visibles. |
| `390-05-apres-un-toucher.png` | Le meme ecran 0,5 s apres un toucher : ile et barre cachees, sans attendre le masquage automatique. |

Non prouve ici : la coupure reelle sur LiveKit en production, et la valeur de la marge reglee en production.
