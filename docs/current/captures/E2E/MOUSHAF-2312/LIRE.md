# Moushaf et ouverture des supports : images (23/12/2026)

Ordre du directeur, 23/12/2026 : « le Moushaf toujours, améliorer ses fonctionnalités (table des sourates et son
comportement, les signets, la recherche de mots/verset/sourates, etc.) pour la bibliothèque générale et pour ce que le
prof partage […] Diminuer aussi les cliques pour l'ouverture des supports, normalement on clique sur une couverture et
c'est ouvert. »

## D'abord : ce qui est faux, non fait ou non prouvé

- **Rien n'est prouvé en production.** Ces images viennent des tests (vraies polices, vrai thème, comptes fictifs), pas
  d'un téléphone.
- **Les signets sur tous les appareils** : seconde PR (plus bas) ; ils ne suivent le compte qu'une fois la migration
  `20261226290000` installée. Avant, ils restent sur l'appareil et la page le dit.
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
| La recherche trouve les mots du Coran en arabe ou comme on les entend (« qoul houwa allah »), les noms de sourates écrits de toutes les façons, « Al-Baqara 255 » | « la recherche de mots/verset/sourates » |
| Un ruban sur la page qui porte un signet ; l'icône se remplit, dans les deux rendus ; le message qui la couvrait part ; le mot est « signet » | « les signets » |
| Lecture agrandie : le nom de la sourate sur une ligne, le lieu et la taille du texte sur une seconde | défaut 6 de sa vidéo |
| « Une page » : l'aide qui rapetissait la page part ; choisir referme le panneau | défaut 6 de sa vidéo |
| Salle : « Aller à » sur le Coran ouvert, la même feuille que le lecteur | « pour ce que le prof partage » |
| Bibliothèque : l'attente se voit tout de suite, les lectures partent ensemble ; l'avatar garde sa photo d'une page à l'autre | défaut 7 de sa vidéo |

Après la relecture du 23/12 : un document qui ne s'ouvre pas dit pourquoi sur sa page (droit absent, hors ligne, onglet
bloqué, panne) ; la Bibliothèque relance seule après une coupure ; un mot court se cherche (« allah », « moussa ») ; quand
aucun verset ne contient le mot, l'écran le dit ; les versets proches ont leur propre groupe, jamais mêlés aux versets
trouvés ; « juz amma » ouvre le juz 30 et
« sourate 200 » dit que le Coran compte 114 sourates.

Le texte affiché du Coran ne change pas d'une lettre : la recherche compare des clés calculées à côté. Ses contrôles :
`test/core/tc_coran/recherche_coran_test.dart` : 212 façons d'écrire un nom de sourate et plus de 130 phrases ou lieux,
chacun avec son résultat attendu. La recherche au son et ces 212 noms viennent de l'essai de la session Vidéos
(`outils/moushaf-essai/`).

De la même proposition, non repris ici parce que le directeur ne l'a pas encore validé : les noms donnés aux signets, la
réglette de juz, la réglette du bas, toucher un verset pour l'allumer chez les élèves. En « Lecture agrandie », la page
n'a pas de ruban : seule l'icône dit le signet.

## Les images

Avant à gauche, après à droite ; téléphone 390 x 844, thème sombre. `8-` : après seulement, ordinateur, en arabe.

## Seconde PR : signets partout, couvertures, une seule flèche

- **Signets** : posés sur un appareil, ils se retrouvent sur les autres. Rien ne s'écrit quand on ouvre une page : seul
  le geste de poser ou d'ôter un signet part au compte. Migration `20261226290000_signets_moushaf.sql`, à installer.
- **Couvertures** : les six livres choisis par le directeur (« Le jardin »). Même image partout ; l'application écrit le
  nom dans la bande, dans la langue de la personne. Bibliothèque de l'enseignant, de l'élève, et étagère de la salle.
  Les noms se corrigent dans les textes ; **le directeur ne les a pas encore relus**. Seul le Coran est déjà dans la
  Bibliothèque : les cinq autres arrivent avec le lot des supports et prennent alors leur couverture toutes seules.
- **« Un aperçu de son apprentissage »** : une seule flèche de retour (il y en avait deux, l'une sous l'autre).

| Image | Ce qu'on y voit |
| :--- | :--- |
| `12-` | Téléphone, avant puis après : élève, puis enseignant |
| `13-` | L'étagère de la salle, avant puis après |
| `14-` | Ordinateur, après : élève, puis enseignant |
| `15-` | Les six couvertures quand l'application est en arabe |
| `16-` | « Un aperçu de son apprentissage », avant puis après |
