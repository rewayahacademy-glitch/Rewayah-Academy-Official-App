import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../reseau/service_reseau.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Bandeau de degradation reseau.
///
/// Un seul composant, calibre une fois, jamais reecrit par ecran.
///
/// Le hors ligne ne bloque qu'une chose : l'entree en seance et la validation
/// d'un rapport. Ce qui est deja affiche reste consultable, et un rapport se
/// met en file d'attente au lieu d'echouer. Le texte du bandeau dit donc ce qui
/// continue de marcher, et rien de plus : aucun ecran ne relit encore le cache
/// persistant, et une page qui n'envoie rien hors ligne le dit elle-meme.
///
///
/// Il prend desormais `washWarning` en fond, `inkWarning` en encre, et un filet
/// fort en tete qui le detache de la barre.
class OfflineBanner extends ConsumerWidget {
  /// Cree le bandeau.
  const OfflineBanner({super.key})
    : message = null,
      sousTexte = null,
      icone = null,
      encadre = false,
      action = null;

  /// Cree le bandeau avec un [message] fourni par l'appelant, sans lire
  /// [horsLigneProvider] : la salle de seance y pose l'etat que lui donne le
  /// moteur (reseau faible, reconnexion). Meme rendu, meme registre doux, meme
  /// region vivante : extension additive, pas une copie.
  ///
  /// [sousTexte] : une seconde ligne (Interface guidee, reseau faible). [icone]
  /// : par defaut, l'icone hors ligne. [encadre] : vrai quand le bandeau suit
  /// les marges de la page (contrat A) au lieu d'aller d'un bord a l'autre :
  /// filet sur les quatre cotes et rayon `AppRadius.arrondiSm`, comme le retour
  /// local. [action] : un lien au bord de fin (« Recharger », nouvelle
  /// version), au plus un.
  const OfflineBanner.message({
    required String this.message,
    this.sousTexte,
    this.icone,
    this.encadre = false,
    this.action,
    super.key,
  });

  /// Le texte fourni, ou `null` pour le bandeau hors ligne de l'appareil.
  final String? message;

  /// La seconde ligne, ou `null`.
  final String? sousTexte;

  /// L'icone de tete, ou `null` pour l'icone hors ligne.
  final IconData? icone;

  /// Vrai : bandeau borne par les marges de la page, cadre arrondi.
  final bool encadre;

  /// Un lien au bord de fin, ou `null`.
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? fourni = message;
    if (fourni != null) {
      return _Bandeau(
        message: fourni,
        sousTexte: sousTexte,
        icone: icone ?? AppIcons.horsLigne.repos,
        encadre: encadre,
        action: action,
      );
    }
    // FINITIONS-COQUILLE FIN-01 (directeur, 12/12/2026 : « la barre du
    // reseau coupe ne doit pas pousser le contenu ») : le bandeau de
    // l'appareil ne prend plus aucune hauteur. La coupure se dit par un avis
    // bref (`avisEphemereProvider`, pose par `BandeauAvisEphemere`) et par
    // l'icone « hors ligne » du cercle Compte tant qu'elle dure. Il garde
    // l'ecoute de l'etat du reseau : les gestes d'une page qui le lisent au
    // moment d'agir (`ref.read`) trouvent ainsi une valeur a jour, meme sur
    // une page montee hors de la racine de l'application.
    ref.watch(horsLigneProvider);
    return const SizedBox.shrink();
  }
}

/// La coquille montre deja la coupure : l'icone « hors ligne » de son cercle
/// Compte, a l'ecran tant qu'elle dure. Lue par [SelonLaCoupure] ; sans elle au-
/// dessus (une conversation plein ecran), la page le dit elle-meme.
class CoupureDiteAuCercle extends InheritedWidget {
  /// Marque le sous-arbre.
  const CoupureDiteAuCercle({
    required this.dite,
    this.enBas = true,
    required super.child,
    super.key,
  });

