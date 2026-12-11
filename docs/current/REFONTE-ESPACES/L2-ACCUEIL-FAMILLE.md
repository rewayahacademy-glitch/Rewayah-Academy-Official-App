# L2 : accueil de la famille (maquettes `famille/accueil.html`)

Lot L2 de `LOTS-MAQUETTES-SUITE-2026-12-04.md`, codé le 11/12/2026 sur ordre du directeur (« finir tous les lots »).
Règle du 04/12 : on garde tous les détails existants, on ne prend de la maquette que la mise en page et le style global.

## Ce qui n'est pas tranché ou pas prouvé (en premier)

1. **« Voir la classe » : carte entière en lien, ou bouton ?** (F-15). La maquette met « Rejoindre avec Mariam » *dans* la
   carte de la séance, à côté d'un bouton « Voir la classe ». Le code et ses tests disent le contraire (« jamais un bouton
   dans la carte-lien », DASH-TUT-CTA). Le directeur n'a pas tranché : **rien n'a été changé**, « Rejoindre » reste dans
   sa propre carte au-dessus de celle de la séance. Si le directeur veut la maquette, c'est un petit lot (la carte perd
   son rôle de lien quand la salle est ouverte).
2. **« Photo à fournir »** (P6, puce de la maquette) : aucune règle de photo en base, non codé.
3. **« Réseau élève / enseignant »** (F-29) : la maquette le dessine, l'application ne le mesure pas, non touché.
4. **Rien n'est prouvé en production.** Tests verts et captures de test seulement ; la preuve est celle du directeur.
5. **Entre 600 et 899 px de large**, la page reste en une colonne (comme avant sous 864 px) : la colonne de droite exige
   300 px au texte 100 %. À 864 et 884 px, ce qui était côte à côte avant est donc maintenant empilé.
6. La navigation (barre : Accueil · Foyer · Historique · Compte) n'est pas touchée : `nav_shell.dart` est hors du lot.

## Ce qui bouge par rapport à l'application actuelle

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 1 | Cartes « occasionnelles » (suivi de la demande de classe, demande de présentation, invite d'accord des visites, numéro WhatsApp) | Empilées au-dessus de la carte de la séance | Dans la pile **« À faire »**, avec son compteur, colonne de droite sur ordinateur, entre « Bibliothèque » et « Avant le prochain cours » au téléphone. Mêmes cartes, mêmes clés, mêmes gestes | LOTS L2 « À corriger », ARCHITECTURE R2 |
| 2 | Alerte d'accès / appareil (`BandeauPlace`, `BandeauBlocage`) | Tuile large en tête de la grille | Première ligne de la pile « À faire » (lumière inchangée) | R2, R3 |
| 3 | Bouton « Rejoindre » (salle ouverte, essai caméra) | Tuile large en tête | Carte à part, **en tête de la colonne de gauche**, au-dessus de la carte de la séance (non changé dans son rôle, voir point 1 ci-dessus) | F-15 gardé |
| 4 | Pile vide | (sans objet) | La pile disparaît entière : jamais un titre sans ligne ; le compteur ne compte que ce qui s'affiche | critère propre L2 |
| 5 | Mise en page ordinateur | Grille Bento : carte + « Avant le prochain cours » moitié-moitié, derniers blocs pleine largeur | Deux colonnes 3/5 · 2/5 : gauche = Rejoindre, carte de la séance, Bibliothèque ; droite = « À faire », « Avant le prochain cours » ; dessous, « Dernière séance » (3/5) et « Finances » (2/5), en haut alignés, chacun à sa hauteur | maquette, 1280 et 1440 |
| 6 | Mise en page téléphone | Une colonne, cartes occasionnelles d'abord | Une colonne : carte, Bibliothèque, À faire, Avant le prochain cours, Dernière séance, Finances | maquette 412 |
| 7 | Accueil d'un profil sans classe | Quatre cartes occasionnelles empilées puis la carte d'attente | La pile « À faire » puis la carte d'attente | R2 |
| 8 | Libellé nouveau | | `tuteur.accueil.aFaireTitre` : fr « À faire », en « To do », ar « للإنجاز » (repris du statut existant) | mots-rewayah |

## Ce qui ne bouge pas (vérifié)

Sélecteur de profils et états courts (F-11), fondu entre profils (F-12), « Ouvrir mon espace d'élève » (F-13),
« Utiliser un autre appareil » et sa feuille (F-14), heures chez soi / La Mecque (F-15), carte entière lien vers la classe,
couleur de chaque profil, halo vert du cercle Compte, les trois lumières (salle/accès, préparer, cahier), porte unique de
chargement et ses états (squelette, erreur, vide, hors ligne), Bibliothèque, finances, WhatsApp, navigation. Le titulaire
n'a jamais d'alerte d'appareil (test `titulaire_sans_appareil_test.dart`, vert).

## Fichiers

- Modifiés : `lib/features/accueil_famille/accueil_famille_page.dart`, `test/features/accueil_famille_test.dart`
  (le repère `GrilleBento` devient `AccueilFamillePage.corpsKey` ; seuils côte à côte recalculés ; lecture identique).
- Créés : `lib/features/accueil_famille/pile_a_faire.dart`, `test/features/accueil_famille/pile_a_faire_test.dart`.
- Libellés : `assets/i18n/{fr,en,ar}.i18n.json`, `tool/libelles_sources.json`, `lib/core/i18n/strings_*.g.dart`.
- Supprimés : aucun (pas de nouvelle page à côté d'une ancienne ; `GrilleBento` n'est plus utilisée par cette page mais
  reste utilisée ailleurs, `lib/core/widgets/grille_bento.dart` n'a pas été modifié).
