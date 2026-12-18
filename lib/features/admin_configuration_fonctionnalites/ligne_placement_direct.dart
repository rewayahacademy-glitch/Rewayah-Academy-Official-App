import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_vitrine_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/status_pill.dart';

/// VT-D : l'interrupteur `vitrine.placement_direct_famille`.
///
/// Le serveur dit si le placement direct est branche (`placementDirectBranche`).
/// Tant qu'il ne l'est pas, la ligne le dit en une phrase vraie et montre
/// « Éteint » sans commande : un interrupteur qui ne peut pas aboutir n'est pas
/// rendu. Quand il l'est, la ligne porte l'avertissement et un vrai
/// interrupteur ; un refus du serveur est dit avec sa phrase.
class LignePlacementDirect extends ConsumerStatefulWidget {
  /// Cree la ligne.
  const LignePlacementDirect({super.key});

  /// La cle de la ligne.
  static const Key cle = ValueKey<String>('config-placement-direct');

  /// La cle de l'interrupteur (rendu seulement quand le serveur le permet).
  static const Key cleInterrupteur = ValueKey<String>(
    'config-placement-direct-interrupteur',
  );

  @override
  ConsumerState<LignePlacementDirect> createState() => _LigneEtat();
}

class _LigneEtat extends ConsumerState<LignePlacementDirect> {
  String? _erreur;
  bool _enCours = false;

  Future<void> _regler(bool actif) async {
    final k = t.ge.vitrine.interrupteur;
    setState(() {
      _erreur = null;
      _enCours = true;
    });
    try {
      await ref
          .read(portVitrineDirectionProvider)
          .reglerPlacementDirect(actif, motif: k.motif, cle: const Uuid().v4());
      ref.invalidate(reglagesVitrineProvider);
    } on GesteRefuse catch (e) {
      if (mounted) {
        setState(() => _erreur = phraseDuCode(t, e.code, e.params));
      }
    } on Object {
      if (mounted) setState(() => _erreur = k.erreur);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.vitrine.interrupteur;
    final AsyncValue<ReglagesVitrine> lecture = ref.watch(
      reglagesVitrineProvider,
    );
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final ReglagesVitrine? r = lecture.value;
    // Tant que le serveur n'a pas repondu, ou s'il ne sait pas le faire, la
    // ligne est en lecture : jamais un interrupteur qui ne peut pas aboutir.
    final bool commande = r != null && r.placementDirectBranche;
    final String description = lecture.hasError
        ? k.lecture
        : r == null
        ? k.detail
        : commande
        ? '${k.detail} ${k.avertissement}'
        : '${k.detail} ${k.nonBranche}';
    return KeyedSubtree(
      key: LignePlacementDirect.cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SettingRow(
            title: k.titre,
            description: description,
            icon: AppIcons.classes,
            // H11-SUITE : une regle des inscriptions de toutes les familles
            // attend le serveur, attente visible, jamais posee d'avance.
            enCours: commande && _enCours,
            controle: commande
                ? Switch.adaptive(
                    key: LignePlacementDirect.cleInterrupteur,
                    value: r.placementDirectFamille,
                    onChanged: _enCours
                        ? null
                        : (bool v) => unawaited(_regler(v)),
                  )
                : StatusPill(
                    libelle: r?.placementDirectFamille == true
                        ? k.allume
                        : k.eteint,
                    ton: TonEtat.neutre,
                  ),
          ),
          if (_erreur case final String e)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.lg,
                top: AppSpacing.xs,
              ),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  e,
                  style: palette.inkAlert.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
