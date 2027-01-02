// Un refus de `creer_classe_creneaux_admin` par le serveur devient un motif
// ferme, puis une phrase par motif, en francais et en arabe ; jamais le texte
// SQL.
//
// Les messages du serveur ne sont pas recopies a la main : le test lit, dans
// `supabase/migrations/` (dans l'ordre ou la CI les applique), la derniere
// definition de `public.creer_classe_creneaux_admin` et de
// `app_private.verifier_affectation_enseignant`, et en extrait chaque litteral
// de RAISE EXCEPTION. Un message change, ajoute ou retire cote serveur fait
// echouer le groupe « Messages lus dans les migrations » : il faut alors le
// classer ci-dessous (motif joignable, ou hors d'atteinte de l'ecran avec sa
// raison).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/creation_classe_refusee.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_groupes/refus_creation_classe_libelles.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Les migrations, lues depuis la racine du paquet (dossier courant de
/// `flutter test`), comme `test/support/cahier_sourates.dart`.
const String _dossierMigrations = 'supabase/migrations';

/// La migration de ce lot : la definition lue ne peut pas etre plus ancienne.
const String _migrationDuLot =
    '20261021210200_creer_groupe_predicat_affectation.sql';

/// Les deux fonctions dont les refus atteignent la feuille Classes.
const String _creerClasse = 'public.creer_classe_creneaux_admin';
const String _predicat = 'app_private.verifier_affectation_enseignant';

/// Depuis `20261022000200`, `_predicat` n'est qu'une enveloppe qui appelle la
/// base puis le plafond de Classes : les refus du predicat (compte, genre,
/// plafond horaire, collisions, disponibilites) sont leves par `_predicatBase`.
/// Le test le lisait encore dans l'enveloppe et rouge depuis ce lot.
const String _predicatBase = 'app_private.verifier_affectation_enseignant_base';

/// Les messages que la feuille peut recevoir, tels que le serveur les leve
/// (`%` pour un parametre de format), avec leur motif. Aucun n'est inconnu.
const Map<String, MotifRefusCreationClasse> _joignables =
    <String, MotifRefusCreationClasse>{
      'CreneauNonAutorise': MotifRefusCreationClasse.reservee,
      'CreneauxInvalides': MotifRefusCreationClasse.creneaux,
      'CreneauxEnDouble': MotifRefusCreationClasse.creneaux,
      "cet enseignant n'existe pas ou son compte n'est pas valide":
          MotifRefusCreationClasse.compteEnseignant,
      'enseignant indisponible ou genre inconnu':
          MotifRefusCreationClasse.enseignantNonEligible,
      'enseignant incompatible avec le public de la classe':
          MotifRefusCreationClasse.genreIncompatible,
      'plafond horaire enseignant dépassé': MotifRefusCreationClasse.plafond,
      'chevauchement avec une classe ou affectation active':
          MotifRefusCreationClasse.chevauchementClasse,
      'chevauchement avec une séance existante':
          MotifRefusCreationClasse.chevauchementSeance,
    };

/// Les messages que l'ecran ne peut pas provoquer, avec la raison : ils
/// donnent la phrase generique, jamais leur texte.
const Map<String, String> _horsEcran = <String, String>{
  'GenreInvalide': 'le genre vient de GenreClasse',
  'fuseau IANA inconnu : %': 'le fuseau vient de la liste du formulaire',
  'type de public inconnu : %': 'le public vient de TypePublicGroupe',
  'classe ou enseignant absent':
      "la classe vient d'etre creee et l'enseignant existe",
  'classe indisponible': "la classe vient d'etre creee, non close",
  'enseignant non disponible: jour %, heure %, fuseau %, semaine %, '
          'instant %':
      'la creation passe false : disponibilites non exigees',
};

/// Le SQLSTATE d'un message : P0001, sauf ceux que le serveur leve avec un autre.
String _code(String message) => switch (message) {
  'CreneauNonAutorise' => '42501',
  'CreneauxInvalides' || 'CreneauxEnDouble' || 'GenreInvalide' => '22023',
  _ => 'P0001',
};

/// Un message concret tire d'un modele : chaque `%` recoit une valeur.
String _exemple(String modele) => modele.replaceAll('%', '1');

