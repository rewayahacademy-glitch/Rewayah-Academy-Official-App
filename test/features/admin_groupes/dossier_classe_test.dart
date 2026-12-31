// CL-E3 : le dossier d'une classe cote direction (`dossier_classe`) et ses
// gestes (`regler_classe`, `fermer_classe`, `fixer_date_seance`,
// `changer_enseignant_classe`).
//
// Ce que le test tient : la lecture du dossier (nul, illisible, contenu) ;
// une classe sans enseignant s'ouvre par un lien direct (dette de
// `groupes_admin()`) ; les seances a reprogrammer et le journal se lisent ;
// « Fixer la date » n'existe qu'avec `seances.gerer`, « Regler » et « Fermer »
// qu'avec `classes.gerer` ; « Regler » n'envoie que ce qui change, avec le
// motif ; un refus du serveur se dit en une phrase (`ge.codes`) ; la date
// sans jour ne part pas ; un seul bouton plein a l'ecran.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_comptes.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/formulaires/motifs_proposes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart'
    show portPlacementProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_groupes/dossier_classe_sections.dart';
import 'package:rewayah_academy/features/admin_groupes/groupes_page.dart'
    show FicheClasseAdminPage;
import 'package:rewayah_academy/features/admin_groupes/reglage_partage.dart'
    show partageClasseProvider;
import 'package:rewayah_academy/features/admin_journal/journal_page.dart'
    show libelleEvenement;

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/garde_interface.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_classes.dart';
import '../../support/gestion_eleves/faux_dossier_classe.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/harnais.dart';
import '../../support/routes_classes_admin.dart';
import '../support_form_l2.dart';

const String _id = 'classe-sans-prof';

final List<EnseignantPropose> _enseignants = <EnseignantPropose>[
  const EnseignantPropose(
    id: 'f1',
    libelle: 'Enseignante Exemple',
    identifiant: 'ENS-EE-201',
    genre: GenreEnseignant.femme,
    classesActives: 1,
    fuseauIana: 'Europe/Paris',
  ),
];

const Map<String, Object?> _yusuf = <String, Object?>{
  'id': 'ens-1',
  'prenom': 'Yusuf',
  'nom': 'Exemple',
};

