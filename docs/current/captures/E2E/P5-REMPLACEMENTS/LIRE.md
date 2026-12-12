# ECARTS-MAQUETTES : Remplacements de l'enseignant (P5)

Maquette : `docs/current/REFONTE-ESPACES/enseignant/maquettes/remplacement.html` (feuille « Remplacement urgent » ouverte
depuis la Journee ; images 412 et 1280 de la comparaison). Captures : `avant-*` et `apres-*`, `page` (ecran
Remplacements) et `feuille` (feuille « Assurer ce remplacement ? »), 390 et 1440, clair et sombre, polices du depot,
donnees de demonstration. Seule la disposition et le style bougent (decision du directeur du 04/12).

Rien n'est prouve en production. Les captures viennent de la demonstration, jamais d'un vrai serveur.

## Inventaire des ecarts

| # | Ecart maquette / application | Traite ? |
| :-- | :--- | :--- |
| 1 | Classe, date, heure locale, duree, eleves en cinq lignes cle / valeur sur toute la largeur ; la maquette pose la Classe en titre d'un panneau enfonce, puis heure et duree cote a cote, la cle au-dessus de sa valeur | Oui (`PanneauOffreRemplacement`) ; les eleves sont une troisieme cellule, la date une ligne sous la Classe (rien n'est retire) |
| 2 | Memes cinq lignes dans la feuille « Assurer ce remplacement ? » | Oui : meme panneau, et la phrase « Un enseignant est absent... » placee avant, comme la maquette |
| 3 | Cartes « Deja pris par un collegue » en lignes cle / valeur | Oui : meme panneau (sans la Classe, deja titre de la carte) |
| 4 | Feuille laterale de 400 a partir de 840 points (ordinateur) | Non : `AppBottomSheet` est un composant partage (dialogue centre sur ordinateur), le changer touche toutes les feuilles ; a decider avec le directeur |
| 4 bis | Panneau invisible en clair dans la feuille (fond de la feuille = `surfaceCanvas` depuis #930) | Oui : dans la feuille sous 840 points, le panneau prend `surfaceRaised` ; des 840 (dialogue sur `surfaceRaised`) et sur la page, il garde le fond enfonce. Verifie en clair et en sombre |
| 4 ter | « Pas cette fois » et « Assurer ce remplacement » cote a cote | Oui : sur une ligne a partir de 360 de contenu (texte agrandi compris), la principale au bord de fin (a gauche en arabe) ; sinon empilees. A 390 de large le contenu fait 358 : les deux boutons restent empiles sur la plupart des telephones, ils sont cote a cote des 392 et sur ordinateur |
| 5 | Icone d'echange (fleches croisees) a la place du triangle d'avertissement | Oui : `AppIcons.remplacement` (Phosphor `arrows-left-right`, ajoutee au catalogue) dans l'en-tete de la carte urgente ; dans la feuille, elle ouvre la phrase d'absence (le titre de `AppBottomSheet` est une chaine, sans emplacement d'icone). L'urgence reste dite par la couleur et le mot « urgent » |
| 6 | Titre « Remplacement urgent » + « Ce soir, lundi 7 decembre, a 20:30 » | Non : le titre actuel dit deja le jour et l'heure (« Remplacement urgent : mardi 29 septembre 18:00 »), garde |
| 7 | Pastille d'initiales « AR », « Garcons 14-17 ans » sous la Classe | Non : monogramme interdit derriere un avatar (AVATAR-1) ; public de la classe absent de l'offre, dependant d'un lot serveur |
| 8 | « Votre heure 20:30 », « 22:30 a La Mecque » | Non : dependant d'un lot serveur (fuseau de la Classe) ; la cle reste « Heure locale » |
| 9 | « Ou reprendre : Etape 4 · Al-Humaza, verset 5 » et « Document » | Non : dependant d'un lot serveur, l'offre n'en porte pas les donnees (E5) |
| 10 | « Le premier qui accepte prend la seance. La salle ouvre tout de suite apres. » | Non : la seconde moitie n'est pas prouvee (la salle ouvre a son heure) ; la regle « premier arrive » est deja dite par le serveur apres coup |
| 11 | Bouton « Pas cette fois » sur la carte de la page | Non : la page n'a rien a refuser ; il existe deja dans la feuille |
| 12 | Barre laterale, pastilles, cloche de la maquette | Non : coquille, hors de cet ecran |

## Ce qui bouge par rapport a l'application actuelle

| Element | Avant -> apres | Maquette qui le demande |
| :--- | :--- | :--- |
| Detail d'une offre (page, feuille, deja pris) | Lignes cle / valeur -> panneau enfonce, Classe en titre, trois cellules | Remplacement 412 et 1280 |
| Feuille d'acceptation | Lignes seules -> phrase d'abord, puis panneau | Remplacement 412 et 1280 |

Rien d'autre ne se deplace : titre, bouton plein (premiere offre seulement), attente par rang, refus, ordre des sections.
Choix du confort de l'enseignant (sans arbitrage du directeur) : le panneau se replie sous lui-meme quand la place
manque (texte agrandi) ; deux cartes cote a cote sur ordinateur, jamais une carte etiree.

Controle anti-generique : aucune levre, aucune ombre ni degrade ajoute, aucune couleur en dur, aucun texte nouveau,
aucun fichier cree dans `lib/` (une icone ajoutee a `app_icons.dart`). Fichiers touches : `lib/core/icons/app_icons.dart`, `lib/features/journee/absence_remplacement_vue.dart`,
`lib/features/remplacements/remplacements_page.dart`.
