// V1-E-ELEVES-FAMILLES-B : les signalements ouverts du dossier de l'eleve
// (DECISIONS C7 : ils apparaissent sur le dossier de l'eleve, visibles par la
// direction). Lecture seule : un signalement se traite depuis les alertes de
// la direction (D1-bis). Un signalement de securite d'un enfant n'est jamais
// notifie a la famille (C2) : ici, c'est la direction qui lit.
//
// Source unique aujourd'hui : les signalements deposes par un enseignant. La
// section le dit. Aucune lecture serveur n'existe pour ceux de la famille ni de
// l'eleve adulte : on n'invente pas leur affichage.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/reponse_geste.dart' show CapaciteManquante;
import '../../../core/gestion_eleves/signalements_eleve.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/tc_parcours/libelles_parcours.dart'
    show libelleCategorieSignalement;
import '../../../core/tc_parcours/student_concern.dart' show StatutSignalement;
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import 'fournisseurs_dossier.dart';

/// La section « Signalements ».
class SectionSignalementsDossier extends ConsumerWidget {
  /// Cree la section.
  const SectionSignalementsDossier({
    required this.matricule,
    required this.formatDate,
    super.key,
  });

  /// Le matricule de l'eleve (la file existante se filtre par lui).
  final String matricule;

  /// La date, ecrite comme le reste de la fiche.
  final String Function(DateTime) formatDate;

  /// La cle de la section.
  static const Key cle = ValueKey<String>('dossier-signalements');

  String _statut(StatutSignalement? s) {
    final k = t.ge.eleves.dossier.signalements;
    return switch (s) {
      StatutSignalement.ouvert || null => k.ouvert,
      StatutSignalement.enExamen => k.enExamen,
      StatutSignalement.transmis => k.transmis,
      StatutSignalement.clos => k.clos,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.signalements;
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    // Un collaborateur sans `eleves.signalements` ne voit pas la section ;
    // le serveur refuse de toute facon.
    if (!caps.a(CapaciteDirection.elevesSignalements)) {
      return const SizedBox.shrink();
    }
    final AsyncValue<List<SignalementEleve>> lecture = ref.watch(
      signalementsEleveProvider(matricule),
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final Widget corps;
    if (lecture.hasError) {
      corps = Text(
        lecture.error is CapaciteManquante ? k.indisponible : k.erreur,
        style: muet,
      );
    } else if (lecture.value == null) {
      corps = const Skeleton.texte(lignes: 2);
    } else if (lecture.value!.isEmpty) {
      corps = Text(k.aucun, style: muet);
    } else {
      corps = CarteLignes(
        lignes: <Widget>[
          for (final SignalementEleve s in lecture.value!)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        s.categorie == null
                            ? k.ouvert
                            : libelleCategorieSignalement(s.categorie!),
                        style: palette.inkStrong.applyTo(
                          textes.titleSmall ?? const TextStyle(),
                        ),
                      ),
                      if (s.prioritaire)
                        StatusPill(
                          libelle: k.prioritaire,
                          ton: TonEtat.alerte,
                        ),
                      StatusPill(
                        libelle: _statut(s.statut),
                        ton: TonEtat.neutre,
                      ),
                      if (s.creeLe case final DateTime d)
                        Text(formatDate(d), style: muet),
                    ],
                  ),
                  if (s.note case final String n when n.isNotEmpty) ...<Widget>[
                    Ecart.vSm,
                    Text(
                      k.note,
                      style: palette.inkMuted.applyTo(
                        textes.labelMedium ?? const TextStyle(),
                      ),
                    ),
                    Text(isolerSens(n), style: textes.bodyMedium),
                  ],
                ],
              ),
            ),
        ],
      );
    }
    return KeyedSubtree(
      key: cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Ecart.vXxl,
          SectionHeader(titre: k.titre),
          Ecart.vSm,
          corps,
          Ecart.vSm,
          Text(k.portee, style: muet),
          if (lecture.value?.isNotEmpty ?? false) Text(k.traiter, style: muet),
        ],
      ),
    );
  }
}
