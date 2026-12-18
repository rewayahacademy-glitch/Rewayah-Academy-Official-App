// H4-BIS « Candidats : la vérité, courte » (18/12/2026) : captures R3.
//
// - Dossier du candidat accepté sans moment d'entretien ouvert : « Votre
//   dossier est accepté », le résumé, puis la suite dépliée par « Lire la
//   suite » ; la page « Faisons connaissance » sans moment (la même carte) ;
// - refus et pause : la phrase du modèle choisi par la direction ;
// - le guide : la notice de la partie 7, puis « Pas clair » et sa ligne
//   facultative ;
// - la direction : la rubrique « Pas clair » (qui, depuis quand, sa phrase).
//
// 390 et 1280, français et arabe, polices du dépôt. Données fictives.
//
// CAPTURE_DIR=docs/current/captures/E2E/h4bis-verite-courte flutter test
//   --no-pub test/capture/h4bis_verite_capture_test.dart
// Saute sans CAPTURE_DIR (voir test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/entretien_candidat.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/admin_guide/commentaires_guide_page.dart';
import 'package:rewayah_academy/features/admin_guide/port_commentaires_guide.dart';
import 'package:rewayah_academy/features/candidature/entretien_candidat_page.dart';
import 'package:rewayah_academy/features/candidature/lettre/interactions_guide.dart';
import 'package:rewayah_academy/features/candidature/lettre/lettre_candidats_page.dart';
import 'package:rewayah_academy/features/candidature/lettre/port_interactions_guide.dart';
import 'package:rewayah_academy/features/candidature/lettre/port_lettre.dart';

import '../features/candidature/faux_port_lettre.dart';
import '../features/candidature/hote_candidature.dart';
import '../fixtures/candidature/faux_ma_candidature.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

class _SansMoment implements PortEntretienCandidat {
  const _SansMoment();
  @override
  Future<List<CreneauOuvert>> creneaux() async => const <CreneauOuvert>[];
  @override
  Future<MonEntretien?> monEntretien() async => null;
  @override
  Future<IssueReservation> reserver({
    required String creneau,
    required int version,
    required String cle,
  }) async => (entretien: null, refus: null);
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

class _Direction implements PortCommentairesGuide {
  @override
  Future<List<PartieGuideDirection>> lire() async => <PartieGuideDirection>[
    PartieGuideDirection(
      code: 'p4',
      titre: 'La paie',
      jaime: 12,
      pasClair: 4,
      fils: <FilGuide>[
        FilGuide(
          lecteur: 'Bilal Exemple',
          messages: <MessageGuide>[
            MessageGuide(
              id: 'm1',
              corps: 'La part est-elle la même pour les adultes ?',
              creeLe: DateTime(2026, 12, 18, 9),
              auteur: AuteurMessageGuide.lecteur,
            ),
          ],
        ),
      ],
      pasClairLecteurs: <LecteurPasClair>[
        LecteurPasClair(
          lecteur: 'Amina Exemple',
          depuis: DateTime.utc(2026, 12, 18, 8),
          phrase: 'Le tableau de la paie : la part par élève.',
        ),
        LecteurPasClair(
          lecteur: 'Youssef Exemple',
          depuis: DateTime.utc(2026, 12, 17, 20),
        ),
        LecteurPasClair(
          lecteur: 'Mariam Exemple',
          depuis: DateTime.utc(2026, 12, 16, 11),
          phrase: 'Que se passe-t-il quand un élève est absent ?',
        ),
        LecteurPasClair(
          lecteur: 'Khadija Exemple',
          depuis: DateTime.utc(2026, 12, 15, 7),
        ),
      ],
    ),
  ];

  @override
  Future<MessageGuide> repondre({
    required String commentaire,
    required String corps,
  }) async => throw UnimplementedError();
}

const CandidatureDossier _acceptee = CandidatureDossier(
  existe: true,
  etape: EtapeCandidature.verifications,
  etat: EtatCandidature.entretienAPlanifier,
  version: 5,
);

Future<void> _dossier(
  WidgetTester tester,
  CandidatureDossier c,
  Size taille,
  TextDirection? sens,
) => monterQuestionnaire(
  tester,
  port: FauxMaCandidature(),
  depart: Routes.attente,
  taille: taille,
  direction: sens,
  dossier: FauxServiceDossier()
    ..etatRendu = etatCandidat(
      candidature: c,
      accordsFaits: true,
      pieceDeposee: true,
    ),
  surchargesEnPlus: <Override>[
    portEntretienCandidatProvider.overrideWithValue(const _SansMoment()),
  ],
);

Future<void> _page(
  WidgetTester tester,
  String depart,
  Widget page,
  Size taille,
  TextDirection? sens,
  List<Override> surcharges,
) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart,
      direction: sens,
      routes: <RouteBase>[
        GoRoute(
          path: depart,
          builder: (BuildContext _, GoRouterState _) => page,
        ),
        ...routesCandidature(),
      ],
      surcharges: surcharges,
    ),
  );
  await stabiliser(tester);
}

