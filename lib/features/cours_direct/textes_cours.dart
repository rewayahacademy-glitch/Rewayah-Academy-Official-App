/// Les phrases d'un cours en direct, les memes sur la carte et dans la salle :
/// qui tient le cours, depuis quand, et ce qui est en train de se faire.
library;

import '../../core/cours_direct/cours_direct.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../semaine/modele_semaine.dart' show heureEnPhrase;

/// « 18 h 12 », a l'heure de la personne qui lit.
String heureDuCours(DateTime instant) => heureEnPhrase(chezMoi(instant));

/// « 4 min », jamais coupe en fin de ligne.
String _min(String texte) => LibellesGroupe.insecable(texte);

/// « Aya », « Aya et Bilal », « Aya, Bilal et Sara », « Aya, Bilal et 2 autres ».
String nomsEnPhrase(List<String> noms) {
  final m = t.coursDirect.moment;
  return switch (noms.length) {
    0 => '',
    1 => noms.first,
    2 => m.deux(a: noms[0], b: noms[1]),
    3 => m.trois(a: noms[0], b: noms[1], c: noms[2]),
    _ => m.autres(n: noms.length - 2, a: noms[0], b: noms[1]),
  };
}

List<String> _appels(ProblemeDuCours p) => <String>[
  for (final PersonneDuProbleme x in p.personnes) x.appel,
];

/// Qui attend, avec le bon accord ; genre inconnu : tournure neutre.
String _attend(List<PersonneDuProbleme> qui) {
  final f = t.coursDirect.moment.phrase;
  if (qui.length != 1) {
    return f.attendent(
      noms: nomsEnPhrase(<String>[
        for (final PersonneDuProbleme p in qui) p.appel,
      ]),
    );
  }
  final PersonneDuProbleme p = qui.single;
  return switch (p.genre) {
    GenrePersonne.homme => f.seul(nom: p.appel),
    GenrePersonne.femme => f.seule(nom: p.appel),
    GenrePersonne.inconnu => f.attend(nom: p.appel),
  };
}

/// Le fait : qui devait tenir ce cours, et ce qu'on en sait.
String _sansTenue(CoursDirect c) {
  final f = t.coursDirect.moment.phrase;
  if (c.probleme?.prise == PriseEnMain.enseignantDesigne) {
    return f.prevenu(nom: c.tenuAppel);
  }
  return switch (c.tenuSortiLe) {
    final DateTime s => f.sorti(nom: c.tenuAppel, heure: heureDuCours(s)),
    null => f.pasVenu(nom: c.tenuAppel),
  };
}

/// La pastille d'un cours : trois mots, et sa gravite.
({String libelle, TonEtat ton}) pastilleDuCours(CoursDirect c) {
  final p = t.coursDirect.moment.pastille;
  final ProblemeDuCours? x = c.probleme;
  if (x == null) {
    final anciennes = t.coursDirect.pastille;
    if (c.termineTotLe != null) {
      return (libelle: p.termine, ton: TonEtat.neutre);
    }
    return !c.commence
        ? (libelle: anciennes.avant, ton: TonEtat.neutre)
        : c.present
        ? (libelle: p.tenu, ton: TonEtat.succes)
        : (libelle: anciennes.personne, ton: TonEtat.avertissement);
  }
  final String n = '${x.depuis == null ? 0 : c.minutesDepuis(x.depuis!)}';
  return switch (x.code) {
    CodeProbleme.elevesSeuls => (
      libelle: _min(p.seuls(n: n)),
      ton: TonEtat.alerte,
    ),
    CodeProbleme.enseignantAbsent => (
      libelle: _min(p.sansEnseignant(n: n)),
      ton: TonEtat.alerte,
    ),
    CodeProbleme.remplacantAttendu => (
      libelle: p.releve,
      ton: TonEtat.avertissement,
    ),
    CodeProbleme.eleveBloque => (
      libelle: x.personnes.length == 1
          ? p.bloque(nom: x.personnes.single.appel)
          : p.bloques(n: '${x.personnes.length}'),
      ton: TonEtat.avertissement,
    ),
    CodeProbleme.vaEtVient => (
      libelle: p.vaEtVient,
      ton: TonEtat.avertissement,
    ),
    CodeProbleme.elevesAbsents => (
      libelle: _min(p.sansEleve(n: n)),
      ton: TonEtat.avertissement,
    ),
    CodeProbleme.depassement => (libelle: p.depasse, ton: TonEtat.neutre),
  };
}

/// La phrase d'un probleme : le fait, puis la consequence. Ce qui est deja en
/// cours se dit a part ([enCoursDuCours]).
String? _phraseDuProbleme(CoursDirect c) {
  final f = t.coursDirect.moment.phrase;
  final ProblemeDuCours? p = c.probleme;
  if (p == null) return null;
  return switch (p.code) {
    CodeProbleme.elevesSeuls => '${_sansTenue(c)} ${_attend(p.personnes)}',
    CodeProbleme.enseignantAbsent => '${_sansTenue(c)} ${f.vide}',
    CodeProbleme.remplacantAttendu => f.releve(
      nom: c.tenuAppel,
      autre: c.titulaire.nom,
    ),
    CodeProbleme.eleveBloque => <String>[
      for (final PersonneDuProbleme x in p.personnes.take(2))
        _raisonDehors(x.motif, x.appel),
    ].join(' '),
    CodeProbleme.vaEtVient => <String>[
      for (final PersonneDuProbleme x in p.personnes.take(2))
        f.fois(nom: x.appel, n: '${x.fois}', m: '${p.minutes}'),
      if (c.present && !p.personnes.any((PersonneDuProbleme x) => x.enseignant))
        f.tient(nom: c.tenuAppel),
    ].join(' '),
    CodeProbleme.elevesAbsents => f.attendus(noms: nomsEnPhrase(_appels(p))),
    CodeProbleme.depassement => _min(
      f.depasse(n: '${p.depuis == null ? 0 : c.minutesDepuis(p.depuis!)}'),
    ),
  };
}

