// L'emploi du temps imprime, dans les trois langues, avec le vrai compositeur
// de la semaine : aucun mot francais sur le papier arabe ni anglais, la ville
// des heures ecrite, le jour et la date de chaque jour. Donnees fictives.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/habillage_papier.dart';
import 'package:rewayah_academy/core/documents/rendu_hors_ecran.dart';
import 'package:rewayah_academy/core/documents/service_papier.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/exporter/dessin_semaine.dart';
import 'package:rewayah_academy/features/exporter/papiers_prets.dart';
import 'package:rewayah_academy/features/semaine/lignes_semaine.dart';
import 'package:rewayah_academy/features/semaine/modele_semaine.dart';

import '../../capture/outil_capture.dart';
import '../semaine/jeu_semaine.dart';

/// Les noms propres, qui restent tels quels dans toutes les langues.
const Set<String> _noms = <String>{
  'Mariam',
  'Adam',
  'Omar',
  'Hafsa',
  'Lina',
  'Yacine',
  'Rewayah',
  'Academy',
  'rewayahacademy',
  'com',
};

/// Des mots que seul un texte francais porte.
const Set<String> _francais = <String>{
  'chez',
  'heure',
  'avec',
  'cours',
  'de',
  'du',
  'au',
  'la',
  'le',
  'votre',
  'vous',
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
  'janvier',
  'semaine',
  'emploi',
  'temps',
  'absent',
  'prévenu',
  'séance',
  'reportée',
  'remplacement',
  'min',
  'à',
  'planification',
};

final DateTime _debut = DateTime.utc(2027, 1, 8, 17);

Semaine _famille() => composerSemaine(
  titre: t.semaine.titre,
  maintenant: maintenantSemaine,
  lignes: lignesFamille(
    <Seance>[
      seance('s1', 'g', _debut, eleveId: 'e', prenom: 'Mariam'),
      seance(
        's2',
        'g',
        _debut.add(const Duration(days: 1)),
        eleveId: 'e2',
        prenom: 'Adam',
        absent: true,
      ),
      seance(
        's3',
        'h',
        _debut.add(const Duration(days: 2)),
        eleveId: 'e',
        prenom: 'Mariam',
        enseignant: 'Hafsa',
        remplacee: true,
        statut: StatutSeance.planifiee,
      ),
    ],
    maintenant: maintenantSemaine,
    interlocuteurs: <String, InterlocuteursClasse>{
      'g': InterlocuteursClasse(
        maintenantServeur: maintenantSemaine,
        familles: const <FamillesDuFuseau>[],
        enseignant: const EnseignantInterlocuteur(
          prenom: 'Omar',
          remplacant: false,
          fuseauDeLaClasse: false,
          fuseau: mecque,
        ),
      ),
    },
  ),
);

Future<List<String>> _mots(WidgetTester tester, Widget page) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = formatPapier.taille;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(home: Material(child: page)),
    ),
  );
  await tester.pump();
  return <String>[
    for (final RichText r in tester.widgetList<RichText>(find.byType(RichText)))
      r.text.toPlainText(),
  ];
}

void main() {
  if (dossierCapture != null) setUpAll(chargerPolicesDuDepot);
  setUp(() => poserMonHorlogePourTest(horloge(paris)));
  tearDown(() async {
    poserMonHorlogePourTest(null);
    await LocaleSettings.setLocale(AppLocale.fr);
  });

  for (final AppLocale langue in AppLocale.values) {
    testWidgets('emploi du temps imprime ${langue.languageCode}', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      final List<Widget Function()> pages = pagesSemaine(
        _famille,
        titre: () => t.semaine.titre,
        service: ServicePapier.planification,
        date: maintenantSemaine,
      );
      final String texte = (await _mots(tester, pages.single())).join('\n');
      // La ville de toutes les heures, et celle de l'heure d'ailleurs.
      expect(
        texte,
        contains(switch (langue) {
          AppLocale.fr => 'Heure de Paris',
          AppLocale.en => 'Paris time',
          AppLocale.ar => 'بتوقيت',
        }),
      );
      expect(texte, contains(dansLaVille('Asia/Riyadh')));
      expect(texte, isNot(contains(t.tuteur.accueil.heureAppareil)));
      expect(texte, isNot(contains(t.semaine.aujourdhui(jour: ''))));
      // Chaque jour porte sa date.
      expect(texte, contains('8'));
      if (langue != AppLocale.fr) {
        final Iterable<String> latins = RegExp(r'[A-Za-zÀ-ÿ]+')
            .allMatches(texte)
            .map((RegExpMatch m) => m[0]!)
            .where((String m) => !_noms.contains(m));
        expect(
          latins.where((String m) => _francais.contains(m.toLowerCase())),
          isEmpty,
          reason: texte,
        );
        if (langue == AppLocale.ar) {
          expect(latins, isEmpty, reason: texte);
        }
      }
      if (dossierCapture != null) {
        await tester.runAsync(() async {
          final PagePeinte p = await peindrePageHorsEcran(
            pages.single(),
            taille: formatPapier.taille,
            echelle: formatPapier.echellePour(100),
            sens: TextDirection.ltr,
          );
          File('$dossierCapture/emploi-${langue.languageCode}.png')
              .writeAsBytesSync(await p.enPng());
          p.fermer();
        });
      }
    });
  }

  test('sans ville connue, aucun papier d heures', () {
    poserMonHorlogePourTest(null);
    expect(
      () => pagesSemaine(
        _famille,
        titre: () => t.semaine.titre,
        service: ServicePapier.planification,
        date: maintenantSemaine,
      ),
      throwsA(isA<PapierImpossible>()),
    );
  });
}
