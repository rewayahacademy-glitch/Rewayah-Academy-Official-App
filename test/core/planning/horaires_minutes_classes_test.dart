// HORAIRES-MINUTES, suite (04/12/2026) : une classe a une heure avec minutes
// (18:30). Les lectures et l'ecriture cote application.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/classes_attente_foyer.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/heures_classe.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('le libelle du champ : 18:00 comme avant, 18:30 au quart d\'heure', () {
    expect(
      libelleHeureClasse(18 * 60),
      t.admin.groupes.formulaire.heureValeur(heure: '18'),
    );
    expect(libelleHeureClasse(18 * 60 + 30), '18:30');
    expect(libelleHeureClasse(9 * 60 + 15), '09:15');
  });

  test('un creneau de classe : la minute compte dans l\'egalite', () {
    const Creneau a = Creneau(jour: 3, heure: 18, fuseau: 'Europe/Paris');
    const Creneau b = Creneau(
      jour: 3,
      heure: 18,
      minute: 30,
      fuseau: 'Europe/Paris',
    );
    expect(a.minute, 0);
    expect(a == b, isFalse);
    expect(
      b,
      const Creneau(jour: 3, heure: 18, minute: 30, fuseau: 'Europe/Paris'),
    );
  });

  test('la liste des classes lit la minute (absente : 0)', () {
    expect(
      CreneauLigneClasse.depuisJson(const <String, dynamic>{
        'jour': 1,
        'heure': 18,
        'duree': 60,
        'minute': 30,
      }).minute,
      30,
    );
    expect(
      CreneauLigneClasse.depuisJson(const <String, dynamic>{
        'jour': 1,
        'heure': 18,
      }).minute,
      0,
    );
  });

  test('la carte « enseignant a venir » de la famille lit la minute', () {
    final ClasseAttenteFoyer c = ClasseAttenteFoyer.depuisLigne(
      const <String, dynamic>{
        'eleve_id': 'e1',
        'groupe_id': 'g1',
        'libelle': 'Classe fictive',
        'timezone_iana': 'Europe/Paris',
        'creneaux': <Object?>[
          <String, Object?>{'jour': 3, 'heure': 18, 'minute': 30},
          <String, Object?>{'jour': 5, 'heure': 9},
        ],
      },
    );
    expect(c.creneaux, <({int jour, int heure, int minute})>[
      (jour: 3, heure: 18, minute: 30),
      (jour: 5, heure: 9, minute: 0),
    ]);
  });

  test('le prochain cours tombe a la minute du creneau', () {
    const FuseauVu paris = FuseauVu(
      fuseau: 'Europe/Paris',
      decalage: Duration(hours: 1),
    );
    // Lundi 7 decembre 2026, 10:00 UTC.
    final DateTime maintenant = DateTime.utc(2026, 12, 7, 10);
    final DateTime? pleine = prochainCoursUtc(
      jour: 3,
      heure: 18,
      fuseauCreneau: paris,
      maintenant: maintenant,
    );
    final DateTime? demi = prochainCoursUtc(
      jour: 3,
      heure: 18,
      minute: 30,
      fuseauCreneau: paris,
      maintenant: maintenant,
    );
    expect(pleine, DateTime.utc(2026, 12, 9, 17));
    expect(demi, DateTime.utc(2026, 12, 9, 17, 30));
  });

  test('sans lecture du fuseau, l\'heure du creneau garde sa minute', () {
    final ({String jour, String heure}) p = partiesDuCreneau(null, (
      jour: 3,
      heure: 18,
      fuseau: 'Europe/Paris',
    ), minute: 30);
    expect(p.heure, contains('18:30'));
    final ({String jour, String heure}) q = partiesDuCreneau(null, (
      jour: 3,
      heure: 18,
      fuseau: 'Europe/Paris',
    ));
    expect(q.heure, contains('18:00'));
  });
}
