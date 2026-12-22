/// OFFRES-ADM-1 : le tri et la mise en mots des regroupements de demandes.
///
/// Fonctions pures : l'ecran ne decide rien, il ordonne ce que le serveur a
/// regroupe et le dit en clair.
///
/// C-11 bis : un regroupement porte une heure par jour. Quand tous les jours
/// ont la meme heure, on la dit une fois (« Lundi, mardi, jeudi · 18 h ») ;
/// sinon chaque jour avec la sienne (« Lundi 18 h, mercredi 19 h 30 »).
/// Jamais l'heure du premier jour prise pour celle des autres.
library;

import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/offres/affectation_refusee.dart';
import '../../core/offres/offre_horaire.dart' show PublicOffre;
import '../../core/offres/port_regroupements_admin.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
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

/// « 18 h », « 18 h 30 », insecables (DUREE-INSECABLE-3).
String libelleHeureMinute(int heure, int minute) => minute == 0
    ? LibellesGroupe.insecable(t.admin.regroupements.heure(heure: '$heure'))
    : LibellesGroupe.insecable(
        t.admin.regroupements.heureMinutes(
          heure: '$heure',
          minutes: minute.toString().padLeft(2, '0'),
        ),
      );

/// « 18 h », « 18 h 30 », pour une heure d'un autre fuseau.
String libelleHeure(HeureDansFuseau h) => libelleHeureMinute(h.heure, h.minute);

/// L'heure commune a tous les jours (« 18 h »), `null` quand les jours n'ont
/// pas tous la meme heure.
String? libelleHeureCommune(RegroupementDemandes g) {
  if (g.occurrences.isEmpty || !g.heuresToutesEgales) return null;
  final OccurrenceCreneau o = g.occurrences.first;
  return libelleHeureMinute(o.heure, o.minute);
}

/// « 18 h, heure de Paris » : l'heure de reference commune et son fuseau,
/// `null` quand les jours n'ont pas tous la meme heure.
String? libelleReference(RegroupementDemandes g) {
  final String? heure = libelleHeureCommune(g);
  if (heure == null) return null;
  return t.admin.regroupements.heureFuseau(
    heure: heure,
    deVille: deDevant(
      nomFuseauClasse(g.fuseau),
      cle: 'admin.regroupements.heureFuseau',
    ),
  );
}

/// « Heure de Paris » : le fuseau de reference, dit seul quand chaque jour a
/// son heure.
String libelleFuseau(RegroupementDemandes g) =>
    t.admin.regroupements.fuseauValeur(
      deVille: deDevant(
        nomFuseauClasse(g.fuseau),
        cle: 'admin.regroupements.fuseauValeur',
      ),
    );

/// « 12 h a Toronto », « 5 h le lendemain a Paris ».
String libelleAilleurs(HeureDansFuseau h) {
  final r = t.admin.regroupements;
  final String heure = libelleHeure(h);
  final String ville = villeDuFuseauLibelle(h.fuseau);
  return switch (h.decalageJour) {
    < 0 => r.ailleursVeille(heure: heure, ville: ville),
    > 0 => r.ailleursLendemain(heure: heure, ville: ville),
    _ => r.ailleursMemeJour(heure: heure, ville: ville),
  };
}

/// C11BIS-AFFECTATION : la phrase d'un refus du serveur a la confirmation de
/// l'enseignant, une par motif. Le texte SQL n'est jamais montre ; un motif
/// inconnu donne la phrase generique.
///
/// FN-113 : pour le maximum de Classes, [actives] et [maximum] viennent du
/// DETAIL du serveur ; sans eux, la phrase sans nombre.
String libelleRefusAffectation(
  MotifRefusAffectation motif, {
  int? actives,
  int? maximum,
}) {
  final r = t.admin.regroupements.refusAffectation;
  return switch (motif) {
    MotifRefusAffectation.plafondClasses =>
      actives != null && maximum != null
          ? r.plafondClasses(n: actives, maximum: maximum)
          : r.plafondClassesSansNombre,
    MotifRefusAffectation.reservee => r.reservee,
    MotifRefusAffectation.classeIndisponible => r.classeIndisponible,
    MotifRefusAffectation.enseignantIndisponible => r.enseignantIndisponible,
    MotifRefusAffectation.genreIncompatible => r.genreIncompatible,
    MotifRefusAffectation.plafond => r.plafond,
    MotifRefusAffectation.nonDisponible => r.nonDisponible,
    MotifRefusAffectation.chevauchementClasse => r.chevauchementClasse,
    MotifRefusAffectation.chevauchementSeance => r.chevauchementSeance,
    MotifRefusAffectation.inconnu => r.inconnu,
  };
}
