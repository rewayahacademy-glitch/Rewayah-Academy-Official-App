// L'Historique et les Echanges du controleur, vingt a la fois (LISTES-SANS-FIN,
// point 8, 25/12/2026). Les vrais ecrans, sur un serveur en memoire qui rend ses
// pages comme le vrai.
//
// - vingt lignes, le nombre de toutes, les fleches jusqu'a la derniere ;
// - la periode, la classe et l'etat se cherchent dans tous les controles, et
//   repartent de la premiere page ;
// - ouvrir une ligne de la page 2 et revenir : la page 2, a la meme place ;
// - un complement ou un message envoye se voit dans la liste au retour ;
// - une arrivee directe sur un fil ne lit pas la liste ;
// - le retour du navigateur, sur le vrai routeur : un pas a la fois, puis la
//   page d'avant ;
// - une seule barre de defilement, a 320 comme a 1280.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/espace_travail_adaptatif.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/controleur/complement_rapport_page.dart';
import 'package:rewayah_academy/features/controleur/compte_rendu_controle.dart';
import 'package:rewayah_academy/features/controleur/echanges_controleur.dart';
import 'package:rewayah_academy/features/controleur/echanges_controleur_page.dart';
import 'package:rewayah_academy/features/controleur/echanges_controleur_supabase.dart';
import 'package:rewayah_academy/features/controleur/historique_controleur.dart';
import 'package:rewayah_academy/features/controleur/historique_controleur_page.dart';
import 'package:rewayah_academy/features/controleur/historique_controleur_supabase.dart';

import '../../router/support_routeur.dart'
    show monterRouteur, sessionActive, stabiliser;
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/listes_par_pages.dart';
import '../../support/navigateur_simule.dart';
import '../../support/sens_et_echelle.dart';

/// Le jour de l'essai ; le controle n a eu lieu il y a n jours.
final DateTime _maintenant = DateTime(2026, 12, 25, 20);

RapportControle _rapport(int n) => RapportControle(
  id: 'r$n',
  missionId: 'm$n',
  classe: n.isEven ? 'Al-Badr' : 'An-Nour',
  enseignant: 'Sayyid Karim',
  debut: DateTime(2026, 12, 25 - n, 18),
  dureeObservee: Duration(minutes: 10 + n),
  statut: n <= 40 ? StatutRapport.envoye : StatutRapport.complementAjoute,
  choix: ChoixCompteRendu.rienASignaler,
);

class _Historique implements PortHistorique {
  List<RapportControle> tous = <RapportControle>[
    for (int n = 1; n <= 45; n++) _rapport(n),
  ];
  final List<(FiltreRapports, String?)> lus = <(FiltreRapports, String?)>[];
  Exception? panne;

  @override
  Future<PageRapports> rapports(
    FiltreRapports filtre, {
    String? curseur,
  }) async {
    lus.add((filtre, curseur));
    if (panne case final Exception e) throw e;
    return PageRapports.enMemoire(tous, filtre, curseur: curseur);
  }

  @override
  Future<ComplementRapport> ajouterComplement(
    String rapportId, {
    required String texte,
    String? motif,
  }) async {
    final ComplementRapport c = ComplementRapport(
      date: _maintenant,
      texte: texte,
    );
    tous = <RapportControle>[
      for (final RapportControle r in tous)
        r.id == rapportId ? r.avecComplement(c) : r,
    ];
    return c;
  }
}

class _Echanges implements PortEchanges {
  final Map<int, List<MessageEchange>> _envoyes = <int, List<MessageEchange>>{};
  final List<String?> lues = <String?>[];

  FilEchange _fil(int n) => FilEchange(
    id: 'f$n',
    missionId: 'm$n',
    classe: 'Classe $n',
    debutMission: DateTime(2026, 9, 24, 17),
    etat: _envoyes.containsKey(n)
        ? EtatFilEchange.enAttente
        : EtatFilEchange.reponseRecue,
    messages: <MessageEchange>[
      MessageEchange(
        id: 'f$n-0',
        auteur: AuteurEchange.administration,
        texte: 'Message $n',
        date: DateTime(2026, 12, 24).subtract(Duration(days: n)),
      ),
      ...?_envoyes[n],
    ],
  );

