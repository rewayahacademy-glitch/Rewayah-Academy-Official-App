# LOT 4 quater : captures (14/12/2026)

Ces captures viennent des tests du dépôt, lancés contre des faux et avec les vraies polices : `chargerPolicesDuDepot` de `test/capture/outil_capture.dart`. Elles sont prises à 390 et à 1280 de large, en français et en arabe. Aucune n'a été prise en production. Les noms (« Famille Exemple », Yasmine, Adam, Sara, « Eleve 4 » à « Eleve 51 ») sont inventés.

Pour les refaire : `CAPTURE_DIR=docs/current/captures/E2E/LOT4QUATER flutter test test/features/admin_inscriptions/inscriptions_page_test.dart --name 'captures LOT 4 quater'`.

| Image | Ce qu'elle montre |
| :--- | :--- |
| `lot4quater_01_bilan_haut_{fr,ar}_{390,1280}.png` | Placement groupé de 51 élèves, file Acceptées. Le premier paquet (50) est placé, le second (1 élève) est refusé en entier par le serveur. Le bilan dit : placement arrêté avant la fin, 50 placés, 1 élève pas envoyé qui attend toujours une classe. Dessous, « Raison de l'arrêt : » et la phrase du refus. Plus de « Refusés : 0 ». |
| `lot4quater_02_bilan_bas_{fr,ar}_{390,1280}.png` | Le bas du même bilan : les dernières lignes placées, puis le 51e élève sur sa ligne « Pas envoyé : le placement s'est arrêté avant cet élève. », puis « Fermer ». |
| `lot4quater_05_inconnu_haut_{fr,ar}_{390,1280}.png` | 51 élèves, le second paquet lève une exception : la réponse n'est pas lisible et le paquet a pu être écrit. Le bilan dit : 50 placés, 1 élève au résultat inconnu, « Relisez la liste ». Aucun « Pas envoyé » et aucune « Raison de l'arrêt » : la phrase générique (« Le geste n'a pas abouti ») affirmerait un échec que l'écran ne connaît pas. |
| `lot4quater_06_inconnu_bas_{fr,ar}_{390,1280}.png` | Le bas du même bilan : le 51e élève sur sa ligne « Résultat inconnu : relisez la liste. ». « Fermer » relit la liste. |
| `lot4quater_03_sous_navigation_{fr,ar}_{390,1280}.png` | File Acceptées. À 390, le sélecteur de la sous-navigation du domaine nomme la file ouverte (« Acceptées ») au lieu de « Sections de la page ». À 1280, rien ne change : le panneau porte les pages du domaine et la page ne répète pas la navigation. |
| `lot4quater_04_avis_{fr,ar}_{390,1280}.png` | Après un placement groupé de 3 élèves (2 placés, 1 refusé) puis « Fermer ». À 390, l'avis en haut se pose sous la file, la recherche et les filtres : il ne couvre plus la recherche (comparer avec `LOT4TER/lot4ter_01_avis_fr_390.png`). À 1280, rien ne change par rapport au LOT 4 ter : l'avis reste dans la bande vide du haut, au-dessus des files, et ne couvre pas l'en-tête du tableau. |

## Reste visible sur ces images

- À 390, deux sélecteurs disent le nom de la file l'un au-dessus de l'autre : celui de la sous-navigation du domaine et celui de la page (`inscriptions-vues`). Ce doublon existait déjà sur À décider, À compléter, Interrompues et Refusées ; sur Acceptées, Retirées et Toutes, le premier disait « Sections de la page ». Il n'est pas retiré ici.
- À 390, l'avis couvre le haut de la première ligne de la liste tant qu'il est à l'écran : mesuré avec les vraies polices, en français, l'avis va de 248 à 334 points ; la ligne « Famille Exemple » commence à 256 et sa case à cocher va de 290 à 338. Il cache donc le nom de la ligne (qui ouvre le dossier) et presque toute sa case de sélection. Un avis d'échec reste jusqu'à sa croix ou un glissement vers le haut.
