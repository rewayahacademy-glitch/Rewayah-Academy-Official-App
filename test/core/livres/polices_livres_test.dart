// LIVRES-1 : les polices des livres. Declarees par le manifeste (section
// `fonts` de pubspec.yaml) : rien n'est charge une seconde fois. Absentes du
// manifeste (deplacees dans `assets`) : chargees par le moteur, une fois, et
// le texte se dessine bien dans la police chargee.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/catalogue_livres.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/moteur_livres.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';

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

  // Revue du 04/12 (3e verification, point 1) : une police qui arrive
  // lentement n'est pas un echec ; une tentative expiree qui finit rend l'ecran
  // a lui-meme ; jamais deux FontLoader pour une famille.
  group('une police lente ou muette', () {
    PolicesLivres lente(
      List<String> tentatives,
      Completer<void> arrivee, {
      Future<Uint8List> Function(String chemin)? lire,
      ChargeurLivres? chargeur,
    }) => PolicesLivres(
      chargeur:
          chargeur ??
          ChargeurLivres(
            depot: DepotLivresMemoire(),
            lireAsset: lire ?? (String _) async => Uint8List(4),
            fichiersAppLocaux: false,
          ),
      paquet: _Paquet(<String>[]),
      enregistrer: (String famille, Uint8List _) {
        tentatives.add(famille);
        return arrivee.future;
      },
    );

    testWidgets('une police qui met 25 s a arriver n est pas un echec', (
      WidgetTester tester,
    ) async {
      final List<String> tentatives = <String>[];
      final Completer<void> arrivee = Completer<void>();
      final PolicesLivres polices = lente(tentatives, arrivee);
      bool? resultat;
      unawaited(polices.preparer(policesCoran).then((bool b) => resultat = b));
      await tester.pump(const Duration(seconds: 25));
      expect(resultat, isNull, reason: 'a 25 s, rien n est declare perdu');
      arrivee.complete();
      await tester.pump(const Duration(seconds: 1));
      expect(resultat, isTrue);
      expect(policesCoranPretes(), isTrue);
    });

    testWidgets('a 90 s sans arriver, la preparation echoue', (
      WidgetTester tester,
    ) async {
      final PolicesLivres polices = lente(<String>[], Completer<void>());
      bool? resultat;
      unawaited(polices.preparer(policesCoran).then((bool b) => resultat = b));
      await tester.pump(const Duration(seconds: 89));
      expect(resultat, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(resultat, isFalse);
    });

    testWidgets('une tentative expiree qui finit rend l ecran a lui-meme', (
      WidgetTester tester,
    ) async {
      final List<String> tentatives = <String>[];
      final Completer<void> arrivee = Completer<void>();
      final ProviderContainer conteneur = ProviderContainer(
        overrides: <Override>[
          policesLivresProvider.overrideWithValue(lente(tentatives, arrivee)),
        ],
      );
      addTearDown(conteneur.dispose);
      conteneur.listen(policeMushafDisponibleProvider, (_, _) {});
      await tester.pump(const Duration(seconds: 95));
      expect(conteneur.read(policeMushafDisponibleProvider).value, isFalse);
      final int recuperations = PolicesLivres.recuperations.value;
      // La police arrive enfin, apres la borne.
      arrivee.complete();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(PolicesLivres.recuperations.value, greaterThan(recuperations));
      expect(conteneur.read(policeMushafDisponibleProvider).value, isTrue);
      expect(policesCoranPretes(), isTrue);
    });

    testWidgets('Reessayer pendant une preparation en cours n enregistre pas '
        'deux fois', (WidgetTester tester) async {
      final List<String> tentatives = <String>[];
      final Completer<void> arrivee = Completer<void>();
      final PolicesLivres polices = lente(tentatives, arrivee);
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 1));
      final int premieres = tentatives.length;
      expect(premieres, 2, reason: 'une fois par famille');
      // « Reessayer » : la preparation encore dans sa borne n'est pas touchee.
      PolicesLivres.relancer();
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 1));
      expect(tentatives.length, premieres);
      arrivee.complete();
      await tester.pump(const Duration(seconds: 1));
      expect(tentatives.toSet(), hasLength(2));
      expect(tentatives.length, premieres);
    });

    testWidgets('Reessayer apres l expiration, l enregistrement encore en '
        'cours : aucun second FontLoader', (WidgetTester tester) async {
      final List<String> tentatives = <String>[];
      final Completer<void> arrivee = Completer<void>();
      final PolicesLivres polices = lente(tentatives, arrivee);
      unawaited(polices.preparer(policesCoran));
      await tester.pump(const Duration(seconds: 95));
      final int premieres = tentatives.length;
      PolicesLivres.relancer();
      bool? resultat;
      unawaited(polices.preparer(policesCoran).then((bool b) => resultat = b));
      await tester.pump(const Duration(seconds: 1));
      expect(tentatives.length, premieres, reason: 'attend le meme chargement');
      // Le chargement en cours finit : la nouvelle demande en profite.
      arrivee.complete();
      await tester.pump(const Duration(seconds: 1));
      expect(resultat, isTrue);
      expect(tentatives.length, premieres);
    });

    testWidgets('une lecture muette expiree : Reessayer repart de zero', (
      WidgetTester tester,
    ) async {
      final List<String> lectures = <String>[];
      final Completer<Uint8List> muette = Completer<Uint8List>();
      bool premiere = true;
      final ChargeurLivres chargeur = ChargeurLivres(
        depot: DepotLivresMemoire(),
        lireAsset: (String chemin) {
          lectures.add(chemin);
          if (premiere) return muette.future;
          return Future<Uint8List>.value(Uint8List(4));
        },
        fichiersAppLocaux: false,
      );
      final PolicesLivres polices = lente(
        <String>[],
        Completer<void>()..complete(),
        chargeur: chargeur,
      );
      bool? resultat;
      unawaited(polices.preparer(policesCoran).then((bool b) => resultat = b));
      await tester.pump(const Duration(seconds: 95));
      expect(resultat, isFalse);
      premiere = false;
      // Les deux « relancer » de « Reessayer » (salle comme lecteur).
      chargeur.relancer();
      PolicesLivres.relancer();
      resultat = null;
      unawaited(polices.preparer(policesCoran).then((bool b) => resultat = b));
      await tester.pump(const Duration(seconds: 1));
      expect(resultat, isTrue);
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
