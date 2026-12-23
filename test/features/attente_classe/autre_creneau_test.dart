// AUTRE-CRENEAU (23/12/2026) : la famille recevait « Répondez dans
// l'application » sans aucun ecran ouvert pour repondre. Elle repond dans le
// suivi de sa demande ; l'accueil et la liste le disent.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/contre_proposition_famille.dart';
import 'package:rewayah_academy/core/offres/port_suivi_demandes.dart';
import 'package:rewayah_academy/features/attente_classe/carte_suivi_attente.dart';
import 'package:rewayah_academy/features/attente_classe/suivi_attente_page.dart';
import 'package:rewayah_academy/features/suivi_demandes/autre_creneau_propose.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/attente_donnees.dart';
import '../../support/monter_recrutement.dart';

/// Le serveur : la proposition s'en va quand la famille a repondu.
class _Serveur implements PortSuiviDemandes, PortContreProposition {
  _Serveur({this.panne = false, this.propose = true, this.refus});

  bool panne;
  bool propose;
  String? refus;
  final List<bool> reponses = <bool>[];

  @override
  Stream<List<SuiviDemande>> suivre() => panne
      ? Stream<List<SuiviDemande>>.error(StateError('lecture'))
      : Stream<List<SuiviDemande>>.value(<SuiviDemande>[
          SuiviDemande(
            demandeId: 'd1',
            eleveId: 'e1',
            prenom: 'Yusuf',
            etape: EtapeDemande.envoyee,
            creneau: creneauDeTest(),
            fuseauIana: 'Europe/Paris',
            contreProposition: propose
                ? ContrePropositionFamille(
                    jours: const <int>[1, 3, 5],
                    heures: const <int>[18, 18, 18],
                    echeance: DateTime(2099, 12, 27, 18),
                  )
                : null,
          ),
        ]);

