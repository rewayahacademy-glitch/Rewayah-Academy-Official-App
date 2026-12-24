// Pilote, 24/12/2026 : sur les places de « Choisir un creneau », une famille a
// qui la direction a accorde un prix lit le sien, jamais le prix public seul.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/tarifs_publics.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/format_cours.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/vitrine_carte.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/harnais.dart';

const Montant _public = Montant(5500, 'USD');

PrixAccorde _accord({int classe = 500, bool offert = false}) =>
    PrixAccorde.depuisJson(<String, Object?>{
      'classe_mineur': classe,
      'individuel_mineur': classe,
      'devise': 'USD',
      'offert': offert,
      'dernier_mois': '2027-02-01',
    })!;

Future<String> _prixLu(
  WidgetTester tester,
  PrixAccorde? accorde, {
  double largeur = 390,
  double echelle = 1,
}) async {
  tester.view.physicalSize = Size(largeur, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      MediaQuery.withClampedTextScaling(
        minScaleFactor: echelle,
        maxScaleFactor: echelle,
        child: Scaffold(
          body: SingleChildScrollView(
            child: GrilleVitrine(
              cartes: <CarteVitrine>[
                CarteVitrine.depuisJson(const <String, dynamic>{
                  'carte': 'c1',
                  'etat': 'disponible',
                  'langue': 'francais',
                  'cote': 'garcons',
                  'creneaux': <Object?>[
                    <String, Object?>{
                      'jour': 2,
                      'heure': 19,
                      'minute': 0,
                      'duree': 60,
                    },
                  ],
                }),
              ],
              choisie: null,
              accorde: accorde,
              onChoisir: (_) {},
            ),
          ),
        ),
      ),
      surcharges: <Override>[
        prixPublicsProvider.overrideWith(
          (_) async => const PrixPublics(enfant: _public, adulte: _public),
        ),
        reglesAcademieProvider.overrideWith(
          (_) async => throw StateError('pas lu'),
        ),
        languesCoursProvider.overrideWith((_) async => const <LangueCours>[]),
      ],
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('carte-prix-c1')),
          matching: find.byType(Text),
        ),
      )
      .map((Text x) => x.data ?? '')
      .join('\n');
}

String _nu(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

void main() {
  setUpAll(chargerPolicesDuDepot);
  final String plein = formaterMontant(_public);

  testWidgets('sans accord : le prix public seul, comme avant', (
    WidgetTester tester,
  ) async {
    expect(
      _nu(await _prixLu(tester, null)),
      _nu(t.vitrine.prixMois(prix: plein)),
    );
  });

  testWidgets('prix special : le sien, jusqu a quand, puis le prix public', (
    WidgetTester tester,
  ) async {
    if (dossierCapture != null) masquerRubanDebug();
    final String lu = _nu(await _prixLu(tester, _accord()));
    if (dossierCapture != null) {
      tester.view.physicalSize = const Size(390, 700);
      await tester.pumpAndSettle();
      await capturerVue(tester, 'place-prix-de-la-famille');
    }
    expect(
      lu,
      startsWith(
        _nu(
          t.vitrine.prixMois(prix: formaterMontant(const Montant(500, 'USD'))),
        ),
      ),
    );
    expect(
      lu,
      endsWith(
        _nu(t.choixCours.prixAccordePuis(mois: 'février 2027', prix: plein)),
      ),
    );
  });

  testWidgets('acces offert ; a 320 en texte double, rien ne deborde', (
    WidgetTester tester,
  ) async {
    expect(
      _nu(
        await _prixLu(
          tester,
          _accord(classe: 0, offert: true),
          largeur: 320,
          echelle: 2,
        ),
      ),
      contains(
        _nu(t.choixCours.prixOffertPuis(mois: 'février 2027', prix: plein)),
      ),
    );
  });
}
