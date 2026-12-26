// « Ses cours », un mois a la fois : la page ne s'allonge plus cours apres
// cours (directeur, 25/12/2026 : « elle ne se finit jamais »).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/mouvement/hauteur_tenue.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/calendrier_mois.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/compte/carte_rubriques.dart'
    show SurfaceCarte;
import 'package:rewayah_academy/features/suivi_foyer/cours_du_mois.dart';
import 'package:rewayah_academy/features/suivi_foyer/donnees_historique.dart';
import 'package:rewayah_academy/features/suivi_foyer/filtres_historique.dart';
import 'package:rewayah_academy/features/suivi_foyer/vue_suivi_foyer.dart';

import '../../router/support_routeur.dart' show stabiliser;
import '../../support/annee_de_cours.dart';
import '../../support/harnais.dart';
import '../../support/mois_de_cours.dart';
import '../../support/relecture_ratee.dart' show refusServeur;

const String _eleve = 'essai-eleve-1';

Future<FauxServiceSuivi> _monter(
  WidgetTester tester, {
  FauxServiceSuivi? suivi,
  Size taille = const Size(390, 844),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
  ValueChanged<Seance>? onSeance,
  LecteurMotif lecteur = LecteurMotif.famille,
  Widget? Function(BuildContext, CoursFini)? lecon,
  bool horsLigne = false,
  double auDessus = 0,
  MonHorloge? horloge,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final AnneeDeCours annee = AnneeDeCours();
  final FauxServiceSuivi service =
      suivi ??
      FauxServiceSuivi(
        seancesRendues: annee.seances,
        presencesRendues: annee.presences,
        pointsRendus: annee.points,
        maintenant: AnneeDeCours.maintenant,
      );
  await tester.pumpWidget(
    hote(
      Builder(
        builder: (BuildContext c) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(textScaler: TextScaler.linear(echelle)),
          child: Directionality(
            textDirection: sens,
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(height: auDessus),
                    CoursDuMois(
                      eleveId: _eleve,
                      titre: 'Ses cours',
                      maintenant: AnneeDeCours.maintenant(),
                      avantLePremier: 'Avant le premier cours',
                      onSeance: onSeance,
                      lecteur: lecteur,
                      lecon: lecon,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      surcharges: <Override>[
        sansPersonneConnectee(),
        monHorlogeProvider.overrideWith((Ref _) async {
          poserMonHorlogePourTest(horloge);
          return horloge;
        }),
        serviceSuiviProvider.overrideWithValue(service),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
        classesCourantesProvider.overrideWithValue(
          const <String, GroupSummaryVM>{},
        ),
      ],
    ),
  );
  await stabiliser(tester);
  return service;
}

/// Une seance de Yasmine a la date donnee.
Seance _seance(
  String id,
  DateTime debut, {
  StatutSeance statut = StatutSeance.terminee,
  String? classe = 'An-Nour',
}) => Seance(
  id: id,
  debut: debut,
  fin: debut.add(const Duration(hours: 1)),
  statut: statut,
  eleveId: _eleve,
  elevePrenom: 'Yasmine',
  eleveIdentifiant: 'STUD-1',
  enseignantId: 'p1',
  enseignantPrenom: 'Idriss',
  enseignantIdentifiant: 'TEACH-1',
  classeNom: classe,
);

PresenceParticipant _presence(String seance, PresenceTemps temps) =>
    PresenceParticipant(
      seanceId: seance,
      profilId: _eleve,
      role: 'student',
      prenom: 'Yasmine',
      identifiantImmuable: 'STUD-1',
      etat: temps == PresenceTemps.absente
          ? EtatPresence.absente
          : EtatPresence.sortie,
      consolide: true,
      presenceTemps: temps,
    );

FauxServiceSuivi _faux(
  List<Seance> seances, {
  List<PresenceParticipant> presences = const <PresenceParticipant>[],
  List<SeancePassee> points = const <SeancePassee>[],
}) => FauxServiceSuivi(
  seancesRendues: seances,
  presencesRendues: presences,
  pointsRendus: points,
  maintenant: AnneeDeCours.maintenant,
);

String _pastilles(WidgetTester tester) => tester
    .widgetList<StatusPill>(
      find.descendant(
        of: find.byKey(CoursDuMois.jourKey),
        matching: find.byType(StatusPill),
      ),
    )
    .map((StatusPill p) => p.libelle)
    .join(' | ');

/// Vrai quand la fleche se touche ; aux bornes, elle n'est pas rendue.
bool _fleche(WidgetTester tester, {required bool avant}) {
  final CalendrierMois c = tester.widget(find.byType(CalendrierMois));
  return (avant ? c.onPrecedent : c.onSuivant) != null;
}

void main() {
  tearDown(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    poserMonHorlogePourTest(null);
  });

  group('le mois montre', () {
    testWidgets('s ouvre sur le mois courant et son dernier cours', (
      WidgetTester tester,
    ) async {
      final FauxServiceSuivi suivi = await _monter(tester);
      expect(find.text('Décembre 2026'), findsOneWidget);
      expect(dansLeJour('vendredi 25 décembre'), findsOneWidget);
      expect(dansLeJour('09:00 - 10:00 · An-Nour · Idriss'), findsOneWidget);
      expect(_pastilles(tester), t.historique.etat.presence);
      // Le serveur n'a lu que ce mois-la.
      expect(suivi.moisLus, <CleMoisDeCours>[
        (eleveId: _eleve, annee: 2026, mois: 12),
      ]);
    });

    testWidgets('les fleches lisent un mois a la fois, du premier cours au '
        'mois courant', (WidgetTester tester) async {
      final FauxServiceSuivi suivi = await _monter(tester);
      expect(_fleche(tester, avant: false), isFalse);
      for (int mois = 11; mois >= 1; mois--) {
        await tournerLeMois(tester);
        expect(moisMontre(tester), DateTime(2026, mois));
        // Le dernier cours du mois est ouvert d'avance.
        expect(find.byKey(CoursDuMois.jourKey), findsOneWidget);
      }
      expect(suivi.lectures, 12);
      // Janvier porte le tout premier cours : rien avant.
      expect(_fleche(tester, avant: true), isFalse);
      expect(_fleche(tester, avant: false), isTrue);
      // Un mois deja lu ne se relit pas.
      await tournerLeMois(tester, avant: false);
      expect(suivi.lectures, 12);
    });

    testWidgets('chaque jour de cours a sa couleur, son signe et son mot, '
        'jamais la couleur seule', (WidgetTester tester) async {
      await _monter(tester);
      final Map<int, List<MarqueJour>> marques = tester
          .widget<CalendrierMois>(find.byType(CalendrierMois))
          .marques;
      // Decembre : lundi, mercredi et vendredi, du 2 au 25.
      expect(marques.keys.toList()..sort(), <int>[
        2, 4, 7, 9, 11, 14, 16, 18, 21, 23, 25, //
      ]);
      expect(marques[7]!.single.mot, t.pointSeance.aRenforcer);
      expect(marques[11]!.single.mot, t.historique.etat.retardSansDuree);
      expect(marques[16]!.single.mot, t.presence.absente);
      expect(marques[21]!.single.mot, t.historique.etat.annule);
      expect(marques[21]!.single.barre, isTrue);
      expect(marques[25]!.single.mot, t.historique.etat.presence);
      // Un signe par mot, aucun partage.
      final Map<IconData, String> mots = <IconData, String>{};
      for (final MarqueJour m in marques.values.expand((l) => l)) {
        expect(mots.putIfAbsent(m.signe, () => m.mot), m.mot);
      }
      expect(mots, hasLength(5));
      // Le lecteur d'ecran dit le jour et le mot.
      expect(
        find.bySemanticsLabel('lundi 7 décembre, ${t.pointSeance.aRenforcer}'),
        findsOneWidget,
      );
      // La legende compte chaque signe.
      final LegendeMois legende = tester.widget(find.byType(LegendeMois));
      expect(
        <String, int>{
          for (final (MarqueJour m, int n) in legende.signes) m.mot: n,
        },
        <String, int>{
          t.historique.etat.presence: 6,
          t.pointSeance.aRenforcer: 2,
          t.historique.etat.retardSansDuree: 1,
          t.presence.absente: 1,
          t.historique.etat.annule: 1,
        },
      );
    });
  });

  group('le jour touche', () {
    testWidgets('dit ce qui s est passe, avec la phrase du detail', (
      WidgetTester tester,
    ) async {
      final List<String> ouverts = <String>[];
      await _monter(tester, onSeance: (Seance s) => ouverts.add(s.id));

      await toucherLeJour(tester, 7);
      expect(dansLeJour('lundi 7 décembre'), findsOneWidget);
      expect(
        _pastilles(tester),
        '${t.historique.etat.presence} | ${t.pointSeance.aRenforcer}',
      );

      await toucherLeJour(tester, 11);
      expect(_pastilles(tester), 'Retard 8\u00A0min');

      await toucherLeJour(tester, 16);
      expect(_pastilles(tester), t.presence.absente);
      // Un absent n'a ni reponse ni page.
      expect(dansLeJour(t.pointSeance.aSuivi), findsNothing);

      await toucherLeJour(tester, 21);
      expect(dansLeJour(t.historique.etat.annule), findsOneWidget);
      expect(dansLeJour("L'enseignant est souffrant"), findsOneWidget);

      await tester.ensureVisible(find.text(t.historique.detailSeance));
      await tester.tap(find.text(t.historique.detailSeance));
      expect(ouverts, <String>['s-0-2026-12-21']);
    });

    testWidgets('deux cours le meme jour : les deux, le plus recent d abord, '
        'la couleur du plus utile', (WidgetTester tester) async {
      await _monter(
        tester,
        suivi: _faux(
          <Seance>[
            _seance('matin', DateTime(2026, 12, 9, 9)),
            _seance('soir', DateTime(2026, 12, 9, 18), classe: 'Al-Fajr'),
          ],
          presences: <PresenceParticipant>[
            _presence('matin', PresenceTemps.absente),
            _presence('soir', PresenceTemps.presente),
          ],
        ),
      );
      final List<MarqueJour> jour = tester
          .widget<CalendrierMois>(find.byType(CalendrierMois))
          .marques[9]!;
      expect(jour.map((MarqueJour m) => m.mot), <String>[
        t.presence.absente,
        t.historique.etat.presence,
      ]);
      expect(jour.first.ton, TonEtat.alerte);
      expect(
        tester.getTopLeft(coursOuvert('soir')).dy,
        lessThan(tester.getTopLeft(coursOuvert('matin')).dy),
      );
      // Un enfant a deux classes : chaque cours dit la sienne.
      expect(dansLeJour('09:00 - 10:00 · An-Nour · Idriss'), findsOneWidget);
      expect(dansLeJour('18:00 - 19:00 · Al-Fajr · Idriss'), findsOneWidget);
    });

    testWidgets('une classe inconnue n est jamais devinee', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        suivi: _faux(<Seance>[
          _seance('s', DateTime(2026, 12, 9, 9), classe: null),
        ]),
      );
      expect(dansLeJour('09:00 - 10:00 · Idriss'), findsOneWidget);
    });

    for (final (PresenceTemps temps, PresencePoint presence)
        in <(PresenceTemps, PresencePoint)>[
          (PresenceTemps.presente, PresencePoint.presente),
          (PresenceTemps.absente, PresencePoint.absente),
        ]) {
      testWidgets('ce que l enseignant a ecrit a la classe se lit en entier '
          'dans une feuille, ${temps.name}', (WidgetTester tester) async {
        final bool absent = temps == PresenceTemps.absente;
        await _monter(
          tester,
          suivi: _faux(
            <Seance>[_seance('s', DateTime(2026, 12, 9, 9))],
            presences: <PresenceParticipant>[_presence('s', temps)],
            points: <SeancePassee>[
              SeancePassee(
                seanceId: 's',
                debut: DateTime(2026, 12, 9, 9),
                presence: presence,
                reponse: absent ? null : ReponsePoint.aSuivi,
                pageArret: 14,
                phrases: const <String>['Relisez la page 13.', 'Bravo à tous.'],
              ),
            ],
          ),
        );
        // Un absent lit ou la classe s'est arretee, jamais « A suivi ».
        expect(dansLeJour("La classe s'est arrêtée page 14"), findsOneWidget);
        expect(
          dansLeJour(t.pointSeance.aSuivi),
          absent ? findsNothing : findsOneWidget,
        );
        expect(texteNu('Relisez la page 13.'), findsNothing);
        await tester.tap(find.text(t.historiqueSeances.ecritClasse(n: 2)));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);
        expect(texteNu('Relisez la page 13.'), findsOneWidget);
        expect(texteNu('Bravo à tous.'), findsOneWidget);
      });
    }

    testWidgets('le compte d un enfant de 6 a 9 ans : la presence, jamais le '
        'point', (WidgetTester tester) async {
      // Le serveur ne lui rend aucun point.
      final AnneeDeCours annee = AnneeDeCours();
      await _monter(
        tester,
        suivi: FauxServiceSuivi(
          seancesRendues: annee.seances,
          presencesRendues: annee.presences,
          maintenant: AnneeDeCours.maintenant,
        ),
      );
      await toucherLeJour(tester, 7);
      expect(_pastilles(tester), t.historique.etat.presence);
      expect(find.text(t.pointSeance.aRenforcer), findsNothing);
      expect(find.textContaining(t.pointSeance.aSuivi), findsNothing);
      expect(find.text(t.historique.detailSeance), findsNothing);
    });

    testWidgets('la lecon du cahier par eleve se posera ici', (
      WidgetTester tester,
    ) async {
      final List<String> demandes = <String>[];
      await _monter(
        tester,
        lecon: (BuildContext _, CoursFini c) {
          demandes.add(c.seance.id);
          return const Text('la leçon coloriée');
        },
      );
      expect(dansLeJour('la leçon coloriée'), findsOneWidget);
      expect(demandes.toSet(), <String>{'s-0-2026-12-25'});
    });

    testWidgets('au telephone, il vient sous les yeux au toucher', (
      WidgetTester tester,
    ) async {
      await _monter(tester, auDessus: 400);
      expect(
        tester.getBottomLeft(find.byKey(CoursDuMois.jourKey)).dy,
        greaterThan(844),
      );
      await tester.tap(find.byKey(CalendrierMois.cleJour(7)));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.byKey(CoursDuMois.jourKey)).dy,
        lessThanOrEqualTo(844),
      );
      // Le jour touche reste en vue, lui aussi.
      expect(
        tester.getTopLeft(find.byKey(CalendrierMois.cleJour(7))).dy,
        greaterThanOrEqualTo(0),
      );
    });

    testWidgets('des qu il y a la place, il se pose a cote du mois', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(820, 900));
      expect(
        tester.getTopLeft(find.byKey(CoursDuMois.jourKey)).dx,
        greaterThan(tester.getBottomRight(find.byType(CalendrierMois)).dx),
      );
    });
  });

  group('les etats', () {
    testWidgets('un mois sans cours : la phrase et le chemin vers le dernier', (
      WidgetTester tester,
    ) async {
      final FauxServiceSuivi suivi = await _monter(
        tester,
        suivi: _faux(<Seance>[
          _seance('ancien', DateTime(2026, 9, 14, 18)),
          _seance('dernier', DateTime(2026, 9, 28, 18)),
        ]),
      );
      expect(
        find.text(t.historique.mois.vide(mois: 'décembre 2026')),
        findsOneWidget,
      );
      expect(find.byType(LegendeMois), findsNothing);
      await tester.tap(
        find.text(t.historique.mois.dernier(date: 'lundi 28 septembre')),
      );
      await stabiliser(tester);
      expect(moisMontre(tester), DateTime(2026, 9));
      expect(coursOuvert('dernier'), findsOneWidget);
      expect(suivi.moisLus.map((CleMoisDeCours m) => m.mois), <int>[12, 9]);
    });

    testWidgets('aucun cours encore : sa phrase, aucune fleche', (
      WidgetTester tester,
    ) async {
      await _monter(tester, suivi: _faux(<Seance>[]));
      expect(find.text('Avant le premier cours'), findsOneWidget);
      expect(_fleche(tester, avant: true), isFalse);
      expect(_fleche(tester, avant: false), isFalse);
    });

    testWidgets('chargement : la grille est deja la, seul le jour attend', (
      WidgetTester tester,
    ) async {
      final AnneeDeCours annee = AnneeDeCours();
      await _monter(
        tester,
        suivi: FauxServiceSuivi(
          seancesRendues: annee.seances,
          presencesRendues: annee.presences,
          maintenant: AnneeDeCours.maintenant,
        )..delai = const Duration(seconds: 2),
      );
      expect(find.text('Décembre 2026'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.byType(Skeleton), findsWidgets);
      await tester.pump(const Duration(seconds: 3));
      await stabiliser(tester);
      expect(find.byType(Skeleton), findsNothing);
      expect(coursOuvert('s-0-2026-12-25'), findsOneWidget);
    });

    testWidgets('echec : Reessayer relit ce mois, les fleches restent', (
      WidgetTester tester,
    ) async {
      final FauxServiceSuivi suivi = await _monter(tester);
      suivi.erreurAJeter = StateError('serveur');
      await tournerLeMois(tester);
      expect(find.text(t.historique.mois.echec), findsOneWidget);
      expect(find.text('Novembre 2026'), findsOneWidget);
      expect(_fleche(tester, avant: true), isTrue);
      suivi.erreurAJeter = null;
      await tester.tap(find.text(t.commun.etats.actions.reessayer));
      await stabiliser(tester);
      expect(find.text(t.historique.mois.echec), findsNothing);
      expect(find.byKey(CoursDuMois.jourKey), findsOneWidget);
    });

    testWidgets('relecture en panne : le mois et ses signes restent ; refus : '
        'ils partent, et Reessayer les rend', (WidgetTester tester) async {
      final FauxServiceSuivi suivi = await _monter(tester);
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byType(CoursDuMois)),
      );
      Future<void> relireAvec(Object? erreur) async {
        suivi.erreurAJeter = erreur;
        conteneur.invalidate(moisDeCoursProvider);
        await stabiliser(tester);
      }

      bool signes() => tester
          .widget<CalendrierMois>(find.byType(CalendrierMois))
          .marques
          .isNotEmpty;
      final Finder cours = coursOuvert('s-0-2026-12-25');
      final Finder echec = find.text(t.historique.mois.echec);

      expect(cours, findsOneWidget);
      expect(signes(), isTrue);
      await relireAvec(TimeoutException('reseau'));
      expect(cours, findsOneWidget);
      expect(signes(), isTrue);
      expect(echec, findsNothing);

      await relireAvec(refusServeur);
      expect(echec, findsOneWidget);
      expect(cours, findsNothing);
      expect(signes(), isFalse);
      expect(find.byType(LegendeMois), findsNothing);

      suivi.erreurAJeter = null;
      await tester.tap(find.text(t.commun.etats.actions.reessayer));
      await stabiliser(tester);
      expect(cours, findsOneWidget);
      expect(signes(), isTrue);
      expect(echec, findsNothing);
    });

    testWidgets(
      'hors ligne : un mois jamais lu le dit, un mois deja lu reste',
      (WidgetTester tester) async {
        final FauxServiceSuivi suivi = await _monter(tester, horsLigne: true);
        expect(coursOuvert('s-0-2026-12-25'), findsOneWidget);
        suivi.erreurAJeter = StateError('reseau');
        await tournerLeMois(tester);
        expect(find.text(t.historique.mois.echec), findsOneWidget);
        expect(find.text(t.commun.etats.echecServeur.titre), findsNothing);
        await tournerLeMois(tester, avant: false);
        expect(coursOuvert('s-0-2026-12-25'), findsOneWidget);
      },
    );
  });

  group('la hauteur', () {
    /// La carte entiere, jour touche compris.
    double hauteur(WidgetTester tester) =>
        tester.getSize(find.byType(SurfaceCarte)).height;

    testWidgets('un an de cours tient sur un ecran de telephone, comme un seul '
        'cours', (WidgetTester tester) async {
      await _monter(tester);
      double plusHaut = hauteur(tester);
      for (int mois = 11; mois >= 1; mois--) {
        await tournerLeMois(tester);
        if (hauteur(tester) > plusHaut) plusHaut = hauteur(tester);
      }
      expect(plusHaut, lessThan(844));
    });

    testWidgets('elle ne depend pas du nombre de cours', (
      WidgetTester tester,
    ) async {
      final AnneeDeCours annee = AnneeDeCours();
      Future<double> avec(int cours) async {
        final List<Seance> siennes = <Seance>[
          for (final Seance s in annee.seances)
            if (s.eleveId == _eleve) s,
        ];
        await tester.pumpWidget(const SizedBox());
        await _monter(
          tester,
          suivi: FauxServiceSuivi(
            seancesRendues: siennes.take(cours).toList(),
            presencesRendues: annee.presences,
            pointsRendus: annee.points,
            maintenant: AnneeDeCours.maintenant,
          ),
        );
        return hauteur(tester);
      }

      // Les onze cours de decembre, puis l'annee entiere.
      expect(await avec(500), await avec(11));
    });

    testWidgets('320 px, texte x2, arabe : rien ne deborde, chaque jour se '
        'touche', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        taille: const Size(320, 844),
        echelle: 2,
        sens: TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
      final Finder jour = find.byKey(CalendrierMois.cleJour(25));
      expect(tester.getSize(jour).height, greaterThanOrEqualTo(48));
      // La semaine se lit de droite a gauche : le lundi 21 est a droite du
      // vendredi 25.
      expect(
        tester.getCenter(find.byKey(CalendrierMois.cleJour(21))).dx,
        greaterThan(tester.getCenter(jour).dx),
      );
      // Deux chiffres voisins ne se lisent pas comme un seul nombre.
      for (final (int un, int suivant) in <(int, int)>[(12, 13), (30, 31)]) {
        expect(
          tester.getRect(find.text('$un')).left -
              tester.getRect(find.text('$suivant')).right,
          greaterThanOrEqualTo(8),
        );
      }
      await toucherLeJour(tester, 21);
      expect(tester.takeException(), isNull);
    });
  });

  group('rien ne saute', () {
    testWidgets('pendant la lecture d un autre mois, la legende et le jour '
        'touche gardent leur place', (WidgetTester tester) async {
      final FauxServiceSuivi suivi = await _monter(tester);
      // De la grille au jour touche, et du jour touche au bas de la carte.
      (double, double) sousLaGrille() {
        final double grille = tester
            .getBottomLeft(find.byType(CalendrierMois))
            .dy;
        return (
          tester.getTopLeft(find.byType(Divider)).dy - grille,
          tester.getBottomLeft(find.byType(CoursDuMois)).dy - grille,
        );
      }

      final (double, double) avant = sousLaGrille();
      suivi.delai = const Duration(seconds: 2);
      await tester.tap(find.byKey(const ValueKey<String>('nav-precedent')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Novembre 2026'), findsOneWidget);
      expect(find.byType(Skeleton), findsWidgets);
      expect(sousLaGrille(), avant);
      // Les nombres de decembre ne se lisent pas sous « Novembre ».
      expect(find.byType(LegendeMois), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await stabiliser(tester);
      expect(find.byType(LegendeMois), findsOneWidget);
    });

    testWidgets('a la premiere lecture, la legende a deja sa ligne', (
      WidgetTester tester,
    ) async {
      final AnneeDeCours annee = AnneeDeCours();
      await _monter(
        tester,
        taille: const Size(820, 900),
        suivi: FauxServiceSuivi(
          seancesRendues: annee.seances.where((Seance s) {
            return s.eleveId == _eleve && s.debut.month != 12;
          }).toList()..add(_seance('seul', DateTime(2026, 12, 9, 9))),
          presencesRendues: <PresenceParticipant>[
            _presence('seul', PresenceTemps.presente),
          ],
          maintenant: AnneeDeCours.maintenant,
        )..delai = const Duration(seconds: 2),
      );
      double carte() => tester.getSize(find.byType(CalendrierMois)).height;
      double place() =>
          tester.getSize(find.byKey(CoursDuMois.legendeKey)).height;
      final (double, double) avant = (carte(), place());
      expect(find.byType(LegendeMois), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await stabiliser(tester);
      expect(find.byType(LegendeMois), findsOneWidget);
      expect((carte(), place()), avant);
    });

    testWidgets('au bas de la page, la fleche reste sous le doigt de mois en '
        'mois', (WidgetTester tester) async {
      await _monter(tester, auDessus: 500);
      final Finder fleche = find.byKey(const ValueKey<String>('nav-precedent'));
      final ScrollableState page = tester.state(find.byType(Scrollable).first);
      page.position.jumpTo(page.position.maxScrollExtent);
      await tester.pump();
      final double sousLeDoigt = tester.getCenter(fleche).dy;
      for (int mois = 11; mois >= 2; mois--) {
        await tester.tapAt(Offset(tester.getCenter(fleche).dx, sousLeDoigt));
        await stabiliser(tester);
        expect(moisMontre(tester), DateTime(2026, mois));
        expect(tester.getCenter(fleche).dy, sousLeDoigt, reason: '$mois');
      }
    });

    testWidgets('d un jour tres haut a un mois sans cours : la fleche ne bouge '
        'pas, et la page rend sa hauteur', (WidgetTester tester) async {
      // Trois cours le meme jour, chacun avec 400 points de plus (une longue
      // raison depliee), puis novembre sans aucun cours.
      await _monter(
        tester,
        auDessus: 500,
        lecon: (_, _) => const SizedBox(height: 400),
        suivi: _faux(<Seance>[
          _seance('octobre', DateTime(2026, 10, 7, 9)),
          for (final int heure in <int>[9, 14, 18])
            _seance('a$heure', DateTime(2026, 12, 9, heure)),
        ]),
      );
      final Finder fleche = find.byKey(const ValueKey<String>('nav-precedent'));
      final ScrollPosition page = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      double vide() =>
          tester.getSize(find.byType(HauteurUtile)).height -
          (tester.renderObject(
            find.byType(HauteurUtile),
          ) as RenduHauteurUtile).child!.size.height;
      page.jumpTo(tester.getCenter(fleche).dy - 150);
      await tester.pump();
      final double ici = page.pixels;
      final double avant = page.maxScrollExtent;
      expect(vide(), 0);

      await tester.tap(fleche);
      await stabiliser(tester);
      expect(moisMontre(tester), DateTime(2026, 11));
      expect(tester.getCenter(fleche).dy, 150);
      expect(page.pixels, ici);
      // Pas un point de plus que ce qui tient la fleche : la page finit ici.
      expect(page.maxScrollExtent, ici);
      expect(avant - ici, greaterThan(1000));

      // Le doigt remonte la page, puis se leve : le vide part avec lui.
      await tester.drag(find.byType(CoursDuMois), const Offset(0, 120));
      await stabiliser(tester);
      expect(page.maxScrollExtent, page.pixels);
      expect(page.pixels, lessThan(ici));
      await tester.drag(find.byType(CoursDuMois), const Offset(0, 600));
      await stabiliser(tester);
      expect(page.pixels, 0);
      expect(vide(), 0);
    });
  });

  group('le doigt', () {
    /// La case du [jour] : 48 points de haut, et moins de 48 de large sur un
    /// petit telephone.
    Rect place(WidgetTester tester, int jour) =>
        tester.getRect(find.byKey(CalendrierMois.cleJour(jour)));

    for (final TextDirection sens in TextDirection.values) {
      testWidgets('320 px, ${sens.name} : un jour se touche sur 48 points, son '
          'dessin ne change pas', (WidgetTester tester) async {
        await _monter(tester, taille: const Size(320, 844), sens: sens);
        final double largeur = place(tester, 9).width;
        expect(largeur, closeTo(272 / 7, 0.01));
        // Le milieu de la semaine, le premier et le dernier jour de la grille.
        for (final int jour in <int>[9, 7, 11]) {
          final Rect r = place(tester, jour);
          expect(r.height, greaterThanOrEqualTo(48));
          // Dans la grille (de 24 a 296) : au bord, la zone va d'un seul cote.
          final double gauche = (r.center.dx - 23.5).clamp(24.5, 248.5);
          for (final double x in <double>[gauche, gauche + 47]) {
            await toucherLeJour(tester, 2);
            expect(dansLeJour('mercredi 2 décembre'), findsOneWidget);
            await tester.tapAt(Offset(x, place(tester, jour).center.dy));
            await stabiliser(tester);
            expect(
              dansLeJour(' $jour décembre'),
              findsOneWidget,
              reason: '$jour touche a $x (case $r)',
            );
          }
        }
      });
    }

    testWidgets('entre deux jours de cours voisins, chacun garde sa case', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        taille: const Size(320, 844),
        suivi: _faux(<Seance>[
          _seance('mardi', DateTime(2026, 12, 8, 9)),
          _seance('mercredi', DateTime(2026, 12, 9, 9)),
        ]),
      );
      final Rect mardi = place(tester, 8);
      final Rect mercredi = place(tester, 9);
      expect(mardi.right, closeTo(mercredi.left, 0.01));
      await tester.tapAt(mardi.centerRight.translate(-1, 0));
      await stabiliser(tester);
      expect(coursOuvert('mardi'), findsOneWidget);
      await tester.tapAt(mercredi.centerLeft.translate(1, 0));
      await stabiliser(tester);
      expect(coursOuvert('mercredi'), findsOneWidget);
    });

    testWidgets('un jour sans cours ne s ouvre pas', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(320, 844));
      await tester.tapAt(tester.getCenter(find.text('8')));
      await stabiliser(tester);
      expect(dansLeJour('vendredi 25 décembre'), findsOneWidget);
    });
  });

  group('l heure', () {
    testWidgets('celle de cet appareil : la carte le dit, a tous', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      expect(find.text(t.historique.fuseauListe), findsOneWidget);
    });

    testWidgets('celle de sa ville : rien a dire', (WidgetTester tester) async {
      await _monter(
        tester,
        horloge: MonHorloge(
          maintenantServeur: AnneeDeCours.maintenant().toUtc(),
          moi: const FuseauVu(
            fuseau: 'Europe/Paris',
            decalage: Duration(hours: 1),
          ),
        ),
      );
      expect(find.text(t.historique.fuseauListe), findsNothing);
    });
  });

  test('la famille d un jour : « À renforcer » d abord, puis la presence', () {
    CoursFini cours({ReponsePoint? reponse, StatutSeance? statut}) => CoursFini(
      seance: _seance(
        's',
        DateTime(2026, 12, 9, 9),
        statut: statut ?? StatutSeance.terminee,
      ),
      presence: _presence('s', PresenceTemps.presente),
      point: reponse == null
          ? null
          : SeancePassee(
              seanceId: 's',
              debut: DateTime(2026, 12, 9, 9),
              presence: PresencePoint.presente,
              reponse: reponse,
            ),
    );
    FamilleJour de(CoursFini c) => FamilleJour.de(
      c,
      statutDe(LigneSuivi.depuis(c, maintenant: AnneeDeCours.maintenant())),
    );
    expect(de(cours()), FamilleJour.presence);
    expect(de(cours(reponse: ReponsePoint.aSuivi)), FamilleJour.presence);
    expect(de(cours(reponse: ReponsePoint.acquis)), FamilleJour.presence);
    expect(de(cours(reponse: ReponsePoint.aRenforcer)), FamilleJour.aRenforcer);
    expect(
      de(cours(statut: StatutSeance.enseignantAbsent)),
      FamilleJour.sansCours,
    );
  });
}
