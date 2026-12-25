import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show BoxHitTestResult, HitTestEntry, RenderMetaData;

import '../../core/coran/service_coran.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_coran/layout_madina_15.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/tc_coran/port_layout_mushaf.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/rosace_verset.dart';
import 'cadre_ornement.dart';

/// La cle de la ligne [numero] d'une page (tests, captures).
ValueKey<String> cleLigneMadina15(int numero) =>
    ValueKey<String>('$_prefixeLigne$numero');

const String _prefixeLigne = 'madina15-ligne-';

/// Le corps de police sur lequel toute la page est composee, puis mise a
/// l'echelle du cadre. Une page est un dessin : sa taille vient de la largeur
/// du cadre, jamais de l'echelle de texte du systeme.
const double _tailleBase = 100;

/// L'ecart minimal entre deux mots, en fraction du corps (la largeur d'un
/// espace de l'edition).
const double _ecartMinimal = 0.22;

/// Le diametre d'une rosace de verset, en fraction du corps.
const double _diametreRosace = 0.9;

/// La hauteur d'une ligne, en fraction du corps.
const double _hauteurLigne = 1.95;

/// Une ligne de texte, avec ses mots et ses rosaces, mesuree au corps de base.
@immutable
class LigneMesureeMadina15 {
  const LigneMesureeMadina15._({
    required this.ligne,
    required this.elements,
    required this.largeurNaturelle,
  });

  /// La ligne de la mise en page.
  final SectionLigne ligne;

  /// Ses elements, de droite a gauche.
  final List<ElementLigneMadina15> elements;

  /// Sa largeur au corps de base, avec l'ecart minimal entre les mots.
  final double largeurNaturelle;
}

/// Un mot ou une rosace de verset, avec le verset auquel il appartient.
@immutable
class ElementLigneMadina15 {
  const ElementLigneMadina15._({
    required this.largeur,
    required this.verset,
    this.mot,
    this.numeroRosace,
  });

  /// Sa largeur au corps de base.
  final double largeur;

  /// Le verset (`sourate:rang`), pour le surlignage.
  final String verset;

  /// Le mot, ou `null` pour une rosace.
  final String? mot;

  /// Le numero du verset, pour une rosace.
  final int? numeroRosace;
}

/// Un signe de pause ou de repere de lecture (petites ligatures hautes
/// U+06D6 a U+06DC, marque de quart de hizb U+06DE, sajda U+06E9).
bool estSigneDeLecture(int rune) =>
    (rune >= 0x06D6 && rune <= 0x06DC) || rune == 0x06DE || rune == 0x06E9;

/// Les segments d'un mot, ses signes de lecture dans l'encre [accent] et le
/// reste dans celle du style de la page. Un mot sans signe reste d'un bloc.
///
/// Scinder au signe ne change ni la largeur ni le dessin : verifie pixel pour
/// pixel sur soixante mots a signes de pause, la forme jointe est identique.
@visibleForTesting
List<InlineSpan> signesEnAccent(String mot, AppInkColor accent) {
  if (!mot.runes.any(estSigneDeLecture)) {
    return <InlineSpan>[TextSpan(text: mot)];
  }
  final List<InlineSpan> segments = <InlineSpan>[];
  final StringBuffer courant = StringBuffer();
  bool signe = false;
  void vider() {
    if (courant.isEmpty) return;
    segments.add(
      TextSpan(
        text: courant.toString(),
        style: signe ? accent.applyTo(const TextStyle()) : null,
      ),
    );
    courant.clear();
  }

  for (final int r in mot.runes) {
    final bool est = estSigneDeLecture(r);
    if (est != signe) {
      vider();
      signe = est;
    }
    courant.writeCharCode(r);
  }
  vider();
  return segments;
}

/// Le style du texte de la page au corps de base.
TextStyle styleTexteMadina15(Color encre) =>
    AppTypography.mushaf15L(taille: _tailleBase).copyWith(color: encre);

/// Mesure les lignes de texte d'une page au corps de base. Une mesure par
/// mot : la justification repartit ensuite l'espace restant entre les mots.
@visibleForTesting
List<LigneMesureeMadina15> mesurerLignesMadina15(
  List<SectionLigne> lignes,
  TextStyle style, {
  Map<String, double>? largeurs,
}) {
  double largeurMot(String mot) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: mot, style: style),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
    )..layout();
    final double l = tp.width;
    tp.dispose();
    return l;
  }

  final Map<String, double> memo = largeurs ?? <String, double>{};
  return <LigneMesureeMadina15>[
    for (final SectionLigne l in lignes)
      if (l.type == TypeLigneMushaf.texte)
        () {
          final List<ElementLigneMadina15> elements = <ElementLigneMadina15>[];
          for (final SegmentVersetLigne s in l.segments) {
            final String cle = '${s.sourate}:${s.ayah}';
            for (final String mot in s.texte.split(' ')) {
              if (mot.isEmpty) continue;
              elements.add(
                ElementLigneMadina15._(
                  largeur: memo.putIfAbsent(mot, () => largeurMot(mot)),
                  verset: cle,
                  mot: mot,
                ),
              );
            }
            if (s.termineLAyah) {
              elements.add(
                ElementLigneMadina15._(
                  largeur: _tailleBase * _diametreRosace,
                  verset: cle,
                  numeroRosace: s.ayah,
                ),
              );
            }
          }
          final double somme = elements.fold<double>(
            0,
            (double a, ElementLigneMadina15 e) => a + e.largeur,
          );
          return LigneMesureeMadina15._(
            ligne: l,
            elements: elements,
            largeurNaturelle:
                somme + (elements.length - 1) * _tailleBase * _ecartMinimal,
          );
        }(),
  ];
}

