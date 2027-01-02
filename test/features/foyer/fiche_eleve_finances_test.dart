// FI-6a (guide Finance V4 §5.2, §8 F3 ; maquettes 02 et 06) : la sous-page
// « Finances » de la fiche eleve. Atteinte depuis le Foyer puis la fiche,
// sur le vrai routeur ; les huit cas du lot F3 (aucune remise, 3e membre,
// 4e membre, prorata, avoir, taxe, periode financee a solde nul, solde
// positif sans periode financee) ; « Recharger Mariam » ouvre la recharge
// avec Mariam cochee ; le lien « Mouvements » (FI-6b) ; etats chargement,
// contenu, vide, erreur, hors ligne et production ; 320 px texte x2 et 1440 px, clair et sombre, LTR et RTL.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/finance/politique_commerciale.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/badge_periode_financee.dart';
import 'package:rewayah_academy/core/widgets/bandeau_attention.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/ligne_cle_valeur.dart';
import 'package:rewayah_academy/core/widgets/ligne_finance.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/pastille_financiere.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/compte/donnees_compte.dart'
    show paiementsFoyerProvider;
import 'package:rewayah_academy/features/documents_attestes/section_attestes.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/fiche_eleve_page.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';
import 'package:rewayah_academy/features/foyer/ligne_membre.dart';

import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/documents_attestes.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import 'support_serveur_paiement.dart' show ListeAPayer;

/// Le 4 octobre 2026 a midi, dans le mois de reference de la demonstration.
final DateTime _maintenant = DateTime(2026, 10, 4, 12);

const String _mariam = DonneesFinanceDemo.mariamId;

/// Un foyer dont les eleves ont les identifiants des finances [profils].
FauxServiceAppairage _foyer(List<FinancesProfil> profils) =>
    FauxServiceAppairage()
      ..elevesRendus = <EleveDuFoyer>[
        for (final FinancesProfil p in profils)
          EleveDuFoyer(
            id: p.profilId,
            prenom: p.prenom,
            identifiantImmuable: 'STUD-FI-${p.profilId}',
            mode: InterfaceMode.standard,
            camera: CameraPolicy.allowed,
          ),
      ];

/// Un port des finances qui rend [lecture] : des donnees injectees, un
/// echec ou une attente sans fin. Aucun calcul : les montants sont ecrits.
class _PortFinances implements PortPaiementsFoyer {
  _PortFinances(this.lecture);

  final Future<FinancesFoyer> Function() lecture;

  @override
  Future<FinancesFoyer> finances() => lecture();

  @override
  Future<PageCurseur<PaiementFoyer>> historique({String? curseur}) async =>
      const PageCurseur<PaiementFoyer>.vide();

  @override
  Future<PaiementFoyer?> detail(String id) async => null;

  @override
  Future<SoldesFoyer> soldes() async =>
      const SoldesFoyer(beneficiaires: <SoldeBeneficiaire>[]);

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) async => const PageCurseur<MouvementProfil>.vide();

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) async =>
      <MouvementFoyer>[];
}

/// La remise de rang rendue par la demonstration pour le membre payant de
/// rang [rang], en unites mineures negatives : le tarif enfant moins la
/// remise en pour mille de la politique (arrondi du serveur).
int _remiseAttendue(int rang) {
  final PolitiqueCommerciale p = DonneesFinanceDemo.politiqueLancement;
  return -((p.tarifEnfant.mineur * p.remiseRangPour(rang)!.pourMille! + 500) ~/
      1000);
}

/// Mariam avec des lignes injectees (prorata, avoir, taxe) : le total est
/// ecrit par la « source », jamais calcule par l'ecran.
FinancesFoyer _mariamAvec(List<LigneMensualite> lignes, Montant total) {
  final FinancesProfil base = DonneesFinanceDemo.profils(
    JeuFoyerFinance.unProfil,
  ).single;
  final FinancesProfil m = FinancesProfil(
    profilId: base.profilId,
    prenom: base.prenom,
    cleAccent: base.cleAccent,
    estAdulte: false,
    classe: base.classe,
    age: base.age,
    etat: base.etat,
    solde: base.solde,
    periode: base.periode,
    prochainDebit: ProchainDebit(
      date: DonneesFinanceDemo.moisSuivant,
      montant: total,
    ),
    mensualite: total,
    lignesMensualite: lignes,
  );
  return FinancesFoyer(
    synthese: DonneesFinanceDemo.finances(JeuFoyerFinance.unProfil).synthese,
    profils: <FinancesProfil>[m],
  );
}

/// Mariam dans l'etat [etat], ecrit par la « source » : periode, manque,
/// fin de conservation et debit attendu sont injectes, jamais calcules.
FinancesFoyer _mariamEnEtat(
  EtatFinancier etat, {
  required bool periodeFinancee,
  Montant? manque,
  DateTime? finConservation,
}) {
  final FinancesProfil base = DonneesFinanceDemo.profils(
    JeuFoyerFinance.unProfil,
  ).single;
  final FinancesProfil m = FinancesProfil(
    profilId: base.profilId,
    prenom: base.prenom,
    cleAccent: base.cleAccent,
    estAdulte: false,
    classe: base.classe,
    age: base.age,
    etat: etat,
    solde: base.solde,
    periode: periodeFinancee ? base.periode : null,
    prochainDebit: ProchainDebit(
      date: periodeFinancee
          ? DonneesFinanceDemo.moisSuivant
          : DonneesFinanceDemo.debutMois,
      montant: base.mensualite,
    ),
    mensualite: base.mensualite,
    lignesMensualite: base.lignesMensualite,
    manque: manque,
    finConservation: finConservation,
  );
  return FinancesFoyer(
    synthese: DonneesFinanceDemo.finances(JeuFoyerFinance.unProfil).synthese,
    profils: <FinancesProfil>[m],
  );
}

