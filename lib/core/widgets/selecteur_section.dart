import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart' show echelleMinimaleLisible;
import '../theme/app_gabarit.dart';
import '../theme/app_spacing.dart';
import 'controle_segmente.dart';
import 'menu_filtre.dart';

/// Comment [SelecteurSection] rend ses sections, choisi selon leur nombre et la
/// place disponible.
enum ModeSelecteurSection {
  /// Un controle segmente a la largeur de son parent : tous les libelles sont
  /// visibles, un libelle trop long passe a la ligne (telephone, jusqu'a
  /// quatre sections).
  segmenteComplet,

  /// Un controle segmente a sa largeur naturelle, aligne au debut : les
  /// sections tiennent en ligne sur tablette et ordinateur.
  segmenteNaturel,

  /// Un menu deroulant qui affiche la section courante et propose la liste
  /// complete au toucher (cinq sections et plus sur telephone, ou des
  /// libelles qui ne tiennent pas).
  menu,
}

/// **Le seul selecteur de section de l'application** : il remplace les rangees
/// d'onglets qui defilent, les rangees de pilules qui defilent et les groupes
/// de puces qui servent a changer de section.
///
/// Pourquoi (revue du directeur, 01/10/2026, ONGLETS-1) : une rangee qui
/// defile ressemble a des diapositives, on ne devine pas qu'elle cache des
/// sections et on doit defiler de gauche a droite pour les atteindre. La regle
/// est celle des referentiels :
///
///   * **jusqu'a quatre sections sur telephone** : controle segmente, tout est
///     visible d'un coup d'oeil, sans defilement ([ControleSegmente]) ;
///   * **cinq sections et plus sur telephone** : un menu deroulant
///     ([MenuFiltre] en mode `selecteurDeSection`) qui affiche la section
///     courante et ouvre la liste complete au toucher ;
///   * **tablette et ordinateur** : les sections restent en ligne tant
///     qu'elles tiennent (sept au plus), sinon le menu prend le relais ;
///   * **plus de sept sections** : la page est trop chargee, on la signale (le
///     composant rend alors un menu, jamais une rangee qui defile).
///
/// La bascule est automatique : elle mesure les libelles au texte agrandi
/// (`TextScaler`), donc a 200 % un controle qui ne tient plus devient un menu.
/// Jamais de defilement horizontal.
///
/// Ce n'est pas une navigation : le composant rend la main par [onChange], et
/// c'est l'ecran qui decide si le choix change une route
/// (`SousNavigationDomaine`) ou un panneau local.
///
/// Sources : Material Design 3, « Tabs » et « Segmented buttons » (m3.material.io,
/// consulte le 02/10/2026) ; Apple Human Interface Guidelines, « Tab bars » et
/// « Segmented controls » (developer.apple.com/design/human-interface-guidelines,
/// consulte le 02/10/2026) ; `docs/current/REVUE-DIRECTEUR-2026-10.md`.
class SelecteurSection<T> extends StatelessWidget {
  /// Cree un selecteur de section.
  const SelecteurSection({
    required this.libelle,
    required this.sections,
    required this.valeur,
    required this.onChange,
    this.menuAuContenu = false,
    this.iconesEnRepli = false,
    this.epouseSegments = false,
    super.key,
  });

  /// Les icones des sections ne se montrent qu'a l'etroit (320, texte agrandi),
  /// a la place du menu deroulant ; ailleurs, les libelles seuls. Faux par
  /// defaut : rien ne change ailleurs.
  final bool iconesEnRepli;

  /// Option : en mode segmente naturel, sous une contrainte lache, le selecteur
  /// et sa cle epousent leurs segments au lieu de s'etirer ; de meme en menu
  /// quand [menuAuContenu] est vrai (le choix de vue d'une `RangeeCommandes`).
  /// Faux par defaut : aucun autre ecran ne change.
  final bool epouseSegments;

  /// Mode opt-in : en menu, le declencheur prend la largeur de son plus long
  /// libelle, et non toute la rangee. Faux par defaut : les autres pages ne
  /// changent pas.
  final bool menuAuContenu;

  /// Le nom du groupe de sections (« Sections de la pedagogie »), annonce par
  /// le lecteur d'ecran et porte par l'infobulle du menu.
  final String libelle;

  /// Les sections, dans l'ordre d'affichage : deux au moins, sept au plus.
  final List<Segment<T>> sections;

  /// La section courante.
  final T valeur;

  /// Rappele avec la valeur d'une section qu'on choisit.
  final ValueChanged<T> onChange;

