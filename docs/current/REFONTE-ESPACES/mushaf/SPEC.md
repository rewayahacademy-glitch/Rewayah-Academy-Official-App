# Le mushaf : spécification proposée (lot D4)

03/12/2026, reprise le soir même. **Proposition à valider par le directeur avant tout code.** Rien n'est modifié dans
l'application. Maquettes : `maquettes/index.html`. Images : `captures/`. Mots étirés : `DIAGNOSTIC-ENCODAGE.md`.

## 0. Ce qui est faux, bloqué ou non prouvé

- **La première version de ces maquettes déplaçait des éléments que le directeur n'avait pas cités** (barre du bas
  inventée au téléphone, bouton de retour, choix de l'affichage mis au centre, « Aller à » en panneau de côté, carte
  « Sur cette page », rangée du haut en salle). Consigne du directeur du 03/12 à 21 h 25 : « son emplacement actuel
  est bon ; ce sont les détails que j'ai cités qui grincent ». Tout a été remis à sa place actuelle ; le §1 liste ce
  qui bouge encore, avec la phrase qui l'autorise.
- Les maquettes sont du HTML rendu par Chromium, pas l'application Flutter. Les emplacements « actuels » sont relevés
  dans le code (`mushaf_page.dart`) et sur les captures du PDF, pas mesurés dans l'application lancée.
- En salle, seule la page est proposée. L'habillage autour (colonne, visages, pilule de l'élève) est un schéma tiré des
  règles écrites de `lib/CLAUDE.md`, pas un relevé de l'écran : il ne propose rien.
- Les marque-pages multiples et le menu d'un verset sont des ajouts que je propose au titre de « à toi de voir ce qui
  manque encore » : le directeur ne les a pas nommés, il peut les refuser sans toucher au reste.

## 1. Ce qui bouge par rapport à l'application actuelle

Une ligne sans phrase du directeur n'existe pas. Tout ce qui n'est pas dans ce tableau reste où il est.

