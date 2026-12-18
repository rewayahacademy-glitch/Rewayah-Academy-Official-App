// H11 GESTES INSTANTANES (directeur, 18/12/2026 : « les etats de chargement
// partout […] tu en as supprime quelques-uns. Par exemple, les boutons de
// connexion ») : les captures R3 du lot, avec les vraies polices, dans
// `docs/current/captures/E2E/h11-gestes/`. Saute sans CAPTURE_DIR.
//
//   CAPTURE_DIR=docs/current/captures/E2E/h11-gestes \
//     flutter test --no-pub test/capture/h11_gestes_capture_test.dart
//
// - connexion : le bouton « Recevoir le lien » au repos (adresse saisie), en
//   attente (anneau qui tourne dans le bouton, « Envoi du lien… »), puis en
//   echec (le bouton revient, la phrase vraie dessous) ;
// - messages : la vraie page Messages, un message en cours d'envoi
//   (« Envoi… » sous la bulle, posee tout de suite), puis envoye.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../features/com_messages/support_messages.dart';
import '../support/demo/communications/com_messages_demo.dart';
import '../support/demo/communications/demo_communications_page.dart';
import 'outil_capture.dart';

/// Le service d'authentification des captures : l'envoi du lien attend
/// [envoi], puis echoue en erreur du serveur si [echoue].
class _Auth implements ServiceAuth {
  final Completer<void> envoi = Completer<void>();
  bool echoue = false;

  @override
  Future<void> envoyerLienCourriel(
    String courriel, {
    String? jetonControle,
  }) async {
    await envoi.future;
    if (echoue) throw const AuthException('panne', statusCode: '500');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Reseau implements ServiceReseau {
  @override
  Stream<bool> horsLigne() => Stream<bool>.value(false);
}

/// Le port de demonstration des messages, dont l'envoi attend [envoi].
class _MessagesLents extends MessagesMetierDemo {
  _MessagesLents()
    : super(
        role: RoleDemoCommunications.tuteur,
        situation: SituationDemoMessages.normale,
        maintenant: maintenantTest,
      );

  final Completer<void> envoi = Completer<void>();

  @override
  Future<void> envoyer(String filId, String texte, String cle) async {
    await envoi.future;
    return super.envoyer(filId, texte, cle);
  }
}

Future<void> _attendre(WidgetTester tester, int ms) async {
  for (int i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await chargerPolicesDuDepot();
  });

  group('H11 : captures des gestes', skip: sautSansCapture, () {
    for (final (String format, Size taille, double densite)
        in <(String, Size, double)>[
          ('tel', const Size(390, 844), 2),
          ('large', const Size(1440, 900), 1),
        ]) {
      testWidgets('connexion-$format', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, densite);
        masquerRubanDebug();
        final _Auth auth = _Auth();
        await tester.pumpWidget(
          RepaintBoundary(
            key: cadreCapture,
            child: ProviderScope(
              overrides: <Override>[
                serviceAuthProvider.overrideWithValue(auth),
                serviceReseauProvider.overrideWithValue(_Reseau()),
                demoAuthActiveProvider.overrideWithValue(false),
              ],
              child: TranslationProvider(
                child: MaterialApp(
                  theme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.light,
                  ),
                  home: ConnexionPage(
                    urlRetour: Uri.parse('https://exemple.test/connexion'),
                  ),
                ),
              ),
            ),
          ),
        );
        await _attendre(tester, 400);
        await tester.enterText(
          find.byKey(const ValueKey<String>('connexion-courriel')),
          'amina.b@exemple.com',
        );
        await _attendre(tester, 3000);
        await capturer(tester, 'connexion-$format-1-repos');

        final ActionPrincipale bouton = tester
            .widgetList<ActionPrincipale>(find.byType(ActionPrincipale))
            .firstWhere(
              (ActionPrincipale b) => b.niveau == NiveauAction.principale,
            );
        bouton.onPress!();
        await _attendre(tester, 600);
        await capturer(tester, 'connexion-$format-2-attente');

        auth.echoue = true;
        auth.envoi.complete();
        await _attendre(tester, 3000);
        await capturer(tester, 'connexion-$format-3-echec');
      });

      testWidgets('message-$format', (WidgetTester tester) async {
        masquerRubanDebug();
        final _MessagesLents port = _MessagesLents();
        await monterMessages(
          tester,
          port: port,
          depart: cheminFilTest('fil-adam'),
          taille: Size(taille.width, taille.height),
        );
        await tester.enterText(
          find.byKey(FilDiscussion.champKey),
          'Merci, à jeudi pour la séance.',
        );
        await tester.pump();
        await tester.tap(find.byKey(FilDiscussion.envoyerKey));
        await _attendre(tester, 600);
        await capturerVue(tester, 'message-$format-1-envoi');

        port.envoi.complete();
        await _attendre(tester, 1500);
        await capturerVue(tester, 'message-$format-2-envoye');
      });
    }
  });
}
