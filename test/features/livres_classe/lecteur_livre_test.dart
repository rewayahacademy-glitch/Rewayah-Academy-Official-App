// Le lecteur d'un livre de classe : ouvert d'un toucher a la derniere page lue,
// il se tourne comme le Coran, change de taille sans perdre la lecon, dit
// quand il n'est pas ouvert ou pas joignable, et se relit sans reseau.
//
// Captures seulement avec CAPTURE_DIR.

import 'dart:async';
import 'dart:convert' show jsonDecode, utf8;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/sommaire_sourates.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart'
    show LectureDe, PlaceLecture;
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/libelles_livre_classe.dart'
    show titreLivreClasse;
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../../capture/outil_capture.dart';
import '../../support/captures_livres.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livre_partie_fermee.dart';
import '../../support/livres_du_site.dart';

const Size _telephone = Size(390, 844);
const Size _ordinateur = Size(1280, 800);

/// La memoire de l'appareil, gardee d'une ouverture a l'autre.
StockagePreferencesMemoire _appareil = StockagePreferencesMemoire();

/// Ce que le serveur repond pour chaque livre.
FutureOr<bool> Function(LivreClasse livre) _serveur = (LivreClasse _) => true;

/// Qui lit : une personne qui enseigne, ou non.
bool _enseigne = false;

List<Override> _surcharges() => <Override>[
  feuilleEnseignantPermiseProvider.overrideWithValue(_enseigne),
  memoireLivresClasseProvider.overrideWithValue(
    MemoireLivresClasse(_appareil, 'moi'),
  ),
  accesLivreClasseProvider.overrideWith(
    (Ref _, LivreClasse livre) async => _serveur(livre),
  ),
  ...lecteurConnecte(appareil: _appareil),
];

Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre, {
  Size taille = _telephone,
  ThemeMode theme = ThemeMode.light,
  void Function(String lecon, AgeLivre age)? onJouer,
  void Function(LieuLivre lieu, AgeLivre age)? onEcouter,
  double echelleTexte = 1,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      LecteurLivrePage(
        livre: livre,
        onRetour: () {},
        onJouer: onJouer,
        onEcouter: onEcouter,
      ),
      surcharges: _surcharges(),
      echelleTexte: echelleTexte,
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
}

/// Un appareil neuf, ou « Apprendre a lire » s'est arrete a [place].
Future<void> _gardee(PlaceLivre place) {
  _appareil = StockagePreferencesMemoire();
  return carnetSurAppareil(
    _appareil,
    LectureDe(
      mode: const ReglageLivre().garde,
      places: placesDe(<PlaceLecture>[
        PlaceLecture(
          ressource: LivreClasse.apprendre.ressourceId,
          le: DateTime.now().toUtc(),
          endroit: place.garde,
        ),
      ]),
    ),
  );
}

/// Les numeros des pages montrees.
List<int> _pages(WidgetTester tester) => <int>[
  for (final PageLivreClasse p in tester.widgetList<PageLivreClasse>(
    find.byType(PageLivreClasse).hitTestable(),
  ))
    p.numero,
];

VoletLivre _volet(PlanLivre plan, PartieLivre partie) =>
    plan.volets.firstWhere((VoletLivre v) => v.partie == partie);

/// La page (depuis 1) ou commence un chapitre, lue dans le fichier du livre :
/// elle change avec la mise en page, pas le chapitre.
int _pageDuChapitre(VoletLivre volet, String code) {
  final SourceWeb source = volet.etat.ressource!.source as SourceWeb;
  final Map<String, Object?> livre = jsonDecode(
    utf8.decode(fichiersDuSite[source.chemin]!),
  ) as Map<String, Object?>;
  final List<Object?> chapitre = (livre['chapitres']! as List<Object?>)
      .cast<List<Object?>>()
      .firstWhere((List<Object?> c) => c.first == code);
  return chapitre[3]! as int;
}

/// Le lieu de la page [numero], et le nom de sa lecon, lus dans le fichier.
(LieuLivre, String) _endroit(PlanLivre plan, int numero) {
  final VoletLivre volet = plan.voletDe(numero);
  final SourceWeb source = volet.etat.ressource!.source as SourceWeb;
  final LivreLu lu = _lus[volet.fichier] ??= LivreLu.depuisJson(
    jsonDecode(utf8.decode(fichiersDuSite[source.chemin]!))
        as Map<String, Object?>,
  );
  final LieuLivre lieu = lu.page('', numero - volet.etat.premier + 1).lieu;
  return (
    lieu,
    volet.partie == PartieLivre.coran
        ? ''
        : lu.chapitres('')[lieu.chapitre - 1].titre,
  );
}

final Map<String, LivreLu> _lus = <String, LivreLu>{};

/// Ouvre la page [numero] comme « Aller a » le fait, puis attend qu'elle soit
/// retenue.
Future<void> _tournerJusqua(WidgetTester tester, int numero) async {
  final PageView feuillets = tester.widget<PageView>(find.byType(PageView));
  feuillets.controller!.jumpToPage(numero - 1);
  await tester.pumpAndSettle();
  await tester.pump(AppDelais.pageLue);
  await tester.pumpAndSettle();
  expect(_pages(tester), <int>[numero]);
}

/// Ce que la page montree dit d'elle-meme, en haut et au lecteur d'ecran : sa
/// partie, et l'endroit.
String _page(WidgetTester tester) => tester
    .widgetList<Semantics>(find.byKey(PageLivreClasse.contenuKey).hitTestable())
    .single
    .properties
    .label!;

/// Ce que l'en-tete dit de l'endroit.
String _entete(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(LecteurLivrePage.enteteKey),
        matching: find.byType(Text),
      ),
    )
    .map((Text x) => x.data ?? '')
    .join(' | ');

