# COHERENCE-VISUELLE : captures de recette

Lot du 11/12/2026, rôles famille et enseignant. **Données de démonstration** : foyer fictif A (« Élève A1 », « Élève A2 »), profils « Amina », « Bilal », « Yacine », classes de démonstration de l'enseignant. Aucun nom réel, aucun appel au serveur. Toutes les captures sont rendues avec les vraies polices (`chargerPolicesDuDepot`).

Chaque planche `*_avant_apres.png` montre la base (`claude/garde-fous-coherence`, bccc307c4) à gauche et la branche à droite. Les captures 390 sont réduites à 390 × 844. Les captures 1280 sont à leur taille.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `barre_famille_*`, `barre_enseignant_*` | La barre seule. À 390 : barre du bas sans ombre, teintée lavande ; la pastille de l'onglet ouvert est à 4 des quatre bords. À 1280 : la colonne latérale, qui ne change pas. |
| `variante_barre_famille_390_<thème>.png` | Le choix laissé au directeur : à gauche la lavande (`surfaceActionDouce`, dans le code), à droite `surfaceInverse` (barre foncée en clair, claire en sombre ; non codée). |
| `choix_profil_*` | « Qui apprend aujourd'hui ? » : la couleur de chaque profil en fond du cercle et en anneau (Amina rose, Bilal ciel). Yacine n'a pas de couleur choisie : son cercle reste neutre. |
| `accueil_famille_*` | Le sélecteur des profils de l'accueil famille, avec la couleur de chaque profil. |
| `fiche_enfant_*` | La fiche d'un enfant (`/tuteur/foyer/:eleveId`) avec sa barre et ses lignes d'action. Rien n'y est modifié, sauf la teinte de la barre. |
| `classes_enseignant_*` | La page Classes de l'enseignant. Seule la barre change : la page passe à un autre lot. |
| `cercle_repos_*`, `cercle_rejoindre_*`, `cercle_notification_*` | Le cercle Compte de la barre de la famille. Au repos : une pastille avec l'engrenage. Salle ouverte : la caméra. Nouveautés : la cloche. Avant, le liseré blanc de la photo traversait la pastille ; après, elle est entière, au premier plan. À 1280, la colonne latérale reste la même. |
| `absence_enseignant_*` | « Mes absences » de l'enseignant. Avant, la police de test dessinait le texte en blocs pleins ; après, avec les vraies polices, l'écran est correct. |

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Ombre de la barre du bas | Ombre portée → aucune | Directeur, 11/12/2026 : l'ombre est « primitive, années 1990 » |
| Fond de la barre du bas | Blanc (clair), `surfaceOverlay` (sombre) → lavande `surfaceActionDouce` | Directeur, 11/12/2026 : fond indiscernable de la page ; une couleur « légèrement » différente |
| Pastille de l'onglet ouvert | Lavis d'accent, 11 à 12 sur les côtés → blanc (clair) ou lavis (sombre), 4 sur les quatre bords | Directeur, 11/12/2026 : marges égales des quatre côtés |
| Pastille du cercle Compte | Seulement avec un événement, coupée par le liseré → toujours là (engrenage, ou l'icône de l'événement), entière au premier plan | Directeur, 11/12/2026, relayé par le pilote : « on doit comprendre que le cercle abrite aussi le compte et les réglages » ; l'icône « coupée en deux par la bordure » |
| Cercle d'un profil (choix du profil, sélecteur) | Neutre → couleur du profil, en fond et en anneau complet | Directeur, 11/12/2026 : la couleur de chaque profil est absente |

Rien n'a changé de place.

Régénérer : `CAPTURE_DIR=<dossier> flutter test test/capture/coherence_visuelle_capture_test.dart`, sur la base puis sur la branche, puis assembler les planches côte à côte.

Non prouvé : ni sur un téléphone, ni en production, ni par le directeur.
