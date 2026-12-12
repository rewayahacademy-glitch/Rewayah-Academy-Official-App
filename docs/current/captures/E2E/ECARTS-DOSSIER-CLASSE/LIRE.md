# ECARTS-MAQUETTES : dossier de classe de l'enseignant

Maquettes : `docs/current/REFONTE-ESPACES/enseignant/maquettes/classe.html` (images 412 et 1280 de la comparaison
https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1). Captures : `avant-*` et `apres-*`, 390 et 1440, clair et sombre,
données de démonstration (`EcranEnseignantDemo`, état « fenêtre ouverte »), vraies polices. Seule la disposition et le
style bougent ; contenus, actions, navigation restent (décision du directeur du 04/12). Écran suivant « Aujourd'hui » dans
l'ordre de l'artefact : « Dossier de classe » (« Classes » et « Aujourd'hui » sont faits).

Rien n'est prouvé en production. Captures faites sur la démonstration, jamais sur un vrai serveur.

## Inventaire des écarts

| # | Écart maquette / application | Traité ? |
| :-- | :--- | :--- |
| 1 | Identité de la classe en titre nu sur la page ; la maquette la pose dans un bandeau teinté (teinte de la classe, la même que sa carte dans « Classes ») | Oui (bandeau teinté ; sur ordinateur, largeur du contenu, jamais étiré) |
| 2 | « Rejoindre la salle » dans le bandeau, à droite du titre | Non : le bouton vient de `CarteSession` (composant partagé avec l'élève et la carte de séance) ; il garde sa place dans la carte de séance |
| 3 | Monogramme « AN » en carré blanc dans le bandeau | Non : carré derrière un avatar (AVATAR-1) |
| 4 | « À préparer » : couples libellé / valeur en blocs empilés ; la maquette met une ligne par chose (icône, titre, précision) à filets | Oui |
| 5 | Ordinateur : deux colonnes égales ; la maquette met la classe sur deux tiers et les élèves sur un tiers | Oui |
| 6 | « Progression de la classe » : petite barre à côté du texte, sans carte ; la maquette met le texte et la barre pleine largeur dans une carte | Oui (étape 2 sur 4, échéance, trait « où le programme attend la classe » : dépend d'un lot serveur) |
| 7 | Grand vide entre « Réglages » et « Progression » quand le retour d'élèves (feedback) est vide : l'écart était posé avant le bloc même vide | Oui (`BlocTendanceFeedback` pose son écart seulement s'il rend quelque chose) |
| 8 | Pastille « Salle ouverte » sur le titre « Prochaine séance et préparation », cellules « Séance 14 / La kasra longue », « La classe s'est arrêtée ici », « À revoir en début de séance » | Non : dépend d'un lot serveur (numéro et titre de séance du programme, dernier arrêt, éléments à revoir) |
| 9 | Réglages : les trois lignes visibles (sourates, cartes, pause) | Non, gardé : les réglages rares restent derrière « Réglages de la classe » (L11, `LOTS-MAQUETTES-SUITE`) |
| 10 | « Historique des séances » avec « Tout voir » | Non : dépend d'un lot serveur dans cette vue |
| 11 | Rangée de pastilles d'ancre (Séance, Progression, Élèves, Historique, Annonces, Échanges, Documents) | NON FAIT : ajout de navigation interne, pas de la disposition ; à décider par le directeur |
| 12 | « Documents de la classe », « Annonces de la classe », « Échanges » en cartes à lignes | Existent déjà (Ressources récentes, annonces, entrée Messages) : ils s'affichent quand le serveur leur donne du contenu ; la démonstration n'en a que pour les ressources |
| 13 | Élèves : pastilles de couleur par élève, « Revue de la classe » sur la ligne du titre, lignes « n'a pas rattrapé samedi » | Non : la décision du 12/12 garde le gris avec initiale ; le lien sur la ligne du titre débordait dans la colonne d'un tiers (test à 370 px), il reste sous la liste ; la ligne d'état dépend d'un lot serveur |
| 14 | En-tête (retour, loupe, cloche), barre latérale, barre du bas | Non : coquille, hors de ce lot |

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Identité de la classe | Titre nu → bandeau teinté (teinte de la classe) | Maquette classe 412 et 1280 ; décision du 11/12 « bandeau teinté pastel » |
| « À préparer » | Blocs libellé / valeur → lignes à icône, titre, précision, filets | Maquette classe 412 et 1280 |
| Ordinateur, colonnes | 1 / 1 → 2 / 1 | Maquette classe 1280 |
| « Progression de la classe » | Barre courte à côté du texte → carte, barre pleine largeur | Maquette classe 412 et 1280 |
| Écart avant le retour des élèves | Vide de 80 px quand il n'y a rien → plus de vide | Maquette (rythme régulier) |

Rien d'autre ne se déplace : la carte de séance et son bouton, les réglages, les ressources, la liste des élèves et le lien
de revue gardent leur place. Aucun texte nouveau, aucun fichier neuf sous `lib/`, aucune couleur en dur, aucune lèvre.

Contrôle sombre : le bandeau teinté (fond plus foncé que la page) et les cartes (plus claires que la page) se distinguent ;
le bandeau sombre est peu contrasté contre la page (à regarder par le directeur).
