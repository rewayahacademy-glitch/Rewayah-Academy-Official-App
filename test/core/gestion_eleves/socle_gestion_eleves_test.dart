import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';

import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/harnais.dart';

void main() {
  group('lireReponse', () {
    test('lit la forme uniforme', () {
      final ReponseGeste r = lireReponse(<String, Object?>{
        'ok': true,
        'code': 'fait',
        'message': 'ge.codes.fait',
        'params': <String, Object?>{'par': 'Nadia C.'},
        'donnees': <String, Object?>{'n': 1},
        'rejoue': true,
      });
      expect(r.ok, isTrue);
      expect(r.code, 'fait');
      expect(r.params['par'], 'Nadia C.');
      expect(r.donnees['n'], 1);
      expect(r.rejoue, isTrue);
    });

    test('un refus a ok faux et garde son code', () {
      final ReponseGeste r = lireReponse(<String, Object?>{
        'ok': false,
        'code': 'classe_pleine',
      });
      expect(r.ok, isFalse);
      expect(r.code, 'classe_pleine');
      expect(r.rejoue, isFalse);
      expect(r.params, isEmpty);
    });

    test('un code absent vaut autre, jamais un succes', () {
      final ReponseGeste r = lireReponse(<String, Object?>{'foo': 1});
      expect(r.ok, isFalse);
      expect(r.code, codeAutre);
    });

    test('une reponse qui n\'est pas un objet est une erreur de format', () {
      expect(() => lireReponse(null), throwsFormatException);
      expect(() => lireReponse('ok'), throwsFormatException);
    });
  });

  group('phraseDuCode', () {
    final Traductions t = AppLocale.fr.buildSync();

    test('un code inconnu prend la phrase neutre, jamais le code brut', () {
      final String p = phraseDuCode(t, 'code_qui_n_existe_pas', const {});
      expect(p, isNotEmpty);
      expect(p, isNot(contains('code_qui_n_existe_pas')));
      expect(p, t.ge.codes.autre);
    });

    test(
      'une phrase a valeurs prend celles qu\'elle connait, ignore le reste',
      () {
        const String cle = 'ge.codes.sous_minimum';
        final String? phrase = phraseDeCle(t, cle, <String, Object?>{
          'minimum': 4,
          'nb': 2,
          'en_trop': 'x',
        });
        expect(phrase, allOf(contains('4'), contains('2')));
        expect(phrase, isNot(contains('{')));
        expect(phraseDeCle(t, cle, <String, Object?>{'minimum': 4}), isNull);
        expect(
          phraseDeCle(t, 'ge.codes.autre', const <String, Object?>{}),
          t.ge.codes.autre,
        );
        expect(phraseDeCle(t, 'cle.absente', const {}), isNull);
      },
    );

    test('la phrase neutre existe dans les trois langues', () async {
      for (final AppLocale l in AppLocale.values) {
        final Traductions tl = await l.build();
        expect(phraseDuCode(tl, 'inconnu', const {}), isNotEmpty);
      }
    });
  });

  group('CapacitesDirection', () {
    test('le super administrateur a tout', () {
      const CapacitesDirection c = CapacitesDirection(
        superAdministrateur: true,
      );
      for (final CapaciteDirection x in CapaciteDirection.values) {
        expect(c.a(x), isTrue);
      }
    });

    test('un collaborateur n\'a que les codes rendus', () {
      final CapacitesDirection c = CapacitesDirection.depuisJson(
        const <String, Object?>{
          'superAdministrateur': false,
          'role': 'associe',
          'capacites': <String>['eleves.voir', 'classes.placer'],
        },
      );
      expect(c.a(CapaciteDirection.elevesVoir), isTrue);
      expect(c.a(CapaciteDirection.argentEncaisser), isFalse);
      expect(
        c.aUneDe(<CapaciteDirection>[
          CapaciteDirection.argentVoir,
          CapaciteDirection.classesPlacer,
        ]),
        isTrue,
      );
      expect(c.aUneDe(const <CapaciteDirection>[]), isFalse);
    });

    test('un tuteur (capacites vides) ou une reponse illisible : rien', () {
      expect(
        CapacitesDirection.depuisJson(const <String, Object?>{
          'capacites': <String>[],
        }).vide,
        isTrue,
      );
      expect(CapacitesDirection.depuisJson(null).vide, isTrue);
      expect(CapacitesDirection.depuisJson('x').vide, isTrue);
    });

    test('les 43 codes de l\'enum sont uniques et au bon format', () {
      final Set<String> codes = <String>{
        for (final CapaciteDirection c in CapaciteDirection.values) c.code,
      };
      expect(codes.length, CapaciteDirection.values.length);
      expect(codes.length, 43);
      for (final String c in codes) {
        expect(RegExp(r'^[a-z]+\.[a-z_]+$').hasMatch(c), isTrue, reason: c);
      }
    });

    test('le provider lit le port ; sans surcharge, aucune capacite', () async {
      final ProviderContainer sans = ProviderContainer(
        overrides: [
          sourceSessionProvider.overrideWithValue(FausseSourceSession()),
        ],
      );
      addTearDown(sans.dispose);
      expect((await sans.read(capacitesDirectionProvider.future)).vide, isTrue);

      final FauxCapacites faux = FauxCapacites.liste(<CapaciteDirection>[
        CapaciteDirection.inscriptionsVoir,
      ]);
      final ProviderContainer avec = ProviderContainer(
        overrides: [
          sourceSessionProvider.overrideWithValue(FausseSourceSession()),
          portCapacitesDirectionProvider.overrideWithValue(faux),
        ],
      );
      addTearDown(avec.dispose);
      final CapacitesDirection c = await avec.read(
        capacitesDirectionProvider.future,
      );
      expect(c.a(CapaciteDirection.inscriptionsVoir), isTrue);
      expect(c.a(CapaciteDirection.inscriptionsDecider), isFalse);
      expect(faux.lectures, 1);
    });
  });

  group('PageCurseur', () {
    test('lit lignes, total, suivant et taille', () {
      final PageCurseur<String> p = PageCurseur<String>.depuisJson(
        const <String, Object?>{
          'lignes': <Object?>[
            <String, Object?>{'id': 'a'},
            <String, Object?>{'id': 'b'},
          ],
          'total': 137,
          'suivant': 'abc',
          'taille': 50,
        },
        (Map<String, Object?> l) => l['id']! as String,
      );
      expect(p.lignes, <String>['a', 'b']);
      expect(p.total, 137);
      expect(p.suivant, 'abc');
      expect(p.aSuite, isTrue);
      expect(p.taille, 50);
    });

    test('la derniere page n\'a pas de suivant', () {
      final PageCurseur<String> p = PageCurseur<String>.depuisJson(
        const <String, Object?>{
          'lignes': <Object?>[],
          'total': 0,
          'suivant': null,
        },
        (Map<String, Object?> l) => '',
      );
      expect(p.aSuite, isFalse);
      expect(p.lignes, isEmpty);
    });
  });

  group('modeles', () {
    test('phase, signaux et etat inconnus ne sont pas devines', () {
      expect(PhaseEleve.depuisCode('en_classe'), PhaseEleve.enClasse);
      expect(PhaseEleve.depuisCode('autre_chose'), PhaseEleve.inconnue);
      expect(
        SignalEleve.depuisCode('paiement_retard'),
        SignalEleve.paiementRetard,
      );
      expect(SignalEleve.depuisCode(null), SignalEleve.inconnu);
      expect(EtatFamille.depuisCode('active_signal'), EtatFamille.activeSignal);
      expect(EtatFamille.depuisCode('?'), EtatFamille.inconnu);
    });

    test('decideur', () {
      final Decideur? d = Decideur.depuisJson(<String, Object?>{
        'par': 'Nadia C.',
        'le': '2026-11-29T10:00:00Z',
      });
      expect(d!.par, 'Nadia C.');
      expect(d.le, DateTime.utc(2026, 11, 29, 10));
      expect(
        Decideur.depuisJson(<String, Object?>{'par': null, 'le': null}),
        isNull,
      );
    });
  });
}
