// On ecrit une annonce sur un telephone, clavier ouvert : le reseau tombe, ou
// l'appareil tourne, et la ligne ou l'on ecrit se voit toujours. A la coupure,
// rien ne bouge (directeur, 12/12/2026 : « la barre du reseau coupe ne doit pas
// pousser le contenu ») ; le bandeau « hors ligne » poussait cette ligne sous le
// clavier jusqu'a la lettre suivante.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/com_annonces/administration_communications_page.dart';
import 'package:rewayah_academy/features/com_annonces/publieur_annonce.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/coupure.dart';
import '../../support/demo/communications/com_annonces_demo.dart';
import '../../support/ecrans_larges.dart';
import 'admin_banc.dart';

const EcranClavier _petitCouche = (taille: Size(740, 360), clavier: 180);

final Finder _texte = find.descendant(
  of: find.byKey(PublieurAnnonce.cleTexte),
  matching: find.byType(EditableText),
);

/// Ouvre le publieur et ecrit huit lignes de son texte ; la derniere touche au
/// clavier. Rend le reseau de la page.
Future<ReseauPilote> _ecrire(
  WidgetTester tester, {
  required bool direction,
  required EcranClavier ecran,
}) async {
  final ReseauPilote reseau = ReseauPilote();
  final List<Override> surcharges = <Override>[
    ...surchargesAdministrationDemo(
      annonces: annoncesBanc(),
      moderation: ModerationAdministrationDemo(maintenant: maintenantBanc),
    ),
    reseau.surcharge,
  ];
  if (direction) {
    await monterAdministration(
      tester,
      taille: ecran.taille,
      surcharges: surcharges,
    );
    await taper(
      tester,
      find.byKey(AdministrationCommunicationsPage.cleNouvelle),
    );
  } else {
    await monterPublierClasse(
      tester,
      taille: ecran.taille,
      surcharges: surcharges,
    );
  }
  await tester.ensureVisible(_texte);
  await tester.pump();
  await tester.tap(_texte);
  await tester.pump();
  await ouvrirClavier(tester, ecran.clavier);
  tester.testTextInput.enterText(
    <String>[for (int i = 1; i <= 8; i++) 'Ligne $i'].join('\n'),
  );
  await tester.pumpAndSettle();
  return reseau;
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final bool direction in <bool>[false, true]) {
    for (final EcranClavier ecran in const <EcranClavier>[
      clavierDebout,
      _petitCouche,
    ]) {
      testWidgets('${direction ? 'Direction' : 'Enseignant'}, '
          '${ecran.taille.width.toInt()} : le réseau tombe', (
        WidgetTester tester,
      ) async {
        final ReseauPilote reseau = await _ecrire(
          tester,
          direction: direction,
          ecran: ecran,
        );
        final double bas = ecran.taille.height - ecran.clavier;
        verifierLigneVisible(tester, _texte, haut: 0, bas: bas);
        final Map<String, Rect> avant = placesAffichees();

        await reseau.couper(tester);
        verifierRienNeBouge(avant, placesAffichees(sauf: mentionHorsLigne));
        verifierLigneVisible(tester, _texte, haut: 0, bas: bas);

        await reseau.retablir(tester);
        verifierRienNeBouge(avant, placesAffichees());
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final Rotation rotation in Rotation.values) {
    for (final (EcranClavier de, EcranClavier vers)
        in const <(EcranClavier, EcranClavier)>[
          (clavierDebout, clavierCouche),
          (clavierCouche, clavierDebout),
        ]) {
      testWidgets(
        "Enseignant : l'appareil tourne de ${de.taille.width.toInt()} à "
        '${vers.taille.width.toInt()}, ${rotation.libelle}',
        (WidgetTester tester) async {
          await _ecrire(tester, direction: false, ecran: de);
          await tourner(tester, vers, rotation: rotation);
          expect(
            tester.widget<EditableText>(_texte).focusNode.hasFocus,
            isTrue,
          );
          verifierLigneVisible(
            tester,
            _texte,
            haut: 0,
            bas: vers.taille.height - vers.clavier,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
