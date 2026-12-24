// La video de l'enseignant, chez l'eleve au telephone, part du coin ou elle
// couvre le moins la page d'un livre ; devant le Coran, rien ne change.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

void main() {
  // Les marges de la salle au telephone : la video (124 de large) en haut a 16,
  // en bas au-dessus de la barre d'appel.
  const double haut = 16;
  const double bas = 104;
  const double hauteur = 87;

  SupportPageFixe page(int largeur, int hauteur, {bool ratioFixe = true}) =>
      SupportPageFixe(
        id: 'livre',
        version: '1',
        titre: 'Livre',
        page: 1,
        total: 1,
        largeurCanonique: largeur,
        hauteurCanonique: hauteur,
        ratioFixe: ratioFixe,
      );

  List<CoinVignette> coins(SupportPageFixe? support, Size ecran) =>
      coinsDevantLaPage(
        support,
        zone: Offset.zero & ecran,
        ecran: ecran,
        haut: haut,
        bas: bas,
        hauteur: hauteur,
      );

  const List<CoinVignette> enBas = <CoinVignette>[
    CoinVignette.basFin,
    CoinVignette.hautFin,
  ];

  test('devant le Coran, ou sans page : en bas, comme avant', () {
    expect(coins(null, const Size(390, 844)), enBas);
    expect(
      coins(page(1000, 1700, ratioFixe: false), const Size(390, 844)),
      enBas,
    );
  });

  test('devant un livre de classe, elle part de la bande vide du haut', () {
    for (final Size ecran in const <Size>[
      Size(390, 844),
      Size(430, 932),
      Size(375, 812),
    ]) {
      expect(
        coins(page(1000, 1700), ecran).first,
        CoinVignette.hautFin,
        reason: '$ecran',
      );
    }
  });

  test('les deux coins restent permis, au doigt', () {
    expect(
      coins(page(1000, 1700), const Size(390, 844)),
      unorderedEquals(enBas),
    );
  });

  test('une page couchee ne touche aucun coin : rien ne change', () {
    expect(coins(page(1600, 900), const Size(390, 844)), enBas);
  });
}
