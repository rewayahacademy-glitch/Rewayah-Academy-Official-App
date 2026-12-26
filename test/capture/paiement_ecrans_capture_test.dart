// PAIEMENT-ECRANS (directeur, 24/12/2026) : les ecrans du paiement, cote
// direction et cote famille, a 390, 1280 et 1440, en francais et en arabe.
//
// Donnees : fixtures synthetiques. Cote famille, le vrai routeur et le vrai
// adaptateur de la recharge, devant un serveur en memoire.
//
// Saute sans CAPTURE_DIR.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_dette_famille.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_tarifs_particuliers.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/finance/dette_famille.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/formulaire_paiement.dart';
import 'package:rewayah_academy/core/finance/formulaire_stripe.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/tarifs_publics.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/bloc_asynchrone.dart'
    show relanceBornee;
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/tarifs_particuliers.dart';
import 'package:rewayah_academy/features/admin_personnes/fiche_eleve_direction_page.dart';
import 'package:rewayah_academy/features/admin_personnes/paiements_a_verifier_fiche.dart';
import 'package:rewayah_academy/features/admin_personnes/section_paiement_fiche.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart'
    show horlogeFoyerProvider;
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import '../features/foyer/support_serveur_paiement.dart';
import '../features/notifications/support_cloche.dart';
import '../support/demo/finance_demo.dart';
import '../support/harnais.dart' show FauxServiceReseau;
import '../support/tarifs_faux.dart';
import 'outil_capture.dart';

const Size _tel = Size(390, 844);
const Size _bureau = Size(1280, 800);
const Size _large = Size(1440, 900);
const EdgeInsets _zone = EdgeInsets.only(top: 47, bottom: 34);

class _PortFiche implements PortFicheEleveDirection {
  _PortFiche(this._fiche);

  final FicheEleveDirection _fiche;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async => _fiche;

  @override
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId) async =>
      ResultatDemandePaiement.demandee;

  @override
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  }) => throw UnimplementedError();
}

FicheEleveDirection _fiche(Map<String, dynamic> paiement) =>
    FicheEleveDirection.depuisJson(<String, dynamic>{
      'identite': <String, dynamic>{
        'id': 'e1',
        'matricule': 'RA-26-4817',
        'prenom': 'Yasmine',
        'nom': 'Benali',
        'genre': 'female',
        'tranche': 'adulte',
        'langue_cours': 'francais',
        'etat_compte': 'active',
        'inscrit_le': '2026-12-20T09:00:00Z',
        'foyer_id': 'f1',
      },
      'classes': <Object>[],
      'presences': <String, dynamic>{'total': 0, 'dernieres': <Object>[]},
      'paiement': paiement,
    })!;

/// Trois eleves : a payer, en verification, a jour.
class _Eleves implements PortPaiementsSaisis {
  const _Eleves();

  @override
  Future<List<ElevePourPaiement>> eleves() async => const <ElevePourPaiement>[
    ElevePourPaiement(
      profilId: 'e2',
      prenom: 'Mariam',
      nom: 'Benali',
      matricule: 'RA-26-4817',
      resteAPayer: Montant(5500, 'USD'),
    ),
    ElevePourPaiement(
      profilId: 'e3',
      prenom: 'Yasmine',
      nom: 'Benali',
      matricule: 'RA-26-7755',
      resteAPayer: Montant(5500, 'USD'),
      aVerifier: true,
    ),
    ElevePourPaiement(
      profilId: 'e4',
      prenom: 'Ibrahim',
      nom: 'Benali',
      matricule: 'RA-26-1203',
      resteAPayer: Montant(0, 'USD'),
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Tarifs implements PortTarifsParticuliers {
  const _Tarifs([this.remises = const <TarifParticulier>[], this.refus]);

  final List<TarifParticulier> remises;

  /// La raison pour laquelle le serveur refuse ; nulle : il accorde.
  final MotifRefusTarif? refus;

  @override
  Future<List<TarifParticulier>> liste() async => remises;

  @override
  Future<TarifParticulier?> accorder({
    required String profilId,
    required NatureTarif nature,
    required DateTime moisFin,
    required String motif,
    int? pourMille,
    Montant? montant,
  }) async {
    if (refus case final MotifRefusTarif motifRefus) {
      throw RefusTarif(motifRefus);
    }
    return null;
  }

  @override
  Future<void> retirer({
    required String profilId,
    required String motif,
  }) async {}
}

/// La politique de prix, rendue par [lecture].
class _Prix implements PortTarifsPublics {
  const _Prix(this.lecture);

  final Future<Object?> Function() lecture;

  @override
  Future<bool> coursIndividuelOuvert() async => false;

  @override
  Future<Object?> lire() => lecture();
}

/// Un eleve inscrit depuis peu : aucune facture, donc aucune devise.
final FicheEleveDirection _sansFacture = _fiche(<String, dynamic>{
  'etat': 'a_payer',
  'deja_paye': false,
});

/// Un prix special en cours : la fiche dit lequel et n'ouvre que son retrait.
final FicheEleveDirection _prixEnCours = _fiche(<String, dynamic>{
  'etat': 'paye',
  'deja_paye': true,
  'facture': <String, dynamic>{
    'mois': '2026-12-01',
    'total_mineur': 500,
    'devise': 'USD',
    'statut': 'financee',
    'emise_le': '2026-12-20T10:00:00Z',
  },
  'remise': <String, dynamic>{
    'nature': 'prix_special',
    'montant_mineur': 500,
    'devise': 'USD',
    'mois_fin': '2027-02-01',
  },
});

/// Une remise finie, jamais retiree : la fiche de l'eleve ne la montre plus,
/// le serveur refuserait la suivante.
final TarifParticulier _remiseFinie = TarifParticulier(
  profilId: 'e1',
  prenom: 'Yasmine',
  nature: NatureTarif.prixSpecial,
  montantMensuel: const Montant(500, 'USD'),
  moisFin: DateTime(2026, 11),
  motif: 'Aide',
);

Widget _app(GoRouter routeur, List<Override> surcharges) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: routeur,
        ),
      ),
    ),
  ),
);

