import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/suivi/texte_programme.dart';

/// Le programme des bases tel que la base le publie : la migration qui l'ecrit.
String _base() =>
    File('supabase/migrations/20261123900000_socle_programme.sql')
        .readAsStringSync()
        .replaceAll("''", "'");

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('chaque francais de source est mot pour mot celui de la base', () {
    final String base = _base();
    final p = AppLocale.fr.buildSync().programmeBases;
    for (final String s in <String>[
      for (final b in <List<String>>[
        <String>[p.bases1.nom, p.bases1.description, ...p.bases1.objectifs],
        <String>[p.bases2.nom, p.bases2.description, ...p.bases2.objectifs],
        <String>[p.bases3.nom, p.bases3.description, ...p.bases3.objectifs],
        <String>[p.bases4.nom, p.bases4.description, ...p.bases4.objectifs],
      ])
        ...b,
      p.bases1.matierePrincipale,
      p.bases2.matierePrincipale,
      p.bases3.matierePrincipale,
      p.bases3.matiereSecondaireEnfant,
      p.bases3.matiereSecondaire,
      p.bases4.matierePrincipale,
      p.bases4.matiereSecondaireEnfant,
      p.bases4.matiereSecondaire,
    ]) {
      expect(base, contains("'${s.replaceAll('\u00a0', ' ')}'"));
    }
  });

  test('le programme se lit dans la langue de l application', () async {
    const String nom = 'Lire dans le Coran';
    const String objectif = 'Lit une page du Mushaf en suivant ses signes';
    const String matiere = 'Le livre de lecture de Rewayah : les lettres';
    expect(texteProgramme(nom), nom);
    await LocaleSettings.setLocale(AppLocale.en);
    expect(texteProgramme(nom), 'Reading in the Quran');
    expect(
      texteProgramme(objectif),
      'Reads a page of the Mushaf, following its signs',
    );
    expect(texteProgramme(matiere), 'The Rewayah reading book: the letters');
    await LocaleSettings.setLocale(AppLocale.ar);
    expect(texteProgramme(nom), 'القراءة في المصحف');
    expect(texteProgramme(objectif), 'يقرأ صفحة من المصحف متّبعًا علاماته');
  });

  test('un francais modifie depuis par la direction s affiche tel quel, '
      'jamais une traduction perimee', () async {
    await LocaleSettings.setLocale(AppLocale.en);
    expect(texteProgramme('Lire dans le Mushaf'), 'Lire dans le Mushaf');
    expect(texteProgramme(''), '');
  });

  test(
    'un jour garde sa majuscule en anglais, partout dans la phrase',
    () async {
      final DateTime lundi = DateTime(2026, 12, 14, 9, 30);
      expect(jourDansLaPhrase(3), 'mercredi');
      expect(dateAnneeDansLaPhrase(lundi), 'lundi 14 décembre\u00a02026');
      await LocaleSettings.setLocale(AppLocale.en);
      expect(jourDansLaPhrase(3), 'Wednesday');
      expect(dateAnneeDansLaPhrase(lundi), 'Monday, December 14,\u00a02026');
    },
  );

  test('aucun fichier ne met lui-meme un jour ou un mois en minuscules', () {
    final RegExp force = RegExp(
      r'dates\s*\.(jours|mois)\s*\[[^;]{0,80}?\]\s*\.toLowerCase\(\)',
    );
    final List<String> fautifs = <String>[
      for (final FileSystemEntity f in Directory(
        'lib',
      ).listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            force.hasMatch(f.readAsStringSync()))
          f.path,
    ];
    expect(fautifs, isEmpty);
  });
}
