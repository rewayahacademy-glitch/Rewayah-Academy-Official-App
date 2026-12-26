// La barre du telephone met 0,2 s a s'effacer : un bouton qu'on voit encore
// repond, et le toucher annule l'effacement (pilote, 25/12/2026). Tout a fait
// cachee, rien ne change : le premier toucher la ramene, sans rien actionner.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/mouvement/mouvement.dart';
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart';
import 'package:rewayah_academy/core/tc_outils/port_dock_hote.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/harnais.dart' show FauxMoteurSalle;
import '../../support/scene_salle.dart';

final Finder _plus = find.byKey(BarreCommandesTelephone.clePlus);
final Finder _menu = find.byKey(TiroirCommandesTelephone.cle);

/// Avance jusqu'au debut de l'effacement, puis de [apres].
Future<void> _attendreEffacement(WidgetTester tester, Duration apres) async {
  if (!commandesVisibles(tester)) {
    await ramenerCommandes(tester, const Offset(10, 120));
  }
  for (int i = 0; i < 100 && commandesVisibles(tester); i++) {
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(commandesVisibles(tester), isFalse);
  await tester.pump(apres);
}

ProviderContainer _conteneur(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(_plus), listen: false);

void main() {
  setUpAll(chargerPolicesDuDepot);

  // Couche, et debout pendant qu'il ecrit, la barre de l'enseignant est fixe,
  // hors de la page : elle ne s'efface jamais (directeur, 25/12/2026), rien
  // n'est donc a ramener.
  for (final (Size taille, List<OutilDock?> outils)
      in const <(Size, List<OutilDock?>)>[
        (
          Size(740, 360),
          <OutilDock?>[null, OutilDock.stylet, OutilDock.pointeur],
        ),
        (
          Size(844, 390),
          <OutilDock?>[null, OutilDock.stylet, OutilDock.pointeur],
        ),
        (Size(390, 844), <OutilDock?>[OutilDock.stylet]),
      ]) {
    for (final OutilDock? outil in outils) {
      testWidgets('enseignant, barre fixe ${taille.width.toInt()}, '
          '${outil?.name ?? 'sans outil'} : la barre reste, « Plus » s ouvre '
          'du premier coup et la page n est pas marquee', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await monterScene(
          tester,
          role: 'teacher',
          taille: taille,
        );
        if (outil != null) {
          _conteneur(tester)
              .read(etatOutilsProvider.notifier)
              .choisirOutil(outil);
        }
        await tester.pump(AppMouvement.masquageSalle * 3);
        await tester.pump(Mouvement.moyen * 2);
        expect(_plus.hitTestable(), findsOneWidget);
        final int avant = moteur.donneesPubliees.length;
        final TestGesture doigt = await tester.startGesture(
          tester.getCenter(_plus),
        );
        for (int i = 0; i < 6; i++) {
          await doigt.moveBy(const Offset(0, -2));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await doigt.up();
        await tester.pumpAndSettle();
        expect(moteur.donneesPubliees.length, avant);
        expect(_menu, findsOneWidget);
      });
    }
  }

  for (final (String nom, Size taille) in const <(String, Size)>[
    ('debout', Size(390, 844)),
  ]) {
    testWidgets('enseignant, $nom : « Plus » touche pendant l effacement '
        's ouvre du premier coup', (WidgetTester tester) async {
      await monterScene(tester, role: 'teacher', taille: taille);
      await _attendreEffacement(tester, const Duration(milliseconds: 50));
      await tester.tapAt(tester.getCenter(_plus));
      await tester.pumpAndSettle();
      expect(_menu, findsOneWidget);
      expect(commandesVisibles(tester), isTrue);
    });

    testWidgets('enseignant, $nom : barre tout a fait cachee, le premier '
        'toucher la ramene sans ouvrir « Plus »', (WidgetTester tester) async {
      await monterScene(tester, role: 'teacher', taille: taille);
      await _attendreEffacement(tester, Mouvement.moyen * 2);
      await ramenerCommandes(tester, tester.getCenter(_plus));
      expect(_menu, findsNothing);
    });

    for (final OutilDock outil in const <OutilDock>[OutilDock.pointeur]) {
      testWidgets('enseignant, $nom, ${outil.name} en main : le toucher sur '
          'la barre qui s efface ne marque pas la page', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await monterScene(
          tester,
          role: 'teacher',
          taille: taille,
        );
        final Offset ou = tester.getCenter(_plus);
        _conteneur(tester)
            .read(etatOutilsProvider.notifier)
            .choisirOutil(outil);
        await tester.pump();
        await _attendreEffacement(tester, const Duration(milliseconds: 50));
        final int avant = moteur.donneesPubliees.length;
        // Un doigt qui glisse un peu, comme un toucher presse.
        final TestGesture doigt = await tester.startGesture(ou);
        for (int i = 0; i < 6; i++) {
          await doigt.moveBy(const Offset(0, -2));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await doigt.up();
        await tester.pump(const Duration(milliseconds: 300));
        expect(moteur.donneesPubliees.length, avant);
        expect(commandesVisibles(tester), isTrue);
      });
    }
  }

  for (final (String nom, Size taille) in const <(String, Size)>[
    ('debout', Size(390, 844)),
    ('couche', Size(844, 390)),
  ]) {
    testWidgets('eleve, $nom : « Micro » touche pendant l effacement agit du '
        'premier coup ; cache, il n agit pas', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'student',
        taille: taille,
      );
      final Finder micro = find.byKey(const ValueKey<String>('bouton-micro'));
      await _attendreEffacement(tester, Mouvement.moyen * 2);
      final int avant = moteur.microDemande.length;
      await ramenerCommandes(tester, tester.getCenter(micro));
      expect(moteur.microDemande.length, avant);
      await _attendreEffacement(tester, const Duration(milliseconds: 50));
      await tester.tapAt(tester.getCenter(micro));
      await tester.pumpAndSettle();
      expect(moteur.microDemande.length, avant + 1);
    });
  }
}