/// Mariam, son mois d'octobre regle : [lignes] et [total] sont ceux de la
/// facture deja reglee, [suivant] le debit de novembre, comme le serveur les
/// rend. Sans [facture], aucune periode : l'acces offert avant la premiere.
FinancesFoyer _octobreRegle({
  required List<LigneMensualite> lignes,
  required Montant total,
  Montant? suivant,
  int solde = 0,
  EtatFinancier etat = EtatFinancier.finance,
  bool facture = true,
}) {
  final FinancesProfil base = DonneesFinanceDemo.profils(
    JeuFoyerFinance.unProfil,
  ).single;
  return FinancesFoyer(
    synthese: DonneesFinanceDemo.finances(JeuFoyerFinance.unProfil).synthese,
    profils: <FinancesProfil>[
      FinancesProfil(
        profilId: base.profilId,
        prenom: base.prenom,
        cleAccent: base.cleAccent,
        estAdulte: false,
        classe: base.classe,
        age: base.age,
        etat: etat,
        solde: DonneesFinanceDemo.usd(solde),
        periode: facture ? base.periode : null,
        prochainDebit: suivant == null
            ? null
            : ProchainDebit(
                date: DonneesFinanceDemo.moisSuivant,
                montant: suivant,
              ),
        mensualite: total,
        lignesMensualite: lignes,
      ),
    ],
  );
}

/// La ligne du debit : sa cle et sa valeur affichees.
(String, String) _ligneDebit(WidgetTester tester) {
  final LigneCleValeur l = tester.widget<LigneCleValeur>(
    find.byKey(FinancesElevePage.debitKey),
  );
  return (l.cle, l.valeur);
}

PaiementFoyer _paiement(String id, {required bool recu}) => PaiementFoyer(
  id: id,
  montantMineur: 5500,
  devise: 'USD',
  statutServeur: 'confirme',
  date: DateTime.utc(2026, 10, 3),
  justificatifDisponible: recu,
);

Future<GoRouter> _monter(
  WidgetTester tester, {
  JeuFoyerFinance jeu = JeuFoyerFinance.unARegulariser,
  PortPaiementsFoyer? port,
  PortRechargeFoyer? recharge,
  PortDocumentsAttestes? recus,
  List<PaiementFoyer>? paiements,
  bool avecFinances = true,
  bool horsLigne = false,
  String? depart,
  Size taille = const Size(390, 2400),
  double echelle = 1,
  Brightness luminosite = Brightness.light,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: _foyer(DonneesFinanceDemo.profils(jeu)),
        ),
        horlogeFoyerProvider.overrideWithValue(() => _maintenant),
        if (recus != null)
          portDocumentsAttestesProvider.overrideWithValue(recus),
        if (paiements != null)
          paiementsFoyerProvider.overrideWith(
            (Ref _, String? curseur) async =>
                PageCurseur<PaiementFoyer>.enMemoire(
                  paiements,
                  curseur: curseur,
                ),
          ),
        if (horsLigne)
          horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(true)),
        if (avecFinances) ...<Override>[
          portPaiementsFoyerProvider.overrideWithValue(
            port ?? PaiementsFoyerFinanceDemo(jeu),
          ),
          portPolitiquesCommercialesProvider.overrideWithValue(
            const PolitiquesCommercialesDemo(),
          ),
          portPolitiqueFamilleProvider.overrideWithValue(
            const PolitiqueFamilleDemo(),
          ),
          portRechargeFoyerProvider.overrideWithValue(
            recharge ?? const RechargeFoyerFinanceDemo(),
          ),
        ],
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MediaQuery(
              data: MediaQueryData(
                size: taille,
                textScaler: TextScaler.linear(echelle),
              ),
              child: MaterialApp.router(
                theme: AppTheme.pour(InterfaceMode.standard, luminosite),
                routerConfig: routeur,
                builder: (BuildContext _, Widget? enfant) =>
                    Directionality(textDirection: sens, child: enfant!),
              ),
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart ?? Routes.tuteurFoyer);
  await stabiliser(tester);
  return routeur;
}

String _chemin(String id) => Routes.ficheEleveSousPage(id, 'finances');

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
}

Finder _etat(NatureEtat nature) => find.byWidgetPredicate(
  (Widget w) => w is EtatSysteme && w.nature == nature,
);

/// Les libelles des lignes de la decomposition affichees, total compris.
List<String> _lignes(WidgetTester tester) => <String>[
  for (final LigneFinance l in tester.widgetList<LigneFinance>(
    find.byType(LigneFinance),
  ))
    l.libelle,
];

/// La ligne de decomposition [libelle] porte le montant [montant] ecrit.
void _attendreLigne(String libelle, String montant) {
  final Finder ligne = find.byWidgetPredicate(
    (Widget w) => w is LigneFinance && w.libelle == libelle,
  );
  expect(ligne, findsOneWidget, reason: libelle);
  expect(
    find.descendant(of: ligne, matching: find.text(montant)),
    findsOneWidget,
    reason: '$libelle : $montant',
  );
}

FinancesProfil _profil(JeuFoyerFinance jeu, String id) =>
    DonneesFinanceDemo.profils(jeu)
        .firstWhere((FinancesProfil p) => p.profilId == id);

