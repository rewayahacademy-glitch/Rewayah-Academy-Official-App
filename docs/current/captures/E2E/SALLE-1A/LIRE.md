# SALLE 1A : une seule vérité (PR #846) — preuve locale du 10/12/2026

Pile locale (Supabase local, LiveKit --dev), données de démonstration (« E2E Enseignant », « Adulte »).
Script : `tool/e2e/salle_1a.mjs` (données : `salle_1a_donnees.sh`, banc : `salle_1a_banc.sh`).
Deux navigateurs (enseignant, élève adulte), une vraie séance, les deux entrent en salle. Passes complètes à
390x844 et 1440x900 ; captures clés à 844x390 et 1024x768 (entrée en salle, S04). Noms : `<taille>-<rôle>-<étape>.png`.
Résultats bruts : `resultats.json`, journal : `../SALLE-1A-journal/journal.txt`.

## Par fonction

| Fonction | Verdict | Capture qui le prouve |
| :-- | :-- | :-- |
| S01 page unique | **vu** (390 : N = 50, saut « Partager à partir d'un autre endroit », aucune commande « Page suivante » au téléphone ; 1440 : 3 pages tournées, N = 5). La Bibliothèque dit « La classe s'était arrêtée page N », « Partager page N », l'élève voit la page N, la page de la classe dit « On reprend page N » | `390x844-enseignant-s01-bibliotheque-apres-N`, `1440x900-enseignant-s01-bibliotheque-apres-N`, `*-eleve-s01-coran-page-N`, `*-enseignant-s01-page-de-la-classe` |
| S03 un seul texte de partage | **vu** : avant partage « Vous le regardez seul. La classe ne voit rien. », après « La classe le voit maintenant. », jamais les deux | `*-enseignant-s03-fiche-coran-avant-partage`, `*-s01-bibliotheque-apres-N` |
| S04 avant l'entrée | **vu** aux 4 tailles : scène « Votre élève n'est pas encore arrivé » et panneau « Pas encore connecté » | `*-enseignant-s04-avant-entree-eleve` |
| S04 après l'entrée | **vu** aux 4 tailles : panneau « Connecté », plus de message d'attente | `*-enseignant-s04-apres-entree-eleve`, `*-eleve-s04-apres-entree-eleve` |
| S04 onglet de l'élève fermé | 390 : **vu** (panneau « Connexion perdue » + scène « La connexion de votre élève est perdue »). 1440 : panneau « Connexion perdue » **vu**, scène **non comparable** (le Coran reste présenté, « Ranger le document » non atteint par le script) | `390x844-enseignant-s04-onglet-eleve-ferme`, `1440x900-enseignant-s04-onglet-eleve-ferme` |
| S05 / S08 salle fermée | **vu** (délai de grâce réglé à 1 min en local) : « Séance terminée » chez l'enseignant et chez l'élève 62 à 65 s après la fin prévue | `*-enseignant-s08-apres-fin-grace`, `*-eleve-s08-apres-fin-grace` |
| S08 bouton d'accès | accueil élève (connexion neuve) : **vu** (pas de « Rejoindre ») ; onglet Classes de l'enseignant : **vu** ; **Aujourd'hui de l'enseignant : FAUX**, « Séance en direct · Temps prévu écoulé » et « Rejoindre la salle » restent 4 à 5 min après fin + délai (390 et 1440) | `*-eleve-s08-accueil-eleve-apres-fin`, `*-enseignant-s08-page-classes-enseignant-apres-fin`, `*-enseignant-s08-journee-enseignant-apres-fin` |
| S09 cahier | **vu** : Présents 0 + Absents 0 + En retard 0 + À confirmer 1 = 1 élève (390 et 1440) | `*-enseignant-s09-cahier` |
| S06 « heure du serveur » | **vu** (absent) : texte cherché dans l'arbre d'accessibilité à chaque capture, aucune occurrence. Le cas déclencheur (heure illisible) n'a pas été provoqué | toutes |

## À voir sur les captures (défauts et réserves)

- Téléphone : dans la fiche du Coran (feuille Bibliothèque), « Partager la page N » et « Partager à partir d'un autre endroit » sont sous le pli, atteints seulement en faisant défiler la feuille (`390x844-enseignant-s01-saut-fiche`, `...-fiche-defilee-sous-la-feuille`) : contenu qui défile dans un cadre fixe.
- Téléphone : aucune commande « Page suivante » dans la salle, une fois le Coran présenté (`390x844-enseignant-s01-pas-de-page-suivante`).
- Côté élève, un nœud d'accessibilité « Pas encore là » (`presence.enAttente`) reste exposé alors que l'enseignant est présent (relevé dans le journal aux 4 tailles) : contradiction possible pour un lecteur d'écran, texte non visible.
- Fiche de l'élève dans le panneau de l'enseignant : encadré « Dernière séance » avec une cellule vide (`1440x900-enseignant-s04-onglet-eleve-ferme`).
- Cahier à 390 : « À confirmer 1 » et, plus bas, « Adulte — A quitté le cours » ; la barre du bas recouvre le lien de correction de « Où la classe s'est arrêtée » (`390x844-enseignant-s09-cahier`).
- Panneaux de la salle à 390 : la feuille « Élèves » et la Bibliothèque recouvrent la page et la barre de commandes flotte par-dessus le contenu (`390x844-enseignant-s01-coran-presente`).

## Limites du banc (honnêtes)

- Les inscriptions par l'interface (parcours 2 à 4) ne suivent plus les écrans actuels : l'élève adulte, la classe et la séance sont amorcés en SQL local ; la règle du nom propre est assouplie en local (comptes « E2E … »).
- La fin est réglée en SQL local : délai de grâce 1 min, créneau de la classe (`groupe_creneaux`) et séance alignés ; contrôle de disponibilité suspendu pour cette écriture.
- Vidéo : caméra factice ; micros coupés. Réseau : un seul navigateur Chromium par rôle.