final Finder _suivante = find.byKey(const ValueKey<String>('nav-suivant'));
final Finder _precedente = find.byKey(const ValueKey<String>('nav-precedent'));

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    await chargerPolicesDuDepot();
    vraiesCouverturesPourCapturer();
  });
  setUp(() {
    _appareil = StockagePreferencesMemoire();
    _serveur = (LivreClasse _) => true;
    _enseigne = false;
  });

  testWidgets('« Jouer » : la ou un jeu existe, et nulle part ailleurs', (
    WidgetTester tester,
  ) async {
    final List<(String, AgeLivre)> ouverts = <(String, AgeLivre)>[];
    void jouer(String lecon, AgeLivre age) => ouverts.add((lecon, age));
    final Finder bouton = find.byKey(LecteurLivrePage.jouerKey);
    final PlanLivre plan = const ReglageLivre().plan(LivreClasse.apprendre);

    // Un livre sans jeu, ou un lecteur ouvert sans lui : rien ne change.
    await _ouvrir(tester, LivreClasse.apprendre);
    expect(bouton, findsNothing);
    await _ouvrir(tester, LivreClasse.invocations, onJouer: jouer);
    expect(bouton, findsNothing);

    for (final Size taille in <Size>[
      _telephone,
      const Size(360, 640),
      const Size(844, 390),
      const Size(820, 1180),
      const Size(1180, 820),
      _ordinateur,
      const Size(1440, 900),
    ]) {
      ouverts.clear();
      await _gardee(
        PlaceLivre(
          partie: PartieLivre.lettres,
          pages: PlaceLivre.pagesDe(
            LivreClasse.apprendre,
            _volet(plan, PartieLivre.lettres),
          ),
          page: 6,
          lieu: const LieuLivre(4, 1, 5),
        ),
      );
      await _ouvrir(
        tester,
        LivreClasse.apprendre,
        taille: taille,
        onJouer: jouer,
      );
      expect(_entete(tester), contains(t.livresClasse.lecon(numero: 2)));
      expect(bouton.hitTestable(), findsOneWidget, reason: '$taille');
      expect(tester.takeException(), isNull);
      await tester.tap(bouton);
      expect(ouverts, <(String, AgeLivre)>[('L2', AgeLivre.enfants)]);
      await capturerLivre(
        tester,
        'jouer_${taille.width.toInt()}x${taille.height.toInt()}',
      );
    }

    // La partie suivante n'a pas de jeu : la barre redevient ce qu'elle etait.
    final VoletLivre lecture = _volet(plan, PartieLivre.lecture);
    await _gardee(
      PlaceLivre(
        partie: PartieLivre.lecture,
        pages: PlaceLivre.pagesDe(LivreClasse.apprendre, lecture),
        page: lecture.etat.premier,
        lieu: const LieuLivre(1, 1, 4),
      ),
    );
    await _ouvrir(tester, LivreClasse.apprendre, onJouer: jouer);
    expect(_entete(tester), contains('Chapitre 6'));
    expect(bouton, findsNothing);
  });

  testWidgets('« Ecouter » : sur chaque page du Coran aux grands mots, a la '
      'sourate et au verset qu elle montre', (WidgetTester tester) async {
    final List<(int, int, AgeLivre)> ouverts = <(int, int, AgeLivre)>[];
    void ecouter(LieuLivre lieu, AgeLivre age) =>
        ouverts.add((lieu.chapitre, lieu.debut, age));
    final Finder bouton = find.byKey(LecteurLivrePage.ecouterKey);

    // Un lecteur ouvert sans elle (la salle) : rien ne change.
    await _ouvrir(tester, LivreClasse.coran);
    expect(bouton, findsNothing);

    for (final (Size taille, double texte) in <(Size, double)>[
      (_telephone, 1),
      (const Size(320, 568), 1),
      (const Size(360, 640), 2),
      (const Size(844, 390), 1),
      (const Size(820, 1180), 1),
      (const Size(1180, 820), 1),
      (_ordinateur, 1),
      (const Size(1440, 900), 1),
    ]) {
      ouverts.clear();
      _appareil = StockagePreferencesMemoire();
      await _ouvrir(
        tester,
        LivreClasse.coran,
        taille: taille,
        onEcouter: ecouter,
        echelleTexte: texte,
      );
      expect(bouton.hitTestable(), findsOneWidget, reason: '$taille');
      await tester.tap(bouton);
      // La premiere page ouvre le livre : on ecoute la premiere sourate.
      expect(ouverts, <(int, int, AgeLivre)>[(1, 1, AgeLivre.enfants)]);
      expect(tester.takeException(), isNull, reason: '$taille');
      await capturerLivre(
        tester,
        'ecouter_${taille.width.toInt()}x${taille.height.toInt()}',
      );
      // Plus loin, la sourate suivante : le bouton suit la page (le telephone
      // couche tourne ses pages au doigt : telephone_couche_test.dart).
      if (taille.height < 400) continue;
      for (int i = 0; i < 4; i++) {
        if (_suivante.evaluate().isEmpty) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        } else {
          await tester.tap(_suivante);
        }
        await tester.pumpAndSettle();
      }
      ouverts.clear();
      await tester.tap(bouton);
      expect(ouverts.single.$1, 78, reason: '$taille');
      expect(ouverts.single.$2, greaterThan(1));
    }
  });

  testWidgets('« Jouer » : sur chaque page des ablutions, au geste qu elle '
      'montre', (WidgetTester tester) async {
    final List<(String, AgeLivre)> joues = <(String, AgeLivre)>[];
    void jouer(String geste, AgeLivre age) => joues.add((geste, age));
    final Finder bouton = find.byKey(LecteurLivrePage.jouerKey);

    // Un lecteur ouvert sans lui (la salle) : rien ne change. Un livre dessine
    // qui ne se joue pas encore n'a pas le bouton.
    await _ouvrir(tester, LivreClasse.ablutions);
    expect(bouton, findsNothing);
    await _ouvrir(tester, LivreClasse.invocations, onJouer: jouer);
    expect(bouton, findsNothing);

    for (final (Size taille, double texte) in <(Size, double)>[
      (const Size(320, 568), 1),
      (const Size(360, 640), 2),
      (const Size(844, 390), 1),
      (const Size(820, 1180), 1),
      (const Size(1180, 820), 1),
      (_ordinateur, 1),
      (const Size(1440, 900), 1),
    ]) {
      joues.clear();
      _appareil = StockagePreferencesMemoire();
      await _ouvrir(
        tester,
        LivreClasse.ablutions,
        taille: taille,
        onJouer: jouer,
        echelleTexte: texte,
      );
      // Tres grand texte sur un petit telephone : la premiere fois, le livre
      // demande les dessins (garcon ou fille), et l'ensemble defile.
      if (texte > 1) {
        await tester.ensureVisible(bouton);
        await tester.pumpAndSettle();
      }
      await capturerLivre(
        tester,
        'jouer_ablutions_${taille.width.toInt()}x${taille.height.toInt()}',
      );
      expect(bouton.hitTestable(), findsOneWidget, reason: '$taille');
      await tester.tap(bouton);
      expect(joues, <(String, AgeLivre)>[
        ('Avant de commencer', AgeLivre.enfants),
      ]);
      expect(tester.takeException(), isNull, reason: '$taille');
    }

    // Page apres page, au telephone : le geste suit.
    joues.clear();
    _appareil = StockagePreferencesMemoire();
    await _ouvrir(tester, LivreClasse.ablutions, onJouer: jouer);
    for (int page = 1; page <= 22; page++) {
      if (page > 1) {
        await tester.tap(_suivante);
        await tester.pumpAndSettle();
      }
      await tester.tap(bouton);
    }
    expect(joues.map(((String, AgeLivre) j) => j.$1), <String>[
      'Avant de commencer',
      'Partie 1\u00a0: Du début au visage',
      'Au début',
      'Les mains',
      'La bouche et le nez',
      'Le visage',
      'Révision 1',
      'Partie 2\u00a0: Des bras aux pieds',
      'Les bras',
      'Les bras',
      'La tête',
      'Les oreilles',
      'Les pieds',
      'Les pieds',
      'Révision 2',
      'Partie 3\u00a0: Quand on a fini',
      'À la fin',
      'À la fin',
      'À la fin',
      'Révision 3',
      "Dans l'ordre",
      'La pratique complète',
    ]);
  });

  testWidgets(
    '« Jouer » : dans la priere, aux gestes que la lecon fait, et pas '
    'aux autres pages',
    (WidgetTester tester) async {
      final List<String> joues = <String>[];
      final Finder bouton = find.byKey(LecteurLivrePage.jouerKey);
      await _ouvrir(
        tester,
        LivreClasse.priere,
        onJouer: (String geste, AgeLivre _) => joues.add(geste),
      );
      final List<int> sans = <int>[];
      int page = 1;
      while (true) {
        if (bouton.evaluate().isEmpty) {
          sans.add(page);
        } else {
          await tester.tap(bouton);
        }
        if (_suivante.evaluate().isEmpty) break;
        await tester.tap(_suivante);
        await tester.pumpAndSettle();
        page++;
      }
      expect(page, 37);
      // Le tachahhoud et la derniere assise, avec leurs revisions, et les cinq
      // prieres : dans le livre.
      expect(sans, <int>[21, 22, 23, 24, 25, 27, 29, 30, 31, 32, 35, 36]);
      expect(joues.toSet(), <String>{
        'Avant de commencer',
        'Partie 1\u00a0: Debout',
        'Debout',
        'Révision 1',
        "Partie 2\u00a0: S'incliner, se prosterner",
        "L'inclinaison",
        'Le redressement',
        'La prosternation',
        "L'assise",
        'La deuxième unité',
        'Révision 2',
        "S'il reste des unités",
        'Partie 4\u00a0: La fin de la prière',
        'Le salut',
        'La pratique complète',
      });
      expect(joues, hasLength(25));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('« A dire » : dans la table, pour qui enseigne seulement', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.apprendre);
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    expect(find.byKey(FeuilleAllerALivre.aDireKey), findsNothing);

    // La premiere page ouvre le livre, la deuxieme annonce le chapitre 1 ; la
    // lecon 1 vient apres.
    _enseigne = true;
    await _ouvrir(tester, LivreClasse.apprendre);
    expect(_entete(tester), contains('Avant de commencer'));
    await tester.tap(_suivante);
    await tester.pumpAndSettle();
    expect(_entete(tester), contains('Chapitre 1'));
    await tester.tap(_suivante);
    await tester.pumpAndSettle();
    expect(_entete(tester), contains(t.livresClasse.lecon(numero: 1)));
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    await _toucher(tester, find.byKey(FeuilleAllerALivre.aDireKey));
    expect(find.byType(FeuilleADire), findsOneWidget);
    expect(find.byType(FeuilleAllerALivre), findsNothing);
    expect(
      find.textContaining('L\'alif seul', findRichText: true),
      findsOneWidget,
    );
    await capturerLivre(tester, 'lecteur_390_a_dire_light');

    // Loin dans le livre, la table s'ouvre au milieu : « A dire » reste en haut.
    Navigator.of(tester.element(find.byType(FeuilleADire))).pop();
    await tester.pumpAndSettle();
    final VoletLivre sourates = _volet(
      const ReglageLivre().plan(LivreClasse.apprendre),
      PartieLivre.sourates,
    );
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    await _toucher(
      tester,
      find.byKey(FeuilleAllerALivre.cleEntree(sourates.etat.premier)),
    );
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    expect(
      find.byKey(FeuilleAllerALivre.aDireKey).hitTestable(),
      findsOneWidget,
    );
    expect(
      find
          .byKey(FeuilleAllerALivre.cleEntree(sourates.etat.premier))
          .hitTestable(),
      findsOneWidget,
    );

    // Un livre dessine dit tout sur sa page : pas de feuille.
    await _ouvrir(tester, LivreClasse.priere);
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    expect(find.byKey(FeuilleAllerALivre.aDireKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('telephone : la premiere page, puis on glisse vers la droite ; '
      'la page lue se retrouve', (WidgetTester tester) async {
    await _ouvrir(tester, LivreClasse.apprendre);
    expect(_pages(tester), <int>[1]);
    expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
    expect(_entete(tester), contains(t.livresClasse.titres.apprendre));
    expect(_page(tester), contains(t.livresClasse.parties.lettres));
    await capturerLivre(tester, 'lecteur_390_apprendre_light');

    // Un livre arabe : la page suivante vient de la gauche.
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(_pages(tester), <int>[2]);
    await tester.tap(_suivante);
    await tester.pumpAndSettle();
    expect(_pages(tester), <int>[3]);
    await tester.tap(_precedente);
    await tester.pumpAndSettle();
    expect(_pages(tester), <int>[2]);
    expect(tester.takeException(), isNull);

    // La place se garde apres un moment, puis on revient.
    await tester.pump(const Duration(seconds: 1));
    await _ouvrir(tester, LivreClasse.apprendre);
    expect(_pages(tester), <int>[2]);
  });

  testWidgets(
    '« Aller a » : les quatre parties ouvertes, puis un chapitre ; la '
    'page d avant est la derniere de la partie d avant',
    (WidgetTester tester) async {
      await _ouvrir(tester, LivreClasse.apprendre);
      final PlanLivre plan = const ReglageLivre().plan(LivreClasse.apprendre);
      final VoletLivre lecture = _volet(plan, PartieLivre.lecture);
      await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
      for (final PartieLivre p in LivreClasse.apprendre.parties) {
        expect(
          find.byKey(FeuilleAllerALivre.clePartie(p)),
          findsOneWidget,
          reason: p.name,
        );
      }
      expect(find.text(t.livresClasse.pasOuverte), findsNothing);
      // L'ouverture, l'annonce d'un chapitre, un petit texte, sa fin : chacun a sa
      // ligne, dite par son nom.
      for (final String nom in <String>[
        'Avant de commencer',
        'Chapitre 1 : Les lettres et les voyelles brèves',
        'Texte à lire : Notre maison',
        'Fin du chapitre 7',
      ]) {
        expect(
          find.descendant(
            of: find.byType(FeuilleAllerALivre),
            matching: find.text(nom),
          ),
          findsOneWidget,
          reason: nom,
        );
      }
      await capturerLivre(tester, 'lecteur_390_aller_a_light');
      await _toucher(
        tester,
        find.byKey(FeuilleAllerALivre.cleEntree(lecture.etat.premier)),
      );
      expect(_pages(tester), <int>[lecture.etat.premier]);
      expect(_page(tester), contains(t.livresClasse.parties.lecture));
      await tester.tap(_precedente);
      await tester.pumpAndSettle();
      expect(_pages(tester), <int>[
        _volet(plan, PartieLivre.voyelles).etat.dernier,
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '« Aller a » : une partie pas encore ouverte se voit, et n a rien '
    'a toucher',
    (WidgetTester tester) async {
      const ReglageLivre reglage = ReglageAvecPartieFermee(
        PartieLivre.voyelles,
      );
      fixerVueCapture(tester, _telephone, 1);
      await tester.pumpWidget(
        hoteCapture(
          Material(
            child: SingleChildScrollView(
              child: FeuilleAllerALivre(
                livre: LivreClasse.apprendre,
                reglage: reglage,
                pageEnCours: 1,
                onChoisir: (int _) {},
              ),
            ),
          ),
          surcharges: _surcharges(),
        ),
      );
      await tester.pumpAndSettle();
      final PlanLivre plan = reglage.plan(LivreClasse.apprendre);
      expect(
        find.descendant(
          of: find.byKey(FeuilleAllerALivre.clePartie(PartieLivre.voyelles)),
          matching: find.text(t.livresClasse.pasOuverte),
        ),
        findsOneWidget,
      );
      expect(find.text(t.livresClasse.pasOuverte), findsOneWidget);
      expect(
        find.byKey(
          FeuilleAllerALivre.cleEntree(
            _volet(plan, PartieLivre.voyelles).etat.premier,
          ),
        ),
        findsNothing,
      );
      expect(
        find.byKey(
          FeuilleAllerALivre.cleEntree(
            _volet(plan, PartieLivre.lecture).etat.premier,
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('« Les sourates courtes » : leur annonce, les dix-sept sourates, '
      'puis une lecon, dite comme dans le Coran ; la taille garde le verset', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.apprendre);
    final VoletLivre sourates = _volet(
      const ReglageLivre().plan(LivreClasse.apprendre),
      PartieLivre.sourates,
    );
    Future<void> aller(int page) async {
      await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
      await _toucher(tester, find.byKey(FeuilleAllerALivre.cleEntree(page)));
    }

    await aller(sourates.etat.premier);
    expect(_page(tester), contains(t.livresClasse.parties.sourates));
    expect(_page(tester), contains('Chapitre 8 : Les sourates courtes'));
    expect(_entete(tester), contains('Chapitre 8'));
    await aller(sourates.etat.premier + 1);
    expect(_entete(tester), contains(t.livresClasse.toutesSourates));

    // La lecon 60 : Al-'Adiyat, a partir du verset 7.
    await aller(sourates.etat.premier + _pageDuChapitre(sourates, 'L60') - 1);
    final String versets = t.livresClasse.versets(
      sourate: "Al-'Âdiyât",
      debut: 7,
      fin: 11,
    );
    expect(_entete(tester), contains(versets));
    await capturerLivre(tester, 'lecteur_390_sourates_light');

    // La table s'ouvre a cette lecon, et la marque : elle est loin du debut.
    final int ici = _pages(tester).single;
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    final Finder ligne = find.byKey(FeuilleAllerALivre.cleEntree(ici));
    expect(ligne.hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: ligne,
        matching: find.text(t.tc.coran.sommaire.ici(page: '$ici')),
      ),
      findsOneWidget,
    );
    expect(find.text(t.tc.coran.sommaire.ici(page: '$ici')), findsOneWidget);
    expect(
      find.byKey(FeuilleAllerALivre.cleEntree(1)).hitTestable(),
      findsNothing,
    );
    // Al-'Adiyat s'apprend en deux lecons : chacune dit ses versets, une autre
    // sourate garde son seul nom.
    expect(
      find.descendant(of: ligne, matching: find.text(versets)),
      findsOneWidget,
    );
    expect(find.text('Al-Masad'), findsOneWidget);
    await capturerLivre(tester, 'lecteur_390_aller_a_ici_light');
    Navigator.of(tester.element(find.byType(FeuilleAllerALivre))).pop();
    await tester.pumpAndSettle();

    await _toucher(tester, find.byKey(LecteurLivrePage.reglagesKey));
    await tester.tap(find.text(t.livresClasse.tailles.adultes));
    await tester.pumpAndSettle();
    await _toucher(tester, find.byKey(LecteurLivrePage.reglagesKey));
    expect(find.byKey(LecteurLivrePage.modeKey), findsNothing);
    expect(_entete(tester), contains(versets));
    expect(
      const ReglageLivre(age: AgeLivre.adultes)
          .plan(LivreClasse.apprendre)
          .voletDe(_pages(tester).single)
          .partie,
      PartieLivre.sourates,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('changer de taille garde la lecon et la ligne, et le choix vaut '
      'pour tous les livres', (WidgetTester tester) async {
    await _ouvrir(tester, LivreClasse.apprendre);
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    final VoletLivre lecture = _volet(
      const ReglageLivre().plan(LivreClasse.apprendre),
      PartieLivre.lecture,
    );
    // La lecon 39, au milieu de la troisieme partie.
    await _toucher(
      tester,
      find.byKey(
        FeuilleAllerALivre.cleEntree(
          lecture.etat.premier + _pageDuChapitre(lecture, 'L39') - 1,
        ),
      ),
    );
    final String avant = _entete(tester);
    expect(avant, contains(t.livresClasse.lecon(numero: 39)));

    await _toucher(tester, find.byKey(LecteurLivrePage.reglagesKey));
    await tester.tap(find.text(t.livresClasse.tailles.adultes));
    await tester.pumpAndSettle();
    await capturerLivre(tester, 'lecteur_390_tailles_light');
    await _toucher(tester, find.byKey(LecteurLivrePage.reglagesKey));
    expect(find.byKey(LecteurLivrePage.modeKey), findsNothing);
    expect(_entete(tester), contains(t.livresClasse.lecon(numero: 39)));
    final int page = _pages(tester).single;
    expect(page, lessThan(lecture.etat.premier));
    expect(
      const ReglageLivre(age: AgeLivre.adultes)
          .plan(LivreClasse.apprendre)
          .voletDe(page)
          .partie,
      PartieLivre.lecture,
    );

    await _ouvrir(tester, LivreClasse.coran);
    expect(
      tester
          .widget<PageLivreClasse>(find.byType(PageLivreClasse).hitTestable())
          .reglage
          .age,
      AgeLivre.adultes,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('un livre corrige depuis se rouvre au meme verset, a la meme '
      'ligne, pas au meme numero de page', (WidgetTester tester) async {
    // Ce que l'appareil avait garde avant le 24/12/2026 : la partie, le
    // fichier, la page ; puis la lecon et ses lignes, ou la sourate et ses
    // versets.
    for (final (LivreClasse livre, AgeLivre age, String garde, String nom)
        in <(LivreClasse, AgeLivre, String, String)>[
          for (final (String page, String versets) in <(String, String)>[
            ('101', '94|6|8'),
            ('108', '97|1|3'),
            ('114', '98|7|8'),
            ('142', '114|5|6'),
          ])
            (
              LivreClasse.coran,
              AgeLivre.enfants,
              'coran|coran-enfants|$page|$versets',
              '',
            ),
          (
            LivreClasse.coran,
            AgeLivre.adultes,
            'coran|coran-adultes|60|100|10|11',
            '',
          ),
          // Les deux regles ont change de partie.
          for (final (AgeLivre age, String page, String lignes)
              in <(AgeLivre, String, String)>[
                (AgeLivre.enfants, '237', '16|5|8'),
                (AgeLivre.adolescents, '228', '16|1|6'),
                (AgeLivre.adultes, '154', '16|1|6'),
              ])
            (
              LivreClasse.apprendre,
              age,
              'lecture|lecture-${age.name}|$page|$lignes',
              'Les allongements longs',
            ),
          for (final (AgeLivre age, String page, String lignes)
              in <(AgeLivre, String, String)>[
                (AgeLivre.enfants, '240', '17|6|10'),
                (AgeLivre.adolescents, '232', '17|11|15'),
                (AgeLivre.adultes, '158', '17|11|15'),
              ])
            (
              LivreClasse.apprendre,
              age,
              'lecture|lecture-${age.name}|$page|$lignes',
              'Le noun sans voyelle et le tanwin',
            ),
        ]) {
      // Ce que l'appareil gardait avant le carnet (24/12/2026).
      _appareil = StockagePreferencesMemoire();
      await _appareil.ecrire(
        'livresClasse.reglage.moi',
        ReglageLivre(age: age).garde,
      );
      await _appareil.ecrire('livresClasse.place.${livre.name}.moi', garde);
      await _ouvrir(tester, livre);
      final (LieuLivre la, String titre) = _endroit(
        ReglageLivre(age: age).plan(livre),
        _pages(tester).single,
      );
      final List<int> avant = garde.split('|').skip(3).map(int.parse).toList();
      if (nom.isEmpty) expect(la.chapitre, avant[0], reason: garde);
      expect(titre, contains(nom), reason: garde);
      expect(la.debut, lessThanOrEqualTo(avant[1]), reason: garde);
      expect(la.fin, greaterThanOrEqualTo(avant[1]), reason: garde);
    }

    // Tant que le livre garde ses pages, c'est la page meme qui se retrouve :
    // deux pages peuvent montrer le meme long verset.
    const ReglageLivre enfants = ReglageLivre();
    _appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(_appareil, LectureDe(mode: enfants.garde));
    final PlanLivre plan = enfants.plan(LivreClasse.coran);
    final int seconde = <int>[
      for (int p = 2; p <= plan.dernier; p++)
        if (_endroit(plan, p).$1.chapitre ==
                _endroit(plan, p - 1).$1.chapitre &&
            _endroit(plan, p).$1.debut == _endroit(plan, p - 1).$1.fin)
          p,
    ].first;
    await _ouvrir(tester, LivreClasse.coran);
    await _tournerJusqua(tester, seconde);
    await _ouvrir(tester, LivreClasse.coran);
    expect(_pages(tester), <int>[seconde]);
    expect(tester.takeException(), isNull);
  });

  // Le nouveau plan (24/12/2026) a change le rang de presque toutes les lecons :
  // sans la table, l'eleve qui lisait la petite lettre rouvrirait l'alphabet
  // attache, sans que rien ne le dise.
  testWidgets('une place gardee dans l ancien plan rouvre la premiere page de '
      'la lecon qui enseigne la meme chose', (WidgetTester tester) async {
    const Map<PartieLivre, Map<AgeLivre, String>> avant =
        <PartieLivre, Map<AgeLivre, String>>{
          PartieLivre.lettres: <AgeLivre, String>{
            AgeLivre.enfants: '2dbb948e',
            AgeLivre.adolescents: '2651ae4a',
            AgeLivre.adultes: '61e05cb8',
          },
          PartieLivre.lecture: <AgeLivre, String>{
            AgeLivre.enfants: '488909af',
            AgeLivre.adolescents: '807b0730',
            AgeLivre.adultes: '159356b1',
          },
        };
    for (final (PartieLivre partie, int rang, String code)
        in <(PartieLivre, int, String)>[
          (PartieLivre.lettres, 1, 'A'),
          (PartieLivre.lettres, 14, 'L1'),
          (PartieLivre.lettres, 23, 'L3'),
          (PartieLivre.lettres, 24, 'L4'),
          (PartieLivre.lettres, 25, 'L4'),
          (PartieLivre.lecture, 2, 'L26'),
          (PartieLivre.lecture, 4, 'L15'),
          (PartieLivre.lecture, 7, 'L38'),
          (PartieLivre.lecture, 15, 'R8'),
        ]) {
      for (final AgeLivre age in AgeLivre.values) {
        // Avec l'empreinte des pages d'avant, et sans : les toutes premieres
        // places ne la disaient pas.
        for (final String empreinte in <String>[
          '@${avant[partie]![age]}',
          '',
        ]) {
          _appareil = StockagePreferencesMemoire();
          await _appareil.ecrire(
            'livresClasse.reglage.moi',
            ReglageLivre(age: age).garde,
          );
          final String garde =
              '${partie.name}|${partie.name}-${age.name}$empreinte'
              '|60|$rang|3|6';
          await _appareil.ecrire('livresClasse.place.apprendre.moi', garde);
          await _ouvrir(tester, LivreClasse.apprendre);
          final PlanLivre plan = ReglageLivre(age: age)
              .plan(LivreClasse.apprendre);
          final int page = _pages(tester).single;
          final VoletLivre volet = plan.voletDe(page);
          expect(
            page,
            volet.etat.premier + _pageDuChapitre(volet, code) - 1,
            reason: garde,
          );
        }
      }
    }

    // Une place d'aujourd'hui, au meme rang, ne bouge pas.
    const ReglageLivre enfants = ReglageLivre();
    _appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(_appareil, LectureDe(mode: enfants.garde));
    final PlanLivre plan = enfants.plan(LivreClasse.apprendre);
    final int ici =
        _volet(plan, PartieLivre.lecture).etat.premier +
        _pageDuChapitre(_volet(plan, PartieLivre.lecture), 'L39') -
        1;
    await _ouvrir(tester, LivreClasse.apprendre);
    await _tournerJusqua(tester, ici);
    expect(
      await _appareil.lire('lecture.carnet.moi'),
      contains('|$ici|4|'),
      reason: 'le rang de la petite lettre',
    );
    await _ouvrir(tester, LivreClasse.apprendre);
    expect(_pages(tester), <int>[ici]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un livre dessine demande une fois quels dessins montrer', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.ablutions);
    expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsOneWidget);
    await capturerLivre(tester, 'lecteur_390_dessins_light');
    await tester.tap(find.text(t.livresClasse.fille));
    await tester.pumpAndSettle();
    expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
    expect(
      tester
          .widget<PageLivreClasse>(find.byType(PageLivreClasse).hitTestable())
          .reglage
          .femme,
      isTrue,
    );
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le Coran en grands mots : la table des sourates, puis la meme, '
      'ouverte a la sourate en cours', (WidgetTester tester) async {
    await _ouvrir(tester, LivreClasse.coran);
    await capturerLivre(tester, 'lecteur_390_coran_light');
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    await _toucher(tester, find.byKey(SommaireSourates.cleLigne(99)));
    final int ici = _pages(tester).single;
    expect(ici, greaterThan(1));
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    final Finder ligne = find.byKey(SommaireSourates.cleLigne(99));
    expect(ligne.hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: ligne,
        matching: find.text(t.tc.coran.sommaire.ici(page: '$ici')),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('le Coran en grands mots s ouvre sur sa page d ouverture : elle '
      'n est dans aucune sourate, et l en-tete ne lui en invente pas', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.coran);
    expect(_pages(tester), <int>[1]);
    // Le titre, puis une ligne vide : la page ne bouge pas a la suivante.
    expect(_entete(tester).split(' | ').take(2), <String>[
      titreLivreClasse(LivreClasse.coran),
      '',
    ]);
    final SemanticsHandle semantique = tester.ensureSemantics();
    final Finder page = find.byKey(PageLivreClasse.contenuKey).hitTestable();
    expect(tester.getSemantics(page).label, isNot(contains('0')));
    // La page d'apres est la premiere d'Al-Fatiha.
    await tester.tap(_suivante);
    await tester.pumpAndSettle();
    expect(_pages(tester), <int>[2]);
    expect(
      _entete(tester),
      contains(t.livresClasse.versets(sourate: 'Al-Fatiha', debut: 1, fin: 4)),
    );
    semantique.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordinateur : deux pages, la page impaire a droite ; les touches '
      'du clavier tournent', (WidgetTester tester) async {
    await _ouvrir(tester, LivreClasse.coran, taille: _ordinateur);
    expect(_pages(tester)..sort(), <int>[1, 2]);
    final double droite = tester
        .getCenter(
          find.byWidgetPredicate(
            (Widget w) => w is PageLivreClasse && w.numero == 1,
          ),
        )
        .dx;
    final double gauche = tester
        .getCenter(
          find.byWidgetPredicate(
            (Widget w) => w is PageLivreClasse && w.numero == 2,
          ),
        )
        .dx;
    expect(droite, greaterThan(gauche));
    await capturerLivre(tester, 'lecteur_1280_coran_light');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(_pages(tester)..sort(), <int>[3, 4]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_pages(tester)..sort(), <int>[1, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablette, une page debout, deux pages couchee : on tourne au '
      'doigt ; les fleches et la place gardee suivent', (
    WidgetTester tester,
  ) async {
    for (final (Size ecran, int parOuverture) in const <(Size, int)>[
      (Size(768, 1024), 1),
      (Size(1024, 768), 2),
    ]) {
      _appareil = StockagePreferencesMemoire();
      await _ouvrir(tester, LivreClasse.apprendre, taille: ecran);
      final String raison = '$ecran';
      List<int> ouverture(int rang) => <int>[
        for (int i = 1; i <= parOuverture; i++) rang * parOuverture + i,
      ];
      expect(_pages(tester)..sort(), ouverture(0), reason: raison);

      // Un livre arabe : la suite vient de la gauche, sous le doigt.
      await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
      await tester.pumpAndSettle();
      expect(_pages(tester)..sort(), ouverture(1), reason: raison);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
      await tester.pumpAndSettle();
      expect(_pages(tester)..sort(), ouverture(0), reason: raison);

      // Les fleches tournent les memes pages.
      final Finder suivante = find.bySemanticsLabel(t.eleve.coran.pageSuivante);
      await tester.tap(suivante);
      await tester.pumpAndSettle();
      await tester.tap(suivante);
      await tester.pumpAndSettle();
      expect(_pages(tester)..sort(), ouverture(2), reason: raison);

      // Un doigt pose pendant le tour d'une fleche le ramene : le numero du bas
      // et la page montree disent la meme chose.
      await tester.tap(suivante);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final TestGesture doigt = await tester.startGesture(
        tester.getCenter(find.byType(PageView)),
      );
      await doigt.moveBy(const Offset(-120, 0));
      await tester.pump();
      await doigt.moveBy(const Offset(-120, 0));
      await tester.pump();
      await doigt.up();
      await tester.pumpAndSettle();
      final List<int> la = _pages(tester)..sort();
      expect(la, ouverture(2), reason: raison);
      expect(
        find.textContaining(parOuverture == 1 ? '${la.first}' : '${la.last}'),
        findsWidgets,
        reason: raison,
      );

      // La page lue se retrouve.
      await tester.pump(const Duration(seconds: 1));
      await _ouvrir(tester, LivreClasse.apprendre, taille: ecran);
      expect(_pages(tester)..sort(), ouverture(2), reason: raison);
      expect(tester.takeException(), isNull);
    }
  });

  // Relu le 24/12/2026 : deux touchers rapproches ne tournaient qu'une page, et
  // « precedente » juste apres « suivante » se perdait.
  for (final (Size ecran, int parOuverture) in const <(Size, int)>[
    (Size(768, 1024), 1),
    (Size(1024, 768), 2),
  ]) {
    Future<void> suivante(WidgetTester x) =>
        x.tap(find.bySemanticsLabel(t.eleve.coran.pageSuivante));
    Future<void> precedente(WidgetTester x) =>
        x.tap(find.bySemanticsLabel(t.eleve.coran.pagePrecedente));
    Future<void> touche(WidgetTester x) =>
        x.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    Future<void> doigt(WidgetTester x) =>
        x.fling(find.byType(PageView), const Offset(300, 0), 1200);

    /// Les pages de l'ouverture [rang], et ce que dit le bas de l'ecran.
    void verifier(WidgetTester tester, int rang, String raison) {
      final List<int> pages = <int>[
        for (int i = 1; i <= parOuverture; i++) rang * parOuverture + i,
      ];
      final int total = const ReglageLivre()
          .plan(LivreClasse.apprendre)
          .dernier;
      expect(_pages(tester)..sort(), pages, reason: raison);
      expect(
        find.text(
          parOuverture == 1
              ? t.commun.formats.pageSur(page: pages.first, total: total)
              : t.livresClasse.pagesSur(
                  debut: pages.first,
                  fin: pages.last,
                  total: total,
                ),
        ),
        findsOneWidget,
        reason: raison,
      );
    }

    for (final (
          String nom,
          List<Future<void> Function(WidgetTester)> gestes,
          int rang,
        )
        in <(String, List<Future<void> Function(WidgetTester)>, int)>[
          (
            'deux fois suivante',
            <Future<void> Function(WidgetTester)>[suivante, suivante],
            2,
          ),
          (
            'quatre fois suivante',
            <Future<void> Function(WidgetTester)>[
              suivante,
              suivante,
              suivante,
              suivante,
            ],
            4,
          ),
          (
            'suivante puis precedente',
            <Future<void> Function(WidgetTester)>[suivante, precedente],
            0,
          ),
          (
            'deux touches du clavier',
            <Future<void> Function(WidgetTester)>[touche, touche],
            2,
          ),
          (
            'le doigt puis suivante',
            <Future<void> Function(WidgetTester)>[doigt, suivante],
            2,
          ),
          (
            'le doigt puis precedente',
            <Future<void> Function(WidgetTester)>[doigt, precedente],
            0,
          ),
        ]) {
      testWidgets('$ecran : $nom, sans attendre la fin du tour', (
        WidgetTester tester,
      ) async {
        for (final int ecart in <int>[
          // Un doigt ne passe pas de la page a la fleche plus vite.
          if (gestes.first != doigt) ...<int>[16, 30, 60],
          100,
          150,
          200,
          300,
          400,
        ]) {
          _appareil = StockagePreferencesMemoire();
          await _ouvrir(tester, LivreClasse.apprendre, taille: ecran);
          for (final Future<void> Function(WidgetTester) geste in gestes) {
            await geste(tester);
            await tester.pump();
            await tester.pump(Duration(milliseconds: ecart));
          }
          await tester.pumpAndSettle();
          verifier(tester, rang, '$ecart ms');
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      '$ecran : une page choisie dans « Aller a », puis suivante sans '
      'attendre',
      (WidgetTester tester) async {
        _appareil = StockagePreferencesMemoire();
        await _ouvrir(tester, LivreClasse.apprendre, taille: ecran);
        await suivante(tester);
        await tester.pump();
        await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
        await tester.pumpAndSettle();
        final int rang = 40 ~/ parOuverture;
        tester
            .widget<FeuilleAllerALivre>(find.byType(FeuilleAllerALivre))
            .onChoisir(41);
        Navigator.of(tester.element(find.byType(FeuilleAllerALivre))).pop();
        await tester.pumpAndSettle();
        verifier(tester, rang, 'choisie');
        await suivante(tester);
        await tester.pump(const Duration(milliseconds: 30));
        await suivante(tester);
        await tester.pumpAndSettle();
        verifier(tester, rang + 2, 'puis suivante');
        expect(tester.takeException(), isNull);
      },
    );
  }

  // Relu le 24/12/2026 : le tour d'une fleche visait un endroit de l'ancienne
  // taille ; tourner la tablette pendant ce tour menait de la page 41 a la page
  // 29, et cette page se gardait.
  for (final (String quoi, Size avant, Size apres)
      in const <(String, Size, Size)>[
        ('la tablette se couche', Size(768, 1024), Size(1024, 768)),
        ('la tablette se redresse', Size(1024, 768), Size(768, 1024)),
        ('la fenetre s elargit, une page', Size(700, 1024), Size(820, 1180)),
        ('la fenetre se resserre, une page', Size(820, 1180), Size(700, 1024)),
        ('la fenetre s elargit, deux pages', Size(1024, 768), Size(1366, 1024)),
        (
          'la fenetre se resserre, deux pages',
          Size(1366, 1024),
          Size(1024, 768),
        ),
      ]) {
    testWidgets('$quoi pendant le tour d une fleche : la page demandee, et '
        'c est elle qui se garde', (WidgetTester tester) async {
      for (final int ecart in <int>[0, 16, 60, 120, 200]) {
        for (final bool suivante in <bool>[true, false]) {
          final String raison =
              '$ecart ms, ${suivante ? 'suivante' : 'precedente'}';
          _appareil = StockagePreferencesMemoire();
          await _ouvrir(tester, LivreClasse.apprendre, taille: avant);
          await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
          await tester.pumpAndSettle();
          tester
              .widget<FeuilleAllerALivre>(find.byType(FeuilleAllerALivre))
              .onChoisir(41);
          Navigator.of(tester.element(find.byType(FeuilleAllerALivre))).pop();
          await tester.pumpAndSettle();
          final List<int> depart = _pages(tester)..sort();
          expect(depart, contains(41), reason: raison);

          await tester.tap(
            find.bySemanticsLabel(
              suivante
                  ? t.eleve.coran.pageSuivante
                  : t.eleve.coran.pagePrecedente,
            ),
          );
          await tester.pump();
          await tester.pump(Duration(milliseconds: ecart));
          fixerVueCapture(tester, apres, 1);
          await tester.pumpAndSettle();
          final int demandee = suivante ? depart.last + 1 : depart.first - 1;
          expect(_pages(tester), contains(demandee), reason: raison);

          // Rouvert, le livre est a la meme ouverture.
          final List<int> ici = _pages(tester)..sort();
          await tester.pump(const Duration(seconds: 1));
          await _ouvrir(tester, LivreClasse.apprendre, taille: apres);
          expect(_pages(tester)..sort(), ici, reason: '$raison, rouvert');
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ordinateur : pas de glisser a la souris, les fleches tournent', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.coran, taille: _ordinateur);
    expect(find.byType(PageView), findsNothing);
    await tester.tap(find.bySemanticsLabel(t.eleve.coran.pageSuivante));
    await tester.pumpAndSettle();
    expect(_pages(tester)..sort(), <int>[3, 4]);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('un livre que la direction retient ne montre aucune page', (
    WidgetTester tester,
  ) async {
    _serveur = (LivreClasse _) => false;
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byType(PageLivreClasse), findsNothing);
    expect(find.text(t.tc.bibliotheque.introuvable.message), findsOneWidget);
    expect(find.byKey(LecteurLivrePage.reglagesKey), findsNothing);
    expect(find.byKey(LecteurLivrePage.retourKey), findsOneWidget);
    await capturerLivre(tester, 'lecteur_390_retenu_light');
  });

  testWidgets('sans reseau : une phrase et « Reessayer » ; un livre deja '
      'ouvert ici se relit', (WidgetTester tester) async {
    _serveur = (LivreClasse _) => throw StateError('pas de reseau');
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byType(PageLivreClasse), findsNothing);
    expect(find.text(t.tc.bibliotheque.indisponible.message), findsOneWidget);

    _serveur = (LivreClasse _) => true;
    await tester.tap(find.text(t.tc.bibliotheque.indisponible.action));
    await tester.pumpAndSettle();
    expect(find.byType(PageLivreClasse), findsWidgets);

    _serveur = (LivreClasse _) => throw StateError('pas de reseau');
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
  });

  testWidgets('reseau coupe : la phrase vient tout de suite', (
    WidgetTester tester,
  ) async {
    // Une vraie coupure est une exception, que Riverpod relance seul par
    // defaut : l'ecran restait sur son attente jusqu'a la derniere relance.
    int appels = 0;
    _serveur = (LivreClasse _) {
      appels++;
      throw Exception('connexion coupee');
    };
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.text(t.tc.bibliotheque.indisponible.message), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(appels, 1);
  });

  testWidgets('un livre retire se ferme a la prochaine reponse du serveur', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byType(PageLivreClasse), findsWidgets);
    _serveur = (LivreClasse _) => false;
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byType(PageLivreClasse), findsNothing);
    // Et sans reseau ensuite, il reste ferme.
    _serveur = (LivreClasse _) => throw StateError('pas de reseau');
    await _ouvrir(tester, LivreClasse.priere);
    expect(find.byType(PageLivreClasse), findsNothing);
  });

  testWidgets('en arabe et en grand texte, rien ne deborde', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final LivreClasse l in LivreClasse.values) {
      await _ouvrir(tester, l, theme: ThemeMode.dark);
      expect(tester.takeException(), isNull, reason: l.name);
    }
    await capturerLivre(tester, 'lecteur_390_arabe_dark');
  });
}
