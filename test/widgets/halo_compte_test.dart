// NAV-REFONTE, etape 2a (decisions du directeur du 09/11/2026) : le halo du
// cercle Compte (urgent, a lire), sa source unique (la liste de la cloche),
// la feuille « En ce moment », le mouvement reduit et la tuile du Mode
// Accessibilite.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/notifications/non_lues.dart';

import '../support/harnais.dart';

NotificationTuteur _notif(
  String id, {
  NiveauAttention niveau = NiveauAttention.information,
  bool lue = false,
  bool geste = false,
  String? destination,
}) => NotificationTuteur(
  id: id,
  titre: 'Titre $id',
  date: DateTime.utc(2026, 11, 9),
  niveau: niveau,
  lue: lue,
  gesteEnAttente: geste,
  destination: destination,
  texte: 'Texte $id',
);

EtatHaloCompte? _halo(List<NotificationTuteur>? liste, {String? cloche}) =>
    haloDepuisNotifications(
      liste == null
          ? const AsyncLoading<List<NotificationTuteur>>()
          : AsyncData<List<NotificationTuteur>>(liste),
      cheminNotifications: cloche ?? Routes.tuteurNotifications,
    );

Widget _barre({
  required EtatHaloCompte? halo,
  void Function(String chemin)? onAller,
  void Function(EtatHaloCompte halo)? onHaloTouche,
  InterfaceMode mode = InterfaceMode.standard,
  bool reduit = false,
  int indexActif = 0,
  Stream<bool>? reseau,
}) => hote(
  Builder(
    builder: (BuildContext contexte) => MediaQuery(
      data: MediaQuery.of(contexte).copyWith(disableAnimations: reduit),
      child: NavShell(
        destinations: destinationsPour(role: AppRole.guardian, mode: mode),
        indexActif: indexActif,
        onAller: onAller ?? (_) {},
        halo: halo,
        onHaloTouche: onHaloTouche,
        child: const PageShell(child: SizedBox(key: Key('contenu'))),
      ),
    ),
  ),
  surcharges: <Override>[
    sansPersonneConnectee(),
    if (reseau != null) horsLigneProvider.overrideWith((Ref _) => reseau),
  ],
  mode: mode,
);

