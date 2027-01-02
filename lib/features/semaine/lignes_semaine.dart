// Les lignes de « La semaine », par role : les memes seances que l'accueil,
// dites en une heure, un nom et une seule chose a savoir. Pur : aucune lecture
// ici.

import '../../core/accessibilite/texte_sans_coupure.dart'
    show traitsDUnionInsecables;
import '../../core/admin/port_seances_reportees.dart' show ReportFamille;
import '../../core/capacites/port_enseignants_classe.dart' show GenreClasse;
import '../../core/domain/enums.dart';
import '../../core/enseignant/absence_remplacement.dart' show EtatAbsence;
import '../../core/enseignant/eleves_a_savoir.dart';
import '../../core/enseignant/modeles_enseignant.dart' show SeanceEnseignant;
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/planning/service_planning.dart' show Seance;
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import 'modele_semaine.dart';

/// Ce que l'etat ecrit d'une seance dit, pour tous les roles ; `null` : elle
/// est a venir ou en cours. Il passe avant tout ; « En ce moment », lui, passe
/// apres les absences.
({String detail, TonLigne ton, bool barree})? _etat(StatutSeance? statut) =>
    switch (statut) {
      StatutSeance.annulee || StatutSeance.annuleeTard => (
        detail: t.semaine.annulee,
        ton: TonLigne.alerte,
        barree: true,
      ),
      StatutSeance.enseignantAbsent => (
        detail: t.snt.regles.nonTenue,
        ton: TonLigne.alerte,
        barree: true,
      ),
      StatutSeance.terminee => (
        detail: t.semaine.terminee,
        ton: TonLigne.calme,
        barree: false,
      ),
      StatutSeance.eleveAbsent => (
        detail: t.semaine.eleveAbsent,
        ton: TonLigne.calme,
        barree: false,
      ),
      StatutSeance.incidentTechnique => (
        detail: t.semaine.interrompue,
        ton: TonLigne.calme,
        barree: false,
      ),
      _ => null,
    };

/// « 45 min ».
String _duree(DateTime debut, DateTime fin) =>
    LibellesGroupe.dureeLisible(fin.difference(debut));

/// « 6 janvier à 18 h », pour « reportée au … ».
String _quand(DateTime instant) => t.commun.formats.dateHeure(
  date: dateDansLaPhrase(dateDeLAppareil(chezMoi(instant))),
  heure: heureEnPhrase(chezMoi(instant)),
);

String _prenoms(List<String> p) =>
    p.map(isolerSens).join(t.recrutement.parcours.creneaux.separateurListe);

/// Les cours de l'enseignant.
///
/// [eleves] : les lignes de `mes_seances_v`, une par eleve : son prenom, et s'il
/// a prevenu de son absence. [aSavoir] : ce
/// que le serveur dit de la prochaine seance de chaque classe. [reportees] :
/// celles qui attendent une nouvelle date. [declarees] : les absences que
/// l'enseignant vient de declarer, avant que la vue ne les porte.
List<LigneSemaine> lignesEnseignant(
  Iterable<SeanceEnseignant> seances, {
  required DateTime maintenant,
  required Iterable<Seance> eleves,
  Map<String, ElevesASavoir> aSavoir = const <String, ElevesASavoir>{},
  Map<String, InterlocuteursClasse> interlocuteurs =
      const <String, InterlocuteursClasse>{},
  Set<String> reportees = const <String>{},
  Map<String, EtatAbsence> declarees = const <String, EtatAbsence>{},
}) => <LigneSemaine>[
  for (final SeanceEnseignant s in seances)
    _ligneEnseignant(
      s,
      maintenant: maintenant,
      eleves: _attendus(s.id, eleves, aSavoir[s.id]),
      aSavoir: aSavoir[s.id],
      lus: interlocuteurs[s.groupeId],
      reportee: reportees.contains(s.id),
      absence: declarees[s.id] ?? s.absence,
    ),
];

/// Un eleve attendu a une seance.
typedef _Attendu = ({String id, String prenom, bool absent});

/// Les eleves de la seance [id]. La vue ne rend personne au remplacant : ceux
/// que « a savoir » nomme alors, avec leur absence. Quand elle repond, elle
/// seule fait foi : elle sait si l'eleve est venu quand meme.
List<_Attendu> _attendus(
  String id,
  Iterable<Seance> vue,
  ElevesASavoir? aSavoir,
) {
  final List<_Attendu> nommes = <_Attendu>[
    for (final Seance s in vue)
      if (s.id == id && s.elevePrenom.trim().isNotEmpty)
        (
          id: s.eleveId,
          prenom: s.elevePrenom.trim(),
          absent: s.absenceAnnoncee,
        ),
  ];
  return nommes.isNotEmpty
      ? nommes
      : <_Attendu>[
          for (final EleveASavoir e
              in aSavoir?.eleves ?? const <EleveASavoir>[])
            if (e.prenom.isNotEmpty)
              (
                id: e.id,
                prenom: e.prenom,
                absent: e.fait == FaitEleve.absentPrevenu,
              ),
        ];
}

