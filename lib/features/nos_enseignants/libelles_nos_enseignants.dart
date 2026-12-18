// NOS-ENSEIGNANTS : les mots de la page, tires des codes du serveur. Un code
// sans texte n'est jamais montre (pas de code brut a l'ecran) ; les noms des
// langues, des riwayat et de leurs lecteurs sont ceux du parcours du
// candidat, jamais une seconde table.
//
// H21 (directeur, 18/12/2026, fiche B) : la fiche parle a la premiere
// personne. Le texte de l'academie (« Je m'appelle Sahura. J'habite au
// Nigéria... ») s'ecrit ici, une seule fois, pour la fiche et pour la bio que
// l'enseignant modifie dans son Compte. Rien de negatif n'est ecrit : une
// reponse « aucune », « non » ou absente ne donne aucune ligne.
library;

import 'package:flutter/foundation.dart';

import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/isolation_bidi.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/pays_iso.dart';
import '../../core/i18n/prepositions_pays.dart';
import '../../core/i18n/strings.g.dart';
import '../candidature/libelles_parcours.dart';
import '../candidature/modele_questions.dart' show lecteursRiwayat;
import '../parcours_offres/libelles_vitrine.dart'
    show joindre, majuscule, minuscule;
import 'port_nos_enseignants.dart';

/// « Enseignant de l'academie » ou « Enseignante de l'academie » : pour les
/// familles et les eleves, toute personne de la page est un enseignant de
/// l'academie (directeur, 04/12/2026 : « ces personnes ne sont pas a recruter,
/// elles sont deja recrutees » ; le recrutement est un terme interne).
String libelleEnseignantVitrine(EnseignantVitrine e) => e.feminin
    ? t.nosEnseignants.statut.academieF
    : t.nosEnseignants.statut.academie;

/// « Aminata D. » pose a l'ecran, isole dans son propre sens (l'ordre des
/// voisins ne bouge pas). H21 : un prenom en ecriture arabe dans une
/// interface de gauche a droite (« عائشة M. ») se lisait « .M عائشة » : le
/// prenom y est isole seul, puis l'initiale suit, de gauche a droite. En
/// arabe, et pour tout prenom en lettres latines, rien ne change.
String nomVitrine(EnseignantVitrine e) {
  final String? i = e.initiale;
  if (i == null ||
      i.isEmpty ||
      LocaleSettings.currentLocale == AppLocale.ar ||
      !_ecritureDeDroiteAGauche.hasMatch(e.prenom)) {
    return isolerSens(e.nomAffiche);
  }
  return '\u2066${isolerSens(e.prenom)} $i.\u2069';
}

/// Une lettre d'une ecriture de droite a gauche (hebreu, arabe et ses formes
/// de presentation).
final RegExp _ecritureDeDroiteAGauche = RegExp(
  '[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]',
);

/// Le nom d'une langue, ou `null` pour un code sans texte.
///
/// H24 (regle 8 du directeur : l'interet evident de la famille) : `autre`
/// (« Une autre langue », coche par le candidat sans nommer la langue) n'est
/// jamais montre. Le serveur n'en connait pas le nom (aucun texte libre n'est
/// demande ni rendu) ; « Une autre langue » ne dit rien a une famille, ni dans
/// la liste, ni dans le menu des langues, comme deja sur la fiche
/// ([langueDansPhrase]).
String? nomLangueVitrine(String code) =>
    code == 'autre' ? null : nomDeLangue(code);

/// Les langues d'une personne, nommees, separees par une virgule.
String languesVitrine(List<String> codes) =>
    codes.map(nomLangueVitrine).nonNulls.join(', ');

/// Le nom d'une langue pose dans une phrase : « arabe » en francais (sans
/// majuscule ni article), « Arabic » en anglais. `null` pour « une autre
/// langue » ou un code sans texte : la phrase ne la nomme pas.
String? langueDansPhrase(String? code) {
  if (code == null || code == 'autre') return null;
  final String? nom = nomDeLangue(code);
  if (nom == null) return null;
  return LocaleSettings.currentLocale == AppLocale.fr ? minuscule(nom) : nom;
}

/// Les langues des cours, nommees, sans doublon ni « une autre langue ».
List<String> _languesDesCours(List<String> codes) => <String>[
  for (final String c in <String>{...codes}) ?langueDansPhrase(c),
];

