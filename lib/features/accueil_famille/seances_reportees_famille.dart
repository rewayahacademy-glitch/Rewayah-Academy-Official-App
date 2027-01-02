/// H18 (18/12/2026, « un cours manque n'est jamais perdu ») : la famille sait
/// a chaque etape ce qu'est devenu un cours que personne n'a donne.
///
/// Une carte par seance reportee d'une classe de l'eleve, sous la carte de la
/// seance : tant que la nouvelle date n'est pas fixee, « Séance reportée ·
/// Nouvelle date à venir » ; une fois fixee, la nouvelle date, qui l'a fixee
/// et quand, **en une phrase, la meme partout** (accueil du tuteur, accueil
/// de l'eleve adulte), jusqu'a ce que la nouvelle seance soit passee. Elle se
/// lit seulement : aucun geste (une famille ne fixe pas de date).
///
/// Rien n'est montre sans port, pendant la premiere lecture, ni sans seance
/// reportee ; une lecture en echec le dit, avec « Réessayer » (K-59).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/pile_cartes.dart';
import '../admin_planning/feuille_nouvelle_date.dart' show quandSeanceReportee;

/// Le titre et la phrase d'une seance reportee, pour la famille : la meme
/// verite partout (qui a fixe la nouvelle date, laquelle, depuis quand).
({String titre, String phrase}) phraseReportFamille(ReportFamille r) {
  final h = t.h18.famille;
  final String quand = quandSeanceReportee(r.debut);
  final DateTime? nouvelle = r.nouvelleDebut;
  final DateTime? le = r.fixeeLe;
  if (nouvelle == null || le == null) {
    return (titre: h.titre, phrase: h.aVenir(quand: quand));
  }
  return (
    titre: h.titreFixee,
    phrase: h.fixee(
      quand: quand,
      nouvelle: quandSeanceReportee(nouvelle),
      qui: switch (r.fixeePar) {
        AuteurNouvelleDate.enseignant => h.quiEnseignant,
        AuteurNouvelleDate.application => h.quiApplication,
        AuteurNouvelleDate.direction || null => h.quiDirection,
      },
      le: quandSeanceReportee(le),
    ),
  );
}

/// Les seances reportees de [eleveId] (le tuteur), ou de la personne
/// connectee elle-meme ([BlocSeancesReporteesFamille.lesMiennes]). Pose son
/// propre ecart au-dessus quand il a quelque chose a dire.
class BlocSeancesReporteesFamille extends ConsumerWidget {
  /// Cree le bloc.
  const BlocSeancesReporteesFamille({
    super.key,
    this.eleveId,
    this.enTete = false,
    this.sauf = const <String>{},
  }) : _lesMiennes = false;

  /// Celles de la personne connectee seulement : l'eleve ne lit pas celles de
  /// ses freres et soeurs, que le serveur rend au foyer. Session illisible :
  /// rien.
  const BlocSeancesReporteesFamille.lesMiennes({super.key})
    : eleveId = null,
      enTete = false,
      sauf = const <String>{},
      _lesMiennes = true;

  final bool _lesMiennes;

  /// Les reports que la page dit deja, sur la ligne de leur seance
  /// (identifiants).
  final Set<String> sauf;

  /// En tete d'une page : l'ecart se pose dessous.
  final bool enTete;

  EdgeInsets get _ecart => enTete
      ? const EdgeInsets.only(bottom: AppSpacing.lg)
      : const EdgeInsets.only(top: AppSpacing.lg);

  /// L'eleve dont on lit les seances ; nul : toutes celles de la personne.
  final String? eleveId;

  static String _moi(WidgetRef ref) {
    try {
      return ref.watch(
            sessionProvider.select((SessionState s) => s.profileId),
          ) ??
          '';
    } on Object {
      return '';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ReportFamille>?> lecture = ref.watch(
      seancesReporteesFamilleProvider,
    );
    if (lecture.hasError && !lecture.hasValue) {
      return Padding(
        padding: _ecart,
        child: EtatSysteme(
          key: const ValueKey<String>('famille-seances-reportees-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: t.h18.famille.erreurLecture,
          onAction: () => ref.invalidate(seancesReporteesFamilleProvider),
        ),
      );
    }
    final String? eleve = _lesMiennes && lecture.value?.isNotEmpty == true
        ? _moi(ref)
        : eleveId;
    final List<ReportFamille> reports = <ReportFamille>[
      for (final ReportFamille r in lecture.value ?? const <ReportFamille>[])
        if (!sauf.contains(r.id) && (eleve == null || r.eleves.contains(eleve)))
          r,
    ];
    if (reports.isEmpty) return const SizedBox.shrink();
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: _ecart,
      child: PileCartes(
        key: const ValueKey<String>('famille-seances-reportees'),
        children: <Widget>[
          for (final ReportFamille r in reports)
            if (phraseReportFamille(r) case (
              titre: final String titre,
              phrase: final String phrase,
            ))
              AppCard(
                key: ValueKey<String>('famille-seance-reportee-${r.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: TexteSansCoupure(titre, style: textes.titleSmall),
                    ),
                    Ecart.vXs,
                    TexteSansCoupure(phrase, style: textes.bodyMedium),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
