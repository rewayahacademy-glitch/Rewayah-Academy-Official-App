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
      ('sourate al fat7', 's48', <String>[]),
      ('surah fat7', 's48', <String>[]),
      ('sourate iqra', 's96', <String>[]),
      ('baqara 2 255', '2:255', <String>[]),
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

/// Des mots francais qu'aucun verset ne porte, meme a l'oreille.
final List<String> _francais =
    'table chaise voiture soleil lune jardin fleur arbre livre stylo '
            'ecole classe professeur eleve musique cinema telephone '
            'ordinateur internet cuisine salade tomate fromage poulet riz '
            'pain beurre sucre chocolat orange pomme cerise minute seconde '
            'heure semaine lundi mercredi jeudi vendredi samedi dimanche '
            'janvier fevrier mars avril juillet septembre octobre madame '
            'monsieur malade medecin hopital docteur argent banque travail '
            'bureau avion bateau train route montagne plage foret riviere '
            'animal cheval chien chat lapin souris oiseau poisson couleur '
            'rouge verte jaune blanche noire bonjour merci salut famille '
            'garcon enfant parent voisin copain sortir manger dormir courir '
            'marcher parler chanter danser regarder ecouter lunettes chemise '
            'pantalon chaussure manteau chapeau valise ticket magasin marche '
            'camion moteur machine batterie lampe fenetre porte balcon tapis '
            'canape cuillere assiette bouteille limonade nation histoire '
            'geographie nature maison'
        .split(' ');