/// « anglais, arabe et haoussa » : la virgule de la langue, puis le dernier
/// mot apres « et ».
String enumerer(List<String> mots) => mots.length < 2
    ? mots.join()
    : t.nosEnseignants.fiche.listeEt(
        debut: joindre(mots.take(mots.length - 1)),
        fin: mots.last,
      );

/// « au Nigéria », « en Guinée », « aux Émirats arabes unis », « à Maurice »
/// (« in the United States », « في نيجيريا ») : le lieu du pays de code ISO
/// [code], ou `null` pour un code inconnu.
String? lieuDuPays(String? code) {
  final PaysIso? pays = paysDuCode(code);
  if (pays == null) return null;
  final FormeLieu forme = switch (LocaleSettings.currentLocale) {
    AppLocale.fr => formeLieuFrancaise(pays.code),
    AppLocale.en => formeLieuAnglaise(pays.code),
    AppLocale.ar => FormeLieu.en,
  };
  final lieu = t.nosEnseignants.fiche.lieu;
  final String nom = pays.nom;
  return switch (forme) {
    FormeLieu.en => lieu.en(pays: nom),
    FormeLieu.au => lieu.au(pays: nom),
    FormeLieu.aux => lieu.aux(pays: nom),
    FormeLieu.a => lieu.a(pays: nom),
    FormeLieu.aLa => lieu.aLa(pays: nom),
    FormeLieu.aL => lieu.aL(pays: nom),
  };
}

/// Le texte de l'academie, ecrit a partir des reponses de la personne, a la
/// premiere personne : « Je m'appelle {prénom}. J'habite au Nigéria et
/// j'enseigne le Coran à Rewayah Academy. Je parle arabe depuis l'enfance ;
/// en cours, j'explique en anglais, arabe et haoussa. » La fiche le montre
/// quand la personne n'a pas ecrit sa bio ; la page de la bio le propose,
/// pour qu'elle le garde ou le change (H21, decision 2 du pilote).
String texteAcademie(FicheEnseignantVitrine fiche) {
  final phrases = t.nosEnseignants.fiche.phrases;
  final String prenom = fiche.personne.prenom;
  final String? lieu = lieuDuPays(paysDuFuseau(fiche.fuseau));
  final String? maternelle = langueDansPhrase(fiche.parcours.langueMaternelle);
  final List<String> langues = _languesDesCours(fiche.personne.langues);
  return <String>[
    if (prenom.isNotEmpty) phrases.prenom(prenom: isolerDonnee(prenom)),
    if (lieu == null) phrases.enseigne else phrases.habite(lieu: lieu),
    if (maternelle != null && langues.isNotEmpty)
      phrases.langues(maternelle: maternelle, langues: enumerer(langues))
    else if (maternelle != null)
      phrases.maternelle(maternelle: maternelle)
    else if (langues.isNotEmpty)
      phrases.languesCours(langues: enumerer(langues)),
  ].join(' ');
}

/// « Arabe », valeur de la ligne « Langue maternelle », ou `null`.
String? langueMaternelleEnLigne(String? code) {
  final String? nom = langueDansPhrase(code);
  return nom == null ? null : majuscule(nom);
}

/// « Anglais, arabe, haoussa », valeur de la ligne « J'explique en », ou
/// `null` sans langue nommee.
String? languesEnLigne(List<String> codes) {
  final List<String> noms = _languesDesCours(codes);
  return noms.isEmpty ? null : majuscule(joindre(noms));
}

/// La memorisation declaree (« Tout le Coran », « 12 juz »), ou `null` :
/// « aucune » n'est jamais ecrit.
String? memorisationEnLigne(String? code) {
  if (code == null) return null;
  final v = t.nosEnseignants.fiche.memorisationValeurs;
  final RegExpMatch? juz = RegExp(r'^juz_([1-9]|1[0-9]|2[0-9])$')
      .firstMatch(code);
  if (juz != null) {
    return t.recrutement.parcours.juz.valeur(n: int.parse(juz.group(1)!));
  }
  return switch (code) {
    'coran_entier' => v.coran_entier,
    'moins_10_juz' => v.moins_10_juz,
    'de_10_a_29_juz' => v.de_10_a_29_juz,
    _ => null,
  };
}

