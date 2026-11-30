// VT-D : la direction et la vitrine.
//
// Ce que le test prouve :
// - la file des choix de classe a ses cinq etats (chargement, contenu, vide,
//   erreur, droit absent) ; la classe est deja retenue sur chaque ligne ;
// - « Placer » est UN clic : un seul appel, la cle d'idempotence est celle de
//   la ligne, la ligne disparait de la file, la phrase dit qui est place ;
// - un refus de la porte est dit en une phrase vraie (jamais « connexion »),
//   avec les autres classes du moteur ; la demande reste ouverte ;
// - une reponse perdue est « non confirme », jamais « non place » ;
// - « Ce que la famille voit » montre les cartes du JSON exact de la
//   projection serveur, dans son ordre, avec les trois mots d'etat ; rien
//   n'est trie ni calcule ici ;
// - l'interrupteur du placement direct : sans branchement serveur, il dit
//   pourquoi et ne rend aucune commande ; branche, il porte l'avertissement ;
// - 1280, 1440, 390, texte x2, arabe (RTL) : aucun debordement.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_configuration_fonctionnalites/ligne_placement_direct.dart';
import 'package:rewayah_academy/features/admin_regroupements/apercu_vitrine_feuille.dart';
import 'package:rewayah_academy/features/admin_regroupements/file_choix_classe.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/demo/vitrine_direction_demo.dart';
import '../../support/garde_interface.dart';

class _Moteur implements PortConseils {
  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  }) async => PageCurseur<Conseil>(
    lignes: <Conseil>[
      Conseil.depuisJson(<String, Object?>{
        'rang': 1,
        'score': 0.9,
        'bande': 'conseille',
        'classe_id': 'classe-autre',
        'libelle': 'Filles du mercredi',
        'classe': <String, Object?>{'places': 2},
      }),
    ],
    total: 1,
    suivant: null,
    taille: 1,
  );

  @override
  Future<PageCurseur<Conseil>> enseignantsConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  }) => throw UnimplementedError();

  @override
  Future<PageCurseur<Conseil>> profilsSemblables({
    String? eleve,
    String? apprenant,
    Map<String, Object?> filtre = const <String, Object?>{},
    String? curseur,
    int taille = 50,
  }) => throw UnimplementedError();
}

