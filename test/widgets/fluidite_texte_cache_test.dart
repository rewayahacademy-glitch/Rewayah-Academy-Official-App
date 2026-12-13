import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/texte_sans_coupure.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';

Widget _page(Widget enfant, {double echelle = 1, double largeur = 120}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(echelle)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: largeur, child: enfant),
          ),
        ),
      ),
    );

void main() {
  setUp(MesuresTexte.vider);
  mainIdentifiants();

  testWidgets('FLUIDITE-TEXTE 1 : second rendu, au plus un TextPainter', (
    WidgetTester t,
  ) async {
    const Widget cellule = TexteSansCoupure('Ilyas Exemplaire Al-Fictif');
    await t.pumpWidget(_page(cellule));
    MesuresTexte.peintresCrees = 0;
    await t.pumpWidget(_page(const SizedBox(), largeur: 121));
    await t.pumpWidget(_page(cellule));
    expect(MesuresTexte.peintresCrees, lessThanOrEqualTo(1));
  });

  testWidgets('FLUIDITE-TEXTE 2 : texte court, aucune mesure par mot', (
    WidgetTester t,
  ) async {
    MesuresTexte.peintresCrees = 0;
    await t.pumpWidget(_page(const TexteSansCoupure('Ali'), largeur: 300));
    // Seul le peintre des dimensions intrinseques est cree.
    expect(MesuresTexte.peintresCrees, 1);
    expect(MesuresTexte.taille, 0);
  });

  testWidgets('FLUIDITE-TEXTE 4 : cache borne, vide au changement d\'echelle', (
    WidgetTester t,
  ) async {
    for (int i = 0; i < MesuresTexte.capacite + 50; i++) {
      MesuresTexte.lire<double>('k$i', () => i.toDouble());
    }
    expect(MesuresTexte.taille, MesuresTexte.capacite);
    // La plus ancienne est sortie, la plus recente reste.
    int calculs = 0;
    MesuresTexte.lire<double>('k0', () => (++calculs).toDouble());
    expect(calculs, 1);

    await t.pumpWidget(
      _page(const TexteSansCoupure('Disponibilites generales')),
    );
    expect(MesuresTexte.taille, greaterThan(0));
    await t.pumpWidget(
      _page(const TexteSansCoupure('Disponibilites generales'), echelle: 2),
    );
    // Vide a l'echelle precedente, puis rempli a la nouvelle echelle seule.
    expect(MesuresTexte.taille, lessThan(5));
  });

  testWidgets('FLUIDITE-TEXTE : meme echelle qu\'une mesure a froid', (
    WidgetTester t,
  ) async {
    const String texte = 'Administration';
    await t.pumpWidget(_page(const TexteSansCoupure(texte), largeur: 70));
    final double chaud = t.getSize(find.byType(Text)).height;
    MesuresTexte.vider();
    await t.pumpWidget(_page(const SizedBox(), largeur: 70));
    await t.pumpWidget(_page(const TexteSansCoupure(texte), largeur: 70));
    expect(t.getSize(find.byType(Text)).height, chaud);
  });
}

/// Lot 2 (13/12/2026) : une cellule de [DataCollection] qui porte un
/// identifiant a traits (`RA-26-4817`) ne remesure plus son texte a chaque
/// image : `_coupeUnIdentifiant` lit le meme cache et passe par le compteur
/// [MesuresTexte.peintre]. Garde de regression seulement : l'ancien code
/// creait son `TextPainter` hors du compteur, la contre-epreuve sans le cache
/// ne peut donc pas echouer ici (dit dans le compte rendu du lot 2).
void mainIdentifiants() {
  List<ColonneDonnees<String>> colonnes() => <ColonneDonnees<String>>[
    ColonneDonnees<String>(
      titre: 'Eleve',
      texte: (String l) => l,
      role: RoleColonne.identifiante,
    ),
    ColonneDonnees<String>(titre: 'Matricule', texte: (String l) => 'RA-26-$l'),
  ];
  Widget hote(List<String> lignes) => MaterialApp(
    theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
    home: Scaffold(
      body: DataCollection<String>(colonnes: colonnes(), lignes: lignes),
    ),
  );

  testWidgets(
    'FLUIDITE-TEXTE 5 : identifiants, aucune mesure au second rendu',
    (WidgetTester t) async {
      t.view.physicalSize = const Size(1440, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final List<String> lignes = <String>[
        for (int i = 0; i < 12; i++) '${4817 + i}',
      ];
      await t.pumpWidget(hote(lignes));
      MesuresTexte.peintresCrees = 0;
      await t.pumpWidget(hote(lignes));
      final int intrinseques = find.byType(TexteSansCoupure).evaluate().length;
      // Seuls les peintres des dimensions intrinseques (un par texte) sont
      // recrees ; aucune mesure de coupure d'identifiant.
      expect(MesuresTexte.peintresCrees, lessThanOrEqualTo(intrinseques));
    },
  );
}
