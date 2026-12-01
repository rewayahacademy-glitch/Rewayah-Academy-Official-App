// CY-E1 : la page « Demandes de creneaux » (deux vues des memes demandes),
// un geste (fermer avec motif), la prise en charge a l'ouverture, les etats
// vide et erreur, et les largeurs 390, 1280 et 1440. Noms fictifs.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demandes_creneaux_page.dart';

import '../../support/harnais.dart';

class FauxDemandesCreneaux implements PortDemandesCreneaux {
  FauxDemandesCreneaux({this.file, this.groupes, this.panne = false});

  final Map<String, Object?>? file;
  final Map<String, Object?>? groupes;
  final bool panne;
  final List<String> appels = <String>[];

  @override
  Future<PageDemandesCreneaux> uneParUne({
    String etat = 'a_traiter',
    String? curseur,
    int taille = 50,
  }) async {
    appels.add('lire:$etat');
    if (panne) throw StateError('panne');
    return PageDemandesCreneaux.depuisJson(file ?? _file());
  }

  @override
  Future<PageGroupesCreneaux> parCreneau({
    String? curseur,
    int taille = 50,
  }) async {
    if (panne) throw StateError('panne');
    return PageGroupesCreneaux.depuisJson(groupes ?? _groupes());
  }

  @override
  Future<ReponseGeste> prendreEnCharge(
    String demande, {
    required String cle,
  }) async {
    appels.add('prendre:$demande');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> contreProposer(
    String demande, {
    required List<int> jours,
    required int heure,
    required String? fuseau,
    required String motif,
    required String cle,
  }) async {
    appels.add('proposer:$demande:${jours.join(',')}:$heure');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> fermer(
    String demande, {
    required String motif,
    required String cle,
  }) async {
    appels.add('fermer:$demande:$motif');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> inviterVitrine(
    String demande, {
    required String motif,
    required String cle,
  }) async {
    appels.add('inviter:$demande');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> creerClasse(
    List<String> demandes, {
    required String? enseignant,
    required String motif,
    required String cle,
  }) async {
    appels.add('creer:${demandes.join(',')}:$enseignant');
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

class _Enseignants implements PortEnseignantsClasse {
  @override
  Future<List<EnseignantPropose>> pourClasse({
    required TypePublicGroupe public,
  }) async => const <EnseignantPropose>[
    EnseignantPropose(
      id: 'ens-1',
      libelle: 'Maryam Fictive',
      identifiant: 'RA-26-0001',
      classesActives: 1,
    ),
  ];
}

Map<String, Object?> _ligne(
  String id, {
  String prenom = 'Yusuf',
  String etat = 'a_traiter',
  bool depassee = false,
  String origine = 'demande',
}) => <String, Object?>{
  'id': id,
  'origine': origine,
  'source': origine == 'demande' ? 'personnalisee' : 'avant_vitrine',
  'source_mots': origine == 'demande'
      ? 'Une place de la vitrine'
      : 'Aucun horaire ne convenait, avant la vitrine',
  'etat': etat,
  'cree_le': '2026-11-28T03:47:00.000000Z',
  'attente_minutes': depassee ? 4000 : 90,
  'attente_depassee': depassee,
  'eleve': <String, Object?>{
    'id': 'eleve-$id',
    'prenom': prenom,
    'nom': 'Exemple',
    'cohorte': 'enfant_6_9',
  },
  'famille': <String, Object?>{
    'titulaire': <String, Object?>{'prenom': 'Amina', 'nom': 'Exemple'},
  },
  'public': <String, Object?>{
    'type_public': 'enfant',
    'cote': 'garcons',
    'tranche': 'enfant_6_9',
  },
  'langue': 'francais',
  'creneau_famille': <String, Object?>{
    'fuseau': 'Europe/Paris',
    'creneaux': <Object?>[
      <String, Object?>{'jour': 2, 'heure': 19},
      <String, Object?>{'jour': 4, 'heure': 19},
      <String, Object?>{'jour': 6, 'heure': 19},
    ],
  },
  'creneau_paris': <Object?>[
    <String, Object?>{'jour': 2, 'heure': 19, 'minute': 0},
    <String, Object?>{'jour': 4, 'heure': 19, 'minute': 0},
    <String, Object?>{'jour': 6, 'heure': 19, 'minute': 0},
  ],
  'pris_en_charge': etat == 'prise_en_charge'
      ? <String, Object?>{
          'par': <String, Object?>{'id': 'p1', 'nom': 'Khadija F.'},
          'le': '2026-11-29T10:00:00.000000Z',
        }
      : null,
  'gestes': etat == 'a_traiter' && origine == 'demande'
      ? <Object?>[
          'prendre_en_charge',
          'contre_proposer',
          'fermer_demande',
          'creer_classe_depuis_demandes',
        ]
      : origine == 'avant_vitrine'
      ? <Object?>['inviter_vitrine', 'fermer_demande']
      : <Object?>[],
};

Map<String, Object?> _file({
  List<Map<String, Object?>>? lignes,
}) => <String, Object?>{
  'version': 1,
  'etat': 'a_traiter',
  'compteurs': <String, Object?>{
    'a_traiter': 2,
    'avant_vitrine': 1,
    'toutes': 3,
  },
  'reglages': <String, Object?>{'seuil_ouverture': 2, 'alerte_heures': 48},
  'lignes':
      lignes ??
      <Object?>[
        _ligne('d1', depassee: true),
        _ligne('d2', prenom: 'Bilal', etat: 'prise_en_charge'),
        _ligne('d3', prenom: 'Idris', origine: 'avant_vitrine'),
      ],
  'page': <String, Object?>{'taille': 50, 'fin': true, 'curseur_suivant': null},
};

Map<String, Object?> _groupes({List<Object?>? groupes}) => <String, Object?>{
  'version': 1,
  'seuil': 2,
  'total_groupes': groupes?.length ?? 1,
  'groupes':
      groupes ??
      <Object?>[
        <String, Object?>{
          'cle': 'c1',
          'type_public': 'enfant',
          'cote': 'garcons',
          'tranche': 'enfant_6_9',
          'langue': 'francais',
          'creneau_famille': <String, Object?>{
            'fuseau': 'America/Toronto',
            'creneaux': <Object?>[
              <String, Object?>{'jour': 2, 'heure': 13},
              <String, Object?>{'jour': 4, 'heure': 13},
              <String, Object?>{'jour': 6, 'heure': 13},
            ],
          },
          'creneau_paris': <Object?>[
            <String, Object?>{'jour': 2, 'heure': 19, 'minute': 0},
            <String, Object?>{'jour': 4, 'heure': 19, 'minute': 0},
            <String, Object?>{'jour': 6, 'heure': 19, 'minute': 0},
          ],
          'nb_demandes': 2,
          'seuil': 2,
          'taille_classe': 5,
          'enseignants_possibles': 1,
          'places_restantes': 3,
          'pret_a_ouvrir': true,
          'seuil_atteint': true,
          'demandes': <Object?>[
            <String, Object?>{
              'id': 'd1',
              'cree_le': '2026-11-28T03:47:00.000000Z',
              'eleve': <String, Object?>{'id': 'e1', 'prenom': 'Yusuf'},
            },
            <String, Object?>{
              'id': 'd4',
              'cree_le': '2026-11-29T08:00:00.000000Z',
              'eleve': <String, Object?>{'id': 'e4', 'prenom': 'Zakaria'},
            },
          ],
        },
      ],
  'page': <String, Object?>{'taille': 50, 'fin': true},
};

List<Override> _surcharges(FauxDemandesCreneaux port) => <Override>[
  portDemandesCreneauxProvider.overrideWithValue(port),
  portEnseignantsClasseProvider.overrideWithValue(_Enseignants()),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: false),
  ),
  languesCoursProvider.overrideWith(
    (_) => Future<List<LangueCours>>.value(const <LangueCours>[
      LangueCours(code: 'francais', nom: 'Français'),
    ]),
  ),
];

Future<void> _monter(
  WidgetTester tester,
  FauxDemandesCreneaux port, {
  double largeur = 1440,
  double hauteur = 900,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.adminOperationsDemandesCreneaux,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminOperationsDemandesCreneaux,
          builder: (BuildContext _, GoRouterState _) =>
              const DemandesCreneauxPage(),
        ),
        GoRoute(
          path: '/admin/eleves/:id',
          builder: (BuildContext _, GoRouterState etat) =>
              Text('temoin:${etat.uri.path}'),
        ),
      ],
      surcharges: _surcharges(port),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _versUneParUne(WidgetTester tester) async {
  await tester.tap(find.text(t.cy.uneParUne).first);
  await tester.pumpAndSettle();
}

void main() {
  group('Par creneau (la vue par defaut)', () {
    testWidgets('le creneau, ses demandes, « Prete a ouvrir » et le seuil', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux());
      expect(
        find.byKey(const ValueKey<String>('cy-table-creneaux')),
        findsOneWidget,
      );
      expect(find.text(t.cy.creneau.pret), findsOneWidget);
      expect(
        find.text(t.cy.creneau.nbSurSeuil(nb: '2', seuil: '2')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-creneau-demande-d4')),
        findsOneWidget,
      );
      expect(find.textContaining('Zakaria'), findsWidgets);
    });

    testWidgets('« Creer la classe avec ces demandes » appelle le serveur '
        'avec les demandes du creneau, sans enseignant par defaut', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await tester.tap(find.byKey(const ValueKey<String>('cy-creer-c1')));
      await tester.pumpAndSettle();
      expect(find.text(t.cy.creer.sansEnseignantDetail), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-creer-c1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels, contains('creer:d1,d4:null'));
      expect(find.text(t.cy.creer.fait), findsOneWidget);
    });

    testWidgets('vide : une phrase, jamais un ecran mort', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(groupes: _groupes(groupes: <Object?>[])),
      );
      expect(
        find.byKey(const ValueKey<String>('cy-vide-creneaux')),
        findsOneWidget,
      );
    });

    testWidgets('erreur : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux(panne: true));
      expect(find.byKey(const ValueKey<String>('cy-erreur')), findsOneWidget);
      expect(find.text(t.cy.erreur), findsOneWidget);
    });
  });

  group('Une par une', () {
    testWidgets('les demandes, l\'attente passee le seuil, qui l\'a prise', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux());
      await _versUneParUne(tester);
      expect(
        find.byKey(const ValueKey<String>('cy-table-file')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-attente-depassee-d1')),
        findsOneWidget,
      );
      expect(find.textContaining('Khadija F.'), findsWidgets);
      expect(find.text('Une place de la vitrine'), findsWidgets);
      // Les filtres en champs deroulants.
      expect(
        find.byKey(const ValueKey<String>('cy-filtre-etat')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-filtre-langue')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-filtre-public')),
        findsOneWidget,
      );
    });

    testWidgets('ouvrir une demande a traiter la prend en charge, une fois', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-demande-d1')));
      await tester.pumpAndSettle();
      expect(port.appels.where((String a) => a == 'prendre:d1'), hasLength(1));
      expect(find.text(t.cy.detail.prise), findsOneWidget);
    });

    testWidgets('fermer : un motif choisi, la famille prevenue', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.cy.actions.fermer).last);
      await tester.pumpAndSettle();
      // Sans motif, rien ne part.
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-fermer-d1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels.where((String a) => a.startsWith('fermer')), isEmpty);
      expect(find.text(t.cy.motifRequis), findsOneWidget);
      await tester.tap(find.text(t.cy.fermer.motifs.first));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-fermer-d1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels, contains('fermer:d1:${t.cy.fermer.motifs.first}'));
      expect(find.byKey(const ValueKey<String>('cy-retour')), findsOneWidget);
      expect(find.text(t.cy.fermer.fait), findsOneWidget);
    });

    testWidgets('« Avant la vitrine » : la demande sans creneau, et '
        '« Inviter a choisir dans la vitrine »', (WidgetTester tester) async {
      await _monter(tester, FauxDemandesCreneaux());
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d3')));
      await tester.pumpAndSettle();
      expect(find.text(t.cy.actions.inviter), findsOneWidget);
      expect(find.text(t.cy.actions.proposer), findsNothing);
    });

    testWidgets('vide : une phrase', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(file: _file(lignes: <Map<String, Object?>>[])),
      );
      await _versUneParUne(tester);
      expect(find.byKey(const ValueKey<String>('cy-vide')), findsOneWidget);
    });
  });

  group('Largeurs (390, 1280, 1440) : aucun debordement', () {
    for (final double largeur in <double>[390, 1280, 1440]) {
      testWidgets('$largeur : les deux vues', (WidgetTester tester) async {
        await _monter(tester, FauxDemandesCreneaux(), largeur: largeur);
        expect(tester.takeException(), isNull);
        await _versUneParUne(tester);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Yusuf'), findsWidgets);
      });
    }
  });
}
