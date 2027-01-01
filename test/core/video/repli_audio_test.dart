import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/repli_audio.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

List<NiveauRepli> _suite(List<QualiteLien> mesures) {
  final RepliAudio repli = RepliAudio();
  return <NiveauRepli>[for (final QualiteLien q in mesures) repli.mesurer(q)];
}

/// Lot salle 3 : repli audio seul avec hysteresis, jamais de clignotement.
void main() {
  test('mauvais, bon, mauvais : la video ne revient pas entre les deux', () {
    expect(
      _suite(<QualiteLien>[
        QualiteLien.mediocre,
        QualiteLien.bonne,
        QualiteLien.mediocre,
      ]),
      <NiveauRepli>[
        NiveauRepli.videoBasse,
        NiveauRepli.videoBasse,
        NiveauRepli.videoBasse,
      ],
    );
  });

  test('retour seulement apres deux bonnes mesures consecutives', () {
    expect(
      _suite(<QualiteLien>[
        QualiteLien.mediocre,
        QualiteLien.bonne,
        QualiteLien.excellente,
      ]),
      <NiveauRepli>[
        NiveauRepli.videoBasse,
        NiveauRepli.videoBasse,
        NiveauRepli.aucun,
      ],
    );
  });

  test('perdu : audio seul, qui ne remonte pas sur une mesure mediocre', () {
    expect(
      _suite(<QualiteLien>[
        QualiteLien.perdue,
        QualiteLien.mediocre,
        QualiteLien.bonne,
        QualiteLien.bonne,
      ]),
      <NiveauRepli>[
        NiveauRepli.audioSeul,
        NiveauRepli.audioSeul,
        NiveauRepli.audioSeul,
        NiveauRepli.aucun,
      ],
    );
  });

  test('une mesure inconnue ne change rien, ni n interrompt le compte', () {
    final RepliAudio repli = RepliAudio();
    expect(repli.mesurer(QualiteLien.inconnue), NiveauRepli.aucun);
    repli
      ..mesurer(QualiteLien.mediocre)
      ..mesurer(QualiteLien.bonne);
    expect(repli.mesurer(QualiteLien.inconnue), NiveauRepli.videoBasse);
    expect(repli.mesurer(QualiteLien.bonne), NiveauRepli.aucun);
    expect(repli.videoSuspendue, isFalse);
  });

  // Defaut R-3 du constat de la salle : LiveKit ne publie la qualite qu'a ses
  // changements ; sans battement, l'image ne revenait jamais.
  group('battement', () {
    test('mediocre puis bon et stable : un battement ramene la video', () {
      final RepliAudio repli = RepliAudio()
        ..mesurer(QualiteLien.mediocre)
        ..mesurer(QualiteLien.bonne);
      expect(repli.niveau, NiveauRepli.videoBasse);
      expect(repli.battre(), NiveauRepli.aucun);
    });

    test('le lien reste mediocre : les battements ne ramenent rien', () {
      final RepliAudio repli = RepliAudio()..mesurer(QualiteLien.mediocre);
      expect(repli.battre(), NiveauRepli.videoBasse);
      expect(repli.battre(), NiveauRepli.videoBasse);
      expect(repli.battre(), NiveauRepli.videoBasse);
    });

    test('lien perdu puis bon : deux mesures, dont un battement', () {
      final RepliAudio repli = RepliAudio()
        ..mesurer(QualiteLien.perdue)
        ..mesurer(QualiteLien.excellente);
      expect(repli.niveau, NiveauRepli.audioSeul);
      expect(repli.battre(), NiveauRepli.aucun);
    });

    test('sans mesure, ou apres une mesure inconnue, rien ne change', () {
      final RepliAudio repli = RepliAudio();
      expect(repli.battre(), NiveauRepli.aucun);
      repli
        ..mesurer(QualiteLien.mediocre)
        ..mesurer(QualiteLien.inconnue);
      expect(repli.derniereMesure, QualiteLien.mediocre);
      expect(repli.battre(), NiveauRepli.videoBasse);
    });

    test('remettre efface la derniere mesure', () {
      final RepliAudio repli = RepliAudio()
        ..mesurer(QualiteLien.mediocre)
        ..remettre();
      expect(repli.derniereMesure, isNull);
      expect(repli.battre(), NiveauRepli.aucun);
    });
  });

  group('aller-retour trop long (lien en TCP, 01/01/2027)', () {
    RepliAudio lent() {
      final RepliAudio repli = RepliAudio()..mesurer(QualiteLien.excellente);
      for (final double s in <double>[5.1, 12.5]) {
        expect(repli.mesurerAllerRetour(s), NiveauRepli.aucun);
      }
      expect(repli.mesurerAllerRetour(12.9), NiveauRepli.videoBasse);
      return repli;
    }

    test('l image se coupe, et « excellente » ne la rend pas', () {
      final RepliAudio repli = lent();
      for (int i = 0; i < 5; i++) {
        expect(repli.mesurer(QualiteLien.excellente), NiveauRepli.videoBasse);
      }
    });

    test('une minute de calme la rend, le meme rapport relu ne compte pas', () {
      final RepliAudio repli = lent();
      for (int i = 0; i < RepliAudio.battementsApresLenteur - 1; i++) {
        repli.mesurerAllerRetour(12.9);
        expect(repli.battre(), NiveauRepli.videoBasse);
      }
      repli.battre();
      expect(repli.battre(), NiveauRepli.aucun);
    });

    test('sans aucune qualite connue, l image revient aussi', () {
      final RepliAudio repli = RepliAudio();
      <double>[3, 4, 5].forEach(repli.mesurerAllerRetour);
      expect(repli.videoSuspendue, isTrue);
      for (int i = 0; i < RepliAudio.battementsApresLenteur; i++) {
        repli.battre();
      }
      expect(repli.videoSuspendue, isFalse);
    });

    test('un pic isole ne coupe rien', () {
      final RepliAudio repli = RepliAudio();
      <double>[3, 4, 0.3, 5, 6].forEach(repli.mesurerAllerRetour);
      expect(repli.videoSuspendue, isFalse);
    });
  });
}
