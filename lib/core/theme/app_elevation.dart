import 'package:flutter/widgets.dart';

import 'app_color_pair.dart';
import 'app_palette.dart';

/// Les quatre niveaux d'elevation, pas un de plus.
///
/// Source : `docs/archive/2026-09-pre-remise-a-plat/produit/design-tokens.md` section 9.
/// **C'est le seul fichier du depot autorise a construire une [BoxShadow]** :
/// `tool/verifier_jetons.dart` echoue si une ombre est composee ailleurs.
///
/// L'absence totale d'elevation etait l'un des deux defauts qui dataient le
/// plus le premier rendu, avec l'absence de crenage
/// (`docs/archive/2026-09-pre-remise-a-plat/design/01-systeme-visuel.md` section 1).
///
/// Deux regles d'emploi, et elles se tiennent :
///
/// - **une carte n'est jamais posee sur une carte.** Deux plans suffisent a
///   tout le produit ; un troisieme signifie que la hierarchie de l'ecran est
///   fausse ;
/// - **une surface elevee porte un filet ET une ombre**, jamais l'un des deux
///   seul. Le filet tient sur un ecran mal calibre et en contraste eleve,
///   l'ombre donne la profondeur. Voir [avecFilet].
///
/// Les trois niveaux non nuls prennent la couleur d'ombre **de la palette
/// courante** (lot T3, mode sombre) plutot qu'une couleur figee : avant ce
/// lot, ils tiraient silencieusement `AppPalette.claire().ombre`, donc un
/// theme sombre aurait porte l'ombre du theme clair sans que rien ne le
/// signale. `AppPalette.claire().ombre` et `AppPalette.sombre().ombre`
/// valent aujourd'hui la meme teinte (voir la doc de `AppPalette.sombre`),
/// mais le mecanisme ne le suppose plus : il le demande a l'appelant.
abstract final class AppElevation {
  /// Ce qui est pose a plat : sections, separateurs.
  static const List<BoxShadow> niveau0 = <BoxShadow>[];

  /// Cartes, tuiles, lignes cliquables. **Le defaut.**
  ///
  /// Opacites remontees au lot T2 (0.05 -> 0.10/0.09) : a 5%, une carte ne se
  /// detachait pas du fond sur un ecran en plein jour, cause n3 mesuree du
  /// rejet du rendu deploye le 11 septembre 2026.
  static List<BoxShadow> niveau1(AppShadowColor ombre) => <BoxShadow>[
    ombre.asBoxShadow(y: 2, flou: 8, opacite: 0.04),
    ombre.asBoxShadow(y: 8, flou: 24, opacite: 0.06, etalement: -4),
  ];

  /// Ce qui flotte au dessus du contenu : menu, popover, barre collee, carte
  /// pressee. Opacites remontees au lot T2 (0.05/0.08 -> 0.08/0.14).
  static List<BoxShadow> niveau2(AppShadowColor ombre) => <BoxShadow>[
    ombre.asBoxShadow(y: 4, flou: 12, opacite: 0.08),
    ombre.asBoxShadow(y: 16, flou: 40, opacite: 0.10, etalement: -8),
  ];

  /// La barre du bas des espaces (pilule, cercle Compte et leur cou de
  /// matiere) : elle flotte au-dessus de la page qui defile dessous.
  ///
  /// C7-BUGS 5 (directeur, 01/12/2026 : « le bottom nav doit avoir un peu
  /// d'ombre pour le detacher de l'arriere-plan, actuellement il se fond ») :
  /// avec [niveau1] (4 et 6 %), la pilule claire se perdait sur le fond creme.
  /// Un contour serre tout autour (elle se lit aussi sur ses bords hauts), et
  /// une ombre portee plus franche dessous.
  static List<BoxShadow> barreBasse(AppShadowColor ombre) => <BoxShadow>[
    ombre.asBoxShadow(y: 0, flou: 4, opacite: 0.10),
    ombre.asBoxShadow(y: 6, flou: 20, opacite: 0.16, etalement: -2),
  ];

