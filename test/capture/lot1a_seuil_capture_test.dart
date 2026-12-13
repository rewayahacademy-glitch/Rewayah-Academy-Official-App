// LOT1-A : captures du seuil unique (`groupe.minimum_lancement`, 4 au
// 13/12/2026) sur la page d'une demande de creneau, a 390, 1280 et 1440,
// clair en francais : (1) le creneau sous le minimum (2 demandes sur 4, pas
// de « Creer la classe ») ; (2) le creneau au minimum (4 sur 4) et la feuille
// « Creer la classe » ; (3) le refus `sous_minimum` du serveur tel qu'il
// s'affiche dans la feuille (une demande fermee entre-temps : 3 sur 4).
// Rangees dans `docs/current/captures/E2E/LOT1A-SEUIL/`. Sautees sans
// CAPTURE_DIR. Noms fictifs.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_creneau_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/routes_demandes_creneaux.dart';

import '../support/faux_demandes_creneaux.dart';
import 'outil_capture.dart';

/// Le serveur refuse : une demande a ete fermee entre-temps.
class _PortRefusSousMinimum extends FauxDemandesCreneaux {
  @override
  Future<ReponseGeste> creerClasse(
    List<String> demandes, {
    required String? enseignant,
    required String motif,
    required String cle,
  }) async => throw const GesteRefuse('sous_minimum', <String, Object?>{
    'minimum': 4,
    'nb': 3,
  });
}

/// La demande `id` dont le creneau compte [nb] demandes face au minimum 4.
Map<String, Object?> _demande(String id, int nb) {
  final Map<String, Object?> j = demandeEntiereJson(
    id,
    etat: 'prise_en_charge',
    creerPossible: nb >= 4,
    gestes: <Object?>[
      'contre_proposer',
      'fermer_demande',
      if (nb >= 4) 'creer_classe_depuis_demandes',
    ],
  );
  final Map<String, Object?> g = Map<String, Object?>.of(
    j['creneau_groupe']! as Map<String, Object?>,
  );
  const List<String> prenoms = <String>['Yusuf', 'Zakaria', 'Ilyas', 'Sami'];
  g
    ..['nb_demandes'] = nb
    ..['familles'] = nb
    ..['seuil'] = 4
    ..['seuil_atteint'] = nb >= 4
    ..['creer_possible'] = nb >= 4
    ..['demandes'] = <Object?>[
      for (int i = 0; i < nb; i++)
        <String, Object?>{
          'id': i == 0 ? id : 'x$i',
          'cree_le': '2026-12-0${i + 1}T08:00:00.000000Z',
          'etat': 'a_traiter',
          'eleve': <String, Object?>{'id': 'e$i', 'prenom': prenoms[i]},
        },
    ];
  return <String, Object?>{...j, 'creneau_groupe': g};
}

Widget _hote({
  required String id,
  List<Override> surcharges = const <Override>[],
}) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          themeMode: ThemeMode.light,
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: GoRouter(
            initialLocation: RoutesDemandesCreneaux.demandePour(id),
            routes: <RouteBase>[
              GoRoute(
                path: RoutesDemandesCreneaux.liste,
                builder: (BuildContext _, GoRouterState _) =>
                    const SizedBox.shrink(),
              ),
              GoRoute(
                path: RoutesDemandesCreneaux.demande,
                builder: (BuildContext _, GoRouterState etat) =>
                    DemandeCreneauPage(
                      demandeId: etat.pathParameters['demandeId']!,
                    ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('Capture : LOT1A-SEUIL', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (String, Size) cas in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
      ('1440', const Size(1440, 900)),
    ]) {
      Future<void> monter(
        WidgetTester tester,
        String id,
        Size taille, {
        FauxDemandesCreneaux? port,
      }) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          _hote(
            id: id,
            surcharges: surchargesDemandesCreneaux(
              port ?? FauxDemandesCreneaux(),
              entiere: FauxDemandeEntiere(
                demandes: <String, Map<String, Object?>>{
                  'sous': _demande('sous', 2),
                  'pret': _demande('pret', 4),
                },
              ),
            ),
          ),
        );
        await stabiliser(tester);
      }

      Future<void> voirGroupe(WidgetTester tester) async {
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('cy-detail-groupe')),
        );
        await stabiliser(tester);
      }

      Future<void> ouvrirCreer(WidgetTester tester) async {
        final Finder creer = find.byKey(
          const ValueKey<String>('cy-detail-principal-creer'),
        );
        await tester.ensureVisible(creer);
        await tester.tap(creer);
        await stabiliser(tester);
      }

      testWidgets('sous le minimum ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'sous', cas.$2);
        await voirGroupe(tester);
        debugPrint('PNG ${await capturer(tester, 'sous_minimum_${cas.$1}')}');
      });

      testWidgets('au minimum ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'pret', cas.$2);
        await voirGroupe(tester);
        debugPrint('PNG ${await capturer(tester, 'au_minimum_${cas.$1}')}');
      });

      testWidgets('feuille creer ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'pret', cas.$2);
        await ouvrirCreer(tester);
        debugPrint('PNG ${await capturer(tester, 'feuille_creer_${cas.$1}')}');
      });

      testWidgets('refus sous_minimum ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'pret', cas.$2, port: _PortRefusSousMinimum());
        await ouvrirCreer(tester);
        final Finder envoyer = find.byKey(
          const ValueKey<String>('cy-envoyer-creer-c1'),
        );
        await tester.ensureVisible(envoyer);
        await tester.tap(envoyer);
        await stabiliser(tester);
        expect(
          find.byKey(const ValueKey<String>('cy-echec-creer-c1')),
          findsOneWidget,
        );
        debugPrint('PNG ${await capturer(tester, 'refus_${cas.$1}')}');
      });
    }
  });
}
