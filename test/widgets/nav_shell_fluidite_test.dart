// BARRE-FLUIDE-ONGLETS (directeur, 12/12/2026 : « le switch entre les liens
// plante un peu, surtout juste apres le chargement ») : MESURE des
// reconstructions pendant un changement d'onglet, par trames de 16 ms, juste
// apres le premier affichage. Compte les elements reconstruits par type
// (`debugOnRebuildDirtyWidget`) : la page d'arrivee, la coquille et la barre.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/widgets/indicateur_liquide.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

import '../support/harnais.dart';

class _Mesure {
  final Map<String, int> total = <String, int>{};
  final List<Map<String, int>> parTrame = <Map<String, int>>[];
  Map<String, int> courant = <String, int>{};
  bool actif = false;

  void note(Element e, bool _) {
    if (!actif) return;
    final String n = e.widget.runtimeType.toString();
    total[n] = (total[n] ?? 0) + 1;
    courant[n] = (courant[n] ?? 0) + 1;
  }

  void trame() {
    parTrame.add(courant);
    courant = <String, int>{};
  }

  int maxParTrame(String type) => parTrame.fold<int>(
    0,
    (int m, Map<String, int> t) => (t[type] ?? 0) > m ? t[type]! : m,
  );
}

class _Index extends ValueNotifier<int> {
  _Index(super.value);
  void bruit() => notifyListeners();
}

class _Page extends StatelessWidget {
  const _Page(this.nom, this.compteur);
  final String nom;
  final Map<String, int> compteur;

  @override
  Widget build(BuildContext context) {
    compteur[nom] = (compteur[nom] ?? 0) + 1;
    return Center(child: Text(nom));
  }
}

Future<_Mesure> _mesurer(
  WidgetTester tester, {
  required AppRole role,
  required int de,
  required int vers,
  int rebuildsParents = 0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final List<Destination> d = destinationsPour(
    role: role,
    mode: InterfaceMode.standard,
  );
  final _Index index = _Index(de);
  final Map<String, int> pages = <String, int>{};
  final Widget pageA = _Page('page-a', pages);
  await tester.pumpWidget(
    hote(
      ValueListenableBuilder<int>(
        valueListenable: index,
        // Comme la coquille du routeur : `child` est la MEME instance.
        child: pageA,
        builder: (BuildContext _, int i, Widget? page) => NavShell(
          // Comme `_CoquilleNavigation` : une liste NEUVE a chaque
          // construction, meme quand rien n'a change.
          destinations: destinationsPour(
            role: role,
            mode: InterfaceMode.standard,
          ),
          indexActif: i,
          onAller: (_) {},
          child: page!,
        ),
      ),
      surcharges: <Override>[sansPersonneConnectee()],
    ),
  );
  // « Juste apres le chargement » : on ne laisse pas les animations d'entree
  // se terminer.
  await tester.pump(const Duration(milliseconds: 16));
  final _Mesure m = _Mesure();
  final void Function(Element, bool)? ancien = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = m.note;
  addTearDown(() => debugOnRebuildDirtyWidget = ancien);
  pages.clear();
  m.actif = true;
  index.value = vers;
  for (int i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    // Un provider (accents, halo, notifications, session) change : le
    // routeur reconstruit la coquille avec les memes valeurs.
    if (i > 2 && i < 3 + rebuildsParents) {
      index.bruit();
    }
    m.trame();
  }
  m.actif = false;
  debugPrint(
    '[MESURE $role $de->$vers] pages=$pages total=${m.total} '
    'maxNavShell/trame=${m.maxParTrame('NavShell')} '
    'maxOnglet/trame=${m.maxParTrame('_OngletBarre')}',
  );
  m.total['__pages'] = pages['page-a'] ?? 0;
  return m;
}

void main() {
  for (final AppRole role in <AppRole>[AppRole.guardian, AppRole.teacher]) {
    testWidgets('BAR-01 $role : changer d onglet', (WidgetTester tester) async {
      final _Mesure m = await _mesurer(tester, role: role, de: 0, vers: 1);
      expect(m.total['__pages'], lessThanOrEqualTo(1), reason: 'page');
      expect(m.maxParTrame('NavShell'), lessThanOrEqualTo(1));
      expect(m.total['NavShell'] ?? 0, lessThanOrEqualTo(1));
    });
  }

  for (final AppRole role in <AppRole>[AppRole.guardian, AppRole.teacher]) {
    testWidgets('BAR-02 $role : un changement de provider pendant la goutte', (
      WidgetTester tester,
    ) async {
      final _Mesure m = await _mesurer(
        tester,
        role: role,
        de: 0,
        vers: 1,
        rebuildsParents: 10,
      );
      expect(m.total['__pages'], 0, reason: 'la page ne bouge pas');
      // Valeurs identiques : la barre n'est pas reconstruite en entier.
      expect(m.total['_OngletBarre'] ?? 0, lessThanOrEqualTo(6));
      expect(m.total['_BarreFlottante'] ?? 0, lessThanOrEqualTo(1));
    });
  }

  testWidgets('BAR-03 l indicateur a son RepaintBoundary', (
    WidgetTester tester,
  ) async {
    await _mesurer(tester, role: AppRole.teacher, de: 0, vers: 1);
    final Finder ind = find.byType(IndicateurLiquide);
    expect(ind, findsOneWidget);
    expect(
      find.descendant(of: ind, matching: find.byType(RepaintBoundary)),
      findsWidgets,
    );
  });
}