/// Le tajwid, a la premiere personne (« Je l'applique et je sais
/// l'enseigner »), ou `null` : une lecture sans les regles n'est pas ecrite.
String? tajwidEnLigne(String? code) {
  final v = t.nosEnseignants.fiche.tajwidValeurs;
  return switch (code) {
    'tajwid_applique' => v.tajwid_applique,
    'tajwid_enseigne' => v.tajwid_enseigne,
    _ => null,
  };
}

/// « J'en ai une », seulement quand l'ijaza est declaree presentable.
String? ijazaEnLigne(String? code) =>
    code == 'oui' ? t.nosEnseignants.fiche.ijazaOui : null;

/// « J'en ai déjà eu », seulement quand la personne a deja enseigne a des
/// debutants.
String? debutantsEnLigne(String? code) =>
    code == 'oui' ? t.nosEnseignants.fiche.debutantsOui : null;

/// Les ages des eleves, simplement : « Enfants à partir de 10 ans,
/// adolescents et adultes », « Adolescents de 14 à 17 ans », « Enfants de 6 à
/// 9 ans et adultes ». Quand les enfants de 10 a 13 ans et les adolescents se
/// suivent, les enfants se disent « à partir de » et les adolescents sans
/// age. `null` sans tranche connue.
String? agesEnLigne(List<String> publics) {
  final Set<String> s = publics.toSet();
  final bool petits = s.contains('6_9');
  final bool moyens = s.contains('10_13');
  final bool ados = s.contains('14_17');
  final bool suite = moyens && ados;
  final v = t.nosEnseignants.fiche.agesValeurs;
  final List<String> morceaux = <String>[
    if (suite)
      petits ? v.enfantsDes6 : v.enfantsDes10
    else if (petits && moyens)
      v.enfants613
    else if (petits)
      v.enfants69
    else if (moyens)
      v.enfants1013,
    if (ados) suite ? v.adolescents : v.adolescents1417,
    if (s.contains('adultes')) v.adultes,
  ];
  return morceaux.isEmpty ? null : majuscule(enumerer(morceaux));
}

/// Une ligne du tableau des riwayat : son nom court et le lecteur dont elle
/// est transmise.
@immutable
class LigneRiwaya {
  /// Cree la ligne.
  const LigneRiwaya({
    required this.code,
    required this.riwaya,
    required this.lecteur,
  });

  /// Le code de la riwaya (`hafs`).
  final String code;

  /// Le nom court (« Hafs », « Ad-Duri »).
  final String riwaya;

  /// « l'imam Asim ».
  final String lecteur;
}

/// Les riwayat declarees, dans l'ordre des dix lecteurs ([lecteursRiwayat]),
/// chacune avec le lecteur dont elle est transmise. Un code sans texte n'a
/// pas de ligne.
List<LigneRiwaya> riwayatEnTable(List<String> codes) {
  final Set<String> declarees = codes.toSet();
  return <LigneRiwaya>[
    for (final ({String lecteur, List<String> riwayat}) l in lecteursRiwayat)
      for (final String r in l.riwayat)
        if (declarees.contains(r))
          if ((
                _nomCourtRiwaya(r),
                texteParcours('riwayat.lecteurs.${l.lecteur}'),
              )
              case (final String nom, final String lecteur))
            LigneRiwaya(
              code: r,
              riwaya: nom,
              lecteur: t.nosEnseignants.fiche.riwayat.imam(nom: lecteur),
            ),
  ];
}

/// Le nom d'une riwaya sans la parenthese qui la distingue dans le
/// questionnaire (« Ad-Duri (Abu Amr) » donne « Ad-Duri ») : dans le
/// tableau, le lecteur est ecrit a cote.
String? _nomCourtRiwaya(String code) => textesOption(
  'riwayat',
  code,
)?.libelle.replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '');

/// La phrase du bas de la fiche : qui a ecrit quoi. La bio de la personne,
/// ou le texte de l'academie ; le reste de la fiche, toujours l'academie.
String piedDeFiche(FicheEnseignantVitrine fiche) {
  final f = t.nosEnseignants.fiche;
  final bool feminin = fiche.personne.feminin;
  if (fiche.bio == null) return feminin ? f.piedF : f.pied;
  final String prenom = isolerDonnee(fiche.personne.prenom);
  return feminin ? f.piedBioF(prenom: prenom) : f.piedBio(prenom: prenom);
}
