// CL-E3 : captures R3 du dossier d'une classe et de chaque page de geste, dans
// la VRAIE coque d'administration, aux largeurs 1280, 1440 et 390, en arabe,
// en sombre, avec les cinq etats (voir
// docs/current/captures/E2E/CL-E3/journal.txt). Sans CAPTURE_DIR, le test ne
// fait que verifier que chaque ecran se rend sans exception. Donnees de test
// seulement : les noms de la maquette sont inventes.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/admin/service_plan_classe.dart'
    show etapeClasseProvider;
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_gestes_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show languesCoursProvider;
import 'package:rewayah_academy/core/priere/lieu_priere.dart'
    show LectureCreneauPriere;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart'
    show PortFuseauVu, poserHorlogeCreneauxPourTest, portFuseauVuProvider;
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart'
    show FuseauVu;
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart'
    show MonHorloge, monHorlogeProvider, poserMonHorlogePourTest;
import 'package:rewayah_academy/features/priere_serveur/bloc_priere_classe.dart'
    show lectureClassePriereProvider;

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../../support/demo/mode_demonstration.dart';
import '../../support/demo/repere_demonstration.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_classes.dart';
import '../../support/gestion_eleves/faux_compteurs.dart';
import '../../support/gestion_eleves/faux_conseils.dart';
import '../../support/gestion_eleves/faux_dossier_classe.dart';
import '../../support/gestion_eleves/faux_placement.dart';

const Map<String, Object?> _paris = <String, Object?>{
  'fuseau': 'Europe/Paris',
  'decalage_secondes': 3600,
  'prochain_changement': '2027-03-28T01:00:00Z',
  'decalage_apres': 7200,
  'changement_suivant': '2027-10-31T01:00:00Z',
};
const Map<String, Object?> _riyad = <String, Object?>{
  'fuseau': 'Asia/Riyadh',
  'decalage_secondes': 10800,
  'prochain_changement': null,
};

class _Fuseaux implements PortFuseauVu {
  @override
  Future<FuseauVu?> lire(String fuseau) async => FuseauVu.lire(
    <String, Map<String, Object?>>{
      'Europe/Paris': _paris,
      'Asia/Riyadh': _riyad,
    }[fuseau],
  );
}

LigneClasse _fajr() => ligneClasse(
  'c1',
  'Al-Fajr',
  genre: 'hommes',
  effectif: 3,
  signaux: <String>[
    'seances_a_reprogrammer',
    'sous_minimum',
    'horaire_ne_convient_pas',
  ],
  mesures: <String, int?>{'seancesAReprogrammer': 2, 'horaireNeConvientPas': 1},
  langue: 'Peul',
  enseignant: 'Idrissa Kone',
  creneaux: const <CreneauLigneClasse>[
    CreneauLigneClasse(jour: 3, heure: 18, duree: 60),
    CreneauLigneClasse(jour: 6, heure: 18, duree: 60),
  ],
);

DossierClasse _dossier() => dossierDeTest(
  _fajr(),
  eleves: <EleveDossierClasse>[
    eleveDossier(
      'e1',
      'Oumar',
      'K.',
      famille: 'K.',
      presences: <String>['presente', 'presente', 'presente', 'absente'],
    ),
    eleveDossier(
      'e2',
      'Tidiane',
      'B.',
      famille: 'B.',
      presences: <String>['presente', 'presente', 'presente', 'presente'],
    ),
    eleveDossier(
      'e3',
      'Gaoussou',
      'D.',
      famille: 'D.',
      etape: 'Étape 1',
      presences: <String>['absente', 'presente', 'presente', 'presente'],
    ),
  ],
  aReprogrammer: const <SeanceDossierClasse>[
    SeanceDossierClasse(
      id: 'r1',
      debut: '2026-11-21T17:00:00Z',
      depuis: '2026-11-21T18:00:00Z',
    ),
    SeanceDossierClasse(
      id: 'r2',
      debut: '2026-11-25T17:00:00Z',
      depuis: '2026-11-25T18:00:00Z',
    ),
  ],
  aVenir: const <SeanceDossierClasse>[
    SeanceDossierClasse(
      id: 's1',
      debut: '2026-12-02T17:00:00Z',
      etat: 'planned',
    ),
    SeanceDossierClasse(
      id: 's2',
      debut: '2026-12-05T17:00:00Z',
      etat: 'planned',
    ),
  ],
  passees: const <SeanceDossierClasse>[
    SeanceDossierClasse(
      id: 'p1',
      debut: '2026-11-28T17:00:00Z',
      etat: 'ended',
      presents: 2,
    ),
    SeanceDossierClasse(
      id: 'p2',
      debut: '2026-11-25T17:00:00Z',
      etat: 'teacher_absent',
    ),
  ],
  journal: const <LigneJournalClasse>[
    LigneJournalClasse(
      le: '2026-11-29T09:00:00Z',
      nature: 'regler_classe',
      par: 'Direction',
      motif: 'Langue des trois familles',
    ),
    LigneJournalClasse(
      le: '2026-10-04T09:00:00Z',
      nature: 'creer_classe',
      par: 'Direction',
    ),
  ],
  horaireNeConvientPas: 1,
);

