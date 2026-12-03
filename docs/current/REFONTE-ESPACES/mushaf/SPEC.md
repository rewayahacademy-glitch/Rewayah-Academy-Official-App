# Le mushaf : spécification proposée (lot D4)

03/12/2026. **Proposition à valider par le directeur avant tout code.** Rien n'est modifié dans l'application.
Maquettes : `maquettes/index.html`. Images : `captures/`. Mots étirés : `DIAGNOSTIC-ENCODAGE.md`.

## 0. Ce qui est faux, bloqué ou non prouvé

- Les maquettes sont du HTML rendu par Chromium, pas l'application Flutter. Le texte, la police et les couleurs sont
  ceux de l'application ; le rendu exact dans Flutter reste à prouver par l'agent qui codera.
- L'écoute (récitation audio) n'est pas maquettée : elle demande une source audio et une licence qui n'existent pas
  dans le dépôt (question 4).
- La feuille « Affichage » du téléphone est décrite (§5), pas maquettée.
- L'habillage de la salle autour de la page (colonne des commandes, visages) reprend les règles en vigueur de
  `lib/CLAUDE.md` ; c'est le lot D3 qui le redessine. Ici, seule la page et ses outils sont proposés.
- Écart à signaler : `ORCHESTRATION-2026-12-03.md` n'était pas dans mon worktree (il est dans le dossier du dépôt principal, absent de la branche d'où part ce lot) ; je l'ai lu là-bas.

## 1. Réponse à chaque point du PDF du directeur

