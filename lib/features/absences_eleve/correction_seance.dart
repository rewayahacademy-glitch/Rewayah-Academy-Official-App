/// La correction d'une seance notee a tort « enseignant absent ». Fichier a
/// part de la saisie d'une absence : chaque feuille a son bouton plein (K-56).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/absences_eleve.dart';
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../admin_personnes/dossier/feuille_confirmation.dart';
import 'feuille_absence_eleve.dart';

/// Confirme la correction d'une seance notee a tort « enseignant absent ».
Future<void> ouvrirCorrectionSeance(
  BuildContext context,
  WidgetRef ref, {
  required String seanceId,
}) async {
  final bool? fait = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.absenceEleve.corriger.titre,
    libelleFermer: t.commun.fermer,
    constructeur: (BuildContext _) => FeuilleCorrectionSeance(
      seanceId: seanceId,
      onNoter: () {
        Navigator.of(context).pop();
        unawaited(
          ouvrirFeuilleAbsenceEleve(
            context,
            cible: (eleveId: null, seanceId: seanceId),
          ),
        );
      },
    ),
  );
  if ((fait ?? false) && context.mounted) {
    ref
        .read(avisEphemereProvider.notifier)
        .reussite(t.absenceEleve.corriger.fait);
  }
}

/// Qui avait prevenu, ce qui change, et ce que la famille a deja recu ; puis le
/// motif et le geste. Plusieurs eleves dont un sans absence notee : rien ne se
/// corrige, la feuille nomme qui manque et ouvre la saisie.
class FeuilleCorrectionSeance extends ConsumerWidget {
  /// Cree la feuille.
  const FeuilleCorrectionSeance({
    required this.seanceId,
    required this.onNoter,
    super.key,
  });

  /// La seance.
  final String seanceId;

  /// Ouvre la saisie de l'absence qui manque.
  final VoidCallback onNoter;

  /// Le bouton qui ouvre la saisie (tests).
  static const Key cleNoter = ValueKey<String>('correction-noter');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = t.absenceEleve.corriger;
    final TextTheme textes = Theme.of(context).textTheme;
    final CibleAbsences cible = (eleveId: null, seanceId: seanceId);
    final AsyncValue<AbsencesLues> lecture = ref.watch(
      absencesEleveProvider(cible),
    );
    final AbsencesLues? lu = lecture.value;
    if (lu == null) return LectureAbsences(lecture: lecture, cible: cible);
    if (lu.eleves.isEmpty) {
      return Text(t.absenceEleve.feuille.aucunEleve, style: textes.bodyMedium);
    }
    String noms(List<EleveEtAbsences> l) =>
        l.map((EleveEtAbsences e) => isolerSens(e.nom)).join(', ');
    final bool plusieurs = lu.eleves.length > 1;
    if (plusieurs && lu.sansAbsence.isNotEmpty) {
      return _AbsencesManquantes(
        prenoms: noms(lu.sansAbsence),
        onNoter: onNoter,
      );
    }
    return FeuilleConfirmation(
      phrase: plusieurs
          ? c.phrasePlusieurs(prenoms: noms(lu.eleves))
          : c.phraseNom(prenom: noms(lu.eleves)),
      details: <Widget>[
        if (lu.reportAnnonce) Text(c.reportAnnonce, style: textes.bodyMedium),
      ],
      libelleAction: c.bouton,
      fait: c.fait,
      motifInitial: c.motif,
      onConfirmer: (String motif, String cle) => ref
          .read(portAbsencesEleveProvider)
          .corrigerSeance(seanceId, motif: motif, cle: cle),
    );
  }
}

/// Une seance a plusieurs eleves dont l'absence n'est pas toute notee : qui
/// manque, et la saisie.
class _AbsencesManquantes extends StatelessWidget {
  const _AbsencesManquantes({required this.prenoms, required this.onNoter});

  final String prenoms;
  final VoidCallback onNoter;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(
        t.absenceEleve.corriger.manque(prenoms: prenoms),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      Ecart.vLg,
      ActionPrincipale(
        key: FeuilleCorrectionSeance.cleNoter,
        libelle: t.absenceEleve.section.noter,
        onPress: onNoter,
      ),
    ],
  );
}