LigneSemaine _ligneEnseignant(
  SeanceEnseignant s, {
  required DateTime maintenant,
  required List<_Attendu> eleves,
  required ElevesASavoir? aSavoir,
  required InterlocuteursClasse? lus,
  required bool reportee,
  required EtatAbsence? absence,
}) {
  final bool elles = s.groupeGenre == GenreClasse.femmes;
  final bool seul = eleves.length == 1;
  final ({String detail, TonLigne ton, bool barree})? etat = _etat(s.statut);
  final bool jeSuisAbsent =
      absence != null && absence != EtatAbsence.demandeAnnulee;
  // Le detail, du plus grave au plus ordinaire : une seule chose.
  final List<String> prevenus = <String>[
    for (final _Attendu e in eleves)
      if (e.absent) e.prenom,
  ];
  final List<String> nouveaux = <String>[
    for (final EleveASavoir e in aSavoir?.eleves ?? const <EleveASavoir>[])
      if (e.fait == FaitEleve.nouveau) e.prenom,
  ];
  final RepriseClasse? reprise = aSavoir?.reprise;
  final String? sourate =
      (LocaleSettings.currentLocale == AppLocale.ar
              ? reprise?.sourateArabe
              : reprise?.sourate)
          ?.trim();
  final String fait;
  TonLigne ton = TonLigne.calme;
  if (reportee) {
    fait = t.semaine.reportee;
    ton = TonLigne.alerte;
  } else if (etat != null) {
    fait = etat.detail;
    ton = etat.ton;
  } else if (jeSuisAbsent) {
    fait = absence == EtatAbsence.remplacantConfirme
        ? t.semaine.remplacantConfirme
        : t.semaine.votreAbsence;
    ton = TonLigne.alerte;
  } else if (prevenus.isNotEmpty) {
    fait = seul
        ? (elles ? t.absenceEleve.absente : t.absenceEleve.absent)
        : t.semaine.absents(prenoms: _prenoms(prevenus));
    ton = TonLigne.alerte;
  } else if (s.enCoursA(maintenant)) {
    fait = t.tc.groupe.horloges.enCeMoment;
  } else if (aSavoir?.remplacement ?? false) {
    fait = t.semaine.remplacement;
  } else if (nouveaux.isNotEmpty || s.numero == 1) {
    // Toute la classe debute : « Premier cours » suffit. Le serveur ne nomme
    // aucun nouveau a la toute premiere seance d'une classe.
    fait = s.numero == 1 || nouveaux.length == (aSavoir?.eleves.length ?? 0)
        ? t.semaine.premierCours
        : t.semaine.premierCoursDe(prenoms: _prenoms(nouveaux));
  } else if (reprise != null) {
    fait = sourate == null || sourate.isEmpty
        ? t.enseignant.journee.sesEleves.page(page: reprise.page)
        : t.enseignant.journee.sesEleves.pageSourate(
            page: reprise.page,
            sourate: sourate,
          );
  } else {
    fait = _duree(s.debut, s.fin);
  }
  final int nombre = eleves.isEmpty ? s.nbParticipants : eleves.length;
  final String classe = (s.groupeLibelle ?? '').trim();
  return LigneSemaine(
    id: s.id,
    debut: s.debut,
    fin: s.fin,
    titre: seul
        ? eleves.single.prenom
        : classe.isEmpty
        ? t.classe.titre
        : traitsDUnionInsecables(classe),
    detail: seul || nombre == 0
        ? fait
        : LibellesGroupe.joindre(
            nombre == 1
                ? t.enseignant.journee.effectifUn
                : t.enseignant.journee.effectif(nombre: nombre),
            fait,
          ),
    ton: ton,
    ailleurs: _chezLesFamilles(s.debut, lus?.familles),
    raison: _raison(s.statut, s.motifAnnulation, LecteurMotif.enseignant),
    barree: reportee || (etat?.barree ?? false),
    // Absent a cette heure, il n'est pas libre non plus.
    occupe: jeSuisAbsent || !(s.statut?.estAnnulee ?? false),
    personneId: seul ? eleves.single.id : null,
    groupeId: s.groupeId,
  );
}

/// L'heure chez les familles. Un lieu illisible parmi elles : aucune, pour ne
/// pas laisser croire que les autres valent pour toutes.
List<String> _chezLesFamilles(
  DateTime debut,
  List<FamillesDuFuseau>? familles,
) {
  final List<FamillesDuFuseau> f = familles ?? const <FamillesDuFuseau>[];
  final bool toutesSures = f.every(
    (FamillesDuFuseau g) => g.fuseau?.muraleA(debut.toUtc()) != null,
  );
  return toutesSures
      ? <String>{
          for (final FamillesDuFuseau g in f) ?heureAilleurs(debut, g.fuseau!),
        }.toList(growable: false)
      : const <String>[];
}

