// V1-NOMS-DOUBLES (directeur, 29/11/2026) : un nom ecrit deux fois (« Bah Bah »)
// ou un nom de famille deja dans le prenom (« Amina Bah » + « Bah »).
//
// Cette detection est la meme que celle du serveur
// (`private.nom_a_verifier`, migration 20261210180000) : memes motifs, memes
// regles de comparaison. Elle SIGNALE, elle ne corrige jamais seule : des noms
// repetes sont legitimes (« Mohamed Mohamed », « Salah Salah »). La personne
// repond a une question (`QuestionNom`) ; sa reponse fait foi.

import 'package:flutter/foundation.dart';

/// Pourquoi un couple prenom / nom est a verifier. Les valeurs serveur sont
/// dans [code].
enum MotifNom {
  /// Un mot repete dans le nom : « Bah Bah ».
  motRepeteDansNom('mot_repete_dans_nom'),

  /// Le prenom (deux mots au moins) finit par le dernier mot du nom.
  nomDansPrenom('nom_dans_prenom'),

  /// Un mot repete dans le prenom : « Amina Amina ».
  motRepeteDansPrenom('mot_repete_dans_prenom');

  const MotifNom(this.code);

  /// Le mot du serveur.
  final String code;

  /// Le motif d'un code serveur, ou `null` s'il est inconnu.
  static MotifNom? depuis(Object? code) {
    for (final MotifNom m in MotifNom.values) {
      if (m.code == code) return m;
    }
    return null;
  }
}

const String _avec = 'ÀÁÂÃÄÅàáâãäåÇçÈÉÊËèéêëÌÍÎÏìíîïÑñÒÓÔÕÖòóôõöÙÚÛÜùúûüÝýÿ';
const String _sans = 'AAAAAAaaaaaaCcEEEEeeeeIIIIiiiiNnOOOOOoooooUUUUuuuuYyy';

/// La forme comparable d'un mot : sans casse, sans accents latins courants,
/// sans voyelles breves ni tatwil arabes. Un trait d'union reste dans le mot.
String cleMot(String mot) {
  final StringBuffer tampon = StringBuffer();
  for (final int unite in mot.runes) {
    if ((unite >= 0x064B && unite <= 0x065F) ||
        unite == 0x0670 ||
        unite == 0x0640) {
      continue;
    }
    final String c = String.fromCharCode(unite);
    final int i = _avec.indexOf(c);
    tampon.write(i < 0 ? c : _sans[i]);
  }
  return tampon.toString().toLowerCase();
}

/// Les mots d'un texte, tels qu'ecrits (sans les espaces).
List<String> motsDe(String texte) => texte
    .trim()
    .split(RegExp(r'\s+'))
    .where((String m) => m.isNotEmpty)
    .toList(growable: false);

List<String> _cles(String texte) => <String>[
  for (final String m in motsDe(texte))
    if (cleMot(m).isNotEmpty) cleMot(m),
];

bool _repete(List<String> mots) {
  for (int i = 1; i < mots.length; i++) {
    if (mots[i] == mots[i - 1]) return true;
  }
  return false;
}

/// Les motifs d'un couple prenom / nom, dans l'ordre du serveur. Pure.
List<MotifNom> motifsNom(String prenom, String nom) {
  final List<String> p = _cles(prenom);
  final List<String> n = _cles(nom);
  return <MotifNom>[
    if (_repete(n)) MotifNom.motRepeteDansNom,
    if (n.isNotEmpty && p.length >= 2 && p.last == n.last)
      MotifNom.nomDansPrenom,
    if (_repete(p)) MotifNom.motRepeteDansPrenom,
  ];
}

/// Le texte sans ses mots repetes de suite (« Bah Bah » devient « Bah »),
/// les autres mots restant tels qu'ecrits.
String sansMotRepete(String texte) {
  final List<String> mots = motsDe(texte);
  final List<String> garde = <String>[];
  for (final String m in mots) {
    if (garde.isNotEmpty && cleMot(garde.last) == cleMot(m)) continue;
    garde.add(m);
  }
  return garde.join(' ');
}

/// Le prenom sans son dernier mot quand il est celui du nom (« Amina Bah »
/// devient « Amina »), sinon le prenom tel quel.
String prenomSansNom(String prenom, String nom) {
  final List<String> mots = motsDe(prenom);
  final List<String> n = _cles(nom);
  if (mots.length < 2 || n.isEmpty || cleMot(mots.last) != n.last) {
    return prenom.trim();
  }
  return mots.sublist(0, mots.length - 1).join(' ');
}

/// Ce que la personne doit decider pour un couple prenom / nom.
@immutable
class ConstatNom {
  /// Cree un constat.
  const ConstatNom({
    required this.motif,
    required this.prenom,
    required this.nom,
    required this.prenomPropose,
    required this.nomPropose,
  });

  /// Pourquoi on demande.
  final MotifNom motif;

