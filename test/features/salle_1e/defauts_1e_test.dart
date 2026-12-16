// SALLE-1E (revue UX du 11/12/2026) : un test par defaut corrige. Chaque
// critere est joue sur le vrai ecran concerne (la vraie `SallePage`, le vrai
// `CahierPage`, le vrai panneau des eleves), aux tailles de la recette.
//
// Les defauts sont numerotes comme dans
// `docs/current/REPRISE-2026-12-10/DEFAUTS-PARCOURS-1.md`.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart'
    show AppareilEssai;
import 'package:rewayah_academy/features/salle/noms_appareils.dart';
import 'package:rewayah_academy/features/salle_seance/avis_son_muet.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart'
    show ActionSousLaScene;
import 'package:rewayah_academy/features/salle_seance/panneau_eleves.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';
import '../cahier/cahier_1d_test.dart' show etats1d, monterCahier1d;

const List<Size> _toutes = <Size>[
  Size(390, 844),
  Size(844, 390),
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

final DateTime _apresFin = finDemo.add(const Duration(minutes: 6));
final DateTime _avantFin = finDemo.subtract(const Duration(minutes: 20));

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('21, 22 : un seul mot par etat', () {
    test('pendant la seance : En ligne, Pas encore arrive', () {
      expect(libelleStatutEleve(StatutEleveSeance.connecte), 'En ligne');
      expect(
        libelleStatutEleve(StatutEleveSeance.pasEncoreConnecte),
        'Pas encore arrivé',
      );
      expect(
        libelleStatutEleve(StatutEleveSeance.connexionInterrompue),
        'Connexion perdue',
      );
    });

    test(
      'apres la fin : Present, Absent, et Parti (jamais Connexion perdue)',
      () {
        expect(
          libelleStatutEleve(StatutEleveSeance.connecte, apresFin: true),
          'Présent',
        );
        expect(
          libelleStatutEleve(
            StatutEleveSeance.pasEncoreConnecte,
            apresFin: true,
          ),
          'Absent',
        );
        expect(
          libelleStatutEleve(
            StatutEleveSeance.connexionInterrompue,
            apresFin: true,
          ),
          'Parti',
        );
      },
    );

    test('la presence dit « En ligne » comme le panneau', () {
      expect(t.presence.presente, t.salle.seance.statut.connecte);
      expect(t.presence.enAttente, t.salle.seance.statut.pasEncoreConnecte);
    });
  });

  // SALLE-FIN-ET-ENTREE (directeur, 15/12/2026) : « Entre l'heure de fin et
  // la fin de la marge, les commandes restent : micro, camera, Quitter ».
  // Remplace la regle SALLE-1E 13, 14 (#864) qui les retirait a la fin.
  group('13, 14 : apres la fin, le micro et la sortie restent', () {
    for (final PersonneFin p in personnesFin) {
      for (final Size taille in <Size>[_toutes[0], _toutes[4]]) {
        testWidgets('${p.nom} ${_n(taille)} : le micro reste avant et '
            'apres la fin', (WidgetTester tester) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: _avantFin,
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(
            find.byKey(const ValueKey<String>('bouton-micro')),
            findsWidgets,
          );
          await tester.pumpWidget(const SizedBox());
          await monterFin(
            tester,
            personne: p,
            maintenant: _apresFin,
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(
            find.byKey(const ValueKey<String>('bouton-micro')),
            findsWidgets,
          );
          expect(find.bySemanticsLabel(t.salle.seance.sortir), findsWidgets);
          expect(find.byKey(DockSeance.cleReduire), findsNothing);
        });
      }
    }
  });

  group('24 : le meme texte de fermeture a toutes les tailles', () {
    for (final Size taille in <Size>[_toutes[0], _toutes[4]]) {
      testWidgets('enseignant ${_n(taille)} : « Ensuite, votre ecran de fin '
          '» est dit', (WidgetTester tester) async {
        final SalleFin salle = await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: finDemo.add(const Duration(minutes: 14, seconds: 30)),
          taille: taille,
          seul: false,
        );
        await avancer(tester, salle, const Duration(seconds: 1));
        // SALLE-DECOMPTE-BARRE (directeur, 16/12/2026) : le decompte tient
        // sur une ligne de la barre ; la suite est dite au lecteur d'ecran.
        Finder dit(String texte) => find.byWidgetPredicate(
          (Widget w) =>
              w is Semantics && (w.properties.label ?? '').contains(texte),
        );
        expect(dit(t.salle.finSeance.compteEnseignant), findsOneWidget);
        expect(dit(t.salle.finSeance.compteSemantique), findsWidgets);
      });
    }
  });

  group('5 : la barre du chrono est rendue (SPEC §1)', () {
    for (final PersonneFin p in <PersonneFin>[enseignantFin, adulteFin]) {
      for (final Size taille in _toutes) {
        testWidgets('${p.nom} ${_n(taille)} : avant la fin et +05:10 apres', (
          WidgetTester tester,
        ) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: _avantFin,
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byType(DynamiqueChrono), findsWidgets);
          await tester.pumpWidget(const SizedBox());
          await monterFin(
            tester,
            personne: p,
            maintenant: finDemo.add(const Duration(minutes: 5, seconds: 10)),
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byType(DynamiqueChrono), findsWidgets);
        });
      }
    }
  });

  group('6 : un toucher efface l\'ile et la barre', () {
    testWidgets('eleve 390 : visibles, puis effaces par un toucher sur la '
        'page', (WidgetTester tester) async {
      await monterScene(tester, role: 'student', microMoi: true);
      expect(commandesVisibles(tester), isTrue);
      await tester.tapAt(const Offset(195, 400));
      await tester.pump(const Duration(milliseconds: 600));
      expect(commandesVisibles(tester), isFalse);
      await tester.tapAt(const Offset(195, 400));
      await tester.pump(const Duration(milliseconds: 600));
      expect(commandesVisibles(tester), isTrue);
    });
  });

  // SALLE-FIN-ET-ENTREE (directeur, 15/12/2026) : seul apres la fin, la barre
  // garde « Quitter » ; jamais une salle sans moyen de la fermer.
  group('14, 25 : seul apres la fin, la scene et Quitter, l\'enfant tutoye',
      () {
    for (final PersonneFin p in personnesFin) {
      for (final Size taille in <Size>[_toutes[0], _toutes[4]]) {
        testWidgets('${p.nom} ${_n(taille)} : la scene porte l\'action de '
            'fin, la barre garde « Quitter »', (WidgetTester tester) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: _apresFin,
            taille: taille,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byKey(ActionSousLaScene.cleBouton), findsOneWidget);
          expect(find.bySemanticsLabel(t.salle.seance.sortir), findsWidgets);
          if (p.mode == InterfaceMode.enfant) {
            expect(
              find.text(t.salle.apresFin.titreEleveTutoie),
              findsOneWidget,
            );
            expect(find.text(t.salle.apresFin.titreEleve), findsNothing);
          }
        });
      }
    }
  });

  group('21 : apres la fin, le panneau dit Present', () {
    testWidgets('enseignant 1280 : un eleve en ligne est « Present »', (
      WidgetTester tester,
    ) async {
      await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: _apresFin,
        taille: _toutes[4],
        seul: false,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.seance.statutFin.present), findsWidgets);
      expect(find.text(t.salle.seance.statut.connecte), findsNothing);
    });
  });

  group('31 : la Bibliotheque ne defile pas a l\'horizontale', () {
    testWidgets('enseignant 1280 : aucun defilement horizontal dans la '
        'Bibliotheque', (WidgetTester tester) async {
      await monterScene(tester, role: 'teacher', taille: _toutes[4]);
      // SALLE-UN-SEUL-CORPS (directeur, 11/12/2026) : plus de filtres ; la
      // loupe de la recherche se pose sur la ligne de tete.
      final Finder biblio = find.byKey(
        const ValueKey<String>('bibliotheque-loupe'),
      );
      expect(biblio, findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('bibliotheque-filtre-tous')),
        findsNothing,
      );
      final Finder horizontal = find.ancestor(
        of: biblio,
        matching: find.byWidgetPredicate(
          (Widget w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
      );
      expect(horizontal, findsNothing);
    });
  });

  group('16, 20 : tuile sans nom et pastille du son', () {
    testWidgets('un avatar sans prenom montre une silhouette', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteCapture(const Center(child: AvatarTile(prenom: ''))),
      );
      await tester.pump();
      expect(find.byIcon(AppIcons.personne.repos), findsOneWidget);
    });

    testWidgets('la pastille du son est un haut-parleur barre, sans '
        'triangle', (WidgetTester tester) async {
      await tester.pumpWidget(hoteCapture(AvisSonMuet(onPress: () {})));
      await tester.pump();
      expect(find.byIcon(AppIcons.audio.repos), findsOneWidget);
      expect(find.byIcon(AppIcons.avertissement.repos), findsNothing);
      expect(find.byType(Tooltip), findsOneWidget);
    });
  });

  group('8 : « Changer de micro » ne propose que des micros', () {
    test('un haut-parleur et un ecouteur sont des sorties', () {
      expect(estSortieAudio('Speakerphone'), isTrue);
      expect(estSortieAudio('Earpiece'), isTrue);
      expect(estSortieAudio('Default - Haut-parleur'), isTrue);
      expect(estSortieAudio('Microphone (Realtek)'), isFalse);
      expect(estSortieAudio('Casque Bluetooth'), isFalse);
    });

    test('nomsAppareils ne change pas pour un micro', () {
      expect(
        nomsAppareils(<AppareilEssai>[
          const AppareilEssai(id: 'a', libelle: 'Casque', camera: false),
        ], camera: false),
        <String>['Casque'],
      );
    });
  });

  group('28 : plus de bloc « Bientot disponible » vide', () {
    testWidgets('un emplacement non branche ne dit rien', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(hoteCapture(const EmplacementNonBranche()));
      await tester.pump();
      expect(find.text('Bientôt disponible'), findsNothing);
      expect(find.byType(Text), findsNothing);
    });
  });

  group('33 : le cahier, une coche verte et un bouton franc', () {
    for (final Size taille in <Size>[_toutes[0], _toutes[4]]) {
      testWidgets('nominal ${_n(taille)} : coche, jamais le point rouge', (
        WidgetTester tester,
      ) async {
        await monterCahier1d(
          tester,
          service: etats1d['constat nominal']!(),
          taille: taille,
        );
        expect(
          find.byKey(const ValueKey<String>('cahier-coche-prete')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('cahier-point-rappel')),
          findsNothing,
        );
        final ActionPrincipale valider = tester.widget<ActionPrincipale>(
          find.byKey(const ValueKey<String>('cahier-valider')),
        );
        expect(valider.affirmee, isTrue);
      });

      testWidgets('une exception ${_n(taille)} : le point d\'attention reste', (
        WidgetTester tester,
      ) async {
        await monterCahier1d(
          tester,
          service: etats1d['une exception']!(),
          taille: taille,
        );
        expect(
          find.byKey(const ValueKey<String>('cahier-coche-prete')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('cahier-point-rappel')),
          findsOneWidget,
        );
      });
    }
  });

  group('25 : l\'enfant est tutoye jusqu\'au bout', () {
    test('les titres de sortie de l\'Interface guidee', () {
      expect(t.salle.fin.quitteTitreGuidee, startsWith('Tu '));
      expect(t.salle.fin.accesRetireTitreGuidee, contains('Ton '));
    });
  });
}
