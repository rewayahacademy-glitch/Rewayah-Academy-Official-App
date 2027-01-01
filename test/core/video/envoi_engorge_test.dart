import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/repli_audio.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

/// Une liaison TCP trop etroite empile tout derriere l'image : l'aller-retour
/// grimpe, LiveKit dit « excellente ». La garde le voit, et ne rend l'image que
/// quand la liaison tient.
void main() {
  final DateTime depart = DateTime(2027);
  DateTime a(int s) => depart.add(Duration(seconds: s));

  group('GardeEngorgement', () {
    test('les allers-retours de la tablette du 01/01 : engorge avant 10 s', () {
      final GardeEngorgement g = GardeEngorgement();
      // Mesures lues dans la supervision ce jour-la.
      expect(g.mesurer(a: a(0), allerRetour: 0.932, reponses: 10), isFalse);
      expect(g.mesurer(a: a(5), allerRetour: 8.532, reponses: 11), isTrue);
      for (final (int s, double v) in <(int, double)>[
        (15, 14.077),
        (35, 21.632),
        (60, 36.741),
        (80, 45.62),
      ]) {
        expect(g.mesurer(a: a(s), allerRetour: v, reponses: s), isTrue);
      }
    });

    test('un pic seul ne coupe rien ; le meme qui dure, si', () {
      final GardeEngorgement g = GardeEngorgement();
      expect(g.mesurer(a: a(0), allerRetour: 2, reponses: 1), isFalse);
      expect(g.mesurer(a: a(2), allerRetour: 0.3, reponses: 2), isFalse);
      expect(g.mesurer(a: a(4), allerRetour: 2, reponses: 3), isFalse);
      expect(g.mesurer(a: a(6), allerRetour: 2, reponses: 4), isFalse);
      expect(g.mesurer(a: a(8), allerRetour: 2, reponses: 5), isTrue);
    });

    test('plus aucune reponse depuis 8 s : engorge, meme si le dernier '
        'aller-retour lu etait bon', () {
      final GardeEngorgement g = GardeEngorgement();
      for (int s = 0; s < 8; s += 2) {
        expect(g.mesurer(a: a(s), allerRetour: 0.2, reponses: 5), isFalse);
      }
      expect(g.mesurer(a: a(8), allerRetour: 0.2, reponses: 5), isTrue);
    });

    test('une page endormie puis reveillee n\'est pas un silence du lien', () {
      final GardeEngorgement g = GardeEngorgement()
        ..mesurer(a: a(0), allerRetour: 0.2, reponses: 5);
      expect(g.mesurer(a: a(90), allerRetour: 0.2, reponses: 5), isFalse);
    });

    test('libre seulement apres 10 s saines de suite', () {
      final GardeEngorgement g = GardeEngorgement()
        ..mesurer(a: a(0), allerRetour: 9, reponses: 1);
      expect(g.mesurer(a: a(2), allerRetour: 0.3, reponses: 2), isTrue);
      expect(g.mesurer(a: a(6), allerRetour: 1, reponses: 3), isTrue);
      expect(g.mesurer(a: a(8), allerRetour: 0.3, reponses: 4), isTrue);
      expect(g.mesurer(a: a(12), allerRetour: 0.3, reponses: 5), isTrue);
      expect(g.mesurer(a: a(18), allerRetour: 0.3, reponses: 6), isFalse);
    });

    test('une liaison neuve garde l\'engorgement jusqu\'a ses preuves', () {
      final GardeEngorgement g = GardeEngorgement()
        ..mesurer(a: a(0), allerRetour: 9, reponses: 40)
        ..nouvelleLiaison();
      expect(g.engorge, isTrue);
      expect(g.mesurer(a: a(4), allerRetour: 0.2, reponses: 1), isTrue);
      expect(g.mesurer(a: a(14), allerRetour: 0.2, reponses: 4), isFalse);
      g
        ..mesurer(a: a(20), allerRetour: 9, reponses: 5)
        ..remettre();
      expect(g.engorge, isFalse);
    });

    test('une lecture vide ne change rien', () {
      final GardeEngorgement g = GardeEngorgement();
      expect(g.mesurer(a: a(0), allerRetour: null, reponses: null), isFalse);
      expect(g.mesurer(a: a(60), allerRetour: null, reponses: null), isFalse);
    });
  });

  group('retour prudent de l\'image', () {
    int mesuresAvantRetour(RepliAudio r) {
      int n = 0;
      while (r.videoSuspendue) {
        r.mesurer(QualiteLien.bonne);
        n++;
      }
      return n;
    }

    test('chaque rechute double l\'attente, jusqu\'au plafond', () {
      DateTime heure = depart;
      final RepliAudio r = RepliAudio(horloge: () => heure);
      final List<int> attentes = <int>[];
      for (int i = 0; i < 6; i++) {
        r.mesurer(QualiteLien.mediocre);
        attentes.add(mesuresAvantRetour(r));
        heure = heure.add(const Duration(seconds: 10));
      }
      expect(attentes, <int>[2, 4, 8, 16, 16, 16]);
    });

    test('une image qui a tenu deux minutes repart de l\'attente courte', () {
      DateTime heure = depart;
      final RepliAudio r = RepliAudio(horloge: () => heure);
      for (int i = 0; i < 3; i++) {
        r.mesurer(QualiteLien.mediocre);
        mesuresAvantRetour(r);
      }
      heure = heure.add(RepliAudio.stabiliteApresRetour);
      r.mesurer(QualiteLien.mediocre);
      expect(mesuresAvantRetour(r), RepliAudio.mesuresPourRevenir);
    });

    test('mediocre puis perdu dans la meme chute : une seule rechute', () {
      final RepliAudio r = RepliAudio(horloge: () => depart)
        ..mesurer(QualiteLien.mediocre)
        ..mesurer(QualiteLien.perdue);
      expect(mesuresAvantRetour(r), 2);
    });
  });
}