/// Le corps de la derniere definition de [fonction] (nom qualifie) et le
/// fichier qui la porte, dans l'ordre des noms (celui de la CI).
({String fichier, String corps}) _derniereDefinition(String fonction) {
  final List<File> fichiers =
      Directory(_dossierMigrations)
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  final RegExp creation = RegExp(
    r'create\s+(?:or\s+replace\s+)?function\s+' +
        RegExp.escape(fonction) +
        r'\s*\(',
    caseSensitive: false,
  );
  final RegExp ouverture = RegExp(
    r'\bas\s+(\$[a-z_0-9]*\$)',
    caseSensitive: false,
  );
  ({String fichier, String corps})? derniere;
  for (final File f in fichiers) {
    final String sql = f.readAsStringSync();
    for (final RegExpMatch m in creation.allMatches(sql)) {
      final RegExpMatch o = ouverture.firstMatch(sql.substring(m.end))!;
      final String balise = o.group(1)!;
      final int debut = m.end + o.end;
      final int fin = sql.indexOf(balise, debut);
      expect(fin, greaterThan(debut), reason: '${f.path} : corps non ferme');
      derniere = (
        fichier: f.uri.pathSegments.last,
        corps: sql.substring(debut, fin),
      );
    }
  }
  expect(derniere, isNotNull, reason: '$fonction introuvable');
  return derniere!;
}

/// Les litteraux de RAISE EXCEPTION d'un corps PL/pgSQL, quotes doublees
/// rendues simples.
List<String> _messagesLeves(String corps) => <String>[
  for (final RegExpMatch m in RegExp(
    r"raise\s+exception\s+'((?:[^']|'')*)'",
    caseSensitive: false,
  ).allMatches(corps))
    m.group(1)!.replaceAll("''", "'"),
];

