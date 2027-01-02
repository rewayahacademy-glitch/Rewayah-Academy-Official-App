// « Ecoute et touche », « Dans l'ordre » : une partie jouee au doigt.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/bouton_du_son.dart';
import 'package:rewayah_academy/features/livres_classe/choix_etape.dart';
import 'package:rewayah_academy/features/livres_classe/histoire_points.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_lettres.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_une_lettre.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/phare_points.dart';
import 'package:rewayah_academy/features/livres_classe/voix_du_jeu.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_lecteur_du_jeu.dart';

late FauxLecteurDuJeu _son;

Future<List<Override>> _surcharges() async {
  final MemoireLivresClasse memoire = MemoireLivresClasse(
    StockagePreferencesMemoire(),
    'moi',
  );
  await memoire.garderEtapeDuJeu('L1', _quatre);
  return <Override>[
    memoireLivresClasseProvider.overrideWithValue(memoire),
    accesLivreClasseProvider.overrideWith((Ref _, LivreClasse _) async => true),
    lecteurDuJeuProvider.overrideWithValue(() => _son),
  ];
}

Future<void> _ouvrir(
  WidgetTester tester,
  String lecon, {
  AgeLivre age = AgeLivre.enfants,
  Size ecran = const Size(390, 844),
}) async {
  final List<Override> surcharges = await _surcharges();
  fixerVueCapture(tester, ecran, 1);
  await tester.pumpWidget(
    hoteCapture(
      JeuPointsPage(
        key: UniqueKey(),
        age: age,
        lecon: lecon,
        onRetour: () {},
        hasard: math.Random(5),
      ),
      surcharges: surcharges,
    ),
  );
  await _passer(tester, 800);
}

