import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enseignant/absence_remplacement.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/pastille_etat_seance.dart';
import '../journee/journee_page.dart' show dateLisible;

/// H26 (18/12/2026) : les seances annulees de la Classe [groupeId] qui
/// viennent avant sa prochaine seance vivante, chacune avec sa raison.
///
/// Pourquoi ce bloc : la carte de la prochaine seance (`CarteSession`) lit
/// l'horloge de la Classe (`horloge_classe`), qui ne rend que les seances
/// vivantes et saute un creneau deja occupe par une seance, meme annulee.
/// Cette carte ne montre donc jamais une seance annulee (`seanceAnnuleeProvider`
/// reste a `false`) : l'enseignant voyait la seance d'apres sans savoir que
/// celle-ci tombait. Les seances de l'enseignant (`mes_seances_enseignant_v`)
/// portent le statut et le motif ecrits par le serveur (ELV-2-BIS) : on les
/// lit, on n'invente rien.
///
/// Retenues : les seances annulees de la Classe pas encore finies, plus tot
/// que la prochaine seance vivante ; sans seance vivante a venir (Classe
/// fermee), la plus proche seulement. Rien a dire : rien de rendu, ni
/// l'ecart [ecartApres].
class SeancesAnnuleesClasse extends ConsumerWidget {
  /// Cree le bloc.
  const SeancesAnnuleesClasse({
    required this.groupeId,
    this.ecartApres,
    this.horloge = DateTime.now,
    super.key,
  });

  /// La Classe.
  final String groupeId;

  /// L'ecart pose apres le bloc, seulement quand il rend quelque chose.
  final Widget? ecartApres;

  /// L'instant present (injecte par les tests).
  final DateTime Function() horloge;

  /// La cle du bloc.
  static const Key cle = ValueKey<String>('fiche-seances-annulees');

  /// La cle de la raison d'une seance.
  static Key cleRaison(String seanceId) =>
      ValueKey<String>('fiche-seance-annulee-motif-$seanceId');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // HEURES-PROFIL H1 : les heures suivent le fuseau du profil.
    ref.watch(monHorlogeProvider);
    final List<SeanceEnseignant> annulees = seancesAnnuleesAvantProchaine(
      ref.watch(seancesEnseignantProvider).value,
      groupeId,
      horloge(),
    );
    if (annulees.isEmpty) return const SizedBox.shrink();
    final Map<String, EtatAbsence> absences = ref.watch(etatsAbsenceProvider);
    final AppPalette palette = AppPalette.of(context);
    final Widget? apres = ecartApres;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppCard(
          key: cle,
          surface: surfaceCarteSeance(palette, annulee: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: PastilleEtatSeance(etat: EtatPastilleSeance.annulee),
              ),
              for (int i = 0; i < annulees.length; i++) ...<Widget>[
                if (i == 0)
                  Ecart.vMd
                else ...<Widget>[Ecart.vMd, const FiletCarte(), Ecart.vMd],
                _SeanceAnnulee(
                  seance: annulees[i],
                  absence: absences[annulees[i].id],
                ),
              ],
            ],
          ),
        ),
        ?apres,
      ],
    );
  }
}

/// Les seances annulees de [groupeId] a dire avant la carte de la prochaine
/// seance, dans l'ordre du temps (voir [SeancesAnnuleesClasse]). **Pure.**
List<SeanceEnseignant> seancesAnnuleesAvantProchaine(
  List<SeanceEnseignant>? seances,
  String groupeId,
  DateTime maintenant,
) {
  final List<SeanceEnseignant> aVenir =
      <SeanceEnseignant>[
        for (final SeanceEnseignant s in seances ?? const <SeanceEnseignant>[])
          if (s.groupeId == groupeId && !s.aCreer && s.fin.isAfter(maintenant))
            s,
      ]..sort(
        (SeanceEnseignant a, SeanceEnseignant b) => a.debut.compareTo(b.debut),
      );
  DateTime? prochaineVivante;
  for (final SeanceEnseignant s in aVenir) {
    if (!(s.statut?.estAnnulee ?? false)) {
      prochaineVivante = s.debut;
      break;
    }
  }
  final List<SeanceEnseignant> annulees = <SeanceEnseignant>[
    for (final SeanceEnseignant s in aVenir)
      if ((s.statut?.estAnnulee ?? false) &&
          (prochaineVivante == null || s.debut.isBefore(prochaineVivante)))
        s,
  ];
  if (prochaineVivante == null && annulees.length > 1) {
    return <SeanceEnseignant>[annulees.first];
  }
  return annulees;
}

/// Une seance annulee : le jour et l'horaire barres, puis pourquoi.
class _SeanceAnnulee extends StatelessWidget {
  const _SeanceAnnulee({required this.seance, required this.absence});

  final SeanceEnseignant seance;
  final EtatAbsence? absence;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final ({String raison, String? suite}) pourquoi =
        raisonAnnulationEnseignant(
          seance.motifAnnulation,
          apresAbsenceSansRemplacant: absence == EtatAbsence.seanceAnnulee,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TexteHeureSeance(
          heure: dateLisible(seance.debut),
          annulee: true,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        TexteHeureSeance(
          heure: t.enseignant.journee.plage(
            debut: heureChezMoi(seance.debut),
            fin: heureChezMoi(seance.fin),
          ),
          annulee: true,
          // Une seule annonce « Annulée » par seance : la date.
          annoncer: false,
          style: AppTypography.tabulaire(
            palette.inkMuted.applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
        ),
        Ecart.vXs,
        LigneRaisonSeance(
          key: SeancesAnnuleesClasse.cleRaison(seance.id),
          raison: pourquoi.raison,
          suite: pourquoi.suite,
          repliable: true,
        ),
      ],
    );
  }
}
