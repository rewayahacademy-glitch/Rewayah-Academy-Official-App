// NOS-ENSEIGNANTS : les mots de la page, tires des codes du serveur. Un code
// sans texte n'est jamais montre (pas de code brut a l'ecran) ; les noms des
// langues, des riwayat et des niveaux de memorisation sont ceux du parcours du
// candidat, jamais une seconde table.
library;

import '../../core/i18n/strings.g.dart';
import '../candidature/libelles_parcours.dart';
import 'port_nos_enseignants.dart';

/// « Enseignant de l'academie » ou « Enseignante de l'academie » : pour les
/// familles et les eleves, toute personne de la page est un enseignant de
/// l'academie (directeur, 04/12/2026 : « ces personnes ne sont pas a recruter,
/// elles sont deja recrutees » ; le recrutement est un terme interne).
String libelleEnseignantVitrine(EnseignantVitrine e) => e.feminin
    ? t.nosEnseignants.statut.academieF
    : t.nosEnseignants.statut.academie;

/// Le nom d'une langue, ou `null` pour un code sans texte.
String? nomLangueVitrine(String code) => nomDeLangue(code);

/// Les langues d'une personne, nommees, separees par une virgule.
String languesVitrine(List<String> codes) =>
    codes.map(nomLangueVitrine).nonNulls.join(', ');

/// « Femme » ou « Homme », ou `null`.
String? libelleGenreVitrine(String? genre) => switch (genre) {
  'female' => t.nosEnseignants.fiche.femme,
  'male' => t.nosEnseignants.fiche.homme,
  _ => null,
};

/// La memorisation declaree, en mots courts (« Coran entier », « 12 juz »).
String? libelleMemorisation(String? code) {
  if (code == null) return null;
  final v = t.recrutement.dossier3.synthese.memorisationValeurs;
  final RegExpMatch? juz = RegExp(r'^juz_([1-9]|1[0-9]|2[0-9])$')
      .firstMatch(code);
  if (juz != null) {
    return t.recrutement.parcours.juz.valeur(n: int.parse(juz.group(1)!));
  }
  return switch (code) {
    'aucune' => v.aucune,
    'moins_10_juz' => v.moins_10_juz,
    'de_10_a_29_juz' => v.de_10_a_29_juz,
    'coran_entier' => v.coran_entier,
    _ => null,
  };
}

/// Le niveau de lecture declare, a la troisieme personne.
String? libelleLecture(String? code) {
  final v = t.nosEnseignants.fiche.lectureValeurs;
  return switch (code) {
    'lecture_sans_regles_tajwid' => v.lecture_sans_regles_tajwid,
    'tajwid_applique' => v.tajwid_applique,
    'tajwid_enseigne' => v.tajwid_enseigne,
    _ => null,
  };
}

/// Les riwayat declarees, nommees (« Hafs, Warsh »), ou `null`.
String? libelleRiwayat(List<String> codes) {
  final List<String> noms = <String>[
    for (final String c in codes) ?textesOption('riwayat', c)?.libelle,
  ];
  return noms.isEmpty ? null : noms.join(', ');
}

/// L'ijaza, dite seulement quand elle est declaree presentable.
String? libelleIjaza(String? code) =>
    code == 'oui' ? t.recrutement.dossier3.synthese.ijazaValeurs.oui : null;
