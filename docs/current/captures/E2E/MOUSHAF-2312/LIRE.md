# Moushaf et ouverture des supports : images (23/12/2026)

Ordre du directeur, 23/12/2026 : « le Moushaf toujours, améliorer ses fonctionnalités (table des sourates et son
comportement, les signets, la recherche de mots/verset/sourates, etc.) pour la bibliothèque générale et pour ce que le
prof partage […] Diminuer aussi les cliques pour l'ouverture des supports, normalement on clique sur une couverture et
c'est ouvert. »

## D'abord : ce qui est faux, non fait ou non prouvé

- **Rien n'est prouvé en production.** Ces images viennent des tests (vraies polices, vrai thème, comptes fictifs), pas
  d'un téléphone.
- **Les marque-pages restent sur l'appareil.** Les garder sur tous les appareils demande une migration : seconde PR.
- **Un PDF s'ouvre dans un nouvel onglet du navigateur**, comme avant. L'onglet s'ouvre maintenant sous le doigt, pour
  que le navigateur ne le bloque pas ; à essayer sur un vrai iPhone.
- **Une image, une vidéo et un lien externe gardent leur page** : l'image s'y lit ; la vidéo et le lien quittent
  l'application, et on demande d'abord.
- **La cause du passage des initiales à la photo** est prouvée par un test (la photo était oubliée entre deux pages),
  pas encore vue corrigée à l'écran.

## Ce qui bouge par rapport à l'application actuelle

| Ce qui bouge | La phrase du directeur ou du pilote |
| :--- | :--- |
| Toucher la carte ouvre le document ; sa page passe derrière un petit bouton « À propos », sans mots techniques | « on clique sur une couverture et c'est ouvert » |
| « Aller à » s'ouvre sur la sourate lue, marquée ; les onglets restent en haut ; l'aide et la phrase de limite partent ; une croix ferme | « table des sourates et son comportement » |
| La recherche trouve les mots du Coran, les noms arabes, « yassine », « Al-Baqara 255 » | « la recherche de mots/verset/sourates » |
| L'icône du marque-page se remplit quand la page est marquée, dans les deux rendus ; le message qui la couvrait part | « les signets » |
| Lecture agrandie : le nom de la sourate sur une ligne, le lieu et la taille du texte sur une seconde | défaut 6 de sa vidéo |
| « Une page » : l'aide qui rapetissait la page part ; choisir referme le panneau | défaut 6 de sa vidéo |
| Salle : « Aller à » sur le Coran ouvert, la même feuille que le lecteur | « pour ce que le prof partage » |
| Bibliothèque : l'attente se voit tout de suite, les lectures partent ensemble ; l'avatar garde sa photo d'une page à l'autre | défaut 7 de sa vidéo |

Le texte affiché du Coran ne change pas d'une lettre : la recherche compare des clés calculées à côté. Ses contrôles :
`test/core/tc_coran/recherche_coran_test.dart`, plus de soixante recherches réelles et leur résultat attendu.

## Les images

Avant à gauche, après à droite ; téléphone 390 x 844, thème sombre. `8-` : après seulement, ordinateur, en arabe.
