// Une lettre, en six etapes : les vingt-huit, jouees au doigt du debut a la fin.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/livres_classe/partie_une_lettre.dart';
import 'package:rewayah_academy/core/livres_classe/traits_des_lettres.g.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/choix_etape.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_lettres.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_une_lettre.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/trace_lettre.dart';
import 'package:rewayah_academy/features/livres_classe/voix_du_jeu.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_lecteur_du_jeu.dart';

late FauxLecteurDuJeu _son;
late MemoireLivresClasse _memoire;

Future<void> _passer(WidgetTester tester, int ms) async {
  for (int t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _ouvrir(
  WidgetTester tester,
  String lettre, {
  AgeLivre age = AgeLivre.enfants,
  Size ecran = const Size(390, 844),
}) async {
  fixerVueCapture(tester, ecran, 1);
  await _memoire.garderEtapeDuJeu('L1', etapesDuJeu('L1').indexOf(lettre));
  await tester.pumpWidget(
    hoteCapture(
      JeuPointsPage(
        key: UniqueKey(),
        age: age,
        lecon: 'L1',
        onRetour: () {},
        hasard: math.Random(5),
      ),
      surcharges: <Override>[
        memoireLivresClasseProvider.overrideWithValue(_memoire),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        lecteurDuJeuProvider.overrideWithValue(() => _son),
      ],
    ),
  );
  await _passer(tester, 800);
}

/// Une image de l'ecran, quand on la demande (`--dart-define=CAPTURE_DIR`).
Future<void> _photo(WidgetTester tester, String nom) async {
  if (dossierCapture == null) return;
  final OffsetLayer couche =
      tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final ui.Rect tout = Offset.zero & tester.view.physicalSize;
  await tester.runAsync(() async {
    final ui.Image image = await couche.toImage(tout);
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    final File fichier = File(cheminSortie(nom));
    await fichier.parent.create(recursive: true);
    await fichier.writeAsBytes(png!.buffer.asUint8List());
  });
}

/// Ecrit la lettre : chaque trait, le doigt un peu a cote, puis les points.
Future<void> _tracer(WidgetTester tester, String lettre) async {
  final Rect r = tester.getRect(find.byKey(TraceLettre.cle));
  final ({Offset origine, double em}) c = cadrerLettre(lettre, r.size);
  Offset la((double, double) p) =>
      r.topLeft + c.origine + Offset(p.$1, p.$2) * c.em + const Offset(6, 4);
  for (final List<(double, double)> trait in traitsDesLettres[lettre]!) {
    final TestGesture g = await tester.startGesture(la(trait.first));
    for (int i = 1; i < trait.length; i++) {
      for (int k = 1; k <= 4; k++) {
        await g.moveTo(Offset.lerp(la(trait[i - 1]), la(trait[i]), k / 4)!);
      }
    }
    await g.up();
    await _passer(tester, 100);
  }
  final FormeLettre f = formesDesLettres[lettre]!;
  for (int i = 0; i < f.nombre; i++) {
    await tester.tapAt(la(f.place(f.zone, f.nombre, i)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _jouer(
  WidgetTester tester,
  PartieUneLettre p, {
  String? photos,
}) async {
  Future<void> photo(String nom) async =>
      photos == null ? null : await _photo(tester, '$photos-$nom.png');
  await photo('0-debut');
  await tester.tap(find.byKey(JeuLettres.commencerKey));
  await _passer(tester, 400);
  EtapeLettre? avant = EtapeLettre.points;
  while (p.question != null) {
    final QuestionDeLettre q = p.question!;
    if (q.etape != avant) {
      // Ce qui se montre avant de demander.
      await photo('${q.etape.index + 1}-a-voir');
      await _passer(tester, 9000);
    }
    avant = q.etape;
    await photo('${q.etape.index + 1}-${q.genre.name}-${p.rang}');
    if (q.genre == GenreQuestion.tracer) {
      await _tracer(tester, p.lettre);
      q.bons.forEach(p.toucher);
    } else {
      for (final int i in q.bons.take(q.besoin)) {
        await tester.tap(find.byKey(JeuLettres.cleChoix(i)));
        await _passer(tester, 150);
        p.toucher(i);
      }
    }
    expect(tester.takeException(), isNull, reason: '${p.lettre} ${q.genre}');
    if (q.genre == GenreQuestion.dansLeMot) await photo('6-trouve-${p.rang}');
    p.suivante();
    await _passer(tester, p.question?.etape == q.etape ? 2400 : 1900);
  }
  await _passer(tester, 800);
  await photo('7-fin');
  expect(find.byKey(JeuLettres.rejouerKey), findsOneWidget);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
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
    _memoire = MemoireLivresClasse(StockagePreferencesMemoire(), 'moi');
    VoixDuJeu.oublier();
    JeuUneLettre.oublier();
    JeuLettres.oublier();
  });

  const List<(AgeLivre, Size)> ecrans = <(AgeLivre, Size)>[
    (AgeLivre.enfants, Size(390, 844)),
    (AgeLivre.adolescents, Size(820, 1180)),
    (AgeLivre.adultes, Size(1280, 800)),
    (AgeLivre.enfants, Size(844, 390)),
    (AgeLivre.enfants, Size(320, 568)),
  ];
  final List<String> lettres = etapesDeLAlphabet.join().split('');
  for (final (int i, String lettre) in lettres.indexed) {
    final (AgeLivre age, Size ecran) = ecrans[i % ecrans.length];
    testWidgets('$lettre, ${age.name}, $ecran : ses six etapes, sans aide', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, lettre, age: age, ecran: ecran);
      final PartieUneLettre p = PartieUneLettre(lettre, hasard: math.Random(5));
      await _jouer(tester, p, photos: 'lettre-${i + 1}');
      expect(
        find.textContaining(t.historique.compteRendu.etatARenforcer),
        findsNothing,
      );
      expect(_son.joues, contains(lettresDites[lettre]));
      expect(await _memoire.lettresApprises(), contains(lettre));
      expect(
        (await _memoire.etapeDuJeu('L1')).etape,
        etapesDuJeu('L1').indexOf(lettre) + 1,
      );
    });
  }

  testWidgets('couper tout droit n ecrit pas la lettre', (
    WidgetTester tester,
  ) async {
    int faits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TraceLettre(
            lettre: 'ح',
            faits: 0,
            demo: false,
            palette: AppPaletteJeu.mer,
            onGeste: () => faits++,
          ),
        ),
      ),
    );
    final Rect r = tester.getRect(find.byKey(TraceLettre.cle));
    final ({Offset origine, double em}) c = cadrerLettre('ح', r.size);
    final List<(double, double)> trait = traitsDesLettres['ح']!.last;
    Offset la((double, double) p) =>
        r.topLeft + c.origine + Offset(p.$1, p.$2) * c.em;
    final TestGesture g = await tester.startGesture(la(trait.first));
    await g.moveTo(la(trait.last));
    await g.up();
    expect(faits, 0);
  });

  testWidgets('« Montre-moi » ecrit le trait, puis l eleve continue', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, 'ا');
    final PartieUneLettre p = PartieUneLettre('ا', hasard: math.Random(5));
    await tester.tap(find.byKey(JeuLettres.commencerKey));
    await _passer(tester, 400);
    while (p.question!.genre != GenreQuestion.tracer) {
      final QuestionDeLettre q = p.question!;
      for (final int i in q.bons.take(q.besoin)) {
        await tester.tap(find.byKey(JeuLettres.cleChoix(i)));
        await _passer(tester, 150);
      }
      p.suivante();
      await _passer(tester, 9000);
    }
    await tester.tap(find.byKey(JeuUneLettre.montrerKey));
    await _passer(tester, 5000);
    expect(find.byKey(TraceLettre.cle), findsNothing);
  });

  testWidgets('une erreur : on regarde encore ; deux : on la montre ; elle est '
      'a renforcer', (WidgetTester tester) async {
    await _ouvrir(tester, 'ب', age: AgeLivre.adultes);
    final PartieUneLettre p = PartieUneLettre('ب', hasard: math.Random(5));
    await tester.tap(find.byKey(JeuLettres.commencerKey));
    await _passer(tester, 400);
    await tester.tap(find.byKey(JeuLettres.cleChoix(3)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.livresClasse.uneLettre.vous.pasCa), findsOneWidget);
    await _passer(tester, 2500);
    await tester.tap(find.byKey(JeuLettres.cleChoix(2)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.livresClasse.jeuLettres.vous.laVoila), findsOneWidget);
    await _passer(tester, 2500);
    await tester.tap(find.byKey(JeuLettres.cleChoix(1)));
    await _passer(tester, 1500);
    p.suivante();
    // La suite, sans faute.
    while (p.question != null) {
      final QuestionDeLettre q = p.question!;
      if (q.genre == GenreQuestion.tracer) {
        await _tracer(tester, 'ب');
      } else {
        for (final int i in q.bons.take(q.besoin)) {
          await tester.tap(find.byKey(JeuLettres.cleChoix(i)));
          await _passer(tester, 150);
        }
      }
      p.suivante();
      await _passer(tester, 9000);
    }
    expect(
      find.textContaining(t.historique.compteRendu.etatARenforcer),
      findsOneWidget,
    );
    expect((await _memoire.etapeDuJeu('L1')).aRevoir, <String>['ب']);
  });

  testWidgets('le choix : les vingt-huit lettres, et celles deja apprises', (
    WidgetTester tester,
  ) async {
    await _memoire.garderLettreApprise('ا');
    await _ouvrir(tester, 'ت', ecran: const Size(320, 568));
    await tester.tap(find.byKey(BoutonEtape.cle));
    await _passer(tester, 800);
    for (int i = 0; i < etapesDuJeu('L1').length; i++) {
      expect(find.byKey(BoutonEtape.cleEtape(i)), findsOneWidget);
    }
    await _photo(tester, 'lettre-choix.png');
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(BoutonEtape.cleEtape(1)));
    await _passer(tester, 800);
    expect(tester.widget<JeuUneLettre>(find.byType(JeuUneLettre)).lettre, 'ب');
  });
}