Conseil _enseignant(String id, String prenom, {bool ok = true}) => Conseil(
  rang: 1,
  score: ok ? 90 : 10,
  conforme: ok,
  bande: ok ? BandeConseil.conseille : BandeConseil.neConvientPas,
  raisons: <RaisonConseil>[
    RaisonConseil(
      code: ok ? 'meme_langue' : 'genre_incompatible',
      sens: ok ? 'plus' : 'bloque',
    ),
  ],
  cible: CibleEnseignant(id: id, prenom: prenom, nom: 'Exemple', classes: 1),
);

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  String adresse, {
  required double largeur,
  double hauteur = 1000,
  ThemeMode mode = ThemeMode.light,
  bool horsLigne = false,
  bool erreur = false,
  bool chargement = false,
  bool vide = false,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const SizedBox());
  final MonHorloge lecture = MonHorloge.lire(<String, Object?>{
    'maintenant': '2026-11-29T14:20:00Z',
    'moi': _paris,
    'academie': _riyad,
  });
  poserMonHorlogePourTest(lecture);
  poserHorlogeCreneauxPourTest(() => DateTime.utc(2026, 11, 29, 14, 20));
  final DossierClasse plein = _dossier();
  final FauxDossierClasse dossier =
      FauxDossierClasse(
          dossiers: <String, DossierClasse>{
            'c1': vide
                ? dossierDeTest(
                    ligneClasse(
                      'c1',
                      'As-Sabr',
                      effectif: 0,
                      signaux: <String>['vide', 'langue_a_poser'],
                      langue: null,
                    ),
                  )
                : plein,
          },
          conseilles: <EleveConseilleClasse>[
            conseilleDeTest('n1', 'Alpha', 'B.'),
            conseilleDeTest(
              'n2',
              'Bilal',
              'T.',
              bande: BandeConseil.neConvientPas,
              possible: false,
              raisons: const <RaisonConseil>[
                RaisonConseil(code: 'genre_incompatible', sens: 'bloque'),
              ],
            ),
          ],
        )
        ..erreur = erreur ? Exception('muet') : null
        ..attente = chargement ? Completer<void>() : null;
  final List<Override> surcharges = <Override>[
    ...surchargesDemoAdmin(environnement: 'staging'),
    monHorlogeProvider.overrideWith((Ref ref) async => lecture),
    portFuseauVuProvider.overrideWithValue(_Fuseaux()),
    portClassesProvider.overrideWithValue(
      FauxClasses(lignes: <LigneClasse>[_fajr()]),
    ),
    portCompteursProvider.overrideWithValue(
      FauxCompteurs(
        const CompteursGestion(
          classesASurveiller: 4,
          classesAOuvrir: 1,
          seancesReportees: 5,
          remplacementsNonPourvus: 3,
          creneauxBrouillon: 1,
        ),
      ),
    ),
    capacitesDirectionProvider.overrideWith(
      (Ref _) => FauxCapacites.toutes().lire(),
    ),
    portDossierClasseProvider.overrideWithValue(dossier),
    portGestesClasseProvider.overrideWithValue(FauxGestesClasse()),
    portPlacementProvider.overrideWithValue(FauxPlacement()),
    portConseilsProvider.overrideWithValue(
      FauxConseils(
        const <Conseil>[],
        enseignants: <Conseil>[
          _enseignant('t1', 'Nassim'),
          _enseignant('t2', 'Modibo'),
          _enseignant('t3', 'Lansana', ok: false),
        ],
      ),
    ),
    portPartagePedagogiqueProvider.overrideWithValue(FauxPartagePedagogique()),
    etapeClasseProvider.overrideWith((Ref ref, String id) async => null),
    lectureClassePriereProvider.overrideWith(
      (Ref ref, String id) async => const <LectureCreneauPriere>[],
    ),
    languesCoursProvider.overrideWith(
      (Ref _) async => const <LangueCours>[
        LangueCours(code: 'francais', nom: 'Français'),
        LangueCours(code: 'peul', nom: 'Peul'),
        LangueCours(code: 'anglais', nom: 'Anglais'),
      ],
    ),
    if (horsLigne)
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: surcharges,
      child: TranslationProvider(
        child: RewayahApp(
          themeMode: mode,
          builder: (BuildContext context, Widget? child) =>
              RepereDemonstration(child: child),
        ),
      ),
    ),
  );
  await _laisser(tester);
  final GoRouter routeur = ProviderScope.containerOf(
    tester.element(find.byType(RewayahApp)),
  ).read(routeurProvider);
  routeur.go(adresse);
  await _laisser(tester);
}

