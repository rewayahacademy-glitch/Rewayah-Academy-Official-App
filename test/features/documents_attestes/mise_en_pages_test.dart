// Un document qui deborde passe sur plusieurs pages : aucun mot perdu, aucune
// zone recouverte, la signature jamais seule, le QR lisible.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/documents_attestes/dessin_attestes.dart';
import 'package:rewayah_academy/features/documents_attestes/mise_en_pages.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_papier.dart';

import '../../capture/carte_membre_capture_test.dart'
    show chargerMots, textesDe;
import '../../capture/outil_capture.dart';
import '../../support/documents_attestes.dart';

String _texte(int paragraphes, {bool arabe = false}) => List<String>.generate(
  paragraphes,
  (int i) => arabe
      ? 'البند ${i + 1}.\n${'هذه جملة من نص طويل يوقّعه المعلم قبل بدء العمل. ' * 9}'
      : 'Point ${i + 1}.\n${'Une phrase d\'un texte long, comme ceux que '
                'les enseignants signent. ' * 9}',
).join('\n\n');

String _mots(String t) => t.replaceAll(RegExp(r'\s+'), '');

String _rendu(PapierAtteste p) => <String>[
  for (final List<MorceauTexte> page in p.texte!.pages)
    for (final MorceauTexte m in page) '${m.titre ?? ''}${m.corps}',
].join();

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
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
    await chargerMots();
  });

  for (final (String langue, int n) in <(String, int)>[
    ('fr', 1),
    ('fr', 5),
    ('fr', 7),
    ('fr', 12),
    ('fr', 30),
    ('ar', 7),
    ('ar', 25),
  ]) {
    testWidgets('$langue, $n paragraphes : tout y est, rien ne se recouvre', (
      WidgetTester tester,
    ) async {
      final String texte = _texte(n, arabe: langue == 'ar');
      final DocumentAtteste d = DocumentAtteste.depuis(
        engagementJson(langue: langue, texte: texte),
      )!;
      final PapierAtteste p = PapierAtteste(d, textesDe(d.langue));
      expect(_mots(_rendu(p)), _mots(texte), reason: 'aucun mot perdu');
      if (n >= 12) expect(p.pages, greaterThan(1));
      if (n == 1) expect(p.pages, 1);
      for (int i = 0; i < p.pages; i++) {
        await _poser(tester, p, i);
        // Un debordement est une erreur de mise en page : le test la verrait.
        expect(tester.takeException(), isNull, reason: 'page ${i + 1}');
        final Rect corps = tester.getRect(find.byType(TexteDePage));
        final bool derniere = i == p.pages - 1;
        expect(corps.height, greaterThan(0));
        // La porte de l'en-tete sur la premiere page, celle de la signature sur
        // la derniere.
        expect(
          find.byType(SceauPorte),
          findsNWidgets((i == 0 ? 1 : 0) + (derniere ? 1 : 0)),
        );
        expect(find.byType(BilletQr), derniere ? findsOneWidget : findsNothing);
        final double bas = derniere
            ? tester.getRect(find.byType(SceauPorte).last).top
            : tester.getRect(find.byType(LigneMicro)).top;
        expect(corps.bottom, lessThanOrEqualTo(bas), reason: 'page ${i + 1}');
      }
    });
  }

  testWidgets('une page ne finit jamais au milieu d un mot', (
    WidgetTester tester,
  ) async {
    for (final bool arabe in <bool>[false, true]) {
      final String texte = arabe
          ? 'هذه جملة طويلة يوقّعها المعلم قبل بدء العمل. ' * 200
          : "Elle ne parle pas, n'enregistre rien et ne publie rien. " * 160;
      final DocumentAtteste d = DocumentAtteste.depuis(
        engagementJson(langue: arabe ? 'ar' : 'fr', texte: texte),
      )!;
      final PapierAtteste p = PapierAtteste(d, textesDe(d.langue));
      final Set<String> mots = texte.trim().split(' ').toSet();
      expect(p.pages, greaterThan(1));
      for (final List<MorceauTexte> page in p.texte!.pages) {
        expect(mots, contains(page.first.corps.split(' ').first));
        expect(mots, contains(page.last.corps.split(' ').last));
      }
    }
    expect(debutDeMot("pas, n'enregistre rien", 6), 5);
    expect(debutDeMot("pas, n'enregistre rien", 5), 5);
  });

  testWidgets('la fin d un alinea ne part jamais seule en haut d une page', (
    WidgetTester tester,
  ) async {
    // Des alineas de longueurs differentes : la coupe tombe un peu partout.
    for (final bool arabe in <bool>[false, true]) {
      for (int decalage = 0; decalage < 12; decalage++) {
        final String phrase = arabe
            ? 'هذه جملة من نص يوقّعه المعلم قبل بدء العمل. '
            : 'Une phrase que la famille lit avant de signer. ';
        final String texte = <String>[
          'Article 1.',
          'Mot ' * (decalage * 5 + 1),
          for (int i = 0; i < 40; i++) '${i + 1}. ${phrase * (3 + i % 3)}',
        ].join('\n');
        final DocumentAtteste d = DocumentAtteste.depuis(
          engagementJson(langue: arabe ? 'ar' : 'fr', texte: texte),
        )!;
        final PapierAtteste p = PapierAtteste(d, textesDe(d.langue));
        expect(p.pages, greaterThan(1));
        expect(_mots(_rendu(p)), _mots(texte), reason: 'aucun mot perdu');
        for (final List<MorceauTexte> page in p.texte!.pages.skip(1)) {
          final String tete = page.first.corps.split('\n').first;
          final bool debutAlinea = RegExp(r'^\d+\. ').hasMatch(tete);
          expect(
            debutAlinea || tete.length > 50,
            isTrue,
            reason: 'une ligne seule en haut de page : $tete',
          );
        }
      }
    }
  });

  testWidgets(
    'la fin du premier alinea d un article ne part pas seule non plus',
    (WidgetTester tester) async {
      // L'alinea coupe est le premier de son article : aucun autre ne le precede.
      for (final bool arabe in <bool>[false, true]) {
        for (int decalage = 0; decalage < 12; decalage++) {
          final String phrase = arabe
              ? 'هذه جملة من نص يوقّعه المعلم قبل بدء العمل. '
              : 'Une phrase que la famille lit avant de signer. ';
          final String texte = <String>[
            'Mot ' * (decalage * 7 + 1),
            for (int i = 0; i < 24; i++)
              '${i + 1}. Titre\n1) ${phrase * (5 + i % 4)}\n2) ${phrase * 4}',
          ].join('\n\n');
          final DocumentAtteste d = DocumentAtteste.depuis(
            engagementJson(langue: arabe ? 'ar' : 'fr', texte: texte),
          )!;
          final PapierAtteste p = PapierAtteste(d, textesDe(d.langue));
          expect(p.pages, greaterThan(1));
          expect(_mots(_rendu(p)), _mots(texte), reason: 'aucun mot perdu');
          for (final List<MorceauTexte> page in p.texte!.pages.skip(1)) {
            if (page.first.titre != null) continue;
            final String tete = page.first.corps.split('\n').first;
            expect(
              tete.length > 50 || RegExp(r'^\d+\) ').hasMatch(tete),
              isTrue,
              reason: 'une ligne seule en haut de page : $tete',
            );
          }
        }
      }
    },
  );

  testWidgets('un seul paragraphe plus long qu une page se coupe entre deux '
      'lignes', (WidgetTester tester) async {
    final String texte = 'Une phrase sans fin de paragraphe. ' * 260;
    final PapierAtteste p = PapierAtteste(
      DocumentAtteste.depuis(engagementJson(texte: texte))!,
      textesDe(DocumentAtteste.depuis(engagementJson())!.langue),
    );
    expect(p.pages, greaterThan(1));
    expect(_mots(_rendu(p)), _mots(texte));
  });

  testWidgets('certificat et recu : des noms tres longs et douze enfants '
      'tiennent sans recouvrir le billet', (WidgetTester tester) async {
    final Map<String, Object?> long = certificatJson();
    (long['imprime']! as Map<String, Object?>)
      ..['prenom'] = 'Mouhamadou Moustapha Abdoulaye Alpha Oumar'
      ..['nom'] = 'Diallo-Barry de la Fontaine-Saint-Martin'
      ..['classe'] =
          'Classe des débutants du samedi et du dimanche matin, groupe Al-Fajr '
          'numéro deux, enfants de six à neuf ans';
    for (final Map<String, Object?> json in <Map<String, Object?>>[
      long,
      recuJson(eleves: 12),
      recuJson(langue: 'ar', eleves: 12),
    ]) {
      final DocumentAtteste d = DocumentAtteste.depuis(json)!;
      final PapierAtteste p = PapierAtteste(d, textesDe(d.langue));
      expect(p.pages, 1);
      await _poser(tester, p, 0);
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(SceauPorte).last).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(LigneMicro)).top),
      );
    }
  });
}
