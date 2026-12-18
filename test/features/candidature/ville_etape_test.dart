// HORLOGE-ET-LIEU, partie B (Q5) : la ville du candidat remplace l'etape du
// fuseau. Le serveur enregistre la ville ; le questionnaire recoit le fuseau
// de la ville. Sans les fonctions du lieu, l'ancienne etape reste.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/choix_ville.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/candidature/fuseau_etape.dart';
import 'package:rewayah_academy/features/candidature/ville_etape.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

const Ville _conakry = Ville(
  id: 2422465,
  nom: 'Conakry',
  paysCode: 'GN',
  region: 'Conakry',
  fuseau: 'Africa/Conakry',
);
const Ville _kolkata = Ville(
  id: 1275004,
  nom: 'Kolkata',
  paysCode: 'IN',
  region: 'Bengale-Occidental',
  fuseau: 'Asia/Kolkata',
);

class _Port implements PortLieu {
  _Port({this.indisponible = false, this.accord, this.echec = false});

  final bool indisponible;

  /// H11-TER : le serveur n'a pas encore repondu tant que l'accord attend.
  final Completer<void>? accord;
  final bool echec;
  final List<int> enregistrees = <int>[];

  @override
  Future<List<Ville>> proposees(int decalageMinutes) async {
    if (indisponible) throw const LieuIndisponible();
    return <Ville>[_conakry, _kolkata];
  }

  @override
  Future<ResultatVille> enregistrer(int villeId) async {
    enregistrees.add(villeId);
    await accord?.future;
    if (echec) throw StateError('serveur indisponible');
    return const ResultatVille(disponibilitesARelire: false);
  }

  @override
  Future<List<Ville>> rechercher(String texte) async => const <Ville>[];

  @override
  Future<EtatLieu> aFournir() async =>
      const EtatLieu(requis: false, reportsRestants: 0, reportsMax: 0);

  @override
  Future<EtatLieu> reporter() => aFournir();

  @override
  Future<LieuChoisi?> monLieu() async => null;
}

Future<void> _monter(
  WidgetTester tester,
  PortLieu port,
  List<String> options,
  ValueChanged<String> onChange, {
  Size taille = const Size(390, 1600),
  TextDirection? direction,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = taille;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      direction: direction,
      depart: '/',
      surcharges: <Override>[
        portLieuProvider.overrideWithValue(port),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ],
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Scaffold(
            body: SingleChildScrollView(
              child: VilleEtape(
                options: options,
                choisi: null,
                onChange: onChange,
              ),
            ),
          ),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));

  testWidgets('la ville choisie est enregistree et son fuseau repond a la '
      'question', (tester) async {
    final _Port port = _Port();
    String? repondu;
    await _monter(tester, port, <String>[
      'Africa/Conakry',
      'Europe/Paris',
    ], (String f) => repondu = f);
    expect(find.byType(ChoixVille), findsOneWidget);
    expect(find.byType(FuseauEtape), findsNothing);
    await tester.tap(find.text('Conakry'));
    await tester.pumpAndSettle();
    expect(port.enregistrees, <int>[2422465]);
    expect(repondu, 'Africa/Conakry');
  });

  testWidgets('une ville dont le fuseau n est pas accepte ne part pas : on '
      'le dit, rien n est enregistre', (tester) async {
    final _Port port = _Port();
    String? repondu;
    await _monter(tester, port, <String>[
      'Africa/Conakry',
    ], (String f) => repondu = f);
    await tester.tap(find.text('Kolkata'));
    await tester.pumpAndSettle();
    expect(port.enregistrees, isEmpty);
    expect(repondu, isNull);
    expect(find.text(t.lieu.echec), findsOneWidget);
  });

  testWidgets('fonctions du lieu absentes du serveur : l ancienne etape du '
      'fuseau', (tester) async {
    await _monter(tester, _Port(indisponible: true), <String>[
      'Africa/Conakry',
      'Europe/Paris',
    ], (String _) {});
    expect(find.byType(FuseauEtape), findsOneWidget);
  });

  testWidgets('sans serveur : l ancienne etape du fuseau', (tester) async {
    await _monter(tester, const LieuAbsent(), <String>[
      'Africa/Conakry',
      'Europe/Paris',
    ], (String _) {});
    expect(find.byType(FuseauEtape), findsOneWidget);
  });

  // H11-TER (directeur, 18/12/2026, regle 9 : « tout bouton qui attend le
  // serveur montre son attente ») : l'enregistrement de la ville se voit, ne
  // part qu'une fois, et un refus laisse l'etape ouverte avec sa phrase.
  testWidgets('la ville attend le serveur : l attente se voit, un second '
      'choix ne part pas, puis la reponse l efface', (tester) async {
    final Completer<void> accord = Completer<void>();
    final _Port port = _Port(accord: accord);
    String? repondu;
    await _monter(tester, port, <String>[
      'Africa/Conakry',
      'Asia/Kolkata',
    ], (String f) => repondu = f);
    expect(find.byKey(VilleEtape.cleAttente), findsNothing);

    await tester.tap(find.text('Conakry'));
    await tester.pump();
    expect(find.byKey(VilleEtape.cleAttente), findsOneWidget);
    expect(find.text(t.lieu.enregistrement), findsOneWidget);
    await tester.tap(find.text('Kolkata'));
    await tester.pump();
    expect(port.enregistrees, <int>[2422465]);
    expect(repondu, isNull);

    accord.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(VilleEtape.cleAttente), findsNothing);
    expect(repondu, 'Africa/Conakry');
  });

  testWidgets('la ville refusee par le serveur : l attente s efface, la '
      'phrase vraie reste, rien n est repondu', (tester) async {
    final _Port port = _Port(echec: true);
    String? repondu;
    await _monter(tester, port, <String>[
      'Africa/Conakry',
    ], (String f) => repondu = f);
    await tester.tap(find.text('Conakry'));
    await tester.pumpAndSettle();
    expect(find.byKey(VilleEtape.cleAttente), findsNothing);
    expect(find.text(t.lieu.echec), findsOneWidget);
    expect(repondu, isNull);
  });

  // H11-TER (regle 9) : captures R3 de la ville qui s'enregistre. Vraies
  // polices. Sautees sans CAPTURE_DIR.
  group('H11-TER : captures de la ville', () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() async {
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    for (final (String nom, Size taille, AppLocale langue) cas
        in <(String, Size, AppLocale)>[
          ('390-fr', const Size(390, 844), AppLocale.fr),
          ('1440-fr', const Size(1440, 900), AppLocale.fr),
          ('1440-ar', const Size(1440, 900), AppLocale.ar),
        ]) {
      testWidgets('ville en attente, ${cas.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$3));
        final Completer<void> accord = Completer<void>();
        await _monter(
          tester,
          _Port(accord: accord),
          <String>['Africa/Conakry', 'Asia/Kolkata'],
          (String _) {},
          taille: cas.$2,
          direction: cas.$3 == AppLocale.ar ? TextDirection.rtl : null,
        );
        await capturerVue(tester, 'ville-${cas.$1}-1-repos');
        await tester.tap(find.text('Conakry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(VilleEtape.cleAttente), findsOneWidget);
        await capturerVue(tester, 'ville-${cas.$1}-2-attente');
        accord.complete();
        await tester.pumpAndSettle();
      });
    }
  }, skip: sautSansCapture);
}
