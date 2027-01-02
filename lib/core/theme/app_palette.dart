import 'package:flutter/material.dart';

import 'accent_profil.dart';
import 'app_color_pair.dart';

/// La teinte d'un espace de travail : la meme application, un fond et un accent
/// a lui.
enum TeinteEspace {
  /// L'espace de chacun : la famille, l'eleve, l'enseignant, la direction.
  academie,

  /// L'espace eleve d'un adulte qui a aussi l'espace de sa famille.
  eleve,

  /// Le Studio, l'espace d'une personne a qui la direction confie une mission.
  studio,
}

/// Existing names remain stable. surfaceRaised is the historical card surface;
/// surfaceOverlay is the raised dialog/menu surface. The Quran pair is
/// deliberately unchanged.
///
///
/// - clair : encre principale plus noire et plus bleue (`#110E20`), `inkFaint`
/// remonte au-dessus de 4,5:1 partout (`#6A687E`, il etait a 3,55 sur
/// `surfaceSunken`), accent plus sature (`#6538E4`), fond d'avertissement moins
/// jaune (`#FEF5E4`), alerte en texte plus vive (`#C21D3D`) ;
/// - sombre : le quasi-noir chaud devient une **ardoise bleu-violet**, seule
/// teinte sur laquelle toutes les maquettes sombres s'accordent (fond
/// `#1A1A25`, carte `#22222E`, superposition `#2B2B39`, zone imbriquee
/// `#262534`, filet `#32323F`), encres secondaires froides, accent plein
/// `#BA98FB`, alerte en texte `#F4777D` ; ;
/// - ajouts : [surfaceMiseEnAvant] (carte de seance mise en avant),
/// [surfaceActionDouce] (CTA dominant) et [pointsStatut].
///
/// Chaque paire et chaque encre est mesuree par test (`test/theme/`) : texte
/// 4,5:1, composants et indicateurs 3:1, dans les deux themes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.surfaceRaised,
    required this.surfaceCanvas,
    required this.surfaceSunken,
    required this.surfaceMiseEnAvant,
    required this.surfaceActionDouce,
    required this.surfacePrimary,
    required this.surfaceSuccess,
    required this.surfaceWarning,
    required this.surfaceAlert,
    required this.surfaceInverse,
    required this.washAccent,
    required this.washSuccess,
    required this.washWarning,
    required this.washAlert,
    required this.washFamily,
    required this.surfaceQuran,
    required this.borderHairline,
    required this.borderResting,
    required this.borderStrong,
    required this.inkFaint,
    required this.inkMuted,
    required this.inkStrong,
    required this.inkAccent,
    required this.inkSuccess,
    required this.inkWarning,
    required this.inkAlert,
    required this.pointsStatut,
    required this.ombre,
    required this.teintesIdentite,
    required this.accentsProfil,
    AppColorPair? surfaceOverlay,
    AppColorPair? surfaceFondSalle,
    this.pointObligatoireMarque,
  }) : surfaceOverlay = surfaceOverlay ?? surfaceRaised,
       surfaceFondSalle = surfaceFondSalle ?? surfaceCanvas;

  /// Le point des champs obligatoires sur la surface de la marque (le violet
  /// de l'entree), quand la couleur d'alerte n'y est pas lisible. Nul hors
  /// de la marque : [pointObligatoire] reprend alors [surfaceAlert].
  final AppIndicatorColor? pointObligatoireMarque;

  /// La couleur de la marque des champs obligatoires : la couleur d'alerte de
  /// la palette, sauf sur la marque ([pointObligatoireMarque]).
  AppIndicatorColor get pointObligatoire =>
      pointObligatoireMarque ?? AppIndicatorColor(surfaceAlert.background);

  factory AppPalette.claire() => const AppPalette(
    surfaceRaised: AppColorPair(
      background: Color(0xFFFFFFFF),
      onBackground: Color(0xFF110E20),
    ),
    surfaceCanvas: AppColorPair(
      background: Color(0xFFF1EFF4),
      onBackground: Color(0xFF110E20),
    ),
    surfaceSunken: AppColorPair(
      background: Color(0xFFF0EDF4),
      onBackground: Color(0xFF110E20),
    ),
    surfaceOverlay: AppColorPair(
      background: Color(0xFFFFFFFF),
      onBackground: Color(0xFF110E20),
    ),
    surfaceFondSalle: AppColorPair(
      background: Color(0xFFE3E1E8),
      onBackground: Color(0xFF110E20),
    ),
    surfaceMiseEnAvant: AppColorPair(
      background: Color(0xFFF7F5FE),
      onBackground: Color(0xFF110E20),
    ),
    surfaceActionDouce: AppColorPair(
      background: Color(0xFFDCCAFD),
      onBackground: Color(0xFF110E20),
    ),
    surfacePrimary: AppColorPair(
      background: Color(0xFF8652E6),
      onBackground: Color(0xFFFFFFFF),
    ),
    surfaceSuccess: AppColorPair(
      background: Color(0xFF70EE9C),
      onBackground: Color(0xFF1C1D21),
    ),
    surfaceWarning: AppColorPair(
      background: Color(0xFFFFB703),
      onBackground: Color(0xFF1C1D21),
    ),
    surfaceAlert: AppColorPair(
      background: Color(0xFFB01B3C),
      onBackground: Color(0xFFFFFFFF),
    ),
    surfaceInverse: AppColorPair(
      background: Color(0xFF211E28),
      onBackground: Color(0xFFF5F2FA),
    ),
    washAccent: AppColorPair(
      background: Color(0xFFEEE6FA),
      onBackground: Color(0xFF4E2983),
    ),
    washSuccess: AppColorPair(
      background: Color(0xFFE4F4EB),
      onBackground: Color(0xFF175D3A),
    ),
    washWarning: AppColorPair(
      background: Color(0xFFFEF5E4),
      onBackground: Color(0xFF755200),
    ),
    washAlert: AppColorPair(
      background: Color(0xFFFCE8ED),
      onBackground: Color(0xFF921734),
    ),
    washFamily: AppColorPair(
      background: Color(0xFFF0EDF4),
      onBackground: Color(0xFF110E20),
    ),
    surfaceQuran: AppColorPair(
      background: Color(0xFFF3EAD9),
      onBackground: Color(0xFF1C1D21),
    ),
    borderHairline: AppInkColor(Color(0xFFE3DEE9)),
    borderResting: AppInkColor(Color(0xFF84798F)),
    borderStrong: AppInkColor(Color(0xFF84798F)),
    inkFaint: AppInkColor(Color(0xFF6A687E)),
    inkMuted: AppInkColor(Color(0xFF655E70)),
    inkStrong: AppInkColor(Color(0xFF110E20)),
    inkAccent: AppInkColor(Color(0xFF6538E4)),
    inkSuccess: AppInkColor(Color(0xFF175D3A)),
    inkWarning: AppInkColor(Color(0xFF755200)),
    inkAlert: AppInkColor(Color(0xFFC21D3D)),
    // Les propositions du manifeste (#1FC46A, #FFB703, #A5A4BC) mesuraient
    // 1,5 a 2,1:1 sur les surfaces claires : assombries a teinte egale
    // jusqu'a 3:1 sur carte, fond, carte mise en avant, zone imbriquee et
    // fond doux du meme role. L'alerte proposee (#E0375A) passait deja.
    pointsStatut: AppPointsStatut(
      succes: AppIndicatorColor(Color(0xFF199C55)),
      attention: AppIndicatorColor(Color(0xFFB38000)),
      alerte: AppIndicatorColor(Color(0xFFE0375A)),
      neutre: AppIndicatorColor(Color(0xFF8685A5)),
    ),
    ombre: AppShadowColor(Color(0xFF211E28)),
    teintesIdentite: _teintesIdentiteClaires,
    accentsProfil: _accentsProfilClairs,
  );

  factory AppPalette.sombre() => const AppPalette(
    surfaceRaised: AppColorPair(
      background: Color(0xFF272734),
      onBackground: Color(0xFFF5F2FA),
    ),
    surfaceCanvas: AppColorPair(
      background: Color(0xFF16161E),
      onBackground: Color(0xFFF5F2FA),
    ),
    surfaceSunken: AppColorPair(
      background: Color(0xFF262534),
      onBackground: Color(0xFFF5F2FA),
    ),
    surfaceOverlay: AppColorPair(
      background: Color(0xFF2D2D3B),
      onBackground: Color(0xFFF5F2FA),
    ),
    // Meme ecart relatif au fond qu'en clair (manifeste, section 6.2).
    surfaceMiseEnAvant: AppColorPair(
      background: Color(0xFF2D2D3B),
      onBackground: Color(0xFFF5F2FA),
    ),
    // En sombre, le CTA dominant devient l'accent plein : plus sature qu'en
    // clair, libelle sombre (manifeste, section 6.2). Meme valeur que
    // [surfacePrimary].
    surfaceActionDouce: AppColorPair(
      background: Color(0xFFBA98FB),
      onBackground: Color(0xFF25113F),
    ),
    surfacePrimary: AppColorPair(
      background: Color(0xFFBA98FB),
      onBackground: Color(0xFF25113F),
    ),
    surfaceSuccess: AppColorPair(
      background: Color(0xFF70EE9C),
      onBackground: Color(0xFF1C1D21),
    ),
    surfaceWarning: AppColorPair(
      background: Color(0xFFFFB703),
      onBackground: Color(0xFF1C1D21),
    ),
    surfaceAlert: AppColorPair(
      background: Color(0xFFFFB1BD),
      onBackground: Color(0xFF570D22),
    ),
    surfaceInverse: AppColorPair(
      background: Color(0xFFF5F2FA),
      onBackground: Color(0xFF211E28),
    ),
    washAccent: AppColorPair(
      background: Color(0xFF332643),
      onBackground: Color(0xFFE8D8FF),
    ),
    washSuccess: AppColorPair(
      background: Color(0xFF173B2B),
      onBackground: Color(0xFF9DDEB5),
    ),
    washWarning: AppColorPair(
      background: Color(0xFF44361A),
      onBackground: Color(0xFFF4D480),
    ),
    washAlert: AppColorPair(
      background: Color(0xFF4A2030),
      onBackground: Color(0xFFFFD9E0),
    ),
    washFamily: AppColorPair(
      background: Color(0xFF262534),
      onBackground: Color(0xFFF5F2FA),
    ),
    surfaceQuran: AppColorPair(
      background: Color(0xFF2E2417),
      onBackground: Color(0xFFF5F1E9),
    ),
    borderHairline: AppInkColor(Color(0xFF32323F)),
    borderResting: AppInkColor(Color(0xFF95899F)),
    borderStrong: AppInkColor(Color(0xFF95899F)),
    inkFaint: AppInkColor(Color(0xFF9194B0)),
    inkMuted: AppInkColor(Color(0xFFAEB1CE)),
    inkStrong: AppInkColor(Color(0xFFF5F2FA)),
    inkAccent: AppInkColor(Color(0xFFC9AEFF)),
    inkSuccess: AppInkColor(Color(0xFF9DDEB5)),
    inkWarning: AppInkColor(Color(0xFFF4D480)),
    inkAlert: AppInkColor(Color(0xFFF4777D)),
    // Plus clairs qu'en clair, « neon » des maquettes sombres (manifeste,
    // section 6.2) ; tous au-dessus de 3:1 sur les surfaces sombres.
    pointsStatut: AppPointsStatut(
      succes: AppIndicatorColor(Color(0xFF70EE9C)),
      attention: AppIndicatorColor(Color(0xFFFFB703)),
      alerte: AppIndicatorColor(Color(0xFFF9505E)),
      neutre: AppIndicatorColor(Color(0xFF7F7D9E)),
    ),
    ombre: AppShadowColor(Color(0xFF211E28)),
    teintesIdentite: _teintesIdentiteSombres,
    accentsProfil: _accentsProfilSombres,
  );

  final AppColorPair surfaceRaised;
  final AppColorPair surfaceCanvas;
  final AppColorPair surfaceSunken;
  final AppColorPair surfaceOverlay;

  /// Le fond de la salle, un ton sous les panneaux (`surfaceCanvas`) pour que
  /// la page du document, la plus claire de l'ecran (`surfaceRaised`),
  /// ressorte. Clair seulement : en sombre il reste le fond actuel
  /// (`surfaceCanvas`).
  final AppColorPair surfaceFondSalle;

  /// La carte mise en avant : la seance de l'Accueil desktop, posee un cran
  /// au-dessus de la carte ordinaire. Clair `#F7F5FE`, sombre `#2B2B39`.
  final AppColorPair surfaceMiseEnAvant;

  /// Le CTA dominant, **un seul par ecran** : lavande doux et encre
  /// `inkStrong` en clair, accent plein et encre sombre en sombre. Aucune
  /// maquette claire ne montre de CTA violet plein.
  final AppColorPair surfaceActionDouce;
  final AppColorPair surfacePrimary;
  final AppColorPair surfaceSuccess;
  final AppColorPair surfaceWarning;
  final AppColorPair surfaceAlert;
  final AppColorPair surfaceInverse;
  final AppColorPair washAccent;
  final AppColorPair washSuccess;
  final AppColorPair washWarning;
  final AppColorPair washAlert;
  final AppColorPair washFamily;
  final AppColorPair surfaceQuran;
  final AppInkColor borderHairline;
  final AppInkColor borderResting;
  final AppInkColor borderStrong;
  final AppInkColor inkFaint;
  final AppInkColor inkMuted;
  final AppInkColor inkStrong;
  final AppInkColor inkAccent;
  final AppInkColor inkSuccess;
  final AppInkColor inkWarning;
  final AppInkColor inkAlert;

  /// Les points de statut (succes, attention, alerte, neutre), toujours
  /// doubles d'un libelle. Ils ne remplacent ni les paires `wash*` des
  /// pastilles ni les surfaces pleines `surface*`.
  final AppPointsStatut pointsStatut;
  final AppShadowColor ombre;

  /// La table administree de teintes d'identite (decision D-18, plan
  /// d'integration Teaching Core section 9.2).
  ///
  /// 32 paires, verifiees contraste (>= 4.5:1 AA, clair et sombre) et
  /// distinguabilite sous protanopie/deuteranopie/tritanopie (script de
  /// generation dans l'historique d'integration). Aucune ne reutilise une
  /// teinte porteuse de sens (accent, succes, avertissement, alerte, Coran) :
  /// ces identites sont decoratives, jamais le seul identifiant (invariant
  /// `J7` -- toujours posees a cote d'un nom, jamais a sa place).
  ///
  /// Quatre paliers de luminosite x huit teintes. La distinguabilite reelle
  /// sous daltonisme reste modeste au-dela d'une douzaine de teintes (la
  /// simulation compresse fortement l'axe rouge-vert) : c'est mesure, pas
  /// suppose, et c'est pour cela que la couleur ne porte jamais seule le
  /// sens ici. Ne pas indexer directement : passer par [teinteGroupe] ou
  /// [teinteCouverture].
  final List<AppColorPair> teintesIdentite;

  /// Les accents de profil, un par valeur d'[AccentProfil], dans son ordre.
  /// **Seule exception de couleur approuvee** apres le gel du theme (K-37) :
  /// jamais reutilises pour une classe, un statut ou une alerte, distincts des
  /// teintes d'identite des classes. Fond : le bandeau derriere l'avatar ;
  /// texte : l'encre lisible posee dessus (4,5:1). Figes par
  /// `test/theme/accents_profil_test.dart`.
  final List<AppColorPair> accentsProfil;

  /// L'accent [accent] dans ce theme.
  AppColorPair accentProfil(AccentProfil accent) => accentsProfil[accent.index];

  /// La teinte d'identite d'un groupe, par index stable (decision D-18).
  AppColorPair teinteGroupe(int index) =>
      teintesIdentite[index % teintesIdentite.length];

  /// La teinte d'identite d'une couverture de ressource calculee (decision
  /// D-18). Meme table que [teinteGroupe] : deux demandeurs, un seul lot.
  AppColorPair teinteCouverture(int index) =>
      teintesIdentite[index % teintesIdentite.length];

  bool get estSombre => surfaceCanvas.background.computeLuminance() < 0.5;

  /// Le fin liseré clair autour d'une photo ronde : le cercle Compte de la
  /// barre et les profils du selecteur de l'Accueil. Blanc en clair ; en
  /// sombre, le blanc casse de l'encre forte, jamais la couleur de la carte.
  BorderSide lisereClair({required double epaisseur}) => estSombre
      ? inkStrong.asBorderSide(width: epaisseur)
      : BorderSide(color: surfaceRaised.background, width: epaisseur);

  /// La matiere de la barre flottante (la pilule et le cercle Compte), sans
  /// contour.
  ///
  /// Plus d'ombre (« primitive, années 1990 ») ; la barre se detache de la page
  /// par sa teinte, une couleur « legerement » differente du fond : le lavande
  /// doux de la palette ([surfaceActionDouce]). Avant : la carte blanche,
  /// 1,14:1 contre le fond clair, indiscernable. Mesures : 1,32:1 contre la
  /// page en clair, 7,7:1 en sombre ; son encre 12,6:1 (clair) et 7,3:1
  /// (sombre).
  AppColorPair get surfaceMatiere => surfaceActionDouce;

  /// La pastille de l'onglet ouvert de la barre flottante, posee sur
  /// [surfaceMatiere]. En clair, le lavis d'accent ne se distinguait plus du
  /// lavande de la barre (1,25:1) : la pastille prend le blanc de la carte
  /// (1,5:1 contre la barre), avec l'encre du lavis (10,7:1). En sombre, le
  /// lavis d'accent (6,0:1 contre la barre).
  AppColorPair get selectionBarre => estSombre
      ? washAccent
      : AppColorPair(
          background: surfaceRaised.background,
          onBackground: washAccent.onBackground,
        );

  /// Le filet de contour d'une carte. A-12 : la carte se lisait a 1,07 (clair)
  /// et 1,10 (sombre) contre le fond ; le filet passe de 0,08 a 0,14 (clair) et
  /// 0,12 (sombre) d'opacite, la carte reste blanche et le fond reste proche du
  /// blanc (luminance relative 0,86).
  AppInkColor get contourCarte => AppInkColor(
    (estSombre ? const Color(0xFFFFFFFF) : const Color(0xFF211E28)).withValues(
      alpha: estSombre ? 0.12 : 0.14,
    ),
  );

  /// Le passage d'un eleve, colorie sur la page (cahier par eleve, maquette
  /// validee par le directeur le 25/12/2026) : le ton de l'interieur. L'encre du
  /// texte y garde plus de 7:1 dans les deux themes.
  AppColorPair get passage => estSombre
      ? const AppColorPair(
          background: Color(0xFF453A6B),
          onBackground: Color(0xFFF5F2FA),
        )
      : const AppColorPair(
          background: Color(0xFFD5BEFF),
          onBackground: Color(0xFF110E20),
        );

  /// Son premier et son dernier endroit, plus soutenus que [passage].
  AppColorPair get passageBout => estSombre
      ? const AppColorPair(
          background: Color(0xFF6A53AB),
          onBackground: Color(0xFFF5F2FA),
        )
      : const AppColorPair(
          background: Color(0xFFB790FF),
          onBackground: Color(0xFF110E20),
        );

  /// La bulle d'un message de soi, un violet de marque assez profond pour que
  /// le texte clair n'y « reflete » pas (effet de halo d'un blanc pur sur un
  /// violet vif), le texte etant un blanc legerement casse, jamais `#FFFFFF`.
  /// Mesures (`test/core/widgets/fil_discussion_bulles_test.dart`) : clair
  /// `#5A35B0` / `#F1ECFA`, 7,05:1 ; sombre, desature, `#6A5AA6` / `#F4F0FA`,
  /// 5,15:1. Le meme fond ne remplace pas [surfacePrimary], reserve aux
  /// actions.
  AppColorPair get surfaceBulleSoi => estSombre
      ? const AppColorPair(
          background: Color(0xFF6A5AA6),
          onBackground: Color(0xFFF4F0FA),
        )
      : const AppColorPair(
          background: Color(0xFF5A35B0),
          onBackground: Color(0xFFF1ECFA),
        );

  /// VT-F : la teinte d'une carte dit le moment de la journee chez la famille.
  /// Un fond, son encre et la pastille des jours, dans les deux themes.
  AppMoment moment(MomentDuJour m) => estSombre
      ? switch (m) {
          MomentDuJour.matin => const AppMoment(
            fond: Color(0xFF382A1F),
            encre: Color(0xFFF7CDAF),
            pastille: Color(0xFF4D3827),
          ),
          MomentDuJour.apresMidi => const AppMoment(
            fond: Color(0xFF1B2A3A),
            encre: Color(0xFFBEDDF7),
            pastille: Color(0xFF263D55),
          ),
          MomentDuJour.soir => const AppMoment(
            fond: Color(0xFF2C2442),
            encre: Color(0xFFDCCAFD),
            pastille: Color(0xFF3D325C),
          ),
          MomentDuJour.nuit => const AppMoment(
            fond: Color(0xFF1E2139),
            encre: Color(0xFFC9CCF5),
            pastille: Color(0xFF2D3253),
          ),
        }
      : switch (m) {
          MomentDuJour.matin => const AppMoment(
            fond: Color(0xFFFDF0E4),
            encre: Color(0xFF6B3412),
            pastille: Color(0xFFF8DCC3),
          ),
          MomentDuJour.apresMidi => const AppMoment(
            fond: Color(0xFFE5F1FC),
            encre: Color(0xFF0E2D4A),
            pastille: Color(0xFFC9E1F7),
          ),
          MomentDuJour.soir => const AppMoment(
            fond: Color(0xFFEEE6FA),
            encre: Color(0xFF4E2983),
            pastille: Color(0xFFDCCAFD),
          ),
          MomentDuJour.nuit => const AppMoment(
            fond: Color(0xFFE6E8F7),
            encre: Color(0xFF23265A),
            pastille: Color(0xFFCDD2F1),
          ),
        };

  /// Les bulles recues, blanches, se detachent par leur ombre legere
  /// (`AppElevation.bulle`). Un seul jeton : un fil et la page qui le porte ne
  /// peuvent plus diverger.
  AppColorPair get fondFil => surfaceCanvas;

  /// Le contenu d'un QR : fond blanc, modules quasi noirs, **identique en
  /// clair et en sombre** (manifeste visuel section 3.5 : « le QR reste noir
  /// sur blanc pour le scan »). Ajout du 25/09/2026 (demande D-1) : aucun
  /// jeton existant ne change.
  AppColorPair get contenuQr => const AppColorPair(
    background: Color(0xFFFFFFFF),
    onBackground: Color(0xFF110E20),
  );

  /// Le nom d'un livre sur sa couverture dessinee : **identique en clair et en
  /// sombre**, l'image ne change pas avec le theme. [couvertureBandeClaire] pour
  /// la seule image a bande claire (« Juz 'Amma »). Contraste mesure sur chaque
  /// image : 5,0 au moins.
  AppInkColor get couvertureNom => const AppInkColor(Color(0xFFFFFFFF));

  /// Voir [couvertureNom].
  AppInkColor get couvertureBandeClaire => const AppInkColor(Color(0xFF4E2983));

  /// Standard des commandes d'appel : le fond translucide des pilules
  /// flottantes de la salle (surface a 85 %).
  AppColorPair get piluleSalle => AppColorPair(
    background: surfaceRaised.background.withValues(alpha: 0.85),
    onBackground: surfaceRaised.onBackground,
  );

  /// VISAGES : le fond d'un cadre de visage (`CadreVisage`), un ecran sombre
  /// comme les tuiles de Meet ou de Zoom. L'ancien fond (`surfaceSunken`) ne se
  /// distinguait pas du fond de la page (1,0:1 en clair). Mesures (test
  /// `test/core/widgets/visages_test.dart`) : clair `#3B3546`, 10,3:1 contre le
  /// fond de la page et 11,8:1 contre une carte blanche ; sombre `#4F4B63`,
  /// 2,2:1 contre le fond de la page et 1,8:1 contre une carte (un cadre sombre
  /// plus clair que la nuit de la page, sans devenir gris). Encre `#F5F2FA` :
  /// 10,6:1 (clair), 7,5:1 (sombre). Les accents de profil s'y lisent a 4,8:1
  /// au moins.
  AppColorPair get surfaceVisage => estSombre
      ? const AppColorPair(
          background: Color(0xFF4F4B63),
          onBackground: Color(0xFFF5F2FA),
        )
      : const AppColorPair(
          background: Color(0xFF3B3546),
          onBackground: Color(0xFFF5F2FA),
        );

  /// VISAGES (point 7 : « donner une couleur aux miniatures sans photo ») :
  /// la couleur d'une personne qui n'a pas d'accent connu, prise parmi les
  /// accents de profil ([accentsProfil]) par un calcul **stable** sur
  /// [cle] (son identifiant) : la meme personne a toujours la meme couleur,
  /// sur tous les appareils (FNV-1a sur les unites de code, jamais
  /// `String.hashCode`, qui change d'une plateforme a l'autre). L'accent
  /// choisi par le tuteur, quand l'ecran le connait, passe avant.
  AppColorPair teintePersonne(String cle) {
    int h = 0x811c9dc5;
    for (final int u in cle.codeUnits) {
      h = ((h ^ u) * 0x01000193) & 0xFFFFFFFF;
    }
    return accentsProfil[h % accentsProfil.length];
  }

  /// Fiche 1 de la salle au telephone : la couche sombre des commandes posees
  /// sur la page (capsule, profil, pilule de l'appel, « Commandes », zoom), la
  /// meme que la barre sombre de l'ordinateur en theme clair, **sombre dans les
  /// deux themes** (Meet).
  AppColorPair get coucheSalle => AppPalette.claire().surfaceInverse;

  /// Standard des commandes d'appel : le bouton rond actif (micro ouvert,
  /// camera allumee, plus), rempli sombre, icone claire, dans les deux
  /// themes (comme Meet).
  AppColorPair get boutonAppelActif => AppPalette.claire().surfaceInverse;

  /// La surface pleine de marque : le violet d'accent `#6538E4` en aplat, encre
  /// blanche (6,5:1), **identique en clair et en sombre**, comme la page « Ne
  /// plus recevoir ces e-mails » du site public qui force son rendu. Le logo
  /// s'y pose en blanc (`FondLogo.violet`) : jamais de degrade sous lui.
  AppColorPair get surfaceMarque => AppPalette.surMarque().surfaceCanvas;

  /// La palette des contenus poses **sur** [surfaceMarque] : chaque composant
  /// partage (`ActionPrincipale`, `LienFleche`, `ControleSegmente`, textes du
  /// theme) y lit des paires lisibles sur le violet, sans qu'un ecran ait a
  /// les redemander. Le bouton plein devient blanc a encre violette, le bouton
  /// a filet garde le fond de la page et un filet blanc, les liens et les
  /// textes sont blancs, le controle segmente pose ses segments sur le violet
  /// profond (`#4E2983`, l'encre du lavis d'accent). Le champ de saisie, lui,
  /// reste sur la palette claire (fond blanc, encre sombre) : c'est l'ecran
  /// qui le pose.
  factory AppPalette.surMarque() {
    const AppColorPair marque = AppColorPair(
      background: Color(0xFF6538E4),
      onBackground: Color(0xFFFFFFFF),
    );
    const AppColorPair blanc = AppColorPair(
      background: Color(0xFFFFFFFF),
      onBackground: Color(0xFF6538E4),
    );
    const AppColorPair profond = AppColorPair(
      background: Color(0xFF4E2983),
      onBackground: Color(0xFFFFFFFF),
    );
    const AppInkColor encre = AppInkColor(Color(0xFFFFFFFF));
    return AppPalette.claire().copyWith(
      surfaceCanvas: marque,
      surfaceRaised: marque,
      surfaceOverlay: marque,
      surfaceMiseEnAvant: marque,
      surfaceSunken: profond,
      surfaceActionDouce: blanc,
      surfacePrimary: blanc,
      washAccent: blanc,
      borderHairline: const AppInkColor(Color(0x66FFFFFF)),
      borderResting: encre,
      borderStrong: encre,
      inkFaint: encre,
      inkMuted: encre,
      inkStrong: encre,
      inkAccent: encre,
      inkAlert: encre,
      // Directeur, 08/11/2026 (marque des champs obligatoires), option (a)
      // du pilote et du garde-cap : sur la marque, le point des champs
      // obligatoires prend la valeur qu'y a deja l'encre d'alerte (blanc),
      // aucune couleur nouvelle. surfaceAlert (#B01B3C) n'y a que 1,1:1 ;
      // blanc, 6,5:1 (WCAG 1.4.11).
      pointObligatoireMarque: const AppIndicatorColor(Color(0xFFFFFFFF)),
    );
  }

  Color get voile =>
      const Color(0xFF000000).withValues(alpha: estSombre ? 0.56 : 0.32);
  AppShadowColor get ombreDialogue => const AppShadowColor(Color(0xFF000000));
  Color calqueInteraction({bool presse = false}) =>
      inkAccent.asBorderSide().color.withValues(alpha: presse ? 0.10 : 0.04);
  AppInkColor encreSecondaireSur(AppColorPair surface) => inkMuted;
  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  /// La palette de l'espace [teinte] : les memes surfaces de sens (succes,
  /// alerte, Coran), un fond, un accent et une barre qui changent. Une personne
  /// qui passe de son espace au Studio voit tout de suite ou elle est
  /// (directeur, 22/12/2026) ; le nom de l'espace reste toujours ecrit.
  AppPalette pourEspace(TeinteEspace teinte) => switch (teinte) {
    TeinteEspace.academie => this,
    // Le violet du logo.
    TeinteEspace.eleve => copyWith(
      surfaceCanvas: estSombre
          ? const AppColorPair(
              background: Color(0xFF17122A),
              onBackground: Color(0xFFF5F2FA),
            )
          : const AppColorPair(
              background: Color(0xFFF0ECFD),
              onBackground: Color(0xFF110E20),
            ),
      surfaceActionDouce: const AppColorPair(
        background: Color(0xFF7D45E3),
        onBackground: Color(0xFFFFFFFF),
      ),
    ),
    // Le violet profond de la marque, la ou les autres espaces portent la
    // lavande.
    TeinteEspace.studio when estSombre => copyWith(
      surfaceCanvas: const AppColorPair(
        background: Color(0xFF1A1229),
        onBackground: Color(0xFFF5F2FA),
      ),
      surfaceRaised: const AppColorPair(
        background: Color(0xFF2A2040),
        onBackground: Color(0xFFF5F2FA),
      ),
      surfaceSunken: const AppColorPair(
        background: Color(0xFF241A38),
        onBackground: Color(0xFFF5F2FA),
      ),
      surfaceOverlay: const AppColorPair(
        background: Color(0xFF32274B),
        onBackground: Color(0xFFF5F2FA),
      ),
      surfaceMiseEnAvant: const AppColorPair(
        background: Color(0xFF32274B),
        onBackground: Color(0xFFF5F2FA),
      ),
      surfaceActionDouce: const AppColorPair(
        background: Color(0xFFDCCAFD),
        onBackground: Color(0xFF25113F),
      ),
      surfacePrimary: const AppColorPair(
        background: Color(0xFFDCCAFD),
        onBackground: Color(0xFF25113F),
      ),
      washAccent: const AppColorPair(
        background: Color(0xFF382659),
        onBackground: Color(0xFFEFE4FF),
      ),
      borderHairline: const AppInkColor(Color(0xFF41345C)),
      inkFaint: const AppInkColor(Color(0xFFA3A6C2)),
      inkAccent: const AppInkColor(Color(0xFFDCCAFD)),
    ),
    TeinteEspace.studio => copyWith(
      surfaceCanvas: const AppColorPair(
        background: Color(0xFFE9E1F7),
        onBackground: Color(0xFF110E20),
      ),
      surfaceSunken: const AppColorPair(
        background: Color(0xFFEFE9FA),
        onBackground: Color(0xFF110E20),
      ),
      surfaceMiseEnAvant: const AppColorPair(
        background: Color(0xFFF6F1FE),
        onBackground: Color(0xFF110E20),
      ),
      surfaceActionDouce: const AppColorPair(
        background: Color(0xFF4E2983),
        onBackground: Color(0xFFFFFFFF),
      ),
      surfacePrimary: const AppColorPair(
        background: Color(0xFF4E2983),
        onBackground: Color(0xFFFFFFFF),
      ),
      washAccent: const AppColorPair(
        background: Color(0xFFE2D5F8),
        onBackground: Color(0xFF3A1F63),
      ),
      borderHairline: const AppInkColor(Color(0xFFD6CAEA)),
      // Le fond est plus soutenu : les encres claires descendent d'un cran.
      inkMuted: const AppInkColor(Color(0xFF5D5669)),
      inkFaint: const AppInkColor(Color(0xFF5D5A72)),
      inkAlert: const AppInkColor(Color(0xFFB3163A)),
      inkAccent: const AppInkColor(Color(0xFF4E2983)),
      pointsStatut: AppPointsStatut(
        succes: const AppIndicatorColor(Color(0xFF178F4E)),
        attention: const AppIndicatorColor(Color(0xFFA67600)),
        alerte: pointsStatut.alerte,
        neutre: const AppIndicatorColor(Color(0xFF7C7B9B)),
      ),
    ),
  };

  @override
  AppPalette copyWith({
    AppColorPair? surfaceRaised,
    AppColorPair? surfaceCanvas,
    AppColorPair? surfaceSunken,
    AppColorPair? surfaceOverlay,
    AppColorPair? surfaceFondSalle,
    AppColorPair? surfaceMiseEnAvant,
    AppColorPair? surfaceActionDouce,
    AppColorPair? surfacePrimary,
    AppColorPair? surfaceSuccess,
    AppColorPair? surfaceWarning,
    AppColorPair? surfaceAlert,
    AppColorPair? surfaceInverse,
    AppColorPair? washAccent,
    AppColorPair? washSuccess,
    AppColorPair? washWarning,
    AppColorPair? washAlert,
    AppColorPair? washFamily,
    AppColorPair? surfaceQuran,
    AppInkColor? borderHairline,
    AppInkColor? borderResting,
    AppInkColor? borderStrong,
    AppInkColor? inkFaint,
    AppInkColor? inkMuted,
    AppInkColor? inkStrong,
    AppInkColor? inkAccent,
    AppInkColor? inkSuccess,
    AppInkColor? inkWarning,
    AppInkColor? inkAlert,
    AppPointsStatut? pointsStatut,
    AppShadowColor? ombre,
    List<AppColorPair>? teintesIdentite,
    List<AppColorPair>? accentsProfil,
    AppIndicatorColor? pointObligatoireMarque,
  }) => AppPalette(
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    surfaceCanvas: surfaceCanvas ?? this.surfaceCanvas,
    surfaceSunken: surfaceSunken ?? this.surfaceSunken,
    surfaceOverlay: surfaceOverlay ?? this.surfaceOverlay,
    surfaceFondSalle: surfaceFondSalle ?? this.surfaceFondSalle,
    surfaceMiseEnAvant: surfaceMiseEnAvant ?? this.surfaceMiseEnAvant,
    surfaceActionDouce: surfaceActionDouce ?? this.surfaceActionDouce,
    surfacePrimary: surfacePrimary ?? this.surfacePrimary,
    surfaceSuccess: surfaceSuccess ?? this.surfaceSuccess,
    surfaceWarning: surfaceWarning ?? this.surfaceWarning,
    surfaceAlert: surfaceAlert ?? this.surfaceAlert,
    surfaceInverse: surfaceInverse ?? this.surfaceInverse,
    washAccent: washAccent ?? this.washAccent,
    washSuccess: washSuccess ?? this.washSuccess,
    washWarning: washWarning ?? this.washWarning,
    washAlert: washAlert ?? this.washAlert,
    washFamily: washFamily ?? this.washFamily,
    surfaceQuran: surfaceQuran ?? this.surfaceQuran,
    borderHairline: borderHairline ?? this.borderHairline,
    borderResting: borderResting ?? this.borderResting,
    borderStrong: borderStrong ?? this.borderStrong,
    inkFaint: inkFaint ?? this.inkFaint,
    inkMuted: inkMuted ?? this.inkMuted,
    inkStrong: inkStrong ?? this.inkStrong,
    inkAccent: inkAccent ?? this.inkAccent,
    inkSuccess: inkSuccess ?? this.inkSuccess,
    inkWarning: inkWarning ?? this.inkWarning,
    inkAlert: inkAlert ?? this.inkAlert,
    pointsStatut: pointsStatut ?? this.pointsStatut,
    ombre: ombre ?? this.ombre,
    teintesIdentite: teintesIdentite ?? this.teintesIdentite,
    accentsProfil: accentsProfil ?? this.accentsProfil,
    pointObligatoireMarque:
        pointObligatoireMarque ?? this.pointObligatoireMarque,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      surfaceRaised: AppColorPair.lerp(surfaceRaised, other.surfaceRaised, t),
      surfaceCanvas: AppColorPair.lerp(surfaceCanvas, other.surfaceCanvas, t),
      surfaceSunken: AppColorPair.lerp(surfaceSunken, other.surfaceSunken, t),
      surfaceFondSalle: AppColorPair.lerp(
        surfaceFondSalle,
        other.surfaceFondSalle,
        t,
      ),
      surfaceOverlay: AppColorPair.lerp(
        surfaceOverlay,
        other.surfaceOverlay,
        t,
      ),
      surfaceMiseEnAvant: AppColorPair.lerp(
        surfaceMiseEnAvant,
        other.surfaceMiseEnAvant,
        t,
      ),
      surfaceActionDouce: AppColorPair.lerp(
        surfaceActionDouce,
        other.surfaceActionDouce,
        t,
      ),
      surfacePrimary: AppColorPair.lerp(
        surfacePrimary,
        other.surfacePrimary,
        t,
      ),
      surfaceSuccess: AppColorPair.lerp(
        surfaceSuccess,
        other.surfaceSuccess,
        t,
      ),
      surfaceWarning: AppColorPair.lerp(
        surfaceWarning,
        other.surfaceWarning,
        t,
      ),
      surfaceAlert: AppColorPair.lerp(surfaceAlert, other.surfaceAlert, t),
      surfaceInverse: AppColorPair.lerp(
        surfaceInverse,
        other.surfaceInverse,
        t,
      ),
      washAccent: AppColorPair.lerp(washAccent, other.washAccent, t),
      washSuccess: AppColorPair.lerp(washSuccess, other.washSuccess, t),
      washWarning: AppColorPair.lerp(washWarning, other.washWarning, t),
      washAlert: AppColorPair.lerp(washAlert, other.washAlert, t),
      washFamily: AppColorPair.lerp(washFamily, other.washFamily, t),
      surfaceQuran: AppColorPair.lerp(surfaceQuran, other.surfaceQuran, t),
      borderHairline: AppInkColor.lerp(borderHairline, other.borderHairline, t),
      borderResting: AppInkColor.lerp(borderResting, other.borderResting, t),
      borderStrong: AppInkColor.lerp(borderStrong, other.borderStrong, t),
      inkFaint: AppInkColor.lerp(inkFaint, other.inkFaint, t),
      inkMuted: AppInkColor.lerp(inkMuted, other.inkMuted, t),
      inkStrong: AppInkColor.lerp(inkStrong, other.inkStrong, t),
      inkAccent: AppInkColor.lerp(inkAccent, other.inkAccent, t),
      inkSuccess: AppInkColor.lerp(inkSuccess, other.inkSuccess, t),
      inkWarning: AppInkColor.lerp(inkWarning, other.inkWarning, t),
      inkAlert: AppInkColor.lerp(inkAlert, other.inkAlert, t),
      pointsStatut: AppPointsStatut.lerp(pointsStatut, other.pointsStatut, t),
      ombre: AppShadowColor.lerp(ombre, other.ombre, t),
      teintesIdentite: <AppColorPair>[
        for (int i = 0; i < teintesIdentite.length; i++)
          AppColorPair.lerp(teintesIdentite[i], other.teintesIdentite[i], t),
      ],
      accentsProfil: <AppColorPair>[
        for (int i = 0; i < accentsProfil.length; i++)
          AppColorPair.lerp(accentsProfil[i], other.accentsProfil[i], t),
      ],
      // Propre a la surface de la marque : pas d'interpolation, la palette
      // d'arrivee l'emporte a mi-chemin.
      pointObligatoireMarque: t < 0.5
          ? pointObligatoireMarque
          : other.pointObligatoireMarque,
    );
  }
}

