// L16 (refonte des espaces, 04/12/2026 ; salle/SPEC.md §8) : l'etat du
// partage du document ouvert par l'enseignant. Directeur, PDF
// du 01/12 p. 5 : « n'oublie pas ses autres etats "partager, cacher" etc. ».
//
// Captures R3 de chaque etat (clair et sombre, 390, 1280 et 1440) avec
// CAPTURE_DIR seulement.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle_enseignant/partage_support.dart';

void main() {
  group('SALF-01 : le geste du partage, dit une fois, pour les commandes', () {
    int cache = 0;
    int partage = 0;
    PartageSupport p(EtatPartage etat) => PartageSupport(
      etat: etat,
      pageMoi: 42,
      pageClasse: etat == EtatPartage.ecart ? 40 : null,
      onPartager: () => partage++,
      onCacher: () => cache++,
      onRevenirClasse: () {},
    );

    test('SALF-01c : la classe voit la page, le geste est « Cacher »', () {
      cache = 0;
      final geste = p(EtatPartage.partage).geste!;
      expect(geste.libelle, t.salle.partage.cacher);
      geste.onPress();
      expect(cache, 1);
    });

    test('SALF-01d : pour moi seul, le geste est « Partager »', () {
      partage = 0;
      final geste = p(EtatPartage.pourMoiSeul).geste!;
      expect(geste.libelle, t.salle.partage.partager);
      geste.onPress();
      expect(partage, 1);
    });

    test('SALF-01c : en ecart, « revenir a la page de la classe » existe', () {
      expect(p(EtatPartage.ecart).onRevenirClasse, isNotNull);
    });
  });

  group('etatPartage : LA regle, a un seul endroit', () {
    EtatPartage e({
      String? classe,
      int? pageClasse,
      bool partageable = true,
      bool envoi = false,
      bool echec = false,
      bool cache = false,
    }) => etatPartage(
      supportMoi: 'coran',
      pageMoi: 460,
      supportClasse: classe,
      pageClasse: pageClasse,
      partageable: partageable,
      envoi: envoi,
      echec: echec,
      cache: cache,
    );

    test('pour moi seul : la classe ne voit rien, ou un autre document', () {
      expect(e(), EtatPartage.pourMoiSeul);
      expect(e(classe: 'lettres', pageClasse: 460), EtatPartage.pourMoiSeul);
    });
    test('partage : la classe voit la meme page', () {
      expect(e(classe: 'coran', pageClasse: 460), EtatPartage.partage);
    });
    test('ecart : la classe voit une autre page du meme document', () {
      expect(e(classe: 'coran', pageClasse: 457), EtatPartage.ecart);
    });
    test('envoi, echec, cache, dans cet ordre de priorite', () {
      expect(
        e(classe: 'coran', pageClasse: 460, envoi: true, echec: true),
        EtatPartage.envoi,
      );
      expect(e(echec: true, cache: true), EtatPartage.echec);
      expect(e(cache: true), EtatPartage.cache);
    });
    test('non partageable passe avant tout', () {
      expect(
        e(partageable: false, envoi: true, classe: 'coran', pageClasse: 460),
        EtatPartage.nonPartageable,
      );
    });
  });
}
