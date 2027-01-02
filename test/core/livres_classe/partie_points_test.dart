// Les regles du jeu « Les points », sans l'ecran : ce que vaut chaque lettre
// selon ses points, et les lettres de chaque lecon, relues dans le livre.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';

import '../../support/livres_du_site.dart';

const ZonePoints _haut = ZonePoints.dessus, _bas = ZonePoints.dessous;
ZonePoints _autre(ZonePoints z) => z == _haut ? _bas : _haut;

/// Combien de points porte chaque lettre, et de quel cote : ce que tout maitre
/// ecrit au tableau, recopie ici a la main pour relire la mesure.
const Map<String, (int, ZonePoints)> _attendu = <String, (int, ZonePoints)>{
  'ب': (1, _bas),
  'ت': (2, _haut),
  'ث': (3, _haut),
  'ج': (1, _bas),
  'خ': (1, _haut),
  'ذ': (1, _haut),
  'ز': (1, _haut),
  'ش': (3, _haut),
  'ض': (1, _haut),
  'ظ': (1, _haut),
  'غ': (1, _haut),
  'ف': (1, _haut),
  'ق': (2, _haut),
  'ن': (1, _haut),
  'ي': (2, _bas),
};

/// La partie « Les lettres », a la taille [age].
LivreLu _lettres(AgeLivre age) {
  final PlanLivre plan = ReglageLivre(age: age).plan(LivreClasse.apprendre);
  final VoletLivre volet = plan.volets.firstWhere(
    (VoletLivre v) => v.partie == PartieLivre.lettres,
  );
  final SourceWeb source = volet.etat.ressource!.source as SourceWeb;
  return LivreLu.depuisJson(
    jsonDecode(utf8.decode(fichiersDuSite[source.chemin]!))
        as Map<String, Object?>,
  );
}

