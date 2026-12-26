import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/passage/passage.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/pressable.dart';
import '../tc_mushaf/fleches_page_mushaf.dart';
import 'mots_du_passage.dart';
import 'surface_passage.dart';

/// Ce qui entoure la page d'un passage, la meme chose pour le Coran et pour nos
/// livres.
///
/// On marque ([marque]) : ou l'eleve a commence, ou il s'est arrete, la phrase
/// qui dit le geste, la page, puis les fleches. On lit : une ligne, « Fin » a
/// gauche et « Debut » a droite, comme sur la page.
///
/// En grand, la page est a cote de ses commandes : elle tient entiere dans la
/// fenetre, et rien ne s'etire.
class CadreDuPassage extends StatelessWidget {
  /// Cree le cadre.
  const CadreDuPassage({
    required this.passage,
    required this.marque,
    required this.apercu,
    required this.ratio,
    required this.page,
    required this.titre,
    required this.tenu,
    this.details = const <Borne, String>{},
    this.onTitre,
    this.onSuivante,
    this.onPrecedente,
    this.marge = 0,
    this.enTete,
    this.aCote,
    super.key,
  });

  /// Ce que la carte laisse a chaque bord : la page le prend, pour que le doigt
  /// saisisse les ronds dans la marge ; le reste s'en ecarte.
  final double marge;

  /// Ce qui va avec la page (la reponse, le bouton) : en grand, dans la colonne
  /// des commandes, sous elles ; `null` : l'ecran le met ailleurs.
  final Widget? aCote;

  /// Au-dessus des commandes, en grand : le nom de l'eleve.
  final Widget? enTete;

  /// Vrai quand [largeur] laisse la page a cote de ses commandes.
  static bool enColonnes(double largeur) => largeur >= _deuxColonnes;

  /// Le passage.
  final Passage passage;

  /// Vrai : on le marque ; faux : on le lit.
  final bool marque;

  /// Vrai tant que le doigt tient un rond : ce qui est au-dessus de la page
  /// garde sa hauteur, la page ne bouge pas sous le doigt.
  final bool tenu;

  /// Le debut d'un bout, montre dans sa case ; `null` : son nom suffit.
  final Apercu? apercu;

  /// Ce qui distingue les endroits qui portent le meme nom, dit sous leur nom :
  /// huit gestes s'appellent « Debout ». Vide : leurs noms suffisent.
  final Map<Borne, String> details;

  /// La hauteur de la page sur sa largeur.
  final double ratio;

  /// La page, a la largeur donnee.
  final Widget Function(double largeur) page;

  /// Le nom de la page, entre les deux fleches ; `null` tant qu'on ne le sait
  /// pas.
  final String? titre;

  /// Choisir un autre endroit, loin d'ici ; `null` : le nom ne se touche pas.
  final VoidCallback? onTitre;

  /// `null` : pas de page suivante.
  final VoidCallback? onSuivante;

  /// `null` : pas de page precedente.
  final VoidCallback? onPrecedente;

  /// La cle d'un bout du passage.
  static Key cleBout(Bout bout) => ValueKey<String>('passage-ou-${bout.name}');

  /// La cle du nom de la page.
  static const Key cleTitre = ValueKey<String>('passage-page');

  /// Au telephone, la page garde toute la largeur, quitte a defiler ; plus
  /// large que cela, elle s'arrete a la hauteur de la fenetre.
  static const double _pageMin = 400;

  /// A cote de ses commandes, elle tient plutot dans la fenetre.
  static const double _pageMinACote = 340;

  /// La taille des mots d'une case, et la hauteur qu'ils y prennent.
  static const double _taille = 21, _interligne = 1.6;

  /// La colonne des commandes, a cote de la page.
  static const double commandes = 380;

  /// La place qui la permet.
  static const double _deuxColonnes = 780;

  /// Ce que l'ecran garde au-dessus de la page, en grand : le titre et les eleves.
  static const double _auDessus = 260;

