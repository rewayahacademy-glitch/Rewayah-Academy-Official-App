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
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../../capture/outil_capture.dart';
import '../../support/captures_livres.dart';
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
];

Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre, {
  Size taille = _telephone,
  ThemeMode theme = ThemeMode.light,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      LecteurLivrePage(livre: livre, onRetour: () {}),
      surcharges: _surcharges(),
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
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

  testWidgets('« A dire » : dans la table, pour qui enseigne seulement', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.apprendre);
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    expect(find.byKey(FeuilleAllerALivre.aDireKey), findsNothing);

    // La premiere page montre tout l'alphabet ; la lecon 1 vient apres.
    _enseigne = true;
    await _ouvrir(tester, LivreClasse.apprendre);
    expect(_entete(tester), contains(t.livresClasse.toutAlphabet));
    await tester.tap(_suivante);
    await tester.pumpAndSettle();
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
    expect(_entete(tester), contains(t.livresClasse.parties.lettres));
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

  testWidgets('« Aller a » : les parties, la partie pas encore ouverte, puis '
      'une lecon ; la page d avant saute la partie fermee', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.apprendre);
    final PlanLivre plan = const ReglageLivre().plan(LivreClasse.apprendre);
    final VoletLivre lecture = _volet(plan, PartieLivre.lecture);
    await _toucher(tester, find.byKey(LecteurLivrePage.allerAKey));
    expect(
      find.byKey(FeuilleAllerALivre.clePartie(PartieLivre.lettres)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(FeuilleAllerALivre.clePartie(PartieLivre.voyelles)),
        matching: find.text(t.livresClasse.pasOuverte),
      ),
      findsOneWidget,
    );
    await capturerLivre(tester, 'lecteur_390_aller_a_light');
    await _toucher(
      tester,
      find.byKey(FeuilleAllerALivre.cleEntree(lecture.etat.premier)),
    );
    expect(_pages(tester), <int>[lecture.etat.premier]);
    expect(_entete(tester), contains(t.livresClasse.parties.lecture));
    await tester.tap(_precedente);
    await tester.pumpAndSettle();
    expect(_pages(tester), <int>[plan.volets.first.etat.dernier]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('« Les sourates courtes » : les dix-sept sourates d abord, puis '
      'une lecon, dite comme dans le Coran ; la taille garde le verset', (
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
    expect(_entete(tester), contains(t.livresClasse.parties.sourates));
    expect(_entete(tester), contains(t.livresClasse.toutesSourates));

    // La lecon 13 : Al-'Adiyat, a partir du verset 7.
    await aller(sourates.etat.premier + _pageDuChapitre(sourates, 'L13') - 1);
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
    Navigator.of(tester.element(find.byType(FeuilleReglagesLivre))).pop();
    await tester.pumpAndSettle();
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
    // La lecon 3 de « Lire dans le Coran ».
    await _toucher(
      tester,
      find.byKey(
        FeuilleAllerALivre.cleEntree(
          lecture.etat.premier + _pageDuChapitre(lecture, 'L3') - 1,
        ),
      ),
    );
    final String avant = _entete(tester);
    expect(avant, contains(t.livresClasse.lecon(numero: 3)));

    await _toucher(tester, find.byKey(LecteurLivrePage.reglagesKey));
    await tester.tap(find.text(t.livresClasse.tailles.adultes));
    await tester.pumpAndSettle();
    await capturerLivre(tester, 'lecteur_390_tailles_light');
    Navigator.of(tester.element(find.byType(FeuilleReglagesLivre))).pop();
    await tester.pumpAndSettle();
    expect(_entete(tester), contains(t.livresClasse.lecon(numero: 3)));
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
