// « Votre cours d'aujourd'hui est annule » et les dates des demandes suivent
// l'heure que l'ecran montre (`chezMoi`, la regle des trois cas), jamais une
// autre. `mon_horloge()` rend toujours `lieu_choisi`, faux pour un eleve : son
// jour est donc celui de son appareil, meme si son profil porte un autre fuseau.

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

/// Ce que `mon_horloge()` rend, avec un profil a 14 heures de Greenwich : son
/// jour n'est presque jamais celui de l'appareil.
void _poser({required bool lieuChoisi}) => poserMonHorlogePourTest(
  MonHorloge.lire(<String, Object?>{
    'maintenant': '2026-11-12T12:00:00Z',
    'moi': const <String, Object?>{
      'fuseau': 'Pacific/Kiritimati',
      'decalage_secondes': 50400,
    },
    'academie': const <String, Object?>{
      'fuseau': 'Asia/Riyadh',
      'decalage_secondes': 10800,
    },
    'lieu_choisi': lieuChoisi,
  }),
);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() => poserMonHorlogePourTest(null));

  for (final (String cas, bool choisi) in <(String, bool)>[
    ('un eleve (aucune ville choisie)', false),
    ('une ville choisie, l appareil ailleurs', true),
  ]) {
    group('$cas : le jour de l appareil', () {
      setUp(() => _poser(lieuChoisi: choisi));
      final DateTime maintenant = DateTime(2026, 11, 12, 15);

      test('un cours annule ce soir est annonce', () {
        expect(
          seanceAnnuleeDuJour(<Seance>[
            _annulee(DateTime(2026, 11, 12, 22)),
          ], maintenant),
          isNotNull,
        );
      });

      test('un cours annule demain ne l est pas', () {
        expect(
          seanceAnnuleeDuJour(<Seance>[
            _annulee(DateTime(2026, 11, 13, 1)),
          ], maintenant),
          isNull,
        );
      });

      test('les dates des demandes de creneaux', () {
        final DateTime soir = DateTime(2026, 11, 12, 22);
        expect(dateCourte(soir), 'Jeudi 12 novembre');
        expect(dateDansPhrase(soir), 'jeudi 12 novembre');
      });
    });
  }
}
