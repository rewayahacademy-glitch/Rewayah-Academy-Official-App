// Le serveur leve `plafond_classes_atteint` (20261022000200) avec en DETAIL «
// classes actives : 3 ; maximum : 3 » ; l'ecran le dit, avec les deux sorties.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/plafond_classes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/affectation_refusee.dart';
import 'package:rewayah_academy/features/admin_groupes/refus_deplacement_libelles.dart';

void main() {
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('nombresPlafondClasses', () {
    test('lit le DETAIL du serveur', () {
      expect(nombresPlafondClasses('classes actives : 3 ; maximum : 3'), (
        actives: 3,
        maximum: 3,
      ));
      expect(nombresPlafondClasses('Classes actives: 12 ; maximum: 4'), (
        actives: 12,
        maximum: 4,
      ));
    });
    test('rien d invente sans DETAIL lisible', () {
      expect(nombresPlafondClasses(null), (actives: null, maximum: null));
      expect(nombresPlafondClasses('plafond'), (actives: null, maximum: null));
    });
  });

  group('affectation et deplacement', () {
    test('les codes jusqu ici generiques ont leur motif', () {
      expect(
        motifRefusAffectation(
          code: 'P0001',
          message: 'plafond_classes_atteint',
        ),
        MotifRefusAffectation.plafondClasses,
      );
      expect(
        motifRefusAffectation(
          code: 'P0001',
          message: 'deja_affecte ou classe indisponible',
        ),
        MotifRefusAffectation.classeIndisponible,
      );
      expect(
        motifRefusAffectation(
          code: 'P0001',
          message: "affectation reservee a l'administration active",
        ),
        MotifRefusAffectation.reservee,
      );
      expect(
        motifRefusDeplacementClasse(
          code: 'P0001',
          message: 'plafond_classes_atteint',
        ),
        MotifRefusAffectation.plafondClasses,
      );
    });

    test('AffectationRefusee.depuis lit le DETAIL du plafond seulement', () {
      final AffectationRefusee r = AffectationRefusee.depuis(
        MotifRefusAffectation.plafondClasses,
        'classes actives : 4 ; maximum : 3',
      );
      expect((r.actives, r.maximum), (4, 3));
      final AffectationRefusee autre = AffectationRefusee.depuis(
        MotifRefusAffectation.plafond,
        'classes actives : 4 ; maximum : 3',
      );
      expect((autre.actives, autre.maximum), (null, null));
    });

    test('les phrases nomment le maximum, jamais le code', () {
      final String nombres = phraseRefusDeplacement(
        MotifRefusAffectation.plafondClasses,
        actives: 3,
        maximum: 3,
      ).replaceAll(' ', ' ');
      expect(nombres, contains('3 classes actives, pour un maximum de 3'));
      expect(nombres, isNot(contains('plafond_classes_atteint')));
      final String horaire = phraseRefusDeplacement(
        MotifRefusAffectation.plafondClasses,
      );
      expect(
        horaire,
        t.admin.groupes.refusDeplacement.plafondClassesSansNombre,
      );
    });
  });
}
