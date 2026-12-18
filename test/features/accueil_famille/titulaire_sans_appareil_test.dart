// TITULAIRE-SANS-APPAREIL (directeur, 11/11/2026, relaye par le pilote) : sur
// l'Accueil famille, « Aucun appareil prêt » ne s'affiche JAMAIS pour le profil
// du titulaire (celui dont l'identifiant est celui de son compte) : ni bandeau
// d'alerte, ni lumiere rouge « acces bloque ». Un lien discret et facultatif,
// « Utiliser un autre appareil », ouvre une feuille : le titulaire se connecte
// a son propre compte sur l'autre appareil, sans code (AUTRE-PROFIL-ELEVE,
// garde-cap, 12/11/2026 : le serveur refuse d'appairer un compte tuteur, la
// page d'appairage disait « Profil eleve introuvable »). Le profil d'un enfant
// garde son alerte et son appairage. Garde : ces tests echouent si l'alerte
// revient pour le titulaire, ou si un code est demande pour lui.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/push/port_push.dart' show EtatInstallation;
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/halo_lumiere.dart' show NatureHalo;
import 'package:rewayah_academy/core/widgets/lumiere_autour.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart';
import 'package:rewayah_academy/features/accueil_famille/bandeau_blocage.dart';
import 'package:rewayah_academy/features/accueil_famille/feuille_autre_appareil.dart';
import 'package:rewayah_academy/features/installer/installer_page.dart';

import '../../capture/outil_capture.dart'
    show
        cadreCapture,
        capturerVue,
        chargerPolicesDuDepot,
        masquerRubanDebug,
        sautSansCapture;
import '../../fixtures/tuteur/faux_classes_foyer.dart';
import '../../fixtures/tuteur/faux_seances_famille.dart';
import '../../router/support_routeur.dart';
import '../../support/demo/adulte_demo.dart';
import '../../support/harnais.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart'
    show Valeur, accueilDemo, surchargesAccueilAdulte;
import '../installer/fausse_installation.dart';

/// Le profil eleve du titulaire : l'identifiant de son propre compte.
const String _titulaireId = 'p-guardian';
const String _enfantId = 'enfant-1';

/// Le titulaire passe en tete du tri par prenom (« Aaron »), l'enfant en
/// second (« Zoe ») : le profil retenu par defaut est celui du titulaire.
const EleveDuFoyer _titulaire = EleveDuFoyer(
  id: _titulaireId,
  prenom: 'Aaron',
  identifiantImmuable: 'STUD-TIT-000001',
  mode: InterfaceMode.standard,
  camera: CameraPolicy.forbidden,
);

const EleveDuFoyer _enfant = EleveDuFoyer(
  id: _enfantId,
  prenom: 'Zoe',
  identifiantImmuable: 'STUD-ENF-000001',
  mode: InterfaceMode.enfant,
  camera: CameraPolicy.forbidden,
);

FauxServiceAppairage _appairage = FauxServiceAppairage();

Future<GoRouter> _monter(
  WidgetTester tester, {
  bool autonome = true,
  Size taille = const Size(390, 844),
  double echelle = 1,
  TextDirection direction = TextDirection.ltr,
  ThemeMode theme = ThemeMode.light,
  String depart = Routes.tuteurAccueil,
  UsageTitulaire usage = UsageTitulaire.famille,
  // H14-C : l'appareil simule (par defaut, celui des tests : aucun lien
  // d'installation).
  List<Override> surcharges = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FauxServiceAppairage appairage = _appairage = FauxServiceAppairage()
    ..elevesRendus = const <EleveDuFoyer>[_titulaire, _enfant]
    ..appareilsRendus = <AppareilAppaire>[];
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: appairage,
        ),
        ...surchargesAccueilAdulte(
          accueil: Valeur(accueilDemo()),
          historique: Valeur(DonneesAdulteDemo.historiqueSeances()),
        ),
        portCapaciteEleveProvider.overrideWithValue(
          PortCapaciteEleveFactice(
            autonomes: autonome ? <String>{_titulaireId} : <String>{},
          ),
        ),
        usageTitulaireProvider.overrideWith((Ref _, String _) async => usage),
        portSeancesFamilleProvider.overrideWithValue(FauxSeancesFamille()),
        portClassesFoyerProvider.overrideWithValue(
          FauxClassesFoyer(
            classes: <ClasseFoyer>[
              ClasseFoyer(eleveId: _titulaireId, classe: classeFictive()),
              ClasseFoyer(eleveId: _enfantId, classe: classeFictive()),
            ],
          ),
        ),
        ...surcharges,
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                darkTheme: AppTheme.pour(
                  InterfaceMode.standard,
                  Brightness.dark,
                ),
                themeMode: theme,
                locale: AppLocale.fr.flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: (BuildContext c, Widget? app) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: TextScaler.linear(echelle)),
                  child: Directionality(textDirection: direction, child: app!),
                ),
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
  return routeur;
}

