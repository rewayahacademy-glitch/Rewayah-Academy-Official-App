// TABLETTE-ORDINATEUR, lot 4 (pilote, 24/12/2026) : « des essais des pages
// reelles entre 391 et 767, a 834, en telephone couche et a 130/150 % ».
//
// Les pages des lots 1 a 4, dans leur vraie coquille, la ou leurs essais ne
// regardaient pas : rien ne deborde, aucun mot coupe, aucun texte rogne, la page
// defilee jusqu'en bas.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/texte_agrandi.dart';
import 'package:rewayah_academy/core/theme/app_gabarit.dart';

import '../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../support/ecrans_larges.dart';
import '../support/garde_coupe_mots_rendu.dart';
import '../support/messages_par_role.dart';
import '../support/pages_par_appareil.dart';

/// Au texte normal : le grand telephone, les tablettes debout et couchee, deux
/// telephones couches, deux ordinateurs.
const List<Size> _texteNormal = <Size>[
  Size(430, 932),
  Size(600, 960),
  Size(700, 1000),
  tabletteDebout,
  Size(834, 1194),
  Size(667, 375),
  Size(932, 430),
  tabletteCouchee,
  ordinateur,
  grandOrdinateur,
];

/// Au texte agrandi de 30 et de 50 %.
const List<Size> _texteAgrandi = <Size>[
  telephone,
  tabletteDebout,
  tabletteCouchee,
  ordinateur,
];

/// Ce qui s'arrete au bout de sa ligne, par regle, dans les Messages : l'apercu
/// d'un message, et, sur un telephone debout seulement, le nom d'une personne et
/// sa fonction.
Set<String> _arretsVoulus(Size taille, double echelle) => <String>{
  for (final String texte in <String>[
    'Bonjour, une question sur la séance de jeudi.',
    "L'ancienne fiche ne sert plus.",
    if (taille.width < AppGabarit.seuilTablette) ...<String>[
      for (final RoleMessages role in RoleMessages.values) ...<String>[
        '${role.interlocuteur.nomAffiche}, ${role.interlocuteur.fonction}',
        role.interlocuteur.fonction!,
      ],
      if (echelle > 1 && echelle < SeuilsTexteAgrandi.echelle)
        ...autresConversations,
    ],
  ])
    '$texte : tronque',
};

/// La page montre ses donnees, pas une attente ni un vide. Sur un petit
/// telephone couche, sa premiere ligne est un ecran plus bas.
Future<void> _verifierLue(WidgetTester tester, Finder temoin) async {
  if (temoin.evaluate().isEmpty) {
    final ScrollPosition page = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .map((ScrollableState s) => s.position)
        .where((ScrollPosition p) => p.axis == Axis.vertical)
        .reduce(
          (ScrollPosition a, ScrollPosition b) =>
              a.maxScrollExtent > b.maxScrollExtent ? a : b,
        );
    page.jumpTo(page.viewportDimension);
    await tester.pump();
  }
  expect(temoin, findsWidgets);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final PageParAppareil page in PageParAppareil.values) {
    group(page.name, () {
      for (final (Size taille, double echelle) in <(Size, double)>[
        for (final Size t in _texteNormal) (t, 1),
        for (final Size t in _texteAgrandi) ...<(Size, double)>[
          (t, 1.3),
          (t, 1.5),
        ],
      ]) {
        testWidgets('${taille.width.toInt()} x ${taille.height.toInt()}, '
            'texte x $echelle', (WidgetTester tester) async {
          await page.monter(tester, taille, echelle: echelle);
          final List<String> defauts = await defautsEcranDefile(
            tester,
            ligneVisuelleRtl: false,
          );
          expect(
            defauts.toSet().difference(_arretsVoulus(taille, echelle)),
            isEmpty,
          );
          await _verifierLue(tester, page.temoin);
        });
      }
    });
  }
}