/// Le groupe des points de statut, dans un theme.
///
/// Un point double toujours un libelle textuel et une etiquette semantique :
/// il ne porte jamais le sens seul. Il vise 3:1 contre les surfaces ou il se
/// pose (carte, fond, carte mise en avant, zone imbriquee, fond doux du meme
/// role), ce que `test/theme/contraste_test.dart` mesure dans les deux themes.
@immutable
class AppPointsStatut {
  /// Cree le groupe.
  const AppPointsStatut({
    required this.succes,
    required this.attention,
    required this.alerte,
    required this.neutre,
  });

  /// Succes, en direct, present, salle ouverte.
  final AppIndicatorColor succes;

  /// Attention, a venir.
  final AppIndicatorColor attention;

  /// Alerte, interrompu.
  final AppIndicatorColor alerte;

  /// Neutre, inactif.
  final AppIndicatorColor neutre;

  /// Interpolation, requise par [ThemeExtension].
  static AppPointsStatut lerp(AppPointsStatut a, AppPointsStatut b, double t) =>
      AppPointsStatut(
        succes: AppIndicatorColor.lerp(a.succes, b.succes, t),
        attention: AppIndicatorColor.lerp(a.attention, b.attention, t),
        alerte: AppIndicatorColor.lerp(a.alerte, b.alerte, t),
        neutre: AppIndicatorColor.lerp(a.neutre, b.neutre, t),
      );

