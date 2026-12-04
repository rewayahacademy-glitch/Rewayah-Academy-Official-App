// C1-FENETRE, revue adverse finale (04/12/2026, point 7) : la vraie
// `SallePage` sur les faux des tests, quand la salle ouvre dans plus de
// 15 minutes (avant T-20, heure de l'ancre) : l'etat « pas encore ouverte »
// avec l'heure, comme avant ce lot, a la place de l'avant-salle (point 3).
// 390 de large, clair et sombre, fr et ar. Saute sans CAPTURE_DIR.
// Nommage : c1_pas_encore_ouverte_<langue>_390_<theme>.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart'
    show groupesEnseignantProvider, seancesEnseignantProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart'
    show moteurSalleProvider;
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider;
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../features/salle_test.dart' show FauxGestesSalle;
import '../support/harnais.dart';
import '../teaching_core/e/faux/faux_classe.dart'
    show FauxAnnonceObservation, FauxAnnonceObservationEnfant;
import 'outil_capture.dart';

List<Override> _surcharges() {
  final DateTime serveur = DateTime.now().toUtc();
  return <Override>[
    portGestesSalleProvider.overrideWithValue(FauxGestesSalle()),
    signalRappelProvider.overrideWithValue(() {}),
    sourceSessionProvider.overrideWithValue(
      FausseSourceSession(
        const SessionState(
          resolue: true,
          role: AppRole.student,
          profileId: 'p1',
          accountStatus: AccountStatus.active,
          lectureProfil: LectureProfil.presente,
        ),
      ),
    ),
    servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
    serviceVideoProvider.overrideWithValue(
      FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: serveur.add(const Duration(minutes: 30)),
        ),
      ),
    ),
    moteurSalleProvider.overrideWithValue(FauxMoteurSalle()),
    servicePresenceProvider.overrideWithValue(FauxServicePresence()),
    portAnnonceObservationEnfantProvider.overrideWithValue(
      FauxAnnonceObservationEnfant(),
    ),
    portAnnonceObservationProvider.overrideWithValue(FauxAnnonceObservation()),
    groupesEnseignantProvider.overrideWith(
      (Ref _) async => const <GroupeEnseignant>[],
    ),
    seancesEnseignantProvider.overrideWith(
      (Ref _) async => const <SeanceEnseignant>[],
    ),
    ancreServeurMesureeProvider.overrideWith(
      (Ref _) async =>
          AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
    ),
  ];
}

Future<void> _monter(WidgetTester tester, ThemeMode mode) async {
  fixerVueCapture(tester, const Size(390, 844), 1);
  final GoRouter routeur = GoRouter(
    initialLocation: '/salle',
    routes: <RouteBase>[
      GoRoute(
        path: '/salle',
        builder: (BuildContext _, GoRouterState _) =>
            const SallePage(seanceId: 's1'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: _surcharges(),
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Builder(
            builder: (BuildContext contexte) => MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
              themeMode: mode,
              locale: TranslationProvider.of(contexte).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: routeur,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Capture : C1-FENETRE, pas encore ouverte', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(neutraliserStockageAppareil);

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String nom =
            'c1_pas_encore_ouverte_${langue.languageCode}_390_${mode.name}';
        testWidgets(nom, (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monter(tester, mode);
          await stabiliser(tester);
          await stabiliser(tester);
          expect(find.text(t.salle.refusAcces), findsOneWidget);
          expect(find.text(t.avantSalle.titre), findsNothing);
          debugPrint('PNG ${await capturer(tester, nom)}');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
