// H19-G (19/12/2026) : captures du lot (docs/current/captures/E2E/H19G/), a
// 390, 1280 et 1440, en francais et en arabe, avec les vraies polices.
// Donnees fictives seulement.
//
// 1. Famille S3-01 : le recapitulatif du parcours ouvert depuis le profil
//    d'un eleve ; son bouton dit ou il ramene (« Retour au profil d'Amina »).
// 2. Enseignant S2-9 : la fiche de la classe a la fleche de l'en-tete.
// 3. Enseignant S3-4 : un retour du navigateur vers un autre espace, refuse :
//    l'avis du haut le dit (« Vous etes dans le bureau », « Revenir a ... »).
//
// Saute sans CAPTURE_DIR. Usage :
//   CAPTURE_DIR=docs/current/captures/E2E flutter test --no-pub \
//     test/capture/h19g_retour_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/historique_navigateur.dart'
    as historique;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart'
    show horlogeNotificationsProvider;
import 'package:rewayah_academy/features/notifications/notifications_supabase_provider.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';

import '../features/notifications/support_cloche.dart'
    show FausseSourceAnnonces, FauxNotifsCloche, instantCloche;
import '../fixtures/candidature/faux_candidatures_direction.dart';
import '../fixtures/tuteur/faux_capacites.dart' show FauxNotifications;
import '../parcours/faux_service_offres.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/demo/enseignant_demo.dart';
import '../support/gestion_eleves/faux_capacites.dart';
import '../support/harnais.dart';
import '../support/monter_recrutement.dart';
import '../support/navigateur_simule.dart';
import '../support/tarifs_faux.dart';
import 'outil_capture.dart';

const String _groupe = 'demo-classe-an-nour';
const String _profil = '${Routes.tuteurFoyer}/e1/profil';
const String _bureau = Routes.adminPersonnesCandidatures;

/// Le recapitulatif du parcours d'Amina, empile sur son profil.
Future<void> _parcoursDepuisLeProfil(
  WidgetTester tester,
  Size taille,
  TextDirection sens,
) async {
  await monterRecrutement(
    tester,
    chemin: Routes.parcoursPour('e1'),
    ecran: (_) => const ParcoursOffresPage(eleveId: 'e1'),
    autres: const <String>[_profil],
    surcharges: <Override>[
      serviceOffresProvider.overrideWithValue(
        FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[
            apprenantDeTest(
              cohorte: 'enfant_6_12',
              langue: 'francais',
              onboardingFaitLe: DateTime(2026, 9, 20, 10),
              fuseauFoyer: 'Europe/Paris',
              intention: EtatIntention.enregistree,
              offreId: 'ancienne',
            ),
          ],
        ),
      ),
      elevesDuFoyerProvider.overrideWith(
        (Ref _) async => const <EleveDuFoyer>[],
      ),
      sansPersonneConnectee(),
      surchargeTarifs(),
    ],
    depart: _profil,
    largeur: taille.width,
    hauteur: taille.height,
    direction: sens,
  );
  final GoRouter routeur = GoRouter.of(
    tester.element(find.text('temoin:$_profil')),
  );
  unawaited(routeur.push<void>(Routes.parcoursPour('e1')));
  await laisser(tester);
  await tester.pumpAndSettle();
  final Finder bouton = find.text(
    t.parcours.retourProfil(dePrenom: deDevant('Amina')),
  );
  expect(bouton, findsOneWidget);
  await tester.ensureVisible(bouton);
  await tester.pumpAndSettle();
}

/// L'enseignant de demonstration (An-Nour).
Future<GoRouter> _enseignant(
  WidgetTester tester,
  String depart,
  Size taille,
  TextDirection sens,
) => monterRouteur(
  tester,
  depart,
  taille: taille,
  direction: sens,
  source: FausseSourceSession(sessionActive(AppRole.teacher)),
  planFil: planFilPour(sessionActive(AppRole.teacher)),
  enseignant: FauxServiceEnseignant()
    ..groupesRendus = DonneesEnseignantDemo.groupes()
    ..seancesRendues = DonneesEnseignantDemo.seances(EtatDemoEnseignant.nominal)
    ..retardsRendus = DonneesEnseignantDemo.cahiersEnRetard(
      EtatDemoEnseignant.nominal,
    )
    ..membresRendus = <String, List<MembreSeance>>{
      _groupe: <MembreSeance>[
        membreDeTest(studentId: 'demo-eleve-yusuf', prenom: 'Yusuf'),
      ],
    },
  surcharges: <Override>[
    profilEnseignantProvider.overrideWith(
      (Ref _) async => DonneesEnseignantDemo.profil,
    ),
    notificationsPagePortProvider.overrideWithValue(
      FauxNotifications(notifications: const <NotificationTuteur>[]),
    ),
  ],
);