  @override
  bool operator ==(Object other) =>
      other is AppPointsStatut &&
      other.succes == succes &&
      other.attention == attention &&
      other.alerte == alerte &&
      other.neutre == neutre;

  @override
  int get hashCode => Object.hash(succes, attention, alerte, neutre);
}

/// 32 teintes d'identite, theme clair. Voir [AppPalette.teintesIdentite].
const List<AppColorPair> _teintesIdentiteClaires = <AppColorPair>[
  AppColorPair(background: Color(0xFFEB7070), onBackground: Color(0xFF5B1313)),
  AppColorPair(background: Color(0xFF7070EB), onBackground: Color(0xFF0C0C3B)),
  AppColorPair(background: Color(0xFFE7CEF8), onBackground: Color(0xFF8729C7)),
  AppColorPair(background: Color(0xFFA9EB70), onBackground: Color(0xFF3C6915)),
  AppColorPair(background: Color(0xFFD98FEF), onBackground: Color(0xFF65197C)),
  AppColorPair(background: Color(0xFF70EBC2), onBackground: Color(0xFF15684C)),
  AppColorPair(background: Color(0xFFDDF4AF), onBackground: Color(0xFF547217)),
  AppColorPair(background: Color(0xFFEF8FC2), onBackground: Color(0xFF78194C)),
  AppColorPair(background: Color(0xFFEFB38F), onBackground: Color(0xFF7A3C19)),
  AppColorPair(background: Color(0xFFAFF4EA), onBackground: Color(0xFF177367)),
  AppColorPair(background: Color(0xFFEB70C6), onBackground: Color(0xFF5E1348)),
  AppColorPair(background: Color(0xFFE1AFF4), onBackground: Color(0xFF7B209C)),
  AppColorPair(background: Color(0xFFD270EB), onBackground: Color(0xFF4E135D)),
  AppColorPair(background: Color(0xFFEB9570), onBackground: Color(0xFF672E15)),
  AppColorPair(background: Color(0xFFF8F8CE), onBackground: Color(0xFF737318)),
  AppColorPair(background: Color(0xFF93EF8F), onBackground: Color(0xFF196D16)),
  AppColorPair(background: Color(0xFFF4C1AF), onBackground: Color(0xFF903C1D)),
  AppColorPair(background: Color(0xFFF8D9CE), onBackground: Color(0xFFA44422)),
  AppColorPair(background: Color(0xFFF4AFDF), onBackground: Color(0xFF911E6E)),
  AppColorPair(background: Color(0xFFEB70A9), onBackground: Color(0xFF5D1336)),
  AppColorPair(background: Color(0xFFCEE9F8), onBackground: Color(0xFF1F6B97)),
  AppColorPair(background: Color(0xFFEF9F8F), onBackground: Color(0xFF7B2A19)),
  AppColorPair(background: Color(0xFF8F8FEF), onBackground: Color(0xFF1D1D8C)),
  AppColorPair(background: Color(0xFFEF8FDF), onBackground: Color(0xFF771867)),
  AppColorPair(background: Color(0xFFAFF4B8), onBackground: Color(0xFF187424)),
  AppColorPair(background: Color(0xFF8FA9EF), onBackground: Color(0xFF1C3888)),
  AppColorPair(background: Color(0xFFCEF8EA), onBackground: Color(0xFF197A5A)),
  AppColorPair(background: Color(0xFFF8CECE), onBackground: Color(0xFFB32525)),
  AppColorPair(background: Color(0xFFF4B6AF), onBackground: Color(0xFF952A1E)),
  AppColorPair(background: Color(0xFFF8CEED), onBackground: Color(0xFFA92385)),
  AppColorPair(background: Color(0xFFAFBFF4), onBackground: Color(0xFF2444AE)),
  AppColorPair(background: Color(0xFFCEF8CF), onBackground: Color(0xFF197B1D)),
];

