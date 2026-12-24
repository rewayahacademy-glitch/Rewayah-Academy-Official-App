// Captures du lot « payer un enseignant par n'importe quel prestataire » : la
// vraie page de la direction (vrai routeur, vraies polices), a 390, 1280 et
// 1440, puis 320 en texte double, le sombre, l'arabe et l'anglais. Noms, comptes
// et montants inventes ; rien ne vient d'un serveur. Sautees sans CAPTURE_DIR.
//
// CAPTURE_DIR=docs/current/captures/E2E/versements-voies flutter test \
//   test/capture/versements_voies_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_coordonnees_versement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_tarifs_particuliers.dart';
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/port_versement_ordres.dart';
import 'package:rewayah_academy/core/capacites/port_versements_paie.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;
import 'package:rewayah_academy/features/admin_configuration_regles/regles_versements.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/a_valider_page.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/decision_validation.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paie_wise.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/detail_versement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/feuille_versements.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/preparer_versement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/resultat_inconnu.dart';

import '../features/paiements_recus/faux_versement.dart';
import '../router/support_routeur.dart';
import '../support/harnais.dart';
import '../support/sens_et_echelle.dart';
import '../support/versements/faux_ordres.dart';
import 'outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;

const Size _telephone = Size(390, 844);

class _Familles implements PortPaiementsSaisis {
  const _Familles();

  @override
  Future<List<ElevePourPaiement>> eleves() async => const <ElevePourPaiement>[
    ElevePourPaiement(
      profilId: 'f1',
      prenom: 'Bilal',
      nom: 'Essai',
      matricule: 'RA-26-7001',
      resteAPayer: Montant(5500, 'USD'),
    ),
  ];

  @override
  Object? noSuchMethod(Invocation _) => throw UnimplementedError();
}

/// Aucun tarif particulier : la page les lit aussi.
class _Tarifs implements PortTarifsParticuliers {
  const _Tarifs();

  @override
  Future<List<TarifParticulier>> liste() async => const <TarifParticulier>[];

  @override
  Object? noSuchMethod(Invocation _) => throw UnimplementedError();
}

/// Les reglages au depart : rien d'allume, aucun plafond.
class _Reglages implements ServiceConfiguration {
  const _Reglages();

  static const Map<String, Object?> _valeurs = <String, Object?>{
    'session_duration_minutes': 60,
    'break_minutes_between_sessions': 30,
    cleDepassementSeance: 10,
    'max_students_per_teacher': 5,
    'matching_horizon_weeks': 4,
    'camera_auto_allow_min_age': 11,
    'child_ui_mode_max_age': 8,
    'max_devices_per_student': 2,
    'max_concurrent_sessions_per_profile': 1,
    cleClassesParEnseignant: 3,
    cleClassesMinimum: 4,
    cleClassesMaxEnfants: 5,
    cleClassesMaxAdultes: 6,
    cleClassesMaxDebutants: 5,
    cleDeviseReference: 'USD',
  };

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles)
      ValeurConfig(
        cle: c,
        valeur: clesVersementsActifs.contains(c) ? false : _valeurs[c],
      ),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async {}
}