Future<void> _choisir(WidgetTester tester, String prenom) async {
  await tester.tap(
    find.descendant(
      of: find.byType(SelecteurProfils),
      matching: find.textContaining(prenom),
    ),
  );
  await stabiliser(tester);
}

Finder get _lien => find.byKey(AccueilFamillePage.autreAppareilKey);

/// Aucune lumiere rouge (urgente) autour d'une tuile de l'Accueil.
void _aucuneLumiereRouge(WidgetTester tester) {
  for (final LumiereAutour l in tester.widgetList<LumiereAutour>(
    find.byType(LumiereAutour),
  )) {
    expect(l.nature, isNot(NatureHalo.urgent));
  }
}

void main() {
  group('Le titulaire sans appareil jumele : jamais d alerte', () {
    testWidgets('titulaire choisi : ni bandeau, ni alerte, ni lumiere rouge ; '
        'un lien discret ouvre la feuille, sans code', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      expect(find.byType(BandeauBlocage), findsNothing);
      expect(find.byKey(BandeauBlocage.cleAlerte), findsNothing);
      expect(
        find.text(t.tuteur.accueil.blocageAppareilTitre(prenom: 'Aaron')),
        findsNothing,
      );
      _aucuneLumiereRouge(tester);
      expect(_lien, findsOneWidget);
      expect(find.text(t.tuteur.accueil.autreAppareil), findsOneWidget);
      await tester.tap(_lien);
      await stabiliser(tester);
      expect(find.byType(CorpsAutreAppareil), findsOneWidget);
      expect(
        find.text(t.tuteur.accueil.autreAppareilFeuille.copier),
        findsOneWidget,
      );
      expect(lieu(routeur), Routes.tuteurAccueil);
      expect(_appairage.codesDemandes, isEmpty);
    });

    testWidgets('la page d appairage ne demande jamais de code pour le '
        'titulaire : elle montre comment se connecter', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: Routes.appairerPour(_titulaireId));
      expect(find.byType(CorpsAutreAppareil), findsOneWidget);
      expect(
        find.text(t.appareils.emetteur.erreur.horsFoyerTitre),
        findsNothing,
      );
      expect(_appairage.codesDemandes, isEmpty);
    });

    testWidgets('la page d appairage d un enfant demande son code, comme '
        'avant', (WidgetTester tester) async {
      await _monter(tester, depart: Routes.appairerPour(_enfantId));
      expect(find.byType(CorpsAutreAppareil), findsNothing);
      expect(_appairage.codesDemandes, <String>[_enfantId]);
    });

    testWidgets('meme sans la capacite « eleve autonome » : l identifiant du '
        'profil decide, jamais le role', (WidgetTester tester) async {
      await _monter(tester, autonome: false);
      expect(find.byType(BandeauBlocage), findsNothing);
      expect(find.byKey(BandeauBlocage.cleAlerte), findsNothing);
      _aucuneLumiereRouge(tester);
      expect(_lien, findsOneWidget);
    });

    testWidgets('le profil d un enfant garde son alerte, sans le lien', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await _choisir(tester, 'Zoe');
      expect(find.byType(BandeauBlocage), findsOneWidget);
      expect(
        find.text(t.tuteur.accueil.blocageAppareilTitre(prenom: 'Zoe')),
        findsOneWidget,
      );
      expect(_lien, findsNothing);
      // Et revenu au titulaire : l'alerte repart, le lien revient.
      await _choisir(tester, 'Aaron');
      expect(find.byType(BandeauBlocage), findsNothing);
      expect(_lien, findsOneWidget);
    });
  });

  // H14-C (directeur, 18/12/2026 : « sans oublier les élèves/famille ») : le
  // lien « Installer l'application sur ce téléphone », fixe avec la rangee,
  // sous « Utiliser un autre appareil » ; cache dans l'application installee.
  group('H14-C : le lien d installation sur l accueil de la famille', () {
    Finder lienInstaller() => find.byKey(LienInstallerApplication.cle);

    testWidgets('iPhone dans Safari : sous « Utiliser un autre appareil », '
        'avant le contenu ; il mene a /installer', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        surcharges: <Override>[appareil()],
      );
      expect(lienInstaller(), findsOneWidget);
      expect(
        tester.getTopLeft(lienInstaller()).dy,
        greaterThan(tester.getBottomLeft(_lien).dy - 1),
      );
      expect(
        tester.getTopLeft(lienInstaller()).dy,
        lessThan(tester.getTopLeft(find.byKey(AccueilFamillePage.corpsKey)).dy),
      );
      await tester.tap(lienInstaller());
      await stabiliser(tester);
      expect(lieu(routeur), Routes.installer);
      expect(find.byType(InstallerPage), findsOneWidget);
    });

    testWidgets('le profil d un enfant en alerte : l alerte reste en tete, '
        'le lien s efface comme « Utiliser un autre appareil »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, surcharges: <Override>[appareil()]);
      await _choisir(tester, 'Zoe');
      expect(find.byType(BandeauBlocage), findsOneWidget);
      expect(lienInstaller(), findsNothing);
      await _choisir(tester, 'Aaron');
      expect(lienInstaller(), findsOneWidget);
    });

    testWidgets('ouverte depuis l ecran d accueil, ou sur ordinateur : rien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        surcharges: <Override>[appareil(lu: EtatInstallation.ouverte)],
      );
      expect(_lien, findsOneWidget);
      expect(lienInstaller(), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _monter(
        tester,
        taille: const Size(1440, 900),
        surcharges: <Override>[
          appareil(lu: EtatInstallation.proposable, mobile: false),
        ],
      );
      expect(_lien, findsOneWidget);
      expect(lienInstaller(), findsNothing);
    });
  });

  // H14-C, captures R3 : CAPTURE_DIR=docs/current/captures/E2E/h14-liens
  // flutter test --no-pub
  //   test/features/accueil_famille/titulaire_sans_appareil_test.dart
  //   --plain-name 'captures H14-C'
  group('captures H14-C', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    testWidgets('famille 390 iPhone', (WidgetTester tester) async {
      await _monter(tester, surcharges: <Override>[appareil()]);
      await capturerVue(tester, '05-famille-390-iphone');
      await tester.pumpWidget(const SizedBox());
    });
    // 1280 : un iPad a l'horizontale (Safari).
    testWidgets('famille 1280 iPad', (WidgetTester tester) async {
      await _monter(
        tester,
        taille: const Size(1280, 900),
        surcharges: <Override>[appareil()],
      );
      expect(find.byKey(LienInstallerApplication.cle), findsOneWidget);
      await capturerVue(tester, '05-famille-1280-ipad');
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets('famille 1440 ordinateur', (WidgetTester tester) async {
      await _monter(
        tester,
        taille: const Size(1440, 900),
        surcharges: <Override>[
          appareil(lu: EtatInstallation.proposable, mobile: false),
        ],
      );
      await capturerVue(tester, '06-famille-1440-ordinateur');
      await tester.pumpWidget(const SizedBox());
    });
  });

  // Captures R3 (avant / apres), 390 et 1440, titulaire puis enfant.
  group('captures R3 : titulaire sans appareil', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String taille, Size dim) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1440', const Size(1440, 900)),
    ]) {
      for (final (String th, ThemeMode theme) in <(String, ThemeMode)>[
        ('clair', ThemeMode.light),
        ('sombre', ThemeMode.dark),
      ]) {
        testWidgets('titulaire puis enfant, $taille $th', (
          WidgetTester tester,
        ) async {
          await _monter(tester, taille: dim, theme: theme);
          await capturerVue(tester, 'titulaire-$taille-$th-1-titulaire');
          await _choisir(tester, 'Zoe');
          await capturerVue(tester, 'titulaire-$taille-$th-2-enfant');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
