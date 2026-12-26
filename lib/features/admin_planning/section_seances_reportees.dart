/// SNT : la section « Séances reportées » du planning de la direction, en tete
/// de page (un geste attendu va en tete, avant le reste).
///
/// Trois lignes a la fois, avec le pied des listes quand il y en a davantage : le
/// planning de la semaine reste a portee.
///
/// Une ligne par seance reportee sans nouvelle date : la classe, la seance non
/// tenue, l'enseignant, la date proposee a l'enseignant et le moment jusqu'auquel
/// il peut la confirmer, puis, passe ce moment, qu'il revient a la direction de
/// fixer la date (l'application ne la fixe jamais seule, 25/12/2026).
/// Toucher la ligne ouvre « Fixer la nouvelle date », la date proposee deja
/// choisie. Rien n'est montre sans port, pendant la premiere
/// lecture, ni quand aucune seance n'est reportee : la section n'apparait que
/// s'il y a un geste a faire. Une lecture en echec le dit, avec « Reessayer »
/// (K-59).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'feuille_nouvelle_date.dart';
import 'planning_libelles.dart';

/// Ou en est la nouvelle date, en une phrase : la date proposee et le moment
/// jusqu'auquel l'enseignant peut la confirmer, la date proposee seule (report
/// d'avant H18, sans echeance), ou, l'echeance passee, qu'il revient a la
/// direction de la fixer, avec la date encore proposee s'il y en a une. Nulle
/// quand le serveur ne dit rien.
String? phraseProposition(SeanceReportee s) {
  final h = t.h18.planning;
  final DateTime? proposee = s.proposee;
  if (s.relanceLe != null) {
    return <String>[
      h.relance,
      if (proposee != null)
        h.proposeeSansEcheance(quand: quandSeanceReportee(proposee)),
    ].join(' ');
  }
  if (proposee == null) return null;
  final DateTime? echeance = s.echeance;
  return echeance == null
      ? h.proposeeSansEcheance(quand: quandSeanceReportee(proposee))
      : h.proposee(
          quand: quandSeanceReportee(proposee),
          echeance: quandSeanceReportee(echeance),
        );
}

/// La section, ou rien.
class SectionSeancesReportees extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionSeancesReportees({super.key});

  @override
  ConsumerState<SectionSeancesReportees> createState() =>
      _SectionSeancesReporteesEtat();
}

class _SectionSeancesReporteesEtat
    extends ConsumerState<SectionSeancesReportees> {
  final PageApresGestes<PageCurseur<SeanceReportee>> _gestes =
      PageApresGestes<PageCurseur<SeanceReportee>>();

  void _fixer(SeanceReportee s) => ouvrirNouvelleDate(
    context,
    s,
    apresFixee: (DateTime date) {
      if (!mounted) return;
      setState(
        () => _gestes.confirmer(
          (PageCurseur<SeanceReportee> p) => p.changee(
            (SeanceReportee x) => x.id == s.id ? x.avecDate(date) : x,
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = t.snt.planning;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<PageCurseur<SeanceReportee>> premiere = ref.watch(
      seancesReporteesProvider(null),
    );
    final bool aMontrer =
        premiere.value?.lignes.isNotEmpty ?? premiere.hasError;
    if (!aMontrer) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: ListeParPages<PageCurseur<SeanceReportee>>(
        key: const ValueKey<String>('seances-reportees'),
        lecture: seancesReporteesProvider.call,
        gestes: _gestes,
        squelette: const Skeleton.liste(lignes: 3),
        titreEchec: p.erreurLecture,
        etatEchec: (Object _, VoidCallback? reessayer) => EtatSysteme(
          key: const ValueKey<String>('seances-reportees-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: p.erreurLecture,
          onAction: reessayer,
        ),
        vide: const SizedBox.shrink(),
        tete: (PageCurseur<SeanceReportee>? derniere) => derniere == null
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SectionHeader(titre: p.section, compteur: derniere.total),
                  Ecart.vXs,
                  TexteSansCoupure(p.intro, style: textes.bodyMedium),
                  Ecart.vMd,
                ],
              ),
        construire: (PageCurseur<SeanceReportee> page) =>
            CarteLignes(lignes: <Widget>[...page.lignes.map(_ligne)]),
      ),
    );
  }

  /// La toucher ouvre le choix de la date ; une fois fixee, la ligne le dit et
  /// n'attend plus rien.
  Widget _ligne(SeanceReportee s) {
    final p = t.snt.planning;
    final Key cle = ValueKey<String>('seance-reportee-${s.id}');
    final String titre = p.ligne(classe: s.classe);
    final List<String> seance = <String>[
      p.ligneQuand(quand: quandSeanceReportee(s.debut)),
      libelleEnseignantPlanning(s.enseignant),
    ];
    if (s.fixee case final DateTime date) {
      return SettingRow(
        key: cle,
        title: titre,
        description: <String>[
          ...seance,
          p.fixee(quand: quandSeanceReportee(date)),
        ].join('\n'),
      );
    }
    return SettingRow(
      key: cle,
      title: titre,
      description: <String>[
        ...seance,
        ?phraseProposition(s),
        p.fixer,
      ].join('\n'),
      lien: true,
      onPress: () => _fixer(s),
    );
  }
}
