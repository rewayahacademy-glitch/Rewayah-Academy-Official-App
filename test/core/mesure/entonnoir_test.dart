// L'envoi d'une etape ne porte aucune donnee personnelle, ne bloque jamais, ne
// montre jamais d'erreur ; la liste blanche du client est celle de la
// migration.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/mesure/entonnoir.dart';
import 'package:rewayah_academy/core/mesure/entonnoir_lecture.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart';

class _Appels {
  final List<(String, Map<String, dynamic>)> liste =
      <(String, Map<String, dynamic>)>[];
  Object? echec;

  Future<Object?> appel(String f, Map<String, dynamic> p) {
    liste.add((f, p));
    if (echec != null) return Future<Object?>.error(echec!);
    return Future<Object?>.value(true);
  }
}

EntonnoirServeur _port(
  _Appels a, {
  Map<String, String>? memoire,
  bool integre = false,
  String langue = 'fr',
  Duration delai = const Duration(seconds: 10),
}) {
  final Map<String, String> m = memoire ?? <String, String>{};
  return EntonnoirServeur(
    appel: a.appel,
    lire: (String c) => m[c],
    ecrire: (String c, String v) => m[c] = v,
    integre: () => integre,
    langue: () => langue,
    delai: delai,
  );
}

void main() {
  group('l\'envoi', () {
    test(
      'ne porte que l\'etape, la visite, le navigateur et la langue',
      () async {
        final _Appels a = _Appels();
        _port(a, integre: true, langue: 'ar').noter(EtapesEntonnoir.accueilVue);
        await Future<void>.delayed(Duration.zero);
        expect(a.liste, hasLength(1));
        expect(a.liste.single.$1, 'inscription_etape_noter');
        final Map<String, dynamic> p = a.liste.single.$2;
        expect(p.keys.toSet(), <String>{
          'p_etape',
          'p_visite',
          'p_integre',
          'p_langue',
        });
        expect(p['p_etape'], 'accueil_vue');
        expect(p['p_integre'], isTrue);
        expect(p['p_langue'], 'ar');
        expect(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
          ).hasMatch(p['p_visite'] as String),
          isTrue,
        );
      },
    );

    test(
      'la visite est tiree une fois, gardee sur l\'appareil, reprise ensuite',
      () async {
        final Map<String, String> memoire = <String, String>{};
        final _Appels a = _Appels();
        final EntonnoirServeur premier = _port(a, memoire: memoire)
          ..noter(EtapesEntonnoir.accueilVue)
          ..noter(EtapesEntonnoir.modeCourriel);
        await Future<void>.delayed(Duration.zero);
        expect(a.liste, hasLength(2));
        expect(a.liste[0].$2['p_visite'], a.liste[1].$2['p_visite']);
        expect(memoire[cleVisiteEntonnoir], a.liste[0].$2['p_visite']);
        expect(premier.visite(), a.liste[0].$2['p_visite']);
        // Un autre lancement sur le meme appareil : la meme visite.
        final _Appels b = _Appels();
        _port(b, memoire: memoire).noter(EtapesEntonnoir.codeSaisi);
        await Future<void>.delayed(Duration.zero);
        expect(b.liste.single.$2['p_visite'], a.liste[0].$2['p_visite']);
      },
    );

    test('un identifiant mal forme est remplace, jamais envoye', () async {
      final Map<String, String> memoire = <String, String>{
        cleVisiteEntonnoir: 'jean@example.test',
      };
      final _Appels a = _Appels();
      _port(a, memoire: memoire).noter(EtapesEntonnoir.accueilVue);
      await Future<void>.delayed(Duration.zero);
      expect(a.liste.single.$2['p_visite'], isNot(contains('@')));
      expect(memoire[cleVisiteEntonnoir], a.liste.single.$2['p_visite']);
    });

    test('une etape inconnue ou un texte libre ne part jamais', () async {
      final _Appels a = _Appels();
      _port(a)
        ..noter('jean@example.test')
        ..noter('Accueil_Vue')
        ..noter('')
        ..noter('i_invitation');
      await Future<void>.delayed(Duration.zero);
      expect(a.liste, isEmpty);
    });

    test('une etape est notee une fois par lancement', () async {
      final _Appels a = _Appels();
      _port(a)
        ..noter(EtapesEntonnoir.accueilVue)
        ..noter(EtapesEntonnoir.accueilVue)
        ..noter(EtapesEntonnoir.accueilVue);
      await Future<void>.delayed(Duration.zero);
      expect(a.liste, hasLength(1));
    });

    test('un echec du serveur est silencieux', () async {
      final _Appels a = _Appels()..echec = StateError('serveur');
      final EntonnoirServeur p = _port(a);
      expect(() => p.noter(EtapesEntonnoir.accueilVue), returnsNormally);
      await Future<void>.delayed(Duration.zero);
      expect(a.liste, hasLength(1));
    });

    test('un appel qui ne repond jamais ne bloque rien', () async {
      final EntonnoirServeur p = EntonnoirServeur(
        appel: (String f, Map<String, dynamic> m) =>
            Completer<Object?>().future,
        lire: (String c) => null,
        ecrire: (String c, String v) {},
        integre: () => false,
        langue: () => 'fr',
        delai: const Duration(milliseconds: 5),
      );
      p.noter(EtapesEntonnoir.accueilVue);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });

    test('une memoire qui leve ne casse pas l\'envoi', () async {
      final _Appels a = _Appels();
      final EntonnoirServeur p = EntonnoirServeur(
        appel: a.appel,
        lire: (String c) => throw StateError('refusee'),
        ecrire: (String c, String v) => throw StateError('refusee'),
        integre: () => false,
        langue: () => 'fr',
      );
      p.noter(EtapesEntonnoir.accueilVue);
      await Future<void>.delayed(Duration.zero);
      expect(a.liste, hasLength(1));
    });
  });

  group('la liste blanche', () {
    test('est celle de la migration, dans le meme ordre', () {
      // La derniere migration qui ecrit la liste (l'ordre des noms est celui
      // de l'installation), et seulement la fonction.
      const String fonction = 'FUNCTION private.inscription_etapes()';
      final List<File> fichiers =
          Directory('supabase/migrations')
              .listSync()
              .whereType<File>()
              .where((File f) => f.path.endsWith('.sql'))
              .where(
                (File f) =>
                    RegExp(r'CREATE( OR REPLACE)? ' + RegExp.escape(fonction))
                        .hasMatch(f.readAsStringSync()),
              )
              .toList()
            ..sort((File a, File b) => a.path.compareTo(b.path));
      final String fichier = fichiers.last.readAsStringSync();
      final int debut = fichier.indexOf(
        RegExp(r'CREATE( OR REPLACE)? ' + RegExp.escape(fonction)),
      );
      final String sql = fichier.substring(
        debut,
        fichier.indexOf(r'$function$;', debut) < 0
            ? null
            : fichier.indexOf(r'$function$;', debut),
      );
      final Iterable<RegExpMatch> lignes = RegExp(
        r"\('([a-z_]+)', \d+, '[a-z]+'\)",
      ).allMatches(sql);
      expect(
        lignes.map((RegExpMatch m) => m[1]).toList(),
        EtapesEntonnoir.toutes,
      );
    });

    test('chaque ecran du questionnaire a son etape', () {
      for (final SorteEtape s in SorteEtape.values) {
        expect(
          EtapesEntonnoir.toutes,
          contains(EtapesEntonnoir.questionnaire(s.name)),
          reason: '${s.name} n\'a pas d\'etape',
        );
      }
    });

    test('les ecrans de l\'inscription ont leur etape', () {
      for (final String e in <String>[
        'usage',
        'identite',
        'genre',
        'telephone',
        'recapitulatif',
      ]) {
        expect(
          EtapesEntonnoir.toutes,
          contains(EtapesEntonnoir.inscription(e)),
        );
      }
    });

    test('les noms sont a-z et soulignes, 40 signes au plus', () {
      for (final String e in EtapesEntonnoir.toutes) {
        expect(RegExp(r'^[a-z_]{1,40}$').hasMatch(e), isTrue, reason: e);
      }
      expect(
        EtapesEntonnoir.toutes.toSet(),
        hasLength(EtapesEntonnoir.toutes.length),
      );
    });
  });

  group('la lecture', () {
    test('lit les lignes du serveur et ecarte les illisibles', () {
      final EntonnoirInscription e = EntonnoirInscription.json(const <Object?>[
        <String, Object?>{
          'etape': 'accueil_vue',
          'rang': 10,
          'groupe': 'entree',
          'visites_7j': 12,
          'visites_30j': 40,
          'integre_30j': 9,
          'comptes_30j': 3,
        },
        <String, Object?>{'etape': 'x', 'groupe': 'inconnu'},
        'pas une ligne',
      ]);
      expect(e.etapes, hasLength(1));
      expect(e.etapes.single.visites30j, 40);
      expect(e.etapes.single.integre30j, 9);
      expect(e.estVide, isFalse);
      expect(e.du(GroupeEntonnoir.entree), hasLength(1));
      expect(e.du(GroupeEntonnoir.suite), isEmpty);
    });

    test('une reponse qui n\'est pas une liste est une erreur', () {
      expect(
        () => EntonnoirInscription.json(const <String, Object?>{}),
        throwsFormatException,
      );
    });
  });
}