/// Les cours du foyer ; [pourSoi] : l'adulte qui suit ses propres cours lit le
/// nom de son enseignant, pas le sien.
List<LigneSemaine> lignesFamille(
  Iterable<Seance> seances, {
  required DateTime maintenant,
  Map<String, InterlocuteursClasse> interlocuteurs =
      const <String, InterlocuteursClasse>{},
  List<ReportFamille> reports = const <ReportFamille>[],
  bool pourSoi = false,
}) => <LigneSemaine>[
  for (final Seance s in seances)
    _ligneFamille(
      s,
      maintenant: maintenant,
      lus: interlocuteurs[s.groupeId],
      report: reportDe(s, reports),
      pourSoi: pourSoi,
    ),
];

/// Le report de la seance [s], ou `null`.
ReportFamille? reportDe(Seance s, Iterable<ReportFamille> reports) {
  for (final ReportFamille r in reports) {
    if (r.debut.isAtSameMomentAs(s.debut) && r.eleves.contains(s.eleveId)) {
      return r;
    }
  }
  return null;
}

LigneSemaine _ligneFamille(
  Seance s, {
  required DateTime maintenant,
  required InterlocuteursClasse? lus,
  required ReportFamille? report,
  required bool pourSoi,
}) {
  final ({String detail, TonLigne ton, bool barree})? etat = _etat(s.statut);
  final EnseignantInterlocuteur? e = lus?.enseignant;
  final String prenom = s.enseignantPrenom.trim();
  // Les interlocuteurs parlent de qui donne la PROCHAINE seance, par son
  // prenom seul. Le titulaire ne se reconnait donc que si ni ce cours ni la
  // prochaine seance ne sont donnes par un remplacant ; sinon, aucune heure :
  // deux enseignants peuvent porter le meme prenom.
  final bool lui =
      !s.remplacee &&
      e != null &&
      !e.remplacant &&
      prenom.isNotEmpty &&
      e.prenom?.trim() == prenom;
  final String nomme = s.remplacant != null
      ? LibellesGroupe.enseignantNomme(s.remplacant!)
      : lui
      ? <String>[
          ?switch (e.titre) {
            TitreInterlocuteur.sayyid => LibellesGroupe.sayyid,
            TitreInterlocuteur.sayyida => LibellesGroupe.sayyida,
            null => null,
          },
          prenom,
        ].join(' ')
      : prenom;
  final String? fait;
  TonLigne ton = TonLigne.calme;
  if (report != null) {
    final DateTime? nouvelle = report.nouvelleDebut;
    fait = nouvelle == null
        ? t.semaine.reportee
        : t.semaine.reporteeAu(quand: _quand(nouvelle));
    ton = TonLigne.alerte;
  } else if (etat != null) {
    fait = etat.detail;
    ton = etat.ton;
  } else if (s.absenceAnnoncee) {
    fait = t.absenceEleve.carte;
    ton = TonLigne.alerte;
  } else if (s.enCoursA(maintenant)) {
    fait = t.tc.groupe.horloges.enCeMoment;
  } else {
    fait = null;
  }
  final String avec = nomme.isEmpty
      ? _duree(s.debut, s.fin)
      : s.remplacee
      ? t.semaine.avecRemplacant(nomme: nomme)
      : t.semaine.avec(nomme: nomme);
  return LigneSemaine(
    id: '${s.id}:${s.eleveId}',
    debut: s.debut,
    fin: s.fin,
    titre: pourSoi && nomme.isNotEmpty ? nomme : s.elevePrenom,
    detail:
        fait ??
        (pourSoi && nomme.isNotEmpty
            ? s.remplacee
                  ? t.semaine.remplaceLeVotre
                  : _duree(s.debut, s.fin)
            : avec),
    ton: ton,
    ailleurs: <String>[
      if (lui && !e.fuseauDeLaClasse)
        if (e.fuseau case final FuseauVu f)
          ?heureAilleurs(s.debut, f, prenom: prenom),
    ],
    surPapier: <String>[
      if (lui && !e.fuseauDeLaClasse)
        if (e.fuseau case final FuseauVu f)
          if (heureAilleurs(s.debut, f, prenom: prenom) case final String h)
            '$h${t.recrutement.parcours.creneaux.separateurListe}'
                '${dansLaVille(f.fuseau)}',
    ],
    raison: _raison(s.statut, s.motifAnnulation, LecteurMotif.famille),
    barree: report != null || (etat?.barree ?? false),
    personneId: pourSoi && nomme.isNotEmpty ? s.enseignantId : s.eleveId,
    portrait: pourSoi && nomme.isNotEmpty ? prenom : null,
    groupeId: s.groupeId,
    eleveId: s.eleveId,
  );
}

String? _raison(
  StatutSeance? statut,
  MotifAnnulation? motif,
  LecteurMotif pour,
) => (statut?.estAnnulee ?? false) && motif != null
    ? phraseMotifAnnulation(motif, pour: pour)
    : null;
