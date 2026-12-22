// Imprimer une liste : le bon nombre de personnes, les donnees choisies, la
// trace au serveur avant le papier, et rien qui sorte quand il refuse.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/features/listes_imprimees/dessin_liste.dart';
import 'package:rewayah_academy/features/listes_imprimees/feuille_liste.dart';
import 'package:rewayah_academy/features/listes_imprimees/sources_liste.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../support/carte_membre.dart' show FauxEnregistrement;
import '../../support/harnais.dart';
import '../../support/listes_imprimees.dart';

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _monter(
  WidgetTester tester,
  SourceListe source, {
  required FauxPortListe port,
  required FauxEnregistrement fichiers,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(child: FeuilleListe(source: source)),
      ),
      surcharges: <Override>[
        portListeImprimeeProvider.overrideWithValue(port),
        portEnregistrementFichierProvider.overrideWithValue(fichiers),
      ],
    ),
  );
  await tester.pump();
}

Future<void> _toucher(WidgetTester tester, Key cle) async {
  await tester.ensureVisible(find.byKey(cle));
  await tester.pump();
  await tester.tap(find.byKey(cle));
  await _attendre(tester);
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
  });

  test(
    'le fichier pour tableur : accents lus, point-virgule, aucune formule',
    () {
      final List<int> octets = tableauPourTableur(
        <String>['Nom', 'Téléphone'],
        <List<String>>[
          <String>['Diallo; "Awa"', '+33600000000'],
          <String>['مريم', '=1+1'],
        ],
      );
      expect(octets.take(3), <int>[0xEF, 0xBB, 0xBF]);
      // Le decodeur retire la marque.
      expect(utf8.decode(octets).split('\r\n'), <String>[
        'Nom;Téléphone',
        '"Diallo; ""Awa""";" +33600000000"',
        'مريم;" =1+1"',
        '',
      ]);
    },
  );

  test(
    'le tableau se couche au-dela de quatre donnees, et se coupe en pages',
    () {
      DessinListe d(int donnees, int personnes, {bool fiches = false}) =>
          dessinExemple(donnees: donnees, personnes: personnes, fiches: fiches);
      expect(d(3, 5).format.largeurMm, 210);
      expect(d(6, 5).format.largeurMm, 297);
      expect(d(6, 5, fiches: true).format.largeurMm, 210);
      final int n = d(3, 1).parPage;
      expect(n, greaterThan(15));
      expect(d(3, n).pages, 1);
      expect(d(3, n + 1).pages, 2);
      expect(d(3, 7, fiches: true).pages, 7);
    },
  );

  test(
    'les eleves se lisent page apres page, jusqu au nombre demande',
    () async {
      final List<String?> curseurs = <String?>[];
      final SourceListe s = sourceEleves(
        lues: <LigneEleve>[],
        total: 250,
        cochees: const <LigneEleve>[],
        page: (String? curseur) async {
          curseurs.add(curseur);
          final int debut = int.parse(curseur ?? '0');
          return PageCurseur<LigneEleve>(
            lignes: <LigneEleve>[
              for (int i = debut; i < debut + 100 && i < 250; i++)
                eleveExemple(i),
            ],
            total: 250,
            taille: 100,
            suivant: debut + 100 < 250 ? '${debut + 100}' : null,
          );
        },
      );
      expect((await s.lire(120)).length, 120);
      expect(curseurs, <String?>[null, '100']);
      curseurs.clear();
      final List<LigneListe> toutes = await s.lire(500);
      expect(toutes.length, 250);
      expect(toutes.map((LigneListe l) => l.id).toSet().length, 250);
      expect(toutes.first.valeurs['matricule'], 'RA-26-0000');
    },
  );

  testWidgets('le PDF : le serveur note la liste, puis le fichier sort', (
    WidgetTester tester,
  ) async {
    final FauxPortListe port = FauxPortListe();
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(
      tester,
      sourceExemple(total: 30),
      port: port,
      fichiers: fichiers,
    );
    expect(find.byKey(ClesListeImprimee.apercu), findsOneWidget);
    // Hors navigateur, aucun bouton qui ne menerait a rien.
    expect(find.byKey(ClesListeImprimee.imprimer), findsNothing);
    await _toucher(tester, ClesListeImprimee.nombre(10));
    await _toucher(tester, ClesListeImprimee.pdf);
    expect(port.demandes.single.ids.length, 10);
    expect(port.demandes.single.forme, FormeListe.pdf);
    // Rien de plus que ce qui est choisi : ni courriel, ni telephone d'office.
    expect(port.demandes.single.donnees, <String>['matricule', 'classe']);
    expect(fichiers.fichiers.single.type, 'application/pdf');
    expect(
      String.fromCharCodes(fichiers.fichiers.single.octets.take(5)),
      '%PDF-',
    );
  });

  testWidgets('le tableur porte le telephone que le serveur rend', (
    WidgetTester tester,
  ) async {
    final FauxPortListe port = FauxPortListe()
      ..joindre = <String, Map<String, String>>{
        'p0': <String, String>{'telephone': '+224600000000'},
      };
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(
      tester,
      sourceExemple(total: 2),
      port: port,
      fichiers: fichiers,
    );
    await _toucher(tester, ClesListeImprimee.donnee('classe'));
    await _toucher(tester, ClesListeImprimee.donnee(DonneeListe.telephone));
    await _toucher(tester, ClesListeImprimee.tableur);
    expect(port.demandes.single.donnees, <String>['matricule', 'telephone']);
    final List<String> lignes = utf8
        .decode(fichiers.fichiers.single.octets)
        .split('\r\n');
    expect(lignes.first, contains('Matricule;Téléphone'));
    expect(lignes[1], contains(' +224600000000'));
    expect(lignes[2], endsWith(';'));
  });

  testWidgets('le serveur refuse : rien ne sort', (WidgetTester tester) async {
    final FauxPortListe port = FauxPortListe()
      ..refus = const PostgrestException(message: 'refus', code: '42501');
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(
      tester,
      sourceExemple(total: 2),
      port: port,
      fichiers: fichiers,
    );
    await _toucher(tester, ClesListeImprimee.pdf);
    await _toucher(tester, ClesListeImprimee.tableur);
    expect(fichiers.fichiers, isEmpty);
    expect(find.text(t.listesImprimees.pdf), findsOneWidget);
  });

  testWidgets('les personnes cochees sont proposees d abord', (
    WidgetTester tester,
  ) async {
    final FauxPortListe port = FauxPortListe();
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(
      tester,
      sourceExemple(total: 30, cochees: 3),
      port: port,
      fichiers: fichiers,
    );
    await _toucher(tester, ClesListeImprimee.fiches);
    // Une fiche par personne n'est pas un tableau.
    expect(find.byKey(ClesListeImprimee.tableur), findsNothing);
    await _toucher(tester, ClesListeImprimee.pdf);
    expect(port.demandes.single.ids, <String>['p0', 'p1', 'p2']);
  });
}
