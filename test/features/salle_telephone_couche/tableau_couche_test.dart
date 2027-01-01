// Telephone couche, l'enseignant devant le tableau ou une page (directeur,
// 25/12/2026 : « tout s'affiche dans tous les sens sans aucun ordre logique »).
// La vraie salle, un faux moteur, des prenoms inventes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart';
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart';
import 'package:rewayah_academy/core/tc_outils/operations_personnelles.dart';
import 'package:rewayah_academy/core/tc_outils/port_dock_hote.dart'
    show OutilDock;
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle_seance/bande_ecriture.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/notes_deposees.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/salle_seance/vignette_video.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import 'harnais_couche.dart';

final Finder _appel = find.byKey(BarreCommandesTelephone.cle);
final Finder _ecriture = find.byKey(BandeEcriture.cle);
final Finder _page = find.byKey(TelephonePleinEcran.clePage);
final Finder _menu = find.byKey(TiroirCommandesTelephone.cle);
final Finder _carte = find.byKey(CarteTrait.cle);

Finder get _quitter => find
    .descendant(
      of: _appel,
      matching: find.bySemanticsLabel(RegExp(t.salle.seance.sortir)),
    )
    .first;

Finder _outil(String nom) =>
    find.byKey(ValueKey<String>('palette-tableau-$nom'));

EtatOutils _etat(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SalleSeance)))
        .read(etatOutilsProvider);

/// Les traits de l'enseignant qui restent sur la surface.
int _traits(WidgetTester tester) {
  final SalleSeance salle = salleMontee(tester);
  final ProviderContainer c = ProviderScope.containerOf(
    tester.element(find.byType(SalleSeance)),
  );
  final Set<String> retires = c.read(historiquePersonnelProvider).retires;
  return c
      .read(notesDeposeesProvider(salle.vue.ancrageSurface!.resourceId))
      .where((TraitVectoriel t) => !retires.contains(t.id))
      .length;
}

