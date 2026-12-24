// Ce que lisent la ligne, la feuille des versements et « A valider », et la
// facon dont un geste se joue. Un geste change les trois ensemble.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderOrFamily;

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../mfa_controleur/double_verification.dart'
    show demanderDoubleVerification;
import '../../a_valider/a_valider_page.dart' show demandesValidationProvider;

/// Les versements en cours, tous mois confondus.
final FutureProvider<TableauVersements> versementsEnCoursProvider =
    FutureProvider<TableauVersements>(
      (Ref ref) => ref.watch(portVersementOrdresProvider).tableau(),
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portVersementOrdresProvider],
    );

/// Un mois : a qui il reste a verser, et ses versements. Relu a chaque
/// ouverture.
final FutureProviderFamily<TableauVersements, DateTime>
versementsDuMoisProvider = FutureProvider.autoDispose
    .family<TableauVersements, DateTime>(
      (Ref ref, DateTime mois) =>
          ref.watch(portVersementOrdresProvider).tableau(mois: mois),
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portVersementOrdresProvider],
    );

/// Relit la ligne, la feuille et « A valider ».
void relireVersements(ProviderContainer portee) => portee
  ..invalidate(versementsEnCoursProvider)
  ..invalidate(versementsDuMoisProvider)
  ..invalidate(demandesValidationProvider);

/// Joue [geste]. Si le serveur demande la double verification, la feuille du
/// code s'ouvre et le geste est rejoue une fois. `avecDoubleVerification` ne
/// l'ouvre qu'a la direction ; ces gestes-ci sont aussi ceux de la
/// comptabilite.
Future<T> avecCodeSiDemande<T>(
  BuildContext context,
  Future<T> Function() geste,
) async {
  try {
    return await geste();
  } on RefusVersement catch (e) {
    if (e.cle != RefusVersement.doubleVerification || !context.mounted) {
      rethrow;
    }
    if (!await demanderDoubleVerification(context)) rethrow;
    return geste();
  }
}
