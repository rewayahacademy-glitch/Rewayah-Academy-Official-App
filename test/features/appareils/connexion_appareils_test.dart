// Connexion des appareils de la famille : une panne, un test. Sur le VRAI
// routeur et par des gestes, a 390 et a 1440.
//
// A. L'enfant : la tablette se souvient de lui apres une deconnexion, s'ouvre
//    sur « Qui apprend aujourd'hui ? », et le tuteur connecte avec son compte
//    sur cette tablette peut la donner a l'enfant d'un geste.
// B et C. L'adulte qui suit lui-meme les cours : le chemin d'un autre appareil
//    se trouve partout ou il le cherche, mene droit a la connexion (jamais au
//    questionnaire d'inscription) et arrive dans son espace d'eleve.

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/lecteur_qr.dart';
import 'package:rewayah_academy/core/appairage/profils_locaux.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/appairage/service_enfant.dart';
import 'package:rewayah_academy/core/appairage/statut_code_appairage.dart';
import 'package:rewayah_academy/core/cache/db/app_database.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/deconnexion.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/qr_lien.dart';
import 'package:rewayah_academy/features/appareils/liste_appareils_eleve.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/ordre_entree.dart';
import 'package:rewayah_academy/features/eleve_connexion/eleve_connexion_page.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart'
    show clefQuestionnaire;
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_page.dart';

import '../../fixtures/tuteur/faux_classes_foyer.dart';
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart'
    show Valeur, accueilDemo, surchargesAccueilAdulte;
import 'faux_appareils.dart';
import 'faux_statut_code.dart';

/// Le compte connecte de `sessionActive(AppRole.guardian)`.
const String _moi = 'p-guardian';

const Size _telephone = Size(390, 844);
const Size _ordinateur = Size(1440, 900);

const ProfilLocal _amina = ProfilLocal(
  id: 'e1',
  prenom: 'Amina',
  identifiantImmuable: '',
);

const EleveDuFoyer _adulte = EleveDuFoyer(
  id: _moi,
  prenom: 'Bocar',
  identifiantImmuable: 'STUD-TIT-000001',
  mode: InterfaceMode.standard,
  camera: CameraPolicy.forbidden,
);

/// Le lien que l'autre appareil de l'adulte ouvre (ecrit en toutes lettres :
/// c'est ce qu'un QR deja montre contient).
const String _lienMesCours =
    '/connexion?mode=connexion&retour=%2Feleve%2Fadulte';

void _oublierTout() {
  for (final String clef in <String>[
    clefCompteConnu,
    clefQuestionnaire,
    'rewayah.entree.appareil_eleve',
    'rewayah.entree.espace_eleve',
  ]) {
    effacerMemoireAppareil(clef);
  }
}

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await stabiliser(tester);
}

String _chemin(GoRouter r) => Uri.parse(lieu(r)).path;

List<Override> _appareil({FauxProfilsLocaux? profils, ServiceEnfant? enfant}) =>
    <Override>[
      profilsLocauxProvider.overrideWithValue(profils ?? FauxProfilsLocaux()),
      stockageSecuriseProvider.overrideWithValue(FauxStockageSecurise()),
      serviceEnfantProvider.overrideWithValue(enfant ?? FauxEnfantOuverture()),
      lecteurQrDisponibleProvider.overrideWithValue(false),
    ];

/// L'adulte titulaire, eleve autonome, inscrit [usage].
List<Override> _adulteEleve({UsageTitulaire usage = UsageTitulaire.famille}) =>
    <Override>[
      ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
      portCapaciteEleveProvider.overrideWithValue(
        const PortCapaciteEleveFactice(autonomes: <String>{_moi}),
      ),
      usageTitulaireProvider.overrideWith((_, String _) async => usage),
    ];

/// L'application sur son vrai routeur, avec ses propres faux.
Future<GoRouter> _monter(
  WidgetTester tester,
  String? depart, {
  SourceSession? source,
  Size taille = _telephone,
  FauxServiceAppairage? appairage,
  PortClassesFoyer classes = const ClassesFoyerIndisponible(),
  List<Override> surcharges = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          source ?? FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: appairage,
        ),
        portClassesFoyerProvider.overrideWithValue(classes),
        ...surcharges,
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  if (depart != null) {
    routeur.go(depart);
    await stabiliser(tester);
  }
  return routeur;
}

