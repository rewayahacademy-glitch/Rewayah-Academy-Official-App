// Les noms du « Chemin » dans la langue de l'application : une etape par son
// code, une sourate par son numero, jamais par le nom que le serveur donne.
// Les noms bruts sont ceux de la base de production, lus le 25/12/2026.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/noms_sourates.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_chemin.dart';

import '../../capture/outil_capture.dart';

/// Ce que `ma_progression` rend a un debutant. [renommee] : la direction a
/// change le francais des etapes.
Map<String, Object?> _reponse({
  bool renommee = false,
  int validees = 0,
}) {
  final List<String> noms = renommee
      ? const <String>['Un', 'Deux', 'Trois', 'Quatre']
      : const <String>[
          'Les lettres',
          'Lire avec les voyelles',
          'Lire dans le Coran',
          "Les sourates courtes, d'Al-Masad à Az-Zalzalah",
        ];
  return <String, Object?>{
    'etape': <String, Object?>{
      'code': 'BASES-1',
      'nom': noms.first,
      'ordre': 1,
    },
    'etapes_du_cycle': <Object?>[
      for (final (int i, String nom) in noms.indexed)
        <String, Object?>{
          'ordre': i + 1,
          'nom': nom,
          'statut': i == 0 ? 'en_cours' : 'a_venir',
        },
    ],
    'sourates': <String, Object?>{
      'sourates_validees': validees,
      'sourates_total': 3,
      'sourates': <Object?>[
        for (final (int i, (int, String, String) s) in <(int, String, String)>[
          (1, 'Al-Faatiha', 'سورة الفاتحة'),
          (109, 'Al-Kaafiroon', 'سورة الكافرون'),
          (106, 'Quraish', 'سورة قريش'),
        ].indexed)
          <String, Object?>{
            'numero': s.$1,
            'nom': s.$2,
            'nom_arabe': s.$3,
            'validee': i < validees,
          },
      ],
    },
  };
}

/// Tout ce que la carte « Le chemin » ecrit pour [reponse], dans [langue].
Future<String> _ecran(
  WidgetTester tester,
  AppLocale langue,
  Map<String, Object?> reponse,
) async {
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  fixerVueCapture(tester, const Size(390, 900), 1);
  await tester.pumpWidget(
    hoteCapture(
      const SingleChildScrollView(child: CarteChemin(eleveId: 'e1')),
      surcharges: <Override>[
        maProgressionProvider('e1')
            .overrideWith((Ref _) async => MaProgression.depuisJson(reponse)),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((Text x) => x.data ?? x.textSpan?.toPlainText() ?? '')
      .join('\n');
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final AppLocale langue in <AppLocale>[
    AppLocale.fr,
    AppLocale.en,
    AppLocale.ar,
  ]) {
    final String l = langue.languageCode;

    testWidgets('la carte d un debutant ne montre que des etapes de sa langue '
        '($l)', (WidgetTester tester) async {
      final String ecran = await _ecran(tester, langue, _reponse());
      final b = t.programmeBases;
      expect(ecran, contains(isolerSens(b.bases1.nom)));
      expect(ecran, contains(isolerSens(b.bases2.nom)));
      if (langue != AppLocale.fr) {
        expect(ecran, isNot(contains('Les lettres')));
        expect(ecran, isNot(contains('Lire avec les voyelles')));
      }
    });

    testWidgets('la prochaine sourate porte le nom de l application ($l)', (
      WidgetTester tester,
    ) async {
      final String ecran = await _ecran(
        tester,
        langue,
        _reponse(validees: 1),
      );
      expect(ecran, contains(nomDeSourate(109)));
      expect(ecran, isNot(contains('Al-Kaafiroon')));
      expect(ecran, isNot(contains('سورة الكافرون')));
    });

    test('une etape renommee en francais reste nommee par son code ($l)', () async {
      await LocaleSettings.setLocale(langue);
      final MaProgression p =
          MaProgression.depuisJson(_reponse(renommee: true))!;
      final b = t.programmeBases;
      expect(
        p.cycle.map((EtapeDuCycle e) => e.nomAffiche),
        langue == AppLocale.fr
            ? <String>['Un', 'Deux', 'Trois', 'Quatre']
            : <String>[b.bases1.nom, b.bases2.nom, b.bases3.nom, b.bases4.nom],
      );
      expect(p.suivi!.etapeNomAffiche, p.cycle.first.nomAffiche);
    });

    test('les sourates portent le nom de l application ($l)', () async {
      await LocaleSettings.setLocale(langue);
      final MaProgression p = MaProgression.depuisJson(_reponse())!;
      expect(
        p.chemin.map((SourateDuChemin s) => s.nomAffiche),
        <String>[nomDeSourate(1), nomDeSourate(109), nomDeSourate(106)],
      );
      for (final SourateDuChemin s in p.chemin) {
        expect(s.nomAffiche, isNot(s.nom));
      }
    });
  }

  test('sans code, le nom traduit par son texte ; hors des bases, le nom du '
      'serveur', () async {
    await LocaleSettings.setLocale(AppLocale.en);
    final Map<String, Object?> r = _reponse();
    (r['etape']! as Map<String, Object?>).remove('code');
    expect(
      MaProgression.depuisJson(r)!.cycle.first.nomAffiche,
      t.programmeBases.bases1.nom,
    );
    (r['etape']! as Map<String, Object?>)['code'] = 'LECTURE-1';
    (r['etapes_du_cycle']! as List<Object?>)[1] = <String, Object?>{
      'ordre': 2,
      'nom': 'Juz 1',
      'statut': 'a_venir',
    };
    expect(MaProgression.depuisJson(r)!.cycle[1].nomAffiche, 'Juz 1');
  });
}
