// H20 (directeur, 18/12/2026 : « [un candidat] que je pense Gambien mais le
// systeme lit son pays "Costa-Rica" ») : la chaine du geste, maillon par
// maillon, cote ecran.
//
//   - Le choix de la ville : les villes du pays declare en tete, le pays de
//     chaque ville en toutes lettres ; une ville d'un autre pays n'est pas
//     retenue avant « Oui, c'est ma ville » (rien ne part avant) ; « Choisir
//     une autre ville » rend la liste ; une ville du pays part tout de suite.
//   - La ligne de l'accueil : la phrase, « Corriger ma ville » (qui ouvre la
//     page et relit la ligne au retour), « Oui, c'est ma ville » (qui ecrit la
//     reponse et fait disparaitre la ligne), son attente et son echec ; rien
//     quand il n'y a rien a corriger ; « Choisir ma ville » sans ville.
//   - 320 et 1440 points, texte x1 et x2, francais et arabe.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/choix_ville.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/lieu/ligne_ecart_ville.dart';
import 'package:rewayah_academy/core/lieu/ville_pays.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';

import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

const Ville _liberiaCr = Ville(
  id: 3623076,
  nom: 'Liberia',
  paysCode: 'CR',
  region: 'Guanacaste',
  fuseau: 'America/Costa_Rica',
  milliers: 55,
);
const Ville _monrovia = Ville(
  id: 2274895,
  nom: 'Monrovia',
  paysCode: 'LR',
  region: 'Montserrado',
  fuseau: 'Africa/Monrovia',
  milliers: 940,
);
const Ville _monroviaUs = Ville(
  id: 5374175,
  nom: 'Monrovia',
  paysCode: 'US',
  region: 'California',
  fuseau: 'America/Los_Angeles',
  milliers: 37,
);

class _Lieu extends LieuAbsent {
  final List<String> recherches = <String>[];

  @override
  Future<List<Ville>> proposees(int decalageMinutes) async => <Ville>[
    _liberiaCr,
    _monrovia,
  ];

  @override
  Future<List<Ville>> rechercher(String texte) async {
    recherches.add(texte);
    return <Ville>[_monroviaUs, _liberiaCr, _monrovia];
  }
}

class _VillePays extends VillePaysAbsent {
  _VillePays(this.ecart);

  EcartVillePays? ecart;
  final List<(int, String?)> confirmations = <(int, String?)>[];
  final List<(String, String)> recherches = <(String, String)>[];
  Completer<void>? attente;
  bool echec = false;

  @override
  Future<List<Ville>> rechercherDansLePays(
    String texte,
    String paysCode,
  ) async {
    recherches.add((texte, paysCode));
    return <Ville>[_monrovia];
  }

  @override
  Future<EcartVillePays?> monEcart() async => ecart;

  @override
  Future<ResultatVille> confirmer(int villeId, {String? paysDeclare}) async {
    confirmations.add((villeId, paysDeclare));
    await attente?.future;
    if (echec) throw StateError('hors service');
    ecart = _ecart(aCorriger: false, confirme: true);
    return const ResultatVille(disponibilitesARelire: false);
  }
}

EcartVillePays _ecart({
  bool aCorriger = true,
  bool confirme = false,
  bool parLaVille = true,
}) => EcartVillePays(
  paysDeclare: 'LR',
  paysVille: 'CR',
  parLaVille: parLaVille,
  ecart: true,
  aCorriger: aCorriger,
  villeId: parLaVille ? _liberiaCr.id : null,
  ville: parLaVille ? 'Liberia' : null,
  confirmeLe: confirme ? DateTime.utc(2026, 12, 18, 14) : null,
);

Widget _monter({
  required Widget enfant,
  required double echelle,
  _Lieu? lieu,
  _VillePays? villePays,
}) => hoteRoutant(
  depart: '/',
  echelle: echelle,
  surcharges: <Override>[
    portLieuProvider.overrideWithValue(lieu ?? _Lieu()),
    portVillePaysProvider.overrideWithValue(villePays ?? _VillePays(null)),
    monEcartVillePaysProvider.overrideWith(
      (Ref ref) => ref.watch(portVillePaysProvider).monEcart(),
    ),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
  ],
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      builder: (BuildContext _, GoRouterState _) => Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: enfant,
        ),
      ),
    ),
  ],
);