void main() {
  test('chaque lettre porte ses points, du bon cote', () {
    for (final MapEntry<String, FormeLettre> l in formesDesLettres.entries) {
      final (int n, ZonePoints z) = _attendu[l.key] ?? (0, _haut);
      expect(l.value.nombre, n, reason: l.key);
      if (n > 0) expect(l.value.zone, z, reason: l.key);
      // La police dessine ses points sous un cache ; sans point, pas de cache.
      expect(l.value.trous, n == 0 ? isEmpty : isNotEmpty, reason: l.key);
    }
    // Les vingt-huit lettres, et la hamza.
    expect(formesDesLettres, hasLength(29));
  });

  test('deux points ne se touchent jamais, le troisieme est plus loin', () {
    double loin((double, double) a, (double, double) b) =>
        (a.$1 - b.$1) * (a.$1 - b.$1) + (a.$2 - b.$2) * (a.$2 - b.$2);
    for (final MapEntry<String, FormeLettre> l in formesDesLettres.entries) {
      final FormeLettre f = l.value;
      for (int i = 0; i < f.nombre; i++) {
        final (double, double) p = f.place(f.zone, f.nombre, i);
        // Il est bien du cote ou l'eleve doit le poser.
        expect(p.$2 < f.seuil, f.zone == _haut, reason: l.key);
        for (int j = 0; j < i; j++) {
          expect(
            loin(p, f.place(f.zone, f.nombre, j)),
            greaterThan(4 * FormeLettre.rayon * FormeLettre.rayon),
            reason: l.key,
          );
        }
      }
    }
  });

  test('une lettre se ferme quand elle a ses points, pas avant', () {
    for (final MapEntry<String, (int, ZonePoints)> l in _attendu.entries) {
      final (int n, ZonePoints z) = l.value;
      final PartiePoints p = PartiePoints(<String>[l.key]);
      expect(p.total, n);
      for (int i = 0; i < n; i++) {
        expect(p.terminee, isFalse);
        expect(
          p.poser(p.libre!, 0, z),
          i == n - 1 ? VerdictLettre.juste : VerdictLettre.manque,
          reason: l.key,
        );
      }
      expect(p.finie(0), isTrue);
      expect(p.terminee, isTrue);
      expect(p.sue(0), isTrue);
      expect(p.prochaine, isNull);
      // Fermee : ses points ne bougent plus.
      p.rendre(0);
      expect(p.pose(0), isNotNull);
    }
  });

  test('du mauvais cote : jamais juste, et le point se rend', () {
    for (final MapEntry<String, (int, ZonePoints)> l in _attendu.entries) {
      final (int n, ZonePoints z) = l.value;
      final PartiePoints p = PartiePoints(<String>[l.key]);
      expect(
        p.poser(0, 0, _autre(z)),
        n == 1 ? VerdictLettre.place : VerdictLettre.autre,
        reason: l.key,
      );
      expect(p.finie(0), isFalse);
      p.rendre(0);
      expect(p.pose(0), isNull);
      expect(p.libre, 0);
    }
  });

  test('une lettre sans point : sue tant qu\'on ne lui en donne pas', () {
    final PartiePoints p = PartiePoints(<String>['ج', 'ح', 'ب']);
    expect(p.total, 2);
    expect(p.sue(1), isTrue);
    expect(p.poser(0, 1, _haut), VerdictLettre.sansPoint);
    p
      ..reprendre(1)
      ..rendre(0);
    expect(p.sue(1), isFalse);
    expect(p.prochaine, 0);
    expect(p.poser(0, 0, _bas), VerdictLettre.juste);
    expect(p.poser(1, 2, _bas), VerdictLettre.juste);
    expect(p.terminee, isTrue);
    expect(
      <bool>[for (int i = 0; i < 3; i++) p.sue(i)],
      <bool>[true, false, true],
    );
  });

  test('le jeu d\'une lecon : des lettres ecrites sur ses pages', () {
    Iterable<String> ecrits(List<OrdreDessin> ordres) sync* {
      for (final OrdreDessin o in ordres) {
        if (o is OrdreTexte) yield o.texte;
        if (o is OrdreGroupe) yield* ecrits(o.suite);
      }
    }

    for (final AgeLivre age in AgeLivre.values) {
      final LivreLu livre = _lettres(age);
      // L'ouverture, l'annonce et la fin d'un chapitre n'ont pas de jeu.
      final List<ChapitreLivre> toutes = livre.chapitres('');
      expect(
        toutes.map((ChapitreLivre c) => c.code).nonNulls.toSet(),
        lettresDuJeu.keys.toSet(),
        reason: age.name,
      );
      // Sur les pages de cette lecon, pas d'une autre : l'alphabet est entier
      // des la premiere, « deja montree » ne dirait rien.
      final Map<String, Set<String>> ecrites = <String, Set<String>>{};
      for (final PageLue page in livre.pages('')) {
        final String? code = toutes[page.lieu.chapitre - 1].code;
        if (code == null) continue;
        for (final String s in ecrits(page.ordres)) {
          (ecrites[code] ??= <String>{}).addAll(
            s.split('').where(formesDesLettres.containsKey),
          );
        }
      }
      for (final (String code, List<String> jeu) in <(String, List<String>)>[
        for (final String code in lettresDuJeu.keys)
          (code, lettresDeLaLecon(code)),
        for (final String code in <String>['L3', 'A'])
          for (int e = 0; e < etapesDuJeu(code).length; e++)
            (code, lettresDeLaLecon(code, e)),
      ]) {
        expect(jeu.toSet(), hasLength(3), reason: code);
        expect(ecrites[code], containsAll(jeu), reason: '${age.name}, $code');
        // Il y a au moins un point a remettre.
        expect(PartiePoints(jeu).total, greaterThan(0), reason: code);
      }
    }
    // Aucune lettre a points n'est oubliee.
    expect(
      lettresDuJeu.values.expand((String l) => l.split('')).toSet(),
      containsAll(<String>[
        for (final MapEntry<String, FormeLettre> l in formesDesLettres.entries)
          if (l.value.nombre > 0) l.key,
      ]),
    );
    // Une adresse tapee a la main ouvre le premier jeu.
    expect(lettresDeLaLecon('Z9'), lettresDeLaLecon('L1'));
    expect(lettresDeLaLecon(null), lettresDeLaLecon('L1'));
  });

  test('« toutes pareilles » : seulement quand c\'est vrai', () {
    for (final List<String> l in lettresDuJeu.values.map(
      (String s) => s.split(''),
    )) {
      if (!memeCorps(l)) continue;
      final Set<(double, double, double, double)> corps =
          <(double, double, double, double)>{
            for (final String x in l) formesDesLettres[x]!.corps,
          };
      expect(corps, hasLength(1), reason: l.join());
    }
    expect(memeCorps(<String>['ب', 'ت', 'ث']), isTrue);
    expect(memeCorps(<String>['ر', 'ز', 'ذ']), isFalse);
    expect(memeCorps(<String>['ن', 'ي', 'ب']), isFalse);
  });
}
