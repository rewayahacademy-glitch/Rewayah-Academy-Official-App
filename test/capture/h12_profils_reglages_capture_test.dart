// Captures de H12 PROFILS-REGLAGES (directeur, 18/12/2026 : « permettre aux
// gens de modifier leurs infos en toute securite ») : les Informations
// personnelles avec une demande de changement d'adresse en attente, la feuille
// « Changer d'adresse de connexion », Connexion et securite avec « Deconnecter
// mes autres appareils », et le Compte commun de la direction avec ses deux
// nouvelles lignes. 390x844 @3, 1280x800 @1 et 1440x900 @1, en francais et en
// arabe, sur le vrai routeur.
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
// Mode d'emploi : `test/capture/LISEZ-MOI.md`. Donnees : fixtures isolees.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/capacites/port_securite_compte.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/compte/feuille_courriel.dart';
import 'package:rewayah_academy/features/compte/informations_page.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';
import 'package:rewayah_academy/features/compte/securite_page.dart';

import '../features/compte/support_compte.dart';
import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart';
import '../support/harnais.dart';
import 'outil_capture.dart' hide stabiliser;

/// Une identite adulte qui entre par lien recu par courriel.
class _Identite implements PortIdentiteTitulaire {
  _Identite({this.enAttente});

  final String? enAttente;

  @override
  Future<IdentiteTitulaire> lire() async => IdentiteTitulaire(
    prenom: 'Titulaire',
    nom: 'Foyer A',
    courriel: 'titulaire.a@exemple.test',
    methodeConnexion: MethodeConnexion.lienCourriel,
    statut: AccountStatus.active,
    courrielEnAttente: enAttente,
    courrielDemandeLe: enAttente == null ? null : DateTime(2026, 12, 18, 9, 30),
  );

  @override
  Future<void> modifier({String? prenom, String? nom}) async {}
}

/// Le service d'authentification, qui ne repond pas pendant la capture.
class _Securite implements PortSecuriteCompte {
  @override
  Future<DemandeCourriel> demanderChangementCourriel(String nouvelle) =>
      Future<DemandeCourriel>.value(DemandeCourriel(nouvelle: nouvelle));

  @override
  Future<void> fermerAutresSessions() async {}
}

Future<void> _monter(
  WidgetTester tester, {
  required String depart,
  required SessionState session,
  required PortIdentiteTitulaire identite,
}) async {
  final FauxServiceAppairage appairage = FauxServiceAppairage()
    ..elevesRendus = FoyersFictifs.foyerA;
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(session),
          appairage: appairage,
        ),
        ...surchargesCompte(identite: identite),
        peutPoserMaPhotoProvider.overrideWith((Ref _) async => true),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        portSecuriteCompteProvider.overrideWithValue(_Securite()),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await stabiliser(tester);
}

void main() {
  group('Capture : H12 PROFILS-REGLAGES', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });

    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    final List<String> ecrans = <String>[
      'informations_attente',
      'feuille_courriel',
      'securite',
      'compte_direction',
    ];

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final String nom in ecrans) {
        for (final (Size taille, double densite) in <(Size, double)>[
          (const Size(390, 844), 3),
          (const Size(1280, 800), 1),
          (const Size(1440, 900), 1),
        ]) {
          final String format =
              '${taille.width.toInt()}x${taille.height.toInt()}@${densite.toInt()}';
          testWidgets('$format, $nom, ${langue.languageCode}', (
            WidgetTester tester,
          ) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            fixerVueCapture(
              tester,
              taille,
              densite,
              zoneSure: densite == 3
                  ? const EdgeInsets.only(top: 47, bottom: 34)
                  : EdgeInsets.zero,
            );
            switch (nom) {
              case 'informations_attente':
                await _monter(
                  tester,
                  depart: Routes.compteTuteurSousPage('informations'),
                  session: sessionActive(AppRole.guardian),
                  identite: _Identite(enAttente: 'nouvelle.a@exemple.test'),
                );
                expect(
                  find.byKey(InformationsComptePage.attenteKey),
                  findsOneWidget,
                );
                expect(
                  find.byKey(InformationsComptePage.renvoyerKey),
                  findsOneWidget,
                );
              case 'feuille_courriel':
                await _monter(
                  tester,
                  depart: Routes.compteTuteurSousPage('informations'),
                  session: sessionActive(AppRole.guardian),
                  identite: _Identite(),
                );
                final Finder changer = find.byKey(
                  InformationsComptePage.changerCourrielKey,
                );
                await tester.ensureVisible(changer);
                await stabiliser(tester);
                await tester.tap(changer);
                await stabiliser(tester);
                await tester.enterText(
                  find.byKey(FeuilleCourriel.champKey),
                  'nouvelle.a@exemple.test',
                );
                await stabiliser(tester);
                expect(find.byKey(FeuilleCourriel.envoyerKey), findsOneWidget);
              case 'securite':
                await _monter(
                  tester,
                  depart: Routes.compteTuteurSousPage('securite'),
                  session: sessionActive(AppRole.guardian),
                  identite: _Identite(),
                );
                expect(
                  find.byKey(SecuriteComptePage.fermerAutresKey),
                  findsOneWidget,
                );
              case 'compte_direction':
                await _monter(
                  tester,
                  depart: Routes.compte,
                  session: sessionActive(AppRole.admin),
                  identite: _Identite(),
                );
                final Finder ligne = find.byKey(cleLigneInformationsCompte);
                await tester.ensureVisible(ligne);
                await stabiliser(tester);
                expect(ligne, findsOneWidget);
                expect(find.byKey(cleLigneConnexionCompte), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
            debugPrint(
              'PNG ${await capturer(tester, 'h12_${nom}_${format}_${langue.languageCode}')}',
            );
          });
        }
      }
    }
  });
}
