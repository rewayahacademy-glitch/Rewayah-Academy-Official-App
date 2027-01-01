// L'accueil de l'eleve adulte dit le cours annule du jour et pourquoi, et «
// Rejoindre » ne passe plus sous la barre du bas du telephone.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/paiements_attendus.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/pastille_etat_seance.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/acces_finance/bandeau_paiement_attendu.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/carte_session.dart';

import '../../support/demo/classe_demo.dart';
import '../../support/fausse_presence_enseignant.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

const String _classe = 'classe-a1';
final DateTime _midi = DateTime(2026, 12, 23, 12);

/// La barre basse flottante de la coquille, dans l'encart de la page.
const double _barre = 96;

Seance _seance(
  DateTime debut, {
  StatutSeance statut = StatutSeance.annulee,
  MotifAnnulation? motif,
}) => Seance(
  id: 's-${debut.toIso8601String()}',
  debut: debut,
  fin: debut.add(const Duration(minutes: 90)),
  statut: statut,
  eleveId: 'p-adulte',
  elevePrenom: 'Karim',
  eleveIdentifiant: '',
  enseignantId: 'e1',
  enseignantPrenom: 'Omar',
  enseignantIdentifiant: '',
  motifAnnulation: motif,
);

Future<int Function()> _monter(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  EtatDemoClasse etat = EtatDemoClasse.fenetreOuverte,
  List<Seance> seances = const <Seance>[],
  bool? enseignant,
  Duration? avant,
  bool doit = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  int entrees = 0;
  final SessionClockVM horloge = avant == null
      ? DonneesClasseDemo.horloge(etat)
      : SessionClockVM.depuisFenetre(
          fenetre: DonneesClasseDemo.fenetre,
          maintenantServeurUtc: DonneesClasseDemo.debutUtc.subtract(avant),
          horlogeUtilisateur: DonneesClasseDemo.horlogeUtilisateur,
          sessionId: 'demo-seance-an-nour',
        );
  final GroupSummaryVM groupe = DonneesClasseDemo.groupe(etat)
      .avecHorloge(horloge);
  await tester.pumpWidget(
    hote(
      Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: const EdgeInsets.only(bottom: _barre)),
          child: AccueilAdultePage(
            onRejoindre: (GroupSummaryVM _) => entrees++,
          ),
        ),
      ),
      surcharges: <Override>[
        if (doit) ...<Override>[
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(
              const SessionState(resolue: true, profileId: 'p-adulte'),
            ),
          ),
          paiementsAttendusProvider.overrideWith(
            (Ref _) async => <String, PaiementAttendu>{
              'p-adulte': PaiementAttendu(
                eleveId: 'p-adulte',
                montant: const Montant(6500, 'USD'),
                mois: <DateTime>[DateTime(2027)],
                ferme: false,
              ),
            },
          ),
        ],
        accueilAdulteProvider.overrideWith(
          (Ref _) async =>
              const AccueilAdulteVM(prenom: 'Karim', groupeId: _classe),
        ),
        seancesProvider.overrideWith((Ref _) async => seances),
        horlogeAppareilProvider.overrideWithValue(() => _midi),
        groupeProvider(_classe).overrideWith((Ref _) async => groupe),
        horlogeGroupeProvider(_classe)
            .overrideWith((Ref _) => Stream<SessionClockVM>.value(horloge)),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        if (enseignant != null)
          portSalleAttenteProvider.overrideWithValue(
            FaussePresenceEnseignant(present: enseignant),
          ),
        accesAppelantProvider.overrideWithValue(
          const AsyncData<AccesBeneficiaire?>(null),
        ),
      ],
    ),
  );
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return () => entrees;
}

