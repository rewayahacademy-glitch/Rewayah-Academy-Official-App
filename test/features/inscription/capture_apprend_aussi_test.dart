// V1-INSCRIPTION-APPREND-AUSSI : captures R3, a 390 (fr, ar) et 1440 (fr).
//
// CAPTURE_DIR=docs/current/captures/E2E/V1-INSCRIPTION-APPREND-AUSSI \
//   flutter test test/features/inscription/capture_apprend_aussi_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart'
    show serviceAuthProvider;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart'
    show sourceSessionProvider;
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/onboarding_donnees.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

const QuestionnaireInscription _parent = QuestionnaireInscription(
  commence: true,
  apprendre: true,
  pourQui: PourQui.plusieurs,
  apprenants: <ApprenantQuestionnaire>[
    ApprenantQuestionnaire(
      prenom: 'Yasmine',
      age: 9,
      genre: Genre.femme,
      niveau: NiveauDeclare.debutLettres,
      objectif: ObjectifOnboarding.lire,
    ),
    ApprenantQuestionnaire(
      prenom: 'Bilal',
      age: 12,
      genre: Genre.homme,
      niveau: NiveauDeclare.debutLettres,
      objectif: ObjectifOnboarding.lire,
    ),
    ApprenantQuestionnaire(
      prenom: 'Amina',
      genre: Genre.femme,
      niveau: NiveauDeclare.debutLettres,
      objectif: ObjectifOnboarding.indecis,
      titulaire: true,
    ),
  ],
  langue: 'francais',
  fuseau: 'Europe/Paris',
);

Future<GoRouter> _monter(
  WidgetTester tester,
  String depart, {
  FauxServiceAuth? auth,
  Size taille = const Size(390, 844),
  List<Override> enPlus = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart,
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(FausseSourceSession()),
        serviceAuthProvider.overrideWithValue(auth ?? FauxServiceAuth()),
        ...enPlus,
      ],
      routes: <RouteBase>[
        GoRoute(
          path: Routes.commencer,
          builder: (BuildContext contexte, GoRouterState etat) {
            routeur = GoRouter.of(contexte);
            return QuestionnairePage(code: etat.uri.queryParameters['etape']);
          },
        ),
        GoRoute(
          path: Routes.connexion,
          builder: (BuildContext contexte, GoRouterState etat) {
            routeur = GoRouter.of(contexte);
            return Scaffold(body: Text('CONNEXION ${etat.uri.query}'));
          },
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

void main() {
  group('captures V1-INSCRIPTION-APPREND-AUSSI', () {
    setUpAll(chargerPolicesDuDepot);
    for (final (Size taille, AppLocale langue) in <(Size, AppLocale)>[
      (const Size(390, 844), AppLocale.fr),
      (const Size(390, 844), AppLocale.ar),
      (const Size(1440, 900), AppLocale.fr),
    ]) {
      final String s = '${taille.width.toInt()}_${langue.languageCode}';
      for (final bool recap in <bool>[false, true]) {
        testWidgets('captures $s ${recap ? 'recap' : 'lien'}', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          ecrireMemoireAppareil(
            clefQuestionnaire,
            (recap
                    ? _parent
                    : _parent.copier(
                        apprenants: _parent.apprenants.sublist(0, 2),
                      ))
                .versTexte(),
          );
          await _monter(
            tester,
            '${Routes.commencer}?etape=${recap ? 'recap' : 'famille'}',
            taille: taille,
          );
          if (recap) {
            final Finder phrase = find.text(t.onboarding.recap.vousAussi);
            await tester.ensureVisible(phrase);
            await tester.pumpAndSettle();
          }
          await capturerVue(
            tester,
            '${recap ? 'recap_vous_serez_aussi_eleve' : 'lien_famille'}_$s',
          );
        });
      }
    }
  }, skip: sautSansCapture);
}
