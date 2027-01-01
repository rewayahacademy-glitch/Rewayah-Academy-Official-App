// Les catalogues des livres du Coran disent la verite sur leurs fichiers
// (`web/livres/`), et chaque fichier porte les licences exigees. Un fichier
// change sans que le catalogue soit regenere : ce test echoue.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/catalogue_madina15.g.dart';
import 'package:rewayah_academy/core/livres/catalogue_tanzil.g.dart';
import 'package:rewayah_academy/core/livres/livre_tranches.dart';
import 'package:rewayah_academy/core/livres/moteur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';

import '../../../tool/corpus_tanzil_sql.dart';
import '../../support/livres_du_site.dart'
    show fichiersDAvant, livresAutresLangues;

File _fichier(RessourceLivre r) =>
    File('web/${(r.source as SourceWeb).chemin}');

Map<String, Object?> _json(RessourceLivre r) =>
    jsonDecode(_fichier(r).readAsStringSync()) as Map<String, Object?>;

void main() {
  for (final LivreTranches livre in livresDuCoran()) {
    group('livre ${livre.id}', () {
      for (final RessourceLivre r in livre.ressources) {
        test('${r.id} : empreinte, taille et nom relus sur le fichier', () {
          final List<int> octets = _fichier(r).readAsBytesSync();
          expect(octets.length, r.taille);
          final String empreinte = sha256.convert(octets).toString();
          expect(empreinte, r.empreinte);
          // Le nom porte l'empreinte : une nouvelle version, une nouvelle
          // adresse ; l'ancienne ne peut jamais etre servie a sa place.
          expect(
            (r.source as SourceWeb).chemin,
            endsWith('-${empreinte.substring(0, 8)}.json'),
          );
          expect(r.nature, NatureRessource.donnees);
          expect(r.garder, isTrue);
          expect(r.id, startsWith('${livre.id}/'));
          // UTF-8 en clair : aucun arabe echappe en \u.
          expect(utf8.decode(octets).contains(r'\u06'), isFalse);
        });
      }

      test('les tranches couvrent les 604 pages, vingt par vingt', () {
        expect(livre.nombrePages, 604);
        expect(livre.pagesParTranche, 20);
        expect(livre.tranches, hasLength(31));
        for (int i = 0; i < livre.tranches.length; i++) {
          final List<Object?> pages =
              _json(livre.tranches[i])['pages']! as List<Object?>;
          expect(pages.first, livre.premierePage(i));
          expect(pages.last, (livre.premierePage(i) + 19).clamp(1, 604));
          expect(
            livre.tranches[i].id,
            '${livre.id}/p${livre.premierePage(i).toString().padLeft(3, '0')}',
          );
        }
        expect(livre.indiceDe(0), isNull);
        expect(livre.indiceDe(1), 0);
        expect(livre.indiceDe(20), 0);
        expect(livre.indiceDe(21), 1);
        expect(livre.indiceDe(604), 30);
        expect(livre.indiceDe(605), isNull);
      });
    });
  }

  test('le prechargement du Coran prend ses deux livres, la mise en page '
      'seulement quand elle est active', () {
    expect(livresDuCoran(), <LivreTranches>[livreTanzil, livreMadina15]);
    expect(livresDuCoran(madina15: false), <LivreTranches>[livreTanzil]);
  });

  test('aucun fichier de web/livres/ hors catalogue', () {
    final Set<String> catalogues = <String>{
      for (final LivreTranches l in livresDuCoran())
        for (final RessourceLivre r in l.ressources) _fichier(r).path,
      // Les livres de classe, et la feuille de l'enseignant.
      for (final FichierLivre f in fichiersLivresClasse.values)
        if (f.ressource case final RessourceLivre r) _fichier(r).path,
      _fichier(feuilleEnseignantClasse).path,
      // Les memes, en anglais et en arabe.
      for (final RessourceLivre r in livresAutresLangues) _fichier(r).path,
      for (final RessourceLivre r in feuilleEnseignantAutresLangues.values)
        _fichier(r).path,
      // Ceux que l'application d'avant demande encore, une semaine.
      ...fichiersDAvant,
    };
    final Set<String> presents = <String>{
      for (final File f in Directory('web/livres').listSync().whereType<File>())
        'web/livres/${f.uri.pathSegments.last}',
    };
    expect(presents, catalogues);
  });

  test('chaque fichier Tanzil porte le bloc de licence mot pour mot', () {
    final List<String> bloc = CorpusTanzilSql.lire().blocLicence;
    expect(bloc.first, 'PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK');
    expect(bloc, contains('Tanzil Quran Text (Uthmani, Version 1.1)'));
    expect(bloc, contains('License: Creative Commons Attribution 3.0'));
    expect(
      bloc,
      contains('Please check updates at: http://tanzil.net/updates/'),
    );
    for (final RessourceLivre r in livreTanzil.ressources) {
      final Map<String, Object?> j = _json(r);
      expect(j['licence'], bloc, reason: r.id);
      expect(j['source'], contains('https://tanzil.net'), reason: r.id);
    }
  });

  test('chaque fichier de la mise en page porte son attribution', () {
    for (final RessourceLivre r in livreMadina15.ressources) {
      final String attribution = (_json(r)['attribution']! as List<Object?>)
          .join(' ');
      expect(attribution, contains('KFGQPC'), reason: r.id);
      expect(attribution, contains('@quran.ws/text 0.1.0'), reason: r.id);
      expect(
        attribution,
        contains('https://creativecommons.org/licenses/by/4.0/'),
        reason: r.id,
      );
      expect(attribution, contains('quran-meta 7.0.0'), reason: r.id);
      expect(attribution, contains('sans modification'), reason: r.id);
    }
  });
}
