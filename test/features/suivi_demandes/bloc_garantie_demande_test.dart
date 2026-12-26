// VT-PAIEMENT : le premier mois d'une demande de creneau, dans la carte de la
// demande. Tous les etats : chargement, contenu (a payer, en reserve, a
// rembourser), vide, erreur, hors ligne ; « Payer le premier mois » ouvre la
// recharge existante avec l'eleve coche. Noms fictifs.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_garantie_demande.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/suivi_demandes/bloc_garantie_demande.dart';

import '../../support/harnais.dart';

class _Port implements PortGarantieDemande {
  _Port(this._lire);

  final Future<List<GarantieDemande>> Function() _lire;
  int appels = 0;

  @override
  Future<List<GarantieDemande>> lire() {
    appels++;
    return _lire();
  }
}

GarantieDemande _g(
  EtatGarantie etat, {
  bool peutPayer = true,
  MotifGarantie? motif,
  DateTime? echeance,
}) => GarantieDemande(
  demandeId: 'd1',
  eleveId: 'e1',
  etat: etat,
  montant: const Montant(5500, 'USD'),
  motif: motif,
  echeance: echeance,
  peutPayer: peutPayer,
);

Future<void> _monter(
  WidgetTester tester,
  _Port port, {
  bool horsLigne = false,
  List<String>? ouvertes,
  PaiementAVerifier? aVerifier,
}) async {
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/suivi',
      routes: <RouteBase>[
        GoRoute(
          path: '/suivi',
          builder: (BuildContext _, GoRouterState _) => const Scaffold(
            body: SingleChildScrollView(
              child: BlocGarantieDemande(
                demandeId: 'd1',
                eleveId: 'e1',
                prenom: 'Yusuf',
              ),
            ),
          ),
        ),
        GoRoute(
          path: Routes.tuteurFoyerRecharge,
          builder: (BuildContext _, GoRouterState etat) {
            ouvertes?.add(etat.uri.toString());
            return const Scaffold(body: Text('recharge'));
          },
        ),
      ],
      surcharges: <Override>[
        portGarantieDemandeProvider.overrideWithValue(port),
        beneficiairesRechargeProvider.overrideWith(
          (Ref _) async => <BeneficiaireRecharge>[
            BeneficiaireRecharge(
              id: 'e1',
              prenom: 'Yusuf',
              montantsProposes: const <Montant>[Montant(5500, 'USD')],
              aVerifier: aVerifier,
            ),
          ],
        ),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
      ],
    ),
  );
}

void main() {
  final g = t.suiviDemandes.garantie;

  testWidgets('le premier mois est a verifier : dit, et plus rien a payer', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(() async => <GarantieDemande>[_g(EtatGarantie.aPayer)]),
      aVerifier: PaiementAVerifier(
        reference: 'RWY-TEST-7',
        depuis: DateTime(2026, 12, 24),
        demande: const Montant(5500, 'USD'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('RWY-TEST-7'), findsOneWidget);
    expect(find.text(g.payer), findsNothing);
  });

  test('la ligne du serveur se lit ; une ligne illisible est ecartee', () {
    final GarantieDemande? x = GarantieDemande.depuisJson(<String, Object?>{
      'demande_id': 'd1',
      'eleve_id': 'e1',
      'etat': 'en_reserve',
      'motif': null,
      'montant': <String, Object>{'mineur': 5500, 'devise': 'USD'},
      'echeance': '2026-12-25',
      'peut_payer': false,
    });
    expect(x?.etat, EtatGarantie.enReserve);
    expect(x?.montant.mineur, 5500);
    expect(x?.echeance, DateTime(2026, 12, 25));
    expect(
      GarantieDemande.depuisJson(<String, Object?>{
        'demande_id': 'd1',
        'eleve_id': 'e1',
        'etat': 'inconnu',
        'montant': <String, Object>{'mineur': 5500, 'devise': 'USD'},
      }),
      isNull,
    );
    expect(
      GarantieDemande.depuisJson(<String, Object?>{
        'demande_id': 'd1',
        'eleve_id': 'e1',
        'etat': 'a_rembourser',
        'motif': 'delai_depasse',
        'montant': <String, Object>{'mineur': 5500, 'devise': 'USD'},
      })?.motif,
      MotifGarantie.delaiDepasse,
    );
  });

  testWidgets('chargement, puis a payer : montant, pourquoi, et la recharge '
      'existante ouverte avec l eleve coche', (WidgetTester tester) async {
    final Completer<List<GarantieDemande>> attente =
        Completer<List<GarantieDemande>>();
    final List<String> ouvertes = <String>[];
    await _monter(tester, _Port(() => attente.future), ouvertes: ouvertes);
    await tester.pump();
    expect(find.text(g.payer), findsNothing);
    attente.complete(<GarantieDemande>[_g(EtatGarantie.aPayer)]);
    await tester.pumpAndSettle();
    expect(find.text(g.etatAPayer), findsOneWidget);
    expect(find.text(g.aPayer), findsOneWidget);
    expect(find.text(t.adulte.recharge.pourquoiPayer), findsOneWidget);
    await tester.tap(find.text(g.payer));
    await tester.pumpAndSettle();
    // H19-G (famille S2-08) : la recharge sait d'ou elle part.
    expect(ouvertes, <String>[
      Routes.avecRetour(Routes.rechargePour(<String>['e1']), '/suivi'),
    ]);
  });

  testWidgets('a payer sans etre titulaire : pas de bouton, la raison', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(
        () async => <GarantieDemande>[
          _g(EtatGarantie.aPayer, peutPayer: false),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(g.payer), findsNothing);
    expect(find.text(g.titulaireSeul), findsOneWidget);
  });

  testWidgets('paye, en attente de Classe : la date limite en une phrase', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(
        () async => <GarantieDemande>[
          _g(EtatGarantie.enReserve, echeance: DateTime(2026, 12, 25)),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(g.etatEnReserve), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('garantie-phrase-d1')),
      findsOneWidget,
    );
    expect(find.textContaining('25'), findsOneWidget);
    expect(find.text(g.payer), findsNothing);
  });

  testWidgets('a rembourser : la raison et le remboursement entier', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(
        () async => <GarantieDemande>[
          _g(EtatGarantie.aRembourser, motif: MotifGarantie.delaiDepasse),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(g.motifDelai), findsOneWidget);
    expect(find.text(g.aRembourser), findsOneWidget);
  });

  testWidgets('vide : rien pour une autre demande', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(
        () async => const <GarantieDemande>[
          GarantieDemande(
            demandeId: 'autre',
            eleveId: 'e2',
            etat: EtatGarantie.aPayer,
            montant: Montant(5500, 'USD'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(g.etatAPayer), findsNothing);
    expect(find.text(g.payer), findsNothing);
  });

  testWidgets('erreur : la phrase et Reessayer, qui relit', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(
      () => Future<List<GarantieDemande>>.error(Exception('panne')),
    );
    await _monter(tester, port);
    await tester.pumpAndSettle();
    expect(find.text(g.erreur), findsOneWidget);
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(port.appels, 2);
  });

  testWidgets('hors ligne : la phrase qui le dit, et Reessayer', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(() => Future<List<GarantieDemande>>.error(Exception('reseau'))),
      horsLigne: true,
    );
    await tester.pumpAndSettle();
    expect(find.text(g.horsLigne), findsOneWidget);
    expect(find.text(t.commun.reessayer), findsOneWidget);
  });
}
