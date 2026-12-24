// Le bouton principal d'une seance selon son moment. Toutes les transitions,
// sans widget : l'etat sort de l'heure, du statut de la salle et du cahier.
// Jamais de bouton grise : chaque etat a un sens.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/cta_seance.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';

import '../../support/harnais.dart';

const Duration _fenetre = Duration(minutes: 10);
const Duration _grace = Duration(minutes: 15);

/// Seance de 45 minutes : 17 h 30 a 18 h 15.
final DateTime _debut = DateTime(2026, 9, 28, 17, 30);
final DateTime _fin = DateTime(2026, 9, 28, 18, 15);

CtaSeance _cta(
  DateTime maintenant, {
  StatutSeance? statut = StatutSeance.planifiee,
  bool cahierDepose = false,
  EtatPoint point = EtatPoint.horsRegle,
}) => ctaSeance(
  maintenant: maintenant,
  debut: _debut,
  fin: _fin,
  cahierDepose: cahierDepose,
  statut: statut,
  fenetreAcces: _fenetre,
  graceApresFin: _grace,
  point: point,
);

void main() {
  group('apres le cours : le point de fin de seance avant le cahier', () {
    final DateTime apres = DateTime(2026, 9, 28, 18, 40);
    EtatCtaSeance etat(
      EtatPoint point, {
      bool cahier = false,
      StatutSeance statut = StatutSeance.terminee,
    }) => _cta(apres, statut: statut, cahierDepose: cahier, point: point).etat;

    test('la date de depart de la regle vient du serveur', () {
      final EtatsPoints lus = EtatsPoints.depuisLecture(<String, Object?>{
        'debut': '2026-12-11T15:52:11Z',
        'seances': <String, Object?>{'s1': 'envoye', 's2': 'a_ecrire'},
      });
      expect(
        lus.pour('avant', DateTime.utc(2026, 12, 10, 18)),
        EtatPoint.horsRegle,
      );
      expect(
        lus.pour('apres', DateTime.utc(2026, 12, 12, 18)),
        EtatPoint.inconnu,
      );
      expect(lus.pour('s1', DateTime.utc(2026, 12, 12)), EtatPoint.envoye);
      expect(lus.pour('s2', DateTime.utc(2026, 12, 12)), EtatPoint.aEcrire);
    });

    test('sans reglage, aucune seance n attend de point', () {
      final EtatsPoints lus = EtatsPoints.depuisLecture(<String, Object?>{
        'debut': null,
        'seances': <String, Object?>{},
      });
      expect(lus.pour('x', DateTime.utc(2026, 12, 12)), EtatPoint.horsRegle);
      expect(
        EtatsPoints.illisible.pour('x', DateTime.utc(2026, 12, 12)),
        EtatPoint.inconnu,
      );
    });

    test('avant la regle : le cahier', () {
      expect(etat(EtatPoint.horsRegle), EtatCtaSeance.remplirCahier);
      expect(etat(EtatPoint.horsRegle, cahier: true), EtatCtaSeance.voirCahier);
    });

    test('point attendu : le point, meme si un cahier est depose', () {
      expect(etat(EtatPoint.aEcrire), EtatCtaSeance.remplirPoint);
      expect(etat(EtatPoint.aEcrire, cahier: true), EtatCtaSeance.remplirPoint);
    });

    test('etat pas encore rendu : le point, jamais le cahier', () {
      expect(etat(EtatPoint.inconnu), EtatCtaSeance.remplirPoint);
    });

    test('point envoye : le revoir ; le cahier seulement s il reste du', () {
      expect(etat(EtatPoint.envoye, cahier: true), EtatCtaSeance.voirPoint);
      expect(etat(EtatPoint.envoye), EtatCtaSeance.remplirCahier);
    });

    test('personne present, eleve absent, incident : le cahier reste du', () {
      expect(etat(EtatPoint.sansPresent), EtatCtaSeance.remplirCahier);
      for (final StatutSeance s in <StatutSeance>[
        StatutSeance.eleveAbsent,
        StatutSeance.incidentTechnique,
      ]) {
        expect(
          etat(EtatPoint.inconnu, statut: s),
          EtatCtaSeance.remplirCahier,
          reason: s.name,
        );
      }
    });

    test('pendant le cours, rien ne change', () {
      expect(
        _cta(DateTime(2026, 9, 28, 17, 50), point: EtatPoint.aEcrire).etat,
        EtatCtaSeance.rejoindre,
      );
    });
  });

  group('ctaSeance : les transitions dans l ordre du temps', () {
    test('avant l ouverture de la salle : Preparer la seance', () {
      final CtaSeance c = _cta(DateTime(2026, 9, 28, 9));
      expect(c.etat, EtatCtaSeance.preparer);
      expect(c.enDirect, isFalse);
      // Une minute avant l'ouverture (T-10) : encore Preparer.
      expect(
        _cta(DateTime(2026, 9, 28, 17, 19, 59)).etat,
        EtatCtaSeance.preparer,
      );
    });

    test(
      'salle ouverte avant T0 : Rejoindre la salle, pas encore en direct',
      () {
        final CtaSeance c = _cta(DateTime(2026, 9, 28, 17, 20));
        expect(c.etat, EtatCtaSeance.rejoindre);
        expect(c.enDirect, isFalse);
        expect(_cta(DateTime(2026, 9, 28, 17, 29)).enDirect, isFalse);
      },
    );

    test('pendant le creneau : Rejoindre la salle et En direct', () {
      for (final DateTime m in <DateTime>[
        _debut,
        DateTime(2026, 9, 28, 17, 50),
        DateTime(2026, 9, 28, 18, 14, 59),
      ]) {
        final CtaSeance c = _cta(m);
        expect(c.etat, EtatCtaSeance.rejoindre, reason: '$m');
        expect(c.enDirect, isTrue, reason: '$m');
      }
    });

    test('temps ecoule, cahier non depose : Remplir le cahier', () {
      final CtaSeance c = _cta(
        DateTime(2026, 9, 28, 18, 40),
        statut: StatutSeance.terminee,
      );
      expect(c.etat, EtatCtaSeance.remplirCahier);
      expect(c.enDirect, isFalse);
    });

    test('temps ecoule, cahier depose : Voir le cahier', () {
      final CtaSeance c = _cta(
        DateTime(2026, 9, 28, 18, 40),
        statut: StatutSeance.terminee,
        cahierDepose: true,
      );
      expect(c.etat, EtatCtaSeance.voirCahier);
    });
  });

  group('ctaSeance : un cours qui deborde', () {
    // Apres fin prevue + delai (grace), plus aucun bouton d'acces actif, meme
    // si le statut serveur dit encore « en cours ». Dans la grace, « Rejoindre
    // » reste.
    test(
      'salle ouverte : Rejoindre dans la grace, plus apres fin + grace (S08)',
      () {
        for (final DateTime m in <DateTime>[
          DateTime(2026, 9, 28, 18, 15),
          DateTime(2026, 9, 28, 18, 29),
        ]) {
          final CtaSeance c = _cta(m, statut: StatutSeance.enCours);
          expect(c.etat, EtatCtaSeance.rejoindre, reason: '$m');
          expect(c.enDirect, isTrue, reason: '$m');
        }
        for (final DateTime m in <DateTime>[
          DateTime(2026, 9, 28, 18, 30),
          DateTime(2026, 9, 28, 19, 30),
        ]) {
          final CtaSeance c = _cta(m, statut: StatutSeance.enCours);
          expect(c.etat, EtatCtaSeance.remplirCahier, reason: '$m');
          expect(c.enDirect, isFalse, reason: '$m');
        }
      },
    );

    test('la salle se ferme : le bouton passe au cahier', () {
      // Dans la grace (18 h 29), le statut serveur decide ; a fin + grace
      // (18 h 30), S08 ferme meme un statut encore « en cours ».
      final DateTime m = DateTime(2026, 9, 28, 18, 29);
      expect(
        _cta(m, statut: StatutSeance.enCours).etat,
        EtatCtaSeance.rejoindre,
      );
      expect(
        _cta(m, statut: StatutSeance.terminee).etat,
        EtatCtaSeance.remplirCahier,
      );
    });

    test('sans statut lisible, la grace tranche', () {
      expect(
        _cta(DateTime(2026, 9, 28, 18, 20), statut: null).etat,
        EtatCtaSeance.rejoindre,
      );
      expect(
        _cta(DateTime(2026, 9, 28, 18, 31), statut: null).etat,
        EtatCtaSeance.remplirCahier,
      );
    });
  });

  group('ctaSeance : cas limites', () {
    test('un cours clos en avance passe au cahier sans attendre la fin', () {
      final CtaSeance c = _cta(
        DateTime(2026, 9, 28, 17, 50),
        statut: StatutSeance.terminee,
      );
      expect(c.etat, EtatCtaSeance.remplirCahier);
      expect(c.enDirect, isFalse);
    });

    test('eleve absent et incident technique : le cahier reste du', () {
      for (final StatutSeance s in <StatutSeance>[
        StatutSeance.eleveAbsent,
        StatutSeance.incidentTechnique,
      ]) {
        expect(
          _cta(DateTime(2026, 9, 28, 18, 40), statut: s).etat,
          EtatCtaSeance.remplirCahier,
        );
      }
    });

    test('annulee ou enseignant absent : Voir la Classe, a toute heure', () {
      for (final StatutSeance s in <StatutSeance>[
        StatutSeance.annulee,
        StatutSeance.annuleeTard,
        StatutSeance.enseignantAbsent,
      ]) {
        for (final DateTime m in <DateTime>[
          DateTime(2026, 9, 28, 9),
          DateTime(2026, 9, 28, 17, 45),
          DateTime(2026, 9, 28, 20),
        ]) {
          expect(
            _cta(m, statut: s).etat,
            EtatCtaSeance.voirClasse,
            reason: '$s $m',
          );
        }
      }
    });

    test('toujours un sens : aucun instant ne laisse l etat sans reponse', () {
      for (int minute = 0; minute < 24 * 60; minute += 5) {
        final DateTime m = DateTime(2026, 9, 28).add(Duration(minutes: minute));
        for (final StatutSeance? s in <StatutSeance?>[
          null,
          ...StatutSeance.values,
        ]) {
          for (final bool depose in <bool>[false, true]) {
            expect(
              () => _cta(m, statut: s, cahierDepose: depose),
              returnsNormally,
            );
          }
        }
      }
    });
  });

  group('seanceDeLaCarte : la seance dont le bouton agit', () {
    SeanceEnseignant seance(
      String id,
      int heure, {
      StatutSeance statut = StatutSeance.planifiee,
      bool depose = false,
    }) => seanceDeTest(
      id: id,
      debut: DateTime(2026, 9, 28, heure),
      statut: statut,
      cahierDepose: depose,
    );

    SeanceEnseignant? choisir(List<SeanceEnseignant> l, DateTime m) =>
        seanceDeLaCarte(l, m, fenetreAcces: _fenetre, graceApresFin: _grace);

    test('rien a montrer : aucune seance', () {
      expect(
        choisir(const <SeanceEnseignant>[], DateTime(2026, 9, 28, 9)),
        isNull,
      );
    });

    test('la salle ouverte passe avant tout', () {
      final SeanceEnseignant en = seance('a', 9, statut: StatutSeance.enCours);
      final SeanceEnseignant suivante = seance('b', 14);
      expect(
        choisir(<SeanceEnseignant>[
          suivante,
          en,
        ], DateTime(2026, 9, 28, 10, 20))?.id,
        'a',
      );
    });

    test('le cahier manquant passe avant la seance suivante', () {
      final SeanceEnseignant finie = seance(
        'a',
        9,
        statut: StatutSeance.terminee,
      );
      final SeanceEnseignant suivante = seance('b', 14);
      expect(
        choisir(<SeanceEnseignant>[
          finie,
          suivante,
        ], DateTime(2026, 9, 28, 11))?.id,
        'a',
      );
    });

    test('le prochain cours d abord, quand « A terminer » montre le cahier '
        '(pilote, 23/12/2026)', () {
      final SeanceEnseignant finie = seance(
        'a',
        9,
        statut: StatutSeance.terminee,
      );
      final SeanceEnseignant suivante = seance('b', 14);
      SeanceEnseignant? carte(List<SeanceEnseignant> l) => seanceDeLaCarte(
        l,
        DateTime(2026, 9, 28, 11),
        fenetreAcces: _fenetre,
        graceApresFin: _grace,
        dejaDansATerminer: (SeanceEnseignant s) => s.id == 'a',
      );
      expect(carte(<SeanceEnseignant>[finie, suivante])?.id, 'b');
      // Demain ou plus tard : le cahier garde la carte.
      final SeanceEnseignant demain = seanceDeTest(
        id: 'd',
        debut: DateTime(2026, 9, 29, 9),
        statut: StatutSeance.planifiee,
      );
      expect(carte(<SeanceEnseignant>[finie, demain])?.id, 'a');
      // Sans cours a venir, la carte garde le cahier.
      expect(carte(<SeanceEnseignant>[finie])?.id, 'a');
    });

    test('la salle de la suivante ouverte l emporte sur le cahier', () {
      final SeanceEnseignant finie = seance(
        'a',
        9,
        statut: StatutSeance.terminee,
      );
      final SeanceEnseignant suivante = seance('b', 11);
      expect(
        choisir(<SeanceEnseignant>[
          finie,
          suivante,
        ], DateTime(2026, 9, 28, 10, 55))?.id,
        'b',
      );
    });

    test('cahier depose et rien apres : Voir le cahier', () {
      final SeanceEnseignant finie = seance(
        'a',
        9,
        statut: StatutSeance.terminee,
        depose: true,
      );
      expect(
        choisir(<SeanceEnseignant>[finie], DateTime(2026, 9, 28, 11))?.id,
        'a',
      );
    });

    test('cahier depose et une seance a venir : la seance a venir', () {
      final SeanceEnseignant finie = seance(
        'a',
        9,
        statut: StatutSeance.terminee,
        depose: true,
      );
      final SeanceEnseignant suivante = seance('b', 14);
      expect(
        choisir(<SeanceEnseignant>[
          finie,
          suivante,
        ], DateTime(2026, 9, 28, 11))?.id,
        'b',
      );
    });

    test('une seance annulee n est jamais retenue', () {
      final SeanceEnseignant annulee = seance(
        'a',
        9,
        statut: StatutSeance.annulee,
      );
      expect(
        choisir(<SeanceEnseignant>[annulee], DateTime(2026, 9, 28, 8)),
        isNull,
      );
    });

    test('un cahier d un autre jour reste a la rubrique A terminer', () {
      final SeanceEnseignant hier = seanceDeTest(
        id: 'h',
        debut: DateTime(2026, 9, 27, 9),
        statut: StatutSeance.terminee,
      );
      expect(
        choisir(<SeanceEnseignant>[hier], DateTime(2026, 9, 28, 11)),
        isNull,
      );
    });

    test(
      'un cours sans seance en base : Rejoindre, puis il quitte la carte',
      () {
        final SeanceEnseignant cours = SeanceEnseignant.coursSansSeance(
          <String, dynamic>{
            'groupe_id': 'g',
            'debut_utc': DateTime(2026, 9, 28, 9).toUtc().toIso8601String(),
            'fin_prevue_utc': DateTime(
              2026,
              9,
              28,
              10,
              30,
            ).toUtc().toIso8601String(),
          },
        );
        expect(
          choisir(<SeanceEnseignant>[cours], DateTime(2026, 9, 28, 9, 25)),
          same(cours),
        );
        expect(
          choisir(<SeanceEnseignant>[
            cours,
          ], DateTime(2026, 9, 28, 10, 30).add(_grace)),
          isNull,
        );
      },
    );
  });
  group('cahier hebdomadaire (31/10/2026)', () {
    test('semaine deja couverte : plus de Remplir le cahier, '
        'ni de cahier en attente', () {
      final SeanceEnseignant s = SeanceEnseignant.depuisJson(<String, dynamic>{
        'session_id': 's',
        'started_at': _debut.toUtc().toIso8601String(),
        'ended_at': _fin.toUtc().toIso8601String(),
        'status': 'ended',
        'cahier_depose': false,
        'cahier_semaine_depose': true,
      });
      expect(s.cahierDepose, isFalse);
      expect(s.cahierAJour, isTrue);
      expect(s.attendSonCahier, isFalse);
      expect(
        ctaDeSeance(
          s,
          DateTime(2026, 9, 28, 19),
          fenetreAcces: _fenetre,
          graceApresFin: _grace,
        ).etat,
        EtatCtaSeance.voirCahier,
      );
    });

    test('semaine non couverte : Remplir le cahier, obligatoire', () {
      final SeanceEnseignant s = SeanceEnseignant.depuisJson(<String, dynamic>{
        'session_id': 's',
        'started_at': _debut.toUtc().toIso8601String(),
        'ended_at': _fin.toUtc().toIso8601String(),
        'status': 'ended',
        'cahier_depose': false,
        'cahier_semaine_depose': false,
      });
      expect(s.attendSonCahier, isTrue);
      expect(
        ctaDeSeance(
          s,
          DateTime(2026, 9, 28, 19),
          fenetreAcces: _fenetre,
          graceApresFin: _grace,
        ).etat,
        EtatCtaSeance.remplirCahier,
      );
    });
  });

  // L'enseignant n'a plus d'etape « essai seulement ».
  group('SALLE-20-ENSEIGNANT : la salle de l enseignant des T-20', () {
    CtaSeance a(DateTime m) => ctaSeance(
      maintenant: m,
      debut: _debut,
      fin: _fin,
      cahierDepose: false,
      statut: StatutSeance.planifiee,
      fenetreAcces: const Duration(minutes: 20),
      graceApresFin: _grace,
    );

    test('T-20, T-15, T-5 et T-4 : Rejoindre, jamais l essai', () {
      for (final Duration avant in <Duration>[
        const Duration(minutes: 20),
        const Duration(minutes: 15),
        const Duration(minutes: 5, seconds: 1),
        const Duration(minutes: 5),
        const Duration(minutes: 4),
      ]) {
        final CtaSeance c = a(_debut.subtract(avant));
        expect(c.etat, EtatCtaSeance.rejoindre);
        expect(c.essaiSeulement, isFalse);
      }
      // Une seconde avant T-20 : preparer.
      expect(
        a(_debut.subtract(const Duration(minutes: 20, seconds: 1))).etat,
        EtatCtaSeance.preparer,
      );
    });

    test('en direct et apres : jamais l essai', () {
      expect(a(_debut).essaiSeulement, isFalse);
      expect(a(_fin.add(const Duration(minutes: 1))).essaiSeulement, isFalse);
    });

    test('ctaSelonServeur : avec ou sans heure du serveur, jamais l essai', () {
      const Duration avance = Duration(minutes: 3);
      final DateTime appareil = _debut.subtract(const Duration(minutes: 15));
      for (final DateTime? serveur in <DateTime?>[
        appareil.subtract(avance),
        null,
      ]) {
        final CtaSeance c = ctaSelonServeur(
          a(appareil),
          debut: _debut,
          maintenantAppareil: appareil,
          maintenantServeur: serveur,
        );
        expect(c.etat, EtatCtaSeance.rejoindre);
        expect(c.essaiSeulement, isFalse);
      }
      // En direct : rien ne change.
      final CtaSeance direct = a(_debut);
      expect(
        ctaSelonServeur(
          direct,
          debut: _debut,
          maintenantAppareil: _debut,
          maintenantServeur: null,
        ),
        same(direct),
      );
    });
  });

  group('S08 : le depassement regle pour la Classe, pas le quart d heure', () {
    SeanceEnseignant ouverte() => SeanceEnseignant.depuisJson(<String, dynamic>{
      'session_id': 's',
      'groupe_id': 'g1',
      'started_at': _debut.toUtc().toIso8601String(),
      'ended_at': _fin.toUtc().toIso8601String(),
      'status': 'in_progress',
      'cahier_depose': false,
    });
    final DateTime apres = _fin.add(const Duration(minutes: 4));

    test('delai de 1 min : plus de bouton ni de direct 4 min apres la fin', () {
      final CtaSeance cta = ctaDeSeance(
        ouverte(),
        apres,
        fenetreAcces: _fenetre,
        graceApresFin: _grace,
        graceDe: (String? g) => const Duration(minutes: 1),
      );
      expect(cta.etat, isNot(EtatCtaSeance.rejoindre));
      expect(cta.enDirect, isFalse);
    });

    test('sans delai lu, le repli de core reste le quart d heure', () {
      expect(
        ctaDeSeance(
          ouverte(),
          apres,
          fenetreAcces: _fenetre,
          graceApresFin: _grace,
        ).etat,
        EtatCtaSeance.rejoindre,
      );
    });
  });
}
