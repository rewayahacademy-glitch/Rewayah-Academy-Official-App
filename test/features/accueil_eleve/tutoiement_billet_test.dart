// C1-FENETRE (revue du pilote, 04/12/2026, point 5) : l'avant-salle tutoie
// comme l'Accueil de l'eleve (eleve mineur ou Interface guidee). Les deux
// chemins d'entree de l'Accueil (standard et Mode Accessibilite) passent
// cette regle dans le billet de la salle ; un test par chemin.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/accessibilite/age_eleve.dart';
import 'package:rewayah_academy/core/accessibilite/mode_accessibilite.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/cours_du_moment.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/billet_salle.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/concierge_seance.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/accueil_eleve/accueil_eleve_page.dart';
import 'package:rewayah_academy/features/accueil_eleve/accueil_eleve_selon_presentation.dart';
import 'package:rewayah_academy/features/demo/accessibilite_demo.dart';
import 'package:rewayah_academy/features/demo/classe_demo.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/carte_session.dart';

import '../../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        masquerRubanDebug,
        sautSansCapture,
        stabiliser;
import '../../support/harnais.dart';

/// Un vendredi a 19:25 : le cours de 19:00 (90 min) est commence.
final DateTime _debut = DateTime(2026, 10, 30, 19);
final DateTime _maintenant = DateTime(2026, 10, 30, 19, 25);

class _Age implements PortAgeEleve {
  const _Age(this.age);

  final AgeEleve age;

  @override
  AgeEleve ageDeLEleve() => age;
}

class _Concierge implements PortConcierge {
  const _Concierge({this.rendue = 'seance-creee'});

  /// La seance rendue ; `null` : aucune (salle pas encore ouverte).
  final String? rendue;

  @override
  Future<String?> seanceARejoindre(String groupeId) async => rendue;
}

Map<String, dynamic> _ligne() => <String, dynamic>{
  'groupe_id': 'g-garcons',
  'groupe_libelle': 'Garcons, vendredi 19 h',
  'teacher_id': 't1',
  'teacher_first_name': 'Aminata',
  'session_id': null,
  'debut_utc': _debut.toUtc().toIso8601String(),
  'fin_prevue_utc': _debut
      .add(const Duration(minutes: 90))
      .toUtc()
      .toIso8601String(),
};

/// L'Accueil du Mode Accessibilite a T-15 (avant-salle seule) : la Classe
/// de demonstration, son horloge a T-15.
class _AccueilT15 implements PortAccueilAccessibilite {
  const _AccueilT15(this.eleve);

  final EleveDemoAccessibilite eleve;

  @override
  Future<DonneesAccueilAccessibilite> lire() async {
    final GroupHomeVM base = DonneesAccessibiliteDemo.espaceAccueil(
      MomentDemoAccessibilite.fenetre,
    );
    return DonneesAccueilAccessibilite(
      prenom: DonneesAccessibiliteDemo.prenom(eleve),
      tutoiement: DonneesAccessibiliteDemo.mineur(eleve),
      espace: GroupHomeVM(
        identite: base.identite,
        role: base.role,
        horloge: SessionClockVM.depuisFenetre(
          fenetre: DonneesClasseDemo.fenetre,
          maintenantServeurUtc: DonneesClasseDemo.debutUtc.subtract(
            const Duration(minutes: 15),
          ),
          horlogeUtilisateur: DonneesClasseDemo.horlogeUtilisateur,
          sessionId: 'demo-seance-an-nour',
        ),
        avantProchainCours: base.avantProchainCours,
        bibliotheque: base.bibliotheque,
        afficheConseilAppareil: false,
      ),
    );
  }
}