/// Les mesures des pages, gardees hors des ecrans.
///
/// Mesurer une page, c'est mesurer chacun de ses mots (un `TextPainter` par
/// mot, une centaine par page). Avant ce lot, la mesure vivait dans l'etat de
/// chaque [PageMadina15] : la page qui entre dans le feuilletage (le `PageView`
/// monte la page N+2 des le premier point du glisser) se mesurait pendant le
/// geste, dans l'image meme ou la page devait suivre le doigt (mesure dans un
/// navigateur, 10/12 : 30 a 40 ms par page sur un ordinateur, quatre a cinq
/// fois plus sur un telephone).
///
/// Ici, la largeur d'un mot ne depend ni de la page ni de l'encre : elle se
/// garde pour toute la visite (les mots du Coran reviennent d'une page a
/// l'autre), et les mesures d'une page se gardent pour les dernieres pages
/// vues. [preparer] mesure une page voisine a l'avance, quand l'appareil ne
/// fait rien ([PreparationPagesMadina15]).
///
/// **N'est appele qu'une fois la police de l'edition chargee** : une mesure
/// faite avec la police de repli serait fausse et resterait en cache.
abstract final class MesuresMadina15 {
  /// Les pages gardees : la page lue et ses voisines, des deux cotes, avec
  /// de la marge (double page comprise).
  static const int pagesGardees = 16;

  static final Map<String, double> _largeurs = <String, double>{};

  static final Map<
    int,
    ({List<SectionLigne> lignes, List<LigneMesureeMadina15> mesures})
  >
  _pages =
      <
        int,
        ({List<SectionLigne> lignes, List<LigneMesureeMadina15> mesures})
      >{};

  /// Le style de mesure : celui de la page, sans encre (la largeur d'un mot
  /// ne depend pas de sa couleur).
  static final TextStyle _style = AppTypography.mushaf15L(taille: _tailleBase);

  /// Les lignes mesurees de [vue], mesurees ici si elles ne le sont pas.
  static List<LigneMesureeMadina15> de(PageMushafVM vue) {
    final int numero = vue.numero;
    final ({List<SectionLigne> lignes, List<LigneMesureeMadina15> mesures})?
    connue = _pages.remove(numero);
    final List<LigneMesureeMadina15> mesures =
        connue != null && identical(connue.lignes, vue.lignes)
        ? connue.mesures
        : _mesurer(vue);
    // Reposee en dernier : les plus anciennes sortent les premieres.
    _pages[numero] = (lignes: vue.lignes, mesures: mesures);
    while (_pages.length > pagesGardees) {
      _pages.remove(_pages.keys.first);
    }
    return mesures;
  }

  static List<LigneMesureeMadina15> _mesurer(PageMushafVM vue) {
    mesuresFaites++;
    return mesurerLignesMadina15(vue.lignes, _style, largeurs: _largeurs);
  }

  /// Le nombre de pages mesurees depuis le debut (tests : aucune mesure ne
  /// doit tomber dans une image du glisser).
  @visibleForTesting
  static int mesuresFaites = 0;

  /// Vrai quand les mesures de [vue] sont deja faites.
  static bool estPrete(PageMushafVM vue) =>
      identical(_pages[vue.numero]?.lignes, vue.lignes);

  /// Mesure [vue] a l'avance, si elle ne l'est pas deja.
  static void preparer(PageMushafVM vue) {
    if (vue.estMadina15 && !estPrete(vue)) de(vue);
  }

  /// Oublie tout (tests).
  @visibleForTesting
  static void vider() {
    _largeurs.clear();
    _pages.clear();
  }
}

/// La largeur logique d'une page : celle de sa ligne la plus large. Les lignes
/// plus courtes sont justifiees jusqu'a elle, la plus large n'a que l'ecart
/// minimal entre ses mots.
double _largeurDeReference(List<LigneMesureeMadina15> mesures) {
  double plusLarge(Iterable<LigneMesureeMadina15> lignes) => lignes.fold(
    0,
    (double a, LigneMesureeMadina15 m) => math.max(a, m.largeurNaturelle),
  );
  final double pleines = plusLarge(
    mesures.where(
      (LigneMesureeMadina15 m) => !m.ligne.centree && !m.ligne.termineLaSourate,
    ),
  );
  // 2 de plus au corps de base (0,1 %) : la marge qui garde la ligne la plus
  // large de deborder d'un demi-pixel quand le moteur de texte arrondit
  // autrement que la mesure.
  return (pleines > 0 ? pleines : plusLarge(mesures)) + 2;
}

/// La hauteur de l'en-tete de page, en fraction du corps.
const double _hauteurEntete = 0.8;

/// La hauteur du pied de page (le numero), en fraction du corps.
const double _hauteurPied = 0.95;

/// Les espaces verticaux fixes de la page (au-dessus de l'en-tete, entre
/// l'en-tete et le texte, entre le texte et le pied), en fraction du corps.
const double _espacesFixes = 0.25 + 0.3 + 0.3;