Future<void> _passer(WidgetTester tester, int ms) async {
  for (int t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// La partie en cours, telle que la meme graine la donne.
/// L'alphabet, aux quatre premieres lettres ensemble : chacune a d'abord son
/// jeu (jeu_une_lettre_test).
const int _quatre = 4;

PartieLettres _pareille(String lecon) => PartieLettres(
  lecon,
  hasard: math.Random(5),
  etape: lecon == 'L1'
      ? _quatre
      : etapesDuJeu(lecon).isEmpty
      ? null
      : 0,
);

Future<void> _commencer(WidgetTester tester) async {
  await tester.tap(find.byKey(JeuLettres.commencerKey));
  await _passer(tester, 400);
}

/// Repond juste a la question de [p] ; passe d'abord le mot a lire.
Future<void> _repondre(WidgetTester tester, PartieLettres p) async {
  final QuestionLettres q = p.question!;
  if (!q.modele) await _commencer(tester);
  final Set<int> pris = <int>{};
  for (final String m in q.morceaux) {
    final int i = <int>[
      for (int k = 0; k < q.choix.length; k++)
        if (q.choix[k] == m && !pris.contains(k)) k,
    ].first;
    pris.add(i);
    await tester.tap(find.byKey(JeuLettres.cleChoix(i)));
    await _passer(tester, 200);
    p.toucher(m);
  }
  p.suivante();
  await _passer(tester, 5200);
}

void main() {
  setUp(VoixDuJeu.sansVoix.clear);
  tearDown(
    () => expect(
      VoixDuJeu.sansVoix,
      isEmpty,
      reason: 'une phrase affichee que personne ne dit',
    ),
  );
  setUp(() {
    _son = FauxLecteurDuJeu();
    VoixDuJeu.oublier();
    JeuLettres.oublier();
  });

  for (final String lecon in contenuDuJeu.keys) {
    for (final (AgeLivre age, Size ecran) in const <(AgeLivre, Size)>[
      (AgeLivre.enfants, Size(320, 568)),
      (AgeLivre.adolescents, Size(820, 1180)),
      (AgeLivre.adultes, Size(1180, 820)),
      (AgeLivre.enfants, Size(844, 390)),
    ]) {
      testWidgets('$lecon, ${age.name}, $ecran : jouee jusqu au bout, sans '
          'aide', (WidgetTester tester) async {
        await _ouvrir(tester, lecon, age: age, ecran: ecran);
        final PartieLettres p = _pareille(lecon);
        await _commencer(tester);
        while (p.question != null) {
          await _repondre(tester, p);
          expect(tester.takeException(), isNull);
        }
        expect(find.byKey(JeuLettres.rejouerKey), findsOneWidget);
        expect(
          find.byType(PharePoints),
          age == AgeLivre.enfants ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(t.historique.compteRendu.etatARenforcer),
          findsNothing,
        );
      });
    }
  }

  testWidgets(
    'la lettre se dit ; apres une erreur, elle se redit ; apres deux, '
    'on la montre ; elle est a renforcer',
    (WidgetTester tester) async {
      await _ouvrir(tester, 'L1', age: AgeLivre.adultes);
      final PartieLettres p = _pareille('L1');
      await _commencer(tester);
      final QuestionLettres q = p.question!;
      final int bon = q.choix.indexOf(q.morceaux.single);
      final int faux = (bon + 1) % 3;
      final int avant = _son.joues.length;
      await tester.tap(find.byKey(JeuLettres.cleChoix(faux)));
      await _passer(tester, 2500);
      expect(_son.joues.length, greaterThan(avant));
      await tester.tap(find.byKey(JeuLettres.cleChoix(faux)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(t.livresClasse.jeuLettres.vous.laVoila), findsOneWidget);
      await _passer(tester, 2500);
      p.toucher(q.choix[faux]);
      while (p.question != null) {
        await _repondre(tester, p);
      }
      expect(
        find.text(t.historique.compteRendu.etatARenforcer),
        findsOneWidget,
      );
    },
  );

  testWidgets('sans le son, le nom de la lettre s ecrit : le jeu continue', (
    WidgetTester tester,
  ) async {
    _son.entend = false;
    await _ouvrir(tester, 'L1');
    await _commencer(tester);
    final String nom = nomDe(_pareille('L1').question!.lettre);
    expect(
      find.textContaining(t.livresClasse.jeuLettres.tu.sansSon(nom: nom)),
      findsOneWidget,
    );
  });

  testWidgets(
    '« Reecouter » touche deux fois, ou une erreur pendant que le nom se dit : '
    'la voix coupee n est pas absente, le nom ne s ecrit pas',
    (WidgetTester tester) async {
      await _ouvrir(tester, 'L1');
      await _commencer(tester);
      _son.dure = true;
      final QuestionLettres q = _pareille('L1').question!;
      final Finder nom = find.textContaining(
        t.livresClasse.jeuLettres.tu.sansSon(nom: nomDe(q.lettre)),
      );
      for (int i = 0; i < 3; i++) {
        await tester.tap(find.byKey(JeuLettres.reecouterKey));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(nom, findsNothing);
      final int faux = (q.choix.indexOf(q.morceaux.single) + 1) % 3;
      await tester.tap(find.byKey(JeuLettres.cleChoix(faux)));
      await _passer(tester, 2500);
      expect(nom, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      _son.dure = false;
    },
  );

  testWidgets('un mot d une autre phrase : on le dit, sans demander lequel '
      'vient avant', (WidgetTester tester) async {
    await _ouvrir(tester, 'L9');
    await _commencer(tester);
    final QuestionLettres q = _pareille('L9').question!;
    final int autre = q.choix.indexWhere((String m) => !q.morceaux.contains(m));
    await tester.tap(find.byKey(JeuLettres.commencerKey));
    await _passer(tester, 600);
    await tester.tap(find.byKey(JeuLettres.cleChoix(autre)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.livresClasse.jeuLettres.etranger), findsOneWidget);
    expect(find.text(t.livresClasse.jeuLettres.tu.suivant), findsNothing);
    expect(phrasesDuJeu, contains('b|${t.livresClasse.jeuLettres.etranger}'));
    await _passer(tester, 2500);
  });

  testWidgets('« Couper le son » coupe tout, et se garde d un jeu a l autre', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, 'L1');
    await tester.tap(find.byKey(BoutonDuSon.cle));
    _son.joues.clear();
    await _commencer(tester);
    await _passer(tester, 1500);
    expect(_son.joues, isEmpty);
    await _ouvrir(tester, 'L5');
    await _commencer(tester);
    expect(_son.joues, isEmpty);
    await tester.tap(find.byKey(BoutonDuSon.cle));
    await _passer(tester, 100);
  });

  testWidgets('on sort, on revient : la partie reprend ou l on en etait', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, 'L5');
    final PartieLettres p = _pareille('L5');
    await _commencer(tester);
    await _repondre(tester, p);
    await tester.pumpWidget(const SizedBox.shrink());
    await _ouvrir(tester, 'L5');
    expect(find.text(t.livresClasse.jeuLettres.reprise), findsOneWidget);
    await _commencer(tester);
    while (p.question != null) {
      await _repondre(tester, p);
    }
    expect(find.byKey(JeuLettres.rejouerKey), findsOneWidget);
  });

  testWidgets('les lettres suivantes : l etape d apres s ouvre, et se retrouve '
      'la fois d apres', (WidgetTester tester) async {
    final List<Override> memoire = await _surcharges();
    Future<void> ouvrir() async {
      fixerVueCapture(tester, const Size(390, 844), 1);
      await tester.pumpWidget(
        hoteCapture(
          JeuPointsPage(
            key: UniqueKey(),
            age: AgeLivre.enfants,
            lecon: 'L1',
            onRetour: () {},
            hasard: math.Random(5),
          ),
          surcharges: memoire,
        ),
      );
      await _passer(tester, 800);
    }

    await ouvrir();
    final PartieLettres p = _pareille('L1');
    await _commencer(tester);
    while (p.question != null) {
      await _repondre(tester, p);
    }
    await tester.tap(find.byKey(JeuLettres.suivanteKey));
    await _passer(tester, 800);
    expect(tester.widget<JeuUneLettre>(find.byType(JeuUneLettre)).lettre, 'ج');
    await tester.pumpWidget(const SizedBox.shrink());
    JeuLettres.oublier();
    await ouvrir();
    expect(tester.widget<JeuUneLettre>(find.byType(JeuUneLettre)).lettre, 'ج');
    // Et l'on ouvre celle qu'on veut.
    await tester.tap(find.byKey(BoutonEtape.cle));
    await _passer(tester, 600);
    await tester.tap(find.byKey(BoutonEtape.cleEtape(34)));
    await _passer(tester, 900);
    expect(find.text('ن ه و ي'), findsOneWidget);
  });

  testWidgets('qui ne touche rien entend la consigne, puis la lettre de '
      'nouveau', (WidgetTester tester) async {
    await _ouvrir(tester, 'L1');
    await _commencer(tester);
    final String lettre = lettresDites[_pareille('L1').question!.lettre]!;
    expect(_son.joues.last, lettre);
    final int avant = _son.joues.length;
    await _passer(tester, 7400);
    expect(_son.joues.skip(avant).last, lettre);
    expect(_son.joues.length, greaterThan(avant));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('un jeu different sert ce que la lecon apprend', () {
    expect(jeuDeLaLecon('L3'), JeuDuChapitre.points);
    expect(jeuDeLaLecon(null), JeuDuChapitre.points);
  });
}
