// H13 « Paie juste, sans litige » (directeur, 18/12/2026 : « eviter que le
// prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete paye ») : sous
// chaque seance de « Mes revenus », une phrase dit pourquoi elle est payee
// cette duree, avec les valeurs que le serveur a ecrites quand il l'a comptee
// (migration 20261218600000, cle `duree` de `mes_durees_payees_enseignant`).
// L'ecran ne calcule rien.
//
// Captures R3 (`CAPTURE_DIR`, sautees sinon) : francais, arabe et anglais, 390,
// 1280 et 1440, vraies polices, donnees de demonstration ; rangees dans
// `docs/current/captures/E2E/h13-paie-juste/`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/capacites/revenus_enseignant_supabase.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Un mois de demonstration : une seance payee en entier, une payee en
/// partie, une partagee avec un remplacement, une ou la direction doit
/// decider, une classe sans preuve de presence.
RevenusEnseignant _mois() {
  final RevenusEnseignant b = DonneesFinanceDemo.revenus();
  final RevenusClasse c = b.classes.first;
  RevenusSeance seance(
    String id,
    int jour,
    int montant,
    DureePayee? duree, {
    AttenteVersement? attente,
    MotifPaieSeance? motif,
    bool remplacement = false,
  }) => RevenusSeance(
    seanceId: id,
    debut: DateTime(2026, 12, jour, 18),
    classeId: c.classeId,
    classe: c.classe,
    type: c.type,
    minutes: 60,
    minutesPayees: duree?.payees,
    minutesConnectees: duree?.mesurees,
    montant: _usd(montant),
    enRemplacement: remplacement,
    attente: attente,
    motifPaie: motif,
    minutesPreuveRequises: 15,
    duree: duree,
    eleves: <RevenusEleveSeance>[
      RevenusEleveSeance(
        eleveId: 'e1-$id',
        prenom: 'Lina',
        present: true,
        montant: _usd(montant),
      ),
    ],
  );
  return RevenusEnseignant(
    debut: DateTime(2026, 12),
    fin: DateTime(2026, 12, 31),
    classes: b.classes,
    total: b.total,
    totalEstime: b.totalEstime,
    seances: <RevenusSeance>[
      seance(
        'h-entier',
        2,
        190,
        const DureePayee(
          cas: CasDureePayee.entier,
          payees: 60,
          mesurees: 52,
          fenetre: 60,
          due: 45,
        ),
        motif: MotifPaieSeance.normale,
      ),
      seance(
        'h-partiel',
        3,
        95,
        const DureePayee(
          cas: CasDureePayee.partiel,
          payees: 30,
          mesurees: 30,
          fenetre: 60,
          due: 45,
        ),
      ),
      seance(
        'h-partage',
        4,
        63,
        const DureePayee(
          cas: CasDureePayee.partage,
          payees: 20,
          mesurees: 20,
          autres: 40,
          fenetre: 60,
          due: 45,
        ),
      ),
      seance(
        'h-direction',
        5,
        0,
        const DureePayee(
          cas: CasDureePayee.entier,
          payees: 60,
          mesurees: 60,
          fenetre: 60,
          due: 45,
        ),
        attente: AttenteVersement.direction,
      ),
      seance(
        'h-sans-preuve',
        6,
        0,
        const DureePayee(
          cas: CasDureePayee.partiel,
          payees: 5,
          mesurees: 5,
          fenetre: 60,
          due: 45,
        ),
        motif: MotifPaieSeance.classeAbsenteSansPreuve,
      ),
    ],
  );
}

class _PortFige implements PortRevenusEnseignant {
  const _PortFige(this.r);

  final RevenusEnseignant r;

  @override
  Future<RevenusEnseignant> moisEnCours() async => r;

  @override
  Future<RevenusEnseignant> duMois(DateTime mois) async => r;

  @override
  Future<List<DateTime>> moisDisponibles() =>
      Future<List<DateTime>>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<List<LigneReleve>> releve() =>
      Future<List<LigneReleve>>.error(const CapaciteIndisponible('FI-BR-11'));
}

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  RevenusEnseignant r, {
  Size taille = const Size(390, 6000),
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      RevenusEnseignantPage(onRetour: () {}),
      themeMode: theme,
      surcharges: <Override>[
        sansPersonneConnectee(),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portRevenusEnseignantProvider.overrideWithValue(_PortFige(r)),
      ],
    ),
  );
  await tester.pump();
  await _attendre(tester);
}