/// Ce que la page prend en hauteur en dehors des lignes et du cadre, en
/// fraction du corps.
const double _fixesParCorps = _hauteurEntete + _hauteurPied + _espacesFixes;

/// La marge de papier de chaque cote du texte, en fraction du corps.
const double _margeTexte = 0.3;

/// Jusqu'ou l'interligne peut s'etirer, en rapport de l'interligne naturel,
/// quand la page dispose de plus de hauteur que ses quinze lignes n'en
/// demandent. Au-dela, la page reste centree plutot que de s'espacer.
const double _etirementMax = 1.3;

/// La place du ruban du signet, en part de la largeur : entre le juz et le
/// milieu de la page, que la tete de page laisse libres.
const double _placeRuban = 0.3;

/// La largeur du ruban, en fraction du corps.
const double _largeurRuban = 0.62;

/// Un ruban droit, fendu en bas.
class _FormeRuban extends CustomClipper<Path> {
  const _FormeRuban();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height - size.width / 2)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_FormeRuban ancien) => false;
}

/// La page du Mushaf de Medine, composee d'apres l'edition : quinze lignes
/// (huit pour les pages 1 et 2), chacune justifiee sur la largeur du cadre par
/// une mise a l'echelle homothetique, le cadre de sourate et la basmala
/// centres, une rosace a chaque fin de verset, et les reperes de juz, de hizb
/// et de page, dans un cadre ornemental ([CadreMushaf]).
///
/// **La page remplit la place qu'on lui donne.** Avec une [hauteur], le corps
/// du texte est le plus grand pour lequel la largeur ET la hauteur tiennent :
/// la largeur le fixe d'ordinaire, et l'interligne s'etire (de 30 % au plus)
/// pour que les quinze lignes occupent la hauteur. Sans [hauteur], la page
/// prend sa hauteur naturelle, a la largeur donnee.
///
/// **Aucune couleur n'est ecrite ici** : tout vient de la palette, claire et
/// sombre (surface de l'application, encre du fond, encre d'accent pour les
/// rosaces, violet de marque pour le cadre). La page est un dessin : son
/// echelle ne suit pas celle du texte du systeme, comme celle d'une page
/// imprimee. L'accessibilite passe par un noeud par verset, dont le texte est
/// celui de Tanzil (le corpus de l'application), pas celui de l'edition.
class PageMadina15 extends StatefulWidget {
  /// Cree la page pour [vue], dans une place large de [largeur] et, si elle
  /// est donnee, haute de [hauteur].
  const PageMadina15({
    required this.vue,
    required this.largeur,
    this.hauteur,
    this.versetsSurlignes = const <String>{},
    this.pleineHauteur = false,
    this.papier = false,
    this.bornesEnMarge = false,
    this.onVerset,
    this.reperee = false,
    this.signet = false,
    this.enFace,
    super.key,
  });

  /// La page d'en face, quand deux pages s'ouvrent cote a cote : les deux cadres
  /// ont la meme largeur et le texte le meme corps, comme dans un livre ouvert.
  final PageMushafVM? enFace;

  /// Un ruban en haut de la page : la personne y a pose un signet.
  final bool signet;

  /// La cle du ruban.
  static const Key cleSignet = ValueKey<String>('mushaf-ruban-signet');

  /// La page sur un papier clair (`surfaceRaised`), bord net, sans ombre, et un
  /// cadre ferme sur les quatre cotes. Le lecteur seulement : la salle garde
  /// son parchemin (`surfaceQuran`) et son cadre.
  final bool papier;

  /// La mention du quart de hizb (« نصف الحزب ٤٧ ») dans la marge exterieure,
  /// hors du cadre, a la hauteur de la ligne du signe ۞, au lieu de la tete de
  /// page. Tablette et ordinateur : au telephone, la marge est trop etroite, la
  /// mention reste dans la tete.
  final bool bornesEnMarge;

  /// Un verset touche, avec le rectangle du mot touche (a l'ecran) ; `null` :
  /// la page ne reagit pas au toucher (salle).
  final void Function(String verset, Rect ancre)? onVerset;

  /// Vrai : la page dit ou sont ses versets ([bandesDesVersets]), sans rien
  /// faire du toucher. Vrai d'office avec [onVerset].
  final bool reperee;

  /// S0.2d : la page prend TOUTE la [hauteur] donnee (salle au telephone, « une
  /// page A4 = un ecran de smartphone ») : l'interligne absorbe le reste, sans
  /// la limite d'etirement du lecteur.
  final bool pleineHauteur;

  /// La page, avec des lignes reelles.
  final PageMushafVM vue;

  /// La largeur de la place.
  final double largeur;

  /// La hauteur de la place, ou `null` pour la hauteur naturelle de la page.
  final double? hauteur;

  /// Les versets surlignes, au format `sourate:rang`.
  final Set<String> versetsSurlignes;

  @override
  State<PageMadina15> createState() => _EtatPageMadina15();
}

class _EtatPageMadina15 extends State<PageMadina15> {
  // Les mesures vivent hors de l'etat, preparees a l'avance pour les pages
  // voisines ([MesuresMadina15]).
  List<LigneMesureeMadina15> _lignesMesurees() =>
      MesuresMadina15.de(widget.vue);