/// Les messages de [_joignables] et [_horsEcran], rendus concrets.
final List<String> _messagesServeur = <String>[
  for (final String m in <String>[..._joignables.keys, ..._horsEcran.keys])
    _exemple(m),
];

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('Messages lus dans les migrations', () {
    late ({String fichier, String corps}) creer;
    late ({String fichier, String corps}) predicat;
    late List<String> leves;

    setUpAll(() {
      creer = _derniereDefinition(_creerClasse);
      predicat = _derniereDefinition(_predicatBase);
      leves = <String>[
        ..._messagesLeves(creer.corps),
        ..._messagesLeves(predicat.corps),
      ];
    });

    test('les definitions lues sont celles de ce lot ou plus recentes', () {
      expect(creer.fichier.compareTo(_migrationDuLot), greaterThanOrEqualTo(0));
      expect(
        predicat.fichier.compareTo(_migrationDuLot),
        greaterThanOrEqualTo(0),
      );
    });

    test('la creation appelle le predicat sans exiger les disponibilites '
        '(raison du dernier message hors ecran)', () {
      expect(
        creer.corps,
        matches(
          RegExp(
            RegExp.escape(_predicat) + r'\s*\([^)]*,\s*false\s*\)',
            caseSensitive: false,
          ),
        ),
      );
    });

    test('chaque message leve est classe ici, et rien d\'autre', () {
      expect(leves, isNotEmpty);
      expect(
        leves.toSet(),
        <String>{..._joignables.keys, ..._horsEcran.keys},
        reason:
            'un message de $_creerClasse ou de $_predicatBase a change : '
            'le classer dans _joignables ou _horsEcran',
      );
    });

    test('chaque message joignable leve par le serveur a son motif, jamais '
        'inconnu', () {
      for (final String leve in leves) {
        if (_horsEcran.containsKey(leve)) continue;
        final MotifRefusCreationClasse motif = motifRefusCreationClasse(
          code: _code(leve),
          message: _exemple(leve),
        );
        expect(motif, isNot(MotifRefusCreationClasse.inconnu), reason: leve);
        expect(motif, _joignables[leve], reason: leve);
      }
    });
  });

  group('Motif d\'un refus de la creation (fonction pure)', () {
    for (final MapEntry<String, MotifRefusCreationClasse> e
        in _joignables.entries) {
      test('« ${e.key} » -> ${e.value.name}', () {
        expect(
          motifRefusCreationClasse(
            code: _code(e.key),
            message: _exemple(e.key),
          ),
          e.value,
        );
      });
    }

    for (final MapEntry<String, String> e in _horsEcran.entries) {
      test('« ${e.key} » -> inconnu (${e.value})', () {
        expect(
          motifRefusCreationClasse(
            code: _code(e.key),
            message: _exemple(e.key),
          ),
          MotifRefusCreationClasse.inconnu,
        );
      });
    }

    test('SQLSTATE 42501 (droit EXECUTE retire) : reservee, quel que soit '
        'le message', () {
      expect(
        motifRefusCreationClasse(
          code: '42501',
          message: 'permission denied for function creer_classe_creneaux_admin',
        ),
        MotifRefusCreationClasse.reservee,
      );
    });

    test('casse et espaces autour du message ne changent rien', () {
      expect(
        motifRefusCreationClasse(
          code: null,
          message: '  PLAFOND HORAIRE ENSEIGNANT DÉPASSÉ ',
        ),
        MotifRefusCreationClasse.plafond,
      );
    });
  });

  group('Traduction a la frontiere Supabase', () {
    test('une PostgrestException devient CreationClasseRefusee, avec son '
        'motif, et rien du texte SQL', () async {
      Object? leve;
      try {
        await traduireRefusCreationClasse<String>(
          () async => throw const PostgrestException(
            message: 'chevauchement avec une séance existante',
            code: 'P0001',
          ),
        );
      } on Object catch (e) {
        leve = e;
      }
      expect(leve, isA<CreationClasseRefusee>());
      final CreationClasseRefusee refus = leve! as CreationClasseRefusee;
      expect(refus.motif, MotifRefusCreationClasse.chevauchementSeance);
      expect(refus.toString(), isNot(contains('séance existante')));
    });

    test('une autre erreur (reseau) passe telle quelle : ce n\'est pas un '
        'refus', () async {
      final Exception reseau = Exception('connexion coupee');
      await expectLater(
        traduireRefusCreationClasse<String>(() async => throw reseau),
        throwsA(same(reseau)),
      );
    });

    test('une reponse rendue passe telle quelle', () async {
      expect(
        await traduireRefusCreationClasse<String>(() async => 'id-classe'),
        'id-classe',
      );
    });
  });

  group('Une phrase par motif, en francais et en arabe', () {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      test('${langue.languageCode} : phrases non vides, toutes differentes, '
          'sans texte SQL', () async {
        await LocaleSettings.setLocale(langue);
        final List<String> phrases = <String>[
          for (final MotifRefusCreationClasse m
              in MotifRefusCreationClasse.values)
            phraseRefusCreationClasse(m),
        ];
        expect(phrases.every((String p) => p.trim().isNotEmpty), isTrue);
        expect(phrases.toSet(), hasLength(phrases.length));
        for (final String p in phrases) {
          for (final String sql in _messagesServeur) {
            expect(p, isNot(contains(sql)));
          }
          expect(p, isNot(contains('\u2014')));
          expect(p.toLowerCase(), isNot(contains('admin')));
        }
      });
    }

    test('l\'arabe a ses propres phrases (aucun retour silencieux au '
        'francais)', () async {
      await LocaleSettings.setLocale(AppLocale.fr);
      final List<String> fr = <String>[
        for (final MotifRefusCreationClasse m
            in MotifRefusCreationClasse.values)
          phraseRefusCreationClasse(m),
      ];
      await LocaleSettings.setLocale(AppLocale.ar);
      for (final (int i, MotifRefusCreationClasse m)
          in MotifRefusCreationClasse.values.indexed) {
        expect(phraseRefusCreationClasse(m), isNot(fr[i]));
      }
      expect(
        t.admin.groupes.formulaire.raisonGenreInconnu,
        isNot(contains('Genre non renseigné')),
      );
      expect(
        t.admin.groupes.formulaire.manqueEnseignantGenreInconnu(nom: 'X'),
        contains('X'),
      );
    });
  });

  // Le DETAIL du refus de chevauchement nomme la classe et l'heure (migration
  // 20261105200000) ; 23P01 est un chevauchement.
  group('C1 : le refus de chevauchement nomme la classe', () {
    setUp(() => LocaleSettings.setLocale(AppLocale.fr));

    Future<CreationClasseRefusee> refus(
      String message, {
      String? code = 'P0001',
      Object? details,
    }) async {
      try {
        await traduireRefusCreationClasse<String>(
          () async => throw PostgrestException(
            message: message,
            code: code,
            details: details,
          ),
        );
      } on CreationClasseRefusee catch (r) {
        return r;
      }
      fail('aucun refus');
    }

    test(
      'classe active : nom, jour, heure et fuseau lus dans le DETAIL',
      () async {
        final CreationClasseRefusee r = await refus(
          'chevauchement avec une classe ou affectation active',
          details: '{"classe" : "Al-Fajr", "jour" : 2, "heure" : 17, "fuseau" : "Europe/Paris"}',
        );
        expect(r.motif, MotifRefusCreationClasse.chevauchementClasse);
        expect(
          r.conflit,
          const ConflitHoraire(
            classe: 'Al-Fajr',
            jour: 2,
            heure: 17,
            fuseau: 'Europe/Paris',
          ),
        );
        final String phrase = phraseRefusCreationClasse(
          r.motif,
          conflit: r.conflit,
        );
        expect(phrase, contains('Al-Fajr'));
        expect(phrase, contains('mardi'));
        expect(phrase, contains('17\u00a0h'));
        expect(phrase, isNot(contains('Europe/Paris')));
      },
    );

    test(
      'seance datee : la phrase d\'avant puis le JSON ; la date se lit',
      () async {
        final CreationClasseRefusee r = await refus(
          'chevauchement avec une séance existante',
          details:
              'ce creneau chevauche une seance a venir de cet enseignant dans une '
              'autre Classe ou hors Classe {"classe" : "Al-Asr", "date" : '
              '"2026-11-09", "jour" : 1, "heure" : 18, "minute" : 30, '
              '"fuseau" : "UTC"}',
        );
        expect(r.motif, MotifRefusCreationClasse.chevauchementSeance);
        expect(r.conflit?.date, '2026-11-09');
        final String phrase = phraseRefusCreationClasse(
          r.motif,
          conflit: r.conflit,
        );
        expect(phrase, contains('Al-Asr'));
        expect(phrase, contains('9 novembre'));
        expect(phrase, contains('18\u00a0h\u00a030'));
      },
    );

    test('eleve suivi seul (classe nulle) : la phrase d\'avant', () async {
      final CreationClasseRefusee r = await refus(
        'chevauchement avec une classe ou affectation active',
        details: '{"classe" : null, "jour" : 2, "heure" : 17, "fuseau" : "Europe/Paris"}',
      );
      expect(
        phraseRefusCreationClasse(r.motif, conflit: r.conflit),
        t.admin.groupes.refusCreation.chevauchementClasse,
      );
    });

    test('deux creneaux de la classe : leur phrase propre', () async {
      final CreationClasseRefusee r = await refus(
        'chevauchement avec une séance existante',
        details: 'deux creneaux de cette Classe se chevauchent {"creneaux_propres" : true}',
      );
      expect(r.motif, MotifRefusCreationClasse.chevauchementCreneauxPropres);
      expect(
        phraseRefusCreationClasse(r.motif),
        t.admin.groupes.c1.creneauxPropres,
      );
    });

    test(
      '23P01 : un chevauchement de seance, jamais la phrase generique',
      () async {
        final CreationClasseRefusee r = await refus(
          'conflicting key value violates exclusion constraint '
          '"sessions_no_teacher_overlap"',
          code: '23P01',
          details: 'Key (teacher_id, tstzrange(started_at, ended_at))=(...)',
        );
        expect(r.motif, MotifRefusCreationClasse.chevauchementSeance);
        expect(r.conflit, isNull);
        expect(
          phraseRefusCreationClasse(r.motif, conflit: r.conflit),
          t.admin.groupes.refusCreation.chevauchementSeance,
        );
      },
    );

    test('DETAIL ancien, vide ou illisible : aucun conflit invente', () {
      expect(conflitDuDetail(null), isNull);
      expect(conflitDuDetail('ce creneau chevauche une seance'), isNull);
      expect(conflitDuDetail('{pas du json'), isNull);
      expect(conflitDuDetail('{"jour" : 9, "heure" : 17}'), isNull);
      expect(conflitDuDetail('{"jour" : 1}'), isNull);
    });
  });
}