Future<void> _deplierClasse(WidgetTester tester, String classeId) async {
  final Finder ligne = find.byKey(ValueKey<String>('revenus-classe-$classeId'));
  await tester.scrollUntilVisible(
    ligne,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(
    find.descendant(of: ligne, matching: find.byType(Pressable)).first,
  );
  await _attendre(tester);
}

Finder _phrase(String id) =>
    find.byKey(ValueKey<String>('revenus-phrase-duree-$id'));

String _texte(WidgetTester tester, String id) =>
    tester.widget<Text>(_phrase(id)).data!;

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('H13 : la lecture du serveur', () {
    Map<String, Object?> base() => <String, Object?>{
      'debut': '2026-12-01',
      'fin': '2026-12-31',
      'devise': 'USD',
      'regle': <String, Object?>{'parElevePresent': true},
      'classes': <Object?>[],
      'total': <String, Object?>{
        'minutesAssurees': 0,
        'capacite': 0,
        'tauxHoraireMoyen': <String, Object?>{'mineur': 0, 'devise': 'USD'},
      },
      'totalEstime': <String, Object?>{'mineur': 190, 'devise': 'USD'},
      'totalARecevoir': <String, Object?>{'mineur': 0, 'devise': 'USD'},
      'seances': <Object?>[
        for (final String id in <String>['s1', 's2', 's3'])
          <String, Object?>{
            'seanceId': id,
            'debut': '2026-12-01T07:00:00+00:00',
            'classeId': 'c1',
            'classe': 'An-Nour',
            'type': 'enfants',
            'enRemplacement': id == 's2',
            'minutes': 60,
            'attente': null,
            'montant': <String, Object?>{'mineur': 127, 'devise': 'USD'},
            'eleves': <Object?>[],
          },
      ],
    };

    test('la duree ecrite par le serveur est lue telle quelle ; la preuve '
        'de classe vide de la seance prime sur la regle du mois', () {
      final RevenusEnseignant r = RevenusEnseignantSupabase.decoderRevenus(
        base(),
        <String, Map<String, dynamic>>{
          's1': <String, dynamic>{
            'minutesPayees': 60,
            'minutesConnectees': 52,
            'duree': <String, dynamic>{
              'cas': 'entier',
              'mesurees': 52,
              'fenetre': 60,
              'due': 45,
              'payees': 60,
            },
          },
          's2': <String, dynamic>{
            'minutesPayees': 40,
            'minutesConnectees': 40,
            'duree': <String, dynamic>{
              'cas': 'partage',
              'role': 'remplacant',
              'mesurees': 40,
              'autres': 20,
              'payees': 40,
              'fenetre': 60,
              'due': 45,
            },
          },
          // Un serveur d'avant H13 : aucune cle `duree`.
          's3': <String, dynamic>{'minutesPayees': 60},
        },
        <String, dynamic>{
          'regle': <String, dynamic>{
            'presenceMinutes': 10,
            'classeVideMinutes': 20,
          },
          'seances': <Object?>[
            <String, dynamic>{
              'seanceId': 's1',
              'motif': 'normale',
              'presenceMinutes': 10,
              'classeVideMinutes': 15,
              'eleves': <Object?>[],
            },
          ],
        },
      );
      final RevenusSeance s1 = r.seances[0];
      expect(s1.duree!.cas, CasDureePayee.entier);
      expect(s1.duree!.mesurees, 52);
      expect(s1.duree!.due, 45);
      expect(s1.minutesPreuveRequises, 15);
      final RevenusSeance s2 = r.seances[1];
      expect(s2.duree!.cas, CasDureePayee.partage);
      expect(s2.duree!.remplacant, isTrue);
      expect(s2.duree!.autres, 20);
      expect(s2.minutesPreuveRequises, 20);
      expect(r.seances[2].duree, isNull);
    });

    test('une duree incomplete ou d\'un cas inconnu n\'est pas lue : '
        'aucune phrase inventee', () {
      expect(
        DureePayee.depuisJson(<String, dynamic>{'cas': 'entier', 'payees': 60}),
        isNull,
      );
      expect(
        DureePayee.depuisJson(<String, dynamic>{'cas': 'autre', 'payees': 6}),
        isNull,
      );
      expect(
        DureePayee.depuisJson(<String, dynamic>{
          'cas': 'decidee',
          'payees': 50,
        })!.payees,
        50,
      );
    });
  });

  group('H13 : ce que voit l\'enseignant', () {
    testWidgets('chaque seance dit pourquoi elle est payee cette duree', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant r = _mois();
      await _monter(tester, r);
      await _deplierClasse(tester, r.seances.first.classeId);
      final r0 = t.enseignant.revenus;
      expect(
        _texte(tester, 'h-entier'),
        LibellesGroupe.insecable(
          r0.dureeEntier(mesurees: 52, fenetre: 60, due: 45),
        ),
      );
      expect(
        _texte(tester, 'h-partiel'),
        LibellesGroupe.insecable(
          r0.dureePartiel(payees: 30, mesurees: 30, fenetre: 60, due: 45),
        ),
      );
      expect(
        _texte(tester, 'h-partage'),
        LibellesGroupe.insecable(
          r0.dureePartageTitulaire(mesurees: 20, autres: 40, payees: 20),
        ),
      );
    });

    testWidgets('pas de phrase de duree quand la direction doit decider, ni '
        'quand le motif de la seance dit deja ce qui compte', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant r = _mois();
      await _monter(tester, r);
      await _deplierClasse(tester, r.seances.first.classeId);
      expect(_phrase('h-direction'), findsNothing);
      expect(_phrase('h-sans-preuve'), findsNothing);
    });
  });

  group('Captures H13', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final (Size taille, ThemeMode theme, String suffixe) cas
          in <(Size, ThemeMode, String)>[
            (const Size(390, 844), ThemeMode.light, 'clair'),
            (const Size(1280, 800), ThemeMode.light, 'clair'),
            (const Size(1440, 900), ThemeMode.dark, 'sombre'),
          ]) {
        final String nom =
            'h13_phrase_duree_${langue.languageCode}_'
            '${cas.$1.width.toInt()}x${cas.$1.height.toInt()}_${cas.$3}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          final RevenusEnseignant r = _mois();
          await _monter(tester, r, taille: cas.$1, theme: cas.$2);
          await _deplierClasse(tester, r.seances.first.classeId);
          final BuildContext seance = tester.element(_phrase('h-partiel'));
          await tester.runAsync(
            () => Scrollable.ensureVisible(seance, alignment: 0.4),
          );
          await _attendre(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