Future<void> _monter(
  WidgetTester tester,
  FauxDossierClasse dossier, {
  Iterable<CapaciteDirection>? capacites,
  Size taille = const Size(1440, 1600),
  ThemeMode themeMode = ThemeMode.light,
  List<Override> autres = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.adminOperationsGroupePour(_id),
      routes: routesClassesAdmin(),
      themeMode: themeMode,
      surcharges: <Override>[
        // « Changer d'enseignant » : la liste classee et le geste.
        serviceComptesProvider.overrideWithValue(
          FauxComptesFormL2(comptesFormL2),
        ),
        portEnseignantsClasseProvider.overrideWithValue(
          FauxEnseignantsClasse(_enseignants),
        ),
        portPlacementProvider.overrideWithValue(FauxPlacement()),
        portClassesDepuisGroupes(),
        serviceGroupesProvider.overrideWithValue(FauxGroupesFormL2()),
        portDossierClasseProvider.overrideWithValue(dossier),
        horlogeFormulairesProvider.overrideWithValue(() => aujourdhuiFormL2),
        capacitesDirectionProvider.overrideWith(
          (Ref _) =>
              (capacites == null
                      ? FauxCapacites.toutes()
                      : FauxCapacites.liste(capacites))
                  .lire(),
        ),
        ...autres,
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _presser(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Map<String, Object?> _dossier({
  bool gerer = true,
  Map<String, Object?>? enseignant,
}) => dossierJson(
  id: _id,
  libelle: 'Classe Ar-Rahma',
  phase: enseignant == null ? 'sans_enseignant' : 'active',
  enseignant: enseignant,
  gerer: gerer,
  aReprogrammer: <Map<String, Object?>>[
    <String, Object?>{
      'id': 'report-1',
      'seance': 'seance-1',
      'debut': '2026-12-08T15:00:00Z',
      'fin': '2026-12-08T16:00:00Z',
    },
  ],
  journal: <Map<String, Object?>>[
    <String, Object?>{
      'id': 1,
      'geste': 'regler_classe',
      'issue': 'fait',
      'le': '2026-12-01T10:00:00Z',
      'par': 'Amina D.',
      'motif': 'Décision de la direction',
    },
  ],
);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final d = t.admin.groupes.dossier;

  group('lecture du dossier', () {
    test('nul : la classe n\'existe pas ; illisible : une erreur', () {
      expect(DossierClasse.depuisJson(null), isNull);
      expect(() => DossierClasse.depuisJson('x'), throwsFormatException);
      expect(
        () => DossierClasse.depuisJson(<String, Object?>{}),
        throwsFormatException,
      );
    });

    test('contenu : ligne, reports, journal, reglages, droits', () {
      final DossierClasse? lu = DossierClasse.depuisJson(_dossier());
      expect(lu, isNotNull);
      expect(lu!.classe.libelle, 'Classe Ar-Rahma');
      expect(lu.enseignant, isNull);
      expect(lu.aReprogrammer.single.id, 'report-1');
      expect(lu.aReprogrammer.single.duree, const Duration(hours: 1));
      expect(lu.journal.single.geste, 'regler_classe');
      expect(lu.reglages.capacite, 6);
      expect(lu.reglages.langue, 'francais');
      expect(lu.droits.gerer, isTrue);
      expect(lu.fermee, isFalse);
    });

    test('regler n\'envoie que ce qui change', () {
      expect(const ChangementsClasse().vide, isTrue);
      expect(const ChangementsClasse(capacite: 4).versJson(), <String, Object?>{
        'capacite': 4,
      });
    });
  });

  testWidgets('lien direct vers une classe sans enseignant : le dossier '
      's\'ouvre, avec « Affecter », les reports et le journal', (
    WidgetTester tester,
  ) async {
    final FauxDossierClasse faux = FauxDossierClasse(
      <String, Map<String, Object?>>{_id: _dossier()},
    );
    await _monter(tester, faux);
    expect(find.byKey(FicheClasseAdminPage.cleFiche), findsOneWidget);
    expect(find.text('Classe Ar-Rahma'), findsWidgets);
    expect(find.text(t.admin.groupes.affecter.action), findsOneWidget);
    expect(find.text(d.aReprogrammer), findsOneWidget);
    expect(find.byKey(SectionsDossierClasse.cleFixer('report-1')), findsOne);
    expect(find.text(d.aucuneProchaine), findsOneWidget);
    expect(find.textContaining(d.gestes.regler), findsOneWidget);
    expect(find.byKey(FicheClasseAdminPage.cleFermer), findsOneWidget);
    verifierUnSeulBoutonPlein(tester);
  });

  testWidgets('le partage change par la direction est un geste du journal', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      FauxDossierClasse(<String, Map<String, Object?>>{
        _id: <String, Object?>{
          ..._dossier(),
          'journal': <String, Object?>{'gestes': <Object?>[]},
        },
      }),
      autres: <Override>[
        partageClasseProvider.overrideWith(
          (Ref _, String id) async => PartageClasse(
            classeId: id,
            actif: false,
            version: '2',
            eleves: const <PartageEleve>[],
            total: 0,
            modifieLe: DateTime.utc(2026, 12, 26, 10),
            modifiePar: 'Amina D.',
          ),
        ),
      ],
    );
    expect(find.text(d.journalVide), findsNothing);
    expect(find.textContaining(d.gestes.partage), findsOneWidget);
    for (final String code in <String>[
      'partage_classe_modifie',
      'partage_eleve_modifie',
    ]) {
      expect(libelleEvenement(code), isNot(code));
    }
  });

  testWidgets('sans seances.gerer : pas de « Fixer la date » ; sans '
      'classes.gerer : ni « Fermer », ni « Affecter »', (
    WidgetTester tester,
  ) async {
    final FauxDossierClasse faux = FauxDossierClasse(
      <String, Map<String, Object?>>{_id: _dossier(gerer: false)},
    );
    await _monter(
      tester,
      faux,
      capacites: const <CapaciteDirection>[CapaciteDirection.classesVoir],
    );
    expect(find.byKey(FicheClasseAdminPage.cleFiche), findsOneWidget);
    expect(find.text(d.aReprogrammer), findsOneWidget);
    expect(
      find.byKey(SectionsDossierClasse.cleFixer('report-1')),
      findsNothing,
    );
    expect(find.byKey(FicheClasseAdminPage.cleFermer), findsNothing);
    expect(find.byKey(FicheClasseAdminPage.cleAffecter), findsNothing);
  });

  testWidgets('classe inconnue : la phrase le dit', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxDossierClasse(<String, Map<String, Object?>>{}));
    expect(find.text(d.introuvable), findsOneWidget);
  });

  testWidgets('fixer la date : sans jour, rien ne part, la phrase le dit', (
    WidgetTester tester,
  ) async {
    final FauxDossierClasse faux = FauxDossierClasse(
      <String, Map<String, Object?>>{_id: _dossier()},
    );
    await _monter(tester, faux);
    await _presser(
      tester,
      find.byKey(SectionsDossierClasse.cleFixer('report-1')),
    );
    expect(find.text(d.fixer.titre), findsOneWidget);
    // Le motif est facultatif : la feuille le dit.
    expect(find.text(d.motifFacultatif), findsOneWidget);
    await _presser(
      tester,
      find.widgetWithText(ActionPrincipale, d.fixer.envoyer).last,
    );
    expect(find.text(d.fixer.manqueJour), findsOneWidget);
    expect(faux.gestes, isEmpty);
  });

  testWidgets('regler : la capacite seule part, avec le motif ; un refus se '
      'dit en une phrase et la feuille reste ouverte', (
    WidgetTester tester,
  ) async {
    final FauxDossierClasse faux = FauxDossierClasse(
      <String, Map<String, Object?>>{_id: _dossier(enseignant: _yusuf)},
      refus: 'capacite_sous_effectif',
    );
    await _monter(tester, faux);
    // Une classe qui a son enseignant : « Changer d'enseignant ».
    expect(find.text(d.changer.action), findsOneWidget);
    // « Regler la classe » est dans le menu de la classe, le dernier.
    await _presser(tester, find.byType(MenuActions).last);
    await _presser(tester, find.text(d.regler.action).last);
    // Rien de change : la phrase le dit, rien ne part.
    await tester.tap(find.text(MotifsProposes.reglagesClasses().first).last);
    await tester.pumpAndSettle();
    await _presser(
      tester,
      find.widgetWithText(ActionPrincipale, d.regler.envoyer).last,
    );
    expect(find.text(d.regler.rienAChanger), findsOneWidget);
    expect(faux.gestes, isEmpty);
    // La capacite 4.
    await _presser(
      tester,
      find.text(t.admin.groupes.formulaire.seuilValeur(n: 4)),
    );
    await _presser(
      tester,
      find.widgetWithText(ActionPrincipale, d.regler.envoyer).last,
    );
    expect(faux.gestes.single.nom, 'regler_classe');
    expect(faux.gestes.single.valeur, <String, Object?>{'capacite': 4});
    expect(faux.gestes.single.motif, MotifsProposes.reglagesClasses().first);
    expect(find.text(t.ge.codes.capacite_sous_effectif), findsOneWidget);
    expect(find.text(d.regler.titre), findsWidgets);
  });

  testWidgets('fermer : la raison et le motif partent a fermer_classe ; la '
      'fiche revient a la liste, le dossier est relu', (
    WidgetTester tester,
  ) async {
    final FauxDossierClasse faux = FauxDossierClasse(
      <String, Map<String, Object?>>{_id: _dossier(enseignant: _yusuf)},
    );
    await _monter(tester, faux);
    final int lectures = faux.lectures;
    await _presser(tester, find.byKey(FicheClasseAdminPage.cleFermer));
    await _presser(tester, find.text(d.fermer.natureFauteEleves));
    await _presser(tester, find.text(MotifsProposes.clotureClasse()[1]));
    await _presser(
      tester,
      find.widgetWithText(ActionPrincipale, d.fermer.envoyer).last,
    );
    expect(faux.gestes.single.nom, 'fermer_classe');
    expect(faux.gestes.single.valeur, 'faute_eleves');
    expect(faux.gestes.single.motif, MotifsProposes.clotureClasse()[1]);
    expect(faux.lectures, greaterThan(lectures));
    expect(find.byKey(FicheClasseAdminPage.cleFiche), findsNothing);
  });

  // Captures R3 : les VRAIES pages, polices du depot, densite 1. Sautees sans
  // CAPTURE_DIR.
  group('captures R3', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    const List<(String, Size)> tailles = <(String, Size)>[
      ('1440', Size(1440, 900)),
      ('1280', Size(1280, 800)),
      ('768', Size(768, 1024)),
      ('390', Size(390, 844)),
    ];
    const List<(String, ThemeMode)> themes = <(String, ThemeMode)>[
      ('clair', ThemeMode.light),
      ('sombre', ThemeMode.dark),
    ];

    for (final (String nom, Size taille) in tailles) {
      for (final (String theme, ThemeMode mode) in themes) {
        final String suffixe = '${nom}_$theme';
        Future<FauxDossierClasse> monter(WidgetTester tester) async {
          final FauxDossierClasse faux = FauxDossierClasse(
            <String, Map<String, Object?>>{_id: _dossier(enseignant: _yusuf)},
          );
          await _monter(tester, faux, taille: taille, themeMode: mode);
          return faux;
        }

        testWidgets('dossier $suffixe', (WidgetTester tester) async {
          await monter(tester);
          await capturerVue(tester, 'dossier_contenu_$suffixe');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('changer $suffixe', (WidgetTester tester) async {
          await monter(tester);
          await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
          await capturerVue(tester, 'geste_changer_$suffixe');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('regler $suffixe', (WidgetTester tester) async {
          await monter(tester);
          await _presser(tester, find.byType(MenuActions).last);
          await _presser(tester, find.text(d.regler.action).last);
          await capturerVue(tester, 'geste_regler_$suffixe');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('date $suffixe', (WidgetTester tester) async {
          await monter(tester);
          await _presser(
            tester,
            find.byKey(SectionsDossierClasse.cleFixer('report-1')),
          );
          await capturerVue(tester, 'geste_date_$suffixe');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('fermer $suffixe', (WidgetTester tester) async {
          await monter(tester);
          await _presser(tester, find.byKey(FicheClasseAdminPage.cleFermer));
          await _presser(tester, find.text(d.fermer.natureFin));
          await capturerVue(tester, 'geste_fermer_$suffixe');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
