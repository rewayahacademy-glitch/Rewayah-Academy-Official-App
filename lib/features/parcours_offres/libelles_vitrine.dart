// VT-F : les phrases de l'ecran « Choisir la classe ». Aucune logique de
// classement ici : l'ordre, les etats et les raisons viennent du serveur.

import '../../core/i18n/strings.g.dart';
import '../../core/offres/vitrine.dart';

/// L'etat d'une carte, en mots (jamais un nombre).
String phraseEtat(EtatCarteVitrine etat) => switch (etat) {
  EtatCarteVitrine.place => t.vitrine.etatPlace,
  EtatCarteVitrine.ouvreBientot => t.vitrine.etatOuvre,
  EtatCarteVitrine.enFormation => t.vitrine.etatFormation,
};

/// Le cote d'une classe ; `null` pour une classe mixte (la carte ne le dit pas).
String? phraseCote(CoteVitrine? cote) => switch (cote) {
  CoteVitrine.filles => t.vitrine.coteFilles,
  CoteVitrine.garcons => t.vitrine.coteGarcons,
  CoteVitrine.femmes => t.vitrine.coteFemmes,
  CoteVitrine.hommes => t.vitrine.coteHommes,
  CoteVitrine.mixte || null => null,
};

/// Une raison du classement, dite sans chiffre ; `null` pour un code que cette
/// version ne sait pas dire (la raison n'est alors pas affichee).
String? phraseRaison(RaisonVitrine raison) => switch (raison.code) {
  'HORAIRE_IDENTIQUE' => t.vitrine.raisonHoraireIdentique,
  'HORAIRE_PROCHE' => t.vitrine.raisonHoraireProche,
  'HORAIRE_PAR_MOMENTS' => t.vitrine.raisonHoraireMoments,
  'HORAIRE_PAR_DISPONIBILITES' => t.vitrine.raisonHoraireDisponibilites,
  'NIVEAU_IDENTIQUE' => t.vitrine.raisonNiveau,
  'ETAPE_IDENTIQUE' => t.vitrine.raisonEtape,
  _ => null,
};

/// Une heure, telle qu'elle se lit chez la famille.
String libelleHeureVitrine(int heure, [int minute = 0]) =>
    '${heure.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// Un jour ISO en toutes lettres (1 pour lundi).
String libelleJourVitrine(int jour) =>
    jour >= 1 && jour <= 7 ? t.disponibilites.joursLongs[jour - 1] : '';

/// Le jour d'une puce, comme la maquette le dit : « Mer. », « Sam. » (trois
/// lettres et un point, majuscule) ; en arabe, le nom entier.
String libellePuceJour(int jour) {
  final String long = libelleJourVitrine(jour);
  if (long.isEmpty || LocaleSettings.currentLocale == AppLocale.ar) return long;
  final String court = long.length <= 3 ? long : long.substring(0, 3);
  return '${court[0].toUpperCase()}${court.substring(1)}.';
}

/// Les jours d'une carte, en toutes lettres, dans l'ordre du serveur.
String joursDeCarte(List<CreneauVitrine> creneaux) =>
    creneaux.map((CreneauVitrine c) => libelleJourVitrine(c.jour)).join(', ');

/// Les heures d'une carte : une seule quand elles coincident, sinon chacune.
String heuresDeCarte(List<CreneauVitrine> creneaux) {
  final List<String> heures = <String>[];
  for (final CreneauVitrine c in creneaux) {
    final String h = libelleHeureVitrine(c.heure, c.minute);
    if (!heures.contains(h)) heures.add(h);
  }
  return heures.join(' / ');
}

/// Le titre public de l'enseignant, ecrit avec une majuscule.
String titrePublicEcrit(String titre) =>
    titre.isEmpty ? titre : '${titre[0].toUpperCase()}${titre.substring(1)}';

/// La phrase d'un choix refuse : une phrase par code, qui dit quoi faire.
String phraseRefus(RefusChoixVitrine refus, String prenom) => switch (refus) {
  RefusChoixVitrine.eleveNonOfficiel => t.vitrine.prerequis.nonAccepte(
    prenom: prenom,
  ),
  RefusChoixVitrine.dejaEnClasse => t.vitrine.prerequis.dejaClasse(
    prenom: prenom,
  ),
  RefusChoixVitrine.compteNonValide => t.vitrine.prerequis.compte,
  RefusChoixVitrine.familleEnDette => t.vitrine.prerequis.dette,
  RefusChoixVitrine.photoManquante => t.vitrine.prerequis.photo(prenom: prenom),
  RefusChoixVitrine.fuseauInconnu => t.vitrine.prerequis.fuseau,
  RefusChoixVitrine.langueInconnue => t.vitrine.refus.langueInconnue,
  RefusChoixVitrine.creneauManquant => t.vitrine.voeuManque,
  RefusChoixVitrine.cartePerimee => t.vitrine.refus.cartePerimee,
  RefusChoixVitrine.placePrise => t.vitrine.refus.placePrise,
  RefusChoixVitrine.demandeEnCours => t.vitrine.refus.demandeEnCours,
  RefusChoixVitrine.cleDejaUtilisee => t.vitrine.refus.cleDejaUtilisee,
  RefusChoixVitrine.autre => t.vitrine.refus.autre,
};

/// Le public d'une carte, comme la maquette le dit en tete de page (« Garcons »,
/// « Filles », « Hommes », « Femmes ») ; `null` pour une classe mixte.
String? phrasePublic(CoteVitrine? cote) => switch (cote) {
  CoteVitrine.filles => t.vitrine.publicFilles,
  CoteVitrine.garcons => t.vitrine.publicGarcons,
  CoteVitrine.femmes => t.vitrine.publicFemmes,
  CoteVitrine.hommes => t.vitrine.publicHommes,
  CoteVitrine.mixte || null => null,
};

/// La ligne « N enseignants pour ce creneau » : `null` (aucune ligne) quand le
/// serveur ne rend rien ou rend 0 ; « Plus de 20 » pour 21 ; « enseignantes »
/// pour une classe de filles ou de femmes.
String? phraseEnseignants(int? n, {required bool feminin}) {
  if (n == null || n <= 0) return null;
  if (n >= 21) {
    return feminin
        ? t.vitrine.plusDe20Enseignantes
        : t.vitrine.plusDe20Enseignants;
  }
  return feminin
      ? t.vitrine.nbEnseignantes(n: n)
      : t.vitrine.nbEnseignants(n: n);
}

/// Les noms traduits de langues, separes par des virgules et « et » (jamais un
/// code).
String listeLangues(List<String> noms) {
  if (noms.length < 2) return noms.join();
  return '${noms.sublist(0, noms.length - 1).join(', ')} ${t.vitrine.et} ${noms.last}';
}
