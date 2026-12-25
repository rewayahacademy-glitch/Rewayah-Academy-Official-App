// L'adulte admis, sans Classe et sans demande, voit « Choisir un creneau » a
// son Accueil ; le bouton mene a son parcours. Avant, l'ecran disait seulement
// « Aucune classe pour le moment », sans chemin vers la vitrine. Son parcours
// est `Routes.eleveAdulteParcours` (dans `/eleve`, ouvert au role `student`) ;
// a l'etape « Parcours a personnaliser », la carte « Personnaliser le parcours
// » y mene aussi.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_choisir_classe.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/carte_session.dart';

import '../../capture/outil_capture.dart'
    show
        capturer,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        sautSansCapture,
        stabiliser;
import '../../support/demo/classe_demo.dart';

const String _soi = 'adulte-soi';

class _Adulte extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.guardian,
    profileId: _soi,
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}

ParcoursApprenant _parcours({
  String eleveId = _soi,
  DateTime? fait,
  bool ficheTerminee = true,
}) => ParcoursApprenant(
  eleveId: eleveId,
  prenom: 'Mamadou',
  diagnostic: StatutDiagnostic.aPlanifier,
  cohorteCode: 'adulte_18_plus',
  langueCode: ficheTerminee ? 'poular' : null,
  onboardingFaitLe: ficheTerminee ? fait ?? DateTime.utc(2026, 12, 1) : null,
  fuseauFoyer: 'Europe/Paris',
);

