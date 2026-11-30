// LIVRES-2 : un livre en tranches, servi par le site (`web/livres/`) et garde
// sur l'appareil. Version, integrite, hors ligne, echec puis nouvel essai,
// decodage une seule fois, prechargement du livre entier.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/livres/catalogue_tanzil.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/livre_tranches.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';

import '../../support/livres_du_site.dart';

Uint8List _json(Object o) => Uint8List.fromList(utf8.encode(jsonEncode(o)));

RessourceLivre _ressource(String id, String chemin, Uint8List contenu) =>
    RessourceLivre(
      id: id,
      nature: NatureRessource.donnees,
      source: SourceWeb(chemin),
      empreinte: sha256.convert(contenu).toString(),
      taille: contenu.length,
      garder: true,
    );

/// Le site simule : ce que chaque chemin rend, et ce qui a ete demande.
class _Site {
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
}

void main() {
  // Le dernier test lit le vrai texte du Coran : il le demande au site.
  servirLeTexteDuCoran();
  late _Site site;
  late DepotLivresMemoire depot;

  ChargeurLivres chargeur() =>
      ChargeurLivres(depot: depot, lireWeb: site.lire, fichiersAppLocaux: true);

  // Un petit livre : trois pages, deux par tranche.
  final Uint8List sommaire = _json(<String, Object>{'titre': 'Livre'});
  final Uint8List t1 = _json(<String, Object>{
    'pages': <String>['un', 'deux'],
  });
  final Uint8List t2 = _json(<String, Object>{
    'pages': <String>['trois'],
  });
  final LivreTranches livre = LivreTranches(
    id: 'essai',
    nombrePages: 3,
    pagesParTranche: 2,
    sommaire: _ressource('essai/sommaire', 'livres/s.json', sommaire),
    tranches: <RessourceLivre>[
      _ressource('essai/p001', 'livres/1.json', t1),
      _ressource('essai/p003', 'livres/3.json', t2),
    ],
  );

  LecteurLivre<String, List<String>> lecteur(ChargeurLivres c) =>
      LecteurLivre<String, List<String>>(
        livre: livre,
        chargeur: c,
        lireSommaire: (Map<String, Object?> j) => j['titre']! as String,
        lireTranche: (Map<String, Object?> j, int premiere) => <String>[
          for (final Object? p in j['pages']! as List<Object?>) '$premiere:$p',
        ],
      );

  setUp(() {
    oublierLivresDecodes();
    site = _Site()
      ..fichiers['livres/s.json'] = sommaire
      ..fichiers['livres/1.json'] = t1
      ..fichiers['livres/3.json'] = t2;
    depot = DepotLivresMemoire();
  });

  group('un fichier du site', () {
    test(
      'telecharge une fois, verifie, garde, puis servi hors ligne',
      () async {
        final RessourceLivre r = livre.tranches.first;
        expect(await chargeur().obtenir(r), t1);
        expect(site.demandes, <String>['livres/1.json']);
        site.coupe = true;
        // Un autre chargeur (une autre visite) sur le meme appareil.
        expect(await chargeur().obtenir(r), t1);
        expect(site.demandes, hasLength(1));
        expect(await chargeur().estGardee(r), isTrue);
      },
    );

    test('un fichier qui n est pas celui du catalogue est refuse et jamais '
        'garde', () async {
      final RessourceLivre r = livre.tranches.first;
      site.fichiers['livres/1.json'] = _json(<String, Object>{
        'pages': <String>['un', 'deux', 'faux'],
      });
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
      // Le bon fichier revient : il passe.
      site.fichiers['livres/1.json'] = t1;
      expect(await chargeur().obtenir(r), t1);
    });

    test(
      'hors ligne et jamais garde : echec « reseau », puis nouvel essai',
      () async {
        site.coupe = true;
        final RessourceLivre r = livre.tranches.last;
        await expectLater(
          chargeur().obtenir(r),
          throwsA(
            isA<EchecLivre>().having(
              (EchecLivre e) => e.motif,
              'motif',
              MotifEchecLivre.reseau,
            ),
          ),
        );
        site.coupe = false;
        expect(await chargeur().obtenir(r), t2);
      },
    );

    test('une nouvelle version est telechargee, l ancienne retiree', () async {
      final RessourceLivre v1 = livre.tranches.first;
      await chargeur().obtenir(v1);
      final Uint8List contenu2 = _json(<String, Object>{
        'pages': <String>['un bis', 'deux'],
      });
      site.fichiers['livres/1-v2.json'] = contenu2;
      final RessourceLivre v2 = _ressource(
        'essai/p001',
        'livres/1-v2.json',
        contenu2,
      );
      expect(v2.cle, isNot(v1.cle));
      expect(await chargeur().obtenir(v2), contenu2);
      expect((await depot.inventaire()).map((EntreeDepot e) => e.cle), <String>[
        v2.cle,
      ]);
    });

    test('hors du site (application installee sans SITE_URL) : aucune adresse, '
        'echec « reseau »', () async {
      final LectureWeb? desTests = ChargeurLivres.lectureWebDesTests;
      ChargeurLivres.lectureWebDesTests = null;
      addTearDown(() => ChargeurLivres.lectureWebDesTests = desTests);
      await expectLater(
        ChargeurLivres(depot: depot).obtenir(livre.sommaire),
        throwsA(isA<EchecLivre>()),
      );
    });
  });

  group('le lecteur d un livre', () {
    test('sommaire et tranche, decodes une seule fois par visite', () async {
      final LecteurLivre<String, List<String>> l = lecteur(chargeur());
      expect(await l.sommaire(), 'Livre');
      expect(await l.tranche(1), <String>['1:un', '1:deux']);
      expect(await l.tranche(2), <String>['1:un', '1:deux']);
      expect(await l.tranche(3), <String>['3:trois']);
      expect(await l.tranche(0), isNull);
      expect(await l.tranche(4), isNull);
      expect(l.estPrete(2), isTrue);
      expect(site.demandes, <String>[
        'livres/s.json',
        'livres/1.json',
        'livres/3.json',
      ]);
      // Un autre lecteur du meme livre : deja decode, rien n'est relu.
      expect(await lecteur(chargeur()).tranche(2), <String>['1:un', '1:deux']);
      expect(site.demandes, hasLength(3));
    });

    test('deux demandes en meme temps : un seul telechargement', () async {
      final LecteurLivre<String, List<String>> l = lecteur(chargeur());
      final List<List<String>?> deux = await Future.wait(
        <Future<List<String>?>>[l.tranche(1), l.tranche(2)],
      );
      expect(deux[0], deux[1]);
      expect(site.demandes, <String>['livres/1.json']);
    });

    test('tout le livre se precharge sans etre decode, puis s ouvre hors '
        'ligne', () async {
      expect(await prechargerLivre(chargeur(), livre), isTrue);
      expect(await depot.inventaire(), hasLength(3));
      expect(lecteur(chargeur()).estPrete(1), isFalse);
      site.coupe = true;
      expect(await lecteur(chargeur()).tranche(3), <String>['3:trois']);
    });

    test(
      'un fichier manque : le prechargement dit non, le reste est garde',
      () async {
        site.fichiers.remove('livres/3.json');
        expect(await prechargerLivre(chargeur(), livre), isFalse);
        expect(await depot.inventaire(), hasLength(2));
      },
    );
  });

  test(
    'le vrai livre « tanzil » : precharge, puis toute page hors ligne',
    () async {
      final DepotLivresMemoire appareil = DepotLivresMemoire();
      expect(
        await prechargerLivre(
          ChargeurLivres(depot: appareil, fichiersAppLocaux: true),
          livreTanzil,
        ),
        isTrue,
      );
      expect(await appareil.inventaire(), hasLength(32));
      oublierLivresDecodes();
      final CorpusTanzil horsLigne = CorpusTanzil(
        chargeur: ChargeurLivres(
          depot: appareil,
          lireWeb: (String _) async => throw const SocketException('coupe'),
        ),
      );
      final PageCoran? page = await horsLigne.page(300);
      expect(page!.versets, isNotEmpty);
      expect(page.numero, 300);
    },
  );
}
