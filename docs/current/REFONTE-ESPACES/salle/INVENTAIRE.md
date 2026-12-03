# D3, salle : inventaire de chaque élément

Lot D3 de `docs/current/REFONTE-ESPACES/ORCHESTRATION-2026-12-03.md`. Conception seulement : **rien n'est codé, rien n'est
validé par le directeur**. Source : PDF du directeur du 01/12 (pages 2 à 6 et 35), ordres du 03/12 (avant-salle, drapeaux).

Lecture : E = enseignant, É = élève. Nature : **PERMANENT** (toujours à l'écran), **OCCASIONNEL** (présent tant qu'un état
est vrai), **TEMPORAIRE** (un passage de quelques secondes). Importance : 1 = on ne peut pas s'en passer, 3 = confort.

## 1. Les cinq zones (inchangées, cahier de la salle du 11/11)

| Zone | Téléphone | Ordinateur (1280 et 1440) |
| :-- | :-- | :-- |
| La scène (page, vidéo, Praxis) | Tout l'écran sous la rangée du haut. **La page ne bouge jamais** quand le reste s'efface | Le centre ; deux pages côte à côte à partir de 1400 |
| La rangée du haut | 56 points réservés : la barre dynamique à gauche, l'île des personnes à droite | La tête de la colonne de droite |
| Les personnes | L'île (un avatar ou une pile) ; la liste complète en feuille | La colonne de droite, toujours visible |
| La barre d'actions | En bas, flottante, s'efface | En bas du centre, fixe |
| La bibliothèque | Feuille du bas | Fenêtre ancrée au bouton « Bibliothèque » |

## 2. Chaque élément

