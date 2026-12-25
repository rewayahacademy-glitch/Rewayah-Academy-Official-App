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
Map<String, Object?> _reponse({bool renommee = false, int validees = 0}) {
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

List<Object?> _cycle(List<String> noms, {required int enCours}) => <Object?>[
  for (final (int i, String nom) in noms.indexed)
    <String, Object?>{
      'ordre': i + 1,
      'nom': nom,
      'statut': i < enCours
          ? 'franchie'
          : i == enCours
          ? 'en_cours'
          : 'a_venir',
    },
];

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
      final String ecran = await _ecran(tester, langue, _reponse(validees: 1));
      expect(ecran, contains(nomDeSourate(109)));
      expect(ecran, isNot(contains('Al-Kaafiroon')));
      expect(ecran, isNot(contains('سورة الكافرون')));
    });

    test(
      'l etape en cours, renommee en francais, reste nommee par son code ($l)',
      () async {
        await LocaleSettings.setLocale(langue);
        final MaProgression p = MaProgression.depuisJson(
          _reponse(renommee: true),
        )!;
        final b = t.programmeBases;
        expect(
          p.cycle.map((EtapeDuCycle e) => e.nomAffiche),
          // Le serveur ne donne que le code de l'etape en cours : les autres
          // gardent le francais de la direction, jamais un nom suppose.
          <String>[
            if (langue == AppLocale.fr) 'Un' else b.bases1.nom,
            'Deux',
            'Trois',
            'Quatre',
          ],
        );
        expect(p.suivi!.etapeNomAffiche, p.cycle.first.nomAffiche);
      },
    );

    test('les sourates portent le nom de l application ($l)', () async {
      await LocaleSettings.setLocale(langue);
      final MaProgression p = MaProgression.depuisJson(_reponse())!;
      expect(p.chemin.map((SourateDuChemin s) => s.nomAffiche), <String>[
        nomDeSourate(1),
        nomDeSourate(109),
        nomDeSourate(106),
      ]);
      for (final SourateDuChemin s in p.chemin) {
        expect(s.nomAffiche, isNot(s.nom));
      }
    });
  }

  for (final AppLocale langue in <AppLocale>[AppLocale.en, AppLocale.ar]) {
    final String l = langue.languageCode;

    test('etapes 2 et 3 echangees : chacune garde son nom ($l)', () async {
      await LocaleSettings.setLocale(langue);
      final Map<String, Object?> r = _reponse();
      r['etape'] = <String, Object?>{
        'code': 'BASES-3',
        'nom': 'Lire dans le Coran',
        'ordre': 2,
      };
      r['etapes_du_cycle'] = _cycle(<String>[
        'Les lettres',
        'Lire dans le Coran',
        'Lire avec les voyelles',
      ], enCours: 1);
      final MaProgression p = MaProgression.depuisJson(r)!;
      final b = t.programmeBases;
      expect(p.cycle.map((EtapeDuCycle e) => e.nomAffiche), <String>[
        b.bases1.nom,
        b.bases3.nom,
        b.bases2.nom,
      ]);
      // La carte et l'accueil disent la meme etape.
      expect(p.suivi!.etapeNomAffiche, p.cycle[1].nomAffiche);
    });

    test('une etape inseree ne prend le nom d aucune autre ($l)', () async {
      await LocaleSettings.setLocale(langue);
      for (final int enCours in <int>[0, 2]) {
        final Map<String, Object?> r = _reponse();
        r['etape'] = <String, Object?>{
          'code': enCours == 0 ? 'BASES-1' : 'BASES-2',
          'nom': enCours == 0 ? 'Les lettres' : 'Lire avec les voyelles',
          'ordre': enCours + 1,
        };
        r['etapes_du_cycle'] = _cycle(<String>[
          'Les lettres',
          'Écrire les lettres',
          'Lire avec les voyelles',
        ], enCours: enCours);
        final b = t.programmeBases;
        expect(
          MaProgression.depuisJson(r)!.cycle
              .map((EtapeDuCycle e) => e.nomAffiche),
          <String>[b.bases1.nom, 'Écrire les lettres', b.bases2.nom],
        );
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
