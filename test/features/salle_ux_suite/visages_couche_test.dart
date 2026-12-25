// Telephone couche, mode Classe : l'enseignant ne voyait aucun eleve, sa propre
// image prenait la hauteur (pilote, 25/12/2026 : « l'enseignant doit voir ses
// eleves avant de se voir lui-meme »). Prenoms inventes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/cadre_visage.dart';
import 'package:rewayah_academy/core/widgets/grille_visages.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/salle_chrono.dart';
import '../../support/scene_salle.dart';

const List<String> _prenoms = <String>[
  'Yasmine', 'Ilyes', 'Mariam', 'Adam', 'Khadija', 'Yusuf', //
  'Safiya', 'Bilal', 'Hafsa', 'Idris', 'Asma', 'Zakariya',
];

ParticipantSalle _personne(String id, {bool local = false}) => ParticipantSalle(
  identite: id,
  nom: '',
  role: local ? 'teacher' : 'student',
  estLocal: local,
  micro: false,
  camera: true,
  parle: false,
  qualite: QualiteLien.bonne,
);

Future<void> _classe(
  WidgetTester tester, {
  required Size taille,
  required int eleves,
  double echelle = 1,
}) async {
  final FauxMoteurSalle moteur = await monterSalleChrono(
    tester,
    role: 'teacher',
    taille: taille,
    echelleTexte: echelle,
    page: false,
    prenoms: _prenoms.take(eleves).toList(),
  );
  moteur.publier(<ParticipantSalle>[
    _personne('t1', local: true),
    for (int i = 1; i <= eleves; i++) _personne('e$i'),
  ]);
  await tester.pumpAndSettle();
  if (!commandesVisibles(tester)) {
    await ramenerCommandes(tester, Offset(4, taille.height / 2));
  }
}

final Finder _grille = find.byKey(GrilleVisages.cle);
final Finder _visages = find.descendant(
  of: _grille,
  matching: find.byType(CadreVisage),
);

List<Rect> _rects(WidgetTester tester) => <Rect>[
  for (int i = 0; i < _visages.evaluate().length; i++)
    tester.getRect(_visages.at(i)),
];

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final Size taille in const <Size>[
    Size(568, 320),
    Size(667, 375),
    Size(740, 360),
    Size(800, 360),
  ]) {
    for (final double echelle in const <double>[1, 1.3, 2]) {
      for (final int eleves in const <int>[1, 4, 8, 12]) {
        testWidgets('${taille.width.toInt()}, texte x$echelle, $eleves '
            'eleves : chacun se voit avec son prenom', (
          WidgetTester tester,
        ) async {
          await _classe(
            tester,
            taille: taille,
            eleves: eleves,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull);
          final List<Rect> visages = _rects(tester);
          // Quatre eleves au moins a la fois, les autres a une page de la.
          expect(visages.length, greaterThanOrEqualTo(eleves < 4 ? eleves : 4));
          final Rect ecran = Offset.zero & taille;
          final Rect capsule = tester.getRect(
            find.byType(CapsuleVideoTelephone),
          );
          final Rect barre = tester.getRect(
            find.byType(BarreCommandesTelephone),
          );
          final Rect moi = tester.getRect(
            find.descendant(
              of: find.byType(CapsuleVideoTelephone),
              matching: find.byType(CadreVisage),
            ),
          );
          for (final (int i, Rect r) in visages.indexed) {
            expect(r.width, greaterThanOrEqualTo(CadreVisage.seuilNom));
            expect(r.width, greaterThan(moi.width));
            expect(ecran.contains(r.topLeft), isTrue);
            expect(ecran.contains(r.bottomRight), isTrue);
            expect(r.overlaps(capsule), isFalse);
            expect(r.overlaps(barre), isFalse);
            for (final Rect autre in visages.skip(i + 1)) {
              expect(r.overlaps(autre), isFalse);
            }
            expect(find.text(_prenoms[i]), findsWidgets);
          }
          if (dossierCapture != null) {
            await capturerVue(
              tester,
              'visages-${taille.width.toInt()}-$eleves-x$echelle',
            );
          }
          // Tout le monde s'atteint : la derniere page porte le dernier.
          final Finder suivant = find.byKey(
            const ValueKey<String>('nav-suivant'),
          );
          while (suivant.evaluate().isNotEmpty) {
            await tester.tap(suivant);
            await tester.pumpAndSettle();
            if (!commandesVisibles(tester)) {
              await ramenerCommandes(tester, Offset(4, taille.height / 2));
            }
          }
          expect(find.text(_prenoms[eleves - 1]), findsWidgets);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('en arabe, l ile et la vignette sont a droite, les visages a '
      'gauche', (WidgetTester tester) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    await _classe(tester, taille: const Size(568, 320), eleves: 4);
    expect(tester.takeException(), isNull);
    final Rect capsule = tester.getRect(find.byType(CapsuleVideoTelephone));
    for (final Rect r in _rects(tester)) {
      expect(r.right, lessThan(capsule.left));
    }
    if (dossierCapture != null) await capturerVue(tester, 'visages-568-4-ar');
  });

  testWidgets('« Bibliothèque » passe dans la petite capsule, et marche', (
    WidgetTester tester,
  ) async {
    await _classe(tester, taille: const Size(568, 320), eleves: 4);
    expect(find.byKey(ActionSousLaScene.cleBouton), findsNothing);
    final Finder action = find.byKey(CapsuleVideoTelephone.cleAction);
    expect(action.hitTestable(), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byKey(TiroirCommandesTelephone.cle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('« Plus » et « Eleves » s ouvrent par-dessus, la vignette '
      'revient', (WidgetTester tester) async {
    await _classe(tester, taille: const Size(568, 320), eleves: 8);
    for (final Key k in <Key>[
      BarreCommandesTelephone.clePlus,
      BarreCommandesTelephone.cleEleves,
    ]) {
      await tester.tap(find.byKey(k));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(CapsuleVideoTelephone), findsNothing);
      await tester.tap(find.byKey(PanneauSeance.cleReduire).first);
      await tester.pumpAndSettle();
      if (!commandesVisibles(tester)) {
        await ramenerCommandes(tester, const Offset(4, 160));
      }
      expect(find.byType(CapsuleVideoTelephone), findsOneWidget);
    }
  });

  testWidgets('debout, rien ne change : le bouton sous la grille, la grande '
      'capsule', (WidgetTester tester) async {
    await _classe(tester, taille: const Size(390, 844), eleves: 4);
    expect(tester.takeException(), isNull);
    expect(find.byKey(ActionSousLaScene.cleBouton), findsOneWidget);
    expect(find.byKey(CapsuleVideoTelephone.cleAction), findsNothing);
    expect(find.byType(SceneCouchee), findsNothing);
  });
}
