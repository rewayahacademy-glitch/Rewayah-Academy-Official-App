// La partie que l'enseignant montre : ce qui voyage jusqu'a la classe.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/partie_en_salle.dart';

const PartieEnSalle _partie = PartieEnSalle(
  support: 'livre',
  page: 7,
  lecon: 'L3',
  age: AgeLivre.adolescents,
  graine: 42,
);

PartieEnSalle? _parLeReseau(Map<String, Object?> json) =>
    PartieEnSalle.depuisJson(
      jsonDecode(jsonEncode(json)) as Map<String, Object?>,
    );

void main() {
  test('la partie arrive telle qu elle est partie', () {
    final PartieEnSalle p = _partie
        .rejouee(9)
        .avec(const GesteDeJeu(NomDuGeste.avancer, pas: 1))
        .avec(const GesteDeJeu(NomDuGeste.poser, pas: 2, valeurs: <int>[3, 1]));
    final PartieEnSalle r = _parLeReseau(p.json)!;
    expect(r.cle, p.cle);
    expect(r.cle, isNot(_partie.cle));
    expect(r.manche, 1);
    expect(r.gestes.map((GesteDeJeu g) => g.json), <List<int>>[
      <int>[0, 1],
      <int>[2, 2, 3, 1],
    ]);
    expect(r.estSur('livre', 7), isTrue);
    expect(r.estSur('livre', 8), isFalse);
  });

  test('rien, ou un geste que cette version ne connait pas : pas de jeu', () {
    expect(_parLeReseau(const <String, Object?>{}), isNull);
    expect(
      _parLeReseau(<String, Object?>{
        ..._partie.json,
        'gestes': <List<int>>[
          <int>[99, 0],
        ],
      }),
      isNull,
    );
  });

  test('le tirage est le meme partout', () {
    // Ecrit ici une fois : un navigateur et un telephone le refont.
    final HasardPartage h = HasardPartage(42);
    expect(<int>[for (int i = 0; i < 5; i++) h.nextInt(1000)], _attendu);
    List<int> melange(int graine) =>
        <int>[1, 2, 3, 4, 5, 6]..shuffle(HasardPartage(graine));
    expect(melange(7), melange(7));
  });
}

/// 43 * 48271^n mod (2^31 - 1), mod 1000.
final List<int> _attendu = <int>[
  for (int i = 0, e = 43; i < 5; i++)
    (e = (BigInt.from(e) * BigInt.from(48271) % BigInt.from(2147483647))
            .toInt()) %
        1000,
];