  /// Nombre maximal de sections en controle segmente sur telephone.
  static const int maxSegmentsTelephone = 4;

  /// Nombre maximal de sections en ligne sur tablette et ordinateur. Au-dela,
  /// la page doit etre decoupee : on la signale, on ne la decoupe pas ici.
  static const int maxSectionsEnLigne = 7;

  /// Largeur horizontale d'un segment hors texte : 4 de piste + 12 de
  /// remplissage de chaque cote.
  static const double _margeSegment = 2 * (AppSpacing.xs + AppSpacing.md);

  /// Le mode retenu, fonction pure du nombre de sections, de la largeur
  /// disponible et de la largeur des libelles (au texte agrandi).
  ///
  /// [largeurLibelleMax] : le libelle le plus long sur une seule ligne.
  /// [largeurMotMax] : le mot le plus long de tous les libelles (ce qu'aucun
  /// retour a la ligne ne peut raccourcir).
  static ModeSelecteurSection decider({
    required int nombre,
    required double largeur,
    required double largeurLibelleMax,
    required double largeurMotMax,
    double margeSegment = _margeSegment,
  }) {
    if (nombre > maxSectionsEnLigne) return ModeSelecteurSection.menu;
    final bool telephone = largeur < AppGabarit.seuilTablette;
    final double largeurNaturelle = nombre * (largeurLibelleMax + margeSegment);
    final bool enUneLigne = largeurNaturelle <= largeur;

    if (telephone) {
      if (nombre > maxSegmentsTelephone) return ModeSelecteurSection.menu;
      // Quatre au plus : tout est visible, un libelle peut passer a la ligne
      // a condition que le plus long mot tienne dans sa part de largeur.
      return nombre * (largeurMotMax + margeSegment) <= largeur
          ? ModeSelecteurSection.segmenteComplet
          : ModeSelecteurSection.menu;
    }
    if (enUneLigne) return ModeSelecteurSection.segmenteNaturel;
    if (nombre <= maxSegmentsTelephone &&
        nombre * (largeurMotMax + margeSegment) <= largeur) {
      return ModeSelecteurSection.segmenteComplet;
    }
    return ModeSelecteurSection.menu;
  }

  /// Hors du libelle, le declencheur du menu de section (`MenuFiltre`) :
  /// son rembourrage, l'ecart et le chevron, sa bordure.
  static const double _margeMenu =
      2 * AppSpacing.lg + AppSpacing.xs + AppSpacing.lg + 2;

