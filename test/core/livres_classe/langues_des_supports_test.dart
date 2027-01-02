// Les supports dans la langue de chacun (directeur, 01/01/2027 : « la traduction
// effective des supports, actuellement tout est en français, et rien ne suit la
// langue de l'app »). Chaque page existe en francais et dans les autres langues :
// le meme numero, les memes paroles arabes a la meme place ; en salle, chacun
// lit sa langue et le pointeur montre le meme endroit.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show RRect;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/moteur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lignes_page.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/livres_classe_providers.dart';
import 'package:rewayah_academy/core/livres_classe/mots_des_livres.dart';

File _fichier(RessourceLivre r) =>
    File('web/${(r.source as SourceWeb).chemin}');

Map<String, Object?> _json(RessourceLivre r) =>
    jsonDecode(_fichier(r).readAsStringSync()) as Map<String, Object?>;

/// Les textes d'une page, et ceux de ses groupes, avec la police de chacun.
List<(String police, OrdreTexte ordre)> _textes(LivreLu l, PageLue page) {
  final List<(String, OrdreTexte)> lus = <(String, OrdreTexte)>[];
  void lire(List<OrdreDessin> ordres) {
    for (final OrdreDessin o in ordres) {
      if (o is OrdreGroupe) lire(o.suite);
      if (o is OrdreTexte) {
        lus.add((l.polices[l.styles[o.style].police], o));
      }
    }
  }

  lire(page.ordres);
  return lus;
}

/// Les paroles du Coran, et les mots a lire, signe pour signe. En arabe, les
/// phrases de l'academie ont la meme ecriture que les mots a lire : on compare
/// alors ce qui est commun ([_reste]).
Iterable<OrdreTexte> _paroles(LivreLu l, PageLue page) => <OrdreTexte>[
  for (final (String police, OrdreTexte o) in _textes(l, page))
    if (police == 'UthmanicHafs' || police == 'Taha') o,
];

/// Les mots du Coran d'une page, dans l'ordre.
List<String> _coran(LivreLu l, PageLue page) => <String>[
  for (final (String police, OrdreTexte o) in _textes(l, page))
    if (police == 'UthmanicHafs') o.texte,
];

/// Les mots a lire d'une page, hors ceux qui se lisent dans une phrase.
List<String> _mots(LivreLu l, PageLue page) => <String>[
  for (final OrdreTexte o in _paroles(l, page))
    // « ﷺ » suit une phrase de l'academie, ecrite autrement dans chaque langue :
    // « خمسة عشر حديثا » ne nomme pas le Prophete, la francaise le nomme.
    if (!const <String>{'ي', 'ب', 'ﷺ'}.contains(o.texte)) o.texte,
];

/// Ce que [a] a de plus que [b].
List<String> _reste(List<String> a, List<String> b) {
  final List<String> r = <String>[...a];
  b.forEach(r.remove);
  return r;
}

/// Une parole, et sa place sur la page.
String _place(OrdreTexte o) =>
    '${o.texte} @${o.ancre.dx.round()},${o.ancre.dy.round()}';

/// Ce qui se lit dans une phrase de l'academie, donc bouge avec elle : ﷺ, une
/// lettre nommee ; et, en arabe, ou les phrases vont de droite a gauche, le nom
/// d'une regle a cote de son titre, et la parole courte ecrite a cote de sa
/// phrase (« Sans lever les mains, on dit : », « A une femme, on dit : »).
bool _dansUnePhrase(OrdreTexte o, String langue) =>
    const <String>{'ﷺ', 'ي', 'ب', '۩'}.contains(o.texte) ||
    langue == 'ar' &&
        (_nomsDesRegles.contains(o.texte) || _paroleCourte.contains(o.texte));

const Set<String> _paroleCourte = <String>{
  'أَكْبَرُ',
  'اللَّهُ',
  'اللَّهُ',
  'جَزَاكِ',
  'خَيْرًا',
  'يَرْحَمُكِ',
};

final Set<String> _nomsDesRegles = <String>{
  for (final Object? n
      in (jsonDecode(
            File('outils/supports-classe/noms-des-regles.json')
                .readAsStringSync(),
          ) as Map<String, Object?>)['noms']!
          as List<Object?>)
    (n! as Map<String, Object?>)['nom']! as String,
};

