// La liste par pages, commune a toutes les listes du serveur (directeur,
// 25/12/2026 : « elle ne se finit jamais »).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/liste_par_pages.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/harnais.dart' show FauxServiceReseau, coucheAvisDeTest;
import '../../support/listes_par_pages.dart';

/// Le serveur de l'essai : une liste par filtre, un delai, une panne.
class _Serveur {
  _Serveur(this.listes);

  final Map<String, List<String>> listes;
  final List<(String, String?)> lues = <(String, String?)>[];
  Duration? delai;
  Object? panne;

  /// La page dont l'appareil ne sait lire aucune ligne.
  String? illisible;

  Future<PageCurseur<String>> lire(String filtre, String? curseur) async {
    lues.add((filtre, curseur));
    if (delai case final Duration d) await Future<void>.delayed(d);
    if (panne case final Object e) {
      Error.throwWithStackTrace(e, StackTrace.current);
    }
    final PageCurseur<String> page = pageDe<String>(
      listes[filtre]!,
      curseur: curseur,
    );
    if (illisible == null || illisible != curseur) return page;
    return PageCurseur<String>(
      lignes: const <String>[],
      total: page.total,
      suivant: page.suivant,
      taille: page.taille,
    );
  }
}

List<String> _lignes(int n, {String nom = 'Ligne'}) => <String>[
  for (int i = 1; i <= n; i++) '$nom $i',
];

late _Serveur _serveur;

final FutureProviderFamily<PageCurseur<String>, (String, String?)> _page =
    FutureProvider.autoDispose.family<PageCurseur<String>, (String, String?)>(
      (Ref _, (String, String?) cle) => _serveur.lire(cle.$1, cle.$2),
      retry: (int _, Object _) => _relance,
    );

/// L'attente avant la relance automatique d'une lecture ratee ; `null` : aucune.
Duration? _relance;

/// La veille de l'application : au retour du reseau, elle relit elle aussi la
/// page.
final Provider<void> _veille = Provider<void>((Ref ref) {
  ref.listen<AsyncValue<bool>>(horsLigneProvider, (
    AsyncValue<bool>? avant,
    AsyncValue<bool> apres,
  ) {
    if ((avant?.value ?? false) && apres.value == false) ref.invalidate(_page);
  });
});

final ValueNotifier<String> _filtre = ValueNotifier<String>('a');
late FauxServiceReseau _reseau;