  /// Le prenom saisi.
  final String prenom;

  /// Le nom saisi.
  final String nom;

  /// Le prenom si la personne accepte la proposition.
  final String prenomPropose;

  /// Le nom si la personne accepte la proposition.
  final String nomPropose;

  /// Le mot a montrer dans la question : le nom ecrit deux fois, le nom de
  /// famille trouve dans le prenom, ou le prenom repete.
  String get mot => switch (motif) {
    MotifNom.motRepeteDansNom => nom.trim(),
    MotifNom.nomDansPrenom => motsDe(nom).isEmpty ? '' : motsDe(nom).last,
    MotifNom.motRepeteDansPrenom => prenom.trim(),
  };
}

/// La premiere question a poser pour ce couple, ou `null` s'il n'y en a pas.
/// [dejaAcceptes] : les motifs auxquels la personne a repondu « c'est voulu ».
/// [nomSeulement] : pour une saisie qui n'a pas de prenom a elle (le nom du
/// tuteur, le prenom venant d'ailleurs), seuls les motifs du nom comptent.
ConstatNom? premierConstat(
  String prenom,
  String nom, {
  Set<MotifNom> dejaAcceptes = const <MotifNom>{},
  bool nomSeulement = false,
}) {
  for (final MotifNom motif in motifsNom(prenom, nom)) {
    if (dejaAcceptes.contains(motif)) continue;
    if (nomSeulement && motif != MotifNom.motRepeteDansNom) continue;
    return ConstatNom(
      motif: motif,
      prenom: prenom.trim(),
      nom: nom.trim(),
      prenomPropose: switch (motif) {
        MotifNom.nomDansPrenom => prenomSansNom(prenom, nom),
        MotifNom.motRepeteDansPrenom => sansMotRepete(prenom),
        MotifNom.motRepeteDansNom => prenom.trim(),
      },
      nomPropose: motif == MotifNom.motRepeteDansNom
          ? sansMotRepete(nom)
          : nom.trim(),
    );
  }
  return null;
}

/// Ce que la personne a repondu a la question d'un [ConstatNom].
enum ChoixNom {
  /// « Oui, c'est voulu » (ou « Non, c'est son prenom complet ») : rien ne change.
  voulu,

  /// La proposition est acceptee.
  propose,

  /// La personne a ecrit autre chose (carte « Autre »).
  libre,
}

/// Une reponse : [choix] et, pour [ChoixNom.libre], le texte ecrit.
@immutable
class ReponseNom {
  /// Cree une reponse.
  const ReponseNom(this.choix, {this.texte = ''});

  /// Le choix.
  final ChoixNom choix;

  /// Le texte de la carte « Autre ».
  final String texte;

  /// Vrai quand la reponse se lit : « Autre » sans texte n'en est pas une.
  bool get exploitable => choix != ChoixNom.libre || texte.trim().isNotEmpty;
}

/// Ou en est la verification d'un couple prenom / nom.
@immutable
class VerificationNom {
  /// Cree un etat.
  const VerificationNom({
    required this.prenom,
    required this.nom,
    required this.acceptes,
    this.constat,
  });

  /// Le prenom, apres les reponses deja appliquees.
  final String prenom;

  /// Le nom, apres les reponses deja appliquees.
  final String nom;

  /// Les motifs auxquels la personne a repondu « c'est voulu ».
  final Set<MotifNom> acceptes;

  /// La question encore sans reponse, ou `null` : on peut continuer.
  final ConstatNom? constat;

  /// Vrai quand plus aucune question n'attend.
  bool get termine => constat == null;
}

/// Avance la verification : applique [reponse] a la question en attente, puis
/// cherche la suivante. Rend un etat `termine` quand le couple est accepte.
/// Une [reponse] absente ou illisible laisse la question en attente. Jamais de
/// correction sans reponse (« jamais de correction silencieuse »). Pure.
VerificationNom verifierNom(
  String prenom,
  String nom, {
  Set<MotifNom> acceptes = const <MotifNom>{},
  ReponseNom? reponse,
  bool nomSeulement = false,
}) {
  String p = prenom.trim();
  String n = nom.trim();
  final Set<MotifNom> ok = <MotifNom>{...acceptes};
  ReponseNom? r = reponse;
  while (true) {
    final ConstatNom? c = premierConstat(
      p,
      n,
      dejaAcceptes: ok,
      nomSeulement: nomSeulement,
    );
    if (c == null || r == null || !r.exploitable) {
      return VerificationNom(prenom: p, nom: n, acceptes: ok, constat: c);
    }
    switch (r.choix) {
      case ChoixNom.voulu:
        ok.add(c.motif);
      case ChoixNom.propose:
        p = c.prenomPropose;
        n = c.nomPropose;
      case ChoixNom.libre:
        if (c.motif == MotifNom.motRepeteDansNom) {
          n = r.texte.trim();
        } else {
          p = r.texte.trim();
        }
    }
    r = null;
  }
}
