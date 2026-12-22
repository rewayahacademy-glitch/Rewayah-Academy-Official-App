// Un contrat imprime : les deux parties, les nombres, les deux signatures, et
// jamais un mot de l'un sur l'autre. Les papiers pour les demarches : une ligne
// n'est jamais perdue d'une page a l'autre.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/documents_attestes/briques_attestes.dart';
import 'package:rewayah_academy/features/documents_attestes/contrat_papier.dart';
import 'package:rewayah_academy/features/documents_attestes/demarches_papier.dart';
import 'package:rewayah_academy/features/documents_attestes/dessin_attestes.dart';
import 'package:rewayah_academy/features/documents_attestes/mise_en_pages.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_papier.dart';

import '../../capture/carte_membre_capture_test.dart'
    show chargerMots, textesDe;
import '../../capture/outil_capture.dart';
import '../../support/documents_attestes.dart';

PapierAtteste _papier(Map<String, Object?> json) {
  final DocumentAtteste d = DocumentAtteste.depuis(json)!;
  return PapierAtteste(d, textesDe(d.langue));
}

Future<void> _poser(WidgetTester tester, PapierAtteste p, int i) async {
  tester.view.physicalSize = PapierAtteste.format.taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(),
      home: Material(child: p.page(i)),
    ),
  );
  await tester.pump();
  expect(tester.takeException(), isNull, reason: 'page ${i + 1}');
}

/// Tout ce qui se lit sous [parent].
String _lu(WidgetTester tester, Finder parent) => <String>[
  for (final Element e
      in find
          .descendant(of: parent, matching: find.byType(RichText))
          .evaluate())
    (e.widget as RichText).text.toPlainText(),
].join('\n').replaceAll(RegExp('[\u2066-\u2069]'), '');

