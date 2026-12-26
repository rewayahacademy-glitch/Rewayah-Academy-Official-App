// Une ligne par personne, sa phase, ce qui compte dans cette phase, le badge «
// Nouveau », un menu « ... » et une selection servis par le serveur (gestes,
// gestesGroupables).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/modeles_lot_candidatures.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/enseignants/modeles_enseignants.dart';
import 'package:rewayah_academy/core/enseignants/port_enseignants.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/badge_nouveau.dart';
import 'package:rewayah_academy/features/admin_enseignants/enseignants_page.dart';

import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../support/barre_lot.dart';
import '../../support/monter_recrutement.dart';

class _AppelEnseignants {
  _AppelEnseignants(this.filtre, this.tri, this.page);

  final FiltreEnseignants filtre;
  final TriEnseignants tri;
  final int page;
}

/// Le port de la liste, en memoire : il rend la page qu'on lui donne et note les
/// requetes.
class _FauxEnseignants implements PortEnseignants {
  _FauxEnseignants(this.lignes, {this.compteurs, this.erreur});

  final List<LigneEnseignant> lignes;
  final CompteursEnseignants? compteurs;
  Exception? erreur;
  final List<_AppelEnseignants> appels = <_AppelEnseignants>[];

  @override
  Future<PageEnseignants> lister({
    required FiltreEnseignants filtre,
    required TriEnseignants tri,
    required int page,
  }) async {
    appels.add(_AppelEnseignants(filtre, tri, page));
    final Exception? e = erreur;
    if (e != null) throw e;
    final List<LigneEnseignant> choisies = <LigneEnseignant>[
      for (final LigneEnseignant l in lignes)
        if ((filtre.phase == null || l.phase == filtre.phase) &&
            (filtre.nouveau != true || l.dossier.nouveau))
          l,
    ];
    return PageEnseignants(
      lignes: choisies,
      total: choisies.length,
      page: page,
      taillePage: 50,
      compteurs:
          compteurs ??
          const CompteursEnseignants(
            parPhase: <PhaseEnseignant, int>{
              PhaseEnseignant.candidat: 1,
              PhaseEnseignant.accueil: 1,
              PhaseEnseignant.enPoste: 1,
            },
            nouveaux: 1,
            sansDossier: 2,
          ),
    );
  }
}

LigneEnseignant _ligne(
  String id,
  String nom,
  PhaseEnseignant phase, {
  bool nouveau = false,
  List<String> manque = const <String>[],
  String? quiAttend,
  List<String> gestes = const <String>[],
  List<String> groupables = const <String>[],
  ClassesEnseignant classes = const ClassesEnseignant(
    nombre: 0,
    heuresSemaine: 0,
  ),
}) => LigneEnseignant(
  dossier: ligneTest(id: id, nom: nom, nouveau: nouveau),
  phase: phase,
  manque: manque,
  quiAttend: quiAttend,
  gestes: gestes,
  gestesGroupables: groupables,
  classes: classes,
);

List<LigneEnseignant> _lignes() => <LigneEnseignant>[
  _ligne(
    'c1',
    'Amina Diallo',
    PhaseEnseignant.candidat,
    nouveau: true,
    quiAttend: 'direction',
    gestes: <String>['refuser', 'mettre_en_pause', 'valider_piece'],
    groupables: <String>['refuser', 'mettre_en_pause'],
  ),
  _ligne(
    'c2',
    'Bilal Haddad',
    PhaseEnseignant.accueil,
    manque: <String>['photo_absente', 'langues_absentes'],
    quiAttend: 'enseignant',
    gestes: <String>['mettre_en_pause'],
    groupables: <String>['mettre_en_pause'],
  ),
  _ligne(
    'c3',
    'Farah Nasser',
    PhaseEnseignant.enPoste,
    classes: const ClassesEnseignant(nombre: 2, heuresSemaine: 3),
  ),
];

