import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/vus/vus_compte.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import 'aides_studio.dart';
import 'libelles_studio.dart';

/// La cle retenue quand la premiere arrivee est finie.
const String vuBienvenueStudio = 'studio.bienvenue';

/// La cle retenue quand le guide est lu depuis la premiere arrivee.
const String vuGuideStudio = 'studio.guide';

/// La cle retenue quand les points a verifier sont lus.
const String vuGrilleStudio = 'studio.grille';

/// La premiere arrivee : la mission, et trois premiers pas.
class BienvenueStudio extends ConsumerWidget {
  /// Cree la premiere arrivee.
  const BienvenueStudio({
    required this.studio,
    required this.vus,
    required this.onTache,
    super.key,
  });

  /// La mission.
  final MonStudio studio;

  /// Ce que la personne a deja vu.
  final Set<String> vus;

  /// Ouvre la premiere tache.
  final void Function(TacheStudio) onTache;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = t.studio.bienvenue;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final bool etudier = studio.travaux.contains(TravailStudio.etudier);
    final bool guideLu = vus.contains(vuGuideStudio);
    final bool grilleLue = vus.contains(vuGrilleStudio);
    final int pas = !guideLu
        ? 0
        : !grilleLue
        ? 1
        : 2;
    final List<(String, String)> etapes = <(String, String)>[
      (etudier ? b.guide : t.studio.entretien.titre, guideLu ? b.fait : ''),
      (b.grille, grilleLue ? b.fait : ''),
      (b.premiere, b.rythme),
    ];
    Future<void> avancer() async {
      final VusDuCompte memoire = ref.read(vusProvider.notifier);
      switch (pas) {
        case 0:
          await ouvrirAideEcrite(
            context,
            etudier ? AideEcrite.guide : AideEcrite.entretien,
          );
          await memoire.marquer(vuGuideStudio);
        case 1:
          await ouvrirAideEcrite(context, AideEcrite.grille);
          await memoire.marquer(vuGrilleStudio);
        default:
          await memoire.marquer(vuBienvenueStudio);
          if (studio.taches case [final TacheStudio premiere, ...]) {
            onTache(premiere);
          }
      }
    }

    final ObjectifStudio? objectif = studio.objectif;
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppCard(
              surface: palette.washAccent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    b.mission,
                    style: palette.washAccent.applyTo(
                      textes.titleSmall ?? const TextStyle(),
                    ),
                  ),
                  Ecart.vXs,
                  Text(
                    phraseMission(studio),
                    style: palette.washAccent.applyTo(
                      textes.titleLarge ?? const TextStyle(),
                    ),
                  ),
                  if (objectif != null) ...<Widget>[
                    Ecart.vXs,
                    Text(
                      t.studio.rythme(
                        jour: objectif.jour,
                        semaine: objectif.semaine,
                      ),
                      style: palette.washAccent.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Ecart.vLg,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(b.pas, style: textes.titleMedium),
                  ),
                  for (final (int i, (String, String) e) in etapes.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.lg),
                      child: Row(
                        children: <Widget>[
                          _Pas(numero: i + 1, fait: i < pas, courant: i == pas),
                          Ecart.hLg,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(e.$1, style: textes.titleSmall),
                                if (e.$2.isNotEmpty) TexteDiscret(e.$2),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  Ecart.vXl,
                  ActionPrincipale(
                    key: const ValueKey<String>('studio-premier-pas'),
                    libelle: etapes[pas].$1,
                    onPress: () => unawaited(avancer()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une petite porte numerotee, pleine quand le pas est fait.
class _Pas extends StatelessWidget {
  const _Pas({required this.numero, required this.fait, required this.courant});

  final int numero;
  final bool fait;
  final bool courant;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair paire = fait
        ? palette.surfacePrimary
        : courant
        ? palette.washAccent
        : palette.surfaceRaised;
    return SizedBox(
      width: AppSpacing.section,
      height: AppSpacing.titreEcran,
      child: DecoratedBox(
        decoration: paire.decoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppSpacing.xl),
            bottom: Radius.circular(AppSpacing.xs),
          ),
          side: fait
              ? null
              : (courant ? palette.inkAccent : palette.borderResting)
                    .asBorderSide(width: 1.5),
        ),
        child: Center(
          child: fait
              ? Icon(AppIcons.succes.repos, color: paire.onBackground)
              : Text(
                  '$numero',
                  style: paire.applyTo(
                    Theme.of(context).textTheme.titleMedium ??
                        const TextStyle(),
                  ),
                ),
        ),
      ),
    );
  }
}
