// « L'enseignant aussi doit avoir acces aux jeux pour montrer aux eleves comment
// faire » (directeur, 02/01/2027) : l'enseignant joue, l'appareil de l'eleve fait
// la meme partie. Ici les deux ecrans cote a cote.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/partie_en_salle.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/livres_classe/partie_une_lettre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_lettres.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_une_lettre.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/moteur_points.dart';
import 'package:rewayah_academy/features/livres_classe/personnages_points.dart';
import 'package:rewayah_academy/features/livres_classe/scene_points.dart';
import 'package:rewayah_academy/features/livres_classe/trace_lettre.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_lecteur_du_jeu.dart';

final Finder _prof = find.byKey(const ValueKey<String>('prof'));
final Finder _eleve = find.byKey(const ValueKey<String>('eleve'));

Finder _dans(Finder cote, Finder quoi) =>
    find.descendant(of: cote, matching: quoi);

class _Salle extends StatelessWidget {
  const _Salle(this.partie, {required this.prof, required this.eleve});

  final ValueNotifier<PartieEnSalle?> partie;
  final bool prof;
  final bool eleve;

  Widget _jeu(String nom, ValueChanged<PartieEnSalle?>? mener) => Expanded(
    child: KeyedSubtree(
      key: ValueKey<String>(nom),
      child: ValueListenableBuilder<PartieEnSalle?>(
        valueListenable: partie,
        builder: (BuildContext _, PartieEnSalle? p, Widget? _) => p == null
            ? const SizedBox.expand()
            : JeuPointsPage(
                key: ValueKey<String>(p.cle),
                age: p.age,
                lecon: p.lecon,
                onRetour: mener == null ? null : () => mener(null),
                salle: JeuDeLaSalle(partie: partie, mener: mener),
              ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      if (prof) _jeu('prof', (PartieEnSalle? p) => partie.value = p),
      if (eleve) _jeu('eleve', null),
    ],
  );
}

Future<void> _monter(
  WidgetTester tester,
  ValueNotifier<PartieEnSalle?> partie, {
  bool prof = true,
  bool eleve = true,
}) async {
  await tester.pumpWidget(
    hoteCapture(
      _Salle(partie, prof: prof, eleve: eleve),
      surcharges: <Override>[
        lecteurDuJeuProvider.overrideWithValue(FauxLecteurDuJeu.new),
        memoireLivresClasseProvider.overrideWithValue(
          MemoireLivresClasse(StockagePreferencesMemoire(), 'moi'),
        ),
        // Le livre n'est pas ouvert a l'eleve : il voit ce qu'on lui montre.
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => false,
        ),
      ],
    ),
  );
  await _passer(tester, 800);
}

Future<void> _passer(WidgetTester tester, int ms) async {
  for (int t = 0; t < ms; t += 40) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

ValueNotifier<PartieEnSalle?> _ouvrir(
  WidgetTester tester,
  String lecon, [
  AgeLivre age = AgeLivre.enfants,
  int etape = 0,
]) {
  fixerVueCapture(tester, const Size(800, 844), 1);
  final ValueNotifier<PartieEnSalle?> partie = ValueNotifier<PartieEnSalle?>(
    PartieEnSalle(
      support: 'l',
      page: 3,
      lecon: lecon,
      age: age,
      graine: 11,
      etape: etape,
    ),
  );
  addTearDown(partie.dispose);
  return partie;
}

ScenePoints _scene(WidgetTester tester, Finder cote) =>
    tester.widget<ScenePoints>(_dans(cote, find.byType(ScenePoints)));

MoteurPoints _moteur(WidgetTester tester, Finder cote) =>
    _scene(tester, cote).moteur;

List<PosePoint?> _points(WidgetTester tester, Finder cote) {
  final MoteurPoints m = _moteur(tester, cote);
  return <PosePoint?>[
    for (int i = 0; i < m.partie.total; i++) m.partie.pose(i),
  ];
}

String _bulle(WidgetTester tester, Finder cote) => tester
    .widgetList<Text>(
      _dans(_dans(cote, find.byKey(BullePoints.cle)), find.byType(Text)),
    )
    .map((Text x) => x.data ?? '')
    .join(' ');

/// L'enseignant porte un point libre sur la lettre [i].
Future<void> _poser(WidgetTester tester, int i, ZonePoints zone) async {
  final MoteurPoints m = _moteur(tester, _prof);
  final FormeLettre f = m.partie.formes[i];
  final int deja = m.partie.points(i, zone).length;
  final (double x, double y) = f.place(zone, deja + 1, deja);
  final Offset origine = tester.getTopLeft(
    _dans(_prof, find.byType(ScenePoints)),
  );
  final TestGesture g = await tester.startGesture(
    origine + m.points[m.partie.libre!].place,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 40));
  await g.moveTo(origine + m.lettres[i].point(x, y));
  await tester.pump(const Duration(milliseconds: 40));
  await g.up();
  await tester.pump(const Duration(milliseconds: 40));
}

Future<void> _remplir(WidgetTester tester, int i) async {
  final FormeLettre f = _moteur(tester, _prof).partie.formes[i];
  while (_moteur(tester, _prof).partie.points(i, f.zone).length < f.nombre) {
    await _poser(tester, i, f.zone);
  }
}

/// L'enseignant joue jusqu'au phare, ou [pas] tours.
Future<void> _jouerLesPoints(WidgetTester tester, {int? pas}) async {
  final Finder vu = _dans(_prof, find.byKey(JeuPointsPage.vuKey));
  if (vu.evaluate().isNotEmpty) await tester.tap(vu);
  for (int n = 0; n < (pas ?? 400); n++) {
    await _passer(tester, 480);
    if (_dans(
      _prof,
      find.byKey(JeuPointsPage.rejouerKey),
    ).evaluate().isNotEmpty) {
      return;
    }
    if (!_scene(tester, _prof).actif) {
      final Offset o = tester.getTopLeft(
        _dans(_prof, find.byType(ScenePoints)),
      );
      await tester.tapAt(
        o + Offset(_moteur(tester, _prof).plan.taille.width / 2, 90),
      );
      continue;
    }
    final MoteurPoints m = _moteur(tester, _prof);
    final bool seule = m.arrangement == ArrangementPoints.seule;
    for (int i = 0; i < m.partie.lettres.length; i++) {
      if (seule && i != m.devant) continue;
      await _remplir(tester, i);
      if (seule) break;
    }
  }
  if (pas == null) fail('le jeu ne finit pas');
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final AgeLivre age in AgeLivre.values) {
    testWidgets('« Les points », ${age.name} : l eleve voit la meme partie, du '
        'debut au phare, puis celle d apres', (WidgetTester tester) async {
      final ValueNotifier<PartieEnSalle?> partie = _ouvrir(tester, 'L3', age);
      await _monter(tester, partie);
      // L'eleve regarde : aucun bouton, aucun retour, et il ne prend rien.
      expect(_dans(_eleve, find.byKey(JeuPointsPage.vuKey)), findsNothing);
      expect(_dans(_eleve, find.byKey(JeuPointsPage.retourKey)), findsNothing);
      await _jouerLesPoints(tester, pas: 12);
      expect(_scene(tester, _eleve).actif, isFalse);
      await _passer(tester, 3000);
      expect(_points(tester, _eleve), _points(tester, _prof));
      expect(_bulle(tester, _eleve), isNotEmpty);

      await _jouerLesPoints(tester);
      await _passer(tester, 4000);
      expect(_dans(_eleve, find.byKey(JeuPointsPage.rejouerKey)), findsNothing);
      expect(_points(tester, _eleve), _points(tester, _prof));
      expect(_bulle(tester, _eleve), _bulle(tester, _prof));
      expect(tester.takeException(), isNull);

      final List<String> avant = _moteur(tester, _prof).partie.lettres;
      await tester.tap(_dans(_prof, find.byKey(JeuPointsPage.rejouerKey)));
      await _passer(tester, 800);
      expect(partie.value!.manche, 1);
      expect(_moteur(tester, _prof).partie.lettres, isNot(avant));
      expect(
        _moteur(tester, _eleve).partie.lettres,
        _moteur(tester, _prof).partie.lettres,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('un eleve entre au milieu, l enseignant revient sur son jeu : '
      'chacun retrouve la partie ou elle en est', (WidgetTester tester) async {
    final ValueNotifier<PartieEnSalle?> partie = _ouvrir(tester, 'L3');
    await _monter(tester, partie, eleve: false);
    await _jouerLesPoints(tester, pas: 14);
    await _passer(tester, 2600);
    final List<PosePoint?> ici = _points(tester, _prof);
    final int gestes = partie.value!.gestes.length;
    expect(gestes, greaterThan(5));

    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(tester, partie);
    await _passer(tester, 3000);
    expect(partie.value!.gestes, hasLength(gestes));
    expect(_points(tester, _prof), ici);
    expect(_points(tester, _eleve), ici);

    // Et il reprend la main.
    await _passer(tester, 3000);
    final Offset o = tester.getTopLeft(_dans(_prof, find.byType(ScenePoints)));
    if (_scene(tester, _prof).actif) {
      await _remplir(tester, _moteur(tester, _prof).devant);
    } else {
      await tester.tapAt(
        o + Offset(_moteur(tester, _prof).plan.taille.width / 2, 90),
      );
    }
    await _passer(tester, 2000);
    expect(partie.value!.gestes.length, greaterThan(gestes));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final String lecon in <String>['L1', 'L9']) {
    testWidgets('$lecon, une question a la fois : l eleve voit chaque reponse, '
        'et entre au milieu', (WidgetTester tester) async {
      // L'alphabet, aux quatre premieres lettres ensemble.
      const int quatre = 4;
      final bool alphabet = etapesDuJeu(lecon).isNotEmpty;
      final ValueNotifier<PartieEnSalle?> partie = _ouvrir(
        tester,
        lecon,
        AgeLivre.enfants,
        alphabet ? quatre : 0,
      );
      await _monter(tester, partie);
      final PartieLettres p = PartieLettres(
        lecon,
        hasard: HasardPartage(11),
        etape: alphabet ? quatre : null,
      );
      Finder prof(Key k) => _dans(_prof, find.byKey(k));
      Finder eleve(Key k) => _dans(_eleve, find.byKey(k));
      expect(eleve(JeuLettres.commencerKey), findsNothing);
      await tester.tap(prof(JeuLettres.commencerKey));
      await _passer(tester, 400);
      int question = 0;
      while (p.question != null) {
        final QuestionLettres q = p.question!;
        if (!q.modele) {
          await tester.tap(prof(JeuLettres.commencerKey));
          await _passer(tester, 400);
        }
        if (question == 1) {
          // L'eleve perd la salle, et revient.
          await tester.pumpWidget(const SizedBox.shrink());
          await _monter(tester, partie);
          await _passer(tester, 1200);
        }
        final Set<int> pris = <int>{};
        for (final String m in q.morceaux) {
          final int i = <int>[
            for (int k = 0; k < q.choix.length; k++)
              if (q.choix[k] == m && !pris.contains(k)) k,
          ].first;
          pris.add(i);
          // La meme question, aux memes places, chez l'eleve.
          expect(eleve(JeuLettres.cleChoix(i)), findsOneWidget);
          await tester.tap(prof(JeuLettres.cleChoix(i)));
          await _passer(tester, 240);
          p.toucher(m);
        }
        p.suivante();
        question++;
        await _passer(tester, 5600);
        expect(tester.takeException(), isNull);
      }
      expect(prof(JeuLettres.rejouerKey), findsOneWidget);
      expect(eleve(JeuLettres.rejouerKey), findsNothing);
      await tester.tap(prof(JeuLettres.rejouerKey));
      await _passer(tester, 800);
      expect(partie.value!.manche, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('une lettre, six etapes : l eleve voit la meme, du debut a la '
      'fin, et entre au milieu', (WidgetTester tester) async {
    final ValueNotifier<PartieEnSalle?> partie = _ouvrir(
      tester,
      'L1',
      AgeLivre.enfants,
      1,
    );
    await _monter(tester, partie);
    final PartieUneLettre p = PartieUneLettre('ب', hasard: HasardPartage(11));
    Finder prof(Key k) => _dans(_prof, find.byKey(k));
    Finder eleve(Key k) => _dans(_eleve, find.byKey(k));
    expect(eleve(JeuLettres.commencerKey), findsNothing);
    await tester.tap(prof(JeuLettres.commencerKey));
    await _passer(tester, 400);
    while (p.question != null) {
      final QuestionDeLettre q = p.question!;
      if (p.rang == 3) {
        // L'eleve perd la salle, et revient.
        await tester.pumpWidget(const SizedBox.shrink());
        await _monter(tester, partie);
        await _passer(tester, 9000);
      }
      if (q.genre == GenreQuestion.tracer) {
        expect(eleve(JeuUneLettre.montrerKey), findsNothing);
        while (_dans(
          _prof,
          find.byKey(TraceLettre.cle),
        ).evaluate().isNotEmpty) {
          if (prof(JeuUneLettre.montrerKey).evaluate().isNotEmpty) {
            await tester.tap(prof(JeuUneLettre.montrerKey));
          }
          await _passer(tester, 500);
        }
      } else {
        for (final int i in q.bons.take(q.besoin)) {
          expect(eleve(JeuLettres.cleChoix(i)), findsOneWidget);
          await tester.tap(prof(JeuLettres.cleChoix(i)));
          await _passer(tester, 240);
        }
      }
      p.suivante();
      await _passer(tester, 9000);
      expect(tester.takeException(), isNull);
      if (p.question case final QuestionDeLettre q?) {
        final String ici = switch (q.etape) {
          EtapeLettre.points => t.livresClasse.uneLettre.points,
          EtapeLettre.son => t.livresClasse.uneLettre.son,
          EtapeLettre.seule => t.livresClasse.uneLettre.seule,
          EtapeLettre.formes => t.livresClasse.uneLettre.formes,
          EtapeLettre.ecrire => t.livresClasse.uneLettre.ecrire,
          EtapeLettre.mots => t.livresClasse.uneLettre.mots,
        };
        expect(_dans(_prof, find.text(ici)), findsOneWidget);
        expect(_dans(_eleve, find.text(ici)), findsOneWidget);
      }
    }
    expect(prof(JeuLettres.rejouerKey), findsOneWidget);
    expect(eleve(JeuLettres.rejouerKey), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('l eleve ne touche a rien ; le retour de l enseignant ferme chez '
      'tous', (WidgetTester tester) async {
    final ValueNotifier<PartieEnSalle?> partie = _ouvrir(tester, 'L3');
    await _monter(tester, partie);
    await tester.tapAt(tester.getCenter(_eleve));
    await _passer(tester, 400);
    expect(partie.value!.gestes, isEmpty);
    expect(find.text(t.livresClasse.jeuPoints.aToi), findsNothing);
    await tester.tap(_dans(_prof, find.byKey(JeuPointsPage.retourKey)));
    await _passer(tester, 200);
    expect(partie.value, isNull);
    expect(find.byType(JeuPointsPage), findsNothing);
  });
}
