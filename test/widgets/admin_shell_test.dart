import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/brand_logo.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart';
import '../support/logo.dart';

Widget _shell({required void Function(String chemin) onAller}) => AdminShell(
  domaines: domainesAdmin(voitDirection: true),
  domaineActif: AdminDomaine.accueil,
  onAller: onAller,
  onCompte: () {},
  child: const PageShell(child: SizedBox(key: Key('contenu'))),
);

void main() {
  test('la regle absolue est un assert vivant, pas une relecture', () {
    expect(
      () => AdminShell(
        domaines: List<AdminDomaine>.generate(
          AdminShell.maxDomaines + 1,
          (int _) => AdminDomaine.accueil,
        ),
        domaineActif: null,
        onAller: (String _) {},
        onCompte: () {},
        child: const SizedBox(),
      ),
      throwsAssertionError,
    );
  });

  testWidgets('le rail et la barre laterale sont visibles sans geste', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final ({double largeur, Key chrome}) cas
        in <({double largeur, Key chrome})>[
          (largeur: 768, chrome: AdminShell.railKey),
          (largeur: 1200, chrome: AdminShell.barreLateraleKey),
        ]) {
      tester.view.physicalSize = Size(cas.largeur, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(hote(_shell(onAller: (_) {})));
      await tester.pump();

      expect(find.byKey(const Key('contenu')), findsOneWidget);
      expect(find.byKey(cas.chrome), findsOneWidget, reason: '${cas.largeur}');
      // Les huit domaines sont tous nommes, actifs ou non : en toutes lettres
      // dans la barre laterale ; dans le rail (80), icone seule et nom en
      // infobulle.
      for (final AdminDomaine domaine in domainesAdmin(voitDirection: true)) {
        expect(
          cas.chrome == AdminShell.railKey
              ? find.byTooltip(domaine.libelle)
              : find.text(domaine.libelle),
          findsOneWidget,
          reason: domaine.name,
        );
      }
      expect(tester.takeException(), isNull, reason: '${cas.largeur}');
    }
  });

  // La barre d'etat d'une tablette : la page s'en ecarte, sauf si la coquille a
  // deja pose quelque chose au-dessus d'elle.
  for (final (String auDessus, double largeur, bool bandeau, double reste)
      in const <(String, double, bool, double)>[
        ('rien', 1200, false, 24),
        ('le bandeau', 1200, true, 0),
        ('les icones sur leur rangee', 600, false, 0),
        ('le bandeau et les icones', 600, true, 0),
        ('la barre du telephone', 599, false, 0),
      ]) {
    testWidgets('marge du haut, au-dessus de la page : $auDessus', (
      WidgetTester tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view
        ..physicalSize = Size(largeur, 900)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(top: 24);
      double? marge;
      await tester.pumpWidget(
        hote(
          AdminShell(
            domaines: domainesAdmin(voitDirection: true),
            domaineActif: AdminDomaine.accueil,
            onAller: (_) {},
            onCompte: () {},
            bandeau: bandeau ? const Text('Alerte') : null,
            child: Builder(
              builder: (BuildContext page) {
                marge = MediaQuery.paddingOf(page).top;
                return const PageShell(child: SizedBox());
              },
            ),
          ),
        ),
      );
      expect(marge, reste);
    });
  }

  testWidgets('sur telephone, le tiroir s ouvre au bouton menu', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(599, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(hote(_shell(onAller: (_) {})));
    await tester.pump();

    // Jamais de barre basse pour l'admin : la mission l'interdit
    // explicitement, huit domaines n'y tiendraient pas.
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(AdminShell.tiroirKey), findsNothing);

    await tester.tap(find.byIcon(AppIcons.menu.repos));
    await tester.pumpAndSettle();

    expect(find.byKey(AdminShell.tiroirKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un domaine sans fonction livree ne navigue nulle part', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;

    String? chemin;
    await tester.pumpWidget(
      hote(_shell(onAller: (String valeur) => chemin = valeur)),
    );
    await tester.pump();

    // Direction n'a aucune fonction livree : construire un ecran vide pour
    // l'occasion est exactement ce que l'audit interdit. Pedagogie a quitte cet
    // exemple le 19 septembre 2026, Finance le 3 octobre 2026.
    await tester.tap(find.text(AdminDomaine.direction.libelle));
    await tester.pump();

    expect(chemin, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('des 600, pas de barre superieure : actions dans l en-tete', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(hote(_shell(onAller: (_) {})));
    await tester.pump();

    // Aucun champ visible : la recherche est un bouton qui ouvre la feuille.
    expect(find.byType(TextField), findsNothing);
    expect(find.bySemanticsLabel(t.nav.admin.recherche), findsOneWidget);
    expect(find.byKey(NavShell.piedCompteKey), findsOneWidget);
    expect(find.bySemanticsLabel(t.commun.theme.sombre), findsOneWidget);
    // Pas de cloche tant qu'aucun service de notifications n'existe (Q5).
    expect(find.byIcon(AppIcons.notifications.repos), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Sous 600, la barre porte une loupe, plus un champ en ligne ; la loupe ouvre
  // le meme champ en feuille.
  testWidgets('sous 600, la barre mobile porte une loupe qui ouvre le champ', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(599, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(hote(_shell(onAller: (_) {})));
    await tester.pump();

    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.bySemanticsLabel(t.nav.admin.recherche));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(AppIcons.notifications.repos), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'une recherche menant a un domaine actif appelle onAller avec sa route',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;

      String? chemin;
      await tester.pumpWidget(
        hote(_shell(onAller: (String valeur) => chemin = valeur)),
      );
      await tester.pump();

      await tester.tap(find.bySemanticsLabel(t.nav.admin.recherche));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        AdminDomaine.securite.libelle,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(chemin, AdminDomaine.securite.chemin);
      expect(find.byType(TextField), findsNothing);
    },
  );

  testWidgets('la barre 288 porte Rewayah et le pied, pas le rail', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    tester.view.physicalSize = const Size(1200, 900);
    int comptes = 0;
    await tester.pumpWidget(
      hote(
        AdminShell(
          domaines: domainesAdmin(voitDirection: false),
          domaineActif: AdminDomaine.accueil,
          onAller: (_) {},
          onCompte: () => comptes++,
          child: const PageShell(child: SizedBox()),
        ),
      ),
    );
    await tester.pump();
    // Le logo horizontal tient la tete de la barre laterale.
    expect(logoRendu(VarianteLogo.horizontal), findsOneWidget);
    final Finder pied = find.byKey(NavShell.piedCompteKey);
    expect(
      find.descendant(of: pied, matching: find.text(t.nav.compte)),
      findsOneWidget,
    );
    await tester.tap(pied);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.nav.compte).last);
    await tester.pumpAndSettle();
    expect(comptes, 1);

    // L'etat actif porte aussi la graisse, pas seulement la couleur.
    final Text actif = tester.widget<Text>(
      find.text(AdminDomaine.accueil.libelle),
    );
    final DefaultTextStyle style = tester.widget<DefaultTextStyle>(
      find
          .ancestor(
            of: find.byWidget(actif),
            matching: find.byType(DefaultTextStyle),
          )
          .first,
    );
    expect(style.style.fontWeight, FontWeight.w600);

    tester.view.physicalSize = const Size(768, 900);
    await tester.pump();
    expect(find.byKey(AdminShell.railKey), findsOneWidget);
    // Rail : le symbole seul, jamais le logo horizontal.
    expect(logoRendu(VarianteLogo.horizontal), findsNothing);
    expect(logoRendu(VarianteLogo.symbole), findsOneWidget);
    expect(find.text(t.admin.comptes.roleAdmin), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le retour de la coquille s affiche dans l en-tete', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;

    int retours = 0;
    await tester.pumpWidget(
      hote(
        AdminShell(
          domaines: domainesAdmin(voitDirection: false),
          domaineActif: AdminDomaine.equipe,
          onAller: (_) {},
          onCompte: () {},
          onRetour: () => retours++,
          child: const PageShell(titre: 'Titre', child: SizedBox()),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(DisqueRetour));
    await tester.pump();
    expect(retours, 1);
  });
}