| # | Élément | Qui | Nature | Imp. | Emplacement retenu | États |
| :-- | :-- | :-- | :-- | :-- | :-- | :-- |
| 1 | Temps restant (« Reste 1:26:22 », anneau) | E, É | PERMANENT | 1 | Barre dynamique, à gauche. Seul l'anneau reste pendant la lecture | normal, 5 dernières minutes (teinte), dépassement (compte croissant), pause (figé) |
| 2 | Mon réseau (trois barres) | E, É | PERMANENT | 1 | Barre dynamique, à droite. **Le seul signe de ma connexion** | bon (3 barres neutres), correct (2), faible (1, ambre), coupé (3 barres corail qui cherchent) |
| 3 | Témoin « Visite de contrôle possible » (œil) | E, É | PERMANENT | 1 (confiance) | Barre dynamique ; la phrase entière 10 s à l'entrée et dans le détail | œil seul ; phrase |
| 4 | Témoin « mon micro est ouvert » | E, É | OCCASIONNEL | 1 | Sur le bouton Micro ; dans la barre réduite seulement quand le bouton est effacé | fermé, ouvert silencieux, ouvert et on m'entend, bloqué par l'appareil, fermé par l'enseignant |
| 5 | Nombre de présents (« 4 sur 5 ») | E, É | OCCASIONNEL | 2 | E : dans l'île (pile d'avatars). Tous : dans le détail de la barre et à côté d'un « +1 » | complet, incomplet, personne |
| 6 | Entrée d'une personne (« +1 ») | E (prénom), É (sans prénom) | TEMPORAIRE 4 s | 2 | Barre dynamique dépliée sur la largeur | +1, +2 (le nombre roule) |
| 7 | Sortie d'une personne (« −1 ») | E (prénom), É (sans prénom) | TEMPORAIRE 4 s | 2 | Idem | après 8 s d'absence seulement |
| 8 | Pause : prévue, proche, proposée, en cours, finie | E, É | OCCASIONNEL puis TEMPORAIRE | 1 | Prévue : détail de la barre. Proche et proposée : barre dépliée. En cours : scène de Praxis + barre | voir `SPEC.md` §5 |
| 9 | « Démarrer la pause » | E | OCCASIONNEL | 2 | Détail de la barre (un toucher sur la barre, un toucher sur le bouton) | disponible, en attente du serveur, refusée |
| 10 | Réseau faible, coupure, retour | E, É | OCCASIONNEL puis TEMPORAIRE | 1 | Barre dynamique dépliée ; le détail dit quoi faire | faible, reconnexion, rétablie (4 s) |
| 11 | Réseau d'une autre personne | E (chaque élève), É (l'enseignant) | OCCASIONNEL | 2 | Barres au coin de sa vignette, **seulement quand il est faible ou coupé** ; phrase dans le détail | faible, coupé |
| 12 | Personne qui parle (halo) | E, É | OCCASIONNEL | 1 | Halo autour de l'avatar : île au téléphone, vignette sur ordinateur | parle, se tait |
| 13 | Avatar ou vidéo d'une personne | E, É | PERMANENT | 1 | Document à l'écran : avatar ou photo + halo, **jamais la vidéo** (décision du 30/11). Sans document : vidéo sur la scène | vidéo, avatar, caméra fermée, absent |
| 14 | Drapeau de chacun (03/12) | E, É | PERMANENT | 2 | Pastille au coin bas de chaque avatar, le sien compris ; deux pastilles (origine puis résidence) quand les pays diffèrent | un, deux, inconnu (aucune pastille) |
| 15 | Micro, Caméra | E, É | PERMANENT (s'efface au téléphone) | 1 | Barre d'actions | ouvert, fermé (violet), bloqué, fermé pendant la pause |
| 16 | Élèves, Pointeur, Bibliothèque (E) ; Pointeur, Plus (É) | E, É | PERMANENT (s'efface au téléphone) | 2 | Barre d'actions | actif, inactif |
| 17 | Quitter | E, É | PERMANENT (s'efface au téléphone) | 1 | Barre d'actions, dernier bouton, seul rouge | toujours confirmé |
| 18 | État du partage d'un document | E | OCCASIONNEL | 1 | Capsule accrochée au document, juste au-dessus de la barre d'actions (téléphone), à gauche de la barre (ordinateur) | pour moi seul, partage en cours, partagé, écart de page, caché, échec |
| 19 | « La classe voit la page 457 », « Votre enseignant partage… » | E, É | TEMPORAIRE 4 à 6 s | 2 | Barre dynamique dépliée | une fois par partage |
| 20 | « La caméra ne s'allume pas », « Le micro est bloqué » | La personne | OCCASIONNEL | 1 | Barre dynamique dépliée ; cause et geste dans le détail | jusqu'au geste |
| 21 | Dernier document utilisé (« Reprendre ») | E | OCCASIONNEL | 2 | Première ligne de la bibliothèque | présent, jamais ouvert (ligne absente) |
| 22 | Pointeur de l'enseignant | É | OCCASIONNEL | 1 | Sur la page | actif |
| 23 | Praxis et sa pancarte | E, É | OCCASIONNEL | 2 | La scène : entrée, attente, pause, avant-salle ; fenêtre « autre appareil » | voir `SPEC.md` §9 |
| 24 | « Votre présence est comptée » | É | OCCASIONNEL | 3 | Détail de la barre ; un passage de 4 s à l'entrée | comptée, pas encore |
| 25 | Fin prévue, heure de début | E, É | OCCASIONNEL | 3 | Détail de la barre | |

## 3. Les doublons supprimés

| Information | Aujourd'hui (relevé sur les captures du directeur et dans le code) | Demain |
| :-- | :-- | :-- |
| « Je suis connecté » | Trois fois : barres sur l'île, point vert, mot « En ligne » (`LigneEtatSalle`) | Une fois : les barres de la barre dynamique. Plus de point vert, plus de mot |
| Réseau faible | Deux phrases différentes (pilule et bandeau `secours.reseauFaible`) | Une phrase, dans la barre |
| Connexion perdue ou rétablie | Bandeaux à part, hors de la barre | La barre |
| « La caméra ne s'allume pas » | Bandeau de toute la largeur posé sur les outils (PDF p. 6) | La barre, détail au toucher |
| Visite de contrôle possible | Ligne de texte permanente sous la barre | Un œil dans la barre ; la phrase 10 s à l'entrée et dans le détail |
| Pause prévue | Dans la pilule, et bouton hors contexte | Le détail de la barre, avec son bouton |
| L'enseignant | Île flottante posée sur la page, plus sa vignette | L'île est dans la rangée du haut, jamais sur la page |
| « Afficher » et « Partager » | Deux boutons, une fiche, une liste de numéros de page | Un seul geste : ouvrir pour soi, puis « Partager » |
| Micro ouvert | Le violet disparaît : rien ne dit « ouvert » | Un anneau et trois barres sur le bouton |

Règle qui tient l'ensemble : **une information a une seule place à un instant donné**. Quand sa place s'efface (lecture), elle
passe dans la barre réduite ; quand sa place revient, elle quitte la barre.

## 4. Ce qui n'est pas dans ce lot

La page du Coran elle-même (lot D4), le correctif du plantage au changement de thème (lot C7), la fenêtre d'ouverture et la
première version de l'avant-salle (lot C1), les coupures automatiques de caméra (lot C2), le composant des drapeaux
(`DECISION-DRAPEAUX-ENSEIGNANTS-2026-12-03.md`, autre session).
