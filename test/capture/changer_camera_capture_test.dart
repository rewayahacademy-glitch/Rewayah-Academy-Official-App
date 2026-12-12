// CHANGER-CAMERA : l'avant-salle sur mobile, une seule camera enumeree, avec
// « Changer de camera » et ses deux cotes. Saute sans CAPTURE_DIR.
// Le menu « Plus » de la salle n'est pas fait (partie 2) : aucune capture.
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
  final ValueNotifier<double> _niveau = ValueNotifier<double>(0.6);
  @override
  bool get cameraRefusee => false;
  @override
  Widget? apercu() => const SizedBox.expand();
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
  @override
  Future<List<AppareilEssai>> appareils() async => const <AppareilEssai>[
    AppareilEssai(id: 'c1', libelle: '', camera: true),
    AppareilEssai(id: 'm1', libelle: '', camera: false),
  ];

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async =>
      _Pistes();
}

void main() {
  group('Capture : CHANGER-CAMERA, avant-salle', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    testWidgets('390 : une seule camera, le cote reste offert', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      fixerVueCapture(tester, const Size(390, 844), 1);
      final DateTime maintenant = DateTime.utc(2026, 12, 12, 16, 48);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: AvantSalle(
              ouvertureUtc: maintenant.subtract(const Duration(seconds: 1)),
              testerMateriel: true,
              onRejoindre: (_) {},
              onRetour: () {},
              horloge: () => maintenant,
            ),
          ),
          surcharges: <Override>[
            essaiMaterielProvider.overrideWithValue(_Essai()),
            horsLigneProvider.overrideWith(
              (Ref _) => Stream<bool>.value(false),
            ),
          ],
        ),
      );
      await stabiliser(tester);
      final Finder ligne = find.text(t.avantSalle.changerCamera);
      await tester.ensureVisible(ligne);
      await stabiliser(tester);
      await capturer(tester, 'avant_salle_changer_camera_390_1_repos');
      await tester.tap(ligne);
      await stabiliser(tester);
      await capturer(tester, 'avant_salle_changer_camera_390_2_menu');
    });
  });
}
