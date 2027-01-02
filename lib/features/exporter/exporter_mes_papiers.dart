// « Exporter » sur la page des documents d'une personne (« carte et
// documents ») : son emploi du temps, selon ce qu'elle est. La carte, le
// certificat et les attestations sont deja sur la page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/documents/carte_membre.dart';
import '../../core/documents/service_papier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/planning/service_planning.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../documents_attestes/section_attestes.dart';
import '../semaine/lignes_semaine.dart';
import '../semaine/modele_semaine.dart';
import 'dessin_semaine.dart';
import 'exporter.dart';

/// Le bouton de la page des documents de la personne connectee.
class ExporterMesPapiers extends ConsumerWidget {
  /// Cree le bouton pour les [espaces] de ses cartes.
  const ExporterMesPapiers({
    required this.espaces,
    required this.personneId,
    required this.demandee,
    this.direction = false,
    super.key,
  });

  /// La personne de la page.
  final String personneId;

  /// Ce que la page a demande au serveur ; nul : sa propre page.
  final String? demandee;

  /// La direction sur la page d'une personne : les papiers d'un eleve.
  final bool direction;

  /// Ses espaces.
  final Set<EspaceCarte> espaces;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool soi = demandee == null;
    final List<LienPapier> certificat = lienDuCertificat(
      context,
      ref,
      personneId: personneId,
      demandee: demandee,
    );
    // L'argent : au parent sur sa propre page, jamais a un enfant.
    final List<LienPapier> recus = soi && espaces.contains(EspaceCarte.tuteur)
        ? liensDesRecus(context, ref)
        : const <LienPapier>[];
    final String? semaine = !soi
        ? null
        : espaces.contains(EspaceCarte.enseignant)
        ? Routes.enseignantSemaine
        : espaces.contains(EspaceCarte.tuteur)
        ? Routes.tuteurSemaine
        : null;
    if (direction && espaces.contains(EspaceCarte.eleve)) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: BoutonExporter(
            sujet: SujetExport.eleve,
            id: personneId,
            liens: certificat,
          ),
        ),
      );
    }
    final bool eleve =
        soi && semaine == null && espaces.contains(EspaceCarte.eleve);
    if (semaine == null && !eleve && certificat.isEmpty && recus.isEmpty) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: BoutonExporter.papiers(
          papiers: <PapierPret>[if (eleve) _emploi(ref)],
          liens: <LienPapier>[
            if (semaine != null)
              (
                cle: 'emploi',
                libelle: t.exporter.papier.emploi,
                ouvrir: () =>
                    unawaited(GoRouter.of(context).push<void>(semaine)),
              ),
            if (soi && espaces.contains(EspaceCarte.enseignant))
              (
                cle: 'revenus',
                libelle: t.exporter.papier.revenus,
                ouvrir: () => unawaited(
                  GoRouter.of(context).push<void>(Routes.enseignantRevenus),
                ),
              ),
            ...certificat,
            ...recus,
          ],
        ),
      ),
    );
  }

  /// L'emploi du temps d'un eleve, de ses propres seances.
  PapierPret _emploi(WidgetRef ref) => PapierPret(
    cle: 'emploi-du-temps',
    nom: (Traductions l) => l.exporter.papier.emploi,
    service: ServicePapier.planification,
    preparer: () async {
      final List<Seance> seances = await ref.read(seancesProvider.future);
      final DateTime maintenant = DateTime.now();
      return pagesSemaine(
        () => composerSemaine(
          titre: t.semaine.mienne,
          lignes: lignesFamille(
            <Seance>[
              for (final Seance s in seances)
                if (surLaPage(s.debut, maintenant, change: false)) s,
            ],
            maintenant: maintenant,
            pourSoi: true,
          ),
          maintenant: maintenant,
        ),
        titre: () => t.semaine.mienne,
        service: ServicePapier.planification,
        date: maintenant,
      );
    },
  );
}
