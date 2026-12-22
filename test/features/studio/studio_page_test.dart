// Le Studio (22/12/2026), par le vrai routeur : une personne invitee arrive sur
// une chose a faire, repond en trois choix, voit que c'est fait et passe a la
// suite ; la direction confie, relit et repond. La couleur de l'espace change.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/gestes_candidature.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/studio/modeles_studio.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/admin_candidature/feuille_geste.dart';
import 'package:rewayah_academy/features/studio/a_faire_page.dart';
import 'package:rewayah_academy/features/studio/aides_studio.dart';
import 'package:rewayah_academy/features/studio/bienvenue_studio.dart';
import 'package:rewayah_academy/features/studio/libelles_studio.dart';
import 'package:rewayah_academy/features/studio/suivi_studio_page.dart';
import 'package:rewayah_academy/features/studio/tache_page.dart';

import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../fixtures/studio/faux_studio.dart';
import '../../router/support_routeur.dart' show lieu;

FauxCandidaturesDirection _candidatures(FauxStudio studio) =>
    FauxCandidaturesDirection(
      details: dossiersStudio(),
      capacitesRendues: capacitesGestes,
      effetGeste: (DemandeGeste d, avant) {
        studio.repondu(d.candidatureId, ReponseStudio.accepter);
        return avant;
      },
    );

Color _fond(WidgetTester tester, Finder f) =>
    AppPalette.of(tester.element(f)).surfaceCanvas.background;

