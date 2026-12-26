// Le reseau coupe, puis revient, sur une page montee : ce qui s'affiche, et ou,
// avant, pendant et apres. De quoi prouver que rien n'est pousse (directeur,
// 12/12/2026 : « la barre du reseau coupe ne doit pas pousser le contenu ») et
// que la coupure se dit une fois, tant qu'elle dure.

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/features/com_messages/barre_conversation.dart';
import 'package:rewayah_academy/features/com_messages/entete_fil_contexte.dart';

import 'ecrans_larges.dart';

/// Un reseau que l'essai coupe et retablit pendant que la page est affichee.
class ReseauPilote {
  /// Cree un reseau, qui marche ou deja coupe.
  ReseauPilote({this._coupe = false}) {
    addTearDown(_flux.close);
  }

  final StreamController<bool> _flux = StreamController<bool>.broadcast();
  bool _coupe;

  /// A poser dans la page montee. Comme le vrai service, le flux dit l'etat
  /// courant a l'abonnement, puis chaque changement.
  Override get surcharge => horsLigneProvider.overrideWith(
    (Ref _) => Stream<bool>.multi((MultiStreamController<bool> ecoute) {
      ecoute.add(_coupe);
      final StreamSubscription<bool> suite = _flux.stream.listen(ecoute.add);
      ecoute.onCancel = suite.cancel;
    }),
  );

  /// Le reseau coupe ; la page a le temps de se poser.
  Future<void> couper(WidgetTester tester) => _dire(tester, coupe: true);

  /// Le reseau revient ; la page a le temps de se poser.
  Future<void> retablir(WidgetTester tester) => _dire(tester, coupe: false);

