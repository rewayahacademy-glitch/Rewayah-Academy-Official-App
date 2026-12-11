// L5, L7 et L8 (maquettes famille, 11/12/2026) : captures R3 de la classe d'un
// enfant, de l'historique et du compte. Sautees sans CAPTURE_DIR.
//
// Donnees fictives : le foyer de demonstration de la Finance (trois enfants,
// un a regulariser), une dette de la famille, la classe fictive A avec sa
// progression, les seances du foyer A. Regenerer :
// `CAPTURE_DIR=<dossier> flutter test test/features/maquettes_l5_l7_l8/capture_l5_l7_l8_test.dart`.
//
// Ce fichier ne depend que de ports qui existent avant et apres le lot : il
// sert aux captures « avant » (sur `main`) comme « apres ».

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_dette_famille.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/dette_famille.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Seance;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart' hide stabiliser;
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';
import '../classe_tuteur/support_classe.dart';
import '../compte/support_compte.dart';
import '../historique/support_historique.dart' hide classeA;

const JeuFoyerFinance _jeu = JeuFoyerFinance.unARegulariser;

class _Dette implements PortDetteFamille {
  const _Dette();
  @override
  Future<DetteFamille> lire() async =>
      DetteFamille.depuisJson(const <String, Object?>{
        'ouverte': true,
        'total_mineur': 1500,
        'lignes': <Object?>[
          <String, Object?>{
            'id': 'd1',
            'montant_mineur': 1500,
            'devise': 'USD',
            'motif': 'frais_contestation_perdue',
            'cree_le': '2026-09-24T10:00:00Z',
          },
        ],
      });
}

class _Progression implements PortMaProgression {
  const _Progression();
  @override
  Future<MaProgression?> pourEleve(String eleveId) async =>
      MaProgression.depuisJson(<String, Object?>{
        'eleve_voit_dates': true,
        'etape': <String, Object?>{
          'code': 'BASES-2',
          'nom': 'Lire avec les voyelles',
          'ordre': 2,
          'niveau': 'Les bases',
          'objectifs': <Object?>['Lire des syllabes simples'],
          'duree_prevue_semaines': 11,
          'date_limite_semaines': 14,
          'entree_le': '2026-10-01',
          'date_limite': '2027-01-07',
          'horizon': '2027-05-06',
          'rythme': 'dans_les_temps',
        },
        'etapes_du_cycle': <Object?>[],
        'sourates': <String, Object?>{
          'sourates_validees': 3,
          'sourates_total': 17,
        },
        'reglage': null,
      });
}

Widget _app(GoRouter Function(WidgetRef) routeur, ThemeMode theme) => Consumer(
  builder: (BuildContext context, WidgetRef ref, Widget? _) =>
      MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
        darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
        themeMode: theme,
        locale: TranslationProvider.of(context).flutterLocale,
        supportedLocales: AppLocaleUtils.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: routeur(ref),
      ),
);

Future<void> _monterClasse(
  WidgetTester tester, {
  required ThemeMode theme,
  bool horsLigne = false,
}) async {
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        ...surchargesClasse(
          portClasses: classesAvecParcours(),
          observation: true,
          horsLigne: horsLigne,
        ),
        portMaProgressionProvider.overrideWithValue(const _Progression()),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: _app(
            (WidgetRef ref) => routeur = ref.read(routeurProvider),
            theme,
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.classePour(classeA, eleveId: eleveA1));
  await stabiliser(tester);
}

