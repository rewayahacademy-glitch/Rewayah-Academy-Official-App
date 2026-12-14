// Lot RACINE (PE-D8, PE-D9, PE-D11 ; directeur, 19/11/2026) : rien ne
// pousse la page, la mise a jour se propose, la selection redevient normale,
// les champs prennent le sens du texte tape.

import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/visibilite_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/version/bandeau_nouvelle_version.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';
import 'package:rewayah_academy/core/widgets/local_feedback.dart';
import 'package:rewayah_academy/core/widgets/selection_racine.dart';
import 'package:rewayah_academy/core/widgets/zone_saisie.dart';

import '../../capture/outil_capture.dart';

/// Une version nouvelle, deja vue.
class _VersionNouvelle extends SurveillanceVersion {
  @override
  bool build() => true;
}

/// Une visibilite d'onglet pilotee par le test.
class _VisibiliteDeTest implements PortVisibilite {
  final StreamController<bool> _flux = StreamController<bool>.broadcast();
  bool _vue = true;

  @override
  bool get visible => _vue;

  @override
  Stream<bool> changements() => _flux.stream;

  void changer(bool vue) {
    _vue = vue;
    _flux.add(vue);
  }

  Future<void> fermer() => _flux.close();
}

const Key _cleContenu = ValueKey<String>('contenu');

/// Un ecran sous la couche des avis : un titre tout en haut, a toucher.
Widget _ecran({List<Widget> avis = const <Widget>[], VoidCallback? onTitre}) =>
    CoucheAvis(
      avis: avis,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: <Widget>[
              ActionPrincipale(
                key: _cleContenu,
                libelle: 'Titre',
                onPress: onTitre ?? () {},
                pleineLargeur: false,
              ),
            ],
          ),
        ),
      ),
    );

