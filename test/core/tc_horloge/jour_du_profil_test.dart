// Le jour se lit au fuseau du PROFIL, pas a celui de l'appareil : « votre cours
// d'aujourd'hui est annule », et les dates des demandes de creneaux. Un profil
// a +05:30, quand l'appareil de test est ailleurs : 20:00 UTC est deja demain.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/journee.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/libelles_demandes_creneaux.dart';

Seance _annulee(DateTime debut) => Seance(
  id: 's',
  debut: debut,
  fin: debut.add(const Duration(hours: 1)),
  statut: StatutSeance.annuleeTard,
  eleveId: 'e',
  elevePrenom: 'Yasmine',
  eleveIdentifiant: '',
  enseignantId: 'p',
  enseignantPrenom: '',
  enseignantIdentifiant: '',
);

void main() {
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    poserMonHorlogePourTest(
      MonHorloge.lire(const <String, Object?>{
        'maintenant': '2026-11-12T12:00:00Z',
        'moi': <String, Object?>{
          'fuseau': 'Asia/Kolkata',
          'decalage_secondes': 19800,
        },
      }),
    );
  });
  tearDown(() => poserMonHorlogePourTest(null));

  // Le jeudi 12 novembre chez elle va de 18:30 UTC le 11 a 18:30 UTC le 12.
  final DateTime maintenant = DateTime.utc(2026, 11, 12, 15);

  test('un cours annule aujourd hui chez elle est annonce', () {
    expect(
      seanceAnnuleeDuJour(<Seance>[
        _annulee(DateTime.utc(2026, 11, 12, 17)),
      ], maintenant),
      isNotNull,
    );
  });

  test('un cours annule demain chez elle (20:00 UTC) n est pas dit '
      'd aujourd hui', () {
    expect(
      seanceAnnuleeDuJour(<Seance>[
        _annulee(DateTime.utc(2026, 11, 12, 20)),
      ], maintenant),
      isNull,
    );
  });

  test(
    'passe minuit chez elle, le cours de la nuit est bien d aujourd hui',
    () {
      expect(
        seanceAnnuleeDuJour(<Seance>[
          _annulee(DateTime.utc(2026, 11, 13, 1)),
        ], DateTime.utc(2026, 11, 12, 19)),
        isNotNull,
      );
    },
  );

  test('les dates des demandes de creneaux', () {
    final DateTime soir = DateTime.utc(2026, 11, 12, 20);
    expect(dateCourte(soir), 'Vendredi 13 novembre');
    expect(dateDansPhrase(soir), 'vendredi 13 novembre');
  });
}
