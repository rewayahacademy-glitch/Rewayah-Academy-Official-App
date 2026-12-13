// LOT 1-A (13/12/2026) : un seul seuil d'ouverture, le reglage
// groupe.minimum_lancement, lu du serveur ; jamais une valeur de l'ecran.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';

void main() {
  test('le creneau lit le minimum rendu par le serveur', () {
    final GroupeCreneau g = GroupeCreneau.depuisJson(const <String, dynamic>{
      'cle': 'c',
      'nb_demandes': 3,
      'seuil': 4,
      'seuil_atteint': false,
      'creer_possible': false,
      'demandes': <Object?>[],
    });
    expect(g.seuil, 4);
    expect(g.creerPossible, isFalse);
  });

  test('sans regles du serveur, le repli du minimum est 4', () {
    final ReglesAcademie r = ReglesAcademie.depuisJson(
      const <String, dynamic>{},
    );
    expect(r.minimumLancement, 4);
    final ReglesAcademie r3 = ReglesAcademie.depuisJson(const <String, dynamic>{
      'minimum_lancement': 3,
    });
    expect(r3.minimumLancement, 3);
  });

  test('le refus sous le minimum a sa phrase dans les trois langues', () async {
    for (final AppLocale l in AppLocale.values) {
      final Traductions t = await l.build();
      final String p = phraseDuCode(t, 'sous_minimum', const <String, Object?>{
        'minimum': 4,
        'nb': 3,
      });
      expect(p, isNot(t.ge.codes.autre), reason: l.languageCode);
      expect(p, contains('4'), reason: l.languageCode);
      expect(p, contains('3'), reason: l.languageCode);
    }
  });
}
