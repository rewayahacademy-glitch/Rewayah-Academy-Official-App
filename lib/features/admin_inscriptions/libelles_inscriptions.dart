// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : les mots de la page Inscriptions
// et des feuilles de placement. Le serveur rend des codes ; l'ecran les
// traduit ici, une seule fois (`ge.codes.*`, `ge.moteurs.raisons.*`).

import '../../core/admission/port_admissions_direction.dart';
import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/gestion_eleves/port_conseils.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/widgets/status_pill.dart';

/// Le mot d'une file.
String libelleVue(VueArrivees v) {
  final vues = t.ge.inscriptions.vues;
  return switch (v) {
    VueArrivees.aDecider => vues.aDecider,
    VueArrivees.aCompleter => vues.aCompleter,
    VueArrivees.acceptees => vues.acceptees,
    VueArrivees.refusees => vues.refusees,
    VueArrivees.retirees => vues.retirees,
    VueArrivees.interrompues => vues.interrompues,
    VueArrivees.toutes => vues.toutes,
  };
}

/// L'etat d'une ligne, en un mot (celui de la file ou le serveur l'a rangee).
String libelleEtatLigne(LigneArrivee l) {
  final e = t.ge.inscriptions.etats;
  return switch (l.vue) {
    'a_completer' => e.aCompleter,
    'acceptees' => e.acceptee,
    'refusees' => e.refusee,
    'retirees' => e.retiree,
    'interrompues' => e.interrompue,
    _ => e.aDecider,
  };
}

/// Le ton de la pastille d'etat d'une ligne.
TonEtat tonEtatLigne(LigneArrivee l) => switch (l.vue) {
  'a_decider' => TonEtat.accent,
  'a_completer' => TonEtat.avertissement,
  'acceptees' => l.aPlacer.isEmpty ? TonEtat.succes : TonEtat.avertissement,
  _ => TonEtat.neutre,
};

/// Le mot du type d'une demande.
String libelleTypeDemande(PopulationAdmission p) =>
    p == PopulationAdmission.famille
    ? t.ge.inscriptions.type.famille
    : t.ge.inscriptions.type.eleveAdulte;

/// Un apprenant, en une ligne : « Yasmine, 9 ans ».
String ligneApprenantArrivee(ApprenantArrivee a) => a.detail.titulaire
    ? t.admissions.titulaire(prenom: a.detail.prenom)
    : LibellesGroupe.insecable(
        t.admissions.enfant(prenom: a.detail.prenom, age: a.detail.age ?? 0),
      );

/// Les apprenants d'une demande, sur une ligne.
String apprenantsEnUneLigne(LigneArrivee l) =>
    l.apprenants.map(ligneApprenantArrivee).join(' · ');

/// Une date en mots : « mardi 24 novembre ».
String dateEnMots(DateTime d) => enTeteArabe(
  t.commun.dates.jourDate(
    jour: t.commun.dates.jours[d.weekday - 1],
    numero: d.day,
    mois: t.commun.dates.mois[d.month - 1],
  ),
);

/// La phrase d'un code de reponse, avec ses valeurs (`ge.codes.<code>`).
String phraseCode(String code, [Map<String, Object?> params = const {}]) {
  final Map<String, Object?> valeurs = <String, Object?>{...params};
  // `le` arrive en ISO 8601 UTC : l'ecran le dit en mots.
  if (valeurs['le'] is String) {
    final DateTime? le = DateTime.tryParse(valeurs['le']! as String);
    if (le != null) valeurs['le'] = dateEnMots(le.toLocal());
  }
  return phraseDuCode(t, code, valeurs);
}

/// La phrase d'une raison d'un conseil (`ge.moteurs.raisons.<code>`), ou la
/// phrase generique de son sens : jamais le code lui-meme.
String phraseRaison(RaisonConseil r) {
  final Object? connue = t.$meta.getTranslation(
    'ge.moteurs.raisons.${r.code.toLowerCase()}',
  );
  if (connue is String && connue.isNotEmpty) return connue;
  final inconnue = t.ge.moteurs.raisonInconnue;
  return switch (r.sens) {
    'bloque' => inconnue.bloque,
    'moins' => inconnue.moins,
    _ => inconnue.plus,
  };
}

/// Le jour d'un creneau (1 a 7, lundi a dimanche ; 0 vaut dimanche).
String libelleJourCreneau(int jour) {
  final int rang = jour == 0 ? 7 : jour.clamp(1, 7);
  return t.commun.dates.jours[rang - 1];
}

/// Un creneau en mots : « mardi a 18 h ».
String creneauEnMots(({int jour, int heure}) c) => LibellesGroupe.insecable(
  t.ge.placement.creneau(jour: libelleJourCreneau(c.jour), heure: '${c.heure}'),
);

/// La phrase d'un refus d'un geste d'admission existant (`t.admissions.refus`).
String phraseRefusAdmission(RefusGesteAdmission r) {
  final a = t.admissions.refus;
  return switch (r) {
    RefusGesteAdmission.dejaTraitee => a.dejaTraitee,
    RefusGesteAdmission.transitionInterdite => a.transitionInterdite,
    RefusGesteAdmission.motifRequis => a.motifRequis,
    RefusGesteAdmission.adresseInconnue => a.adresseInconnue,
    RefusGesteAdmission.enfantEnClasse => a.enfantEnClasse,
    RefusGesteAdmission.autre => a.autre,
  };
}

/// La phrase d'un echec de geste : un refus du serveur, un droit manquant, ou
/// « rien n'est confirme » (K-59).
String phraseEchec(Object erreur) {
  if (erreur is GesteRefuse) return phraseCode(erreur.code, erreur.params);
  if (erreur is CapaciteManquante) return phraseCode('capacite_manquante');
  if (erreur is GesteAdmissionRefuse) {
    return phraseRefusAdmission(erreur.raison);
  }
  return t.admissions.erreur;
}