void main() {
  final Finder annulee = find.byKey(AccueilAdultePage.annuleeKey);
  final Finder epingle = find.byKey(AccueilAdultePage.rejoindreEpingleKey);
  final Finder rejoindre = find.text(t.classe.entree.rejoindre);

  group('le cours annule d aujourd hui', () {
    testWidgets('se dit, avec son heure et son motif', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        etat: EtatDemoClasse.aVenir,
        seances: <Seance>[
          _seance(
            DateTime(2026, 12, 23, 18),
            motif: MotifAnnulation.depuis(texte: 'Changement de jour'),
          ),
        ],
      );
      expect(annulee, findsOneWidget);
      Finder dans(String texte) =>
          find.descendant(of: annulee, matching: find.textContaining(texte));
      expect(dans('18:00'), findsOneWidget);
      expect(dans(t.tuteur.accueil.seanceAnnulee), findsOneWidget);
      expect(dans('Changement de jour'), findsOneWidget);
      expect(
        find.descendant(of: annulee, matching: find.byType(PastilleEtatSeance)),
        findsOneWidget,
      );
    });

    testWidgets('sans motif ecrit : il le dit, il n en invente pas', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        etat: EtatDemoClasse.aVenir,
        seances: <Seance>[_seance(DateTime(2026, 12, 23, 18))],
      );
      expect(find.text(t.etat.motifNonCommunique), findsOneWidget);
    });

    testWidgets('demain, hier, deja passe, ou tenu : rien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        etat: EtatDemoClasse.aVenir,
        seances: <Seance>[
          _seance(DateTime(2026, 12, 22, 18)),
          _seance(DateTime(2026, 12, 23, 8)),
          _seance(DateTime(2026, 12, 23, 18), statut: StatutSeance.planifiee),
          _seance(DateTime(2026, 12, 24, 18)),
        ],
      );
      expect(annulee, findsNothing);
    });
  });

  group('l enseignant est en classe', () {
    final p = t.classe.enseignantEnClasse;
    testWidgets(
      'dit sur la carte ; « Séance en direct » seulement s il est la',
      (WidgetTester tester) async {
        await _monter(tester, etat: EtatDemoClasse.enDirect, enseignant: true);
        expect(find.text(p.present), findsOneWidget);
        expect(find.textContaining(t.classe.entree.enDirect), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await _monter(tester, etat: EtatDemoClasse.enDirect, enseignant: false);
        expect(find.text(p.pasEncore), findsOneWidget);
        expect(
          find.textContaining(t.classe.entree.heureDuCours),
          findsOneWidget,
        );
        expect(find.textContaining(t.classe.entree.enDirect), findsNothing);
      },
    );

    testWidgets('salle fermee : rien', (WidgetTester tester) async {
      await _monter(tester, etat: EtatDemoClasse.aVenir, enseignant: true);
      expect(find.text(p.present), findsNothing);
    });
  });

  // PAYER-SE-VOIT (directeur, 01/01/2027).
  group('un paiement du', () {
    final Finder payer = find.byKey(BandeauPaiementAttendu.payerKey);
    ActionPrincipale bouton(WidgetTester tester, Finder f) =>
        tester.widget<ActionPrincipale>(f);

    testWidgets('« Payer » en tete, seul bouton plein ; « Essayer » n est pas '
        'epingle', (WidgetTester tester) async {
      await _monter(tester, doit: true, avant: const Duration(minutes: 15));
      expect(bouton(tester, payer).niveau, NiveauAction.principale);
      expect(tester.getBottomLeft(payer).dy, lessThan(844 - _barre));
      expect(
        tester.getTopLeft(find.byType(CarteSession, skipOffstage: false)).dy,
        greaterThan(tester.getBottomLeft(payer).dy),
      );
      expect(epingle, findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('a l heure du cours : « Rejoindre » garde le plein', (
      WidgetTester tester,
    ) async {
      await _monter(tester, doit: true, avant: const Duration(minutes: 4));
      expect(epingle, findsOneWidget);
      expect(bouton(tester, payer).niveau, NiveauAction.secondaire);
      verifierUnSeulBoutonPlein(tester);
    });
  });

  group('« Rejoindre » au telephone', () {
    testWidgets('visible sans defiler, au-dessus de la barre du bas, une seule '
        'fois ; il fait entrer', (WidgetTester tester) async {
      final int Function() entrees = await _monter(tester);
      expect(epingle, findsOneWidget);
      expect(rejoindre, findsOneWidget);
      expect(tester.getRect(rejoindre).bottom, lessThan(844 - _barre));
      // La carte garde sa phrase.
      expect(
        find.textContaining(RegExp(r'^dans \d+.min$'), skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(rejoindre);
      expect(entrees(), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('salle fermee : rien n est epingle', (
      WidgetTester tester,
    ) async {
      await _monter(tester, etat: EtatDemoClasse.aVenir);
      expect(epingle, findsNothing);
    });

    for (final Size taille in const <Size>[Size(1280, 900), Size(844, 390)]) {
      testWidgets('${taille.width.toInt()} de large : le bouton reste dans la '
          'carte', (WidgetTester tester) async {
        await _monter(tester, taille: taille);
        expect(epingle, findsNothing);
        expect(
          find.text(t.classe.entree.rejoindre, skipOffstage: false),
          findsOneWidget,
        );
      });
    }
  });
}
