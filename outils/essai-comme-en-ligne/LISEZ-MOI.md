# Jouer l'application construite comme en ligne

Demandé par le pilote le 26/12/2026 (4 h 17) : certains défauts ne se voient que dans la version construite pour la mise en ligne.

1. `batir.sh <copie propre> <dossier neuf> <sortie neuve>` : trois minutes. Puis servir la sortie (la commande est écrite à la fin).
2. `node jouer.js 8165 <dossier d'images> [livre|bibliotheque|coran|livres|fin]` : joue les gestes réussis, lit toute la console, une image par étape. Le résultat attendu : « 0 boutons introuvables, 0 erreurs ». Playwright est déjà installé (`NODE_PATH=/opt/node22/lib/node_modules`).
3. `gris.py <dossier d'images>` : cherche le voile gris, une page ou un morceau qui n'a pas pu se dessiner. `planche.py` met les images côte à côte. Les regarder : un parcours sans erreur peut n'avoir rien touché.
4. `noms-des-boutons.js 8165 390 844 "role=teacher&compte=1&point=coran|^Acquis"` : les noms que lit un lecteur d'écran, pour écrire un parcours.

5. `jouer-voix.js` (« Écouter », le Coran avec la voix) et `jouer-lecon.js` (« Jouer », une leçon) : les pages vivantes, sept écrans, quatre rôles. Ce qu'ils partagent : `page-vivante.js`. `VRAI=1` prend une fois le son chez ceux qui le publient. La leçon entière, jouée par le robot dans l'application : `CADRE`, dans `outils/supports-vivants/essais/robot.js`.
6. **`doigt/`, tourner une page au doigt** (26/12/2026, #1209). Construire avec `SONDE=1 batir.sh …`, servir, puis `doigt/rejouer.sh 8165 <dossier des résultats>` : 1 501 gestes, dans un livre et dans le Coran, quatre iPad et deux téléphones ; `NON` au début d'une ligne : un geste faux. `suites.js 8165 820x1180 ablutions:enfants,coran:adultes,mushaf` : un livre entier au doigt puis aux flèches, la suite exacte des numéros. `cas.js` : la tablette qu'on tourne, la partie suivante lente ou absente ; `rouvrir.js` : le livre fermé puis rouvert ; `zones.js` : où le doigt tourne. Ce n'est pas Safari : le navigateur se fait seulement passer pour lui. En classe : `APP=<dossier de l'application> parties-au-hasard.py 200 60` joue 200 parties dans la salle, réponses tardives ou en désordre, et vérifie à chaque geste que « La classe voit la page… » est vrai (#1211 : cinq défauts trouvés ainsi).

L'adresse choisit la personne : `role=student|guardian|teacher|admin`, `compte=1` (un compte qui répond et garde la lecture ; un parent a deux enfants), `livre=<id>`, `age=enfants|adolescents|adultes`, `point=coran|priere|apprendre` (la fin de cours).

Ce que cela ne fait pas : ouvrir une vraie salle de cours. Le défaut du compilateur web se cherche avec `tool/compilateur_web/chercher.sh` (#1200), pas en jouant.

Première fois, le 26/12/2026, sur toutes les demandes de la Bibliothèque réunies (95d21f7cb) : 194 images, aucune erreur ; un défaut bloquant trouvé dans #1192, « Le Coran » à la fin d'un cours.