| Élément | Avant → après | Phrase du directeur (PDF du 01/12) |
| :-- | :-- | :-- |
| Papier de la page | Même couleur que le fond → papier blanc (`surfaceRaised`) sur le fond de l'application, bord net. Aucune ombre | p. 1 : « il faut que la page du coran se détache un peu de l'arrière plan » ; « adopter un arrière plan plus claire pour la page du coran » ; p. 11 : « il est fondu avec l'arrière plan » |
| Cadre de la page | Un ornement en haut et un en bas → un cadre fermé sur les quatre côtés, deux filets, avec l'ornement de la marque de l'application conservé en haut et en bas | p. 1 : « ajoute aussi un cadre plus solide » |
| Bornes de juz, de hizb, de quart, de sajda | Seulement le juz et le quart en petit dans la tête de page → le signe ۞ reste dans la ligne ; l'indication écrite va dans la marge extérieure, hors du cadre, à la hauteur de la ligne, sans fond ni médaillon ; au téléphone le signe reste dans la ligne et le nom du quart est dans la tête de page | p. 1 : « il faut que les bornes de juz/hizb et autres aient une place (n'oublie pas la version mobile "plus délicat") » ; 03/12, capture 20 annotée : « C'est mal fait pour la borne » ; « ne supprime pas non plus tout le branding de marque, l'arche, le logo quand c'est nécessaire » |
| Encre du texte | Inchangée par défaut (le papier plus clair suffit à monter le contraste) ; un essai d'encre renforcée est montré à côté, au choix du directeur | p. 1 : « rendre le texte plus lisible en ajoutant plus d'opacité, ou couleur plus sombre "à modérer" et proposer une maquette avant » |
| Lignes de la page 2 et lignes trop vides | Mots écartelés → lignes centrées, mots élargis de 4 % au plus | p. 1 : « corriger les quelques erreurs d'encodages qui persistent et force les mots parfois à s'étirer comme le verset 5 de la 2ème sourate » |
| Choix du rendu (même place : début de la rangée sous le titre ; au téléphone, replié sous la même icône) | « Page du mushaf · Lecture agrandie », deux pages automatiques → « Une page · Deux pages · Lecture agrandie » ; « Deux pages » n'est offert que là où deux pages tiennent | p. 12 : « l'affichage à deux page doit resté, mais à combiner avec celui d'une page par écran et améliorer les deux » |
| Page au téléphone | Une page par écran, comme aujourd'hui (non relevé dans l'application lancée) ; la page occupe toute la hauteur, interligne étiré | p. 11 : « coran côté élève, pas moins d'afficher page par page » |
| Page sur tablette debout | La composition du paysage, rétrécie → une page qui prend la largeur utile (740 sur 820) | p. 13 : « sur tablette mode "vertical" est trop nul, c'est narrow, c'est le mode paysage ou web qu'on rétrécie en mode vertical » |
| Lecture agrandie (même en-tête, même réglage de taille à la même place) | Texte nu sur le fond → même papier, même cadre, tête de page, cartouche de sourate, lignes centrées | p. 13 : « lecture agrandie est trop brute avec un style primitif » |
| « Aller à » (même bouton, même forme : feuille du bas sous 840, boîte au-delà) | Prend tout l'écran → feuille de 62 % de la hauteur au téléphone, boîte de 560 à la hauteur de son contenu sur ordinateur ; la page reste visible derrière | p. 11-12 : « la table des sourates qui affiche un autre écran complet sur lu mushaf alors que pas besoin » |
| Contenu de « Aller à » | Une liste des 114 sourates depuis la première → trois onglets (Sourates, ouvertes sur la sourate lue ; Juz, grille de 30 ; Marque-pages) ; la phrase « La recherche dans le texte n'est pas encore disponible » retirée ; « À propos de cette édition » reste à sa place | p. 11 : « ses fonctionnalités sont nulles, comme celle pour afficher la table des sourates » ; p. 1 : « compléter les actions nécessaires d'un moushaf (à toi de voir ce qui manque encore » |
| Marque-pages (même icône, même place dans l'en-tête) | L'icône n'apparaît que pour rappeler la reprise → elle est toujours là : toucher pose ou retire un marque-page sur la page ; la liste est dans « Aller à » | p. 1 : « compléter les actions nécessaires d'un moushaf (à toi de voir ce qui manque encore » |
| Verset touché, hors salle | Rien → le verset se surligne et un petit menu s'ouvre près de lui (poser un marque-page, lire en grand, copier la référence) | Même phrase, p. 1 |
| Hors salle | Rien à retirer dans le lecteur : il n'a déjà ni annotation ni partage. Règle écrite pour qu'ils n'y entrent jamais | p. 12 : « pour une utilisation hors classe chaque support peut avoir un affichage normal qui respecte le format, style et tail standard car pas besoin d'être partagé, ni anoté surtout le coran » |

Ne bouge pas : le nom de la sourate et la ligne « Page n sur 604 . Juz n » en haut au début ; le choix du rendu au
début de la rangée ; l'icône de marque-page, le réglage de taille (« Réduire le texte · 100 % · Agrandir le texte »)
et le bouton du menu au bord de fin ; au téléphone, la ligne unique (nom, marque-page, menu, réglages) ; les flèches de
chaque côté de la page, la page suivante à gauche ; le glisser au téléphone ; la languette de reprise en haut au bord
de début ; en salle, la colonne de l'enseignant et les trois boutons ronds (ranger, focus, zoom) dans la marge de la
page.

« Le bottom nav doit avoir un peu d'ombre » (p. 13) vise la barre de navigation de l'application (`NavShell`), pas le
lecteur, qui n'a pas de barre du bas : je ne l'ai pas dessinée, elle revient au lot qui tient cette barre.

## 2. Les trois affichages

Le contrôle existant (`SelecteurSection`, même place) passe de deux à trois choix.

| Affichage | Ce que c'est | Offert quand |
| :-- | :-- | :-- |
| **Une page** | La page de l'édition, 15 lignes, entière à l'écran | Partout. Par défaut au téléphone et sur tablette debout |
| **Deux pages** | L'ouverture du livre : page impaire à droite, paire à gauche, même corps pour les deux | Quand deux pages entières tiennent (règle actuelle `tientEnDoublePage`). Par défaut là où elles tiennent, comme aujourd'hui |
| **Lecture agrandie** | Le texte de la page en grand, à la suite, qui défile avec l'écran ; taille réglable dans les bornes actuelles (50 à 400 %) | Partout |

Le choix est gardé par personne et par appareil. Une page reçue de la classe s'affiche toujours en page du mushaf.

| Écran | Une page | Deux pages |
| :-- | :-- | :-- |
| Téléphone (412) | Page sur toute la largeur moins 8 de chaque côté ; l'interligne s'étire pour occuper la hauteur ; marges de papier serrées | Non offert |
| Tablette debout (820) | Page de 740 de large, interligne étiré de 30 % au plus | Non offert : deux pages y seraient à la taille d'un téléphone (question 5) |
| Tablette couchée (1180), ordinateur (1280, 1440) | La page au centre, à sa taille, entre les deux flèches | Les deux pages prennent la hauteur |

## 3. Le papier, le cadre, les marges

- **Papier** : `surfaceRaised` (blanc en clair, `#272734` en sombre) sur `surfaceCanvas`. Aujourd'hui le papier est
  `surfaceCanvas`, la même couleur que le fond : c'est la cause du « fondu ».
- **Bord** : un filet net autour du papier. **Aucune ombre** : la page est posée, elle ne flotte pas.
- **Cadre** : deux filets `surfacePrimary` fermés sur les quatre côtés (1,5 point et 0,75 point à 55 %), dans la marge
  du papier. Il garde l'ornement de la marque de l'application (`CadreMushaf` : un plein entre deux contours, au milieu du cadre en
  haut et en bas) et celui du cartouche des sourates (`FiletsCartoucheMushaf`), tels qu'ils sont dessinés aujourd'hui
  (03/12 : « ne supprime pas non plus tout le branding de marque, l'arche »). Seuls les filets latéraux sont ajoutés.
  Le logo lui-même n'entre jamais sur une page du Coran.
- **Marges du papier**, en corps du texte : 2,0 de chaque côté sur tablette et ordinateur (la place des bornes, hors du cadre),
  0,62 au téléphone ; 0,6 en haut et en bas.
- **Tête de page** (1,5 corps) : nom de la sourate à droite, juz à gauche, en `inkMuted`, comme aujourd'hui ; un filet
  la sépare du texte d'un bord du cadre à l'autre.
- **Pied de page** (1,55 corps) : le numéro de page en chiffres arabes, dans une pastille `washAccent`.
- **Encre** : `inkStrong` à 100 %. Les signes de pause restent en `inkAccent`. Essai « encre renforcée » : un contour
  de 1,2 % du corps dans la couleur du texte, qui épaissit sans changer la police.
- **Verset choisi ou montré** : une bande continue `washWarning` derrière les mots, ligne par ligne.

## 4. Les bornes

| Borne | Sur tablette et ordinateur | Au téléphone |
| :-- | :-- | :-- |
| Sourate, juz de la page | Tête de page | Tête de page |
| Début d'un quart de hizb (ربع الحزب, نصف الحزب, ثلاثة أرباع الحزب), d'un hizb (الحزب) | Le signe ۞ reste dans la ligne, à l'endroit où commence le quart. L'indication écrite et le numéro du hizb sont dans la marge extérieure, hors du cadre, à la hauteur de la ligne du signe : petit texte `surfacePrimary`, sans fond, sans trait | Le signe ۞ reste dans la ligne ; le nom entier (« نصف الحزب ٤٧ ») est au centre de la tête de page, à côté du juz, en `inkAccent`. Rien sur le cadre |
| Début d'un juz | « الجزء » et son numéro, même place, un peu plus grand | Le nom du hizb dans la tête ; le juz y est déjà |
| Sajda | « سجدة » dans la marge, à la hauteur du signe ۩ | Le signe ۩ reste dans la ligne |
| Numéro de page | Pied de page | Pied de page |

**La règle de la borne (03/12, après « C'est mal fait pour la borne »).** Elle suit l'usage du Mushaf de Médine
(Complexe du roi Fahd) : le signe ۞ est dans le texte, à l'endroit exact où commence le quart, la moitié ou le hizb ;
la mention (« ربع الحزب », « نصف الحزب », « ثلاثة أرباع الحزب », « الحزب n ») est écrite dans la marge extérieure,
en face de la ligne du signe, entièrement hors du cadre. Elle ne touche ni le cadre ni le texte. L'ancien médaillon à
cheval sur le cadre est supprimé. Marge extérieure : à droite pour une page impaire, à gauche pour une page paire ;
en une seule page, le bord de fin de la ligne (à gauche en arabe). Au téléphone la marge (0,62 corps) est trop étroite :
le signe reste dans la ligne et la mention va dans la tête de page. **Non vérifié sur un exemplaire imprimé** : cette
règle vient de ma connaissance de l'usage, pas d'un Mushaf de Médine ouvert devant moi ; le directeur, qui en a un,
tranche. Autre limite : le texte de ces maquettes ne porte le signe ۞ que sur deux des quinze pages ; quand le signe
manque (la page 467, par exemple), la mention est posée sur la première ligne de texte après le cadre de la sourate,
ce qui est une position choisie, pas celle de l'édition. Aucun signe n'est inventé dans la ligne.

Quand un quart commence avec une sourate (pas de signe dans le texte), la borne se pose sur la première ligne de
texte après la sourate. Les pages 1 et 2 n'ont pas de borne de marge.

Donnée : tout est déjà dans la page (`juz;hizb;rub;quarts`, signes U+06DE et U+06E9 dans le texte). Rien à demander
au serveur.

## 5. L'en-tête : inchangé, sauf le troisième choix

- **Tablette et ordinateur** (`_Entete`) : nom de la sourate ; « Page n sur 604 . Juz n » ; puis la rangée : choix du
  rendu au début ; icône de marque-page, réglage de taille en lecture agrandie, bouton du menu « Aller à » à la fin.
- **Téléphone** (`_EnteteCompact`) : une ligne : nom de la sourate, puis (en lecture agrandie) réduire et agrandir,
  marque-page, menu « Aller à », réglages. L'icône des réglages déplie le choix du rendu, comme aujourd'hui.
- Pas de barre du bas, pas de bouton de retour ajouté, pas de panneau de côté.

## 6. Les actions d'un mushaf : ce qui existe, ce qui manque

| Action | Aujourd'hui | Proposé |
| :-- | :-- | :-- |
| Tourner les pages | Glisser, flèches, clavier | Inchangé |
| Aller à une page, une sourate, un juz, une référence | « Aller à » sur tout l'écran, liste des 114 sourates | « Aller à » léger, trois onglets (§7) |
| Reprendre où l'on s'est arrêté | Position gardée, languette qui s'efface, icône qui la rappelle | Inchangé ; la reprise est aussi la première ligne de l'onglet Marque-pages |
| Marque-pages | Un seul (la position) | **Plusieurs**, posés à la main sur une page ou un verset. Demande une table et sa RLS (question 3) |
| Choisir un verset | Rien hors salle | Toucher un verset le surligne et ouvre un petit menu : « Poser un marque-page ici », « Lire ce verset en grand », « Copier la référence 40:4 » |
| Régler la taille | « Réduire le texte », « Agrandir le texte » | Inchangé |
| Chercher un mot dans le texte | Annoncé « pas encore disponible » dans la feuille | Phrase retirée. La recherche dans le texte reste un lot à part |
| Écouter le verset | Rien | **Non proposé dans ce lot** : il faut une récitation sous licence (question 4) |
| Garder l'écran allumé pendant la lecture | Non | Oui, sans réglage, tant que le lecteur est au premier plan |
| À propos de cette édition | Dans « Aller à » | Inchangé |

Écartés (rien ne les demande) : traduction, tafsir, couleurs de tajwid, suivi de lecture complète, partage.

## 7. « Aller à » : la même feuille, plus légère

- **Téléphone** : la feuille du bas, à 62 % de la hauteur ; le haut de la page reste visible.
- **Tablette debout** : la feuille du bas bornée à 560, à la hauteur de son contenu (forme actuelle).
- **840 et plus** : la boîte de 560 (forme actuelle d'`AppBottomSheet`), à la hauteur de son contenu, 76 % de l'écran
  au plus. Elle ne devient pas un panneau de côté.
- **Contenu** : le champ (numéro de page, nom de sourate, « juz 15 », « 2:255 ») ; « À propos de cette édition » ;
  trois onglets par `SelecteurSection` : Sourates (ouvertes sur la sourate lue ; numéro, nom, page, nombre de versets,
  nom arabe), Juz (grille de 30 boutons de 48), Marque-pages.
- Dans la liste : un numéro nu, sans pastille ; la sourate lue se lit par le fond doux de toute la ligne et son nom en
  gras. Aucune barre de couleur sur un côté.
- Choisir une ligne mène à la page et ferme la feuille.
- **Défilement (décision du 01/11)** : la feuille est sa propre page ; la liste y est le seul contenu qui défile.

## 8. En salle et hors salle

| | Hors salle | En salle, enseignant | En salle, élève |
| :-- | :-- | :-- | :-- |
| La page | La même page, le même papier, le même cadre, les mêmes bornes | Idem | Idem |
| Habillage | L'en-tête du lecteur (§5) | **Inchangé** : colonne des commandes, boutons ronds dans la marge de la page, flèches | **Inchangé** |
| Annotations, partage | Aucun | Inchangés | Inchangés |

Un seul composant de page pour les trois colonnes (`PageMadina15`) : la salle ne redessine rien.

## 9. Pour l'agent qui codera

- Fichiers touchés : `lib/features/tc_mushaf/page_madina_15.dart` (papier, cadre, tête et pied, bornes, bande de
  verset, correctifs d'étirement), `cadre_ornement.dart` (remplacé par le cadre à deux filets, supprimé dans la même
  PR s'il n'a plus d'appelant), `mushaf_page.dart` (troisième choix du rendu, icône de marque-page),
  `navigation_coran_feuille.dart` (onglets, grille des juz, hauteur), `vue_verset_agrandi.dart` et
  `texte_continu_mushaf.dart` (lecture agrandie sur papier), `lib/core/tc_coran/layout_madina_15.dart` (page 2).
- Aucun élément ne change de place : on ne touche ni à `_Entete`, ni à `_EnteteCompact`, ni aux flèches, au-delà du
  troisième choix et de l'icône de marque-page.
- Aucune couleur nouvelle : tout est dans `app_palette.dart`. Aucune ombre nouvelle.
- **Interdits du 03/12** : pas de bordure ni de barre de couleur sur un seul côté d'un élément, pas d'icône dans un
  carré teinté répétée sur chaque ligne, pas de dégradé, pas de lueur ni de flou, pas d'ombre sur ce qui ne flotte
  pas, pas de petites capitales espacées, pas de puce saturée à texte blanc.
- États à tenir : chargement (`Skeleton` au format de la page, sur papier), contenu, erreur de tranche (« Réessayer »,
  seul bouton plein), hors ligne (la page gardée s'affiche, `OfflineBanner`), police absente (règle existante).
- Accessibilité : un nœud par verset (existant) ; les bornes de marge sont lues (« Début du hizb 47, moitié ») ; le
  verset choisi ne se signale pas par la couleur seule (le menu porte son nom).
- Vérifier à 412, 820 debout, 1180 couché, 1280 et 1440, clair et sombre.
- Mots nouveaux à déclarer (`tool/libelles_sources.json`, compétence `mots-rewayah`) : « Une page », « Deux pages »,
  « Marque-pages », « Poser un marque-page ici », « Lire ce verset en grand », « Copier la référence ».

## 10. Questions au directeur

1. **L'encre** : texte normal sur papier blanc, ou encre renforcée (planche `40-…`, troisième colonne) ?
2. **Les mots étirés** : d'accord pour élargir les mots de 4 % au plus (correctif 3.3) ? Et veut-on, plus tard, les
   polices page par page de l'édition (QCF, celles de Quran.com), qui donnent la page exacte sans aucun trou ?
3. **Marque-pages et menu du verset** : ces deux ajouts sont de moi (« à toi de voir ce qui manque »). D'accord pour
   plusieurs marque-pages par élève (il faut une table en base) et pour le menu du verset ?
4. **Écoute** : veut-on la récitation d'un verset dans le lecteur ? Si oui, quelle récitation, avec quel droit ?
5. **Tablette debout** : une page seule suffit-elle, ou faut-il aussi offrir deux pages ?
6. **Le cadre** : deux filets simples, ou un cadre plus orné ?
