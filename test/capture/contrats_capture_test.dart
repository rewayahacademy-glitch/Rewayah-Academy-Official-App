// Captures de « Mon contrat » et de la page de la direction, avec les vrais
// textes et les nombres du jour (les versions lisibles). Noms d'exemple. Sautees
// sans CAPTURE_DIR.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/contrats/contrats.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/profil/service_acceptations.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/contrats/contrat_page.dart';
import 'package:rewayah_academy/features/contrats/contrat_signe.dart';
import 'package:rewayah_academy/features/contrats/contrats_direction_page.dart';
import 'package:rewayah_academy/features/contrats/identite_papiers.dart';
import 'package:rewayah_academy/features/documents_attestes/section_attestes.dart';

import '../support/contrats.dart';
import '../support/documents_attestes.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

/// Le texte et les points d'une version lisible, sans la mise en forme.
({String texte, List<Object?> points}) _document(String fichier) {
  final String md = File('docs/current/CONTRATS-1222/$fichier.md')
      .readAsStringSync()
      .replaceAll(RegExp(r'</?div[^>]*>'), '')
      .trim();
  final List<String> parties = md.split(RegExp(r'^## .*$', multiLine: true));
  return (
    points: <Object?>[
      for (final RegExpMatch m in RegExp(
        r'^- \*\*(.+?)\*\* : (.+)$',
        multiLine: true,
      ).allMatches(parties.length > 2 ? parties[1] : ''))
        <String, Object?>{'titre': m[1], 'texte': m[2]},
    ],
    texte: parties.last
        .trim()
        .replaceAll(RegExp(r'\n\n(?!### )'), '\n')
        .replaceAll('### ', ''),
  );
}

Map<String, Object?> _lire(LangueCarte l, {bool famille = false}) {
  final ({String texte, List<Object?> points}) d = _document(
    '${famille ? 'CONTRAT-FAMILLE' : 'CONTRAT-ENSEIGNANT'}-${l.name}',
  );
  return contratALireJson(
    langue: l.name,
    famille: famille,
    points: d.points,
    texte: d.texte,
  );
}

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await stabiliser(tester);
  }
}

