// H14 (18/12/2026) : les notifications atteignent les gens. Captures R3 avec
// les vraies polices du depot, a 390 x 844 (telephone) et 1440 x 900.
//
// H14-A : la feuille « Notifications sur cet appareil » d'un appareil qui
// recoit propose « Recevoir une notification d'essai » ; apres le toucher, la
// phrase du retour. Vraie feuille ouverte par `ouvrirReglagesPush` (celle du
// lien de la page Notifications et de la ligne du Compte) sur un fond vide :
// la page Notifications exige le routeur (`test/capture/push1_reglages_capture_test.dart`
// echoue pour cette raison sur `main`). Navigateur et serveur simules.
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
// Usage : CAPTURE_DIR=docs/current/captures/E2E/h14-push flutter test --no-pub \
//   test/capture/h14_push_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/notifications/reglages_push.dart';

import 'outil_capture.dart';

class _Navigateur implements NavigateurPush {
  _Navigateur(this._etat);

  final EtatAppareilPush _etat;

  @override
  Future<EtatAppareilPush> etat() async => _etat;

  @override
  Future<String?> adresse() async =>
      _etat == EtatAppareilPush.actif ? 'https://push.test/moi' : null;

  @override
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  }) async => throw const ActivationRefusee(RefusActivation.echec);

  @override
  Future<String?> desactiver() async => null;

  @override
  Future<bool> besoinGeste() async => true;

  @override
  String get appareil => 'iPhone';
}

class _Serveur implements PortPush {
  _Serveur({required this.inscrit});

  final bool inscrit;

  @override
  Future<ReglagesPushServeur> reglages({String? adresse}) async =>
      ReglagesPushServeur(
        autorise: true,
        cetAppareil: inscrit,
        appareils: inscrit ? 1 : 0,
        categories: <CategoriePush, bool>{
          for (final CategoriePush c in CategoriePush.values) c: true,
        },
      );

  @override
  Future<String> clePublique() async => 'CLE';

  @override
  Future<void> inscrire(
    AbonnementNavigateur abonnement, {
    String? appareil,
  }) async {}

  @override
  Future<void> desinscrire(String adresse) async {}

  @override
  Future<void> reglerCategorie(
    CategoriePush categorie, {
    required bool actif,
  }) async {}

  @override
  Future<bool> essai() async => inscrit;
}

List<Override> _surcharges(EtatAppareilPush appareil) => <Override>[
  navigateurPushProvider.overrideWithValue(_Navigateur(appareil)),
  portPushProvider.overrideWithValue(
    _Serveur(inscrit: appareil == EtatAppareilPush.actif),
  ),
  horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
];

String _nom(int rang, String reste) =>
    '${rang.toString().padLeft(2, '0')}_$reste';

const ValueKey<String> _fond = ValueKey<String>('h14-fond');

/// Un fond vide, puis la vraie feuille des reglages ouverte dessus.
Future<void> _ouvrirFeuille(
  WidgetTester tester,
  EtatAppareilPush appareil,
) async {
  await tester.pumpWidget(
    hoteCapture(
      const Scaffold(key: _fond, body: SizedBox.expand()),
      surcharges: _surcharges(appareil),
    ),
  );
  await stabiliser(tester);
  unawaited(ouvrirReglagesPush(tester.element(find.byKey(_fond))));
  await stabiliser(tester);
}

void main() {
  group('Capture H14-A : la notification d\'essai', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    int rang = 0;
    for (final (AppLocale langue, Size taille, double densite)
        in <(AppLocale, Size, double)>[
          (AppLocale.fr, const Size(390, 844), 2),
          (AppLocale.ar, const Size(390, 844), 2),
          (AppLocale.fr, const Size(1440, 900), 1),
        ]) {
      final String code = langue.languageCode;
      final int largeur = taille.width.toInt();
      testWidgets('$code $largeur : l\'essai, puis son retour', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(tester, taille, densite);
        await _ouvrirFeuille(tester, EtatAppareilPush.actif);
        expect(find.byKey(ReglagesPushVue.cleEssai), findsOneWidget);
        rang++;
        debugPrint(
          'PNG ${await capturer(tester, _nom(rang, 'a_${code}_${largeur}_essai_propose'))}',
        );
        await tester.tap(find.byKey(ReglagesPushVue.cleEssai));
        await stabiliser(tester);
        // En arabe, le retour est isole (U+2068 ... U+2069) : on cherche son texte.
        expect(
          find.textContaining(t.push1.reglages.essaiEnvoye),
          findsOneWidget,
        );
        rang++;
        debugPrint(
          'PNG ${await capturer(tester, _nom(rang, 'a_${code}_${largeur}_essai_envoye'))}',
        );
      });
    }
  });
}
