import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/identite/nom_a_verifier.dart';

void main() {
  group('motifsNom : les memes cas que le serveur', () {
    test('un nom propre n\'a aucun motif', () {
      expect(motifsNom('Amina', 'Test'), isEmpty);
    });
    test('bah bah : mot repete dans le nom, sans casse', () {
      expect(motifsNom('Mariama', 'Bah Bah'), <MotifNom>[
        MotifNom.motRepeteDansNom,
      ]);
      expect(motifsNom('Mariama', 'BAH  bah'), <MotifNom>[
        MotifNom.motRepeteDansNom,
      ]);
    });
    test('le nom finit le prenom, sans casse ni accents', () {
      expect(motifsNom('Amina Diallo', 'diallo'), <MotifNom>[
        MotifNom.nomDansPrenom,
      ]);
      expect(motifsNom('Amélie Dupré', 'DUPRE'), <MotifNom>[
        MotifNom.nomDansPrenom,
      ]);
    });
    test('un prenom d\'un mot n\'est jamais signale pour le nom', () {
      expect(motifsNom('Amina', 'Amina'), isEmpty);
    });
    test('mot repete dans le prenom', () {
      expect(motifsNom('Karim Karim', 'Diallo'), <MotifNom>[
        MotifNom.motRepeteDansPrenom,
      ]);
    });
    test('le cas de production : deux motifs ensemble', () {
      expect(motifsNom('Amina Bah', 'Bah Bah'), <MotifNom>[
        MotifNom.motRepeteDansNom,
        MotifNom.nomDansPrenom,
      ]);
    });
    test('arabe : voyelles breves ignorees', () {
      expect(motifsNom('محمد', 'محمّد محمد'), <MotifNom>[
        MotifNom.motRepeteDansNom,
      ]);
    });
    test('vide et trait d\'union', () {
      expect(motifsNom('', '  '), isEmpty);
      expect(motifsNom('Jean-Jean', 'Test'), isEmpty);
    });
  });

  group('propositions', () {
    test('sansMotRepete garde l\'ecriture des autres mots', () {
      expect(sansMotRepete('Bah  BAH'), 'Bah');
      expect(sansMotRepete('Ben Ali Ali'), 'Ben Ali');
    });
    test('prenomSansNom retire le dernier mot seulement s\'il est le nom', () {
      expect(prenomSansNom('Amina Bah', 'Bah'), 'Amina');
      expect(prenomSansNom('Amina Bah', 'Diallo'), 'Amina Bah');
      expect(prenomSansNom('Bah', 'Bah'), 'Bah');
    });
  });

  group('verifierNom : jamais de correction sans reponse', () {
    test('sans reponse, la question reste et rien ne change', () {
      final VerificationNom v = verifierNom('Mariama', 'Bah Bah');
      expect(v.termine, isFalse);
      expect(v.constat!.motif, MotifNom.motRepeteDansNom);
      expect(v.nom, 'Bah Bah');
      expect(v.constat!.nomPropose, 'Bah');
    });
    test('« oui, c\'est voulu » garde le nom et ne repose pas la question', () {
      final VerificationNom v = verifierNom(
        'Mohamed',
        'Salah Salah',
        reponse: const ReponseNom(ChoixNom.voulu),
      );
      expect(v.termine, isTrue);
      expect(v.nom, 'Salah Salah');
      expect(v.acceptes, contains(MotifNom.motRepeteDansNom));
    });
    test('la correction proposee est appliquee, puis la suite est posee', () {
      final VerificationNom v = verifierNom(
        'Amina Bah',
        'Bah Bah',
        reponse: const ReponseNom(ChoixNom.propose),
      );
      expect(v.nom, 'Bah');
      expect(v.constat!.motif, MotifNom.nomDansPrenom);
      final VerificationNom w = verifierNom(
        v.prenom,
        v.nom,
        acceptes: v.acceptes,
        reponse: const ReponseNom(ChoixNom.propose),
      );
      expect(w.termine, isTrue);
      expect(w.prenom, 'Amina');
      expect(w.nom, 'Bah');
    });
    test('la carte « Autre » remplace le champ de la question', () {
      final VerificationNom v = verifierNom(
        'Mariama',
        'Bah Bah',
        reponse: const ReponseNom(ChoixNom.libre, texte: ' Barry '),
      );
      expect(v.termine, isTrue);
      expect(v.nom, 'Barry');
    });
    test('« Autre » sans texte n\'est pas une reponse', () {
      final VerificationNom v = verifierNom(
        'Mariama',
        'Bah Bah',
        reponse: const ReponseNom(ChoixNom.libre),
      );
      expect(v.termine, isFalse);
    });
    test('nomSeulement ignore le prenom', () {
      expect(
        verifierNom('Amina Bah', 'Bah', nomSeulement: true).termine,
        isTrue,
      );
      expect(
        verifierNom('Amina', 'Bah Bah', nomSeulement: true).termine,
        isFalse,
      );
    });
  });
}
