// Ce qu'un eleve tape dans « Aller a », et ce qu'il doit trouver, sur le texte
// livre avec l'application (6 236 versets), sans aucune requete en base.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';

import '../../support/livres_du_site.dart';
import 'recherches_essai.dart';

/// Une recherche : ce qui est tape, le premier resultat attendu, et ceux qui
/// doivent aussi s'y trouver. « s18 » : la sourate 18 ; « p50 » : la page 50 ;
/// « j5 » : le juz 5 ; « 2:255 » : un verset.
const List<(String, String, List<String>)> recherches =
    <(String, String, List<String>)>[
      // Des versets connus, tapes sans voyelles.
      ('قل هو الله أحد', '112:1', <String>[]),
      ('قل هو الله احد', '112:1', <String>[]),
      ('قُلْ هُوَ اللَّهُ أَحَدٌ', '112:1', <String>[]),
      ('الله الصمد', '112:2', <String>[]),
      ('الحمد لله رب العالمين', '1:2', <String>['39:75', '10:10']),
      ('مالك يوم الدين', '1:4', <String>[]),
      ('ملك يوم الدين', '1:4', <String>[]),
      ('إياك نعبد وإياك نستعين', '1:5', <String>[]),
      ('اهدنا الصراط المستقيم', '1:6', <String>[]),
      ('يا بني إسرائيل', '2:40', <String>['2:47', '2:122', '20:80']),
      ('سبحان الذي أسرى', '17:1', <String>[]),
      ('يا أيها الذين آمنوا', '2:104', <String>['2:153', '2:183', '66:8']),
      ('الله لا إله إلا هو الحي القيوم', '2:255', <String>['3:2']),
      ('ذلك الكتاب لا ريب فيه', '2:2', <String>[]),
      ('آمن الرسول', '2:285', <String>[]),
      ('إن مع العسر يسرا', '94:6', <String>['94:5']),
      ('فبأي آلاء ربكما تكذبان', '55:13', <String>['55:77']),
      ('اقرأ باسم ربك', '96:1', <String>[]),
      ('إنا أعطيناك الكوثر', '108:1', <String>[]),
      ('إذا جاء نصر الله والفتح', '110:1', <String>[]),
      ('والضحى', '93:1', <String>[]),
      ('والليل إذا يغشى', '92:1', <String>[]),
      ('إنا أنزلناه في ليلة القدر', '97:1', <String>[]),
      ('قل أعوذ برب الناس', '114:1', <String>[]),
      ('لإيلاف قريش', '106:1', <String>[]),
      ('كتب عليكم الصيام', '2:183', <String>[]),
      ('ويل للمطففين', '83:1', <String>[]),
      ('ربنا آتنا في الدنيا حسنة', '2:201', <String>[]),
      // Recite d'un trait, sur deux versets ; mots dans le desordre.
      ('قل هو الله أحد الله الصمد', '112:1', <String>[]),
      ('الكوثر أعطيناك', '108:1', <String>[]),
      // Des mots que le mushaf ecrit autrement.
      ('الكتاب', '2:2', <String>['2:44', '19:16']),
      ('الصلاة', '2:3', <String>['2:43', '2:238', '29:45']),
      ('الزكاة', '2:43', <String>['2:110']),
      ('السماوات', '2:33', <String>['2:255', '24:35']),
      ('العالمين', '1:2', <String>['2:47', '21:107']),
      ('الحياة الدنيا', '2:85', <String>['2:86']),
      ('موسى', '2:51', <String>['2:53', '20:9']),
      ('داود', '2:251', <String>['38:17']),
      ('إسرائيل', '2:40', <String>['2:47']),
      ('الليل', 's92', <String>['73:2', '92:1']),
      ('التوراة', '3:3', <String>['62:5']),
      ('القرآن', '2:185', <String>['4:82', '7:204']),
      ('يا موسى', '2:55', <String>['20:17']),
      // Trois sourates le disent : dans l'ordre du mushaf.
      ('alam tara kayfa', '14:24', <String>['89:6', '105:1']),
      ('ayat al koursi', '2:255', <String>[]),
      // Des noms de sourates.
      ('الكهف', 's18', <String>['18:9']),
      ('سورة الكهف', 's18', <String>[]),
      ('إبراهيم', 's14', <String>['2:124', '2:127', '3:67']),
      ('يس', 's36', <String>['36:1']),
      ('الرحمن', 's55', <String>['1:3', '55:1']),
      ('Al-Kahf', 's18', <String>[]),
      ('kahf', 's18', <String>[]),
      ('fatiha', 's1', <String>[]),
      ('Baqarah', 's2', <String>[]),
      ('yassine', 's36', <String>[]),
      ('Youssouf', 's12', <String>[]),
      ('al moulk', 's67', <String>[]),
      ('ar rahman', 's55', <String>[]),
      ('Sourate Maryam', 's19', <String>[]),
      // Des endroits.
      ('2:255', '2:255', <String>[]),
      ('٢:٢٥٥', '2:255', <String>[]),
      ('Al-Baqara 255', '2:255', <String>[]),
      ('البقرة 255', '2:255', <String>[]),
      ('baqara verset 255', '2:255', <String>[]),
      ('sourate al baqara verset 255', '2:255', <String>[]),
      ('سورة البقرة آية 255', '2:255', <String>[]),
      ('سورة البقرة الآية ٢٥٥', '2:255', <String>[]),
      ('baqara 2:255', '2:255', <String>[]),
      ('verset 2:255', '2:255', <String>[]),
      ('al fat7', 's48', <String>[]),
      ('آية الكرسي', '2:255', <String>[]),
      ('page 50', 'p50', <String>[]),
      ('صفحة ٥٠', 'p50', <String>[]),
      ('juz 5', 'j5', <String>[]),
      ('جزء 30', 'j30', <String>[]),
      ('sourate 18', 's18', <String>[]),
      ('juz amma', 'j30', <String>[]),
      ("juz' 'amma", 'j30', <String>[]),
      ('جزء عم', 'j30', <String>[]),
      ('juz tabarak', 'j29', <String>[]),
      // Des mots courts, en lettres latines : le mot entier.
      ('allah', '1:1', <String>['2:255', '112:1', '112:2']),
      ('moussa', '2:51', <String>['20:9', '28:7']),
      ('musa', '2:51', <String>['20:9']),
      ('sabr', '2:45', <String>['2:153', '103:3']),
      ('issa', '2:87', <String>['3:45', '19:34']),
      ('nouh', 's71', <String>['71:1']),
      ('adam', '2:31', <String>['2:35', '20:115']),
      ('18', 's18', <String>['p18']),
    ];

