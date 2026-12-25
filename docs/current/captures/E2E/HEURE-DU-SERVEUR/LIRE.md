# L'heure du serveur, branchée (25/12/2026)

Image : l'accueil du parent pendant le cours, comptes d'essai, vraies polices. Enseignant en classe : avant, après.
Enseignant pas encore là : avant, après. Le ruban en coin est celui des essais.

Jusqu'ici, `portSeancesFamilleProvider` ne lisait jamais l'heure du serveur : tout ce qui en dépend restait éteint en
production, alors que les essais, qui remplacent ce port, le montraient allumé.

## Ce qui s'allume

| Où | Avant | Après |
| :--- | :--- | :--- |
| Accueil et page Classe du parent | « Lundi 21 septembre à 15:50 », « Heure de cet appareil » | « Dans 12 min », « Demain à… », puis l'heure seule et « Séance en direct » (enseignant en classe) ou « C'est l'heure du cours » ; « Heure de Paris » ; l'heure de la classe quand son fuseau diffère |
| Attente avant la salle | « Demander à entrer » à toute heure | le temps qui reste, puis « Rejoindre la salle » à cinq minutes du début |
| Enseignant : Aujourd'hui, Classes, halo vert | bascule à l'heure de l'appareil | bascule à l'heure du serveur |
| Salle : chrono, cloche, avertissements, pause | heure de l'appareil ; aucun temps restant pendant la pause | heure du serveur ; le temps restant de la pause |
| Salle : sortie automatique à la fermeture | jamais | cinq secondes après l'heure de fermeture, si le serveur ne donne pas plus de temps |

## Quand l'heure du serveur manque, tarde ou diffère

| | Ne répond pas | Répond en retard | Diffère de l'appareil |
| :--- | :--- | :--- | :--- |
| Accueil, Classe | l'écran d'avant, après 5 s au plus par lecture | au-delà de 5 s, comme si elle manquait, puis relue (5 s, 10 s, jusqu'à 2 min) | l'heure du serveur s'affiche |
| Attente avant la salle | « Demander à entrer » reste, le serveur décide | le bouton ne clignote pas pendant la relecture | « Rejoindre » paraît à l'heure du serveur |
| Enseignant, halo | heure de l'appareil, sans halo | idem | heure du serveur |
| Chrono, cloche | heure de l'appareil, comme avant | l'heure lue retarde au plus du temps de la réponse, elle n'avance jamais | heure du serveur ; un saut de l'horloge de l'appareil suspend tout jusqu'à la relecture |
| Sortie automatique | aucune | elle vient plus tard, jamais plus tôt | aucune sortie avant l'heure de fermeture du serveur |

## La sortie automatique demande d'abord au serveur

Nouveau dans ce lot. Avant de quitter la salle d'elle-même, l'application demande au serveur si elle est encore
ouverte (la vérification qui existe déjà). Il donne du temps (heure de fin déplacée depuis l'entrée) : personne ne sort,
et la fermeture se cale sur ce temps. Il la dit fermée, ou ne répond pas en 5 s (réseau coupé) : la salle se quitte.

Reste possible : si le serveur répond « ouverte » sans dire combien de temps (séance déjà close en base, enseignant
encore là), l'application sort, à l'heure de fermeture servie à l'entrée.

## L'étape du programme

« Lire dans le Coran » se lit en anglais et en arabe dans l'historique des séances et dans le point de fin de séance.
