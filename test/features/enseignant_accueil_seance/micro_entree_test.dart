// L'enseignant entre comme il s'est prepare (pilote, 23/12/2026, au nom du
// directeur) : l'etat affiche avant la classe compte toujours, la page le dit
// pres du bouton, la salle le redit. Rien ne change pour l'eleve.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../salle_fin_entree/salle_fin_entree_test.dart' show monterArrivee;

const String _camera = 'avant-salle-interrupteur-camera';
const String _micro = 'avant-salle-interrupteur-micro';

class _EssaiRefuse extends FauxEssaiMateriel {
  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async =>
      throw const EssaiImpossible(EchecEssai.refus);
}

Future<FauxMoteurSalle> _entrer(
  WidgetTester tester, {
  String role = 'teacher',
  List<String> gestes = const <String>[],
  Error? erreurCamera,
  FauxEssaiMateriel? essai,
  String? annonce,
}) async {
  final FauxMoteurSalle moteur = await monterArrivee(
    tester,
    role: role,
    taille: const Size(1280, 1400),
    essai: essai ?? FauxEssaiMateriel(),
  );
  moteur.erreurCamera = erreurCamera;
  for (final String cle in gestes) {
    final Finder f = find.descendant(
      of: find.byKey(ValueKey<String>(cle)),
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pump(const Duration(milliseconds: 300));
  }
  final Finder phrase = find.byKey(
    const ValueKey<String>('avant-salle-entrerez'),
  );
  if (role != 'teacher') expect(phrase, findsNothing);
  if (annonce != null) expect(tester.widget<Text>(phrase).data, annonce);
  final Finder entrer = find.byKey(
    const ValueKey<String>('avant-salle-rejoindre'),
  );
  await tester.ensureVisible(entrer);
  await tester.tap(entrer);
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return moteur;
}

Future<void> _finir(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  testWidgets('aucun geste : la salle s ouvre comme la page l affiche', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle m = await _entrer(
      tester,
      annonce: t.avantSalle.entrerez.deuxOuverts,
    );
    expect(m.microDemande, <bool>[true]);
    expect(m.cameraDemandee, <bool>[true]);
    expect(find.text(t.salle.entreeAppareils.deuxOuverts), findsOneWidget);
    await _finir(tester);
  });

  testWidgets('essai refuse par le navigateur : on entre ferme, et c est dit', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle m = await _entrer(
      tester,
      essai: _EssaiRefuse(),
      annonce: t.avantSalle.entrerez.deuxFermes,
    );
    expect(m.microDemande, isEmpty);
    expect(m.cameraDemandee, isEmpty);
    expect(find.text(t.salle.entreeAppareils.deuxFermes), findsOneWidget);
    expect(find.text(t.salle.entreeAppareils.ouvrirMicro), findsOneWidget);
    await _finir(tester);
  });

  testWidgets('camera fermee avant d entrer : le micro seul s ouvre', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle m = await _entrer(
      tester,
      gestes: <String>[_camera],
      annonce: t.avantSalle.entrerez.microSeul,
    );
    expect(m.microDemande, <bool>[true]);
    expect(m.cameraDemandee, isEmpty);
    expect(find.text(t.salle.entreeAppareils.microSeul), findsOneWidget);
    await _finir(tester);
  });

  testWidgets('micro coupe puis rouvert : les deux s ouvrent', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle m = await _entrer(
      tester,
      gestes: <String>[_micro, _micro],
    );
    expect(m.microDemande, <bool>[true]);
    expect(m.cameraDemandee, <bool>[true]);
    expect(find.text(t.salle.entreeAppareils.deuxOuverts), findsOneWidget);
    await _finir(tester);
  });

  testWidgets('la phrase d entree part des qu il touche l ecran', (
    WidgetTester tester,
  ) async {
    await _entrer(tester);
    final Finder phrase = find.text(t.salle.entreeAppareils.deuxOuverts);
    expect(phrase, findsOneWidget);
    final Size ecran = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(ecran.center(Offset.zero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(phrase, findsNothing);
    await _finir(tester);
  });

  testWidgets('la camera ne s allume pas : aucune phrase fausse', (
    WidgetTester tester,
  ) async {
    await _entrer(
      tester,
      gestes: <String>[_micro, _micro],
      erreurCamera: StateError('NotReadableError'),
    );
    expect(find.text(t.salle.entreeAppareils.deuxOuverts), findsNothing);
    await _finir(tester);
  });

  testWidgets('iPhone : l essai rendu avant l entree garde le choix', (
    WidgetTester tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final FauxMoteurSalle m = await _entrer(
        tester,
        gestes: <String>[_camera],
      );
      expect(m.microDemande, <bool>[true]);
      await _finir(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('l eleve : rien ne change, micro et camera fermes', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle m = await _entrer(
      tester,
      role: 'student',
      gestes: <String>[_camera, _camera],
    );
    expect(m.microDemande, isEmpty);
    expect(m.cameraDemandee, isEmpty);
    expect(find.text(t.salle.entreeAppareils.deuxFermes), findsNothing);
    await _finir(tester);
  });
}
