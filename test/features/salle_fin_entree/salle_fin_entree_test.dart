// SALLE-FIN-ET-ENTREE (directeur, 15/12/2026, essai reel au telephone) :
//
// 1. Entre la fin prevue et la coupure (fin + depassement regle par la
//    direction), le micro, la camera et Quitter restent, seul ou non ; a la
//    coupure, la salle se quitte d'elle-meme et l'ecran de fin s'affiche.
// 2. Un toucher sur la salle cache tout de suite l'ile et les commandes (sans
//    attendre le delai) ; un autre toucher les ramene. Sur la scene aussi.
// 3. L'avant-salle de la salle deja ouverte : niveau du micro, interrupteurs
//    micro et camera, cote avant / arriere sur telephone ; jamais d'entree
//    sans le toucher de « Rejoindre la salle ».
//
// Tout se joue dans la VRAIE `SallePage`, horloge simulee pour la fin.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart'
    show FinSeanceEnseignant;
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/fin_1d.dart';
import '../../support/harnais.dart';
import '../../support/scene_salle.dart';

const Key _micro = ValueKey<String>('bouton-micro');

/// Vrai quand l'ile (la capsule de l'enseignant au telephone) est visible.
bool _ileVisible(WidgetTester tester) {
  final Finder ile = find.byType(CapsuleVideoTelephone);
  if (ile.evaluate().isEmpty) return false;
  bool visible = true;
  ile.evaluate().first.visitAncestorElements((Element a) {
    if (a.widget is AnimatedOpacity) {
      visible = (a.widget as AnimatedOpacity).opacity > 0;
      return false;
    }
    return true;
  });
  return visible;
}

/// Monte la VRAIE salle, arrivee depuis « Rejoindre la salle » (la route
/// `/salle` passe `verifierAvantEntree`).
Future<FauxMoteurSalle> monterArrivee(
  WidgetTester tester, {
  required String role,
  required FauxEssaiMateriel essai,
  Size taille = const Size(390, 844),
}) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: seanceScene, verifierAvantEntree: true),
      surcharges: <Override>[...surchargesScene(role, moteur, essai: essai)],
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
  return moteur;
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('1. fin prevue, depassement, coupure', () {
    for (final PersonneFin p in <PersonneFin>[enseignantFin, adulteFin]) {
      for (final bool seul in <bool>[true, false]) {
        testWidgets('${p.nom}${seul ? ' seul' : ''} : a la fin + 6 min, micro, '
            'camera et Quitter restent', (WidgetTester tester) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: finDemo.add(const Duration(minutes: 6)),
            seul: seul,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byKey(_micro), findsWidgets);
          // La camera de l'eleve suit son droit (cameraAutorisee) ; celle de
          // l'enseignant est toujours la.
          if (p.role == 'teacher') {
            expect(
              find.byWidgetPredicate(
                (Widget w) =>
                    w is Icon &&
                    (w.icon == AppIcons.camera.repos ||
                        w.icon == AppIcons.cameraCoupee.repos),
              ),
              findsWidgets,
            );
          }
          // Quitter (son nom lu, quelle que soit l'icone du role).
          expect(find.bySemanticsLabel(t.salle.seance.sortir), findsWidgets);
        });
      }
    }

    testWidgets('enseignant seul : a la coupure, la salle se quitte '
        'd elle-meme et son ecran de fin s affiche', (
      WidgetTester tester,
    ) async {
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: coupureDemo.subtract(const Duration(seconds: 3)),
      );
      expect(find.byKey(_micro), findsWidgets);
      await avancer(
        tester,
        salle,
        const Duration(seconds: 3) +
            margeCoupureLocale +
            const Duration(seconds: 1),
      );
      expect(find.byType(FinSeanceEnseignant), findsOneWidget);
      expect(find.byKey(_micro), findsNothing);
    });
  });

  group('2. un toucher cache l ile et les commandes tout de suite', () {
    testWidgets('enseignant 390, page partagee : un toucher les cache bien '
        'avant le delai, un autre les ramene', (WidgetTester tester) async {
      await monterScene(tester, role: 'teacher', microMoi: true);
      expect(commandesVisibles(tester), isTrue);
      expect(_ileVisible(tester), isTrue);
      await tester.tapAt(const Offset(195, 450));
      // Bien moins que le masquage automatique (AppMouvement.masquageSalle).
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        const Duration(milliseconds: 250) < AppMouvement.masquageSalle,
        isTrue,
      );
      expect(commandesVisibles(tester), isFalse);
      expect(_ileVisible(tester), isFalse);
      await tester.tapAt(const Offset(195, 450));
      await tester.pump(const Duration(milliseconds: 250));
      expect(commandesVisibles(tester), isTrue);
      expect(_ileVisible(tester), isTrue);
    });

    testWidgets('enseignant 390, seul apres la fin (scene) : l ile part avec '
        'les commandes', (WidgetTester tester) async {
      await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: finDemo.add(const Duration(minutes: 6)),
      );
      expect(_ileVisible(tester), isTrue);
      await tester.tapAt(const Offset(195, 560));
      await tester.pump(const Duration(milliseconds: 250));
      expect(commandesVisibles(tester), isFalse);
      expect(_ileVisible(tester), isFalse);
    });
  });

  group('3. avant-salle de la salle ouverte', () {
    for (final String role in <String>['teacher', 'student']) {
      testWidgets('$role 390 (Android) : micro, camera, cote avant / arriere, '
          'et aucune entree sans toucher', (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          final FauxEssaiMateriel essai = FauxEssaiMateriel(
            liste: const <AppareilEssai>[
              AppareilEssai(id: 'cam', libelle: 'camera', camera: true),
              AppareilEssai(id: 'mic', libelle: 'micro', camera: false),
            ],
          );
          final FauxMoteurSalle moteur = await monterArrivee(
            tester,
            role: role,
            essai: essai,
          );
          // Le temps passe : rien n'entre seul.
          for (int i = 0; i < 10; i++) {
            await tester.pump(const Duration(seconds: 1));
          }
          expect(moteur.entrees, isEmpty);
          expect(
            find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('avant-salle-micro-phrase')),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('avant-salle-interrupteur-micro'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('avant-salle-interrupteur-camera'),
            ),
            findsOneWidget,
          );
          expect(find.text(t.avantSalle.changerCamera), findsOneWidget);
          // Le toucher, et lui seul, fait entrer.
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(seconds: 1));
          expect(moteur.entrees, hasLength(1));
          await tester.pumpWidget(const SizedBox());
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    testWidgets('« Retour » quitte l avant-salle sans entrer', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterArrivee(
        tester,
        role: 'teacher',
        essai: FauxEssaiMateriel(),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(
        find.byKey(const ValueKey<String>('avant-salle-retour')),
        findsOneWidget,
      );
      expect(moteur.entrees, isEmpty);
    });
  });
}
