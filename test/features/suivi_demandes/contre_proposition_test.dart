// CY-E1 : ce que la famille voit de sa demande (prise en charge, autre
// creneau propose avec Accepter / Refuser et son delai), et la carte de la
// vitrine qui dit « Dernieres places ». Noms fictifs.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/contre_proposition_famille.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/port_suivi_demandes.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/vitrine_carte.dart';
import 'package:rewayah_academy/features/suivi_demandes/libelles_suivi_demandes.dart';
import 'package:rewayah_academy/features/suivi_demandes/retrait_demande.dart';
import 'package:rewayah_academy/features/suivi_demandes/suivi_demandes_page.dart';

import '../../support/harnais.dart';

class _FauxReponse implements PortContreProposition {
  _FauxReponse({this.refus});

  final String? refus;
  final List<bool> appels = <bool>[];

  @override
  Future<ReponseGeste> repondre(
    String demande, {
    required bool accepte,
    required String cle,
  }) async {
    appels.add(accepte);
    if (refus != null) throw GesteRefuse(refus!);
    return const ReponseGeste(ok: true, code: 'fait');
  }

  final List<String> retraits = <String>[];

  @override
  Future<void> retirer(String eleve) async {
    retraits.add(eleve);
    if (refus != null) throw StateError(refus!);
  }
}

SuiviDemande _demande({bool prise = false, ContrePropositionFamille? contre}) =>
    SuiviDemande(
      demandeId: 'd1',
      eleveId: 'e1',
      prenom: 'Yusuf',
      etape: EtapeDemande.envoyee,
      creneau: CreneauDemande(
        occurrences: const <OccurrenceCreneau>[
          OccurrenceCreneau(jourIso: 2, heure: 19),
          OccurrenceCreneau(jourIso: 4, heure: 19),
          OccurrenceCreneau(jourIso: 6, heure: 19),
        ],
      ),
      fuseauIana: 'Europe/Paris',
      priseEnCharge: prise,
      contreProposition: contre,
    );

const ContrePropositionFamille _contre = ContrePropositionFamille(
  jours: <int>[1, 3, 5],
  heures: <int>[18, 18, 18],
);

