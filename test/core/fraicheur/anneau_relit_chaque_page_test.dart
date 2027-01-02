// « Tirer pour actualiser » montre un anneau sur toute page qui defile : ce
// controle refuse une page dont l'anneau tournerait sans rien relire.
//
// - une lecture (`FutureProvider`) est relue toute seule ; elle ne peut s'en
//   passer qu'avec `name: lectureFixe`, et sa raison ici ;
// - un flux ou un `AsyncNotifier` est dans `fluxRelusAuTirage` (ou dans les
//   listes de la veille), ou sa raison est ici ;
// - une page a anneau qui charge elle-meme ses donnees porte `RelitAuTirage`,
//   ou sa raison est ici.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/lectures_vivantes.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../support/harnais.dart';

/// Les lectures que le geste ne relit pas, et pourquoi.
const Map<String, String> _fixes = <String, String>{
  'souratesCoranProvider': 'le texte du Coran ne change pas',
  'disponibiliteLayoutProvider': 'le texte du Coran ne change pas',
  'pageCorpusProvider': 'le texte du Coran ne change pas',
  'layoutPageProvider': 'le texte du Coran ne change pas',
  'pageMushafProvider': 'le texte du Coran ne change pas',
  'pageCoranProvider': 'le texte du Coran ne change pas',
  'pageDuVersetProvider': 'le texte du Coran ne change pas',
  'policeMushafDisponibleProvider': 'les polices du Coran',
  'versionAppliProvider': 'la version installee',
  'avatarUrlProvider': 'adresse signee : la photo clignoterait',
  'adressePieceProvider': 'adresse signee : la piece clignoterait',
  'traductionContratProvider': 'une version de contrat ne change pas',
};

/// Les flux que le geste ne relit pas, et pourquoi.
const Map<String, String> _fluxLaisses = <String, String>{
  'horsLigneProvider': 'l etat du reseau de l appareil',
  'ticEntretiensProvider': 'une minuterie, sans lecture',
  'presenceSeanceProvider': 'se relit seule toutes les 20 secondes',
  'retardEnDirectProvider': 'se relit seul pendant la seance',
  'horlogeClasseVivanteProvider': 'suit la generation de la veille',
  'etatSessionProvider': 'la salle',
  'etatVisiteObservationProvider': 'la visite de controle en cours',
  'coursDeLaSalleProvider': 'se relit seul pendant le cours, dans la salle',
  'annoncesObservationProvider': 'la visite de controle en cours',
  'monTuteurObserveProvider': 'la visite de controle en cours',
  'etatLienSalleProvider': 'la salle',
  'contenuPresenteProvider': 'la salle',
  'phraseClasseProvider': 'la salle ; se relit seule',
  'nouveautesProvider': 'les marques « Nouveau » deja vues',
  'vusProvider': 'les marques deja vues',
  'interactionsGuideProvider': 'la lecture du guide sur cet appareil',
  'fileDossiersProvider': 'une file par pages, avec sa propre relecture',
  'reglageDeClasseProvider': 'la taille des mots choisie, sur cet appareil',
};

/// Les pages a anneau qui chargent elles-memes sans se relire au geste.
const Map<String, String> _pagesLaissees = <String, String>{
  'admin_pedagogie_bibliotheque/attribution/attribution_page.dart':
      'des classes sont en train d etre choisies',
  'admin_pedagogie_bibliotheque/fiche/fiche_page.dart':
      'une fiche en cours de saisie',
  'admin_pedagogie_bibliotheque/import/import_page.dart': 'un depot en cours',
  'admin_pedagogie_bibliotheque/publication/publication_page.dart':
      'des reglages en cours de saisie',
  'appareils/appairage_page.dart': 'un code en cours d affichage',
  'dossier/attente_page.dart': 'ses lectures passent par des fournisseurs',
  'eleve_connexion/eleve_connexion_page.dart':
      'les profils gardes sur l appareil',
  'eleve_connexion/scanner_page.dart': 'la camera',
  'fiche_partage/fiche_partage_page.dart': 'un document prepare une fois',
  'partage_offre/partage_offre_page.dart': 'une image preparee une fois',
  'parcours_offres/choisir_classe_page.dart':
      'sa vitrine passe par un fournisseur',
  'salle/salle_page.dart': 'la salle : on n y tire pas la page',
};

Iterable<File> _sources(String dossier) =>
    Directory(dossier)
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (File f) =>
              f.path.endsWith('.dart') &&
              !f.path.endsWith('.g.dart') &&
              !f.path.contains('/demo/') &&
              !f.path.contains('/_dev/'),
        );

/// Chaque fournisseur declare au premier niveau : son nom, sa sorte, son texte.
final RegExp _declaration = RegExp(
  r'^(?:final\s[^;=]*?)?(\w+Provider)\s*=\s*'
  r'(Future|Stream|AsyncNotifier|StreamNotifier)Provider\b',
  multiLine: true,
);

({Set<String> fixes, Set<String> flux}) _declares() {
  final Set<String> fixes = <String>{};
  final Set<String> flux = <String>{};
  for (final File f in _sources('lib')) {
    final String s = f.readAsStringSync();
    final List<RegExpMatch> tous = _declaration.allMatches(s).toList();
    for (final RegExpMatch m in tous) {
      if (m.group(2) != 'Future') flux.add(m.group(1)!);
    }
    // La marque appartient a la declaration qui la precede.
    for (final Match marque in 'name: lectureFixe'.allMatches(s)) {
      fixes.add(
        tous.lastWhere((RegExpMatch m) => m.start < marque.start).group(1)!,
      );
    }
  }
  return (fixes: fixes, flux: flux);
}

