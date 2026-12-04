// FLUIDITE-2 (directeur, 03/12/2026, video de son telephone Android) : la
// feuille du bas sautait de hauteur sans animation quand un resultat de
// recherche changeait, et quand le clavier s'ouvrait ou se fermait ; la
// recherche partait avec la liste quand on la faisait defiler.
//
// Ce que ces tests prouvent, sur le composant central `AppBottomSheet` :
// 1. une feuille `hauteurPleine` garde la meme hauteur apres une recherche
//    sans resultat (et apres « Effacer ») ;
// 2. son en-tete fixe (la recherche) reste visible quand la liste defile ;
// 3. quand le clavier s'ouvre d'un coup (300 px en une image, cas de la
//    PWA), aucune image ne fait bouger le bord de la feuille de plus de
//    120 px ;
// 4. une feuille a la hauteur de son contenu descend en douceur quand elle
//    raccourcit, et prend tout de suite sa hauteur quand elle grandit (rien
//    n'est jamais rogne, tout ce qui est peint se touche) ;
// 5. en mouvement reduit, rien ne s'anime (comme tout `lib/core`).
//
// Les tests « temoin » rejouent le meme scenario avec le code de CETTE
// branche, en mouvement reduit et sans `hauteurPleine` ni en-tete fixe : ils
// montrent ce que ces reglages evitent. Ils ne rendent PAS le code de `main`
// (revue finale de #821 : l'ancien libelle « rendu de main » etait faux). Les
// contre-preuves contre le code d'avant sont faites a part, en remettant le
// fichier d'avant (messages des commits de la revue finale).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';

import '../support/harnais.dart';

const Key _cleRecherche = ValueKey<String>('fluidite-recherche');
const Size _telephone = Size(390, 844);

/// 40 lignes, filtrees par la saisie.
class _Liste extends StatelessWidget {
  const _Liste({required this.recherche});

  final TextEditingController recherche;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: recherche,
    builder: (BuildContext _, Widget? _) {
      final List<int> lignes = <int>[
        for (int i = 0; i < 40; i++)
          if ('Pays $i'.contains(recherche.text)) i,
      ];
      if (lignes.isEmpty) return const Text('Aucun pays');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final int i in lignes)
            SizedBox(
              key: ValueKey<String>('ligne-$i'),
              height: 56,
              child: Text('Pays $i'),
            ),
        ],
      );
    },
  );
}

Future<void> _ouvrir(
  WidgetTester tester, {
  bool hauteurPleine = true,
  bool enteteFixe = true,
  bool reduit = false,
  Size vue = _telephone,
  String? libelleFermer,
  bool web = true,
  double texte = 1,
  bool rechercheFixe = true,
  String texteInitial = '',
}) async {
  // Le retrait anime vaut pour le web seul (la fenetre saute d'un coup) ;
  // `web: false` rejoue Android et iOS natifs.
  final bool avant = AppBottomSheet.clavierAnime;
  AppBottomSheet.clavierAnime = web;
  addTearDown(() => AppBottomSheet.clavierAnime = avant);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = vue;
  addTearDown(tester.view.reset);
  if (texte != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = texte;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  if (reduit) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    hote(
      Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            onPressed: () {
              final TextEditingController recherche = TextEditingController(
                text: texteInitial,
              );
              final Widget champ = ChampRecherche(
                cleChamp: _cleRecherche,
                controleur: recherche,
                libelle: 'Chercher un pays',
                aide: 'Nom du pays',
              );
              AppBottomSheet.ouvrir<void>(
                context,
                titre: 'Choisir un pays',
                libelleFermer: libelleFermer,
                hauteurPleine: hauteurPleine,
                rechercheFixe: enteteFixe && rechercheFixe ? recherche : null,
                enteteFixe: enteteFixe
                    ? (BuildContext _) => LibererAvecLaFeuille(
                        objets: <ChangeNotifier>[recherche],
                        child: champ,
                      )
                    : null,
                constructeur: (BuildContext _) => enteteFixe
                    ? _Liste(recherche: recherche)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          champ,
                          _Liste(recherche: recherche),
                        ],
                      ),
              );
            },
            child: const Text('Ouvrir'),
          ),
        ),
      ),
      surcharges: <Override>[
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ouvrir'));
  await tester.pumpAndSettle();
}