  /// En dessous, les deux cases l'une sous l'autre : cote a cote, leurs mots se
  /// couperaient.
  static const double _deuxCases = 250;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints place) {
      final double large = place.maxWidth - 2 * marge;
      final bool cote = marque && enColonnes(large);
      final double fenetre = MediaQuery.sizeOf(context).height;
      // Marges comprises.
      final double largeur =
          2 * marge +
          math.min(
            cote ? large - commandes - AppSpacing.xxl : large,
            cote
                ? math.max(_pageMinACote, (fenetre - _auDessus) / ratio)
                : math.max(_pageMin, (fenetre - 160) / ratio),
          );
      final Widget bouts = _bouts(
        context,
        empiles:
            // Une phrase se lit sur toute la largeur.
            details.isNotEmpty ||
            (cote ? commandes : large) <
                MediaQuery.textScalerOf(context).scale(_deuxCases),
      );
      final Widget? pages =
          onTitre != null || onSuivante != null || onPrecedente != null
          ? _pages(context)
          : null;
      if (cote) {
        return Row(
          // Dans une carte, la colonne part de son bord : le bouton de l'ecran
          // s'y pose.
          mainAxisAlignment: marge == 0
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(width: marge),
            SizedBox(
              width: commandes,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: <Widget>[
                  ?enTete,
                  bouts,
                  _aide(context),
                  ?pages,
                  ?aCote,
                ],
              ),
            ),
            SizedBox(width: math.max(0, AppSpacing.xxl - marge)),
            SizedBox(width: largeur, child: page(largeur)),
          ],
        );
      }
      Widget borne(Widget child) => Padding(
        padding: EdgeInsets.symmetric(horizontal: marge),
        child: child,
      );
      return Center(
        child: SizedBox(
          width: largeur,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: <Widget>[
              if (marque)
                borne(
                  _Immobile(
                    tenu: tenu,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.sm,
                      children: <Widget>[bouts, _aide(context)],
                    ),
                  ),
                )
              else
                borne(_legende(context)),
              page(largeur),
              if (pages != null) borne(pages),
              if (aCote case final Widget suite) borne(suite),
            ],
          ),
        ),
      );
    },
  );

  static TextStyle _phrase(BuildContext context) => AppTypography.graisse(
    Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    FontWeight.w600,
  );

  Widget _bouts(BuildContext context, {required bool empiles}) {
    final Borne? fin = passage.fin;
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair fond = palette.surfaceRaised;
    final TextStyle petit = palette.inkMuted.applyTo(_phrase(context));
    final TextAlign bord = switch (Directionality.of(context)) {
      TextDirection.ltr => TextAlign.left,
      TextDirection.rtl => TextAlign.right,
    };
    Widget nom(Borne b) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(enTeteDePhrase(passage.boutEnMots(b)), style: petit),
        ?_detail(context, b, bord),
      ],
    );
    // La place de tout ce que ce nom peut devenir : la page ne bouge pas.
    final List<Widget> place = details.isEmpty
        ? <Widget>[Text('\n', style: petit)]
        : details.keys.map(nom).toList();
    // Sa place reste quand les mots n'y sont pas encore : rien ne saute.
    Widget? debutDe(Borne? b) => switch (apercu) {
      null => null,
      final Apercu apercu =>
        (b == null ? null : apercu(b, taille: _taille, fond: fond)) ??
            SizedBox(
              height: MediaQuery.textScalerOf(context)
                  .scale(_taille * _interligne),
            ),
    };
    final List<Widget> bouts = <Widget>[
      _Bout(
        key: cleBout(Bout.debut),
        titre: t.passage.aCommence,
        apercu: debutDe(passage.debut),
        nom: nom(passage.debut),
        place: place,
      ),
      _Bout(
        key: cleBout(Bout.fin),
        titre: t.passage.sEstArrete,
        apercu: debutDe(fin),
        nom: fin == null ? null : nom(fin),
        place: place,
      ),
    ];
    if (empiles) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: bouts,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: <Widget>[
          for (final Widget bout in bouts) Expanded(child: bout),
        ],
      ),
    );
  }

  /// Ce qui distingue [b], sous son nom. Les livres dessines sont ecrits en
  /// francais.
  Widget? _detail(BuildContext context, Borne b, TextAlign bord) =>
      switch (details[b]) {
        null => null,
        final String detail => Text(
          detail,
          textDirection: TextDirection.ltr,
          textAlign: bord,
          style: AppPalette.of(context).inkStrong.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
      };

  /// Ce que le doigt touche, et le geste a faire.
  Widget _aide(BuildContext context) {
    final (String glisser, String finir) = switch (LivreClasse.deRessource(
      passage.support,
    )) {
      LivreClasse.invocations => (
        t.passage.aideInvocations,
        t.passage.finInvocation,
      ),
      final LivreClasse livre when livre.dessine => (
        t.passage.aideGestes,
        t.passage.finGeste,
      ),
      _ when passage.enVersets => (t.passage.aideVersets, t.passage.finVerset),
      _ => (t.passage.aideLignes, t.passage.finLigne),
    };
    return Text(
      passage.complet ? glisser : finir,
      style: AppPalette.of(context).inkAccent.applyTo(_phrase(context)),
    );
  }

  // La page se lit de droite a gauche, quelle que soit la langue de l'ecran.
  Widget _legende(BuildContext context) => Row(
    textDirection: TextDirection.rtl,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.md,
    children: <Widget>[
      for (final (Bout bout, String nom, Borne ou, TextAlign bord)
          in <(Bout, String, Borne, TextAlign)>[
            (Bout.debut, t.passage.debut, passage.debut, TextAlign.right),
            if (passage.fin case final Borne fin)
              (Bout.fin, t.passage.fin, fin, TextAlign.left),
          ])
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                t.passage.bout(bout: nom, ou: passage.boutEnMots(ou)),
                key: cleBout(bout),
                textAlign: bord,
                style: AppPalette.of(context).washAccent
                    .applyTo(_phrase(context)),
              ),
              ?_detail(context, ou, bord),
            ],
          ),
        ),
    ],
  );

  // La page suivante est a gauche, comme dans tout livre arabe.
  Widget _pages(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Widget nom = TexteSansCoupure(
      titre ?? '',
      key: cleTitre,
      // « Al-Baqara » passe a la ligne entier.
      nomsComposesEntiers: true,
      textAlign: TextAlign.center,
      style: palette.inkStrong.applyTo(_phrase(context)),
    );
    return Row(
      textDirection: TextDirection.ltr,
      children: <Widget>[
        FlechePageMushaf(
          libelle: t.eleve.coran.pageSuivante,
          versLaGauche: true,
          onPress: onSuivante,
        ),
        Expanded(
          child: onTitre == null
              ? Semantics(liveRegion: true, child: nom)
              : Center(
                  child: Pressable(
                    onPress: onTitre,
                    libelleSemantique: t.passage.autreEndroit,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.xs,
                        children: <Widget>[
                          Flexible(child: nom),
                          IconTheme(
                            data: palette.inkStrong.asIconTheme(
                              size: AppSpacing.lg,
                            ),
                            child: Icon(AppIcons.deplier.repos),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        FlechePageMushaf(
          libelle: t.eleve.coran.pagePrecedente,
          versLaGauche: false,
          onPress: onPrecedente,
        ),
      ],
    );
  }
}

/// Garde sa hauteur tant que le doigt tient un rond : « Verset 5 » qui devient
/// « Sourate An-Nas, verset 1 » ne pousse pas la page sous lui.
class _Immobile extends SingleChildRenderObjectWidget {
  const _Immobile({required this.tenu, super.child});

  final bool tenu;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduImmobile()..tenu = tenu;

  @override
  void updateRenderObject(BuildContext context, _RenduImmobile rendu) =>
      rendu.tenu = tenu;
}

class _RenduImmobile extends RenderProxyBox {
  bool _tenu = false;

  set tenu(bool tenu) {
    if (tenu == _tenu) return;
    _tenu = tenu;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final double? avant = _tenu && hasSize ? size.height : null;
    super.performLayout();
    if (avant != null) size = constraints.constrain(Size(size.width, avant));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }
}

/// Un bout du passage : « A commence a », ses premiers mots, son nom.
class _Bout extends StatelessWidget {
  const _Bout({
    required this.titre,
    required this.apercu,
    required this.nom,
    required this.place,
    super.key,
  });

  final String titre;
  final Widget? apercu;

  /// `null` : il attend le toucher.
  final Widget? nom;

  /// Les noms dont la case garde la place, invisibles.
  final List<Widget> place;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle petit = palette.inkMuted.applyTo(
      CadreDuPassage._phrase(context),
    );
    return DecoratedBox(
      decoration: palette.surfaceRaised.decoration(
        borderRadius: AppRadius.arrondiSm,
        // Vide, il attend le toucher : son contour le dit.
        side: (nom == null ? palette.inkAccent : palette.borderHairline)
            .asBorderSide(width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Une ligne, toujours : les mots des deux cases restent face a
              // face.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(titre, maxLines: 1, style: petit),
              ),
              ?apercu,
              // « Verset 4 » qui devient « Sourate An-Nas, verset 5 » ne pousse
              // pas la page.
              Stack(
                children: <Widget>[
                  for (final Widget w in place)
                    Visibility(
                      visible: false,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: w,
                    ),
                  ?nom,
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
