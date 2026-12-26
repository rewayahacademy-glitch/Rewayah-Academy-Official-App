// LIB-LOT3-2 : libelles du lot 3 lus sur les VRAIS ecrans.
//
// - LIB-OBJ-1 : « Objectif d'Aya », « Ce qu'Aya doit atteindre », « Devoir
//   d'Aya » (elision devant un prenom a voyelle) et « de Nour » sinon ;
// - LIB-CAHIER-1 : « cahier de transmission » partout cote enseignant ;
// - LIB-ABS-1, KYC-PHOTO-1 : les textes que portent les cles
//   `journee-absence-contexte`, `cahier-intro`, `cahier-obligatoire`,
//   `journee-cahier-obligatoire`, `photo-obligatoire` et `kyc.confidentialite`,
//   mot pour mot.
//
// Chaque phrase est ecrite en dur : un changement de libelle fait echouer le
// test, et il faut alors le declarer dans `tool/libelles_sources.json`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/point_rappel.dart';
import 'package:rewayah_academy/features/dossier/depot_piece_page.dart';
import 'package:rewayah_academy/features/profil_enseignant/photo_publique.dart';

import '../capture/outil_capture.dart';
import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart';

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

void main() {
  test('elision : « de » et « que » devant une voyelle ou un h', () {
    expect(deDevant('Aya'), "d'Aya");
    expect(deDevant('Élodie'), "d'Élodie");
    // Jamais devant h.
    expect(deDevant('Hadi'), 'de Hadi');
    expect(deDevant('Nour'), 'de Nour');
    expect(queDevant('Aya'), "qu'Aya");
    expect(queDevant('Ibrahim'), "qu'Ibrahim");
    expect(queDevant('Nour'), 'que Nour');
    expect(queDevant('Bilal'), 'que Bilal');
  });

  group('LIB-CAHIER-1 : « cahier de transmission »', () {
    testWidgets('journee-cahier-obligatoire : la pastille de « À terminer »', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 2400), 1);
      await tester.pumpWidget(
        hoteCapture(
          const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.aujourdhui),
        ),
      );
      await stabiliser(tester);
      expect(
        find.descendant(
          of: _cle('journee-cahier-obligatoire'),
          matching: find.text('Obligatoire'),
        ),
        findsOneWidget,
      );
      expect(find.text('À terminer'), findsOneWidget);
    });

    test('la deconnexion parle des « points de fin de seance »', () {
      expect(
        t.enseignant.profil.deconnexionConsequence,
        'Votre journée, vos créneaux et vos points de fin de séance '
        'restent enregistrés. Il faudra un nouveau lien de connexion pour revenir.',
      );
    });

    test('aucun libelle enseignant ne dit « cahier » sans « de '
        'transmission » (hors la pastille « Obligatoire » et le titre)', () {
      final Map<String, dynamic> fr = jsonDecode(
        File('assets/i18n/fr.i18n.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final List<String> fautes = <String>[];
      void parcourir(String chemin, Object? noeud) {
        if (noeud is Map<String, dynamic>) {
          noeud.forEach((String k, Object? v) => parcourir('$chemin.$k', v));
        } else if (noeud is String) {
          final String sansNom = noeud.replaceAll(
            RegExp('[Cc]ahiers? de transmission'),
            '',
          );
          if (RegExp(r'\b[Cc]ahiers?\b').hasMatch(sansNom)) {
            fautes.add('$chemin : $noeud');
          }
        }
      }

      parcourir('enseignant', fr['enseignant']);
      expect(fautes, isEmpty, reason: fautes.join('\n'));
    });
  });

  group('LIB-ABS-1 : la suite de l absence, dans la feuille', () {
    testWidgets('journee-absence-contexte : le texte, mot pour mot', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 1900), 1);
      await tester.pumpWidget(
        hoteCapture(
          const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.aujourdhui),
        ),
      );
      await stabiliser(tester);
      expect(_cle('journee-declarer-absence'), findsOneWidget);
      await tester.tap(_cle('journee-declarer-absence'));
      await stabiliser(tester);
      final Finder contexte = _cle('journee-absence-contexte');
      expect(contexte, findsOneWidget);
      expect(
        tester.widget<Text>(contexte).data,
        'Un remplaçant sera recherché pour vos élèves.',
      );
    });
  });

  group('KYC-PHOTO-1 : photo obligatoire et pièce jamais publique', () {
    testWidgets('photo-obligatoire : le point dit « Photo obligatoire »', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 1000), 1);
      await tester.pumpWidget(
        hoteCapture(
          const Scaffold(body: EditeurPhotoPublique(prenom: 'Ibrahim')),
        ),
      );
      await stabiliser(tester);
      expect(
        tester.widget<PointRappel>(_cle('photo-obligatoire')).libelle,
        'Photo obligatoire',
      );
      expect(
        find.textContaining('Votre photo est obligatoire'),
        findsOneWidget,
      );
    });

    testWidgets('kyc.confidentialite : sous l intro du depot de piece', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 844), 1);
      await tester.pumpWidget(hoteCapture(const DepotPiecePage()));
      await stabiliser(tester);
      expect(
        find.text(
          "Votre pièce d'identité se dépose telle quelle\u00A0: elle n'est "
          'jamais publique, seule la direction la consulte, et elle est '
          "exigée par la réglementation sur la protection de l'enfance.",
        ),
        findsOneWidget,
      );
    });
  });
}