/// La pastille d'une ligne de liste : le meme fait, sans duree ni prenom.
({String libelle, TonEtat ton}) pastilleCourteDuCours(CoursDirect c) {
  final ({String libelle, TonEtat ton}) p = pastilleDuCours(c);
  final m = t.coursDirect.moment;
  return (
    libelle: switch (c.probleme?.code) {
      CodeProbleme.elevesSeuls => m.liste.seuls,
      CodeProbleme.enseignantAbsent => t.coursDirect.pastille.personne,
      CodeProbleme.eleveBloque => m.apercu.bloque,
      CodeProbleme.elevesAbsents => m.liste.aucunEleve,
      _ => p.libelle,
    },
    ton: p.ton,
  );
}

/// Ce qui est deja en cours, ou `null`.
String? enCoursDuCours(CoursDirect c) =>
    c.probleme?.prise == PriseEnMain.remplacantCherche ||
        (c.recherche && c.probleme != null)
    ? t.coursDirect.recherche
    : null;

String _raisonDehors(MotifEleveDehors? motif, String nom) {
  final d = t.coursDirect.dehors;
  return switch (motif) {
    MotifEleveDehors.paiement => d.paiement(nom: nom),
    MotifEleveDehors.compte || null => d.compte(nom: nom),
    MotifEleveDehors.exclu => d.exclu(nom: nom),
  };
}

/// La phrase vraie d'un cours : la meme sur la carte, dans la page Classes et
/// dans la salle.
String veriteDuCours(CoursDirect c) {
  if (_phraseDuProbleme(c) case final String p) {
    return <String>[p, ?enCoursDuCours(c)].join(' ');
  }
  final d = t.coursDirect;
  if (c.termineTotLe case final DateTime fin) {
    return d.moment.phrase.termine(heure: heureDuCours(fin));
  }
  if (!c.commence) {
    final String debut = heureChezMoi(c.debut);
    return c.present
        ? d.avantPresent(heure: debut, nom: c.tenuPar.nom)
        : d.avantAbsent(heure: debut, nom: c.tenuPar.nom);
  }
  if (c.present) {
    final String depuis = heureChezMoi(c.depuis ?? c.debut);
    if (c.parMoi) return d.tenuMoi(heure: depuis);
    return c.role == RoleDuCours.direction
        ? d.tenuDirection(heure: depuis)
        : d.tenu(nom: c.tenuPar.nom, heure: depuis);
  }
  final DateTime? depuis = c.personneDepuis;
  final int minutes = depuis == null ? 0 : c.minutesDepuis(depuis);
  return <String>[
    minutes > 0
        ? LibellesGroupe.insecable(d.personneDepuis(n: '$minutes'))
        : d.personne,
    if (c.elevesPresents > 0) d.attendent(n: c.elevesPresents),
    if (c.designe && !c.designeEntre)
      c.proposerAutre
          ? d.proposerAutre(nom: c.tenuPar.nom)
          : d.designe(nom: c.tenuPar.nom)
    else if (c.recherche)
      d.recherche,
  ].join(' ');
}

/// La phrase de la carte « En ce moment » : sans ce qui est deja en cours, dit
/// a cote des visages.
String faitDuCours(CoursDirect c) => _phraseDuProbleme(c) ?? veriteDuCours(c);

/// Les personnes dans la salle, ou `null` quand il n'y a personne.
String? presentsDuCours(CoursDirect c) {
  final List<String> noms = <String>[
    if (c.present)
      c.role == RoleDuCours.direction ? t.coursDirect.direction : c.tenuPar.nom,
    if (c.directionPresente && !(c.present && c.role == RoleDuCours.direction))
      t.coursDirect.direction,
    for (final EleveDuCours e in c.eleves)
      if (e.etat == EtatEleveDuCours.present) e.nom,
  ];
  return noms.isEmpty ? null : t.coursDirect.presents(noms: noms.join(', '));
}

/// Pourquoi un eleve reste dehors, ou `null`.
String? dehorsDuCours(EleveDuCours e) => switch (e.motif) {
  MotifEleveDehors.paiement => t.coursDirect.dehors.paiement(nom: e.nom),
  MotifEleveDehors.compte => t.coursDirect.dehors.compte(nom: e.nom),
  MotifEleveDehors.exclu => t.coursDirect.dehors.exclu(nom: e.nom),
  null => null,
};

/// La phrase d'un geste qui n'a pas abouti.
String refusDuCours(Object erreur) {
  final r = t.coursDirect.refus;
  return switch (erreur) {
    CoursRefuse(refus: RefusCours.tenu) => r.tenu,
    CoursRefuse(refus: RefusCours.indisponible) => r.indisponible,
    CoursRefuse(refus: RefusCours.sansEleve) => r.sansEleve,
    CoursRefuse(refus: RefusCours.incompatible) => r.incompatible,
    CoursRefuse(refus: RefusCours.occupe) => r.occupe,
    CoursRefuse(refus: RefusCours.horsDeLaSalle) => r.horsDeLaSalle,
    CoursRefuse(refus: RefusCours.interdit) => r.interdit,
    _ => r.nonConfirme,
  };
}
