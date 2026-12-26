import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/apprendre/corps_documents.dart';
import 'package:rewayah_academy/core/apprendre/livres_a_venir.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart'
    show avisEphemereProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_position.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/contenu_arabe.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/port_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/vignettes_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/vue_catalogue.dart';
import 'package:rewayah_academy/core/tc_telechargement/download_asset.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_etat_offline.dart';
import 'package:rewayah_academy/core/theme/app_typography.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';
import 'package:rewayah_academy/core/widgets/menu_filtre.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/tc_catalogue/bibliotheque_page.dart';
import 'package:rewayah_academy/features/tc_catalogue/carte_ressource.dart';
import 'package:rewayah_academy/features/tc_catalogue/detail_ressource_page.dart';
import 'package:rewayah_academy/features/tc_catalogue/surface_bibliotheque.dart';
import 'package:rewayah_academy/features/tc_catalogue/vignette_ressource.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show attendreAvisEchec, hote, hoteRoutant;
import '../../support/hors_ligne_une_fois.dart';
import 'faux/faux_ports_b.dart';
import 'support/hote_b.dart';

/// La surface, posee dans une boite bornee : c'est ce que fait `PageShell` en
/// mode non defilant.
Widget surface({
  String? groupeId,
  ContexteDecouverte contexte = ContexteDecouverte.horsClasse,
  void Function(LibraryResource, ContentPosition?)? onChoisir,
}) => Scaffold(
  body: SurfaceBibliotheque(
    contexte: contexte,
    groupeId: groupeId,
    onChoisir: onChoisir ?? (LibraryResource _, ContentPosition? _) {},
  ),
);