  /// MUSHAF-L19 : un toucher sur la page. Le mot touche (son `MetaData`) dit
  /// le verset ; un toucher entre deux mots ne choisit rien.
  ///
  /// Une ecoute pour la page entiere, et pas un `Pressable` par mot : `Pressable`
  /// ne dit pas ou l'on a touche, et cent zones animees par page (un
  /// controleur d'animation, un noeud de focus, une region de souris chacune)
  /// alourdiraient la composition de chaque page, que MUSHAF-FLUIDE garde
  /// legere. Le geste horizontal reste au feuilletage : un glisser n'est
  /// jamais un toucher.
  Offset? _pose;

  void _surToucher(Offset global) {
    final void Function(String verset, Rect ancre)? surVerset = widget.onVerset;
    final RenderObject? racine = context.findRenderObject();
    if (surVerset == null || racine is! RenderBox || !racine.hasSize) return;
    final BoxHitTestResult resultat = BoxHitTestResult();
    racine.hitTest(resultat, position: racine.globalToLocal(global));
    for (final HitTestEntry entree in resultat.path) {
      final Object cible = entree.target;
      if (cible is RenderMetaData && cible.metaData is _VersetTouche) {
        surVerset(
          (cible.metaData as _VersetTouche).verset,
          cible.localToGlobal(Offset.zero) & cible.size,
        );
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Une place nulle, le temps d'une mise en page (cadre qui se monte), ne
    // compose rien : l'echelle serait nulle et l'interligne une division par
    // zero (hauteur NaN).
    final double? hauteurDonnee = widget.hauteur;
    if (widget.largeur <= 0 || (hauteurDonnee != null && hauteurDonnee <= 0)) {
      return const SizedBox.shrink();
    }
    final AppPalette palette = AppPalette.of(context);
    // Le papier est la surface de l'application, l'encre celle de son texte ;
    // sur le papier clair du lecteur, l'encre de ce papier.
    final Color encre = widget.papier
        ? palette.surfaceRaised.onBackground
        : palette.surfaceCanvas.onBackground;
    final PageMushafVM vue = widget.vue;
    final List<LigneMesureeMadina15> mesures = _lignesMesurees();

    final double reference = _largeurDeReference(mesures);
    // Deux pages cote a cote : le cadre de la plus large et le meme corps pour
    // les deux. Le texte garde sa propre largeur, au milieu de son cadre :
    // etire jusqu'a celle d'en face, une quarantaine de lignes du Coran
    // auraient leurs mots trop ecartes.
    final PageMushafVM? enFace = widget.enFace;
    final double referenceCadre = enFace == null
        ? reference
        : math.max(reference, _largeurDeReference(MesuresMadina15.de(enFace)));

    // Le cadre vit dans la marge : sa bande du haut et du bas fait 2 % de la
    // hauteur de la page chacune.
    final double hauteurDePlace =
        widget.hauteur ?? widget.largeur * _ratioHauteurNaturelle;
    final GeometrieCadreMushaf cadre = GeometrieCadreMushaf(
      hauteurPage: hauteurDePlace,
    );
    final double bande = cadre.epaisseur;
    // Sans papier, pas de bords lateraux : le cadre n'est qu'en haut et en bas.
    // Sur le papier du lecteur, le cadre est ferme : ses filets lateraux
    // prennent une bande de chaque cote.
    final double lateral = widget.papier ? bande : 0;
    // La borne de marge : une colonne hors du cadre, du cote exterieur de la
    // page, quand la page commence un quart de hizb.
    final _BorneMarge? borne = widget.bornesEnMarge
        ? _BorneMarge.de(vue)
        : null;

    // L'echelle : la largeur la fixe, sauf si la hauteur tient moins bien. Le
    // texte demande la hauteur de ses lignes (huit seulement pour les pages 1
    // et 2) ; le cadre, lui, est toujours celui de quinze lignes.
    final int lignes = vue.nombreLignes;
    final double largeurLogiquePage =
        referenceCadre + 2 * _tailleBase * _margeTexte;
    // Reservee sur toute page du lecteur large, avec ou sans borne : deux pages
    // en vis-a-vis gardent le meme corps.
    final double margeBorne = widget.bornesEnMarge
        ? _tailleBase * _largeurBorne
        : 0;
    final double parLargeur =
        (widget.largeur - 2 * lateral) / (largeurLogiquePage + margeBorne);
    final double hauteurNaturelle =
        2 * bande +
        (_fixesParCorps + lignesPageMadina15 * _hauteurLigne) *
            _tailleBase *
            parLargeur;
    final double echelle = widget.hauteur == null
        ? parLargeur
        : math.min(
            parLargeur,
            (widget.hauteur! - 2 * bande) /
                ((_fixesParCorps + lignes * _hauteurLigne) * _tailleBase),
          );
    final double corps = _tailleBase * echelle;
    final double largeurPage = echelle * largeurLogiquePage + 2 * lateral;
    final double largeurTexte = echelle * reference;

    // L'interligne naturel remplit les lignes ; il s'etire pour occuper la
    // hauteur donnee, dans la limite de `_etirementMax` (sans limite pour les
    // deux premieres pages, qui occupent le cadre de quinze lignes).
    final double hauteurDisponible = widget.hauteur ?? hauteurNaturelle;
    final double demande = lignes * _hauteurLigne * corps;
    final double libre = hauteurDisponible - 2 * bande - _fixesParCorps * corps;
    final double hauteurCadreTexte = lignes < lignesPageMadina15
        ? math.max(demande, libre)
        : (libre / demande).clamp(
                1.0,
                widget.pleineHauteur ? double.infinity : _etirementMax,
              ) *
              demande;
    final double hauteurPage =
        2 * bande + _fixesParCorps * corps + hauteurCadreTexte;
    final double hauteurLigne = hauteurCadreTexte / vue.nombreLignes;

    final Map<int, LigneMesureeMadina15> parNumero =
        <int, LigneMesureeMadina15>{
          for (final LigneMesureeMadina15 m in mesures) m.ligne.numero: m,
        };
    final Color violet = palette.surfacePrimary.background;

    final Widget page = SizedBox(
      width: largeurPage,
      height: hauteurPage,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ExcludeSemantics(
              child: CadreMushaf(
                geometrie: cadre,
                couleur: violet,
                ferme: widget.papier,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              lateral + corps * _margeTexte,
              bande,
              lateral + corps * _margeTexte,
              bande,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(height: corps * 0.25),
                ExcludeSemantics(
                  child: SizedBox(
                    height: corps * _hauteurEntete,
                    child: _EntetePage(
                      vue: vue,
                      echelle: echelle,
                      palette: palette,
                      sansHizb: borne != null,
                    ),
                  ),
                ),
                SizedBox(height: corps * 0.3),
                ExcludeSemantics(
                  child: SizedBox(
                    height: hauteurCadreTexte,
                    child: Column(
                      children: <Widget>[
                        for (final SectionLigne l in vue.lignes)
                          SizedBox(
                            key: cleLigneMadina15(l.numero),
                            height: hauteurLigne,
                            width: largeurTexte,
                            child: switch (l.type) {
                              TypeLigneMushaf.enteteSourate => _CadreSourate(
                                nom: vue.nomSourate(l.sourate!),
                                echelle: echelle,
                                palette: palette,
                                couleur: violet,
                              ),
                              TypeLigneMushaf.basmala => _LigneBasmala(
                                basmala: vue.basmala ?? '',
                                echelle: echelle,
                                encre: encre,
                              ),
                              TypeLigneMushaf.texte => _LigneTexte(
                                mesure: parNumero[l.numero]!,
                                largeurLogique: reference,
                                largeur: largeurTexte,
                                echelle: echelle,
                                palette: palette,
                                encre: encre,
                                surlignes: widget.versetsSurlignes,
                                reperee:
                                    widget.reperee || widget.onVerset != null,
                              ),
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: corps * 0.3),
                Semantics(
                  label: t.commun.formats.pageSur(
                    page: '${vue.numero}',
                    total: '${vue.nombrePages}',
                  ),
                  child: ExcludeSemantics(
                    child: SizedBox(
                      height: corps * _hauteurPied,
                      child: _NumeroPage(
                        numero: vue.numero,
                        hauteur: corps * _hauteurPied,
                        palette: palette,
                      ),
                    ),
                  ),
                ),
                _SemantiqueVersets(versets: vue.versets),
              ],
            ),
          ),
          // Le ruban du signet pend du bord de la page et s'arrete au-dessus de
          // la premiere ligne : jamais sur le texte. L'icone de l'en-tete le dit
          // au lecteur d'ecran.
          if (widget.signet)
            // La page se lit de droite a gauche : la fin est a gauche.
            PositionedDirectional(
              key: PageMadina15.cleSignet,
              top: 0,
              end: largeurPage * _placeRuban,
              width: corps * _largeurRuban,
              height: bande + corps * (0.25 + _hauteurEntete),
              child: ExcludeSemantics(
                child: ClipPath(
                  clipper: const _FormeRuban(),
                  child: ColoredBox(color: violet),
                ),
              ),
            ),
        ],
      ),
    );

    final Widget feuille = widget.papier
        ? DecoratedBox(
            // Un papier pose, pas flottant : un filet net, aucune ombre.
            decoration: BoxDecoration(
              color: palette.surfaceRaised.background,
              border: Border.fromBorderSide(
                palette.borderResting.asBorderSide(),
              ),
            ),
            child: page,
          )
        : page;
    final Widget composee = !widget.bornesEnMarge
        ? feuille
        : Row(
            mainAxisSize: MainAxisSize.min,
            // La marge exterieure : a droite d'une page impaire, a gauche
            // d'une page paire (sens physique, pas celui de la langue).
            textDirection: TextDirection.ltr,
            children: <Widget>[
              if (vue.numero.isEven)
                _ColonneBorne(
                  borne: borne,
                  largeur: margeBorne * echelle,
                  hauteur: hauteurPage,
                  haut:
                      bande +
                      corps * (0.25 + _hauteurEntete + 0.3) +
                      (borne?.ligne ?? 0) * hauteurLigne,
                  hauteurLigne: hauteurLigne,
                  corps: corps,
                  couleur: violet,
                ),
              feuille,
              if (vue.numero.isOdd)
                _ColonneBorne(
                  borne: borne,
                  largeur: margeBorne * echelle,
                  hauteur: hauteurPage,
                  haut:
                      bande +
                      corps * (0.25 + _hauteurEntete + 0.3) +
                      (borne?.ligne ?? 0) * hauteurLigne,
                  hauteurLigne: hauteurLigne,
                  corps: corps,
                  couleur: violet,
                ),
            ],
          );

    final Widget place = widget.hauteur == null
        ? Center(child: composee)
        : SizedBox(
            // La place est partagee, pas la largeur : deux pages en vis-a-vis se
            // touchent par la reliure, comme sur un livre.
            height: widget.hauteur,
            child: Center(child: composee),
          );
    // Une page est un dessin : la rosace elle-meme (son numero) ne suit pas
    // l'echelle de texte du systeme, ou la hauteur d'une ligne changerait.
    final Widget dessinee = MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: TextDirection.rtl,
        // La page est la plus claire de l'ecran, jamais un gris sous les
        // panneaux. Avec les bornes en marge, la feuille porte deja son papier
        // et la marge du quart de hizb est hors du cadre, « sans fond »
        // (`mushaf/SPEC.md`) : peinte, elle posait une bande blanche d'un seul
        // cote de la page.
        child: widget.bornesEnMarge
            ? place
            : ColoredBox(color: palette.surfaceRaised.background, child: place),
      ),
    );
    if (widget.onVerset == null) return dessinee;
    // Une ecoute des pointeurs, hors de l'arene des gestes : le feuilletage
    // garde tout le glisser, exactement comme sans menu. Un toucher est un
    // doigt leve la ou il s'est pose (sous le seuil du glisser) ; tout le reste
    // est un glisser, qui ne choisit rien.
    return Listener(
      onPointerDown: (PointerDownEvent e) => _pose = e.position,
      onPointerUp: (PointerUpEvent e) {
        final Offset? pose = _pose;
        _pose = null;
        if (pose != null && (e.position - pose).distance < kTouchSlop) {
          _surToucher(e.position);
        }
      },
      onPointerCancel: (PointerCancelEvent _) => _pose = null,
      child: dessinee,
    );
  }
}

/// Le verset d'un mot, pour le toucher.
@immutable
class _VersetTouche {
  const _VersetTouche(this.verset);

  final String verset;
}

/// Ou sont les versets de la page posee sous [page] ([PageMadina15.reperee]),
/// dans le repere de [repere], son ancetre : pour chacun (`sourate:rang`), dans
/// l'ordre de lecture, une bande par ligne ou il passe.
///
/// Une bande a la hauteur de sa ligne, et deux versets voisins se partagent
/// l'espace qui les separe : aucun trou entre eux, ni pour le doigt ni pour la
/// couleur. Se lit sur la page posee, jamais par un second calcul.
Map<String, List<Rect>> bandesDesVersets(
  BuildContext page, {
  required RenderBox repere,
}) {
  final Map<String, List<Rect>> bandes = <String, List<Rect>>{};
  Rect place(Element e) {
    final RenderBox boite = e.renderObject! as RenderBox;
    return MatrixUtils.transformRect(
      boite.getTransformTo(repere),
      Offset.zero & boite.size,
    );
  }

  void ligne(Element e) {
    final Rect toute = place(e);
    final List<({String verset, Rect place})> versets =
        <({String verset, Rect place})>[];
    void mot(Element m) {
      if (m.widget case MetaData(
        metaData: _VersetTouche(:final String verset),
      )) {
        final Rect ici = place(m);
        if (versets.isNotEmpty && versets.last.verset == verset) {
          final Rect avant = versets.removeLast().place;
          versets.add((verset: verset, place: avant.expandToInclude(ici)));
        } else {
          versets.add((verset: verset, place: ici));
        }
        return;
      }
      m.visitChildren(mot);
    }

    e.visitChildren(mot);
    for (int i = 0; i < versets.length; i++) {
      final Rect ici = versets[i].place;
      // De droite a gauche : le verset d'avant est a droite.
      final double droite = i == 0
          ? ici.right
          : (versets[i - 1].place.left + ici.right) / 2;
      final double gauche = i == versets.length - 1
          ? ici.left
          : (ici.left + versets[i + 1].place.right) / 2;
      bandes
          .putIfAbsent(versets[i].verset, () => <Rect>[])
          .add(Rect.fromLTRB(gauche, toute.top, droite, toute.bottom));
    }
  }

  void visiter(Element e) {
    final Key? cle = e.widget.key;
    if (cle is ValueKey<String> && cle.value.startsWith(_prefixeLigne)) {
      ligne(e);
    } else {
      e.visitChildren(visiter);
    }
  }

  (page as Element).visitChildren(visiter);
  return bandes;
}

/// Le rapport hauteur sur largeur d'une page sans hauteur imposee : il ne sert
/// qu'a calibrer l'epaisseur du cadre (une page de Medine est environ deux
/// fois plus haute que large).
const double _ratioHauteurNaturelle = 1.8;

/// Le rapport hauteur sur largeur de la page composee (cadre compris) : la
/// salle en tire la largeur de la page quand la hauteur de la fenetre la fixe.
const double ratioHauteurPageMadina15 = _ratioHauteurNaturelle;

/// Une ligne de texte : justifiee sur la largeur du cadre, ou centree quand
/// c'est une page d'Al-Fatiha ou une fin de sourate qui ne remplit pas le
/// cadre.
class _LigneTexte extends StatelessWidget {
  const _LigneTexte({
    required this.mesure,
    required this.largeurLogique,
    required this.largeur,
    required this.echelle,
    required this.palette,
    required this.encre,
    required this.surlignes,
    required this.reperee,
  });

  /// Vrai : chaque mot porte son verset ([PageMadina15.reperee]).
  final bool reperee;

  final LigneMesureeMadina15 mesure;
  final double largeurLogique;
  final double largeur;
  final double echelle;
  final AppPalette palette;
  final Color encre;
  final Set<String> surlignes;

  /// Une fin de sourate plus courte que ce rapport reste courte et centree.
  static const double _seuilFinDeSourate = 0.88;

  /// Au-dela de cet ecart entre deux mots (en corps), une ligne n'est plus
  /// ecartelee : elle reste courte et centree, comme une fin de sourate.
  static const double _ecartMaximal = 1.5;

  /// Vrai quand justifier la ligne ecarterait ses mots de plus de
  /// [_ecartMaximal] corps.
  bool get _tropVide {
    final int n = mesure.elements.length;
    if (n < 2) return true;
    final double somme =
        mesure.largeurNaturelle - (n - 1) * _tailleBase * _ecartMinimal;
    return (largeurLogique - somme) / (n - 1) > _tailleBase * _ecartMaximal;
  }

  @override
  Widget build(BuildContext context) {
    final bool centree =
        mesure.ligne.centree ||
        _tropVide ||
        (mesure.ligne.termineLaSourate &&
            mesure.largeurNaturelle < largeurLogique * _seuilFinDeSourate);
    final TextStyle style = styleTexteMadina15(encre);
    final List<Widget> enfants = <Widget>[
      for (final ElementLigneMadina15 e in mesure.elements)
        _Element(
          element: e,
          style: style,
          palette: palette,
          surligne: surlignes.contains(e.verset),
          repere: reperee,
        ),
    ];
    final Widget rangee = SizedBox(
      width: largeurLogique,
      child: centree
          ? Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: _tailleBase * _ecartMinimal,
                children: enfants,
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: enfants,
            ),
    );
    return Center(
      child: FittedBox(
        // Homothetique : le corps de la ligne suit sa largeur, jamais l'inverse.
        fit: BoxFit.fitWidth,
        child: rangee,
      ),
    );
  }
}

class _Element extends StatelessWidget {
  const _Element({
    required this.element,
    required this.style,
    required this.palette,
    required this.surligne,
    required this.repere,
  });