/// 32 teintes d'identite, theme sombre. Meme ordre, meme teinte que
/// [_teintesIdentiteClaires] a chaque index. Voir [AppPalette.teintesIdentite].
const List<AppColorPair> _teintesIdentiteSombres = <AppColorPair>[
  AppColorPair(background: Color(0xFF2D1515), onBackground: Color(0xFFCC6666)),
  AppColorPair(background: Color(0xFF15152D), onBackground: Color(0xFF7878D2)),
  AppColorPair(background: Color(0xFF55336C), onBackground: Color(0xFFC6A0DF)),
  AppColorPair(background: Color(0xFF202D15), onBackground: Color(0xFF67A035)),
  AppColorPair(background: Color(0xFF3A1F42), onBackground: Color(0xFFBC76D1)),
  AppColorPair(background: Color(0xFF152D25), onBackground: Color(0xFF36A27E)),
  AppColorPair(background: Color(0xFF475729), onBackground: Color(0xFFB2D174)),
  AppColorPair(background: Color(0xFF421F32), onBackground: Color(0xFFD174A6)),
  AppColorPair(background: Color(0xFF422C1F), onBackground: Color(0xFFCC8A65)),
  AppColorPair(background: Color(0xFF295751), onBackground: Color(0xFF77D2C6)),
  AppColorPair(background: Color(0xFF2D1526), onBackground: Color(0xFFCA60AA)),
  AppColorPair(background: Color(0xFF4A2957), onBackground: Color(0xFFC48BD8)),
  AppColorPair(background: Color(0xFF28152D), onBackground: Color(0xFFB764CB)),
  AppColorPair(background: Color(0xFF2D1C15), onBackground: Color(0xFFC57350)),
  AppColorPair(background: Color(0xFF6C6C33), onBackground: Color(0xFFEDEDC8)),
  AppColorPair(background: Color(0xFF20421F), onBackground: Color(0xFF43BD3F)),
  AppColorPair(background: Color(0xFF573529), onBackground: Color(0xFFD79B86)),
  AppColorPair(background: Color(0xFF6C4233), onBackground: Color(0xFFE1B4A4)),
  AppColorPair(background: Color(0xFF572949), onBackground: Color(0xFFD88AC1)),
  AppColorPair(background: Color(0xFF2D1520), onBackground: Color(0xFFCB6293)),
  AppColorPair(background: Color(0xFF33576C), onBackground: Color(0xFFA8CDE2)),
  AppColorPair(background: Color(0xFF42251F), onBackground: Color(0xFFCF8070)),
  AppColorPair(background: Color(0xFF1F1F42), onBackground: Color(0xFF8282D5)),
  AppColorPair(background: Color(0xFF421F3C), onBackground: Color(0xFFD072C0)),
  AppColorPair(background: Color(0xFF29572F), onBackground: Color(0xFF7AD386)),
  AppColorPair(background: Color(0xFF1F2842), onBackground: Color(0xFF778FD2)),
  AppColorPair(background: Color(0xFF336C59), onBackground: Color(0xFFBBE8D9)),
  AppColorPair(background: Color(0xFF6C3333), onBackground: Color(0xFFE0A2A2)),
  AppColorPair(background: Color(0xFF572D29), onBackground: Color(0xFFD8918A)),
  AppColorPair(background: Color(0xFF6C335C), onBackground: Color(0xFFE0A3D0)),
  AppColorPair(background: Color(0xFF293457), onBackground: Color(0xFF8A9DD8)),
  AppColorPair(background: Color(0xFF336C34), onBackground: Color(0xFFB8E7BA)),
];

