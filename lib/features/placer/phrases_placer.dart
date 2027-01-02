/// Les phrases du placement : jamais une heure sans dire de quelle ville, un
/// seul endroit pour la direction, l'enseignant et la famille.
library;

import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/textes_par_code.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours, NiveauDeclare;
import '../../core/placer/modele_placer.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show legendeFuseauSaisie;
import '../parcours_offres/libelles_parcours.dart' show libelleNiveau;
import '../parcours_offres/libelles_vitrine.dart'
    show majuscule, nomLangueVitrine;

/// « 21 h 45 », a partir des minutes depuis minuit.
String heureMinutes(int minutes) {
  final int m = minutes % (24 * 60);
  final String heure = '${m ~/ 60}';
  return LibellesGroupe.insecable(
    m % 60 == 0
        ? t.admin.regroupements.heure(heure: heure)
        : t.admin.regroupements.heureMinutes(
            heure: heure,
            minutes: '${m % 60}'.padLeft(2, '0'),
          ),
  );
}

/// L'heure d'un cours.
String heureDe(HeureCours c) => heureMinutes(c.heure * 60 + c.minute);

/// « 1 h 30 », « 15 min ».
String dureeMinutes(int minutes) =>
    LibellesGroupe.dureeLisible(Duration(minutes: minutes));

/// « Mercredi, vendredi et dimanche ».
String joursDe(List<HeureCours> creneaux) {
  final List<String> jours = <String>[
    for (final HeureCours c in creneaux)
      t.disponibilites.joursLongs[(c.jour - 1) % 7],
  ];
  if (jours.length < 2) return majuscule(jours.join());
  return enTeteArabe(
    majuscule(
      t.placer.et(
        debut: jours.sublist(0, jours.length - 1).join(t.vitrine.virgule),
        fin: jours.last,
      ),
    ),
  );
}

/// Vrai quand tous les cours commencent a la meme heure.
bool memeHeure(List<HeureCours> c) =>
    c.isNotEmpty &&
    c.every(
      (HeureCours h) => h.heure == c.first.heure && h.minute == c.first.minute,
    );

/// « Mercredi, vendredi et dimanche a 19 h 45 », ou chaque jour et son heure.
String joursEtHeures(List<HeureCours> c) => memeHeure(c)
    ? '${joursDe(c)}, ${heureDe(c.first)}'
    : majuscule(
        c
            .map(
              (HeureCours h) =>
                  '${t.disponibilites.joursLongs[(h.jour - 1) % 7]} ${heureDe(h)}',
            )
            .join(t.vitrine.virgule),
      );

/// Les memes, au milieu d'une phrase : « mercredi et vendredi, 19 h ».
String joursEtHeuresDansPhrase(List<HeureCours> c) =>
    dateDansLaPhrase(joursEtHeures(c));

/// « Yacine, 8 ans » ; un adulte : son prenom seul.
String nomEtAge(PersonnePlacer p, {bool complet = false}) {
  final String nom = complet ? p.nomComplet : p.prenom;
  final int? age = p.age;
  return p.adulte || age == null
      ? nom
      : LibellesGroupe.insecable(t.placer.prenomAge(prenom: nom, age: '$age'));
}

/// « Adam, Inès et Yacine ».
String nomsDe(List<PersonnePlacer> personnes) {
  final List<String> noms = <String>[
    for (final PersonnePlacer p in personnes) p.prenom,
  ];
  return noms.length < 2
      ? noms.join()
      : enTeteArabe(
          t.placer.et(
            debut: noms.sublist(0, noms.length - 1).join(t.vitrine.virgule),
            fin: noms.last,
          ),
        );
}

/// Le niveau en mots, ou `null`.
String? niveauDe(PersonnePlacer p) =>
    switch (NiveauDeclare.depuisSql(p.niveau)) {
      null => null,
      final NiveauDeclare n => libelleNiveau(n),
    };

/// « Cours en français, sa deuxième langue. » ; `null` sans langue connue.
String? phraseLangue(
  String? code, {
  required bool seconde,
  bool plusieurs = false,
}) {
  final String? nom = nomLangueVitrine(code, const <LangueCours>[]);
  if (nom == null) return null;
  return !seconde
      ? t.placer.langue.cours(langue: nom)
      : plusieurs
      ? t.placer.langue.secondeTous(langue: nom)
      : t.placer.langue.seconde(langue: nom);
}

/// « Aucune enseignante ne parle peul. Sa deuxième langue n'est pas connue. »
String phraseSansLangue(
  VoeuPlacer v, {
  required bool feminin,
  bool plusieurs = false,
}) {
  final List<String> noms = <String>[
    for (final String l in v.langues)
      ?nomLangueVitrine(l, const <LangueCours>[]),
  ];
  final String langues = noms.length < 2
      ? noms.join()
      : enTeteArabe(t.placer.langue.ou(a: noms.first, b: noms[1]));
  final String personne = feminin
      ? t.placer.langue.aucuneEnseignante(langues: langues)
      : t.placer.langue.aucunEnseignant(langues: langues);
  return v.aDemander.isEmpty
      ? personne
      : '$personne ${plusieurs ? t.placer.langue.inconnueTous : t.placer.langue.inconnue}';
}

/// Une classe se nomme par son eleve quand il est seul.
String nomDeClasse(ClasseEnAttente c) =>
    c.eleves.length == 1 ? c.eleves.single.prenom : c.libelle;

/// Ce qui ne va pas tout a fait dans une classe, en mots ; un code sans texte
/// ne se montre pas.
List<String> reservesDe(ClassePlacer c) => <String>[
  for (final String r in c.reserves)
    if (texteParCode(t, 'ge.moteurs.raisons.${r.toLowerCase()}')
        case final String mots)
      mots,
];