  final bool repere;

  final ElementLigneMadina15 element;
  final TextStyle style;
  final AppPalette palette;
  final bool surligne;

  @override
  Widget build(BuildContext context) {
    final Widget dessin = _dessin();
    if (!repere) return dessin;
    // Le mot porte son verset ; le toucher est lu par la page
    // ([_EtatPageMadina15._surToucher]), une seule ecoute pour cent mots.
    return MetaData(
      metaData: _VersetTouche(element.verset),
      behavior: HitTestBehavior.opaque,
      child: dessin,
    );
  }

  Widget _dessin() {
    if (element.numeroRosace != null) {
      return SizedBox(
        width: element.largeur,
        child: Center(
          child: RosaceVerset(
            numero: element.numeroRosace!,
            // Le diametre d'une rosace est `AppSpacing.xl` fois l'echelle.
            echelle: element.largeur / AppSpacing.xl,
          ),
        ),
      );
    }
    final Text mot = Text.rich(
      TextSpan(
        style: style,
        children: signesEnAccent(element.mot!, palette.inkAccent),
      ),
      softWrap: false,
      textScaler: TextScaler.noScaling,
    );
    return surligne
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: palette.washAccent.background,
              borderRadius: AppRadius.arrondiXs,
            ),
            child: mot,
          )
        : mot;
  }
}

