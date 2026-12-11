import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/cle_audio.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_metriques.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'audio_label.dart';
import 'pressable.dart';

/// Pave numerique geant pour le code de l'eleve.
///
/// **Le code ne quitte jamais l'appareil.** Ce composant ne transmet aucune
/// valeur : il appelle [onCodeComplet] avec le code saisi, et c'est a la
/// verification **locale** de le comparer a l'empreinte conservee dans le
/// stockage securise. Aucun chemin de ce widget n'envoie le code au reseau
/// (ADR-005, authentification enfant).
class PinPad extends StatefulWidget {
  /// Cree un pave numerique.
  const PinPad({
    required this.onCodeComplet,
    super.key,
    this.longueur = 4,
    this.enErreur = false,
    this.coteMax,
  });

  /// Appele quand [longueur] chiffres ont ete saisis. La verification est
  /// locale, ce rappel ne doit alimenter aucun appel reseau avec le code.
  final void Function(String code) onCodeComplet;

  /// Nombre de chiffres attendus.
  final int longueur;

  /// Affiche l'etat d'echec de la derniere tentative.
  final bool enErreur;

  /// Le cote maximal d'une touche, en points ; `null` : 1,4 fois la cible
  /// tactile du mode (100 en Interface guidee). Les maquettes de l'appareil de
  /// l'eleve (L9) posent des touches de 76 : les quatre rangees tiennent alors
  /// sur un telephone de 844 de haut, sans defiler pour atteindre le 0.
  final double? coteMax;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _saisie = '';

  void _ajouter(int chiffre) {
    if (_saisie.length >= widget.longueur) {
      return;
    }
    // Le passage d'un cran, l'un des trois seuls usages haptiques du produit
    // (`docs/archive/2026-09-pre-remise-a-plat/design/04-systeme-mouvement.md` section 6). Il double la pastille
    // qui se remplit : un enfant qui ne regarde pas l'ecran sait qu'un chiffre
    // est entre.
    unawaited(HapticFeedback.selectionClick());
    setState(() => _saisie += '$chiffre');
    if (_saisie.length == widget.longueur) {
      final String code = _saisie;
      setState(() => _saisie = '');
      widget.onCodeComplet(code);
    }
  }

  /// Chiffre porte par une touche du clavier physique (rangee du haut ou pave
  /// numerique), ou `null`. Echap, lettres et le reste ne font rien.
  static int? _chiffreDe(LogicalKeyboardKey touche) {
    final Map<LogicalKeyboardKey, int> table = <LogicalKeyboardKey, int>{
      LogicalKeyboardKey.digit0: 0,
      LogicalKeyboardKey.digit1: 1,
      LogicalKeyboardKey.digit2: 2,
      LogicalKeyboardKey.digit3: 3,
      LogicalKeyboardKey.digit4: 4,
      LogicalKeyboardKey.digit5: 5,
      LogicalKeyboardKey.digit6: 6,
      LogicalKeyboardKey.digit7: 7,
      LogicalKeyboardKey.digit8: 8,
      LogicalKeyboardKey.digit9: 9,
      LogicalKeyboardKey.numpad0: 0,
      LogicalKeyboardKey.numpad1: 1,
      LogicalKeyboardKey.numpad2: 2,
      LogicalKeyboardKey.numpad3: 3,
      LogicalKeyboardKey.numpad4: 4,
      LogicalKeyboardKey.numpad5: 5,
      LogicalKeyboardKey.numpad6: 6,
      LogicalKeyboardKey.numpad7: 7,
      LogicalKeyboardKey.numpad8: 8,
      LogicalKeyboardKey.numpad9: 9,
    };
    return table[touche];
  }

