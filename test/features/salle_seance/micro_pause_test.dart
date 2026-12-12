// P6-MICRO-PAUSE (directeur, 11/12/2026) : pendant la pause, le serveur retire
// le droit de publier des eleves. A l'ecran : le bouton du micro n'est pas
// rendu (il ne peut pas aboutir), une phrase dit la raison ; a la reprise, le
// droit revient, le bouton aussi, et le micro reste ferme.
// Captures (390 et 1024, clair et sombre) : sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/seance_demo.dart';

const String _pause = 'Pause : votre micro revient à la reprise.';
const String _pauseTu = 'Pause : ton micro revient à la reprise.';
const String _pauseGuidee = 'Pause : ton micro revient après.';
const String _attente =
    'Votre micro s\'ouvrira quand votre enseignant sera là.';

final Finder _boutonMicro = find.byKey(const ValueKey<String>('bouton-micro'));

final PauseSeance _enCours = PauseSeance(
  statut: StatutPause.enCours,
  dureePrevueMinutes: 5,
  debutUtc: DateTime.utc(2026, 12, 11, 17),
);

VueSeance _vue(
  RoleSeance role, {
  required bool pause,
  required bool differe,
  bool? tutoiement,
}) => DonneesSeanceDemo.vue(role, EtatDemoSalle.repos).copyWith(
  microEnAttente: differe,
  tutoiement: tutoiement,
  pause: pause ? _enCours : null,
);

Widget _salle(VueSeance vue, {required bool peutParler}) => SalleSeance(
  vue: vue,
  local: const EtatLocalSeance(microOuvert: false, cameraAllumee: false),
  actions: ActionsSeance(
    onRetour: () {},
    onQuitter: () {},
    onMicro: peutParler ? () {} : null,
  ),
);

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('la phrase de la pause', () {
    test('adulte, enfant, Interface guidee', () {
      expect(
        _vue(
          RoleSeance.eleve,
          pause: true,
          differe: true,
          tutoiement: false,
        ).texteMicroEnAttente,
        _pause,
      );
      expect(
        _vue(
          RoleSeance.eleve,
          pause: true,
          differe: true,
          tutoiement: true,
        ).texteMicroEnAttente,
        _pauseTu,
      );
      expect(
        _vue(RoleSeance.guidee, pause: true, differe: true).texteMicroEnAttente,
        _pauseGuidee,
      );
    });

    test('le droit est ferme sans pause : la phrase de l\'attente reste', () {
      expect(
        _vue(
          RoleSeance.eleve,
          pause: false,
          differe: true,
          tutoiement: false,
        ).texteMicroEnAttente,
        _attente,
      );
    });

    test('la pause n\'ecrit rien si le droit n\'est pas retire', () {
      expect(
        _vue(RoleSeance.eleve, pause: true, differe: false).texteMicroEnAttente,
        isNull,
      );
    });

    test('l\'enseignant ne lit jamais la phrase', () {
      expect(
        _vue(
          RoleSeance.enseignant,
          pause: true,
          differe: true,
        ).texteMicroEnAttente,
        isNull,
      );
    });

    test('arabe', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(
        _vue(
          RoleSeance.eleve,
          pause: true,
          differe: true,
          tutoiement: false,
        ).texteMicroEnAttente,
        'استراحة: يعود ميكروفونك عند استئناف الحصة.',
      );
    });
  });

  group('le bouton du micro de l\'eleve', () {
    testWidgets('pendant la pause : pas de bouton, la raison est dite', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 844), 1);
      await tester.pumpWidget(
        hoteCapture(
          _salle(
            _vue(
              RoleSeance.eleve,
              pause: true,
              differe: true,
              tutoiement: false,
            ),
            peutParler: false,
          ),
        ),
      );
      await stabiliser(tester);
      expect(_boutonMicro, findsNothing);
      expect(find.text(_pause), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('apres la reprise : le bouton revient, le micro reste ferme', (
      WidgetTester tester,
    ) async {
      int appuis = 0;
      fixerVueCapture(tester, const Size(390, 844), 1);
      await tester.pumpWidget(
        hoteCapture(
          SalleSeance(
            vue: _vue(RoleSeance.eleve, pause: false, differe: false),
            local: const EtatLocalSeance(microOuvert: false),
            actions: ActionsSeance(
              onRetour: () {},
              onQuitter: () {},
              onMicro: () => appuis++,
            ),
          ),
        ),
      );
      await stabiliser(tester);
      expect(find.text(_pause), findsNothing);
      expect(_boutonMicro, findsOneWidget);
      expect(tester.widget<BoutonAppel>(_boutonMicro).bascule, isFalse);
      expect(appuis, 0);
      await tester.tap(_boutonMicro);
      await tester.pump();
      expect(appuis, 1);
    });
  });

  group('Capture : P6-MICRO-PAUSE', skip: sautSansCapture, () {
    for (final (Size cadre, double densite, String largeur)
        in <(Size, double, String)>[
          (const Size(390, 844), 3, '390'),
          (const Size(1024, 768), 1, '1024'),
        ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String nom = 'micropause_eleve_pause_${largeur}_${mode.name}';
        testWidgets(nom, (WidgetTester tester) async {
          fixerVueCapture(tester, cadre, densite);
          await tester.pumpWidget(
            hoteCapture(
              _salle(
                _vue(
                  RoleSeance.eleve,
                  pause: true,
                  differe: true,
                  tutoiement: false,
                ),
                peutParler: false,
              ),
              themeMode: mode,
            ),
          );
          await stabiliser(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }
  });
}
