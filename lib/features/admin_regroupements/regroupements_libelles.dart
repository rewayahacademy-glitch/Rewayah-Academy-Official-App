/// Les mots communs d'un creneau : le public, les jours, l'heure.
library;

import '../../core/i18n/strings.g.dart';
import '../../core/offres/offre_horaire.dart' show PublicOffre;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../creneaux/plages.dart' show jourCapitalise;

/// « Enfants », « Adultes ».
String nomPublic(PublicOffre public) => switch (public) {
  PublicOffre.enfants => t.admin.groupes.typeEnfant,
  PublicOffre.adultes => t.admin.groupes.typeAdulte,
};

/// « Lundi, mardi, jeudi » : les jours dans l'ordre de la semaine, le premier
/// en capitale.
String libelleJours(List<int> jours) {
  final List<int> tries = jours.toSet().toList()..sort();
  return <String>[
    for (final (int i, int j) in tries.indexed)
      i == 0 ? jourCapitalise(j) : t.disponibilites.joursLongs[j - 1],
  ].join(', ');
}

/// « 18 h », « 18 h 30 », insecables.
String libelleHeureMinute(int heure, int minute) => minute == 0
    ? LibellesGroupe.insecable(t.admin.regroupements.heure(heure: '$heure'))
    : LibellesGroupe.insecable(
        t.admin.regroupements.heureMinutes(
          heure: '$heure',
          minutes: minute.toString().padLeft(2, '0'),
        ),
      );
