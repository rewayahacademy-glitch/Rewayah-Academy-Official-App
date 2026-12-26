// La tache « nouvelle date » de l'enseignant, dans sa journee, sur port fictif.
//
// Ce que le test prouve :
// - rien sans port ni seance reportee ; une lecture en echec le dit ;
// - la carte dit la seance, la date proposee et l'echeance ; « Confirmer cette
// date » envoie la date proposee, attend le serveur (en cours), puis la carte
// dit la verite du geste (« Nouvelle date fixée par vous ») ;
// - un refus se dit en phrase, le bouton reste ; hors ligne, pas de bouton, une
// phrase ; sans date proposee, un seul geste, « Choisir la nouvelle date », qui
// ouvre la feuille avec le preavis ;
// - aucun bouton plein ; 320 px et texte a 200 %, 1440 px en arabe.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_planning/feuille_nouvelle_date.dart';
import 'package:rewayah_academy/features/journee/carte_nouvelle_date.dart';

import '../../support/garde_interface.dart' show verifierUnSeulBoutonPlein;

final DateTime _proposee = DateTime(2030, 1, 16, 18);
final DateTime _echeance = DateTime(2030, 1, 11, 18);

SeanceReportee _reportee({
  bool avecProposition = true,
  String id = 'r-1',
  DateTime? relanceLe,
}) => SeanceReportee(
  id: id,
  seanceId: 's-1',
  classe: 'Alif',
  debut: DateTime(2030, 1, 9, 18).toUtc(),
  fin: DateTime(2030, 1, 9, 19).toUtc(),
  fuseau: 'Europe/Paris',
  enseignant: '',
  proposee: avecProposition ? _proposee.toUtc() : null,
  echeance: _echeance.toUtc(),
  relanceLe: relanceLe?.toUtc(),
  preavisHeures: 24,
);

class _Port implements PortSeancesReportees {
  _Port({this.seances, this.refus, this.echec = false, this.attente});

  final List<SeanceReportee>? seances;
  final NouvelleDateRefusee? refus;
  final bool echec;
  final Completer<void>? attente;
  final List<DateTime> envois = <DateTime>[];

  @override
  Future<PageCurseur<SeanceReportee>> lister({String? curseur}) async =>
      const PageCurseur<SeanceReportee>.vide();

  @override
  Future<List<SeanceReportee>> mesReports() async {
    if (echec) throw StateError('lecture');
    return seances ?? <SeanceReportee>[_reportee()];
  }

  @override
  Future<List<ReportFamille>> reportsFamille() async => const <ReportFamille>[];

  @override
  Future<String> fixer({
    required String reportId,
    required DateTime debut,
  }) async {
    envois.add(debut);
    if (attente case final Completer<void> c) await c.future;
    if (refus case final NouvelleDateRefusee r) throw r;
    return 's-nouvelle';
  }
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester, {
  PortSeancesReportees? port,
  bool horsLigne = false,
  Size taille = const Size(390, 2000),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portSeancesReporteesProvider.overrideWithValue(port),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: Directionality(textDirection: sens, child: enfant!),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Consumer(
                  builder: (BuildContext _, WidgetRef ref, Widget? _) =>
                      blocNouvellesDates(ref) ??
                      const SizedBox(key: ValueKey<String>('rien')),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await _laisser(tester);
}

void main() {
  final h = t.h18.enseignant;

  testWidgets('sans port, rien', (WidgetTester tester) async {
    await _monter(tester);
    expect(find.byKey(const ValueKey<String>('rien')), findsOneWidget);
  });

  testWidgets('sans seance reportee, rien', (WidgetTester tester) async {
    await _monter(tester, port: _Port(seances: const <SeanceReportee>[]));
    expect(find.byKey(const ValueKey<String>('rien')), findsOneWidget);
  });

  testWidgets('une lecture en echec le dit, avec Reessayer', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: _Port(echec: true));
    expect(
      find.byKey(const ValueKey<String>('journee-nouvelle-date-erreur')),
      findsOneWidget,
    );
    expect(find.text(h.erreurLecture), findsOneWidget);
  });

  testWidgets('la carte dit la seance, la date proposee et l echeance', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: _Port());
    expect(find.text(h.titre), findsOneWidget);
    expect(
      find.text(
        t.snt.planning.feuilleSeance(
          classe: 'Alif',
          quand: quandSeanceReportee(_reportee().debut),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.text(h.proposee(quand: quandSeanceReportee(_proposee))),
      findsOneWidget,
    );
    expect(
      find.text(h.echeance(quand: quandSeanceReportee(_echeance))),
      findsOneWidget,
    );
    expect(find.text(h.confirmer), findsOneWidget);
    expect(find.text(h.autre), findsOneWidget);
    // Aucun bouton plein dans la journee pour cette tache (K-56).
    verifierUnSeulBoutonPlein(tester, maximum: 0);
  });