/// Les accents de profil, theme clair (K-62) : tons moyens, visibles sur la
/// carte blanche, encre sombre de la meme teinte. Voir
/// [AppPalette.accentsProfil].
const List<AppColorPair> _accentsProfilClairs = <AppColorPair>[
  AppColorPair(background: Color(0xFF8ED9BE), onBackground: Color(0xFF0E3B2C)),
  AppColorPair(background: Color(0xFF93C5F0), onBackground: Color(0xFF0E2D4A)),
  AppColorPair(background: Color(0xFFB7A3F3), onBackground: Color(0xFF2A1866)),
  AppColorPair(background: Color(0xFFEE9DD8), onBackground: Color(0xFF5A1448)),
  AppColorPair(background: Color(0xFFF2B58E), onBackground: Color(0xFF5A2A0C)),
  AppColorPair(background: Color(0xFFD8C291), onBackground: Color(0xFF45360F)),
];

/// Les accents de profil, theme sombre : pastels clairs sur la carte sombre,
/// encre sombre posee dessus. Meme ordre que [_accentsProfilClairs].
const List<AppColorPair> _accentsProfilSombres = <AppColorPair>[
  AppColorPair(background: Color(0xFFC8F2E2), onBackground: Color(0xFF0E3B2C)),
  AppColorPair(background: Color(0xFFBEDDF7), onBackground: Color(0xFF0E2D4A)),
  AppColorPair(background: Color(0xFFCDBDF9), onBackground: Color(0xFF2A1866)),
  AppColorPair(background: Color(0xFFF4AEE6), onBackground: Color(0xFF5A1448)),
  AppColorPair(background: Color(0xFFF7CDAF), onBackground: Color(0xFF5A2A0C)),
  AppColorPair(background: Color(0xFFE9D9B3), onBackground: Color(0xFF45360F)),
];