/// Le cadre de sourate, sur une ligne a lui seul ([EnteteSourateOrnee]).
class _CadreSourate extends StatelessWidget {
  const _CadreSourate({
    required this.nom,
    required this.echelle,
    required this.palette,
    required this.couleur,
  });

  /// Le nom de la sourate, tel que l'edition l'ecrit.
  final String nom;
  final double echelle;
  final AppPalette palette;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final double corps = _tailleBase * echelle;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: corps * 0.18),
      child: EnteteSourateOrnee(
        titre: ReperesMadina15.sourate(nom),
        couleur: couleur,
        fond: palette.washAccent.background,
        style: AppTypography.mushaf15L(
          taille: corps,
          interligne: 1.2,
        ).copyWith(color: palette.washAccent.onBackground),
      ),
    );
  }
}

/// La basmala qui ouvre une sourate : centree, a la taille du corps de page.
class _LigneBasmala extends StatelessWidget {
  const _LigneBasmala({
    required this.basmala,
    required this.echelle,
    required this.encre,
  });

  /// La basmala imprimee de l'edition.
  final String basmala;
  final double echelle;
  final Color encre;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        basmala,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: styleTexteMadina15(encre)
            .copyWith(fontSize: _tailleBase * echelle * 1.05),
      ),
    ),
  );
}