/// Une journee ordinaire : trois versements en cours, quatre personnes a payer,
/// quatre versements finis.
ServeurVersements _journee() {
  OrdreVersement o(
    String id,
    String nom,
    String matricule,
    int centimes,
    VoieVersement voie,
    EtatOrdreVersement etat, {
    String? motif,
    DateTime? fichier,
  }) => ordre(
    id: id,
    enseignantId: 'e-$id',
    nom: nom,
    matricule: matricule,
    centimes: centimes,
    voie: voie,
    etat: etat,
    motifAutreVoie: motif,
    fichierWiseLe: fichier,
  );
  final EtapeVersement valide = etape('Aicha Essai', jours: 1);
  return ServeurVersements(
    ordres: <OrdreVersement>[
      copie(
        o(
          'o1',
          'Fatou Essai',
          'RA-26-4817',
          12000,
          VoieVersement.verto,
          EtatOrdreVersement.valide,
        ),
        decide: valide,
      ),
      o(
        'o2',
        'Mariam Essai',
        'RA-26-1203',
        9000,
        VoieVersement.payoneer,
        EtatOrdreVersement.aValider,
        motif: 'Mariam demande à être payée par Payoneer ce mois-ci.',
        fichier: DateTime(2026, 12, 3),
      ),
      copie(
        o(
          'o3',
          'Hawa Essai',
          'RA-26-2290',
          15000,
          VoieVersement.verto,
          EtatOrdreVersement.aConfirmer,
        ),
        decide: valide,
        commence: etape('Salma Essai'),
      ),
      copie(
        o(
          'o4',
          'Zahra Essai',
          'RA-26-3356',
          4000,
          VoieVersement.wise,
          EtatOrdreVersement.parti,
        ),
        decide: valide,
        note: etape('Karima Essai'),
        verseLe: DateTime(2026, 12, 23),
        reference: 'TX-2026-12-0042',
      ),
      copie(
        o(
          'o5',
          'Rokia Essai',
          'RA-26-5518',
          7000,
          VoieVersement.verto,
          EtatOrdreVersement.retourne,
        ),
        decide: valide,
        note: etape('Karima Essai', jours: 1),
        verseLe: DateTime(2026, 12, 22),
        reference: 'VRT-2026-0117',
        retour: etape(
          'Karima Essai',
          motif: "Le compte de l'enseignante était fermé.",
        ),
      ),
    ],
    personnes: <PersonneAVerser>[
      personne(
        id: 'p1',
        nom: 'Leila Essai',
        matricule: 'RA-26-6640',
        centimes: 11050,
      ),
      personne(
        id: 'p2',
        nom: 'Safia Essai',
        matricule: 'RA-26-7712',
        centimes: 6400,
        fichierWiseLe: DateTime(2026, 12, 3),
      ),
      personne(
        id: 'p3',
        nom: 'Rokia Essai',
        matricule: 'RA-26-5518',
        centimes: 7000,
      ),
      personne(
        id: 'p4',
        nom: 'Nour Essai',
        matricule: 'RA-26-8809',
        centimes: 3150,
        refus: <VoieVersement, String?>{
          for (final VoieVersement v in voiesAllumees)
            v: 'versement_beneficiaire_absent',
        },
      ),
    ],
  );
}

final ExportWise _export = ExportWise(
  exportId: 'x1',
  mois: moisVersements,
  colonnes: const <String>['name'],
  lignes: const <List<String>>[
    <String>['Leila Essai'],
    <String>['Safia Essai'],
  ],
  manquants: <EnseignantSansCoordonnees>[
    EnseignantSansCoordonnees(
      enseignantId: 'e-o1',
      nom: 'Fatou Essai',
      matricule: 'RA-26-4817',
      montant: usd(12000),
      aucune: false,
      ordreEnCours: true,
    ),
    EnseignantSansCoordonnees(
      enseignantId: 'e-o3',
      nom: 'Hawa Essai',
      matricule: 'RA-26-2290',
      montant: usd(15000),
      aucune: false,
      autreVoie: true,
    ),
    EnseignantSansCoordonnees(
      enseignantId: 'p4',
      nom: 'Nour Essai',
      matricule: 'RA-26-8809',
      montant: usd(3150),
      aucune: true,
    ),
  ],
  total: usd(17450),
);

/// Une image : son nom, sa taille, sa langue, son theme, son echelle.
class _Prise {
  const _Prise(
    this.nom, {
    this.taille = _telephone,
    this.langue = AppLocale.fr,
    this.mode = ThemeMode.light,
    this.echelle = 1,
  });

  final String nom;
  final Size taille;
  final AppLocale langue;
  final ThemeMode mode;
  final double echelle;
}

/// Le telephone et les deux largeurs d'ordinateur.
List<_Prise> _partout(String nom, {double hauteur = 900}) => <_Prise>[
  _Prise('${nom}_390'),
  _Prise('${nom}_1280', taille: Size(1280, hauteur)),
  _Prise('${nom}_1440', taille: Size(1440, hauteur)),
];

Future<void> _toucher(WidgetTester tester, Key cle) async {
  final Finder f = find.byKey(cle);
  await tester.ensureVisible(f);
  await stabiliser(tester);
  await tester.tap(f);
  await stabiliser(tester);
}

