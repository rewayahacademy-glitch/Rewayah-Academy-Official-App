// R49 (RETOURS-TERRAIN-INSCRIPTIONS, 04/12/2026) : l'adulte admis, sans Classe
// et sans demande, voit « Choisir un creneau » a son Accueil ; le bouton mene
// a son parcours (`Routes.parcoursPour(soi)`). Avant, l'ecran disait seulement
// « Aucune classe pour le moment », sans chemin vers la vitrine.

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

ParcoursApprenant _parcours({String eleveId = _soi, DateTime? fait}) =>
    ParcoursApprenant(
      eleveId: eleveId,
      prenom: 'Mamadou',
      diagnostic: StatutDiagnostic.aPlanifier,
      cohorteCode: 'adulte_18_plus',
      langueCode: 'poular',
      onboardingFaitLe: fait ?? DateTime.utc(2026, 12, 1),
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
        builder: (BuildContext _, GoRouterState _) =>
            const AccueilAdultePage(),
      ),
      GoRoute(
        path: '${Routes.tuteurParcours}/:id',
        builder: (BuildContext _, GoRouterState etat) =>
            Text('parcours ${etat.pathParameters['id']}'),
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

void main() {
  testWidgets('admis sans classe ni demande : la carte mene a son parcours', (
    WidgetTester tester,
  ) async {
    await _monter(tester, parcours: <ParcoursApprenant>[_parcours()]);
    expect(find.byType(CarteChoisirClasse), findsOneWidget);
    expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsNothing);
    await tester.ensureVisible(find.byKey(CarteChoisirClasse.boutonKey));
    await tester.tap(find.byKey(CarteChoisirClasse.boutonKey));
    await tester.pumpAndSettle();
    expect(find.text('parcours $_soi'), findsOneWidget);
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
                (Ref _) => Stream<List<SuiviAttente>>.value(
                  const <SuiviAttente>[],
                ),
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
