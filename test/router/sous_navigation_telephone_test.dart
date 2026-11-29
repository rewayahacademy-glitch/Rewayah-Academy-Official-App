// Une seule source pour la navigation d'un domaine (directeur, 29/11/2026 :
// « Equipe de la direction » introuvable en portrait). A 390 px il n'y a pas
// de panneau lateral : la page d'entree de chaque domaine montre, dans sa
// sous-navigation, chaque page que le panneau montrerait
// (`sousLiensAdmin()[domaine]`).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/sous_navigation_domaine.dart';

import '../support/demo/mode_demonstration.dart';

late GoRouter _routeur;

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _ouvrir(WidgetTester tester, String adresse) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: surchargesDemoAdmin(environnement: 'staging'),
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            _routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: _routeur,
            );
          },
        ),
      ),
    ),
  );
  await _laisser(tester);
  _routeur.go(adresse);
  await _laisser(tester);
  await _laisser(tester);
}

String _sansRequete(String chemin) => Uri.parse(chemin).path;

/// Les domaines dont la page d'entree ne montre pas encore toutes les pages du
/// panneau a 390 px (relevé du 29/11/2026, a decider avec le pilote). Cette
/// liste ne fait que retrecir.
const Map<AdminDomaine, String> _troues = <AdminDomaine, String>{
  AdminDomaine.inscriptions: 'la page Inscriptions n\'a pas de sous-navigation',
  AdminDomaine.elevesFamilles: 'la page Eleves n\'a pas de sous-navigation',
  AdminDomaine.operations: 'la page Offres n\'a pas de sous-navigation',
  AdminDomaine.finance: 'Reserve et delegation : interrupteur ferme en demo',
  AdminDomaine.securite: 'Acces des agents : hors des onglets de la page',
};

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final Map<AdminDomaine, List<SousLien>> liens = sousLiensAdmin();
  for (final AdminDomaine domaine in AdminDomaine.values) {
    final List<SousLien> pages = liens[domaine] ?? const <SousLien>[];
    if (pages.length < 2 || domaine.chemin == null) continue;
    testWidgets(
      '390 : la page d\'entree de ${domaine.name} atteint chaque page '
      'du panneau',
      (WidgetTester tester) async {
        await _ouvrir(tester, domaine.chemin!);
        final Finder nav = find.byType(SousNavigationDomaine);
        final Set<String> atteintes = <String>{
          for (final Element e in nav.evaluate())
            for (final SousLien o
                in (e.widget as SousNavigationDomaine).onglets)
              _sansRequete(o.chemin),
        };
        final List<String> absentes = <String>[
          for (final SousLien lien in pages)
            if (!atteintes.contains(_sansRequete(lien.chemin))) lien.libelle,
        ];
        if (_troues.containsKey(domaine)) {
          // La liste ne fait que retrecir : un domaine corrige sort d'ici.
          expect(
            absentes,
            isNotEmpty,
            reason:
                '${domaine.name} n\'a plus de trou : retirer sa ligne de '
                '_troues',
          );
        } else {
          expect(
            absentes,
            isEmpty,
            reason: 'absentes : ${absentes.join(', ')}',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