/// Monte la page [chemin] : le routeur de l'application, et la couche des avis
/// comme dans `app.dart` (l'avis d'un geste se lit en haut de l'image).
Future<void> _ouvrir(
  WidgetTester tester,
  _Prise p,
  String chemin, {
  FauxOrdres? port,
  String moi = 'Karima Essai',
  bool horsLigne = false,
}) async {
  masquerRubanDebug();
  await tester.runAsync(() => LocaleSettings.setLocale(p.langue));
  final FauxOrdres ordres = port ?? FauxOrdres(_journee(), moi: moi);
  tester.view.physicalSize = p.taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final TransitionBuilder sens = sensEtEchelle(
    direction: p.langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
    echelle: p.echelle,
  )!;
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(FausseSourceSession(sessionActive(AppRole.admin))),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
        horlogeFormulairesProvider.overrideWithValue(() => jourVersements),
        portPaiementsSaisisProvider.overrideWithValue(const _Familles()),
        portTarifsParticuliersProvider.overrideWithValue(const _Tarifs()),
        portCoordonneesVersementProvider.overrideWithValue(
          FauxCoordonnees(export: _export),
        ),
        portVersementsPaieProvider.overrideWithValue(FauxVersements()),
        portVersementOrdresProvider.overrideWithValue(ordres),
        portValidationsFinanceProvider.overrideWithValue(
          FauxValidations(ordres.serveur, moi: moi),
        ),
        serviceConfigurationProvider.overrideWithValue(const _Reglages()),
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
              themeMode: p.mode,
              builder: (BuildContext contexte, Widget? enfant) =>
                  sens(contexte, coucheAvisDeTest(contexte, enfant)),
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(chemin);
  await stabiliser(tester);
  await stabiliser(tester);
}

/// Ouvre la feuille des versements, puis [ligne].
Future<void> _feuille(WidgetTester tester, [Key? ligne]) async {
  await _toucher(tester, BlocPaieWise.cleSuivre);
  if (ligne != null) await _toucher(tester, ligne);
}

