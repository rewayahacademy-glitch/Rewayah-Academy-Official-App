// La liste par pages, commune a toutes les listes du serveur (directeur,
// 25/12/2026 : « elle ne se finit jamais »).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/liste_par_pages.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/harnais.dart' show FauxServiceReseau;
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
    _serveur.panne = StateError('panne');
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
      ..panne = StateError('panne');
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
    _serveur.panne = StateError('panne');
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
    testWidgets('un refus du serveur remplace la page deja lue : '
        '${refus.runtimeType}', (WidgetTester tester) async {
      _serveur = _Serveur(<String, List<String>>{'a': _lignes(5)});
      await _monter(tester);
      _serveur.panne = refus;
      _relire(tester);
      await tester.pumpAndSettle();
      expect(find.text('Ligne 1'), findsNothing);
      expect(find.text('La liste n a pas pu etre lue'), findsOneWidget);
    });
  }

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
    _serveur.panne = StateError('panne');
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

  test('une premiere page gardee l est une fois lue ; apres une relecture '
      'ratee, elle s oublie et se relit au retour', () async {
    int lectures = 0;
    bool panne = false;
    final FutureProvider<int> premiere = FutureProvider.autoDispose<int>((
      Ref ref,
    ) {
      lectures++;
      return gardeeUneFoisLue(
        ref,
        panne ? Future<int>.error(StateError('panne')) : Future<int>.value(1),
      );
    }, retry: (int _, Object _) => null);
    final ProviderContainer portee = ProviderContainer();
    addTearDown(portee.dispose);
    Future<void> montrer({bool relire = false}) async {
      final ProviderSubscription<AsyncValue<int>> ecran = portee.listen(
        premiere,
        (AsyncValue<int>? _, AsyncValue<int> _) {},
        onError: (Object _, StackTrace _) {},
      );
      await pumpEventQueue();
      if (relire) portee.invalidate(premiere);
      await pumpEventQueue();
      ecran.close();
      await pumpEventQueue();
    }

    await montrer();
    await montrer();
    expect(lectures, 1, reason: 'gardee');
    panne = true;
    await montrer(relire: true);
    expect(lectures, 2, reason: 'la relecture a rate');
    panne = false;
    await montrer();
    expect(lectures, 3, reason: 'relue au retour');
    await montrer();
    expect(lectures, 3, reason: 'gardee de nouveau');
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
    _serveur.panne = StateError('reseau');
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
    _serveur.panne = StateError('panne');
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
        ..panne = StateError('reseau');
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
    _serveur.panne = StateError('reseau');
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
