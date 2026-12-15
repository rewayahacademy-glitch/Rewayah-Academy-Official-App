// C6-CHARGEMENT (directeur, 03/12/2026 : « et la page de mise a jour ») :
// « Mettre a jour maintenant » (ligne du Compte, MISE-A-JOUR-SILENCIEUSE du
// 15/12/2026 : plus aucun avis qui propose la mise a jour) pose l'ecran de
// mise a jour avec Praxis, qui recharge ensuite la page, une seule fois ;
// rien ne se lance pendant une seance (/salle) ni pendant un appel hors de la
// salle. Sans `pagehide`
// apres le rechargement, l'ecran reste et dit « Le chargement est lent… »
// avec « Recharger » ; il ne se retire jamais de lui-meme. Hors ligne, ni
// marque ni rechargement.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/version/bandeau_nouvelle_version.dart';
import 'package:rewayah_academy/core/version/ecran_mise_a_jour.dart';
import 'package:rewayah_academy/core/version/ligne_version.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';
import 'package:rewayah_academy/core/video/garde_fermeture.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../capture/outil_capture.dart';

/// Un `version.json` servi, modifiable entre deux lectures.
class _Serveur {
  String corps = '{"version":"1.0.0","build_number":"7"}';

  Future<String?> lire() async => empreinteVersion(corps);
}

List<Override> _surcharges(_Serveur serveur, {Stream<bool>? reseau}) =>
    <Override>[
      surveillanceVersionActiveProvider.overrideWithValue(true),
      lecteurVersionProvider.overrideWithValue(serveur.lire),
      horsLigneProvider.overrideWith(
        (Ref _) => reseau ?? Stream<bool>.value(false),
      ),
    ];

