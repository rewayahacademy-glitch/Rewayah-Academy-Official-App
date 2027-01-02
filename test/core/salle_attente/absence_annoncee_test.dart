// L'absence annoncee d'un eleve, dite chez lui et dans sa famille : sur le
// cours qu'elle touche et dans les notifications.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/salle_attente/ligne_absence_annoncee.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../fixtures/tuteur/faux_seances_famille.dart';
import '../../support/harnais.dart';

Seance _seance({required bool absente}) => Seance.depuisJson(<String, dynamic>{
  'session_id': 's1',
  'started_at': '2030-01-14T18:00:00+00:00',
  'ended_at': '2030-01-14T19:00:00+00:00',
  'status': 'planned',
  'teacher_id': 'p1',
  'absence_annoncee': absente,
});

String _avis(
  String portee,
  String geste, {
  String au = '2030-01-16',
  bool nomme = true,
}) => contenuNotificationPour('eleve_absent_annonce', <String, dynamic>{
  'portee': portee,
  'geste': geste,
  'du': '2030-01-14',
  'au': au,
  if (nomme) 'eleve': 'Sami',
}).titre;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (String nom, List<bool> lignes, int attendu)
      in <(String, List<bool>, int)>[
        ('absent', <bool>[true], 1),
        ('present', <bool>[false], 0),
        ('deux enfants, un seul absent', <bool>[true, false], 0),
      ]) {
    testWidgets('sur le cours : $nom', (WidgetTester tester) async {
      await tester.pumpWidget(
        hote(
          const Scaffold(body: LigneMonAbsenceAnnoncee(seanceId: 's1')),
          surcharges: <Override>[
            seancesProvider.overrideWith(
              (Ref _) async => <Seance>[
                for (final bool a in lignes) _seance(absente: a),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.absenceEleve.carte), findsNWidgets(attendu));
    });
  }

  test('dans la famille : dite avant le cours, plus apres son annulation', () {
    AffichageSeance lue(StatutSeance statut, {bool absent = true}) {
      final SeanceFamille base = seanceFictive(
        debutUtc: instantServeurFige.add(const Duration(hours: 2)),
        statut: statut,
      );
      return AffichageSeance.depuis(
        SeanceFamille(
          seanceId: base.seanceId,
          eleveId: base.eleveId,
          debutUtc: base.debutUtc,
          finPrevueUtc: base.finPrevueUtc,
          enseignant: base.enseignant,
          statutServeur: base.statutServeur,
          fenetre: base.fenetre,
          absenceAnnoncee: absent,
        ),
        maintenantServeurUtc: instantServeurFige,
      );
    }

    expect(lue(StatutSeance.planifiee).etatCourt, t.absenceEleve.carte);
    expect(lue(StatutSeance.annulee).absenceADire, isFalse);
    expect(lue(StatutSeance.planifiee, absent: false).absenceADire, isFalse);
  });

  test('les avis disent qui, quoi et quels jours', () {
    const String jours = 'Du 14 janvier 2030 au 16 janvier 2030';
    for (final String geste in <String>['notee', 'changee', 'annulee']) {
      expect(_avis('foyer', geste), allOf(contains(jours), contains('Sami')));
      expect(
        _avis('soi', geste),
        allOf(contains(jours), isNot(contains('Sami'))),
      );
    }
    expect(_avis('foyer', 'annulee'), contains('annulée'));
    expect(
      _avis('foyer', 'notee', au: '2030-01-14'),
      contains('Le 14 janvier 2030'),
    );
    expect(
      _avis('foyer', 'notee', nomme: false),
      t.absenceEleve.notifications.familleSansDates,
    );
  });

  test('un cours dit reporte a tort : la verite, et rien a attendre', () {
    final String avis = contenuNotificationPour(
      'eleve_absent_annonce',
      <String, dynamic>{
        'portee': 'foyer',
        'geste': 'corrigee',
        'debut_local': '2030-01-14T18:00:00',
        'fuseau': 'Europe/Paris',
      },
    ).titre;
    expect(avis, contains('14'));
    expect(avis, contains('Aucune nouvelle date'));
  });
}
