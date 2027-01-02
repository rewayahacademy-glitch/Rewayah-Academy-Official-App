// Le jeu des lettres, a part du livre : ses niveaux, ce qui est ferme, et la
// suite qui vient toute seule (directeur, 02/01/2027).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/niveaux_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/choix_etape.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_des_lettres_page.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_lettres.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/voix_du_jeu.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_lecteur_du_jeu.dart';

late MemoireLivresClasse _memoire;

Future<void> _passer(WidgetTester tester, int ms) async {
  for (int t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _ouvrir(
  WidgetTester tester, {
  String? lecon,
  AgeLivre age = AgeLivre.enfants,
  Size ecran = const Size(390, 844),
  bool libre = false,
  ValueChanged<AgeLivre>? onLecon,
}) async {
  fixerVueCapture(tester, ecran, 1);
  await tester.pumpWidget(
    hoteCapture(
      JeuDesLettresPage(
        key: UniqueKey(),
        lecon: lecon,
        age: age,
        onRetour: () {},
        onLecon: onLecon ?? (_) {},
        hasard: math.Random(5),
      ),
      surcharges: [
        memoireLivresClasseProvider.overrideWithValue(_memoire),
        memoireDuJeuProvider.overrideWithValue(_memoire),
        niveauxLibresProvider.overrideWithValue(libre),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        lecteurDuJeuProvider.overrideWithValue(FauxLecteurDuJeu.new),
      ],
    ),
  );
  await _passer(tester, 500);
}

NiveauDuJeu _niveau(String lecon) => NiveauDuJeu.deLaLecon(lecon)!;

/// Joue sans faute la partie ouverte : celle que donne la meme graine.
Future<void> _jouer(WidgetTester tester, NiveauDuJeu n) async {
  final PartieLettres p = PartieLettres(
    n.lecon,
    hasard: math.Random(5),
    etape: n.etape,
  );
  await tester.tap(find.byKey(JeuLettres.commencerKey));
  await _passer(tester, 400);
  while (p.question != null) {
    final QuestionLettres q = p.question!;
    if (!q.modele) {
      await tester.tap(find.byKey(JeuLettres.commencerKey));
      await _passer(tester, 400);
    }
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
    await _passer(tester, p.question == null ? 2200 : 5200);
  }
}

String? _leconOuverte(WidgetTester tester) => tester
    .widgetList<JeuPointsPage>(find.byType(JeuPointsPage))
    .firstOrNull
    ?.lecon;

void main() {
  setUp(() {
    _memoire = MemoireLivresClasse(StockagePreferencesMemoire(), 'moi');
    VoixDuJeu.oublier();
    JeuLettres.oublier();
  });

  for (final (AgeLivre age, Size ecran) in const <(AgeLivre, Size)>[
    (AgeLivre.enfants, Size(320, 568)),
    (AgeLivre.adolescents, Size(390, 844)),
    (AgeLivre.enfants, Size(844, 390)),
    (AgeLivre.adultes, Size(1280, 800)),
    (AgeLivre.enfants, Size(1440, 900)),
  ]) {
    testWidgets('${age.name}, $ecran : tous les niveaux se voient', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, age: age, ecran: ecran);
      expect(tester.takeException(), isNull);
      for (final NiveauDuJeu n in niveauxDuJeu) {
        expect(find.byKey(JeuDesLettresPage.cleNiveau(n)), findsOneWidget);
      }
      for (final MondeDuJeu m in MondeDuJeu.values) {
        expect(find.text(t.livresClasse.niveaux.mondes[m.name]!), findsWidgets);
      }
    });
  }

  testWidgets('un niveau ferme dit pourquoi, et ne s ouvre pas ; le premier '
      's ouvre', (WidgetTester tester) async {
    await _ouvrir(tester);
    final Finder troisieme = find.byKey(
      JeuDesLettresPage.cleNiveau(niveauxDuJeu[2]),
    );
    await tester.ensureVisible(troisieme);
    await tester.tap(troisieme);
    await _passer(tester, 300);
    expect(_leconOuverte(tester), isNull);
    final Finder premier = find.byKey(
      JeuDesLettresPage.cleNiveau(niveauxDuJeu.first),
    );
    await tester.tap(premier);
    await _passer(tester, 800);
    expect(_leconOuverte(tester), 'L1');
    // Le retour montre les niveaux.
    await tester.tap(find.byKey(JeuPointsPage.retourKey));
    await _passer(tester, 300);
    expect(premier, findsOneWidget);
  });

  testWidgets('chez l enseignant, rien n est ferme', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, libre: true);
    final Finder dernier = find.byKey(
      JeuDesLettresPage.cleNiveau(niveauxDuJeu.last),
    );
    await tester.ensureVisible(dernier);
    await tester.tap(dernier);
    await _passer(tester, 800);
    expect(_leconOuverte(tester), niveauxDuJeu.last.lecon);
  });

  testWidgets('depuis la page de la lecon 5 : son niveau, puis le suivant tout '
      'seul, et c est garde', (WidgetTester tester) async {
    await _ouvrir(tester, lecon: 'L5');
    await tester.tap(find.byKey(JeuDesLettresPage.jouerKey));
    await _passer(tester, 800);
    expect(_leconOuverte(tester), 'L5');
    await _jouer(tester, _niveau('L5'));
    expect(find.byKey(cleSuivante), findsOneWidget);
    expect(find.byKey(cleRejouer), findsOneWidget);
    await _passer(tester, 12000);
    expect(_leconOuverte(tester), 'L6');
    expect((await _memoire.avanceeDuJeu()).finis, <String>{_niveau('L5').cle});
  });

  testWidgets('« Rejouer » reste au meme niveau', (WidgetTester tester) async {
    await _ouvrir(tester, lecon: 'L5');
    await tester.tap(find.byKey(JeuDesLettresPage.jouerKey));
    await _passer(tester, 800);
    await _jouer(tester, _niveau('L5'));
    await tester.tap(find.byKey(cleRejouer));
    await _passer(tester, 9000);
    expect(_leconOuverte(tester), 'L5');
    expect(find.byKey(cleSuivante), findsNothing);
  });

  testWidgets('la lecon animee s ouvre d ici', (WidgetTester tester) async {
    AgeLivre? demandee;
    await _ouvrir(tester, onLecon: (AgeLivre a) => demandee = a);
    await tester.ensureVisible(find.byKey(JeuDesLettresPage.leconKey));
    await tester.tap(find.byKey(JeuDesLettresPage.leconKey));
    expect(demandee, AgeLivre.enfants);
  });
}