void main() {
  void prendre(
    List<_Prise> prises,
    Future<void> Function(WidgetTester tester, _Prise p) scene,
  ) {
    for (final _Prise p in prises) {
      testWidgets(p.nom, (WidgetTester tester) async {
        await scene(tester, p);
        debugPrint('PNG ${await capturerVue(tester, p.nom)}');
      });
    }
  }

  const String paiements = Routes.adminFinancePaiements;
  final Key o1 = FeuilleVersements.cleOrdre('o1');

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    prendre(
      <_Prise>[
        ..._partout('01_paiements'),
        const _Prise('01_paiements_ar_390', langue: AppLocale.ar),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, paiements);
        await tester.ensureVisible(find.byKey(BlocPaieWise.cleSuivre));
        await stabiliser(tester);
      },
    );

    prendre(
      <_Prise>[
        ..._partout('02_liste'),
        const _Prise('02_liste_longue_390', taille: Size(390, 1500)),
        const _Prise('02_liste_ar_390', langue: AppLocale.ar),
        const _Prise('02_liste_en_390', langue: AppLocale.en),
        const _Prise('02_liste_320x2', taille: Size(320, 844), echelle: 2),
        const _Prise(
          '02_liste_sombre_1440',
          taille: Size(1440, 900),
          mode: ThemeMode.dark,
        ),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, paiements);
        await _feuille(tester);
      },
    );

    prendre(_partout('03_preparer'), (tester, p) async {
      await _ouvrir(tester, p, paiements);
      await _feuille(tester, FeuilleVersements.clePersonne('p1'));
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
    });

    prendre(
      const <_Prise>[
        _Prise('04_preparer_apres_fichier_wise_390', taille: Size(390, 1150)),
        _Prise(
          '04_preparer_apres_fichier_wise_ar_390',
          taille: Size(390, 1150),
          langue: AppLocale.ar,
        ),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, paiements);
        await _feuille(tester, FeuilleVersements.clePersonne('p2'));
        await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      },
    );

    prendre(
      <_Prise>[
        ..._partout('05_a_valider'),
        const _Prise('05_a_valider_ar_390', langue: AppLocale.ar),
      ],
      (tester, p) =>
          _ouvrir(tester, p, Routes.adminFinanceAValider, moi: 'Aicha Essai'),
    );

    prendre(
      const <_Prise>[
        _Prise('06_decision_390', taille: Size(390, 1250)),
        _Prise('06_decision_1440', taille: Size(1440, 900)),
        _Prise(
          '06_decision_ar_390',
          taille: Size(390, 1250),
          langue: AppLocale.ar,
        ),
      ],
      (tester, p) async {
        await _ouvrir(
          tester,
          p,
          Routes.adminFinanceAValider,
          moi: 'Aicha Essai',
        );
        await _toucher(tester, AValiderBloc.cleDemande('o2'));
      },
    );

    prendre(
      const <_Prise>[
        _Prise('07_decision_sa_propre_demande_390', taille: Size(390, 1250)),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, Routes.adminFinanceAValider);
        await _toucher(tester, AValiderBloc.cleDemande('o2'));
      },
    );

    prendre(
      const <_Prise>[
        _Prise('08_decision_validee_390', taille: Size(390, 1250)),
      ],
      (tester, p) async {
        await _ouvrir(
          tester,
          p,
          Routes.adminFinanceAValider,
          moi: 'Aicha Essai',
        );
        await _toucher(tester, AValiderBloc.cleDemande('o2'));
        await _toucher(tester, FeuilleDecisionValidation.cleValider);
      },
    );

    prendre(_partout('09_valide'), (tester, p) async {
      await _ouvrir(tester, p, paiements);
      await _feuille(tester, o1);
    });

    prendre(
      <_Prise>[
        const _Prise('10_virement_390', taille: Size(390, 1700)),
        const _Prise('10_virement_1280', taille: Size(1280, 900)),
        const _Prise('10_virement_1440', taille: Size(1440, 900)),
        const _Prise(
          '10_virement_ar_390',
          taille: Size(390, 1700),
          langue: AppLocale.ar,
        ),
        const _Prise(
          '10_virement_en_390',
          taille: Size(390, 1700),
          langue: AppLocale.en,
        ),
        const _Prise(
          '10_virement_sombre_390',
          taille: Size(390, 1700),
          mode: ThemeMode.dark,
        ),
        const _Prise('10_virement_320x2', taille: Size(320, 3400), echelle: 2),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, paiements);
        await _feuille(tester, o1);
        await _toucher(tester, DetailVersement.cleCommencer);
      },
    );

    prendre(const <_Prise>[_Prise('11_attente_390', taille: Size(390, 1700))], (
      tester,
      p,
    ) async {
      final FauxOrdres port = FauxOrdres(_journee());
      await _ouvrir(tester, p, paiements, port: port);
      await _feuille(tester, o1);
      await _toucher(tester, DetailVersement.cleCommencer);
      await tester.enterText(
        find.byKey(DetailVersement.cleReference),
        'VRT-2026-0118',
      );
      port.attente = Completer<void>();
      await _toucher(tester, DetailVersement.cleEnvoi);
      addTearDown(port.attente!.complete);
    });

    prendre(const <_Prise>[_Prise('12_parti_390')], (tester, p) async {
      await _ouvrir(tester, p, paiements);
      await _feuille(tester, o1);
      await _toucher(tester, DetailVersement.cleCommencer);
      await tester.enterText(
        find.byKey(DetailVersement.cleReference),
        'VRT-2026-0118',
      );
      await _toucher(tester, DetailVersement.cleEnvoi);
      await tester.ensureVisible(find.byKey(DetailVersement.cleRetour));
      await stabiliser(tester);
    });

    prendre(
      const <_Prise>[
        _Prise('13_resultat_inconnu_390', taille: Size(390, 1000)),
      ],
      (tester, p) async {
        final FauxOrdres port = FauxOrdres(_journee());
        await _ouvrir(tester, p, paiements, port: port);
        await _feuille(tester, o1);
        await _toucher(tester, DetailVersement.cleCommencer);
        await tester.enterText(
          find.byKey(DetailVersement.cleReference),
          'VRT-2026-0118',
        );
        port.reponsePerdue = true;
        await _toucher(tester, DetailVersement.cleEnvoi);
        await tester.ensureVisible(find.byKey(ResultatInconnu.cleVerifier));
        await stabiliser(tester);
      },
    );

    prendre(const <_Prise>[_Prise('14_envoi_refuse_390')], (tester, p) async {
      final FauxOrdres port = FauxOrdres(_journee());
      await _ouvrir(tester, p, paiements, port: port);
      await _feuille(tester, o1);
      await _toucher(tester, DetailVersement.cleCommencer);
      await tester.enterText(
        find.byKey(DetailVersement.cleReference),
        'VRT-2026-0118',
      );
      port.erreurGeste = const RefusVersement('versement_montant_change');
      await _toucher(tester, DetailVersement.cleEnvoi);
    });

    prendre(const <_Prise>[_Prise('15_commence_par_une_autre_390')], (
      tester,
      p,
    ) async {
      await _ouvrir(tester, p, paiements);
      await _feuille(tester, FeuilleVersements.cleOrdre('o3'));
    });

    prendre(
      const <_Prise>[
        _Prise('16_argent_revenu_390', taille: Size(390, 1000)),
        _Prise(
          '16_argent_revenu_ar_390',
          taille: Size(390, 1000),
          langue: AppLocale.ar,
        ),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, paiements);
        await _feuille(tester, FeuilleVersements.cleOrdre('o4'));
        await _toucher(tester, DetailVersement.cleRetour);
      },
    );

    prendre(const <_Prise>[_Prise('17_revenu_390')], (tester, p) async {
      await _ouvrir(tester, p, paiements);
      await _feuille(tester, FeuilleVersements.cleOrdre('o5'));
    });

    prendre(
      const <_Prise>[
        _Prise('18_export_suivi_a_part_390', taille: Size(390, 1100)),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, paiements);
        await _toucher(tester, BlocPaieWise.cleExporter);
        await _toucher(tester, FeuilleExportWise.cleAction);
      },
    );

    prendre(const <_Prise>[_Prise('19_chargement_390')], (tester, p) async {
      final FauxOrdres port = FauxOrdres(_journee())
        ..attenteLecture = Completer<void>();
      addTearDown(port.attenteLecture!.complete);
      await _ouvrir(tester, p, paiements, port: port);
      await _feuille(tester);
    });

    prendre(const <_Prise>[_Prise('20_erreur_390')], (tester, p) async {
      final FauxOrdres port = FauxOrdres(_journee());
      await _ouvrir(tester, p, paiements, port: port);
      port.erreurLecture = TimeoutException('serveur muet');
      await _feuille(tester);
    });

    prendre(const <_Prise>[_Prise('21_hors_ligne_390')], (tester, p) async {
      final FauxOrdres port = FauxOrdres(_journee())
        ..erreurLecture = TimeoutException('pas de reseau');
      await _ouvrir(tester, p, paiements, port: port, horsLigne: true);
      port.erreurLecture = TimeoutException('pas de reseau');
      await _feuille(tester);
    });

    prendre(const <_Prise>[_Prise('22_vide_390')], (tester, p) async {
      await _ouvrir(
        tester,
        p,
        paiements,
        port: FauxOrdres(ServeurVersements()),
      );
      await _feuille(tester);
    });

    prendre(
      <_Prise>[
        ..._partout('23_reglages'),
        const _Prise('23_reglages_ar_390', langue: AppLocale.ar),
      ],
      (tester, p) async {
        await _ouvrir(tester, p, Routes.adminConfigurationRegles);
        await tester.ensureVisible(
          find.byKey(cleInterrupteurVersement(VoieVersement.pawapay)),
        );
        await stabiliser(tester);
      },
    );

    prendre(const <_Prise>[_Prise('24_plafond_390')], (tester, p) async {
      await _ouvrir(tester, p, Routes.adminConfigurationRegles);
      await _toucher(
        tester,
        const ValueKey<String>('regles-versement.plafond_unitaire_mineur'),
      );
    });
  });
}
