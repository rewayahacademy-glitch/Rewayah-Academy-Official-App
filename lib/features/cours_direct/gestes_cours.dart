/// Les gestes de la direction sur un cours en direct, une seule fois pour la
/// carte, le planning, la fiche de la classe et la salle.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/port_classes_admin.dart';
import '../../core/admin/port_planning_direction.dart';
import '../../core/admin/port_remplacements_direction.dart';
import '../../core/admin/service_groupes.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/gestion_eleves/dossier_classe.dart'
    show dossierClasseProvider;
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/tc_observation/guardian_session_visit.dart';
import '../../core/tc_observation/libelles_observation.dart';
import '../../core/tc_observation/port_politique_observation.dart';
import '../../core/tc_observation/port_visite_observation.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../admin_regroupements/feuille_classe_regroupement.dart'
    show nouvelleCleEnvoi;
import 'textes_cours.dart';

/// Demande au serveur la place visible de la direction dans la seance. `null` :
/// accordee ; sinon la phrase a montrer.
Future<String?> ouvrirLaVisite(WidgetRef ref, String seanceId) async {
  try {
    final ResultatEntreeObservation entree = await ref
        .read(portVisiteObservationProvider)
        .entrer(sessionId: seanceId, role: RoleObservateur.adminVisible);
    if (entree.autorise) return null;
    final MotifRefusObservation? motif = entree.motifRefus;
    return motif == null
        ? t.coursDirect.echecEntree
        : libelleRefusObservation(motif, ouvertureUtc: entree.ouvertureUtc);
  } on Object {
    return t.coursDirect.echecEntree;
  }
}

/// Entre dans la salle de la seance, visible, sous le nom « Direction ». Rend
/// `null` quand la salle s'ouvre, sinon la phrase a montrer. Entrer ne change
/// rien a qui tient le cours ; [parMoi] : je le tiens deja, ma place existe.
Future<String?> rejoindreEnDirection(
  BuildContext context,
  WidgetRef ref, {
  required String seanceId,
  String? classeId,
  bool parMoi = false,
}) async {
  final GoRouter routeur = GoRouter.of(context);
  if (!parMoi) {
    final String? refus = await ouvrirLaVisite(ref, seanceId);
    if (refus != null) return refus;
  }
  if (!context.mounted) return null;
  routeur.go(
    Routes.salle,
    extra: BilletSalle(
      sessionId: seanceId,
      emisA: DateTime.now(),
      groupeId: classeId,
      retour: cheminCourant(routeur),
    ),
  );
  return null;
}

/// Rend le cours a l'enseignant de la classe. `null` : fait, ou renonce
/// ([fait] n'est appele que dans le premier cas) ; sinon la phrase a montrer.
Future<String?> rendreLeCours(
  BuildContext context,
  WidgetRef ref,
  CoursDirect c, {
  VoidCallback? fait,
}) async {
  final d = t.coursDirect;
  if (c.present) {
    final bool oui = await ConfirmDestructive.demander(
      context,
      question: d.rendreQuestion(nom: c.titulaire.nom),
      consequence: d.rendreConsequence(nom: c.titulaire.nom),
      libelleConfirmer: d.rendre(nom: c.titulaire.nom),
    );
    if (!oui) return null;
  }
  return _faire(ref, c, fait, (PortCoursDirect port) {
    return port.confier(
      seanceId: c.seanceId,
      enseignantId: c.titulaire.id,
      cle: nouvelleCleEnvoi(),
      motif: MotifRemplacement.autre,
      horsGenre: false,
      confirme: true,
    );
  });
}

/// « Je donne ce cours ».
Future<String?> donnerLeCours(
  WidgetRef ref,
  CoursDirect c, {
  VoidCallback? fait,
}) => _faire(
  ref,
  c,
  fait,
  (PortCoursDirect port) =>
      port.donner(seanceId: c.seanceId, cle: nouvelleCleEnvoi()),
);

/// « Reporter le cours ».
Future<String?> reporterLeCours(
  BuildContext context,
  WidgetRef ref,
  CoursDirect c, {
  VoidCallback? fait,
}) async {
  final d = t.coursDirect;
  final bool oui = await ConfirmDestructive.demander(
    context,
    question: d.reporterQuestion,
    consequence: d.reporterConsequence,
    libelleConfirmer: d.reporter,
  );
  if (!oui) return null;
  return _faire(
    ref,
    c,
    fait,
    (PortCoursDirect port) => port.reporter(c.seanceId),
  );
}

Future<String?> _faire(
  WidgetRef ref,
  CoursDirect c,
  VoidCallback? fait,
  Future<void> Function(PortCoursDirect port) geste,
) async {
  final PortCoursDirect? port = ref.read(portCoursDirectProvider);
  if (port == null) return t.coursDirect.refus.interdit;
  final ProviderContainer portee = ProviderScope.containerOf(
    ref.context,
    listen: false,
  );
  try {
    await geste(port);
  } on Object catch (e) {
    return refusDuCours(e);
  }
  relireLesCours(portee, classeId: c.classeId, seanceId: c.seanceId);
  fait?.call();
  return null;
}

/// Tout ce qui montre un cours, son enseignant ou sa classe relit le serveur.
void relireLesCours(
  ProviderContainer portee, {
  required String classeId,
  String? seanceId,
  bool classeChangee = false,
}) {
  portee
    ..invalidate(coursDirectProvider)
    ..invalidate(remplacementsSemaineProvider)
    ..invalidate(planningSemaineProvider);
  if (seanceId != null) portee.invalidate(coursDeLaSalleProvider(seanceId));
  if (!classeChangee) return;
  portee
    ..invalidate(listeClassesProvider)
    ..invalidate(horairesClassesProvider)
    ..invalidate(groupesProvider)
    ..invalidate(pageClassesAdminProvider)
    ..invalidate(dossierClasseProvider(classeId))
    ..invalidate(enseignantsDuPortProvider)
    ..invalidate(enseignantsReaffectationProvider(classeId));
}
