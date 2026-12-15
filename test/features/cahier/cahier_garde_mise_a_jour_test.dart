// C6-CHARGEMENT, revue finale (04/12/2026) : le cahier ouvert depuis la
// Journee par `GoRouter.push` laisse `/enseignant/journee` dans la
// configuration du routeur. La garde posee par la page (GardeSaisie) le
// protege quand meme : aucune mise a jour au retour (MISE-A-JOUR-SILENCIEUSE,
// 15/12/2026 : plus jamais d'avis « nouvelle version »).
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show PositionLecture;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/version/bandeau_nouvelle_version.dart';
import 'package:rewayah_academy/core/version/ecran_mise_a_jour.dart';
import 'package:rewayah_academy/core/version/garde_saisie.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';

import '../../support/harnais.dart';

const String _seance = 's1';
final DateTime _debut = DateTime(2026, 12, 4, 17);

class _Serveur {
  String corps = '{"version":"1.0.0","build_number":"7"}';

  Future<String?> lire() async => empreinteVersion(corps);
}

void main() {
  tearDown(GardeSaisie.remettre);

  testWidgets('cahier ouvert par push depuis la Journee : pas d avis, pas de '
      'mise a jour au retour ; une fois le cahier ferme, elle part au '
      'retour suivant', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Serveur serveur = _Serveur();
    DateTime horloge = DateTime(2026, 12, 4, 18);
    int recharges = 0;
    final FauxServiceEnseignant service = FauxServiceEnseignant()
      ..brouillonRendu = BrouillonCahier(
        seanceId: _seance,
        debut: _debut,
        fin: _debut.add(const Duration(minutes: 45)),
        statut: StatutSeance.terminee,
        dureeMinutes: 45,
        minutesInterruption: 0,
        dejaDepose: false,
        participants: <ParticipantBrouillon>[
          ParticipantBrouillon(
            membre: membreDeTest(
              studentId: 'e1',
              identifiant: 'RA-e1',
              prenom: 'Khadija',
            ),
            presence: EtatPresence.presente,
            suspensionPermise: true,
            entreLe: _debut,
            derniereTraceLe: _debut.add(const Duration(minutes: 40)),
            position: const PositionLecture(page: 2, sourate: 2, verset: 5),
          ),
        ],
        evenements: const <EvenementSeance>[],
      );
    final GoRouter routeur = GoRouter(
      initialLocation: Routes.enseignantJournee,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.enseignantJournee,
          builder: (BuildContext _, GoRouterState _) => const Scaffold(),
        ),
        GoRoute(
          path: '${Routes.enseignantSeance}/:seanceId/cahier',
          builder: (BuildContext _, GoRouterState etat) =>
              CahierPage(seanceId: etat.pathParameters['seanceId'] ?? ''),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    String chemin() => routeur.routerDelegate.currentConfiguration.uri.path;
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          surveillanceVersionActiveProvider.overrideWithValue(true),
          lecteurVersionProvider.overrideWithValue(serveur.lire),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
          serviceEnseignantProvider.overrideWithValue(service),
          depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
          serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        ],
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: AppLocaleUtils.supportedLocales,
            routerConfig: routeur,
            builder: (BuildContext _, Widget? page) => CoucheMiseAJour(
              recharger: () => recharges++,
              ecouterDepart: (void Function() _) => () {},
              // Comme `lib/app.dart`.
              child: MiseAJourSilencieuse(
                enSeance: () => seanceEnCours(chemin()),
                maintenant: () => horloge,
                child: page!,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // Ouvert comme la Journee l'ouvre (journee_page.dart : push).
    final Future<void> ouvert = routeur.push<void>(Routes.cahierPour(_seance));
    await tester.pumpAndSettle();
    expect(find.byType(CahierPage), findsOneWidget);
    // Le constat de la revue : l'adresse lue reste celle de la Journee.
    expect(chemin(), Routes.enseignantJournee);
    expect(GardeSaisie.armee, isTrue);
    expect(seanceEnCours(chemin()), isTrue);

    // Une nouvelle version arrive : aucun avis sur le cahier.
    serveur.corps = '{"version":"1.0.0","build_number":"8"}';
    await tester.pump(cadenceVersion);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(
      miseAJourAuRetour(
        nouvelle: true,
        absence: absenceAvantMiseAJour * 3,
        enSeance: seanceEnCours(chemin()),
      ),
      isFalse,
    );

    // Retour apres une vraie absence : aucun rechargement.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(absenceAvantMiseAJour * 3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);
    expect(recharges, 0);

    // Le cahier ferme : la garde se rend ; toujours aucun avis, et le
    // prochain retour apres une vraie absence lance la mise a jour.
    routeur.pop();
    await tester.pumpAndSettle();
    await ouvert;
    expect(GardeSaisie.armee, isFalse);
    expect(seanceEnCours(chemin()), isFalse);
    expect(find.text(t.miseAJour.prete), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(absenceAvantMiseAJour);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 1);
  });
}
