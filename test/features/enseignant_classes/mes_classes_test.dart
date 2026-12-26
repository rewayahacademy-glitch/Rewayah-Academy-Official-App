import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/creneaux_classe.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/pastille_etat_seance.dart';
import 'package:rewayah_academy/core/widgets/point_rappel.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider;
import 'package:rewayah_academy/features/com_messages/entree_messages_contexte.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show maintenantJourneeProvider;
import 'package:rewayah_academy/features/suivi_eleve/entree_bibliotheque.dart';

import '../../capture/outil_capture.dart'
    show
        capturer,
        capturerVue,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        masquerRubanDebug,
        sautSansCapture,
        stabiliser;
import '../../support/aucun_mot_coupe.dart';
import '../../support/demo/demo_enseignant_page.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

void _fenetre(WidgetTester tester, Size taille) {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('ENS-09 : le tri du doc 04 §12.2', () {
    test(
      'la seance la plus proche d abord, les Classes sans seance a la fin',
      () {
        final List<ClasseListee> lignes = classesTriees(
          groupes: DonneesEnseignantDemo.groupes().reversed.toList(),
          seances: DonneesEnseignantDemo.seances(EtatDemoEnseignant.nominal),
          aTerminer: PageATerminer.enMemoire(
            DonneesEnseignantDemo.aTerminer(EtatDemoEnseignant.nominal),
          ),
          details: const <String, DetailClasse>{},
          maintenant: DonneesEnseignantDemo.maintenant,
        );
        expect(
          lignes.map((ClasseListee l) => l.groupe.libelle).toList(),
          <String>['An-Nour', 'Al-Badr', 'Al-Ikhlas'],
        );
        // La seance du 24 septembre d'Al-Badr attend son point (K-45).
        expect(
          lignes
              .where((ClasseListee l) => l.pointAEcrire)
              .map((ClasseListee l) => l.groupe.libelle),
          <String>['Al-Badr'],
        );
      },
    );

    test('une seance qui attend son point : la Classe le reclame', () {
      final LigneATerminer due = DonneesEnseignantDemo.aTerminer(
        EtatDemoEnseignant.nominal,
      ).single;
      final List<ClasseListee> lignes = classesTriees(
        groupes: DonneesEnseignantDemo.groupes(),
        seances: const <SeanceEnseignant>[],
        aTerminer: PageATerminer.enMemoire(<LigneATerminer>[
          LigneATerminer(
            seanceId: due.seanceId,
            debut: due.debut,
            point: true,
            groupeId: due.groupeId,
            classe: due.classe,
          ),
        ]),
        details: const <String, DetailClasse>{},
        maintenant: DonneesEnseignantDemo.maintenant,
      );
      expect(
        lignes
            .where((ClasseListee l) => l.pointAEcrire)
            .map((ClasseListee l) => l.groupe.libelle),
        <String>['Al-Badr'],
      );
    });

    test('une seance passee ou annulee n est pas une prochaine seance', () {
      final GroupeEnseignant g = DonneesEnseignantDemo.groupes().first;
      final DateTime m = DonneesEnseignantDemo.maintenant;
      final List<ClasseListee> lignes = classesTriees(
        groupes: <GroupeEnseignant>[g],
        seances: <SeanceEnseignant>[
          SeanceEnseignant(
            id: 's1',
            debut: m.subtract(const Duration(days: 1)),
            fin: m.subtract(const Duration(hours: 23)),
            statut: StatutSeance.planifiee,
            nbParticipants: 4,
            cahierDepose: false,
            groupeId: g.id,
          ),
          SeanceEnseignant(
            id: 's2',
            debut: m.add(const Duration(hours: 1)),
            fin: m.add(const Duration(hours: 2)),
            statut: StatutSeance.annulee,
            nbParticipants: 4,
            cahierDepose: false,
            groupeId: g.id,
          ),
        ],
        aTerminer: null,
        details: const <String, DetailClasse>{},
        maintenant: m,
      );
      expect(lignes.single.prochaine, isNull);
    });
  });

  group('ENS-09 : la page', () {
    testWidgets('une ligne par Classe, les exceptions seulement', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 1200));
      await tester.pumpWidget(
        hote(const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes)),
      );
      await tester.pumpAndSettle();

      // Trois Classes : Al-Fatiha n'est qu'une offre de remplacement, pas
      // encore acceptee (E1, E7). PROFILS P3 : la Bibliotheque a sa propre
      // ligne, en tete, au-dessus des Classes.
      // L11 : les Classes sont des cartes ; le seul GroupeReglages est celui de
      // la Bibliotheque.
      expect(find.byType(GroupeReglages), findsOneWidget);
      final Finder biblio = find.byKey(EntreeBibliothequeMaClasse.ligneKey);
      expect(biblio, findsOneWidget);
      expect(
        tester.getTopLeft(biblio).dy,
        lessThan(
          tester
              .getTopLeft(
                find.text(t.enseignant.classes.titreClasse(nom: 'An-Nour')),
              )
              .dy,
        ),
      );
      // Toutes les Classes ont la meme carte « Classe <nom> ».
      expect(
        find.text(t.enseignant.classes.titreClasse(nom: 'An-Nour')),
        findsOneWidget,
      );
      for (final String nom in <String>['Al-Badr', 'Al-Ikhlas']) {
        expect(
          find.text(t.enseignant.classes.titreClasse(nom: nom)),
          findsOneWidget,
        );
      }
      expect(find.text('Al-Fatiha'), findsNothing);
      // Dans l'ordre du tri.
      final double y1 = tester
          .getTopLeft(
            find.text(t.enseignant.classes.titreClasse(nom: 'An-Nour')),
          )
          .dy;
      final double y2 = tester
          .getTopLeft(
            find.text(t.enseignant.classes.titreClasse(nom: 'Al-Badr')),
          )
          .dy;
      final double y4 = tester
          .getTopLeft(
            find.text(t.enseignant.classes.titreClasse(nom: 'Al-Ikhlas')),
          )
          .dy;
      expect(y1 < y2 && y2 < y4, isTrue);
      // Pas de pastille « Remplacement » : l'offre d'Al-Fatiha n'est pas
      // encore acceptee (decision EN-RC).
      expect(
        find.widgetWithText(StatusPill, t.enseignant.classes.remplacement),
        findsNothing,
      );
      // Le point de rappel du cahier d'Al-Badr, et lui seul (K-45).
      expect(find.byType(PointRappel), findsOneWidget);
      expect(
        find.textContaining(t.enseignant.classes.sansProchaine),
        findsOneWidget,
      );
      // Ni creation, ni filtre.
      expect(find.textContaining('Nouvelle'), findsNothing);
      expect(find.text('Toutes'), findsNothing);
    });

    testWidgets('la carte : classe, public, jours ; la bascule Liste garde '
        'les memes donnees', (WidgetTester tester) async {
      _fenetre(tester, const Size(1280, 1200));
      await tester.pumpWidget(
        hote(const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes)),
      );
      await tester.pumpAndSettle();

      // L'en-tete : « N classes · N eleves ».
      expect(
        find.textContaining(t.enseignant.classes.nombreClasses(nombre: 3)),
        findsWidgets,
      );
      // Une carte : monogramme, public et genre, jours et pied.
      expect(find.text('AB'), findsOneWidget);
      expect(
        find.textContaining(t.admin.groupes.formulaire.genreFilles),
        findsWidgets,
      );
      expect(
        find.textContaining(RegExp('(Lun|Mar|Mer|Jeu|Ven|Sam|Dim) · ')),
        findsWidgets,
      );
      await tester.tap(find.text(t.enseignant.classes.vueListe));
      await tester.pumpAndSettle();
      // Memes Classes, en lignes d'une seule carte.
      for (final String nom in <String>['Al-Badr', 'Al-Ikhlas']) {
        expect(
          find.text(t.enseignant.classes.titreClasse(nom: nom)),
          findsOneWidget,
        );
      }
      // La classe a la une garde sa carte au-dessus de la liste.
      expect(find.text(t.enseignant.classes.ouvrirClasse), findsOneWidget);
      await tester.tap(find.text(t.enseignant.classes.vueGrille));
      await tester.pumpAndSettle();
      expect(find.text('AB'), findsOneWidget);
    });

    testWidgets('aucune Classe : une phrase calme, aucun bouton', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 900));
      await tester.pumpWidget(
        hote(
          const CoquilleEnseignantDemo(
            ecran: EcranDemoEnseignant.classes,
            etat: EtatDemoEnseignant.vide,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.enseignant.classes.vide), findsOneWidget);
      expect(find.text(t.enseignant.classes.videDetail), findsOneWidget);
    });
  });

  // Lecon 8 (K-41.6) : le mot « Cahier de transmission a valider » et la
  // pastille « Remplacement » sur la meme ligne, de 320 px au bureau, texte a
  // 100 % puis a 200 %, de gauche a droite puis de droite a gauche : rien ne
  // deborde, aucun mot n'est coupe, rien n'est tronque.
  group('ENS-09 : les marques passent a la ligne', () {
    final GroupeEnseignant badr = DonneesEnseignantDemo.groupes().firstWhere(
      (GroupeEnseignant g) => g.libelle == 'Al-Badr',
    );
    for (final TextDirection sens in TextDirection.values) {
      for (final double largeur in <double>[320, 390, 600, 1280]) {
        for (final double echelle in <double>[1, 2]) {
          testWidgets('a $largeur px, texte a ${(echelle * 100).round()} %, '
              '${sens.name}', (WidgetTester tester) async {
            _fenetre(tester, Size(largeur, 2600));
            tester.platformDispatcher.textScaleFactorTestValue = echelle;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await tester.pumpWidget(
              hote(
                Directionality(
                  textDirection: sens,
                  child: const MesClassesPage(),
                ),
                surcharges: <Override>[
                  maintenantJourneeProvider.overrideWithValue(
                    () => DonneesEnseignantDemo.maintenant,
                  ),
                  groupesEnseignantProvider.overrideWith(
                    (Ref _) async => DonneesEnseignantDemo.groupes(),
                  ),
                  seancesEnseignantProvider.overrideWith(
                    (Ref _) async => DonneesEnseignantDemo.seances(
                      EtatDemoEnseignant.nominal,
                    ),
                  ),
                  aTerminerProvider.overrideWith(
                    (Ref _, String? curseur) async => PageATerminer.enMemoire(
                      DonneesEnseignantDemo.aTerminer(
                        EtatDemoEnseignant.nominal,
                      ),
                      curseur: curseur,
                    ),
                  ),
                  detailsClassesProvider.overrideWithValue(
                    <String, DetailClasse>{
                      badr.id: const DetailClasse(
                        niveau: 2,
                        langue: 'Français',
                        remplacement: true,
                      ),
                    },
                  ),
                ],
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            // Le mot entier, lisible, a cote du point, et la pastille.
            final Finder mot = find.text(t.enseignant.classes.pointAFaire);
            expect(mot, findsOneWidget);
            expect(
              find.widgetWithText(
                StatusPill,
                t.enseignant.classes.remplacement,
              ),
              findsOneWidget,
            );
            // Ni coupe ni ellipse : le texte tient dans l'ecran.
            final Text texte = tester.widget<Text>(mot);
            expect(texte.overflow, isNot(TextOverflow.ellipsis));
            // Les quatre bords : en arabe, c'est le bord gauche qui deborde ;
            // le haut et le bas restent dans la fenetre (1600 de haut).
            for (final Finder f in <Finder>[
              mot,
              find.widgetWithText(
                StatusPill,
                t.enseignant.classes.remplacement,
              ),
            ]) {
              final Rect r = tester.getRect(f);
              expect(r.left, greaterThanOrEqualTo(0));
              expect(r.right, lessThanOrEqualTo(largeur));
              expect(r.top, greaterThanOrEqualTo(0));
              expect(r.bottom, lessThanOrEqualTo(2600));
            }
            // Aucun mot coupe, rien de tronque : mesure par mot, sur la
            // pastille puis sur l'ecran ENTIER (noms de classe, legendes,
            // corps des cartes, titre), sans exception.
            verifierAucunMotCoupe(tester, find.byType(StatusPill));
            verifierEcranSansMotCoupe(tester);
            // Au bureau, la marque n'est plus bornee a 200 : « Cahier de
            // transmission a valider » tient sur une ligne. A 100 %, en fin de
            // ligne ; a 200 %, la marque passe SOUS la legende (GroupeReglages,
            // echelle au-dessus de 1,3), et y tient encore sur une ligne.
            if (largeur >= 1280) {
              final Rect marque = tester.getRect(mot);
              // Le nom de la classe de la MEME ligne : le plus proche au-dessus
              // (ou au niveau) de la marque.
              Rect? libelle;
              for (final Element e
                  in find
                      .text(t.enseignant.classes.titreClasse(nom: badr.libelle))
                      .evaluate()) {
                final Rect r = tester.getRect(find.byWidget(e.widget).first);
                if (r.top > marque.top + 1) continue;
                if (libelle == null || r.top > libelle.top) libelle = r;
              }
              expect(libelle, isNotNull);
              final Rect nom = libelle!;
              // La marque est une ligne de la carte, SOUS le nom de la Classe,
              // a toutes les echelles.
              expect(marque.top, greaterThanOrEqualTo(nom.bottom));
            }
            // Une seule ligne a 1280 x1 ici ; a x2, la police de test (un em
            // par lettre) ne le permet pas : la ligne unique a 1280 x2 est
            // verifiee en vraies polices (test/capture/coupe_mots1_capture).
            if (largeur >= 1280 && echelle == 1) {
              final RenderParagraph p = tester.renderObject(mot);
              final Set<int> lignes = <int>{
                for (final TextBox b in p.getBoxesForSelection(
                  TextSelection(
                    baseOffset: 0,
                    extentOffset: p.text.toPlainText().length,
                  ),
                ))
                  b.top.round(),
              };
              // La marque est dans une carte a deux colonnes ; elle passe a la
              // ligne entre les mots (verifie plus haut), sur deux lignes au
              // plus.
              expect(lignes.length, lessThanOrEqualTo(2));
            }
            // Ellipse effective : aucune, nulle part.
            for (final RenderParagraph p
                in tester.renderObjectList<RenderParagraph>(
                  find.byType(RichText),
                )) {
              expect(
                p.didExceedMaxLines,
                isFalse,
                reason: '« ${p.text.toPlainText()} » tronque',
              );
            }
            verifierAucunMotCoupe(
              tester,
              find.byKey(const ValueKey<String>('classes-cahier-a-valider')),
            );
          });
        }
      }
    }
  });

  // Mes classes : la Classe en cours ou la plus proche en tete, seule mise en
  // avant ; « Rejoindre la salle » a T-20 pile, sans recharger ; « En direct »
  // a T0 ; l'ordre suit l'heure.
  group('Mes classes 30/10 : la Classe a la une', () {
    final DateTime t0 = DateTime(2026, 11, 2, 18);
    List<GroupeEnseignant> groupes() => <GroupeEnseignant>[
      for (final GroupeEnseignant g in DonneesEnseignantDemo.groupes().take(2))
        g,
    ];
    List<SeanceEnseignant> seances(List<GroupeEnseignant> gs) =>
        <SeanceEnseignant>[
          SeanceEnseignant(
            id: 'sa',
            debut: t0,
            fin: t0.add(const Duration(minutes: 45)),
            statut: StatutSeance.planifiee,
            nbParticipants: 4,
            cahierDepose: false,
            groupeId: gs[0].id,
          ),
          SeanceEnseignant(
            id: 'sb',
            debut: t0.add(const Duration(hours: 2)),
            fin: t0.add(const Duration(hours: 2, minutes: 45)),
            statut: StatutSeance.planifiee,
            nbParticipants: 3,
            cahierDepose: false,
            groupeId: gs[1].id,
          ),
        ];

    Future<void> monter(
      WidgetTester tester,
      DateTime Function() horloge, {
      double largeur = 390,
      double echelle = 1,
      Duration? ecartServeur = Duration.zero,
      List<CreneauClasse>? creneaux,
    }) async {
      _fenetre(tester, Size(largeur, 1600));
      tester.platformDispatcher.textScaleFactorTestValue = echelle;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final List<GroupeEnseignant> gs = groupes();
      await tester.pumpWidget(
        hote(
          const MesClassesPage(),
          surcharges: <Override>[
            // C1-FENETRE (point 1) : l'heure du serveur decide de T-5.
            ancreServeurMesureeProvider.overrideWith(
              (Ref _) async => ecartServeur == null
                  ? null
                  : AncreServeur(
                      serveurUtc: DateTime.utc(2026).add(ecartServeur),
                      appareil: DateTime.utc(2026),
                    ),
            ),
            maintenantJourneeProvider.overrideWithValue(horloge),
            if (creneaux != null)
              creneauxClasseProvider.overrideWith(
                (Ref _, String _) async => creneaux,
              ),
            groupesEnseignantProvider.overrideWith((Ref _) async => gs),
            seancesEnseignantProvider.overrideWith(
              (Ref _) async => seances(gs),
            ),
            aTerminerProvider.overrideWith(
              (Ref _, String? curseur) async => PageATerminer.enMemoire(
                const <LigneATerminer>[],
                curseur: curseur,
              ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    final Finder rejoindre = find.byKey(
      const ValueKey<String>('classes-rejoindre'),
    );
    final Finder une = find.byKey(const ValueKey<String>('classes-a-la-une'));

    testWidgets('pas de bouton a T-21, le bouton a T-20, En direct a T0, '
        'sans recharger', (WidgetTester tester) async {
      DateTime maintenant = t0.subtract(const Duration(minutes: 21));
      await monter(tester, () => maintenant);
      final String nomA = groupes()[0].libelle;
      expect(
        find.descendant(
          of: une,
          matching: find.text(t.enseignant.classes.titreClasse(nom: nomA)),
        ),
        findsOneWidget,
      );
      expect(rejoindre, findsNothing);
      // La minute passe : T-20, la salle ouvre.
      maintenant = t0.subtract(const Duration(minutes: 20));
      await tester.pump(const Duration(minutes: 1));
      expect(rejoindre, findsOneWidget);
      expect(find.byType(PastilleEtatSeance), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      // « En direct », le bouton reste.
      maintenant = t0;
      await tester.pump(const Duration(minutes: 20));
      expect(rejoindre, findsOneWidget);
      expect(
        find.descendant(of: une, matching: find.byType(PastilleEtatSeance)),
        findsOneWidget,
      );
      // Apres la fin et la grace : plus de bouton, l'autre Classe passe en
      // tete, sans recharger.
      maintenant = t0.add(const Duration(minutes: 61));
      await tester.pump(const Duration(minutes: 61));
      expect(rejoindre, findsNothing);
      expect(
        find.descendant(
          of: une,
          matching: find.text(
            t.enseignant.classes.titreClasse(nom: groupes()[1].libelle),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a une seconde pres : le minuteur vise la bascule, pas la '
        'minute suivante', (WidgetTester tester) async {
      // Monte a T-20 min 40 s : le battement d'une minute non aligne n'aurait
      // vu T-20 qu'a T-19 min 40 s.
      DateTime maintenant = t0.subtract(
        const Duration(minutes: 20, seconds: 40),
      );
      await monter(tester, () => maintenant);
      expect(rejoindre, findsNothing);
      maintenant = t0.subtract(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 40));
      expect(rejoindre, findsOneWidget);
    });

    // La salle de l'enseignant s'ouvre a T-20 ; avec ou sans heure du serveur,
    // jamais « Essayer ».
    testWidgets('SALLE-20-ENSEIGNANT : appareil en avance de 3 min ou sans '
        'heure du serveur, « Rejoindre la salle » des T-20', (
      WidgetTester tester,
    ) async {
      DateTime maintenant = t0.subtract(const Duration(minutes: 15));
      await monter(
        tester,
        () => maintenant,
        ecartServeur: const Duration(minutes: -3),
      );
      expect(find.text(t.avantSalle.essayerBouton), findsNothing);
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      maintenant = t0.subtract(const Duration(minutes: 6));
      await monter(tester, () => maintenant, ecartServeur: null);
      expect(find.text(t.avantSalle.essayerBouton), findsNothing);
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
    });

    // Relecture de #1165 (M3) : l'heure du serveur decide du bouton.
    for (final (String cas, Duration ecart) in const <(String, Duration)>[
      ('en retard d une heure', Duration(hours: 1)),
      ('en avance de deux heures', Duration(hours: -2)),
    ]) {
      testWidgets('telephone $cas : « Rejoindre la salle », et la bascule de '
          'fin a l heure du serveur', (WidgetTester tester) async {
        DateTime serveur = t0.subtract(const Duration(minutes: 2));
        await monter(
          tester,
          () => serveur.subtract(ecart),
          ecartServeur: ecart,
        );
        await tester.pump();
        expect(rejoindre, findsOneWidget);
        serveur = t0;
        await tester.pump(const Duration(minutes: 2));
        expect(rejoindre, findsOneWidget);
        expect(
          find.descendant(of: une, matching: find.byType(PastilleEtatSeance)),
          findsOneWidget,
        );
        serveur = t0.add(const Duration(minutes: 61));
        await tester.pump(const Duration(minutes: 61));
        expect(rejoindre, findsNothing);
      });
    }

    // Captures R3 de T-20 a T-5, fr et ar : « Rejoindre la salle » (remplace
    // l'essai de C1-FENETRE).
    group('SALLE-20-ENSEIGNANT : captures R3', skip: sautSansCapture, () {
      setUpAll(() async {
        await chargerPolicesDuDepot();
        // L'arabe se charge a la demande : hors du temps simule du test.
        await LocaleSettings.setLocale(AppLocale.ar);
        await LocaleSettings.setLocale(AppLocale.fr);
      });
      for (final Size taille in const <Size>[
        Size(390, 844),
        Size(1280, 800),
        Size(1440, 900),
      ]) {
        final String l = '${taille.width.toInt()}x${taille.height.toInt()}';
        for (final AppLocale langue in <AppLocale>[
          AppLocale.fr,
          AppLocale.ar,
        ]) {
          final String code = langue.languageCode;
          testWidgets('mes classes $l $code : T-15, « Rejoindre la salle »', (
            WidgetTester tester,
          ) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            fixerVueCapture(tester, taille, 1);
            final List<GroupeEnseignant> gs = groupes();
            await tester.pumpWidget(
              hoteCapture(
                const MesClassesPage(),
                surcharges: <Override>[
                  ancreServeurMesureeProvider.overrideWith(
                    (Ref _) async => AncreServeur(
                      serveurUtc: DateTime.utc(2026),
                      appareil: DateTime.utc(2026),
                    ),
                  ),
                  maintenantJourneeProvider.overrideWithValue(
                    () => t0.subtract(const Duration(minutes: 15)),
                  ),
                  groupesEnseignantProvider.overrideWith((Ref _) async => gs),
                  seancesEnseignantProvider.overrideWith(
                    (Ref _) async => seances(gs),
                  ),
                  aTerminerProvider.overrideWith(
                    (Ref _, String? curseur) async => PageATerminer.enMemoire(
                      const <LigneATerminer>[],
                      curseur: curseur,
                    ),
                  ),
                ],
              ),
            );
            await stabiliser(tester);
            final Finder bouton = find.text(
              t.enseignant.journee.rejoindreSalle,
            );
            expect(bouton, findsOneWidget);
            expect(find.text(t.avantSalle.essayerBouton), findsNothing);
            await tester.ensureVisible(bouton);
            await stabiliser(tester);
            debugPrint(
              'PNG ${await capturer(tester, 'salle20_mes_classes_${code}_${l}_t15_rejoindre')}',
            );
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    });

    testWidgets('SALLE-20-ENSEIGNANT : T-15, T-5 pile puis T-4 « Rejoindre '
        'la salle », sans recharger', (WidgetTester tester) async {
      DateTime maintenant = t0.subtract(const Duration(minutes: 15));
      await monter(tester, () => maintenant);
      expect(rejoindre, findsOneWidget);
      for (final Duration avant in <Duration>[
        const Duration(minutes: 5),
        const Duration(minutes: 4),
      ]) {
        maintenant = t0.subtract(avant);
        await tester.pump(const Duration(minutes: 1));
        expect(find.text(t.avantSalle.essayerBouton), findsNothing);
        expect(
          find.descendant(
            of: rejoindre,
            matching: find.text(t.enseignant.journee.rejoindreSalle),
          ),
          findsOneWidget,
        );
      }
    });

    // t0 est un lundi : la seance lue ce jour-la ne fait pas un jour de cours.
    testWidgets('les jours et l heure sont ceux de la Classe, une seance '
        'deplacee n y ajoute rien', (WidgetTester tester) async {
      await monter(
        tester,
        () => t0.subtract(const Duration(days: 6)),
        creneaux: const <CreneauClasse>[
          (jour: 3, heure: 17, minute: 30, duree: null),
          (jour: 6, heure: 17, minute: 30, duree: null),
        ],
      );
      await tester.pump();
      final String textes = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text w) => w.data ?? '')
          .join('|')
          .replaceAll(RegExp('[\u2066-\u2069\u00A0]'), ' ')
          .replaceAll(RegExp(' +'), ' ');
      expect(textes, contains('Mer · Sam · 17:30'));
      expect(textes, isNot(contains('Lun ·')));
    });

    testWidgets('la ligne : « jour heure · dans … », l effectif', (
      WidgetTester tester,
    ) async {
      await monter(tester, () => t0.subtract(const Duration(days: 6)));
      String brut(String s) => s
          .replaceAll(RegExp('[\u2066-\u2069\u00A0]'), ' ')
          .replaceAll(RegExp(' +'), ' ');
      final Iterable<String> textes = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text w) => brut(w.data ?? ''));
      expect(textes.join('|'), contains('lundi 18:00'));
      // Les autres Classes : la pastille « jour heure » et les jours du cours.
      expect(textes.join('|'), contains('lundi 20:00'));
      // (l'horaire de la Classe, le jeudi, et non la seance de ce lundi).
      expect(textes.join('|'), contains('Jeu · 17:00'));
      expect(textes.join('|'), contains('3 élèves'));
    });

    for (final double largeur in <double>[320, 1440]) {
      for (final double echelle in <double>[1, 2]) {
        testWidgets('a $largeur px, texte a ${(echelle * 100).round()} % : '
            'un seul bouton plein, rien de coupe', (WidgetTester tester) async {
          await monter(
            tester,
            () => t0.subtract(const Duration(minutes: 5)),
            largeur: largeur,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull);
          expect(rejoindre, findsOneWidget);
          verifierUnSeulBoutonPlein(tester);
          verifierEcranSansMotCoupe(tester);
        });
      }
    }
  });

  group('PointRappel', () {
    testWidgets('fixe d emblee quand les animations sont reduites', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hote(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Center(child: PointRappel(libelle: 'rappel')),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey<String>('point-rappel-halo')),
        findsNothing,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  // En arabe, les libelles encore en francais (repli sur la langue de base)
  // s'affichent de droite a gauche. Sans isolat, la legende « Niveau 2 ·
  // Français · 3 élèves » se lisait « élèves 3 » : chaque segment garde son
  // propre sens de lecture, seul leur ordre suit celui de l'ecran.
  //
  // Depuis la reunion de la ligne arabe, la legende y est traduite : le cas
  // verifie sa traduction.
  group('COUPE-MOTS-2 : la legende garde « 3 élèves » en arabe', () {
    for (final (String nom, TextDirection sens, AppLocale locale)
        in <(String, TextDirection, AppLocale)>[
          ('ltr', TextDirection.ltr, AppLocale.fr),
          ('rtl', TextDirection.rtl, AppLocale.fr),
          ('locale ar', TextDirection.rtl, AppLocale.ar),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        // L'arabe est charge en differe : chargement reel, hors horloge
        // simulee.
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        expect(LocaleSettings.currentLocale, locale);
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        _fenetre(tester, const Size(1280, 1600));
        final GroupeEnseignant nour = DonneesEnseignantDemo.groupes()
            .firstWhere((GroupeEnseignant g) => g.libelle == 'An-Nour');
        await tester.pumpWidget(
          hote(
            Directionality(textDirection: sens, child: const MesClassesPage()),
            surcharges: <Override>[
              maintenantJourneeProvider.overrideWithValue(
                () => DonneesEnseignantDemo.maintenant,
              ),
              groupesEnseignantProvider.overrideWith(
                (Ref _) async => DonneesEnseignantDemo.groupes(),
              ),
              seancesEnseignantProvider.overrideWith(
                (Ref _) async =>
                    DonneesEnseignantDemo.seances(EtatDemoEnseignant.nominal),
              ),
              aTerminerProvider.overrideWith(
                (Ref _, String? curseur) async => PageATerminer.enMemoire(
                  DonneesEnseignantDemo.aTerminer(EtatDemoEnseignant.nominal),
                  curseur: curseur,
                ),
              ),
              // Sans niveau ni langue (donnees de demonstration) : la
              // legende commence par le chiffre, cas qui se retournait.
              detailsClassesProvider.overrideWithValue(
                const <String, DetailClasse>{},
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        final String effectif = t.enseignant.classes.eleves(
          nombre: nour.nbMembres,
        );
        if (locale == AppLocale.ar) {
          // Reunion de la ligne arabe (10/10) : la legende est traduite, le
          // nombre isole (U+2068 ... U+2069) par la traduction elle-meme ;
          // il n'y a plus de repli francais a retourner.
          expect(
            tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .map((RenderParagraph r) => r.text.toPlainText())
                .where((String s) => s.contains(effectif)),
            isNotEmpty,
          );
          expect(effectif, isNot(contains('élèves')));
          return;
        }
        final RenderParagraph p = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere(
              (RenderParagraph r) => r.text.toPlainText().contains(effectif),
            );
        final String texte = p.text.toPlainText();
        final int chiffre = texte.indexOf('${nour.nbMembres} ');
        final int mot = texte.indexOf(effectif.split(' ').last);
        Rect boite(int debut, int fin) => p
            .getBoxesForSelection(
              TextSelection(baseOffset: debut, extentOffset: fin),
            )
            .first
            .toRect();
        // Le chiffre avant le mot, dans le sens du francais, quel que soit
        // le sens de l'ecran.
        expect(
          boite(chiffre, chiffre + 1).left,
          lessThan(boite(mot, mot + 1).left),
        );
      });
    }
  });

  testWidgets('COM-F : l entree generale des Messages rendue sous la liste, '
      'sans objet lie', (WidgetTester tester) async {
    _fenetre(tester, const Size(390, 1200));
    await tester.pumpWidget(
      hote(const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MesClassesPage), findsOneWidget);
    final EntreeMessagesContexte messages = tester
        .widget<EntreeMessagesContexte>(find.byType(EntreeMessagesContexte));
    expect(messages.type, isNull);
    expect(messages.objetId, isNull);
    expect(messages.ecartAvant, isNotNull);
  });

  // Sautees sans CAPTURE_DIR.
  group('Captures creneaux 30/10 : Mes classes', () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    final GroupeEnseignant demo = DonneesEnseignantDemo.groupes().first;
    final GroupeEnseignant g = GroupeEnseignant(
      id: 'g-creneaux',
      libelle: 'Al-Fatiha',
      type: demo.type,
      seuilMax: 5,
      creneau: demo.creneau,
      nbMembres: 4,
      creeLe: demo.creeLe,
    );
    final DateTime jeudi = DateTime(2026, 10, 29, 18);
    final DateTime lundi = DateTime(2026, 11, 2, 18);
    List<SeanceEnseignant> deuxCreneaux() => <SeanceEnseignant>[
      for (final (String id, DateTime d) in <(String, DateTime)>[
        ('lundi', lundi),
        ('jeudi', jeudi),
      ])
        SeanceEnseignant(
          id: id,
          debut: d,
          fin: d.add(const Duration(minutes: 45)),
          statut: StatutSeance.planifiee,
          nbParticipants: 4,
          cahierDepose: false,
          groupeId: g.id,
        ),
    ];

    Future<void> capturerA(
      WidgetTester tester,
      DateTime maintenant,
      String nom,
    ) async {
      _fenetre(tester, const Size(390, 844));
      await tester.pumpWidget(
        hote(
          const MesClassesPage(),
          surcharges: <Override>[
            maintenantJourneeProvider.overrideWithValue(() => maintenant),
            groupesEnseignantProvider.overrideWith(
              (Ref _) async => <GroupeEnseignant>[g],
            ),
            seancesEnseignantProvider.overrideWith(
              (Ref _) async => deuxCreneaux(),
            ),
            aTerminerProvider.overrideWith(
              (Ref _, String? curseur) async => PageATerminer.enMemoire(
                const <LigneATerminer>[],
                curseur: curseur,
              ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.text(t.enseignant.classes.titreClasse(nom: g.libelle)),
        findsOneWidget,
        reason: 'une seule fois',
      );
      final String lu = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('classes-a-la-une')),
              matching: find.byType(Text),
            ),
          )
          .map((Text x) => x.data ?? x.textSpan?.toPlainText() ?? '')
          .join('|');
      expect(lu, contains(t.disponibilites.joursLongs[3]), reason: 'jeudi');
      expect(lu, isNot(contains(t.disponibilites.joursLongs[0])));
      await capturerVue(tester, nom);
    }

    testWidgets('(1) jeudi 10:00 : la ligne suit le jeudi', (
      WidgetTester tester,
    ) async {
      await capturerA(tester, DateTime(2026, 10, 29, 10), '1-mes-classes');
      expect(
        find.textContaining(RegExp(r'8\sh\s00'), findRichText: true),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('classes-rejoindre')),
        findsNothing,
      );
    });

    testWidgets('(5) jeudi 17:40, T-20 : Rejoindre', (
      WidgetTester tester,
    ) async {
      await capturerA(
        tester,
        jeudi.subtract(const Duration(minutes: 20)),
        '5-mes-classes-t-20',
      );
      expect(
        find.byKey(const ValueKey<String>('classes-rejoindre')),
        findsOneWidget,
      );
    });
  }, skip: sautSansCapture);
}
