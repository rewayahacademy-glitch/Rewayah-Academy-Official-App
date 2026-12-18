// FEUILLE-CONTRASTE : une carte posee dans une feuille du bas se distingue de
// la feuille, en clair comme en sombre. Trois feuilles reelles a 390 x 844,
// donnees de demonstration :
//   - la fiche eleve de l'enseignant (`ouvrirFicheEleve`, via la classe demo) ;
//   - Reglages des notifications (famille : ouvert depuis la page Notifications du tuteur) ;
//   - Accessibilite du compte (eleve : Compte > Accessibilite).
//
// Saute sans CAPTURE_DIR (voir test/capture/LISEZ-MOI.md). Usage :
//   CAPTURE_DIR=docs/current/captures/E2E/FEUILLE-CONTRASTE/avant \
//     flutter test --no-pub test/capture/feuille_contraste_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';
import 'package:rewayah_academy/features/notifications/reglages_push.dart';

import '../support/demo/classe_demo.dart' show EtatDemoClasse;
import '../support/demo/demo_classe_page.dart' show EcranEnseignantDemo;
import 'outil_capture.dart';

class _SourceVide implements PortNotifications {
  @override
  Future<List<NotificationTuteur>> liste() async => <NotificationTuteur>[];

  @override
  Future<NotificationTuteur?> detail(String id) async => null;
}

class _Navigateur implements NavigateurPush {
  @override
  Future<EtatAppareilPush> etat() async => EtatAppareilPush.inactif;

  @override
  Future<String?> adresse() async => null;

  @override
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  }) async => throw const ActivationRefusee(RefusActivation.echec);

  @override
  Future<String?> desactiver() async => null;

  @override
  Future<bool> besoinGeste() async => false;

  @override
  String get appareil => 'Android';
}

class _Serveur implements PortPush {
  @override
  Future<ReglagesPushServeur> reglages({String? adresse}) async =>
      ReglagesPushServeur(
        autorise: true,
        cetAppareil: false,
        appareils: 0,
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
  Future<bool> essai() async => true;
}

final List<Override> _surchargesPush = <Override>[
  portNotificationsProvider.overrideWithValue(_SourceVide()),
  navigateurPushProvider.overrideWithValue(_Navigateur()),
  portPushProvider.overrideWithValue(_Serveur()),
  horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
];

/// Une page vide dont un seul bouton ouvre la feuille d'accessibilite du
/// compte, exactement comme la ligne de Compte.
class _HoteAccessibilite extends StatelessWidget {
  const _HoteAccessibilite({this.push = false});

  final bool push;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Builder(
        builder: (BuildContext c) => TextButton(
          key: const ValueKey<String>('ouvrir-accessibilite'),
          onPressed: push
              ? () => ouvrirReglagesPush(c)
              : ligneAccessibiliteCompte(c).onPress,
          child: const Text('ouvrir'),
        ),
      ),
    ),
  );
}

void main() {
  group('Captures FEUILLE-CONTRASTE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets('fiche_eleve_enseignant_${mode.name}', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, const Size(390, 844), 2);
        await tester.pumpWidget(
          hoteCapture(
            const EcranEnseignantDemo(etat: EtatDemoClasse.fenetreOuverte),
            themeMode: mode,
          ),
        );
        await stabiliser(tester);
        final Finder ligne = find.text('Mariam').last;
        await tester.ensureVisible(ligne);
        await stabiliser(tester);
        await tester.tap(ligne);
        await stabiliser(tester);
        await capturer(tester, 'fiche_eleve_enseignant_${mode.name}');
      });

      testWidgets('famille_reglages_notifications_${mode.name}', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, const Size(390, 844), 2);
        await tester.pumpWidget(
          hoteCapture(
            const _HoteAccessibilite(push: true),
            surcharges: _surchargesPush,
            themeMode: mode,
          ),
        );
        await stabiliser(tester);
        await tester.tap(
          find.byKey(const ValueKey<String>('ouvrir-accessibilite')),
        );
        await stabiliser(tester);
        await capturer(tester, 'famille_reglages_notifications_${mode.name}');
      });

      testWidgets('eleve_accessibilite_${mode.name}', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, const Size(390, 844), 2);
        await tester.pumpWidget(
          hoteCapture(const _HoteAccessibilite(), themeMode: mode),
        );
        await stabiliser(tester);
        await tester.tap(
          find.byKey(const ValueKey<String>('ouvrir-accessibilite')),
        );
        await stabiliser(tester);
        await capturer(tester, 'eleve_accessibilite_${mode.name}');
      });
    }
  });
}
