// LIVRES-1 : le prechargement au bon moment. Jamais avant le premier ecran,
// jamais pendant un appel video, jamais en economie de donnees ; hors ligne
// ou en appel, relance plus tard.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/moteur_livres.dart';
import 'package:rewayah_academy/core/livres/prechargement_livres.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

class _Minuteur implements Timer {
  _Minuteur(this.duree, this.rappel);

  final Duration duree;
  final void Function() rappel;
  bool annule = false;

  @override
  void cancel() => annule = true;

  @override
  bool get isActive => !annule;

  @override
  int get tick => 0;
}

void main() {
  late List<_Minuteur> minuteurs;
  late int prechargements;
  late bool enAppel;
  late bool horsLigne;
  late bool economie;
  late DateTime? premierEcran;
  late DateTime maintenant;

  PrechargementLivres creer() => PrechargementLivres(
    precharger: () async {
      prechargements++;
      return true;
    },
    appelEnCours: () => enAppel,
    horsLigne: () => horsLigne,
    economieDonnees: () => economie,
    premierEcran: () => premierEcran,
    horloge: () => maintenant,
    attendreLibre: () async {},
    planifier: (Duration d, void Function() f) {
      final _Minuteur m = _Minuteur(d, f);
      minuteurs.add(m);
      return m;
    },
  );

  /// Declenche le dernier minuteur et laisse l'essai finir.
  Future<void> declencher() async {
    minuteurs.last.rappel();
    await pumpEventQueue();
  }

  setUp(() {
    minuteurs = <_Minuteur>[];
    prechargements = 0;
    enAppel = false;
    horsLigne = false;
    economie = false;
    premierEcran = null;
    maintenant = DateTime(2026, 11, 30, 17);
  });

  test('avant le premier ecran : rien ne part', () async {
    final PrechargementLivres p = creer()..avantSeance();
    expect(minuteurs, isEmpty);
    expect(await p.tenter(), DecisionPrechargement.avantPremierEcran);
    expect(prechargements, 0);
  });

  test(
    'seance prevue : apres le delai du premier ecran, une seule fois',
    () async {
      premierEcran = maintenant.subtract(const Duration(seconds: 3));
      final PrechargementLivres p = creer()..avantSeance();
      expect(minuteurs.single.duree, const Duration(seconds: 5));
      await declencher();
      expect(prechargements, 1);
      p.avantSeance();
      expect(minuteurs, hasLength(1), reason: 'deja fait : rien ne repart');
      expect(await p.tenter(), DecisionPrechargement.dejaFait);
    },
  );

  test(
    'pendant un appel video : rien ne part, relance apres l appel',
    () async {
      premierEcran = maintenant.subtract(const Duration(minutes: 5));
      enAppel = true;
      final PrechargementLivres p = creer()..avantSeance();
      await declencher();
      expect(prechargements, 0);
      expect(p.planifie, isTrue);
      expect(minuteurs.last.duree, const Duration(minutes: 1));

      await declencher();
      expect(prechargements, 0, reason: 'toujours en appel');

      enAppel = false;
      await declencher();
      expect(prechargements, 1);
      expect(p.planifie, isFalse);
    },
  );

  test('economie de donnees : rien ne part pendant la visite', () async {
    premierEcran = maintenant.subtract(const Duration(minutes: 5));
    economie = true;
    final PrechargementLivres p = creer()..avantSeance();
    await declencher();
    expect(prechargements, 0);
    expect(p.planifie, isFalse);
    p.avantSeance();
    expect(minuteurs, hasLength(1));
  });

  test('hors ligne : relance, au plus relancesMax fois', () async {
    premierEcran = maintenant.subtract(const Duration(minutes: 5));
    horsLigne = true;
    final PrechargementLivres p = creer()..avantSeance();
    for (int i = 0; i < p.relancesMax + 5 && p.planifie; i++) {
      await declencher();
    }
    expect(prechargements, 0);
    expect(minuteurs, hasLength(p.relancesMax + 1));
    expect(p.planifie, isFalse);
  });

  test('arreter annule l essai planifie', () {
    premierEcran = maintenant;
    final PrechargementLivres p = creer()..avantSeance();
    p.arreter();
    expect(minuteurs.single.annule, isTrue);
    expect(p.planifie, isFalse);
  });

  test('un appel video, c est de la connexion a la sortie', () {
    expect(EtatSalle.values.where(estEnAppel).toSet(), <EtatSalle>{
      EtatSalle.connexion,
      EtatSalle.connecte,
      EtatSalle.instable,
      EtatSalle.reconnexion,
      EtatSalle.retabli,
    });
  });
}
