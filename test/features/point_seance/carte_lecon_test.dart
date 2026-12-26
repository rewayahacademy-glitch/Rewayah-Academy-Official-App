// « Ma lecon » (directeur, 25/12/2026, maquette validee) : l'eleve et sa famille
// ouvrent la lecon deja coloriee, sur leur accueil ; l'absent la rattrape.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show pageDuVersetProvider;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/point_seance/lecon_du_jour.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/point_seance/carte_lecon.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../fixtures/tuteur/faux_seances_famille.dart';
import '../../fixtures/tuteur/foyers.dart';
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart';

Map<String, Object?> _verset(int debut, int fin, {bool revision = false}) =>
    <String, Object?>{
      'support': supportCoran,
      'debut': <String, Object?>{'ou': '2', 'rang': debut},
      'fin': <String, Object?>{'ou': '2', 'rang': fin},
      if (revision) 'revision': true,
    };

/// La lecon que le serveur rend.
Map<String, Object?> leconBrute({
  String? reponse = 'a_suivi',
  List<String> remarques = const <String>[],
  bool aRattraper = false,
  DateTime? reviseeLe,
  List<Map<String, Object?>>? passages,
  String seance = 's1',
}) => <String, Object?>{
  'session_id': seance,
  'debut': '2026-12-24T18:00:00Z',
  'classe': 'An-Nour',
  'reponse': ?reponse,
  if (remarques.isNotEmpty) 'remarques': remarques,
  'a_rattraper': aRattraper,
  'passages': passages ?? <Object?>[_verset(17, 22)],
  'revisee_le': ?reviseeLe?.toUtc().toIso8601String(),
};

/// Le serveur : une lecon par eleve, et ce qu'on lui a dit.
class FauxLecon implements PortLecon {
  FauxLecon(this.lecon);

  Map<String, Object?>? lecon;
  bool panne = false;
  Completer<void>? lenteur;
  final List<(String, String)> dites = <(String, String)>[];
  final List<(String, String)> annulees = <(String, String)>[];

  /// Ce que le serveur rend apres une annulation : la revision d'un autre jour.
  DateTime? avant;

  @override
  Future<LeconDuJour?> lire(String eleveId) async {
    if (panne) throw StateError('reseau');
    return LeconDuJour.depuis(lecon);
  }

  @override
  Future<LeconDuJour?> direRevisee(
    String seanceId,
    String eleveId, {
    bool revisee = true,
  }) async {
    (revisee ? dites : annulees).add((seanceId, eleveId));
    await lenteur?.future;
    if (panne) throw StateError('reseau');
    lecon = <String, Object?>{
      ...?lecon,
      'revisee_le': (revisee ? DateTime.now() : avant)
          ?.toUtc()
          .toIso8601String(),
    };
    return LeconDuJour.depuis(lecon);
  }
}

Future<void> _carte(
  WidgetTester tester,
  FauxLecon port, {
  String? prenom,
  bool tutoiement = false,
  Size taille = const Size(390, 1500),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Directionality(
        textDirection: sens,
        child: MediaQuery(
          data: MediaQueryData(
            size: taille,
            textScaler: TextScaler.linear(echelle),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: CarteLecon(
                eleveId: 'e1',
                prenom: prenom,
                tutoiement: tutoiement,
              ),
            ),
          ),
        ),
      ),
      surcharges: _serveur(port),
    ),
  );
  await stabiliser(tester);
}

List<Override> _serveur(FauxLecon port) => <Override>[
  portLeconProvider.overrideWithValue(port),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
  ...surchargesMadina15(page: 4),
  pageDuVersetProvider.overrideWith((Ref _, _) async => 4),
];