/// L'en-tete de la page : le juz, le repere de hizb quand un quart commence
/// sur la page, et le nom de la sourate.
class _EntetePage extends StatelessWidget {
  const _EntetePage({
    required this.vue,
    required this.echelle,
    required this.palette,
    this.sansHizb = false,
  });

  final PageMushafVM vue;
  final double echelle;
  final AppPalette palette;

  /// Vrai quand la mention du quart est dans la marge.
  final bool sansHizb;

  String? _reperHizb() {
    if (sansHizb || vue.quartsDebutes.isEmpty) return null;
    final int q = vue.quartsDebutes.first;
    return ReperesMadina15.quartDeHizb(
      q,
      RosaceVerset.enChiffresArabes((q - 1) ~/ 4 + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int? juz = vue.juzNumero;
    final int? sourate = vue.lignes
        .map(
          (SectionLigne l) =>
              l.sourate ??
              (l.segments.isEmpty ? null : l.segments.first.sourate),
        )
        .whereType<int>()
        .firstOrNull;
    final TextStyle style = palette.inkMuted.applyTo(
      AppTypography.mushaf15L(
        taille: _tailleBase * echelle * 0.62,
        interligne: 1.3,
      ),
    );
    final String? hizb = _reperHizb();
    // Chaque repere se reduit plutot que de deborder : un nom de sourate long
    // sur un cadre etroit ne casse jamais la page.
    Widget texte(String s) => Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          s,
          textScaler: TextScaler.noScaling,
          style: style,
          softWrap: false,
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        if (sourate != null)
          texte(ReperesMadina15.sourate(vue.nomSourate(sourate)))
        else
          const SizedBox.shrink(),
        if (hizb != null) texte(hizb) else const SizedBox.shrink(),
        if (juz != null)
          texte(ReperesMadina15.juz(RosaceVerset.enChiffresArabes(juz)))
        else
          const SizedBox.shrink(),
      ],
    );
  }
}

