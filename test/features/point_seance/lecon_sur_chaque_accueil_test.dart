// « Ma lecon » est sur l'accueil de chaque eleve, a tout age (directeur,
// 25/12/2026), et sur celui de sa famille.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/age_eleve.dart';
import 'package:rewayah_academy/core/accessibilite/mode_accessibilite.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/lecon_du_jour.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/features/demo/accessibilite_demo.dart';
import 'package:rewayah_academy/features/point_seance/carte_lecon.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../fixtures/tuteur/faux_seances_famille.dart';
import '../../fixtures/tuteur/foyers.dart';
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart';
import 'carte_lecon_test.dart' show FauxLecon, leconBrute;

class _Age implements PortAgeEleve {
  const _Age(this.age);

  final AgeEleve age;

  @override
  AgeEleve ageDeLEleve() => age;
}

const Size _telephone = Size(390, 2600);

/// La carte est sur l'accueil, dit [suivi], s'ouvre, et l'eleve dit qu'il a
/// revise.
Future<void> _lire(
  WidgetTester tester,
  FauxLecon port, {
  required String suivi,
}) async {
  expect(find.byKey(CarteLecon.cleFermee), findsOneWidget);
  expect(find.textContaining(suivi), findsOneWidget);
  await tester.ensureVisible(find.byKey(CarteLecon.cleOuvrir));
  await tester.tap(find.byKey(CarteLecon.cleOuvrir));
  await stabiliser(tester);
  expect(find.byKey(CarteLecon.cleOuverte), findsOneWidget);
  await tester.ensureVisible(find.byKey(CarteLecon.cleRevise));
  await tester.tap(find.byKey(CarteLecon.cleRevise));
  await stabiliser(tester);
  expect(port.dites, hasLength(1));
}

void main() {
  setUpAll(chargerPoliceMadina15);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  List<Override> serveur(FauxLecon port) => <Override>[
    portLeconProvider.overrideWithValue(port),
    ...surchargesMadina15(page: 4),
  ];

  for (final (String nom, InterfaceMode mode, AgeEleve age, bool tu)
      in <(String, InterfaceMode, AgeEleve, bool)>[
        (
          'enfant, Interface guidee',
          InterfaceMode.enfant,
          AgeEleve.mineur,
          true,
        ),
        ('adolescent', InterfaceMode.standard, AgeEleve.mineur, true),
        (
          'adulte au compte eleve',
          InterfaceMode.standard,
          AgeEleve.adulte,
          false,
        ),
      ]) {
    testWidgets('$nom : sa lecon est sur son accueil', (
      WidgetTester tester,
    ) async {
      final FauxLecon port = FauxLecon(leconBrute());
      await monterRouteur(
        tester,
        Routes.eleve,
        source: FausseSourceSession(sessionActive(AppRole.student)),
        interface: mode,
        taille: _telephone,
        surcharges: <Override>[
          ...serveur(port),
          portAgeEleveProvider.overrideWithValue(_Age(age)),
        ],
      );
      await _lire(
        tester,
        port,
        suivi: tu ? t.lecon.suiviTu : t.lecon.suiviVous,
      );
    });
  }

  for (final (EleveDemoAccessibilite eleve, bool tu)
      in <(EleveDemoAccessibilite, bool)>[
        (EleveDemoAccessibilite.mariam, true),
        (EleveDemoAccessibilite.idriss, false),
      ]) {
    testWidgets('accueil accessible, ${eleve.name} : sa lecon y est', (
      WidgetTester tester,
    ) async {
      final FauxLecon port = FauxLecon(leconBrute());
      await monterRouteur(
        tester,
        Routes.eleve,
        source: FausseSourceSession(sessionActive(AppRole.student)),
        taille: _telephone,
        surcharges: <Override>[
          ...serveur(port),
          modeAccessibiliteActifProvider.overrideWithValue(true),
          portAccueilAccessibiliteProvider.overrideWithValue(
            PortAccueilAccessibiliteDemo(
              eleve: eleve,
              moment: MomentDemoAccessibilite.pendant,
            ),
          ),
        ],
      );
      await _lire(
        tester,
        port,
        suivi: tu ? t.lecon.suiviTu : t.lecon.suiviVous,
      );
    });
  }

  for (final Size taille in const <Size>[_telephone, Size(1440, 1800)]) {
    testWidgets('eleve adulte, ${taille.width.toInt()} : sa lecon est sur son '
        'accueil', (WidgetTester tester) async {
      final FauxLecon port = FauxLecon(leconBrute());
      await monterAccueilAdulteReel(
        tester,
        depart: Routes.eleveAdulte,
        taille: taille,
        surcharges: <Override>[
          ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
          ...serveur(port),
        ],
      );
      await _lire(tester, port, suivi: t.lecon.suiviVous);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('eleve adulte sans lecon : l accueil ne change pas', (
    WidgetTester tester,
  ) async {
    await monterAccueilAdulteReel(
      tester,
      depart: Routes.eleveAdulte,
      taille: _telephone,
      surcharges: <Override>[
        ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
        ...serveur(FauxLecon(null)),
      ],
    );
    expect(tester.getSize(find.byType(CarteLecon)).height, 0);
  });

  for (final bool titulaire in <bool>[false, true]) {
    testWidgets(
      titulaire
          ? 'famille, le titulaire qui suit ses cours : c est lui l eleve'
          : 'famille : la lecon de l enfant choisi, sans « J ai revise »',
      (WidgetTester tester) async {
        final FauxLecon port = FauxLecon(leconBrute());
        await monterRouteur(
          tester,
          Routes.tuteurAccueil,
          source: FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: FauxServiceAppairage()
            ..elevesRendus = titulaire
                ? const <EleveDuFoyer>[
                    EleveDuFoyer(
                      id: 'p-guardian',
                      prenom: 'Aaron',
                      identifiantImmuable: 'STUD-TIT-000001',
                      mode: InterfaceMode.standard,
                      camera: CameraPolicy.forbidden,
                    ),
                  ]
                : FoyersFictifs.foyerA,
          taille: _telephone,
          surcharges: <Override>[
            ...serveur(port),
            portSeancesFamilleProvider.overrideWithValue(FauxSeancesFamille()),
            if (titulaire)
              portCapaciteEleveProvider.overrideWithValue(
                const PortCapaciteEleveFactice(
                  autonomes: <String>{'p-guardian'},
                ),
              ),
          ],
        );
        expect(find.byKey(CarteLecon.cleFermee), findsOneWidget);
        await tester.ensureVisible(find.byKey(CarteLecon.cleOuvrir));
        await tester.tap(find.byKey(CarteLecon.cleOuvrir));
        await stabiliser(tester);
        expect(
          find.byKey(CarteLecon.cleRevise),
          titulaire ? findsOneWidget : findsNothing,
        );
      },
    );
  }

  // CAPTURE_DIR=docs/current/captures/E2E/CAHIER-CARTES flutter test \
  //   test/features/point_seance/lecon_sur_chaque_accueil_test.dart
  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String nom, Size taille) in const <(String, Size)>[
      ('8-eleve-adulte-telephone-fr', Size(390, 844)),
      ('9-eleve-adulte-ordinateur-fr', Size(1440, 900)),
    ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await monterAccueilAdulteReel(
          tester,
          depart: Routes.eleveAdulte,
          taille: taille,
          surcharges: <Override>[
            ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
            ...serveur(FauxLecon(leconBrute())),
          ],
        );
        await stabiliser(tester);
        await capturerVue(tester, nom, finesse: 2);
      });
    }
  });
}
