// R49 (RETOURS-TERRAIN-INSCRIPTIONS, 04/12/2026) : l'adulte admis, sans Classe
// et sans demande, voit « Choisir un creneau » a son Accueil ; le bouton mene
// a son parcours. Avant, l'ecran disait seulement « Aucune classe pour le
// moment », sans chemin vers la vitrine.
// ADULTE-FICHE (14/12/2026) : son parcours est `Routes.eleveAdulteParcours`
// (dans `/eleve`, ouvert au role `student`) ; a l'etape « Parcours a
// personnaliser », la carte « Personnaliser le parcours » y mene aussi.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_choisir_classe.dart';

import '../../capture/outil_capture.dart'
    show
        capturer,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        sautSansCapture,
        stabiliser;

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

Future<void> _monterBloc(
  WidgetTester tester,
  List<ParcoursApprenant> parcours,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sessionProvider.overrideWith(_Adulte.new),
        parcoursFoyerProvider.overrideWith((Ref _) async => parcours),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: AppLocale.fr.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const Scaffold(
            body: SingleChildScrollView(child: PersonnaliserSiAttendu()),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // Verification #965 : l'adulte deja place (import, placement par la
  // direction) dont la fiche n'est pas terminee voit le bouton que la relance
  // lui promet, au-dessus de sa Classe.
  testWidgets('adulte place, fiche non terminee : le bouton est la', (
    WidgetTester tester,
  ) async {
    await _monterBloc(tester, <ParcoursApprenant>[
      _parcours(ficheTerminee: false),
    ]);
    expect(find.byType(CartePersonnaliserAdulte), findsOneWidget);
  });

  testWidgets('adulte place, fiche terminee : rien au-dessus de la Classe', (
    WidgetTester tester,
  ) async {
    await _monterBloc(tester, <ParcoursApprenant>[_parcours()]);
    expect(find.byType(CartePersonnaliserAdulte), findsNothing);
  });

  testWidgets('fiche d un autre membre du foyer : rien', (
    WidgetTester tester,
  ) async {
    await _monterBloc(tester, <ParcoursApprenant>[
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

  // R3 : captures de l'ecran corrige, a 412, 1280 et 1440 (sautees sans
  // CAPTURE_DIR, voir test/capture/LISEZ-MOI.md).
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
