// « Votre enseignant est en classe. », sur la carte de la seance (directeur,
// 23/12/2026) : un repere qu'on lit sans ouvrir la seance. Le serveur dit
// l'etat (`enseignantEnClasseProvider`) ; rien n'est calcule ici.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../widgets/pastille_etat_seance.dart' show PointDirect;
import 'port_salle_attente.dart';

/// Vrai quand le serveur dit l'enseignant de [seanceId] en classe. Sans seance a
/// suivre, rien n'est lu : faux.
bool enseignantLuEnClasse(WidgetRef ref, String? seanceId) =>
    seanceId != null &&
    ref.watch(enseignantEnClasseProvider(seanceId).select(estEnClasse));

/// La ligne « Votre enseignant est en classe. » d'une seance. Rien a dire (pas
/// lu, hors ligne, trop tot) : aucune place prise.
class LigneEnseignantEnClasse extends ConsumerWidget {
  /// Cree la ligne.
  const LigneEnseignantEnClasse({
    required this.seanceId,
    required this.entreePossible,
    super.key,
    this.tutoie = false,
    this.encre,
  });

  /// La seance. `null` (pas encore creee) : rien n'est lu.
  final String? seanceId;

  /// Voir [phraseEnseignantEnClasse].
  final bool entreePossible;

  /// L'eleve mineur ou en Interface guidee est tutoye.
  final bool tutoie;

  /// L'encre sur une surface pleine (la tuile de l'enfant) ; `null` : celle de
  /// la carte.
  final AppInkColor? encre;

  /// La cle de la phrase (tests).
  static const Key phraseKey = ValueKey<String>('enseignant-en-classe');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? id = seanceId;
    if (id == null) return const SizedBox.shrink();
    final EtatAttenteSalle? etat = ref
        .watch(enseignantEnClasseProvider(id))
        .value;
    final String? phrase = phraseEnseignantEnClasse(
      etat,
      tutoie: tutoie,
      entreePossible: entreePossible,
    );
    if (phrase == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final bool present = etat?.enseignantPresent ?? false;
    final AppInkColor couleur =
        encre ?? (present ? palette.inkSuccess : palette.inkMuted);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox.square(
              dimension: AppSpacing.xl,
              child: Center(
                child: present
                    ? const PointDirect()
                    : IconTheme(
                        data: couleur.asIconTheme(size: AppSpacing.xl),
                        child: Icon(AppIcons.attente.repos),
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                phrase,
                key: phraseKey,
                style: couleur.applyTo(
                  Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