  Future<void> _dire(WidgetTester tester, {required bool coupe}) async {
    _coupe = coupe;
    _flux.add(coupe);
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
}

/// La mention « Vous etes hors ligne » affichee.
final Finder mentionHorsLigne = find.byKey(MentionHorsLigne.cle);

/// L'icone « hors ligne » que porte le cercle Compte.
final Finder coupureAuCercle = find.descendant(
  of: find.byKey(HaloCompte.pastilleReglagesKey),
  matching: find.byWidgetPredicate(
    (Widget w) =>
        w is Icon && w.icon?.codePoint == AppIcons.horsLigne.actif.codePoint,
  ),
);

/// Les deux signes de la coupure, et l'engrenage que l'icone du cercle Compte
/// remplace.
final Finder _signes = find.byWidgetPredicate(
  (Widget w) =>
      w.key == HaloCompte.pastilleReglagesKey || w.key == MentionHorsLigne.cle,
);

/// La coupure se dit a un seul endroit, et on le voit au-dessus du clavier, haut
/// de [clavier] : l'icone du cercle Compte, sinon la mention, dans un espace
/// vide. Rend vrai quand c'est le cercle. [tete] : ce qui porte la mention, et a
/// pu defiler avec elle dans une fenetre trop basse.
bool verifierUnSeulSigne(
  WidgetTester tester, {
  double clavier = 0,
  Finder? tete,
}) {
  final Size vue = tester.view.physicalSize;
  final Rect ecran = Offset.zero & Size(vue.width, vue.height - clavier);
  bool seVoit(Finder signe) =>
      ecran.expandToInclude(tester.getRect(signe)) == ecran;
  final bool auCercle =
      coupureAuCercle.evaluate().isNotEmpty &&
      seVoit(find.byKey(HaloCompte.pastilleReglagesKey));
  expect(mentionHorsLigne, auCercle ? findsNothing : findsOneWidget);
  if (!auCercle) {
    expect(seVoit(mentionHorsLigne) || (tete != null && !seVoit(tete)), isTrue);
    verifierNeRecouvreRien(
      tester.getRect(mentionHorsLigne),
      placesAffichees(rognees: true),
    );
  }
  return auCercle;
}

/// Chaque texte, icone et champ affiche, hors de [sauf], et sa place. Un texte
/// ecrit deux fois compte deux fois, dans l'ordre de la page. Ce qu'un
/// `Visibility` garde sans le montrer n'en fait pas partie, ni ce qui a defile
/// hors de sa liste ; [rognees] : la part seulement que la liste en montre. Les
/// signes de la coupure n'en font jamais partie ([verifierUnSeulSigne]).
Map<String, Rect> placesAffichees({Finder? sauf, bool rognees = false}) {
  final Set<Element> dehors = <Element>{
    ..._signes.evaluate(),
    ...?sauf?.evaluate(),
  };
  final Map<String, int> rangs = <String, int>{};
  final Map<String, Rect> places = <String, Rect>{};
  final Finder affiches = find.byWidgetPredicate(
    (Widget w) => w is RichText || w is EditableText,
  );
  for (final Element e in affiches.evaluate()) {
    final Rect place = _placeDe(e.renderObject! as RenderBox);
    Rect vue = place;
    bool cache = false;
    e.visitAncestorElements((Element a) {
      final Widget w = a.widget;
      cache |= (w is Visibility && !w.visible) || dehors.contains(a);
      if (a is RenderObjectElement &&
          a.renderObject is RenderAbstractViewport) {
        vue = vue.intersect(_placeDe(a.renderObject as RenderBox));
      }
      return !cache;
    });
    if (cache || vue.width <= 0 || vue.height <= 0) continue;
    final String texte = switch (e.widget) {
      final RichText r => r.text.toPlainText(),
      final EditableText champ => 'champ « ${champ.controller.text} »',
      _ => '',
    };
    if (texte.isEmpty) continue;
    final int rang = rangs.update(texte, (int n) => n + 1, ifAbsent: () => 1);
    places['$texte #$rang'] = rognees ? vue : place;
  }
  return places;
}

Rect _placeDe(RenderBox boite) => MatrixUtils.transformRect(
  boite.getTransformTo(null),
  Offset.zero & boite.size,
);

/// Tout ce que [avant] montrait est a la meme place dans [apres], et rien d'autre
/// n'est venu.
void verifierRienNeBouge(Map<String, Rect> avant, Map<String, Rect> apres) {
  final List<String> ecarts = <String>[
    for (final MapEntry<String, Rect> e in avant.entries)
      if (apres[e.key] == null)
        'parti : ${e.key} (${_place(e.value)})'
      else if (!_memePlace(e.value, apres[e.key]!))
        'bouge : ${e.key}, ${_place(e.value)} vers ${_place(apres[e.key]!)}',
    for (final MapEntry<String, Rect> e in apres.entries)
      if (!avant.containsKey(e.key)) 'venu : ${e.key} (${_place(e.value)})',
  ];
  expect(ecarts, isEmpty);
}

/// [quoi] ne passe sur aucun des textes, icones et champs de [places].
void verifierNeRecouvreRien(Rect quoi, Map<String, Rect> places) => expect(
  <String>[
    for (final MapEntry<String, Rect> e in places.entries)
      if (e.value.deflate(_tolerance).overlaps(quoi))
        '${e.key} (${_place(e.value)})',
  ],
  isEmpty,
  reason: 'recouvert par ${_place(quoi)}',
);

/// La tete d'une conversation : la barre du telephone, ou l'en-tete du fil.
final Finder teteConversation = find.byWidgetPredicate(
  (Widget w) =>
      w.key == BarreConversation.cle || w.key == EnteteFilContexte.cle,
);

/// La coupure, puis le retour, dans la conversation affichee, le clavier haut de
/// [clavier] : rien ne bouge, la ligne ou l'on ecrit se voit toujours. Le cercle
/// Compte porte l'icone la ou on le voit ; sinon la tete dit « Vous etes hors
/// ligne » dans une ligne qu'elle a deja, a l'oreille aussi. Rend vrai quand c'est
/// le cercle.
Future<bool> verifierCoupureEnConversation(
  WidgetTester tester,
  ReseauPilote reseau, {
  double clavier = 0,
}) async {
  final Finder champ = find.byKey(FilDiscussion.champKey);
  expect(teteConversation, findsOneWidget);
  expect(mentionHorsLigne, findsNothing);
  final Map<String, Rect> avant = placesAffichees();
  final Map<String, Rect> avantAutour = placesAffichees(sauf: teteConversation);
  final Rect tete = tester.getRect(teteConversation);
  final Rect placeDuChamp = tester.getRect(champ);
  _verifierLaLigneEcrite(tester, clavier);

  await reseau.couper(tester);
  verifierRienNeBouge(avantAutour, placesAffichees(sauf: teteConversation));
  expect(tester.getRect(teteConversation), tete);
  expect(tester.getRect(champ), placeDuChamp);
  _verifierLaLigneEcrite(tester, clavier);
  final bool auCercle = verifierUnSeulSigne(
    tester,
    clavier: clavier,
    tete: teteConversation,
  );
  if (auCercle) {
    verifierRienNeBouge(avant, placesAffichees());
  } else {
    expect(tete.expandToInclude(tester.getRect(mentionHorsLigne)), tete);
    expect(_hauteurDesLettres(tester), greaterThanOrEqualTo(12));
  }
  expect(
    tester
        .getSemantics(teteConversation)
        .label
        .contains(t.commun.etats.horsLigne.titre),
    !auCercle,
  );

  await reseau.retablir(tester);
  verifierRienNeBouge(avant, placesAffichees());
  expect(tester.getRect(teteConversation), tete);
  expect(mentionHorsLigne, findsNothing);
  expect(
    tester.getSemantics(teteConversation).label,
    isNot(contains(t.commun.etats.horsLigne.titre)),
  );
  expect(tester.takeException(), isNull);
  return auCercle;
}

/// La ligne ou l'on ecrit se voit au-dessus du clavier, haut de [clavier].
void _verifierLaLigneEcrite(WidgetTester tester, double clavier) {
  if (clavier == 0) return;
  verifierLigneVisible(
    tester,
    find.descendant(
      of: find.byKey(FilDiscussion.champKey),
      matching: find.byType(EditableText),
    ),
    haut: 0,
    bas: tester.view.physicalSize.height - clavier,
  );
}

/// La hauteur affichee des lettres de la mention, reduction comprise.
double _hauteurDesLettres(WidgetTester tester) {
  final Finder texte = find.descendant(
    of: mentionHorsLigne,
    matching: find.text(t.commun.etats.horsLigne.titre),
  );
  final double taille = MediaQuery.textScalerOf(tester.element(texte))
      .scale(tester.widget<Text>(texte).style!.fontSize!);
  return taille * tester.getRect(texte).height / tester.getSize(texte).height;
}

const double _tolerance = 0.5;

bool _memePlace(Rect a, Rect b) =>
    (a.topLeft - b.topLeft).distance < _tolerance &&
    (a.bottomRight - b.bottomRight).distance < _tolerance;

String _place(Rect r) => <double>[
  r.left,
  r.top,
  r.right,
  r.bottom,
].map((double d) => d.toStringAsFixed(1)).join(' ');
