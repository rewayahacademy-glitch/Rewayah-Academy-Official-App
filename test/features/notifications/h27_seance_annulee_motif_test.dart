// H27 (19/12/2026) : la notification « séance annulée » dit pourquoi, avec la
// phrase des écrans (H26) : la raison de l'enseignant pour la portée
// « classe », celle de la famille pour les autres ; sans motif, le titre
// seul. Les deux paramètres du serveur passent le filtre des paramètres.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/detail_notification.dart';

import '../../capture/outil_capture.dart';

Map<String, dynamic> _ligne(Map<String, dynamic> params) => <String, dynamic>{
  'id': 'n-h27',
  'evenement': 'seance_annulee',
  'params': params,
  'destination': '/enseignant/journee',
  'cree_le': '2026-12-19T10:00:00Z',
  'lu_le': null,
};

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  test(
    'classe fermee : l enseignant et la famille lisent la phrase des ecrans',
    () {
      for (final AppLocale locale in <AppLocale>[
        AppLocale.fr,
        AppLocale.ar,
        AppLocale.en,
      ]) {
        LocaleSettings.setLocale(locale);
        const MotifAnnulation motif = MotifAnnulation(
          code: CodeMotifAnnulation.classeFermee,
          texte: 'regroupement avec la classe du mardi',
        );
        final Map<String, dynamic> params = <String, dynamic>{
          'motif_annulation_code': 'classe_fermee',
          'motif_annulation': 'regroupement avec la classe du mardi',
        };
        final NotificationContenu enseignant = contenuNotificationPour(
          'seance_annulee',
          <String, dynamic>{...params, 'portee': 'classe'},
        );
        expect(
          enseignant.texte,
          phraseRaisonEtSuite(
            raisonAnnulationEnseignant(
              motif,
              apresAbsenceSansRemplacant: false,
            ),
          ),
          reason: '$locale',
        );
        expect(enseignant.titre, t.notifications.evenements.seanceAnnulee);
        for (final String portee in <String>['foyer', 'soi']) {
          expect(
            contenuNotificationPour('seance_annulee', <String, dynamic>{
              ...params,
              'portee': portee,
            }).texte,
            phraseMotifAnnulation(motif, pour: LecteurMotif.famille),
            reason: '$locale $portee',
          );
        }
      }
    },
  );

  test(
    'le texte de la direction se lit tel quel ; sans motif, le titre seul',
    () {
      expect(
        contenuNotificationPour('seance_annulee', <String, dynamic>{
          'portee': 'foyer',
          'motif_annulation': 'Changement d horaire de la classe.',
        }).texte,
        const MotifAnnulation(texte: 'Changement d horaire de la classe.')
            .phrase(pour: LecteurMotif.famille),
      );
      expect(
        contenuNotificationPour('seance_annulee', <String, dynamic>{
          'portee': 'classe',
        }).texte,
        isNull,
      );
      expect(
        contenuNotificationPour('seance_annulee', <String, dynamic>{
          'portee': 'foyer',
          'motif_annulation': '   ',
          'motif_annulation_code': 'code_de_demain',
        }).texte,
        isNull,
      );
      // Le motif ne vaut que pour une seance annulee.
      expect(
        contenuNotificationPour('seance_deplacee', <String, dynamic>{
          'portee': 'foyer',
          'motif_annulation_code': 'classe_fermee',
        }).texte,
        isNull,
      );
    },
  );

  test('les deux parametres du serveur passent le filtre de la ligne', () {
    final NotificationTuteur n = notificationDepuis(
      _ligne(<String, dynamic>{
        'portee': 'classe',
        'motif_annulation_code': 'classe_fermee',
        'session_id': 'c2700000-0000-4000-8000-0000000000f2',
      }),
      titrePour: contenuNotificationPour,
    );
    expect(n.texte, t.etat.motifs.classeFermee);
    expect(n.titre, t.notifications.evenements.seanceAnnulee);
  });

  // Captures R3 : CAPTURE_DIR=docs/current/captures/E2E/H27
  // flutter test --no-pub test/features/notifications/h27_seance_annulee_motif_test.dart
  //   --plain-name 'H27 captures'
  // Le detail de la notification, tel que la cloche l'ouvre (la carte seule,
  // a la largeur de son panneau).
  group('H27 captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final (String cas, String portee) in <(String, String)>[
      ('enseignant', 'classe'),
      ('famille', 'foyer'),
    ]) {
      for (final Size taille in <Size>[
        const Size(1280, 700),
        const Size(1440, 700),
      ]) {
        for (final AppLocale langue in <AppLocale>[
          AppLocale.fr,
          AppLocale.ar,
        ]) {
          final String nom =
              'notification_seance-annulee-${cas}_${taille.width.toInt()}_${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            fixerVueCapture(tester, taille, 1);
            addTearDown(tester.view.reset);
            final NotificationTuteur n = notificationDepuis(
              _ligne(<String, dynamic>{
                'portee': portee,
                'debut_local': '2026-12-22T18:00:00',
                'motif_annulation_code': 'classe_fermee',
                'motif_annulation': 'regroupement avec la classe du mardi',
              }),
              titrePour: contenuNotificationPour,
            );
            await tester.pumpWidget(
              hoteCapture(
                Scaffold(
                  body: Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: DetailNotification(notification: n),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text(n.texte!), findsOneWidget);
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturer(tester, nom)}');
          });
        }
      }
    }
  });
}
