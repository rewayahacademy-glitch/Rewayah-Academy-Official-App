// ADULTE-FICHE (14/12/2026) : captures R3 (docs/current/captures/E2E/ADULTE-FICHE/).
// 1. L'accueil de l'eleve adulte sans Classe, fiche d'inscription non terminee :
//    la carte « Parcours a personnaliser » et son bouton « Personnaliser le
//    parcours » (le vrai `AccueilAdultePage`).
// 2. La notification `famille_manques` recue par l'adulte lui-meme (`portee`
//    « soi ») dans le vrai `NotificationsPage` (titre lu par
//    `contenuNotificationPour`, jamais ecrit a la main).
// A 390 et 1280, en francais et en arabe. Donnees fictives seulement.
//
// Saute sans CAPTURE_DIR. Usage :
//   CAPTURE_DIR=docs/current/captures/E2E/ADULTE-FICHE flutter test --no-pub \
//     test/capture/adulte_fiche_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';

import 'outil_capture.dart';

const String _soi = 'adulte-soi';

class _Adulte extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.student,
    profileId: _soi,
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}

class _Source implements PortNotifications {
  @override
  Future<List<NotificationTuteur>> liste() async => <NotificationTuteur>[
    NotificationTuteur(
      id: 'n-manques-soi',
      titre: contenuNotificationPour('famille_manques', const <String, dynamic>{
        'portee': 'soi',
        'prenom': 'Nadia',
        'manques': <String>['dossier'],
      }).titre,
      date: DateTime(2030, 1, 9, 18, 30),
      lue: false,
      niveau: NiveauAttention.aLire,
      evenement: 'famille_manques',
      destination: '/eleve',
    ),
  ];

  @override
  Future<NotificationTuteur?> detail(String id) async => null;
}

void main() {
  group('Captures ADULTE-FICHE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (Size taille, double densite) in <(Size, double)>[
        (const Size(390, 844), 2),
        (const Size(1280, 800), 1),
      ]) {
        final String code = langue.languageCode;
        final int largeur = taille.width.toInt();

        testWidgets('$code $largeur : accueil, fiche a personnaliser', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            hoteCapture(
              const AccueilAdultePage(),
              surcharges: <Override>[
                sessionProvider.overrideWith(_Adulte.new),
                accueilAdulteProvider.overrideWith(
                  (Ref _) async => const AccueilAdulteVM(prenom: 'Nadia'),
                ),
                parcoursFoyerProvider.overrideWith(
                  (Ref _) async => const <ParcoursApprenant>[
                    ParcoursApprenant(
                      eleveId: _soi,
                      prenom: 'Nadia',
                      diagnostic: StatutDiagnostic.aPlanifier,
                      cohorteCode: 'adulte_18_plus',
                    ),
                  ],
                ),
                suivisAttenteProvider.overrideWith(
                  (Ref _) =>
                      Stream<List<SuiviAttente>>.value(const <SuiviAttente>[]),
                ),
                horsLigneProvider.overrideWith(
                  (Ref ref) => Stream<bool>.value(false),
                ),
              ],
            ),
          );
          await stabiliser(tester);
          expect(find.byType(CartePersonnaliserAdulte), findsOneWidget);
          debugPrint(
            'PNG ${await capturer(tester, 'adulte_fiche_accueil_${code}_$largeur')}',
          );
        });

        testWidgets('$code $largeur : la notification a soi', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, densite);
          // La page lit le routeur (ouvrir une notification) : le vrai
          // `NotificationsPage` sous un `GoRouter` minimal.
          final GoRouter routeur = GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext _, GoRouterState _) =>
                    const NotificationsPage(),
              ),
            ],
          );
          addTearDown(routeur.dispose);
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                portNotificationsProvider.overrideWithValue(_Source()),
                horsLigneProvider.overrideWith(
                  (Ref ref) => Stream<bool>.value(false),
                ),
              ],
              child: TranslationProvider(
                child: RepaintBoundary(
                  key: cadreCapture,
                  child: Builder(
                    builder: (BuildContext context) => MaterialApp.router(
                      debugShowCheckedModeBanner: false,
                      theme: AppTheme.pour(
                        InterfaceMode.standard,
                        Brightness.light,
                      ),
                      locale: TranslationProvider.of(context).flutterLocale,
                      supportedLocales: AppLocaleUtils.supportedLocales,
                      localizationsDelegates:
                          GlobalMaterialLocalizations.delegates,
                      routerConfig: routeur,
                    ),
                  ),
                ),
              ),
            ),
          );
          await stabiliser(tester);
          expect(
            find.text(t.notifications.evenements.familleDossierSoi),
            findsOneWidget,
          );
          debugPrint(
            'PNG ${await capturer(tester, 'adulte_fiche_notification_${code}_$largeur')}',
          );
        });
      }
    }

    // Le parcours lui-meme (`ParcoursOffresPage`, la meme page pour
    // `/tuteur/parcours/:eleveId` et `/eleve/adulte/parcours`), a 1280 et
    // 1440 : sa colonne est bornee (garde de bureau B4 et B5), centree.
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(1280, 800),
        Size(1440, 900),
      ]) {
        final String code = langue.languageCode;
        final int largeur = taille.width.toInt();
        testWidgets('$code $largeur : le parcours, recapitulatif', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const ParcoursOffresPage(eleveId: _soi, soi: true),
              surcharges: <Override>[
                sessionProvider.overrideWith(_Adulte.new),
                parcoursFoyerProvider.overrideWith(
                  (Ref _) async => <ParcoursApprenant>[
                    ParcoursApprenant(
                      eleveId: _soi,
                      prenom: 'Nadia',
                      diagnostic: StatutDiagnostic.aPlanifier,
                      cohorteCode: 'adulte_18_plus',
                      langueCode: 'francais',
                      niveauDeclare: NiveauDeclare.values.first,
                      objectif: ObjectifApprentissage.values.first,
                      onboardingFaitLe: DateTime.utc(2030, 1, 9),
                      fuseauFoyer: 'Europe/Paris',
                      intentionEtat: EtatIntention.enFormation,
                    ),
                  ],
                ),
                horsLigneProvider.overrideWith(
                  (Ref ref) => Stream<bool>.value(false),
                ),
              ],
            ),
          );
          await stabiliser(tester);
          expect(
            find.byKey(ParcoursOffresPage.recapitulatifKey),
            findsOneWidget,
          );
          debugPrint(
            'PNG ${await capturer(tester, 'adulte_fiche_parcours_${code}_$largeur')}',
          );
        });
      }
    }
  });
}
