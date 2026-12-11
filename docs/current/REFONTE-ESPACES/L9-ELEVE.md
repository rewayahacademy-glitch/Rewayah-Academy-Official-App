# L9 : espace de l'élève (maquettes `famille/eleve.html`)

Lot L9 de `LOTS-MAQUETTES-SUITE-2026-12-04.md`, codé le 11/12/2026 sur ordre du directeur (« finir tous les lots »).
Règle du 04/12 : on garde tous les détails existants, on ne prend des maquettes que la mise en page et le style global.
Quatre écrans : « Qui apprend aujourd'hui ? », le code, l'Accueil de l'enfant en Interface guidée, l'Accueil de l'adulte
en affichage standard.

## Ce qui n'est pas tranché ou pas prouvé (en premier)

1. **Rien n'est prouvé en production.** Tests verts et captures de test seulement ; la preuve est celle du directeur.
2. **« Ton étape » (maquette de l'enfant) et « Mon étape » (maquette de l'adulte) : non codés.** La maquette montre une
   barre de progression (« 17 lettres sur 28, à finir avant le 15 janvier »). L'Accueil guidé ne lit aucune donnée de
   progression (`DonneesAccueilAccessibilite` : prénom, tutoiement, classe) ; l'adulte n'a qu'une ligne de texte
   (« Mon parcours »). C'est un **ajout qui dépend du serveur** : rien n'a été inventé. À trancher par le directeur.
3. **La cloche et la pastille du profil dans l'en-tête de l'enfant.** La maquette les dessine ; la fiche MA-3 les a
   retirées de l'Accueil guidé (« Retirés : cloche… », décision écrite dans `accueil_accessibilite.dart`). **Règle du code
   gardée, rien changé** : à trancher par le directeur.