Future<void> _monter(
  WidgetTester tester, {
  required List<ParcoursApprenant> parcours,
  List<SuiviAttente> suivis = const <SuiviAttente>[],
}) async {
  final GoRouter routeur = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext _, GoRouterState _) => const AccueilAdultePage(),
      ),
      GoRoute(
        path: Routes.eleveAdulteParcours,
        builder: (BuildContext _, GoRouterState _) =>
            const Text('mon parcours'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sessionProvider.overrideWith(_Adulte.new),
        accueilAdulteProvider.overrideWith(
          (Ref _) async => const AccueilAdulteVM(prenom: 'Mamadou'),
        ),
        parcoursFoyerProvider.overrideWith((Ref _) async => parcours),
        suivisAttenteProvider.overrideWith(
          (Ref _) => Stream<List<SuiviAttente>>.value(suivis),
        ),
      ],
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: AppLocale.fr.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: routeur,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// La vraie page d'un adulte deja place dans sa classe.
Future<void> _monterPlace(
  WidgetTester tester,
  List<ParcoursApprenant> parcours,
) async {
  const String classe = 'classe-a1';
  fixerVueCapture(tester, const Size(390, 2400), 1);
  final SessionClockVM horloge = DonneesClasseDemo.horloge(
    EtatDemoClasse.aVenir,
  );
  await tester.pumpWidget(
    hoteCapture(
      const AccueilAdultePage(),
      surcharges: <Override>[
        sessionProvider.overrideWith(_Adulte.new),
        accueilAdulteProvider.overrideWith(
          (Ref _) async =>
              const AccueilAdulteVM(prenom: 'Mamadou', groupeId: classe),
        ),
        parcoursFoyerProvider.overrideWith((Ref _) async => parcours),
        seancesProvider.overrideWith((Ref _) async => const <Seance>[]),
        groupeProvider(classe).overrideWith(
          (Ref _) async =>
              DonneesClasseDemo.groupe(EtatDemoClasse.aVenir)
                  .avecHorloge(horloge),
        ),
        horlogeGroupeProvider(classe)
            .overrideWith((Ref _) => Stream<SessionClockVM>.value(horloge)),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        accesAppelantProvider.overrideWithValue(
          const AsyncData<AccesBeneficiaire?>(null),
        ),
      ],
    ),
  );
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Sa seance est bien la : c'est la page d'un adulte place.
  expect(find.byType(CarteSession), findsOneWidget);
}

void main() {
  testWidgets('adulte place, fiche non terminee : le bouton est la', (
    WidgetTester tester,
  ) async {
    await _monterPlace(tester, <ParcoursApprenant>[
      _parcours(ficheTerminee: false),
    ]);
    expect(find.byType(CartePersonnaliserAdulte), findsOneWidget);
  });

  testWidgets('adulte place, fiche terminee : aucune carte de plus', (
    WidgetTester tester,
  ) async {
    await _monterPlace(tester, <ParcoursApprenant>[_parcours()]);
    expect(find.byType(CartePersonnaliserAdulte), findsNothing);
  });

  testWidgets('fiche d un autre membre du foyer : rien', (
    WidgetTester tester,
  ) async {
    await _monterPlace(tester, <ParcoursApprenant>[
      _parcours(eleveId: 'autre', ficheTerminee: false),
    ]);
    expect(find.byType(CartePersonnaliserAdulte), findsNothing);
  });

  testWidgets('admis sans classe ni demande : la carte mene a son parcours', (
    WidgetTester tester,
  ) async {
    await _monter(tester, parcours: <ParcoursApprenant>[_parcours()]);
    expect(find.byType(CarteChoisirClasse), findsOneWidget);
    expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsNothing);
    await tester.ensureVisible(find.byKey(CarteChoisirClasse.boutonKey));
    await tester.tap(find.byKey(CarteChoisirClasse.boutonKey));
    await tester.pumpAndSettle();
    expect(find.text('mon parcours'), findsOneWidget);
  });

  testWidgets(
    'fiche non terminee : « Personnaliser le parcours » mene a son parcours',
    (WidgetTester tester) async {
      await _monter(
        tester,
        parcours: <ParcoursApprenant>[_parcours(ficheTerminee: false)],
      );
      expect(find.byType(CartePersonnaliserAdulte), findsOneWidget);
      expect(find.byType(CarteChoisirClasse), findsNothing);
      expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsNothing);
      expect(find.text(t.parcours.etatAPersonnaliser), findsOneWidget);
      expect(find.text(t.parcours.etatAPersonnaliserDetailSoi), findsOneWidget);
      // Jamais son prenom a la troisieme personne.
      expect(
        find.descendant(
          of: find.byKey(CartePersonnaliserAdulte.carteKey),
          matching: find.textContaining('Mamadou'),
        ),
        findsNothing,
      );
      await tester.ensureVisible(
        find.byKey(CartePersonnaliserAdulte.boutonKey),
      );
      expect(
        find.descendant(
          of: find.byKey(CartePersonnaliserAdulte.boutonKey),
          matching: find.text(t.parcours.commencer),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(CartePersonnaliserAdulte.boutonKey));
      await tester.pumpAndSettle();
      expect(find.text('mon parcours'), findsOneWidget);
    },
  );

  testWidgets('la fiche d un autre membre du foyer ne compte pas', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      parcours: <ParcoursApprenant>[
        _parcours(eleveId: 'autre', ficheTerminee: false),
      ],
    );
    expect(find.byType(CartePersonnaliserAdulte), findsNothing);
    expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsOneWidget);
  });

  testWidgets('le parcours d un autre membre du foyer ne compte pas', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      parcours: <ParcoursApprenant>[_parcours(eleveId: 'autre')],
    );
    expect(find.byType(CarteChoisirClasse), findsNothing);
    expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsOneWidget);
  });

  testWidgets('sans parcours lu : l etat subi d avant', (
    WidgetTester tester,
  ) async {
    await _monter(tester, parcours: const <ParcoursApprenant>[]);
    expect(find.byType(CarteChoisirClasse), findsNothing);
    expect(find.text(t.adulte.accueil.aucuneClasse), findsOneWidget);
  });

  // Captures de l'ecran corrige, a 412, 1280 et 1440.
  group('Captures R49 accueil adulte sans classe', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final Size taille in const <Size>[
      Size(412, 915),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      testWidgets('${taille.width.toInt()}', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            const AccueilAdultePage(),
            surcharges: <Override>[
              sessionProvider.overrideWith(_Adulte.new),
              accueilAdulteProvider.overrideWith(
                (Ref _) async => const AccueilAdulteVM(prenom: 'Mamadou'),
              ),
              parcoursFoyerProvider.overrideWith(
                (Ref _) async => <ParcoursApprenant>[_parcours()],
              ),
              suivisAttenteProvider.overrideWith(
                (Ref _) =>
                    Stream<List<SuiviAttente>>.value(const <SuiviAttente>[]),
              ),
            ],
          ),
        );
        await stabiliser(tester);
        expect(find.byType(CarteChoisirClasse), findsOneWidget);
        await capturer(
          tester,
          'accueil_adulte_sans_classe_${taille.width.toInt()}_clair',
        );
      });
    }
  });
}