String _texte(int n) => List<String>.generate(
  n,
  (int i) => '${i + 1}. Un article\n${'Une phrase du contrat. ' * 12}',
).join('\n\n');

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
    await chargerMots();
  });

  testWidgets('le contrat nomme les deux parties, ecrit la paie et porte les '
      'deux signatures datees', (WidgetTester tester) async {
    final PapierAtteste p = _papier(
      contratJson(
        texte: _texte(20),
        parties: <String, Object?>{
          'pays': 'EG',
          'naissance': '1994-03-12',
          'nationalite': 'SN',
          'adresse': '14 rue des Exemples, Le Caire',
          'piece_fin': '4K72',
        },
      ),
    );
    expect(p.pages, greaterThan(1));
    await _poser(tester, p, 0);
    final String tete = _lu(tester, find.byType(TeteContrat));
    for (final String x in <String>[
      'Rewayah Academy Ltd',
      'Représentée par Yunus Exemple, fondateur et directeur',
      'Idris Modèle',
      'Matricule RA-26-1203',
      'Pays de résidence\u00A0: Égypte',
      'Date de naissance\u00A0: 12 mars 1994',
      'Nationalité\u00A0: Sénégal',
      'Passeport, derniers caractères\u00A0: 4K72',
      '45\u00A0%',
      '1,90\u00A0\$',
      '47\u00A0%',
      '1,57\u00A0\$',
      'au plus tard le 5 du mois suivant',
    ]) {
      expect(tete, contains(x));
    }
    // Le texte commence sous le tableau, jamais dessus.
    expect(
      tester.getRect(find.byType(TexteDePage)).top,
      greaterThanOrEqualTo(tester.getRect(find.byType(TeteContrat)).bottom),
    );
    expect(find.byType(DeuxSignatures), findsNothing);

    await _poser(tester, p, p.pages - 1);
    expect(find.byType(TeteContrat), findsNothing);
    final String academie = _lu(tester, find.byKey(DeuxSignatures.cleAcademie));
    expect(academie, contains('Yunus Exemple'));
    expect(academie, contains('20 décembre 2026 à 16:40'));
    final String personne = _lu(tester, find.byKey(DeuxSignatures.clePersonne));
    expect(personne, contains('Idris Modèle'));
    expect(personne, contains('22 décembre 2026 à 08:05'));
    expect(find.byType(BilletQr), findsOneWidget);
    expect(
      tester.getRect(find.byType(TexteDePage)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(DeuxSignatures)).top),
    );
    expect(
      tester.getRect(find.byType(DeuxSignatures)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(LigneMicro)).top),
    );
  });

  testWidgets('la famille lit ses eleves et ses prix ; une annexe sans nombre '
      'n a pas de tableau', (WidgetTester tester) async {
    await _poser(tester, _papier(contratJson(famille: true, langue: 'en')), 0);
    final String tete = _lu(tester, find.byType(TeteContrat));
    expect(tete, contains('The family'));
    expect(tete, contains('Mariam (RA-26-4817) · Sulayman (RA-26-4818)'));
    expect(tete, contains(r'$55'));
    expect(tete, isNot(contains(r'$1.90')));

    await _poser(tester, _papier(contratJson(piece: 'conduite')), 0);
    expect(find.byType(TeteContrat), findsNothing);
    expect(find.byType(DeuxSignatures), findsOneWidget);
  });

  testWidgets('un nom et une adresse tres longs ne recouvrent rien', (
    WidgetTester tester,
  ) async {
    for (final String langue in <String>['fr', 'ar']) {
      final PapierAtteste p = _papier(
        contratJson(
          langue: langue,
          nom:
              'Mouhamadou Moustapha Abdoulaye Alpha Oumar Diallo-Barry de la '
              'Fontaine-Saint-Martin',
          texte: _texte(14),
          parties: <String, Object?>{
            'pays': 'GB',
            'adresse': 'Appartement 12, ${'longue rue des Exemples ' * 7}',
            'nationalite': 'CD',
          },
        ),
      );
      for (int i = 0; i < p.pages; i++) {
        await _poser(tester, p, i);
      }
    }
  });

  testWidgets('chaque papier de demarche dit son nom et tient dans sa page', (
    WidgetTester tester,
  ) async {
    for (final String l in <String>['fr', 'en', 'ar']) {
      for (final Map<String, Object?> json in <Map<String, Object?>>[
        collaborationJson(langue: l),
        activiteJson(langue: l),
        versementsJson(langue: l),
      ]) {
        final PapierAtteste p = _papier(json);
        expect(p.pages, 1);
        await _poser(tester, p, 0);
        expect(find.text(p.titre), findsWidgets);
        expect(
          tester.getRect(find.byType(SceauPorte).last).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(LigneMicro)).top),
        );
      }
    }
  });

  testWidgets('un long releve garde toutes ses lignes, et le total a la fin', (
    WidgetTester tester,
  ) async {
    for (final int n in <int>[9, 10, 11, 12, 20, 21, 22, 24, 40, 75]) {
      final PapierAtteste p = _papier(versementsJson(n: n));
      final RelevePages r = p.releve!;
      expect(r.coupes.first.$1, 0);
      expect(r.coupes.last.$2, n);
      for (int i = 1; i < r.coupes.length; i++) {
        expect(r.coupes[i].$1, r.coupes[i - 1].$2);
      }
      expect(r.coupes.every(((int, int) c) => c.$2 > c.$1), isTrue);
      for (int i = 0; i < p.pages; i++) {
        await _poser(tester, p, i);
        final bool derniere = i == p.pages - 1;
        expect(
          find.byType(SigneeDirection),
          derniere ? findsOneWidget : findsNothing,
        );
        expect(find.byType(BilletQr), derniere ? findsOneWidget : findsNothing);
        expect(
          tester.getRect(find.byType(TableauPapier)).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(LigneMicro)).top),
        );
      }
    }
  });

  test(
    'les sommes, les parts et les heures s ecrivent comme dans le texte',
    () {
      expect(sommePapier(190, 'USD', LangueCarte.fr), '1,90\u00A0\$');
      expect(sommePapier(190, 'USD', LangueCarte.en), r'$1.90');
      expect(sommePapier(5500, 'USD', LangueCarte.ar), '55\u00A0\$');
      expect(
        sommePapier(123456, 'USD', LangueCarte.fr),
        '1\u00A0234,56\u00A0\$',
      );
      expect(sommePapier(123456, 'USD', LangueCarte.en), r'$1,234.56');
      expect(partPapier(450, LangueCarte.fr), '45\u00A0%');
      expect(partPapier(475, LangueCarte.fr), '47,5\u00A0%');
      expect(partPapier(475, LangueCarte.en), '47.5%');
      expect(heuresPapier(3725), '62:05');
    },
  );
}