/// Les couleurs de la carte de partage, une par variante.
///
/// **La carte est une image, pas un ecran** : elle ne suit ni le theme, ni la
/// taille de texte, ni l'interface guidee, donc ces valeurs sont les memes en
/// clair et en sombre et ne sont pas dans [AppPalette]. Elles sont posees ici
/// parce que ce fichier est, avec `logo_google.dart`, le seul qui porte des
/// couleurs litterales (`tool/verifier_jetons.dart`).
///
/// - [hommes] : le fond violet profond de la palette (`#4E2983`, l'encre du
/// lavis d'accent), le violet de marque (`#8652E6`) et le violet d'accent du
/// theme sombre (`#BA98FB`) pour la lumiere, le lavis d'accent (`#EEE6FA`) pour
/// la porte, le blanc (`#FFFFFF`) pour l'eclat de l'ouverture et un violet
/// presque noir (`#160A2A`) pour les tenebres. Seuls ces deux derniers sont
/// nouveaux.
///
/// **La lumiere et les tenebres** : « une sorte de degrade qui montre la
/// dissipation de la lumiere de l'immensite des tenebres ». La scene n'est donc
/// plus faite d'aplats : les tenebres ([tenebres]) montent des bords et des
/// coins vers le fond ([fond]), l'ouverture de la porte est la zone la plus
/// claire de la scene ([eclat], le blanc, qui retombe vers [porte] a son bord)
/// avec un halo qui deborde sur son cadre et sur le mur, et le faisceau qu'elle
/// pose au sol s'eteint ([porte], puis [coeur], puis [chemin], puis rien).
/// **Exception datee, limitee a la lumiere et a l'obscurite de cette scene** (y
/// compris le fondu du symbole dans l'ombre, au seuil) : le logo, le symbole
/// contour, le cadre de la porte, la plaque du QR et la branche fleurie restent
/// des aplats, sans degrade. Les couleurs, elles, restent des jetons : la
/// lumiere ne fait que les melanger. Chaque texte est mesure a 4,5:1 sur le
/// pixel le plus clair qu'il traverse, et chaque forme porteuse de sens (la
/// porte, la plaque du QR) a 3:1, par
/// `test/features/partage_offre/carte_partage_test.dart`.
enum AppPaletteCarte {
  /// Les hommes, et le genre inconnu.
  hommes(
    fond: AppColorPair(
      background: Color(0xFF4E2983),
      onBackground: Color(0xFFFFFFFF),
    ),
    encreDouce: AppInkColor(Color(0xFFDCCAFD)),
    porte: AppColorPair(
      background: Color(0xFFEEE6FA),
      onBackground: Color(0xFF4E2983),
    ),
    chemin: AppColorPair(
      background: Color(0xFF8652E6),
      onBackground: Color(0xFFFFFFFF),
    ),
    coeur: AppColorPair(
      background: Color(0xFFBA98FB),
      onBackground: Color(0xFF25113F),
    ),
    eclat: AppColorPair(
      background: Color(0xFFFFFFFF),
      onBackground: Color(0xFF4E2983),
    ),
    tenebres: AppColorPair(
      background: Color(0xFF160A2A),
      onBackground: Color(0xFFFFFFFF),
    ),
    filigrane: AppInkColor(Color(0xFFFFFFFF)),
  ),

  /// Les femmes : la meme scene de lumiere que les hommes, **a la meme
  /// luminance** (a quelques pour cent pres, mesure sur les pixels de la scene,
  /// `carte_partage_test.dart`), seule la teinte change : un mauve prune au lieu
  /// du violet bleute. Le fond, les tenebres et les deux tons de la lumiere
  /// (`coeur`, `chemin`) sont calibres pour cela ; l'ouverture de la porte est le
  /// meme blanc. Ces couleurs sont proposees, hors charte (`M-23`).
  femmes(
    fond: AppColorPair(
      background: Color(0xFF542C62),
      onBackground: Color(0xFFFFFFFF),
    ),
    encreDouce: AppInkColor(Color(0xFFF6DDF0)),
    porte: AppColorPair(
      background: Color(0xFFFCEFF6),
      onBackground: Color(0xFF542C62),
    ),
    chemin: AppColorPair(
      background: Color(0xFFA24BB7),
      onBackground: Color(0xFFFFFFFF),
    ),
    coeur: AppColorPair(
      background: Color(0xFFD192E4),
      onBackground: Color(0xFF3E1D52),
    ),
    eclat: AppColorPair(
      background: Color(0xFFFFFFFF),
      onBackground: Color(0xFF542C62),
    ),
    tenebres: AppColorPair(
      background: Color(0xFF190924),
      onBackground: Color(0xFFFFFFFF),
    ),
    filigrane: AppInkColor(Color(0xFFFFFFFF)),
  );

  const AppPaletteCarte({
    required this.fond,
    required this.encreDouce,
    required this.porte,
    required this.chemin,
    required this.coeur,
    required this.eclat,
    required this.tenebres,
    required this.filigrane,
  });

  /// Le ton moyen de la carte, et le blanc des textes poses dessus : le mur
  /// entre la lumiere de la porte et l'obscurite des bords.
  final AppColorPair fond;

  /// L'encre des textes secondaires (sous-titre, traduction, reference), posee
  /// sur [fond] : un lavande tres clair, 4,5:1 au moins.
  final AppInkColor encreDouce;

  /// La porte : le bord clair de l'ouverture, de la teinte de la variante. Son
  /// halo sur le mur et le debut du faisceau au sol en sont faits.
  final AppColorPair porte;

  /// L'eclat : le blanc pur, au coeur de l'ouverture de la porte, la zone la plus
  /// claire de la scene (il retombe vers [porte], la teinte de la variante, sur
  /// les bords de l'ouverture).
  final AppColorPair eclat;

  /// La lumiere qui s'eteint : la fin du faisceau, et la lueur sur le mur.
  final AppColorPair chemin;

  /// La lumiere qui s'attenue : le milieu du faisceau, et la teinte de la
  /// branche fleurie des femmes dans la penombre.
  final AppColorPair coeur;

  /// Les tenebres : un violet presque noir, de la teinte de la variante, vers
  /// lequel la carte s'assombrit aux bords et dans les coins.
  final AppColorPair tenebres;

  /// L'encre du trait du filigrane : du blanc, que le rendu pose a tres faible
  /// opacite ([opaciteFiligrane]).
  final AppInkColor filigrane;

  /// Un decor tamise, qui ne rivalise jamais avec le texte.
  static const double opaciteFiligrane = 0.07;
}

/// Les teintes de « la porte et la lumiere » posee sur
/// [AppPalette.surfaceMarque], celles de `site-public/scene_porte.py`, une a
/// une : la scene est la meme que celle des pages d'etat du site. **Identiques
/// en clair et en sombre** : la scene est une image, posee sur un fond qui ne
/// change pas avec le theme. Decoratives (aucun texte ne s'y pose).
abstract final class AppCouleursPorte {
  /// Le blanc : le symbole, l'eclat du faisceau, les pas, la flamme.
  static const AppInkColor blanc = AppInkColor(Color(0xFFFFFFFF));

  /// La lavande : le corps de la lanterne, son anse, le halo, la fin du
  /// faisceau et le bas du vide de la porte.
  static const AppInkColor lavande = AppInkColor(Color(0xFFE8D8FF));

  /// Le violet profond : le haut du vide de la porte, la piece derriere elle.
  static const AppInkColor profond = AppInkColor(Color(0xFF4E2983));

  /// Le violet d'accent : le milieu du vide de la porte.
  static const AppInkColor accent = AppInkColor(Color(0xFF6538E4));

  /// L'ombre portee au sol, sous la porte.
  static const AppInkColor ombre = AppInkColor(Color(0xFF25113F));
}

/// Les couleurs de Praxis, le personnage. **Identiques en clair et en sombre**
/// : le personnage est le meme partout ; seul le corail (la langue, les joues)
/// a une valeur par theme. Lues par le seul dessin de Praxis
/// (`lib/core/vivant/ praxis_dessin.dart`), jamais par un ecran. Ce sont des
/// valeurs deja presentes dans la palette (action douce, encre forte, violet du
/// logo, accent sombre, point d'alerte clair) ; seul [corailSombre] est
/// nouveau.
abstract final class AppCouleursPraxis {
  /// Le lilas : le corps, les mains, le plateau de la toque.
  static const AppInkColor lilas = AppInkColor(Color(0xFFDCCAFD));

  /// L'encre : les yeux, la toque, les pieds, les traits.
  static const AppInkColor encre = AppInkColor(Color(0xFF110E20));

  /// Le blanc : les pupilles, le coeur de sa lumiere.
  static const AppInkColor blanc = AppInkColor(Color(0xFFFFFFFF));

  /// Le violet du logo : le fond de son portrait.
  static const AppInkColor violet = AppInkColor(Color(0xFF8652E6));

  /// Le corail en theme clair : la langue et les joues, rien d'autre.
  static const AppInkColor corailClair = AppInkColor(Color(0xFFE0375A));

  /// Le corail en theme sombre.
  static const AppInkColor corailSombre = AppInkColor(Color(0xFFFF8FA3));
}

/// Les teintes de la scene d'entree (la porte du logo, sa lumiere, la route).
/// Ce sont les valeurs de la palette (page, carte, creux, encre forte, filet,
/// lavis d'accent, accent sombre), reprises ici une fois pour que les peintres
/// de `lib/core/vivant/entree/` les lisent sans contexte. Lues par la scene
/// seule ; un ecran passe par `AppPalette`. Decoratives, sauf [encreClair] et
/// [encreSombre] : les mots de Praxis, poses sur le ciel de la scene.
abstract final class AppCouleursEntree {
  /// Le fond de page, clair.
  static const AppInkColor fondClair = AppInkColor(Color(0xFFF7F5FE));

  /// Le fond de page, sombre.
  static const AppInkColor fondSombre = AppInkColor(Color(0xFF16161E));

  /// La carte, claire.
  static const AppInkColor surfaceClair = AppInkColor(Color(0xFFFFFFFF));

  /// La carte, sombre.
  static const AppInkColor surfaceSombre = AppInkColor(Color(0xFF272734));

  /// Le creux, clair.
  static const AppInkColor creuxClair = AppInkColor(Color(0xFFF1EFF4));

  /// Le creux, sombre.
  static const AppInkColor creuxSombre = AppInkColor(Color(0xFF20202B));

  /// L'encre des mots de Praxis, claire.
  static const AppInkColor encreClair = AppInkColor(Color(0xFF110E20));

  /// L'encre des mots de Praxis, sombre.
  static const AppInkColor encreSombre = AppInkColor(Color(0xFFF5F2FA));

  /// Le filet, clair.
  static const AppInkColor filetClair = AppInkColor(Color(0xFFE3DEE9));

  /// Le filet, sombre.
  static const AppInkColor filetSombre = AppInkColor(Color(0xFF3D3D50));

  /// Le lavis d'accent, clair.
  static const AppInkColor paleClair = AppInkColor(Color(0xFFEEE6FA));

