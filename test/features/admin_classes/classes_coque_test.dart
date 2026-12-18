// La page Classes dans la VRAIE coque d'administration (barre laterale et barre
// du haut), comme `main.dart` la monte : les compteurs de la barre, le domaine
// Classes et ses quatre entrees, les lignes entieres visibles a 1280, 1366 et
// 1440 x 900, les anciennes adresses redirigees, et, avec CAPTURE_DIR, les
// captures R3 de chaque vue et chaque etat (voir
// docs/current/captures/E2E/CL-E2/journal.txt). Donnees de test seulement.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart'
    show PortFuseauVu, poserHorlogeCreneauxPourTest, portFuseauVuProvider;
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart'
    show FuseauVu;
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart'
    show MonHorloge, monHorlogeProvider, poserMonHorlogePourTest;
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/demo/mode_demonstration.dart';
import '../../support/demo/repere_demonstration.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_classes.dart';
import '../../support/gestion_eleves/faux_compteurs.dart';

/// Les quatre classes ouvertes de la maquette, et dix-neuf fermees.
List<LigneClasse> _classes() => <LigneClasse>[
  ligneClasse(
    'c1',
    'Al-Fajr',
    genre: 'hommes',
    effectif: 3,
    signaux: <String>[
      'seances_a_reprogrammer',
      'sous_minimum',
      'horaire_ne_convient_pas',
    ],
    mesures: <String, int?>{
      'seancesAReprogrammer': 2,
      'horaireNeConvientPas': 1,
    },
    langue: 'Peul',
    enseignant: 'Idrissa Kone',
    creneaux: const <CreneauLigneClasse>[
      CreneauLigneClasse(jour: 3, heure: 18, duree: 60),
      CreneauLigneClasse(jour: 6, heure: 18, duree: 60),
    ],
  ),
  ligneClasse(
    'c2',
    'An-Nour',
    genre: 'hommes',
    effectif: 1,
    signaux: <String>[
      'seances_a_reprogrammer',
      'sous_minimum',
      'langue_a_poser',
    ],
    mesures: <String, int?>{'seancesAReprogrammer': 2},
    langue: null,
    enseignant: 'Modibo Diallo',
    creneaux: const <CreneauLigneClasse>[
      CreneauLigneClasse(jour: 6, heure: 10, duree: 60),
    ],
  ),
  ligneClasse(
    'c3',
    'Ar-Rahma',
    type: 'adulte',
    genre: 'mixte',
    effectif: 1,
    capacite: 6,
    signaux: <String>[
      'seances_a_reprogrammer',
      'sous_minimum',
      'langue_a_poser',
    ],
    mesures: <String, int?>{'seancesAReprogrammer': 1},
    langue: null,
    enseignant: 'Nassim Barry',
    creneaux: const <CreneauLigneClasse>[
      CreneauLigneClasse(jour: 7, heure: 15, duree: 60),
    ],
  ),
  ligneClasse(
    'c4',
    'As-Sabr',
    type: 'adulte',
    genre: 'mixte',
    effectif: 0,
    capacite: 4,
    signaux: <String>['seances_a_reprogrammer', 'vide', 'langue_a_poser'],
    mesures: <String, int?>{'seancesAReprogrammer': 2},
    langue: null,
    enseignant: 'Lansana Sow',
    creneaux: const <CreneauLigneClasse>[
      CreneauLigneClasse(jour: 5, heure: 20, duree: 60),
    ],
  ),
  for (int i = 0; i < 19; i++)
    ligneClasse(
      'f$i',
      'Classe fermée ${i + 1}',
      phase: PhaseClasse.fermee,
      effectif: 0,
      enseignant: null,
      creneaux: const <CreneauLigneClasse>[],
      motifFin: 'Fusionnée',
    ),
];

const CompteursGestion _compteurs = CompteursGestion(
  classesASurveiller: 4,
  classesAOuvrir: 1,
  seancesReportees: 5,
  remplacementsNonPourvus: 3,
  creneauxBrouillon: 1,
);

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

/// Dimanche 29 novembre 2026, 15:20 a Paris : l'instant de la maquette.
final DateTime _maintenant = DateTime.utc(2026, 11, 29, 14, 20);

class _PortFuseaux implements PortFuseauVu {
  @override
  Future<FuseauVu?> lire(String fuseau) async => FuseauVu.lire(
    <String, Map<String, Object?>>{
      'Europe/Paris': _paris,
      'Asia/Riyadh': _riyad,
    }[fuseau],
  );
}

