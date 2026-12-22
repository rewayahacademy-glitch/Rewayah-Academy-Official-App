import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';

/// Ce que l'application lit des reponses de la fonction des gestes.
void main() {
  group('faire reciter', () {
    test('aucun echec : ouverte', () {
      expect(
        issueRecitationDepuis(<String, Object?>{
          'applique': true,
          'motif': null,
          'fermes': 3,
          'echecs': 0,
        }),
        IssueRecitation.ouverte,
      );
      expect(
        issueRecitationDepuis(<String, Object?>{'applique': true}),
        IssueRecitation.ouverte,
        reason: 'un serveur qui ne compte pas les echecs',
      );
    });

    test('un micro non regle : ouverte en partie', () {
      expect(
        issueRecitationDepuis(<String, Object?>{
          'applique': true,
          'fermes': 2,
          'echecs': 1,
        }),
        IssueRecitation.ouverteEnPartie,
      );
    });

    test('un refus reste un refus, meme avec des echecs', () {
      expect(
        issueRecitationDepuis(<String, Object?>{
          'applique': false,
          'motif': 'recitant_absent',
          'echecs': 0,
        }),
        IssueRecitation.recitantAbsent,
      );
    });
  });

  test('couper le micro : « rien a faire » seulement si le serveur le dit', () {
    expect(gesteApplique(<String, Object?>{'applique': false}), isFalse);
    expect(gesteApplique(<String, Object?>{'applique': true}), isTrue);
    expect(gesteApplique(null), isTrue);
  });
}