String _ecrire(ResultatRechercheCoran r) => switch (r.type) {
  TypeResultatRecherche.sourate => 's${r.sourate}',
  TypeResultatRecherche.page => 'p${r.page}',
  TypeResultatRecherche.juz => 'j${r.juz}',
  TypeResultatRecherche.reference ||
  TypeResultatRecherche.texte => '${r.sourate}:${r.ayah}',
};

void main() {
  servirLeTexteDuCoran();
  final CorpusDepuisServiceCoran corpus = CorpusDepuisServiceCoran(
    ServiceCoranLivres(
      corpus: CorpusTanzil(
        chargeur: ChargeurLivres(depot: DepotLivresMemoire()),
      ),
      client: () => throw StateError('aucune requete en base'),
    ),
  );
  Future<List<String>> chercher(String requete) async => <String>[
    for (final ResultatRechercheCoran r in await corpus.rechercher(requete))
      _ecrire(r),
  ];

  for (final (String tape, String premier, List<String> aussi) in recherches) {
    test('« $tape » mene a $premier', () async {
      final List<String> trouves = await chercher(tape);
      expect(trouves, isNotEmpty);
      expect(trouves.first, premier);
      expect(trouves, containsAll(aussi));
      expect(trouves.toSet(), hasLength(trouves.length));
    });
  }

  for (final MapEntry<String, int> e in nomsTapes.entries) {
    test('nom : « ${e.key} » mene a la sourate ${e.value}', () async {
      expect((await chercher(e.key)).firstOrNull, 's${e.value}');
    });
  }

  for (final MapEntry<String, String> e in phrasesTapees.entries) {
    test('phrase : « ${e.key} » mene a ${e.value}', () async {
      final List<String> versets = <String>[
        for (final String r in await chercher(e.key))
          if (!r.startsWith('s')) r,
      ];
      expect(versets.firstOrNull, e.value);
    });
  }

  test(
    'la basmala d ouverture n est pas un resultat de chaque sourate',
    () async {
      expect(await chercher('بسم الله الرحمن الرحيم'), <String>[
        '1:1',
        '27:30',
      ]);
    },
  );

  test('un mot absent du Coran ne rend rien', () async {
    expect(await chercher('تلفزيون'), isEmpty);
    expect(await chercher('zzzz'), isEmpty);
    expect(await chercher('2:300'), isEmpty);
    expect(await chercher('page 700'), isEmpty);
  });

  group('jamais un verset donne pour ce qu il n est pas', () {
    Future<({List<String> exacts, List<String> proches})> versets(
      String requete,
    ) async {
      final List<ResultatRechercheCoran> r = <ResultatRechercheCoran>[
        for (final ResultatRechercheCoran x in await corpus.rechercher(requete))
          if (x.type == TypeResultatRecherche.texte) x,
      ];
      return (
        exacts: <String>[
          for (final ResultatRechercheCoran x in r)
            if (!x.approchant) _ecrire(x),
        ],
        proches: <String>[
          for (final ResultatRechercheCoran x in r)
            if (x.approchant) _ecrire(x),
        ],
      );
    }

    for (final String mot in <String>[
      'telephone', 'voiture', 'soleil', 'maison', 'مدرسة', 'سلمان', //
    ]) {
      test('« $mot » n est dans aucun verset', () async {
        expect((await versets(mot)).exacts, isEmpty);
      });
    }

    test('« سلمان » : « أسلمنا » (49:14) est dit proche', () async {
      expect((await versets('سلمان')).proches, <String>['49:14']);
    });

    test('« mohamed » : 33:40 d abord, 4:108 jamais exact', () async {
      final ({List<String> exacts, List<String> proches}) r = await versets(
        'mohamed',
      );
      expect(r.exacts, isNot(contains('4:108')));
      expect(<String>[...r.exacts, ...r.proches].first, '33:40');
    });

    test('« ahmad » : 61:6 seul', () async {
      final ({List<String> exacts, List<String> proches}) r = await versets(
        'ahmad',
      );
      expect(r.exacts, <String>['61:6']);
      expect(r.proches, isEmpty);
    });

    // Ce qui est vraiment dans le texte reste trouve, et dit trouve.
    for (final (String mot, String verset) in <(String, String)>[
      ('kitab', '2:2'),
      ('moumin', '2:221'),
      ('jannah', '2:35'),
      ('allah', '2:7'),
      ('ibrahim', '2:124'),
      ('fath', '48:1'),
      ('الكتاب', '2:2'),
      ('السموات', '2:33'),
      ('الرحمان', '1:3'),
      ('هاذا', '2:25'),
      ('qoul houwa allah', '112:1'),
      ('bismillah', '1:1'),
    ]) {
      test('« $mot » est dans $verset', () async {
        final ({List<String> exacts, List<String> proches}) r = await versets(
          mot,
        );
        expect(r.exacts, contains(verset));
        expect(r.proches, isNot(contains(verset)));
      });
    }
  });

  test('un lieu qui n existe pas n est pas un mot a chercher', () async {
    expect(await chercher('juz 40'), isEmpty);
  });

  test('une recherche approchante rend la main a l ecran', () async {
    await corpus.rechercher('allah');
    int tours = 0;
    final Timer horloge = Timer.periodic(Duration.zero, (_) => tours++);
    await corpus.rechercher('مدرسة');
    horloge.cancel();
    expect(tours, greaterThan(5));
  });

  test('« sourate 200 » : hors du Coran, « sourate 18 » non', () {
    for (final String hors in <String>[
      'sourate 200',
      'surah 115',
      'سورة ٢٠٠',
    ]) {
      expect(CorpusDepuisServiceCoran.sourateHorsBornes(hors), isTrue);
    }
    for (final String dans in <String>['sourate 18', '200', 'page 200']) {
      expect(CorpusDepuisServiceCoran.sourateHorsBornes(dans), isFalse);
    }
  });

  test('un mot tres court ne rend que des mots entiers', () async {
    expect((await chercher('من')).length, lessThan(3000));
    expect((await chercher('ق')).take(2), <String>['s50', '50:1']);
  });

  test('le verset trouve est rendu a la lettre', () async {
    final ResultatRechercheCoran r = (await corpus.rechercher('الله الصمد'))
        .first;
    final PageCorpus page = (await corpus.page(r.page))!;
    expect(
      r.texte,
      page.versets
          .singleWhere((VersetCorpus v) => v.sourate == 112 && v.numero == 2)
          .texte,
    );
  });
}