  /// Clavier physique (lot L1) : un appui de touche saisit un chiffre, comme un
  /// toucher ; la repetition d'une touche maintenue ne saisit rien de plus.
  /// Le focus reste sur le pave : aucun champ texte, donc aucun clavier a
  /// l'ecran sur telephone, et aucun collage possible.
  KeyEventResult _surTouche(FocusNode noeud, KeyEvent evenement) {
    if (evenement is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey touche = evenement.logicalKey;
    final HardwareKeyboard clavier = HardwareKeyboard.instance;
    if (clavier.isControlPressed ||
        clavier.isMetaPressed ||
        clavier.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final int? chiffre = _chiffreDe(touche);
    if (chiffre != null) {
      _ajouter(chiffre);
      return KeyEventResult.handled;
    }
    if (touche == LogicalKeyboardKey.backspace ||
        touche == LogicalKeyboardKey.delete) {
      _effacer();
      return KeyEventResult.handled;
    }
    // Entree : le code se valide a la derniere pastille (comme au toucher),
    // donc il n'y a jamais de saisie complete en attente ; la touche ne fait rien.
    return KeyEventResult.ignored;
  }

  void _effacer() {
    if (_saisie.isEmpty) {
      return;
    }
    setState(() => _saisie = _saisie.substring(0, _saisie.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = AppMetriques.of(context);
    final double cote = widget.coteMax == null
        ? metriques.cibleTactile * 1.4
        : math.min(metriques.cibleTactile * 1.4, widget.coteMax!);

    final bool ordinateur = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => false,
      _ => true,
    };

    return Focus(
      autofocus: true,
      onKeyEvent: _surTouche,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const AudioLabel(cle: ClesAudio.pinTitre),
          if (ordinateur) ...<Widget>[
            Ecart.vSm,
            Text(
              t.pin.clavier,
              textAlign: TextAlign.center,
              style: palette.surfaceCanvas.applyTo(
                Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
              ),
            ),
          ],
          Ecart.vXl,
          _Pastilles(
            remplies: _saisie.length,
            total: widget.longueur,
            enErreur: widget.enErreur,
          ),
          if (widget.enErreur) ...<Widget>[
            Ecart.vMd,
            // Encre d'alerte, et non `surfaceAlert.applyTo` : cette paire porte du
            // blanc, prevu pour un fond rouge. Pose sur le fond general, le
            // message etait ecrit en blanc sur clair, a 1.19:1. Il existait dans
            // l'arbre et pas a l'ecran.
            Text(
              t.pin.erreur,
              style: palette.inkAlert.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          Ecart.vXxl,
          // Un pave numerique n'est jamais en miroir : 1 2 3 se lit de gauche a
          // droite en arabe comme en francais (le clavier d'un telephone, d'une
          // carte, d'un digicode). Seuls les libelles suivent la langue.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final List<int> ligne in const <List<int>>[
                  <int>[1, 2, 3],
                  <int>[4, 5, 6],
                  <int>[7, 8, 9],
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (final int chiffre in ligne)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            child: _Touche(
                              chiffre: chiffre,
                              cote: cote,
                              onPress: () => _ajouter(chiffre),
                            ),
                          ),
                      ],
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: cote + AppSpacing.lg,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: _Touche(
                        chiffre: 0,
                        cote: cote,
                        onPress: () => _ajouter(0),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: Pressable(
                        onPress: _effacer,
                        libelleSemantique: t.pin.effacer,
                        child: SizedBox(
                          width: cote,
                          height: cote,
                          child: IconTheme(
                            data: IconThemeData(
                              color: palette.surfaceCanvas.onBackground,
                              size: AppSpacing.xxl,
                            ),
                            child: Icon(AppIcons.effacer.repos),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Touche extends StatelessWidget {
  const _Touche({
    required this.chiffre,
    required this.cote,
    required this.onPress,
  });

  final int chiffre;
  final double cote;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Registre doux, et non l'aplat violet d'origine : dix touches pleines
    // faisaient dix zones saturees sur un meme ecran, la ou la regle n'en
    // autorise qu'une (`docs/archive/2026-09-pre-remise-a-plat/design/01-systeme-visuel.md` section 3). Le
    // contour fort porte la lisibilite du bouton, la teinte porte son
    // appartenance a l'accent.
    final AppColorPair paire = palette.washAccent;

    return Pressable.selon(
      onPress: onPress,
      libelleSemantique: '$chiffre',
      respecterCibleTactile: false,
      arrondiFocus: AppRadius.arrondiFull,
      // Le chiffre se lit une fois, par le libelle de la touche (UX-027,
      // WCAG 2.2 AA 4.1.2) : le dessin est exclu de la semantique, sinon la
      // touche etait lue « 2, 2 ».
      constructeur: (BuildContext contexte, EtatPression etat) =>
          ExcludeSemantics(
            child: Container(
              width: cote,
              height: cote,
              alignment: Alignment.center,
              decoration: paire.decoration(
                borderRadius: AppRadius.arrondiFull,
                side: etat.survole || etat.presse
                    ? palette.borderStrong.asBorderSide(width: 2)
                    : palette.borderResting.asBorderSide(width: 2),
              ),
              // Le style chiffre, et non `headlineMedium` : ce role est un titre en
              // DM Sans, police sans chiffres tabulaires. Un chiffre de touche se
              // lit en Plus Jakarta Sans, comme tous les codes du produit.
              //
              // La touche a une taille fixe : a 200 % de texte, le chiffre
              // debordait sur l'anneau (capture 0b du 24/09/2026). Il remplit
              // desormais la touche au plus, sans jamais etre coupe.
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$chiffre',
                    style: paire.applyTo(AppTypography.chiffre()),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

class _Pastilles extends StatelessWidget {
  const _Pastilles({
    required this.remplies,
    required this.total,
    required this.enErreur,
  });

  final int remplies;
  final int total;
  final bool enErreur;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair pleine = enErreur
        ? palette.surfaceAlert
        : palette.surfacePrimary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < total; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Container(
              width: AppSpacing.xl,
              height: AppSpacing.xl,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < remplies ? pleine.background : null,
                border: Border.fromBorderSide(
                  palette.borderResting.asBorderSide(width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