Future<void> _toucher(WidgetTester tester, Finder f) async {
  // Au milieu : l'en-tete fixe du telephone couvre le haut.
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('la personne invitee arrive sur la premiere chose a faire', (
    WidgetTester tester,
  ) async {
    final GoRouter r = await monterStudio(
      tester,
      Routes.admin,
      studio: FauxStudio(),
    );
    expect(lieu(r), Routes.adminStudio);
    expect(find.text(t.studio.mission.etudierHommes), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(AFairePage.cleMaintenant),
        matching: find.text(libelleTache(tachesStudio().first)),
      ),
      findsOneWidget,
    );
    expect(find.byKey(AFairePage.cleTache(referenceStudio(1))), findsOneWidget);
    // Trois a la suite, les autres derriere un lien.
    expect(find.byKey(AFairePage.cleTache(referenceStudio(4))), findsNothing);
    await _toucher(tester, find.text(t.studio.autres(n: 2)));
    expect(find.byKey(AFairePage.cleTache(referenceStudio(4))), findsOneWidget);
  });

  testWidgets('accepter : le geste du dossier part, « C est fait », puis la '
      'tache suivante', (WidgetTester tester) async {
    final FauxStudio studio = FauxStudio();
    final FauxCandidaturesDirection c = _candidatures(studio);
    final GoRouter r = await monterStudio(
      tester,
      Routes.adminStudio,
      studio: studio,
      candidatures: c,
    );
    await _toucher(tester, find.byKey(AFairePage.cleOuvrir));
    expect(lieu(r), Routes.studioTachePour(referenceStudio(0)));

    // Sans reponse, le bouton le dit au lieu de ne rien faire.
    await _toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
    expect(find.text(t.studio.avis.manque), findsOneWidget);
    expect(c.appelsGeste, isEmpty);

    await _toucher(
      tester,
      find.byKey(TacheStudioPage.cleReponse(ReponseStudio.accepter)),
    );
    await _toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
    expect(c.appelsGeste.single.demande.candidatureId, 's1');
    expect(find.text(t.studio.fait.titre), findsOneWidget);
    expect(find.text(t.studio.fait.sur(fait: 1, objectif: 5)), findsOneWidget);

    await _toucher(tester, find.byKey(TacheStudioPage.cleContinuer));
    expect(lieu(r), Routes.studioTachePour(referenceStudio(1)));
    expect(find.text('Ibrahim Traoré'), findsWidgets);
  });

  testWidgets('laisser la direction decider : le mot part avec', (
    WidgetTester tester,
  ) async {
    final FauxStudio studio = FauxStudio();
    await monterStudio(
      tester,
      Routes.studioTachePour(referenceStudio(0)),
      studio: studio,
    );
    await _toucher(
      tester,
      find.byKey(TacheStudioPage.cleReponse(ReponseStudio.laisser)),
    );
    await tester.enterText(find.byType(TextField).last, 'Je le connais.');
    await tester.pumpAndSettle();
    await _toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
    expect(studio.appels, <String>['laisser s1 Je le connais.']);
    expect(find.text(t.studio.fait.titre), findsOneWidget);
  });

  testWidgets('demander une precision ouvre la feuille du dossier', (
    WidgetTester tester,
  ) async {
    await monterStudio(
      tester,
      Routes.studioTachePour(referenceStudio(0)),
      studio: FauxStudio(),
    );
    await _toucher(
      tester,
      find.byKey(TacheStudioPage.cleReponse(ReponseStudio.precision)),
    );
    await _toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
    expect(find.byType(FeuilleGeste), findsOneWidget);
  });

  testWidgets('un refus du serveur : la phrase reste, rien n est dit fait', (
    WidgetTester tester,
  ) async {
    final FauxStudio studio = FauxStudio();
    final FauxCandidaturesDirection c = FauxCandidaturesDirection(
      details: dossiersStudio(),
      capacitesRendues: capacitesGestes,
      erreurGeste: (DemandeGeste _, int _) => const GesteNonConfirme(),
    );
    await monterStudio(
      tester,
      Routes.studioTachePour(referenceStudio(0)),
      studio: studio,
      candidatures: c,
    );
    await _toucher(
      tester,
      find.byKey(TacheStudioPage.cleReponse(ReponseStudio.accepter)),
    );
    await _toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
    expect(find.text(t.studio.dossier.echec), findsOneWidget);
    expect(find.text(t.studio.fait.titre), findsNothing);
    // Le second essai rejoue la meme cle : rien ne part deux fois.
    await _toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
    expect(
      c.appelsGeste.map((AppelGeste a) => a.demande.cleIdempotence).toSet(),
      hasLength(1),
    );
  });

  testWidgets('une tache deja faite ailleurs le dit', (
    WidgetTester tester,
  ) async {
    final GoRouter r = await monterStudio(
      tester,
      Routes.studioTachePour('CAND-ABSENT'),
      studio: FauxStudio(),
    );
    expect(find.text(t.studio.dossier.plusLa), findsOneWidget);
    await _toucher(tester, find.text(t.studio.retour.revenir));
    expect(lieu(r), Routes.adminStudio);
  });

  testWidgets('la direction demande de reprendre : la tache passe devant avec '
      'sa raison', (WidgetTester tester) async {
    final FauxStudio studio = FauxStudio(taches: tachesStudio(reprendre: true));
    await monterStudio(tester, Routes.adminStudio, studio: studio);
    final String raison = studio.taches.first.raison!;
    expect(
      find.descendant(
        of: find.byKey(AFairePage.cleMaintenant),
        matching: find.text(raison),
      ),
      findsOneWidget,
    );
    await _toucher(tester, find.byKey(AFairePage.cleOuvrir));
    expect(find.text(raison), findsOneWidget);
  });

  testWidgets('plus rien a faire : la journee est resumee', (
    WidgetTester tester,
  ) async {
    await monterStudio(
      tester,
      Routes.adminStudio,
      studio: FauxStudio(
        taches: const <TacheStudio>[],
        jour: 5,
        semaine: 9,
        reponses: const <ReponseStudio, int>{
          ReponseStudio.accepter: 4,
          ReponseStudio.laisser: 1,
        },
      ),
    );
    expect(
      find.text(t.studio.toutFait.titreNom(prenom: 'Karim')),
      findsOneWidget,
    );
    expect(find.text(t.studio.toutFait.accepter(n: 4)), findsOneWidget);
    expect(find.byKey(AFairePage.cleMaintenant), findsNothing);
  });

  testWidgets('la premiere arrivee ne se montre qu une fois et mene a la '
      'premiere tache', (WidgetTester tester) async {
    final FauxVusStudio vus = FauxVusStudio(const <String>{
      vuGuideStudio,
      vuGrilleStudio,
    });
    final GoRouter r = await monterStudio(
      tester,
      Routes.adminStudio,
      studio: FauxStudio(),
      vus: vus,
    );
    expect(
      find.text(t.studio.bienvenue.titre(prenom: 'Karim')),
      findsOneWidget,
    );
    await _toucher(
      tester,
      find.byKey(const ValueKey<String>('studio-premier-pas')),
    );
    expect(vus.cles, contains(vuBienvenueStudio));
    expect(lieu(r), Routes.studioTachePour(referenceStudio(0)));
  });

  testWidgets('sans mission : une phrase et rien d autre', (
    WidgetTester tester,
  ) async {
    await monterStudio(
      tester,
      Routes.adminStudio,
      studio: FauxStudio(
        travaux: const <TravailStudio>[],
        taches: const <TacheStudio>[],
      ),
    );
    expect(find.text(t.studio.mission.aucune), findsWidgets);
    expect(find.byKey(AFairePage.cleMaintenant), findsNothing);
  });

  testWidgets('les aides : celles de l application, puis celles de la '
      'direction, ouvertes dans un onglet', (WidgetTester tester) async {
    final List<Uri> ouverts = <Uri>[];
    await monterStudio(
      tester,
      Routes.adminStudioRessources,
      studio: FauxStudio(
        aides: const <RessourceStudio>[
          RessourceStudio(
            id: 'r1',
            nature: NatureRessource.video,
            titre: 'Un entretien réussi',
            adresse: 'https://exemple.org/video',
            minutes: 8,
          ),
        ],
      ),
      autres: <Override>[
        ouvreurOngletProvider.overrideWithValue((Uri lien) async {
          ouverts.add(lien);
          return true;
        }),
      ],
    );
    expect(find.text(titreAide(AideEcrite.guide)), findsOneWidget);
    await _toucher(tester, find.text('Un entretien réussi'));
    expect(ouverts, <Uri>[Uri.parse('https://exemple.org/video')]);
  });

  group('la teinte de l espace', () {
    testWidgets('le Studio n a pas le fond de l espace enseignant', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monterStudio(
        tester,
        Routes.enseignantJournee,
        studio: FauxStudio(),
      );
      final Color enseignant = _fond(tester, find.byType(Scaffold).last);
      r.go(Routes.adminStudio);
      await tester.pumpAndSettle();
      final Color auStudio = _fond(tester, find.byType(AFairePage));
      expect(auStudio, isNot(enseignant));
      // Un dossier ouvert depuis le Studio garde la teinte du Studio.
      r.go(Routes.adminPersonnesCandidaturePour(referenceStudio(0)));
      await tester.pumpAndSettle();
      expect(_fond(tester, find.byType(Scaffold).last), auStudio);
    });

    testWidgets('un adulte voit la difference entre sa famille et son espace '
        'eleve', (WidgetTester tester) async {
      final GoRouter r = await monterStudio(
        tester,
        Routes.tuteurFoyer,
        studio: FauxStudio(),
        session: sessionAdulte,
        autres: surchargesAdulte(),
      );
      final Color famille = _fond(tester, find.byType(Scaffold).last);
      expect(famille, AppPalette.claire().surfaceCanvas.background);
      r.go(Routes.eleve);
      await tester.pumpAndSettle();
      expect(
        _fond(tester, find.byType(Scaffold).last),
        AppPalette.claire()
            .pourEspace(TeinteEspace.eleve)
            .surfaceCanvas
            .background,
      );
    });

    testWidgets('la direction garde sa couleur, meme sur la page du Studio', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monterStudio(
        tester,
        RoutesGestionEleves.studio,
        studio: FauxStudio(),
        direction: true,
        taille: const Size(1280, 800),
      );
      expect(lieu(r), RoutesGestionEleves.studio);
      expect(
        _fond(tester, find.byType(SuiviStudioPage)),
        AppPalette.claire().surfaceCanvas.background,
      );
    });
  });

  group('la direction', () {
    final SuiviStudio suivi = SuiviStudio(
      personnes: const <PersonneStudio>[
        PersonneStudio(
          profilId: 'p-1',
          nom: 'Karim Benali',
          travail: TravailStudio.etudier,
          jour: 3,
          semaine: 11,
          objectif: ObjectifStudio(jour: 5, semaine: 20),
        ),
      ],
      aRelire: <DecisionARelire>[
        for (final (int i, (String, String) c) in candidatsStudio.indexed.take(
          2,
        ))
          DecisionARelire(
            evenementId: 40 + i,
            nom: 'Karim Benali',
            reference: referenceStudio(i),
            candidat: c.$2,
            reponse: ReponseStudio.accepter,
          ),
      ],
    );

    testWidgets('son compte n entre pas dans l accueil d une personne '
        'invitee', (WidgetTester tester) async {
      final GoRouter r = await monterStudio(
        tester,
        Routes.adminStudio,
        studio: FauxStudio(suivi: suivi),
        direction: true,
      );
      expect(lieu(r), RoutesGestionEleves.studio);
      expect(find.text(t.studio.direction.chacun), findsOneWidget);
    });

    testWidgets('bien fait, puis a reprendre avec une raison', (
      WidgetTester tester,
    ) async {
      final FauxStudio studio = FauxStudio(suivi: suivi);
      await monterStudio(
        tester,
        RoutesGestionEleves.studio,
        studio: studio,
        direction: true,
      );
      await _toucher(tester, find.byKey(SuiviStudioPage.cleBien));
      expect(studio.appels, <String>['repondre 40 bien null']);
      await _toucher(tester, find.byKey(SuiviStudioPage.cleReprendre));
      await tester.enterText(find.byType(TextField).last, 'Récitation coupée.');
      await tester.pumpAndSettle();
      await _toucher(tester, find.text(t.studio.direction.envoyer));
      expect(studio.appels.last, 'repondre 41 reprendre Récitation coupée.');
      expect(find.text(t.studio.direction.aRelireVide), findsOneWidget);
    });

    testWidgets('confier en trois choix', (WidgetTester tester) async {
      final FauxStudio studio = FauxStudio();
      await monterStudio(
        tester,
        RoutesGestionEleves.studio,
        studio: studio,
        direction: true,
      );
      await _toucher(tester, find.byKey(SuiviStudioPage.cleConfier));
      await _toucher(tester, find.text('Salif Camara'));
      await _toucher(tester, find.text(t.studio.confier.planifier));
      expect(
        find.text(
          t.studio.confier.resumePlanifier(
            nom: 'Salif Camara',
            jour: 5,
            semaine: 20,
          ),
        ),
        findsOneWidget,
      );
      await _toucher(tester, find.text(t.studio.confier.bouton));
      expect(studio.appels, <String>['confier p-2 planifier 5 20']);
      expect(
        find.text(t.studio.confier.fait(nom: 'Salif Camara')),
        findsOneWidget,
      );
    });

    testWidgets('ajouter un lien, le retirer', (WidgetTester tester) async {
      final FauxStudio studio = FauxStudio();
      await monterStudio(
        tester,
        RoutesGestionEleves.studio,
        studio: studio,
        direction: true,
      );
      await _toucher(tester, find.byKey(SuiviStudioPage.cleAjouter));
      final Finder champs = find.byType(TextField);
      await tester.enterText(champs.at(0), 'Un entretien réussi');
      await tester.enterText(champs.at(1), 'http://exemple.org');
      await tester.pumpAndSettle();
      final Finder envoyer = find.text(t.studio.ajout.enregistrer).last;
      await _toucher(tester, envoyer);
      expect(find.text(t.studio.ajout.refus), findsOneWidget);
      await tester.enterText(champs.at(1), 'https://exemple.org/v');
      await tester.pumpAndSettle();
      await _toucher(tester, envoyer);
      expect(studio.appels, <String>[
        'ajouter video Un entretien réussi https://exemple.org/v',
      ]);
      await _toucher(tester, find.text(t.studio.ajout.retirer));
      expect(studio.appels.last, 'retirer r1');
    });
  });

  testWidgets('sans mission, un enseignant n entre pas au Studio', (
    WidgetTester tester,
  ) async {
    final GoRouter r = await monterStudio(
      tester,
      Routes.adminStudio,
      studio: FauxStudio(),
      capacites: CapacitesDirection.aucune,
    );
    expect(lieu(r), Routes.enseignantJournee);
  });
}