Future<void> _monter(
  WidgetTester tester,
  _Serveur serveur, {
  required VoidCallback recharger,
  bool Function()? enSeance,
  DateTime Function()? maintenant,
  void Function() Function(void Function())? ecouterDepart,
  Stream<bool>? reseau,
  VoidCallback? poserMarque,
}) async {
  await tester.pumpWidget(
    hoteCapture(
      CoucheMiseAJour(
        recharger: recharger,
        ecouterDepart: ecouterDepart ?? (void Function() _) => () {},
        poserMarque: poserMarque ?? () {},
        child: MiseAJourSilencieuse(
          enSeance: enSeance ?? () => false,
          maintenant: maintenant ?? DateTime.now,
          child: const Scaffold(
            body: SingleChildScrollView(child: LigneMiseAJour()),
          ),
        ),
      ),
      surcharges: _surcharges(serveur, reseau: reseau),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _nouvelleVersion(WidgetTester tester, _Serveur serveur) async {
  serveur.corps = '{"version":"1.0.0","build_number":"8"}';
  await tester.pump(cadenceVersion);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('« Mettre a jour maintenant » : aucun avis, Praxis, puis un '
      'seul rechargement', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(tester, serveur, recharger: () => recharges++);
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.ligne.prete), findsOneWidget);
    // Jamais d'avis qui propose la mise a jour (15/12/2026).
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);

    await tester.tap(find.text(t.miseAJour.ligne.mettre));
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(find.text(t.chargementPraxis.miseAJourTitre), findsOneWidget);
    // L'ecran couvre tout : la ligne n'est plus atteignable.
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(t.miseAJour.ligne.mettre).hitTestable(), findsNothing);
    expect(recharges, 0, reason: 'Praxis parle avant le rechargement');

    // Quoi qu'il arrive, la page se recharge, une seule fois.
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 1);
  });

  testWidgets('en seance : aucun avis, aucune mise a jour', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      enSeance: () => true,
    );
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 0);
  });

  testWidgets('appel en cours hors de la salle : « Mettre a jour '
      'maintenant » reste cache, et revient quand l appel finit', (
    WidgetTester tester,
  ) async {
    final StreamController<bool> appel = StreamController<bool>();
    addTearDown(() async {
      GardeFermeture.remettre();
      await appel.close();
    });
    GardeFermeture.suivre(appel.stream, initial: true);
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      // Le meme predicat que `lib/app.dart`, adresse hors de la salle (salle
      // reduite pendant l'appel).
      enSeance: () => seanceEnCours('/accueil'),
    );
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(find.text(t.miseAJour.ligne.prete), findsOneWidget);
    expect(find.text(t.miseAJour.ligne.mettre), findsNothing);
    // L'appel finit : l'action revient.
    appel.add(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(t.miseAJour.ligne.mettre), findsOneWidget);
    // Un appel recommence : elle se retire aussitot.
    appel.add(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(t.miseAJour.ligne.mettre), findsNothing);
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(recharges, 0);
  });

  testWidgets('pas de pagehide apres le delai : l ecran reste, « Le '
      'chargement est lent… » et « Recharger », qui recharge encore', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(tester, serveur, recharger: () => recharges++);
    await _nouvelleVersion(tester, serveur);
    await tester.tap(find.text(t.miseAJour.ligne.mettre));
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 1);
    // Aucun `pagehide` : la page n'est pas encore partie.
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
    await tester.pump(attenteDepartPage);
    await tester.pump();
    // Revue finale du 04/12/2026 : l'ecran ne rend jamais la main, il dit
    // que c'est lent et propose de recharger.
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(find.text(t.chargementPraxis.miseAJourLente), findsOneWidget);
    expect(find.text(t.miseAJour.ligne.mettre).hitTestable(), findsNothing);
    expect(recharges, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(recharges, 1, reason: 'rien ne recharge seul une seconde fois');
    await tester.tap(find.byKey(EcranMiseAJourPraxis.cleRecharger));
    await tester.pump();
    expect(recharges, 2);
    expect(find.text(t.chargementPraxis.miseAJourTitre), findsOneWidget);
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
  });

  testWidgets('reseau lent : le rechargement en vol ne rend jamais la main, '
      'et rien ne se touche dessous', (WidgetTester tester) async {
    // Revue du 04/12/2026 : `surNavigation` (web/push_worker.js) attend deux
    // fois `DELAI_RESEAU` (3 s) ; l'ecran retire avant, une classe rejointe
    // entre-temps serait coupee par le rechargement qui arrive.
    expect(attenteDepartPage, greaterThanOrEqualTo(const Duration(seconds: 8)));
    final _Serveur serveur = _Serveur();
    int recharges = 0, touches = 0;
    await tester.pumpWidget(
      hoteCapture(
        CoucheMiseAJour(
          recharger: () => recharges++,
          ecouterDepart: (void Function() _) => () {},
          child: Scaffold(
            body: Column(
              children: <Widget>[
                const LigneMiseAJour(),
                Expanded(
                  child: Center(
                    child: TextButton(
                      key: const ValueKey<String>('rejoindre'),
                      onPressed: () => touches++,
                      child: const Text('Rejoindre'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        surcharges: _surcharges(serveur),
      ),
    );
    await tester.pump();
    await tester.pump();
    await _nouvelleVersion(tester, serveur);
    await tester.tap(find.text(t.miseAJour.ligne.mettre));
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 1);
    // Six secondes de reseau lent, puis presque tout le delai : l'ecran de
    // Praxis reste, et le bouton dessous ne recoit rien.
    for (final Duration d in <Duration>[
      const Duration(seconds: 6),
      attenteDepartPage - const Duration(seconds: 6, milliseconds: 100),
    ]) {
      await tester.pump(d);
      expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('rejoindre')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(touches, 0, reason: 'rien ne se touche sous l ecran');
    }
    // Le delai passe sans `pagehide` : le rechargement est peut-etre encore
    // en vol, l'ecran reste et rien ne se touche dessous.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('rejoindre')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(touches, 0);
  });

  testWidgets('rechargement accepte (pagehide) : l ecran reste, sans « Le '
      'chargement est lent… » ni « Recharger »', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    void Function()? partir;
    await _monter(
      tester,
      serveur,
      recharger: () => partir?.call(),
      ecouterDepart: (void Function() rappel) {
        partir = rappel;
        return () {};
      },
    );
    await _nouvelleVersion(tester, serveur);
    await tester.tap(find.text(t.miseAJour.ligne.mettre));
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    expect(partir, isNotNull);
    await tester.pump(attenteDepartPage);
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    // La page est partie : rien ne dit que c'est lent. Contre-epreuve : sans
    // l'ecoute de `pagehide`, ces deux lignes echouent.
    expect(find.text(t.chargementPraxis.miseAJourLente), findsNothing);
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
    await tester.pump(const Duration(minutes: 1));
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
  });

  testWidgets('vrai routeur : aucun avis, et dans /salle aucune mise a jour au '
      'retour apres une absence', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    DateTime horloge = DateTime(2026, 12, 15, 10);
    final GoRouter routeur = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => const Scaffold(),
        ),
        GoRoute(
          path: '/salle',
          builder: (BuildContext _, GoRouterState _) => const Scaffold(),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _surcharges(serveur),
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: AppLocaleUtils.supportedLocales,
            routerConfig: routeur,
            builder: (BuildContext _, Widget? page) => CoucheMiseAJour(
              recharger: () {},
              ecouterDepart: (void Function() _) => () {},
              child: MiseAJourSilencieuse(
                recharger: () => recharges++,
                maintenant: () => horloge,
                enSeance: () => seanceEnCours(
                  routeur.routerDelegate.currentConfiguration.uri.path,
                ),
                child: page!,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.prete), findsNothing);
    routeur.go('/salle');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(t.miseAJour.prete), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(absenceAvantMiseAJour * 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(recharges, 0);
  });

  testWidgets('retour au premier plan apres une vraie absence : '
      'un seul rechargement', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    DateTime horloge = DateTime(2026, 12, 3, 10);
    int recharges = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      maintenant: () => horloge,
    );
    await _nouvelleVersion(tester, serveur);
    // Aucun avis : la mise a jour attend le retour apres une absence.
    expect(find.text(t.miseAJour.prete), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(absenceAvantMiseAJour);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    // La mise a jour silencieuse n'a pas de `recharger` a elle : c'est l'ecran de Praxis qui
    // recharge, une seule fois.
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(recharges, 0);
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 1);
  });

  test('le cahier de transmission compte comme une seance, '
      'ses voisins non', () {
    expect(seanceEnCours(Routes.cahierPour('s-1')), isTrue);
    expect(seanceEnCours('${Routes.cahierPour('s-1')}/'), isTrue);
    expect(seanceEnCours('${Routes.enseignantSeance}/s-1'), isFalse);
    expect(seanceEnCours('/accueil'), isFalse);
  });

  testWidgets('cahier ouvert : ni avis, ni rechargement au retour apres une '
      'vraie absence (le cahier non envoye serait perdu)', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    DateTime horloge = DateTime(2026, 12, 4, 10);
    int recharges = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      enSeance: () => seanceEnCours(Routes.cahierPour('s-1')),
      maintenant: () => horloge,
    );
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.prete), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(absenceAvantMiseAJour * 3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);
    expect(recharges, 0);
  });
  testWidgets('retour apres une absence, hors ligne : la mise a jour est '
      'abandonnee, jamais lancee au retour du reseau ; elle revient au '
      'prochain retour en ligne', (WidgetTester tester) async {
    final StreamController<bool> reseau = StreamController<bool>.broadcast();
    addTearDown(reseau.close);
    final _Serveur serveur = _Serveur();
    DateTime horloge = DateTime(2026, 12, 4, 10);
    int recharges = 0;
    int marques = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      maintenant: () => horloge,
      reseau: reseau.stream,
      poserMarque: () => marques++,
    );
    reseau.add(false);
    await tester.pump();
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.ligne.prete), findsOneWidget);

    // La personne part, perd le reseau, et revient apres une vraie absence.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    reseau.add(true);
    await tester.pump();
    horloge = horloge.add(absenceAvantMiseAJour);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);
    expect((recharges, marques), (0, 0));

    // Le reseau revient : rien ne se lance de soi-meme.
    reseau.add(false);
    await tester.pump();
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect((recharges, marques), (0, 0));

    // Le prochain retour apres une vraie absence, en ligne : elle se lance.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(absenceAvantMiseAJour);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect((recharges, marques), (1, 1));
  });

  testWidgets(
    '« Mettre a jour maintenant » touche hors ligne : la mise a jour attend '
    'le reseau, puis se lance une fois',
    (WidgetTester tester) async {
      final StreamController<bool> reseau = StreamController<bool>.broadcast();
      addTearDown(reseau.close);
      final _Serveur serveur = _Serveur();
      int recharges = 0;
      int marques = 0;
      await _monter(
        tester,
        serveur,
        recharger: () => recharges++,
        reseau: reseau.stream,
        poserMarque: () => marques++,
      );
      reseau.add(false);
      await tester.pump();
      await _nouvelleVersion(tester, serveur);
      final ActionPrincipale mettre = tester.widget(
        find.byKey(LigneMiseAJour.cleAction),
      );
      // Le reseau tombe ; le toucher arrive avec l'image d'avant.
      reseau.add(true);
      await tester.pump();
      mettre.onPress!();
      await tester.pump();
      await tester.pump(attenteMiseAJourMax);
      // L'ecran de mise a jour dit « Vous etes hors ligne » et attend.
      expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
      expect((recharges, marques), (0, 0));
      reseau.add(false);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
      await tester.pump(attenteMiseAJourMax);
      await tester.pump(attenteMiseAJourMax);
      expect((recharges, marques), (1, 1));
    },
  );

  testWidgets('chargement lent puis hors ligne : « Vous etes hors ligne », '
      'aucun « Recharger » ; ni marque ni rechargement avant le retour du '
      'reseau, puis un seul (reprise du pilote du 04/12/2026)', (
    WidgetTester tester,
  ) async {
    final StreamController<bool> reseau = StreamController<bool>.broadcast();
    addTearDown(reseau.close);
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    int marques = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      reseau: reseau.stream,
      poserMarque: () => marques++,
    );
    reseau.add(false);
    await tester.pump();
    await _nouvelleVersion(tester, serveur);
    await tester.tap(find.text(t.miseAJour.ligne.mettre));
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    expect((recharges, marques), (1, 1));
    await tester.pump(attenteDepartPage);
    await tester.pump();
    expect(find.text(t.chargementPraxis.miseAJourLente), findsOneWidget);
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsOneWidget);

    // Le reseau tombe : une seule phrase vraie, aucun bouton sans issue.
    reseau.add(true);
    await tester.pump();
    await tester.pump();
    expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
    expect(find.text(t.chargementPraxis.miseAJourLente), findsNothing);
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
    await tester.pump(const Duration(minutes: 1));
    expect((recharges, marques), (1, 1));

    // Le reseau revient : « Recharger » revient aussi, et disparait de
    // nouveau si le reseau retombe.
    reseau.add(false);
    await tester.pump();
    await tester.pump();
    expect(find.text(t.chargementPraxis.miseAJourLente), findsOneWidget);
    reseau.add(true);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cleRecharger), findsNothing);
    reseau.add(false);
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(EcranMiseAJourPraxis.cleRecharger));
    await tester.pump();
    expect((recharges, marques), (2, 2));
  });

  testWidgets('ecran de mise a jour hors ligne : une seule phrase, le '
      'bandeau hors ligne de l application ne passe pas au-dessus', (
    WidgetTester tester,
  ) async {
    final StreamController<bool> reseau = StreamController<bool>.broadcast();
    addTearDown(reseau.close);
    await tester.pumpWidget(
      hoteCapture(
        CoucheMiseAJour(
          recharger: () {},
          ecouterDepart: (void Function() _) => () {},
          poserMarque: () {},
          child: const PageShell(titre: 'Accueil', child: SizedBox()),
        ),
        surcharges: _surcharges(_Serveur(), reseau: reseau.stream),
      ),
    );
    // FIN-01 : le bandeau ne lit plus le reseau ; l'ecoute de l'application
    // (l'avis de coupure) est ici posee a la main.
    ProviderScope.containerOf(tester.element(find.byType(CoucheMiseAJour)))
        .listen(horsLigneProvider, (_, _) {});
    reseau.add(true);
    await tester.pump();
    await tester.pump();
    // L'application dessous ne montre plus de bandeau hors ligne.
    expect(
      find.byType(OfflineBanner).hitTestable(),
      findsNothing,
    ); // FIN-01 : taille nulle
    ProviderScope.containerOf(tester.element(find.byType(CoucheMiseAJour)))
        .read(miseAJourEnCoursProvider.notifier)
        .lancer();
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    await tester.pump();
    expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
    // L'ecran couvre tout : le bandeau de l'application n'est plus visible.
    expect(find.byType(OfflineBanner).hitTestable(), findsNothing);
    expect(find.text(t.reseau.horsLigne).hitTestable(), findsNothing);
  });

  testWidgets('« Recharger » hors ligne : le rechargement attend le reseau, '
      'puis part seul, une fois', (WidgetTester tester) async {
    final StreamController<bool> reseau = StreamController<bool>.broadcast();
    addTearDown(reseau.close);
    int recharges = 0;
    int marques = 0;
    await tester.pumpWidget(
      hoteCapture(
        EcranMiseAJourPraxis(
          recharger: () => recharges++,
          ecouterDepart: (void Function() _) => () {},
          poserMarque: () => marques++,
        ),
        surcharges: _surcharges(_Serveur(), reseau: reseau.stream),
      ),
    );
    reseau.add(false);
    await tester.pump();
    await tester.pump(attenteMiseAJourMax);
    expect((recharges, marques), (1, 1));
    // Le chargement est lent, puis le reseau tombe juste avant l'appui.
    await tester.pump(attenteDepartPage);
    await tester.pump();
    final Finder recharger = find.byKey(EcranMiseAJourPraxis.cleRecharger);
    expect(recharger, findsOneWidget);
    final ActionPrincipale bouton = tester.widget(recharger);
    reseau.add(true);
    await tester.pump();
    // L'appui arrive avec l'image d'avant (le bouton est deja retire) :
    // rien ne part.
    bouton.onPress!();
    await tester.pump();
    expect((recharges, marques), (1, 1));
    expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
    reseau.add(false);
    await tester.pump();
    await tester.pump();
    expect((recharges, marques), (2, 2));
    expect(find.text(t.chargementPraxis.miseAJourTitre), findsOneWidget);
  });

  testWidgets('hors ligne : « Mettre a jour maintenant » se cache, et '
      'revient avec le reseau', (WidgetTester tester) async {
    final StreamController<bool> reseau = StreamController<bool>.broadcast();
    addTearDown(reseau.close);
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      reseau: reseau.stream,
    );
    reseau.add(false);
    await tester.pump();
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.ligne.prete), findsOneWidget);
    reseau.add(true);
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(t.miseAJour.ligne.mettre), findsNothing);
    reseau.add(false);
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(t.miseAJour.ligne.mettre), findsOneWidget);
    expect(recharges, 0);
  });
}