void main() {
  group('PE-D11 : plus de selection globale', () {
    test('la racine ne pose plus de SelectionArea', () {
      final String source = File('lib/app.dart').readAsStringSync();
      expect(source.contains('SelectionRacine('), isFalse);
      expect(source.contains('SelectionArea('), isFalse);
    });

    testWidgets('un appui long sur un bouton n\'ouvre aucun menu', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(hoteCapture(_ecran()));
      await tester.longPress(find.byKey(_cleContenu));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableRegion), findsNothing);
      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
    });

    testWidgets('TexteSelectionnable : le texte se copie, toucher ailleurs '
        'efface la selection', (WidgetTester tester) async {
      String copie = '';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall appel) async {
          if (appel.method == 'Clipboard.setData') {
            copie =
                (appel.arguments as Map<Object?, Object?>)['text']! as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(
        hoteCapture(
          const Scaffold(
            body: Column(
              children: <Widget>[
                TexteSelectionnable(child: Text('Assalamu alaykum')),
                SizedBox(height: 200, width: 200, key: _cleContenu),
              ],
            ),
          ),
        ),
      );
      final SelectableRegionState region = tester.state(
        find.byType(SelectableRegion),
      );
      // Le focus d'abord, comme un appui long : la zone peut le prendre.
      await tester.longPress(find.text('Assalamu alaykum'));
      await tester.pump();
      region.selectAll();
      await tester.pump();
      region.contextMenuButtonItems
          .singleWhere(
            (ContextMenuButtonItem b) => b.type == ContextMenuButtonType.copy,
          )
          .onPressed!
          .call();
      await tester.pump();
      expect(copie, 'Assalamu alaykum');
      region.selectAll();
      await tester.pump();
      // Le noeud de focus de la zone se laisse prendre (l'ancien global avait
      // `canRequestFocus: false` : sa selection ne s'effacait jamais). Sur le
      // web, toucher hors de la zone lui retire le focus (`TapRegion` du
      // SDK) ; ici, on retire le focus directement.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(FocusManager.instance.primaryFocus, isNotNull);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(
        region.contextMenuButtonItems.any(
          (ContextMenuButtonItem b) => b.type == ContextMenuButtonType.copy,
        ),
        isFalse,
        reason: 'perdre le focus efface la selection',
      );
    });
  });

  group('PE-D11 : le sens du texte tape', () {
    testWidgets('recherche : arabe de droite a gauche, latin de gauche a '
        'droite, recalcule a la frappe', (WidgetTester tester) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: ChampRecherche(
              controleur: c,
              libelle: 'Rechercher',
              aide: 'Un nom',
            ),
          ),
        ),
      );
      TextDirection? sens() =>
          tester.widget<TextField>(find.byType(TextField)).textDirection;
      expect(sens(), TextDirection.ltr);
      await tester.enterText(find.byType(TextField), 'يوسف');
      await tester.pump();
      expect(sens(), TextDirection.rtl);
      await tester.enterText(find.byType(TextField), 'Youssef');
      await tester.pump();
      expect(sens(), TextDirection.ltr);
    });

    testWidgets('champ d\'un message : sens de la frappe', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(body: ZoneSaisie(controleur: c, sensDeLaFrappe: true)),
        ),
      );
      TextDirection? sens() =>
          tester.widget<TextField>(find.byType(TextField)).textDirection;
      await tester.enterText(find.byType(TextField), 'السلام عليكم');
      await tester.pump();
      expect(sens(), TextDirection.rtl);
      await tester.enterText(find.byType(TextField), 'Bonjour');
      await tester.pump();
      expect(sens(), TextDirection.ltr);
    });
  });

  group('PE-D8 : rien ne pousse la page', () {
    testWidgets('l\'avis flotte par-dessus : le contenu ne bouge pas, et se '
        'ferme seul', (WidgetTester tester) async {
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      final Offset avant = tester.getTopLeft(find.byKey(_cleContenu));
      ProviderScope.containerOf(
        tester.element(find.byType(BandeauAvisEphemere)),
      ).read(avisEphemereProvider.notifier).dire(t.com.messages.direct.nouveau);
      await tester.pumpAndSettle();
      expect(find.text(t.com.messages.direct.nouveau), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(_cleContenu)), avant);
      await tester.pump(AppMouvement.retourLocalMaintien);
      await tester.pumpAndSettle();
      expect(find.text(t.com.messages.direct.nouveau), findsNothing);
    });

    testWidgets('l\'avis court est une pilule sans croix, large comme son '
        'texte', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      ProviderScope.containerOf(
        tester.element(find.byType(BandeauAvisEphemere)),
      ).read(avisEphemereProvider.notifier).dire('Avis');
      await tester.pumpAndSettle();
      // Directeur, 20/11/2026 : « un petit message qui surgit du haut pour
      // quelques secondes », pas une carte pleine largeur avec une croix.
      expect(find.byKey(AvisFlottant.cleFermer), findsNothing);
      final Size pilule = tester.getSize(find.byKey(AvisFlottant.clePilule));
      expect(pilule.width, lessThan(CoucheAvis.largeurMax / 2));
      // Centree en haut de l'ecran.
      final Offset centre = tester.getCenter(
        find.byKey(AvisFlottant.clePilule),
      );
      expect(centre.dx, moreOrLessEquals(720, epsilon: 1));
    });

    // FINITIONS-COQUILLE FIN-01 (directeur, 12/12/2026) : la coupure du
    // reseau se dit par cet avis bref, sans rien pousser ; il part au retour.
    testWidgets('la coupure du reseau pose un avis bref, une seule fois', (
      WidgetTester tester,
    ) async {
      final StreamController<bool> reseau = StreamController<bool>();
      addTearDown(reseau.close);
      await tester.pumpWidget(
        hoteCapture(
          _ecran(avis: const <Widget>[BandeauAvisEphemere()]),
          surcharges: <Override>[
            horsLigneProvider.overrideWith((Ref _) => reseau.stream),
          ],
        ),
      );
      reseau.add(false);
      await tester.pumpAndSettle();
      expect(find.text(t.reseau.coupe), findsNothing);
      final Offset avant = tester.getTopLeft(find.byKey(_cleContenu));
      reseau.add(true);
      await tester.pumpAndSettle();
      expect(find.text(t.reseau.coupe), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(_cleContenu)), avant);
      // Une seule ligne, aucune croix.
      expect(find.byKey(AvisFlottant.cleFermer), findsNothing);
      expect(
        tester.getSize(find.byKey(AvisFlottant.clePilule)).height,
        lessThan(64),
      );
      // Un second signal « hors ligne » ne repose pas l'avis.
      reseau.add(true);
      await tester.pumpAndSettle();
      expect(find.text(t.reseau.coupe), findsOneWidget);
      // Le reseau revient : l'avis part.
      reseau.add(false);
      await tester.pumpAndSettle();
      expect(find.text(t.reseau.coupe), findsNothing);
    });

    testWidgets('l\'avis se ferme en le glissant vers le haut', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      ProviderScope.containerOf(
        tester.element(find.byType(BandeauAvisEphemere)),
      ).read(avisEphemereProvider.notifier).dire('Avis');
      await tester.pumpAndSettle();
      await tester.fling(
        find.byKey(AvisFlottant.cleGlisser),
        const Offset(0, -200),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('Avis'), findsNothing);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(BandeauAvisEphemere)),
        ).read(avisEphemereProvider),
        isNull,
      );
    });

    testWidgets('Echap ferme l\'avis (contrat §9)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      ProviderScope.containerOf(
        tester.element(find.byType(BandeauAvisEphemere)),
      ).read(avisEphemereProvider.notifier).dire('Avis');
      await tester.pumpAndSettle();
      expect(find.text('Avis'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Avis'), findsNothing);
    });
  });

  group('LOT 4 : un seul canal de message (CONTRAT-COMPORTEMENT §2)', () {
    AvisEphemereControleur ctl(WidgetTester tester) =>
        ProviderScope.containerOf(
          tester.element(find.byType(BandeauAvisEphemere)),
        ).read(avisEphemereProvider.notifier);

    testWidgets('reussite : six secondes, une croix, « Annuler » qui defait', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      int annule = 0;
      ctl(
        tester,
      ).reussite('Fait', libelleAnnuler: 'Annuler', onAnnuler: () => annule++);
      await tester.pumpAndSettle();
      expect(find.byKey(AvisFlottant.cleFermer), findsOneWidget);
      await tester.pump(AppMouvement.retourLocalMaintien);
      await tester.pumpAndSettle();
      // Plus long qu'un avis d'information.
      expect(find.text('Fait'), findsOneWidget);
      await tester.tap(find.byKey(BandeauAvisEphemere.cleAnnuler));
      await tester.pumpAndSettle();
      expect(annule, 1);
      expect(find.text('Fait'), findsNothing);
      ctl(tester).reussite('Encore');
      await tester.pumpAndSettle();
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(find.text('Encore'), findsNothing);
    });

    testWidgets('reussite : le compte s\'arrete sous le pointeur et reprend '
        'a sa sortie', (WidgetTester tester) async {
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      ctl(tester).reussite('Fait');
      await tester.pumpAndSettle();
      final TestGesture souris = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(souris.removePointer);
      await souris.addPointer(location: Offset.zero);
      await souris.moveTo(tester.getCenter(find.byType(AvisFlottant)));
      await tester.pump();
      await tester.pump(AppMouvement.avisMaintien * 3);
      expect(find.text('Fait'), findsOneWidget);
      await souris.moveTo(const Offset(1, 599));
      await tester.pump();
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(find.text('Fait'), findsNothing);
    });

    testWidgets('reussite : le compte s\'arrete tant que l\'onglet est '
        'cache', (WidgetTester tester) async {
      final _VisibiliteDeTest vue = _VisibiliteDeTest();
      addTearDown(vue.fermer);
      await tester.pumpWidget(
        hoteCapture(
          _ecran(avis: const <Widget>[BandeauAvisEphemere()]),
          surcharges: <Override>[portVisibiliteProvider.overrideWithValue(vue)],
        ),
      );
      ctl(tester).reussite('Fait');
      await tester.pumpAndSettle();
      vue.changer(false);
      await tester.pump();
      await tester.pump(AppMouvement.avisMaintien * 3);
      expect(find.text('Fait'), findsOneWidget);
      vue.changer(true);
      await tester.pump();
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(find.text('Fait'), findsNothing);
    });

    testWidgets('echec : reste jusqu\'a sa fermeture', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteCapture(_ecran(avis: const <Widget>[BandeauAvisEphemere()])),
      );
      ctl(tester).echec('Refuse');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('Refuse'), findsOneWidget);
      await tester.tap(find.byKey(AvisFlottant.cleFermer));
      await tester.pumpAndSettle();
      expect(find.text('Refuse'), findsNothing);
    });

    testWidgets('LocalFeedback sous la couche des avis : le message monte '
        'dans l\'avis en haut, rien dans le contenu', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteCapture(
          const CoucheAvis(
            avis: <Widget>[BandeauAvisEphemere()],
            child: Scaffold(
              body: LocalFeedback(
                key: ValueKey<String>('retour-local'),
                message: 'Enregistre localement',
                nature: NatureAvis.reussite,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AvisFlottant),
          matching: find.text('Enregistre localement'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('retour-local')),
          matching: find.text('Enregistre localement'),
        ),
        findsNothing,
      );
    });

    Widget sousCouche(Widget retour) => hoteCapture(
      CoucheAvis(
        avis: const <Widget>[BandeauAvisEphemere()],
        child: Scaffold(body: retour),
      ),
    );

    Finder dansAvis(String texte) => find.descendant(
      of: find.byType(AvisFlottant),
      matching: find.text(texte),
    );

    testWidgets('LocalFeedback echec sous la couche : avis d\'echec, icone '
        'd\'echec, reste jusqu\'a sa fermeture', (WidgetTester tester) async {
      await tester.pumpWidget(
        sousCouche(
          const LocalFeedback(
            message: 'Envoi refuse',
            nature: NatureAvis.echec,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(dansAvis('Envoi refuse'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AvisFlottant),
          matching: find.byIcon(AppIcons.avertissement.repos),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AvisFlottant),
          matching: find.byIcon(AppIcons.succes.repos),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(minutes: 5));
      expect(dansAvis('Envoi refuse'), findsOneWidget);
      await tester.tap(find.byKey(AvisFlottant.cleFermer));
      await tester.pumpAndSettle();
      expect(find.text('Envoi refuse'), findsNothing);
    });

    testWidgets('LocalFeedback reussite sous la couche : icone de reussite', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        sousCouche(
          const LocalFeedback(
            message: 'Enregistre',
            nature: NatureAvis.reussite,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AvisFlottant),
          matching: find.byIcon(AppIcons.succes.repos),
        ),
        findsOneWidget,
      );
    });

    testWidgets('LocalFeedback persistant qui repasse a null : l\'avis se '
        'retire', (WidgetTester tester) async {
      final ValueNotifier<String?> message = ValueNotifier<String?>(
        'File en attente',
      );
      addTearDown(message.dispose);
      await tester.pumpWidget(
        sousCouche(
          ValueListenableBuilder<String?>(
            valueListenable: message,
            builder: (BuildContext _, String? m, Widget? _) => LocalFeedback(
              message: m,
              nature: NatureAvis.echec,
              persistant: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(dansAvis('File en attente'), findsOneWidget);
      message.value = null;
      await tester.pumpAndSettle();
      expect(find.text('File en attente'), findsNothing);
    });

    testWidgets('LOT 4 : un echec part avec l\'ecran qui l\'a pose (dispose), '
        'une reussite garde ses six secondes', (WidgetTester tester) async {
      // 0 : rien ; 1 : un echec ; 2 : une reussite.
      final ValueNotifier<int> ecran = ValueNotifier<int>(1);
      addTearDown(ecran.dispose);
      await tester.pumpWidget(
        sousCouche(
          ValueListenableBuilder<int>(
            valueListenable: ecran,
            builder: (BuildContext _, int quoi, Widget? _) => switch (quoi) {
              1 => const LocalFeedback(
                message: 'Envoi refuse',
                nature: NatureAvis.echec,
              ),
              2 => const LocalFeedback(
                message: 'Classe creee',
                nature: NatureAvis.reussite,
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(dansAvis('Envoi refuse'), findsOneWidget);
      // L'ecran retire le retour (if (_echecEnvoi) ...) : l'avis s'en va.
      ecran.value = 0;
      await tester.pumpAndSettle();
      expect(find.text('Envoi refuse'), findsNothing);

      // Une reussite survit au retour qui la pose, puis part a six secondes.
      ecran.value = 2;
      await tester.pump();
      await tester.pump();
      expect(dansAvis('Classe creee'), findsOneWidget);
      ecran.value = 0;
      await tester.pump();
      await tester.pump();
      expect(dansAvis('Classe creee'), findsOneWidget);
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(find.text('Classe creee'), findsNothing);
    });

    testWidgets('LocalFeedback surPlace (salle) : le retour reste local, '
        'rien ne monte dans l\'avis general', (WidgetTester tester) async {
      await tester.pumpWidget(
        sousCouche(
          const LocalFeedback(
            message: 'Fiche non enregistree',
            nature: NatureAvis.echec,
            surPlace: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(dansAvis('Fiche non enregistree'), findsNothing);
      expect(find.text('Fiche non enregistree'), findsOneWidget);
    });

    testWidgets('LocalFeedback sans couche (galerie) : le message reste sur '
        'place', (WidgetTester tester) async {
      await tester.pumpWidget(
        hoteCapture(
          const Scaffold(
            body: LocalFeedback(
              message: 'Sur place',
              nature: NatureAvis.reussite,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sur place'), findsOneWidget);
    });
  });

  group('PE-D9 : la mise a jour se propose', () {
    test('mise a jour au retour : apres une vraie absence, hors seance', () {
      bool decide({
        bool remise = true,
        Duration absence = absenceAvantMiseAJour,
        bool enSeance = false,
      }) => miseAJourAuRetour(
        nouvelle: true,
        remise: remise,
        absence: absence,
        enSeance: enSeance,
      );
      expect(decide(), isTrue);
      expect(decide(remise: false), isFalse);
      expect(decide(absence: const Duration(minutes: 2)), isFalse);
      expect(decide(enSeance: true), isFalse);
    });

    Future<ProviderContainer> monter(
      WidgetTester tester, {
      required VoidCallback recharger,
      required DateTime Function() maintenant,
    }) async {
      await tester.pumpWidget(
        hoteCapture(
          _ecran(
            avis: <Widget>[
              BandeauNouvelleVersion(
                recharger: recharger,
                maintenant: maintenant,
              ),
            ],
          ),
          surcharges: <Override>[
            nouvelleVersionProvider.overrideWith(_VersionNouvelle.new),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
        tester.element(find.byType(BandeauNouvelleVersion)),
      );
    }

    testWidgets('« Mettre a jour » recharge', (WidgetTester tester) async {
      int recharges = 0;
      await monter(
        tester,
        recharger: () => recharges++,
        maintenant: DateTime.now,
      );
      expect(find.text(t.miseAJour.prete), findsOneWidget);
      await tester.tap(find.byKey(BandeauNouvelleVersion.cleMettre));
      expect(recharges, 1);
    });

    testWidgets('« Plus tard » range l\'avis ; il ne revient pas ; retour '
        'apres une vraie absence : mise a jour', (WidgetTester tester) async {
      int recharges = 0;
      DateTime horloge = DateTime(2026, 11, 20, 9);
      await monter(
        tester,
        recharger: () => recharges++,
        maintenant: () => horloge,
      );
      await tester.tap(find.byKey(BandeauNouvelleVersion.clePlusTard));
      await tester.pumpAndSettle();
      expect(find.text(t.miseAJour.prete), findsNothing);

      // Absence courte : rien.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      horloge = horloge.add(const Duration(minutes: 2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(recharges, 0);
      expect(find.text(t.miseAJour.prete), findsNothing);

      // Vraie absence : la mise a jour se fait seule.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      horloge = horloge.add(absenceAvantMiseAJour);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(recharges, 1);
    });
  });
}