Future<void> _direction(
  WidgetTester tester,
  FicheEleveDirection fiche,
  String nom, {
  required Size taille,
  String? geste,
  Key? touche,
  Key? montrer,
  List<(Key, String)> saisies = const <(Key, String)>[],
  bool envoyer = false,
  PortTarifsParticuliers tarifs = const _Tarifs(),
  PortTarifsPublics prix = const TarifsFaux(),
  bool horsLigne = false,
}) async {
  final bool tel = taille.width < 600;
  fixerVueCapture(
    tester,
    taille,
    tel ? 2 : 1,
    zoneSure: tel ? _zone : EdgeInsets.zero,
  );
  final GoRouter routeur = GoRouter(
    initialLocation: Routes.adminPersonnesElevePour(fiche.id),
    routes: <RouteBase>[
      GoRoute(
        path: Routes.adminPersonnesEleve,
        builder: (BuildContext _, GoRouterState e) =>
            FicheEleveDirectionPage(eleveId: e.pathParameters['eleveId'] ?? ''),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    _app(routeur, <Override>[
      portFicheEleveDirectionProvider.overrideWithValue(_PortFiche(fiche)),
      serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
      surchargeTarifs(prix),
      portTarifsParticuliersProvider.overrideWithValue(tarifs),
    ]),
  );
  await stabiliser(tester);
  if (geste != null || touche != null) {
    final Finder bouton = find.byKey(
      touche ?? SectionPaiementFiche.cleGeste(geste!),
    );
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await stabiliser(tester);
  } else {
    await Scrollable.ensureVisible(
      tester.element(find.byKey(montrer ?? SectionPaiementFiche.cle)),
      alignment: montrer == null ? 0 : 0.5,
    );
    await stabiliser(tester);
  }
  for (final (Key cle, String texte) in saisies) {
    await tester.enterText(
      find.descendant(of: find.byKey(cle), matching: find.byType(EditableText)),
      texte,
    );
    await stabiliser(tester);
  }
  if (envoyer) {
    final Finder bouton = find.byKey(FeuilleTarifParticulier.cleEnvoyer);
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await stabiliser(tester);
  }
  await capturer(tester, nom);
  expect(tester.takeException(), isNull);
}

const String _mariam = DonneesFinanceDemo.mariamId;
const String _ibrahim = DonneesFinanceDemo.ibrahimId;

/// Mariam doit decembre (18,75 $), Ibrahim peut payer janvier (55 $), l'acces
/// d'Aicha est offert, Youssouf a deja paye.
ServeurPaiement _serveur({bool formulaire = false}) =>
    ServeurPaiement(<ProfilServeur>[
      ProfilServeur(_mariam, 'Mariam', du: 1875, suivant: 5500),
      ProfilServeur(_ibrahim, 'Ibrahim', suivant: 5500),
      ProfilServeur('p-aicha', 'Aïcha', accesOffertJusquA: '2027-02-28'),
      ProfilServeur('p-youssouf', 'Youssouf'),
    ], formulaire: formulaire);

/// Les finances de la famille, rendues par [lecture].
class _Finances extends PaiementsFoyerFinanceDemo {
  const _Finances(this.lecture) : super(JeuFoyerFinance.tousFinances);

  final Future<FinancesFoyer> Function() lecture;

  @override
  Future<FinancesFoyer> finances() => lecture();
}

/// Les finances de decembre de [profils], telles que le serveur les rend.
_Finances _decembre(List<FinancesProfil> profils) => _Finances(
  () async => FinancesFoyer(
    synthese: SyntheseFoyer(
      totalSoldes: const Montant(0, 'USD'),
      aPayerCeMois: const Montant(0, 'USD'),
      profilsFinances: profils.length,
      profils: profils.length,
      paiementsDuMois: 1,
    ),
    profils: profils,
  ),
);

/// Un profil dont decembre est regle, au prix [paye] apres [reduction].
FinancesProfil _decembreRegle(
  String id,
  String prenom, {
  required NatureLigneMensualite reduction,
  required int paye,
  required int suivant,
}) => FinancesProfil(
  profilId: id,
  prenom: prenom,
  cleAccent: 'accent-$id',
  estAdulte: false,
  etat: EtatFinancier.finance,
  solde: const Montant(0, 'USD'),
  periode: PeriodeFinancee(
    debut: DateTime(2026, 12),
    fin: DateTime(2026, 12, 31),
  ),
  prochainDebit: ProchainDebit(
    date: DateTime(2027),
    montant: Montant(suivant, 'USD'),
  ),
  mensualite: Montant(paye, 'USD'),
  lignesMensualite: <LigneMensualite>[
    const LigneMensualite(
      nature: NatureLigneMensualite.tarif,
      montant: Montant(5500, 'USD'),
    ),
    LigneMensualite(nature: reduction, montant: Montant(paye - 5500, 'USD')),
  ],
);

final FinancesProfil _mariamPaye = _decembreRegle(
  _mariam,
  'Mariam',
  reduction: NatureLigneMensualite.prorata,
  paye: 1875,
  suivant: 5500,
);

final FinancesProfil _ibrahimOffert = _decembreRegle(
  _ibrahim,
  'Ibrahim',
  reduction: NatureLigneMensualite.accesOffert,
  paye: 0,
  suivant: 0,
);

/// Monte la famille devant [serveur], ouvre [depart], joue [gestes], capture.
Future<void> _famille(
  WidgetTester tester,
  String nom, {
  required Size taille,
  required ServeurPaiement serveur,
  required String depart,
  PortPaiementsFoyer? finances,
  bool horsLigne = false,
  Future<void> Function()? gestes,
  Finder? montrer,
  List<Override> surcharges = const <Override>[],
  String base = Routes.tuteurFoyer,
  AppRole role = AppRole.guardian,
}) async {
  final bool tel = taille.width < 600;
  fixerVueCapture(
    tester,
    taille,
    tel ? 2 : 1,
    zoneSure: tel ? _zone : EdgeInsets.zero,
  );
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      retry: relanceBornee,
      overrides: <Override>[
        ...surchargesPaiement(
          serveur,
          role: role,
          finances: finances,
          horsLigne: () => Stream<bool>.value(horsLigne),
        ),
        horlogeFoyerProvider.overrideWithValue(() => DateTime(2026, 12, 24)),
        ...surcharges,
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(base);
  await stabiliser(tester);
  if (depart != base) {
    unawaited(routeur.push(depart));
    await stabiliser(tester);
  }
  await gestes?.call();
  if (montrer != null) {
    await Scrollable.ensureVisible(tester.element(montrer), alignment: 0.5);
    await stabiliser(tester);
  }
  await capturer(tester, nom);
  expect(tester.takeException(), isNull);
}

/// Touche [f], amene a l'ecran.
Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await stabiliser(tester);
  await tester.tap(f);
  await stabiliser(tester);
}

/// Trois paiements a verifier : ouvert, rendu en partie et conteste, clos.
final FicheEleveDirection _aVerifier = _fiche(<String, dynamic>{
  'etat': 'a_payer',
  'deja_paye': false,
  'a_verifier': <Object>[
    // Peut-etre deja compte, et sans classe : les deux se lisent avant.
    _cas('c1', 'RWY-TEST-7', <String, dynamic>{
      'double_possible_mineur': 4000,
      'sans_garantie': true,
      'a_jour': false,
      'reste_a_payer_mineur': 5500,
      'reste_a_payer_devise': 'USD',
    }),
    _cas('c2', 'RWY-TEST-8', <String, dynamic>{
      'peut_etre_compte': false,
      'refus_compte': 'contestation',
      'rendu_mineur': 1500,
      'reste_mineur': 2500,
      'contestation': <String, dynamic>{
        'statut': 'ouvert',
        'montant_mineur': 2500,
        'devise': 'USD',
        'ouvert_le': '2026-12-24T12:00:00Z',
        'clos_le': null,
      },
    }),
    _cas('c3', 'RWY-TEST-5', <String, dynamic>{
      'clos_le': '2026-12-23T10:00:00Z',
      'clos_comment': 'motif',
      'clos_par': 'Salma Idrissi',
      'clos_motif': 'Vu avec la famille : elle refait le paiement.',
      'peut_etre_compte': false,
      'refus_compte': 'clos',
      'issue': 'motif',
      'a_jour': false,
      'reste_a_payer_mineur': 5500,
      'reste_a_payer_devise': 'USD',
      'frais_mineur': 1500,
      'date_limite': '2026-12-28',
    }),
  ],
});

/// Ce qui arrive apres coup : perdu pour une partie et reste ouvert, compte puis
/// rendu en partie, compte puis conteste.
final FicheEleveDirection _suites = _fiche(<String, dynamic>{
  'etat': 'a_payer',
  'deja_paye': false,
  'a_verifier': <Object>[
    _cas('c5', 'RWY-TEST-3', <String, dynamic>{
      'issue': 'contestation_perdue',
      'peut_etre_compte': false,
      'refus_compte': 'contestation',
      'a_jour': false,
      'reste_a_payer_mineur': 5500,
      'reste_a_payer_devise': 'USD',
      'contestation': <String, dynamic>{
        'statut': 'perdu',
        'montant_mineur': 1500,
        'devise': 'USD',
        'ouvert_le': '2026-12-23T12:00:00Z',
        'clos_le': '2026-12-24T12:00:00Z',
      },
    }),
    _cas('c4', 'RWY-TEST-4', <String, dynamic>{
      'clos_le': '2026-12-22T10:00:00Z',
      'clos_comment': 'compte',
      'clos_par': 'Salma Idrissi',
      'rendu_mineur': 1500,
      'compte_mineur': 2500,
      'reste_mineur': 0,
      'peut_etre_compte': false,
      'refus_compte': 'clos',
      'issue': 'compte',
    }),
    _cas('c6', 'RWY-TEST-2', <String, dynamic>{
      'clos_le': '2026-12-22T10:00:00Z',
      'clos_comment': 'compte',
      'clos_par': 'Salma Idrissi',
      'compte_mineur': 4000,
      'reste_mineur': 0,
      'peut_etre_compte': false,
      'refus_compte': 'contestation',
      'issue': 'contestation',
      'a_jour': false,
      'reste_a_payer_mineur': 5500,
      'reste_a_payer_devise': 'USD',
      'contestation': <String, dynamic>{
        'statut': 'ouvert',
        'montant_mineur': 4000,
        'devise': 'USD',
        'ouvert_le': '2026-12-24T12:00:00Z',
        'clos_le': null,
      },
    }),
  ],
});

Map<String, dynamic> _cas(
  String id,
  String reference, [
  Map<String, dynamic> change = const <String, dynamic>{},
]) => <String, dynamic>{
  'commande_id': id,
  'reference': reference,
  'depuis': '2026-12-22T10:00:00Z',
  'essai': false,
  'demande_mineur': 5500,
  'devise': 'USD',
  'recu_mineur': 4000,
  'recu_devise': 'USD',
  'rendu_mineur': 0,
  'compte_mineur': 0,
  'reste_mineur': 4000,
  'peut_etre_compte': true,
  'refus_compte': null,
  'issue': null,
  ...change,
};

/// Mariam a un paiement a verifier, Ibrahim doit son mois.
ServeurPaiement _serveurAVerifier() => ServeurPaiement(<ProfilServeur>[
  ProfilServeur(_mariam, 'Mariam', aVerifier: aVerifierJson()),
  ProfilServeur(_ibrahim, 'Ibrahim', du: 5500),
]);

/// Des frais de famille dans un paiement a verifier, rien d'autre n'est du.
class _FraisAVerifier implements PortDetteFamille {
  const _FraisAVerifier();

  @override
  Future<DetteFamille> lire() async =>
      DetteFamille.depuisJson(const <String, Object?>{
        'ouverte': false,
        'total_mineur': 0,
        'lignes': <Object>[],
        'a_verifier': true,
      });
}

/// L'acces de Mariam, ferme faute de paiement.
class _AccesFerme implements PortAccesFoyer {
  const _AccesFerme();

  @override
  Future<List<AccesBeneficiaire>> acces() async => <AccesBeneficiaire>[
    AccesBeneficiaire(
      eleveId: _mariam,
      prenom: 'Mariam',
      etatAffiche: EtatAccesAffiche.sansEcheance,
      seancesPayantesOuvertes: false,
      place: EtatPlace.suspenduPaiement,
      datePlace: DateTime(2026, 12, 22),
    ),
  ];
}

/// Les avis du serveur, dans la langue de l'ecran.
List<Override> _avis(List<(String, Map<String, dynamic>, String)> avis) =>
    <Override>[
      portNotificationsProvider.overrideWithValue(
        FauxNotifsCloche(<NotificationTuteur>[
          for (final (int i, (String e, Map<String, dynamic> p, String d))
              in avis.indexed)
            NotificationTuteur(
              id: 'n$i',
              titre: contenuNotificationPour(e, p).titre,
              texte: contenuNotificationPour(e, p).texte,
              date: instantCloche.subtract(Duration(minutes: 8 + 50 * i)),
              destination: d,
              lue: i > 0,
              evenement: e,
            ),
        ]),
      ),
      sourceAnnoncesClocheProvider.overrideWithValue(
        FausseSourceAnnonces(const <AnnonceCloche>[]),
      ),
      horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
    ];

final FinancesProfil _karim = DonneesFinanceDemo.financesAdulte(
  profilId: 'p-guardian',
  prenom: 'Karim',
);

/// L'eleve adulte inscrit « pour moi », un paiement a verifier.
List<Override> _adulte() => <Override>[
  portCapaciteEleveProvider.overrideWithValue(
    const PortCapaciteEleveFactice(autonomes: <String>{'p-guardian'}),
  ),
  usageTitulaireProvider.overrideWith(
    (Ref _, String _) async => UsageTitulaire.moi,
  ),
  portMesFinancesProvider.overrideWithValue(MesFinancesDemo(_karim)),
];

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    final String l = langue.languageCode;
    group('PAIEMENT-ECRANS $l', skip: sautSansCapture, () {
      setUp(() => LocaleSettings.setLocale(langue));
      for (final (String nom, Size taille) in const <(String, Size)>[
        ('390', _tel),
        ('1280', _bureau),
        ('1440', _large),
      ]) {
        testWidgets('1 prix special sans facture, $nom', (
          WidgetTester tester,
        ) async {
          await _direction(
            tester,
            _sansFacture,
            '1_prix_special_${l}_$nom',
            taille: taille,
            geste: 'prix',
          );
        });

        for (final (String etat, PortTarifsPublics prix, bool horsLigne)
            in <(String, PortTarifsPublics, bool)>[
              ('chargement', _Prix(() => Completer<Object?>().future), false),
              ('erreur', _Prix(() async => throw StateError('panne')), false),
              (
                'hors_ligne',
                _Prix(() async => throw TimeoutException('coupure')),
                true,
              ),
            ]) {
          testWidgets('1 prix special, $etat, $nom', (
            WidgetTester tester,
          ) async {
            await _direction(
              tester,
              _sansFacture,
              '1_etat_${etat}_${l}_$nom',
              taille: taille,
              geste: 'prix',
              prix: prix,
              horsLigne: horsLigne,
            );
          });
        }

        testWidgets('2 apercu avant d accorder, $nom', (
          WidgetTester tester,
        ) async {
          await _direction(
            tester,
            _sansFacture,
            '2_apercu_${l}_$nom',
            taille: taille,
            geste: 'prix',
            saisies: const <(Key, String)>[
              (FeuilleTarifParticulier.cleMontant, '5'),
            ],
          );
        });

        testWidgets('2 c est accorde, $nom', (WidgetTester tester) async {
          await _direction(
            tester,
            _sansFacture,
            '2_accorde_${l}_$nom',
            taille: taille,
            geste: 'prix',
            saisies: const <(Key, String)>[
              (FeuilleTarifParticulier.cleMontant, '5'),
              (FeuilleTarifParticulier.cleRaison, 'Aide'),
            ],
            envoyer: true,
          );
        });

        testWidgets('2 prix trop bas, $nom', (WidgetTester tester) async {
          await _direction(
            tester,
            _sansFacture,
            '2_trop_bas_${l}_$nom',
            taille: taille,
            geste: 'prix',
            tarifs: const _Tarifs(
              <TarifParticulier>[],
              MotifRefusTarif.montantTropBas,
            ),
            saisies: const <(Key, String)>[
              (FeuilleTarifParticulier.cleMontant, '0,20'),
              (FeuilleTarifParticulier.cleRaison, 'Aide'),
            ],
            envoyer: true,
          );
        });

        testWidgets('3 une remise en cours, $nom', (WidgetTester tester) async {
          await _direction(
            tester,
            _prixEnCours,
            '3_remise_en_cours_${l}_$nom',
            taille: taille,
          );
        });

        for (final (String cas, bool page, bool premier)
            in <(String, bool, bool)>[
              ('page_ouverte', true, false),
              ('premier_mois', true, true),
              ('deja_paye', false, false),
            ]) {
          for (final bool fait in <bool>[false, true]) {
            final String nomFait = fait ? 'retire' : 'retirer';
            testWidgets('3 $nomFait, $cas, $nom', (WidgetTester tester) async {
              await _direction(
                tester,
                _prixEnCours,
                '3_${nomFait}_${cas}_${l}_$nom',
                taille: taille,
                geste: 'retirer',
                tarifs: _Tarifs(<TarifParticulier>[
                  TarifParticulier(
                    profilId: _prixEnCours.id,
                    prenom: 'Bilal',
                    nature: NatureTarif.prixSpecial,
                    moisFin: DateTime(2027, 2),
                    motif: 'Aide',
                    prixGarde: PrixGarde(
                      pageOuverte: page,
                      premierMois: premier,
                    ),
                  ),
                ]),
                saisies: const <(Key, String)>[
                  (FeuilleTarifParticulier.cleRaison, 'Fin de l’aide'),
                ],
                envoyer: fait,
              );
            });
          }
        }

        testWidgets('3 deja active, $nom', (WidgetTester tester) async {
          await _direction(
            tester,
            _sansFacture,
            '3_deja_active_${l}_$nom',
            taille: taille,
            geste: 'prix',
            tarifs: _Tarifs(<TarifParticulier>[_remiseFinie]),
          );
        });

        final String paiement = Routes.rechargePour(const <String>[]);
        final String paiementMariam = Routes.rechargePour(const <String>[
          _mariam,
        ]);

        testWidgets('4 la liste, avant de payer, $nom', (
          WidgetTester tester,
        ) async {
          await _famille(
            tester,
            '4_liste_${l}_$nom',
            taille: taille,
            serveur: _serveur(),
            depart: paiementMariam,
          );
        });

        testWidgets('4 apres le paiement de decembre, $nom', (
          WidgetTester tester,
        ) async {
          await _famille(
            tester,
            '4_apres_paiement_${l}_$nom',
            taille: taille,
            serveur: _serveur()..regler(const <String>[_mariam]),
            depart: paiementMariam,
          );
        });

        testWidgets('4 chargement, $nom', (WidgetTester tester) async {
          final ServeurPaiement serveur = _serveur()
            ..attente = Completer<void>();
          await _famille(
            tester,
            '4_etat_chargement_${l}_$nom',
            taille: taille,
            serveur: serveur,
            depart: paiement,
          );
          serveur.attente!.complete();
          await stabiliser(tester);
        });

        testWidgets('4 vide, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '4_etat_vide_${l}_$nom',
            taille: taille,
            serveur: ServeurPaiement(<ProfilServeur>[]),
            depart: paiement,
          );
        });

        testWidgets('4 erreur, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '4_etat_erreur_${l}_$nom',
            taille: taille,
            serveur: _serveur()..panneLecture = StateError('panne'),
            depart: paiement,
          );
        });

        testWidgets('4 hors ligne, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '4_etat_hors_ligne_${l}_$nom',
            taille: taille,
            serveur: _serveur()..panneLecture = TimeoutException('coupure'),
            depart: paiement,
            horsLigne: true,
          );
        });

        testWidgets('5 le montant a change, $nom', (WidgetTester tester) async {
          final ServeurPaiement serveur = _serveur();
          await _famille(
            tester,
            '5_montant_change_${l}_$nom',
            taille: taille,
            serveur: serveur,
            depart: paiement,
            gestes: () async {
              serveur.regler(const <String>[_mariam]);
              await _toucher(
                tester,
                find.byKey(RechargeFoyerPage.caseDe(_mariam)),
              );
            },
            montrer: find.text(t.adulte.recharge.montantChangeTitre),
          );
        });

        testWidgets('5 refuse, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '5_refus_${l}_$nom',
            taille: taille,
            serveur: _serveur()..refuseTout = true,
            depart: paiement,
            gestes: () =>
                _toucher(tester, find.byKey(RechargeFoyerPage.caseDe(_mariam))),
            montrer: find.text(t.adulte.recharge.refusTitre),
          );
        });

        testWidgets('5 coupure, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '5_coupure_${l}_$nom',
            taille: taille,
            serveur: _serveur()
              ..panneVerification = TimeoutException('coupure'),
            depart: paiement,
            gestes: () =>
                _toucher(tester, find.byKey(RechargeFoyerPage.caseDe(_mariam))),
            montrer: find.text(t.adulte.recharge.verificationEchecTitre),
          );
        });

        for (final (String nomCause, CausePaiementRefuse cause)
            in <(String, CausePaiementRefuse)>[
              ('session', CausePaiementRefuse.session),
              ('titulaire', CausePaiementRefuse.titulaire),
            ]) {
          testWidgets('5 payer refuse, $nomCause, $nom', (
            WidgetTester tester,
          ) async {
            await _famille(
              tester,
              '5_payer_refuse_${nomCause}_${l}_$nom',
              taille: taille,
              serveur: _serveur()..pannePaiement = PaiementRefuse(cause),
              depart: paiement,
              gestes: () async {
                await _toucher(
                  tester,
                  find.byKey(RechargeFoyerPage.caseDe(_mariam)),
                );
                await _toucher(tester, find.byKey(RechargeFoyerPage.payerKey));
              },
              montrer: find.text(switch (cause) {
                CausePaiementRefuse.session =>
                  t.adulte.recharge.refusSessionTitre,
                _ => t.adulte.recharge.refusTitulaireTitre,
              }),
            );
          });
        }

        /// Paie decembre de Mariam dans le formulaire de la page.
        Future<void> payer(WidgetTester tester) async {
          await _toucher(tester, find.byKey(RechargeFoyerPage.payerKey));
          tester
              .widget<FormulaireStripe>(find.byType(FormulaireStripe))
              .onTermine();
          await stabiliser(tester);
        }

        testWidgets('6 paiement envoye, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '6_envoye_${l}_$nom',
            taille: taille,
            serveur: _serveur(formulaire: true),
            depart: paiementMariam,
            gestes: () => payer(tester),
          );
        });

        testWidgets('6 confirme sans geste, $nom', (WidgetTester tester) async {
          final ServeurPaiement serveur = _serveur(formulaire: true);
          await _famille(
            tester,
            '6_confirme_${l}_$nom',
            taille: taille,
            serveur: serveur,
            depart: paiementMariam,
            gestes: () async {
              await payer(tester);
              serveur.crediter();
              await tester.pump(AppDelais.confirmationPaiement.first);
              await stabiliser(tester);
            },
          );
        });

        testWidgets('6 la confirmation tarde, $nom', (
          WidgetTester tester,
        ) async {
          await _famille(
            tester,
            '6_attente_longue_${l}_$nom',
            taille: taille,
            serveur: _serveur(formulaire: true),
            depart: paiementMariam,
            gestes: () async {
              await payer(tester);
              for (final Duration d in AppDelais.confirmationPaiement) {
                await tester.pump(d);
                await stabiliser(tester);
              }
            },
          );
        });

        testWidgets('6 un autre montant est arrive, $nom', (
          WidgetTester tester,
        ) async {
          final ServeurPaiement serveur = _serveur(formulaire: true)
            ..etat = 'failed'
            ..motif = 'montant_incoherent';
          await _famille(
            tester,
            '6_a_verifier_${l}_$nom',
            taille: taille,
            serveur: serveur,
            depart: paiementMariam,
            gestes: () => payer(tester),
          );
        });

        for (final (String cas, Map<String, Object?> verification)
            in <(String, Map<String, Object?>)>[
              (
                'reste',
                <String, Object?>{
                  'issue': 'motif',
                  'a_jour': false,
                  'reste_a_payer_mineur': 5500,
                  'reste_a_payer_devise': 'USD',
                  'frais_mineur': 0,
                  'date_limite': '2026-12-28',
                },
              ),
              (
                'conteste',
                <String, Object?>{
                  'issue': 'contestation',
                  'a_jour': false,
                  'reste_a_payer_mineur': 5500,
                  'reste_a_payer_devise': 'USD',
                  'frais_mineur': 0,
                  'date_limite': null,
                },
              ),
              (
                'perdu',
                <String, Object?>{
                  'issue': 'contestation_perdue',
                  'a_jour': false,
                  'reste_a_payer_mineur': 5500,
                  'reste_a_payer_devise': 'USD',
                  'frais_mineur': 1500,
                  'date_limite': null,
                },
              ),
              (
                'a_jour',
                <String, Object?>{
                  'issue': 'compte',
                  'a_jour': true,
                  'reste_a_payer_mineur': 0,
                  'reste_a_payer_devise': 'USD',
                  'frais_mineur': 0,
                  'date_limite': null,
                },
              ),
            ]) {
          testWidgets('9 verification terminee, $cas, $nom', (
            WidgetTester tester,
          ) async {
            final ServeurPaiement serveur = _serveur(formulaire: true)
              ..etat = 'failed'
              ..motif = 'montant_incoherent'
              ..verification = verification;
            await _famille(
              tester,
              '9_verifie_${cas}_${l}_$nom',
              taille: taille,
              serveur: serveur,
              depart: paiementMariam,
              gestes: () => payer(tester),
            );
          });
        }

        testWidgets('9 liste des paiements, direction, $nom', (
          WidgetTester tester,
        ) async {
          final bool tel = taille.width < 600;
          fixerVueCapture(
            tester,
            taille,
            tel ? 2 : 1,
            zoneSure: tel ? _zone : EdgeInsets.zero,
          );
          final GoRouter routeur = GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext _, GoRouterState _) => const Scaffold(
                  body: SafeArea(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(16),
                      child: PaiementsBloc(),
                    ),
                  ),
                ),
              ),
            ],
          );
          addTearDown(routeur.dispose);
          await tester.pumpWidget(
            _app(routeur, <Override>[
              portPaiementsSaisisProvider.overrideWithValue(const _Eleves()),
              serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
              portTarifsParticuliersProvider.overrideWithValue(const _Tarifs()),
            ]),
          );
          await stabiliser(tester);
          await Scrollable.ensureVisible(
            tester.element(find.byKey(PaiementsBloc.cleEleve('e3'))),
            alignment: 0.5,
          );
          await stabiliser(tester);
          await capturer(tester, '9_direction_liste_${l}_$nom');
          expect(tester.takeException(), isNull);
        });

        testWidgets('6 chargement, $nom', (WidgetTester tester) async {
          final ServeurPaiement serveur = _serveur(formulaire: true)
            ..attenteSuivi = Completer<void>();
          await _famille(
            tester,
            '6_etat_chargement_${l}_$nom',
            taille: taille,
            serveur: serveur,
            depart: paiementMariam,
            gestes: () => payer(tester),
          );
          serveur.attenteSuivi!.complete();
          await stabiliser(tester);
        });

        for (final (String etat, Object panne, bool horsLigne)
            in <(String, Object, bool)>[
              ('erreur', StateError('panne'), false),
              ('hors_ligne', TimeoutException('coupure'), true),
            ]) {
          testWidgets('6 $etat, $nom', (WidgetTester tester) async {
            await _famille(
              tester,
              '6_etat_${etat}_${l}_$nom',
              taille: taille,
              serveur: _serveur()..panneSuivi = panne,
              depart: Routes.resultatRechargePour('c1'),
              horsLigne: horsLigne,
            );
          });
        }

        testWidgets('7 mois paye, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '7_mois_paye_${l}_$nom',
            taille: taille,
            serveur: _serveur(),
            finances: _decembre(<FinancesProfil>[_mariamPaye, _ibrahimOffert]),
            depart: Routes.ficheEleveSousPage(_mariam, 'finances'),
            montrer: find.byKey(FinancesElevePage.detailKey),
          );
        });

        for (final (String etat, _Finances finances, bool horsLigne)
            in <(String, _Finances, bool)>[
              (
                'chargement',
                _Finances(() => Completer<FinancesFoyer>().future),
                false,
              ),
              ('vide', _decembre(const <FinancesProfil>[]), false),
              (
                'erreur',
                _Finances(() async => throw StateError('panne')),
                false,
              ),
              (
                'hors_ligne',
                _Finances(() async => throw TimeoutException('coupure')),
                true,
              ),
            ]) {
          testWidgets('7 $etat, $nom', (WidgetTester tester) async {
            await _famille(
              tester,
              '7_etat_${etat}_${l}_$nom',
              taille: taille,
              serveur: _serveur(),
              finances: finances,
              depart: Routes.ficheEleveSousPage(_mariam, 'finances'),
              horsLigne: horsLigne,
            );
          });
        }

        testWidgets('7 acces offert, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '7_acces_offert_${l}_$nom',
            taille: taille,
            serveur: _serveur(),
            finances: _decembre(<FinancesProfil>[_mariamPaye, _ibrahimOffert]),
            depart: Routes.ficheEleveSousPage(_ibrahim, 'finances'),
            montrer: find.byKey(FinancesElevePage.detailKey),
          );
        });

        for (final (String ecran, String depart) in <(String, String)>[
          ('paiement', Routes.tuteurFoyerRecharge),
          ('foyer', Routes.tuteurFoyer),
          ('finances', Routes.ficheEleveSousPage(_mariam, 'finances')),
          ('compte', Routes.tuteurCompte),
          ('compte_paiements', Routes.compteTuteurSousPage('paiements')),
        ]) {
          testWidgets('8 a verifier, $ecran, $nom', (
            WidgetTester tester,
          ) async {
            await _famille(
              tester,
              '8_a_verifier_${ecran}_${l}_$nom',
              taille: taille,
              serveur: _serveurAVerifier(),
              finances: const PaiementsFoyerFinanceDemo(
                JeuFoyerFinance.aucunPaiement,
              ),
              depart: depart,
            );
          });
        }

        for (final (String ecran, String depart) in <(String, String)>[
          ('finances', Routes.eleveFinances),
          // L'adresse des avis : le routeur le mene a la recharge de son espace.
          ('paiement', Routes.tuteurFoyerRecharge),
        ]) {
          testWidgets('9 eleve adulte, $ecran, $nom', (
            WidgetTester tester,
          ) async {
            await _famille(
              tester,
              '9_eleve_adulte_${ecran}_${l}_$nom',
              taille: taille,
              serveur: ServeurPaiement(<ProfilServeur>[
                ProfilServeur(
                  _karim.profilId,
                  _karim.prenom,
                  aVerifier: aVerifierJson(),
                ),
              ]),
              base: depart,
              depart: depart,
              surcharges: _adulte(),
            );
          });
        }

        for (final (String ecran, String depart) in <(String, String)>[
          ('finances', Routes.ficheEleveSousPage(_mariam, 'finances')),
          ('foyer', Routes.tuteurFoyer),
        ]) {
          testWidgets('9 payer attend, $ecran, $nom', (
            WidgetTester tester,
          ) async {
            await _famille(
              tester,
              '9_payer_attend_${ecran}_${l}_$nom',
              taille: taille,
              serveur: _serveurAVerifier()..attente = Completer<void>(),
              finances: const PaiementsFoyerFinanceDemo(
                JeuFoyerFinance.aucunPaiement,
              ),
              depart: depart,
              montrer: ecran == 'finances'
                  ? find.byKey(FinancesElevePage.rechargerKey)
                  : null,
            );
          });
        }

        testWidgets('9 frais de famille, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '9_frais_famille_${l}_$nom',
            taille: taille,
            serveur: ServeurPaiement(<ProfilServeur>[
              ProfilServeur(_mariam, 'Mariam', suivant: 5500),
            ]),
            finances: _decembre(<FinancesProfil>[_mariamPaye]),
            depart: Routes.tuteurFoyer,
            surcharges: <Override>[
              portDetteFamilleProvider.overrideWithValue(
                const _FraisAVerifier(),
              ),
            ],
          );
        });

        testWidgets('9 accueil, acces suspendu, $nom', (
          WidgetTester tester,
        ) async {
          await _famille(
            tester,
            '9_accueil_suspendu_${l}_$nom',
            taille: taille,
            serveur: _serveurAVerifier(),
            base: '${Routes.tuteurAccueil}?eleve=$_mariam',
            depart: '${Routes.tuteurAccueil}?eleve=$_mariam',
            surcharges: <Override>[
              portAccesFoyerProvider.overrideWithValue(const _AccesFerme()),
            ],
          );
        });

        testWidgets('9 cloche, famille, $nom', (WidgetTester tester) async {
          const Map<String, dynamic> foyer = <String, dynamic>{
            'portee': 'foyer',
            'commande_id': 'c1',
          };
          await _famille(
            tester,
            '9_cloche_famille_${l}_$nom',
            taille: taille,
            serveur: _serveurAVerifier(),
            depart: Routes.tuteurFoyer,
            surcharges: _avis(<(String, Map<String, dynamic>, String)>[
              ('paiement_a_verifier', foyer, Routes.tuteurFoyerRecharge),
              (
                'paiement_verifie',
                <String, dynamic>{
                  ...foyer,
                  'issue': 'motif',
                  'a_jour': false,
                  'reste_mineur': 5500,
                  'frais_mineur': 1500,
                  'devise': 'USD',
                  'date_limite': '2026-12-28',
                },
                Routes.tuteurFoyerRecharge,
              ),
              (
                'litige_ouvert',
                <String, dynamic>{...foyer, 'a_verifier': true},
                Routes.tuteurFoyerRecharge,
              ),
              (
                'litige_clos',
                <String, dynamic>{
                  ...foyer,
                  'a_verifier': true,
                  'issue': 'perdu',
                  'frais_mineur': 1500,
                },
                Routes.tuteurFoyerRecharge,
              ),
            ]),
            gestes: () => ouvrirLaCloche(tester),
          );
        });

        testWidgets('9 cloche, direction, $nom', (WidgetTester tester) async {
          await _famille(
            tester,
            '9_cloche_direction_${l}_$nom',
            taille: taille,
            serveur: _serveurAVerifier(),
            role: AppRole.admin,
            base: Routes.adminNotifications,
            depart: Routes.adminNotifications,
            surcharges: _avis(<(String, Map<String, dynamic>, String)>[
              for (final String sujet in <String>[
                'paiement_a_verifier',
                'paiement_rendu_peut_etre_compte',
                'paiement_peut_etre_compte_deux_fois',
                'contestation_sans_reponse',
              ])
                (
                  'application_souci',
                  <String, dynamic>{'portee': 'direction', 'sujet': sujet},
                  Routes.adminPersonnesElevePour(_mariam),
                ),
            ]),
          );
        });

        for (final (String ecran, Key? touche) in <(String, Key?)>[
          ('dossier', null),
          ('compter', PaiementsAVerifierFiche.cleCompter('c1')),
          ('clore', PaiementsAVerifierFiche.cleClore('c1')),
        ]) {
          testWidgets('8 a verifier, direction $ecran, $nom', (
            WidgetTester tester,
          ) async {
            await _direction(
              tester,
              _aVerifier,
              '8_direction_${ecran}_${l}_$nom',
              taille: taille,
              touche: touche,
            );
          });
        }

        testWidgets('8 a verifier, direction suites, $nom', (
          WidgetTester tester,
        ) async {
          await _direction(
            tester,
            _suites,
            '8_direction_suites_${l}_$nom',
            taille: taille,
            montrer: PaiementsAVerifierFiche.clePhrase('c6'),
          );
        });

        testWidgets('8 a verifier, direction clos, $nom', (
          WidgetTester tester,
        ) async {
          await _direction(
            tester,
            _aVerifier,
            '8_direction_clos_${l}_$nom',
            taille: taille,
            montrer: PaiementsAVerifierFiche.clePhrase('c3'),
          );
        });

        testWidgets('7 famille sans rien a payer, $nom', (
          WidgetTester tester,
        ) async {
          await _famille(
            tester,
            '7_foyer_rien_a_payer_${l}_$nom',
            taille: taille,
            serveur: ServeurPaiement(<ProfilServeur>[
              ProfilServeur(
                _ibrahim,
                'Ibrahim',
                accesOffertJusquA: '2027-02-28',
              ),
            ]),
            finances: _decembre(<FinancesProfil>[_ibrahimOffert]),
            depart: Routes.tuteurFoyer,
          );
        });
      }
    });
  }
}