void main() {
  setUpAll(chargerPoliceMadina15);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('l eleve ouvre sa lecon coloriee, dit qu il a revise, et cela se '
      'voit tout de suite', (WidgetTester tester) async {
    final FauxLecon port = FauxLecon(leconBrute())..lenteur = Completer<void>();
    await _carte(tester, port, tutoiement: true);
    expect(find.text(t.lecon.titre), findsOneWidget);
    expect(find.text('Versets 17 à 22'), findsOneWidget);
    expect(find.text('${t.lecon.suiviTu} ${t.lecon.relire}'), findsOneWidget);
    expect(find.byType(PassageCoran), findsNothing);
    await tester.tap(find.byKey(CarteLecon.cleOuvrir));
    await stabiliser(tester);
    // On lit, on ne marque pas.
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).onPassage,
      isNull,
    );
    await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
    await tester.tap(find.byKey(CarteLecon.cleRevise));
    await tester.pump();
    expect(find.text(t.lecon.reviseAujourdhui), findsOneWidget);
    expect(find.byKey(CarteLecon.cleRevise), findsNothing);
    port.lenteur!.complete();
    await stabiliser(tester);
    expect(port.dites, <(String, String)>[('s1', 'e1')]);
    expect(find.text(t.lecon.reviseAujourdhui), findsOneWidget);
    await tester.ensureVisible(find.byKey(CarteLecon.cleFermer));
    await tester.tap(find.byKey(CarteLecon.cleFermer));
    await stabiliser(tester);
    expect(find.byKey(CarteLecon.cleFermee), findsOneWidget);
    expect(find.text(t.lecon.reviseAujourdhui), findsOneWidget);
  });

  testWidgets('un toucher par erreur s annule, sur la carte fermee ou ouverte ; '
      'une revision d hier reste', (WidgetTester tester) async {
    final DateTime hier = DateTime.now().subtract(const Duration(days: 1));
    final FauxLecon port = FauxLecon(leconBrute(reviseeLe: hier))
      ..avant = hier
      ..lenteur = Completer<void>();
    final String deHier = t.lecon.reviseLe(
      numero: '${hier.day}',
      mois: t.commun.dates.mois[hier.month - 1],
    );
    await _carte(tester, port);
    // La revision d'un autre jour ne s'annule pas.
    expect(find.text(deHier), findsOneWidget);
    expect(find.byKey(CarteLecon.cleAnnuler), findsNothing);
    await tester.tap(find.byKey(CarteLecon.cleOuvrir));
    await stabiliser(tester);
    await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
    await tester.tap(find.byKey(CarteLecon.cleRevise));
    await tester.pump();
    // Annule avant meme la reponse du serveur : les deux partent dans l'ordre.
    await tester.tap(find.byKey(CarteLecon.cleAnnuler));
    await tester.pump();
    expect(find.byKey(CarteLecon.cleRevise), findsOneWidget);
    expect(find.text(t.lecon.reviseAujourdhui), findsNothing);
    expect(port.annulees, isEmpty);
    port.lenteur!.complete();
    await stabiliser(tester);
    expect(port.dites, hasLength(1));
    expect(port.annulees, <(String, String)>[('s1', 'e1')]);
    expect(find.text(deHier), findsOneWidget);

    await tester.tap(find.byKey(CarteLecon.cleRevise));
    await stabiliser(tester);
    await tester.ensureVisible(find.byKey(CarteLecon.cleFermer));
    await tester.tap(find.byKey(CarteLecon.cleFermer));
    await stabiliser(tester);
    await tester.tap(find.byKey(CarteLecon.cleAnnuler));
    await stabiliser(tester);
    expect(port.annulees, hasLength(2));
    expect(find.byKey(CarteLecon.cleFermee), findsOneWidget);
    expect(find.text(deHier), findsOneWidget);
  });

  testWidgets(
    '« Annuler » sur la carte : l avis du haut ne dit plus « revise »',
    (WidgetTester tester) async {
      await _carte(tester, FauxLecon(leconBrute()));
      await tester.tap(find.byKey(CarteLecon.cleOuvrir));
      await stabiliser(tester);
      await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
      await tester.tap(find.byKey(CarteLecon.cleRevise));
      await stabiliser(tester);
      String? avis() =>
          ProviderScope.containerOf(tester.element(find.byType(CarteLecon)))
              .read(avisEphemereProvider);
      expect(avis(), t.lecon.reviseAujourdhui);
      await tester.tap(find.byKey(CarteLecon.cleAnnuler));
      await tester.pump();
      expect(avis(), isNull);
    },
  );

  testWidgets('l avis du haut propose « Annuler », et vaut encore quand la '
      'carte n est plus la', (WidgetTester tester) async {
    for (final bool partie in <bool>[false, true]) {
      final FauxLecon port = FauxLecon(
        leconBrute(reponse: null, aRattraper: true),
      );
      final ValueNotifier<bool> la = ValueNotifier<bool>(true);
      addTearDown(la.dispose);
      tester.view.physicalSize = const Size(390, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: Column(
              children: <Widget>[
                const BandeauAvisEphemere(),
                Expanded(
                  child: SingleChildScrollView(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: la,
                      builder: (BuildContext _, bool montre, Widget? _) =>
                          montre
                          ? const CarteLecon(eleveId: 'e1')
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          surcharges: _serveur(port),
        ),
      );
      await stabiliser(tester);
      await tester.tap(find.byKey(CarteLecon.cleOuvrir));
      await stabiliser(tester);
      await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
      await tester.tap(find.byKey(CarteLecon.cleRevise));
      await stabiliser(tester);
      expect(find.byKey(BandeauAvisEphemere.cleAnnuler), findsOneWidget);
      if (partie) {
        la.value = false;
        await tester.pump();
      }
      await tester.tap(find.byKey(BandeauAvisEphemere.cleAnnuler));
      await stabiliser(tester);
      expect(port.annulees, <(String, String)>[('s1', 'e1')]);
      if (partie) {
        la.value = true;
        await stabiliser(tester);
      }
      expect(find.byKey(CarteLecon.cleFaite), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
    'dit rattrape, puis un autre enfant avant la reponse : la mention '
    'est la au retour',
    (WidgetTester tester) async {
      final FauxLecon port = FauxLecon(
        leconBrute(reponse: null, aRattraper: true),
      )..lenteur = Completer<void>();
      final ValueNotifier<String> qui = ValueNotifier<String>('e1');
      addTearDown(qui.dispose);
      tester.view.physicalSize = const Size(390, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: SingleChildScrollView(
              child: ValueListenableBuilder<String>(
                valueListenable: qui,
                builder: (BuildContext _, String id, Widget? _) => CarteLecon(
                  key: ValueKey<String>(id),
                  eleveId: id,
                  prenom: 'Ilyes',
                ),
              ),
            ),
          ),
          surcharges: _serveur(port),
        ),
      );
      await stabiliser(tester);
      await tester.tap(find.byKey(CarteLecon.cleOuvrir));
      await stabiliser(tester);
      await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
      await tester.tap(find.byKey(CarteLecon.cleRevise));
      await tester.pump();
      qui.value = 'e2';
      await stabiliser(tester);
      port.lenteur!.complete();
      await stabiliser(tester);
      qui.value = 'e1';
      await stabiliser(tester);
      expect(find.byKey(CarteLecon.cleFaite), findsOneWidget);
    },
  );

  testWidgets('une annulation qui ne passe pas : la revision reste dite, et '
      'l avis le dit', (WidgetTester tester) async {
    final FauxLecon port = FauxLecon(leconBrute(reviseeLe: DateTime.now()));
    await _carte(tester, port);
    port.panne = true;
    await tester.tap(find.byKey(CarteLecon.cleAnnuler));
    await stabiliser(tester);
    expect(find.text(t.lecon.reviseAujourdhui), findsOneWidget);
    expect(find.byKey(CarteLecon.cleAnnuler), findsOneWidget);
    expect(
      ProviderScope.containerOf(tester.element(find.byType(CarteLecon)))
          .read(avisEphemereProvider),
      t.lecon.pasNote,
    );
  });

  testWidgets('un livre d une autre edition : la lecon s ouvre et dit pourquoi '
      'sa page ne se montre pas', (WidgetTester tester) async {
    final String livre = LivreClasse.apprendre.ressourceId;
    await _carte(
      tester,
      FauxLecon(
        leconBrute(
          passages: <Map<String, Object?>>[
            <String, Object?>{
              'support': livre,
              'edition': editionDuJour(LivreClasse.apprendre)! + 1,
              'debut': <String, Object?>{'ou': '12', 'rang': 3},
              'fin': <String, Object?>{'ou': '12', 'rang': 6},
            },
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(CarteLecon.cleOuvrir));
    await stabiliser(tester);
    expect(find.textContaining('Ce livre a changé.'), findsOneWidget);
  });

  testWidgets('pas enregistre : le bouton revient et le dit', (
    WidgetTester tester,
  ) async {
    final FauxLecon port = FauxLecon(leconBrute());
    await _carte(tester, port);
    await tester.tap(find.byKey(CarteLecon.cleOuvrir));
    await stabiliser(tester);
    port.panne = true;
    await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
    await tester.tap(find.byKey(CarteLecon.cleRevise));
    await stabiliser(tester);
    expect(find.text(t.lecon.pasNote), findsOneWidget);
    expect(find.byKey(CarteLecon.cleRevise), findsOneWidget);
    expect(find.byKey(CarteLecon.cleFaite), findsNothing);
  });

  testWidgets('la famille lit la meme lecon, la remarque et la revision ; elle '
      'ne revise pas a sa place', (WidgetTester tester) async {
    final FauxLecon port = FauxLecon(
      leconBrute(
        reponse: 'a_renforcer',
        remarques: <String>['lecture', 'prononciation'],
        reviseeLe: DateTime.now(),
      ),
    );
    await _carte(tester, port, prenom: 'Ilyes');
    expect(find.text("La leçon d'Ilyes"), findsOneWidget);
    expect(
      find.text(
        '${t.lecon.renforcerQuoi(quoi: 'lecture, prononciation')} '
        '${t.lecon.relire}',
      ),
      findsOneWidget,
    );
    expect(
      find.text(t.lecon.reviseAujourdhuiDe(prenom: 'Ilyes')),
      findsOneWidget,
    );
    expect(find.byKey(CarteLecon.cleAnnuler), findsNothing);
    await tester.tap(find.byKey(CarteLecon.cleOuvrir));
    await stabiliser(tester);
    expect(find.byType(PassageCoran), findsOneWidget);
    expect(find.byKey(CarteLecon.cleRevise), findsNothing);
  });

  testWidgets('un cours manque : a rattraper ; l eleve ou sa famille le disent '
      'fait, une fois', (WidgetTester tester) async {
    for (final String? prenom in <String?>[null, 'Ilyes']) {
      final FauxLecon port = FauxLecon(
        leconBrute(reponse: null, aRattraper: true),
      );
      await _carte(tester, port, prenom: prenom);
      expect(find.text(t.lecon.rattraper), findsOneWidget);
      await tester.tap(find.byKey(CarteLecon.cleOuvrir));
      await stabiliser(tester);
      await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
      expect(
        find.text(
          prenom == null
              ? t.lecon.jaiRattrape
              : t.lecon.direRattrape(prenom: prenom),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(CarteLecon.cleRevise));
      await stabiliser(tester);
      expect(port.dites, hasLength(1));
      expect(find.byKey(CarteLecon.cleRevise), findsNothing);
      expect(find.byKey(CarteLecon.cleFaite), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('l enfant de 6 a 9 ans : sa lecon, sans appreciation ; revisee '
      'hier, il peut le redire', (WidgetTester tester) async {
    final DateTime hier = DateTime.now().subtract(const Duration(days: 1));
    final FauxLecon port = FauxLecon(
      leconBrute(reponse: null, reviseeLe: hier),
    );
    await _carte(tester, port, tutoiement: true);
    expect(find.text(t.lecon.relire), findsOneWidget);
    expect(
      find.text(
        t.lecon.reviseLe(
          numero: '${hier.day}',
          mois: t.commun.dates.mois[hier.month - 1],
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(CarteLecon.cleOuvrir));
    await stabiliser(tester);
    expect(find.byKey(CarteLecon.cleRevise), findsOneWidget);
  });

  testWidgets('une revision en plus s ouvre aussi ; un document se lit '
      'seulement', (WidgetTester tester) async {
    final FauxLecon port = FauxLecon(
      leconBrute(
        passages: <Map<String, Object?>>[
          _verset(17, 22),
          _verset(20, 21, revision: true),
          <String, Object?>{
            'support': '0a0a0a0a-0000-4000-8000-000000000001',
            'debut': <String, Object?>{'rang': 3},
            'fin': <String, Object?>{'rang': 4},
          },
        ],
      ),
    );
    await _carte(tester, port);
    expect(find.text('Pages 3 à 4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('lecon-ouvrir-1')));
    await stabiliser(tester);
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage.debut.rang,
      20,
    );
  });

  testWidgets('aucune lecon : rien ; illisible : la ligne le dit et relit', (
    WidgetTester tester,
  ) async {
    await _carte(tester, FauxLecon(null));
    expect(tester.getSize(find.byType(CarteLecon)).height, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    final FauxLecon port = FauxLecon(leconBrute())..panne = true;
    await _carte(tester, port);
    expect(find.text(t.lecon.illisible), findsOneWidget);
    port.panne = false;
    await tester.tap(find.byKey(const ValueKey<String>('lecon-illisible')));
    await stabiliser(tester);
    expect(find.byKey(CarteLecon.cleFermee), findsOneWidget);
  });

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    testWidgets('320 texte double, ${langue.name} : rien ne deborde', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      await _carte(
        tester,
        FauxLecon(
          leconBrute(
            passages: <Map<String, Object?>>[
              _verset(17, 22),
              _verset(20, 21, revision: true),
            ],
          ),
        ),
        prenom: 'Abderrahmane',
        taille: const Size(320, 2600),
        echelle: 2,
        sens: langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
      );
      await tester.tap(find.byKey(CarteLecon.cleOuvrir));
      await stabiliser(tester);
      expect(tester.takeException(), isNull);
    });
  }

  // CAPTURE_DIR=docs/current/captures/E2E/CAHIER-CARTES flutter test \
  //   test/features/point_seance/carte_lecon_test.dart
  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(320, 1500),
      Size(390, 1500),
      Size(1440, 1300),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        for (final AppRole role in <AppRole>[
          AppRole.student,
          AppRole.guardian,
        ]) {
          final String nom =
              '${role == AppRole.student ? 'eleve' : 'famille'}'
              '-${taille.width.toInt()}-${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            await monterRouteur(
              tester,
              role == AppRole.student ? Routes.eleve : Routes.tuteurAccueil,
              source: FausseSourceSession(sessionActive(role)),
              appairage: FauxServiceAppairage()
                ..elevesRendus = FoyersFictifs.foyerA,
              taille: taille,
              direction: langue == AppLocale.ar ? TextDirection.rtl : null,
              surcharges: <Override>[
                ..._serveur(
                  FauxLecon(
                    leconBrute(
                      reponse: 'a_renforcer',
                      remarques: <String>['prononciation'],
                      reviseeLe: role == AppRole.student
                          ? null
                          : DateTime.now(),
                    ),
                  ),
                ),
                portSeancesFamilleProvider.overrideWithValue(
                  FauxSeancesFamille(),
                ),
              ],
            );
            await stabiliser(tester);
            await capturerVue(tester, 'lecon-fermee-$nom', finesse: 2);
            await tester.ensureVisible(find.byKey(CarteLecon.cleOuvrir));
            await tester.tap(find.byKey(CarteLecon.cleOuvrir));
            await stabiliser(tester);
            await capturerVue(tester, 'lecon-ouverte-$nom', finesse: 2);
            if (role == AppRole.student) {
              await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
              await tester.tap(find.byKey(CarteLecon.cleRevise));
              await stabiliser(tester);
              await tester.ensureVisible(find.byKey(CarteLecon.cleFermer));
              await tester.tap(find.byKey(CarteLecon.cleFermer));
              await stabiliser(tester);
              await capturerVue(tester, 'lecon-dite-$nom', finesse: 2);
            }
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });
}
