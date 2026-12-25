import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderProxyBox;
import 'package:flutter/services.dart';

import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/barre_precedent_suivant.dart';

/// Une fleche de page du Mushaf, ronde, hors de la page.
///
/// Le bouton rond est celui de `BarrePrecedentSuivant` ([FlecheRonde]), mais posee **de chaque cote de la page**
/// et non sous elle. Le glyphe est celui des jetons ; il est retourne ici,
/// selon le cote, jamais selon la langue de l'interface : un Mushaf se feuillette
/// de la droite vers la gauche en francais comme en arabe.
class FlechePageMushaf extends StatelessWidget {
  /// Cree une fleche.
  const FlechePageMushaf({
    required this.libelle,
    required this.versLaGauche,
    required this.onPress,
    this.cote,
    super.key,
  });

  /// Le cote du disque ; par defaut la cible tactile.
  final double? cote;

  /// Ce que le lecteur d'ecran annonce.
  final String libelle;

  /// Vrai : fleche du bord gauche, qui pointe vers la gauche.
  final bool versLaGauche;

  /// `null` : borne atteinte, la fleche n'est pas rendue (sa place reste).
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) => FlecheRonde(
    libelle: libelle,
    onPress: onPress,
    retourne: versLaGauche,
    cote: cote,
  );
}

/// La page encadree de ses deux fleches (tablette et bureau).
///
/// Les fleches sont symetriques, centrees verticalement, dans deux colonnes
/// reservees : elles ne chevauchent jamais le texte. **La page suivante est a
/// gauche**, comme quand on feuillette un livre arabe : la fleche de gauche est
/// « page suivante », celle de droite « page precedente ». Les touches
/// gauche et droite font de meme.
class PageAvecFlechesMushaf extends StatelessWidget {
  /// Cree l'encadrement.
  const PageAvecFlechesMushaf({
    required this.libellePrecedente,
    required this.libelleSuivante,
    required this.onPrecedente,
    required this.onSuivante,
    required this.child,
    this.cote,
    this.focusAuto = true,
    super.key,
  });

  /// Le cote des fleches ; par defaut la cible tactile.
  final double? cote;

  /// Vrai : la page prend le focus clavier a l'ouverture (lecteur du Coran).
  /// La salle le laisse a ses propres raccourcis.
  final bool focusAuto;

  /// Le libelle de la fleche de droite.
  final String libellePrecedente;

  /// Le libelle de la fleche de gauche.
  final String libelleSuivante;

  /// `null` a la premiere page.
  final VoidCallback? onPrecedente;

  /// `null` a la derniere page.
  final VoidCallback? onSuivante;

  /// La page.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final TextDirection sens = Directionality.of(context);
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowLeft): ?onSuivante,
        const SingleActivator(LogicalKeyboardKey.arrowRight): ?onPrecedente,
      },
      child: Focus(
        autofocus: focusAuto,
        // Les fleches du clavier appartiennent a la page, pas a un champ : le
        // focus reste sur elle tant qu'aucun autre controle ne le prend.
        child: Directionality(
          // Cote physique : gauche et droite ne suivent pas la langue.
          textDirection: TextDirection.ltr,
          child: Row(
            children: <Widget>[
              FlechePageMushaf(
                libelle: libelleSuivante,
                versLaGauche: true,
                onPress: onSuivante,
                cote: cote,
              ),
              Expanded(
                child: Directionality(textDirection: sens, child: child),
              ),
              FlechePageMushaf(
                libelle: libellePrecedente,
                versLaGauche: false,
                onPress: onPrecedente,
                cote: cote,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La page d'un telephone couche, une fleche posee sur chacune de ses marges.
///
/// La hauteur manque : aucune rangee sous la page. La page garde sa largeur : les
/// fleches tiennent dans [bande], entre le bord et son texte, au milieu de la
/// hauteur, et restent la quand elle defile. **La page suivante est a gauche**,
/// comme dans [PageAvecFlechesMushaf].
///
/// Debout, elle ne pose rien ; elle reste autour de la page, qui ne se refait pas
/// quand le telephone tourne : on garde celle qu'on lisait.
class FlechesSurLesMarges extends StatelessWidget {
  /// Cree les deux fleches par-dessus la page.
  const FlechesSurLesMarges({
    required this.bande,
    required this.libellePrecedente,
    required this.libelleSuivante,
    required this.onPrecedente,
    required this.onSuivante,
    required this.child,
    super.key,
  });

  /// Ce qui est libre de chaque cote, du bord de l'ecran au texte de la page ;
  /// `null` : aucune fleche.
  final double? bande;

  /// Le libelle de la fleche de droite.
  final String libellePrecedente;

  /// Le libelle de la fleche de gauche.
  final String libelleSuivante;

  /// `null` a la premiere page.
  final VoidCallback? onPrecedente;

  /// `null` a la derniere page.
  final VoidCallback? onSuivante;

  /// La page.
  final Widget child;

  @override
  Widget build(BuildContext context) => Directionality(
    // Cote physique : le debut est a gauche, en toute langue.
    textDirection: TextDirection.ltr,
    child: Stack(
      children: <Widget>[
        Positioned.fill(
          child: Directionality(
            textDirection: Directionality.of(context),
            child: child,
          ),
        ),
        if (bande case final double bande) ...<Widget>[
          _fleche(context, bande, gauche: true),
          _fleche(context, bande, gauche: false),
        ],
      ],
    ),
  );

  Widget _fleche(BuildContext context, double bande, {required bool gauche}) {
    final double cible = AppMetriques.of(context).cibleTactile;
    // Le disque, avec un rien d'air ; le doigt garde sa cible, vers la page.
    final double disque = math.min(cible, bande - AppSpacing.xs / 2);
    final double bord = (bande - disque) / 2;
    final double reste = math.max(bord, cible - disque - bord);
    final double hauteur = (cible - disque) / 2;
    return PositionedDirectional(
      start: gauche ? 0 : null,
      end: gauche ? null : 0,
      top: 0,
      bottom: 0,
      child: Center(
        child: _LaisseGlisser(
          child: FlecheRonde(
            libelle: gauche ? libelleSuivante : libellePrecedente,
            onPress: gauche ? onSuivante : onPrecedente,
            retourne: gauche,
            cote: disque,
            marge: EdgeInsetsDirectional.fromSTEB(
              gauche ? bord : reste,
              hauteur,
              gauche ? reste : bord,
              hauteur,
            ),
          ),
        ),
      ),
    );
  }
}

/// Un bouton pose sur une page qui defile : le toucher est pour lui, glisser a
/// partir de lui est pour elle (les pouces tiennent le telephone juste la).
class _LaisseGlisser extends SingleChildRenderObjectWidget {
  const _LaisseGlisser({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduLaisseGlisser();
}

class _RenduLaisseGlisser extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    super.hitTest(result, position: position);
    // Faux : ce qui est dessous recoit le doigt lui aussi.
    return false;
  }
}
