import '../../core/i18n/strings.g.dart';

/// Le nom d'un engagement, dans la langue de [t] ; une sorte inconnue garde le
/// nom de la base.
String titreEngagement(Traductions t, String sorte) {
  final s = t.documentsAttestes.sortes;
  return switch (sorte) {
    'teacher_nda' => s.contrat,
    'teacher_religious_framework' => s.cadre,
    'teacher_conduct_code' => s.conduite,
    'teacher_pay_conditions' => s.remuneration,
    'guardian_terms' => s.tuteur,
    'recording_and_control_notice' => s.controle,
    'teacher_service_contract' => s.contratComplet,
    'family_service_contract' => s.contratFamille,
    _ => sorte,
  };
}
