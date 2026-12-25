import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/emplacement_entree.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';

import '../../support/demo/classe_demo.dart';

void main() {
  final DateTime t0 = DonneesClasseDemo.debutUtc;
  final DateTime ouverture = DonneesClasseDemo.ouvertureUtc;
  final DateTime fin = DonneesClasseDemo.finPrevueUtc;
  final DateTime fermeture = DonneesClasseDemo.fermetureUtc;

  SessionClockVM horloge(
    DateTime maintenant, {
    bool connecte = false,
    NoticeDst? dst,
  }) => SessionClockVM.depuisFenetre(
    fenetre: DonneesClasseDemo.fenetre,
    maintenantServeurUtc: maintenant,
    horlogeUtilisateur: DonneesClasseDemo.horlogeUtilisateur,
    connecte: connecte,
    noticeDst: dst,
  );

  EmplacementEntree a(
    DateTime maintenant, {
    RoleEntree role = RoleEntree.eleve,
    bool connecte = false,
    bool preparation = false,
    NoticeDst? dst,
  }) => EmplacementEntree.pour(
    role: role,
    horloge: horloge(maintenant, connecte: connecte, dst: dst),
    nomClasse: DonneesClasseDemo.classe,
    preparationEnCours: preparation,
  );

  group('transitions', () {
    test('a venir : ligne d etat « Cours dans ... », pas de bouton', () {
      final EmplacementEntree e = a(t0.subtract(const Duration(hours: 3)));
      expect(e.etat, EtatEntree.aVenir);
      expect(e.forme, FormeEntree.ligne);
      expect(e.estBouton, isFalse);
      expect(e.libelle, 'Cours dans 3\u00A0h');
      expect(e.libelleLecteur, isNull);
    });

    test(
      'fenetre ouverte : Rejoindre (eleve, guidee), la salle (enseignant)',
      () {
        final DateTime m = t0.subtract(const Duration(minutes: 8));
        for (final RoleEntree role in <RoleEntree>[
          RoleEntree.eleve,
          RoleEntree.eleveGuide,
        ]) {
          final EmplacementEntree e = a(m, role: role);
          expect(e.etat, EtatEntree.fenetreOuverte);
          expect(e.forme, FormeEntree.bouton);
          // De T-20 a T-5, le bouton dit ce qu'il fait ; a T-5, il redevient «
          // Rejoindre ».
          expect(e.libelle, 'Essayer la caméra et le micro');
          expect(
            e.libelleLecteur,
            'Classe An-Nour\u00A0: essayer la caméra et le micro avant '
            "l'ouverture",
          );
          final EmplacementEntree t4 = a(
            t0.subtract(const Duration(minutes: 4)),
            role: role,
          );
          expect(t4.libelle, 'Rejoindre');
          expect(t4.libelleLecteur, 'Rejoindre la séance de Classe An-Nour');
          // A T-8, l'essai de la camera et du micro ; la salle ouvre a T-5.
          expect(
            e.detail,
            'Vous pouvez essayer votre caméra et votre micro. La salle ouvre '
            '5\u00A0minutes avant\u00A0; la séance commence dans 8\u00A0min.',
          );
          expect(
            a(t0.subtract(const Duration(minutes: 4)), role: role).detail,
            'La salle est ouverte. La séance commence dans 4\u00A0min.',
          );
        }
        // La salle de l'enseignant s'ouvre avec l'avant-salle, jamais « Essayer
        // ».
        final EmplacementEntree ens = a(m, role: RoleEntree.enseignant);
        expect(ens.libelle, 'Rejoindre la salle');
        expect(ens.essaiSeulement, isFalse);
        expect(
          a(
            t0.subtract(const Duration(minutes: 18)),
            role: RoleEntree.enseignant,
          ).libelle,
          'Rejoindre la salle',
        );
        expect(
          a(
            t0.subtract(const Duration(minutes: 5)),
            role: RoleEntree.enseignant,
          ).libelle,
          'Rejoindre la salle',
        );
        expect(ens.forme, FormeEntree.bouton);
      },
    );

    test('preparation en cours : ligne d etat', () {
      final EmplacementEntree e = a(
        t0.subtract(const Duration(minutes: 5)),
        role: RoleEntree.enseignant,
        preparation: true,
      );
      expect(e.etat, EtatEntree.preparation);
      expect(e.forme, FormeEntree.ligne);
      expect(e.libelle, 'Préparation en cours');
    });

    test('fenetre ouverte sans seance materialisee : ligne d etat et '
        '« Reessayer », jamais un bouton (revue CL-4.R, m3)', () {
      final DateTime m = t0.subtract(const Duration(minutes: 8));
      for (final RoleEntree role in RoleEntree.values) {
        final EmplacementEntree e = EmplacementEntree.pour(
          role: role,
          horloge: horloge(m),
          nomClasse: DonneesClasseDemo.classe,
          accesInverifiable: true,
        );
        expect(e.forme, FormeEntree.ligne, reason: role.name);
        expect(e.estBouton, isFalse);
        expect(e.etat, EtatEntree.indisponible);
        expect(
          e.libelle,
          "L'accès à la salle ne peut pas être vérifié pour le moment.",
        );
        expect(e.reessayer, isTrue);
      }
      // Avant l'ouverture, rien ne change : « Cours dans ... ».
      final EmplacementEntree avant = EmplacementEntree.pour(
        role: RoleEntree.eleve,
        horloge: horloge(t0.subtract(const Duration(hours: 3))),
        nomClasse: DonneesClasseDemo.classe,
        accesInverifiable: true,
      );
      expect(avant.etat, EtatEntree.aVenir);
    });

    test('attente avant le debut : deja dans la salle', () {
      final EmplacementEntree e = a(
        t0.subtract(const Duration(minutes: 3)),
        connecte: true,
      );
      expect(e.etat, EtatEntree.attente);
      expect(e.estBouton, isTrue);
      expect(
        e.detail,
        'Vous êtes dans la salle. La séance commence dans 3\u00A0min.',
      );
    });

    test('en direct puis temps prevu ecoule, jamais negatif (R6)', () {
      final EmplacementEntree direct = a(t0.add(const Duration(minutes: 10)));
      expect(direct.etat, EtatEntree.enDirect);
      // Le temps restant jusqu'a la fin prevue, a la minute.
      final int reste = fin.difference(t0).inMinutes - 10;
      expect(
        direct.detail,
        "C'est l'heure du cours · ${LibellesGroupe.tempsRestant(Duration(minutes: reste))}",
      );
      expect(direct.detail, isNot(contains('en direct')));
      final EmplacementEntree ecoule = a(fin.add(const Duration(minutes: 5)));
      expect(ecoule.etat, EtatEntree.enDirect);
      // Sans l'enseignant en classe, rien ne dit « en direct ».
      expect(ecoule.detail, 'Temps prévu écoulé');
      final EmplacementEntree sienne = a(
        fin.add(const Duration(minutes: 5)),
        role: RoleEntree.enseignant,
      );
      expect(sienne.detail, 'Séance en direct · Temps prévu écoulé');
      expect(ecoule.detail, isNot(contains('-')));
    });

    test('terminee, annulee, aucune : lignes d etat', () {
      expect(
        a(fermeture.add(const Duration(minutes: 1))).etat,
        EtatEntree.terminee,
      );
      final EmplacementEntree annulee = EmplacementEntree.pour(
        role: RoleEntree.eleve,
        horloge: horloge(t0),
        nomClasse: 'X',
        annulee: true,
      );
      expect(annulee.etat, EtatEntree.annulee);
      expect(annulee.forme, FormeEntree.ligne);
      final EmplacementEntree aucune = EmplacementEntree.pour(
        role: RoleEntree.enseignant,
        horloge: null,
        nomClasse: 'X',
      );
      expect(aucune.etat, EtatEntree.aucune);
    });

    test('hors ligne et lecture echouee : indisponible, Reessayer', () {
      for (final bool horsLigne in <bool>[true, false]) {
        final EmplacementEntree e = EmplacementEntree.pour(
          role: RoleEntree.eleve,
          horloge: horloge(t0.subtract(const Duration(minutes: 5))),
          nomClasse: 'X',
          horsLigne: horsLigne,
          lectureEchouee: !horsLigne,
        );
        expect(e.etat, EtatEntree.indisponible);
        expect(e.forme, FormeEntree.ligne);
        expect(e.reessayer, isTrue);
      }
    });
  });

  group('bornes', () {
    test('T-20 exact : la fenetre est ouverte, une seconde avant non', () {
      expect(t0.difference(ouverture), const Duration(minutes: 20));
      expect(a(ouverture).etat, EtatEntree.fenetreOuverte);
      final EmplacementEntree avant = a(
        ouverture.subtract(const Duration(seconds: 1)),
      );
      expect(avant.etat, EtatEntree.aVenir);
      expect(avant.libelle, 'Cours dans 20\u00A0min');
    });

    test('T0 exact : en direct', () {
      expect(a(t0).etat, EtatEntree.enDirect);
      final EmplacementEntree juste = a(
        t0.subtract(const Duration(seconds: 30)),
      );
      expect(juste.etat, EtatEntree.fenetreOuverte);
      expect(
        juste.detail,
        "La salle est ouverte. La séance commence dans moins d'une minute.",
      );
    });

    test('fin prevue exacte : temps ecoule ; fermeture : terminee', () {
      expect(a(fin).detail, contains('Temps prévu écoulé'));
      expect(a(fermeture).etat, EtatEntree.terminee);
    });

    test('aucun temps negatif, meme avec un restant negatif injecte', () {
      final SessionClockVM h = horloge(t0.subtract(const Duration(hours: 2)));
      final SessionClockVM faux = SessionClockVM(
        debutUtc: h.debutUtc,
        finPrevueUtc: h.finPrevueUtc,
        joinOpensAtUtc: h.joinOpensAtUtc,
        fenetreAcces: h.fenetreAcces,
        graceApresFin: h.graceApresFin,
        horlogeUtilisateur: h.horlogeUtilisateur,
        phase: PhaseSeance.avantFenetre,
        rejoindreOuvert: false,
        calculeeAUtc: h.calculeeAUtc,
      );
      final EmplacementEntree e = EmplacementEntree.pour(
        role: RoleEntree.eleve,
        horloge: faux,
        nomClasse: 'X',
      );
      expect(e.libelle, "Cours dans moins d'une minute");
      for (int s = -7200; s <= 7200; s += 97) {
        final EmplacementEntree x = a(t0.add(Duration(seconds: s)));
        expect(x.libelle, isNot(contains('-')));
        expect(x.detail ?? '', isNot(contains('-')));
      }
    });

    test(
      'saut d horloge : recalcul depuis le nouvel instant, sans compteur',
      () {
        final EmplacementEntree avant = a(
          t0.subtract(const Duration(hours: 1)),
        );
        expect(avant.etat, EtatEntree.aVenir);
        // Retour d'arriere-plan 70 min plus tard : l'etat saute sans etape.
        final EmplacementEntree apres = a(t0.add(const Duration(minutes: 10)));
        expect(apres.etat, EtatEntree.enDirect);
        // Correction d'horloge en arriere : on revient a l'etat de l'instant.
        final EmplacementEntree recul = a(
          t0.subtract(const Duration(hours: 1)),
        );
        expect(recul.libelle, avant.libelle);
        expect(recul.etat, EtatEntree.aVenir);
      },
    );
  });

  group('annonces et DST', () {
    test('annonce seulement aux changements d etat, jamais le decompte', () {
      final EmplacementEntree e1 = a(t0.subtract(const Duration(hours: 2)));
      final EmplacementEntree e2 = a(t0.subtract(const Duration(hours: 1)));
      expect(e1.annonceDepuis(null), 'Séance à venir');
      expect(e2.annonceDepuis(e1), isNull);
      final EmplacementEntree e3 = a(t0.subtract(const Duration(minutes: 5)));
      expect(e3.annonceDepuis(e2), 'La salle est ouverte');
      expect(e3.annonce, isNot(contains('min')));
    });

    test('C1-FENETRE : l ouverture a T-5 s annonce une fois, a la place de '
        'l annonce de l avant-salle (revue adverse, point 5)', () {
      final EmplacementEntree t8 = a(t0.subtract(const Duration(minutes: 8)));
      final EmplacementEntree t6 = a(t0.subtract(const Duration(minutes: 6)));
      final EmplacementEntree t5 = a(t0.subtract(const Duration(minutes: 5)));
      final EmplacementEntree t4 = a(t0.subtract(const Duration(minutes: 4)));
      // Meme etat de l'emplacement de T-20 a l'entree en classe : seul
      // `essaiSeulement` change a T-5.
      expect(t8.etat, t5.etat);
      expect(t8.essaiSeulement, isTrue);
      expect(t5.essaiSeulement, isFalse);
      expect(t8.annonce, t.avantSalle.haloTitre);
      // Le decompte de l'avant-salle ne s'annonce pas.
      expect(t6.annonceDepuis(t8), isNull);
      // T-5 : annonce une fois, la nouvelle remplace l'ancienne.
      expect(t5.annonceDepuis(t6), 'La salle est ouverte');
      expect(t5.annonceDepuis(t6), isNot(t6.annonce));
      // Puis plus rien jusqu'au prochain changement.
      expect(t4.annonceDepuis(t5), isNull);
    });

    test('avis DST quand l heure bouge, rien sinon', () {
      final EmplacementEntree avec = a(
        t0.subtract(const Duration(hours: 3)),
        dst: DonneesClasseDemo.noticeDst,
      );
      expect(
        avec.avisDst,
        "Changement d'heure\u00A0: le cours passera de 18:00 à 17:00.",
      );
      expect(avec.etat, EtatEntree.aVenir);
      final EmplacementEntree sans = a(
        t0.subtract(const Duration(hours: 3)),
        dst: NoticeDst(
          transitionUtc: DateTime.utc(2026, 10, 25, 1),
          fuseauConcerne: 'Africa/Conakry',
          heureAvantRendue: '16:00',
          heureApresRendue: '16:00',
          echeance: EcheanceDst.j7,
        ),
      );
      expect(sans.avisDst, isNull);
    });
  });

  test('chaque situation de demonstration se resout pour chaque role', () {
    for (final RoleEntree role in RoleEntree.values) {
      for (final EtatDemoClasse etat in EtatDemoClasse.values) {
        final EmplacementEntree e = DonneesClasseDemo.emplacement(role, etat);
        expect(e.libelle, isNotEmpty);
      }
    }
    expect(DonneesClasseDemo.actions.length, lessThanOrEqualTo(3));
    expect(DonneesClasseDemo.ressources, hasLength(3));
    expect(DonneesClasseDemo.enseignant.photoUrlOuCle, isNull);
  });

  // Au-dela du jour, le formateur unique parle en jours.
  test('enseignant, a plus de 48 h : en jours, jamais en heures', () {
    const Duration reste = Duration(hours: 116, minutes: 52);
    final EmplacementEntree e = a(
      t0.subtract(reste),
      role: RoleEntree.enseignant,
    );
    expect(e.etat, EtatEntree.aVenir);
    final DateTime debut = t0.toLocal();
    final DateTime depuis = debut.subtract(reste);
    final int jours = DateTime.utc(
      debut.year,
      debut.month,
      debut.day,
    ).difference(DateTime.utc(depuis.year, depuis.month, depuis.day)).inDays;
    expect(
      e.libelle,
      LibellesGroupe.insecable(
        t.enseignant.journee.minuteurJours(jours: jours),
      ),
    );
    expect(e.libelle, isNot(contains('116')));
    expect(e.libelle, startsWith('Dans'));
  });
}