/// Monte [accueil] a `/eleve` ; la salle affiche le tutoiement du billet.
Future<void> _monter(
  WidgetTester tester,
  Widget accueil,
  List<Override> surcharges, {
  Size taille = const Size(390, 1400),
  TextDirection? direction,
  PortConcierge concierge = const _Concierge(),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.eleve,
      direction: direction,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.eleve,
          builder: (BuildContext _, GoRouterState _) => accueil,
        ),
        GoRoute(
          path: Routes.salle,
          builder: (BuildContext _, GoRouterState etat) =>
              Text('tu:${(etat.extra! as BilletSalle).tutoiement}'),
        ),
      ],
      surcharges: <Override>[
        servicePlanningProvider.overrideWithValue(FauxServicePlanning()),
        servicePriereProvider.overrideWithValue(FauxServicePriere()),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portConciergeProvider.overrideWithValue(concierge),
        ...surcharges,
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _entrer(WidgetTester tester, Finder bouton) async {
  await tester.ensureVisible(bouton);
  await tester.pump();
  await tester.tap(bouton);
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('Accueil standard', () {
    for (final (AgeEleve age, bool attendu) in <(AgeEleve, bool)>[
      (AgeEleve.mineur, true),
      (AgeEleve.adulte, false),
    ]) {
      testWidgets('eleve ${age.name} : le billet porte tutoiement=$attendu', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          AccueilElevePage(horloge: () => _maintenant),
          <Override>[
            coursDuMomentProvider.overrideWith(
              (Ref _) async => <Map<String, dynamic>>[_ligne()],
            ),
            portAgeEleveProvider.overrideWithValue(_Age(age)),
          ],
        );
        await _entrer(tester, find.text(t.eleve.accueil.rejoindre));
        expect(find.text('tu:$attendu'), findsOneWidget);
      });
    }
  });

  // Revue finale du pilote (04/12/2026, point 4) : la salle n'est pas encore
  // ouverte (le concierge ne rend aucune seance) ; le refus tutoie l'enfant
  // que l'Accueil tutoie, et vouvoie l'adulte.
  group('Refus avant l ouverture', () {
    for (final (AgeEleve age, bool tu) in <(AgeEleve, bool)>[
      (AgeEleve.mineur, true),
      (AgeEleve.adulte, false),
    ]) {
      testWidgets('eleve ${age.name} : le refus ${tu ? 'tutoie' : 'vouvoie'}', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          AccueilElevePage(horloge: () => _maintenant),
          <Override>[
            coursDuMomentProvider.overrideWith(
              (Ref _) async => <Map<String, dynamic>>[_ligne()],
            ),
            portAgeEleveProvider.overrideWithValue(_Age(age)),
          ],
          concierge: const _Concierge(rendue: null),
        );
        await _entrer(tester, find.text(t.eleve.accueil.rejoindre));
        expect(find.textContaining('tu:'), findsNothing);
        // La phrase retenue pour la Classe, dite sous le bouton et annoncee.
        final String? phrase = ProviderScope.containerOf(
          tester.element(find.byType(AccueilElevePage)),
        ).read(refusEntreeProvider)['g-garcons'];
        expect(
          phrase,
          tu ? t.avantSalle.tu.revenirAvant : t.avantSalle.revenirAvant,
        );
      });
    }
  });

  group('Accueil du Mode Accessibilite', () {
    for (final (EleveDemoAccessibilite eleve, bool attendu)
        in <(EleveDemoAccessibilite, bool)>[
          (EleveDemoAccessibilite.mariam, true),
          (EleveDemoAccessibilite.idriss, false),
        ]) {
      testWidgets('${eleve.name} : le billet porte tutoiement=$attendu', (
        WidgetTester tester,
      ) async {
        await _monter(tester, const AccueilEleveSelonPresentation(), <Override>[
          modeAccessibiliteActifProvider.overrideWithValue(true),
          accesAppelantProvider.overrideWithValue(
            const AsyncData<AccesBeneficiaire?>(null),
          ),
          portAccueilAccessibiliteProvider.overrideWithValue(
            PortAccueilAccessibiliteDemo(
              eleve: eleve,
              moment: MomentDemoAccessibilite.pendant,
            ),
          ),
        ]);
        await _entrer(
          tester,
          find.descendant(
            of: find.byType(EmplacementEntreeVue),
            matching: find.text(LibellesGroupe.rejoindre),
          ),
        );
        expect(find.text('tu:$attendu'), findsOneWidget);
      });
    }
  });

  // Revue du pilote (04/12/2026, point 7) : captures R3 de T-20 a T-5, fr et
  // ar, de l'Accueil de l'eleve : la ligne de l'essai (entreeEssai), tutoyee
  // pour la mineure, vouvoyee pour l'adulte.
  group('C1-FENETRE : captures R3 de l essai', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(412, 915),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final String l = '${taille.width.toInt()}x${taille.height.toInt()}';
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String code = langue.languageCode;
        for (final (EleveDemoAccessibilite eleve, String forme)
            in <(EleveDemoAccessibilite, String)>[
              (EleveDemoAccessibilite.mariam, 'tu'),
              (EleveDemoAccessibilite.idriss, 'vous'),
            ]) {
          testWidgets('accueil eleve $l $code $forme : l essai', (
            WidgetTester tester,
          ) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await _monter(
              tester,
              const AccueilEleveSelonPresentation(),
              <Override>[
                modeAccessibiliteActifProvider.overrideWithValue(true),
                accesAppelantProvider.overrideWithValue(
                  const AsyncData<AccesBeneficiaire?>(null),
                ),
                portAccueilAccessibiliteProvider.overrideWithValue(
                  _AccueilT15(eleve),
                ),
              ],
              taille: taille,
              direction: langue == AppLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            );
            await stabiliser(tester);
            expect(tester.takeException(), isNull);
            // La ligne de l'essai (entreeEssai), tutoyee pour la mineure.
            expect(
              find.textContaining(
                forme == 'tu'
                    ? t.avantSalle.tu.entreeEssai(duree: '§').split('§').first
                    : t.avantSalle.entreeEssai(duree: '§').split('§').first,
              ),
              findsOneWidget,
            );
            await capturerVue(
              tester,
              'c1_accueil_eleve_${code}_${l}_essai_$forme',
            );
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