Future<void> _monter(
  WidgetTester tester, {
  bool piedToujours = false,
  double avant = 120,
  Widget? Function(Object erreur, VoidCallback? reessayer)? etatEchec,
  PageApresGestes<PageCurseur<String>>? gestes,
  bool veille = false,
}) async {
  tester.view.physicalSize = const Size(390, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _filtre.value = 'a';
  _reseau = FauxServiceReseau();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [serviceReseauProvider.overrideWithValue(_reseau)],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          builder: coucheAvisDeTest,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (veille)
                    Consumer(
                      builder: (BuildContext _, WidgetRef ref, Widget? _) {
                        ref.watch(_veille);
                        return const SizedBox.shrink();
                      },
                    ),
                  SizedBox(height: avant, child: const Text('Le haut')),
                  ValueListenableBuilder<String>(
                    valueListenable: _filtre,
                    builder: (BuildContext _, String filtre, Widget? _) =>
                        ListeParPages<PageCurseur<String>>(
                          lecture: (String? c) => _page((filtre, c)),
                          filtre: filtre,
                          gestes: gestes,
                          piedToujours: piedToujours,
                          titreEchec: 'La liste n a pas pu etre lue',
                          etatEchec: etatEchec,
                          tete: (PageCurseur<String>? p) =>
                              Text('Total ${p?.total ?? '...'}'),
                          vide: const Text('Rien'),
                          construire: (PageCurseur<String> p) => Column(
                            children: <Widget>[
                              for (final String l in p.lignes)
                                SizedBox(height: 48, child: Text(l)),
                            ],
                          ),
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
}

/// La veille relit la liste.
void _relire(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(ListeParPages<PageCurseur<String>>)),
).invalidate(_page);

ScrollPosition _defileur(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('une page a la fois, jusqu a la derniere, et retour', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    expect(find.text('Ligne 20'), findsOneWidget);
    expect(find.text('Ligne 21'), findsNothing);
    expect(trancheMontree(tester), '1-20 sur 45');
    expect(pagePrecedente, findsNothing);

    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 20'), findsNothing);
    expect(find.text('Ligne 21'), findsOneWidget);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '41-45 sur 45');
    expect(pageSuivante, findsNothing, reason: 'une fleche sans page');

    await _toucher(tester, pagePrecedente);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '21-40 sur 45');
    expect(find.text('Ligne 40'), findsOneWidget);
    expect(_serveur.lues.toSet(), <(String, String?)>{
      ('a', null),
      ('a', '20'),
      ('a', '40'),
    });
  });

  testWidgets('tourner la page se voit tout de suite, et remonte', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    _serveur.delai = const Duration(seconds: 3);
    await _toucher(tester, pageSuivante);
    await tester.pump();
    await tester.pump();
    // La reponse n'est pas la : la tranche a change, les anciennes lignes ne
    // sont plus la, l'ecran est revenu en haut.
    expect(trancheMontree(tester), '21-40 sur 45');
    expect(find.text('Ligne 1'), findsNothing);
    expect(_defileur(tester).pixels, 0);
    expect(find.text('Total 45'), findsOneWidget, reason: 'la tete reste');
    expect(pagePrecedente, findsOneWidget, reason: 'on peut revenir');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Ligne 21'), findsOneWidget);
  });

  testWidgets('sous un long haut de page, l ecran revient au debut de la '
      'liste, pas en haut', (WidgetTester tester) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester, avant: 2000);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(_defileur(tester).pixels, 2000);
    expect(tester.getTopLeft(find.text('Total 45')).dy, 0);
  });

  testWidgets('au milieu d une page : la suite se lit depuis le haut de '
      'l ecran, jamais depuis son bas', (WidgetTester tester) async {
    // L'ecran fait 600 : la liste commence a 500, puis a 200.
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester, avant: 500);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Total 45')).dy, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(tester, avant: 200);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('Le haut'), findsOneWidget);
    expect(_defileur(tester).pixels, 0, reason: 'le haut de page se voit');
    expect(tester.getTopLeft(find.text('Total 45')).dy, 200);
  });

  testWidgets('un echec garde la place : relire, ou revenir', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    _serveur.panne = TimeoutException('panne');
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('La liste n a pas pu etre lue'), findsOneWidget);
    expect(trancheMontree(tester), '21-40 sur 45');
    expect(pagePrecedente, findsOneWidget);

    _serveur
      ..panne = null
      ..lues.clear();
    await tester.tap(find.text(t.commun.etats.actions.reessayer));
    await tester.pumpAndSettle();
    expect(_serveur.lues, <(String, String?)>[('a', '20')]);
    expect(find.text('Ligne 21'), findsOneWidget);
  });

  testWidgets('un echec qui a sa propre phrase la dit ; les autres, celle de '
      'la liste', (WidgetTester tester) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(5)})
      ..panne = ArgumentError('droit');
    await _monter(
      tester,
      etatEchec: (Object e, VoidCallback? _) =>
          e is ArgumentError ? const Text('La direction seulement') : null,
    );
    await tester.pumpAndSettle();
    expect(find.text('La direction seulement'), findsOneWidget);
    expect(find.text('La liste n a pas pu etre lue'), findsNothing);

    _serveur
      ..listes['b'] = _lignes(5)
      ..panne = TimeoutException('panne');
    _filtre.value = 'b';
    await tester.pumpAndSettle();
    expect(find.text('La direction seulement'), findsNothing);
    expect(find.text('La liste n a pas pu etre lue'), findsOneWidget);
  });

  testWidgets('un filtre qui change repart de la premiere page', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{
      'a': _lignes(45),
      'b': _lignes(30, nom: 'Autre'),
    });
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    _filtre.value = 'b';
    await tester.pump();
    expect(
      piedDeListe,
      findsNothing,
      reason: 'le total de l autre filtre n est pas le sien',
    );
    await tester.pumpAndSettle();
    expect(find.text('Autre 1'), findsOneWidget);
    expect(trancheMontree(tester), '1-20 sur 30');
  });

  testWidgets('relue par la veille, la page montree reste montree', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    _serveur.listes['a'] = _lignes(46, nom: 'Neuve');
    _relire(tester);
    await tester.pumpAndSettle();
    expect(find.text('Neuve 21'), findsOneWidget);
    expect(trancheMontree(tester), '21-40 sur 46');
  });

  testWidgets('en ligne : une relecture qui echoue garde les lignes, le pied '
      'et la suite', (WidgetTester tester) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    _serveur.panne = TimeoutException('panne');
    _relire(tester);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 21'), findsOneWidget);
    expect(find.text('La liste n a pas pu etre lue'), findsNothing);
    expect(trancheMontree(tester), '21-40 sur 45');

    _serveur.panne = null;
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '41-45 sur 45');
  });

  for (final Object refus in <Object>[
    const PermissionInsuffisante('essai'),
    const PostgrestException(message: 'droit retire', code: '42501'),
  ]) {
    testWidgets('un droit retire ne laisse rien de la page lue, nombres '
        'compris, ni « Reessayer » : ${refus.runtimeType}', (
      WidgetTester tester,
    ) async {
      _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
      await _monter(tester);
      expect(find.text('Total 45'), findsOneWidget);
      expect(trancheMontree(tester), '1-20 sur 45');
      _serveur.panne = refus;
      _relire(tester);
      await tester.pumpAndSettle();
      expect(find.text('Ligne 1'), findsNothing);
      expect(piedDeListe, findsNothing);
      expect(find.text('Total ...'), findsOneWidget);
      expect(find.text(t.commun.etats.accesRefuse.phrase), findsOneWidget);
      expect(find.text('La liste n a pas pu etre lue'), findsNothing);
      expect(find.text(t.commun.etats.actions.reessayer), findsNothing);

      // Le droit revient.
      _serveur.panne = null;
      _relire(tester);
      await tester.pumpAndSettle();
      expect(find.text('Ligne 1'), findsOneWidget);
      expect(find.text('Total 45'), findsOneWidget);
      expect(trancheMontree(tester), '1-20 sur 45');
    });
  }

  testWidgets('un refus qui ne vise que cette page garde la fleche du retour', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    _serveur.panne = const PostgrestException(
      message: 'curseur illisible',
      code: '22023',
    );
    _relire(tester);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 21'), findsNothing);
    expect(find.text('La liste n a pas pu etre lue'), findsOneWidget);
    expect(pagePrecedente, findsOneWidget);
  });

  testWidgets(
    'une panne qui dure se dit, avec l heure de la derniere lecture et '
    '« Reessayer »',
    (WidgetTester tester) async {
      _serveur = _Serveur(<String, List<String>>{'a': _lignes(5)});
      await _monter(tester);
      final Finder ancienne = find.byKey(LectureAncienne.cle);
      _serveur.panne = TimeoutException('reseau');
      _relire(tester);
      await tester.pumpAndSettle();
      expect(find.text('Ligne 1'), findsOneWidget);
      expect(ancienne, findsNothing);
      await tester.pump(AppDelais.lectureAncienne);
      await tester.pumpAndSettle();
      expect(ancienne, findsOneWidget);
      expect(find.text('Ligne 1'), findsOneWidget);

      _serveur.panne = null;
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();
      expect(ancienne, findsNothing);
      expect(find.text('Ligne 1'), findsOneWidget);
    },
  );

  testWidgets('deux touchers rapides sur la fleche : une seule page', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(65)});
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.tap(pageSuivante, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '21-40 sur 65');
    expect(find.text('Ligne 21'), findsOneWidget);

    await _toucher(tester, pagePrecedente);
    await tester.tap(pagePrecedente, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '1-20 sur 65');
  });

  testWidgets('une page dont aucune ligne ne se lit garde sa place : la suite '
      'reste ouverte', (WidgetTester tester) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(65)})
      ..illisible = '20';
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('Rien'), findsOneWidget);
    expect(trancheMontree(tester), '21-40 sur 65');
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 41'), findsOneWidget);
    expect(trancheMontree(tester), '41-60 sur 65');
  });

  testWidgets('un geste confirme se lit sur sa ligne tout de suite, et meme '
      'quand la relecture rate ; la page suivante du serveur a raison', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    final PageApresGestes<PageCurseur<String>> gestes =
        PageApresGestes<PageCurseur<String>>();
    await _monter(tester, gestes: gestes);
    gestes.confirmer(
      (PageCurseur<String> p) =>
          p.changee((String l) => l == 'Ligne 2' ? 'Ligne 2, faite' : l),
    );
    // La relecture tarde : la ligne dit deja le geste.
    _serveur.delai = const Duration(seconds: 1);
    _relire(tester);
    await tester.pump();
    expect(find.text('Ligne 2, faite'), findsOneWidget);
    expect(find.text('Ligne 2'), findsNothing);
    // Elle rate : la ligne le dit encore.
    _serveur.panne = TimeoutException('panne');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Ligne 2, faite'), findsOneWidget);
    expect(trancheMontree(tester), '1-20 sur 45');
    // Le serveur repond enfin : ce qu'il dit l'emporte.
    _serveur
      ..panne = null
      ..delai = null
      ..listes['a']![1] = 'Ligne 2, autrement';
    _relire(tester);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 2, autrement'), findsOneWidget);
    expect(find.text('Ligne 2, faite'), findsNothing);
    // Un geste ne change que la page de sa ligne.
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 21'), findsOneWidget);
    expect(find.text('Ligne 2, faite'), findsNothing);
  });

  test('un geste reste ecrit sur sa page, meme confirme depuis une autre, '
      'jusqu a ce que le serveur la rende de nouveau', () {
    PageCurseur<String> page(List<String> lignes) => pageDe<String>(lignes);
    final PageCurseur<String> une = page(<String>['a', 'b']);
    final PageCurseur<String> deux = page(<String>['c']);
    final PageApresGestes<PageCurseur<String>> gestes =
        PageApresGestes<PageCurseur<String>>();
    expect(gestes.vue('une', une), same(une));
    expect(gestes.vue('deux', deux), same(deux));
    gestes.confirmer(
      (PageCurseur<String> p) =>
          p.changee((String l) => l == 'a' ? 'a, fait' : l),
    );
    expect(gestes.vue('deux', deux).lignes, <String>['c']);
    expect(gestes.vue('une', une).lignes, <String>['a, fait', 'b']);
    final PageCurseur<String> relue = page(<String>['a, autrement', 'b']);
    expect(gestes.vue('une', relue), same(relue));
  });

  test('le nombre qui attend suit les lignes que le geste change, et elles '
      'seules', () {
    bool attend(String l) => l.startsWith('attend');
    PageAvecAttente<String> page(List<String> lignes) =>
        PageAvecAttente<String>(pageDe<String>(lignes), attendent: 12);
    int apres(List<String> lignes, String ligne, String devenue) =>
        page(lignes)
            .changee((String l) => l == ligne ? devenue : l, attend: attend)
            .attendent;
    const List<String> lignes = <String>['attend 1', 'attend 2', 'faite 3'];
    expect(apres(lignes, 'attend 1', 'faite 1'), 11);
    // Deja decidee sur cette page, ou absente : le serveur la compte deja.
    expect(apres(lignes, 'faite 3', 'retiree 3'), 12);
    expect(apres(lignes, 'attend 4', 'faite 4'), 12);
  });

  group('la premiere page, gardee une fois lue', () {
    late ProviderContainer portee;
    late int lectures;
    late bool panne;
    late FutureProvider<int> liste;

    setUp(() {
      lectures = 0;
      panne = false;
      portee = ProviderContainer();
      addTearDown(portee.dispose);
      liste = FutureProvider.autoDispose<int>((Ref ref) {
        lectures++;
        return gardeeUneFoisLue(
          ref,
          liste,
          panne
              ? Future<int>.error(TimeoutException('panne'))
              : Future<int>.value(lectures),
        );
      }, retry: (int _, Object _) => null);
    });

    /// L'ecran s'ouvre, [pendant] s'y passe, il se ferme ; rend ce qu'il montrait.
    Future<AsyncValue<int>> montrer([void Function()? pendant]) async {
      final ProviderSubscription<AsyncValue<int>> ecran = portee.listen(
        liste,
        (AsyncValue<int>? _, AsyncValue<int> _) {},
      );
      await pumpEventQueue();
      pendant?.call();
      await pumpEventQueue();
      final AsyncValue<int> montre = ecran.read();
      ecran.close();
      await pumpEventQueue();
      return montre;
    }

    void veille() => portee.invalidate(liste);
    void geste() => portee
      ..invalidate(pagesGardeesProvider(liste.from))
      ..invalidate(liste);

    test('rouverte, elle est la, sans nouvelle lecture ; la veille ne la relit '
        'pas tant que personne ne la regarde', () async {
      await montrer();
      expect((await montrer()).value, 1);
      expect(lectures, 1);
      veille();
      await pumpEventQueue();
      expect(lectures, 1);
      expect((await montrer()).value, 2);
    });

    test('sans geste, elle reste, meme quand le reseau manque a la relecture, '
        'montree ou non', () async {
      await montrer();
      panne = true;
      expect((await montrer(veille)).value, 1);
      expect((await montrer()).value, 1);
      veille();
      expect((await montrer()).value, 1);
    });

    test('apres un geste dont la relecture rate, elle s oublie une fois '
        'quittee ; la lecture suivante la garde de nouveau', () async {
      await montrer();
      panne = true;
      expect((await montrer(geste)).value, 1, reason: 'encore a l ecran');
      expect((await montrer()).hasValue, isFalse, reason: 'oubliee');
      panne = false;
      expect((await montrer()).value, 4);
      panne = true;
      expect((await montrer(veille)).value, 4, reason: 'gardee de nouveau');
    });

    test('jamais lue, elle ne garde pas son echec', () async {
      panne = true;
      expect((await montrer()).hasError, isTrue);
      panne = false;
      expect((await montrer()).value, 2);
    });
  });

  testWidgets('une page videe ramene a la precedente', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(41)});
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '41-41 sur 41');
    _serveur.listes['a'] = _lignes(40);
    _relire(tester);
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '21-40 sur 40');
    expect(find.text('Rien'), findsNothing);
  });

  testWidgets('une seule page : pas de pied, sauf si la liste le demande', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(3)});
    await _monter(tester);
    expect(find.text('Ligne 3'), findsOneWidget);
    expect(piedDeListe, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(tester, piedToujours: true);
    expect(trancheMontree(tester), '1-3 sur 3');
  });

  testWidgets('aucune ligne : la phrase de la liste, sans pied', (
    WidgetTester tester,
  ) async {
    _serveur = _Serveur(<String, List<String>>{'a': <String>[]});
    await _monter(tester, piedToujours: true);
    expect(find.text('Rien'), findsOneWidget);
    expect(piedDeListe, findsNothing);
  });

  testWidgets('hors ligne : une page deja lue reste, une page jamais lue le '
      'dit', (WidgetTester tester) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    final ProviderContainer portee = ProviderScope.containerOf(
      tester.element(find.byType(ListeParPages<PageCurseur<String>>)),
    );
    _reseau.horsLigneRendu = true;
    _serveur.panne = TimeoutException('reseau');
    portee
      ..invalidate(horsLigneProvider)
      ..invalidate(_page);
    await tester.pumpAndSettle();
    expect(find.text('Ligne 1'), findsOneWidget);
    await _toucher(tester, pageSuivante);
    await tester.pumpAndSettle();
    expect(find.text('La liste n a pas pu etre lue'), findsOneWidget);
    expect(pagePrecedente, findsOneWidget);
    Future<void> reseau({required bool coupe}) async {
      _reseau.horsLigneRendu = coupe;
      portee.invalidate(horsLigneProvider);
      await tester.pumpAndSettle();
    }

    // Le reseau revient : la page montree se relit, sans geste, une fois.
    final int lectures = _serveur.lues.length;
    _serveur.panne = null;
    await reseau(coupe: false);
    expect(find.text('Ligne 21'), findsOneWidget);
    expect(_serveur.lues, hasLength(lectures + 1));
    // Une page lue n'est pas relue pour si peu, ni une page en echec quand le
    // reseau s'en va.
    await reseau(coupe: true);
    await reseau(coupe: false);
    expect(_serveur.lues, hasLength(lectures + 1));
    _serveur.panne = TimeoutException('panne');
    portee.invalidate(_page);
    await tester.pumpAndSettle();
    expect(_serveur.lues, hasLength(lectures + 2));
    await reseau(coupe: true);
    expect(_serveur.lues, hasLength(lectures + 2));
  });

  for (final bool avant in <bool>[true, false]) {
    testWidgets('au retour du reseau, une seule demande, meme quand la veille '
        'relit aussi (${avant ? 'avant' : 'apres'} la liste)', (
      WidgetTester tester,
    ) async {
      _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)})
        ..panne = TimeoutException('reseau');
      await _monter(tester, veille: avant);
      final ProviderContainer portee = ProviderScope.containerOf(
        tester.element(find.byType(ListeParPages<PageCurseur<String>>)),
      );
      if (!avant) portee.listen<void>(_veille, (_, _) {});
      _reseau.horsLigneRendu = true;
      portee.invalidate(horsLigneProvider);
      await tester.pumpAndSettle();
      expect(find.text('La liste n a pas pu etre lue'), findsOneWidget);

      final int lectures = _serveur.lues.length;
      _serveur
        ..panne = null
        ..delai = const Duration(milliseconds: 300);
      _reseau.horsLigneRendu = false;
      portee.invalidate(horsLigneProvider);
      await tester.pumpAndSettle();
      expect(find.text('Ligne 1'), findsOneWidget);
      expect(_serveur.lues, hasLength(lectures + 1));
    });
  }

  testWidgets('au retour du reseau, une relance automatique en attente part '
      'tout de suite, une fois', (WidgetTester tester) async {
    _serveur = _Serveur(<String, List<String>>{'a': _lignes(45)});
    await _monter(tester);
    final ProviderContainer portee = ProviderScope.containerOf(
      tester.element(find.byType(ListeParPages<PageCurseur<String>>)),
    );
    // Rien ne se pose pendant l'attente d'une relance : « Reessayer » tourne.
    Future<void> laisserFaire() async {
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    _relance = const Duration(seconds: 8);
    addTearDown(() => _relance = null);
    _serveur.panne = TimeoutException('reseau');
    _reseau.horsLigneRendu = true;
    portee.invalidate(horsLigneProvider);
    await _toucher(tester, pageSuivante);
    await laisserFaire();
    expect(find.text('Ligne 21'), findsNothing);

    final int lectures = _serveur.lues.length;
    _serveur.panne = null;
    _reseau.horsLigneRendu = false;
    portee.invalidate(horsLigneProvider);
    await laisserFaire();
    expect(find.text('Ligne 21'), findsOneWidget);
    expect(_serveur.lues, hasLength(lectures + 1));
    await tester.pump(const Duration(seconds: 10));
    expect(_serveur.lues, hasLength(lectures + 1));
  });
}
