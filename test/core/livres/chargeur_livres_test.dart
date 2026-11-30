// LIVRES-1 : le chargeur du moteur des livres. Cache, version, integrite,
// hors ligne, place limitee, demandes simultanees.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/catalogue_livres.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';

Uint8List _octets(String texte) => Uint8List.fromList(utf8.encode(texte));

String _sha(Uint8List o) => sha256.convert(o).toString();

RessourceLivre _ressource(
  String id,
  Uint8List contenu, {
  SourceRessource? source,
  bool garder = false,
}) => RessourceLivre(
  id: id,
  nature: NatureRessource.document,
  source: source ?? SourceApplication('assets/$id'),
  empreinte: _sha(contenu),
  taille: contenu.length,
  garder: garder,
);

/// Le reseau simule : ce que chaque chemin rend, et ce qui a ete demande.
class _Reseau {
  final Map<String, Uint8List> fichiers = <String, Uint8List>{};
  final List<String> demandes = <String>[];
  bool coupe = false;

  Future<Uint8List> lire(String chemin) async {
    demandes.add(chemin);
    if (coupe) throw const SocketException('hors ligne');
    final Uint8List? o = fichiers[chemin];
    if (o == null) throw StateError('404 $chemin');
    return o;
  }

  Future<Uint8List> telecharger(Uri adresse) => lire(adresse.toString());
}