void main() {
  group('Atteinte et recharge', () {
    testWidgets('Foyer -> fiche de Mariam -> Finances, onglet Foyer actif, '
        'retour a la fiche', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(tester);
      await _toucher(tester, find.text('Mariam').first);
      expect(lieu(routeur), Routes.ficheElevePour(_mariam));
      // Sous 1200, les onglets Général / Finances, pas une ligne du groupe des
      // parametres.
      final Finder onglets = find.byKey(OngletsFiche.cle);
      expect(onglets, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(FicheElevePage.parametresKey),
          matching: find.text(t.ficheEleve.lignes.finances),
        ),
        findsNothing,
      );
      await _toucher(
        tester,
        find.descendant(
          of: onglets,
          matching: find.text(t.ficheEleve.onglets.finances),
        ),
      );
      expect(lieu(routeur), _chemin(_mariam));
      // Sur Finances, les memes onglets, « Finances » selectionne ; «
      // Général » ramene a la fiche.
      expect(
        tester.widget<OngletsFiche>(find.byType(OngletsFiche)).actif,
        OngletFiche.finances,
      );
      expect(find.byType(FinancesElevePage), findsOneWidget);
      expect(tester.widget<NavShell>(find.byType(NavShell)).indexActif, 3);
      verifierUnSeulBoutonPlein(tester);

      await _toucher(tester, find.byType(DisqueRetour));
      expect(lieu(routeur), Routes.ficheElevePour(_mariam));
      expect(tester.takeException(), isNull);
    });

    // NAV-FAMILLE-ENSEIGNANT, critere NAV-07 : aucune boucle entre Finances
    // et Mouvements.
    testWidgets('NAV-07 : fiche -> Finances -> Mouvements ; retour, '
        'Finances ; retour, la fiche', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(tester);
      await _toucher(tester, find.text('Mariam').first);
      expect(lieu(routeur), Routes.ficheElevePour(_mariam));
      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(OngletsFiche.cle),
          matching: find.text(t.ficheEleve.onglets.finances),
        ),
      );
      expect(find.byType(FinancesElevePage), findsOneWidget);
      await _toucher(tester, find.byKey(FinancesElevePage.mouvementsKey));
      expect(lieu(routeur), Routes.ficheEleveSousPage(_mariam, 'mouvements'));
      await _toucher(tester, find.byType(DisqueRetour).last);
      expect(lieu(routeur), _chemin(_mariam));
      expect(find.byType(FinancesElevePage), findsOneWidget);
      await _toucher(tester, find.byType(DisqueRetour).last);
      expect(lieu(routeur), Routes.ficheElevePour(_mariam));
      await _toucher(tester, find.byType(DisqueRetour).last);
      expect(lieu(routeur), Routes.tuteurFoyer);
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Recharger Mariam » ouvre la recharge avec Mariam cochee', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester, depart: _chemin(_mariam));
      final Finder bouton = find.byKey(FinancesElevePage.rechargerKey);
      expect(
        tester.widget<ActionPrincipale>(bouton).libelle,
        // Son mois d'octobre est paye : le bouton nomme le suivant.
        t.foyer.finances.rechargerMoisPour(
          mois: t.commun.dates.mois[10],
          prenom: 'Mariam',
        ),
      );
      await _toucher(tester, bouton);
      expect(routeur.state.uri.path, Routes.tuteurFoyerRecharge);
      expect(routeur.state.uri.queryParameters['profils'], _mariam);
      expect(
        tester
            .widget<RechargeFoyerPage>(find.byType(RechargeFoyerPage))
            .preselection,
        <String>{_mariam},
      );
    });

    testWidgets('le lien « Mouvements » ouvre l historique du profil (FI-6b)', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester, depart: _chemin(_mariam));
      await _toucher(tester, find.byKey(FinancesElevePage.mouvementsKey));
      expect(lieu(routeur), Routes.ficheEleveSousPage(_mariam, 'mouvements'));
    });

    testWidgets('sans source (production, second adulte) : aucune ligne '
        '« Finances » dans la fiche', (WidgetTester tester) async {
      await _monter(
        tester,
        avecFinances: false,
        depart: Routes.ficheElevePour(_mariam),
      );
      expect(find.byType(FicheElevePage), findsOneWidget);
      expect(find.text(t.ficheEleve.lignes.finances), findsNothing);
    });
  });

  group('Revue FI-VAGUE-R (R2-01 a R2-06)', () {
    testWidgets('R2-02 : « Général » ramene a la fiche ; 1440 : aucun '
        'segmente, la ligne « Finances » du groupe y mene', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester, depart: _chemin(_mariam));
      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(OngletsFiche.cle),
          matching: find.text(t.ficheEleve.onglets.general),
        ),
      );
      expect(lieu(routeur), Routes.ficheElevePour(_mariam));

      final GoRouter bureau = await _monter(
        tester,
        depart: Routes.ficheElevePour(_mariam),
        taille: const Size(1440, 1600),
      );
      expect(find.byKey(OngletsFiche.cle), findsNothing);
      expect(
        find.text(PastilleFinanciere.libelleDe(EtatFinancier.finance)),
        findsOneWidget,
      );
      await _toucher(tester, find.text(t.ficheEleve.lignes.finances));
      expect(lieu(bureau), _chemin(_mariam));
      expect(find.byKey(OngletsFiche.cle), findsNothing);
    });

    testWidgets('sans source : aucun onglet sur la fiche', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        avecFinances: false,
        depart: Routes.ficheElevePour(_mariam),
      );
      expect(find.byKey(OngletsFiche.cle), findsNothing);
    });

    testWidgets('R2-01 : 1440, trois colonnes (identite et parametres, vue '
        'et actions, historique et « Voir tout »), bandeau du bas a trois '
        'faits, titre « Mariam · Finances » et chemin « Foyer › Mariam »', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        depart: _chemin(_mariam),
        taille: const Size(1440, 1600),
      );
      expect(
        find.text(t.ficheEleve.finances.titreBureau(prenom: 'Mariam')),
        findsOneWidget,
      );
      expect(find.byKey(FilArianeFiche.foyerKey), findsOneWidget);
      expect(
        find.text(t.nav.filAriane.suite(libelle: 'Mariam')),
        findsOneWidget,
      );
      final Rect gauche = tester.getRect(
        find.byKey(FinancesElevePage.colonneIdentiteKey),
      );
      final Rect milieu = tester.getRect(find.byKey(FinancesElevePage.vueKey));
      final Rect droite = tester.getRect(
        find.byKey(FinancesElevePage.historiqueKey),
      );
      expect(gauche.right, lessThan(milieu.left));
      expect(milieu.right, lessThan(droite.left));
      // Le groupe existant des parametres, sans la ligne « Finances ».
      final Finder parametres = find.descendant(
        of: find.byKey(FinancesElevePage.colonneIdentiteKey),
        matching: find.byKey(FicheElevePage.parametresKey),
      );
      expect(parametres, findsOneWidget);
      expect(
        find.descendant(
          of: parametres,
          matching: find.text(t.ficheEleve.lignes.finances),
        ),
        findsNothing,
      );
      // L'historique : les derniers mouvements rendus.
      expect(
        find.descendant(
          of: find.byKey(FinancesElevePage.historiqueKey),
          matching: find.text(t.ficheEleve.mouvements.nature.recharge),
        ),
        findsOneWidget,
      );
      // Le bandeau du bas : trois faits, la note sur les absences comprise.
      final Finder bas = find.byKey(FinancesElevePage.bandeauBasKey);
      for (final String fait in <String>[
        t.ficheEleve.finances.faitSeance,
        t.ficheEleve.finances.faitPeriode,
        t.ficheEleve.finances.noteAbsences,
      ]) {
        expect(
          find.descendant(of: bas, matching: find.text(fait)),
          findsOneWidget,
          reason: fait,
        );
      }
      expect(find.byKey(FinancesElevePage.noteAbsencesKey), findsNothing);
      expect(find.byKey(OngletsFiche.cle), findsNothing);
      // Un seul acces aux mouvements : « Voir tout ».
      expect(find.byKey(FinancesElevePage.mouvementsKey), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      await _toucher(tester, find.byKey(FinancesElevePage.voirToutKey));
      expect(lieu(routeur), Routes.ficheEleveSousPage(_mariam, 'mouvements'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('1440 : « Foyer » du fil d Ariane mene au Foyer', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        depart: _chemin(_mariam),
        taille: const Size(1440, 1600),
      );
      await _toucher(tester, find.byKey(FilArianeFiche.foyerKey));
      expect(lieu(routeur), Routes.tuteurFoyer);
      expect(tester.takeException(), isNull);
    });

    testWidgets('R2-03 et R2-04 : 390, la note sur les absences sous la vue, '
        'puis « Recharger Mariam », puis « Voir les mouvements » 8 dessous', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: _chemin(_mariam));
      expect(t.ficheEleve.finances.voirMouvements, 'Voir les mouvements');
      final Finder note = find.byKey(FinancesElevePage.noteAbsencesKey);
      expect(
        find.descendant(
          of: note,
          matching: find.text(t.ficheEleve.finances.noteAbsences),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(FinancesElevePage.mouvementsKey),
          matching: find.text('Voir les mouvements'),
        ),
        findsOneWidget,
      );
      final Rect vue = tester.getRect(find.byKey(FinancesElevePage.vueKey));
      final Rect rectNote = tester.getRect(note);
      final Rect bouton = tester.getRect(
        find.byKey(FinancesElevePage.rechargerKey),
      );
      final Rect lien = tester.getRect(
        find.byKey(FinancesElevePage.mouvementsKey),
      );
      expect(rectNote.top, greaterThanOrEqualTo(vue.bottom));
      expect(bouton.top, greaterThan(rectNote.bottom));
      expect(lien.top - bouton.bottom, 8);
    });

    testWidgets('R2-06 : la periode financee une seule fois, dans la vue '
        'financiere, jamais sous l identite', (WidgetTester tester) async {
      await _monter(tester, depart: _chemin(_mariam));
      final Finder periode = find.byType(BadgePeriodeFinancee);
      expect(periode, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(FinancesElevePage.vueKey),
          matching: periode,
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(FinancesElevePage.identiteKey),
          matching: periode,
        ),
        findsNothing,
      );
    });
  });

  // R4 et R5 du directeur (24/12/2026) : un mois paye n'est plus a payer, une
  // personne exoneree n'a aucun bouton « Payer ».
  group('Mois paye, acces offert', () {
    final Montant tarif = DonneesFinanceDemo.politiqueLancement.tarifEnfant;
    Montant usd(int dollars) => DonneesFinanceDemo.usd(dollars);
    final Finder payer = find.byKey(FinancesElevePage.rechargerKey);
    final String octobre = deDevant(t.commun.dates.mois[9]);

    /// Rien ne presente le mois regle comme une somme encore due.
    void rienDeDu() {
      expect(find.text(t.ficheEleve.finances.total), findsNothing);
      expect(find.text(t.ficheEleve.finances.detailTitre), findsNothing);
      expect(find.text(t.ficheEleve.finances.mensualite), findsNothing);
      expect(find.textContaining('/ mois'), findsNothing);
    }

    testWidgets('premier mois au prorata, paye : « payé », jamais « Total à '
        'financer » ; « Payer » nomme le mois suivant', (
      WidgetTester tester,
    ) async {
      final Montant prorata = usd(-41);
      final Montant paye = usd(14);
      final GoRouter routeur = await _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async => _octobreRegle(
            lignes: <LigneMensualite>[
              LigneMensualite(
                nature: NatureLigneMensualite.tarif,
                montant: tarif,
              ),
              LigneMensualite(
                nature: NatureLigneMensualite.prorata,
                montant: prorata,
              ),
            ],
            total: paye,
            suivant: tarif,
          ),
        ),
        depart: _chemin(_mariam),
      );
      rienDeDu();
      expect(
        find.text(t.ficheEleve.finances.moisPaye(deMois: octobre)),
        findsOneWidget,
      );
      expect(_lignes(tester), <String>[
        t.ficheEleve.finances.tarifEnfant,
        t.ficheEleve.finances.prorata,
        t.ficheEleve.finances.totalPaye,
      ]);
      _attendreLigne(t.ficheEleve.finances.totalPaye, formaterMontant(paye));
      // Novembre se paie d'avance : le bouton le nomme, la somme se lit une
      // seule fois, au prochain debit.
      expect(
        tester.widget<ActionPrincipale>(payer).libelle,
        t.foyer.finances.rechargerMoisPour(
          mois: t.commun.dates.mois[10],
          prenom: 'Mariam',
        ),
      );
      expect(_ligneDebit(tester).$2, contains(formaterMontant(tarif)));
      await _toucher(tester, payer);
      expect(routeur.state.uri.path, Routes.tuteurFoyerRecharge);
      expect(routeur.state.uri.queryParameters['profils'], _mariam);
      expect(tester.takeException(), isNull);
    });

    for (final (String cas, Montant? suivant) in <(String, Montant?)>[
      ('novembre offert aussi', DonneesFinanceDemo.usd(0)),
      ('novembre deja ferme', null),
    ]) {
      testWidgets('acces offert ($cas) : rien a payer, aucun « Payer »', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          jeu: JeuFoyerFinance.unProfil,
          port: _PortFinances(
            () async => _octobreRegle(
              lignes: <LigneMensualite>[
                LigneMensualite(
                  nature: NatureLigneMensualite.tarif,
                  montant: tarif,
                ),
                LigneMensualite(
                  nature: NatureLigneMensualite.accesOffert,
                  montant: Montant(-tarif.mineur, tarif.devise),
                ),
              ],
              total: usd(0),
              suivant: suivant,
            ),
          ),
          depart: _chemin(_mariam),
        );
        rienDeDu();
        expect(payer, findsNothing);
        expect(
          find.text(t.ficheEleve.finances.moisRien(deMois: octobre)),
          findsOneWidget,
        );
        expect(find.text(t.ficheEleve.finances.totalPaye), findsNothing);
        expect(_lignes(tester), <String>[
          t.ficheEleve.finances.tarifEnfant,
          t.ficheEleve.finances.accesOffert,
          t.argent.soldes.aPayer,
        ]);
        _attendreLigne(t.argent.soldes.aPayer, formaterMontant(usd(0)));
        // Ses mouvements restent a un geste.
        expect(find.byKey(FinancesElevePage.mouvementsKey), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('acces offert qui finit : le premier mois a payer se paie', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async => _octobreRegle(
            lignes: <LigneMensualite>[
              LigneMensualite(
                nature: NatureLigneMensualite.tarif,
                montant: tarif,
              ),
              LigneMensualite(
                nature: NatureLigneMensualite.accesOffert,
                montant: Montant(-tarif.mineur, tarif.devise),
              ),
            ],
            total: usd(0),
            suivant: tarif,
          ),
        ),
        depart: _chemin(_mariam),
      );
      rienDeDu();
      expect(
        tester.widget<ActionPrincipale>(payer).libelle,
        t.foyer.finances.rechargerMoisPour(
          mois: t.commun.dates.mois[10],
          prenom: 'Mariam',
        ),
      );
    });

    for (final (String cas, Montant? suivant, int solde)
        in <(String, Montant?, int)>[
          ('le solde couvre novembre', tarif, tarif.mineur ~/ 100),
          ('novembre deja paye', null, 0),
        ]) {
      testWidgets('mois paye, $cas : aucun « Payer »', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          jeu: JeuFoyerFinance.unProfil,
          port: _PortFinances(
            () async => _octobreRegle(
              lignes: <LigneMensualite>[
                LigneMensualite(
                  nature: NatureLigneMensualite.tarif,
                  montant: tarif,
                ),
              ],
              total: tarif,
              suivant: suivant,
              solde: solde,
            ),
          ),
          depart: _chemin(_mariam),
        );
        rienDeDu();
        expect(payer, findsNothing);
        expect(
          find.text(t.ficheEleve.finances.moisPaye(deMois: octobre)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('mois suivant facture et non paye : la somme reste a financer '
        'et se paie', (WidgetTester tester) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async => _octobreRegle(
            etat: EtatFinancier.manque,
            lignes: <LigneMensualite>[
              LigneMensualite(
                nature: NatureLigneMensualite.tarif,
                montant: tarif,
              ),
            ],
            total: tarif,
            suivant: tarif,
          ),
        ),
        depart: _chemin(_mariam),
      );
      _attendreLigne(t.ficheEleve.finances.total, formaterMontant(tarif));
      expect(
        find.text(t.ficheEleve.finances.moisPaye(deMois: octobre)),
        findsNothing,
      );
      expect(
        tester.widget<ActionPrincipale>(payer).libelle,
        t.foyer.finances.rechargerPour(prenom: 'Mariam'),
      );
    });

    // Sans facture, les finances ne disent pas que l'acces est offert : le
    // serveur ne propose alors rien a payer.
    group('sans facture', () {
      Future<void> monter(
        WidgetTester tester,
        ListeAPayer liste, {
        EtatFinancier etat = EtatFinancier.finance,
      }) => _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async => _octobreRegle(
            etat: etat,
            facture: false,
            lignes: const <LigneMensualite>[],
            total: usd(0),
          ),
        ),
        recharge: liste,
        depart: _chemin(_mariam),
      );

      for (final EtatFinancier etat in <EtatFinancier>[
        EtatFinancier.finance,
        EtatFinancier.expire,
      ]) {
        testWidgets('${etat.name}, rien de propose (acces offert) : aucun '
            '« Payer »', (WidgetTester tester) async {
          await monter(
            tester,
            ListeAPayer.propose(_mariam, const <Montant>[]),
            etat: etat,
          );
          rienDeDu();
          expect(payer, findsNothing);
          expect(find.byKey(FinancesElevePage.mouvementsKey), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('un premier mois propose : il se paie', (
        WidgetTester tester,
      ) async {
        await monter(tester, ListeAPayer.propose(_mariam, <Montant>[tarif]));
        expect(
          tester.widget<ActionPrincipale>(payer).libelle,
          t.foyer.finances.rechargerPour(prenom: 'Mariam'),
        );
      });

      testWidgets('liste illisible : « Payer » reste, la page Paiement dira ce '
          'qui se paie', (WidgetTester tester) async {
        await monter(
          tester,
          ListeAPayer(() async => throw TimeoutException('coupure')),
        );
        expect(payer, findsOneWidget);
      });

      testWidgets('la liste tarde : « Payer » n apparait pas pour '
          'disparaitre', (WidgetTester tester) async {
        final Completer<List<BeneficiaireRecharge>> attente =
            Completer<List<BeneficiaireRecharge>>();
        await monter(tester, ListeAPayer(() => attente.future));
        expect(payer, findsNothing);
        attente.complete(<BeneficiaireRecharge>[
          BeneficiaireRecharge(
            id: _mariam,
            prenom: 'Mariam',
            montantsProposes: <Montant>[tarif],
          ),
        ]);
        await stabiliser(tester);
        expect(payer, findsOneWidget);
      });
    });

    // PAIEMENT-A-VERIFIER : les finances comptent encore comme due une somme
    // deja recue ; seule la liste sait qu'elle est a verifier. La lecture en
    // attente montre donc le bouton qui attend, sans rien ouvrir ; perdue, la
    // somme due se paie comme avant.
    for (final (String cas, Future<List<BeneficiaireRecharge>> Function() lire)
        in <(String, Future<List<BeneficiaireRecharge>> Function())>[
          ('en attente', () => Completer<List<BeneficiaireRecharge>>().future),
          ('perdue', () => Future<List<BeneficiaireRecharge>>.error('panne')),
        ]) {
      testWidgets('une somme due, la liste $cas', (WidgetTester tester) async {
        await _monter(
          tester,
          jeu: JeuFoyerFinance.unProfil,
          port: _PortFinances(
            () async => _mariamEnEtat(
              EtatFinancier.aRegulariser,
              periodeFinancee: false,
              manque: tarif,
            ),
          ),
          recharge: ListeAPayer(lire),
          depart: _chemin(_mariam),
        );
        expect(payer, findsOneWidget);
        expect(
          tester.widget<ActionPrincipale>(payer).enCours,
          cas == 'en attente',
        );
      });
    }
  });

  group('Les huit cas du lot F3', () {
    testWidgets('1. aucune remise : Mariam, rang 1, tarif et total seuls', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: _chemin(_mariam));
      final FinancesProfil m = _profil(JeuFoyerFinance.unARegulariser, _mariam);
      expect(_lignes(tester), <String>[
        t.ficheEleve.finances.tarifEnfant,
        t.ficheEleve.finances.totalPaye,
      ]);
      expect(find.text(t.ficheEleve.finances.remiseRang), findsNothing);
      _attendreLigne(
        t.ficheEleve.finances.totalPaye,
        formaterMontant(m.mensualite),
      );
      expect(find.byKey(FinancesElevePage.bandeauKey), findsNothing);
    });

    testWidgets('2. 3e membre : la remise rendue, en pour mille du tarif', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.tousFinances,
        depart: _chemin(DonneesFinanceDemo.aichaId),
      );
      final FinancesProfil a = _profil(
        JeuFoyerFinance.tousFinances,
        DonneesFinanceDemo.aichaId,
      );
      final LigneMensualite remise = a.lignesMensualite.singleWhere(
        (LigneMensualite l) => l.nature == NatureLigneMensualite.remiseRang,
      );
      expect(remise.montant.mineur, _remiseAttendue(3));
      // Le rang rendu par la source est dans le libelle.
      expect(remise.rang, 3);
      expect(find.text(t.ficheEleve.finances.remiseRang), findsNothing);
      _attendreLigne(
        t.ficheEleve.finances.remiseRangDe(rang: '3'),
        formaterMontant(remise.montant),
      );
      _attendreLigne(
        t.ficheEleve.finances.totalPaye,
        formaterMontant(a.mensualite),
      );
    });

    testWidgets('3. 4e membre : la remise rendue, celle du 3e rang', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.cinqProfils,
        depart: _chemin(DonneesFinanceDemo.youssefId),
      );
      final FinancesProfil y = _profil(
        JeuFoyerFinance.cinqProfils,
        DonneesFinanceDemo.youssefId,
      );
      final LigneMensualite remise = y.lignesMensualite.singleWhere(
        (LigneMensualite l) => l.nature == NatureLigneMensualite.remiseRang,
      );
      expect(remise.montant.mineur, _remiseAttendue(4));
      expect(remise.montant.mineur, _remiseAttendue(3));
      expect(remise.rang, 4);
      _attendreLigne(
        t.ficheEleve.finances.remiseRangDe(rang: '4'),
        formaterMontant(remise.montant),
      );
    });

    for (final (
          String nom,
          NatureLigneMensualite nature,
          String libelle,
          int usd,
          bool signe,
        )
        in <(String, NatureLigneMensualite, String, int, bool)>[
          (
            '4. prorata',
            NatureLigneMensualite.prorata,
            t.ficheEleve.finances.prorata,
            -20,
            false,
          ),
          (
            '5. avoir',
            NatureLigneMensualite.avoir,
            t.ficheEleve.finances.avoir,
            -5,
            false,
          ),
          (
            '6. taxe',
            NatureLigneMensualite.taxe,
            t.ficheEleve.finances.taxe,
            3,
            true,
          ),
        ]) {
      testWidgets('$nom : la ligne rendue, dans l ordre, total ecrit', (
        WidgetTester tester,
      ) async {
        final Montant tarif = DonneesFinanceDemo.politiqueLancement.tarifEnfant;
        final Montant total = Montant(
          tarif.mineur + DonneesFinanceDemo.usd(usd).mineur,
          tarif.devise,
        );
        final FinancesFoyer donnees = _mariamAvec(<LigneMensualite>[
          LigneMensualite(nature: NatureLigneMensualite.tarif, montant: tarif),
          LigneMensualite(nature: nature, montant: DonneesFinanceDemo.usd(usd)),
        ], total);
        await _monter(
          tester,
          jeu: JeuFoyerFinance.unProfil,
          port: _PortFinances(() async => donnees),
          depart: _chemin(_mariam),
        );
        expect(_lignes(tester), <String>[
          t.ficheEleve.finances.tarifEnfant,
          libelle,
          t.ficheEleve.finances.totalPaye,
        ]);
        _attendreLigne(
          libelle,
          formaterMontant(DonneesFinanceDemo.usd(usd), signe: signe),
        );
        _attendreLigne(t.ficheEleve.finances.totalPaye, formaterMontant(total));
        expect(find.text(t.ficheEleve.finances.remiseRang), findsNothing);
      });
    }

    testWidgets('7. periode financee avec un solde nul : « Finance », aucun '
        'bandeau', (WidgetTester tester) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.tousFinances,
        depart: _chemin(DonneesFinanceDemo.ibrahimId),
      );
      final FinancesProfil i = _profil(
        JeuFoyerFinance.tousFinances,
        DonneesFinanceDemo.ibrahimId,
      );
      expect(i.solde.mineur, 0);
      expect(find.text(formaterMontant(i.solde)), findsOneWidget);
      expect(
        find.text(PastilleFinanciere.libelleDe(EtatFinancier.finance)),
        findsOneWidget,
      );
      expect(find.byKey(FinancesElevePage.bandeauKey), findsNothing);
    });

    testWidgets('8. solde positif sans periode financee : a regulariser, '
        'manque exact et fin de conservation', (WidgetTester tester) async {
      await _monter(tester, depart: _chemin(DonneesFinanceDemo.ibrahimId));
      final FinancesProfil i = _profil(
        JeuFoyerFinance.unARegulariser,
        DonneesFinanceDemo.ibrahimId,
      );
      expect(i.solde.mineur, greaterThan(0));
      expect(i.periode, isNull);
      expect(find.text(formaterMontant(i.solde)), findsOneWidget);
      expect(
        find.text(PastilleFinanciere.libelleDe(EtatFinancier.aRegulariser)),
        findsOneWidget,
      );
      final BandeauAttention bandeau = tester.widget<BandeauAttention>(
        find.byKey(FinancesElevePage.bandeauKey),
      );
      expect(bandeau.titre, t.ficheEleve.finances.regulariserTitre);
      expect(
        bandeau.message,
        t.ficheEleve.finances.manquePourMoisEtConservation(
          montant: formaterMontant(i.manque!),
          mois: t.commun.dates.mois[i.prochainDebit!.date.month - 1],
          date: dateEcheance(i.finConservation!),
        ),
      );
      expect(find.byKey(FinancesElevePage.rechargerKey), findsOneWidget);
    });

    testWidgets('8 bis. sans periode financee : le mois a financer est '
        'nomme, jamais un « prochain débit » a une date passee', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: _chemin(DonneesFinanceDemo.ibrahimId));
      final FinancesProfil i = _profil(
        JeuFoyerFinance.unARegulariser,
        DonneesFinanceDemo.ibrahimId,
      );
      final ProchainDebit debit = i.prochainDebit!;
      // Le debit attendu est deja echu au 4 octobre : la periode en cours.
      expect(debit.date.isBefore(_maintenant), isTrue);
      final String octobre = t.commun.dates.mois[debit.date.month - 1];
      expect(_ligneDebit(tester), (
        t.ficheEleve.finances.periodeAFinancer,
        t.ficheEleve.finances.periodeAFinancerValeur(
          mois: octobre,
          annee: '2026',
          montant: formaterMontant(debit.montant),
        ),
      ));
      expect(find.text(t.foyer.finances.prochainDebit), findsNothing);
      expect(
        tester
            .widget<BandeauAttention>(find.byKey(FinancesElevePage.bandeauKey))
            .message,
        t.ficheEleve.finances.manquePourMoisEtConservation(
          montant: formaterMontant(i.manque!),
          mois: octobre,
          date: dateEcheance(i.finConservation!),
        ),
      );
    });

    testWidgets('periode financee : « Prochain débit » garde sa date a venir', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: _chemin(_mariam));
      final FinancesProfil m = _profil(JeuFoyerFinance.unARegulariser, _mariam);
      expect(_ligneDebit(tester), (
        t.foyer.finances.prochainDebit,
        t.foyer.finances.prochainDebitValeur(
          date: dateEcheance(m.prochainDebit!.date),
          montant: formaterMontant(m.prochainDebit!.montant),
        ),
      ));
    });
  });

  group('Bandeaux par etat', () {
    testWidgets('en confirmation : aucune recharge, « Ne payez pas une '
        'seconde fois », aucun bouton plein', (WidgetTester tester) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async => _mariamEnEtat(
            EtatFinancier.enConfirmation,
            periodeFinancee: true,
          ),
        ),
        depart: _chemin(_mariam),
      );
      expect(find.byKey(FinancesElevePage.vueKey), findsOneWidget);
      expect(find.byKey(FinancesElevePage.rechargerKey), findsNothing);
      final BandeauAttention bandeau = tester.widget<BandeauAttention>(
        find.byKey(FinancesElevePage.bandeauKey),
      );
      expect(bandeau.titre, t.ficheEleve.finances.confirmationTitre);
      expect(bandeau.message, t.ficheEleve.finances.confirmationPhrase);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('manque, periode en cours financee : « Prochaine période à '
        'financer », le mois suivant nomme', (WidgetTester tester) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async => _mariamEnEtat(
            EtatFinancier.manque,
            periodeFinancee: true,
            manque: DonneesFinanceDemo.manqueDemo,
          ),
        ),
        depart: _chemin(_mariam),
      );
      final BandeauAttention bandeau = tester.widget<BandeauAttention>(
        find.byKey(FinancesElevePage.bandeauKey),
      );
      expect(bandeau.titre, t.ficheEleve.finances.aFinancerTitre);
      expect(
        bandeau.message,
        t.ficheEleve.finances.manquePourMois(
          montant: formaterMontant(DonneesFinanceDemo.manqueDemo),
          mois: t.commun.dates.mois[DonneesFinanceDemo.moisSuivant.month - 1],
        ),
      );
      expect(_ligneDebit(tester).$1, t.foyer.finances.prochainDebit);
      expect(find.byKey(FinancesElevePage.rechargerKey), findsOneWidget);
    });

    testWidgets('expire, sans manque rendu : « Accès expiré », la periode '
        'du mois nommee', (WidgetTester tester) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unProfil,
        port: _PortFinances(
          () async =>
              _mariamEnEtat(EtatFinancier.expire, periodeFinancee: false),
        ),
        depart: _chemin(_mariam),
      );
      final String octobre =
          t.commun.dates.mois[DonneesFinanceDemo.debutMois.month - 1];
      final BandeauAttention bandeau = tester.widget<BandeauAttention>(
        find.byKey(FinancesElevePage.bandeauKey),
      );
      expect(bandeau.titre, t.ficheEleve.finances.expireTitre);
      expect(
        bandeau.message,
        t.ficheEleve.finances.moisNonFinance(deMois: deDevant(octobre)),
      );
      expect(_ligneDebit(tester).$1, t.ficheEleve.finances.periodeAFinancer);
      expect(find.byKey(FinancesElevePage.rechargerKey), findsOneWidget);
    });
  });

  group('FI-DIR-1 : reçu et note sur les absences', () {
    testWidgets('« Télécharger le reçu » : sous les mouvements, il ouvre le '
        'reçu du dernier paiement qui en a un', (WidgetTester tester) async {
      final FauxPortAttestes documents = FauxPortAttestes(
        const DocumentsPersonne(),
      );
      await _monter(
        tester,
        depart: _chemin(_mariam),
        recus: documents,
        paiements: <PaiementFoyer>[
          _paiement('41', recu: false),
          _paiement('40', recu: true),
        ],
      );
      final Finder recu = find.byKey(FinancesElevePage.recuKey);
      expect(recu, findsOneWidget);
      expect(
        tester.getTopLeft(recu).dy,
        greaterThan(
          tester.getBottomLeft(find.byKey(FinancesElevePage.mouvementsKey)).dy,
        ),
      );
      verifierUnSeulBoutonPlein(tester);
      // La feuille « Exporter » nomme le recu, puis l'ouvre.
      await _toucher(tester, recu);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('exporter-lien-recu-40')),
      );
      expect(find.byKey(ClesAttestes.pdf), findsOneWidget);
      expect(documents.demandes, isEmpty, reason: 'ouvrir n ecrit rien');
      expect(tester.takeException(), isNull);
    });

    testWidgets('aucun paiement avec un reçu : aucun bouton', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: _chemin(_mariam),
        recus: FauxPortAttestes(const DocumentsPersonne()),
        paiements: <PaiementFoyer>[_paiement('41', recu: false)],
      );
      expect(find.byKey(FinancesElevePage.recuKey), findsNothing);
    });

    testWidgets('FI-Q7 : aucune periode financee (essai), aucun reçu propose', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unEnEssai,
        depart: _chemin(DonneesFinanceDemo.aichaId),
      );
      expect(find.byKey(FinancesElevePage.recuKey), findsNothing);
    });

    test('note sur les absences : le texte tranche le 05/10, sans renvoi a '
        'un onglet qui n existe pas', () {
      expect(
        t.ficheEleve.finances.noteAbsences,
        "Les absences ordinaires n'entraînent pas de réduction sur le mois "
        'une fois celui-ci financé.',
      );
    });
  });

  group('Etats', () {
    testWidgets('essai : ni mensualite ni detail, « Essai : n/2 »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        jeu: JeuFoyerFinance.unEnEssai,
        depart: _chemin(DonneesFinanceDemo.aichaId),
      );
      expect(find.byKey(FinancesElevePage.detailKey), findsNothing);
      expect(find.text(t.ficheEleve.finances.mensualite), findsNothing);
      expect(
        find.text(
          t.argent.etat.essaiCompte(
            n: 1,
            max: DonneesFinanceDemo.politiqueLancement.essaisMax,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('chargement : squelette, puis contenu', (
      WidgetTester tester,
    ) async {
      final Completer<FinancesFoyer> attente = Completer<FinancesFoyer>();
      await _monter(
        tester,
        port: _PortFinances(() => attente.future),
        depart: _chemin(_mariam),
      );
      expect(find.byKey(FinancesElevePage.vueKey), findsNothing);
      expect(find.byType(Skeleton), findsOneWidget);
      expect(find.byType(EtatSysteme), findsNothing);
      attente.complete(
        DonneesFinanceDemo.finances(JeuFoyerFinance.unARegulariser),
      );
      await stabiliser(tester);
      expect(find.byKey(FinancesElevePage.vueKey), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
    });

    testWidgets('erreur : titre, « Reessayer » relit la source', (
      WidgetTester tester,
    ) async {
      // En echec tant que la reprise n'est pas demandee : les nouvelles
      // tentatives de Riverpod ne doivent pas masquer l'etat d'erreur.
      bool echoue = true;
      await _monter(
        tester,
        port: _PortFinances(() async {
          if (echoue) throw Exception('lecture refusee');
          return DonneesFinanceDemo.finances(JeuFoyerFinance.unARegulariser);
        }),
        depart: _chemin(_mariam),
      );
      expect(_etat(NatureEtat.echecServeur), findsOneWidget);
      expect(
        find.text(t.ficheEleve.finances.erreurTitre(dePrenom: 'de Mariam')),
        findsOneWidget,
      );
      expect(find.byKey(FinancesElevePage.rechargerKey), findsNothing);
      // La source repond de nouveau au moment ou la personne reessaie.
      await tester.tap(find.text(t.commun.etats.actions.reessayer));
      echoue = false;
      await stabiliser(tester);
      expect(find.byKey(FinancesElevePage.vueKey), findsOneWidget);
    });

    testWidgets('hors ligne : dit hors ligne, pas echec du serveur', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: _PortFinances(() async => throw Exception('reseau')),
        horsLigne: true,
        depart: _chemin(_mariam),
      );
      expect(_etat(NatureEtat.horsLigne), findsOneWidget);
      expect(_etat(NatureEtat.echecServeur), findsNothing);
    });

    testWidgets('production : « pas encore disponible », aucun montant ni '
        'bouton', (WidgetTester tester) async {
      await _monter(tester, avecFinances: false, depart: _chemin(_mariam));
      expect(_etat(NatureEtat.indisponible), findsOneWidget);
      expect(
        find.text(t.ficheEleve.finances.indisponibleTitre),
        findsOneWidget,
      );
      expect(find.byType(LigneFinance), findsNothing);
      expect(find.byKey(FinancesElevePage.rechargerKey), findsNothing);
      // Comme la fiche sans source : aucun onglet Général / Finances.
      expect(find.byKey(OngletsFiche.cle), findsNothing);
    });

    testWidgets('vide : la source ne rend pas ce profil', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: _PortFinances(
          () async => DonneesFinanceDemo.finances(JeuFoyerFinance.unProfil),
        ),
        depart: _chemin(DonneesFinanceDemo.ibrahimId),
      );
      expect(_etat(NatureEtat.aucunResultat), findsOneWidget);
      expect(
        find.text(t.ficheEleve.finances.videTitre(prenom: 'Ibrahim')),
        findsOneWidget,
      );
    });
  });

  group('Gabarits', () {
    for (final (double, double) cas in const <(double, double)>[
      (320, 2),
      (1440, 1),
    ]) {
      for (final Brightness luminosite in Brightness.values) {
        for (final TextDirection sens in TextDirection.values) {
          for (final String id in <String>[
            _mariam,
            DonneesFinanceDemo.ibrahimId,
          ]) {
            testWidgets('${cas.$1.toInt()} px, texte x${cas.$2.toInt()}, '
                '${luminosite.name}, ${sens.name}, $id : aucun debordement', (
              WidgetTester tester,
            ) async {
              await _monter(
                tester,
                depart: _chemin(id),
                taille: Size(cas.$1, 3000),
                echelle: cas.$2,
                luminosite: luminosite,
                sens: sens,
              );
              expect(tester.takeException(), isNull);
              expect(find.byKey(FinancesElevePage.vueKey), findsOneWidget);
              verifierUnSeulBoutonPlein(tester);
              final bool bureau = cas.$1 >= 1440;
              final Rect identite = tester.getRect(
                find.byKey(FinancesElevePage.identiteKey),
              );
              final Rect vue = tester.getRect(
                find.byKey(FinancesElevePage.vueKey),
              );
              final ActionPrincipale bouton = tester.widget<ActionPrincipale>(
                find.byKey(FinancesElevePage.rechargerKey),
              );
              if (bureau) {
                // Desktop compose : l'identite au debut de ligne (gauche en
                // LTR, droite en RTL), la vue a cote, au meme niveau ; le
                // bouton a sa largeur, jamais etire.
                expect(
                  sens == TextDirection.ltr
                      ? identite.right <= vue.left
                      : vue.right <= identite.left,
                  isTrue,
                  reason: 'identite $identite, vue $vue',
                );
                // La colonne de droite commence par le bandeau, s'il y en a.
                final Finder bandeau = find.byKey(FinancesElevePage.bandeauKey);
                final double hautColonne = bandeau.evaluate().isEmpty
                    ? vue.top
                    : tester.getRect(bandeau).top;
                expect(identite.top, closeTo(hautColonne, 1));
                expect(bouton.pleineLargeur, isFalse);
                expect(
                  tester
                      .getSize(find.byKey(FinancesElevePage.rechargerKey))
                      .width,
                  lessThan(cas.$1 / 2),
                );
              } else {
                // Telephone : l'identite au-dessus de la vue.
                expect(identite.bottom, lessThanOrEqualTo(vue.top));
                expect(bouton.pleineLargeur, isTrue);
              }
            });
          }
        }
      }
    }
  });
}