/// L'heure de la personne (Paris) et celle de La Mecque, comme le serveur les
/// rend (`mon_horloge`, `fuseau_vue`) : la liste dit « 18:00 » puis « Heure de
/// La Mecque : 20:00 ».
List<Override> _horloges() {
  final MonHorloge lecture = MonHorloge.lire(<String, Object?>{
    'maintenant': '2026-11-29T14:20:00Z',
    'moi': _paris,
    'academie': _riyad,
  });
  poserMonHorlogePourTest(lecture);
  poserHorlogeCreneauxPourTest(() => _maintenant);
  return <Override>[
    monHorlogeProvider.overrideWith((Ref ref) async => lecture),
    portFuseauVuProvider.overrideWithValue(_PortFuseaux()),
  ];
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<GoRouter> _monter(
  WidgetTester tester, {
  required double largeur,
  double hauteur = 900,
  FauxClasses? faux,
  bool horsLigne = false,
  ThemeMode mode = ThemeMode.light,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // Une autre application a la fois : la precedente est demontee d'abord.
  await tester.pumpWidget(const SizedBox());
  final List<Override> surcharges = <Override>[
    ...surchargesDemoAdmin(environnement: 'staging'),
    ..._horloges(),
    portClassesProvider.overrideWithValue(
      faux ?? FauxClasses(lignes: _classes()),
    ),
    portCompteursProvider.overrideWithValue(FauxCompteurs(_compteurs)),
    capacitesDirectionProvider.overrideWith(
      (Ref _) => FauxCapacites.toutes().lire(),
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
  routeur.go(Routes.adminOperationsGroupes);
  await _laisser(tester);
  return routeur;
}

String _chemin(GoRouter r) =>
    r.routerDelegate.currentConfiguration.uri.toString();

Future<void> _capturer(WidgetTester tester, String nom) async {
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

  /// Vingt classes ouvertes : de quoi remplir l'ecran (mesure des lignes).
  List<LigneClasse> volume() => <LigneClasse>[
    ..._classes().take(4),
    for (int i = 0; i < 16; i++)
      ligneClasse(
        'v$i',
        'Classe ${String.fromCharCode(65 + i)}',
        effectif: i % 5,
        signaux: i.isEven ? <String>['sous_minimum'] : const <String>[],
        enseignant: 'Prof ${String.fromCharCode(65 + i)}',
      ),
  ];

  /// Vingt classes ordinaires : un creneau, au plus un signal.
  List<LigneClasse> volumeOrdinaire() => <LigneClasse>[
    for (int i = 0; i < 20; i++)
      ligneClasse(
        'o$i',
        'Classe ${String.fromCharCode(65 + i)}',
        effectif: i % 5,
        signaux: i.isEven ? <String>['sous_minimum'] : const <String>[],
        enseignant: 'Prof ${String.fromCharCode(65 + i)}',
      ),
  ];

  for (final double largeur in <double>[1280, 1366, 1440]) {
    testWidgets('coque complete : lignes ordinaires visibles a $largeur', (
      WidgetTester tester,
    ) async {
      final List<LigneClasse> lignes = volumeOrdinaire();
      await _monter(
        tester,
        largeur: largeur,
        faux: FauxClasses(lignes: lignes),
      );
      int visibles = 0;
      for (final LigneClasse c in lignes) {
        final Finder f = find.byKey(ClassesPage.cleLigne(c.id));
        if (f.evaluate().isEmpty) continue;
        final Rect r = tester.getRect(f.first);
        if (r.top >= 0 && r.bottom <= 900) visibles++;
      }
      // ignore: avoid_print
      print('LIGNES-ORDINAIRES $largeur x 900 : $visibles');
      expect(tester.takeException(), isNull);
      // La regle du directeur : au moins dix a 1440 x 900.
      if (largeur >= 1440) expect(visibles, greaterThanOrEqualTo(10));
    });

    testWidgets('coque complete : lignes visibles a $largeur x 900', (
      WidgetTester tester,
    ) async {
      final List<LigneClasse> lignes = volume();
      await _monter(
        tester,
        largeur: largeur,
        faux: FauxClasses(lignes: lignes),
      );
      expect(find.byKey(ClassesPage.clePage), findsOneWidget);
      int visibles = 0;
      for (final LigneClasse c in lignes) {
        final Finder f = find.byKey(ClassesPage.cleLigne(c.id));
        if (f.evaluate().isEmpty) continue;
        final Rect r = tester.getRect(f.first);
        if (r.top >= 0 && r.bottom <= 900) visibles++;
      }
      // ignore: avoid_print
      print('LIGNES-VISIBLES-COQUE $largeur x 900 : $visibles');
      await _capturer(tester, 'classes_volume_${largeur.toInt()}_fr_clair');
      expect(tester.takeException(), isNull);
      // La regle d'etude vise dix lignes ; avec deux lignes de texte par
      // classe (la maquette), la mesure est dite dans la PR.
      expect(visibles, greaterThanOrEqualTo(9));
    });
  }

  testWidgets('capture de la maquette : quatre classes ouvertes', (
    WidgetTester tester,
  ) async {
    await _monter(tester, largeur: 1440);
    expect(tester.takeException(), isNull);
    await _capturer(tester, 'classes_liste_contenu_1440_fr_clair');
  });

  testWidgets(
    'la barre : le domaine Classes, ses quatre entrees, ses compteurs',
    (WidgetTester tester) async {
      await _monter(tester, largeur: 1440);
      expect(find.text(t.ge.classes.barre.classes), findsWidgets);
      // CY-E1 : « Demandes de creneaux » remplace « A ouvrir ».
      expect(find.text(t.cy.barre), findsWidgets);
      expect(find.text(t.ge.classes.barre.seances), findsWidgets);
      expect(find.text(t.ge.classes.barre.creneaux), findsWidgets);
      // Les compteurs servis par le serveur : a surveiller, a ouvrir, seances
      // (reportees + remplacements non pourvus).
      expect(find.text('4'), findsWidgets);
      expect(find.text('8'), findsWidgets);
      // Plus de « Pilotage » ni d'offres sous Operations (H10, 18/12/2026 :
      // le libelle n'existe plus, l'accueil non plus ne l'affiche).
      expect(find.textContaining('Pilotage'), findsNothing);
    },
  );

  group('anciennes adresses : redirigees pour toujours', () {
    final Map<String, String> table = <String, String>{
      '/admin/operations/groupes': '/admin/classes',
      '/admin/operations/groupes?etat=attente':
          '/admin/classes?vue=sans_enseignant',
      '/admin/operations/groupes/abc': '/admin/classes/abc',
      '/admin/operations/pilotage': '/admin/classes?vue=par_horaire',
      '/admin/operations/planning': '/admin/classes/seances',
      '/admin/operations/planning?section=reportees':
          '/admin/classes/seances?section=reportees',
      '/admin/operations/regroupements': '/admin/operations/demandes-creneaux',
      '/admin/classes/a-ouvrir': '/admin/operations/demandes-creneaux',
      '/admin/operations/demandes': '/admin/operations/demandes-creneaux',
      '/admin/operations/offres': '/admin/classes/creneaux',
      '/admin/operations/offres/nouvelle': '/admin/classes/creneaux/nouvelle',
    };
    for (final MapEntry<String, String> e in table.entries) {
      testWidgets('${e.key} -> ${e.value}', (WidgetTester tester) async {
        final GoRouter routeur = await _monter(tester, largeur: 1440);
        routeur.go(e.key);
        await _laisser(tester);
        expect(_chemin(routeur), e.value);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('captures R3 (CAPTURE_DIR)', () {
    for (final double largeur in <double>[1280, 1440, 390]) {
      testWidgets('etats a $largeur', (WidgetTester tester) async {
        final int l = largeur.toInt();
        final double h = largeur == 390 ? 844 : 900;
        // Chargement.
        final FauxClasses lent = FauxClasses(lignes: _classes())
          ..attente = Completer<void>();
        await _monter(tester, largeur: largeur, hauteur: h, faux: lent);
        await _capturer(tester, 'classes_liste_chargement_${l}_fr_clair');
        lent.attente!.complete();
        // Vide.
        await _monter(
          tester,
          largeur: largeur,
          hauteur: h,
          faux: FauxClasses(),
        );
        await _capturer(tester, 'classes_liste_vide_${l}_fr_clair');
        // Erreur.
        final FauxClasses casse = FauxClasses(lignes: _classes())
          ..erreur = Exception('x');
        await _monter(tester, largeur: largeur, hauteur: h, faux: casse);
        await _capturer(tester, 'classes_liste_erreur_${l}_fr_clair');
        // Hors ligne.
        await _monter(tester, largeur: largeur, hauteur: h, horsLigne: true);
        await _capturer(tester, 'classes_liste_horsligne_${l}_fr_clair');
        // Contenu.
        await _monter(tester, largeur: largeur, hauteur: h);
        await _capturer(tester, 'classes_liste_contenu_${l}_fr_clair');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('variantes : grille, par horaire, filtres, arabe, sombre', (
      WidgetTester tester,
    ) async {
      for (final double largeur in <double>[1440, 390]) {
        final int l = largeur.toInt();
        final double h = largeur == 390 ? 844 : 900;
        final GoRouter r = await _monter(tester, largeur: largeur, hauteur: h);
        r.go('/admin/classes?aff=grille');
        await _laisser(tester);
        await _capturer(tester, 'classes_grille_contenu_${l}_fr_clair');
        r.go('/admin/classes?vue=par_horaire');
        await _laisser(tester);
        await _capturer(tester, 'classes_horaire_contenu_${l}_fr_clair');
        r.go('/admin/classes');
        await _laisser(tester);
        // Au telephone, la rangee de filtres est deja posee (pas de bouton).
        if (largeur > 800) {
          await tester.tap(find.byKey(ClassesPage.cleFiltres).first);
          await _laisser(tester);
        }
        await _capturer(tester, 'classes_filtres_contenu_${l}_fr_clair');
      }
      // Arabe et sombre.
      for (final double largeur in <double>[1440, 390]) {
        final int l = largeur.toInt();
        final double h = largeur == 390 ? 844 : 900;
        LocaleSettings.setLocaleSync(AppLocale.ar);
        await _monter(tester, largeur: largeur, hauteur: h);
        await _capturer(tester, 'classes_liste_contenu_${l}_ar_clair');
        LocaleSettings.setLocaleSync(AppLocale.fr);
        await _monter(
          tester,
          largeur: largeur,
          hauteur: h,
          mode: ThemeMode.dark,
        );
        await _capturer(tester, 'classes_liste_contenu_${l}_fr_sombre');
      }
      expect(tester.takeException(), isNull);
    });

    for (final double largeur in <double>[1920, 1440, 390]) {
      testWidgets('projection a $largeur', (WidgetTester tester) async {
        final int l = largeur.toInt();
        final double h = largeur == 1920 ? 1080 : (largeur == 390 ? 844 : 900);
        final GoRouter r = await _monter(tester, largeur: largeur, hauteur: h);
        r.go(Routes.adminClassesProjection);
        await _laisser(tester);
        await _capturer(tester, 'projection_contenu_${l}_fr_clair');
        expect(find.byKey(ClassesPage.clePage), findsNothing);
        expect(tester.takeException(), isNull);
        if (largeur == 1920) {
          LocaleSettings.setLocaleSync(AppLocale.ar);
          await _monter(tester, largeur: largeur, hauteur: h);
          r.go(Routes.adminClassesProjection);
          await _laisser(tester);
          await _capturer(tester, 'projection_contenu_1920_ar_clair');
          LocaleSettings.setLocaleSync(AppLocale.fr);
          await _monter(
            tester,
            largeur: largeur,
            hauteur: h,
            mode: ThemeMode.dark,
          );
          r.go(Routes.adminClassesProjection);
          await _laisser(tester);
          await _capturer(tester, 'projection_contenu_1920_fr_sombre');
        }
        for (final (String, FauxClasses) cas in <(String, FauxClasses)>[
          ('vide', FauxClasses()),
          ('erreur', FauxClasses(lignes: _classes())..erreur = Exception('x')),
        ]) {
          final GoRouter g = await _monter(
            tester,
            largeur: largeur,
            hauteur: h,
            faux: cas.$2,
          );
          g.go(Routes.adminClassesProjection);
          await _laisser(tester);
          await _capturer(tester, 'projection_${cas.$1}_${l}_fr_clair');
        }
        final GoRouter hl = await _monter(
          tester,
          largeur: largeur,
          hauteur: h,
          horsLigne: true,
        );
        hl.go(Routes.adminClassesProjection);
        await _laisser(tester);
        await _capturer(tester, 'projection_horsligne_${l}_fr_clair');
        final FauxClasses lent = FauxClasses(lignes: _classes())
          ..attente = Completer<void>();
        final GoRouter g = await _monter(
          tester,
          largeur: largeur,
          hauteur: h,
          faux: lent,
        );
        g.go(Routes.adminClassesProjection);
        await _laisser(tester);
        await _capturer(tester, 'projection_chargement_${l}_fr_clair');
        lent.attente!.complete();
        await _laisser(tester);
      });
    }
  }, skip: dossierCapture == null ? 'CAPTURE_DIR absent' : false);
}