/// Les phrases de l'academie : tout ce qui n'est ni une parole, ni un nombre.
Iterable<String> _phrases(LivreLu l, PageLue page) => <String>[
  for (final (String police, OrdreTexte o) in _textes(l, page))
    if (police != 'UthmanicHafs' && police != 'Taha') o.texte,
];

/// Un depot en panne pour certains fichiers.
class _Chargeur extends ChargeurLivres {
  _Chargeur({this.coupes = const <String>{}, this.gardes = const <String>{}})
    : super(depot: DepotLivresMemoire());

  final Set<String> coupes;
  final Set<String> gardes;
  final List<String> demandes = <String>[];

  @override
  Future<Uint8List> obtenir(RessourceLivre ressource) async {
    demandes.add(ressource.id);
    if (coupes.contains(ressource.id)) {
      throw const EchecLivre(MotifEchecLivre.reseau, 'coupe');
    }
    return _fichier(ressource).readAsBytesSync();
  }

  @override
  Future<bool> estGardee(RessourceLivre ressource) async =>
      gardes.contains(ressource.id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('chaque livre, dans chaque langue', () {
    for (final MapEntry<String, FichierLivre> e
        in fichiersLivresClasse.entries) {
      final String nom = e.key;
      test(nom, () {
        final LivreLu fr = LivreLu.depuisJson(_json(e.value.ressource!));
        for (final String langue in autresLanguesDesLivres) {
          final RessourceLivre r = ressourceDuLivre(nom, langue);
          final String ou = '$nom, $langue';
          expect(r.id, 'classe/$nom-$langue', reason: ou);
          final List<int> octets = _fichier(r).readAsBytesSync();
          expect(octets.length, r.taille, reason: ou);
          expect(sha256.convert(octets).toString(), r.empreinte, reason: ou);

          final Map<String, Object?> j = _json(r);
          expect(j['langue'], langue, reason: ou);
          final LivreLu lu = LivreLu.depuisJson(j);
          for (final String version
              in nom.split('-').length == 3
                  ? const <String>['fr', 'fr-lecture']
                  : const <String>['']) {
            expect(
              lu.chapitres(version).length,
              fr.chapitres(version).length,
              reason: ou,
            );
            for (int i = 1; i <= e.value.pages; i++) {
              final PageLue a = fr.page(version, i), b = lu.page(version, i);
              final String page = '$ou, page $i';
              expect(
                (b.lieu.chapitre, b.lieu.debut, b.lieu.fin),
                (a.lieu.chapitre, a.lieu.debut, a.lieu.fin),
                reason: page,
              );
              expect(_coran(lu, b), _coran(fr, a), reason: page);
              // Pas une parole en moins ; en plus, rien en anglais, et en arabe
              // les seules phrases de l'academie.
              expect(_reste(_mots(fr, a), _mots(lu, b)), isEmpty, reason: page);
              if (langue == 'en') {
                expect(
                  _reste(_mots(lu, b), _mots(fr, a)),
                  isEmpty,
                  reason: page,
                );
              }
              // Une ligne, un verset se montrent au meme endroit dans chaque
              // langue : la marque de l'enseignant tombe sur les memes mots.
              // (Une annonce n'a ni l'un ni l'autre.)
              if (version.isEmpty) {
                final PageALire ici = PageALire.de(lu, version, b);
                final PageALire la = PageALire.de(fr, version, a);
                if (la.lignes.isNotEmpty || la.versets.isNotEmpty) {
                  expect(
                    <String>[for (final RRect r in ici.lignes) '$r'],
                    <String>[for (final RRect r in la.lignes) '$r'],
                    reason: page,
                  );
                  expect(
                    <String>[
                      for (final VersetLu v in ici.versets)
                        '${v.numero} ${v.mots} ${v.bandes}',
                    ],
                    <String>[
                      for (final VersetLu v in la.versets)
                        '${v.numero} ${v.mots} ${v.bandes}',
                    ],
                    reason: page,
                  );
                }
              }
              final Set<String> places = <String>{
                for (final OrdreTexte o in _paroles(lu, b)) _place(o),
              };
              expect(
                <String>[
                  for (final OrdreTexte o in _paroles(fr, a))
                    if (!_dansUnePhrase(o, langue) &&
                        !places.contains(_place(o)))
                      _place(o),
                ],
                isEmpty,
                reason: page,
              );
              for (final String p in _phrases(lu, b)) {
                expect(
                  p,
                  isNot(
                    matches(
                      // Ce qu'une phrase restee en francais montrerait :
                      // l'espagnol ecrit « é », le portugais « é, ê, ç, à ».
                      switch (langue) {
                        'ar' => RegExp(r'[A-Za-z]{3}'),
                        'es' => RegExp(r'[èêëçàùœ]'),
                        'pt' => RegExp(r'[èëùœ]'),
                        _ => RegExp(r'[éèêëçàùœ«»]'),
                      },
                    ),
                  ),
                  reason: page,
                );
              }
            }
          }
        }
      });
    }
  });

  test('la feuille « A dire » : les memes endroits et autant de remarques dans '
      'chaque langue', () {
    final FeuilleEnseignant fr = FeuilleEnseignant.depuisJson(
      _json(feuilleEnseignantClasse),
    );
    expect(
      feuilleEnseignantAutresLangues.keys.toSet(),
      autresLanguesDesLivres.toSet(),
    );
    for (final MapEntry<String, RessourceLivre> e
        in feuilleEnseignantAutresLangues.entries) {
      final List<int> octets = _fichier(e.value).readAsBytesSync();
      expect(octets.length, e.value.taille);
      expect(sha256.convert(octets).toString(), e.value.empreinte);
      final FeuilleEnseignant f = FeuilleEnseignant.depuisJson(_json(e.value));
      for (final PartieLivre p in PartieLivre.values) {
        List<(String, int)> resume(FeuilleEnseignant x) => <(String, int)>[
          for (final RemarqueEnseignant r in x.de(p))
            (r.endroits.join(','), r.notes.length),
        ];
        expect(resume(f), resume(fr), reason: '${e.key}, ${p.name}');
      }
    }
  });

  group('la langue de l application', () {
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    ProviderContainer boite(_Chargeur c) {
      final ProviderContainer boite = ProviderContainer(
        overrides: <Override>[chargeurLivresProvider.overrideWithValue(c)],
      );
      addTearDown(boite.dispose);
      return boite;
    }

    test('un livre ouvert change de langue avec elle, sans rouvrir', () async {
      await LocaleSettings.setLocale(AppLocale.fr);
      final _Chargeur c = _Chargeur();
      final ProviderContainer b = boite(c);
      b
        ..listen(livreLuProvider('priere-adultes-h'), (_, _) {})
        ..listen(feuilleEnseignantProvider, (_, _) {});
      await b.read(livreLuProvider('priere-adultes-h').future);
      await b.read(feuilleEnseignantProvider.future);
      expect(
        c.demandes,
        unorderedEquals(<String>['classe/priere-adultes-h', 'classe/a-dire']),
      );

      c.demandes.clear();
      await LocaleSettings.setLocale(AppLocale.en);
      await pumpEventQueue();
      final LivreLu en = await b.read(
        livreLuProvider('priere-adultes-h').future,
      );
      await b.read(feuilleEnseignantProvider.future);
      // Une seule langue a la fois : rien d'autre n'est demande.
      expect(
        c.demandes,
        unorderedEquals(<String>[
          'classe/priere-adultes-h-en',
          'classe/a-dire-en',
        ]),
      );
      expect(en.chapitres('fr').first.titre, isNot(contains('Partie')));
    });

    test('sans reseau, la page deja sur l appareil en francais sert ; sans '
        'elle, l echec se dit', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      const Set<String> coupes = <String>{'classe/lettres-enfants-en'};
      final LivreLu lu = await boite(
        _Chargeur(
          coupes: coupes,
          gardes: const <String>{'classe/lettres-enfants'},
        ),
      ).read(livreLuProvider('lettres-enfants').future);
      expect(lu.page('', 1).ordres, isNotEmpty);
      await expectLater(
        boite(_Chargeur(coupes: coupes))
            .read(livreLuProvider('lettres-enfants').future),
        throwsA(isA<EchecLivre>()),
      );
    });
  });
}