Future<void> _versLettre(WidgetTester tester, Finder cible) async {
  await tester.scrollUntilVisible(
    cible,
    300,
    scrollable: find
        .descendant(
          of: find.byKey(LettreCandidatsPage.cleDefilement),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await stabiliser(tester);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('H4-BIS : captures', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);
    for (final (String langue, AppLocale locale) in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      final TextDirection? sens = locale == AppLocale.ar
          ? TextDirection.rtl
          : null;
      for (final (String nomTaille, Size taille) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('1280', const Size(1280, 800)),
      ]) {
        final String fin = '${langue}_$nomTaille';

        testWidgets('dossier verite $fin', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          await _dossier(tester, _acceptee, taille, sens);
          await capturerVue(tester, 'dossier-verite_$fin');
          final Finder lien = find.byKey(TexteToutLire.cleLien);
          await tester.ensureVisible(lien);
          await tester.tap(lien);
          await stabiliser(tester);
          await tester.ensureVisible(find.byKey(TexteToutLire.cleSuite));
          await stabiliser(tester);
          await capturerVue(tester, 'dossier-verite-suite_$fin');
        });

        testWidgets('refus $fin', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          await _dossier(
            tester,
            const CandidatureDossier(
              existe: true,
              etape: EtapeCandidature.prequalification,
              etat: EtatCandidature.enExamen,
              issue: IssueCandidature.refusee,
              refusModele: 'refus_besoins',
              version: 5,
            ),
            taille,
            sens,
          );
          await capturerVue(tester, 'dossier-refus_$fin');
        });

        testWidgets('pause $fin', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          await _dossier(
            tester,
            const CandidatureDossier(
              existe: true,
              etape: EtapeCandidature.prequalification,
              etat: EtatCandidature.enExamen,
              enPause: true,
              pauseModele: 'pause_attente_besoin',
              version: 5,
            ),
            taille,
            sens,
          );
          await capturerVue(tester, 'dossier-pause_$fin');
        });

        testWidgets('faisons connaissance $fin', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          await _page(
            tester,
            Routes.attenteEntretien,
            const EntretienCandidatPage(),
            taille,
            sens,
            <Override>[
              ...surchargesCandidature(
                port: FauxMaCandidature(),
                etat: etatCandidat(candidature: _acceptee),
              ),
              portEntretienCandidatProvider.overrideWithValue(
                const _SansMoment(),
              ),
              horlogeEntretienProvider.overrideWithValue(
                () => DateTime(2026, 12, 18, 17),
              ),
            ],
          );
          await capturerVue(tester, 'faisons-connaissance_$fin');
        });

        testWidgets('guide $fin', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          final FauxPortInteractions port = FauxPortInteractions(jaime: 12);
          await _page(
            tester,
            Routes.lettreEnseignants,
            const LettreCandidatsPage(),
            taille,
            sens,
            <Override>[
              ...surchargesCandidature(
                port: FauxMaCandidature(),
                etat: etatCandidat(candidature: candidatureAFaire()),
              ),
              sessionProvider.overrideWith(_Candidat.new),
              portInteractionsProvider.overrideWithValue(port),
              portLettreProvider.overrideWithValue(FauxPortLettre()),
            ],
          );
          // La notice de la partie 7, sous les quatre etapes.
          final Finder notice = find.textContaining(
            locale == AppLocale.ar
                ? 'قبول الملف لا يعني دعوة تلقائية'
                : "Un dossier accepté n'est pas un appel automatique",
            findRichText: true,
          );
          await _versLettre(tester, notice);
          await tester.ensureVisible(notice.first);
          await stabiliser(tester);
          await tester.drag(
            find.byKey(LettreCandidatsPage.cleDefilement),
            const Offset(0, 260),
          );
          await stabiliser(tester);
          await capturerVue(tester, 'guide-partie7_$fin');
          // « Pas clair » sous la paie : la question et la ligne facultative.
          await _versLettre(
            tester,
            find.byKey(InteractionsPartie.clePasClair('p4')),
          );
          await tester.tap(find.byKey(InteractionsPartie.clePasClair('p4')));
          await stabiliser(tester);
          await tester.enterText(
            find.descendant(
              of: find.byKey(FilCommentaires.cleChampPasClair),
              matching: find.byType(EditableText),
            ),
            locale == AppLocale.ar
                ? 'جدول الأجر: نصيب كل طالب.'
                : 'Le tableau de la paie : la part par élève.',
          );
          await stabiliser(tester);
          await capturerVue(tester, 'guide-pas-clair_$fin');
        });

        testWidgets('direction pas clair $fin', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          await _page(
            tester,
            Routes.adminOperationsGuide,
            const CommentairesGuidePage(),
            taille,
            sens,
            <Override>[
              portCommentairesGuideProvider.overrideWithValue(_Direction()),
            ],
          );
          final Finder rubrique = find.byKey(
            CommentairesGuidePage.clePasClair('p4'),
          );
          await tester.ensureVisible(rubrique);
          await stabiliser(tester);
          await capturerVue(tester, 'direction-pas-clair_$fin');
        });
      }
    }
  });
}
