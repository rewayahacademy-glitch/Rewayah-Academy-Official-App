// Placer un eleve, des trois cotes : la direction propose, l'enseignant
// repond, la famille lit. Les captures vont dans CAPTURE_DIR.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/gestion_eleves/corrections_dossier.dart'
    show portRelanceFamilleProvider;
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show languesCoursProvider;
import 'package:rewayah_academy/core/placer/modele_placer.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/corrections_eleve_dossier.dart'
    show RelancerFamille;
import 'package:rewayah_academy/features/placer/autre_heure_demandee.dart';
import 'package:rewayah_academy/features/placer/composants_placer.dart';
import 'package:rewayah_academy/features/placer/eleves_a_placer_page.dart';
import 'package:rewayah_academy/features/placer/eleves_proposes.dart';
import 'package:rewayah_academy/features/placer/enseignant_attendu.dart';
import 'package:rewayah_academy/features/placer/enseignant_trouve.dart';
import 'package:rewayah_academy/features/placer/placer_eleve_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/attente_donnees.dart' show suiviDeTest;
import '../../support/faux_relance_famille.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import 'faux_placer.dart';

class _FauxPlacement extends Fake implements PortPlacement {
  final List<String> gestes = <String>[];

  @override
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) async {
    gestes.add('$eleve $classe');
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

class _FauxDemandes implements PortDemandesCreneaux {
  final List<String> gestes = <String>[];

  @override
  Future<ReponseGeste> contreProposer(
    String demande, {
    required List<int> jours,
    required int heure,
    required String? fuseau,
    required String motif,
    required String cle,
    int minute = 0,
  }) async {
    gestes.add('proposer $demande ${jours.join(',')} $heure:$minute $fuseau');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> fermer(
    String demande, {
    required String motif,
    required String cle,
  }) async {
    gestes.add('fermer $demande $motif');
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

/// Un texte, ses espaces insecables lus comme des espaces.
Finder _dit(String texte) => find.byWidgetPredicate(
  (Widget w) =>
      w is Text &&
      (w.data ?? '').replaceAll(RegExp('[\u00a0\u202f]'), ' ') == texte,
  description: 'le texte « $texte »',
);

Finder _cle(String c) => find.byKey(ValueKey<String>(c));

Future<void> _monter(
  WidgetTester tester,
  FauxPlacer port,
  Widget ecran, {
  Size taille = const Size(390, 844),
  bool arabe = false,
  double echelle = 1,
  bool sombre = false,
  PortPlacement? placement,
  List<Override> plus = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/x',
      avis: true,
      direction: arabe ? TextDirection.rtl : TextDirection.ltr,
      echelle: echelle,
      themeMode: sombre ? ThemeMode.dark : ThemeMode.light,
      surcharges: <Override>[
        ...surchargesPlacer(port),
        if (placement != null)
          portPlacementProvider.overrideWithValue(placement),
        ...plus,
      ],
      routes: <RouteBase>[
        GoRoute(path: '/x', builder: (_, _) => ecran),
        GoRoute(
          path: '/admin/eleves/:id/placer',
          builder: (_, GoRouterState s) =>
              Text('page ${s.pathParameters['id']}'),
        ),
        GoRoute(
          path: '/enseignant/groupe/:id',
          builder: (_, GoRouterState s) =>
              Text('classe ${s.pathParameters['id']}'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Widget _autreHeure() => const Scaffold(
  body: SingleChildScrollView(
    padding: EdgeInsets.all(AppSpacing.lg),
    child: AutresHeuresDemandees(),
  ),
);

Map<String, Object?> _recu({int trou = 15, bool classe = false}) =>
    <String, Object?>{
      'id': 'p1',
      'eleve': yacine(complet: false),
      'eleves': classe ? classeQuiAttend()['eleves'] : null,
      'format': 'groupe',
      'fuseau_eleve': 'Europe/Paris',
      'langue': 'francais',
      'seconde': true,
      'chez_lui': heures(<int>[3, 5, 7], 19, 45),
      'fuseau': 'Asia/Riyadh',
      'chez_vous': heures(<int>[3, 5, 7], 21, 45),
      'jours': trou == 15
          ? journees()
          : <Object?>[
              <String, Object?>{
                'jour': 3,
                'cours': <Object?>[
                  cours(1200, 1305 - trou, 'Adam'),
                  cours(1305, 1335, 'Yacine', nouveau: true),
                ],
              },
            ],
    };

/// Une eleve dont personne ne parle la langue, sa deuxieme pas connue.
Map<String, Object?> _sansLangue({bool fille = true}) => <String, Object?>{
  'total': 1,
  'eleves': <Object?>[
    <String, Object?>{
      'eleve': <String, Object?>{
        ...yacine(),
        'id': 'x',
        'prenom': 'Aïcha',
        'genre': fille ? 'female' : 'male',
      },
      'voeu': <String, Object?>{
        ...voeu(<int>[1, 3, 5], 18, 0),
        'langues': <String>['poular'],
        'a_demander': <String>['x'],
      },
      'sans_langue': true,
    },
  ],
};

Map<String, Object?> _trouve() => <String, Object?>{
  'classe': 'g1',
  'format': 'groupe',
  'eleve': 'Yacine',
  'enseignant': <String, Object?>{
    'id': 'salma',
    'prenom': 'Salma',
    'genre': 'female',
    'fuseau': 'Asia/Riyadh',
  },
  'langue': 'francais',
  'seconde': true,
  'fuseau': 'Europe/Paris',
  'premier': '2027-01-06T19:45',
  'deja_commence': false,
  'chez_vous': heures(<int>[3, 5, 7], 19, 45),
  'chez_enseignant': heures(<int>[3, 5, 7], 21, 45),
};

Widget _accueil() => const PageShell(
  titre: 'Aujourd’hui',
  child: Align(
    alignment: AlignmentDirectional.topStart,
    child: SizedBox(width: 640, child: ElevesProposes()),
  ),
);

Widget _famille() => PageShell(
  child: Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: EnseignantTrouve(
        eleveId: 'yacine',
        attente: const Text('en attente'),
        adresseClasse: (String c) => '/enseignant/groupe/$c',
      ),
    ),
  ),
);

Widget _attend() => PageShell(
  child: Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: EnseignantAttendu(
        suivi: suiviDeTest(prenom: 'Yacine'),
        creneau: suiviDeTest().creneau!,
      ),
    ),
  ),
);

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  testWidgets('la direction : qui attend, qui convient, un seul geste', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(liste: listeAPlacer());
    await _monter(
      tester,
      port,
      const ElevesAPlacerPage(),
      taille: const Size(390, 3000),
    );
    expect(_dit('Yacine Exemple, 8 ans'), findsOneWidget);
    expect(_dit('Salim Exemple est libre'), findsOneWidget);
    expect(_dit('Il finit un cours à 21 h 30.'), findsOneWidget);
    expect(_dit('Heure de La Mecque'), findsWidgets);
    expect(_dit('Chez lui, Paris'), findsWidgets);
    expect(_dit('Personne n\'est libre à 19 h.'), findsOneWidget);
    expect(_dit('Il n\'a pas encore répondu.'), findsOneWidget);
    expect(_dit('Sa famille n\'a pas encore dit ses heures.'), findsOne);
    await tester.tap(_cle('placer-proposer-yacine'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['proposer yacine salim demande']);
    expect(find.textContaining('C\'est proposé. Salim'), findsOneWidget);
    await tester.tap(_cle('placer-ouvrir-ines'));
    await tester.pumpAndSettle();
    expect(_dit('page ines'), findsOneWidget);
  });

  testWidgets('la liste vient seule, puis les enseignants par petits lots ; '
      'une recherche en panne ne dit pas « personne »', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(liste: listeAPlacer());
    await _monter(
      tester,
      port,
      const ElevesAPlacerPage(),
      taille: const Size(390, 3000),
    );
    expect(port.lots, <int>[0, 4]);
    final FauxPlacer panne = FauxPlacer(liste: listeAPlacer())
      ..rechercheEnPanne = true;
    await _monter(
      tester,
      panne,
      ElevesAPlacerPage(key: UniqueKey()),
      taille: const Size(390, 3000),
    );
    expect(_dit('Personne n\'est libre à 19 h.'), findsNothing);
    expect(_dit('Voir les enseignants'), findsNWidgets(3));
  });

  testWidgets('une classe qui attend : ses eleves, puis le meme geste', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(liste: listeAPlacer());
    await _monter(
      tester,
      port,
      const ElevesAPlacerPage(),
      taille: const Size(390, 3400),
    );
    expect(_dit('La classe Al-Fajr attend son enseignant'), findsOneWidget);
    expect(_dit('Adam, Ilyes'), findsOneWidget);
    await tester.tap(_cle('placer-proposer-adam'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['proposer adam idris demande']);

    final FauxPlacer page = FauxPlacer(
      choix: choixEnseignant(classe: classeQuiAttend()),
    );
    await _monter(
      tester,
      page,
      PlacerElevePage(eleveId: 'adam', key: UniqueKey()),
      taille: const Size(390, 4000),
    );
    expect(_dit('Un enseignant pour Al-Fajr'), findsOneWidget);
    // Elle existe deja : ni autre classe, ni « sans enseignant », ni heures.
    expect(find.text(t.placer.sansEnseignant.titre), findsNothing);
    expect(_cle('placer-mettre-g1'), findsNothing);
    expect(_cle('placer-heures'), findsNothing);
    expect(_cle('placer-autre-salim'), findsNothing);
    await tester.tap(_cle('placer-tout-de-suite-idris'));
    await tester.pumpAndSettle();
    expect(page.gestes, contains('placer yacine idris demande'));
    // Defaire sortirait l'eleve de sa classe : rien a annuler ici.
    expect(find.text(t.commun.annuler), findsNothing);
  });

  testWidgets('pas encore d\'enseignant : la classe se cree, l\'eleve '
      'dedans ; puis annule', (WidgetTester tester) async {
    final FauxPlacer port = FauxPlacer(choix: choixEnseignant())
      ..donnees = const <String, Object?>{
        'classe': <String, Object?>{'id': 'g9'},
      };
    await _monter(
      tester,
      port,
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
    );
    expect(_dit('Pas encore d\'enseignant'), findsOneWidget);
    await tester.tap(_cle('placer-sans-enseignant'));
    await tester.pumpAndSettle();
    expect(port.gestes, contains('sans enseignant yacine demande'));
    expect(find.textContaining('ses heures sont gardées'), findsWidgets);
    await tester.tap(find.text(t.commun.annuler));
    await tester.pumpAndSettle();
    expect(port.gestes, contains('annuler yacine g9'));
  });

  testWidgets('le maximum de classes se dit avant le geste, avec le reglage a '
      'changer', (WidgetTester tester) async {
    await _monter(
      tester,
      FauxPlacer(choix: choixEnseignant()),
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
    );
    expect(
      find.descendant(
        of: _cle('placer-candidat-hamza'),
        matching: find.textContaining(t.admin.regles.classesParEnseignant),
      ),
      findsOneWidget,
    );
  });

  testWidgets('photo manquante : rien ne se place, sa famille se relance', (
    WidgetTester tester,
  ) async {
    final FauxRelanceFamille relance = FauxRelanceFamille();
    await _monter(
      tester,
      FauxPlacer(choix: choixEnseignant(empechement: 'photo_manquante')),
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
      plus: <Override>[portRelanceFamilleProvider.overrideWithValue(relance)],
    );
    expect(_cle('placer-proposer-idris'), findsNothing);
    expect(_cle('placer-sans-enseignant'), findsNothing);
    await tester.tap(find.byKey(RelancerFamille.cle));
    await tester.pumpAndSettle();
    expect(relance.relances, <String>['yacine']);
  });

  testWidgets('fermer la demande : la raison part a la famille', (
    WidgetTester tester,
  ) async {
    final _FauxDemandes demandes = _FauxDemandes();
    await _monter(
      tester,
      FauxPlacer(choix: choixEnseignant()),
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
      plus: <Override>[
        portDemandesCreneauxProvider.overrideWithValue(demandes),
      ],
    );
    await tester.tap(_cle('placer-autre-salim'));
    await tester.pumpAndSettle();
    expect(demandes.gestes, <String>['proposer d1 3,5,7 19:0 Europe/Paris']);
    await tester.tap(_cle('placer-fermer-demande'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-fermer-envoyer'));
    await tester.pumpAndSettle();
    expect(demandes.gestes, hasLength(1));
    await tester.tap(find.text(t.cy.fermer.motifs.last));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-fermer-envoyer'));
    await tester.pumpAndSettle();
    expect(demandes.gestes.last, 'fermer d1 ${t.cy.fermer.motifs.last}');
  });

  testWidgets('un geste sans reponse se rejoue avec la meme cle ; un refus '
      'dit pourquoi', (WidgetTester tester) async {
    final FauxPlacer port = FauxPlacer(liste: listeAPlacer());
    await _monter(
      tester,
      port,
      const ElevesAPlacerPage(),
      taille: const Size(390, 3000),
    );
    port.echec = Exception('coupure');
    await tester.tap(_cle('placer-proposer-yacine'));
    await tester.pumpAndSettle();
    expect(find.textContaining(t.cy.nonConfirme), findsOneWidget);
    port.echec = const GesteRefuse('enseignant_occupe');
    await tester.tap(_cle('placer-proposer-yacine'));
    await tester.pumpAndSettle();
    expect(port.cles[0], port.cles[1]);
    expect(find.textContaining('a déjà un cours à cet horaire'), findsOne);
    await tester.tap(_cle('placer-proposer-yacine'));
    await tester.pumpAndSettle();
    expect(port.cles[2], isNot(port.cles[1]));
  });

  testWidgets('la liste vide et l\'echec de lecture', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer()..echec = Exception('x');
    await _monter(tester, port, const ElevesAPlacerPage());
    expect(find.text(t.placer.erreur), findsOneWidget);
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(find.text(t.placer.vide), findsOneWidget);
  });

  testWidgets('un eleve : ce qui va, ce qui ne va pas, l\'autre heure', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(choix: choixEnseignant());
    await _monter(
      tester,
      port,
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
    );
    expect(_dit('Il attendrait 1 h 30 entre deux cours.'), findsOne);
    expect(
      _dit('À 19 h, heure de Paris, il enchaînerait ses cours.'),
      findsOneWidget,
    );
    // L'heure demandee a la famille se dit a l'heure de la famille.
    expect(_dit('Demander 19 h à la famille'), findsOneWidget);
    expect(find.textContaining('Je voyage'), findsOneWidget);
    expect(_dit('Hamza Exemple a déjà 3 classes, le maximum'), findsOneWidget);
    expect(_cle('placer-proposer-hamza'), findsNothing);
    // Sans demande a corriger : la page se relit a cette heure, le geste suit.
    (port.choix['voeu']! as Map<String, Object?>)['demande'] = null;
    port.echec = const GesteRefuse('deja_propose');
    await tester.tap(_cle('placer-proposer-omar'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-autre-salim'));
    await tester.pumpAndSettle();
    expect(port.gestes.last, 'lire yacine 3:19:0,5:19:0,7:19:0');
    await tester.tap(_cle('placer-proposer-idris'));
    await tester.pumpAndSettle();
    expect(port.gestes, contains('proposer yacine idris 3:19:0,5:19:0,7:19:0'));
  });

  testWidgets('accord deja donne : place, puis annule', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(choix: choixEnseignant())
      ..donnees = const <String, Object?>{
        'classe': <String, Object?>{'id': 'g9'},
      };
    await _monter(
      tester,
      port,
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
    );
    await tester.tap(_cle('placer-tout-de-suite-idris'));
    await tester.pumpAndSettle();
    expect(port.gestes, contains('placer yacine idris demande'));
    expect(find.textContaining('dans la classe d\'Idris'), findsOneWidget);
    await tester.tap(find.text(t.commun.annuler));
    await tester.pumpAndSettle();
    expect(port.gestes, contains('annuler yacine g9'));
    expect(find.textContaining('attend de nouveau'), findsOneWidget);
  });

  testWidgets('une classe qui lui convient passe avant un nouvel enseignant : '
      'on nomme l\'eleve, pas la classe ; ce qui va moins bien se dit', (
    WidgetTester tester,
  ) async {
    final _FauxPlacement placement = _FauxPlacement();
    await _monter(
      tester,
      FauxPlacer(choix: choixEnseignant()),
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 4000),
      placement: placement,
    );
    expect(_dit('Avec Adam'), findsOneWidget);
    expect(find.text('Zubayr'), findsNothing);
    expect(_dit('4 places libres'), findsOneWidget);
    expect(_dit('Sa famille a choisi cette classe.'), findsOneWidget);
    expect(_dit('Niveau éloigné'), findsOneWidget);
    expect(
      tester.getTopLeft(_cle('placer-mettre-g1')).dy,
      lessThan(tester.getTopLeft(_cle('placer-proposer-idris')).dy),
    );
    await tester.tap(_cle('placer-mettre-g1'));
    await tester.pumpAndSettle();
    expect(placement.gestes, <String>['yacine g1']);
    expect(_dit('Yacine est avec Adam.'), findsOneWidget);
  });

  testWidgets('la liste propose d\'abord la classe qui convient', (
    WidgetTester tester,
  ) async {
    final _FauxPlacement placement = _FauxPlacement();
    final Map<String, Object?> liste = listeAPlacer();
    final List<Object?> eleves = liste['eleves']! as List<Object?>;
    (eleves.first! as Map<String, Object?>)['classe_proposee'] =
        (choixEnseignant()['classes']! as List<Object?>).first;
    await _monter(
      tester,
      FauxPlacer(liste: liste),
      const ElevesAPlacerPage(),
      taille: const Size(390, 3400),
      placement: placement,
    );
    expect(_cle('placer-proposer-yacine'), findsNothing);
    await tester.tap(_cle('placer-mettre-g1'));
    await tester.pumpAndSettle();
    expect(placement.gestes, <String>['yacine g1']);
  });

  testWidgets('une proposition en attente : retirer, ou placer', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(
      choix: choixEnseignant(
        proposition: <String, Object?>{
          'id': 'p1',
          'enseignant': enseignant('Salim'),
          'voeu': voeu(<int>[3, 5, 7], 19, 45),
          'perimee': false,
        },
      ),
    );
    await _monter(
      tester,
      port,
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 2000),
    );
    await tester.tap(_cle('placer-deja-oui'));
    await tester.pumpAndSettle();
    expect(
      port.gestes,
      contains('placer yacine salim 3:19:45,5:19:45,7:19:45'),
    );
    await tester.tap(_cle('placer-retirer'));
    await tester.pumpAndSettle();
    expect(port.gestes, contains('retirer p1'));
  });

  testWidgets('dire les heures : des jours, une heure, une duree', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(
      choix: <String, Object?>{
        ...choixEnseignant(),
        'code': 'creneau_manquant',
        'enseignants': const <Object?>[],
        'voeu': <String, Object?>{
          ...voeu(<int>[1], 18, 0, code: 'creneau_manquant'),
          'demande': null,
          'creneaux': null,
          'academie': null,
        },
      },
    );
    await _monter(
      tester,
      port,
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 1600),
    );
    await tester.tap(_cle('placer-heures'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-heures-valider'));
    await tester.pumpAndSettle();
    expect(find.text(t.placer.heure.incomplet), findsOneWidget);
    await tester.tap(_cle('placer-heures-jour-3'));
    await tester.tap(_cle('placer-heures-jour-1'));
    await tester.enterText(
      find.descendant(
        of: _cle('placer-heures-heure'),
        matching: find.byType(EditableText),
      ),
      '18:30',
    );
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-heures-valider'));
    await tester.pumpAndSettle();
    expect(port.gestes.last, 'lire yacine 1:18:30,3:18:30');
  });

  testWidgets('l\'enseignant lit, voit sa journee, accepte', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(recus: <Object?>[_recu()])
      ..donnees = const <String, Object?>{
        'classe': 'g1',
        'premier': '2027-01-06T21:45',
      };
    await _monter(tester, port, _accueil(), taille: const Size(390, 1400));
    expect(_dit('Un nouvel élève pour vous'), findsOneWidget);
    expect(_dit('Mercredi, vendredi et dimanche'), findsOneWidget);
    expect(_dit('Chaque cours dure 30 min.'), findsOneWidget);
    expect(_dit('C\'est juste après votre cours avec Ilyes.'), findsOneWidget);
    expect(find.textContaining('Exemple'), findsNothing);
    await tester.tap(_cle('placer-ma-journee-p1'));
    await tester.pumpAndSettle();
    expect(_dit('Vous finissez à 22 h 15.'), findsOneWidget);
    await tester.tap(_cle('placer-accepter-p1').last);
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['repondre p1 oui']);
    expect(_dit('Premier cours'), findsOneWidget);
    await tester.tap(_cle('placer-voir-classe'));
    await tester.pumpAndSettle();
    expect(_dit('classe g1'), findsOneWidget);
  });

  testWidgets('l\'enseignant dit pourquoi non', (WidgetTester tester) async {
    final FauxPlacer port = FauxPlacer(recus: <Object?>[_recu(trou: 60)]);
    await _monter(tester, port, _accueil(), taille: const Size(390, 1400));
    expect(_dit('Vous attendriez 1 h entre deux cours.'), findsOneWidget);
    await tester.tap(_cle('placer-refuser-p1'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-raison-autre'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-refus-envoyer'));
    await tester.pumpAndSettle();
    expect(port.gestes, isEmpty);
    await tester.tap(_cle('placer-raison-heure'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('placer-refus-envoyer'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['repondre p1 non heure']);
    expect(_cle('placer-propose-p1'), findsNothing);
    expect(find.textContaining('La direction la lit'), findsOneWidget);
  });

  testWidgets('l\'enseignant recoit une classe entiere', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(recus: <Object?>[_recu(classe: true)]);
    await _monter(tester, port, _accueil(), taille: const Size(390, 1400));
    expect(_dit('Une classe qui attend son enseignant'), findsOneWidget);
    expect(_dit('Adam, Ilyes'), findsOneWidget);
    await tester.tap(_cle('placer-accepter-p1'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['repondre p1 oui']);
  });

  testWidgets('ceux qui pourraient etre ensemble : les heures de chacun, un '
      'geste, et les familles d\'abord', (WidgetTester tester) async {
    final FauxPlacer port = FauxPlacer(ensemble: reunionsPossibles());
    await _monter(tester, port, const ElevesAPlacerPage());
    expect(
      _dit('Moussa, Issa et Younous pourraient être ensemble'),
      findsOneWidget,
    );
    expect(
      _dit('Tous ensemble : vendredi, 20 h. Heure de La Mecque.'),
      findsOneWidget,
    );
    expect(
      _dit(
        "Issa : actuellement samedi, 20 h. Sa famille dira d'abord si cela lui "
        'convient.',
      ),
      findsOneWidget,
    );
    expect(
      _dit('Cours en français, la deuxième langue de certains élèves.'),
      findsOneWidget,
    );
    expect(find.text(t.placer.reunir.action), findsNothing);
    await tester.tap(_cle('placer-reunir-action-r1'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['reunir r1 r2,r3 ']);
    expect(find.text(t.placer.fait.familles), findsOneWidget);
  });

  testWidgets('memes heures : « Les reunir », tout de suite', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(
      ensemble: reunionsPossibles(memes: true),
    );
    await _monter(tester, port, const ElevesAPlacerPage());
    expect(find.text(t.placer.reunir.action), findsOneWidget);
    expect(_dit('Issa : la même heure.'), findsOneWidget);
    await tester.tap(_cle('placer-reunir-action-r1'));
    await tester.pumpAndSettle();
    expect(find.text(t.placer.fait.reunis), findsOneWidget);
  });

  testWidgets('une demande posee aux familles se lit et se retire ; un non se '
      'lit aussi', (WidgetTester tester) async {
    final FauxPlacer port = FauxPlacer(ensemble: reunionsPossibles());
    await _monter(tester, port, const ElevesAPlacerPage());
    expect(
      _dit('Nous attendons la réponse de la famille : Harouna.'),
      findsOneWidget,
    );
    expect(
      _dit("Nouh : la famille garde ses heures. Rien n'a changé."),
      findsOneWidget,
    );
    await tester.ensureVisible(_cle('placer-reunion-retirer-d1'));
    await tester.tap(_cle('placer-reunion-retirer-d1'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['retirer reunion d1']);
  });

  testWidgets('la lecture de ceux a reunir echoue : la liste reste', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(liste: listeAPlacer())
      ..reunionsEnPanne = true;
    await _monter(tester, port, const ElevesAPlacerPage());
    expect(find.text(t.placer.reunir.erreur), findsOneWidget);
    expect(_cle('placer-proposer-yacine'), findsOneWidget);
  });

  testWidgets('place automatiquement : c\'est ecrit, avec sa date et son '
      'dossier', (WidgetTester tester) async {
    await _monter(
      tester,
      FauxPlacer(auto: places()),
      const ElevesAPlacerPage(),
    );
    expect(_dit('Placée automatiquement le samedi 2 janvier'), findsOneWidget);
    expect(_dit('Maryam apprend avec Salma'), findsOneWidget);
    expect(_cle('placer-auto-dossier-maryam'), findsOneWidget);
  });

  testWidgets('eteint et rien fait : aucun mot du placement automatique', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxPlacer(), const ElevesAPlacerPage());
    expect(find.text(t.placer.auto.titre), findsNothing);
    expect(find.text(t.placer.reunir.titre), findsNothing);
  });

  testWidgets('la famille lit les deux heures et repond', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(autresHeures: <Object?>[autreHeure()]);
    await _monter(tester, port, _autreHeure());
    expect(find.text('Une autre heure pour Issa ?'), findsOneWidget);
    expect(_dit('Samedi'), findsOneWidget);
    expect(_dit('Vendredi'), findsOneWidget);
    expect(_dit('Si vous dites non, rien ne change.'), findsOneWidget);
    port.autresHeures = const <Object?>[];
    await tester.tap(_cle('autre-heure-oui-issa'));
    await tester.pumpAndSettle();
    expect(port.gestes, <String>['autre heure d1 issa true']);
    expect(find.text(t.placer.reunion.attendent), findsOneWidget);
    expect(_cle('autre-heure-d1-issa'), findsNothing);
  });

  testWidgets('la famille garde son heure ; un refus du serveur se lit', (
    WidgetTester tester,
  ) async {
    final FauxPlacer port = FauxPlacer(autresHeures: <Object?>[autreHeure()])
      ..echec = const GesteRefuse('reunion_perimee');
    await _monter(tester, port, _autreHeure());
    await tester.tap(_cle('autre-heure-oui-issa'));
    await tester.pumpAndSettle();
    expect(
      _dit("Ce n'est plus possible à cette heure. Rien ne change pour vous."),
      findsOneWidget,
    );
    await tester.tap(_cle('autre-heure-non-issa'));
    await tester.pumpAndSettle();
    expect(port.gestes.last, 'autre heure d1 issa false');
    expect(find.text(t.placer.reunion.refusee), findsOneWidget);
  });

  testWidgets('deja repondu : on attend les autres, plus de bouton', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      FauxPlacer(autresHeures: <Object?>[autreHeure(moi: true, repondu: true)]),
      _autreHeure(),
    );
    expect(find.text('Une autre heure pour vous ?'), findsOneWidget);
    expect(find.text(t.placer.reunion.attendent), findsOneWidget);
    expect(_cle('autre-heure-oui-issa'), findsNothing);
  });

  testWidgets('la langue du cours se dit, et sa deuxieme langue en clair', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      FauxPlacer(choix: choixEnseignant()),
      const PlacerElevePage(eleveId: 'yacine'),
      taille: const Size(390, 3600),
    );
    expect(_dit('Cours en peul.'), findsWidgets);
    expect(_dit('Cours en français, sa deuxième langue.'), findsOneWidget);
  });

  for (final bool fille in <bool>[true, false]) {
    testWidgets('personne ne parle sa langue (${fille ? 'fille' : 'garcon'}) : '
        'l\'ecran le dit et porte le geste', (WidgetTester tester) async {
      final FauxPlacer port = FauxPlacer(liste: _sansLangue(fille: fille));
      await _monter(
        tester,
        port,
        const ElevesAPlacerPage(),
        plus: <Override>[
          languesCoursProvider.overrideWith(
            (_) async => const <LangueCours>[
              LangueCours(code: 'poular', nom: 'Poular'),
              LangueCours(code: 'francais', nom: 'Français'),
            ],
          ),
        ],
      );
      expect(
        _dit(
          fille
              ? "Aucune enseignante ne parle peul. Sa deuxième langue n'est pas "
                    'connue.'
              : "Aucun enseignant ne parle peul. Sa deuxième langue n'est pas "
                    'connue.',
        ),
        findsOneWidget,
      );
      await tester.tap(_cle('placer-langue-x'));
      await tester.pumpAndSettle();
      await tester.tap(_cle('placer-langue-noter'));
      await tester.pumpAndSettle();
      expect(find.text(t.placer.langue.choisir), findsOneWidget);
      await tester.tap(_cle('placer-langue-choix-francais'));
      await tester.pumpAndSettle();
      await tester.tap(_cle('placer-langue-noter'));
      await tester.pumpAndSettle();
      expect(port.gestes, <String>['langue x francais']);
      expect(find.text(t.placer.fait.langue), findsOneWidget);
    });
  }

  testWidgets('l\'enseignant accepte en sachant la langue', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxPlacer(recus: <Object?>[_recu()]), _accueil());
    expect(_dit('Cours en français, sa deuxième langue.'), findsOneWidget);
  });

  testWidgets('sans proposition, l\'accueil ne montre rien', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxPlacer(), _accueil());
    expect(_cle('placer-proposes'), findsNothing);
  });

  testWidgets('la famille lit son enseignant et les deux heures', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxPlacer(trouve: _trouve()), _famille());
    expect(_dit('Salma est l\'enseignante de Yacine'), findsOneWidget);
    expect(_dit('19 h 45'), findsNWidgets(3));
    expect(_dit('21 h 45 chez Salma'), findsNWidgets(3));
    expect(_dit('Cours en français, sa deuxième langue.'), findsOneWidget);
    await _monter(tester, FauxPlacer(), _famille());
    expect(_dit('en attente'), findsOneWidget);
  });

  // Chaque ecran, a chaque largeur, dans chaque langue : aucun debordement,
  // aucune cible trop petite ; et l'image.
  final Map<String, (Widget Function(), FauxPlacer Function(), double)> ecrans =
      <String, (Widget Function(), FauxPlacer Function(), double)>{
        'direction-liste': (
          () => const ElevesAPlacerPage(),
          () => FauxPlacer(liste: listeAPlacer()),
          2700,
        ),
        'direction-reunir': (
          () => const ElevesAPlacerPage(),
          () => FauxPlacer(
            liste: <String, Object?>{
              'total': 1,
              'eleves': (listeAPlacer()['eleves']! as List<Object?>)
                  .take(1)
                  .toList(),
            },
            ensemble: reunionsPossibles(),
            auto: places(),
          ),
          2900,
        ),
        'famille-autre-heure': (
          _autreHeure,
          () => FauxPlacer(autresHeures: <Object?>[autreHeure()]),
          800,
        ),
        'direction-sans-langue': (
          () => const ElevesAPlacerPage(),
          () => FauxPlacer(liste: _sansLangue()),
          800,
        ),
        'direction-classe': (
          () => const PlacerElevePage(eleveId: 'adam'),
          () => FauxPlacer(choix: choixEnseignant(classe: classeQuiAttend())),
          2600,
        ),
        'direction-eleve': (
          () => const PlacerElevePage(eleveId: 'yacine'),
          () => FauxPlacer(choix: choixEnseignant()),
          3000,
        ),
        'enseignant': (
          _accueil,
          () => FauxPlacer(recus: <Object?>[_recu()]),
          900,
        ),
        'enseignant-journee': (
          () => Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: JourneeAvecEleve(
                jours: JourJournee.liste(journees()),
                siAccepte: t.placer.journee.siVous,
                finDite: true,
              ),
            ),
          ),
          FauxPlacer.new,
          1200,
        ),
        'famille-attend': (_attend, FauxPlacer.new, 800),
        'famille': (_famille, () => FauxPlacer(trouve: _trouve()), 800),
      };
  for (final MapEntry<
        String,
        (Widget Function(), FauxPlacer Function(), double)
      >
      e
      in ecrans.entries) {
    for (final (String nom, double largeur, AppLocale langue, double echelle)
        in <(String, double, AppLocale, double)>[
          ('390-fr', 390, AppLocale.fr, 1),
          ('390-ar', 390, AppLocale.ar, 1),
          ('390-en', 390, AppLocale.en, 1),
          ('1280-fr', 1280, AppLocale.fr, 1),
          ('1440-ar', 1440, AppLocale.ar, 1),
          ('320x2-fr', 320, AppLocale.fr, 2),
        ]) {
      testWidgets('${e.key} $nom', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final double haut = largeur > 1000
            ? 900
            : e.value.$3 * (echelle == 2 ? 2.6 : 1);
        await _monter(
          tester,
          e.value.$2(),
          e.value.$1(),
          taille: Size(largeur, haut),
          arabe: langue == AppLocale.ar,
          echelle: echelle,
        );
        expect(tester.takeException(), isNull);
        verifierUnSeulBoutonPlein(tester);
        if (dossierCapture != null) {
          await capturerVue(tester, 'placer-${e.key}-$nom', finesse: 2);
        }
      });
    }
  }
}