FauxServiceAppairage _foyerDeLAdulte() =>
    FauxServiceAppairage()..elevesRendus = <EleveDuFoyer>[_adulte];

void main() {
  setUp(_oublierTout);
  tearDown(_oublierTout);

  group('A. L appareil de l enfant', () {
    test('se deconnecter ne fait pas oublier a la tablette les eleves que le '
        'tuteur y a connectes', () async {
      final AppDatabase base = AppDatabase.surExecuteur(
        NativeDatabase.memory(),
      );
      addTearDown(base.close);
      final ProfilsLocaux profils = ProfilsLocauxDrift(base);
      await profils.enregistrer(_amina);

      await viderTablesDeLaPersonne(base);

      expect(
        (await profils.lister()).map((ProfilLocal p) => p.prenom),
        <String>['Amina'],
      );
    });

    for (final Size taille in <Size>[_telephone, _ordinateur]) {
      testWidgets('apres la sortie de l enfant, la tablette montre le choix du '
          'profil, pas la connexion par e-mail (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        final SourcePilotee source = SourcePilotee(
          const SessionState.chargement(),
        );
        addTearDown(source.fermer);
        final GoRouter routeur = await _monter(
          tester,
          null,
          source: source,
          taille: taille,
          surcharges: _appareil(
            profils: FauxProfilsLocaux()..profils = <ProfilLocal>[_amina],
          ),
        );
        source.emettre(sessionActive(AppRole.student));
        await stabiliser(tester);
        expect(_chemin(routeur), startsWith(Routes.eleve));

        source.emettre(const SessionState.deconnecte());
        await stabiliser(tester);
        expect(_chemin(routeur), Routes.connexionEleve);
        expect(find.byKey(EleveConnexionPage.carteKey('e1')), findsOneWidget);

        // Reouverte plus tard sur sa racine : la meme page.
        routeur.go(Routes.racine);
        await stabiliser(tester);
        expect(_chemin(routeur), Routes.connexionEleve);
        expect(tester.takeException(), isNull);

        // Le tuteur garde sa porte : la connexion, sans revenir ici.
        await _taper(tester, find.byKey(EleveConnexionPage.tuteurKey));
        expect(_chemin(routeur), Routes.connexion);
        expect(find.byType(ConnexionPage), findsOneWidget);
      });
    }

    testWidgets('la page qu un adulte voulait ouvrir le suit jusqu a sa '
        'connexion', (WidgetTester tester) async {
      ecrireMemoireAppareil('rewayah.entree.appareil_eleve', '1');
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        Routes.tuteurFoyer,
        source: source,
        surcharges: _appareil(
          profils: FauxProfilsLocaux()..profils = <ProfilLocal>[_amina],
        ),
      );
      expect(_chemin(routeur), Routes.connexionEleve);
      await _taper(tester, find.byKey(EleveConnexionPage.tuteurKey));
      final Uri adresse = Uri.parse(lieu(routeur));
      expect(adresse.path, Routes.connexion);
      expect(adresse.queryParameters['retour'], Routes.tuteurFoyer);
    });

    testWidgets('sans plus aucun eleve connu, l appareil redevient ordinaire : '
        'une seule fois la saisie du code, puis la connexion', (
      WidgetTester tester,
    ) async {
      ecrireMemoireAppareil('rewayah.entree.appareil_eleve', '1');
      ecrireMemoireAppareil(clefCompteConnu, '1');
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        null,
        source: source,
        surcharges: _appareil(),
      );
      expect(_chemin(routeur), Routes.connexionEleveCode);
      routeur.go(Routes.racine);
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.connexion);
    });

    testWidgets('un adulte qui ouvre ensuite sa session reprend la connexion '
        'ordinaire', (WidgetTester tester) async {
      ecrireMemoireAppareil('rewayah.entree.appareil_eleve', '1');
      final SourcePilotee source = SourcePilotee(
        const SessionState.chargement(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        null,
        source: source,
        surcharges: _appareil(),
      );
      source.emettre(sessionActive(AppRole.guardian));
      await stabiliser(tester);
      source.emettre(const SessionState.deconnecte());
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.connexion);
    });

    testWidgets('« Connecter l appareil d un eleve » sur une tablette deja '
        'connectee mene droit aux prenoms, sans parler de code', (
      WidgetTester tester,
    ) async {
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        adresseConnexionDemandee,
        source: source,
        surcharges: _appareil(
          profils: FauxProfilsLocaux()..profils = <ProfilLocal>[_amina],
        ),
      );
      await _taper(tester, find.text(t.connexion.appareilEleve));
      expect(find.text(t.connexion.feuilleAppareil.pourQui), findsNothing);
      expect(_chemin(routeur), Routes.connexionEleve);
      expect(find.byKey(EleveConnexionPage.carteKey('e1')), findsOneWidget);
    });

    for (final Size taille in <Size>[_telephone, _ordinateur]) {
      testWidgets('une tablette neuve s ouvre sur l inscription : le chemin de '
          'l eleve y est (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        final SourcePilotee source = SourcePilotee(
          const SessionState.deconnecte(),
        );
        addTearDown(source.fermer);
        final GoRouter routeur = await _monter(
          tester,
          Routes.racine,
          source: source,
          taille: taille,
          surcharges: _appareil(),
        );
        expect(find.byType(QuestionnairePage), findsOneWidget);
        await _taper(
          tester,
          find.byKey(const Key('questionnaire-appareil-eleve')),
        );
        await _taper(tester, find.text(t.connexion.feuilleAppareil.saisir));
        expect(_chemin(routeur), Routes.connexionEleveCode);
        expect(tester.takeException(), isNull);
      });
    }

    test('la liste du tuteur dit quel appareil c est, jamais deux fois '
        '« Navigateur web »', () {
      final String source = File('lib/core/appairage/service_enfant.dart')
          .readAsStringSync();
      expect(source, isNot(contains("return 'web'")));
      expect(libellePlateforme('ios'), t.appareils.plateforme.ios);
    });
  });

  group('A. Le tuteur tient deja l appareil de l enfant', () {
    late SourcePilotee source;
    late FauxProfilsLocaux profils;
    late FauxEnfantOuverture enfant;
    late FauxStatutCode statut;

    Future<GoRouter> monter(
      WidgetTester tester, {
      Size taille = _telephone,
      ServiceEnfant? service,
      bool sortieImpossible = false,
    }) async {
      source = SourcePilotee(sessionActive(AppRole.guardian));
      addTearDown(source.fermer);
      profils = FauxProfilsLocaux();
      enfant = FauxEnfantOuverture()
        ..reponse = const AppairageReussi(
          profilId: 'e1',
          prenom: 'Amina',
          jetonAppareil: 'jeton-e1',
        );
      statut = FauxStatutCode();
      final FauxServiceAppairage appairage = FauxServiceAppairage()
        ..elevesRendus = <EleveDuFoyer>[eleveDeTest()]
        ..code = CodeAppairage(
          code: 'AB23CD',
          expireA: DateTime.now().add(const Duration(minutes: 10)),
        );
      return _monter(
        tester,
        Routes.appairerPour('e1'),
        source: source,
        taille: taille,
        appairage: appairage,
        surcharges: <Override>[
          ..._appareil(profils: profils, enfant: service ?? enfant),
          portStatutCodeAppairageProvider.overrideWithValue(statut),
          deconnexionProvider.overrideWithValue(
            Deconnexion(
              auth: FauxServiceAuth(),
              rapportsRestants: () async => 0,
              viderAppareil: () async {
                if (sortieImpossible) throw StateError('base verrouillee');
              },
              remiseAZero: () =>
                  source.emettre(const SessionState.deconnecte()),
            ),
          ),
        ],
      );
    }

    final Finder lien = find.byKey(
      const ValueKey<String>('emetteur-cet-appareil'),
    );

    for (final Size taille in <Size>[_telephone, _ordinateur]) {
      testWidgets('un geste : son compte se ferme et l enfant voit son prenom '
          '(${taille.width.toInt()})', (WidgetTester tester) async {
        final GoRouter routeur = await monter(tester, taille: taille);
        await _taper(tester, lien);
        // La question dit que le compte du tuteur se ferme, avant tout geste.
        expect(enfant.codesRecus, isEmpty);
        expect(
          find.textContaining('Votre compte se ferme sur cet appareil'),
          findsOneWidget,
        );
        await _taper(tester, find.text('Connecter ici'));
        expect(enfant.codesRecus, <String>['AB23CD']);
        expect(profils.profils.single.id, 'e1');
        expect(_chemin(routeur), Routes.connexionEleve);
        expect(find.byKey(EleveConnexionPage.carteKey('e1')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('deux enfants de suite : la page du second repart de zero', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monter(tester);
      statut.statutRendu = StatutCode.consomme;
      await tester.pump(const Duration(seconds: 3));
      await stabiliser(tester);
      expect(find.text(t.appareils.emetteur.confirme.titre), findsOneWidget);
      statut.statutRendu = StatutCode.actif;
      routeur.go(Routes.appairerPour('e2'));
      await stabiliser(tester);
      expect(find.text(t.appareils.emetteur.confirme.titre), findsNothing);
      expect(find.text(t.appareils.emetteur.codeManuel), findsOneWidget);
    });

    testWidgets('renoncer ne touche a rien', (WidgetTester tester) async {
      final GoRouter routeur = await monter(tester);
      await _taper(tester, lien);
      await _taper(tester, find.text(t.commun.annuler));
      expect(enfant.codesRecus, isEmpty);
      expect(_chemin(routeur), Routes.appairerPour('e1'));
    });

    testWidgets(
      'un refus du serveur laisse le tuteur connecte et dit la cause',
      (WidgetTester tester) async {
        final GoRouter routeur = await monter(
          tester,
          service: _EnfantRefuse(MotifRefusAppairage.horsLigne),
        );
        await _taper(tester, lien);
        await _taper(tester, find.text('Connecter ici'));
        expect(_chemin(routeur), Routes.appairerPour('e1'));
        expect(profils.profils, isEmpty);
        expect(
          find.textContaining(t.eleveConnexion.refus.horsLigne),
          findsOneWidget,
        );
        expect(lireMemoireAppareil('rewayah.entree.appareil_eleve'), isNull);
      },
    );

    testWidgets('une sortie impossible se dit : l appareil est pret, le compte '
        'est encore ouvert', (WidgetTester tester) async {
      await monter(tester, sortieImpossible: true);
      await _taper(tester, lien);
      await _taper(tester, find.text('Connecter ici'));
      expect(
        find.textContaining('votre compte y est encore ouvert'),
        findsOneWidget,
      );
    });

    testWidgets('l attente se voit, un second appui ne relance rien', (
      WidgetTester tester,
    ) async {
      final Completer<void> verrou = Completer<void>();
      final _EnfantLent lent = _EnfantLent(verrou);
      await monter(tester, service: lent);
      await _taper(tester, lien);
      await _taper(tester, find.text('Connecter ici'));
      expect(find.text('Connexion de cet appareil'), findsOneWidget);
      await tester.tap(lien, warnIfMissed: false);
      await stabiliser(tester);
      expect(lent.appels, 1);
      verrou.complete();
      await stabiliser(tester);
    });
  });

  group('B et C. L adulte qui suit lui-meme les cours', () {
    for (final Size taille in <Size>[_telephone, _ordinateur]) {
      testWidgets('« Appareils du foyer » de l adulte seul : son nom et le '
          'chemin, jamais « Aucun profil eleve » (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          Routes.tuteurFoyerAppareils,
          taille: taille,
          appairage: _foyerDeLAdulte(),
          surcharges: _adulteEleve(),
        );
        expect(find.text(t.appareils.foyer.videTitre), findsNothing);
        expect(find.text('Bocar (vous)'), findsOneWidget);
        await _taper(tester, find.text('Bocar (vous)'));
        expect(find.byKey(const Key('autreAppareil.qr')), findsOneWidget);
        expect(find.byType(QrLien), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('la page de ses appareils montre ce chemin, pas une liste '
          'vide ni un code refuse (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        final FauxServiceAppairage appairage = _foyerDeLAdulte();
        await _monter(
          tester,
          Routes.ficheEleveSousPage(_moi, 'appareils'),
          taille: taille,
          appairage: appairage,
          surcharges: _adulteEleve(),
        );
        expect(find.text(t.appareils.eleve.videTitre), findsNothing);
        expect(find.byKey(const Key('autreAppareil.qr')), findsOneWidget);
        expect(appairage.codesDemandes, isEmpty);
        expect(tester.takeException(), isNull);
      });

      testWidgets('son Compte, le seul endroit de l adulte inscrit pour lui, '
          'porte le lien (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          Routes.compteConnexion,
          taille: taille,
          surcharges: _adulteEleve(usage: UsageTitulaire.moi),
        );
        await _taper(tester, find.text(t.tuteur.accueil.autreAppareil));
        expect(find.byKey(const Key('autreAppareil.qr')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('sans classe encore, son accueil porte deja le lien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        Routes.tuteurAccueil,
        appairage: _foyerDeLAdulte(),
        classes: FauxClassesFoyer(classes: const <ClasseFoyer>[]),
        surcharges: _adulteEleve(),
      );
      expect(find.text(t.tuteur.accueil.autreAppareil), findsOneWidget);
    });

    testWidgets('la feuille de « Connecter l appareil d un eleve » lui dit de '
        'se connecter avec son adresse', (WidgetTester tester) async {
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      await _monter(
        tester,
        adresseConnexionDemandee,
        source: source,
        surcharges: _appareil(),
      );
      await _taper(tester, find.text(t.connexion.appareilEleve));
      expect(
        find.textContaining('Vous suivez vous-même les cours'),
        findsOneWidget,
      );
    });

    testWidgets('le lien ouvert sur un appareil neuf mene a la connexion, pas '
        'au questionnaire', (WidgetTester tester) async {
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        _lienMesCours,
        source: source,
      );
      expect(_chemin(routeur), Routes.connexion);
      expect(find.byType(ConnexionPage), findsOneWidget);
    });

    testWidgets('le parent qui apprend aussi arrive dans SON espace d eleve, '
        'meme quand Google ou le lien du courriel ont perdu l adresse', (
      WidgetTester tester,
    ) async {
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        _lienMesCours,
        source: source,
        surcharges: _adulteEleve(),
      );
      // Google ramene a la racine : le `retour` de l'adresse n'y est plus.
      routeur.go(Routes.racine);
      await stabiliser(tester);
      source.emettre(sessionActive(AppRole.guardian));
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.eleveAdulte);

      // L'accueil de la famille lui reste ouvert, sans renvoi.
      routeur.go(Routes.tuteurAccueil);
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.tuteurAccueil);
    });

    testWidgets('un tuteur qui ne suit pas les cours arrive a son accueil, '
        'jamais a « acces refuse »', (WidgetTester tester) async {
      final SourcePilotee source = SourcePilotee(
        const SessionState.deconnecte(),
      );
      addTearDown(source.fermer);
      final GoRouter routeur = await _monter(
        tester,
        _lienMesCours,
        source: source,
        surcharges: <Override>[
          portCapaciteEleveProvider.overrideWithValue(
            const PortCapaciteEleveFactice(),
          ),
        ],
      );
      source.emettre(sessionActive(AppRole.guardian));
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.tuteurAccueil);
    });
  });
}

/// Un appairage que le serveur refuse.
class _EnfantRefuse extends FauxEnfantOuverture {
  _EnfantRefuse(this.motif);

  final MotifRefusAppairage motif;

  @override
  Future<AppairageReussi> appairer({
    required String code,
    required String empreinteAppareil,
    required String plateforme,
    String? reference,
  }) async => throw AppairageRefuse(motif);
}

/// Un appairage qui attend le serveur.
class _EnfantLent extends FauxEnfantOuverture {
  _EnfantLent(this.verrou);

  final Completer<void> verrou;
  int appels = 0;

  @override
  Future<AppairageReussi> appairer({
    required String code,
    required String empreinteAppareil,
    required String plateforme,
    String? reference,
  }) async {
    appels++;
    await verrou.future;
    return super.appairer(
      code: code,
      empreinteAppareil: empreinteAppareil,
      plateforme: plateforme,
    );
  }
}