/// L'enseignant qui a aussi le bureau (missions), avec la couche des avis.
Future<GoRouter> _enseignantAvecBureau(
  WidgetTester tester,
  Size taille,
  AppLocale langue,
) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(
            const SessionState(
              resolue: true,
              profileId: 'p-teacher',
              role: AppRole.teacher,
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        portClassesFoyerProvider.overrideWithValue(
          const ClassesFoyerIndisponible(),
        ),
        portCapacitesDirectionProvider.overrideWithValue(
          FauxCapacites.valeur(
            const CapacitesDirection(missionCandidatures: true),
          ),
        ),
        portCandidaturesDirectionProvider.overrideWithValue(
          FauxCandidaturesDirection(),
        ),
        portNotificationsProvider.overrideWithValue(
          FauxNotifsCloche(<NotificationTuteur>[]),
        ),
        sourceAnnoncesClocheProvider.overrideWithValue(
          FausseSourceAnnonces(const []),
        ),
        horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.watch(routeurProvider);
            return MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: langue.flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: coucheAvisDeTest,
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.enseignantJournee);
  await tester.pumpAndSettle();
  return routeur;
}

void main() {
  group('Captures H19-G', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(390, 844),
        Size(1280, 800),
        Size(1440, 900),
      ]) {
        final String code = langue.languageCode;
        final int largeur = taille.width.toInt();
        final TextDirection sens = langue == AppLocale.ar
            ? TextDirection.rtl
            : TextDirection.ltr;
        String nom(String quoi) => 'H19G/h19g_${quoi}_${code}_$largeur';

        testWidgets('$code $largeur : famille S3-01, le bouton du parcours '
            'nomme son origine', (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _parcoursDepuisLeProfil(tester, taille, sens);
          debugPrint(
            'PNG ${await capturerVue(tester, nom('s301_parcours_retour'))}',
          );
        });

        testWidgets('$code $largeur : enseignant S2-9, la fleche de la fiche '
            'de la classe', (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _enseignant(tester, Routes.groupePour(_groupe), taille, sens);
          expect(find.byType(FicheGroupePage), findsOneWidget);
          expect(find.byType(DisqueRetour), findsWidgets);
          debugPrint(
            'PNG ${await capturerVue(tester, nom('s29_fiche_classe_fleche'))}',
          );
        });

        testWidgets('$code $largeur : enseignant S3-4, le retour refuse le '
            'dit', (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          final NavigateurSimule navigateur = NavigateurSimule.installer(
            tester,
          );
          RetourFermeFeuille.installer();
          RetourFermeFeuille.gardeContextes = true;
          RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => false;
          addTearDown(() {
            RetourFermeFeuille.gardeContextes = false;
            RetourFermeFeuille.adresseVenueDAilleurs =
                historique.adresseVenueDAilleurs;
            RetourFermeFeuille.desinstaller();
          });
          final GoRouter r = await _enseignantAvecBureau(
            tester,
            taille,
            langue,
          );
          r.go(_bureau);
          await tester.pumpAndSettle();
          // L'avis d'entree dans le bureau (H19-E) part.
          await tester.pump(const Duration(seconds: 7));
          await tester.pumpAndSettle();
          expect(await navigateur.retour(), isTrue);
          await tester.pumpAndSettle();
          expect(find.text(t.nav.espaces.dans.bureau), findsOneWidget);
          debugPrint(
            'PNG ${await capturerVue(tester, nom('s34_retour_refuse'))}',
          );
        });
      }
    }
  });
}