Future<void> _monter(
  WidgetTester tester,
  SuiviDemande d, {
  List<Override> surcharges = const <Override>[],
}) async {
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(child: CarteDemande(demande: d)),
      ),
      surcharges: surcharges,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('la contre-proposition se lit du serveur, et une reponse la retire', () {
    final ContrePropositionFamille? c = ContrePropositionFamille.depuisJson(
      <String, Object?>{
        'jours': <Object?>[1, 3, 5],
        'heures_locales': <Object?>[18, 18, 18],
        'fuseau': 'Europe/Paris',
        'echeance': '2026-12-04T10:00:00.000000Z',
      },
    );
    expect(c, isNotNull);
    expect(c!.jours, <int>[1, 3, 5]);
    expect(c.echeance, isNotNull);
    // Repondue, elle n'attend plus rien ; la reponse reste lisible sur la
    // demande (20261226270000).
    final SuiviDemande repondue = SuiviDemande(
      demandeId: 'd1',
      eleveId: 'e1',
      prenom: 'Yusuf',
      etape: EtapeDemande.envoyee,
      creneau: CreneauDemande(
        occurrences: const <OccurrenceCreneau>[
          OccurrenceCreneau(jourIso: 1, heure: 18, minute: 0),
        ],
      ),
      fuseauIana: 'Europe/Paris',
      contreProposition: ContrePropositionFamille.depuisJson(<String, Object?>{
        'jours': <Object?>[1],
        'heures_locales': <Object?>[18],
        'reponse': 'acceptee',
      }),
    );
    expect(repondue.contreProposition, isNull);
    expect(repondue.autreCreneauRepondu?.reponse?.acceptee, isTrue);
  });

  test('CY-E2 : la minute de chaque jour se lit (CY-S2), sinon l heure '
      'pile', () {
    final ContrePropositionFamille? c = ContrePropositionFamille.depuisJson(
      <String, Object?>{
        'jours': <Object?>[2, 4],
        'heures_locales': <Object?>[19, 19],
        'minutes_locales': <Object?>[30, 45],
      },
    );
    expect(c!.minutes, <int>[30, 45]);
    expect(c.minuteAu(0), 30);
    expect(c.minuteAu(1), 45);
    expect(c.minuteAu(2), 0);
    // Avant CY-S2, ou une liste qui ne correspond pas : l'heure pile.
    final ContrePropositionFamille? sans = ContrePropositionFamille.depuisJson(
      <String, Object?>{
        'jours': <Object?>[2, 4],
        'heures_locales': <Object?>[19, 19],
        'minutes_locales': <Object?>[30],
      },
    );
    expect(sans!.minutes, isEmpty);
    expect(sans.minuteAu(0), 0);
    // Une minute hors bornes ne s'affiche jamais.
    expect(
      const ContrePropositionFamille(
        jours: <int>[2],
        heures: <int>[19],
        minutes: <int>[75],
      ).minuteAu(0),
      0,
    );
  });

  testWidgets('CY-E2 : l autre creneau dit la minute (19:30)', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _demande(
        contre: const ContrePropositionFamille(
          jours: <int>[2, 4],
          heures: <int>[19, 19],
          minutes: <int>[30, 30],
        ),
      ),
      surcharges: <Override>[
        portContrePropositionProvider.overrideWithValue(_FauxReponse()),
      ],
    );
    expect(find.textContaining('19:30'), findsOneWidget);
  });

  testWidgets('prise en charge : « La direction etudie votre demande »', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _demande(prise: true));
    expect(find.text(t.cy.famille.etudiee), findsOneWidget);
    expect(etatCourtDemande(_demande(prise: true)), t.cy.famille.etatEtudiee);
  });

  testWidgets('autre creneau : la phrase, le delai, Accepter et Refuser', (
    WidgetTester tester,
  ) async {
    final _FauxReponse port = _FauxReponse();
    await _monter(
      tester,
      _demande(
        contre: ContrePropositionFamille(
          jours: _contre.jours,
          heures: _contre.heures,
          echeance: DateTime.utc(2026, 12, 4, 10),
        ),
      ),
      surcharges: <Override>[
        portContrePropositionProvider.overrideWithValue(port),
      ],
    );
    expect(
      find.byKey(const ValueKey<String>('demande-contre-proposition-d1')),
      findsOneWidget,
    );
    expect(find.textContaining('18:00'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('demande-echeance-d1')),
      findsOneWidget,
    );
    expect(
      etatCourtDemande(_demande(contre: _contre)),
      t.cy.famille.etatProposee,
    );
    await tester.tap(find.byKey(const ValueKey<String>('demande-accepter-d1')));
    await tester.pumpAndSettle();
    expect(port.appels, <bool>[true]);
    expect(find.text(t.cy.famille.acceptee), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('demande-refuser-d1')),
      findsNothing,
    );
  });

  testWidgets('un refus du serveur : la phrase vraie, les boutons restent', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _demande(contre: _contre),
      surcharges: <Override>[
        portContrePropositionProvider.overrideWithValue(
          _FauxReponse(refus: 'echeance_depassee'),
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey<String>('demande-refuser-d1')));
    await tester.pumpAndSettle();
    expect(find.text(t.ge.codes.echeance_depassee), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('demande-accepter-d1')),
      findsOneWidget,
    );
  });

  group('Vitrine : « Dernieres places »', () {
    Map<String, dynamic> carte({required bool dernieres}) => <String, dynamic>{
      'carte': 'c1',
      'etat': 'disponible',
      'langue': 'francais',
      'cote': 'garcons',
      'dernieres_places': dernieres,
      'creneaux': <Object?>[
        <String, Object?>{'jour': 2, 'heure': 19, 'minute': 0, 'duree': 60},
        <String, Object?>{'jour': 4, 'heure': 19, 'minute': 0, 'duree': 60},
        <String, Object?>{'jour': 6, 'heure': 19, 'minute': 0, 'duree': 60},
      ],
    };

    for (final bool dernieres in <bool>[true, false]) {
      testWidgets('dernieres_places = $dernieres', (WidgetTester tester) async {
        await tester.pumpWidget(
          hote(
            Scaffold(
              body: CarteVitrineVue(
                carte: CarteVitrine.depuisJson(carte(dernieres: dernieres)),
                choisie: false,
                onChoisir: () {},
              ),
            ),
            surcharges: <Override>[
              languesCoursProvider.overrideWith(
                (_) => Future<List<LangueCours>>.value(const <LangueCours>[]),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(t.cy.vitrine.dernieresPlaces),
          dernieres ? findsOneWidget : findsNothing,
        );
      });
    }
  });

  group('LG-12 : la famille retire sa demande', () {
    Future<_FauxReponse> retirer(
      WidgetTester tester, {
      required bool confirmer,
      String? refus,
    }) async {
      final _FauxReponse port = _FauxReponse(refus: refus);
      await _monter(
        tester,
        _demande(),
        surcharges: <Override>[
          portContrePropositionProvider.overrideWithValue(port),
        ],
      );
      await tester.tap(find.byKey(RetraitDemande.lienKey('d1')));
      await tester.pumpAndSettle();
      expect(find.text(t.suiviDemandes.retrait.consequence), findsOneWidget);
      await tester.tap(
        find
            .text(
              confirmer
                  ? t.suiviDemandes.retrait.confirmer
                  : t.suiviDemandes.retrait.garder,
            )
            .last,
      );
      await tester.pumpAndSettle();
      return port;
    }

    testWidgets('confirmee : le serveur retire la demande de l eleve', (
      WidgetTester tester,
    ) async {
      final _FauxReponse port = await retirer(tester, confirmer: true);
      expect(port.retraits, <String>['e1']);
      expect(find.text(t.suiviDemandes.retrait.echec), findsNothing);
    });

    testWidgets('« Garder la demande » : rien n est ecrit', (
      WidgetTester tester,
    ) async {
      final _FauxReponse port = await retirer(tester, confirmer: false);
      expect(port.retraits, isEmpty);
    });

    testWidgets('refus du serveur : la phrase le dit, le lien reste', (
      WidgetTester tester,
    ) async {
      await retirer(tester, confirmer: true, refus: 'deja traitee');
      expect(find.text(t.suiviDemandes.retrait.echec), findsOneWidget);
      expect(find.byKey(RetraitDemande.lienKey('d1')), findsOneWidget);
    });
  });
}