  @override
  Future<ReponseGeste> repondre(
    String demande, {
    required bool accepte,
    required String cle,
  }) async {
    if (refus != null) throw GesteRefuse(refus!);
    reponses.add(accepte);
    propose = false;
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<void> retirer(String eleve) async {}
}

Future<PortSuiviAttenteFaux> _monter(
  WidgetTester tester,
  _Serveur serveur, {
  bool accueil = false,
  CheminsAttente chemins = CheminsAttente.tuteur,
  double largeur = 390,
  double echelle = 1,
}) async {
  final PortSuiviAttenteFaux attente = PortSuiviAttenteFaux(<SuiviAttente>[
    suiviDeTest(),
  ]);
  await monterRecrutement(
    tester,
    chemin: '/tuteur',
    ecran: (_) => accueil
        ? Scaffold(
            body: SingleChildScrollView(
              child: CarteSuiviAttente(chemins: chemins),
            ),
          )
        : SuiviAttentePage(demandeId: 'd1', chemins: chemins),
    autres: const <String>['/tuteur/attente/:demandeId'],
    surcharges: <Override>[
      portSuiviAttenteProvider.overrideWithValue(attente),
      portSuiviDemandesProvider.overrideWithValue(serveur),
      portContrePropositionProvider.overrideWithValue(serveur),
    ],
    largeur: largeur,
    echelle: echelle,
  );
  await tester.pumpAndSettle();
  return attente;
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

void main() {
  for (final bool accepte in <bool>[true, false]) {
    testWidgets(
      'dans le suivi : la famille ${accepte ? 'accepte' : 'refuse'}',
      (WidgetTester tester) async {
        final _Serveur serveur = _Serveur();
        final PortSuiviAttenteFaux attente = await _monter(tester, serveur);
        expect(_cle('autre-creneau-d1'), findsOneWidget);
        expect(find.text(t.cy.famille.etatProposee), findsOneWidget);
        final int lectures = attente.lectures;
        final Finder bouton = _cle(
          accepte ? 'demande-accepter-d1' : 'demande-refuser-d1',
        );
        await tester.ensureVisible(bouton);
        await tester.tap(bouton);
        await tester.pumpAndSettle();
        expect(serveur.reponses, <bool>[accepte]);
        // Repondu : plus rien n'est demande, et le suivi s'est relu (le creneau
        // accepte s'y lit).
        expect(_cle('autre-creneau-d1'), findsNothing);
        expect(attente.lectures, greaterThan(lectures));
      },
    );
  }

  testWidgets(
    'le serveur refuse : la cause se dit, la reponse reste possible',
    (WidgetTester tester) async {
      await _monter(tester, _Serveur(refus: 'plus_de_place'));
      await tester.ensureVisible(_cle('demande-accepter-d1'));
      await tester.tap(_cle('demande-accepter-d1'));
      await tester.pumpAndSettle();
      expect(_cle('demande-reponse-d1'), findsOneWidget);
      expect(find.text(t.cy.famille.acceptee), findsNothing);
    },
  );

  test('la reponse du serveur : qui, quoi, depuis quand', () {
    SuiviDemande demande(Map<String, Object?> plus) => SuiviDemande(
      demandeId: 'd1',
      eleveId: 'e1',
      prenom: 'Yusuf',
      etape: EtapeDemande.envoyee,
      creneau: creneauDeTest(),
      fuseauIana: 'Europe/Paris',
      contreProposition: ContrePropositionFamille.depuisJson(<String, Object?>{
        'jours': <int>[2],
        'heures_locales': <int>[18],
        ...plus,
      }),
    );
    final SuiviDemande refusee = demande(const <String, Object?>{
      'reponse': 'refusee',
      'repondu_le': '2026-12-23T12:00:00.000000Z',
      'repondu_par': 'Bilal',
    });
    // Repondu : plus rien n'est demande, la reponse reste dite.
    expect(refusee.contreProposition, isNull);
    final String dit = ligneAutreCreneauRepondu(refusee)!;
    expect(dit, contains('refusé par Bilal le mercredi 23 décembre'));
    expect(dit, contains('mardi'));
    expect(
      ligneAutreCreneauRepondu(
        demande(const <String, Object?>{'reponse': 'acceptee'}),
      ),
      startsWith('Autre créneau accepté'),
    );
    // Rien de repondu ; ou une reponse inconnue : rien n'est demande ni dit.
    expect(
      ligneAutreCreneauRepondu(demande(const <String, Object?>{})),
      isNull,
    );
    final SuiviDemande inconnue = demande(const <String, Object?>{
      'reponse': 'autre',
    });
    expect(inconnue.contreProposition, isNull);
    expect(inconnue.autreCreneauRepondu, isNull);
  });

  testWidgets('rien de propose : aucune carte', (WidgetTester tester) async {
    await _monter(tester, _Serveur(propose: false));
    expect(_cle('autre-creneau-d1'), findsNothing);
    expect(_cle('autre-creneau-erreur'), findsNothing);
  });

  testWidgets('lecture en echec : dite, avec « Reessayer »', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Serveur(panne: true));
    expect(_cle('autre-creneau-erreur'), findsOneWidget);
  });

  testWidgets('l enfant ne repond pas a la place de son tuteur', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Serveur(), chemins: CheminsAttente.enfant);
    expect(_cle('autre-creneau-d1'), findsNothing);
  });

  testWidgets('l accueil dit qu une reponse est attendue, et avant quand', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Serveur(), accueil: true);
    expect(_cle('carte-attente-autre-creneau-d1'), findsOneWidget);
    await _monter(tester, _Serveur(propose: false), accueil: true);
    expect(_cle('carte-attente-autre-creneau-d1'), findsNothing);
  });

  testWidgets('320 px, texte double : rien ne deborde', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Serveur(), largeur: 320, echelle: 2);
    expect(tester.takeException(), isNull);
  });

  group('Capture : AUTRE-CRENEAU', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String nom, double largeur, AppLocale langue)
        in const <(String, double, AppLocale)>[
          ('390-fr', 390, AppLocale.fr),
          ('1440-fr', 1440, AppLocale.fr),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _monter(tester, _Serveur(), accueil: true, largeur: largeur);
        await capturerVue(tester, 'accueil-$nom');
        await _monter(tester, _Serveur(), largeur: largeur);
        await capturerVue(tester, 'suivi-$nom');
      });
    }
  });
}