  /// Ce qui recouvre : feuille de bas d'ecran, boite de dialogue. Opacite
  /// remontee au lot T2 (0.14 -> 0.22).
  static List<BoxShadow> niveau3(AppShadowColor ombre) => <BoxShadow>[
    ombre.asBoxShadow(y: 12, flou: 32, opacite: 0.22),
  ];

  /// Dialogues and menus use a dark raised surface rather than an artificial
  /// shadow in dark mode.
  static List<BoxShadow> dialogue(AppPalette palette) =>
      palette.estSombre ? niveau0 : niveau2(palette.ombreDialogue);

  /// La decoration complete d'une surface elevee : fond, arrondi, filet et
  /// ombre en une fois.
  ///
  /// Passer par ici plutot que de composer une [BoxDecoration] a la main :
  /// c'est ce qui rend impossible la surface qui porte une ombre sans filet,
  /// invisible en contraste eleve, ou un filet sans ombre, plat.
  ///
  /// [ombre] est toujours requis, meme quand [ombres] est fourni explicitement
  /// : c'est ce qui garantit que le niveau par defaut (calcule ici si
  /// [ombres] est omis) ne peut jamais retomber sur une couleur figee.
  static BoxDecoration avecFilet({
    required AppColorPair surface,
    required AppInkColor filet,
    required AppShadowColor ombre,
    required BorderRadius arrondi,
    List<BoxShadow>? ombres,
  }) {
    return BoxDecoration(
      color: surface.background,
      borderRadius: arrondi,
      border: Border.fromBorderSide(filet.asBorderSide()),
      boxShadow: ombres ?? niveau0,
    );
  }

  /// BULLES-MESSAGERIE (directeur, 16/11/2026) : UNE ombre legere, une seule
  /// couche, sous la bulle d'un message recu (une bulle par message : la liste
  /// peint beaucoup de bulles, jamais deux couches chacune).
  static List<BoxShadow> bulle(AppShadowColor ombre) => <BoxShadow>[
    ombre.asBoxShadow(y: 1, flou: 4, opacite: 0.10),
  ];

  /// NAV-REFONTE (09/11/2026) : la lueur fixe du halo du cercle Compte, apres
  /// la rotation ou sous mouvement reduit. Bornee : flou de 8, etalement de 2
  /// (portee sous 16, elle ne deborde pas sur l'onglet voisin). Le theme
  /// clair la renforce ([forte]).
  static List<BoxShadow> lueurHalo(
    AppShadowColor lueur, {
    bool forte = false,
  }) => <BoxShadow>[
    lueur.asBoxShadow(y: 0, flou: 8, opacite: forte ? 0.6 : 0.45, etalement: 2),
  ];

  /// LUMIERE-DOUCE (directeur, 11/11/2026) : la lueur fixe autour d'une
  /// carte, tres legere et sans etalement. Flou de 6 : sa portee reste sous
  /// `HaloLumiere.debordementCarte` (12), dans la gouttiere de 16 de la page.
  /// Une seule couche, dans les deux themes.
  static List<BoxShadow> lueurHaloCarte(AppShadowColor lueur) => <BoxShadow>[
    lueur.asBoxShadow(y: 0, flou: 6, opacite: 0.22),
  ];

  /// VT-F (maquette de la vitrine) : le contour et la lumiere douce de la
  /// carte conseillee : un liseré d'un point et un halo large et leger.
  static List<BoxShadow> lueurConseillee(AppShadowColor lueur) => <BoxShadow>[
    lueur.asBoxShadow(y: 0, flou: 0, opacite: 0.45, etalement: 1),
    lueur.asBoxShadow(y: 10, flou: 32, opacite: 0.18),
  ];

  /// NAV-REFONTE (09/11/2026) : la tuile Compte du Mode Accessibilite, qui
  /// n'est pas un cercle : une lueur fixe, sans rotation (decision du
  /// directeur du 09/11).
  static List<BoxShadow> lueurHaloTuile(AppShadowColor lueur) => <BoxShadow>[
    lueur.asBoxShadow(y: 0, flou: 12, opacite: 0.5, etalement: 3),
  ];
}