Future<void> _capturer(WidgetTester tester, String nom) async {
  expect(tester.takeException(), isNull, reason: nom);
  if (dossierCapture == null) return;
  // ignore: avoid_print
  print('PNG ${await capturerVue(tester, nom)}');
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(masquerRubanDebug);
  tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

  const String d = '/admin/classes/c1';
  final Map<String, String> gestes = <String, String>{
    'changer': '$d/enseignant',
    'placer': '$d/placer',
    'date': '$d/date?report=r1',
    'creer': '/admin/classes/nouvelle',
    'fermer': '$d/fermer',
    'regler': '$d/regler',
    'creneaux': '$d/creneaux',
    'remplacant': '$d/remplacant?seance=s1',
    'retirer': '$d/retirer?eleve=e1',
  };

  for (final double w in <double>[1280, 1440, 390]) {
    testWidgets('dossier : contenu a $w', (WidgetTester tester) async {
      await _monter(tester, d, largeur: w, hauteur: w < 600 ? 2400 : 2100);
      await _capturer(tester, 'dossier_contenu_${w.toInt()}_fr_clair');
    });
    for (final String etat in <String>[
      'chargement',
      'vide',
      'erreur',
      'horsligne',
    ]) {
      testWidgets('dossier : $etat a $w', (WidgetTester tester) async {
        await _monter(
          tester,
          d,
          largeur: w,
          hauteur: w < 600 ? 1600 : 1300,
          chargement: etat == 'chargement',
          vide: etat == 'vide',
          erreur: etat == 'erreur',
          horsLigne: etat == 'horsligne',
        );
        await _capturer(tester, 'dossier_${etat}_${w.toInt()}_fr_clair');
      });
    }
  }

  testWidgets('dossier : sombre, 1440 et 390', (WidgetTester tester) async {
    await _monter(
      tester,
      d,
      largeur: 1440,
      hauteur: 2100,
      mode: ThemeMode.dark,
    );
    await _capturer(tester, 'dossier_contenu_1440_fr_sombre');
    await _monter(tester, d, largeur: 390, hauteur: 2400, mode: ThemeMode.dark);
    await _capturer(tester, 'dossier_contenu_390_fr_sombre');
  });

  testWidgets('dossier : arabe de droite a gauche, 1440 et 390', (
    WidgetTester tester,
  ) async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await _monter(tester, d, largeur: 1440, hauteur: 2100);
    await _capturer(tester, 'dossier_contenu_1440_ar_clair');
    await _monter(tester, d, largeur: 390, hauteur: 2400);
    await _capturer(tester, 'dossier_contenu_390_ar_clair');
  });

  for (final MapEntry<String, String> g in gestes.entries) {
    for (final double w in <double>[1280, 1440, 390]) {
      testWidgets('geste ${g.key} a $w', (WidgetTester tester) async {
        await _monter(
          tester,
          g.value,
          largeur: w,
          hauteur: w < 600 ? 2000 : 1300,
        );
        await _capturer(tester, 'geste_${g.key}_contenu_${w.toInt()}_fr_clair');
      });
    }
    testWidgets('geste ${g.key} : arabe, sombre, erreur, hors ligne', (
      WidgetTester tester,
    ) async {
      await LocaleSettings.setLocale(AppLocale.ar);
      await _monter(tester, g.value, largeur: 1440, hauteur: 1300);
      await _capturer(tester, 'geste_${g.key}_contenu_1440_ar_clair');
      await LocaleSettings.setLocale(AppLocale.fr);
      await _monter(
        tester,
        g.value,
        largeur: 1440,
        hauteur: 1300,
        mode: ThemeMode.dark,
      );
      await _capturer(tester, 'geste_${g.key}_contenu_1440_fr_sombre');
      if (g.key != 'creer') {
        await _monter(
          tester,
          g.value,
          largeur: 1440,
          hauteur: 900,
          erreur: true,
        );
        await _capturer(tester, 'geste_${g.key}_erreur_1440_fr_clair');
      }
      await _monter(
        tester,
        g.value,
        largeur: 1440,
        hauteur: 1300,
        horsLigne: true,
      );
      await _capturer(tester, 'geste_${g.key}_horsligne_1440_fr_clair');
    });
  }
}