void main() {
  group('Capture : contrats', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    Future<void> monter(
      WidgetTester tester,
      Widget page,
      Size taille, {
      FauxPortContrats? port,
      AppLocale langue = AppLocale.fr,
    }) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      await tester.pumpWidget(const SizedBox.shrink());
      fixerVueCapture(tester, taille, taille.width < 600 ? 2 : 1);
      await tester.pumpWidget(
        hoteCapture(
          page,
          surcharges: <Override>[
            serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
            portContratsProvider.overrideWithValue(port),
            portContratsDirectionProvider.overrideWithValue(
              FauxPortContratsDirection(contratsDirectionJson(familles: 5))
                ..apercuJson = _lire,
            ),
            portDocumentsAttestesProvider.overrideWithValue(
              FauxPortAttestes(const DocumentsPersonne()),
            ),
            papiersDessinesProvider.overrideWithValue(
              PapierDemarche.values.toSet(),
            ),
            acceptationsProvider.overrideWith((_) async => <Acceptation>[]),
          ],
        ),
      );
      await _attendre(tester);
    }

    Future<void> toucher(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await stabiliser(tester);
      await tester.tap(f);
      await _attendre(tester);
    }

    testWidgets('a lire et a signer', (WidgetTester tester) async {
      for (final (String nom, Size taille, AppLocale langue, bool famille)
          in <(String, Size, AppLocale, bool)>[
            (
              '01-enseignant-telephone',
              const Size(390, 2700),
              AppLocale.fr,
              false,
            ),
            (
              '02-enseignant-telephone-ar',
              const Size(390, 2700),
              AppLocale.ar,
              false,
            ),
            ('03-enseignant-1280', const Size(1280, 1100), AppLocale.fr, false),
            ('04-famille-telephone', const Size(390, 2900), AppLocale.fr, true),
          ]) {
        await monter(
          tester,
          ContratPage(key: UniqueKey(), onRetour: () {}),
          taille,
          langue: langue,
          port: FauxPortContrats(
            lu: (LangueCarte l) => _lire(l, famille: famille),
          ),
        );
        await capturer(tester, nom);
      }
    });

    testWidgets('le texte entier, et ce qui manque', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        ContratPage(onRetour: () {}),
        const Size(390, 844),
        port: FauxPortContrats(lu: _lire),
      );
      await toucher(
        tester,
        find.byKey(ClesContrat.piece(PieceContrat.contrat)),
      );
      await capturer(tester, '05-texte-entier-telephone');
      await tester.binding.handlePopRoute();
      await _attendre(tester);
      await toucher(tester, find.byKey(ClesContrat.signer));
      await capturer(tester, '06-ce-qui-manque');
    });

    testWidgets('signe, puis imprimer', (WidgetTester tester) async {
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte _) => <String, Object?>{
          'sorte': 'teacher_service_contract',
          'a_signer': false,
          'signature': contratSigneJson(),
        },
        documents: ContratsPersonne.depuis(<String, Object?>{
          'contrats': <Object?>[contratSigneJson()],
          'papiers': const <String, Object?>{
            'nom': 'Idris Modele',
            'attestation': true,
            'activite_depuis': '2026-10-01',
            'versements_depuis': '2026-11-01',
          },
        }),
      );
      await monter(
        tester,
        ContratPage(onRetour: () {}),
        const Size(390, 1100),
        port: port,
      );
      await capturer(tester, '07-signe-telephone');
      await monter(
        tester,
        ContratPage(onRetour: () {}),
        const Size(1280, 800),
        port: port,
      );
      await capturer(tester, '07b-signe-1280');
      await monter(
        tester,
        ContratPage(onRetour: () {}),
        const Size(390, 1100),
        port: port,
      );
      await toucher(tester, find.byKey(ClesContratSigne.exemplaire));
      await capturer(tester, '08-exemplaire');
      await monter(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SectionDocumentsAttestes(
              key: UniqueKey(),
              personneId: 'p',
              demandee: null,
            ),
          ),
        ),
        const Size(390, 1250),
        port: port,
      );
      await capturer(tester, '09-mes-documents');
      await toucher(
        tester,
        find.byKey(ClesAttestes.papier(PapierDemarche.activite)),
      );
      await capturer(tester, '10-releve-periode');
    });

    testWidgets('les informations pour les papiers', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => ouvrirIdentitePapiers(context),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
        const Size(390, 1000),
        port: FauxPortContrats(
          donnees: IdentitePapiers(
            nom: 'Idris Modele',
            pays: 'GN',
            naissance: DateTime(1991, 4, 12),
          ),
        ),
      );
      await toucher(tester, find.text('ouvrir'));
      await capturer(tester, '11-informations-papiers');
    });

    testWidgets('la direction', (WidgetTester tester) async {
      for (final (String nom, Size taille) in <(String, Size)>[
        ('12-direction-1280', const Size(1280, 1300)),
        ('13-direction-telephone', const Size(390, 2300)),
      ]) {
        await monter(tester, ContratsDirectionPage(key: UniqueKey()), taille);
        await capturer(tester, nom);
      }
      await monter(
        tester,
        ContratsDirectionPage(key: UniqueKey()),
        const Size(1280, 900),
      );
      await toucher(
        tester,
        find.byKey(
          ClesContratsDirection.signer(SorteContratComplet.enseignant),
        ),
      );
      await capturer(tester, '14-direction-signer');
      await monter(
        tester,
        ContratsDirectionPage(key: UniqueKey()),
        const Size(1280, 900),
      );
      await toucher(
        tester,
        find.byKey(
          ClesContratsDirection.piece(
            SorteContratComplet.enseignant,
            PieceContrat.contrat,
          ),
        ),
      );
      await capturer(tester, '15-direction-lire');
    });
  });
}