Future<void> _monter(
  WidgetTester tester,
  Widget enfant, {
  required VitrineDirectionFausse port,
  double largeur = 390,
  double hauteur = 3000,
  double echelle = 1,
  TextDirection direction = TextDirection.ltr,
  bool attendre = true,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portVitrineDirectionProvider.overrideWithValue(port),
        portConseilsProvider.overrideWithValue(_Moteur()),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext contexte, Widget? app) => Directionality(
            textDirection: direction,
            child: MediaQuery(
              data: MediaQuery.of(contexte)
                  .copyWith(textScaler: TextScaler.linear(echelle)),
              child: app!,
            ),
          ),
          home: Scaffold(body: SingleChildScrollView(child: enfant)),
        ),
      ),
    ),
  );
  if (attendre) await _laisser(tester);
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('La file des choix de classe', () {
    testWidgets('chargement : le squelette, rien d invente', (tester) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1')],
      );
      await _monter(
        tester,
        const SectionChoixClasse(),
        port: port,
        attendre: false,
      );
      expect(_cle('choix-classe-chargement'), findsOneWidget);
      expect(find.text('Placer'), findsNothing);
      await _laisser(tester);
    });

    testWidgets(
      'contenu : la classe retenue est sur la ligne, un bouton Placer',
      (tester) async {
        final VitrineDirectionFausse port = VitrineDirectionFausse(
          lignes: <Map<String, Object?>>[
            choixJson('d1'),
            choixJson('d2', prenom: 'Salma', classe: 'Filles du jeudi'),
          ],
        );
        await _monter(tester, const SectionChoixClasse(), port: port);
        expect(find.text('Yasmine Exemple'), findsOneWidget);
        expect(
          find.text('Classe choisie\u00a0: Filles du lundi'),
          findsOneWidget,
        );
        expect(
          find.text('Classe choisie\u00a0: Filles du jeudi'),
          findsOneWidget,
        );
        expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsOneWidget);
        expect(find.byKey(SectionChoixClasse.clePlacer('d2')), findsOneWidget);
        expect(find.text('3 sur 5 places prises'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('vide : une ligne, la liste des classes ne descend pas', (
      tester,
    ) async {
      await _monter(
        tester,
        const SectionChoixClasse(),
        port: VitrineDirectionFausse(),
      );
      expect(_cle('choix-classe-vide'), findsOneWidget);
      expect(find.text('Aucun choix de classe en attente'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(SectionChoixClasse.cle)).height,
        lessThan(80),
      );
    });

    testWidgets('erreur : ce qui manque, et la relecture', (tester) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1')],
        erreurFile: true,
      );
      await _monter(tester, const SectionChoixClasse(), port: port);
      expect(_cle('choix-classe-erreur'), findsOneWidget);
      expect(find.textContaining('Rien n\'est placé'), findsOneWidget);
      port.erreurFile = false;
      await tester.tap(find.text(t.commun.reessayer));
      await _laisser(tester);
      expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsOneWidget);
    });

    testWidgets('droit absent : pas de bouton, une phrase', (tester) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1', peutPlacer: false)],
      );
      await _monter(tester, const SectionChoixClasse(), port: port);
      expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsNothing);
      expect(
        find.textContaining('Le placement n\'est pas ouvert à votre compte'),
        findsOneWidget,
      );
    });

    testWidgets('un eleve deja en classe : pas de bouton, une phrase', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1', dejaEnClasse: true)],
      );
      await _monter(tester, const SectionChoixClasse(), port: port);
      expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsNothing);
      expect(_cle('choix-classe-deja-d1'), findsOneWidget);
    });

    testWidgets('Placer : un clic, un appel, la ligne disparait', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1'), choixJson('d2')],
      );
      await _monter(tester, const SectionChoixClasse(), port: port);
      await tester.tap(find.byKey(SectionChoixClasse.clePlacer('d1')));
      await _laisser(tester);
      expect(port.places, hasLength(1));
      expect(port.places.single.$1, 'd1');
      expect(port.places.single.$2, isNotEmpty);
      expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsNothing);
      expect(find.byKey(SectionChoixClasse.clePlacer('d2')), findsOneWidget);
    });

    testWidgets('un refus de la porte : une phrase vraie, les autres classes, '
        'la demande reste', (tester) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1')],
        refus: const GesteRefuse('classe_pleine'),
      );
      await _monter(tester, const SectionChoixClasse(), port: port);
      await tester.tap(find.byKey(SectionChoixClasse.clePlacer('d1')));
      await _laisser(tester);
      expect(find.textContaining('Cette classe est pleine'), findsOneWidget);
      expect(find.textContaining('connexion'), findsNothing);
      expect(
        find.textContaining(
          'Les autres classes que le moteur propose pour Yasmine',
        ),
        findsOneWidget,
      );
      expect(find.text('Filles du mercredi'), findsOneWidget);
      expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsOneWidget);
      expect(port.places, isEmpty);
    });

    testWidgets('une reponse perdue : non confirme, pas non place', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        lignes: <Map<String, Object?>>[choixJson('d1')],
        erreurPlacement: true,
      );
      await _monter(tester, const SectionChoixClasse(), port: port);
      await tester.tap(find.byKey(SectionChoixClasse.clePlacer('d1')));
      await _laisser(tester);
      expect(
        find.textContaining('Le placement n\'est pas confirmé'),
        findsOneWidget,
      );
      expect(find.byKey(SectionChoixClasse.clePlacer('d1')), findsOneWidget);
    });

    for (final (String nom, double largeur, double echelle, TextDirection dir)
        in <(String, double, double, TextDirection)>[
          ('1280', 1280, 1, TextDirection.ltr),
          ('1440', 1440, 1, TextDirection.ltr),
          ('390', 390, 1, TextDirection.ltr),
          ('390, texte x2', 390, 2, TextDirection.ltr),
          ('320, texte x2', 320, 2, TextDirection.ltr),
          ('arabe, 390, texte x2', 390, 2, TextDirection.rtl),
          ('arabe, 1440', 1440, 1, TextDirection.rtl),
        ]) {
      testWidgets('largeurs : $nom, aucun debordement, aucun mot coupe', (
        tester,
      ) async {
        final VitrineDirectionFausse port = VitrineDirectionFausse(
          lignes: <Map<String, Object?>>[
            choixJson('d1'),
            choixJson(
              'd2',
              prenom: 'Mohammed-Abdelkader',
              classe: 'Garcons du samedi',
            ),
          ],
          refus: const GesteRefuse('classe_pleine'),
        );
        await _monter(
          tester,
          const SectionChoixClasse(),
          port: port,
          largeur: largeur,
          echelle: echelle,
          direction: dir,
        );
        await tester.tap(find.byKey(SectionChoixClasse.clePlacer('d1')));
        await _laisser(tester);
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
        verifierUnSeulBoutonPlein(tester, maximum: 2);
      });
    }
  });

  group('Ce que la famille voit', () {
    final Map<String, Object?> vitrine = vitrineJson(
      cartes: <Map<String, Object?>>[
        carteJson('c1', titre: 'Ustadha Maryam'),
        carteJson('c2', etat: 'ouvre_bientot', conseillee: false, jour: 3),
        carteJson(
          'c3',
          etat: 'en_formation',
          conseillee: false,
          jour: 5,
          heure: 17,
        ),
      ],
    );

    Widget feuille() =>
        const ApercuVitrineFeuille(eleveId: 'eleve-d1', prenom: 'Yasmine');

    testWidgets('les cartes du serveur, dans son ordre, avec les trois mots', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(
        vitrine: vitrine,
      );
      await _monter(tester, feuille(), port: port);
      expect(port.apercus, <String>['eleve-d1']);
      expect(find.byKey(ApercuVitrineFeuille.cleCarte(0)), findsOneWidget);
      expect(find.byKey(ApercuVitrineFeuille.cleCarte(2)), findsOneWidget);
      expect(find.byKey(ApercuVitrineFeuille.cleCarte(3)), findsNothing);
      // L'ordre est celui du JSON : on lit les trois mots de haut en bas.
      final double y1 = tester
          .getTopLeft(find.text('Une place vous attend'))
          .dy;
      final double y2 = tester.getTopLeft(find.text('Ouvre bientôt')).dy;
      final double y3 = tester.getTopLeft(find.text('En formation')).dy;
      expect(y1, lessThan(y2));
      expect(y2, lessThan(y3));
      expect(find.text('Conseillée'), findsOneWidget);
      expect(find.text('Avec Ustadha Maryam'), findsOneWidget);
      // Jamais un nombre de places.
      expect(find.textContaining('places'), findsNothing);
    });

    testWidgets(
      'meme projection que la famille : memes cartes pour le meme JSON',
      (tester) async {
        final ApercuVitrine famille = ApercuVitrine.depuisJson(vitrine);
        final VitrineDirectionFausse port = VitrineDirectionFausse(
          vitrine: vitrine,
        );
        final ApercuVitrine direction = await port.apercu('eleve-d1');
        expect(
          direction.cartes.map(
            (CarteVitrine c) => (c.jeton, c.etat, c.conseillee),
          ),
          famille.cartes.map(
            (CarteVitrine c) => (c.jeton, c.etat, c.conseillee),
          ),
        );
      },
    );

    testWidgets('aucun creneau publie : la phrase dit ce que la famille voit', (
      tester,
    ) async {
      await _monter(
        tester,
        feuille(),
        port: VitrineDirectionFausse(vitrine: vitrineJson()),
      );
      expect(_cle('apercu-vitrine-vide'), findsOneWidget);
      expect(
        find.textContaining('Les créneaux ouvrent bientôt'),
        findsOneWidget,
      );
    });

    testWidgets('photo manquante : le prerequis est dit', (tester) async {
      await _monter(
        tester,
        feuille(),
        port: VitrineDirectionFausse(
          vitrine: vitrineJson(
            cartes: <Map<String, Object?>>[carteJson('c1')],
            prerequis: <Map<String, Object?>>[
              <String, Object?>{'code': 'PHOTO_ENFANT_MANQUANTE'},
            ],
          ),
        ),
      );
      expect(
        _cle('apercu-vitrine-prerequis-PHOTO_ENFANT_MANQUANTE'),
        findsOneWidget,
      );
    });

    for (final (String nom, double largeur, double echelle, TextDirection dir)
        in <(String, double, double, TextDirection)>[
          ('1280', 1280, 1, TextDirection.ltr),
          ('1440', 1440, 1, TextDirection.ltr),
          ('390, texte x2', 390, 2, TextDirection.ltr),
          ('arabe, 390, texte x2', 390, 2, TextDirection.rtl),
        ]) {
      testWidgets('largeurs : $nom', (tester) async {
        await _monter(
          tester,
          feuille(),
          port: VitrineDirectionFausse(vitrine: vitrine),
          largeur: largeur,
          echelle: echelle,
          direction: dir,
        );
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
      });
    }
  });

  group('L\'interrupteur du placement direct', () {
    testWidgets('non branche : une phrase vraie, aucune commande', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse();
      await _monter(tester, const LignePlacementDirect(), port: port);
      expect(
        find.textContaining('Pas encore branché sur le serveur'),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Éteint'), findsOneWidget);
      expect(port.reglages_, isEmpty);
    });

    testWidgets('branche : l\'avertissement et un vrai interrupteur', (
      tester,
    ) async {
      final VitrineDirectionFausse port = VitrineDirectionFausse(branche: true);
      await _monter(tester, const LignePlacementDirect(), port: port);
      expect(find.textContaining('placée sans votre accord'), findsOneWidget);
      expect(find.byKey(LignePlacementDirect.cleInterrupteur), findsOneWidget);
      await tester.tap(find.byKey(LignePlacementDirect.cleInterrupteur));
      await _laisser(tester);
      expect(port.reglages_, <bool>[true]);
    });

    for (final (String nom, double largeur, double echelle, TextDirection dir)
        in <(String, double, double, TextDirection)>[
          ('1280', 1280, 1, TextDirection.ltr),
          ('390, texte x2', 390, 2, TextDirection.ltr),
          ('arabe, 390, texte x2', 390, 2, TextDirection.rtl),
        ]) {
      testWidgets('largeurs : $nom', (tester) async {
        await _monter(
          tester,
          const LignePlacementDirect(),
          port: VitrineDirectionFausse(),
          largeur: largeur,
          echelle: echelle,
          direction: dir,
        );
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
      });
    }
  });
}
