# SALLE 1A : une seule vérité (PR #846) — preuve locale du 11/12/2026, tête 776dc8c3d

Pile locale (Supabase local, LiveKit --dev), build de la tête 776dc8c3d, données de démonstration (« E2E Enseignant », « Adulte »).
Script : `tool/e2e/salle_1a.mjs` (données : `salle_1a_donnees.sh`, banc : `salle_1a_banc.sh`). Deux navigateurs (enseignant, élève adulte),
une vraie séance, les deux entrent en salle. Passes complètes à 390x844 et 1440x900 ; entrée en salle + Coran partagé à 844x390,
768x1024, 1024x768 et 1280x800. Noms : `<taille>-<rôle>-<étape>.png`. Résultats bruts : `resultats.json`.
Le 1440x900 et le 390x844 viennent de passes séparées du même script (une passe à la fois).

## Par fonction (VU / FAUX / NON VU)

| Fonction | Verdict | Capture |
| :-- | :-- | :-- |
| S01 page unique, 390 | **VU** : page choisie N = 50 (aucune commande « Page suivante » au téléphone : saut par « Partager à partir d'un autre endroit »). Bibliothèque « On reprend page 50 », élève page 50, page de la classe « On reprend page 50 » | `390x844-enseignant-s01-bibliotheque-apres-N`, `390x844-eleve-s01-coran-page-N`, `390x844-enseignant-s01-page-de-la-classe` |
| S01 page unique, 1440 | **VU** : 3 pages tournées, N = 5, Bibliothèque « On reprend page 5 », élève page 5, page de la classe page 5 | `1440x900-enseignant-s01-bibliotheque-apres-N`, `1440x900-eleve-s01-coran-page-N`, `1440x900-enseignant-s01-page-de-la-classe` |
| S01 « 3 pages plus loin » au téléphone | **NON VU** (impossible : pas de « Page suivante » à 390) | `390x844-enseignant-s01-pas-de-page-suivante` (version précédente du script) |
| S03 un seul texte de partage | **VU** (390 et 1440) : avant partage « Vous le regardez seul. La classe ne voit rien. », après « La classe le voit maintenant. », jamais les deux | `*-enseignant-s03-fiche-coran-avant-partage`, `*-s01-bibliotheque-apres-N` |
| Fiche du Coran à 390, actions en tête | **VU** : « Partager » et « Afficher » visibles sans défiler ; « Afficher » est en partie sous la barre du bas | `390x844-enseignant-s01-saut-fiche` |
| S04 avant l'entrée (6 tailles) | **VU** : scène « Votre élève n'est pas encore arrivé », panneau « Pas encore connecté » | `*-enseignant-s04-avant-entree-eleve` |
| S04 après l'entrée (6 tailles) | **VU** : panneau « Connecté », plus de message d'attente | `*-enseignant-s04-apres-entree-eleve`, `*-eleve-s04-apres-entree-eleve` |
| S04 onglet de l'élève fermé, 1440 | **VU** : panneau « Connexion perdue » et scène « La connexion de votre élève est perdue » (document rangé, scène comparable) | `1440x900-enseignant-s04-onglet-eleve-ferme` |
| S04 onglet de l'élève fermé, 390 | **VU** : mêmes deux textes | `390x844-enseignant-s04-onglet-eleve-ferme` |
| S05/S08 salle fermée à fin + délai (délai 1 min) | **VU** (390 : 66 s, 1440 : 68 s après la fin prévue) : « Séance terminée » chez l'enseignant et chez l'élève | `*-enseignant-s08-apres-fin-grace`, `*-eleve-s08-apres-fin-grace` |
| S08 Journée de l'enseignant après fin + délai | **VU** (corrigé) : plus de « Rejoindre la salle » ; carte « Dernière séance » et « Remplir le cahier de transmission » | `390x844-enseignant-s08-journee-enseignant-apres-fin`, `1440x900-enseignant-s08-journee-enseignant-apres-fin` |
| S08 accueil de l'élève, onglet Classes de l'enseignant | **VU** : pas de « Rejoindre » | `*-eleve-s08-accueil-eleve-apres-fin`, `*-enseignant-s08-page-classes-enseignant-apres-fin` |
| S09 cahier, compteurs | **VU** : Présents 1 + Absents 0 + En retard 0 = 1 élève (élève entré puis sorti compté présent) ; plus de « À confirmer » | `390x844-enseignant-s09-cahier`, `1440x900-enseignant-s09-cahier` |
| Cahier 390 : barre du bas et lien de correction | **VU, pas de recouvrement** : défilé jusqu'en bas, « Corriger l'endroit où la classe s'est arrêtée » et « Valider le cahier » sont libres ; en haut de page la barre flotte seulement sur le contenu qui défile | `390x844-enseignant-s09-cahier`, `390x844-enseignant-s09-cahier-bas` |
| Nœud « Pas encore là » côté élève | **VU, retiré** : n'apparaît plus dans les lignes S04 « élève voit » du journal | journal du script |
| Cellule vide « Dernière séance » | **VU, retirée** : « Dernière séance / Page de la classe : 5 » sans cellule vide | `1440x900-enseignant-s04-onglet-eleve-ferme` |
| S06 « heure du serveur » | **VU (absent)** à chaque capture ; le cas déclencheur (heure illisible) n'a pas été provoqué | toutes |

## Défauts restant visibles

- 844x390 (téléphone couché) : chez l'enseignant les panneaux Élèves et Bibliothèque occupent tout l'écran, la page du Coran n'est pas visible ; chez l'élève la page du Coran n'est pas dans la zone visible, on ne voit que l'état et les commandes (`844x390-enseignant-s01-coran-presente`, `844x390-eleve-s01-coran-presente`). À vérifier : NON VU que l'élève voit le Coran à cette taille.
- 1024x768 et 768x1024 : la page du Coran est très petite entre les panneaux (`1024x768-enseignant-s01-coran-presente`).
- 390 : à l'écran « Partager le Coran », « Afficher » passe sous la barre de commandes (`390x844-enseignant-s01-saut-fiche`).

## Limites du banc

- Les inscriptions par l'interface (parcours 2 à 4) ne suivent plus les écrans actuels : l'élève adulte, la classe et la séance sont amorcés en SQL local ; la règle du nom propre est assouplie en local.
- La fin est réglée en SQL local : délai de grâce 1 min, créneau (`groupe_creneaux`) et séance alignés ; contrôle de disponibilité suspendu pour cette écriture.
- Caméra factice, micros coupés. Au téléphone, « Page suivante » n'existe pas : N est obtenu par un saut de sourate.