Future<void> _monterCompte(
  WidgetTester tester, {
  required ThemeMode theme,
  bool finances = true,
  bool erreur = false,
  bool horsLigne = false,
}) async {
  late GoRouter routeur;
  final List<FinancesProfil> profils = DonneesFinanceDemo.profils(_jeu);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: FauxServiceAppairage()
            ..elevesRendus = <EleveDuFoyer>[
              for (final FinancesProfil p in profils)
                EleveDuFoyer(
                  id: p.profilId,
                  prenom: p.prenom,
                  identifiantImmuable: 'STUD-FI-${p.profilId}',
                  mode: InterfaceMode.standard,
                  camera: CameraPolicy.allowed,
                  finAcces: DateTime(2026, 12, 31, 12),
                ),
            ],
        ),
        ...surchargesCompte(),
        if (finances) ...<Override>[
          portPaiementsFoyerProvider.overrideWithValue(
            erreur
                ? _PaiementsEnEchec()
                : const PaiementsFoyerFinanceDemo(_jeu),
          ),
          portPolitiquesCommercialesProvider.overrideWithValue(
            const PolitiquesCommercialesDemo(),
          ),
          portPolitiqueFamilleProvider.overrideWithValue(
            const PolitiqueFamilleDemo(),
          ),
          if (!erreur)
            portDetteFamilleProvider.overrideWithValue(const _Dette()),
        ],
        if (horsLigne)
          horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(true)),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: _app(
            (WidgetRef ref) => routeur = ref.read(routeurProvider),
            theme,
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.tuteurCompte);
  await stabiliser(tester);
}

class _PaiementsEnEchec extends PaiementsFoyerFinanceDemo {
  _PaiementsEnEchec() : super(_jeu);
  @override
  Future<FinancesFoyer> finances() async => throw Exception('lecture refusee');
}

void main() {
  group('captures L5 L7 L8', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    const List<(String, Size)> tailles = <(String, Size)>[
      ('390', Size(390, 844)),
      ('768', Size(768, 1024)),
      ('1280', Size(1280, 800)),
      ('1440', Size(1440, 900)),
    ];
    for (final (String nom, Size taille) in tailles) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String th = theme == ThemeMode.light ? 'clair' : 'sombre';
        testWidgets('L5 classe $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await _monterClasse(tester, theme: theme);
          await capturer(tester, 'L5-classe-$nom-$th');
        });
        testWidgets('L7 historique $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await monterHistorique(
            tester,
            taille: null,
            depart: Routes.tuteurSuivi,
            mode: theme,
            cadre: cadreCapture,
          );
          await capturer(tester, 'L7-historique-$nom-$th');
        });
        testWidgets('L8 compte $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await _monterCompte(tester, theme: theme);
          await capturer(tester, 'L8-compte-$nom-$th');
        });
      }
    }
    // Etats : vide (aucune seance), erreur, hors ligne ; compte sans source
    // (production), en erreur, hors ligne.
    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
    ]) {
      testWidgets('L7 etat vide $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await monterHistorique(
          tester,
          taille: null,
          depart: Routes.tuteurSuivi,
          mode: ThemeMode.dark,
          cadre: cadreCapture,
          seances: <Seance>[],
        );
        await capturer(tester, 'L7-historique-etat-vide-$nom-sombre');
      });
      testWidgets('L7 etat erreur $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await monterHistorique(
          tester,
          taille: null,
          depart: Routes.tuteurSuivi,
          mode: ThemeMode.dark,
          cadre: cadreCapture,
          erreur: Exception('lecture refusee'),
        );
        await capturer(tester, 'L7-historique-etat-erreur-$nom-sombre');
      });
      testWidgets('L7 etat hors ligne $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await monterHistorique(
          tester,
          taille: null,
          depart: Routes.tuteurSuivi,
          mode: ThemeMode.dark,
          cadre: cadreCapture,
          horsLigne: true,
          erreur: Exception('hors ligne'),
        );
        await capturer(tester, 'L7-historique-etat-horsligne-$nom-sombre');
      });
      testWidgets('L8 compte sans source $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await _monterCompte(tester, theme: ThemeMode.dark, finances: false);
        await capturer(tester, 'L8-compte-etat-sans-source-$nom-sombre');
      });
      testWidgets('L8 compte erreur $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await _monterCompte(tester, theme: ThemeMode.dark, erreur: true);
        await capturer(tester, 'L8-compte-etat-erreur-$nom-sombre');
      });
      testWidgets('L8 compte hors ligne $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await _monterCompte(
          tester,
          theme: ThemeMode.dark,
          erreur: true,
          horsLigne: true,
        );
        await capturer(tester, 'L8-compte-etat-horsligne-$nom-sombre');
      });
      testWidgets('L5 classe hors ligne $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await _monterClasse(tester, theme: ThemeMode.dark, horsLigne: true);
        await capturer(tester, 'L5-classe-etat-horsligne-$nom-sombre');
      });
    }
  });
}
