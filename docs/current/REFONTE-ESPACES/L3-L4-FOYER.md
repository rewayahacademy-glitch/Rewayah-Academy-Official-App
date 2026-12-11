# L3 et L4 : le foyer et la fiche d'un enfant (maquettes `famille/famille.html`, `famille/fiche-enfant.html`)

Lots L3 et L4 de `LOTS-MAQUETTES-SUITE-2026-12-04.md`, codés le 11/12/2026 sur ordre du directeur (« finir tous les lots »).
Règle du 04/12 : on garde tous les détails existants, on ne prend de la maquette que la mise en page et le style global.

## Ce qui n'est pas tranché ou pas prouvé (en premier)

1. **Rien n'est prouvé en production.** Tests verts et captures de test seulement ; la preuve est celle du directeur.
2. **Cartes ou table ?** La maquette dessine les profils en lignes dans une seule carte (avatar rond, « 2 appareils sur 2 »,
   pastille d'état). L'application garde la **carte par enfant** : c'est elle qui porte la couleur du profil (bandeau),
   le bloc d'argent (solde, prochain débit, période financée), « Recharger » et « Voir le détail » (F-33, F-34, F-38).
   Passer en lignes retirerait ou déplacerait ces détails : **à trancher par le directeur**.
3. **« Demander une classe » et « Demander une pause d'un mois »** (lignes d'« Actions utiles » de la maquette) : **non
   ajoutées**. Chacune vise un profil précis (il faudrait un choix de profil d'abord) et la pause est ouverte par un réglage
   du serveur fermé par défaut (`EntreePause`, Historique). Elles restent là où elles sont (parcours d'un profil, Historique).
   **À trancher par le directeur** : un sélecteur de profil dans « Actions utiles », ou non.
4. **« Connecter un appareil »** (ligne de la maquette) : pas de seconde ligne vers la même page. La ligne « Appareils du
   foyer » (« Connecter un appareil, voir ceux qui sont reliés, en retirer un ») reste dans « Appareils partagés ».
5. **Bande de trois compteurs** (« 4 profils élèves · 1 appareil familial · 2 à traiter ») et **liste des appareils sur la
   fiche** (« Tablette du salon · Cet appareil · Retirer ») : non faits. L'application ne lit pas le nombre d'appareils par
   profil sur cette page, et « à traiter » n'a pas de définition écrite. La synthèse des soldes existante reste en tête.
6. **Fil d'Ariane « Famille › Mariam »** sur la fiche, bouton « Photo » et pastille matricule avec copie : le fil dit
   « Foyer » (`mots-rewayah` dit encore « Foyer », la maquette « Famille ») ; non touché. La fiche garde le disque retour.
7. **Lignes « Classe », « Caméra », « Pays » de la fiche** : la maquette en a six, l'application garde ses sept lignes
   existantes (Informations, Parcours et inscription, Interface, Couleur, Caméra en cours, Accès, Finances), sans en
   retirer ni en inventer.
8. **Le mot « Famille »** de la barre : non touché (`nav_shell.dart` est hors lot).

## Ce qui bouge par rapport à l'application actuelle

### L3. Le foyer (`/tuteur/foyer`)

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 1 | Mise en page ordinateur (1200 et plus) | Synthèse, dette et grille de profils sur toute la largeur ; puis, dessous, une rangée « vue financière · transactions · appareils partagés » | Synthèse des soldes (quatre blocs côte à côte, FI-5 R1-03) et dette gardent **toute la largeur, en tête**. Dessous, deux colonnes 3/5 · 2/5 : à gauche « Profils élèves » (une colonne de cartes à 1200, deux à 1440), à droite « Appareils partagés », « Actions utiles » et les liens du pied. Sous elles, sur toute la largeur, « Vue financière du foyer » et « Dernières transactions ». Le titulaire adulte (« Ma famille ») garde sa carte en tête (E6) : pour lui la synthèse reste dans la colonne de gauche | maquette `famille.html` à 1280 et 1440 |
| 2 | Mise en page tablette (600 à 1199) | Grille de profils, puis tout empilé : vue financière, transactions, annexes | Profils ; puis deux colonnes égales (« Appareils partagés » à gauche, « Actions utiles » et liens à droite) ; puis la vue financière et les transactions | maquette `famille.html` à 820 |
| 3 | Mise en page téléphone | Profils, puis paiements du foyer, second adulte, appareils, liens | Profils, « Appareils partagés », « Actions utiles », liens | maquette à 412 |
| 4 | Ligne « Inviter un second adulte » / « Invitation envoyée » / « Demander la reprise » | Un groupe à part titré « Forfait famille » (une seule ligne) | Une ligne du groupe « Actions utiles ». Mêmes gestes, mêmes clés (posées sur la ligne) | LOTS L3 « Regrouper ce qu'on peut faire » |
| 5 | Ligne « Paiements du foyer » (titulaire adulte) | Un groupe sans titre | Une ligne du groupe « Actions utiles », même clé, même geste | idem |
| 6 | Groupe « Actions utiles » | N'existe pas | Titre nouveau (`foyer.actionsUtiles`, fr « Actions utiles », en « Useful actions », ar « إجراءات مفيدة »). **Disparaît entier quand il n'a aucune ligne** : jamais un titre sans ligne | maquette, critère propre |
| 7 | Vue financière et transactions sur ordinateur | Trois colonnes avec les appareils | Deux colonnes 2/5 · 3/5 ; l'une des deux seule garde sa largeur de colonne | maquette |

### L4. La fiche d'un enfant (`/tuteur/foyer/:eleveId`)

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 8 | Mise en page ordinateur | Carte d'identité sur toute la largeur, puis deux colonnes dessous (paramètres, appareils) : le haut de la colonne de droite était vide à côté de l'identité | Deux colonnes dès le haut : à gauche identité puis paramètres ; à droite appareils, rappel du code, suppression | maquette `fiche-enfant.html` |
| 9 | Rappel « Choix du profil et code personnel » | Seulement dans la page des appareils de l'enfant | Aussi sur la fiche, sous les appareils : même titre, même phrase (`appareils.eleve.partageTitre`, `partage`), repris de la page des appareils, donc du L1. Aucun mot nouveau | maquette (bloc « Choix du profil et code PIN »), LOTS L4 « PIN » |
| 10 | Mise en page tablette et téléphone | Identité, paramètres, appareils, suppression | Idem, avec le rappel du code avant la suppression | maquette |

## Ce qui ne bouge pas (vérifié)

Couleur de chaque profil (bandeau sur la carte et sur l'identité, six accents et « Sans couleur », aucune couleur au hasard) ;
ligne et pastille de période financée, solde, prochain débit, « Recharger » et « Voir le détail » sous la carte ; synthèse des
soldes et « Recharger plusieurs profils » (seul bouton plein quand les finances sont rendues) ; carte de la dette de la famille,
en tête, absente sans dette ; « Ajouter un profil élève » à sa place (en-tête sur ordinateur, sous les profils sur téléphone) ;
carte du titulaire, « Forfait famille » (place adulte), « Faire une nouvelle demande » ; « Appareils partagés » et sa ligne ;
« À propos du forfait famille » et « Créer mon profil élève » (liens du pied, mêmes clés) ; alertes du second adulte en tête ;
états chargement, contenu, vide, erreur, hors ligne ; les neuf adresses de la fiche et ses sous-pages (Couleur, Inscription,
Mouvements, Finances, etc.) ; onglets Général / Finances sous 1200 ; la page défile, jamais un cadre.

## Fichiers

- Modifiés : `lib/features/foyer/foyer_page.dart`, `lib/features/foyer/foyer_second_adulte.dart` (la ligne devient
  `LignesSecondAdulte.ligne`, les clés restent), `lib/features/foyer/fiche_eleve_page.dart`.
- Libellés : `assets/i18n/{fr,en,ar}.i18n.json` (`foyer.actionsUtiles`), `tool/libelles_sources.json`, `lib/core/i18n/strings_*.g.dart`.
- Tests : `test/features/foyer/foyer_bureau_test.dart` et `foyer_page_test.dart` (mise en page : colonnes), `l3_l4_capture_test.dart`
  (captures, sautées sans `CAPTURE_DIR`).
- Supprimés : aucun (pas de nouvelle page à côté d'une ancienne ; le widget `LignesSecondAdulte` devient une fonction,
  l'ancien groupe « Forfait famille » à une ligne disparaît du foyer).