  /// Vrai quand le cercle porterait l'icone : on le voit, et aucun evenement ne
  /// lui prend sa place.
  final bool dite;

  /// Le cercle est en bas de l'ecran, ou le clavier passe devant lui ; faux chez
  /// la direction : au telephone il est dans la barre du haut, sinon au pied d'une
  /// colonne qui se raccourcit au-dessus du clavier.
  final bool enBas;

  /// Vrai quand le cercle au-dessus de [context] dit la coupure, le [clavier]
  /// ouvert ou non.
  static bool de(BuildContext context, {required bool clavier}) {
    final CoupureDiteAuCercle? ici = context
        .dependOnInheritedWidgetOfExactType<CoupureDiteAuCercle>();
    return ici != null && ici.dite && !(clavier && ici.enBas);
  }

  @override
  bool updateShouldNotify(CoupureDiteAuCercle ancien) =>
      dite != ancien.dite || enBas != ancien.enBas;
}

/// Dit a [builder] si le reseau de l'appareil est coupe. Hors de toute
/// ProviderScope (galerie, test de composant), en ligne.
class PendantLaCoupure extends StatelessWidget {
  /// Cree l'ecoute.
  const PendantLaCoupure({required this.builder, super.key});

  /// Le contenu ; `coupe` : l'appareil est hors ligne, en ce moment.
  final Widget Function(BuildContext context, bool coupe) builder;

  @override
  Widget build(BuildContext context) =>
      context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() == null
      ? builder(context, false)
      : Consumer(
          builder: (BuildContext ici, WidgetRef ref, Widget? _) =>
              builder(ici, ref.watch(horsLigneProvider).value ?? false),
        );
}

/// Dit a [builder] si c'est a la tete de la page, ou de la conversation, de dire
/// la coupure du reseau : tant qu'elle dure, et la ou le cercle Compte ne la
/// montre pas ([CoupureDiteAuCercle], ou le clavier qui passe devant lui). Un
/// seul signal a la fois.
class SelonLaCoupure extends StatefulWidget {
  /// Cree l'ecoute.
  const SelonLaCoupure({required this.builder, super.key});

  /// Le contenu ; `aDire` : la coupure se dit ici, en ce moment.
  final Widget Function(BuildContext context, bool aDire) builder;

  @override
  State<SelonLaCoupure> createState() => _EtatSelonLaCoupure();
}

