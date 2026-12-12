# ECARTS-MAQUETTES : fiche d'un élève vue par l'enseignant

Maquettes : `docs/current/REFONTE-ESPACES/enseignant/maquettes/eleve.html` (images 412 et 1280 de la comparaison
https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1). Captures : `avant-*` et `apres-*`, 390 (feuille) et 1440 (panneau qui
remplace la colonne des élèves), clair et sombre, données de démonstration (`EcranEnseignantDemo`, élève Mariam), vraies
polices. Seule la disposition et le style bougent ; contenus, actions, navigation restent (décision du directeur du 04/12).
Écran suivant « Dossier de classe » dans l'ordre de l'artefact : « Fiche élève » (Aujourd'hui, Classes et Dossier de classe
sont faits).

Rien n'est prouvé en production. Captures faites sur la démonstration, jamais sur un vrai serveur.

## Inventaire des écarts

| # | Écart maquette / application | Traité ? |
| :-- | :--- | :--- |
| 1 | « Où il en est » : une maquette = une carte de lignes. Application : deux cartes empilées (lignes de la fiche, puis « Étape du programme » seule, 20 d'écart) | Oui : l'étape rejoint la carte |
| 2 | « Où il va » : l'objectif en carte, « Points à renforcer » en seconde carte à part | Oui : les points à renforcer rejoignent la carte de l'objectif |
| 3 | Rythme irrégulier : grand vide (environ 50) entre « Points à renforcer » et « Présence récente » quand l'historique des séances ne rend rien (l'écart était posé avant le bloc même vide, et le bloc avait aussi son propre écart de bas) | Oui : `BlocHistoriqueSeances` accepte `ecartAvant` et `ecartApres` ; la fiche ne pose son écart que si le bloc rend quelque chose (les quatre autres écrans qui le montent gardent leurs 24) |
| 4 | Identité dans une carte : avatar de 64, nom en grand titre, « RA-26-4817 · 8 ans · Classe An-Nour », drapeau du pays, pastille « Un cours à rattraper » | Non : l'âge, la classe et la pastille de rattrapage ne sont pas dans la projection de la fiche (dépend d'un lot serveur) ; le drapeau est interdit hors du détail d'un profil de personne (décision du 03/12 : pas fourni ici) ; le nom reste le titre de la feuille et du panneau |
| 5 | Mise en page deux colonnes pleine page (principal + volet « Présence » et « Agir ») | Non : la fiche vit dans une feuille (téléphone) et dans le panneau qui remplace la colonne des élèves (ordinateur) ; en faire une page serait une navigation nouvelle : décision du directeur |
| 6 | Titres de carte avec petite icône teintée (« Où il en est », « Où il va ») | Non : ce sont les `SectionHeader` partagés avec toute l'application ; ne pas les toucher dans ce lot |
| 7 | « Comment on le mesure » (petits bilans, tirage à tour de rôle), « À quelle vitesse » (séances suivies, barre de rythme) | Non : dépend d'un lot serveur (ni donnée ni écran) ; rien n'est inventé |
| 8 | « Ce qui le freine » en carte à lignes avec pastilles d'état | Non : les « Points à renforcer » existent et restent dans « Où il va » ; la ligne « cours non rattrapé » dépend d'un lot serveur |
| 9 | « Présence récente » : rangée de points (présent, retard, absent) et décompte | Non : dépend d'un lot serveur (la projection ne donne qu'une phrase) ; la ligne existante est gardée |
| 10 | « Agir » en carte de deux lignes (« Écrire à la famille », « Signaler un besoin ») | Non : « Écrire à la famille » n'existe pas dans cette fiche (la direction des messages est une décision du directeur) ; « Signaler un besoin » garde son bouton secondaire |
| 11 | Fil d'Ariane, retour, loupe, cloche, barre latérale, barre du bas | Non : coquille, hors de ce lot |
| 12 | Sur la feuille du téléphone, les cartes à lignes n'ont ni fond ni filet distincts du fond de la feuille | Non : propriété de `AppBottomSheet` / `GroupeReglages`, composants partagés avec l'élève et la famille ; à décider |

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| « Où il en est » | Deux cartes (lignes, puis étape) → une carte à filets | Maquette Fiche élève 412 et 1280 ; K-55 (contenus liés, une seule carte) |
| « Où il va » | Deux cartes (objectif, points à renforcer) → une carte | Maquette Fiche élève 412 et 1280 ; K-55 |
| Écart avant « Présence récente » | Vide de 50 environ quand l'historique est vide → écart régulier de 24 | Maquette (rythme régulier) |

Rien d'autre ne se déplace : les mots, les icônes, les lignes, « Signaler un besoin », le retour « Élèves » du panneau,
Échap, la feuille de signalement, restent. Aucun texte nouveau, aucun fichier neuf sous `lib/`, aucune couleur en dur,
aucune lèvre. Quand le serveur de lecture est en cours, les lignes de la fiche s'affichent tout de suite dans leur carte
(avant, l'étape et les observations n'avaient rien) ; en échec, les lignes d'échec existantes sont gardées.

Contrôle sombre (capture ouverte) : sur ordinateur, les cartes (plus claires que la page) se distinguent, les filets sont
visibles. Sur la feuille du téléphone, clair comme sombre, les cartes se fondent dans la feuille (écart 12 ci-dessus,
inchangé par ce lot). Aucune barre de progression sur cet écran.