void _vue(WidgetTester tester, Size taille, {double texte = 1}) {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = texte;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  group('haloDepuisNotifications : la meme liste que la cloche', () {
    test('aucune liste connue, ou aucun centre : aucun halo', () {
      expect(_halo(null), isNull);
      expect(
        haloDepuisNotifications(
          AsyncData<List<NotificationTuteur>>(<NotificationTuteur>[
            _notif('a'),
          ]),
          cheminNotifications: null,
        ),
        isNull,
      );
      expect(_halo(<NotificationTuteur>[]), isNull);
      expect(_halo(<NotificationTuteur>[_notif('a', lue: true)]), isNull);
    });

    test('des non-lus : Nouveau, qui ouvre les notifications', () {
      final EtatHaloCompte? h = _halo(<NotificationTuteur>[
        _notif('a'),
        _notif('b'),
        _notif('c', lue: true),
      ]);
      expect(h?.nature, NatureHalo.nouveau);
      expect(h?.nombre, 2);
      expect(h?.chemin, Routes.tuteurNotifications);
      expect(h?.titre, t.nav.halo.nouveauTitre(n: 2, nombre: 2));
    });

    test('une urgence non lue l emporte, et ouvre sa destination', () {
      final EtatHaloCompte? h = _halo(<NotificationTuteur>[
        _notif('a'),
        _notif(
          'u',
          niveau: NiveauAttention.urgent,
          destination: Routes.tuteurFoyer,
        ),
      ]);
      expect(h?.nature, NatureHalo.urgent);
      expect(h?.titre, 'Titre u');
      expect(h?.detail, 'Texte u');
      expect(h?.chemin, Routes.tuteurFoyer);
    });

    test('une urgence lue reste tant que son geste attend ; sans geste, '
        'elle s efface', () {
      expect(
        _halo(<NotificationTuteur>[
          _notif('u', niveau: NiveauAttention.urgent, lue: true, geste: true),
        ])?.nature,
        NatureHalo.urgent,
      );
      expect(
        _halo(<NotificationTuteur>[
          _notif('u', niveau: NiveauAttention.urgent, lue: true),
        ]),
        isNull,
      );
    });

    test('« Nouveau » vu s eteint ; une nouvelle notification le rallume', () {
      final List<NotificationTuteur> deux = <NotificationTuteur>[
        _notif('a'),
        _notif('b'),
      ];
      final EtatHaloCompte? avant = _halo(deux);
      expect(avant?.idsNonLus, <String>{'a', 'b'});
      EtatHaloCompte? vu(List<NotificationTuteur> l) => haloDepuisNotifications(
        AsyncData<List<NotificationTuteur>>(l),
        cheminNotifications: Routes.tuteurNotifications,
        vues: avant!.idsNonLus,
      );
      expect(vu(deux), isNull);
      expect(vu(<NotificationTuteur>[...deux, _notif('c')])?.nombre, 3);
      // Urgent ne s'eteint jamais pour avoir ete vu.
      expect(
        haloDepuisNotifications(
          AsyncData<List<NotificationTuteur>>(<NotificationTuteur>[
            _notif('u', niveau: NiveauAttention.urgent),
          ]),
          cheminNotifications: Routes.tuteurNotifications,
          vues: <String>{'u'},
        )?.nature,
        NatureHalo.urgent,
      );
    });

    test('une urgence sans destination ouvre le centre de notifications', () {
      expect(
        _halo(<NotificationTuteur>[_notif('u', niveau: NiveauAttention.urgent)])
            ?.chemin,
        Routes.tuteurNotifications,
      );
    });
  });

  group('le cercle Compte avec un halo', () {
    final EtatHaloCompte nouveau = EtatHaloCompte.nouveau(
      nombre: 2,
      chemin: Routes.tuteurNotifications,
    );
    final EtatHaloCompte urgent = EtatHaloCompte.urgent(
      titre: 'Remplacement a confirmer',
      detail: 'Classe de tajwid, 18 h',
      chemin: Routes.tuteurFoyer,
    );

    testWidgets('le nom lu dit l etat ; la lumiere tourne puis reste en '
        'lueur fixe, pastille posee', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: urgent));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.bySemanticsLabel(
          t.nav.halo.urgentNom(compte: t.nav.tuteur.compte),
        ),
        findsOneWidget,
      );
      expect(find.byKey(HaloCompte.lumiereKey), findsOneWidget);
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(HaloCompte.lumiereKey), findsNothing);
      expect(find.byKey(HaloCompte.lueurKey), findsOneWidget);
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // C7-BUGS 3 (directeur, 01/12/2026 : « la bordure du cercle de profil se
    // met sur l'icone ») : deux points de couleur au moins entre le cerclage
    // et l'icone, et la pastille posee sur le bord du cercle, pas dedans.
    testWidgets('C7-BUGS 3 : le cerclage ne touche jamais l icone, la pastille '
        'deborde du cercle', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: nouveau, reduit: true));
      await tester.pump();
      final Finder pastille = find.byKey(HaloCompte.pastilleKey);
      final Rect boite = tester.getRect(pastille);
      final Rect icone = tester.getRect(
        find.descendant(of: pastille, matching: find.byType(Icon)),
      );
      final Rect disque = boite.deflate(HaloCompte.epaisseurCerclage);
      // L'icone, carree, tient dans le disque de couleur avec 3 de marge.
      expect(icone.width, lessThanOrEqualTo(disque.width - 2 * 3));
      expect(disque.center.dx, closeTo(icone.center.dx, 0.5));
      expect(disque.center.dy, closeTo(icone.center.dy, 0.5));
      final Rect cercle = tester.getRect(find.byType(HaloCompte).first);
      expect(boite.bottom, greaterThan(cercle.bottom));
      // COHERENCE-VISUELLE (directeur, 11/12/2026) : la pastille est au
      // premier plan, hors du liseré de la photo (une decoration de premier
      // plan qui la coupait en deux) et hors de tout decoupage.
      expect(
        find.ancestor(
          of: pastille,
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is DecoratedBox &&
                w.position == DecorationPosition.foreground,
          ),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(of: pastille, matching: find.byType(ClipOval)),
        findsNothing,
      );
    });

    testWidgets('COHERENCE-VISUELLE : sans evenement, l engrenage en '
        'pastille ; un evenement prend sa place', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: null, reduit: true));
      await tester.pump();
      expect(find.byKey(HaloCompte.pastilleReglagesKey), findsOneWidget);
      expect(find.byKey(HaloCompte.pastilleKey), findsNothing);
      await tester.pumpWidget(_barre(halo: nouveau, reduit: true));
      await tester.pump();
      expect(find.byKey(HaloCompte.pastilleReglagesKey), findsNothing);
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
    });

    testWidgets('FIN-01 : hors ligne, l engrenage devient l icone hors ligne '
        'et revient avec le reseau', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      IconData icone() => tester
          .widget<Icon>(
            find.descendant(
              of: find.byKey(HaloCompte.pastilleReglagesKey),
              matching: find.byType(Icon),
            ),
          )
          .icon!;
      final StreamController<bool> reseau = StreamController<bool>();
      addTearDown(reseau.close);
      await tester.pumpWidget(
        _barre(halo: null, reduit: true, reseau: reseau.stream),
      );
      reseau.add(true);
      await tester.pump();
      await tester.pump();
      expect(icone(), AppIcons.horsLigne.actif);
      reseau.add(false);
      await tester.pump();
      await tester.pump();
      expect(icone(), AppIcons.reglages.actif);
      reseau.add(true);
      await tester.pump();
      await tester.pump();
      // Un evenement prime sur la coupure.
      await tester.pumpWidget(
        _barre(halo: nouveau, reduit: true, reseau: reseau.stream),
      );
      await tester.pump();
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
      expect(find.byKey(HaloCompte.pastilleReglagesKey), findsNothing);
    });

    testWidgets('mouvement reduit : la lueur fixe d emblee, aucune rotation', (
      WidgetTester tester,
    ) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: nouveau, reduit: true));
      await tester.pump();
      expect(find.byKey(HaloCompte.lumiereKey), findsNothing);
      expect(find.byKey(HaloCompte.lueurKey), findsOneWidget);
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
    });

    // Arbitrage du pilote du 03/12 (C7-BUGS 3) : deux nouveautes menent a la
    // meme page ; un seul toucher y va, sans feuille d'une seule ligne.
    testWidgets('412, au toucher : deux nouveautes, tout droit a leur chemin, '
        'sans feuille', (WidgetTester tester) async {
      _vue(tester, const Size(412, 915));
      String? alle;
      await tester.pumpWidget(
        _barre(halo: nouveau, onAller: (String c) => alle = c),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsLabel(
          t.nav.halo.nouveauNom(n: 2, compte: t.nav.tuteur.compte, nombre: 2),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.nav.halo.enCeMoment), findsNothing);
      expect(alle, Routes.tuteurNotifications);
    });

    // La feuille « En ce moment » elle-meme : ses deux lignes menent chacune
    // a leur page, jamais une impasse.
    testWidgets('la feuille « En ce moment » : « Lire » et « Mon compte » '
        'menent a leur page', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      final List<String> allers = <String>[];
      await tester.pumpWidget(_barre(halo: nouveau));
      await tester.pumpAndSettle();
      for (final String ligne in <String>[
        t.nav.halo.lire,
        t.nav.halo.monCompte,
      ]) {
        unawaited(
          ouvrirFeuilleEnCeMoment(
            tester.element(find.byType(NavShell)),
            etat: nouveau,
            cheminCompte: Routes.tuteurCompte,
            onAller: allers.add,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.nav.halo.enCeMoment), findsOneWidget);
        await tester.tap(find.text(ligne));
        await tester.pumpAndSettle();
        expect(find.text(t.nav.halo.enCeMoment), findsNothing);
      }
      expect(allers, <String>[Routes.tuteurNotifications, Routes.tuteurCompte]);
    });

    // Arbitrage du pilote du 03/12 (C7-BUGS 3) : une alerte urgente reste
    // allumee ; le cercle a deux destinations reelles, l'alerte et le Compte.
    // La feuille montre deux lignes, l'alerte d'abord, et chacune y mene.
    for (final bool versCompte in <bool>[false, true]) {
      testWidgets(
        '412, alerte allumee : la feuille a deux lignes, '
        '${versCompte ? '« Mon compte » mene au Compte' : 'l alerte mene a l alerte'}',
        (WidgetTester tester) async {
          _vue(tester, const Size(412, 915));
          String? alle;
          await tester.pumpWidget(
            _barre(halo: urgent, onAller: (String c) => alle = c),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.bySemanticsLabel(
              t.nav.halo.urgentNom(compte: t.nav.tuteur.compte),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(t.nav.halo.enCeMoment), findsOneWidget);
          final Finder alerte = find.text(t.nav.halo.ouvrirAlerte);
          final Finder compte = find.text(t.nav.halo.monCompte);
          expect(alerte, findsOneWidget);
          expect(compte, findsOneWidget);
          expect(
            tester.getTopLeft(alerte).dy,
            lessThan(tester.getTopLeft(compte).dy),
          );
          expect(alle, isNull);
          await tester.tap(versCompte ? compte : alerte);
          await tester.pumpAndSettle();
          expect(find.text(t.nav.halo.enCeMoment), findsNothing);
          expect(alle, versCompte ? Routes.tuteurCompte : Routes.tuteurFoyer);
        },
      );
    }

    // Arbitrage du pilote du 03/12 (C7-BUGS 3, suite) : la salle ouverte
    // reste allumee toute la seance, comme l'alerte. La feuille montre deux
    // lignes, « Rejoindre la salle » d'abord, et chacune y mene : le geste
    // de l'ecran pour la salle, le Compte pour « Mon compte ».
    for (final bool versCompte in <bool>[false, true]) {
      testWidgets(
        '412, salle ouverte : la feuille a deux lignes, la salle '
        'd abord, ${versCompte ? '« Mon compte » mene au Compte' : 'la salle fait le geste d entrer'}',
        (WidgetTester tester) async {
          _vue(tester, const Size(412, 915));
          int gestes = 0;
          String? alle;
          final EtatHaloCompte salle = EtatHaloCompte.salle(
            action: t.classe.seance.rejoindreAvec(prenom: 'Yasmine'),
            chemin: Routes.tuteurFoyer,
            agir: (BuildContext _) => gestes++,
          );
          await tester.pumpWidget(
            _barre(halo: salle, onAller: (String c) => alle = c),
          );
          await tester.pump();
          await tester.tap(
            find.bySemanticsLabel(
              t.nav.halo.salleNom(compte: t.nav.tuteur.compte),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(t.nav.halo.enCeMoment), findsOneWidget);
          final Finder entrer = find.text(
            t.classe.seance.rejoindreAvec(prenom: 'Yasmine'),
          );
          final Finder compte = find.text(t.nav.halo.monCompte);
          expect(entrer, findsOneWidget);
          expect(compte, findsOneWidget);
          expect(
            tester.getTopLeft(entrer).dy,
            lessThan(tester.getTopLeft(compte).dy),
          );
          expect(gestes, 0);
          expect(alle, isNull);
          await tester.tap(versCompte ? compte : entrer);
          await tester.pumpAndSettle();
          expect(find.text(t.nav.halo.enCeMoment), findsNothing);
          if (versCompte) {
            expect(alle, Routes.tuteurCompte);
            expect(gestes, 0);
          } else {
            expect(gestes, 1);
            expect(alle, isNull);
          }
        },
      );
    }

    testWidgets('sans halo : le toucher ouvre directement le Compte', (
      WidgetTester tester,
    ) async {
      _vue(tester, const Size(390, 844));
      String? alle;
      await tester.pumpWidget(
        _barre(halo: null, onAller: (String c) => alle = c),
      );
      await tester.pump();
      expect(find.byKey(HaloCompte.pastilleKey), findsNothing);
      await tester.tap(find.bySemanticsLabel(t.nav.tuteur.compte));
      await tester.pumpAndSettle();
      expect(alle, Routes.tuteurCompte);
      expect(find.text(t.nav.halo.enCeMoment), findsNothing);
    });

    for (final double texte in <double>[1, 2]) {
      testWidgets('Mode Accessibilite, 320, texte x$texte : la tuile porte '
          'la pastille et le mot d etat, rien ne deborde', (
        WidgetTester tester,
      ) async {
        _vue(tester, const Size(320, 700), texte: texte);
        await tester.pumpWidget(
          _barre(halo: nouveau, mode: InterfaceMode.enfant),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.nav.halo.nouveauMot), findsOneWidget);
        expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
        // La tuile n'est pas un cercle : aucune lumiere qui tourne.
        expect(find.byKey(HaloCompte.lumiereKey), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('persistance (arbitrage du garde-cap du 09/11/2026)', () {
    final EtatHaloCompte urgent = EtatHaloCompte.urgent(
      titre: 'Alerte',
      chemin: Routes.tuteurFoyer,
    );

    testWidgets('la lueur reste ; la rotation se rejoue quand un autre ecran '
        'apparait', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: urgent));
      await tester.pumpAndSettle();
      expect(find.byKey(HaloCompte.lueurKey), findsOneWidget);
      await tester.pumpWidget(_barre(halo: urgent, indexActif: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(HaloCompte.lumiereKey), findsOneWidget);
      // Jamais infinie : elle s'arrete, la lueur reste.
      await tester.pumpAndSettle();
      expect(find.byKey(HaloCompte.lumiereKey), findsNothing);
      expect(find.byKey(HaloCompte.lueurKey), findsOneWidget);
    });

    testWidgets('retour au premier plan : la rotation se rejoue', (
      WidgetTester tester,
    ) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: urgent));
      await tester.pumpAndSettle();
      expect(find.byKey(HaloCompte.lumiereKey), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(HaloCompte.lumiereKey), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('mouvement reduit : aucune rotation, meme au changement '
        'd ecran', (WidgetTester tester) async {
      _vue(tester, const Size(390, 844));
      await tester.pumpWidget(_barre(halo: urgent, reduit: true));
      await tester.pump();
      await tester.pumpWidget(
        _barre(halo: urgent, reduit: true, indexActif: 1),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(HaloCompte.lumiereKey), findsNothing);
      expect(find.byKey(HaloCompte.lueurKey), findsOneWidget);
    });

    testWidgets('toucher le cercle signale le halo a la coquille', (
      WidgetTester tester,
    ) async {
      _vue(tester, const Size(390, 844));
      EtatHaloCompte? touche;
      final EtatHaloCompte nouveau = EtatHaloCompte.nouveau(
        nombre: 1,
        chemin: Routes.tuteurNotifications,
        idsNonLus: const <String>{'a'},
      );
      await tester.pumpWidget(
        _barre(halo: nouveau, onHaloTouche: (EtatHaloCompte h) => touche = h),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsLabel(
          t.nav.halo.nouveauNom(n: 1, compte: t.nav.tuteur.compte, nombre: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(touche?.idsNonLus, <String>{'a'});
    });
  });
}
