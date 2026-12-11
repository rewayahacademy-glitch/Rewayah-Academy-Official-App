// C4 CANDIDATS (directeur, 03/12/2026 : « le guide est caché ») : la carte du
// guide en tête de l'onglet Dossier, son état « Lu » / « Pas encore lu » servi
// par le serveur, et l'ouverture du guide comptée une fois.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/lecture_guide_supabase.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/candidature/carte_guide_candidat.dart';
import 'package:rewayah_academy/features/candidature/lettre/lettre_candidats_page.dart';
import 'package:rewayah_academy/features/candidature/lettre/port_lecture_guide.dart';
import 'package:rewayah_academy/features/candidature/lettre/port_lettre.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import 'faux_port_lettre.dart';

class _FauxLectureGuide implements PortLectureGuide {
  _FauxLectureGuide({this.lu = false, this.erreur});

  bool lu;
  final Exception? erreur;
  int ouvertures = 0;
  int lectures = 0;

  @override
  Future<EtatLectureGuide> etat() async {
    lectures++;
    if (erreur != null) throw erreur!;
    return EtatLectureGuide(lu: lu);
  }

  @override
  Future<EtatLectureGuide> marquerLu() async {
    ouvertures++;
    lu = true;
    return const EtatLectureGuide(lu: true);
  }
}

class _Candidat extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    profileId: 'p1',
    role: AppRole.teacher,
    accountStatus: AccountStatus.pendingKyc,
    lectureProfil: LectureProfil.presente,
  );
}

const String _accueil = '/accueil-test';

Future<void> _monter(
  WidgetTester tester, {
  required _FauxLectureGuide guide,
  LectureLettre? lettre,
  Size taille = const Size(390, 844),
  String depart = _accueil,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart,
      routes: <RouteBase>[
        GoRoute(
          path: _accueil,
          builder: (BuildContext _, GoRouterState _) => const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: CarteGuideCandidat(),
            ),
          ),
        ),
        GoRoute(
          path: Routes.lettreEnseignants,
          builder: (BuildContext _, GoRouterState _) =>
              const LettreCandidatsPage(),
        ),
      ],
      surcharges: <Override>[
        sessionProvider.overrideWith(_Candidat.new),
        portLectureGuideProvider.overrideWithValue(guide),
        portLettreProvider.overrideWithValue(FauxPortLettre(reponse: lettre)),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final g = t.guideCandidat;

  group('la carte', () {
    testWidgets('pas encore lu : la pastille le dit, « Lire le guide »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, guide: _FauxLectureGuide());
      expect(find.text(g.titre), findsOneWidget);
      expect(find.text(g.pasLu), findsOneWidget);
      expect(find.text(g.lire), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('lu : « Lu » et « Relire le guide »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, guide: _FauxLectureGuide(lu: true));
      expect(find.text(g.lu), findsOneWidget);
      expect(find.text(g.relire), findsOneWidget);
    });

    testWidgets('serveur sans la fonction : la carte reste, sans pastille', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        guide: _FauxLectureGuide(
          erreur: const CapaciteIndisponible(dependanceLectureGuide),
        ),
      );
      expect(find.byKey(CarteGuideCandidat.cle), findsOneWidget);
      expect(find.byKey(CarteGuideCandidat.clePastille), findsNothing);
      expect(find.text(g.lire), findsOneWidget);
    });

    testWidgets('le lien ouvre le guide, l ouverture est comptee une fois, '
        'la carte se relit', (WidgetTester tester) async {
      final _FauxLectureGuide guide = _FauxLectureGuide();
      await _monter(tester, guide: guide);
      await tester.tap(find.byKey(CarteGuideCandidat.cleLien));
      await tester.pumpAndSettle();
      expect(find.byKey(LettreCandidatsPage.cle), findsOneWidget);
      expect(guide.ouvertures, 1);
      // Revenir : la carte dit « Lu ».
      GoRouter.of(
        tester.element(find.byKey(LettreCandidatsPage.cle)),
      ).pop();
      await tester.pumpAndSettle();
      expect(find.text(g.lu), findsOneWidget);
      expect(guide.ouvertures, 1);
    });
  });

  group('la page du guide', () {
    testWidgets('accords manquants : aucune ouverture comptee', (
      WidgetTester tester,
    ) async {
      final _FauxLectureGuide guide = _FauxLectureGuide();
      await _monter(
        tester,
        guide: guide,
        depart: Routes.lettreEnseignants,
        lettre: const LectureLettre.refusee(
          raison: RaisonRefusLettre.accords,
          manques: <AccordManquant>[AccordManquant.contrat],
        ),
      );
      expect(find.byKey(LettreCandidatsPage.cleVerrou), findsOneWidget);
      expect(guide.ouvertures, 0);
    });
  });

  // Preuve visuelle (R3) : `CAPTURE_DIR=docs/current/captures/E2E`.
  group('captures du guide', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (Size taille, String s) in <(Size, String)>[
      (const Size(412, 915), '412x915'),
      (const Size(1280, 800), '1280x800'),
      (const Size(1440, 900), '1440x900'),
    ]) {
      testWidgets('guide $s', (WidgetTester tester) async {
        await _monter(
          tester,
          guide: _FauxLectureGuide(),
          taille: taille,
          depart: Routes.lettreEnseignants,
        );
        await capturerVue(tester, 'C4-CANDIDATS/guide-$s-fr');
      });
    }
  });

  group('l adaptateur', () {
    test('lit « lu » et la premiere lecture', () async {
      final LectureGuideSupabase port = LectureGuideSupabase.avecAppel(
        (String f) async => <String, dynamic>{
          'lu': f == fonctionMarquerGuide,
          'premiere_lecture': '2026-12-03T10:00:00Z',
        },
      );
      expect((await port.etat()).lu, isFalse);
      final EtatLectureGuide marque = await port.marquerLu();
      expect(marque.lu, isTrue);
      expect(marque.premiereLecture, DateTime.utc(2026, 12, 3, 10));
    });

    test('fonction absente : capacite indisponible', () async {
      final LectureGuideSupabase port = LectureGuideSupabase.avecAppel(
        (String _) async =>
            throw const PostgrestException(message: 'x', code: 'PGRST202'),
      );
      await expectLater(port.etat(), throwsA(isA<CapaciteIndisponible>()));
    });
  });
}