class _EtatSelonLaCoupure extends State<SelonLaCoupure>
    with WidgetsBindingObserver {
  /// Le clavier, lu sur la vue : le `Scaffold` le retire de la `MediaQuery`.
  bool _clavier = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clavier = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void didChangeMetrics() {
    final bool ouvert = View.of(context).viewInsets.bottom > 0;
    if (ouvert != _clavier) setState(() => _clavier = ouvert);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PendantLaCoupure(
    builder: (BuildContext ici, bool coupe) => widget.builder(
      ici,
      coupe && !CoupureDiteAuCercle.de(ici, clavier: _clavier),
    ),
  );
}

/// « Vous etes hors ligne », en toutes lettres, dans une ligne que la tete a
/// deja : rien n'est pousse (directeur, 12/12/2026 : « la barre du reseau coupe
/// ne doit pas pousser le contenu »). Trop grande pour sa place, elle laisse son
/// icone, puis se reduit d'un bloc, jamais coupee. Pas une region vivante : l'avis
/// bref de la coupure a deja parle.
class MentionHorsLigne extends StatelessWidget {
  /// Cree la mention.
  const MentionHorsLigne() : super(key: cle);

  /// La cle de la mention, pour les tests.
  static const ValueKey<String> cle = ValueKey<String>('mention-hors-ligne');

  @override
  Widget build(BuildContext context) {
    final AppInkColor encre = AppPalette.of(context).inkWarning;
    final TextStyle style = encre.applyTo(
      Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
    );
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    final double icone = echelle.scale(AppSpacing.lg);
    final String mots = t.commun.etats.horsLigne.titre;
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints place) {
        final TextPainter mesure = TextPainter(
          text: TextSpan(text: mots, style: style),
          textDirection: Directionality.of(context),
          textScaler: echelle,
        )..layout();
        final bool avecIcone =
            icone + AppSpacing.xs + mesure.width <= place.maxWidth;
        mesure.dispose();
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (avecIcone) ...<Widget>[
                IconTheme(
                  data: encre.asIconTheme(size: icone),
                  child: Icon(AppIcons.horsLigne.repos),
                ),
                Ecart.hXs,
              ],
              Text(
                mots,
                maxLines: 1,
                style: style,
                // La hauteur de ligne du style, meme en arabe, dont les lettres
                // la grandissent d'un point.
                strutStyle: StrutStyle.fromTextStyle(
                  style,
                  forceStrutHeight: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// La mention sous le titre d'une page, dans l'espace deja vide qui le separe de
/// son contenu : elle ne prend aucune hauteur, a la coupure comme au retour.
class HorsLigneSousLeTitre extends StatelessWidget {
  /// Cree la ligne.
  const HorsLigneSousLeTitre({super.key});

  @override
  Widget build(BuildContext context) => SelonLaCoupure(
    builder: (BuildContext _, bool aDire) => !aDire
        ? const SizedBox.shrink()
        : const SizedBox(
            height: 0,
            child: OverflowBox(
              alignment: AlignmentDirectional.topStart,
              minWidth: 0,
              minHeight: 0,
              maxHeight: AppSpacing.xxl,
              child: MentionHorsLigne(),
            ),
          ),
  );
}

/// Une emprise au coin de fin, au-dessus de l'application (le repere
/// « Démonstration » de l'apercu) : le bandeau de pleine largeur garde son
/// texte hors de cette emprise, sans que les ecrans le sachent.
class ReserveCoinFin extends InheritedWidget {
  /// Reserve [largeur] au coin superieur de fin pour [child].
  const ReserveCoinFin({
    required this.largeur,
    required super.child,
    super.key,
  });

  /// La largeur reservee, depuis le bord de fin.
  final double largeur;

  /// La reserve en vigueur, 0 sans repere.
  static double de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReserveCoinFin>()?.largeur ??
      0;

  @override
  bool updateShouldNotify(ReserveCoinFin oldWidget) =>
      largeur != oldWidget.largeur;
}

/// Le rendu commun des deux constructeurs.
class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.message,
    required this.icone,
    this.sousTexte,
    this.encadre = false,
    this.action,
  });

  final String message;
  final String? sousTexte;
  final IconData icone;
  final bool encadre;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair paire = palette.washWarning;
    final TextStyle style = paire.applyTo(
      Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
    );
    final String? suite = sousTexte;

    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: encadre
            ? BoxDecoration(
                color: paire.background,
                border: Border.fromBorderSide(
                  palette.borderStrong.asBorderSide(),
                ),
                borderRadius: AppRadius.arrondiSm,
              )
            : BoxDecoration(
                color: paire.background,
                border: Border(bottom: palette.borderStrong.asBorderSide()),
              ),
        // Pleine largeur, en tete : le texte s'arrete avant l'emprise du coin
        // de fin (repere de l'apercu), jamais masque.
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: AppSpacing.lg,
            end: encadre
                ? AppSpacing.lg
                : math.max(AppSpacing.lg, ReserveCoinFin.de(context)),
            top: AppSpacing.md,
            bottom: AppSpacing.md,
          ),
          child: Row(
            children: <Widget>[
              IconTheme(
                data: IconThemeData(
                  color: paire.onBackground,
                  size: AppSpacing.xl,
                ),
                child: Icon(icone),
              ),
              Ecart.hSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(message, style: style),
                    if (suite != null) Text(suite, style: style),
                  ],
                ),
              ),
              if (action case final Widget a) ...<Widget>[Ecart.hSm, a],
            ],
          ),
        ),
      ),
    );
  }
}