/// Le corps des `initState` de [source].
String _initialisations(String source) => <String>[
  for (final RegExpMatch m in RegExp(
    r'void initState\(\) \{([\s\S]*?)\n  \}',
  ).allMatches(source))
    m.group(1)!,
].join('\n');

void main() {
  test('la racine compte les lectures vivantes', () {
    expect(
      File('lib/racine_reelle.dart').readAsStringSync(),
      contains('observers: <ProviderObserver>[lecturesVivantes]'),
    );
  });

  test('une lecture ecartee du geste dit pourquoi', () {
    expect(_declares().fixes, _fixes.keys.toSet());
  });

  test('un flux est relu par le geste, ou dit pourquoi', () {
    final String listes = File('lib/core/fraicheur/veille_fraicheur.dart')
        .readAsStringSync();
    final Set<String> flux = _declares().flux;
    expect(flux, isNotEmpty);
    final List<String> oublies = <String>[
      for (final String nom in flux)
        if (!listes.contains('ref.invalidate($nom)') &&
            !_fluxLaisses.containsKey(nom))
          nom,
    ];
    expect(oublies, isEmpty, reason: 'a ajouter a fluxRelusAuTirage');
    expect(_fluxLaisses.keys.toSet().difference(flux), isEmpty);
  });

  test('une page a anneau qui charge elle-meme se relit au geste', () {
    final RegExp chargement = RegExp(
      r'\b_(?:charger|lire|relire|recharger|chercher|preparer|initialiser|demarrer)\w*\(',
    );
    // Lisent l'adresse de la page ou l'heure de l'appareil, pas le serveur.
    final RegExp sansServeur = RegExp(r'\b_lire(?:Adresse|Horloge)\(');
    final RegExp page = RegExp(r'\bPageShell\(');
    final RegExp sansAnneau = RegExp(r'defilante: false');
    final List<String> oubliees = <String>[];
    final Set<String> vues = <String>{};
    for (final File f in _sources('lib/features')) {
      final String s = f.readAsStringSync();
      final int pages = page.allMatches(s).length;
      if (pages == 0 || sansAnneau.allMatches(s).length >= pages) continue;
      final String initial = _initialisations(s).replaceAll(sansServeur, '');
      if (!chargement.hasMatch(initial)) continue;
      final String chemin = f.path.split('lib/features/').last;
      vues.add(chemin);
      if (s.contains('RelitAuTirage {') || _pagesLaissees.containsKey(chemin)) {
        continue;
      }
      oubliees.add(chemin);
    }
    expect(oubliees, isEmpty, reason: 'poser RelitAuTirage, ou dire pourquoi');
    expect(_pagesLaissees.keys.toSet().difference(vues), isEmpty);
  });

  group('le geste', () {
    int lectures = 0;
    int familles = 0;
    int immuables = 0;
    int autonomes = 0;
    final FutureProvider<int> lecture = FutureProvider<int>(
      (Ref _) async => ++lectures,
    );
    final famille = FutureProvider.autoDispose.family<int, String>(
      (Ref _, String _) async => ++familles,
    );
    final FutureProvider<int> immuable = FutureProvider<int>(
      (Ref _) async => ++immuables,
      name: lectureFixe,
    );

    setUp(() => lectures = familles = immuables = autonomes = 0);

    Future<void> monter(WidgetTester tester, {bool connecte = true}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          observers: <ProviderObserver>[lecturesVivantes],
          overrides: <Override>[
            sourceSessionProvider.overrideWithValue(
              FausseSourceSession(
                SessionState(resolue: true, profileId: connecte ? 'p1' : null),
              ),
            ),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              home: RelectureGenerale(
                child: Consumer(
                  builder: (BuildContext _, WidgetRef ref, Widget? _) {
                    ref
                      ..watch(sessionProvider)
                      ..watch(immuable);
                    return PageShell(
                      titre: 'Page',
                      child: Column(
                        children: <Widget>[
                          Text('lecture ${ref.watch(lecture).value}'),
                          Text('famille ${ref.watch(famille('a')).value}'),
                          _Autonome(() => autonomes++),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tirer(WidgetTester tester) async {
      await tester.fling(
        find.textContaining('lecture '),
        const Offset(0, 400),
        1000,
      );
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('relit tout ce que la page montre, sauf une lecture fixe', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      expect((lectures, familles, immuables, autonomes), (1, 1, 1, 0));
      await tirer(tester);
      expect(find.text('lecture 2'), findsOneWidget);
      expect(find.text('famille 2'), findsOneWidget);
      expect((lectures, familles, immuables, autonomes), (2, 2, 1, 1));
    });

    testWidgets('sans personne connectee, rien ne part', (
      WidgetTester tester,
    ) async {
      await monter(tester, connecte: false);
      await tirer(tester);
      expect((lectures, familles, autonomes), (1, 1, 0));
    });
  });
}

class _Autonome extends StatefulWidget {
  const _Autonome(this.relire);

  final VoidCallback relire;

  @override
  State<_Autonome> createState() => _AutonomeEtat();
}

class _AutonomeEtat extends State<_Autonome> with RelitAuTirage {
  @override
  void relireAuTirage() => widget.relire();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
