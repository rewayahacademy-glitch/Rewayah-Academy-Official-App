// L17 (directeur, PDF du 01/12/2026, p. 2) : la scene de la pause. « Ca previent
// tous les participants [...] et affiche Praxis avec des gestes de relaxe et des
// mots droles » ; « lui faire tenir le compte a rebours de la pose ».
//
// La salle montre cette scene a la place de la scene de la classe tant que le
// SERVEUR dit que la pause est en cours (`PauseSeance.statut`, jamais une
// supposition de l'appareil). Le compte a rebours se calcule sur l'appareil a
// partir de l'heure de reprise SERVIE et de l'ancre du serveur
// (`AncreServeur.a`) : il ne derive pas, et sans ancre mesuree il n'y a ni
// compte ni minute annoncee, seulement l'heure de reprise.
//
// Praxis est le Praxis unique de `core/vivant/` (`AvatarPraxisCandidat`, qui
// l'emploie sans le modifier) ; une phrase a la fois, jamais deux fois de
// suite, une nouvelle toutes les 20 secondes environ. Pause de priere : une
// seule phrase, paisible, aucune plaisanterie.
//
// L17 (11/12/2026) : la salle ferme le micro et la camera de chaque appareil
// au debut de la pause (`SallePage._suivrePause`) et annonce la fin ; la scene
// le dit. Le serveur de visio, lui, n'empeche personne de les rouvrir.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/vivant/entree/praxis_pancarte.dart';
import '../accueil_famille/ancre_horloge_serveur.dart';
import '../candidature/praxis_candidat.dart';

/// Ce que Praxis dit pendant la pause : la phrase et son humeur.
typedef Replique = ({String phrase, HumeurPraxisCandidat humeur});

/// Les repliques de la pause ordinaire, dans l'ordre ou elles tournent.
///
/// Des propositions : le directeur les valide avant d'entrer dans
/// `TEXTES-VALIDES/` (spec D3 §5). [tutoie] : l'enfant en Interface guidee.
List<Replique> repliquesDePause({required bool tutoie}) {
  final Traductions$salle$scenePause$fr p = t.salle.scenePause;
  return tutoie
      ? <Replique>[
          (phrase: p.tu.p1, humeur: HumeurPraxisCandidat.calme),
          (phrase: p.tu.p2, humeur: HumeurPraxisCandidat.heureux),
          (phrase: p.tu.p3, humeur: HumeurPraxisCandidat.calme),
          (phrase: p.tu.p4, humeur: HumeurPraxisCandidat.calme),
          (phrase: p.tu.p5, humeur: HumeurPraxisCandidat.heureux),
          (phrase: p.tu.p6, humeur: HumeurPraxisCandidat.curieux),
          (phrase: p.tu.p7, humeur: HumeurPraxisCandidat.dort),
        ]
      : <Replique>[
          (phrase: p.p1, humeur: HumeurPraxisCandidat.calme),
          (phrase: p.p2, humeur: HumeurPraxisCandidat.heureux),
          (phrase: p.p3, humeur: HumeurPraxisCandidat.calme),
          (phrase: p.p4, humeur: HumeurPraxisCandidat.calme),
          (phrase: p.p5, humeur: HumeurPraxisCandidat.heureux),
          (phrase: p.p6, humeur: HumeurPraxisCandidat.curieux),
          (phrase: p.p7, humeur: HumeurPraxisCandidat.dort),
        ];
}

