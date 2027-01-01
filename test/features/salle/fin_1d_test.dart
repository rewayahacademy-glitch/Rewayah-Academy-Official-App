// Apres la fin, aucune carte vide « pas encore arrive » ; l'enseignant va au
// cahier en un toucher. Chaque critere est joue dans la VRAIE salle
// (`SallePage`) avec l'enseignant, l'adulte et l'enfant, aux six tailles de la
// recette.
//
// Les tests ECHOUENT sur la salle d'avant : seul dans la salle apres la fin
// prevue, la scene disait encore « Votre eleve n'est pas encore arrive » (ou «
// Votre enseignant... »), et rien ne menait au cahier.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/scene_classe.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';

const Size t390 = Size(390, 844);
const Size t844 = Size(844, 390);
const Size t768 = Size(768, 1024);
const Size t1024 = Size(1024, 768);
const Size t1280 = Size(1280, 800);
const Size t1440 = Size(1440, 900);
const List<Size> toutes = <Size>[t390, t844, t768, t1024, t1280, t1440];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

/// Une minute apres la fin prevue, a plus de cinq minutes de la coupure.
final DateTime apresFin = finDemo.add(const Duration(minutes: 1));

/// Dix minutes avant la fin prevue.
final DateTime avantFin = finDemo.subtract(const Duration(minutes: 10));

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('F01 : apres la fin, aucune carte vide « pas encore arrive »', () {
    for (final PersonneFin p in personnesFin) {
      for (final Size taille in toutes) {
        testWidgets('${p.nom} ${_n(taille)} : seul apres la fin prevue, la '
            'scene dit la fin, plus « pas encore arrive »', (
          WidgetTester tester,
        ) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: apresFin,
            taille: taille,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byType(SceneClasse), findsOneWidget);
          // Plus personne n'est attendu.
          for (final String mot in <String>[
            t.salle.seulEleve,
            t.salle.seulEnseignant,
            t.salle.seulEnseignantTutoie,
            t.salle.seulEleveInterrompu,
          ]) {
            expect(find.text(mot), findsNothing, reason: mot);
          }
          // La scene dit ce qui reste a faire (une fois, dans la scene) : le
          // cahier pour l'enseignant, quitter la salle pour l'eleve.
          // Le tutoiement de l'enfant vient de l'age lu au serveur, pas de la
          // fenetre : l'une ou l'autre forme dit la meme chose.
          final List<String> titres = p.role == 'teacher'
              ? <String>[t.salle.apresFin.titreEnseignant]
              : <String>[
                  t.salle.apresFin.titreEleve,
                  t.salle.apresFin.titreEleveTutoie,
                ];
          expect(
            find.descendant(
              of: find.byType(SceneClasse),
              matching: find.byWidgetPredicate(
                (Widget w) => w is Text && titres.contains(w.data),
              ),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('avant la fin prevue, la scene attend toujours : rien ne '
        'change', (WidgetTester tester) async {
      await monterFin(tester, personne: enseignantFin, maintenant: avantFin);
      await tester.pump(const Duration(seconds: 1));
      // Avant la fin, l'eleve de la demonstration est entre puis sorti du
      // direct : la scene dit que sa connexion est perdue.
      expect(find.text(t.salle.seulEleveInterrompu), findsOneWidget);
      expect(find.text(t.salle.apresFin.titreEnseignant), findsNothing);
      expect(find.byKey(ActionSousLaScene.cleBouton), findsOneWidget);
      expect(find.text(t.salle.seance.commandes.bibliotheque), findsWidgets);
    });

    testWidgets('la fin arrive en cours de seance : la scene change sans '
        'toucher', (WidgetTester tester) async {
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: avantFin,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.seulEleveInterrompu), findsOneWidget);
      await avancer(tester, salle, const Duration(minutes: 11));
      expect(find.text(t.salle.seulEleveInterrompu), findsNothing);
      expect(find.text(t.salle.apresFin.titreEnseignant), findsOneWidget);
    });

    for (final Size taille in toutes) {
      testWidgets('enseignant ${_n(taille)} : un seul toucher mene au cahier', (
        WidgetTester tester,
      ) async {
        final SalleFin salle = await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: apresFin,
          taille: taille,
        );
        await tester.pump(const Duration(seconds: 1));
        final Finder action = find.byKey(ActionSousLaScene.cleBouton);
        expect(action, findsOneWidget);
        expect(
          find.descendant(
            of: action,
            matching: find.text(t.salle.fin.enseignant.ouvrirCahier),
          ),
          findsOneWidget,
        );
        // Un seul toucher.
        await tester.ensureVisible(action);
        await tester.pump();
        await tester.tap(action);
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        // La sortie mene au point de fin de seance.
        expect(salle.adresse, '/enseignant/seance/s1/point');
        expect(find.text('cahier-ouvert'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (String quand, DateTime heure, bool direct)
        in <(String, DateTime, bool)>[
          ('apres la fin', apresFin, true),
          ('avant la fin', avantFin, false),
        ]) {
      testWidgets('des eleves encore la, « Quitter » $quand : '
          '${direct ? 'droit au point' : 'l ecran de sortie'}', (
        WidgetTester tester,
      ) async {
        final SalleFin salle = await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: heure,
          seul: false,
        );
        await tester.pump(const Duration(seconds: 1));
        tester
            .widget<SalleSeance>(find.byType(SalleSeance))
            .actions
            .onQuitter!();
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          find.text('cahier-ouvert'),
          direct ? findsOneWidget : findsNothing,
        );
        if (direct) expect(salle.adresse, '/enseignant/seance/s1/point');
        expect(tester.takeException(), isNull);
      });
    }

    for (final PersonneFin p in <PersonneFin>[adulteFin, enfantFin]) {
      testWidgets('${p.nom} : un seul geste pour quitter, pas de question', (
        WidgetTester tester,
      ) async {
        await monterFin(tester, personne: p, maintenant: apresFin);
        await tester.pump(const Duration(seconds: 1));
        final Finder action = find.byKey(ActionSousLaScene.cleBouton);
        expect(action, findsOneWidget);
        await tester.tap(action);
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        // Un seul geste, sans question : l'ecran de fin de l'eleve est la,
        // et il dit « terminee » (jamais « Vous avez quitte la seance »).
        expect(
          find.byKey(const ValueKey<String>('resultat-seance')),
          findsOneWidget,
        );
        expect(find.byType(SceneClasse), findsNothing);
        expect(find.text(t.salle.fin.quitteTitre), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('avec du monde dans la salle apres la fin, la video reste '
        'et aucun bouton du cahier ne la couvre', (WidgetTester tester) async {
      await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: apresFin,
        seul: false,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.fermeture.seanceTerminee), findsNothing);
      expect(find.text(t.salle.fin.enseignant.ouvrirCahier), findsNothing);
    });
  });
}
