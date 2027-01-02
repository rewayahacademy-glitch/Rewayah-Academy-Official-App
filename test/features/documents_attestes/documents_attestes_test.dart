// Les autres documents d'une personne : ce qui se propose, ce qui ne se propose
// pas, et ce que le serveur recoit.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/features/documents_attestes/section_attestes.dart';
import 'package:rewayah_academy/features/exporter/exporter.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../support/carte_membre.dart' show FauxEnregistrement;
import '../../support/documents_attestes.dart';
import '../../support/harnais.dart';

final DocumentsPersonne _enseignant = DocumentsPersonne(
  engagements: <EngagementSigne>[
    EngagementSigne(
      sorte: 'teacher_conduct_code',
      version: '2026-10-19',
      signeLe: DateTime.utc(2026, 10, 21),
      langues: const <LangueCarte>[],
    ),
    EngagementSigne(
      sorte: 'teacher_nda',
      version: '2026-10-jur',
      signeLe: DateTime.utc(2026, 10, 20),
      langues: const <LangueCarte>[LangueCarte.fr, LangueCarte.ar],
    ),
  ],
);

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _monter(
  WidgetTester tester,
  FauxPortAttestes port, {
  FauxEnregistrement? fichiers,
  VoidCallback? fiche,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              // Le certificat se prend dans « Exporter », comme sur la page.
              Consumer(
                builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                    BoutonExporter.papiers(
                      papiers: const <PapierPret>[],
                      liens: lienDuCertificat(
                        context,
                        ref,
                        personneId: 'p',
                        demandee: 'p',
                      ),
                    ),
              ),
              SectionDocumentsAttestes(
                personneId: 'p',
                demandee: 'p',
                fiche: fiche,
              ),
            ],
          ),
        ),
      ),
      surcharges: <Override>[
        portDocumentsAttestesProvider.overrideWithValue(port),
        portEnregistrementFichierProvider.overrideWithValue(
          fichiers ?? FauxEnregistrement(),
        ),
      ],
    ),
  );
  await _attendre(tester);
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
  });

  test('la reponse du serveur se lit ; une langue inconnue est ignoree', () {
    final DocumentsPersonne d = DocumentsPersonne.depuis(
      const <String, Object?>{
        'engagements': <Object?>[
          <String, Object?>{
            'sorte': 'teacher_nda',
            'version': 'v',
            'signe_le': '2026-10-20T08:00:00Z',
            'langues': <Object?>['ar', 'fr', 'xx'],
          },
          <String, Object?>{'sorte': 'incomplet'},
        ],
        'certificat': <String, Object?>{'classe': null},
      },
    );
    expect(d.engagements.single.langues, <LangueCarte>[
      LangueCarte.fr,
      LangueCarte.ar,
    ]);
    expect(d.certificat, isTrue);
    expect(d.classe, isNull);
    expect(DocumentsPersonne.depuis(null).estVide, isTrue);
    expect(
      DocumentAtteste.depuis(certificatJson())!.codeLisible,
      '7K2M-9QXR-4TBD',
    );
    expect(DocumentAtteste.depuis(<String, Object?>{'code': 'x'}), isNull);
  });

  testWidgets('la fiche de l eleve est une ligne des documents, meme seule', (
    WidgetTester tester,
  ) async {
    int ouvertures = 0;
    await _monter(
      tester,
      FauxPortAttestes(const DocumentsPersonne()),
      fiche: () => ouvertures++,
    );
    expect(find.text(t.fichePartage.ligne), findsOneWidget);
    await tester.tap(find.byKey(ClesAttestes.fiche));
    expect(ouvertures, 1);
  });

  testWidgets('rien a imprimer : rien ne s affiche', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxPortAttestes(const DocumentsPersonne()));
    expect(find.text(t.documentsAttestes.section), findsNothing);
  });

  testWidgets('un engagement se telecharge ; celui dont le texte n est pas '
      'garde le dit et ne s ouvre pas', (WidgetTester tester) async {
    final FauxPortAttestes port = FauxPortAttestes(_enseignant);
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(tester, port, fichiers: fichiers);
    await tester.tap(
      find.byKey(ClesAttestes.engagement('teacher_conduct_code', '2026-10-19')),
      warnIfMissed: false,
    );
    await _attendre(tester);
    expect(find.byKey(ClesAttestes.pdf), findsNothing);

    await tester.tap(
      find.byKey(ClesAttestes.engagement('teacher_nda', '2026-10-jur')),
    );
    await _attendre(tester);
    // Hors navigateur, pas d'imprimante.
    expect(find.byKey(ClesAttestes.imprimer), findsNothing);
    await tester.tap(find.byKey(ClesAttestes.pdf));
    await _attendre(tester);
    expect(port.demandes, <(String, LangueCarte)>[
      ('teacher_nda', LangueCarte.fr),
    ]);
    expect(fichiers.fichiers.single.type, 'application/pdf');
    expect(
      fichiers.fichiers.single.nom,
      'rewayah-RA-26-1203-3F8P-XW2N-Q6HT.pdf',
    );
  });

  testWidgets('sans classe, le certificat dit quoi faire et ne se cree pas', (
    WidgetTester tester,
  ) async {
    final FauxPortAttestes port = FauxPortAttestes(
      const DocumentsPersonne(certificat: true),
    );
    await _monter(tester, port);
    expect(
      find.text(t.documentsAttestes.certificat.sansClasse),
      findsOneWidget,
    );
    await tester.tap(find.byKey(ClesAttestes.certificat), warnIfMissed: false);
    await _attendre(tester);
    // Et « Exporter » ne le propose pas.
    await tester.tap(find.byKey(BoutonExporter.cle));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('exporter-lien-certificat')),
      findsNothing,
    );
    expect(find.byKey(ClesAttestes.pdf), findsNothing);
  });

  testWidgets('le serveur refuse : rien ne sort', (WidgetTester tester) async {
    final FauxPortAttestes port = FauxPortAttestes(
      const DocumentsPersonne(certificat: true, classe: 'Al-Fajr'),
    )..refus = const CarteRefusee(RefusCarte.acces);
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(tester, port, fichiers: fichiers);
    await tester.tap(find.byKey(BoutonExporter.cle));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('exporter-lien-certificat')),
    );
    await _attendre(tester);
    await tester.tap(find.byKey(ClesAttestes.pdf));
    await _attendre(tester);
    expect(fichiers.fichiers, isEmpty);
    expect(find.byKey(ClesAttestes.pdf), findsOneWidget);
  });
}
