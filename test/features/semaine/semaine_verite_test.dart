// Relecture du 02/01/2027 : ce que « La semaine » ne doit jamais faire croire.
// L'absence annoncee reste dite a l'heure du cours, le remplacant l'apprend, et
// aucune heure n'est devinee.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/absence_remplacement.dart';
import 'package:rewayah_academy/core/enseignant/eleves_a_savoir.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/semaine/lignes_semaine.dart';
import 'package:rewayah_academy/features/semaine/modele_semaine.dart';

import 'jeu_semaine.dart';

void main() {
  setUp(() => poserMonHorlogePourTest(horloge(paris)));
  tearDown(() => poserMonHorlogePourTest(null));

  final DateTime debut = DateTime.utc(2027, 1, 6, 17);
  final DateTime pendant = debut.add(const Duration(minutes: 1));

  LigneSemaine enseignant({
    StatutSeance statut = StatutSeance.planifiee,
    bool absent = false,
    bool vueVide = false,
    EtatAbsence? moi,
    ElevesASavoir? savoir,
    List<FamillesDuFuseau>? familles,
  }) => lignesEnseignant(
    [cours('s', 'g', debut, statut: statut)],
    maintenant: pendant,
    eleves: <Seance>[
      if (!vueVide)
        seance('s', 'g', debut, eleveId: 'e', prenom: 'Adam', absent: absent),
    ],
    aSavoir: {'s': ?savoir},
    declarees: {'s': ?moi},
    interlocuteurs: {
      if (familles != null)
        'g': InterlocuteursClasse(
          maintenantServeur: maintenantSemaine,
          familles: familles,
        ),
    },
  ).single;

  LigneSemaine famille({
    StatutSeance statut = StatutSeance.planifiee,
    bool absent = false,
    bool remplacee = false,
    bool interlocuteurRemplacant = false,
  }) => lignesFamille(
    <Seance>[
      seance(
        's',
        'g',
        debut,
        eleveId: 'e',
        prenom: 'Mariam',
        statut: statut,
        remplacee: remplacee,
        absent: absent,
      ),
    ],
    maintenant: pendant,
    interlocuteurs: {
      'g': InterlocuteursClasse(
        maintenantServeur: maintenantSemaine,
        familles: const <FamillesDuFuseau>[],
        enseignant: EnseignantInterlocuteur(
          remplacant: interlocuteurRemplacant,
          fuseauDeLaClasse: false,
          prenom: 'Omar',
          fuseau: mecque,
        ),
      ),
    },
  ).single;

  group('B1 : a +1 minute, l absence reste dite', () {
    for (final StatutSeance s in <StatutSeance>[
      StatutSeance.planifiee,
      StatutSeance.enCours,
    ]) {
      test('${s.name} : l eleve, chez l enseignant', () {
        expect(
          enseignant(statut: s, absent: true).detail,
          t.absenceEleve.absent,
        );
      });
      test('${s.name} : l enseignant lui-meme', () {
        expect(
          enseignant(statut: s, moi: EtatAbsence.enregistree).detail,
          t.semaine.votreAbsence,
        );
      });
      test('${s.name} : l eleve, chez sa famille', () {
        expect(famille(statut: s, absent: true).detail, t.absenceEleve.carte);
      });
    }

    test(
      'sans absence, « En ce moment » ; un etat ecrit garde la priorite',
      () {
        expect(enseignant().detail, t.tc.groupe.horloges.enCeMoment);
        expect(famille().detail, t.tc.groupe.horloges.enCeMoment);
        expect(
          enseignant(
            statut: StatutSeance.annulee,
            absent: true,
            moi: EtatAbsence.enregistree,
          ).detail,
          t.semaine.annulee,
        );
        expect(
          famille(statut: StatutSeance.terminee, absent: true).detail,
          t.semaine.terminee,
        );
      },
    );
  });

  group('B2 : le remplacant apprend l absence', () {
    ElevesASavoir savoir(List<EleveASavoir> e) =>
        ElevesASavoir(eleves: e, remplacement: true);
    const EleveASavoir absent = EleveASavoir(
      id: 'e',
      prenom: 'Adam',
      fait: FaitEleve.absentPrevenu,
    );

    test('la vue ne lui rend rien : le prenom et l absence', () {
      final LigneSemaine l = enseignant(
        vueVide: true,
        savoir: savoir(const <EleveASavoir>[absent]),
      );
      expect(l.titre, 'Adam');
      expect(l.detail, t.absenceEleve.absent);
      expect(l.ton, TonLigne.alerte);
    });

    test('plusieurs eleves : l absent est nomme, une seule fois', () {
      expect(
        enseignant(
          vueVide: true,
          savoir: savoir(const <EleveASavoir>[
            absent,
            EleveASavoir(id: 'f', prenom: 'Sami'),
          ]),
        ).detail,
        allOf(contains('Adam'), isNot(contains('Sami'))),
      );
    });
  });

  test('l eleve venu quand meme : la vue fait foi, pas « a savoir »', () {
    expect(
      enseignant(
        savoir: const ElevesASavoir(
          eleves: <EleveASavoir>[
            EleveASavoir(
              id: 'e',
              prenom: 'Adam',
              fait: FaitEleve.absentPrevenu,
            ),
          ],
        ),
      ).detail,
      t.tc.groupe.horloges.enCeMoment,
    );
  });

  group('B3 : aucune heure devinee', () {
    test('cours remplace, meme prenom que le titulaire : aucune heure', () {
      expect(famille(remplacee: true).ailleurs, isEmpty);
    });
    test('l heure d un remplacant ne se pose pas sur le cours du titulaire, '
        'meme prenom', () {
      expect(famille(interlocuteurRemplacant: true).ailleurs, isEmpty);
    });
    test('le titulaire : son heure', () {
      expect(famille().ailleurs, hasLength(1));
    });
  });

  test('la toute premiere seance d une classe : « Premier cours »', () {
    final LigneSemaine l = lignesEnseignant(
      [cours('s', 'g', debut, numero: 1)],
      maintenant: maintenantSemaine,
      eleves: <Seance>[seance('s', 'g', debut, eleveId: 'e', prenom: 'Adam')],
    ).single;
    expect(l.detail, t.semaine.premierCours);
  });

  group('M4 et M6', () {
    test('une heure ou l enseignant est absent n est pas libre', () {
      expect(enseignant(moi: EtatAbsence.enregistree).occupe, isTrue);
      expect(enseignant(statut: StatutSeance.annulee).occupe, isFalse);
    });

    test('un lieu illisible parmi plusieurs : aucun n est montre', () {
      const FamillesDuFuseau a = FamillesDuFuseau(fuseau: mecque, familles: 1);
      expect(enseignant(familles: const [a]).ailleurs, hasLength(1));
      expect(
        enseignant(
          familles: const [a, FamillesDuFuseau(fuseau: null, familles: 1)],
        ).ailleurs,
        isEmpty,
      );
      expect(
        enseignant(
          familles: [
            a,
            FamillesDuFuseau(
              fuseau: FuseauVu(
                fuseau: 'Europe/London',
                decalage: Duration.zero,
                prochainChangement: DateTime.utc(2027, 1, 2),
              ),
              familles: 1,
            ),
          ],
        ).ailleurs,
        isEmpty,
      );
    });
  });
}
