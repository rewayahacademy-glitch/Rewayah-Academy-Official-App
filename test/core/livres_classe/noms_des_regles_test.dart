// Les neuf noms arabes des regles (directeur, 23/12/2026 : « ces noms sont-ils
// justes ? » « Oui, tous »), relus la ou l'application les montre : sur les pages
// des livres, dans les trois tailles, et dans la feuille de l'enseignant.
//
// Une liste fermee (`outils/supports-classe/noms-des-regles.json`), copiee des
// sources d'alors sans un signe change ; `noms_regles.py source` l'y compare.
// Ici : chaque nom servi est celui de la liste, unite par unite ; a cote d'un
// titre francais ; jamais dans une ligne numerotee, une revision, un petit texte
// (pilote, 24/12/2026).

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';

/// Une place : la partie, le code de la lecon, et la ligne de son petit titre (0 :
/// a cote du titre de la lecon).
typedef _Place = ({PartieLivre partie, String code, int ligne});

typedef _Nom = ({String nom, String francais, List<_Place> places});

Map<String, Object?> _objet(String chemin) =>
    jsonDecode(File(chemin).readAsStringSync()) as Map<String, Object?>;

final Map<String, Object?> _liste = _objet(
  'outils/supports-classe/noms-des-regles.json',
);

final List<_Nom> _noms = <_Nom>[
  for (final Object? n in _liste['noms']! as List<Object?>)
    if (n case <String, Object?>{
      'nom': final String nom,
      'francais': final String francais,
      'ici': final List<Object?> ici,
    })
      (
        nom: nom,
        francais: francais,
        places: <_Place>[
          for (final Object? p in ici)
            if (p case <Object?>[
              final String partie,
              final String code,
              final int ligne,
            ])
              (
                partie: PartieLivre.values.byName(partie),
                code: code,
                ligne: ligne,
              ),
        ],
      ),
];

const List<PartieLivre> _parties = <PartieLivre>[
  PartieLivre.lettres,
  PartieLivre.voyelles,
  PartieLivre.lecture,
  PartieLivre.sourates,
];

String _chemin(RessourceLivre r) => 'web/${(r.source as SourceWeb).chemin}';

/// Les textes d'une page, groupes compris.
Iterable<OrdreTexte> _textes(List<OrdreDessin> ordres) sync* {
  for (final OrdreDessin o in ordres) {
    switch (o) {
      case OrdreTexte():
        yield o;
      case OrdreGroupe(:final List<OrdreDessin> suite):
        yield* _textes(suite);
      case OrdreEau() || OrdreForme() || OrdreRect() || OrdreRond():
      case OrdreTrace():
        break;
    }
  }
}

final RegExp _arabe = RegExp('[\u0600-\u06FF\u08A0-\u08FF]');

/// Le texte, ses espaces insecables lues comme des espaces.
String _simples(String texte) => texte.replaceAll('\u00A0', ' ');