  /// Le lavis d'accent, sombre.
  static const AppInkColor paleSombre = AppInkColor(Color(0xFF342B4D));

  /// La lavande : l'accent du theme sombre, la lumiere lointaine.
  static const AppInkColor lavande = AppInkColor(Color(0xFFBA98FB));

  /// Le noir des masques et des ombres (jamais vu tel quel).
  static const AppInkColor noir = AppInkColor(Color(0xFF000000));
}

/// Plan de la salle du 26/10/2026 (§3, demande du directeur : « des couleurs
/// primaires, dix au moins, accessibles, standard tablette ») : les six
/// couleurs franches du nuancier des traits, apres les quatre tons
/// d'intention (`CouleurIntention`). **Identiques en clair et en sombre** :
/// la page du Coran et le tableau restent clairs dans les deux themes, et un
/// trait garde sa couleur chez toute la classe. Choisies distinctes des tons
/// d'intention (violet, gris, rouge, vert) ; chacune tient au moins 4,5:1
/// sur le fond de la page (`surfaceCanvas` clair) et sur la feuille blanche
/// du tableau, mesure en test (`test/theme/nuancier_trait_test.dart`).
abstract final class AppNuancierTrait {
  static const AppInkColor noir = AppInkColor(Color(0xFF1F1F24));

  /// Le trait neutre de l'enseignant : un ardoise sombre, lisible sur la page
  /// claire, distinct du noir du nuancier.
  static const AppInkColor ardoise = AppInkColor(Color(0xFF3A3A4A));
  static const AppInkColor bleu = AppInkColor(Color(0xFF1F5BD6));
  static const AppInkColor turquoise = AppInkColor(Color(0xFF00756A));
  static const AppInkColor orange = AppInkColor(Color(0xFFB83E0B));
  static const AppInkColor rose = AppInkColor(Color(0xFFB0175F));
  static const AppInkColor marron = AppInkColor(Color(0xFF7A4A1E));

  // La page suit le theme de celui qui regarde. Meme teinte, plus claire,
  // choisie au rendu ; la couleur enregistree ne change pas. Ratios sur la page
  // sombre (surfaceRaised
  // 272734) : noir 13,0 ; ardoise 10,4 ; bleu 6,0 ; turquoise 8,4 ; orange 7,1
  // ; rose 5,9 ; marron 7,9.
  static const AppInkColor noirSombre = AppInkColor(Color(0xFFF2F0F7));
  static const AppInkColor ardoiseSombre = AppInkColor(Color(0xFFD9D7E6));
  static const AppInkColor bleuSombre = AppInkColor(Color(0xFF82A5ED));
  static const AppInkColor turquoiseSombre = AppInkColor(Color(0xFF5CD6CB));
  static const AppInkColor orangeSombre = AppInkColor(Color(0xFFF79E78));
  static const AppInkColor roseSombre = AppInkColor(Color(0xFFEE81B4));
  static const AppInkColor marronSombre = AppInkColor(Color(0xFFE3B68C));

  // L'orange du SURLIGNEUR en sombre. L'encre `orangeSombre` (saumon clair) a
  // 32 % sur la page sombre sortait un brun terne ; cette teinte, plus saturee,
  // posee a 50 %, reste un orange franc et garde le texte lisible (4,5:1,
  // `nuancier_trait_test`).
  static const AppInkColor orangeSurligneurSombre = AppInkColor(
    Color(0xFFFFA040),
  );
}

/// Les lumieres du halo du cercle Compte. **Seule exception au branding** : des
/// couleurs vives, ici et nulle part ailleurs ; identiques dans les deux themes
/// (le clair renforce l'intensite, `HaloCompte`). Les teintes de chaque etat
/// sont voisines ; les etats se distinguent aussi par la vitesse, la pastille
/// et le nom lu, jamais par la couleur seule. Le rouge est sombre, le bleu ne
/// bouge presque pas.
abstract final class CouleursHalo {
  /// La lumiere qui tourne autour d'une carte n'a qu'une fraction de l'opacite
  /// du cercle Compte, en une seule couche dans les deux themes. Le cercle
  /// Compte garde la sienne.
  static const double intensiteCarte = 0.45;

  /// Urgent : rouge, orange et magenta.
  static const AppHaloColor urgent = AppHaloColor(
    <Color>[
      Color(0xFFFF1F3D),
      Color(0xFFFF7A1A),
      Color(0xFFFF2D9A),
      Color(0xFFFF1F3D),
      Color(0x26FF1F3D),
      Color(0xFFFF7A1A),
      Color(0xFFFF1F3D),
    ],
    <double>[0, 1 / 6, 130 / 360, 175 / 360, 250 / 360, 320 / 360, 1],
    pastille: AppColorPair(
      background: Color(0xFFE0122B),
      onBackground: Color(0xFFFFFFFF),
    ),
    lueur: AppShadowColor(Color(0xFFFF283C)),
  );

  /// Nouveau, a lire : bleu, cyan et violet.
  static const AppHaloColor nouveau = AppHaloColor(
    <Color>[
      Color(0xFF2F7BFF),
      Color(0xFF22D3EE),
      Color(0xFF8B5CF6),
      Color(0x262F7BFF),
      Color(0xFF2F7BFF),
    ],
    <double>[0, 70 / 360, 150 / 360, 240 / 360, 1],
    pastille: AppColorPair(
      background: Color(0xFF1F5BD6),
      onBackground: Color(0xFFFFFFFF),
    ),
    lueur: AppShadowColor(Color(0xFF2F7BFF)),
  );

  /// A preparer : orange, ambre et corail. La pastille est sombre a icone
  /// blanche, comme l'urgence, dont elle se distingue par la teinte, la vitesse
  /// (un seul tour qui ralentit) et le texte de l'ecran qui la porte.
  static const AppHaloColor aPreparer = AppHaloColor(
    <Color>[
      Color(0xFFFF8A00),
      Color(0xFFFFB020),
      Color(0xFFFF6A3D),
      Color(0x26FF8A00),
      Color(0xFFFF8A00),
    ],
    <double>[0, 70 / 360, 150 / 360, 240 / 360, 1],
    pastille: AppColorPair(
      background: Color(0xFFC2410C),
      onBackground: Color(0xFFFFFFFF),
    ),
    lueur: AppShadowColor(Color(0xFFFF8A00)),
  );

  /// Salle ouverte, a rejoindre : vert, menthe et citron, sans creux (la
  /// lumiere respire, elle ne tourne pas). La pastille est **claire** a icone
  /// sombre, quand celle de l'urgence est sombre a icone blanche : rouge et
  /// vert se distinguent aussi par la clarte, pour un daltonien.
  static const AppHaloColor salle = AppHaloColor(
    <Color>[
      Color(0xFF22C55E),
      Color(0xFF34D399),
      Color(0xFFA3E635),
      Color(0xFF22C55E),
    ],
    <double>[0, 1 / 3, 2 / 3, 1],
    pastille: AppColorPair(
      background: Color(0xFF86EFAC),
      onBackground: Color(0xFF052E16),
    ),
    lueur: AppShadowColor(Color(0xFF22C55E)),
  );

  /// VISAGES : la lumiere de celui qui parle, dans son cadre. Les lilas de la
  /// marque deja dans la palette (`#BA98FB` accent plein sombre, `#DCCAFD`
  /// action douce, `#C9AEFF` encre d'accent sombre, `#8652E6` violet du logo) :
  /// **moins fonce** que l'ancien anneau, aucune valeur nouvelle. Le creux
  /// transparent rend la rotation lisible, comme pour le cercle Compte. Pas de
  /// pastille : la parole se dit aussi par le libelle lu « parle » du cadre.
  static const AppHaloColor parole = AppHaloColor(
    <Color>[
      Color(0xFFBA98FB),
      Color(0xFFDCCAFD),
      Color(0xFF8652E6),
      Color(0x26C9AEFF),
      Color(0xFFBA98FB),
    ],
    <double>[0, 80 / 360, 160 / 360, 250 / 360, 1],
    pastille: AppColorPair(
      background: Color(0xFFBA98FB),
      onBackground: Color(0xFF25113F),
    ),
    lueur: AppShadowColor(Color(0xFFBA98FB)),
  );
}