  /// Toute la rangee, ou (opt-in) la largeur du plus long libelle, bornee
  /// par la rangee.
  Widget _largeurMenu(double disponible, double libelleMax, Widget menu) {
    if (!menuAuContenu) return SizedBox(width: double.infinity, child: menu);
    final double largeur = libelleMax + _margeMenu;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: epouseSegments ? 1 : null,
      child: SizedBox(
        width: largeur < disponible ? largeur : disponible,
        child: menu,
      ),
    );
  }

  /// La largeur d'un texte sur une ligne, au style des sections et au texte de
  /// l'usager.
  static double _mesurer(BuildContext context, String texte) {
    final TextPainter peintre = TextPainter(
      text: TextSpan(
        text: texte,
        style: Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double largeur = peintre.width.ceilToDouble();
    peintre.dispose();
    return largeur;
  }

  /// La pastille du nombre tient sur la ligne du libelle.
  static double _pastille(BuildContext context, Segment<Object?> section) =>
      section.aUnCompteur
      ? _mesurer(context, '${section.compteur}') + AppSpacing.lg
      : 0;

  /// Le libelle le plus long, sa pastille comprise, sur une seule ligne.
  static double _libelleMax(
    BuildContext context,
    List<Segment<Object?>> sections,
  ) {
    double plusLong = 0;
    for (final Segment<Object?> section in sections) {
      final double entier =
          _mesurer(context, section.libelle) + _pastille(context, section);
      if (entier > plusLong) plusLong = entier;
    }
    return plusLong;
  }

  /// La largeur qu'il faut a [sections] pour tenir chacune sur une ligne : une
  /// rangee qui partage sa place avec d'autres commandes la leur garde d'abord.
  static double largeurEnLigne(
    BuildContext context,
    List<Segment<Object?>> sections,
  ) => sections.length * (_libelleMax(context, sections) + _margeSegment);

  @override
  Widget build(BuildContext context) {
    assert(sections.length >= 2, 'Un selecteur de section a deux sections.');
    double mesurer(String texte) => _mesurer(context, texte);

    final double libelleMax = _libelleMax(context, sections);
    double motMax = 0;
    for (final Segment<T> section in sections) {
      if (section.aUnCompteur) {
        // La pastille tient sur la ligne du libelle, qui ne passe plus a la
        // ligne : tout le libelle compte comme un mot.
        final double pastille = _pastille(context, section);
        // Le libelle a pastille se reduit au besoin (jamais sous 0,85,
        // `TexteSansCoupure`) pour tenir sur sa ligne.
        final double reduit =
            mesurer(section.libelle) * echelleMinimaleLisible + pastille;
        if (reduit > motMax) motMax = reduit;
        continue;
      }
      for (final String mot in section.libelle.split(RegExp(r'\s+'))) {
        final double largeurMot = mesurer(mot);
        if (largeurMot > motMax) motMax = largeurMot;
      }
    }
    final List<Segment<T>> visibles = iconesEnRepli
        ? <Segment<T>>[for (final Segment<T> s in sections) s.sansIcone()]
        : sections;
    // Une icone au-dessus du libelle ne change pas la largeur ; la marge de
    // `ControleSegmente` est comptee dans `_margeSegment`.

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final double disponible = contraintes.maxWidth.isFinite
            ? contraintes.maxWidth
            : MediaQuery.sizeOf(context).width;
        final ModeSelecteurSection mode = decider(
          nombre: sections.length,
          largeur: disponible,
          largeurLibelleMax: libelleMax,
          largeurMotMax: motMax,
          // Un libelle a pastille tient sur une ligne ; sa marge est celle que
          // `ControleSegmente` peint vraiment (4 de piste et 8 de marge
          // interieure de chaque cote).
          margeSegment: sections.any((Segment<T> s) => s.aUnCompteur)
              ? 2 * (AppSpacing.xs + AppSpacing.sm)
              : _margeSegment,
        );

        return Semantics(
          container: true,
          label: libelle,
          child: switch (mode) {
            // Quatre sections au plus, qui portent TOUTES une icone, et dont
            // les mots ne tiennent pas : les icones seules, jamais un menu sans
            // icone (le nom reste lu et en infobulle). Sans icone, rien ne
            // change : le menu.
            ModeSelecteurSection.menu
                when sections.length <= maxSegmentsTelephone &&
                    sections.every((Segment<T> s) => s.icone != null) =>
              ControleSegmente<T>(
                segments: sections,
                valeur: valeur,
                onChange: onChange,
                iconesSeules: true,
                // Le mot court sous l'icone des qu'il tient pour toutes les
                // sections ; sinon l'icone seule.
                motsCourts: _motsCourtsTiennent(context, disponible),
              ),
            ModeSelecteurSection.menu => _largeurMenu(
              disponible,
              libelleMax,
              MenuFiltre<T>(
                libelle: libelle,
                valeur: valeur,
                selecteurDeSection: true,
                entrees: <EntreeFiltre<T>>[
                  for (final Segment<T> s in sections)
                    EntreeFiltre<T>(valeur: s.valeur, libelle: s.libelle),
                ],
                onChoix: (T? choix) {
                  if (choix != null && choix != valeur) onChange(choix);
                },
              ),
            ),
            ModeSelecteurSection.segmenteComplet => _segmente(visibles),
            // `epouseSegments` : sous une contrainte lache, le selecteur (et
            // sa cle) epouse ses segments au lieu de s'etirer ; sous une
            // contrainte serree (une colonne etiree), rien ne change.
            ModeSelecteurSection.segmenteNaturel => Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: epouseSegments ? 1 : null,
              child: SizedBox(
                width: sections.length * (libelleMax + _margeSegment),
                child: _segmente(visibles),
              ),
            ),
          },
        );
      },
    );
  }

  bool _motsCourtsTiennent(BuildContext context, double disponible) {
    if (sections.any((Segment<T> s) => s.libelleCourt == null)) return false;
    final TextStyle style = ControleSegmente.styleMotCourt(context);
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    final double part =
        disponible / sections.length - ControleSegmente.margeMotCourt;
    for (final Segment<T> s in sections) {
      final TextPainter peintre = TextPainter(
        text: TextSpan(text: s.libelleCourt, style: style),
        textDirection: Directionality.of(context),
        textScaler: echelle,
        maxLines: 1,
      )..layout();
      final double largeur = peintre.width;
      peintre.dispose();
      if (largeur * ControleSegmente.reductionMotCourt > part) return false;
    }
    return true;
  }

  Widget _segmente(List<Segment<T>> segments) => ControleSegmente<T>(
    segments: segments,
    valeur: valeur,
    onChange: onChange,
  );
}