  @override
  Future<PageCurseur<ResumeFilEchange>> fils({String? curseur}) async {
    lues.add(curseur);
    return PageCurseur<ResumeFilEchange>.enMemoire(
      <ResumeFilEchange>[for (int n = 1; n <= 45; n++) _fil(n)]..sort(
        (ResumeFilEchange a, ResumeFilEchange b) =>
            b.derniereActivite.compareTo(a.derniereActivite),
      ),
      curseur: curseur,
    );
  }

  @override
  Future<FilEchange> filDeMission(String missionId) async =>
      _fil(int.parse(missionId.substring(1)));

  @override
  Future<void> envoyer(String filId, String texte) async {
    final int n = int.parse(filId.substring(1));
    (_envoyes[n] ??= <MessageEchange>[]).add(
      MessageEchange(
        id: '$filId-${texte.hashCode}',
        auteur: AuteurEchange.controleur,
        texte: texte,
        date: _maintenant,
      ),
    );
  }
}

Future<void> _monter(
  WidgetTester tester,
  Widget page,
  List<Override> ports, {
  Size vue = const Size(1280, 900),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = vue;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ...ports,
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: AppLocale.fr.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: sensEtEchelle(direction: sens, echelle: echelle),
          home: page,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<_Historique> _historique(
  WidgetTester tester, {
  Size vue = const Size(1280, 900),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  final _Historique port = _Historique();
  await _monter(
    tester,
    HistoriqueControleurPage(maintenant: _maintenant),
    <Override>[portHistoriqueProvider.overrideWithValue(port)],
    vue: vue,
    echelle: echelle,
    sens: sens,
  );
  return port;
}

Future<_Echanges> _echanges(
  WidgetTester tester, {
  String? mission,
  Size vue = const Size(1280, 900),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  final _Echanges port = _Echanges();
  await _monter(
    tester,
    EchangesControleurPage(missionOuverte: mission),
    <Override>[portEchangesProvider.overrideWithValue(port)],
    vue: vue,
    echelle: echelle,
    sens: sens,
  );
  return port;
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Finder _ligne(int n) => find.byKey(HistoriqueControleurPage.ligneKey('r$n'));
Finder _fil(int n) => find.textContaining('Classe $n ·');

/// La place de l'ecran dans la page qui se voit.
double _place(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .firstWhere(
      (ScrollableState s) =>
          axisDirectionToAxis(s.axisDirection) == Axis.vertical,
    )
    .position
    .pixels;

int _barres(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .where(
      (ScrollableState s) =>
          axisDirectionToAxis(s.axisDirection) == Axis.vertical &&
          s.position.maxScrollExtent > 0,
    )
    .length;

void main() {
  final h = t.controleur.historique;
  final e = t.controleur.echanges;

  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('le retour du navigateur, sur le vrai routeur', () {
    Future<(GoRouter, NavigateurSimule)> monter(WidgetTester tester) async {
      // Comme `lib/main.dart` : avant le routeur.
      RetourFermeFeuille.installer();
      addTearDown(RetourFermeFeuille.desinstaller);
      final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
      final GoRouter routeur = await monterRouteur(
        tester,
        Routes.controleur,
        source: FausseSourceSession(sessionActive(AppRole.controller)),
        surcharges: <Override>[
          portHistoriqueProvider.overrideWithValue(_Historique()),
          portEchangesProvider.overrideWithValue(_Echanges()),
        ],
      );
      return (routeur, navigateur);
    }

    Future<void> toucher(WidgetTester tester, Finder cible) async {
      await tester.ensureVisible(cible);
      await stabiliser(tester);
      await tester.tap(cible);
      await stabiliser(tester);
    }

    Future<void> retour(WidgetTester tester, NavigateurSimule n) async {
      expect(await n.retour(), isTrue);
      await stabiliser(tester);
    }

    testWidgets(
      'un complement recule d une etape a la fois, sa phrase gardee, puis le '
      'controle, puis la liste a la page 2, puis la page d avant',
      (WidgetTester tester) async {
        final c = t.controleur.complement;
        final (GoRouter routeur, NavigateurSimule navigateur) = await monter(
          tester,
        );
        routeur.go(Routes.controleurHistorique);
        await stabiliser(tester);
        await toucher(tester, pageSuivante);
        await toucher(tester, _ligne(38));
        await toucher(
          tester,
          find.byKey(HistoriqueControleurPage.complementKey),
        );
        await toucher(tester, find.text(t.commun.continuer).last);
        await tester.enterText(
          find.byKey(ComplementRapportPage.texteKey),
          'À ne pas perdre.',
        );
        await tester.pump();

        await retour(tester, navigateur);
        expect(find.text(c.questionMotif), findsOneWidget);
        await toucher(tester, find.text(t.commun.continuer).last);
        expect(find.text('À ne pas perdre.'), findsOneWidget);
        await retour(tester, navigateur);
        await retour(tester, navigateur);
        expect(find.text(c.bandeau), findsNothing);
        expect(find.text(h.sectionMission), findsOneWidget);
        await retour(tester, navigateur);
        expect(find.text(h.sectionMission), findsNothing);
        expect(trancheMontree(tester), '21-40 sur 45');
        expect(navigateur.courante, Routes.controleurHistorique);
        await retour(tester, navigateur);
        expect(routeur.state.matchedLocation, Routes.controleur);
      },
    );

    testWidgets('un fil ouvert depuis la page 2 : le retour rend la page 2', (
      WidgetTester tester,
    ) async {
      final (GoRouter routeur, NavigateurSimule navigateur) = await monter(
        tester,
      );
      routeur.go(Routes.controleurEchanges);
      await stabiliser(tester);
      await toucher(tester, pageSuivante);
      await toucher(tester, _fil(25));
      expect(find.text('Message 25'), findsOneWidget);
      await retour(tester, navigateur);
      expect(find.text('Message 25'), findsNothing);
      expect(trancheMontree(tester), '21-40 sur 45');
      await retour(tester, navigateur);
      expect(routeur.state.matchedLocation, Routes.controleur);
    });

    testWidgets(
      '« Écrire à l administration » ouvre le fil du controle, meme quand '
      'Echanges a deja ete ouvert, meme deux fois ; le retour rend ce controle',
      (WidgetTester tester) async {
        final (GoRouter routeur, NavigateurSimule navigateur) = await monter(
          tester,
        );
        routeur.go(Routes.controleurEchanges);
        await stabiliser(tester);
        routeur.go(Routes.controleurHistorique);
        await stabiliser(tester);
        await toucher(tester, _ligne(3));
        final Finder ecrire = find.byKey(
          HistoriqueControleurPage.ecrireAdminKey,
        );
        await toucher(tester, ecrire);
        expect(find.text('Message 3'), findsOneWidget);
        await retour(tester, navigateur);
        expect(routeur.state.matchedLocation, Routes.controleurHistorique);
        expect(find.text(h.sectionMission), findsOneWidget);
        // « Avancer » rouvre le fil, et le retour rend encore ce controle.
        expect(await navigateur.avance(), isTrue);
        await stabiliser(tester);
        expect(find.text('Message 3'), findsOneWidget);
        await retour(tester, navigateur);
        expect(find.text(h.sectionMission), findsOneWidget);

        // Le fil referme par sa fleche : l'adresse ne le dit plus, sans entree
        // de plus dans l'historique du navigateur.
        await toucher(tester, ecrire);
        final int entrees = navigateur.entrees.length;
        await toucher(
          tester,
          find.byKey(EspaceTravailAdaptatif.cleRetourListe),
        );
        expect(trancheMontree(tester), '1-20 sur 45');
        expect(navigateur.courante, Routes.controleurEchanges);
        expect(navigateur.entrees, hasLength(entrees));

        // Le meme fil, redemande.
        routeur.go(Routes.controleurHistorique);
        await stabiliser(tester);
        await toucher(tester, ecrire);
        expect(find.text('Message 3'), findsOneWidget);
        // Un message, puis l'onglet Echanges retouche : sa liste, relue.
        await tester.enterText(find.byKey(FilDiscussion.champKey), 'Merci.');
        await tester.pump();
        await tester.tap(find.byKey(FilDiscussion.envoyerKey));
        await stabiliser(tester);
        routeur.go(Routes.controleurEchanges);
        await stabiliser(tester);
        expect(find.text('Message 3'), findsNothing);
        expect(trancheMontree(tester), '1-20 sur 45');
        expect(find.text(e.enAttente), findsOneWidget);
      },
    );
  });

  group('l Historique', () {
    testWidgets('vingt controles, le nombre de tous, les fleches', (
      WidgetTester tester,
    ) async {
      final _Historique port = await _historique(tester);
      expect(port.lus, <(FiltreRapports, String?)>[(tousLesRapports, null)]);
      expect(find.text(h.resultats(n: 45)), findsOneWidget);
      expect(trancheMontree(tester), '1-20 sur 45');
      expect(_ligne(20), findsOneWidget);
      expect(_ligne(21), findsNothing);
      await _toucher(tester, pageSuivante);
      await _toucher(tester, pageSuivante);
      expect(trancheMontree(tester), '41-45 sur 45');
      expect(_ligne(45), findsOneWidget);
      expect(pageSuivante, findsNothing);
    });

    testWidgets('l etat se cherche dans tous les controles et repart de la '
        'premiere page ; le menu garde ses nombres', (
      WidgetTester tester,
    ) async {
      final _Historique port = await _historique(tester);
      await _toucher(tester, pageSuivante);
      await _toucher(tester, find.text(h.filtreEtat));
      // Aucun « Complément ajouté » sur les deux premieres pages, cinq en tout.
      expect(find.text('5'), findsOneWidget);
      await _toucher(tester, find.text(h.complementAjoute).last);
      // Une lecture, la premiere page : pas un detour par la page 2.
      expect(
        port.lus.where(((FiltreRapports, String?) l) => l.$1.statut != null),
        <(FiltreRapports, String?)>[
          (
            (
              depuis: null,
              classe: null,
              statut: StatutRapport.complementAjoute,
              seanceId: null,
            ),
            null,
          ),
        ],
      );
      expect(find.text(h.resultats(n: 5)), findsOneWidget);
      expect(_ligne(41), findsOneWidget);
      expect(piedDeListe, findsNothing);
    });

    testWidgets(
      'la periode part de minuit ; rien trouve se dit, et les filtres '
      'restent',
      (WidgetTester tester) async {
        final _Historique port = await _historique(tester);
        await _toucher(tester, find.text(t.historique.filtres.periode));
        await _toucher(tester, find.text(t.historique.filtres.septJours).last);
        expect(port.lus.last.$1.depuis, DateTime(2026, 12, 18));
        expect(find.text(h.resultats(n: 7)), findsOneWidget);
        port.tous = <RapportControle>[_rapport(30)];
        await _toucher(tester, find.text(h.filtreEtat));
        await _toucher(tester, find.text(h.envoye).last);
        expect(find.text(h.videFiltres), findsOneWidget);
        expect(find.text(h.vide), findsNothing);
        expect(find.text(h.filtreEtat), findsNothing);
        expect(find.textContaining(h.envoye), findsWidgets);
      },
    );

    testWidgets('ouvrir un controle de la page 2 et revenir : la page 2, a la '
        'meme place, sans relire', (WidgetTester tester) async {
      final _Historique port = await _historique(
        tester,
        vue: const Size(390, 844),
      );
      await _toucher(tester, pageSuivante);
      await tester.ensureVisible(_ligne(38));
      await tester.pumpAndSettle();
      final double place = _place(tester);
      expect(place, greaterThan(0));
      final int lectures = port.lus.length;
      await tester.tap(_ligne(38));
      await tester.pumpAndSettle();
      expect(find.text(h.sectionMission), findsOneWidget);
      expect(_ligne(38), findsNothing);
      await tester.tap(find.byType(DisqueRetour));
      await tester.pumpAndSettle();
      expect(find.text(h.sectionMission), findsNothing);
      expect(trancheMontree(tester), '21-40 sur 45');
      expect(_place(tester), place);
      expect(port.lus, hasLength(lectures));
    });

    for (final bool relue in <bool>[true, false]) {
      testWidgets(
        'un complement ajoute depuis la page 2, la relecture '
        '${relue ? 'reussit' : 'rate'} : la ligne a son nouvel etat au retour',
        (WidgetTester tester) async {
          final _Historique port = await _historique(tester);
          await _toucher(tester, pageSuivante);
          await _toucher(tester, _ligne(38));
          await _toucher(
            tester,
            find.byKey(HistoriqueControleurPage.complementKey),
          );
          await _toucher(tester, find.text(t.commun.continuer).last);
          await tester.enterText(
            find.byKey(ComplementRapportPage.texteKey),
            'Un ajout.',
          );
          await tester.pump();
          await _toucher(tester, find.text(t.commun.continuer).last);
          if (!relue) port.panne = TimeoutException('panne');
          await _toucher(
            tester,
            find.text(t.controleur.complement.envoyer).last,
          );
          await _toucher(
            tester,
            find.text(t.controleur.complement.revenir).last,
          );
          expect(find.text('Un ajout.'), findsOneWidget);
          await _toucher(tester, find.byType(DisqueRetour));
          expect(trancheMontree(tester), '21-40 sur 45');
          expect(
            find.descendant(
              of: _ligne(38),
              matching: find.text(h.complementAjoute),
            ),
            findsOneWidget,
          );
        },
      );
    }
  });

  group('les Echanges', () {
    testWidgets('vingt fils, les fleches jusqu au dernier', (
      WidgetTester tester,
    ) async {
      final _Echanges port = await _echanges(tester);
      expect(port.lues, <String?>[null]);
      expect(trancheMontree(tester), '1-20 sur 45');
      expect(_fil(20), findsOneWidget);
      expect(_fil(21), findsNothing);
      await _toucher(tester, pageSuivante);
      await _toucher(tester, pageSuivante);
      expect(trancheMontree(tester), '41-45 sur 45');
      expect(_fil(45), findsOneWidget);
    });

    testWidgets(
      'un message envoye depuis la page 2 : au retour, la page 2 s est '
      'relue, et le fil est passe en tete',
      (WidgetTester tester) async {
        await _echanges(tester);
        await _toucher(tester, pageSuivante);
        await _toucher(tester, _fil(25));
        expect(find.text('Message 25'), findsOneWidget);
        await tester.enterText(find.byKey(FilDiscussion.champKey), 'Merci.');
        await tester.pump();
        await tester.tap(find.byKey(FilDiscussion.envoyerKey));
        await tester.pumpAndSettle();
        await _toucher(tester, find.byType(DisqueRetour));
        expect(trancheMontree(tester), '21-40 sur 45');
        expect(_fil(25), findsNothing);
        expect(_fil(20), findsOneWidget);
        await _toucher(tester, pagePrecedente);
        expect(_fil(25), findsOneWidget);
        expect(find.text(e.enAttente), findsOneWidget);
      },
    );

    testWidgets(
      'le retour du telephone ferme le fil et garde les Echanges, a la page 2',
      (WidgetTester tester) async {
        await _echanges(tester);
        await _toucher(tester, pageSuivante);
        await _toucher(tester, _fil(25));
        expect(find.text('Message 25'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Message 25'), findsNothing);
        expect(trancheMontree(tester), '21-40 sur 45');
      },
    );

    testWidgets(
      'une arrivee sur un fil ne lit pas la liste ; en sortir la lit',
      (WidgetTester tester) async {
        final _Echanges port = await _echanges(
          tester,
          mission: 'm3',
          vue: const Size(390, 844),
        );
        expect(find.text('Message 3'), findsOneWidget);
        expect(port.lues, isEmpty);
        await tester.tap(find.byKey(EspaceTravailAdaptatif.cleRetourListe));
        await tester.pumpAndSettle();
        expect(port.lues, <String?>[null]);
        expect(_fil(3), findsOneWidget);
      },
    );
  });

  for (final (String nom, bool histo) in <(String, bool)>[
    ('Historique', true),
    ('Echanges', false),
  ]) {
    for (final Size vue in const <Size>[Size(320, 640), Size(1280, 800)]) {
      for (final (double echelle, TextDirection sens)
          in const <(double, TextDirection)>[
            (1, TextDirection.ltr),
            (2, TextDirection.rtl),
          ]) {
        testWidgets('$nom, ${vue.width.toInt()}, texte x${echelle.toInt()}, '
            '${sens.name} : une seule barre, chaque ligne se voit', (
          WidgetTester tester,
        ) async {
          if (histo) {
            await _historique(tester, vue: vue, echelle: echelle, sens: sens);
          } else {
            await _echanges(tester, vue: vue, echelle: echelle, sens: sens);
          }
          expect(tester.takeException(), isNull);
          expect(_barres(tester), 1);
          await _toucher(tester, pageSuivante);
          await _toucher(tester, pageSuivante);
          await tester.ensureVisible(histo ? _ligne(45) : _fil(45));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  group('la lecture du serveur', () {
    test('une page de rapports : les classes et le nombre de chaque etat', () {
      final PageRapports page = pageRapportsDepuisJson(<String, Object?>{
        'lignes': <Object?>[
          <String, Object?>{
            'id': 'r1',
            'mission_id': 'm1',
            'seance_id': 's1',
            'classe': 'Al-Badr',
            'enseignant': 'Sayyid Karim',
            'debut': '2026-12-24T17:00:00+00:00',
            'duree_observee_secondes': 600,
            'statut': 'a_terminer',
            'faits': null,
            'choix': null,
            'observation': null,
            'eleve': null,
            'presents': <Object?>['Hafsa D.'],
            'complements': <Object?>[],
          },
        ],
        'total': 45,
        'suivant': 'c2',
        'taille': 20,
        'classes': <Object?>['Al-Badr', 'An-Nour'],
        'comptes': <String, Object?>{
          'envoye': 35,
          'complement_ajoute': 5,
          'a_terminer': 5,
        },
      });
      expect(page.lignes.single.statut, StatutRapport.aTerminer);
      expect(page.lignes.single.seanceId, 's1');
      expect(page.total, 45);
      expect(page.suivant, 'c2');
      expect(page.classes, <String>['Al-Badr', 'An-Nour']);
      expect(page.comptes, <StatutRapport, int>{
        StatutRapport.envoye: 35,
        StatutRapport.complementAjoute: 5,
        StatutRapport.aTerminer: 5,
      });
      expect(() => pageRapportsDepuisJson(null), throwsFormatException);
    });

    test('une page de fils : la date du dernier message, ou la mission', () {
      Map<String, Object?> fil(String id, String? dernier) => <String, Object?>{
        'id': id,
        'mission_id': 'm-$id',
        'classe': 'Al-Badr',
        'debut_mission': '2026-12-01T17:00:00+00:00',
        'etat': 'reponse_recue',
        'dernier_message_le': dernier,
      };
      final PageCurseur<ResumeFilEchange> page = pageFilsDepuisJson(
        <String, Object?>{
          'lignes': <Object?>[
            fil('f1', '2026-12-24T17:00:00+00:00'),
            fil('f2', null),
          ],
          'total': 2,
          'suivant': null,
          'taille': 20,
        },
      );
      expect(
        page.lignes.first.derniereActivite.toUtc(),
        DateTime.utc(2026, 12, 24, 17),
      );
      expect(page.lignes.last.derniereActivite, page.lignes.last.debutMission);
      expect(page.lignes.first.etat, EtatFilEchange.reponseRecue);
    });
  });
}