Future<void> _monter(
  WidgetTester tester, {
  PortEnseignants? port,
  double largeur = 390,
  void Function(LigneCandidature)? ouvrir,
  FauxCandidaturesDirection? candidatures,
  List<Override> plus = const <Override>[],
}) => monterRecrutement(
  tester,
  chemin: Routes.adminPersonnesEnseignants,
  ecran: (GoRouterState _) => EnseignantsPage(ouvrirCandidature: ouvrir),
  surcharges: <Override>[
    portEnseignantsProvider.overrideWithValue(port),
    portCandidaturesDirectionProvider.overrideWithValue(
      candidatures ??
          FauxCandidaturesDirection(
            lignes: const <LigneCandidature>[],
            capacitesRendues: capacitesGestes,
          ),
    ),
    ...plus,
  ],
  largeur: largeur,
  hauteur: 3000,
);

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('fonctions pures : ce que le serveur annonce', () {
    test(
      'un nom de geste du serveur devient le geste que l\'ecran sait faire',
      () {
        expect(gesteDuServeur('refuser')?.name, 'refuser');
        expect(gesteDuServeur('retirer')?.name, 'consignerRetrait');
        expect(gesteDuServeur('mettre_en_pause')?.name, 'mettreEnPause');
        // Un geste que l'ecran ne sait pas faire n'est pas devine.
        expect(gesteDuServeur('affecter_classe'), isNull);
        expect(gesteDuServeur('definir_responsable'), isNull);
      },
    );

    test(
      'les gestes de lot sont ceux que TOUTES les lignes retenues permettent',
      () {
        final List<LigneEnseignant> l = _lignes();
        expect(gestesDeLot(<LigneEnseignant>[l[0]]), <GesteLot>[
          GesteLot.mettreEnPause,
          GesteLot.refuser,
        ]);
        expect(gestesDeLot(<LigneEnseignant>[l[0], l[1]]), <GesteLot>[
          GesteLot.mettreEnPause,
        ]);
        expect(gestesDeLot(<LigneEnseignant>[l[0], l[2]]), isEmpty);
        expect(gestesDeLot(const <LigneEnseignant>[]), isEmpty);
      },
    );

    test('la phase, la famille et ce qui manque se disent en mots', () {
      expect(libellePhase(PhaseEnseignant.enPoste), 'En poste');
      expect(tonDePhase(PhaseEnseignant.absent).name, 'alerte');
      expect(libelleManque('photo_absente'), 'photo');
      expect(libelleManque('inconnu'), isNull);
      expect(phraseManque(_lignes()[1]), 'Il manque\u00a0: photo, langues');
      expect(phraseManque(_lignes()[0]), isNull);
    });
  });

  group('la liste', () {
    testWidgets('une ligne par personne : phase, resume, badge « Nouveau »', (
      tester,
    ) async {
      await _monter(tester, port: _FauxEnseignants(_lignes()));
      expect(find.text('Amina Diallo'), findsOneWidget);
      expect(find.text('Bilal Haddad'), findsOneWidget);
      expect(find.text('Farah Nasser'), findsOneWidget);
      // Les phases, en mots.
      expect(find.text('Candidat'), findsWidgets);
      expect(find.text('Accueil'), findsWidgets);
      expect(find.text('En poste'), findsWidgets);
      // Ce qui manque a la personne en accueil ; les classes de celle en poste.
      expect(find.text('Il manque\u00a0: photo, langues'), findsOneWidget);
      expect(find.textContaining('2 classes'), findsOneWidget);
      // Qui attend quoi.
      expect(find.text('Attend\u00a0: la direction'), findsOneWidget);
      expect(find.text('Attend\u00a0: l\'enseignant'), findsOneWidget);
      // Le badge, sur la seule ligne nouvelle.
      expect(find.byType(BadgeNouveau), findsOneWidget);
      expect(_cle('enseignants-total'), findsOneWidget);
      expect(find.text('3 enseignants'), findsOneWidget);
      // Les comptes sans dossier sont dits, jamais caches.
      expect(
        find.text(t.admin.listeEnseignants.sansDossier(n: 2)),
        findsOneWidget,
      );
    });

    testWidgets(
      'le menu « Phase » : les nombres, et le choix filtre au serveur',
      (tester) async {
        final _FauxEnseignants port = _FauxEnseignants(_lignes());
        await _monter(tester, port: port);
        await tester.tap(_cle('enseignants-phase'));
        await laisser(tester);
        expect(find.textContaining('En poste · 1'), findsOneWidget);
        expect(find.textContaining('Nouveaux · 1'), findsOneWidget);
        await tester.tap(find.textContaining('En poste · 1'));
        await laisser(tester);
        expect(port.appels.last.filtre.phase, PhaseEnseignant.enPoste);
        expect(find.text('Farah Nasser'), findsOneWidget);
        expect(find.text('Amina Diallo'), findsNothing);
        // Les nouveaux : le filtre `nouveau` part au serveur.
        await tester.tap(_cle('enseignants-phase'));
        await laisser(tester);
        await tester.tap(find.textContaining('Nouveaux · 1'));
        await laisser(tester);
        expect(port.appels.last.filtre.nouveau, isTrue);
        expect(port.appels.last.filtre.phase, isNull);
      },
    );

    testWidgets('la recherche ne s\'ouvre qu\'a la loupe', (tester) async {
      final _FauxEnseignants port = _FauxEnseignants(_lignes());
      await _monter(tester, port: port);
      expect(_cle('enseignants-recherche'), findsNothing);
      await tester.tap(_cle('enseignants-loupe'));
      await laisser(tester);
      expect(_cle('enseignants-recherche'), findsOneWidget);
      await tester.enterText(_cle('enseignants-recherche'), 'Bilal');
      await tester.pump(const Duration(milliseconds: 400));
      await laisser(tester);
      expect(port.appels.last.filtre.recherche, 'Bilal');
    });

    testWidgets('le toucher d\'une ligne ouvre le dossier de candidature', (
      tester,
    ) async {
      LigneCandidature? ouverte;
      await _monter(
        tester,
        port: _FauxEnseignants(_lignes()),
        ouvrir: (LigneCandidature l) => ouverte = l,
      );
      await tester.tap(_cle('enseignant-c2'));
      await laisser(tester);
      expect(ouverte?.id, 'c2');
    });

    testWidgets(
      'le menu « ... » ne propose que les gestes que le serveur permet',
      (tester) async {
        await _monter(
          tester,
          port: _FauxEnseignants(_lignes()),
          ouvrir: (LigneCandidature _) {},
        );
        await tester.tap(_cle('enseignant-menu-c1'));
        await laisser(tester);
        expect(
          find.text(t.admin.candidatures.liste.ouvrirDossier),
          findsOneWidget,
        );
        expect(find.text('Mettre en pause'), findsOneWidget);
        expect(find.textContaining('Refuser'), findsOneWidget);
        // Un geste que le serveur n'annonce pas n'est pas offert.
        expect(find.text('Demander une précision'), findsNothing);
      },
    );

    // « Ecrire sur WhatsApp » apres les gestes ordinaires, avant les
    // destructifs ; le numero du dossier est lu au toucher
    // (`lire_contact_candidature`), jamais a l'affichage.
    testWidgets('« Ecrire sur WhatsApp » : avant « Refuser », lu au toucher, '
        'la conversation s\u2019ouvre', (tester) async {
      final FauxCandidaturesDirection cand = FauxCandidaturesDirection(
        lignes: const <LigneCandidature>[],
        capacitesRendues: capacitesGestes,
        contacts: <String, ContactCandidat>{
          'c1': const ContactCandidat(telephone: '+33612345678'),
        },
      );
      final List<Uri> ouverts = <Uri>[];
      Future<bool> ouvrir(Uri u) async {
        ouverts.add(u);
        return true;
      }

      await _monter(
        tester,
        port: _FauxEnseignants(_lignes()),
        candidatures: cand,
        plus: <Override>[
          systemeAppareilProvider.overrideWithValue(SystemeAppareil.autre),
          ouvreurOngletProvider.overrideWithValue(ouvrir),
        ],
      );
      await tester.tap(_cle('enseignant-menu-c1'));
      await laisser(tester);
      final Finder entree = find.text(t.whatsapp.ecrire);
      expect(entree, findsOneWidget);
      expect(
        tester.getTopLeft(entree).dy,
        greaterThan(tester.getTopLeft(find.text('Mettre en pause')).dy),
      );
      expect(
        tester.getTopLeft(entree).dy,
        lessThan(tester.getTopLeft(find.textContaining('Refuser')).dy),
      );
      expect(cand.appelsContact, isEmpty);
      await tester.tap(entree);
      await laisser(tester, fois: 3);
      expect(cand.appelsContact, <String>['c1']);
      expect(ouverts, <Uri>[
        lienOuvertureWhatsapp('+33612345678', SystemeAppareil.autre),
      ]);
    });

    testWidgets(
      'la selection : « Selectionner » et les gestes groupables de TOUTES les lignes',
      (tester) async {
        await _monter(tester, port: _FauxEnseignants(_lignes()));
        await tester.tap(_cle('enseignants-selectionner'));
        await laisser(tester);
        await tester.tap(_cle('enseignant-c1'));
        await laisser(tester);
        // Une ligne : pause et refus.
        expect(
          await gestesOffertsDuLot(tester, EnseignantsPage.cleOperationLot),
          <GesteLot>{GesteLot.mettreEnPause, GesteLot.refuser},
        );
        await tester.tap(_cle('enseignant-c2'));
        await laisser(tester);
        // Deux lignes : seulement ce que les deux permettent.
        expect(
          await gestesOffertsDuLot(tester, EnseignantsPage.cleOperationLot),
          <GesteLot>{GesteLot.mettreEnPause},
        );
        await tester.tap(_cle('enseignant-c3'));
        await laisser(tester);
        // La troisieme ne groupe rien : aucune operation, la phrase le dit.
        expect(
          await gestesOffertsDuLot(tester, EnseignantsPage.cleOperationLot),
          isEmpty,
        );
        expect(
          find.text(t.admin.candidatures.lot.autresGestes),
          findsOneWidget,
        );
      },
    );

    testWidgets('sans geste groupable, « Selectionner » n\'est pas rendu', (
      tester,
    ) async {
      await _monter(
        tester,
        port: _FauxEnseignants(<LigneEnseignant>[
          _ligne('c3', 'Farah Nasser', PhaseEnseignant.enPoste),
        ]),
      );
      expect(_cle('enseignants-selectionner'), findsNothing);
    });
  });

  group('les etats', () {
    testWidgets('sans port : la capacite est dite indisponible', (
      tester,
    ) async {
      await _monter(tester);
      expect(_cle('enseignants-indisponible'), findsOneWidget);
    });

    testWidgets('un refus du serveur est dit en mots', (tester) async {
      await _monter(
        tester,
        port: _FauxEnseignants(
          const <LigneEnseignant>[],
          erreur: const CapaciteIndisponible('LP-1'),
        ),
      );
      expect(_cle('enseignants-indisponible'), findsOneWidget);
    });

    testWidgets('apres une premiere lecture : une panne garde la liste et ses '
        'nombres, un droit retire les remplace', (tester) async {
      final _FauxEnseignants port = _FauxEnseignants(_lignes());
      await _monter(tester, port: port);
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byKey(EnseignantsPage.clePage)),
      );
      final double haut = tester.getTopLeft(find.text('Amina Diallo')).dy;
      expect(find.byKey(EnseignantsPage.cleSansDossier), findsOneWidget);

      port.erreur = TimeoutException('reseau');
      conteneur.invalidate(pageEnseignantsProvider);
      await laisser(tester);
      expect(port.appels, hasLength(2));
      expect(find.byKey(EnseignantsPage.cleSansDossier), findsOneWidget);
      expect(tester.getTopLeft(find.text('Amina Diallo')).dy, haut);

      port.erreur = const GenreLecteurInconnu();
      conteneur.invalidate(pageEnseignantsProvider);
      await laisser(tester);
      expect(_cle('enseignants-genre-inconnu'), findsOneWidget);
      expect(find.text('Amina Diallo'), findsNothing);
      expect(find.byKey(EnseignantsPage.cleSansDossier), findsNothing);
    });

    testWidgets('aucun enseignant : l\'etat vide, sans bouton', (tester) async {
      await _monter(
        tester,
        port: _FauxEnseignants(
          const <LigneEnseignant>[],
          compteurs: const CompteursEnseignants(),
        ),
      );
      expect(_cle('enseignants-vide'), findsOneWidget);
    });

    testWidgets('en arabe, les mots du module', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(
        () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
      );
      await _monter(tester, port: _FauxEnseignants(_lignes()));
      expect(find.text(t.admin.listeEnseignants.phases.enPoste), findsWidgets);
      expect(find.textContaining('Enseignants'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
