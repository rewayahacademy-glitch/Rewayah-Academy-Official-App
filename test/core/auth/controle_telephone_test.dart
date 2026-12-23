// MAGASINS-1223 : le controle de connexion dans l'application du telephone.
//
// La vraie vue web ne tourne que sur un telephone. Ce que ces
// essais prouvent sans elle, avec une vue de memoire :
//
// - l'ecran de connexion ouvre la bonne page, avec la cle et la langue ;
// - le jeton de la page part avec la demande de lien, une seule fois ;
// - chaque cause d'echec a sa phrase, sans « rechargez la page » ;
// - la case prend sa place quand elle demande un geste, puis la rend ;
// - un message inconnu ou abime ne fait rien ;
// - la page servie et l'application emploient les memes mots.
//
// Ce qu'ils ne prouvent PAS : que Cloudflare rend un jeton dans la vue web d'un
// vrai telephone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/auth/anti_robot.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/auth/vue_controle.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/controle_anti_robot.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';

import '../../support/harnais.dart';

/// Une vue sans navigateur : elle retient la page et rend les messages.
class _VueMemoire implements VueControle {
  Uri? page;
  late ValueChanged<String> dire;
  late VoidCallback pageAbsente;
  final List<bool> tours = <bool>[];

  @override
  Widget ouvrir({
    required Uri page,
    required ValueChanged<String> surMessage,
    required VoidCallback surPageAbsente,
    required ValueChanged<RelancerControle> surPret,
  }) {
    this.page = page;
    dire = surMessage;
    pageAbsente = surPageAbsente;
    surPret(({required bool aNeuf}) => tours.add(aNeuf));
    return const SizedBox.expand(key: ValueKey<String>('vue'));
  }

  void message(String quoi, [String valeur = '']) =>
      dire(jsonEncode(<String, String>{'quoi': quoi, 'valeur': valeur}));
}

class _Cle implements PortCleTurnstile {
  const _Cle();

  @override
  Future<String?> lire() async => '0xCleDuSite';
}

Future<(_VueMemoire, ControleurAntiRobot)> _poser(WidgetTester tester) async {
  final _VueMemoire vue = _VueMemoire();
  final ControleurAntiRobot controleur = ControleurAntiRobot();
  addTearDown(controleur.dispose);
  await tester.pumpWidget(
    hote(
      Column(
        children: <Widget>[
          ControleAntiRobot(cle: '0xCleDuSite', controleur: controleur),
        ],
      ),
      surcharges: <Override>[vueControleProvider.overrideWithValue(vue)],
    ),
  );
  await tester.pumpAndSettle();
  return (vue, controleur);
}

