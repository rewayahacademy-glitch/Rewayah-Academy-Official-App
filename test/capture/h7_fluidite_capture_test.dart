// Captures avant / apres de H7 (fluidite, 17/12/2026) : le tableau de bord de
// la direction a l'arret, au telephone (390, rapport 2,625 comme celui du
// directeur) et a l'ordinateur (1440). Le meme fichier lance sur la base
// (avant) puis sur la branche (apres) : les images se comparent pixel a pixel,
// rien ne doit avoir bouge ni change d'aspect a l'arret.
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
// Voir LISEZ-MOI.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/service_validation.dart';
import 'package:rewayah_academy/features/admin_tableau/tableau_de_bord_page.dart';

import '../support/harnais.dart';
import 'outil_capture.dart';

Widget _tableau() => TableauDeBordPage(horloge: () => DateTime(2026, 9, 8, 17));

List<Override> _surcharges() => <Override>[
  serviceAdminProvider.overrideWithValue(
    FauxServiceAdmin()
      ..indicateursRendus = const IndicateursAdmin(
        dossiersEnAttente: 3,
        foyersSansEnseignant: 2,
        rapportsManquants: 1,
        incidents24h: 0,
        comptesEchus: 0,
        demandesEnAttente: 4,
      ),
  ),
  serviceValidationProvider.overrideWithValue(
    FauxServiceValidation()
      ..file = <DossierAValider>[
        for (int i = 0; i < 3; i++)
          DossierAValider(
            documentId: 'doc$i',
            profilId: 'p$i',
            type: TypePiece.carteIdentite,
            cleObjet: 'p/$i.webp',
            deposeLe: DateTime(2026, 9, 5 + i),
            prenom: 'Moussa$i',
            nom: 'Barry',
            identifiantImmuable: 'TEACHER-MB-00000$i',
            role: AppRole.teacher,
          ),
      ],
  ),
];

void main() {
  group('Capture : H7 tableau de bord a l arret', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (Size, double, String) cas in <(Size, double, String)>[
      (const Size(390, 1300), 2.625, 'h7_tableau_390_2625'),
      (const Size(1440, 1000), 1, 'h7_tableau_1440'),
    ]) {
      testWidgets(cas.$3, (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$1, cas.$2);
        await tester.pumpWidget(
          hoteCapture(_tableau(), surcharges: _surcharges()),
        );
        // Les lumieres font leurs tours et les ressorts se posent : l'arret.
        for (int i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        debugPrint('PNG ${await capturer(tester, cas.$3)}');
      });
    }
  });
}
