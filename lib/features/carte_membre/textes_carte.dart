// Les mots d'une carte de membre, dans la langue de la carte (pas celle de
// l'ecran) : un seul endroit pour le recto, le verso, la feuille a decouper et
// l'image a partager.
library;

import '../../core/documents/carte_membre.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/lien_offre.dart' show sitePublicParDefaut;

/// Le role en toutes lettres, accorde quand le genre est connu.
String roleCarte(Traductions t, FaitsCarte f) {
  final r = t.carteMembre.carte.roles;
  return switch (f.espace) {
    EspaceCarte.eleve => f.feminin ? r.eleveFille : r.eleve,
    EspaceCarte.tuteur => f.feminin ? r.tutrice : r.tuteur,
    EspaceCarte.enseignant => f.feminin ? r.enseignante : r.enseignant,
    EspaceCarte.equipe => switch (f.fonction) {
      FonctionCarte.comptable => f.feminin ? r.comptableFemme : r.comptable,
      FonctionCarte.controleur => f.feminin ? r.controleuse : r.controleur,
      FonctionCarte.collaborateur || null => r.equipe,
    },
    EspaceCarte.direction => r.direction,
  };
}

/// Le nom d'une langue de papier, ecrit dans cette langue.
String nomLangueCarte(LangueCarte langue) {
  final l = t.carteMembre.langues;
  return switch (langue) {
    LangueCarte.fr => l.fr,
    LangueCarte.en => l.en,
    LangueCarte.ar => l.ar,
    LangueCarte.es => l.es,
    LangueCarte.pt => l.pt,
  };
}

/// « décembre 2026 ».
String moisCarte(Traductions t, DateTime d) => _dansUnePhrase(
  t.carteMembre.carte.mois(
    mois: t.commun.dates.mois[d.month - 1],
    annee: d.year.toString(),
  ),
);

/// « 31 décembre 2027 », « 1er octobre 2026 ».
String dateCarte(Traductions t, DateTime d) => _dansUnePhrase(
  t.carteMembre.carte.date(
    jour: d.day == 1 && t.$meta.locale == AppLocale.fr ? '1er' : '${d.day}',
    mois: t.commun.dates.mois[d.month - 1],
    annee: d.year.toString(),
  ),
);

/// [date] sans ses isolats de sens : la phrase qui la recoit l'isole deja en
/// entier. Un isolat qui ne contient que des isolats n'a pas de sens propre, et
/// l'arabe lirait l'annee avant le jour.
String _dansUnePhrase(String date) =>
    date.replaceAll(RegExp('[\u2066-\u2069]'), '');

/// La page publique de verification, dans la langue de la carte ; avec [code],
/// elle s'ouvre sur le resultat (le lien du QR).
Uri lienVerification(LangueCarte langue, [String? code]) =>
    Uri.parse(sitePublicParDefaut).replace(
      path: '/${langue.name}/verifier.html',
      queryParameters: code == null ? null : <String, String>{'c': code},
    );

/// L'adresse ecrite sur la carte, sans `https://`.
String adresseVerification(LangueCarte langue) {
  final Uri lien = lienVerification(langue);
  return '${lien.host}${lien.path}';
}

/// La mention legale ; le numero de la societe ne se separe jamais du mot qui
/// l'annonce.
String mentionCarte(Traductions t) =>
    t.fichePartage.feuille.mention.replaceAll(RegExp(r' (?=\d)'), '\u00A0');
