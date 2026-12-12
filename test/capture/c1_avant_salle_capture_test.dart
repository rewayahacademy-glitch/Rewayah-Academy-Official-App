// C1-FENETRE (directeur, 03/12/2026) : captures de l'avant-salle, de T-20 a
// T-5, a 412x915, 1280x800 et 1440x900 (voir LISEZ-MOI.md du meme dossier).
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
//
// L'apercu de la camera est simule (aucune camera sous `flutter test`) : le
// cadre montre sa place et sa taille, pas une image.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import 'outil_capture.dart';

class _Pistes implements PistesEssai {
  _Pistes({this.cameraRefusee = false});

  final ValueNotifier<double> _niveau = ValueNotifier<double>(0.6);

  @override
  final bool cameraRefusee;

  @override
  Widget? apercu() => cameraRefusee ? null : const SizedBox.expand();

  @override
  ValueListenable<double> get niveau => _niveau;

  @override
  String? get cameraId => 'c1';

  @override
  String? get microId => 'm1';

  @override
  Future<void> fermer() async {}
}

class _Essai implements EssaiMateriel {
  _Essai({this.cameraRefusee = false});

  final bool cameraRefusee;

  @override
  Future<List<AppareilEssai>> appareils() async => const <AppareilEssai>[
    AppareilEssai(id: 'c1', libelle: '', camera: true),
    AppareilEssai(id: 'c2', libelle: '', camera: true),
    AppareilEssai(id: 'm1', libelle: '', camera: false),
  ];

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async =>
      _Pistes(cameraRefusee: cameraRefusee);
}

final DateTime _maintenant = DateTime.utc(2026, 12, 3, 16, 48);

Widget _ecran({
  required bool ouverte,
  bool heureInconnue = false,
  bool tutoiement = false,
  bool suitLeCours = true,
}) => Scaffold(
  body: AvantSalle(
    ouvertureUtc: ouverte
        ? _maintenant.subtract(const Duration(seconds: 1))
        : _maintenant.add(const Duration(minutes: 7)),
    testerMateriel: true,
    onRejoindre: (_) {},
    onRetour: () {},
    horloge: () => _maintenant,
    heureSure: !heureInconnue,
    heureInconnue: heureInconnue,
    tutoiement: tutoiement,
    suitLeCours: suitLeCours,
  ),
);

List<Override> _surcharges({
  bool horsLigne = false,
  bool cameraRefusee = false,
}) => <Override>[
  essaiMaterielProvider.overrideWithValue(_Essai(cameraRefusee: cameraRefusee)),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
];

void main() {
  group('Capture : C1-FENETRE, avant-salle', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      // La langue arabe est chargee a la demande : on la charge ici, hors du
      // temps simule du test.
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    for (final (Size taille, double densite) vue in <(Size, double)>[
      (const Size(412, 915), 1),
      (const Size(1280, 800), 1),
      (const Size(1440, 900), 1),
    ]) {
      final String l = '${vue.$1.width.toInt()}x${vue.$1.height.toInt()}';
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        testWidgets('$l ${langue.languageCode} : attente, essai, ouverte', (
          WidgetTester tester,
        ) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, vue.$1, vue.$2);
          final String code = langue.languageCode;

          await tester.pumpWidget(
            hoteCapture(_ecran(ouverte: false), surcharges: _surcharges()),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_1_attente');

          final Finder essayer = find.byKey(
            const ValueKey<String>('avant-salle-essayer'),
          );
          await tester.ensureVisible(essayer);
          await tester.tap(essayer);
          await stabiliser(tester);
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('avant-salle-heure')),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_2_essai');

          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(_ecran(ouverte: true), surcharges: _surcharges()),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_3_ouverte');

          // Hors ligne : la salle est immersive, sans bandeau ; l'avant-salle
          // le dit elle-meme, sous l'heure.
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false),
              surcharges: _surcharges(horsLigne: true),
            ),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_4_hors_ligne');

          // Revue du pilote (04/12/2026, points 3 et 4) : l'eleve en Interface
          // guidee, tutoye ; l'heure du serveur illisible, « Demander a
          // entrer ».
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false, heureInconnue: true, tutoiement: true),
              surcharges: _surcharges(),
            ),
          );
          await stabiliser(tester);
          await capturer(
            tester,
            'c1_avant_salle_${code}_${l}_5_heure_inconnue_tu',
          );
          // Hors ligne, tutoye (revue du pilote, 04/12/2026) : une seule
          // cause, la phrase tutoyee.
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false, tutoiement: true),
              surcharges: _surcharges(horsLigne: true),
            ),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_6_hors_ligne_tu');
          // Revue finale du pilote (04/12/2026, point 5) : salle ouverte,
          // appareil hors ligne : l'essai, seul bouton plein.
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: true),
              surcharges: _surcharges(horsLigne: true),
            ),
          );
          await stabiliser(tester);
          await capturer(
            tester,
            'c1_avant_salle_${code}_${l}_7_ouverte_hors_ligne',
          );
          // Revue finale du pilote (04/12/2026, point 3) : qui enseigne ou
          // observe, son introduction et ses conseils.
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false, suitLeCours: false),
              surcharges: _surcharges(),
            ),
          );
          await stabiliser(tester);
          await capturer(
            tester,
            'c1_avant_salle_${code}_${l}_8_enseigne_observe',
          );
          await tester.pumpWidget(const SizedBox());
        });
      }
    }

    // Revue adverse finale (04/12/2026, point 7) : les nouveaux etats de
    // l'avant-salle a 390 (clair et sombre) et a 1440 en sombre : la carte de
    // Praxis (attente), la barre du micro (essai), hors ligne, la camera
    // refusee (micro accorde).
    for (final (Size taille, ThemeMode theme) vue in <(Size, ThemeMode)>[
      (const Size(390, 844), ThemeMode.light),
      (const Size(390, 844), ThemeMode.dark),
      (const Size(1440, 900), ThemeMode.dark),
    ]) {
      final String l = '${vue.$1.width.toInt()}x${vue.$1.height.toInt()}';
      final String m = vue.$2.name;
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        testWidgets('$l ${langue.languageCode} $m : attente, essai, hors '
            'ligne, camera refusee', (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, vue.$1, 1);
          final String code = langue.languageCode;
          Future<void> essayer() async {
            final Finder bouton = find.byKey(
              const ValueKey<String>('avant-salle-essayer'),
            );
            await tester.ensureVisible(bouton);
            await tester.tap(bouton);
            await stabiliser(tester);
          }

          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false),
              surcharges: _surcharges(),
              themeMode: vue.$2,
            ),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_${m}_1_attente');

          await essayer();
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('avant-salle-heure')),
          );
          await stabiliser(tester);
          await capturer(tester, 'c1_avant_salle_${code}_${l}_${m}_2_essai');

          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false),
              surcharges: _surcharges(horsLigne: true),
              themeMode: vue.$2,
            ),
          );
          await stabiliser(tester);
          await capturer(
            tester,
            'c1_avant_salle_${code}_${l}_${m}_4_hors_ligne',
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hoteCapture(
              _ecran(ouverte: false),
              surcharges: _surcharges(cameraRefusee: true),
              themeMode: vue.$2,
            ),
          );
          await stabiliser(tester);
          await essayer();
          final Finder refus = find.byKey(
            const ValueKey<String>('avant-salle-camera-refusee'),
          );
          expect(refus, findsOneWidget);
          await tester.ensureVisible(refus);
          await stabiliser(tester);
          await capturer(
            tester,
            'c1_avant_salle_${code}_${l}_${m}_9_camera_refusee',
          );
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
