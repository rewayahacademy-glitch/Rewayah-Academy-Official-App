// La ligne d'une conversation (pilote, 24/12/2026 : « un nom coupe est un
// defaut » ; 25/12/2026 : « sur ordinateur la place existe, le nom doit etre
// entier ») : sur une tablette et un ordinateur, le nom est entier. A partir de
// 150 %, et dans la liste resserree d'une tablette debout, il a toute la largeur
// et l'heure passe dessous. Sur un telephone debout, au texte normal et a 130 %,
// rien ne bouge.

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
const String _heureArabe = '12 نوفمبر';

/// Les noms les plus longs de la liste, et leur heure : une personne et sa
/// fonction, une famille et ses enfants, en francais et en arabe.
const List<(String, String)> _longs = <(String, String)>[
  ('Mariam-Yasmine Essai-Exemple-Modele', _heure),
  ("Omar Exemple, Enseignant en cours d'inscription", _heure),
  ('Famille, Abdurrahman, Mohamed-Amine, Yasmine, Ilyes, Maryam', _heure),
  ('عبد الرحمن مثال النموذجي، معلم لم يكتمل تسجيله بعد', _heureArabe),
  ('عائلة مثال: عبد الرحمن، محمد الأمين، ياسمين، إلياس، مريم', _heureArabe),
];

/// Un telephone debout ; les autres essais montent la ligne dans une fenetre de
/// tablette.
const Size _telephone = Size(390, 844);

Future<void> _monter(
  WidgetTester tester,
  String nom, {
  required double largeur,
  required double echelle,
  TextDirection sens = TextDirection.ltr,
  String heure = _heure,
  VoidCallback? onPress,
  bool aCoteDeLaConversation = false,
  Size fenetre = const Size(900, 900),
}) async {
  fixerVue(tester, fenetre);
  final Widget ligne = LigneConversation(
    meneur: const SizedBox.square(dimension: AppAvatar.moyen),
    titre: nom,
    apercu: 'Bonjour, une question sur la seance de jeudi.',
    heure: heure,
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
          await _monter(
            tester,
            nom,
            largeur: largeur,
            echelle: echelle,
            fenetre: largeur == 358 ? _telephone : const Size(900, 900),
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
    }
  }

  for (final (String nom, String heureDite) in _longs) {
    // Une tablette debout donne 616 a 706 points a la page : la liste y a 272 a
    // 318 points, moins que les 360 voulus.
    for (final double recus in <double>[616, 640, 706]) {
      testWidgets('$recus recus, a cote de la conversation : « $nom » est '
          'entier, l heure dessous', (WidgetTester tester) async {
        await _monter(
          tester,
          nom,
          largeur: recus,
          echelle: 1,
          aCoteDeLaConversation: true,
          heure: heureDite,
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
          tester.getTopLeft(find.text(heureDite)).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(find.text(nom)).dy),
        );
        expect(tester.takeException(), isNull);
      });
    }

    // Une tablette couchee ou un ordinateur, la liste a la largeur voulue ; et la
    // liste seule d'une tablette debout, au texte un peu agrandi.
    for (final (double largeur, double echelle, bool aCote)
        in const <(double, double, bool)>[
          (896, 1, true),
          (896, 1.3, true),
          (640, 1.3, false),
        ]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('$largeur, texte x $echelle, ${sens.name} : « $nom » est '
            'entier, l heure au bout de sa premiere ligne', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            nom,
            largeur: largeur,
            echelle: echelle,
            aCoteDeLaConversation: aCote,
            sens: sens,
            heure: heureDite,
          );
          expect(
            motsCoupes(tester, find.text(nom), traitDUnionPermis: true),
            isEmpty,
          );
          final RenderParagraph titre = tester.renderObject(find.text(nom));
          final Rect place = tester.getRect(find.text(nom));
          final Rect heure = tester.getRect(find.text(heureDite));
          expect(
            sens == TextDirection.ltr
                ? heure.left - place.right
                : place.left - heure.right,
            AppSpacing.sm,
          );
          final TextBox premiere = titre
              .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: 1),
              )
              .single;
          expect(heure.top, greaterThanOrEqualTo(place.top));
          expect(
            heure.bottom,
            lessThanOrEqualTo(place.top + premiere.bottom + 1),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  // Un telephone debout ne bouge pas.
  for (final (double largeur, double echelle, Size fenetre)
      in const <(double, double, Size)>[
        (288, 1, Size(320, 568)),
        (358, 1, _telephone),
        (358, 1.3, _telephone),
      ]) {
    testWidgets('telephone, $largeur, texte x $echelle : une ligne, l heure a '
        'la fin', (WidgetTester tester) async {
      const String nom = 'Mariam-Yasmine Essai-Exemple-Modele';
      await _monter(
        tester,
        nom,
        largeur: largeur,
        echelle: echelle,
        fenetre: fenetre,
      );
      final Rect titre = tester.getRect(find.text(nom));
      final Rect heure = tester.getRect(find.text(_heure));
      expect(tester.renderObject<RenderParagraph>(find.text(nom)).maxLines, 1);
      expect(heure.left, titre.right + AppSpacing.sm);
      expect(heure.center.dy, moreOrLessEquals(titre.center.dy, epsilon: 1));
    });
  }

  testWidgets('au texte double, un tres long nom s arrete a deux lignes sur un '
      'telephone, et il est entier ailleurs', (WidgetTester tester) async {
    const String nom = 'Mariam-Yasmine Essai, Enseignante de la Classe An-Nour';
    await _monter(tester, nom, largeur: 358, echelle: 2, fenetre: _telephone);
    final RenderParagraph titre = tester.renderObject(find.text(nom));
    expect(titre.maxLines, 2);
    expect(titre.didExceedMaxLines, isTrue);

    await _monter(tester, nom, largeur: 358, echelle: 2);
    expect(
      motsCoupes(tester, find.text(nom), traitDUnionPermis: true),
      isEmpty,
    );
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
