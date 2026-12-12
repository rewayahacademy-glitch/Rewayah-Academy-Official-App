# ECARTS-MAQUETTES : Aujourd'hui de l'enseignant

Maquettes : `docs/current/REFONTE-ESPACES/enseignant/maquettes/aujourdhui.html` (images 412 et 1280 de la comparaison
https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1). Captures : `avant-*` et `apres-*`, 390 et 1440, clair et sombre,
données de démonstration (`/demo/enseignant`). Seule la disposition et le style bougent ; contenus, couleurs de
profil, actions et navigation restent (décision du directeur du 04/12).

Rien n'est prouvé en production. Captures faites sur la démonstration, jamais sur un vrai serveur.

## Inventaire des écarts

| # | Écart maquette / application | Traité ? |
| :-- | :--- | :--- |
| 1 | Heure et durée en lignes clé / valeur sur toute la largeur ; la maquette les pose cote à cote dans un panneau enfoncé | Oui |
| 2 | « Avant de rentrer » en colonne à droite (ordinateur) ; la maquette le pose sous les boutons, pleine largeur, une ligne par chose avec icône | Oui |
| 3 | « Ma journée », Communauté et revenus en blocs détachés ; la maquette les met dans une seule carte à filets | Oui |
| 4 | Pastille « Obligatoire » collée au titre de « À terminer » ; la maquette la met au bout de la ligne | Oui |
| 5 | Pastille « Salle ouverte » en tête de carte, monogramme « AN », sous-titre « Enfants 6-9 ans · Étape 2 · ... » | Non : le monogramme est un carré teinté derrière un avatar (interdit, AVATAR-1) ; public et étape dépendent d'un lot serveur dans cette vue |
| 6 | « Votre heure 19:00 Paris, 21:00 à La Mecque », « Pause de 5 min proposée » | Non : dépend d'un lot serveur (fuseau de la classe, pause) |
| 7 | Lignes « Document de la séance », « Caméra et micro : prêts », actions « Préparer / Ouvrir / Voir » | Non : dépend d'un lot serveur (test caméra C1, document) ; seules les deux lignes que le serveur fournit sont rendues |
| 8 | Pastilles d'élèves attendus, bandeau « Yusuf n'a pas rattrapé... » | Non : dépend d'un lot serveur |
| 9 | Bandeau rose « Point de fin de séance » avec bouton plein | Non : l'application a déjà cette ligne dans « À terminer » (liste à filets) ; la forme reste |
| 10 | Alertes en carte à lignes avec « Tout voir » | Déjà en place (`GroupeReglages`) quand il y a des alertes ; la démonstration n'en a pas |
| 11 | Loupe et cloche à droite de l'en-tête, pastilles de comptage dans la barre latérale, barre du bas à quatre entrées avec Compte | Non : coquille, hors de cet écran |
| 12 | Bandeau « Remplacement urgent » à lueur, absent de la maquette | Gardé : règle du 07/11 (l'urgent passe avant tout) et lot lumières |

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Heure et durée | Lignes clé / valeur → panneau enfoncé, deux cellules | Maquette Aujourd'hui 412 et 1280, carte de la séance |
| « Avant de rentrer » (ordinateur) | Colonne à droite de la carte → sous les boutons, pleine largeur | Maquette Aujourd'hui 1280 |
| « Avant de rentrer » (lignes) | Clé / valeur → icône, titre, précision, filet | Maquette Aujourd'hui 412 et 1280 |
| « Ma journée » + Communauté + revenus | Blocs détachés → une carte à filets | Maquette Aujourd'hui 412 et 1280 |
| Pastille « Obligatoire » | Collée au titre → au bout de la ligne | Maquette Aujourd'hui 412 et 1280 |

Rien d'autre ne se déplace : le bouton de la séance (composant partagé), le lien d'absence, les alertes et le bandeau
d'urgence gardent leur place.

Retiré : l'ancienne grille à deux régions (`_DeuxRegions`). Contrôle anti-générique : aucune lèvre, aucun dégradé ni
ombre ajouté, aucune couleur en dur, aucun texte nouveau.