Future<void> _regler(WidgetTester tester, double largeur) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(largeur, 1600);
  addTearDown(tester.view.reset);
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Future<void> _chercher(WidgetTester tester, String texte) async {
  await tester.enterText(find.byKey(ChoixVille.cleChamp), texte);
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    for (final double largeur in <double>[320, 1440]) {
      for (final double echelle in <double>[1, 2]) {
        final String cas =
            '${langue.languageCode}, $largeur px, texte x$echelle';

        testWidgets('$cas : le pays declare d abord, son pays en toutes '
            'lettres, une ville d un autre pays se confirme', (tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _regler(tester, largeur);
          final _Lieu lieu = _Lieu();
          final _VillePays villePays = _VillePays(null);
          final List<Ville> choisies = <Ville>[];
          int retirees = 0;
          await tester.pumpWidget(
            _monter(
              echelle: echelle,
              lieu: lieu,
              villePays: villePays,
              enfant: ChoixVille(
                paysDeclare: 'LR',
                onChoisie: choisies.add,
                onRetiree: () => retirees++,
              ),
            ),
          );
          await tester.pumpAndSettle();
          // Les propositions : le pays declare en tete.
          final double yMonrovia = tester.getTopLeft(find.text('Monrovia')).dy;
          final double yLiberia = tester.getTopLeft(find.text('Liberia')).dy;
          expect(yMonrovia, lessThan(yLiberia));

          await _chercher(tester, 'li');
          // Les deux lectures sont parties, la ville du pays declare d'abord.
          expect(lieu.recherches, <String>['li']);
          expect(villePays.recherches, <(String, String)>[('li', 'LR')]);
          final List<double> ordre = <double>[
            for (final Element e in find.text('Monrovia').evaluate())
              tester.getTopLeft(find.byElementPredicate((x) => x == e)).dy,
          ]..sort();
          expect(
            ordre.first,
            lessThan(tester.getTopLeft(find.text('Liberia')).dy),
          );
          // Chaque ville ecrit son pays en toutes lettres.
          expect(find.textContaining(_nomPays('CR')), findsOneWidget);
          expect(find.textContaining(_nomPays('LR')), findsOneWidget);
          expect(find.textContaining(_nomPays('US')), findsOneWidget);

          // Une ville d'un autre pays : rien ne part, la phrase et deux gestes.
          await _toucher(tester, find.text('Liberia'));
          expect(choisies, isEmpty);
          expect(retirees, 1);
          expect(find.byKey(ChoixVille.cleConfirmation), findsOneWidget);
          expect(
            find.text(
              t.lieu.ecartConfirmation(
                ville: 'Liberia',
                paysVille: _nomPays('CR'),
                paysDeclare: _nomPays('LR'),
              ),
            ),
            findsOneWidget,
          );
          expect(find.byKey(ChoixVille.cleOui), findsOneWidget);
          expect(find.byKey(ChoixVille.cleAutre), findsOneWidget);
          verifierUnSeulBoutonPlein(tester, maximum: 0);
          expect(tester.takeException(), isNull);

          // « Choisir une autre ville » : la liste revient, rien n'est retenu.
          await _toucher(tester, find.byKey(ChoixVille.cleAutre));
          expect(find.byKey(ChoixVille.cleConfirmation), findsNothing);
          expect(choisies, isEmpty);

          // « Oui, c'est ma ville » : la ville est retenue, une seule fois.
          await _toucher(tester, find.text('Liberia'));
          await _toucher(tester, find.byKey(ChoixVille.cleOui));
          expect(choisies, <Ville>[_liberiaCr]);
          expect(find.byKey(ChoixVille.cleConfirmation), findsNothing);
          expect(tester.takeException(), isNull);
        });

        testWidgets('$cas : une ville du pays declare part tout de suite', (
          tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _regler(tester, largeur);
          final List<Ville> choisies = <Ville>[];
          await tester.pumpWidget(
            _monter(
              echelle: echelle,
              enfant: ChoixVille(paysDeclare: 'LR', onChoisie: choisies.add),
            ),
          );
          await tester.pumpAndSettle();
          await _toucher(tester, find.text('Monrovia'));
          expect(choisies, <Ville>[_monrovia]);
          expect(find.byKey(ChoixVille.cleConfirmation), findsNothing);
        });

        testWidgets('$cas : la ligne de l accueil, « Oui, c est ma ville »', (
          tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _regler(tester, largeur);
          final _VillePays villePays = _VillePays(_ecart())
            ..attente = Completer<void>();
          int corrections = 0;
          await tester.pumpWidget(
            _monter(
              echelle: echelle,
              villePays: villePays,
              enfant: LigneEcartVille(onCorriger: () async => corrections++),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(LigneEcartVille.cle), findsOneWidget);
          expect(
            find.text(
              t.lieu.ecartLigne(
                ville: 'Liberia',
                paysVille: _nomPays('CR'),
                paysDeclare: _nomPays('LR'),
              ),
            ),
            findsOneWidget,
          );
          expect(find.text(t.lieu.ecartCorriger), findsOneWidget);
          verifierUnSeulBoutonPlein(tester, maximum: 0);

          // « Corriger ma ville » ouvre la page de la ville.
          await _toucher(tester, find.byKey(LigneEcartVille.cleCorriger));
          expect(corrections, 1);

          // « Oui, c'est ma ville » : l'attente se voit, puis la ligne s'en va.
          await tester.ensureVisible(find.byKey(LigneEcartVille.cleOui));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(LigneEcartVille.cleOui));
          await tester.pump();
          expect(villePays.confirmations, <(int, String?)>[
            (_liberiaCr.id, 'LR'),
          ]);
          expect(find.byKey(LigneEcartVille.cle), findsOneWidget);
          villePays.attente!.complete();
          await tester.pumpAndSettle();
          expect(find.byKey(LigneEcartVille.cle), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('la ligne : l echec se dit, la ligne reste', (tester) async {
    await _regler(tester, 390);
    final _VillePays villePays = _VillePays(_ecart())..echec = true;
    await tester.pumpWidget(
      _monter(
        echelle: 1,
        villePays: villePays,
        enfant: LigneEcartVille(onCorriger: () async {}),
      ),
    );
    await tester.pumpAndSettle();
    await _toucher(tester, find.byKey(LigneEcartVille.cleOui));
    expect(find.byKey(LigneEcartVille.cleEchec), findsOneWidget);
    expect(find.text(t.lieu.echec), findsOneWidget);
    expect(find.byKey(LigneEcartVille.cle), findsOneWidget);
  });

  testWidgets('la ligne : rien quand l ecart est confirme ou absent', (
    tester,
  ) async {
    await _regler(tester, 390);
    for (final EcartVillePays? e in <EcartVillePays?>[
      null,
      _ecart(aCorriger: false, confirme: true),
    ]) {
      await tester.pumpWidget(
        _monter(
          echelle: 1,
          villePays: _VillePays(e),
          enfant: LigneEcartVille(onCorriger: () async {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(LigneEcartVille.cle), findsNothing);
    }
  });

  testWidgets('la ligne : sans ville, « Choisir ma ville » seul', (
    tester,
  ) async {
    await _regler(tester, 390);
    await tester.pumpWidget(
      _monter(
        echelle: 1,
        villePays: _VillePays(_ecart(parLaVille: false)),
        enfant: LigneEcartVille(onCorriger: () async {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        t.lieu.ecartLigneFuseau(
          paysVille: _nomPays('CR'),
          paysDeclare: _nomPays('LR'),
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(t.lieu.ecartChoisir), findsOneWidget);
    expect(find.byKey(LigneEcartVille.cleOui), findsNothing);
  });
}

String _nomPays(String code) => nomDuPays(code);