/// Le temps restant en `mm:ss` (jamais negatif).
String tempsDePause(Duration reste) {
  final int total = reste.isNegative ? 0 : reste.inSeconds;
  final String m = (total ~/ 60).toString().padLeft(2, '0');
  final String s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// La scene de la pause.
class ScenePause extends ConsumerStatefulWidget {
  /// Cree la scene.
  const ScenePause({
    required this.repriseUtc,
    super.key,
    this.priere = false,
    this.tutoie = false,
  });

  /// L'heure de reprise, servie par le serveur.
  final DateTime repriseUtc;

  /// Vrai pour la pause de priere : une phrase paisible, aucune plaisanterie.
  final bool priere;

  /// Vrai pour l'enfant en Interface guidee.
  final bool tutoie;

  /// Toutes les combien la replique change.
  static const Duration rythme = Duration(seconds: 20);

  /// La cle de la scene (tests, captures).
  static const Key cle = ValueKey<String>('scene-pause');

  /// La cle du compte a rebours.
  static const Key cleCompte = ValueKey<String>('scene-pause-compte');

  /// La cle de la replique de Praxis : son panneau (la phrase y est ecrite).
  static const Key cleReplique = PraxisPancarte.clePanneau;

  /// L17 : la phrase « micro et camera fermes pour la pause ».
  static const Key cleMateriel = ValueKey<String>('scene-pause-materiel');

  @override
  ConsumerState<ScenePause> createState() => _EtatScenePause();
}

class _EtatScenePause extends ConsumerState<ScenePause> {
  Timer? _seconde;
  Timer? _tour;
  int _indice = 0;

  @override
  void initState() {
    super.initState();
    _seconde = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) setState(() {});
    });
    _tour = Timer.periodic(ScenePause.rythme, (Timer _) {
      if (mounted) setState(() => _indice++);
    });
  }

  @override
  void dispose() {
    _seconde?.cancel();
    _tour?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AncreServeur? ancre = ref.watch(ancreServeurMesureeProvider).value;
    final DateTime Function() horloge = ref.watch(horlogeAppareilProvider);
    // Sans ancre mesuree, l'appareil ne decide pas du temps qui reste.
    final Duration? reste = ancre == null
        ? null
        : widget.repriseUtc.difference(ancre.a(horloge()).toUtc());
    final bool ecoule = reste != null && reste <= Duration.zero;
    final bool derniereMinute =
        reste != null && !ecoule && reste <= const Duration(minutes: 1);

    final List<Replique> repliques = repliquesDePause(tutoie: widget.tutoie);
    final Replique ordinaire = repliques[_indice % repliques.length];
    final Replique dite = widget.priere
        ? (
            phrase: widget.tutoie
                ? t.salle.scenePause.tu.priere
                : t.salle.scenePause.priere,
            humeur: HumeurPraxisCandidat.calme,
          )
        : ecoule
        ? (
            phrase: t.salle.scenePause.ecoule,
            humeur: HumeurPraxisCandidat.heureux,
          )
        : derniereMinute
        ? (
            phrase: widget.tutoie
                ? t.salle.scenePause.tu.derniereMinute
                : t.salle.scenePause.derniereMinute,
            humeur: HumeurPraxisCandidat.calme,
          )
        : ordinaire;

    return DecoratedBox(
      key: ScenePause.cle,
      decoration: palette.surfaceSunken.decoration(
        borderRadius: AppRadius.arrondiLg,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final double place = math.max(0, c.maxWidth - 2 * AppSpacing.lg);
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // SALF-02 : le Praxis unique et sa pancarte, quelle que soit la
                    // taille de la classe. Son corps est au milieu, la pancarte
                    // deborde d'un cote ; il se reduit pour tenir (comme dans
                    // `scene_classe.dart`).
                    _PraxisDePause(phrase: dite.phrase, place: place),
                    const SizedBox(height: AppSpacing.lg),
                    Semantics(
                      header: true,
                      child: Text(
                        widget.priere
                            ? t.salle.scenePause.titrePriere
                            : t.salle.scenePause.titre,
                        textAlign: TextAlign.center,
                        style: palette.surfaceSunken.applyTo(
                          textes.titleLarge ?? const TextStyle(),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      t.salle.scenePause.reprise(
                        heure: heureChezMoi(widget.repriseUtc),
                      ),
                      key: const ValueKey<String>('scene-pause-reprise'),
                      textAlign: TextAlign.center,
                      style: palette.surfaceSunken.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                    if (reste != null && !ecoule) ...<Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      // Un compte qui change chaque seconde n'est jamais une
                      // region vivante : le lecteur d'ecran le lirait en boucle.
                      Semantics(
                        label:
                            '${t.salle.scenePause.tempsRestant} ${tempsDePause(reste)}',
                        excludeSemantics: true,
                        child: Text(
                          tempsDePause(reste),
                          key: ScenePause.cleCompte,
                          style: palette.surfaceSunken
                              .applyTo(
                                textes.displayMedium ?? const TextStyle(),
                              )
                              .copyWith(
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      widget.tutoie
                          ? t.salle.scenePause.tu.materielFerme
                          : t.salle.scenePause.materielFerme,
                      key: ScenePause.cleMateriel,
                      textAlign: TextAlign.center,
                      style: palette.surfaceSunken.applyTo(
                        textes.bodySmall ?? const TextStyle(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Praxis et sa pancarte dans la pause : son corps au milieu de la scene, la
/// pancarte d'un cote (a gauche en arabe), assez petit pour tenir dans
/// [place] ; 240 au plus (SALF-02).
class _PraxisDePause extends StatelessWidget {
  const _PraxisDePause({required this.phrase, required this.place});

  final String phrase;
  final double place;

  static const double _largeurMax = 240;

  @override
  Widget build(BuildContext context) {
    final Size panneau = PraxisPancarte.panneau(
      context,
      phrase,
      null,
      largeurMax: math.min(PraxisPancarte.largeurPanneauMax, place),
    );
    double largeur = _largeurMax;
    while (largeur > PraxisPancarte.largeurMinimale &&
        PraxisPancarte.largeurCentree(largeur, panneau) > place) {
      largeur -= AppSpacing.xs;
    }
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final Size taille = PraxisPancarte.taillePour(largeur, panneau);
    final double decalage =
        taille.width / 2 -
        PraxisPancarte.centreDuCorps(largeur, panneau, rtl: rtl);
    return Transform.translate(
      offset: Offset(decalage, 0),
      child: PraxisPancarte(phrase: phrase, largeur: largeur),
    );
  }
}