Future<void> _tracer(WidgetTester tester, {Offset? depuis}) async {
  final TestGesture doigt = await tester.startGesture(
    depuis ?? tester.getCenter(find.byKey(TelephonePleinEcran.clePage)),
  );
  for (int i = 0; i < 8; i++) {
    await doigt.moveBy(const Offset(6, 3));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await doigt.up();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (Size taille, EdgeInsets zone) in <(Size, EdgeInsets)>[
    ...taillesCouchees,
    ...taillesCourtes,
  ]) {
    final bool courte = taille.height < 320;
    for (final Surface surface in <Surface>[Surface.tableau, Surface.coran]) {
      for (final (double echelle, AppLocale langue) in <(double, AppLocale)>[
        (1, AppLocale.fr),
        (1.3, AppLocale.ar),
        (2, AppLocale.fr),
        (2, AppLocale.ar),
      ]) {
        testWidgets('${surface.name} ${taille.width.toInt()}x'
            '${taille.height.toInt()} x$echelle '
            '${langue.languageCode} : une bande de chaque cote, rien sur la '
            'page, des cibles de 48', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: surface,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull);
          final Rect page = tester.getRect(_page);
          final Rect appel = tester.getRect(_appel);
          final Rect ecriture = tester.getRect(_ecriture);
          expect(page.overlaps(appel), isFalse);
          expect(page.overlaps(ecriture), isFalse);
          // L'appel du cote du debut, l'ecriture de l'autre : en miroir.
          expect(appel.center.dx < ecriture.center.dx, langue != AppLocale.ar);
          // Hors de l'encoche et des barres du systeme.
          final Rect libre = zone.deflateRect(Offset.zero & taille);
          for (final Rect r in <Rect>[appel, ecriture]) {
            expect(libre.inflate(0.5).contains(r.topLeft), isTrue);
            expect(libre.inflate(0.5).contains(r.bottomRight), isTrue);
          }
          // L'enseignant ne se voit pas ; chaque outil est la une seule fois.
          expect(find.byType(CapsuleVideoTelephone), findsNothing);
          expect(find.byType(VignetteVideo), findsNothing);
          for (final Finder f in <Finder>[
            for (final String o in <String>[
              'stylet', 'surligneur', 'gomme', 'annuler', //
              if (!courte) 'effacer',
            ])
              _outil(o),
            find.byKey(BandeEcriture.cleTrait),
            find.byKey(BarreCommandesTelephone.clePlus),
            _quitter,
          ]) {
            expect(f.hitTestable(), findsOneWidget);
            // Entiere a l'ecran, jamais coupee.
            final Rect r = tester.getRect(f);
            expect(r.top, greaterThanOrEqualTo(0));
            expect(r.bottom, lessThanOrEqualTo(taille.height));
            final Size s = tester.getSize(f);
            expect(s.width, greaterThanOrEqualTo(48));
            expect(s.height, greaterThanOrEqualTo(48));
          }
          // La page prend sa place : le tableau en 16:9, sur toute la largeur
          // ou toute la hauteur libre.
          if (surface == Surface.tableau) {
            final Finder feuille = find.descendant(
              of: _page,
              matching: find.byType(AspectRatio),
            );
            if (feuille.evaluate().isNotEmpty) {
              final Size f = tester.getSize(feuille.first);
              expect(f.width / f.height, closeTo(16 / 9, 0.05));
            }
            expect(page.width, greaterThan(taille.width * 0.7));
          }
          if (!courte) return;
          // « Tout effacer » a suivi la couleur et l'epaisseur, sur la carte.
          expect(_outil('effacer'), findsNothing);
          await toucherCouche(tester, 'trait');
          expect(_outil('effacer').hitTestable(), findsOneWidget);
          expect(tester.getSize(_outil('effacer')).height, greaterThan(47));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('rien ne bouge : un outil, la carte du trait, « Plus »', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[2];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.coran,
      ecrire: false,
    );
    final Rect page = tester.getRect(_page);
    void immobile() => expect(tester.getRect(_page), page);
    await tester.tap(_outil('stylet'));
    await tester.pumpAndSettle();
    expect(_etat(tester).styletArme, isTrue);
    immobile();
    // Retouche, l'outil se repose : la page se lit de nouveau.
    await tester.tap(_outil('stylet'));
    await tester.pumpAndSettle();
    expect(_etat(tester).styletArme, isFalse);
    immobile();
    await toucherCouche(tester, 'trait');
    expect(_carte, findsOneWidget);
    immobile();
    await tester.tapAt(
      tester.getRect(find.byKey(cleVoileMenuCouche)).centerLeft +
          const Offset(8, 0),
    );
    await tester.pumpAndSettle();
    expect(_carte, findsNothing);
    await toucherCouche(tester, 'plus');
    immobile();
    expect(tester.takeException(), isNull);
  });

  testWidgets('la carte du trait se referme apres un choix, et trace', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[0];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
    );
    await tester.tap(_outil('gomme'));
    await tester.pumpAndSettle();
    await toucherCouche(tester, 'trait');
    await tester.tap(find.byKey(const ValueKey<String>('barre-couleur-bleu')));
    await tester.pumpAndSettle();
    expect(_carte, findsNothing);
    expect(_etat(tester).couleur, CouleurFranche.bleu);
    expect(_etat(tester).outilTrait, OutilTrait.stylet);
    await toucherCouche(tester, 'trait');
    await tester.tap(find.text(t.salle.seance.ecriture.epaisse));
    await tester.pumpAndSettle();
    expect(_carte, findsNothing);
    expect(_etat(tester).epaisseur, EpaisseurTrait.epaisse);
  });

  testWidgets('« Plus » ouvert, l ecriture s efface ; toucher la page le '
      'referme sans y laisser un trait', (WidgetTester tester) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[1];
    final FauxMoteurSalle moteur = await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
    );
    await toucherCouche(tester, 'plus');
    expect(_menu, findsOneWidget);
    expect(_ecriture, findsNothing);
    // Aucun outil redit dans le menu.
    expect(find.byKey(TiroirCommandesTelephone.cleOnglets), findsNothing);
    final int avant = moteur.donneesPubliees.length;
    final Rect page = tester.getRect(_page);
    await tester.tapAt(page.centerRight - const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(_ecriture, findsOneWidget);
    expect(moteur.donneesPubliees.length, avant);
    // Fermer le tableau : sa case, dans la bande de l'appel.
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await tester.pumpAndSettle();
    expect(salleMontee(tester).vue.tableauOuvert, isFalse);
  });

  testWidgets('le Pointeur en main a sa case, et se repose d un toucher', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[0];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.coran,
      ecrire: false,
    );
    final double micro = tester
        .getRect(find.byKey(BarreCommandesTelephone.clePlus))
        .top;
    expect(find.byKey(BarreCommandesTelephone.clePointeur), findsNothing);
    await toucherCouche(tester, 'pointeur');
    final Finder pointeur = find.byKey(BarreCommandesTelephone.clePointeur);
    expect(pointeur.hitTestable(), findsOneWidget);
    // Rien n'a glisse.
    expect(
      tester.getRect(find.byKey(BarreCommandesTelephone.clePlus)).top,
      micro,
    );
    await tester.tap(pointeur);
    await tester.pumpAndSettle();
    expect(_etat(tester).outilActif, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le temps, en petit dans la bande, se deplie au toucher', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[0];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
    );
    final Rect temps = tester.getRect(find.byKey(ZoneChrono.cle));
    expect(temps.overlaps(tester.getRect(_page)), isFalse);
    await toucherCouche(tester, 'temps');
    expect(find.byKey(DynamiqueChrono.cleDepliee), findsOneWidget);
    expect(
      tester.getRect(find.byKey(DynamiqueChrono.cleDepliee)).right,
      lessThanOrEqualTo(taille.width),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('l eleve qui recite a sa petite image hors de la page', (
    WidgetTester tester,
  ) async {
    for (final (Size taille, EdgeInsets zone) in taillesCouchees) {
      await ouvrirCouchee(
        tester,
        taille: taille,
        zone: zone,
        surface: Surface.coran,
        ecrire: false,
      );
      final double plus = tester
          .getRect(find.byKey(BarreCommandesTelephone.clePlus))
          .top;
      final SalleSeance salle = salleMontee(tester);
      salle.actions.onChoisirPourReciter!(salle.vue.eleves.first);
      await tester.pumpAndSettle();
      final Finder cadre = find.byKey(cleRecitantBande);
      expect(cadre, findsOneWidget);
      expect(tester.getRect(cadre).overlaps(tester.getRect(_page)), isFalse);
      expect(
        tester.getRect(find.byKey(BarreCommandesTelephone.clePlus)).top,
        plus,
      );
      // Sa case prise, le Tableau reste a deux touchers, en tete de « Plus ».
      const Key tableau = ValueKey<String>('bouton-tableau');
      expect(find.byKey(tableau), findsNothing);
      await toucherCouche(tester, 'plus');
      expect(
        find.descendant(of: _menu, matching: find.byKey(tableau)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('la derniere minute se dit en haut de la page ; la fin, le temps '
      'de la lire', (WidgetTester tester) async {
    for (final (Size taille, _) in taillesCouchees) {
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: coupureDemo.subtract(const Duration(seconds: 40)),
        taille: taille,
        seul: false,
      );
      salleMontee(tester).actions.onTableau!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      final Finder temps = find.byKey(ZoneChrono.cle);
      final double plus = tester
          .getRect(find.byKey(BarreCommandesTelephone.clePlus))
          .top;
      expect(tester.getRect(temps).overlaps(tester.getRect(_appel)), isFalse);
      expect(tester.getSize(temps).width, greaterThan(200));
      // Le compte expire : il reste.
      await avancer(tester, salle, AppMouvement.alerteChrono);
      expect(tester.getSize(temps).width, greaterThan(200));
      expect(
        tester.getRect(find.byKey(BarreCommandesTelephone.clePlus)).top,
        plus,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
    // L'avertissement des cinq minutes : dit, puis le tableau se libere.
    final SalleFin salle = await monterFin(
      tester,
      personne: enseignantFin,
      maintenant: finDemo.subtract(const Duration(minutes: 4, seconds: 59)),
      taille: taillesCouchees[2].$1,
      seul: false,
    );
    salleMontee(tester).actions.onTableau!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await avancer(tester, salle, AppMouvement.alerteChrono);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(find.byKey(ZoneChrono.cle)).width, 48);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('« Tout effacer » s annule, « Quitter » se confirme : un doigt a '
      'cote ne perd rien', (WidgetTester tester) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[0];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
    );
    await _tracer(tester);
    expect(_traits(tester), 1);
    await tester.tap(_outil('effacer'));
    await tester.pumpAndSettle();
    expect(_traits(tester), 0);
    await tester.tap(_outil('annuler'));
    await tester.pumpAndSettle();
    expect(_traits(tester), 1);
    await tester.tap(_quitter);
    await tester.pumpAndSettle();
    expect(find.text(t.salle.sortie.question), findsOneWidget);
    expect(find.byType(SalleSeance), findsOneWidget);
  });

  testWidgets('tourner le telephone ne perd rien : un trait en cours, « Plus » '
      'ouvert, la carte du trait', (WidgetTester tester) async {
    final (Size taille, EdgeInsets _) = taillesCouchees[2];
    await ouvrirCouchee(tester, taille: taille, surface: Surface.tableau);
    Future<void> tourner(Size s) async {
      tester.view.physicalSize = s;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Le trait commence couche, finit debout.
    final TestGesture doigt = await tester.startGesture(
      tester.getCenter(_page),
    );
    for (int i = 0; i < 6; i++) {
      await doigt.moveBy(const Offset(6, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tourner(taille.flipped);
    for (int i = 0; i < 6; i++) {
      await doigt.moveBy(const Offset(-6, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await doigt.up();
    await tester.pumpAndSettle();
    expect(_traits(tester), 1);
    await tourner(taille);
    await tester.pumpAndSettle();
    expect(_traits(tester), 1);
    // La carte du trait : la couleur choisie avant de tourner reste.
    await toucherCouche(tester, 'trait');
    await tester.tap(find.byKey(const ValueKey<String>('barre-couleur-rose')));
    await tester.pumpAndSettle();
    await toucherCouche(tester, 'trait');
    await tourner(taille.flipped);
    await tourner(taille);
    await tester.pumpAndSettle();
    expect(_etat(tester).couleur, CouleurFranche.rose);
    expect(_etat(tester).styletArme, isTrue);
    expect(_carte, findsOneWidget);
    await tester.tapAt(
      tester.getRect(find.byKey(cleVoileMenuCouche)).centerLeft +
          const Offset(8, 0),
    );
    await tester.pumpAndSettle();
    // « Plus » reste ouvert.
    await toucherCouche(tester, 'plus');
    await tourner(taille.flipped);
    await tester.pumpAndSettle();
    expect(_menu, findsOneWidget);
    await tourner(taille);
    await tester.pumpAndSettle();
    expect(_menu, findsOneWidget);
    expect(_traits(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un message qui arrive pendant un trait ne le prend pas, et '
      'libere la page une fois lu', (WidgetTester tester) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[1];
    final FauxMoteurSalle moteur = await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
      camera: false,
    );
    moteur.erreurCamera = StateError('NotReadableError');
    final Rect page = tester.getRect(_page);
    final Offset haut = page.topCenter + const Offset(0, 24);
    final TestGesture doigt = await tester.startGesture(haut);
    await doigt.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 16));
    salleMontee(tester).actions.onCamera!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final Finder message = find.byWidget(
      PorteeMediaSalle.de(tester.element(_page))!.alerte!,
    );
    expect(message, findsOneWidget);
    for (int i = 0; i < 6; i++) {
      await doigt.moveBy(const Offset(6, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await doigt.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_traits(tester), 1);
    expect(tester.getRect(_page), page);
    await tester.pump(AppMouvement.alerteChrono);
    await tester.pump(const Duration(milliseconds: 300));
    await _tracer(tester, depuis: haut);
    expect(_traits(tester), 2);
  });

  testWidgets('camera refusee deux fois : le second essai redit le message', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesCouchees[1];
    final FauxMoteurSalle moteur = await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
      camera: false,
    );
    moteur.erreurCamera = StateError('NotAllowedError');
    Finder message() =>
        find.byWidget(PorteeMediaSalle.de(tester.element(_page))!.alerte!);
    for (int essai = 0; essai < 3; essai++) {
      salleMontee(tester).actions.onCamera!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(message(), findsOneWidget, reason: 'essai $essai');
      await tester.pump(AppMouvement.alerteChrono);
      await tester.pump(const Duration(milliseconds: 300));
      expect(message(), findsNothing, reason: 'essai $essai, une fois lu');
    }
    // Un essai pendant que le message est la : le temps de lire repart.
    salleMontee(tester).actions.onCamera!();
    await tester.pump(const Duration(seconds: 5));
    salleMontee(tester).actions.onCamera!();
    await tester.pump(const Duration(seconds: 5));
    expect(message(), findsOneWidget);
    await tester.pump(AppMouvement.alerteChrono);
  });

  testWidgets(
    '« X recite » se dit a cote de la bande : le micro et le reste de '
    'l appel se touchent',
    (WidgetTester tester) async {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        for (final (Size taille, EdgeInsets zone) in <(Size, EdgeInsets)>[
          ...taillesCouchees,
          ...taillesCourtes,
        ]) {
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: Surface.coran,
            ecrire: false,
          );
          final Rect appel = tester.getRect(_appel);
          final SalleSeance salle = salleMontee(tester);
          salle.actions.onChoisirPourReciter!(salle.vue.eleves.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          final Finder annonce = find.byKey(DynamiqueChrono.cleAlerte);
          expect(annonce, findsOneWidget);
          final Rect r = tester.getRect(find.byKey(DynamiqueChrono.cleDepliee));
          expect(r.overlaps(appel), isFalse, reason: '$taille $langue');
          // « Visite de controle possible. » reste lisible.
          expect(
            r.overlaps(tester.getRect(find.byKey(cleLigneMentionSalle))),
            isFalse,
          );
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(taille.width));
          final Finder micro = find.descendant(
            of: _appel,
            matching: find.byType(DockSeance),
          );
          expect(micro.first.hitTestable(), findsOneWidget);
          expect(_quitter.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 10));
        }
      }
    },
  );

  testWidgets('moins de 320 de haut : « Tout effacer » sur la carte efface et '
      's annule ; le Pointeur se repose dans « Plus »', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesCourtes[2];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.tableau,
    );
    await _tracer(tester);
    await _tracer(tester);
    expect(_traits(tester), 2);
    await toucherCouche(tester, 'trait');
    await tester.ensureVisible(_outil('effacer'));
    await tester.pumpAndSettle();
    await tester.tap(_outil('effacer'));
    await tester.pumpAndSettle();
    expect(_carte, findsNothing);
    expect(_traits(tester), 0);
    await tester.tap(_outil('annuler'));
    await tester.pumpAndSettle();
    expect(_traits(tester), 2);
    await toucherCouche(tester, 'pointeur');
    expect(_etat(tester).outilActif, OutilDock.pointeur);
    await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
    await tester.pumpAndSettle();
    final Finder ligne = find.byKey(BarreCommandesTelephone.clePointeur);
    await tester.ensureVisible(ligne);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Switch>(
            find.descendant(of: ligne, matching: find.byType(Switch)),
          )
          .value,
      isTrue,
    );
    await tester.tap(find.descendant(of: ligne, matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(_etat(tester).outilActif, isNull);
    expect(_menu, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la ligne permanente ne touche ni la page ni les bandes', (
    WidgetTester tester,
  ) async {
    for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.fr]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      for (final (Size taille, EdgeInsets zone) in taillesCouchees) {
        final FauxMoteurSalle moteur = await ouvrirCouchee(
          tester,
          taille: taille,
          zone: zone,
          surface: Surface.tableau,
          echelle: 2,
        );
        // Le reseau faible se dit sur la meme ligne que la mention.
        moteur.publierQualite(QualiteLien.mediocre);
        await tester.pumpAndSettle();
        final Rect ligne = tester.getRect(find.byKey(cleLigneMentionSalle));
        for (final Finder f in <Finder>[_page, _appel, _ecriture]) {
          expect(ligne.overlaps(tester.getRect(f)), isFalse);
        }
        final Finder contenu = find.byKey(LigneEtatSalle.cle);
        expect(contenu, findsOneWidget);
        expect(
          ligne.inflate(0.5).contains(tester.getRect(contenu).topLeft),
          isTrue,
        );
        expect(
          ligne.inflate(0.5).contains(tester.getRect(contenu).bottomRight),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    }
  });

  testWidgets('un telephone couche, jamais une tablette ni un ordinateur', (
    WidgetTester tester,
  ) async {
    for (final (Size taille, bool couche) in const <(Size, bool)>[
      (Size(568, 320), true),
      (Size(844, 390), true),
      (Size(998, 448), true),
      (Size(390, 844), false),
      (Size(768, 1024), false),
      (Size(1024, 768), false),
      (Size(960, 600), false),
      (Size(1280, 460), false),
    ]) {
      bool? vu;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: taille),
          child: Builder(
            builder: (BuildContext context) {
              vu = telephoneCouche(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(vu, couche, reason: '$taille');
    }
  });
}