/// Les couvertures des supports (lot SUPPORTS-ETAGERE, directeur, 11/11/2026 :
/// « brander les couvertures aux styles et couleurs de l'academie ; le Coran,
/// lui, doit avoir une couverture standard »). **Identiques en clair et en
/// sombre** : une couverture est un objet, un livre pose sur l'etagere, elle ne
/// change pas avec le theme (comme [AppPaletteCarte]).
abstract final class AppCouleursCouverture {
  /// La couverture du Coran, **aux couleurs de l'academie** (directeur,
  /// 11/11/2026 : « la couleur de la couverture doit etre la couleur de la
  /// marque, la couleur de l'academie, pas autre chose ») : le violet profond
  /// de la marque (`#4E2983`, M-32), qu'aucun autre support ne porte, et le
  /// titre arabe en blanc (10,6:1). Aucune valeur nouvelle.
  static const AppColorPair coran = AppColorPair(
    background: Color(0xFF4E2983),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Les autres livres, puis les documents : le fond et l'encre du titre, **les
  /// memes que dans leurs images** (`web/livres/couvertures/`, `cadres/`), en
  /// clair comme en sombre. Tous viennent des encres d'identite de la palette ;
  /// un document ne porte jamais la couleur d'un livre. Le titre s'y lit a 5:1
  /// au moins (`test/widgets/couverture_document_test.dart`).
  ///
  /// Juz 'Amma en grands mots.
  static const AppColorPair lavande = AppColorPair(
    background: Color(0xFFDCCAFD),
    onBackground: Color(0xFF4E2983),
  );

  /// Apprendre a lire.
  static const AppColorPair terre = AppColorPair(
    background: Color(0xFFA44422),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Les ablutions.
  static const AppColorPair eau = AppColorPair(
    background: Color(0xFF1F6B97),
    onBackground: Color(0xFFFFFFFF),
  );

  /// La priere.
  static const AppColorPair vert = AppColorPair(
    background: Color(0xFF197A5A),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Les invocations quotidiennes.
  static const AppColorPair roi = AppColorPair(
    background: Color(0xFF2444AE),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Un texte, un PDF, une lecon.
  static const AppColorPair prune = AppColorPair(
    background: Color(0xFF78194C),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Une image.
  static const AppColorPair olive = AppColorPair(
    background: Color(0xFF547217),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Un enregistrement.
  static const AppColorPair magenta = AppColorPair(
    background: Color(0xFFA92385),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Une video.
  static const AppColorPair nuit = AppColorPair(
    background: Color(0xFF0C0C3B),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Un lien.
  static const AppColorPair or = AppColorPair(
    background: Color(0xFF737318),
    onBackground: Color(0xFFFFFFFF),
  );
}

/// VT-F : les quatre moments de la journee, chez la famille.
enum MomentDuJour {
  /// De 5 h a midi.
  matin,

  /// De midi a 17 h.
  apresMidi,

  /// De 17 h a 20 h.
  soir,

  /// De 20 h a 5 h.
  nuit,
}

/// VT-F : la teinte d'un moment de la journee (fond, encre, pastille).
@immutable
class AppMoment {
  /// Cree une teinte.
  const AppMoment({
    required this.fond,
    required this.encre,
    required this.pastille,
  });

  /// Le fond du panneau.
  final Color fond;

  /// L'encre posee sur le fond.
  final Color encre;

  /// La pastille d'un jour.
  final Color pastille;
}

/// LOT 7 (plan maitre du 13/12/2026, inventaire 59 a 62) : la palette des
/// fiches a imprimer et de leur story, celle des affiches validees le
/// 29/11/2026 (competence `affiches-rewayah`, section B) : violet, lavande,
/// violet profond, encre, blanc, en aplats, jamais de degrade.
///
/// **Une fiche est une image, pas un ecran** (comme [AppPaletteCarte]) : elle
/// ne suit ni le theme ni la taille de texte, ces valeurs sont donc les memes
/// en clair et en sombre et ne sont pas dans [AppPalette]. Aucune valeur
/// nouvelle : les cinq teintes sont deja celles de la carte de partage et de
/// Praxis.
///
/// Contrastes (mesures par `test/features/fiche_partage/fiche_partage_test.dart`) :
/// l'encre, le violet profond et le violet sur le papier blanc passent 4,5:1 ;
/// sur le fond violet de la story, seul le blanc porte du texte courant, la
/// lavande ne pose que les bandes et les grands mots.
abstract final class AppPaletteFiche {
  /// Le papier : la feuille A4, la plaque du QR.
  static const AppColorPair papier = AppColorPair(
    background: Color(0xFFFFFFFF),
    onBackground: Color(0xFF110E20),
  );

  /// Le violet de marque : le fond de la story, le texte qui appuie sur la
  /// feuille.
  static const AppColorPair violet = AppColorPair(
    background: Color(0xFF8652E6),
    onBackground: Color(0xFFFFFFFF),
  );

  /// La lavande : la bande de la situation, le billet du QR, les filets des
  /// tableaux.
  static const AppColorPair lavande = AppColorPair(
    background: Color(0xFFDCCAFD),
    onBackground: Color(0xFF110E20),
  );

  /// Le violet profond : le pied de page a medaillon, les titres de section.
  static const AppColorPair violetProfond = AppColorPair(
    background: Color(0xFF4E2983),
    onBackground: Color(0xFFFFFFFF),
  );

  /// L'encre comme fond : la carte de membre de la direction.
  static const AppColorPair encre = AppColorPair(
    background: Color(0xFF110E20),
    onBackground: Color(0xFFFFFFFF),
  );

  /// Les deux violets des arches en profondeur du modele final des papiers
  /// (directeur, 02/01/2027).
  static const AppColorPair archeSombre = AppColorPair(
    background: Color(0xFF7E49E2),
    onBackground: Color(0xFFFFFFFF),
  );

  /// L'arche la plus profonde.
  static const AppColorPair archeProfonde = AppColorPair(
    background: Color(0xFF6538E4),
    onBackground: Color(0xFFFFFFFF),
  );

  /// L'encre douce posee sur le violet profond (les reseaux, la mention).
  static const AppInkColor lavandeSurProfond = AppInkColor(Color(0xFFDCCAFD));

  /// Le violet profond comme encre, sur le papier (titres de section, perforation).
  static const AppInkColor encreProfonde = AppInkColor(Color(0xFF4E2983));

  /// Le violet comme encre, sur le papier (la phrase de la situation).
  static const AppInkColor encreViolette = AppInkColor(Color(0xFF8652E6));

  /// La lavande comme trait (filets des tableaux, perforation du billet).
  static const AppInkColor trait = AppInkColor(Color(0xFFDCCAFD));

  /// La silhouette lointaine de mosquee sous le texte de la feuille A4 : un
  /// lavande a peine teinte, pour l'impression seulement (jamais dans
  /// l'application). Le texte garde son encre.
  static const AppColorPair silhouettePapier = AppColorPair(
    background: Color(0xFFF8F4FF),
    onBackground: Color(0xFF110E20),
  );

  /// La meme silhouette sous le texte de la story : un violet a peine plus
  /// sombre que le fond, ce qui garde (et renforce) le contraste du blanc.
  static const AppColorPair silhouetteViolet = AppColorPair(
    background: Color(0xFF7D48DE),
    onBackground: Color(0xFFFFFFFF),
  );

  /// La palette d'un portrait sur la fiche : la claire, quel que soit le
  /// theme de l'ecran (la fiche est sur papier ; une image exportee ne suit
  /// pas le theme).
  static AppPalette get portrait => AppPalette.claire();
}

/// Les couleurs de la scene du jeu « Les points » : celles de la maquette que
/// le directeur a vue le 22/12/2026 (`outils/supports-vivants/moteur/scene.ts`,
/// branche `claude/supports-vivants`), une scene par age.
///
/// **La scene est un dessin** : comme une page de livre ou la carte de partage,
/// elle garde ses couleurs dans les deux themes. C'est l'age qui les choisit :
/// [mer] pour un enfant, [nuit] pour un adolescent, [jour] pour un adulte. Ces
/// valeurs sont posees ici parce que ce fichier est le seul a porter des couleurs
/// litterales.
enum AppPaletteJeu {
  /// Un enfant : la mer, ses nuages et son soleil.
  mer(
    ciel: AppColorPair(
      background: Color(0xFF8652E6),
      onBackground: Color(0xFFFFFFFF),
    ),
    sol: AppColorPair(
      background: Color(0xFF4E2983),
      onBackground: Color(0xFFFFFFFF),
    ),
    fond: <Color>[
      Color(0xFF7443D6),
      Color(0xFF6636C6),
      Color(0xFF5A2FB0),
      Color(0xFFA07AF0),
      Color(0xFF9A6CF0),
      Color(0xFF61379F),
    ],
    lettre: Color(0xFFFFFFFF),
    point: Color(0xFFFFFFFF),
    accent: AppColorPair(
      background: Color(0xFFDCCAFD),
      onBackground: Color(0xFF110E20),
    ),
    bilal: AppColorPair(
      background: Color(0xFF6538E4),
      onBackground: Color(0xFFFFFFFF),
    ),
  ),

  /// Un adolescent : de grandes arches, la nuit.
  nuit(
    ciel: AppColorPair(
      background: Color(0xFF1C1130),
      onBackground: Color(0xFFFFFFFF),
    ),
    sol: AppColorPair(
      background: Color(0xFF120A22),
      onBackground: Color(0xFFFFFFFF),
    ),
    fond: <Color>[Color(0xFF25153F), Color(0xFF221339)],
    lettre: Color(0xFFFFFFFF),
    point: Color(0xFFDCCAFD),
    accent: AppColorPair(
      background: Color(0xFFBA98FB),
      onBackground: Color(0xFF110E20),
    ),
    bilal: AppColorPair(
      background: Color(0xFF5B34B4),
      onBackground: Color(0xFFFFFFFF),
    ),
  ),

  /// Un adulte : les memes arches, en clair.
  jour(
    ciel: AppColorPair(
      background: Color(0xFFF8F7FA),
      onBackground: Color(0xFF110E20),
    ),
    sol: AppColorPair(
      background: Color(0xFFE7DCF8),
      onBackground: Color(0xFF110E20),
    ),
    fond: <Color>[Color(0xFFF1EAFB), Color(0xFFF4EFFB)],
    lettre: Color(0xFF110E20),
    point: Color(0xFF8652E6),
    accent: AppColorPair(
      background: Color(0xFF6538E4),
      onBackground: Color(0xFFFFFFFF),
    ),
    bilal: AppColorPair(
      background: Color(0xFF4E2983),
      onBackground: Color(0xFFFFFFFF),
    ),
  );

  const AppPaletteJeu({
    required this.ciel,
    required this.sol,
    required this.fond,
    required this.lettre,
    required this.point,
    required this.accent,
    required this.bilal,
  });

  /// Le fond de la scene, et l'encre lisible dessus.
  final AppColorPair ciel;

  /// Le sol, ou se tiennent Bilal et Khadija.
  final AppColorPair sol;

  /// Le decor : trois vagues, le soleil, les nuages et le bord du quai ; ou la
  /// grande arche et ses voisines.
  final List<Color> fond;

  /// Une lettre.
  final Color lettre;

  /// Un point qui attend sa lettre.
  final Color point;

  /// Le nom d'une lettre, et ce qui la met en avant.
  final AppColorPair accent;

  /// Ce que dit Bilal, en violet ; Khadija parle en lavande ([khadija]).
  final AppColorPair bilal;

  /// Ce que dit Khadija : la lavande de la marque ; sur le sol clair des
  /// adultes, celle de son arche, pour que la bulle s'en detache.
  AppColorPair get khadija => this == jour
      ? const AppColorPair(
          background: archeKhadija,
          onBackground: Color(0xFF110E20),
        )
      : lavande;

  /// La lavande de la marque, et l'encre.
  static const AppColorPair lavande = AppColorPair(
    background: Color(0xFFDCCAFD),
    onBackground: Color(0xFF110E20),
  );

  /// L'arche de Bilal.
  static const Color archeBilal = Color(0xFF6538E4);

  /// L'arche de Khadija.
  static const Color archeKhadija = Color(0xFFC9AEFF);

  /// Le phare de la fin : la nuit, la mer, le quai et son bord, les pierres
  /// claires et les pierres violettes, une fenetre allumee, la grande lampe.
  static const List<Color> phare = <Color>[
    Color(0xFF2B1B5E),
    Color(0xFF211248),
    Color(0xFF46308A),
    Color(0xFF7A5BD0),
    Color(0xFFFBF8FF),
    Color(0xFFA07AF0),
    Color(0xFFFFD166),
    Color(0xFFFFF0BF),
  ];
}
