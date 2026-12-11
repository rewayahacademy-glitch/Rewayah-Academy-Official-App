// SALLE-1E (revue UX du 11/12/2026) : un test par defaut corrige. Chaque
// critere est joue sur le vrai ecran concerne (la vraie `SallePage`, le vrai
// `CahierPage`, le vrai panneau des eleves), aux tailles de la recette.
//
// Les defauts sont numerotes comme dans
// `docs/current/REPRISE-2026-12-10/DEFAUTS-PARCOURS-1.md`.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart'
    show AppareilEssai;
import 'package:rewayah_academy/features/salle/noms_appareils.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_eleves.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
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

    test('apres la fin : Present, Absent, et Parti (jamais Connexion perdue)', () {
      expect(
        libelleStatutEleve(StatutEleveSeance.connecte, apresFin: true),
        'Présent',
      );
      expect(
        libelleStatutEleve(StatutEleveSeance.pasEncoreConnecte, apresFin: true),
        'Absent',
      );
      expect(
        libelleStatutEleve(
          StatutEleveSeance.connexionInterrompue,
          apresFin: true,
        ),
        'Parti',
      );
    });

    test('la presence dit « En ligne » comme le panneau', () {
      expect(t.presence.presente, t.salle.seance.statut.connecte);
      expect(t.presence.enAttente, t.salle.seance.statut.pasEncoreConnecte);
    });
  });

  group('13, 14 : apres la fin, ni micro, ni camera, une seule sortie', () {
    for (final PersonneFin p in personnesFin) {
      for (final Size taille in <Size>[_toutes[0], _toutes[4]]) {
        testWidgets('${p.nom} ${_n(taille)} : micro et camera restent '
            'avant la fin, disparaissent apres', (WidgetTester tester) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: _avantFin,
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byKey(const ValueKey<String>('bouton-micro')), findsWidgets);
          await tester.pumpWidget(const SizedBox());
          await monterFin(
            tester,
            personne: p,
            maintenant: _apresFin,
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(find.byKey(const ValueKey<String>('bouton-micro')), findsNothing);
          expect(find.byIcon(AppIcons.camera.repos), findsNothing);
          expect(find.byIcon(AppIcons.cameraCoupee.repos), findsNothing);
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
        expect(find.text(t.salle.finSeance.compteEnseignant), findsOneWidget);
        expect(find.text(t.salle.finSeance.compteSemantique), findsWidgets);
      });
    }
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
      await tester.pumpWidget(
        hoteCapture(const EmplacementNonBranche()),
      );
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