void main() {
  late _Reseau reseau;
  late DepotLivresMemoire depot;
  late DateTime maintenant;

  ChargeurLivres chargeur({int limite = 1 << 30, bool locaux = false}) =>
      ChargeurLivres(
        depot: depot,
        lireAsset: reseau.lire,
        telecharger: reseau.telecharger,
        horloge: () => maintenant,
        limiteOctets: limite,
        fichiersAppLocaux: locaux,
      );

  setUp(() {
    reseau = _Reseau();
    depot = DepotLivresMemoire();
    maintenant = DateTime(2026, 11, 30, 10);
  });

  group('navigateur : telechargee une fois, puis servie depuis l appareil', () {
    test('premier usage : telechargee, verifiee, gardee', () async {
      final Uint8List contenu = _octets('page un');
      final RessourceLivre r = _ressource('p1', contenu);
      reseau.fichiers['assets/p1'] = contenu;
      final ChargeurLivres c = chargeur();

      expect(await c.obtenir(r), contenu);
      expect(reseau.demandes, <String>['assets/p1']);
      expect(await c.estGardee(r), isTrue);

      expect(await c.obtenir(r), contenu);
      expect(
        reseau.demandes,
        hasLength(1),
        reason: 'aucun second telechargement',
      );
    });

    test(
      'hors ligne : une ressource gardee s ouvre, une autre echoue',
      () async {
        final Uint8List contenu = _octets('page deux');
        final RessourceLivre gardee = _ressource('p2', contenu);
        reseau.fichiers['assets/p2'] = contenu;
        final ChargeurLivres c = chargeur();
        await c.obtenir(gardee);

        reseau.coupe = true;
        expect(await c.obtenir(gardee), contenu);
        await expectLater(
          c.obtenir(_ressource('p3', _octets('jamais vue'))),
          throwsA(
            isA<EchecLivre>().having(
              (EchecLivre e) => e.motif,
              'motif',
              MotifEchecLivre.reseau,
            ),
          ),
        );
      },
    );

    test('nouvelle version : retelechargee, l ancienne retiree', () async {
      final Uint8List v1 = _octets('edition 1');
      final Uint8List v2 = _octets('edition 2, corrigee');
      reseau.fichiers['assets/livre'] = v1;
      final ChargeurLivres c = chargeur();
      final RessourceLivre r1 = _ressource('livre', v1);
      await c.obtenir(r1);

      reseau.fichiers['assets/livre'] = v2;
      final RessourceLivre r2 = _ressource('livre', v2);
      expect(r2.cle, isNot(r1.cle));
      expect(await c.obtenir(r2), v2);
      expect(reseau.demandes, hasLength(2));
      final List<EntreeDepot> inventaire = await depot.inventaire();
      expect(inventaire.map((EntreeDepot e) => e.cle), <String>[r2.cle]);
    });

    test('deux demandes simultanees : un seul telechargement', () async {
      final Uint8List contenu = _octets('document partage');
      final RessourceLivre r = _ressource('doc', contenu);
      reseau.fichiers['assets/doc'] = contenu;
      final ChargeurLivres c = chargeur();
      final List<Uint8List> recus = await Future.wait(<Future<Uint8List>>[
        c.obtenir(r),
        c.obtenir(r),
      ]);
      expect(recus, <Uint8List>[contenu, contenu]);
      expect(reseau.demandes, hasLength(1));
    });
  });

  group('integrite', () {
    test('copie abimee sur l appareil : retiree et retelechargee', () async {
      final Uint8List contenu = _octets('texte du livre');
      final RessourceLivre r = _ressource('abime', contenu);
      reseau.fichiers['assets/abime'] = contenu;
      final ChargeurLivres c = chargeur();
      await c.obtenir(r);
      depot.abimer(r.cle);
      expect(await c.estGardee(r), isFalse);

      expect(await c.obtenir(r), contenu);
      expect(reseau.demandes, hasLength(2));
      expect(await c.estGardee(r), isTrue);
    });

    test('fichier de R2 qui n est pas celui du catalogue : refuse, jamais '
        'garde', () async {
      final Uint8List attendu = _octets('le vrai document');
      final RessourceLivre r = _ressource(
        'r2',
        attendu,
        source: SourceAdresse(
          () async => Uri.parse('https://fichiers.exemple/r2'),
        ),
      );
      reseau.fichiers['https://fichiers.exemple/r2'] = _octets('un autre');
      await expectLater(
        chargeur().obtenir(r),
        throwsA(
          isA<EchecLivre>().having(
            (EchecLivre e) => e.motif,
            'motif',
            MotifEchecLivre.integrite,
          ),
        ),
      );
      expect(await depot.inventaire(), isEmpty);
    });

    test('fichier de l application en avance sur le catalogue : affiche, '
        'jamais garde', () async {
      final RessourceLivre r = _ressource('asset', _octets('ancien'));
      final Uint8List servi = _octets('nouveau fichier du deploiement');
      reseau.fichiers['assets/asset'] = servi;
      expect(await chargeur().obtenir(r), servi);
      expect(await depot.inventaire(), isEmpty);
    });
  });

  group('place limitee', () {
    test('les moins recemment servies partent ; une ressource a garder '
        'reste', () async {
      final ChargeurLivres c = chargeur(limite: 30);
      RessourceLivre publier(String id, String texte, {bool garder = false}) {
        final Uint8List o = _octets(texte);
        reseau.fichiers['assets/$id'] = o;
        return _ressource(id, o, garder: garder);
      }

      final RessourceLivre police = publier(
        'police',
        '0123456789',
        garder: true,
      );
      final RessourceLivre a = publier('a', 'aaaaaaaaaa');
      final RessourceLivre b = publier('b', 'bbbbbbbbbb');
      final RessourceLivre d = publier('d', 'dddddddddd');
      await c.obtenir(police);
      maintenant = maintenant.add(const Duration(minutes: 1));
      await c.obtenir(a);
      maintenant = maintenant.add(const Duration(minutes: 1));
      await c.obtenir(b);
      // `a` resert : c'est `b` la moins recente.
      maintenant = maintenant.add(const Duration(minutes: 1));
      await c.obtenir(a);
      maintenant = maintenant.add(const Duration(minutes: 1));
      await c.obtenir(d);

      final Set<String> gardees = <String>{
        for (final EntreeDepot e in await depot.inventaire()) e.id,
      };
      expect(gardees, <String>{'police', 'a', 'd'});
    });

    test('plus grosse que la limite : servie, pas gardee', () async {
      final Uint8List gros = _octets('x' * 100);
      final RessourceLivre r = _ressource('gros', gros);
      reseau.fichiers['assets/gros'] = gros;
      expect(await chargeur(limite: 50).obtenir(r), gros);
      expect(await depot.inventaire(), isEmpty);
    });
  });

  test('application installee : le fichier est lu dans le paquet, jamais '
      'recopie', () async {
    final Uint8List contenu = _octets('police du paquet');
    final RessourceLivre r = _ressource('paquet', contenu);
    reseau.fichiers['assets/paquet'] = contenu;
    final ChargeurLivres c = chargeur(locaux: true);
    expect(await c.obtenir(r), contenu);
    expect(await c.estGardee(r), isTrue);
    expect(await depot.inventaire(), isEmpty);
  });

  test('les vraies polices du Coran passent la verification', () async {
    final ChargeurLivres c = ChargeurLivres(
      depot: depot,
      lireAsset: (String chemin) async => File(chemin).readAsBytes(),
      fichiersAppLocaux: false,
    );
    for (final RessourceLivre r in policesCoran) {
      expect((await c.obtenir(r)).length, r.taille);
      expect(await c.estGardee(r), isTrue, reason: r.id);
    }
  });
}