4. **« À faire » de l'adulte (« Paiement de décembre — Payer », « Rattraper ce cours — Ouvrir »)** : la maquette réunit
   dans une pile « À faire » ce que l'application garde ailleurs (la carte « Paiements » sous la grille, le suivi de la
   demande, le retour au foyer). Rien n'a été déplacé : les cartes restent aux places d'avant (règle des finances, « elles
   ne dépendent pas de la lecture de l'accueil »). La ligne « Rattraper ce cours » n'a pas de donnée côté accueil adulte.
   À trancher.
5. **Titre « Aujourd'hui » et date (adulte).** La maquette titre l'écran « Aujourd'hui » avec la date ; le code garde la
   salutation « Bonjour Mamadou » (EA-2) et sa cloche. Les icônes de thème et de recherche de l'en-tête appartiennent à la
   coquille (`nav_shell.dart`, hors du lot).
6. **« Je suis un parent » devient « Je suis le tuteur »** : `mots-rewayah` impose « tuteur » (ligne « Votre parent
   observe le cours → Ton tuteur regarde le cours »). Même chose pour « Demande à ton parent » (le code dit déjà « tuteur »).
7. **Le squelette de l'accueil adulte garde sa forme Bento** (cinq blocs) : seul le contenu passe en deux colonnes. Un
   léger saut de mise en page au chargement est possible sur ordinateur. Ses tests (BENTO-3d) sont inchangés.
8. **Saisie du code d'appairage et scanner** (`saisie_code_page.dart`, `scanner_page.dart`) : non touchés. Ils gardent la
   carte-panneau centrée (`PanneauAppareilEleve`) ; le choix du profil et le code n'en ont plus. Les écrans voisins sur un
   même appareil n'ont donc pas exactement le même style. Maquettes : seuls le choix et le code sont dessinés.
9. **Couleur de chaque profil.** Elle se lit sur l'avatar du profil (`PhotoEleve`) : rien n'a changé ; les captures de
   démonstration montrent des avatars neutres (pas de couleur dans les données de test).
10. **Interface guidée sans mode : `AccueilElevePage` (ELV-02)**, l'Accueil de l'enfant quand l'Interface guidée n'est pas
    active, n'a pas de maquette ; non touché.

## Hors lot, vu en passant

`test/core/widgets/pin_pad_test.dart`, « en arabe, le pavé garde 1 2 3 de gauche à droite », échoue (minuterie du chargement différé de la langue arabe, `LocaleSettings.setLocale` non attendu) **sur une autre copie de `main` aussi** : défaut déjà là, non corrigé ici.

## Ce qui bouge par rapport à l'application actuelle

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 1 | Titre du choix du profil | « Qui es-tu ? » (barre de titre, avec un disque retour) | « Qui apprend aujourd'hui ? », grand titre centré (fr, en « Who is learning today? », ar « من يتعلّم اليوم؟ ») ; la phrase « Touche ton prénom pour continuer. » reste dessous | maquette 412 et 1280 |
| 2 | Carte-panneau du choix (tablette, ordinateur) | Titre à gauche, carte blanche de 560 autour des profils | Plus de carte : colonne centrée de 800 au plus, sur toutes les largeurs | maquette 1280 et 1440 |
| 3 | Rangées de profils | Deux colonnes au plus | Jusqu'à quatre sur ordinateur (une rangée avec « Ajouter »), trois en tablette, deux au téléphone, une à 150 % de texte ; une rangée incomplète reste centrée | maquette 1280 |
| 4 | « Ajouter un profil sur cet appareil » | Bouton secondaire pleine largeur sous la grille, légende dessous | Carte au contour en pointillé, sœur des cartes de profil (même hauteur, cible ≥ 48), avec sa légende « Avec le code affiché par le tuteur » dedans ; même geste (saisie d'un nouveau code) | maquette 412 |
| 5 | Retour du choix | Disque retour (vers la connexion) | Lien « Je suis le tuteur → » sous les profils (même destination, `/connexion`) ; clé `eleve-connexion-tuteur` | maquette (« Je suis un parent ») |
| 6 | Écran du code, en-tête | Disque retour + titre « Bonjour Mariam » dans la barre, puis le prénom redit sous le portrait, carte-panneau sur tablette et ordinateur | « Changer de profil » en lien en haut au bord de début, le portrait, **un seul** « Bonjour Mariam » dessous ; plus de carte ; colonne de 480 au plus | maquette 412 |
| 7 | Touches du pavé (écran du code seulement) | 100 de côté en Interface guidée : le 0 et l'effacement tombaient sous le pli à 844 de haut | 76 de côté, 64 sur une fenêtre de moins de 840 de haut (nouveau paramètre `PinPad.coteMax`, défaut inchangé pour les autres usages) : les quatre rangées tiennent sans défiler ; cibles toujours ≥ 48 | maquette 412 (touches de 72) |
| 7 bis | « Changer de profil » | Lien du bas, seulement avec plusieurs profils | Lien du haut, toujours (sauf pendant « Connexion en cours »), à la place du disque et du lien du bas ; même chemin (retour au choix) | maquette 412 |
| 8 | Accueil guidé, salutation | Titre de 24 | Titre de 28 | maquette (grand titre) |
| 9 | Accueil guidé, ordinateur (≥ 840 de corps) | Salutation, séance pleine largeur, puis « Avant le prochain cours » (moitié) et « Lire le Coran » + aide (moitié) | Salutation pleine largeur ; à gauche (3/5) la séance puis « Lire le Coran » et l'aide ; à droite (2/5) « Avant le prochain cours » au niveau de « Prochaine séance » | maquette 1280 et 1440 |
| 10 | Accueil guidé, chargement | Squelette de l'ancienne disposition | Squelette de la même disposition (pas de saut au chargement) | états |
| 11 | Accueil adulte, ordinateur | Grille Bento : séance et « Avant » moitié-moitié, « Mon parcours » en large dessous, dernières séances et ressources moitié-moitié | Deux colonnes 3/5 · 2/5 : à gauche séance, « Mon parcours », dernières séances ; à droite « Avant le prochain cours » puis ressources. La colonne de droite exige 300 au texte 100 % (bascule à 894 de large avec le rail) | maquette 1280 et 1440 |
| 12 | Accueil adulte, téléphone et tablette étroite | Grille Bento en une colonne | Une colonne, même ordre (séance, avant, parcours, dernières séances, ressources) | maquette 412 |
| 13 | Accueil adulte avec seulement la séance et les ressources | Une colonne (règle D14, pas de Bento sous trois tuiles) | Deux colonnes sur ordinateur : séance à gauche, ressources à droite | maquette |
| 14 | Libellés | | `eleveConnexion.choisirProfil` (texte changé), `eleveConnexion.profils.tuteur` (nouveau), fr, en, ar | `mots-rewayah` |

## Ce qui ne bouge pas (vérifié par test ou lecture)

Choix du profil et erreurs dites (appareil retiré, jeton absent, pas de réseau, trop d'essais, échec) ; création puis
confirmation du code, jamais transmis (`code_local_test.dart`) ; « Code oublié ? » et son aide ; l'attente de l'ouverture
bornée à 20 s ; le pavé (`pin_pad.dart`, touches de 1,4 fois la cible tactile, clavier, mouvement) ; scanner et code
d'appairage (non touchés) ; Accueil guidé : tutoiement, étiquettes audio, bloc Le Coran, « Voir ma classe » / « Rejoindre »
(un seul geste principal, jamais les deux), accès fermé sans argent, hors ligne avec « Réessayer » jamais grisé, états
vide / erreur / indisponible ; adulte : vouvoiement, cloche, finances, retour au foyer, suivi de la demande, accès fermé,
états chargement / erreur / sans classe / hors ligne ; barre guidée de quatre destinations (non touchée).

## Fichiers

- Modifiés : `lib/features/eleve_connexion/eleve_connexion_page.dart`, `lib/core/widgets/pin_pad.dart` (paramètre `coteMax`), `lib/features/accueil_eleve/accueil_accessibilite.dart`,
  `lib/features/accueil_adulte/accueil_adulte_page.dart`, libellés (`assets/i18n/{fr,en,ar}.i18n.json`,
  `tool/libelles_sources.json`, `lib/core/i18n/strings_*.g.dart`).
- Tests : `test/features/eleve_connexion/l9_choix_code_test.dart` (nouveau), `test/features/accueil_ma_deux_colonnes_test.dart`,
  `test/features/accueil_adulte/accueil_adulte_page_test.dart` (nouvelles positions, même lecture), captures
  `test/capture/l9_eleve_capture_test.dart`.
- Supprimés : aucun (pas de nouvelle page à côté d'une ancienne ; `PanneauAppareilEleve` reste utilisé par la saisie et le
  scanner).