/// La verite d'un enseignant a ces heures, en titre.
String titreCandidat(CandidatPlacer c) {
  final String nom = c.personne.nomComplet;
  return switch (c.etat) {
    EtatCandidat.libre => t.placer.etat.libre(nom: nom),
    EtatCandidat.nonDeclare => t.placer.etat.nonDeclare(nom: nom),
    EtatCandidat.pris => t.placer.etat.pris(nom: nom),
    EtatCandidat.heuresPleines => t.placer.etat.heuresPleines(nom: nom),
    EtatCandidat.classesPleines => t.placer.etat.classesPleines(
      nom: nom,
      n: '${c.classes}',
    ),
  };
}

/// La limite atteinte, et le reglage qui la fixe ; `null` sinon.
String? limiteCandidat(CandidatPlacer c) =>
    c.etat == EtatCandidat.classesPleines
    ? t.placer.limite(reglage: t.admin.regles.classesParEnseignant)
    : null;

/// Son cours voisin : ce qui le precede, ce qui le suit, ou une attente.
String? voisinCandidat(CandidatPlacer c) {
  if (!c.etat.possible) return null;
  final bool f = c.personne.feminin;
  final int? attente = c.attente;
  if (attente == null) {
    return f ? t.placer.femme.journeeVide : t.placer.homme.journeeVide;
  }
  if (c.longue) return phraseAttente(c);
  final int? avant = c.avant;
  final int? apres = c.apres;
  final int? finit = c.finitA;
  final int? commence = c.commenceA;
  if (finit != null && avant != null && avant <= (apres ?? avant)) {
    return f
        ? t.placer.femme.finit(heure: heureMinutes(finit))
        : t.placer.homme.finit(heure: heureMinutes(finit));
  }
  return commence == null
      ? null
      : f
      ? t.placer.femme.commence(heure: heureMinutes(commence))
      : t.placer.homme.commence(heure: heureMinutes(commence));
}

/// « Elle attendrait 1 h 30 entre deux cours. »
String phraseAttente(CandidatPlacer c) {
  final String duree = dureeMinutes(c.attente ?? 0);
  return c.personne.feminin
      ? t.placer.femme.attendrait(duree: duree)
      : t.placer.homme.attendrait(duree: duree);
}

/// Ce qu'il donne deja par semaine.
String chargeCandidat(CandidatPlacer c) {
  final bool f = c.personne.feminin;
  if (c.minutes == 0) {
    return f ? t.placer.femme.sansCharge : t.placer.homme.sansCharge;
  }
  final String duree = dureeMinutes(c.minutes);
  return f
      ? t.placer.femme.charge(duree: duree)
      : t.placer.homme.charge(duree: duree);
}

/// Sa reponse negative a ces memes heures, ou `null`.
String? refusCandidat(CandidatPlacer c) {
  final String? code = c.refus;
  if (code == null) return null;
  final String raison = switch (code) {
    'heure' => t.placer.raison.heure,
    'charge' => t.placer.raison.charge,
    'niveau' => t.placer.raison.niveau,
    _ => t.placer.raison.autre,
  };
  final String? mot = c.motRefus;
  final String tout = mot == null || mot.isEmpty ? raison : '$raison. $mot';
  return c.personne.feminin
      ? t.placer.femme.refus(raison: _sansPoint(tout))
      : t.placer.homme.refus(raison: _sansPoint(tout));
}

String _sansPoint(String s) => s.replaceFirst(RegExp(r'[.\s]+$'), '');

/// La phrase d'un geste qui n'a pas abouti.
String echecPlacer(Object e) => switch (e) {
  GesteRefuse(:final String code, :final Map<String, Object?> params) =>
    phraseDuCode(t, code, params),
  CapaciteManquante() => t.cy.droitGeste,
  _ => t.cy.nonConfirme,
};

/// « Heure de La Mecque », « Heure de Paris » : toujours dire laquelle.
String villeEnTete(String fuseau) => legendeFuseauSaisie(fuseau);

/// « Chez lui, Paris ».
String chezEleve(PersonnePlacer p, String fuseau) => p.feminin
    ? t.placer.femme.chezLui(ville: villeDuFuseauLibelle(fuseau))
    : t.placer.homme.chezLui(ville: villeDuFuseauLibelle(fuseau));

/// « 19 h, heure de Paris », dans une phrase.
String heureDansVille(List<HeureCours> c, String fuseau) {
  return '${memeHeure(c) ? heureDe(c.first) : joursEtHeures(c)}'
      '${t.vitrine.virgule}${villeDansPhrase(fuseau)}';
}

/// « Mercredi et vendredi, 19 h, heure de Paris ».
String heuresEtVille(VoeuPlacer v) =>
    '${joursEtHeures(v.creneaux)}${t.vitrine.virgule}${villeDansPhrase(v.fuseau)}';

/// « heure de Paris », au milieu d'une phrase.
String villeDansPhrase(String fuseau) {
  final String ville = villeEnTete(fuseau);
  return LocaleSettings.currentLocale == AppLocale.fr
      ? '${ville[0].toLowerCase()}${ville.substring(1)}'
      : ville;
}

/// « Mercredi 6 janvier, 21 h 45 » : une heure murale ecrite par le serveur,
/// deja a l'heure de la personne qui lit ; l'appareil ne convertit rien.
String dateEtHeureLisible(DateTime murale) =>
    dateLisible(murale) +
    t.vitrine.virgule +
    heureMinutes(murale.hour * 60 + murale.minute);

/// « Mercredi 6 janvier ».
String dateLisible(DateTime d) => enTeteArabe(
  t.enseignant.journee.date(
    jour: t.commun.dates.jours[d.weekday - 1],
    numero: '${d.day}',
    mois: t.commun.dates.mois[d.month - 1],
  ),
);