  testWidgets('echeance passee : la relance, et la date se confirme encore', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(
      seances: <SeanceReportee>[_reportee(relanceLe: _echeance)],
    );
    await _monter(tester, port: port);
    expect(find.text(h.relance), findsOneWidget);
    expect(
      find.text(h.proposee(quand: quandSeanceReportee(_proposee))),
      findsOneWidget,
    );
    expect(
      find.text(h.echeance(quand: quandSeanceReportee(_echeance))),
      findsNothing,
    );
    await tester.tap(find.text(h.confirmer));
    await _laisser(tester);
    expect(port.envois.single.isAtSameMomentAs(_proposee), isTrue);
  });

  testWidgets('plusieurs seances : la premiere, puis « Voir les 2 autres »', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _Port(
        seances: <SeanceReportee>[
          for (final String id in <String>['r1', 'r2', 'r3']) _reportee(id: id),
        ],
      ),
    );
    expect(find.byType(CarteNouvelleDate), findsOneWidget);
    await tester.tap(find.text(h.suite(n: 2)));
    await _laisser(tester);
    expect(find.byType(CarteNouvelleDate), findsNWidgets(3));
    await tester.tap(find.text(t.commun.texteLong.reduire));
    await _laisser(tester);
    expect(find.byType(CarteNouvelleDate), findsOneWidget);
  });

  testWidgets('confirmer : en cours, puis la verite du geste sur la carte', (
    WidgetTester tester,
  ) async {
    final Completer<void> attente = Completer<void>();
    final _Port port = _Port(attente: attente);
    await _monter(tester, port: port);
    await tester.tap(find.text(h.confirmer));
    await tester.pump();
    expect(port.envois, hasLength(1));
    expect(port.envois.single.isAtSameMomentAs(_proposee), isTrue);
    // Le serveur n'a pas repondu : la carte ne dit pas encore « fixée ».
    expect(
      find.byKey(const ValueKey<String>('journee-nouvelle-date-fixee')),
      findsNothing,
    );
    attente.complete();
    await _laisser(tester);
    expect(
      find.text(h.fixee(quand: quandSeanceReportee(_proposee))),
      findsOneWidget,
    );
    expect(find.text(h.confirmer), findsNothing);
  });

  testWidgets('un refus se dit en phrase, le bouton reste', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _Port(
        refus: const NouvelleDateRefusee(
          MotifNouvelleDateRefusee.tropProche,
          heures: 24,
        ),
      ),
    );
    await tester.tap(find.text(h.confirmer));
    await _laisser(tester);
    expect(find.text(h.refusTropProche(heures: 24)), findsOneWidget);
    expect(find.text(h.confirmer), findsOneWidget);
  });

  testWidgets('hors ligne : pas de bouton, une phrase', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: _Port(), horsLigne: true);
    expect(find.text(h.horsLigne), findsOneWidget);
    expect(find.text(h.confirmer), findsNothing);
  });

  testWidgets('sans date proposee : un seul geste, la feuille et son preavis', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _Port(seances: <SeanceReportee>[_reportee(avecProposition: false)]),
    );
    expect(find.text(h.sansProposition), findsOneWidget);
    expect(find.text(h.confirmer), findsNothing);
    await tester.tap(find.text(h.choisir));
    await _laisser(tester);
    expect(find.text(t.snt.planning.feuilleTitre), findsOneWidget);
    expect(find.text(h.preavis(heures: 24)), findsOneWidget);
    expect(find.text(h.feuilleContexte(minutes: '60')), findsOneWidget);
  });

  for (final (String nom, Size taille, double echelle, TextDirection sens)
      in <(String, Size, double, TextDirection)>[
        ('320 px, texte a 200 %', const Size(320, 3000), 2, TextDirection.ltr),
        (
          '1440 px, de droite a gauche',
          const Size(1440, 2000),
          1,
          TextDirection.rtl,
        ),
      ]) {
    testWidgets('lisible : $nom', (WidgetTester tester) async {
      await _monter(
        tester,
        port: _Port(),
        taille: taille,
        echelle: echelle,
        sens: sens,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(h.confirmer), findsOneWidget);
    });
  }
}
