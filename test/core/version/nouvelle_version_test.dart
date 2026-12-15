// Lot demarrage (audit du 25/10/2026, point b) : la nouvelle version prete.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/version/bandeau_nouvelle_version.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';

import '../../capture/outil_capture.dart';

/// Un `version.json` servi, modifiable entre deux lectures.
class _Serveur {
  String corps = '{"version":"1.0.0","build_number":"7"}';
  int lectures = 0;

  Future<String?> lire() async {
    lectures++;
    return empreinteVersion(corps);
  }
}

Future<void> _monter(
  WidgetTester tester,
  _Serveur serveur, {
  bool horsLigne = false,
  VoidCallback? recharger,
}) async {
  await tester.pumpWidget(
    hoteCapture(
      MiseAJourSilencieuse(
        recharger: recharger ?? () {},
        child: const Scaffold(body: SizedBox.expand()),
      ),
      surcharges: <Override>[
        surveillanceVersionActiveProvider.overrideWithValue(true),
        lecteurVersionProvider.overrideWithValue(serveur.lire),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  test('empreinte : version et numero de build, illisible -> null', () {
    expect(
      empreinteVersion('{"version":"1.0.0","build_number":"7"}'),
      '1.0.0+7',
    );
    expect(empreinteVersion('pas du json'), isNull);
    expect(empreinteVersion('{"app_name":"x"}'), isNull);
  });

  // RECHARGE-1 (03/11/2026) : en production, `version.json` ne change pas
  // d'un deploiement a l'autre (pas de --build-number) ; l'ETag du code, si.
  test('empreinte servie : version.json et ETag du code', () {
    const String version = '0.2.0+1';
    final String? avant = empreinteServie(version, '"aaa"');
    final String? apres = empreinteServie(version, '"bbb"');
    expect(avant, isNot(apres), reason: 'meme version.json, code change');
    expect(empreinteServie(version, '"aaa"'), avant);
    expect(empreinteServie(version, null), isNotNull);
    expect(empreinteServie(version, '  '), empreinteServie(version, null));
    expect(empreinteServie(null, null), isNull);
  });

  testWidgets('meme version apres 15 minutes : aucun bandeau', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    await _monter(tester, serveur);
    expect(serveur.lectures, 1);
    await tester.pump(cadenceVersion);
    await tester.pump();
    expect(serveur.lectures, 2);
    expect(find.text(t.miseAJour.prete), findsNothing);
  });

  // MISE-A-JOUR-SILENCIEUSE (directeur, 15/12/2026) : une nouvelle version
  // detectee ne montre JAMAIS d'avis ni de bouton, et ne recharge rien tant
  // que la personne est la.
  testWidgets('nouveau numero de build : aucun avis, aucun rechargement', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(tester, serveur, recharger: () => recharges++);
    serveur.corps = '{"version":"1.0.0","build_number":"8"}';
    await tester.pump(cadenceVersion);
    await tester.pumpAndSettle();
    final ProviderContainer conteneur = ProviderScope.containerOf(
      tester.element(find.byType(MiseAJourSilencieuse)),
    );
    expect(conteneur.read(nouvelleVersionProvider), isTrue);
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(find.byType(ActionPrincipale), findsNothing);
    expect(find.byType(AvisFlottant), findsNothing);
    await tester.pump(const Duration(hours: 2));
    expect(recharges, 0);
  });

  test('miseAJourAuRetour : seulement apres une vraie absence, en ligne, '
      'hors seance, une nouvelle version servie', () {
    bool decide({
      bool nouvelle = true,
      Duration absence = absenceAvantMiseAJour,
      bool enSeance = false,
      bool horsLigne = false,
    }) => miseAJourAuRetour(
      nouvelle: nouvelle,
      absence: absence,
      enSeance: enSeance,
      horsLigne: horsLigne,
    );
    expect(decide(), isTrue);
    expect(decide(nouvelle: false), isFalse);
    expect(
      decide(absence: absenceAvantMiseAJour - const Duration(seconds: 1)),
      isFalse,
    );
    expect(decide(enSeance: true), isFalse);
    expect(decide(horsLigne: true), isFalse);
  });

  testWidgets('retour apres une vraie absence : la nouvelle version est '
      'relue, puis la mise a jour part seule, une fois', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    DateTime horloge = DateTime(2026, 12, 15, 9);
    int recharges = 0;
    await tester.pumpWidget(
      hoteCapture(
        MiseAJourSilencieuse(
          recharger: () => recharges++,
          maintenant: () => horloge,
          child: const SizedBox.expand(),
        ),
        surcharges: <Override>[
          surveillanceVersionActiveProvider.overrideWithValue(true),
          lecteurVersionProvider.overrideWithValue(serveur.lire),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    // Le deploiement arrive pendant l'absence : la relecture du retour le voit.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    serveur.corps = '{"version":"1.0.0","build_number":"9"}';
    horloge = horloge.add(absenceAvantMiseAJour);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(recharges, 1);
    expect(find.text(t.miseAJour.prete), findsNothing);
  });

  testWidgets('retour rapide (moins de 30 minutes) : rien ne recharge', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    DateTime horloge = DateTime(2026, 12, 15, 9);
    int recharges = 0;
    await tester.pumpWidget(
      hoteCapture(
        MiseAJourSilencieuse(
          recharger: () => recharges++,
          maintenant: () => horloge,
          child: const SizedBox.expand(),
        ),
        surcharges: <Override>[
          surveillanceVersionActiveProvider.overrideWithValue(true),
          lecteurVersionProvider.overrideWithValue(serveur.lire),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ],
      ),
    );
    await tester.pump();
    serveur.corps = '{"version":"1.0.0","build_number":"9"}';
    await tester.pump(cadenceVersion);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    horloge = horloge.add(const Duration(minutes: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(recharges, 0);
  });

  testWidgets('retour au premier plan : relecture immediate', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    await _monter(tester, serveur);
    serveur.corps = '{"version":"1.0.1","build_number":"7"}';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(MiseAJourSilencieuse)),
      ).read(nouvelleVersionProvider),
      isTrue,
    );
    expect(find.text(t.miseAJour.prete), findsNothing);
  });

  testWidgets('hors ligne : aucune requete', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    await _monter(tester, serveur, horsLigne: true);
    await tester.pump(cadenceVersion);
    await tester.pump();
    expect(serveur.lectures, 0);
    expect(find.text(t.miseAJour.prete), findsNothing);
  });
}
