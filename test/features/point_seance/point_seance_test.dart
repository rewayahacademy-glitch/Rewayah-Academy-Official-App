// La page du point de fin de seance, l'historique des seances, la liste « A
// terminer » et le versement du mois en attente du point (P7 du guide), sur le
// VRAI routeur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart'
    show avisEphemereProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/phrase_point_envoye.dart';
import 'package:rewayah_academy/core/point_seance/point_seance_supabase.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart'
    show heureChezMoi;
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/point_seance/historique_seances.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../router/support_routeur.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../historique/support_historique.dart';
import 'faux_point_seance.dart';

List<Override> _avec(FauxPointSeance faux) => <Override>[
  portPointSeanceProvider.overrideWithValue(faux),
  horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
];

Future<void> _ouvrir(
  WidgetTester tester,
  FauxPointSeance faux, {
  Size taille = const Size(390, 1600),
  double echelle = 1,
  ThemeMode theme = ThemeMode.light,
}) async {
  await monterRouteur(
    tester,
    Routes.pointSeancePour('s1'),
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: taille,
    echelle: echelle,
    themeMode: theme,
    surcharges: _avec(faux),
  );
  await stabiliser(tester);
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

/// « Point envoyé le 12 novembre à … », l'heure que le serveur a ecrite.
String get _envoyeLe => phrasePointEnvoye(
  DateTime.utc(2026, 11, 12, 18, 5),
  maintenant: DateTime.now(),
);

/// L'avis en haut de l'ecran.
String? _avis(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(avisEphemereProvider);

/// Touche [libelle] sur la ligne de [eleve].
Future<void> _choisir(WidgetTester tester, String eleve, String libelle) async {
  final Finder choix = find.descendant(
    of: _cle('point-seance-choix-$eleve'),
    matching: find.text(libelle),
  );
  await tester.ensureVisible(choix);
  await tester.tap(choix);
  await tester.pump();
}

void main() {
  group('SALF-03g : apres le point de fin de seance, retour a l origine', () {
    for (final (String, String) cas in <(String, String)>[
      ('?retour=${Routes.enseignantClasses}', Routes.enseignantClasses),
      ('', Routes.enseignantJournee),
      ('?retour=//evil.example', Routes.enseignantJournee),
      ('?retour=${Routes.salle}', Routes.enseignantJournee),
    ]) {
      testWidgets('SALF-03g : ${cas.$1.isEmpty ? 'sans retour' : cas.$1}', (
        WidgetTester tester,
      ) async {
        final FauxPointSeance faux = FauxPointSeance(point: pointAFaireBrut());
        final GoRouter routeur = await monterRouteur(
          tester,
          '${Routes.pointSeancePour('s1')}${cas.$1}',
          source: FausseSourceSession(sessionActive(AppRole.teacher)),
          surcharges: _avec(faux),
        );
        await stabiliser(tester);
        expect(find.byType(PointSeancePage), findsOneWidget);
        tester.widget<PageShell>(find.byType(PageShell).first).onRetour!.call();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(routeur.routeInformationProvider.value.uri.path, cas.$2);
      });
    }
  });

  group('Point de fin de seance : la page', () {
    testWidgets('l etape de l eleve se lit dans la langue de l application', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      final Map<String, Object?> brut = pointAFaireBrut();
      ((brut['eleves']! as List<Object?>).first!
              as Map<String, Object?>)['etape'] =
          'Lire dans le Coran';
      await _ouvrir(tester, FauxPointSeance(point: brut));
      expect(find.text('Lire dans le Coran'), findsNothing);
      expect(find.text(t.programmeBases.bases3.nom), findsOneWidget);
    });

    testWidgets('sans toucher pour l\'eleve tire, aucun bouton d\'envoi', (
      WidgetTester tester,
    ) async {
      final FauxPointSeance faux = FauxPointSeance(point: pointAFaireBrut());
      await _ouvrir(tester, faux);
      expect(find.byType(PointSeancePage), findsOneWidget);
      expect(find.text(t.pointSeance.titre), findsOneWidget);
      // L'eleve tire n'a pas de defaut : le bouton n'est pas rendu (jamais
      // grise), une phrase dit ce qui manque.
      expect(_cle('point-seance-envoyer'), findsNothing);
      expect(_cle('point-seance-manque-tire'), findsOneWidget);
      expect(
        find.text(t.pointSeance.manqueTire(prenom: 'Aïcha')),
        findsOneWidget,
      );
      // Les autres presents sont « A suivi » ; l'absente n'est pas au point.
      expect(find.text('Bilal'), findsOneWidget);
      expect(find.text('Chams'), findsOneWidget);
      expect(find.text('Dalia'), findsNothing);
      expect(_cle('point-seance-hors-point'), findsOneWidget);
      expect(faux.envois, isEmpty);
    });

    testWidgets(
      'un toucher pour l\'eleve tire, un pour « A renforcer », envoi',
      (WidgetTester tester) async {
        final FauxPointSeance faux = FauxPointSeance(point: pointAFaireBrut());
        await _ouvrir(tester, faux);
        await tester.tap(
          find.descendant(
            of: _cle('point-seance-choix-e1'),
            matching: find.text(t.pointSeance.acquis),
          ),
        );
        await tester.pump();
        await tester.tap(
          find.descendant(
            of: _cle('point-seance-choix-e2'),
            matching: find.text(t.pointSeance.aRenforcer),
          ),
        );
        await tester.pump();
        expect(_cle('point-seance-manque-tire'), findsNothing);
        verifierUnSeulBoutonPlein(tester);
        verifierAucuneCarteCollee(tester, estCarte: (Widget w) => w is AppCard);
        await tester.ensureVisible(_cle('point-seance-envoyer'));
        await tester.tap(_cle('point-seance-envoyer'));
        await stabiliser(tester);
        expect(faux.envois.single, <String, ReponsePoint>{
          'e1': ReponsePoint.acquis,
          'e2': ReponsePoint.aRenforcer,
          'e3': ReponsePoint.aSuivi,
        });
        expect(faux.notes.single, isNull);
        // La page notee par la salle part avec le point, sans toucher.
        expect(faux.pages.single, 14);
        // Apres l'envoi, la page se ferme ; l'avis redit l'envoi et son heure.
        expect(find.byType(PointSeancePage), findsNothing);
        expect(_avis(tester), _envoyeLe);
      },
    );

    testWidgets('point deja envoye : l\'heure, et la correction seulement '
        'apres un changement', (WidgetTester tester) async {
      final FauxPointSeance faux = FauxPointSeance(
        point: pointAFaireBrut(envoye: true),
      );
      await _ouvrir(tester, faux);
      expect(
        find.descendant(
          of: _cle('point-seance-envoye'),
          matching: find.text(_envoyeLe),
        ),
        findsOneWidget,
      );
      // Le point tient lieu de cahier : la page n'y renvoie jamais.
      expect(
        find.textContaining(RegExp('cahier', caseSensitive: false)),
        findsNothing,
      );
      // Rien n'a change : le meme point ne peut pas repartir.
      expect(_cle('point-seance-envoyer'), findsNothing);
      await _choisir(tester, 'e2', t.pointSeance.aSuivi);
      expect(
        find.widgetWithText(ActionPrincipale, t.pointSeance.corriger),
        findsOneWidget,
      );
      // Remis comme avant : le bouton s'en va.
      await _choisir(tester, 'e2', t.pointSeance.aRenforcer);
      expect(_cle('point-seance-envoyer'), findsNothing);
      // Une note changee suffit.
      await tester.enterText(_cle('point-seance-note'), 'Bilal progresse.');
      await tester.pump();
      await tester.ensureVisible(_cle('point-seance-envoyer'));
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(faux.envois, hasLength(1));
      expect(faux.notes.single, 'Bilal progresse.');
      expect(find.byType(PointSeancePage), findsNothing);
      expect(_avis(tester), t.pointSeance.corrige);
    });

    for (final (String, ReponsePoint) cas in <(String, ReponsePoint)>[
      (t.pointSeance.acquis, ReponsePoint.acquis),
      (t.pointSeance.aRenforcer, ReponsePoint.aRenforcer),
    ]) {
      testWidgets('un seul present : « ${cas.$1} » envoie le point', (
        WidgetTester tester,
      ) async {
        final FauxPointSeance faux = FauxPointSeance(
          point: pointUnSeulPresent(),
        );
        await _ouvrir(tester, faux);
        expect(find.text(t.pointSeance.introUn), findsOneWidget);
        expect(find.text(t.pointSeance.intro), findsNothing);
        expect(_cle('point-seance-presents'), findsNothing);
        expect(_cle('point-seance-manque-tire'), findsNothing);
        await _choisir(tester, 'e1', cas.$1);
        await stabiliser(tester);
        expect(faux.envois.single, <String, ReponsePoint>{'e1': cas.$2});
        expect(faux.pages.single, 14);
        expect(find.byType(PointSeancePage), findsNothing);
      });
    }

    testWidgets('un seul present, envoi refuse : la reponse reste, le bouton '
        'permet de renvoyer', (WidgetTester tester) async {
      final FauxPointSeance faux = FauxPointSeance(
        point: pointUnSeulPresent(),
        // Un refus : une simple panne se garde et repart seule
        // (`cahier_fiable_test.dart`).
        refus: RefusPoint.autre,
      );
      await _ouvrir(tester, faux);
      await _choisir(tester, 'e1', t.pointSeance.acquis);
      await stabiliser(tester);
      expect(find.byType(PointSeancePage), findsOneWidget);
      expect(find.text(t.pointSeance.refusAutre), findsWidgets);
      faux.refus = null;
      await tester.ensureVisible(_cle('point-seance-envoyer'));
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(faux.envois.single['e1'], ReponsePoint.acquis);
      expect(find.byType(PointSeancePage), findsNothing);
    });

    testWidgets('un seul present, point deja envoye : un toucher ne renvoie '
        'rien', (WidgetTester tester) async {
      final FauxPointSeance faux = FauxPointSeance(
        point: pointUnSeulPresent(envoye: true),
      );
      await _ouvrir(tester, faux);
      await _choisir(tester, 'e1', t.pointSeance.aRenforcer);
      await stabiliser(tester);
      expect(faux.envois, isEmpty);
      expect(_cle('point-seance-envoyer'), findsOneWidget);
    });

    testWidgets(
      '« Pas eu le temps de l\'ecouter » envoie le point d\'un toucher',
      (WidgetTester tester) async {
        final FauxPointSeance faux = FauxPointSeance(point: pointAFaireBrut());
        await _ouvrir(tester, faux);
        await tester.ensureVisible(_cle('point-seance-pas-eu-le-temps'));
        await tester.tap(_cle('point-seance-pas-eu-le-temps'));
        await stabiliser(tester);
        expect(faux.envois.single['e1'], ReponsePoint.pasEcoute);
      },
    );

    testWidgets('ou la classe s\'est arretee : la page proposee, corrigee', (
      WidgetTester tester,
    ) async {
      final FauxPointSeance faux = FauxPointSeance(point: pointAFaireBrut());
      await _ouvrir(tester, faux);
      expect(_cle('point-seance-arret'), findsOneWidget);
      expect(find.text(t.pointSeance.arretSalle), findsOneWidget);
      expect(find.text(t.pointSeance.paieAttend), findsOneWidget);
      expect(find.text(t.pointSeance.arretDepart(page: '12')), findsOneWidget);
      // Une page hors du Coran : la phrase le dit, rien ne part.
      await tester.enterText(_cle('point-seance-page'), '700');
      await tester.tap(
        find.descendant(
          of: _cle('point-seance-choix-e1'),
          matching: find.text(t.pointSeance.acquis),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(_cle('point-seance-envoyer'));
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(find.text(t.pointSeance.pageInvalide), findsOneWidget);
      expect(faux.envois, isEmpty);
      // Corrigee : page 15.
      await tester.enterText(_cle('point-seance-page'), '15');
      await tester.ensureVisible(_cle('point-seance-envoyer'));
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(faux.pages.single, 15);
    });

    testWidgets('sans page (classe hors du mushaf) : le point part sans page', (
      WidgetTester tester,
    ) async {
      final FauxPointSeance faux = FauxPointSeance(
        point: pointAFaireBrut(page: null),
      );
      await _ouvrir(tester, faux);
      expect(find.text(t.pointSeance.arretSansPage), findsOneWidget);
      await tester.ensureVisible(_cle('point-seance-pas-eu-le-temps'));
      await tester.tap(_cle('point-seance-pas-eu-le-temps'));
      await stabiliser(tester);
      expect(faux.pages.single, isNull);
    });

    testWidgets('un refus du serveur dit quoi faire', (
      WidgetTester tester,
    ) async {
      final FauxPointSeance faux = FauxPointSeance(
        point: pointAFaireBrut(envoye: true),
        refus: RefusPoint.delaiDepasse,
      );
      await _ouvrir(tester, faux);
      await _choisir(tester, 'e2', t.pointSeance.aSuivi);
      await tester.ensureVisible(_cle('point-seance-envoyer'));
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(find.text(t.pointSeance.refusDelai), findsWidgets);
      expect(faux.envois, isEmpty);
    });

    testWidgets('lecture en echec : la panne se dit, avec « Reessayer »', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, FauxPointSeance(erreurLecture: true));
      expect(_cle('point-seance-erreur'), findsOneWidget);
      expect(find.text(t.pointSeance.erreur), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsOneWidget);
    });

    testWidgets('seance non terminee, puis aucun present', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        FauxPointSeance(
          point: pointAFaireBrut()
            ..['tenue'] = false
            ..['eleves'] = <Object?>[],
        ),
      );
      expect(_cle('point-seance-non-tenue'), findsOneWidget);
      expect(_cle('point-seance-envoyer'), findsNothing);
    });

    testWidgets('aucun present : pas de point a faire', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        FauxPointSeance(point: pointAFaireBrut()..['eleves'] = <Object?>[]),
      );
      expect(_cle('point-seance-vide'), findsOneWidget);
    });

    for (final Size taille in const <Size>[Size(320, 2200), Size(1440, 1400)]) {
      for (final double echelle in const <double>[1, 2]) {
        for (final ThemeMode theme in const <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          testWidgets(
            'gardes de rendu ${taille.width.toInt()} x$echelle ${theme.name}',
            (WidgetTester tester) async {
              await _ouvrir(
                tester,
                FauxPointSeance(point: pointAFaireBrut(envoye: true)),
                taille: taille,
                echelle: echelle,
                theme: theme,
              );
              await _choisir(tester, 'e2', t.pointSeance.aSuivi);
              expect(tester.takeException(), isNull);
              verifierUnSeulBoutonPlein(tester);
              verifierAucuneCarteCollee(
                tester,
                estCarte: (Widget w) => w is AppCard,
              );
              verifierSansChevauchement(tester, <Finder>[
                _cle('point-seance-tire'),
                _cle('point-seance-presents'),
                _cle('point-seance-envoyer'),
              ]);
            },
          );
        }
      }
    }
  });

  group('Point de fin de seance : rattrapage', () {
    testWidgets('« A terminer » montre la seance et ouvre la page', (
      WidgetTester tester,
    ) async {
      final FauxPointSeance faux = FauxPointSeance(
        point: pointAFaireBrut(),
        aFaireRendus: <PointAFaire>[
          PointAFaire(
            seanceId: 's1',
            classe: 'An-Nour',
            debut: DateTime(2026, 11, 12, 18),
          ),
        ],
      );
      await monterRouteur(
        tester,
        Routes.enseignantATerminer,
        source: FausseSourceSession(sessionActive(AppRole.teacher)),
        taille: const Size(390, 1200),
        surcharges: _avec(faux),
      );
      await stabiliser(tester);
      expect(_cle('a-terminer-vide'), findsNothing);
      expect(_cle('a-terminer-point-s1'), findsOneWidget);
      await tester.tap(_cle('a-terminer-point-s1'));
      await stabiliser(tester);
      expect(find.byType(PointSeancePage), findsOneWidget);
    });

    testWidgets('rien a faire : la liste reste vide', (
      WidgetTester tester,
    ) async {
      await monterRouteur(
        tester,
        Routes.enseignantATerminer,
        source: FausseSourceSession(sessionActive(AppRole.teacher)),
        surcharges: _avec(FauxPointSeance()),
      );
      await stabiliser(tester);
      expect(_cle('a-terminer-vide'), findsOneWidget);
    });
  });

  group('Historique des seances : le hub', () {
    testWidgets('tuteur : a renforcer et travail, jamais la note', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        taille: const Size(390, 2400),
        autres: _avec(FauxPointSeance(historiqueRendu: historiqueBrut())),
      );
      await stabiliser(tester);
      expect(find.byKey(BlocHistoriqueSeances.contenuKey), findsOneWidget);
      expect(find.text(t.historiqueSeances.titre), findsOneWidget);
      expect(
        find.text(
          t.historiqueSeances.aRenforcerDepuis(
            numero: '12',
            mois: t.commun.dates.mois[10],
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Bilal confond'), findsNothing);
      expect(
        find.textContaining(t.historiqueSeances.deuxDeSuite),
        findsNothing,
      );
      expect(find.text(t.pointSeance.aRenforcer), findsNWidgets(2));
    });

    testWidgets('l etape se lit dans la langue de l application', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      final Map<String, Object?> brut = historiqueBrut();
      (brut['synthese']! as Map<String, Object?>)['etape'] =
          'Lire dans le Coran';
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        taille: const Size(390, 2400),
        autres: _avec(FauxPointSeance(historiqueRendu: brut)),
      );
      await stabiliser(tester);
      expect(find.textContaining('Lire dans le Coran'), findsNothing);
      expect(find.textContaining(t.programmeBases.bases3.nom), findsOneWidget);
    });

    testWidgets('le serveur ne l\'ouvre pas (enfant de 6 a 9 ans) : rien', (
      WidgetTester tester,
    ) async {
      await monterRouteur(
        tester,
        Routes.eleveSuivi,
        source: FausseSourceSession(sessionActive(AppRole.student)),
        taille: const Size(390, 2000),
        interface: InterfaceMode.enfant,
        surcharges: _avec(FauxPointSeance()),
      );
      await stabiliser(tester);
      expect(find.byType(BlocHistoriqueSeances), findsOneWidget);
      expect(find.text(t.historiqueSeances.titre), findsNothing);
      expect(find.byKey(BlocHistoriqueSeances.echecKey), findsNothing);
    });

    testWidgets('eleve de 10 ans et plus : son historique', (
      WidgetTester tester,
    ) async {
      await monterRouteur(
        tester,
        Routes.eleveSuivi,
        source: FausseSourceSession(sessionActive(AppRole.student)),
        taille: const Size(390, 2400),
        surcharges: _avec(FauxPointSeance(historiqueRendu: historiqueBrut())),
      );
      await stabiliser(tester);
      expect(find.byKey(BlocHistoriqueSeances.contenuKey), findsOneWidget);
    });

    testWidgets('ce que l enseignant a ecrit a la classe se relit, l absent '
        'compris', (WidgetTester tester) async {
      final Map<String, Object?> brut = historiqueBrut();
      // La seance ou l'eleve etait absent, sans aucune reponse du point.
      (brut['seances']! as List<Object?>)[1] = <String, Object?>{
        'session_id': 's3',
        'debut': '2026-11-10T17:00:00Z',
        'presence': 'absente',
        'point': true,
        'phrases': <String>['Ouvrez la page 42.', 'Répétez après moi.'],
      };
      await monterRouteur(
        tester,
        Routes.eleveSuivi,
        source: FausseSourceSession(sessionActive(AppRole.student)),
        taille: const Size(390, 2400),
        surcharges: _avec(FauxPointSeance(historiqueRendu: brut)),
      );
      await stabiliser(tester);
      final Finder ligne = find.textContaining(
        t.historiqueSeances.ecritClasse(n: 2),
      );
      expect(ligne, findsOneWidget);
      await tester.tap(ligne);
      await stabiliser(tester);
      expect(find.text('\u2068Ouvrez la page 42.\u2069'), findsOneWidget);
      expect(find.text('\u2068Répétez après moi.\u2069'), findsOneWidget);
    });

    testWidgets('lecture en echec : une ligne le dit et relit au toucher', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        taille: const Size(390, 2400),
        autres: _avec(FauxPointSeance(erreurLecture: true)),
      );
      await stabiliser(tester);
      expect(find.byKey(BlocHistoriqueSeances.echecKey), findsOneWidget);
      expect(find.text(t.historiqueSeances.illisible), findsOneWidget);
    });
  });

  group('Point de fin de seance : contrat', () {
    test('« Point envoyé » : l\'heure le jour meme, le jour ensuite', () {
      final DateTime envoi = DateTime(2026, 12, 23, 14, 43);
      expect(
        phrasePointEnvoye(envoi, maintenant: DateTime(2026, 12, 23, 20)),
        t.pointSeance.envoyeA(heure: heureChezMoi(envoi)),
      );
      expect(
        phrasePointEnvoye(envoi, maintenant: DateTime(2026, 12, 25, 9)),
        t.pointSeance.envoyeLe(
          numero: '23',
          mois: t.commun.dates.mois[11],
          heure: heureChezMoi(envoi),
        ),
      );
      expect(
        phrasePointEnvoye(null, maintenant: envoi),
        t.pointSeance.envoyeTitre,
      );
    });

    test('la reponse du serveur se lit', () {
      final PointSeance p = PointSeance.depuisLecture(pointAFaireBrut())!;
      expect(p.eleves.first.tire, isTrue);
      expect(p.eleves.first.reponse, isNull);
      expect(p.eleves[1].reponse, ReponsePoint.aSuivi);
      expect(p.horsPoint.single.presence, PresencePoint.absente);
      expect(PointSeance.depuisLecture('x'), isNull);
      final HistoriqueSeances h = HistoriqueSeances.depuisLecture(
        historiqueBrut(academie: true),
      )!;
      expect(h.aRenforcer, isTrue);
      expect(h.deuxDeSuite, isTrue);
      expect(h.seances.first.note, isNotNull);
      expect(h.seances[1].reponse, isNull);
      expect(h.seances.first.pageArret, 14);
      expect(p.pageArret, 14);
      expect(p.pageSalle, isTrue);
      expect(p.pageDepart, 12);
    });

    test('chaque refus du serveur a son motif', () {
      RefusPoint r(String m, [String? c]) =>
          PointSeanceSupabase.refusDepuis(c, m);
      expect(r('point de seance refuse', '42501'), RefusPoint.refuse);
      expect(
        r('point_seance_eleve_tire_sans_reponse'),
        RefusPoint.eleveTireSansReponse,
      );
      expect(r('point_seance_delai_depasse'), RefusPoint.delaiDepasse);
      expect(r('point_seance_seance_non_tenue'), RefusPoint.seanceNonTenue);
      expect(r('point_seance_eleve_absent'), RefusPoint.presentsChanges);
      expect(r('point_seance_aucun_present'), RefusPoint.aucunPresent);
      expect(r('point_seance_page_hors_coran'), RefusPoint.pageHorsCoran);
      expect(r('autre'), RefusPoint.reseau);
    });
  });
}
