// LIVRES-1 : les polices des livres. Declarees par le manifeste (section
// `fonts` de pubspec.yaml) : rien n'est charge une seconde fois. Absentes du
// manifeste (deplacees dans `assets`) : chargees par le moteur, une fois, et
// le texte se dessine bien dans la police chargee.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/catalogue_livres.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';

/// Un paquet d'assets : le manifeste donne, les fichiers lus sur le disque.
class _Paquet extends CachingAssetBundle {
  _Paquet(this.familles);

  final List<String> familles;
  final List<String> lus = <String>[];

  @override
  Future<ByteData> load(String key) async {
    lus.add(key);
    if (key == 'FontManifest.json') {
      return ByteData.sublistView(
        utf8.encode(
          jsonEncode(<Object?>[
            for (final String f in familles) <String, Object?>{'family': f},
          ]),
        ),
      );
    }
    return ByteData.sublistView(File(key).readAsBytesSync());
  }
}

double _largeur(String famille, String texte) {
  final TextPainter peintre = TextPainter(
    text: TextSpan(
      text: texte,
      style: TextStyle(fontFamily: famille, fontSize: 40),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  final double l = peintre.width;
  peintre.dispose();
  return l;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(oublierPolicesLivres);
  tearDown(oublierPolicesLivres);

  ChargeurLivres chargeur(_Paquet paquet) => ChargeurLivres(
    depot: DepotLivresMemoire(),
    lireAsset: (String chemin) async {
      final ByteData d = await paquet.load(chemin);
      return d.buffer.asUint8List();
    },
    fichiersAppLocaux: false,
  );

  test(
    'declarees par le manifeste : rien n est charge une seconde fois',
    () async {
      final _Paquet paquet = _Paquet(<String>[
        'UthmanicHafs',
        'UthmanTahaNaskh',
      ]);
      final List<String> enregistrees = <String>[];
      final PolicesLivres polices = PolicesLivres(
        chargeur: chargeur(paquet),
        paquet: paquet,
        enregistrer: (String f, Uint8List _) async => enregistrees.add(f),
      );
      expect(await polices.preparer(policesCoran), isTrue);
      expect(await polices.preparer(policesCoran), isTrue);
      expect(paquet.lus, <String>['FontManifest.json']);
      expect(enregistrees, isEmpty);
    },
  );

  test(
    'absentes du manifeste : chargees et enregistrees une seule fois',
    () async {
      final _Paquet paquet = _Paquet(<String>['PlusJakartaSans']);
      final List<String> enregistrees = <String>[];
      final PolicesLivres polices = PolicesLivres(
        chargeur: chargeur(paquet),
        paquet: paquet,
        enregistrer: (String f, Uint8List _) async => enregistrees.add(f),
      );
      expect(await polices.preparer(policesCoran), isTrue);
      expect(await polices.preparer(policesCoran), isTrue);
      expect(enregistrees, <String>['UthmanicHafs', 'UthmanTahaNaskh']);
      expect(
        paquet.lus.where((String c) => c.startsWith('assets/fonts/')),
        hasLength(2),
      );
    },
  );

  test('echec : faux, et une nouvelle demande retente', () async {
    final _Paquet paquet = _Paquet(<String>[]);
    bool coupe = true;
    final PolicesLivres polices = PolicesLivres(
      chargeur: ChargeurLivres(
        depot: DepotLivresMemoire(),
        lireAsset: (String chemin) async {
          if (coupe) throw const SocketException('hors ligne');
          return File(chemin).readAsBytes();
        },
        fichiersAppLocaux: false,
      ),
      paquet: paquet,
      enregistrer: (String _, Uint8List _) async {},
    );
    expect(await polices.preparer(policesCoran), isFalse);
    coupe = false;
    expect(await polices.preparer(policesCoran), isTrue);
  });

  // Revue de rework (04/12, point 3) : une police muette (FontLoader qui ne
  // rend jamais) ne bloque pas « Reessayer ».
  group('une police qui ne vient pas', () {
    PolicesLivres muette(List<int> tentatives, Completer<void> jamais) =>
        PolicesLivres(
          chargeur: ChargeurLivres(
            depot: DepotLivresMemoire(),
            lireAsset: (String _) async => Uint8List(4),
            fichiersAppLocaux: false,
          ),
          paquet: _Paquet(<String>[]),
          enregistrer: (String _, Uint8List _) {
            tentatives.add(1);
            return jamais.future;
          },
        );

    testWidgets('relancer : la demande suivante est une nouvelle tentative', (
      WidgetTester tester,
    ) async {
      final List<int> tentatives = <int>[];
      final Completer<void> jamais = Completer<void>();
      final PolicesLivres polices = muette(tentatives, jamais);
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 1));
      final int premieres = tentatives.length;
      expect(premieres, greaterThan(0));
      // Sans relancer, la demande se raccroche a la preparation bloquee.
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 1));
      expect(tentatives.length, premieres);
      // « Reessayer » : une nouvelle tentative part.
      PolicesLivres.relancer();
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 1));
      expect(tentatives.length, 2 * premieres);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a 20 s sans nouvelle, la preparation echoue et la suivante '
        'retente', (WidgetTester tester) async {
      final List<int> tentatives = <int>[];
      final PolicesLivres polices = muette(tentatives, Completer<void>());
      bool? resultat;
      unawaited(polices.preparer(policesCoran).then((bool b) => resultat = b));
      await tester.pump(const Duration(seconds: 19));
      expect(resultat, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(resultat, isFalse);
      final int avant = tentatives.length;
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 1));
      expect(tentatives.length, greaterThan(avant));
      await tester.pump(const Duration(seconds: 30));
    });
  });

  test('les styles du Coran les demandent une fois, en arriere-plan', () async {
    expect(policesCoranPretes(), isFalse);
    demanderPolicesLivres();
    for (int i = 0; i < 200 && !policesCoranPretes(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(policesCoranPretes(), isTrue);
    int lectures = 0;
    final PolicesLivres polices = PolicesLivres(
      chargeur: ChargeurLivres(
        depot: DepotLivresMemoire(),
        lireAsset: (String _) async {
          lectures++;
          throw StateError('aucune lecture attendue');
        },
        fichiersAppLocaux: false,
      ),
    );
    demanderPolicesLivres();
    expect(await polices.preparer(policesCoran), isTrue);
    expect(lectures, 0, reason: 'deja pretes : rien n est relu');
  });

  test('la police chargee par le moteur dessine vraiment le texte', () async {
    // Un nom propre au test, que rien d'autre ne charge : le meme fichier que
    // UthmanicHafs prouve le chemin du moteur (section `assets`).
    const RessourceLivre essai = RessourceLivre(
      id: 'police/essai',
      nature: NatureRessource.police,
      source: SourceApplication('assets/fonts/UthmanicHafs-v-3.0.ttf'),
      empreinte:
          '5c47602425fb4190327ab9e1a2e8ed2f53dceaf595d8ccc29ac32b8b209ad398',
      taille: 301396,
      famille: 'EssaiMoteurLivres',
    );
    const String texte = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';
    final double avant = _largeur('EssaiMoteurLivres', texte);
    final _Paquet paquet = _Paquet(<String>[]);
    expect(
      await PolicesLivres(
        chargeur: chargeur(paquet),
        paquet: paquet,
      ).preparer(<RessourceLivre>[essai]),
      isTrue,
    );
    // Avant : la police de test (un carre de 1 em par signe). Apres : les
    // vrais glyphes, bien plus etroits.
    expect(_largeur('EssaiMoteurLivres', texte), lessThan(avant * 0.6));
  });
}