/// Le numero de page imprime, en chiffres arabes, centre au pied du cadre.
class _NumeroPage extends StatelessWidget {
  const _NumeroPage({
    required this.numero,
    required this.hauteur,
    required this.palette,
  });

  final int numero;

  /// La hauteur du pied : la rosace la remplit.
  final double hauteur;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) => Center(
    child: RosaceVerset(
      numero: numero,
      forme: FormeNumero.rond,
      encre: palette.inkAccent,
      // Trois dixiemes de moins que le pied : la rosace ne touche ni le texte ni
      // le bandeau du cadre.
      echelle: hauteur * 0.7 / AppSpacing.xl,
    ),
  );
}

/// L'accessibilite de la page : un noeud par verset, dans l'ordre de lecture,
/// dont le texte est celui de Tanzil (le corpus de l'application). Le texte
/// dessine, lui, est exclu de la semantique.
class _SemantiqueVersets extends StatelessWidget {
  const _SemantiqueVersets({required this.versets});

  final List<VersetCoran> versets;

  @override
  Widget build(BuildContext context) {
    if (versets.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 0,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Column(
          children: <Widget>[
            for (final VersetCoran v in versets)
              Semantics(
                container: true,
                label: v.texte,
                child: const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

/// La largeur de la colonne de la borne de marge, en fraction du corps.
const double _largeurBorne = 1.6;

/// La borne de marge d'une page : la mention du quart de hizb qui commence sur
/// la page, et la ligne ou la poser.
@immutable
class _BorneMarge {
  const _BorneMarge({required this.texte, required this.ligne});

  /// La mention, telle que l'edition l'ecrit (« نصف الحزب ٤٧ »).
  final String texte;

  /// L'index (0 a 14) de la ligne qui porte le signe ۞, ou, sans signe (un
  /// quart qui commence avec une sourate), la premiere ligne de texte.
  final int ligne;

  static _BorneMarge? de(PageMushafVM vue) {
    if (vue.quartsDebutes.isEmpty || vue.numero <= 2) return null;
    final int q = vue.quartsDebutes.first;
    int? index;
    int? premierTexte;
    for (int i = 0; i < vue.lignes.length; i++) {
      final SectionLigne l = vue.lignes[i];
      if (l.type != TypeLigneMushaf.texte) {
        // Sans signe, le quart commence avec la sourate : sa premiere ligne de
        // texte, apres le cartouche et la basmala.
        if (l.type == TypeLigneMushaf.enteteSourate) premierTexte = null;
        continue;
      }
      premierTexte ??= i;
      if (l.segments.any(
        (SegmentVersetLigne s) => s.texte.contains('\u06DE'),
      )) {
        index = i;
        break;
      }
    }
    final int? ligne = index ?? premierTexte;
    if (ligne == null) return null;
    return _BorneMarge(
      texte: ReperesMadina15.quartDeHizb(
        q,
        RosaceVerset.enChiffresArabes((q - 1) ~/ 4 + 1),
      ),
      ligne: ligne,
    );
  }
}

/// La colonne de la borne : hors du cadre, sans fond ni trait, la mention
/// en face de sa ligne, dans le violet du cadre.
class _ColonneBorne extends StatelessWidget {
  const _ColonneBorne({
    required this.borne,
    required this.largeur,
    required this.hauteur,
    required this.haut,
    required this.hauteurLigne,
    required this.corps,
    required this.couleur,
  });

  final _BorneMarge? borne;
  final double largeur;
  final double hauteur;
  final double haut;
  final double hauteurLigne;
  final double corps;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final _BorneMarge? b = borne;
    if (b == null) return SizedBox(width: largeur, height: hauteur);
    return _colonne(b);
  }

  Widget _colonne(_BorneMarge borne) => SizedBox(
    width: largeur,
    height: hauteur,
    child: Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        PositionedDirectional(
          start: 0,
          end: 0,
          top: haut,
          child: Semantics(
            label: borne.texte,
            child: ExcludeSemantics(
              child: Text(
                // Un mot par ligne : la colonne est etroite.
                borne.texte.replaceAll(' ', '\n'),
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: AppTypography.mushaf15L(
                  taille: corps * 0.5,
                  interligne: 1.2,
                ).copyWith(color: couleur),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