/// De petites phrases francaises, tapees en deux ou trois mots : aucune n'est
/// dans un verset.
const List<String> _phrases = <String>[
  'ma fille', 'la fille', 'il y a', 'tu as', 'ma maison', 'la table', //
  'le livre', 'mon ami', 'ma mere', 'mon pere', 'bonne nuit', 'bon matin', //
  'je suis', 'tu es', 'il est', 'nous sommes', 'vous avez', 'la classe', //
  'le cours', 'un enfant', 'une lettre', 'la lune', 'le soleil', 'a demain', //
  'a la maison', 'merci beaucoup', 's il te plait', 'je veux', 'il faut', //
  'la porte', 'le chat', 'mon frere', 'ma soeur', 'la minute', 'une heure', //
  'de la salade', 'la tomate', 'le mari', 'la reine', 'du lait', 'de l eau', //
  'mon coeur', 'tout le monde', 'dans la rue', 'au revoir', 'ce matin', //
  'la semaine', 'la banane', 'mon fils', 'sa fille', 'sa main', 'ta main', //
  'il a', 'elle a', 'on a', 'qui est la', 'la vie', 'le jour', 'la nuit', //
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

    for (final String mot in <String>['مدرسة', 'سلمان', 'نستعين هادنا']) {
      test('« $mot » n est dans aucun verset', () async {
        expect((await versets(mot)).exacts, isEmpty);
      });
    }

    test('des mots francais courants : 0 verset trouve', () async {
      final Map<String, List<String>> faux = <String, List<String>>{
        for (final String mot in _francais)
          if ((await versets(mot)).exacts case final List<String> e
              when e.isNotEmpty)
            mot: e,
      };
      expect(_francais.length, greaterThan(100));
      expect(faux, isEmpty);
    });

    test('de petites phrases francaises : 0 verset trouve', () async {
      final Map<String, List<String>> faux = <String, List<String>>{
        for (final String phrase in _phrases)
          if ((await versets(phrase)).exacts case final List<String> e
              when e.isNotEmpty)
            phrase: e,
      };
      expect(faux, isEmpty);
    });

    test('« in kana » : seulement كان en entier', () async {
      final List<ResultatRechercheCoran> r = <ResultatRechercheCoran>[
        for (final ResultatRechercheCoran x in await corpus.rechercher(
          'in kana',
        ))
          if (x.texte != null && !x.approchant) x,
      ];
      expect(r, isNotEmpty);
      for (final ResultatRechercheCoran x in r) {
        expect(
          x.texte!.split(' '),
          contains(matches('^[وف]?\u064E?كَان\u064E\$')),
        );
      }
    });

    for (final (String phrase, String lieu) in <(String, String)>[
      ('la ilaha illa allah', '37:35'),
      ('alhamdulillah', '1:2'),
      ('ash shamsi', '91:1'),
      ('ya sin', '36:1'),
      ('rabb al alamin', '1:2'),
      ('rabbil alamin arrahman', '1:2'),
      ('fi al ard', '2:11'),
      ('bismi llah', '1:1'),
    ]) {
      test('« $phrase » est dans $lieu', () async {
        expect((await versets(phrase)).exacts, contains(lieu));
      });
    }

    // Des lettres au milieu d'un autre mot ne font pas ce mot.
    for (final (String mot, String trouve, List<String> proches)
        in <(String, String, List<String>)>[
          ('نور', '24:35', <String>['11:40', '23:27']),
          ('ملك', '67:1', <String>['9:105']),
          ('الله', '1:1', <String>['77:31']),
          ('رحمن', '1:3', <String>['2:286', '7:155']),
          ('كتب', '2:183', <String>['43:80']),
          ('كيل', '12:65', <String>['3:173']),
          ('رحم', '11:43', <String>['55:1']),
          ('موسى', '2:55', <String>[]),
          ('يكتبون', '2:79', <String>[]),
          ('إله', '2:163', <String>['4:135', '38:26', '102:1']),
          ('لكن', '2:12', <String>['2:64', '37:57']),
        ]) {
      test('« $mot » : trouve en $trouve, proche en $proches', () async {
        final ({List<String> exacts, List<String> proches}) r = await versets(
          mot,
        );
        expect(r.exacts, contains(trouve));
        expect(r.proches, containsAll(proches));
        expect(r.exacts.toSet().intersection(r.proches.toSet()), isEmpty);
      });
    }

    test('« كتب » : seul, avec « و », avec un pronom', () async {
      // كَتَبَ, كُتِبَ, وَكَتَبْنَا.
      expect(
        (await versets('كتب')).exacts,
        containsAll(<String>['6:12', '2:183', '5:45']),
      );
    });

    // Quatrieme relecture (24/12/2026), cas par cas.
    Future<void> juger(
      String mot, {
      List<String> trouves = const <String>[],
      List<String> jamais = const <String>[],
    }) async {
      final ({List<String> exacts, List<String> proches}) r = await versets(
        mot,
      );
      expect(r.exacts, containsAll(trouves));
      expect(r.exacts.toSet().intersection(jamais.toSet()), isEmpty);
    }

    test('a. « wa la » : chaque verset trouve porte وَلَا', () async {
      final List<ResultatRechercheCoran> r = <ResultatRechercheCoran>[
        for (final ResultatRechercheCoran x in await corpus.rechercher('wa la'))
          if (x.texte != null && !x.approchant) x,
      ];
      expect(r.length, greaterThan(400));
      for (final ResultatRechercheCoran x in r) {
        expect(x.texte, matches('و\u064Eل\u064Eا'), reason: _ecrire(x));
      }
      await juger('wa la', jamais: <String>['2:103', '2:145', '3:157']);
    });
    test('b. « ma balle » n est pas 68:17', () async {
      await juger(
        'ma balle',
        trouves: <String>['12:50', '20:51'],
        jamais: <String>['68:17'],
      );
    });
    test('c. « كيل » n est pas لِكَيْلَا', () async {
      await juger(
        'كيل',
        trouves: <String>['12:65'],
        jamais: <String>['3:153', '22:5', '33:50', '57:23'],
      );
      // Le duel d'un verbe reste trouve.
      await juger('قال', trouves: <String>['7:23']);
    });
    test('d. « كان » n est pas كَأَن ; « كأن » l est', () async {
      const List<String> comme = <String>[
        '10:24', '11:68', '11:95', '31:7', '45:8', '37:49', '55:58', //
      ];
      await juger('كان', jamais: <String>['4:73', ...comme]);
      await juger('كأن', trouves: comme, jamais: <String>['2:75']);
    });
    test('e. « الله » : le serment et l interrogation', () async {
      await juger(
        'الله',
        trouves: <String>[
          '12:73', '12:85', '12:95', '16:56', '16:63', '21:57', '26:97', //
          '37:56', '9:65', '27:59',
        ],
      );
    });
    test('f. « كان » : كَانَا, كَانَتَا, أَكَانَ', () async {
      await juger(
        'كان',
        trouves: <String>['2:36', '5:75', '21:30', '66:10', '10:2'],
      );
      await juger('رحمن', jamais: <String>['23:75', '67:28']);
    });
    test('g. « الله » : لِلَّهِ', () async {
      await juger(
        'الله',
        trouves: <String>['1:2', '2:22', '2:112', '2:142', '2:156'],
        jamais: <String>['77:31', '111:3'],
      );
    });
    test('h. « الرحمن » : لِلرَّحْمَٰنِ', () async {
      await juger(
        'الرحمن',
        trouves: <String>[
          '19:26', '19:44', '19:91', '19:92', '20:108', '25:26', '43:17', //
          '43:81',
        ],
      );
    });

    test('« café » : le « é » est un son', () async {
      expect((await versets('café')).exacts, isEmpty);
    });

    // Cinq mots francais s'entendent vraiment dans le Coran : ce qui est trouve
    // est ce mot arabe, et lui seul.
    for (final (String mot, List<String> lieux) in <(String, List<String>)>[
      ('fille', <String>['21:73', '105:1']), // فِعْلَ, ٱلْفِيلِ
      ('juin', <String>['88:7', '106:4']), // جُوعٍ
      ('mardi', <String>['19:55', '89:28']), // مَرْضِيًّا
      ('banane', <String>['8:12', '75:4']), // بَنَان
      ('cafe', <String>['5:11', '48:20', '48:24', '50:1']), // كَفَّ, ق
    ]) {
      test('« $mot » s entend dans $lieux', () async {
        expect((await versets(mot)).exacts, lieux);
      });
    }

    test(
      'un « 3 » tape exige un ع : « inna a3tayna » n est que 108:1',
      () async {
        final ({List<String> exacts, List<String> proches}) r = await versets(
          'inna a3tayna',
        );
        expect(r.exacts, <String>['108:1']);
        expect(r.proches, isNot(contains('108:1')));
        expect((await versets('a3tayna')).exacts, <String>['108:1']);
        // Sans le « 3 », il reste permis : « ilm », « issa ».
        expect((await versets('ilm')).exacts, (await versets('3ilm')).exacts);
        expect((await versets('issa')).exacts, contains('2:87'));
      },
    );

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
      ('alhamdoulillah', '1:2'),
      ('inchallah', '2:70'),
      ('jibril', '2:97'),
      ('dounia', '2:85'),
      ('aya', '2:106'),
      ('نستعين اهدنا', '1:5'),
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
