# UX_REVIEW_TABLETTE-ORDINATEUR-3 : Messages, une conversation lisible sur une tablette tenue debout et un petit téléphone couché (24/12/2026)

- **Ordre** : directeur, 24/12/2026, « pour chaque appareil, les éléments doivent être dessinés pour cet appareil, pas
  adaptés… surtout pour les tablettes ». Pilote, le même jour : le petit téléphone couché est un défaut, à corriger ici par
  une surface à la fois ; le téléphone debout reste identique.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `lib/CLAUDE.md` (composants partagés, écrans adaptatifs) ;
  `DECISION-LISTES-2026-10-23.md` (filtres sur une rangée, le reste sous « Plus ») ;
  `DECISION-ANTI-GENERIQUE-2026-12-03.md` §3 ; `MESSAGERIE-MATRICE.md`.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot3/LIRE.md`.
- **Page** : Messages, pour la famille, l'enseignant et la direction. La règle est dans le composant partagé : la Communauté
  des enseignants et la file de modération la prennent aussi quand le texte est agrandi (vu en images à 768, 820 et 834 ;
  aucune des deux n'est ouverte en production aujourd'hui).

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

Mesuré sur `main` (`35dafb091`), avec des conversations inventées, pour les trois rôles :

| Largeur de l'écran | Liste | Conversation | Ce que l'on voit |
| :-- | :-- | :-- | :-- |
| 744 | 360 | 232 | des mots coupés, « Écrire un message » absent |
| 768 | 360 | 256 | « Pièce indisponible » une lettre par ligne ; les phrases d'une pièce coupées dans les mots ; « Écrire un message » absent |
| 820 | 360 | 308 | « Pièce indis/ponible » |
| 768, texte agrandi de 30 % | 360 | 256 | la même chose, en pire : « Ce fi/chie/r n'e/st plus disp/onib/le » |
| 740 × 360, téléphone couché | 360 | 228 | « y / er / . » : une ou deux lettres par ligne, « Écrire un message » absent |

- Statut : `présent dans le code`, `testé localement`. Ni `testé sur staging`, ni `déployé`. Aucune vraie tablette.
- Le lot ne touche ni une permission, ni un état du serveur, ni un texte : aucune migration, aucun mot nouveau.
- Personne ne l'avait vu parce que `MESSAGERIE-MATRICE.md` ne regardait que 390 et 1440. Elle a maintenant une colonne
  « 768 ».

## La cause

La liste des conversations avait une largeur fixe, 360, décidée pour l'ordinateur (BULLES-MESSAGERIE, 16/11/2026). Une
tablette debout donne 616 à 706 points à la page, une fois la barre de navigation et les marges posées : la conversation
recevait ce qui restait, moins qu'un téléphone.

## Les propositions, confrontées aux règles

Sources lues en ligne le 24/12/2026 : Apple, [Split views](https://developer.apple.com/design/human-interface-guidelines/split-views) ;
Android, [Canonical layouts, list-detail](https://developer.android.com/develop/ui/compose/layouts/adaptive/canonical-layouts) ;
WCAG 2.2, [1.4.4 Resize Text](https://www.w3.org/WAI/WCAG22/Understanding/resize-text.html). GOV.UK exclu.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| La liste se resserre : 45 % de la place au plus, et 320 points au moins pour la conversation | Directeur, 24/12 ; Apple : deux colonnes demandent de la place, sinon le contenu passe à la ligne ou se coupe, « making it less legible and harder to interact with » ; « Account for narrow, compact, and intermediate window widths » | Conforme | `largeurListeVoulue`, bornée par `partListeMax` et `largeurContenuMin`. Les deux bornes servent : 45 % seul coupait « indisponible » à 744 ; 320 seul laissait la liste plus large que la conversation à 820 | Le dossier maître du 14/10 (§9.5) propose une colonne de 300 à 340 à 768 : ici 288, et 272 à 744. C'est la seule règle écrite sur deux colonnes de tablette ; elle visait « Dossiers à valider », passé depuis à une colonne (`DECISION-LISTES` §10 quinquies) |
| La liste et la conversation restent ensemble sur une tablette debout | « rien ne se déplace sans ordre » ; dossier maître §9.5 (la file et son détail, ensemble, à 768) ; Apple : « Prefer using a split view in a regular — not a compact — environment » | Conforme | Aucun déplacement | **Android dit autre chose** : sous 840, « either the list or the detail ». Gardé à deux colonnes : la direction et l'enseignant passent d'une conversation à l'autre sans quitter la liste, comme aujourd'hui |
| Texte agrandi : une surface à la fois | Dossier maître §9.5 : « si largeur insuffisante après agrandissement du texte, repasser en navigation liste -> détail ; ne jamais maintenir deux colonnes écrasées » ; WCAG 1.4.4 : le texte s'agrandit « without loss of content or functionality » | Conforme | `colonnesDe` divise la place par l'agrandissement ; sous 600, une colonne. La flèche existante rend la liste, un message commencé reste | Seulement là où deux colonnes tiennent sans une troisième ; une tablette couchée et un ordinateur au texte doublé gardent leurs deux colonnes (voir plus bas) |
| Téléphone couché : la liste garde ses 360 points si la conversation en a 320 au texte de l'usager, sinon une surface à la fois | Pilote, 24/12 ; Android : sous 840, « either the list or the detail » ; un écran de 360 à 430 de haut n'a pas la place de deux colonnes resserrées | Conforme | Dans `colonnesDe`, pour un paysage de moins de 512 de haut. Fenêtre de moins de 832 de large, une surface ; au-delà, comme aujourd'hui. **C'est la fenêtre qui compte, pas l'écran** (voir « Le téléphone ») | Passer d'une conversation à l'autre demande un appui de plus sur ces téléphones, déclaré au tableau « Ce qui bouge » n° 5 |
| « Nouveaux », puis « Non lus », passent sous « Plus » | `DECISION-LISTES` ; `RangeeFiltres` : ce qui ne tient pas est rangé, « Plus » compte ce qui est choisi | Conforme | Aucune : c'est la règle de la rangée | **Un appui de plus** pour « Non lus » à 744 et 768 (en arabe, sur toutes les tablettes debout), déclaré au tableau « Ce qui bouge » n° 2 |
| La règle est dans le composant partagé | Consigne du chantier : « tout dans lib/core une fois plutôt que page par page » | Conforme | Messages, Communauté et modération demandent leurs colonnes au même endroit | Aucun. Le débordement de la Communauté, téléphone couché et texte doublé (76 points à 740, 36 à 844 sur `main`), disparaît |

## Ce que chaque largeur reçoit

| Écran | Liste, conversation : avant | après |
| :-- | :-- | :-- |
| 390, téléphone debout | une surface à la fois | identique |
| 740 × 360 et 812 × 375, téléphone couché | 360, 228 et 360, 300 | une surface à la fois |
| fenêtre de 844 × 390 et plus, téléphone couché | 360, 332 et plus | identique au texte normal ; au texte agrandi, une surface à la fois dès que la conversation a moins de 320 points fois l'agrandissement |
| 744 | 360, 232 | 272, 320 |
| 768 | 360, 256 | 288, 328 |
| 810 | 360, 298 | 307, 351 |
| 820 | 360, 308 | 311, 357 |
| 834 | 360, 322 | 318, 364 |
| 1024, 1280, 1440 | 360 | identique |

Le texte agrandi donne une surface à la fois au-delà de 7 % à 768, de 15 % à 820 et de 18 % à 834.

## Vu, laissé tel quel, avec la raison

| Où | Ce qui reste | Pourquoi |
| :-- | :-- | :-- |
| Téléphone couché, 740 × 360 | environ 130 points de haut pour les messages, entre le nom de la personne et la case où l'on écrit | comme aujourd'hui ; la page plein écran du téléphone debout ne sert pas couché |
| Tablette couchée et ordinateur, texte doublé | deux colonnes, des noms coupés dans la liste (« Fatima, … ») | la conversation reste lisible ; à reprendre dans le lot de la barre de défilement (pilote, 24/12) |
| Direction, 1024 | le choix « Annonces, Messages » de la tête est étiré, alors qu'il est à sa taille à 1280 | la tête des communications est hors de ce lot |
| Bulle d'un message | elle prend les trois quarts de la conversation, comme sur ordinateur | règle des bulles du 16/11 |

## Le téléphone

- 186 images avant et après, pour les trois rôles, en français. **Debout (390), au texte normal et agrandi : identiques à
  l'octet.** Couché, 844 × 390 au texte normal aussi ; 740 × 360, et 844 × 390 au texte agrandi, passent à une surface à la
  fois. Identiques à 640, 1024, 1280 et 1440. À 744, 768, 810, 820 et 834, c'est la tablette debout qui change.
- Debout, dans les autres langues, c'est la règle elle-même qui le garantit : un téléphone debout n'a jamais deux colonnes.
- **Corrigé le 25/12/2026 (relecture du lot)** : les largeurs ci-dessus sont celles de la fenêtre, pas de l'écran. Au
  démarrage, le moteur de Flutter remplace la balise `viewport` de `web/index.html` par la sienne, sans `viewport-fit=cover` :
  Safari garde alors une bande de chaque côté de l'encoche. Un iPhone de 844 donnerait environ 750 à l'application, un de 932
  environ 814 : une surface à la fois, tous les deux. La phrase « la plupart des iPhone récents ne changent pas », qui était
  dans la page du directeur, était donc probablement fausse. Déduit du code du moteur, **non vérifié sur un vrai iPhone**.
- Quand il n'y a qu'une surface, la recherche s'ouvre en plein écran : « Rechercher une conversation » est une ligne, la
  toucher ouvre le champ et les résultats sur toute la page, sa flèche la referme. C'est la règle du téléphone debout.

## Ce qui garde ces règles

- `test/features/com_messages/messages_tablette_test.dart` : les trois rôles à 744, 768, 820 et 834, en français, en arabe et
  en anglais (la conversation plus large que la liste, 320 points au moins, aucun mot coupé, « Écrire un message » entier) ;
  le texte agrandi, Communauté et modération comprises ; le petit téléphone couché ; et ce qui ne bouge pas (téléphone
  debout, 844 × 390, 1024, 1280, 1440). Sur le code de `main`, 62 cas échouent et les 15 qui ne doivent pas bouger passent.
- `test/core/communications/espace_travail_adaptatif_test.dart` : la règle des colonnes et de la largeur, seule.
- `test/tool/verifier_conversations_test.dart` : chaque écran de conversation dit ce qu'il fait sur une tablette debout
  (13 vérifications par ligne au lieu de 12).
- **Manque** : le garde-fou permanent (`test/web_bureau/garde_bureau_test.dart`) ne regarde que 1440, pour toutes les autres
  pages.
