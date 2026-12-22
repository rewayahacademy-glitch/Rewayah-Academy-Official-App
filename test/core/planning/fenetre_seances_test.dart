// Une liste de seances demande le passe recent et tout le futur : le cours du
// jour s'affiche meme apres des centaines de cours. L'historique se lit par
// pages, du plus recent au plus ancien.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/planning/fenetre_seances.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';

/// Le plafond de lignes d'une reponse du serveur.
const int _plafondServeur = 1000;

final DateTime _maintenant = DateTime.utc(2027, 6, 1, 12);

/// 1 200 seances passees, une par jour, puis celle d'aujourd'hui et la suivante.
final List<Map<String, dynamic>> _base = <Map<String, dynamic>>[
  for (int j = 1200; j >= -1; j--)
    <String, dynamic>{
      'session_id': 's${j.toString().padLeft(5, '0')}',
      'started_at': _maintenant
          .subtract(Duration(days: j))
          .add(const Duration(hours: 1))
          .toIso8601String(),
    },
];

/// Le serveur : trie, coupe a son plafond, compte ses lignes.
class _Serveur {
  int requetes = 0;
  int lignes = 0;

  Future<List<Map<String, dynamic>>> rendre(
    Iterable<Map<String, dynamic>> source,
    int de,
    int a,
  ) async {
    requetes++;
    final List<Map<String, dynamic>> page = source
        .skip(de)
        .take(a - de + 1)
        .take(_plafondServeur)
        .toList();
    lignes += page.length;
    return page;
  }
}

Seance _seance(String id, DateTime debut, {StatutSeance? statut}) => Seance(
  id: id,
  eleveId: 'e1',
  elevePrenom: 'Yasmine',
  eleveIdentifiant: 'RA-1',
  enseignantId: 'p1',
  enseignantPrenom: 'Omar',
  enseignantIdentifiant: 'RA-2',
  debut: debut,
  fin: debut.add(const Duration(hours: 1)),
  statut: statut ?? StatutSeance.terminee,
);

void main() {
  test(
    'sans fenetre, le plafond du serveur perdait le cours du jour',
    () async {
      final _Serveur serveur = _Serveur();
      final List<Map<String, dynamic>> lues = await serveur.rendre(
        _base,
        0,
        1 << 30,
      );
      expect(lues, hasLength(_plafondServeur));
      expect(
        lues.any((Map<String, dynamic> l) => l['session_id'] == 's00000'),
        isFalse,
      );
    },
  );

  test(
    'avec la fenetre, le cours du jour est la, en moins de 100 lignes',
    () async {
      final _Serveur serveur = _Serveur();
      final String depuis = debutFenetreSeances(_maintenant).toIso8601String();
      final List<Map<String, dynamic>> lues = await lireParPages(
        (int de, int a) => serveur.rendre(
          _base.where(
            (Map<String, dynamic> l) =>
                (l['started_at'] as String).compareTo(depuis) >= 0,
          ),
          de,
          a,
        ),
      );
      final Set<Object?> ids = <Object?>{
        for (final Map<String, dynamic> l in lues) l['session_id'],
      };
      expect(ids, containsAll(<String>['s00000', 's000-1']));
      expect(serveur.lignes, lessThan(100));
      expect(serveur.requetes, 1);
    },
  );

  test('un tres long futur se lit en entier, page par page', () async {
    final _Serveur serveur = _Serveur();
    final List<Map<String, dynamic>> lues = await lireParPages(
      (int de, int a) => serveur.rendre(_base, de, a),
    );
    expect(lues, hasLength(_base.length));
    expect(taillePageSeances, lessThan(_plafondServeur));
  });

  test('un historique s arrete au nombre de pages demande', () async {
    final _Serveur serveur = _Serveur();
    final List<Map<String, dynamic>> lues = await lireParPages(
      (int de, int a) => serveur.rendre(_base.reversed, de, a),
      taille: 200,
      pagesMax: 2,
    );
    expect(lues, hasLength(400));
    expect(serveur.requetes, 2);
    expect(lues.first['session_id'], 's000-1');
  });

  group('les seances de la famille', () {
    final Seance recente = _seance(
      'r',
      _maintenant.add(const Duration(days: 2)),
      statut: StatutSeance.planifiee,
    );
    final Seance ancienne = _seance(
      'a',
      _maintenant.subtract(const Duration(days: 90)),
    );
    int historiques = 0;
    SeancesFamilleDepuisPlanning port(List<Seance> fenetre) =>
        SeancesFamilleDepuisPlanning(
          lireSeances: () async => fenetre,
          lireHistorique: () async {
            historiques++;
            return <Seance>[recente, ancienne];
          },
          horlogeAppareilUtc: () => _maintenant,
        );
    setUp(() => historiques = 0);

    test('la prochaine ne lit jamais l historique', () async {
      final SeanceFamille? s = await port(<Seance>[recente]).prochaine('e1');
      expect(s?.seanceId, 'r');
      expect(historiques, 0);
    });

    test(
      'la derniere d un eleve en pause se retrouve dans l historique',
      () async {
        final SeanceFamille? s = await port(<Seance>[recente]).derniere('e1');
        expect(s?.seanceId, 'a');
        expect(historiques, 1);
      },
    );

    test(
      'l historique reunit les deux, sans doublon, le plus recent d abord',
      () async {
        final List<SeanceFamille> h = await port(<Seance>[recente])
            .historique(eleveId: 'e1');
        expect(h.map((SeanceFamille s) => s.seanceId), <String>['r', 'a']);
      },
    );

    test('une seance ancienne s ouvre par son identifiant', () async {
      final SeanceFamille? s = await port(<Seance>[recente]).seance('a');
      expect(s?.seanceId, 'a');
    });
  });
}
