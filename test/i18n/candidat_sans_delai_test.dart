// CAN-1 (harmonisation du 17/12/2026, lot H4) : aucun delai chiffre promis au
// candidat enseignant (examen, entretien, reponse). Un candidat a cite « it's
// said that review take less than 48 hours » : la promesse ne vient pas de
// l'application, et ce test garde qu'elle n'y entre jamais, en fr, en, ar.
//
// Ne sont pas des promesses de reponse (et sont donc admis, par cle) : l'heure
// d'un rendez-vous deja fixe, une regle lue au serveur (la duree de reprise
// d'une candidature retiree), la duree d'une page a lire, une duree de saisie.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les prefixes de cles que le candidat lit.
const List<String> _lus = <String>[
  'recrutement.portail.',
  'recrutement.accueil.',
  'recrutement.entretien.',
  'recrutement.retrait.',
  'recrutement.sallesCandidat.',
  'recrutement.suivant.',
  'attente.',
  'inscription.candidat.',
  'connexion.candidat.',
];

/// Les cles admises : un rendez-vous fixe, une regle lue au serveur.
const List<String> _admises = <String>[
  // « Votre entretien commence dans 15 minutes » : l'heure d'un rendez-vous.
  'recrutement.entretien.commenceDans',
  'recrutement.entretien.notifications.quinze',
  'recrutement.entretien.jour.intro',
  // La duree de reprise d'un retrait est une regle du serveur, pas une
  // promesse de reponse (`delaiJours`, lu au serveur).
  'recrutement.accueil.retrait.reprise',
  'recrutement.accueil.retrait.fait',
  'recrutement.accueil.retrait.apres',
  'recrutement.accueil.reprise.delaiDepasse',
];

final RegExp _delai = RegExp(
  r'(\d+|[٠-٩]+)\s*(h\b|heures?|jours?|semaines?|minutes?|mois|hours?|days?|weeks?|months?|ساعة|ساعات|يوم|أيام|يومًا|يومين|أسبوع|أسابيع|دقيقة|دقائق|شهر|أشهر)'
  r'|\b(sous|dans les|within|under|less than|moins de|en moins de)\s+\d'
  r'|48|٤٨|72|٧٢'
  r'|\b(deux|trois|quelques) (jours|semaines)\b|\b(two|three|few) (days|weeks)\b'
  r'|يومين|ثلاثة أيام',
  caseSensitive: false,
);

Iterable<MapEntry<String, String>> _textes(Object? o, String chemin) sync* {
  if (o is Map<String, dynamic>) {
    for (final MapEntry<String, dynamic> e in o.entries) {
      yield* _textes(e.value, chemin.isEmpty ? e.key : '$chemin.${e.key}');
    }
  } else if (o is String) {
    yield MapEntry<String, String>(chemin, o);
  }
}

void main() {
  test('CAN-1 : le garde reconnait un delai chiffre', () {
    for (final String promesse in <String>[
      'Review takes less than 48 hours',
      "L'examen prend moins de 48 heures",
      'Réponse sous 3 jours',
      'We reply within two days',
      'نرد عليك خلال يومين',
      'خلال ٤٨ ساعة',
    ]) {
      expect(_delai.hasMatch(promesse), isTrue, reason: promesse);
    }
    expect(
      _delai.hasMatch("L'académie vous écrit dès qu'un moment est ouvert."),
      isFalse,
    );
  });

  for (final String langue in <String>['fr', 'en', 'ar']) {
    test(
      'CAN-1 : aucun delai chiffre dans les textes du candidat ($langue)',
      () {
        final Object? json = jsonDecode(
          File('assets/i18n/$langue.i18n.json').readAsStringSync(),
        );
        final List<String> fautes = <String>[];
        int lus = 0;
        for (final MapEntry<String, String> e in _textes(json, '')) {
          if (!_lus.any(e.key.startsWith)) continue;
          lus++;
          if (_admises.any(e.key.startsWith)) continue;
          if (_delai.hasMatch(e.value)) fautes.add('${e.key} = ${e.value}');
        }
        expect(lus, greaterThan(100), reason: 'les prefixes lus existent');
        expect(fautes, isEmpty, reason: fautes.join('\n'));
      },
    );
  }
}