Rect _feuille(WidgetTester tester) =>
    tester.getRect(find.byType(AppBottomSheet));

/// Fait monter le clavier de [hauteur] en une seule image, puis releve le
/// bord de la feuille a chaque image (16 ms) jusqu'a l'arret. Rend le plus
/// grand deplacement d'une image a l'autre, du bas et du haut.
Future<({double bas, double haut})> _sautMaxClavier(
  WidgetTester tester,
  double hauteur,
) async {
  Rect avant = _feuille(tester);
  tester.view.viewInsets = FakeViewPadding(bottom: hauteur);
  double bas = 0;
  double haut = 0;
  for (int i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    final Rect apres = _feuille(tester);
    bas = (apres.bottom - avant.bottom).abs() > bas
        ? (apres.bottom - avant.bottom).abs()
        : bas;
    haut = (apres.top - avant.top).abs() > haut
        ? (apres.top - avant.top).abs()
        : haut;
    avant = apres;
  }
  return (bas: bas, haut: haut);
}

void main() {
  testWidgets(
    'hauteur pleine : la feuille garde sa hauteur apres une recherche sans '
    'resultat, puis apres Effacer',
    (WidgetTester tester) async {
      await _ouvrir(tester);
      final Rect ouverte = _feuille(tester);
      // 90 % de l'ecran : la hauteur permise, d'emblee.
      expect(
        ouverte.height,
        moreOrLessEquals(AppBottomSheet.hauteurMaxFeuille(_telephone.height)),
      );

      await tester.enterText(find.byKey(_cleRecherche), 'zzz');
      await tester.pump();
      expect(find.text('Aucun pays'), findsOneWidget);
      expect(_feuille(tester), ouverte);
      await tester.pumpAndSettle();
      expect(_feuille(tester), ouverte);

      await tester.enterText(find.byKey(_cleRecherche), '');
      await tester.pumpAndSettle();
      expect(find.text('Pays 0'), findsOneWidget);
      expect(_feuille(tester), ouverte);
      debugPrint(
        'FLUIDITE-2 apres : bord haut ${ouverte.top} -> '
        '${_feuille(tester).top} (aucun resultat), ecart 0',
      );
    },
  );

  testWidgets(
    'temoin (cette branche, mouvement reduit, sans hauteur pleine) : la '
    "feuille se retracte d'un coup quand la recherche ne trouve rien",
    (WidgetTester tester) async {
      await _ouvrir(
        tester,
        hauteurPleine: false,
        enteteFixe: false,
        reduit: true,
      );
      final Rect ouverte = _feuille(tester);
      await tester.enterText(find.byKey(_cleRecherche), 'zzz');
      await tester.pump();
      final Rect vide = _feuille(tester);
      debugPrint(
        'FLUIDITE-2 temoin : bord haut ${ouverte.top} -> ${vide.top} '
        'en une image (${vide.top - ouverte.top} px)',
      );
      expect(vide.top - ouverte.top, greaterThan(200));
    },
  );

  testWidgets(
    "l'en-tete fixe (la recherche) reste visible quand la liste defile",
    (WidgetTester tester) async {
      await _ouvrir(tester);
      final Rect feuille = _feuille(tester);
      final Rect champAvant = tester.getRect(find.byKey(_cleRecherche));
      await tester.drag(
        find.byKey(const ValueKey<String>('ligne-3')),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      // La liste a bien defile ...
      expect(
        find.byKey(const ValueKey<String>('ligne-0')).hitTestable(),
        findsNothing,
      );
      // ... et la recherche n'a pas bouge, dans la feuille, touchable.
      final Rect champApres = tester.getRect(find.byKey(_cleRecherche));
      expect(champApres, champAvant);
      expect(champApres.top, greaterThanOrEqualTo(feuille.top));
      expect(find.byKey(_cleRecherche).hitTestable(), findsOneWidget);
      expect(find.text('Choisir un pays').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'web : clavier, aucune image ne fait sauter la feuille de plus de 120 px, '
    "meme quand le clavier arrive d'un coup",
    (WidgetTester tester) async {
      await _ouvrir(tester);
      final Rect ouverte = _feuille(tester);
      final ({double bas, double haut}) saut = await _sautMaxClavier(
        tester,
        300,
      );
      debugPrint(
        'FLUIDITE-2 apres : clavier 300 px en une image, plus grand '
        'saut par image ${saut.bas.toStringAsFixed(1)} px (bas), '
        '${saut.haut.toStringAsFixed(1)} px (haut)',
      );
      expect(saut.bas, lessThanOrEqualTo(120));
      // Le haut de la feuille ne bouge pas : seule la place du corps change.
      expect(saut.haut, 0);
      expect(_feuille(tester).top, ouverte.top);
      // Le clavier est bien evite, au terme de l'animation.
      expect(
        _feuille(tester).bottom,
        moreOrLessEquals(_telephone.height - 300),
      );
    },
  );

  testWidgets(
    'web : clavier en 5 pas de 40 ms (0 a 300), la hauteur visible change '
    'progressivement',
    (WidgetTester tester) async {
      await _ouvrir(tester);
      double precedent = _feuille(tester).bottom;
      double sautMax = 0;
      for (int pas = 1; pas <= 5; pas++) {
        tester.view.viewInsets = FakeViewPadding(bottom: 60.0 * pas);
        for (int i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 13));
          final double bas = _feuille(tester).bottom;
          if ((bas - precedent).abs() > sautMax) {
            sautMax = (bas - precedent).abs();
          }
          precedent = bas;
        }
      }
      await tester.pumpAndSettle();
      expect(sautMax, lessThanOrEqualTo(120));
      expect(
        _feuille(tester).bottom,
        moreOrLessEquals(_telephone.height - 300),
      );
    },
  );

  testWidgets(
    'temoin (cette branche, mouvement reduit, retrait natif, sans hauteur '
    'pleine) : le clavier fait sauter la feuille de 300 px en une image',
    (WidgetTester tester) async {
      await _ouvrir(
        tester,
        hauteurPleine: false,
        enteteFixe: false,
        reduit: true,
        web: false,
      );
      final ({double bas, double haut}) saut = await _sautMaxClavier(
        tester,
        300,
      );
      debugPrint(
        'FLUIDITE-2 temoin : clavier 300 px, plus grand saut par '
        'image ${saut.bas} px (bas), ${saut.haut} px (haut)',
      );
      expect(saut.bas, greaterThan(120));
    },
  );

  testWidgets(
    'hauteur du contenu : un changement de hauteur s\'anime sur plusieurs '
    'images, jamais d\'un coup',
    (WidgetTester tester) async {
      await _ouvrir(tester, hauteurPleine: false, enteteFixe: false);
      Rect avant = _feuille(tester);
      final Rect ouverte = avant;
      await tester.enterText(find.byKey(_cleRecherche), 'zzz');
      double sautMax = 0;
      int images = 0;
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final Rect apres = _feuille(tester);
        final double pas = (apres.top - avant.top).abs();
        if (pas > 0.5) images++;
        if (pas > sautMax) sautMax = pas;
        avant = apres;
      }
      await tester.pumpAndSettle();
      debugPrint(
        'FLUIDITE-2 apres (feuille a la hauteur du contenu) : bord '
        'haut ${ouverte.top} -> ${_feuille(tester).top}, plus grand saut '
        'par image ${sautMax.toStringAsFixed(1)} px',
      );
      // La feuille finit bien plus petite (elle suit son contenu) ...
      expect(_feuille(tester).top - ouverte.top, greaterThan(200));
      // ... mais en glissant sur au moins 8 images (180 ms), aucune ne
      // faisant plus du quart du chemin (temoin : tout en une image).
      final double total = _feuille(tester).top - ouverte.top;
      debugPrint(
        'FLUIDITE-2 apres : $images images, pas maximal '
        '${(100 * sautMax / total).toStringAsFixed(0)} % du chemin',
      );
      expect(images, greaterThanOrEqualTo(8));
      expect(sautMax, lessThan(total / 4));
    },
  );

  testWidgets('hauteur du contenu : quand elle grandit, tout le contenu arrive '
      'entier et se touche des la premiere image (rien n est rogne)', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, hauteurPleine: false, enteteFixe: false);
    final Rect ouverte = _feuille(tester);
    await tester.enterText(find.byKey(_cleRecherche), 'zzz');
    await tester.pumpAndSettle();
    // « Effacer » : les 40 lignes reviennent.
    await tester.enterText(find.byKey(_cleRecherche), '');
    await tester.pump();
    // Avant (AnimatedSize, CI de #821) : la feuille grandissait sur 180 ms
    // et rognait les lignes revenues ; un toucher tombait sur le fond.
    expect(_feuille(tester).top, moreOrLessEquals(ouverte.top));
    expect(
      find.byKey(const ValueKey<String>('ligne-0')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('web, mouvement reduit : le retrait du clavier est immediat', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, reduit: true);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump();
    expect(_feuille(tester).bottom, moreOrLessEquals(_telephone.height - 300));
  });

  testWidgets(
    'la saisie survit a la fermeture : le controleur est libere une fois, '
    'sans erreur',
    (WidgetTester tester) async {
      await _ouvrir(tester);
      await tester.enterText(find.byKey(_cleRecherche), 'Pays 1');
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(find.byType(AppBottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'bureau : la boite devenue la fenetre garde une seule croix, et la '
    'recherche reste en haut quand la liste defile',
    (WidgetTester tester) async {
      await _ouvrir(
        tester,
        vue: const Size(1280, 800),
        libelleFermer: 'Fermer',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(AppBottomSheet.cleFermer), findsOneWidget);
      final Rect champAvant = tester.getRect(find.byKey(_cleRecherche));
      await tester.dragFrom(const Offset(640, 600), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('ligne-0')).hitTestable(),
        findsNothing,
      );
      expect(tester.getRect(find.byKey(_cleRecherche)), champAvant);
      expect(find.byKey(AppBottomSheet.cleFermer), findsOneWidget);
    },
  );

  testWidgets(
    'natif (Android, iOS) : le retrait suit le clavier tel que le systeme '
    "l'anime, sans second amorti",
    (WidgetTester tester) async {
      await _ouvrir(tester, web: false);
      final Rect ouverte = _feuille(tester);
      // Le systeme envoie le clavier image par image : la feuille suit
      // chaque valeur a l'image meme, sans retard.
      for (final double clavier in <double>[60, 150, 240, 300]) {
        tester.view.viewInsets = FakeViewPadding(bottom: clavier);
        await tester.pump();
        expect(
          _feuille(tester).bottom,
          moreOrLessEquals(_telephone.height - clavier),
        );
        expect(_feuille(tester).top, ouverte.top);
      }
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(AnimatedPadding),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('web : le retrait du clavier passe par un AnimatedPadding', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(AnimatedPadding),
      ),
      findsOneWidget,
    );
  });

  // Revue adverse de #821 (pilote, 04/12/2026) : sur le web, le champ touche
  // en bas d'une feuille haute passait sous le clavier jusqu'a la premiere
  // frappe (le curseur etait recale quand le retrait anime valait encore 0).
  for (final bool web in <bool>[true, false]) {
    testWidgets(
      '${web ? 'web' : 'natif'} : le champ du bas d une feuille haute est '
      'entierement visible au-dessus du clavier, sans frappe',
      (WidgetTester tester) async {
        final bool avant = AppBottomSheet.clavierAnime;
        AppBottomSheet.clavierAnime = web;
        addTearDown(() => AppBottomSheet.clavierAnime = avant);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = _telephone;
        addTearDown(tester.view.reset);
        const Key cleChamp = ValueKey<String>('fluidite-champ-bas');
        await tester.pumpWidget(
          hote(
            Builder(
              builder: (BuildContext context) => Center(
                child: TextButton(
                  onPressed: () => AppBottomSheet.ouvrir<void>(
                    context,
                    titre: 'Motif',
                    constructeur: (BuildContext _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (int i = 0; i < 9; i++)
                          SizedBox(height: 56, child: Text('Ligne $i')),
                        const TextField(
                          key: cleChamp,
                          decoration: InputDecoration(labelText: 'Motif'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Ouvrir'),
                ),
              ),
            ),
            surcharges: <Override>[
              serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
            ],
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ouvrir'));
        await tester.pumpAndSettle();
        // Le champ est en bas de la feuille, visible avant le clavier.
        await tester.ensureVisible(find.byKey(cleChamp));
        await tester.pumpAndSettle();
        await tester.showKeyboard(find.byKey(cleChamp));
        await tester.pump();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        final Rect champ = tester.getRect(
          find.descendant(
            of: find.byKey(cleChamp),
            matching: find.byType(InputDecorator),
          ),
        );
        debugPrint(
          'FLUIDITE-2 clavier ${web ? 'web' : 'natif'} : champ ${champ.top} '
          '-> ${champ.bottom}, haut du clavier ${_telephone.height - 300}',
        );
        expect(champ.bottom, lessThanOrEqualTo(_telephone.height - 300 + 0.5));
        expect(champ.top, greaterThanOrEqualTo(0));
      },
    );
  }

  // Revue adverse de #821 (pilote, 04/12/2026) : la hauteur pleine ne vaut
  // que pendant que la liste de choix existe (feuille_exception_pause,
  // menu_corrections_dossier).
  testWidgets(
    'hauteurPleineSi : apres le choix, la feuille reprend la hauteur de son '
    'contenu, en douceur',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _telephone;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          Builder(
            builder: (BuildContext context) => Center(
              child: TextButton(
                onPressed: () {
                  final ValueNotifier<bool> choix = ValueNotifier<bool>(true);
                  AppBottomSheet.ouvrir<void>(
                    context,
                    titre: 'Choisir un eleve',
                    hauteurPleineSi: choix,
                    constructeur: (BuildContext _) => LibererAvecLaFeuille(
                      objets: <ChangeNotifier>[choix],
                      child: ValueListenableBuilder<bool>(
                        valueListenable: choix,
                        builder: (BuildContext _, bool liste, Widget? _) =>
                            liste
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  for (int i = 0; i < 3; i++)
                                    TextButton(
                                      key: ValueKey<String>('eleve-$i'),
                                      onPressed: () => choix.value = false,
                                      child: Text('Eleve $i'),
                                    ),
                                ],
                              )
                            : const SizedBox(
                                key: ValueKey<String>('formulaire'),
                                height: 120,
                              ),
                      ),
                    ),
                  );
                },
                child: const Text('Ouvrir'),
              ),
            ),
          ),
          surcharges: <Override>[
            serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      // Pendant le choix : toute la hauteur permise, malgre trois lignes.
      final Rect pleine = _feuille(tester);
      expect(
        pleine.height,
        moreOrLessEquals(
          AppBottomSheet.hauteurMaxFeuille(_telephone.height),
          epsilon: 1,
        ),
      );
      await tester.tap(find.byKey(const ValueKey<String>('eleve-1')));
      double pasMax = 0;
      int images = 0;
      Rect avant = _feuille(tester);
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final Rect apres = _feuille(tester);
        final double pas = (apres.top - avant.top).abs();
        if (pas > 0.5) images++;
        if (pas > pasMax) pasMax = pas;
        avant = apres;
      }
      await tester.pumpAndSettle();
      final Rect finale = _feuille(tester);
      final Rect formulaire = tester.getRect(
        find.byKey(const ValueKey<String>('formulaire')),
      );
      debugPrint(
        'FLUIDITE-2 hauteurPleineSi : ${pleine.height} -> ${finale.height} '
        'px, $images images, pas maximal ${pasMax.toStringAsFixed(1)} px',
      );
      // La feuille finit a la hauteur de son contenu : le formulaire, le
      // titre et les marges, aucun grand vide sous le formulaire.
      expect(finale.height, lessThan(pleine.height / 2));
      expect(finale.bottom - formulaire.bottom, lessThan(80));
      // En douceur : plusieurs images, aucune ne faisant plus du quart du
      // chemin.
      expect(images, greaterThanOrEqualTo(8));
      expect(pasMax, lessThan((pleine.height - finale.height) / 4));
    },
  );

  // Revue adverse de 6d6bbd36 (pilote, 04/12/2026, point 5) : quand la
  // recherche partait (eleve ou famille choisis), le haut de la feuille
  // tombait d'un coup de la hauteur de l'en-tete avant de descendre en
  // douceur. Le retrait de l'en-tete fait maintenant partie de la meme
  // descente.
  for (final bool reduit in <bool>[false, true]) {
    testWidgets(
      'hauteurPleineSi avec en-tete fixe : le retrait de l en-tete fait '
      'partie de la descente douce${reduit ? ' (mouvement reduit)' : ''}',
      (WidgetTester tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = _telephone;
        addTearDown(tester.view.reset);
        if (reduit) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        await tester.pumpWidget(
          hote(
            Builder(
              builder: (BuildContext context) => Center(
                child: TextButton(
                  onPressed: () {
                    final ValueNotifier<bool> choix = ValueNotifier<bool>(true);
                    AppBottomSheet.ouvrir<void>(
                      context,
                      titre: 'Choisir un eleve',
                      hauteurPleineSi: choix,
                      enteteFixe: (BuildContext _) => const SizedBox(
                        key: ValueKey<String>('entete'),
                        height: 96,
                      ),
                      constructeur: (BuildContext _) => LibererAvecLaFeuille(
                        objets: <ChangeNotifier>[choix],
                        child: ValueListenableBuilder<bool>(
                          valueListenable: choix,
                          builder: (BuildContext _, bool liste, Widget? _) =>
                              liste
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    for (int i = 0; i < 3; i++)
                                      TextButton(
                                        key: ValueKey<String>('eleve-$i'),
                                        onPressed: () => choix.value = false,
                                        child: Text('Eleve $i'),
                                      ),
                                  ],
                                )
                              : const SizedBox(
                                  key: ValueKey<String>('formulaire'),
                                  height: 120,
                                ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Ouvrir'),
                ),
              ),
            ),
            surcharges: <Override>[
              serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
            ],
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ouvrir'));
        await tester.pumpAndSettle();
        final Rect pleine = _feuille(tester);
        await tester.tap(find.byKey(const ValueKey<String>('eleve-1')));
        // L'image ou l'en-tete part, avant tout pas de l'animation.
        await tester.pump();
        final double premier = (_feuille(tester).top - pleine.top).abs();
        final List<double> pas = <double>[];
        Rect avant = _feuille(tester);
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final Rect apres = _feuille(tester);
          pas.add((apres.top - avant.top).abs());
          avant = apres;
        }
        await tester.pumpAndSettle();
        final Rect finale = _feuille(tester);
        debugPrint(
          'FLUIDITE-2 retrait de l en-tete${reduit ? ' (reduit)' : ''} : '
          '${pleine.top} -> ${finale.top}, image du retrait $premier px, '
          'pas ${pas.map((double p) => p.toStringAsFixed(1)).join(' ')}',
        );
        expect(find.byKey(const ValueKey<String>('entete')), findsNothing);
        expect(finale.top, greaterThan(pleine.top + 300));
        if (reduit) {
          // En mouvement reduit, la feuille prend sa hauteur d'un coup.
          expect(premier, greaterThan(300));
          return;
        }
        // L'image ou l'en-tete part ne fait pas tomber le haut de la
        // feuille : 8 points au plus.
        expect(premier, lessThanOrEqualTo(8));
        // Puis la descente, en douceur : plusieurs images, aucune ne faisant
        // plus du quart du chemin.
        final List<double> mouvement = <double>[
          for (final double p in pas)
            if (p > 0.5) p,
        ];
        expect(mouvement.length, greaterThanOrEqualTo(8));
        for (final double p in pas) {
          expect(p, lessThan((finale.top - pleine.top) / 4));
        }
      },
    );
  }

  // Revue finale de #821 (pilote, 04/12/2026, point 1) : clavier ouvert sur
  // une vue basse, ou texte a 200 %, la poignee, le titre et le champ fixe
  // ne laissaient plus de place a la liste.
  for (final (String nom, double texte) in <(String, double)>[
    ('texte 100 %', 1),
    ('texte 200 %', 2),
  ]) {
    for (final bool web in <bool>[true, false]) {
      testWidgets(
        '640 px de haut, clavier de 300 px, $nom, ${web ? 'web' : 'natif'} : '
        'au moins une ligne de resultat est visible',
        (WidgetTester tester) async {
          const Size vue = Size(390, 640);
          await _ouvrir(tester, vue: vue, texte: texte, web: web);
          await tester.showKeyboard(find.byKey(_cleRecherche));
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          const double hautDuClavier = 640 - 300;
          final List<Rect> visibles = <Rect>[
            for (int i = 0; i < 40; i++)
              if (find
                  .byKey(ValueKey<String>('ligne-$i'))
                  .hitTestable()
                  .evaluate()
                  .isNotEmpty)
                tester.getRect(find.byKey(ValueKey<String>('ligne-$i'))),
          ].where((Rect r) => r.top >= 0 && r.bottom <= hautDuClavier).toList();
          debugPrint(
            'FLUIDITE-2 vue basse ($nom, ${web ? 'web' : 'natif'}) : '
            '${visibles.length} ligne(s) entiere(s) au-dessus du clavier',
          );
          expect(visibles, isNotEmpty);
          // Le champ de recherche reste joignable, au-dessus du clavier.
          final Rect champ = tester.getRect(find.byKey(_cleRecherche));
          expect(champ.bottom, lessThanOrEqualTo(hautDuClavier));
        },
      );
    }
  }

  // Revue adverse de 6d6bbd36 (pilote, 04/12/2026, point 2) : en paysage,
  // ou sur un iPhone SE a 115 %, la hauteur sautait a chaque frappe.
  // Revue adverse finale (arbitrage du pilote du 04/12/2026, point 1) : la
  // vue basse se decide desormais avec le clavier ; la feuille peut donc
  // basculer quand il s'ouvre (toute la feuille defile), mais rien ne
  // deborde, le champ reste au-dessus du clavier, et le bord haut ne bouge
  // toujours pas a la frappe.
  for (final (String nom, Size vue, double texte, double clavier)
      in <(String, Size, double, double)>[
        ('paysage 915x412', const Size(915, 412), 1, 180),
        ('iPhone SE 375x667 a 115 %', const Size(375, 667), 1.15, 260),
      ]) {
    for (final bool web in <bool>[true, false]) {
      testWidgets(
        '$nom, clavier de ${clavier.toInt()}, ${web ? 'web' : 'natif'} : '
        'rien ne deborde, le champ reste au-dessus du clavier, le bord haut '
        'reste stable a la frappe',
        (WidgetTester tester) async {
          await _ouvrir(tester, vue: vue, texte: texte, web: web);
          expect(
            find.ancestor(
              of: find.byKey(_cleRecherche),
              matching: find.byType(Scrollable),
            ),
            findsNothing,
            reason: 'avant le clavier, la recherche est fixe',
          );
          await tester.showKeyboard(find.byKey(_cleRecherche));
          tester.view.viewInsets = FakeViewPadding(bottom: clavier);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final double bordClavier = vue.height - clavier;
          bool champVisible() {
            final Rect r = tester.getRect(find.byKey(_cleRecherche));
            return r.top >= _feuille(tester).top - 0.5 &&
                r.bottom <= bordClavier + 0.5;
          }

          expect(champVisible(), isTrue, reason: 'clavier ouvert');
          final double haut = _feuille(tester).top;
          final List<double> bords = <double>[];
          for (final String frappe in <String>['z', 'zz', 'z']) {
            await tester.enterText(find.byKey(_cleRecherche), frappe);
            for (int i = 0; i < 20; i++) {
              await tester.pump(const Duration(milliseconds: 16));
              bords.add(_feuille(tester).top);
            }
          }
          await tester.pumpAndSettle();
          debugPrint(
            'FLUIDITE-2 $nom (${web ? 'web' : 'natif'}) : bord haut $haut, '
            'releves de ${bords.reduce((double a, double b) => a < b ? a : b)} '
            'a ${bords.reduce((double a, double b) => a > b ? a : b)}',
          );
          for (final double b in bords) {
            expect(b, moreOrLessEquals(haut, epsilon: 0.5));
          }
          expect(tester.takeException(), isNull);
          expect(champVisible(), isTrue, reason: 'apres la frappe');
          expect(find.byKey(_cleRecherche).hitTestable(), findsOneWidget);
        },
      );
    }
  }

  // Revue finale de #821 (pilote, 04/12/2026, point 3) : la liste defilee,
  // une nouvelle recherche montrait le milieu de ses resultats.
  for (final bool branche in <bool>[true, false]) {
    testWidgets(
      'une nouvelle recherche ramene la liste en haut '
      '(${branche ? 'rechercheFixe donnee' : 'contre-preuve, sans rechercheFixe'})',
      (WidgetTester tester) async {
        await _ouvrir(tester, rechercheFixe: branche);
        final ScrollPosition position = tester
            .state<ScrollableState>(
              find
                  .ancestor(
                    of: find.byKey(const ValueKey<String>('ligne-0')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        position.jumpTo(600);
        await tester.pump();
        expect(position.pixels, 600);
        // Un deplacement du curseur seul ne bouge rien.
        await tester.tap(find.byKey(_cleRecherche));
        await tester.pump();
        expect(position.pixels, 600);
        // « Pays 1 » garde 11 lignes (1, 10 a 19) : la liste peut encore
        // defiler, et la recherche montre son debut.
        await tester.enterText(find.byKey(_cleRecherche), 'Pays 1');
        await tester.pumpAndSettle();
        if (branche) {
          expect(position.pixels, 0);
          expect(
            find.byKey(const ValueKey<String>('ligne-1')).hitTestable(),
            findsOneWidget,
          );
        } else {
          expect(position.pixels, greaterThan(0));
        }
      },
    );
  }

  // Arbitrage du pilote du 04/12/2026 (revue adverse finale, point 3b) : au
  // bureau, une boite a hauteur pleine reprend la taille de son contenu,
  // comme sur `main` ; elle ne devient la fenetre entiere que si ce contenu
  // ne tient pas (DEFIL-FEUILLE-bis). Plus de fenetre entiere d'emblee.
  testWidgets(
    'bureau 1280x800, hauteurPleine : la boite a la taille de son contenu, '
    'comme sur main, devient la fenetre entiere quand il deborde, et le '
    'reste, stable, sur « aucun resultat »',
    (WidgetTester tester) async {
      const Size bureau = Size(1280, 800);
      await _ouvrir(tester, vue: bureau, texteInitial: 'Pays 39');
      expect(find.byKey(const ValueKey<String>('ligne-39')), findsOneWidget);
      final Rect ouverte = _feuille(tester);
      debugPrint('FLUIDITE-2 boite 1280x800, un resultat : $ouverte');
      expect(ouverte.height, lessThan(bureau.height / 2));
      expect(ouverte.width, lessThanOrEqualTo(560));
      await tester.enterText(find.byKey(_cleRecherche), '');
      await tester.pumpAndSettle();
      // 40 lignes ne tiennent pas : la fenetre entiere, un seul defilement.
      final Rect pleine = _feuille(tester);
      expect(pleine.height, bureau.height);
      // La recherche reste en haut, a l'ecran.
      expect(find.byKey(_cleRecherche).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Revue de 82a04da9 (point 9) : « aucun resultat ». La boite devenue la
      // fenetre le reste (passage a sens unique, comme sur `main`) : elle ne
      // change pas, et n'oscille pas d'une image a l'autre.
      await tester.enterText(find.byKey(_cleRecherche), 'zzz');
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(_feuille(tester), pleine, reason: 'image $i');
      }
      await tester.pumpAndSettle();
      expect(find.text('Aucun pays'), findsOneWidget);
      expect(_feuille(tester), pleine);
      expect(find.byKey(_cleRecherche).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