/// Les documents montres, en grille ou en liste ; pas les emplacements des
/// livres a venir.
Finder _documents() => find.byWidgetPredicate(
  (Widget w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('planche-doc-') &&
      !(w.key! as ValueKey<String>).value.startsWith('planche-doc-a-venir'),
);

/// Un document dont la direction a depose l'image.
class _UneImage implements PortVignettes {
  const _UneImage();

  static const String adresse = 'https://vignettes.exemple/r1.webp';

  @override
  Future<Uri?> urlDe(String resourceId) async => Uri.parse(adresse);
}

/// L'emplacement d'un livre a venir.
Finder _aVenir(String age) =>
    find.byKey(ClesDocuments.document('a-venir-$age'));

void main() {
  group('Bibliotheque : les etats de la liste', () {
    testWidgets('catalogue vide : un vide subi, sans bouton', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);

      await tester.pumpWidget(
        hoteB(surface(), surcharges: surchargesCatalogue()),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.tc.bibliotheque.vide.message), findsOneWidget);
      expect(find.text(t.tc.bibliotheque.vide.invitation), findsOneWidget);
      expect(_documents(), findsNothing);
      // Rien a mettre en grille ou en liste : le choix n'est pas offert.
      expect(find.byKey(ClesDocuments.grille), findsNothing);
    });

    testWidgets(
      'une ressource : sa couverture et son titre, sans mot inutile',
      (WidgetTester tester) async {
        fenetreTelephone(tester);

        await tester.pumpWidget(
          hoteB(
            surface(),
            surcharges: surchargesCatalogue(
              ressources: <LibraryResource>[
                ressource(id: 'r1', titre: 'Alphabet arabe'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(_documents(), findsOneWidget);
        expect(find.text('Alphabet arabe'), findsOneWidget);
        // La couverture est calculee, pas une icone generique partagee.
        expect(find.byType(VignetteRessource), findsOneWidget);
        // Ni le type, ni un etat hors ligne qui n'apprend rien.
        expect(find.text(t.tc.bibliotheque.type.lecon), findsNothing);
        expect(find.text(t.apprendre.bibliotheque.type.document), findsNothing);
        expect(find.text(t.tc.bibliotheque.offline.aTelecharger), findsNothing);
        expect(find.text(t.tc.bibliotheque.offline.indisponible), findsNothing);
      },
    );

    testWidgets('un document qui a une image la garde : dans la Bibliotheque, '
        'sur sa carte et sur sa page', (WidgetTester tester) async {
      fenetreTelephone(tester);
      final LibraryResource r = ressource(
        id: 'r1',
        titre: 'Alphabet arabe',
        aVignette: true,
      );
      for (final Widget page in <Widget>[
        surface(),
        Scaffold(body: CarteRessource(ressource: r, etatOffline: null)),
        const DetailRessourcePage(resourceId: 'r1'),
      ]) {
        await tester.pumpWidget(
          hoteB(
            page,
            surcharges: <Override>[
              ...surchargesCatalogue(ressources: <LibraryResource>[r]),
              portVignettesProvider.overrideWithValue(const _UneImage()),
            ],
          ),
        );
        await tester.pumpAndSettle();
        final String ou = '${page.runtimeType}';
        final Finder vignette = find.byType(VignetteRessource);
        Finder dedans(bool Function(Widget w) quoi) => find.descendant(
          of: vignette,
          matching: find.byWidgetPredicate(quoi),
        );
        final Finder image = dedans(
          (Widget w) =>
              w is Image &&
              w.image is NetworkImage &&
              (w.image as NetworkImage).url == _UneImage.adresse,
        );
        expect(image, findsOneWidget, reason: ou);
        // D'un bord a l'autre, et devant tout le reste.
        expect(tester.getRect(image), tester.getRect(vignette), reason: ou);
        expect(
          dedans((Widget w) => w is Icon || w is Image).evaluate().last.widget,
          isA<Image>(),
          reason: ou,
        );
        // Dessous, rien a charger, et pas de titre qui disparaitrait.
        expect(dedans((Widget w) => w is ImageDuSite), findsNothing);
        expect(
          find.descendant(
            of: vignette,
            matching: find.text('Alphabet arabe', findRichText: true),
          ),
          findsNothing,
          reason: ou,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('une copie gardee sur l appareil se dit, en un mot', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);
      await tester.pumpWidget(
        hoteB(
          surface(),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[ressource(id: 'r1')],
            etats: <String, EtatOffline>{'r1': EtatOffline.telecharge},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.tc.bibliotheque.offline.telecharge), findsOneWidget);
    });

    testWidgets(
      'la grille par defaut, la liste d un geste, comme chez l eleve',
      (WidgetTester tester) async {
        fenetreTelephone(tester);
        await tester.pumpWidget(
          hoteB(
            surface(),
            surcharges: surchargesCatalogue(
              ressources: <LibraryResource>[
                ressource(id: 'r1', titre: 'Un'),
                ressource(id: 'r2', titre: 'Deux'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        Rect doc(String id) =>
            tester.getRect(find.byKey(ClesDocuments.document(id)));
        expect(doc('r1').top, doc('r2').top, reason: 'cote a cote');
        expect(find.byType(AppCard), findsNothing);
        await tester.tap(find.byKey(ClesDocuments.liste));
        await tester.pumpAndSettle();
        expect(doc('r1').left, doc('r2').left, reason: 'l un sous l autre');
        expect(
          find.descendant(of: _documents(), matching: find.byType(AppCard)),
          findsNWidgets(2),
        );
      },
    );

    testWidgets('couverture manquante : la vignette reste distincte', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);

      await tester.pumpWidget(
        hoteB(
          surface(),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(
                id: 'aa',
                titre: 'Premier support',
                titreCourt: 'Premier support',
              ),
              ressource(
                id: 'zz',
                titre: 'Second support',
                titreCourt: 'Second support',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Aucune des deux n'a de `cover_asset`, et pourtant on les distingue :
      // chacune porte son titre, dans l'image (repli controle de la spec 6.1).
      for (final String titre in <String>[
        'Premier support',
        'Second support',
      ]) {
        expect(
          find.descendant(
            of: find.byType(VignetteRessource),
            matching: find.text(titre, findRichText: true),
          ),
          findsOneWidget,
          reason: titre,
        );
      }
    });

    testWidgets('lecture en echec : un etat de panne, pas un catalogue vide', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);

      await tester.pumpWidget(
        hoteB(
          surface(),
          surcharges: surchargesCatalogue(catalogue: CatalogueEnEchec()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.tc.bibliotheque.indisponible.message), findsOneWidget);
      expect(find.text(t.tc.bibliotheque.vide.message), findsNothing);
      expect(
        find.text(t.tc.bibliotheque.indisponible.invitation),
        findsOneWidget,
      );
      expect(causesAffirmees(), findsNothing);
    });
  });

  group('Bibliotheque : cartes separees de 16 (K-55)', () {
    for (final double largeur in <double>[320, 1440]) {
      testWidgets('les cartes de ressource ne se collent pas a $largeur px', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = Size(largeur, 4000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          hoteB(
            surface(),
            surcharges: surchargesCatalogue(
              ressources: <LibraryResource>[
                ressource(id: 'r1', titre: 'Alphabet arabe'),
                ressource(id: 'r2', titre: 'Regles du meem'),
                ressource(id: 'r3', titre: 'Le Coran'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(ClesDocuments.liste));
        await tester.pumpAndSettle();
        final int n = verifierAucuneCarteCollee(
          tester,
          estCarte: (Widget w) => w is AppCard,
        );
        expect(n, 3 + livresAVenir().length);
      });
    }
  });

  group('Bibliotheque : dans la langue de la personne', () {
    testWidgets('en arabe, un livre de l academie se nomme et se cherche en '
        'arabe ; un contenu francais se lit de gauche a droite, aligne avec '
        'le reste', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      fenetreHaute(tester);
      const String priere = 'c1a55e00-0000-4000-8000-000000000004';
      const String phrase = 'Une phrase.';
      await tester.pumpWidget(
        hoteB(
          Directionality(textDirection: TextDirection.rtl, child: surface()),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(
                id: priere,
                titre: 'La prière',
                description: 'Les gestes.',
              ),
              ressource(id: 'r2', titre: 'Un livret', description: phrase),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final String nom = t.livresClasse.titres.priere;
      expect(contientArabe(nom), isTrue);
      for (final Key vue in <Key>[ClesDocuments.grille, ClesDocuments.liste]) {
        await tester.tap(find.byKey(vue));
        await tester.pumpAndSettle();
        expect(find.text('La prière'), findsNothing);
        expect(find.text('Les gestes.'), findsNothing);
        expect(find.text(nom), findsOneWidget, reason: '$vue');
        // Les mots de l'application gardent la police de l'interface.
        expect(
          tester.widget<Text>(find.text(nom)).style?.fontFamily,
          isNot(AppFontFamily.arabeMushaf),
        );
        expect(
          Directionality.of(tester.element(find.text(phrase))),
          TextDirection.ltr,
        );
        // Le debut de la page est a droite : les deux textes y commencent.
        expect(
          tester.getRect(find.text(phrase)).right,
          closeTo(tester.getRect(find.text('Un livret')).right, 0.5),
        );
      }
      await tester.enterText(find.byType(TextField), nom);
      await tester.pumpAndSettle();
      expect(_documents(), findsOneWidget);
      expect(find.byKey(ClesDocuments.document(priere)), findsOneWidget);
    });
  });

  group('Bibliotheque : chaque ecran a sa mise en page', () {
    testWidgets('la liste : une colonne, deux des la tablette ; les '
        'couvertures : quatre a 1024 ; les livres a venir, jamais un seul a la '
        'ligne', (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final double largeur in <double>[390, 600, 768, 1024, 1180, 1440]) {
        tester.view.physicalSize = Size(largeur, 4000);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          hoteB(
            surface(),
            surcharges: surchargesCatalogue(
              ressources: <LibraryResource>[
                for (int i = 0; i < 4; i++)
                  ressource(id: 'r$i', titre: 'Le livre $i'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        Map<double, int> rangees(Finder f) {
          final Map<double, int> parHaut = <double, int>{};
          for (final Element e in f.evaluate()) {
            final double haut = tester
                .getTopLeft(find.byWidget(e.widget))
                .dy
                .roundToDouble();
            parHaut[haut] = (parHaut[haut] ?? 0) + 1;
          }
          return parHaut;
        }

        final Finder aVenir = find.byWidgetPredicate(
          (Widget w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'planche-doc-a-venir',
              ),
        );
        await tester.tap(find.byKey(ClesDocuments.grille));
        await tester.pumpAndSettle();
        expect(
          rangees(aVenir).values,
          largeur < 600 ? <int>[2, 2] : <int>[4],
          reason: 'grille, $largeur',
        );
        expect(
          rangees(_documents()).values.first,
          largeur < 768
              ? 2
              : largeur < 1024
              ? 3
              : 4,
          reason: 'grille, $largeur',
        );
        await tester.tap(find.byKey(ClesDocuments.liste));
        await tester.pumpAndSettle();
        final int colonnes = largeur < 768 ? 1 : 2;
        expect(rangees(_documents()).values.toSet(), <int>{
          colonnes,
        }, reason: 'liste, $largeur');
        expect(rangees(aVenir).values.toSet(), <int>{
          colonnes,
        }, reason: 'liste, $largeur');
      }
    });
  });

  group('Bibliotheque : les livres a venir', () {
    testWidgets('comme chez l eleve : apres les documents ; un appui dit qu '
        'ils se preparent, et rien d autre', (WidgetTester tester) async {
      fenetreHaute(tester);
      int choisis = 0;
      await tester.pumpWidget(
        hoteB(
          surface(
            onChoisir: (LibraryResource _, ContentPosition? _) => choisis++,
          ),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(id: 'r1', titre: 'Un'),
              ressource(id: 'r2', titre: 'Deux', rayon: codeRayonPlusLoin),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final c = t.apprendre.bibliotheque;
      for (final Key vue in <Key>[ClesDocuments.grille, ClesDocuments.liste]) {
        await tester.tap(find.byKey(vue));
        await tester.pumpAndSettle();
        expect(find.text(c.rayonCours), findsOneWidget);
        expect(find.text(c.rayonPlusLoin), findsOneWidget);
        double haut(Finder f) => tester.getTopLeft(f).dy;
        final double cours = haut(find.text(c.rayonCours));
        final double plusLoin = haut(find.text(c.rayonPlusLoin));
        final double un = haut(find.byKey(ClesDocuments.document('r1')));
        final double deux = haut(find.byKey(ClesDocuments.document('r2')));
        expect(cours < un && un < plusLoin && plusLoin < deux, isTrue);
        for (final String age in <String>[
          'enfants',
          'jeunes',
          'adultes',
          'familles',
        ]) {
          expect(haut(_aVenir(age)) >= deux, isTrue, reason: '$vue, $age');
        }
        await tester.tap(_aVenir('familles'));
        await tester.pump();
        expect(
          ProviderScope.containerOf(
            tester.element(find.byType(SurfaceBibliotheque)),
          ).read(avisEphemereProvider),
          c.aVenir.phrase,
        );
        await tester.pumpAndSettle(const Duration(seconds: 1));
        expect(choisis, 0);
      }
    });

    testWidgets('ni dans une recherche, ni dans la salle', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);
      final List<LibraryResource> un = <LibraryResource>[
        ressource(id: 'r1', titre: 'Alphabet arabe'),
      ];
      await tester.pumpWidget(
        hoteB(surface(), surcharges: surchargesCatalogue(ressources: un)),
      );
      await tester.pumpAndSettle();
      expect(_aVenir('enfants'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Alphabet');
      await tester.pumpAndSettle();
      expect(_documents(), findsOneWidget);
      expect(_aVenir('enfants'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        hoteB(
          surface(contexte: ContexteDecouverte.enClasse),
          surcharges: surchargesCatalogue(ressources: un),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alphabet arabe'), findsOneWidget);
      expect(_aVenir('enfants'), findsNothing);
      expect(find.text(t.apprendre.bibliotheque.rayonPlusLoin), findsNothing);
    });
  });

  group('Bibliotheque : recherche et filtres', () {
    List<LibraryResource> trois() => <LibraryResource>[
      ressource(id: 'r1', titre: 'Alphabet arabe', type: TypeRessource.lecon),
      ressource(id: 'r2', titre: 'Règles du meem', type: TypeRessource.pdf),
      ressource(id: 'r3', titre: 'Le Coran', type: TypeRessource.quran),
    ];
    List<LibraryResource> avecUnAudio() => <LibraryResource>[
      ...trois(),
      ressource(id: 'r4', titre: 'Les lettres', type: TypeRessource.audio),
    ];

    testWidgets('une recherche sans resultat propose de tout reafficher', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(surface(), surcharges: surchargesCatalogue(ressources: trois())),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'biologie');
      await tester.pumpAndSettle();

      expect(
        find.text(t.tc.bibliotheque.aucunResultat.message),
        findsOneWidget,
      );
      expect(_documents(), findsNothing);

      await tester.tap(find.text(t.tc.bibliotheque.effacerRecherche).last);
      await tester.pumpAndSettle();

      expect(_documents(), findsNWidgets(3));
    });

    testWidgets('une recherche accentuee trouve sans accent', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(surface(), surcharges: surchargesCatalogue(ressources: trois())),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'regles');
      await tester.pumpAndSettle();

      expect(_documents(), findsOneWidget);
      expect(find.text('Règles du meem'), findsOneWidget);
    });

    testWidgets('un filtre de type restreint la liste, un second geste le '
        'relache', (WidgetTester tester) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(
          surface(),
          surcharges: surchargesCatalogue(ressources: avecUnAudio()),
        ),
      );
      await tester.pumpAndSettle();
      final c = t.apprendre.bibliotheque.type;
      Finder puce(String nom) => find.widgetWithText(FilterPill, nom);

      await tester.tap(puce(c.audio));
      await tester.pumpAndSettle();
      expect(_documents(), findsOneWidget);
      expect(find.text('Les lettres'), findsOneWidget);

      await tester.tap(puce(c.audio));
      await tester.pumpAndSettle();
      expect(_documents(), findsNWidgets(4));

      // « Document » : tout ce qui n'est ni un son, ni une video, ni un lien.
      await tester.tap(puce(c.document));
      await tester.pumpAndSettle();
      expect(_documents(), findsNWidgets(3));
      expect(find.text('Les lettres'), findsNothing);
    });

    testWidgets('un filtre qui ne peut rien changer n est pas offert', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);
      await tester.pumpWidget(
        hoteB(
          surface(),
          surcharges: surchargesCatalogue(
            ressources: trois(),
            etats: <String, EtatOffline>{
              for (final String id in <String>['r1', 'r2', 'r3'])
                id: EtatOffline.indisponible,
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Trois documents, tous d'une sorte, aucun a garder sur l'appareil.
      expect(find.byType(FilterPill), findsNothing);
      expect(find.byType(MenuFiltre<EtatOffline>), findsNothing);
      expect(find.byKey(ClesDocuments.grille), findsOneWidget);
    });
  });

  group('Bibliotheque : hors ligne', () {
    testWidgets(
      'hors ligne, une ressource non telechargee reste visible et dit pourquoi',
      (WidgetTester tester) async {
        fenetreHaute(tester);

        await tester.pumpWidget(
          hoteB(
            surface(),
            surcharges: surchargesCatalogue(
              ressources: <LibraryResource>[ressource(id: 'r1')],
              reseau: FauxServiceReseau(horsLigneRendu: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // En grille comme en liste, et le document ne mene nulle part : un
        // geste qui ne peut pas aboutir n'est pas offert.
        for (final Key vue in <Key>[
          ClesDocuments.grille,
          ClesDocuments.liste,
        ]) {
          await tester.tap(find.byKey(vue));
          await tester.pumpAndSettle();
          expect(_documents(), findsOneWidget);
          expect(
            find.text(t.tc.bibliotheque.message.horsLigneNonTelecharge),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _documents(),
              matching: find.byWidgetPredicate(
                (Widget w) => w is Pressable && w.onPress != null,
              ),
            ),
            findsNothing,
          );
        }
      },
    );

    testWidgets('en ligne, la meme ressource s ouvre', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);
      LibraryResource? choisie;

      await tester.pumpWidget(
        hoteB(
          surface(
            onChoisir: (LibraryResource r, ContentPosition? _) => choisie = r,
          ),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[ressource(id: 'r1')],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_documents());
      await tester.pumpAndSettle();

      expect(choisie?.id, 'r1');
    });
  });

  group('Bibliotheque : plusieurs centaines de ressources', () {
    testWidgets('seules les cartes visibles sont construites', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);

      await tester.pumpWidget(
        hoteB(
          surface(),
          surcharges: surchargesCatalogue(
            ressources: List<LibraryResource>.generate(
              400,
              (int i) => ressource(id: 'r$i', titre: 'Support $i'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // La liste est paresseuse : sans cela, 400 couvertures seraient peintes
      // pour un ecran qui en montre six.
      for (final Key vue in <Key>[ClesDocuments.grille, ClesDocuments.liste]) {
        await tester.tap(find.byKey(vue));
        await tester.pumpAndSettle();
        final int construites = _documents().evaluate().length;
        expect(construites, greaterThan(0));
        expect(construites, lessThan(40));
      }
    });
  });

  group('Bibliotheque : le defilement ne refait rien', () {
    testWidgets('cent documents, dix pas : les memes rangees ; une autre vue, '
        'une autre largeur ou d autres documents les refont', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);
      // Seule la place change (le rail se replie) : la page, elle, ne se refait
      // pas.
      final ValueNotifier<double> place = ValueNotifier<double>(360);
      addTearDown(place.dispose);
      await tester.pumpWidget(
        hoteB(
          ValueListenableBuilder<double>(
            valueListenable: place,
            builder: (BuildContext _, double l, Widget? page) => Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(width: l, child: page),
            ),
            child: surface(),
          ),
          surcharges: surchargesCatalogue(
            ressources: List<LibraryResource>.generate(
              100,
              (int i) => ressource(id: 'r$i', titre: 'Support $i'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Widget rangees() => tester.widget(find.byType(SliverList));
      final Finder page = find.byType(CustomScrollView);
      for (final Key vue in <Key>[ClesDocuments.grille, ClesDocuments.liste]) {
        final Widget precedentes = rangees();
        await tester.tap(find.byKey(vue));
        await tester.pumpAndSettle();
        if (vue == ClesDocuments.liste) {
          expect(rangees(), isNot(same(precedentes)));
        }
        final Widget avant = rangees();
        final Set<String> vues = <String>{};
        for (int pas = 0; pas < 10; pas++) {
          await tester.drag(page, const Offset(0, -300));
          await tester.pump();
          expect(rangees(), same(avant), reason: '$vue, pas $pas');
          vues.addAll(
            _documents().evaluate().map((Element e) => '${e.widget.key}'),
          );
        }
        // La page a bien defile.
        expect(vues.length, greaterThan(8), reason: '$vue');
        await tester.fling(page, const Offset(0, 6000), 12000);
        await tester.pumpAndSettle();
      }
      final Widget etroites = rangees();
      place.value = 330;
      await tester.pumpAndSettle();
      final Widget larges = rangees();
      expect(larges, isNot(same(etroites)));
      await tester.enterText(find.byType(TextField), 'Support 42');
      await tester.pumpAndSettle();
      expect(rangees(), isNot(same(larges)));
      expect(_documents(), findsOneWidget);
    });
  });

  group('Fiche : ce qui est possible, et ce qui ne l est pas', () {
    testWidgets('en arabe, le Coran s y nomme dans la langue de la personne', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      fenetreHaute(tester);
      await tester.pumpWidget(
        hoteB(
          const Directionality(
            textDirection: TextDirection.rtl,
            child: DetailRessourcePage(resourceId: 'coran'),
          ),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(
                id: 'coran',
                titre: 'Le Coran',
                description: 'Le texte entier.',
                type: TypeRessource.quran,
              ),
            ],
            versions: <String, List<ResourceVersion>>{
              'coran': <ResourceVersion>[version(id: 'v', resourceId: 'coran')],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final String nom = t.apprendre.bibliotheque.coran.titre;
      expect(contientArabe(nom), isTrue);
      // Une fois sur la couverture, dans la police du Coran ; une fois a cote,
      // dans celle de l'application.
      expect(
        tester
            .widgetList<Text>(find.text(nom))
            .where(
              (Text x) => x.style?.fontFamily != AppFontFamily.arabeMushaf,
            ),
        hasLength(1),
      );
      expect(find.text(t.apprendre.bibliotheque.coran.edition), findsOneWidget);
      expect(find.text('Le Coran'), findsNothing);
      expect(find.text('Le texte entier.'), findsNothing);
    });

    testWidgets('une ressource invisible pour l appelant est expliquee', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(
          const DetailRessourcePage(resourceId: 'absente'),
          surcharges: surchargesCatalogue(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.tc.bibliotheque.introuvable.message), findsOneWidget);
      expect(find.text(t.tc.bibliotheque.indisponible.message), findsNothing);
    });

    testWidgets('sans artefact, aucun bouton de copie n est rendu', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(
          const DetailRessourcePage(resourceId: 'r1'),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(id: 'r1', titre: 'Alphabet arabe'),
            ],
            versions: <String, List<ResourceVersion>>{
              'r1': <ResourceVersion>[version(id: 'v1', resourceId: 'r1')],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Le bouton n'est pas grise : il n'existe pas, et une phrase prend sa
      // place.
      expect(
        find.text(t.tc.bibliotheque.action.enregistrerCopie),
        findsNothing,
      );
      expect(
        find.text(t.tc.bibliotheque.message.aucunTelechargement),
        findsOneWidget,
      );
    });

    testWidgets('un PDF annonce que son apercu n est pas encore disponible', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(
          const DetailRessourcePage(resourceId: 'r1'),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(id: 'r1', type: TypeRessource.pdf),
            ],
            versions: <String, List<ResourceVersion>>{
              'r1': <ResourceVersion>[version(id: 'v1', resourceId: 'r1')],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.tc.bibliotheque.detail.apercuIndisponible),
        findsOneWidget,
      );
    });

    testWidgets('LOT 4 : sous la couche des avis, le telechargement '
        'impossible est un echec (icone d echec)', (WidgetTester tester) async {
      fenetreHaute(tester);
      await tester.pumpWidget(
        hote(
          const DetailRessourcePage(resourceId: 'r1'),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[ressource(id: 'r1')],
          ),
          avis: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.tc.bibliotheque.action.telecharger));
      await tester.pumpAndSettle();
      attendreAvisEchec(
        tester,
        t.tc.bibliotheque.message.telechargementImpossible,
      );
    });

    testWidgets('un telechargement impossible est dit, pas tu', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(
          const DetailRessourcePage(resourceId: 'r1'),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[ressource(id: 'r1')],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.tc.bibliotheque.action.telecharger));
      await tester.pumpAndSettle();

      expect(
        find.text(t.tc.bibliotheque.message.telechargementImpossible),
        findsOneWidget,
      );
      // Le retour local se retire seul : on le laisse expirer pour ne pas
      // finir le test sur un minuteur en vol.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('avec un artefact, la copie passe par le selecteur systeme', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);
      final FauxEnregistrementFichier selecteur = FauxEnregistrementFichier();

      await tester.pumpWidget(
        hoteB(
          const DetailRessourcePage(resourceId: 'r1'),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(id: 'r1', titre: 'Règles du meem'),
            ],
            artefacts: <String, List<DownloadAsset>>{
              'v1': <DownloadAsset>[
                artefact(id: 'a1', versionId: 'v1', cle: 'supports/r1.pdf'),
              ],
            },
            octets: <String, List<int>>{
              'supports/r1.pdf': <int>[37, 80, 68, 70],
            },
            enregistrement: selecteur,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.tc.bibliotheque.action.enregistrerCopie));
      await tester.pumpAndSettle();

      // Le nom propose est celui du support, le type MIME celui du format, et
      // aucun chemin n'est fabrique : c'est le systeme qui choisit ou ecrire.
      expect(selecteur.appels.single.nom, 'Règles du meem.pdf');
      expect(selecteur.appels.single.mime, 'application/pdf');
      expect(selecteur.appels.single.taille, 4);
      expect(
        find.text(t.tc.bibliotheque.message.copieEnregistree),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('une ressource sans version publiee le dit', (
      WidgetTester tester,
    ) async {
      fenetreHaute(tester);

      await tester.pumpWidget(
        hoteB(
          const DetailRessourcePage(resourceId: 'r1'),
          surcharges: surchargesCatalogue(
            ressources: <LibraryResource>[
              ressource(id: 'r1', versionCourante: null),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.tc.bibliotheque.detail.sansVersion), findsOneWidget);
    });
  });

  // « Rien de gros ne reste colle au-dessus du contenu. Le titre, les filtres et
  // les explications defilent avec la page » (directeur, 01/11/2026).
  group('Bibliotheque : le titre defile avec les livres', () {
    for (final Size ecran in const <Size>[
      Size(390, 844),
      Size(768, 1024),
      Size(1280, 900),
    ]) {
      testWidgets('${ecran.width.round()} : il part, il revient a sa place, et '
          'la page n a qu une barre de defilement', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = ecran;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hoteB(
            const BibliothequePage(),
            surcharges: surchargesCatalogue(
              ressources: List<LibraryResource>.generate(
                100,
                (int i) => ressource(id: 'r$i', titre: 'Support $i'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final Finder titre = find.text(t.tc.bibliotheque.titre);
        final Rect avant = tester.getRect(titre);
        expect(avant.top, greaterThan(0));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
        await tester.pumpAndSettle();
        // Parti avec la page, et les documents prennent sa place.
        expect(titre.hitTestable(), findsNothing);
        expect(
          _documents().evaluate().map(
            (Element e) => tester.getRect(find.byWidget(e.widget)).top,
          ),
          contains(lessThan(avant.bottom)),
        );
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(0, 3000),
          9000,
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(titre), avant);
        expect(
          find.byWidgetPredicate(
            (Widget w) => w is Scrollable && w.axis == Axis.vertical,
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('sans document, en panne ou pendant le chargement, il est la', (
      WidgetTester tester,
    ) async {
      fenetreTelephone(tester);
      for (final PortCatalogue? catalogue in <PortCatalogue?>[
        null,
        CatalogueEnEchec(),
      ]) {
        await tester.pumpWidget(
          hoteB(
            const BibliothequePage(),
            surcharges: surchargesCatalogue(catalogue: catalogue),
          ),
        );
        await tester.pump();
        expect(find.text(t.tc.bibliotheque.titre), findsOneWidget);
        await tester.pumpAndSettle();
        expect(
          find.text(t.tc.bibliotheque.titre).hitTestable(),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('320 texte x2 (polices du depot)', () {
    setUpAll(chargerPolicesDuDepot);
    for (final TextDirection sens in TextDirection.values) {
      testWidgets('320 texte x2, ${sens.name} : aucun mot coupe ni tronque', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = const Size(320, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hoteRoutant(
            depart: '/',
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext _, GoRouterState _) =>
                    const BibliothequePage(),
              ),
            ],
            surcharges: surchargesCatalogue(catalogue: CatalogueEnEchec()),
            direction: sens,
            echelle: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(t.tc.bibliotheque.rechercheIndication),
          findsOneWidget,
        );
        verifierAucunMotCoupe(tester, find.byType(MaterialApp));
      });
    }
  });

  // Sautees sans CAPTURE_DIR.
  group('Capture EA-HL-DOUBLE-1f', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String, Size, ThemeMode, double, TextDirection, bool) cas
        in <(String, Size, ThemeMode, double, TextDirection, bool)>[
          (
            '390_clair',
            const Size(390, 844),
            ThemeMode.light,
            1,
            TextDirection.ltr,
            true,
          ),
          (
            '390_sombre',
            const Size(390, 844),
            ThemeMode.dark,
            1,
            TextDirection.ltr,
            true,
          ),
          (
            '320x2_clair',
            const Size(320, 1200),
            ThemeMode.light,
            2,
            TextDirection.ltr,
            true,
          ),
          (
            '320x2_rtl_clair',
            const Size(320, 1200),
            ThemeMode.light,
            2,
            TextDirection.rtl,
            true,
          ),
          (
            '320x2_rtl_sombre',
            const Size(320, 1200),
            ThemeMode.dark,
            2,
            TextDirection.rtl,
            true,
          ),
          (
            '1440_clair',
            const Size(1440, 900),
            ThemeMode.light,
            1,
            TextDirection.ltr,
            true,
          ),
          (
            '390_en_ligne_clair',
            const Size(390, 844),
            ThemeMode.light,
            1,
            TextDirection.ltr,
            false,
          ),
        ]) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$2, 1);
        await tester.pumpWidget(
          hoteCapture(
            Directionality(
              textDirection: cas.$5,
              child: const BibliothequePage(),
            ),
            surcharges: <Override>[
              ...surchargesCatalogue(catalogue: CatalogueEnEchec()),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(cas.$6),
              ),
            ],
            themeMode: cas.$3,
            echelleTexte: cas.$4,
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.text(t.tc.bibliotheque.indisponible.invitation),
          findsOneWidget,
        );
        expect(causesAffirmees(), findsNothing);
        if (cas.$6) {
          expectHorsLigneUneFois();
        }
        verifierAucunMotCoupe(tester, find.byType(MaterialApp));
        debugPrint(
          'PNG ${await capturer(tester, 'ea_hl_double1f_bibliotheque_echec_${cas.$1}')}',
        );
      });
    }
  });
}