| Demande (PDF du 01/12) | Réponse | Où le voir |
| :-- | :-- | :-- |
| p. 1 : la page doit se détacher de l'arrière-plan | Le papier n'a plus la couleur du fond : blanc sur fond `#F1EFF4` en clair, `#272734` sur `#16161E` en sombre, avec un bord net et une ombre courte | `captures/40-planche-page-avant-apres.png` |
| p. 1 : un cadre plus solide | Cadre fermé sur les quatre côtés, deux filets violets (aujourd'hui : un ornement en haut et en bas seulement), bandes de tête et de pied séparées du texte par un filet | idem, §3 |
| p. 1 : les bornes de juz, hizb et autres ont une place, téléphone compris | Juz et sourate dans la bande de tête ; borne de quart, de hizb, de juz et de sajda dans la marge extérieure, à la hauteur de la ligne ; au téléphone, un petit signe à cheval sur le cadre et le nom du quart au centre de la tête | `10-…`, `01-…`, §4 |
| p. 1 : arrière-plan plus clair, texte plus lisible, « à modérer » | Papier blanc (contraste du texte 19,0:1 au lieu de 16,6:1 en clair ; en sombre il baisse de 16,2:1 à 13,3:1, ce qui reste très au-dessus du seuil de 7:1) ; un essai d'encre renforcée est montré à côté, au directeur de choisir | planche 40, question 1 |
| p. 1 : mots étirés (2:5) | Cause trouvée : page 2 non centrée, et justification par les espaces seulement. Correctif en trois points | `DIAGNOSTIC-ENCODAGE.md`, `00-preuve-etirement.png` |
| p. 1 : compléter les actions d'un mushaf | Marque-pages (plusieurs), reprise, verset choisi et son menu, « Aller à » par sourate, juz, page ou référence, choix de l'affichage | §6 |
| p. 11 : côté élève, pas moins qu'une page par écran | Téléphone et tablette debout : une page entière par écran, qui remplit la hauteur | `01-…`, `10-…` |
| p. 11 : fondu avec l'arrière-plan | Même réponse que la page 1 | |
| p. 11-12 : la table des sourates ouvre un écran complet | « Aller à » est une feuille basse au téléphone (62 % de la hauteur, la page reste visible), un panneau de côté sur ordinateur | `03-…`, `23-…`, §7 |
| p. 12 : hors classe, affichage normal au format standard | Hors salle, la page est seule : ni outils d'annotation, ni état de partage ; proportions de l'édition (15 lignes) | §8 |
| p. 12 : deux pages gardé, combiné avec une page, les deux améliorés | Un choix visible « Une page · Deux pages · Lecture agrandie » ; en une page sur ordinateur, les côtés servent (« Aller à » et « Sur cette page ») | `20-…`, `22-…`, §2 |
| p. 13 : « Lecture agrandie » trop brute | Le texte agrandi vit sur le même papier, avec le cadre, la bande de tête, le cartouche de sourate, des lignes centrées et un réglage de taille en curseur | `07-…`, `13-…`, `24-…` |
| p. 13 : tablette debout trop étroite (paysage rétréci) | Composition propre à la tablette debout : une page qui prend toute la largeur utile (740 sur 820), barre du bas | `10-…`, `11-…` |
| p. 13 : la barre du bas se fond | Barre du bas sur papier blanc avec un filet et une ombre vers le haut | `01-…` |

## 2. Les trois affichages

Un seul contrôle segmenté, toujours visible sur tablette et ordinateur (dans la barre du haut), rangé dans « Affichage »
au téléphone. Il remplace les deux onglets « Page du mushaf / Lecture agrandie » et la bascule automatique invisible
entre une et deux pages.

| Affichage | Ce que c'est | Offert quand |
| :-- | :-- | :-- |
| **Une page** | La page de l'édition, 15 lignes, entière à l'écran | Partout. Par défaut au téléphone et sur tablette debout |
| **Deux pages** | L'ouverture du livre : page impaire à droite, paire à gauche, même corps pour les deux | Quand deux pages entières tiennent en hauteur et en largeur (règle actuelle `tientEnDoublePage`). Par défaut sur tablette couchée et ordinateur |
| **Lecture agrandie** | Le texte de la page en grand, à la suite, qui défile avec l'écran ; taille réglable dans les bornes actuelles (50 à 400 %) | Partout |

Le choix est gardé par personne et par appareil. Une page reçue de la classe s'affiche toujours en page du mushaf.

### Par taille d'écran

| Écran | Une page | Deux pages | Habillage |
| :-- | :-- | :-- | :-- |
| Téléphone (412) | Page sur toute la largeur moins 8 de chaque côté ; l'interligne s'étire pour occuper la hauteur ; marges de papier serrées | Non offert | Barre du haut 56 (retour, sourate, juz et hizb, marque-page) ; barre du bas 64 (Aller à · Page n sur 604 · Affichage · Marque-pages) ; on tourne en glissant |
| Tablette debout (820) | Page de 740 de large, interligne étiré de 30 % au plus | Non offert (deux pages y seraient à la taille d'un téléphone, la moitié de l'écran vide) | Barre du haut 64 avec le choix « Une page · Lecture agrandie » ; barre du bas ; flèches de chaque côté |
| Tablette couchée (1180) | Page au centre, « Aller à » à gauche (320), « Sur cette page » à droite (288) | Les deux pages prennent la hauteur | Barre du haut 64 ; pas de barre du bas ; flèches |
| Ordinateur (1280, 1440) | Comme la tablette couchée : jamais une page seule au milieu d'un écran vide | Idem ; « Aller à » s'ouvre en panneau à gauche et les deux pages restent entières à 1440 | Idem |

Sens des flèches : le livre se lit de droite à gauche. La flèche de **gauche** mène à la page suivante, celle de
droite à la précédente ; touches gauche et droite du clavier de même. Aux deux bouts du livre la flèche disparaît, sa
place reste (règle NAV-FLECHES-1).

## 3. Le papier, le cadre, les marges

- **Papier** : `surfaceRaised` (blanc en clair, `#272734` en sombre) sur `surfaceCanvas`. Aujourd'hui le papier est
  `surfaceCanvas`, la même couleur que le fond : c'est la cause du « fondu ».
- **Bord et ombre** : un filet `borderHairline` et une ombre courte (élévation du jeu existant, à nommer dans
  `app_elevation.dart`). En sombre, le filet suffit presque seul.
- **Cadre** : deux filets `surfacePrimary` fermés (1,5 point et 0,75 point à 55 %), dans la marge du papier. Il
  remplace l'ornement du haut et du bas (`CadreMushaf`). La décision du 11/10/2026 (« plus c'est simple et moins chargé
  mieux c'est ») est respectée : deux traits, aucun motif. Le logo n'entre pas dans la page (interdit de marque).
- **Marges du papier**, en corps du texte : 1,65 de chaque côté sur tablette et ordinateur (la place des bornes),
  0,62 au téléphone ; 0,6 en haut et en bas.
- **Bande de tête** (1,5 corps) : nom de la sourate à droite, juz à gauche, en `inkMuted` ; un filet dessous.
- **Bande de pied** (1,55 corps) : le numéro de page en chiffres arabes, dans une pastille `washAccent`.
- **Encre** : `inkStrong` à 100 %. Les signes de pause restent en `inkAccent`. Essai « encre renforcée » : un contour
  de 1,2 % du corps dans la couleur du texte (`Paint` en `strokeAndFill`), qui épaissit sans changer la police.
- **Verset choisi ou montré** : une bande continue `washWarning` derrière les mots, ligne par ligne (aujourd'hui une
  boîte par mot).

## 4. Les bornes

| Borne | Sur tablette et ordinateur | Au téléphone |
| :-- | :-- | :-- |
| Sourate, juz de la page | Bande de tête | Bande de tête |
| Début d'un quart de hizb (ربع, نصف, ثلاثة أرباع), d'un hizb | Médaillon `washAccent` dans la marge extérieure, à la hauteur de la ligne qui porte le signe ۞ : le mot et le numéro du hizb | Petit signe rond à cheval sur le cadre, à la hauteur de la ligne ; le nom entier (« نصف الحزب ٤٧ ») au centre de la bande de tête, en `inkAccent` |
| Début d'un juz | Médaillon plein `surfacePrimary` : « الجزء » et son numéro | Signe rond plein ; « الجزء » dans la tête |
| Sajda | Médaillon « سجدة » à la hauteur du signe ۩ | Signe rond ۩ |
| Numéro de page | Bande de pied | Bande de pied |

Marge extérieure : à droite pour une page impaire, à gauche pour une page paire, comme dans le livre. Quand un quart
commence avec une sourate (pas de signe dans le texte), la borne se pose sur la première ligne de la sourate. Les
pages 1 et 2 n'ont pas de borne de marge.

Hors de la page, l'application redit la position en français : « Juz 24 · Hizb 47 · Page 467 sur 604 » sous le nom de
la sourate, et la carte « Sur cette page » en une page sur ordinateur.

Donnée : tout est déjà dans la page (`juz;hizb;rub;quarts`, signes U+06DE et U+06E9 dans le texte). Rien à demander
au serveur.

## 5. La barre du haut, la barre du bas, « Affichage »

- **Barre du haut** : retour (vers « Apprendre », onglet Bibliothèque), nom de la sourate (rang titre), position en
  dessous, choix de l'affichage (tablette et ordinateur), marque-page de la page (icône pleine quand il est posé),
  bouton « Aller à » (ordinateur).
- **Barre du bas** (téléphone, tablette debout) : « Aller à », « Page n sur 604 », « Affichage » (téléphone),
  « Marque-pages ». Elle a un fond de papier, un filet et une ombre : elle ne se fond plus.
- **Feuille « Affichage »** (téléphone, non maquettée) : le même contrôle segmenté (Une page · Lecture agrandie), le
  curseur de taille en lecture agrandie, et « À propos de cette édition » (crédits obligatoires de Tanzil et du
  Complexe, aujourd'hui dans « Aller à »).
- La phrase « Pour grossir le texte, passez en lecture agrandie » disparaît : le choix est visible.

## 6. Les actions d'un mushaf : ce qui existe, ce qui manque

| Action | Aujourd'hui | Proposé |
| :-- | :-- | :-- |
| Tourner les pages | Glisser, flèches, clavier | Inchangé |
| Aller à une page, une sourate, un juz, une référence | Feuille « Aller à » pleine hauteur, liste des 114 sourates | Feuille légère à trois onglets : Sourates, Juz (grille de 30), Marque-pages ; champ « Page, sourate, juz ou 2:255 » (§7) |
| Reprendre où l'on s'est arrêté | Position personnelle gardée, languette qui s'efface | Gardée telle quelle : « Reprendre page 281, Al-Isra », s'efface seule, rappelée dans Marque-pages |
| Marque-pages | Un seul (la position) | **Plusieurs**, posés à la main sur une page ou un verset, listés avec la sourate, le juz et la date. Nouveau : demande une table et sa RLS (question 3) |
| Choisir un verset | Rien hors salle | Toucher un verset le surligne et ouvre un petit menu : « Poser un marque-page ici », « Lire ce verset en grand », « Copier la référence 40:4 » |
| Régler la taille | Deux liens « Réduire », « Agrandir » | Curseur A · A en lecture agrandie |
| Chercher un mot dans le texte | Annoncé « pas encore disponible » dans la feuille | Retirer la phrase de la feuille. La recherche dans le texte reste un lot à part (hors D4) |
| Écouter le verset | Rien | **Non proposé dans ce lot.** Utile pour réviser, mais il faut une récitation sous licence et sa place dans le programme (« lecture enregistrée ») : question 4 |
| Garder l'écran allumé pendant la lecture | Non | Oui, sans réglage, tant que le lecteur est au premier plan |
| À propos de cette édition | Dans « Aller à » | Dans « Affichage » (téléphone) et sous la liste de « Aller à » (ordinateur) |

Écartés volontairement (rien ne les demande) : traduction, tafsir, couleurs de tajwid, suivi de lecture complète,
partage sur les réseaux.

## 7. « Aller à » : une feuille légère

- **Téléphone** : feuille basse de 62 % de la hauteur, poignée, voile léger ; le haut de la page reste visible. Elle
  se ferme en glissant vers le bas, par la croix ou en touchant la page.
- **Tablette debout** : feuille basse centrée de 560 de large, à la hauteur de son contenu.
- **Ordinateur et tablette couchée** : panneau de 320 sur le bord de début, de toute la hauteur, sans voile ; la page
  reste entière et lisible à côté. Ouvert d'office en « Une page ».
- **Contenu** : le champ de recherche (numéro de page, nom de sourate, « juz 15 », « 2:255 ») ; trois onglets par
  `SelecteurSection` : Sourates (ouvertes sur la sourate lue, numéro, nom, page, nombre de versets, nom arabe),
  Juz (grille de 30 boutons de 48, sans défilement), Marque-pages.
- Choisir une ligne mène à la page et ferme la feuille (le panneau d'ordinateur reste ouvert).
- **Défilement (décision du 01/11)** : la feuille et le panneau sont leur propre page ; la liste des sourates y est le
  seul contenu qui défile, sans cadre de hauteur fixe à l'intérieur. À faire confirmer par le pilote : c'est le même
  cas que les panneaux de la salle.

## 8. En salle et hors salle

| | Hors salle (l'élève lit, révise) | En salle, enseignant | En salle, élève |
| :-- | :-- | :-- | :-- |
| La page | La même page, le même papier, le même cadre, les mêmes bornes | Idem | Idem |
| Affichage | Une page, Deux pages, Lecture agrandie | Une page ou Deux pages (boutons d'icône près du zoom) ; pas de lecture agrandie : la classe voit la page | Celui de l'enseignant |
| Navigation | Libre ; écrit la position personnelle | Libre ; tourne la page de la classe ; n'écrit jamais la position personnelle d'un élève (invariant J2) | Suit la classe ; pastille « Page de la classe » |
| Annotations | **Aucune** : ni pointeur, ni écriture, ni état de partage | Pointeur, Surligner, Écrire dans la colonne des commandes (règles du 11/11) ; pastille « Présenté à la classe » | Voit les traits et le verset montré |
| Verset | Menu : marque-page, lire en grand, copier la référence | Le même menu, avec en tête « Montrer ce verset à la classe » | Voit la bande du verset montré |
| Bornes, « Aller à » | Barre et feuille du lecteur | Bouton « Aller à » dans la pilule de la page ; il ouvre le panneau, jamais une boîte au milieu (règle du 26/10) | Pas de « Aller à » |
| Téléphone | Barres du lecteur | Barre de six cases en vigueur | Page en pleine hauteur, vignette de l'enseignant en tête, barre micro · caméra · quitter |

Un seul composant de page pour les trois colonnes (`PageMadina15`) : la salle ne redessine rien, elle pose ses
calques (traits, pointeur) par-dessus.

## 9. Pour l'agent qui codera

- Fichiers touchés : `lib/features/tc_mushaf/page_madina_15.dart` (papier, cadre, bandes, bornes, bande de verset,
  correctifs d'étirement), `cadre_ornement.dart` (remplacé par le cadre à deux filets, à supprimer dans la même PR
  s'il n'a plus d'appelant), `mushaf_page.dart` (barres, choix de l'affichage), `navigation_coran_feuille.dart`
  (onglets, grille des juz, panneau d'ordinateur), `vue_verset_agrandi.dart` et `texte_continu_mushaf.dart` (lecture
  agrandie sur papier), `lib/core/tc_coran/layout_madina_15.dart` (page 2 centrée).
- Aucune couleur nouvelle : tout est dans `app_palette.dart`. Une élévation à nommer dans `app_elevation.dart`.
- Aucune page neuve à côté de l'ancienne (invariant du 29/11) : on modifie le lecteur sur place.
- États à tenir pour chaque écran : chargement (`Skeleton` au format de la page, sur papier), contenu, erreur de
  tranche (« Réessayer », seul bouton plein), hors ligne (la page gardée sur l'appareil s'affiche, bandeau
  `OfflineBanner`), police absente (texte Tanzil simple, règle existante).
- Accessibilité : un nœud par verset (existant) ; les bornes de marge sont lues (« Début du hizb 47, moitié ») ;
  flèches et boutons de 48 ; le verset choisi ne se signale pas par la couleur seule (le menu porte son nom).
- Vérifier à 412, 820 debout, 1180 couché, 1280 et 1440, clair et sombre, texte ×1 et ×2 pour l'habillage (la page,
  elle, ne suit pas l'échelle de texte du système : c'est un dessin).
- Mots nouveaux à déclarer dans `tool/libelles_sources.json` et la compétence `mots-rewayah` : « Une page »,
  « Deux pages », « Marque-pages », « Poser un marque-page ici », « Lire ce verset en grand », « Copier la
  référence », « Montrer ce verset à la classe », « Sur cette page », « Page de la classe », « Présenté à la classe »,
  « Affichage ». « Lecture agrandie », « Aller à », « Reprendre » existent déjà.

## 10. Questions au directeur

1. **L'encre** : texte normal sur papier blanc, ou encre renforcée (planche `40-…`, troisième colonne) ?
2. **Les mots étirés** : d'accord pour élargir les mots de 4 % au plus (correctif 3.3) ? Et veut-on, plus tard, les
   polices page par page de l'édition (QCF, celles de Quran.com), qui donnent la page exacte sans aucun trou ?
3. **Marque-pages** : plusieurs marque-pages par élève, d'accord ? (Il faut une table en base.)
4. **Écoute** : veut-on la récitation d'un verset dans le lecteur ? Si oui, quelle récitation, avec quel droit ?
5. **Tablette debout** : une page seule suffit-elle, ou faut-il aussi offrir deux pages (à la taille d'un téléphone
   chacune) ?
6. **Le cadre** : deux filets simples, ou un cadre plus orné (motif aux angles) ?