void main() {
  setUp(() => VersionMagasin.poserPourEssai(active: true));
  tearDown(VersionMagasin.poserPourEssai);

  testWidgets('la page du controle s ouvre avec la cle et la langue', (
    WidgetTester tester,
  ) async {
    final (_VueMemoire vue, _) = await _poser(tester);
    expect(
      vue.page.toString(),
      'https://app.rewayahacademy.com/controle-connexion.html'
      '?cle=0xCleDuSite&langue=${LocaleSettings.currentLocale.languageCode}',
    );
    expect(adresseDuControle(vue.page!), isTrue);
  });

  testWidgets('un envoi attend le jeton, puis en demande un autre', (
    WidgetTester tester,
  ) async {
    final (_VueMemoire vue, ControleurAntiRobot controleur) = await _poser(
      tester,
    );
    final Future<String?> attente = controleur.jetonPourEnvoi();
    vue.message('jeton', 'jeton-1');
    expect(await attente, 'jeton-1');
    controleur.apresEnvoi();
    expect(vue.tours, <bool>[false]);
    expect(controleur.jeton, isNull);
    vue.message('jeton', 'jeton-2');
    expect(await controleur.jetonPourEnvoi(), 'jeton-2');
  });

  testWidgets('la demande de lien part de la connexion avec le jeton', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final _VueMemoire vue = _VueMemoire();
    final FauxServiceAuth auth = FauxServiceAuth();
    await tester.pumpWidget(
      hote(
        const ConnexionPage(),
        surcharges: <Override>[
          serviceAuthProvider.overrideWithValue(auth),
          demoAuthActiveProvider.overrideWithValue(false),
          portCleTurnstileProvider.overrideWithValue(const _Cle()),
          vueControleProvider.overrideWithValue(vue),
        ],
      ),
    );
    await tester.pumpAndSettle();
    vue.message('jeton', 'jeton-1');
    await tester.enterText(
      find.byKey(const ValueKey<String>('connexion-courriel')),
      'fatou@example.test',
    );
    await tester.pump();
    final Finder bouton = find.widgetWithText(
      ActionPrincipale,
      t.connexion.envoyerLien,
    );
    await tester.ensureVisible(bouton);
    await tester.pumpAndSettle();
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(auth.liensEnvoyes, <String>['fatou@example.test']);
    expect(auth.jetonsControle, <String>['jeton-1']);
  });

  testWidgets('un echec se dit, sans page a recharger, et se relance a neuf', (
    WidgetTester tester,
  ) async {
    final (_VueMemoire vue, ControleurAntiRobot controleur) = await _poser(
      tester,
    );
    vue.message('erreur', '300030');
    await tester.pumpAndSettle();
    expect(find.text(t.magasin.controle.echec), findsOneWidget);
    expect(find.byKey(ControleAntiRobot.cleRecharger), findsNothing);
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(vue.tours, <bool>[true]);
    expect(controleur.etat, EtatAntiRobot.chargement);
  });

  testWidgets('l heure fausse, le script absent et la page absente se disent', (
    WidgetTester tester,
  ) async {
    final (_VueMemoire vue, ControleurAntiRobot controleur) = await _poser(
      tester,
    );
    vue.message('erreur', '200100');
    await tester.pumpAndSettle();
    expect(find.text(t.connexion.controle.erreurHorloge), findsOneWidget);
    vue.message('horsLigne');
    await tester.pumpAndSettle();
    expect(find.text(t.connexion.controle.horsLigne), findsOneWidget);
    controleur.relancer();
    await tester.pumpAndSettle();
    expect(find.text(t.connexion.controle.horsLigne), findsNothing);
    vue.pageAbsente();
    await tester.pumpAndSettle();
    expect(find.text(t.connexion.controle.horsLigne), findsOneWidget);
  });

  testWidgets('la case prend sa place, puis la rend', (
    WidgetTester tester,
  ) async {
    final (_VueMemoire vue, _) = await _poser(tester);
    double hauteur() =>
        tester.getSize(find.byKey(const ValueKey<String>('vue'))).height;
    expect(hauteur(), 1);
    vue.message('visible');
    await tester.pumpAndSettle();
    expect(hauteur(), ControleAntiRobot.tailleCase.height);
    vue.message('cachee');
    await tester.pumpAndSettle();
    expect(hauteur(), 1);
  });

  testWidgets('un jeton expire ne part jamais', (WidgetTester tester) async {
    final (_VueMemoire vue, ControleurAntiRobot controleur) = await _poser(
      tester,
    );
    vue
      ..message('jeton', 'jeton-1')
      ..message('expire');
    expect(controleur.jeton, isNull);
    expect(controleur.etat, EtatAntiRobot.chargement);
  });

  test('un message abime ou inconnu ne fait rien', () {
    for (final String brut in <String>[
      '',
      'jeton',
      '[]',
      '"jeton"',
      '{"quoi":"autre"}',
      '{"quoi":7}',
      '{"quoi":"jeton"}',
      '{"quoi":"jeton","valeur":""}',
      '{"quoi":"jeton","valeur":12}',
    ]) {
      expect(MessageControle.lire(brut), isNull, reason: brut);
    }
  });

  test('la vue ne reste que sur la page du controle', () {
    for (final String ailleurs in <String>[
      'http://app.rewayahacademy.com/controle-connexion.html',
      'https://app.rewayahacademy.com/',
      'https://app.rewayahacademy.com.exemple.test/controle-connexion.html',
      'https://exemple.test/controle-connexion.html',
      'about:blank',
    ]) {
      expect(adresseDuControle(Uri.parse(ailleurs)), isFalse, reason: ailleurs);
    }
  });

  test('la page servie et l application parlent des memes mots', () {
    final String page = File('web/controle-connexion.html').readAsStringSync();
    final Set<String> dits = <String>{
      for (final RegExpMatch m in RegExp(r"dire\('(\w+)'").allMatches(page))
        m[1]!,
    };
    expect(dits, QuoiControle.values.map((QuoiControle q) => q.name).toSet());
    expect(page, contains('function relancer(aNeuf)'));
    expect(page, contains('window.Rewayah'));
    // La cle vient de l'application ; aucune n'est ecrite dans la page.
    expect(page, contains("sitekey: reglages.get('cle')"));
    expect(page, isNot(contains('0x')));
  });
}