void main() {
  test('la liste : neuf noms, ceux que le directeur a valides', () {
    expect(_noms, hasLength(9));
    expect(<String>{for (final _Nom n in _noms) n.nom}, hasLength(9));
    expect(
      sha256
          .convert(
            utf8.encode(<String>[for (final _Nom n in _noms) n.nom].join('\n')),
          )
          .toString(),
      '2ed49e66a1a4cf5b985ef9c2ccfe05ab66bf57dfe0c77dc9f42be228ff4d23e1',
    );
    expect(_liste['empreinte'], startsWith('2ed49e66a1a4cf5b'));
  });

  for (final AgeLivre age in AgeLivre.values) {
    test('${age.name} : chaque nom a sa place, et nulle part ailleurs', () {
      final Set<(_Place, String)> vus = <(_Place, String)>{};
      for (final PartieLivre partie in _parties) {
        final LivreLu lu = LivreLu.depuisJson(
          _objet(
            _chemin(
              fichiersLivresClasse['${partie.name}-${age.name}']!.ressource!,
            ),
          ),
        );
        final List<ChapitreLivre> table = lu.chapitres('');
        for (final PageLue page in lu.pages('')) {
          final ChapitreLivre lecon = table[page.lieu.chapitre - 1];
          final List<OrdreTexte> textes = _textes(page.ordres).toList();
          final String ou = '${partie.name}, ${lecon.code}';
          final Set<String> ici = <String>{};
          for (final OrdreTexte o in textes) {
            final _Nom? n = _noms
                .where((_Nom n) => o.texte.contains(n.nom))
                .firstOrNull;
            if (n == null) continue;
            // Le nom seul, unite par unite, sans un trait allonge.
            expect(o.texte.codeUnits, n.nom.codeUnits, reason: ou);
            expect(o.traits, isEmpty, reason: ou);
            expect(ici.add(n.nom), isTrue, reason: '$ou : deux fois ${n.nom}');
            // Dans l'ecriture de tous les jours : son ya final a ses points.
            expect(
              lu.polices[lu.styles[o.style].police],
              'Taha',
              reason: '$ou : ${n.nom}',
            );
            // A une place de la liste : une lecon ou une regle, jamais une
            // revision ni un petit texte ; la page porte sa ligne, ou la suite.
            final _Place place = n.places.singleWhere(
              (_Place p) => p.partie == partie && p.code == lecon.code,
              orElse: () => fail('$ou : ${n.nom} n a rien a faire la'),
            );
            expect(place.code, matches(RegExp(r'^[LN]\d+$')));
            if (place.ligne == 0) {
              expect(page.lieu.debut, 1, reason: '$ou : ${n.nom}');
            } else {
              expect(
                page.lieu.fin,
                greaterThanOrEqualTo(place.ligne),
                reason: '$ou : ${n.nom}',
              );
            }
            if (page.lieu.debut <= 1 ||
                (page.lieu.debut <= place.ligne &&
                    place.ligne <= page.lieu.fin)) {
              vus.add((place, n.nom));
            }
            // A cote d'un titre francais : celui de la lecon, juste dessous ;
            // ou un petit titre, sur la meme ligne.
            final Iterable<OrdreTexte> voisins = textes.where(
              (OrdreTexte x) =>
                  !x.texte.contains(_arabe) &&
                  x.texte.length > 5 &&
                  (place.ligne == 0
                      ? x.ancre.dy > o.ancre.dy &&
                            x.ancre.dy - o.ancre.dy < 60 &&
                            lecon.titre.startsWith(x.texte.split(' · ').first)
                      : (x.ancre.dy - o.ancre.dy).abs() < 6 &&
                            x.ancre.dx < o.ancre.dx),
            );
            expect(voisins, hasLength(1), reason: '$ou : ${n.nom}');
          }
          // Une ligne numerotee ne porte aucun nom : ils sont tous a leur place
          // de titre, et la page n'en montre pas d'autre.
          final int attendus = _noms
              .where(
                (_Nom n) => n.places.any(
                  (_Place p) =>
                      p.partie == partie &&
                      p.code == lecon.code &&
                      (p.ligne == 0
                          ? page.lieu.debut == 1
                          : page.lieu.debut <= p.ligne &&
                                p.ligne <= page.lieu.fin),
                ),
              )
              .length;
          expect(ici.length, greaterThanOrEqualTo(attendus), reason: ou);
        }
      }
      // Les onze places de la liste, toutes vues.
      expect(vus, <(_Place, String)>{
        for (final _Nom n in _noms)
          for (final _Place p in n.places) (p, n.nom),
      });
      expect(vus, hasLength(11));
    });
  }

  test('la feuille « A dire » : le meme nom, apres son nom francais', () {
    final FeuilleEnseignant feuille = FeuilleEnseignant.depuisJson(
      _objet(_chemin(feuilleEnseignantClasse)),
    );
    int places = 0;
    for (final _Nom n in _noms) {
      for (final _Place p in n.places) {
        expect(
          <String>[
            for (final RemarqueEnseignant r in feuille.ici(p.partie, p.code))
              for (final String note in r.notes)
                if (_simples(note).contains('« ${n.francais} », ${n.nom}'))
                  note,
          ],
          hasLength(1),
          reason: '${p.partie.name}, ${p.code} : ${n.nom}',
        );
        places++;
      }
    }
    // Et nulle part ailleurs.
    final String tout = <String>[
      for (final PartieLivre p in PartieLivre.values)
        for (final RemarqueEnseignant r in feuille.de(p)) ...<String>[
          r.titre,
          ...r.notes,
        ],
    ].join('\n');
    expect(
      _noms
          .map((_Nom n) => n.nom.allMatches(tout).length)
          .reduce((int a, int b) => a + b),
      places,
    );
  });
}
