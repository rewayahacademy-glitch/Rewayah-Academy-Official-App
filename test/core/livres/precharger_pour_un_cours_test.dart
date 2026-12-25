// Avant un cours, l'appareil recoit les livres que la personne lit, et le Coran
// (idee H, pilote, 24/12/2026 : « les pages du prochain cours seulement, jamais
// un telephone rempli »).

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/moteur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';

import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

/// Une place dans [livre], a la partie [partie].
PlaceLecture _place(LivreClasse livre, PartieLivre partie) => PlaceLecture(
  ressource: livre.ressourceId,
  le: DateTime.utc(2026, 12, 24),
  endroit: PlaceLivre(
    partie: partie,
    pages: partie.name,
    page: 1,
    lieu: const LieuLivre(1),
  ).garde,
);

/// Le nom du fichier, sans son empreinte.
String _nom(RessourceLivre r) => (r.source as SourceWeb).chemin
    .split('/')
    .last
    .replaceFirst(RegExp(r'-[0-9a-f]{8}\.json$'), '');

Set<String> _noms(LectureDe lecture) =>
    fichiersEnCours(<LectureDe>[lecture]).map(_nom).toSet();

void main() {
  final LectureDe bilal = LectureDe(
    mode: const ReglageLivre(age: AgeLivre.adolescents).garde,
    places: placesDe(<PlaceLecture>[
      _place(LivreClasse.apprendre, PartieLivre.lettres),
    ]),
  );
  final LectureDe aicha = LectureDe(
    id: 'aicha',
    age: 'enfants',
    femme: true,
    places: placesDe(<PlaceLecture>[
      _place(LivreClasse.priere, PartieLivre.priere),
    ]),
  );

  group('les livres en cours', () {
    test('la partie ou l on en est, dans sa taille, et celle d apres', () {
      final Set<String> noms = _noms(bilal);
      expect(noms, hasLength(2));
      expect(noms.first, 'classe-lettres-adolescents');
      expect(noms.last, endsWith('-adolescents'));
      expect(noms, isNot(contains('classe-sourates-adolescents')));
    });

    test('la derniere partie : elle seule', () {
      expect(
        _noms(
          LectureDe(
            places: placesDe(<PlaceLecture>[
              _place(LivreClasse.apprendre, PartieLivre.sourates),
            ]),
          ),
        ),
        <String>{'classe-sourates-enfants'},
      );
    });

    test('un livre dessine, dans les dessins de l enfant', () {
      expect(_noms(aicha), <String>{'classe-priere-enfants-f'});
    });

    test('rien pour un livre jamais ouvert, pour le Coran ou un document', () {
      expect(_noms(const LectureDe()), isEmpty);
      expect(
        _noms(
          LectureDe(
            places: placesDe(<PlaceLecture>[
              PlaceLecture(
                ressource: ressourceCoran,
                le: DateTime.utc(2026),
                sourate: 78,
                verset: 1,
              ),
              PlaceLecture(ressource: 'un-pdf', le: DateTime.utc(2026)),
            ]),
          ),
        ),
        isEmpty,
      );
    });

    test('tous les livres ouverts, a tout age : moins de deux megaoctets', () {
      for (final AgeLivre age in AgeLivre.values) {
        final int octets = fichiersEnCours(<LectureDe>[
          LectureDe(
            age: age.name,
            places: placesDe(<PlaceLecture>[
              for (final LivreClasse l in LivreClasse.values)
                _place(l, l.parties.first),
            ]),
          ),
        ]).fold(0, (int n, RessourceLivre r) => n + r.taille);
        expect(octets, lessThan(2 * 1024 * 1024), reason: age.name);
      }
    });
  });

  group('avant un cours', () {
    late List<String> demandes;
    late Set<String> manquent;

    Future<bool> precharger({required FauxMaLecture compte}) {
      final LectureWeb site = lectureDuSite();
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          ...lecteurConnecte(
            compte: compte,
            appareil: StockagePreferencesMemoire(),
          ),
          chargeurLivresProvider.overrideWithValue(
            ChargeurLivres(
              depot: DepotLivresMemoire(),
              lireWeb: (String chemin) {
                demandes.add(chemin.split('/').last);
                return manquent.any(chemin.contains)
                    ? Future<Uint8List>.error(StateError('reseau coupe'))
                    : site(chemin);
              },
            ),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c.read(Provider<Future<bool>>(prechargerPourUnCours));
    }

    setUp(() {
      demandes = <String>[];
      manquent = <String>{};
    });

    List<String> livres() => <String>[
      for (final String d in demandes)
        if (d.startsWith('classe-')) d,
    ];

    test('ses livres et ceux de ses enfants, puis le Coran', () async {
      expect(
        await precharger(
          compte: FauxMaLecture(moi: bilal, enfants: <LectureDe>[aicha]),
        ),
        isTrue,
      );
      expect(livres(), hasLength(3));
      expect(demandes.take(3), livres());
      expect(livres().last, startsWith('classe-priere-enfants-f'));
      expect(demandes.where((String d) => d.startsWith('tanzil-')), isNotEmpty);
    });

    test(
      'un fichier qui manque : le reste vient, et il se redemandera',
      () async {
        manquent = <String>{'classe-lettres-'};
        expect(await precharger(compte: FauxMaLecture(moi: bilal)), isFalse);
        expect(livres(), hasLength(2));
        expect(
          demandes.where((String d) => d.startsWith('madina15-')),
          isNotEmpty,
        );
      },
    );

    test('le compte ne repond pas : le Coran vient quand meme', () async {
      final FauxMaLecture muet = FauxMaLecture()..panne = true;
      expect(await precharger(compte: muet), isTrue);
      expect(livres(), isEmpty);
      expect(demandes, isNotEmpty);
    });
  });
}
