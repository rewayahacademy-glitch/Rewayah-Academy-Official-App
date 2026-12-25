// La ligne d'une conversation (pilote, 24/12/2026 : « un nom coupe est un
// defaut ») : a partir de 150 %, et dans la liste resserree d'une tablette debout,
// le nom a toute la largeur et l'heure passe dessous. Ailleurs, au texte normal
// et a 130 %, rien ne bouge.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';
import 'package:rewayah_academy/core/widgets/espace_travail_adaptatif.dart';
import 'package:rewayah_academy/core/widgets/ligne_conversation.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/hote_theme.dart';

const String _heure = '12 novembre';

Future<void> _monter(
  WidgetTester tester,
  String nom, {
  required double largeur,
  required double echelle,
  TextDirection sens = TextDirection.ltr,
  VoidCallback? onPress,
  bool aCoteDeLaConversation = false,
}) async {
  fixerVue(tester, const Size(900, 900));
  final Widget ligne = LigneConversation(
    meneur: const SizedBox.square(dimension: AppAvatar.moyen),
    titre: nom,
    apercu: 'Bonjour, une question sur la seance de jeudi.',
    heure: _heure,
    nonLus: 2,
    libelleNonLus: '2 messages non lus',
    onPress: onPress ?? () {},
  );
  await tester.pumpWidget(
    hoteTheme(
      Directionality(
        textDirection: sens,
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: largeur,
            child: aCoteDeLaConversation
                ? EspaceTravailAdaptatif(
                    liste: Align(alignment: Alignment.topCenter, child: ligne),
                    principal: const SizedBox.shrink(),
                    largeurListeVoulue: 360,
                  )
                : ligne,
          ),
        ),
      ),
      defilant: false,
      echelleTexte: echelle,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  // La carte de la liste : 358 sur un telephone de 390, 403 a 504 a cote de la
  // conversation.
  for (final double largeur in <double>[358, 403, 504]) {
    for (final double echelle in <double>[1.5, 2]) {
      for (final String nom in const <String>[
        'Mariam-Yasmine Essai',
        'Abdurrahman Exemple',
        'Mohamed-Amine Modele',
      ]) {
        testWidgets('$largeur, texte x $echelle : « $nom » est entier', (
          WidgetTester tester,
        ) async {
          await _monter(tester, nom, largeur: largeur, echelle: echelle);
          expect(
            motsCoupes(tester, find.text(nom), traitDUnionPermis: true),
            isEmpty,
          );
          expect(
            tester.getTopLeft(find.text(_heure)).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(find.text(nom)).dy),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  // Une tablette debout donne 616 a 706 points a la page : la liste y a 272 a
  // 318 points, moins que les 360 voulus.
  for (final double recus in <double>[616, 640, 706]) {
    testWidgets('$recus recus, a cote de la conversation : le nom entier', (
      WidgetTester tester,
    ) async {
      const String nom = 'Mariam-Yasmine Essai-Exemple-Modele';
      await _monter(
        tester,
        nom,
        largeur: recus,
        echelle: 1,
        aCoteDeLaConversation: true,
      );
      expect(
        tester.getSize(find.byKey(EspaceTravailAdaptatif.cleListe)).width,
        lessThan(360),
      );
      expect(
        motsCoupes(tester, find.text(nom), traitDUnionPermis: true),
        isEmpty,
      );
      expect(
        tester.getTopLeft(find.text(_heure)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text(nom)).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  // 288 : la meme largeur que sur la tablette debout, mais c'est un telephone de
  // 320 ; 896 : une tablette couchee, la liste a la largeur voulue.
  for (final (double largeur, double echelle, bool aCote)
      in const <(double, double, bool)>[
        (288, 1, false),
        (358, 1, false),
        (358, 1.3, false),
        (896, 1, true),
        (896, 1.3, true),
      ]) {
    testWidgets('$largeur, texte x $echelle : une ligne, l heure a la fin', (
      WidgetTester tester,
    ) async {
      const String nom = 'Mariam-Yasmine Essai-Exemple-Modele';
      await _monter(
        tester,
        nom,
        largeur: largeur,
        echelle: echelle,
        aCoteDeLaConversation: aCote,
      );
      final Rect titre = tester.getRect(find.text(nom));
      final Rect heure = tester.getRect(find.text(_heure));
      expect(tester.renderObject<RenderParagraph>(find.text(nom)).maxLines, 1);
      expect(heure.left, titre.right + AppSpacing.sm);
      expect(heure.center.dy, moreOrLessEquals(titre.center.dy, epsilon: 1));
    });
  }

  testWidgets('au texte double, un tres long nom s arrete a deux lignes', (
    WidgetTester tester,
  ) async {
    const String nom = 'Mariam-Yasmine Essai, Enseignante de la Classe An-Nour';
    await _monter(tester, nom, largeur: 358, echelle: 2);
    final RenderParagraph titre = tester.renderObject(find.text(nom));
    expect(titre.maxLines, 2);
    expect(titre.didExceedMaxLines, isTrue);
  });

  testWidgets('en arabe, le nom et l heure sont du cote de la photo', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      'Bilal Test',
      largeur: 358,
      echelle: 2,
      sens: TextDirection.rtl,
    );
    expect(
      tester.getTopRight(find.text('Bilal Test')).dx,
      tester.getTopRight(find.text(_heure)).dx,
    );
  });

  testWidgets('la ligne entiere s ouvre au toucher, et le lecteur d ecran la '
      'dit pareil a chaque taille de texte', (WidgetTester tester) async {
    int appuis = 0;
    final Set<String> dites = <String>{};
    for (final double echelle in <double>[1, 2]) {
      await _monter(
        tester,
        'Bilal Test',
        largeur: 358,
        echelle: echelle,
        onPress: () => appuis++,
      );
      await tester.tap(find.text(_heure));
      dites.add(tester.getSemantics(find.byType(LigneConversation)).label);
    }
    expect(appuis, 2);
    expect(dites.single, startsWith('Bilal Test, Bonjour'));
  });
}
