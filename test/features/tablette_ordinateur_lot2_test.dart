// TABLETTE-ORDINATEUR, lot 2 (directeur, 24/12/2026 : « pour chaque appareil,
// les elements doivent etre dessines pour cet appareil, pas adaptes […] surtout
// pour les tablettes ») : les quatre listes de la direction, Eleves, Familles,
// Classes et Inscriptions, montees dans leur vraie coquille, avec les vraies
// polices, l'heure de La Mecque comprise, sur des donnees inventees.
//
// Ce que ces essais gardent :
//   * a chaque largeur, dans les trois langues, aucun mot coupe et rien ne sort
//     de l'ecran ; aucune largeur ne perd une commande ;
//   * sur une tablette, la liste commence en haut, l'etat se lit a cote du nom,
//     le second filtre des familles se voit, aucun bouton ne couvre une ligne ;
//   * au telephone debout, la page garde sa colonne et son bouton flottant.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/app.dart' show RewayahApp;
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_arrivees.dart'
    show LigneArrivee;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show navigationReplieeProvider;
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/rangee_filtres.dart';
import 'package:rewayah_academy/core/widgets/selecteur_section.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_classes/libelles_classes.dart'
    show nomDeClasse;
import 'package:rewayah_academy/features/admin_classes/vues_classes.dart'
    show CarteClasse;
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_eleves/libelles_eleves.dart'
    show libelleSignal;
import 'package:rewayah_academy/features/admin_eleves/noms_a_verifier_ui.dart'
    show FiltreNomsAVerifier;
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/inscriptions_page.dart';

import '../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../support/garde_coupe_mots_rendu.dart';
import '../support/gestion_eleves/faux_arrivees.dart';
import '../support/gestion_eleves/faux_classes.dart';
import '../support/gestion_eleves/faux_eleves_familles.dart';
import '../support/listes_direction_demo.dart';
import '../support/monter_admin_demo.dart';

enum _Page {
  eleves(RoutesGestionEleves.eleves),
  familles(RoutesGestionEleves.familles),
  classes(RoutesGestionEleves.classes),
  inscriptions(RoutesGestionEleves.inscriptions);

  const _Page(this.route);

  final String route;

  Key ligne(int i) => switch (this) {
    _Page.eleves => ElevesPage.cleLigne('e$i'),
    _Page.familles => FamillesPage.cleLigne('f$i'),
    _Page.classes => ClassesPage.cleLigne('c$i'),
    _Page.inscriptions => InscriptionsPage.cleLigne(
      'CAND-${(i + 1).toString().padLeft(5, '0')}',
    ),
  };
}

const Size _telephone = Size(390, 844);
const Size _debout = Size(768, 1024);
const Size _couchee = Size(1024, 768);

/// Une largeur, avec la hauteur de l'appareil qui la porte.
Size _ecran(double largeur) => Size(
  largeur,
  largeur < 1000
      ? 1024
      : largeur < 1200
      ? 768
      : 900,
);

Future<void> _ouvrir(
  WidgetTester tester,
  _Page page,
  Size taille, {
  double echelle = 1,
  AppLocale langue = AppLocale.fr,
  List<Override>? lectures,
  String? adresse,
}) async {
  if (langue != AppLocale.fr) {
    await tester.runAsync(() => LocaleSettings.setLocale(langue));
    addTearDown(
      () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
    );
  }
  await monterAdminDemo(
    tester,
    route: adresse ?? page.route,
    taille: taille,
    echelle: echelle,
    plus: lectures ?? surchargesListesDirection(),
  );
}

/// Les lignes entieres a l'ecran.
List<Rect> _lignes(WidgetTester tester, _Page page, Size taille) => <Rect>[
  for (int i = 0; i < 34; i++)
    if (find.byKey(page.ligne(i)).evaluate().isNotEmpty)
      if (tester.getRect(find.byKey(page.ligne(i)).first) case final Rect r
          when r.top >= 0 && r.bottom <= taille.height)
        r,
];

void _sansDefaut(WidgetTester tester) =>
    expect(defautsDeTexte(tester, ligneVisuelleRtl: false), isEmpty);

/// Le nom que porte la ligne [i].
String _nom(_Page page, int i) => switch (page) {
  _Page.eleves => '${elevesDemo()[i].prenom} ${elevesDemo()[i].nom}',
  _Page.familles => famillesDemo()[i].nom,
  _Page.classes => nomDeClasse(classesDemo()[i]),
  _Page.inscriptions => arriveesDemo()[i].nom,
};

Finder _dans(_Page page, int i, Finder quoi) =>
    find.descendant(of: find.byKey(page.ligne(i)), matching: quoi);

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('Aucun mot coupe, rien ne sort de l\'ecran, aucune commande perdue', () {
    void verifier(
      _Page page,
      double largeur, {
      AppLocale langue = AppLocale.fr,
    }) {
      testWidgets('${page.name} ${largeur.toInt()} ${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await _ouvrir(tester, page, _ecran(largeur), langue: langue);
        _sansDefaut(tester);
        // Le choix de vue et la recherche se voient a toutes les largeurs ; la
        // recherche des inscriptions est rangee sous « Filtres » a partir de
        // 1200, comme avant.
        expect(
          find.byWidgetPredicate((Widget w) => w is SelecteurSection),
          findsWidgets,
        );
        if (page != _Page.inscriptions || largeur < 1200) {
          expect(find.byType(ChampRecherche).hitTestable(), findsOneWidget);
        }
        if (page == _Page.classes) {
          expect(find.byKey(ClassesPage.cleCreer).hitTestable(), findsOne);
          expect(find.byKey(ClassesPage.cleReglages).hitTestable(), findsOne);
        }
        if (page == _Page.eleves) {
          expect(find.byKey(ElevesPage.cleMesVues).hitTestable(), findsOne);
        }
      });
    }

    for (final _Page page in _Page.values) {
      for (final double largeur in <double>[
        768,
        1024,
        1120,
        1200,
        1279,
        1280,
        1366,
        1440,
      ]) {
        verifier(page, largeur);
      }
      for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.en]) {
        for (final double largeur in <double>[768, 1024, 1200, 1440]) {
          verifier(page, largeur, langue: langue);
        }
      }
    }
  });

  group('Texte x2', () {
    for (final _Page page in _Page.values) {
      for (final Size taille in <Size>[_debout, const Size(1280, 900)]) {
        testWidgets('${page.name} ${taille.width.toInt()}', (
          WidgetTester tester,
        ) async {
          await _ouvrir(tester, page, taille, echelle: 2);
          _sansDefaut(tester);
        });
      }
    }
  });

  group('Tablette, les autres etats : rien n\'est coupe', () {
    for (final _Page page in _Page.values) {
      for (final Size taille in <Size>[_debout, _couchee]) {
        testWidgets('${page.name} ${taille.width.toInt()} vide : les commandes '
            'restent', (WidgetTester tester) async {
          await _ouvrir(
            tester,
            page,
            taille,
            lectures: surchargesListesDirection(
              eleves: FauxEleves(),
              familles: FauxFamilles(),
              classes: FauxClasses(),
              arrivees: FauxArrivees(<LigneArrivee>[]),
            ),
          );
          _sansDefaut(tester);
          expect(find.byType(EmptyState), findsOneWidget);
          expect(find.byType(ChampRecherche).hitTestable(), findsOneWidget);
        });

        testWidgets('${page.name} ${taille.width.toInt()} en erreur', (
          WidgetTester tester,
        ) async {
          final Exception panne = Exception('panne');
          await _ouvrir(
            tester,
            page,
            taille,
            lectures: surchargesListesDirection(
              eleves: FauxEleves(erreurLecture: panne),
              familles: FauxFamilles(erreurLecture: panne),
              classes: FauxClasses()..erreur = panne,
              arrivees: FauxArrivees(<LigneArrivee>[])..erreurLecture = panne,
            ),
          );
          _sansDefaut(tester);
          expect(find.text(t.commun.reessayer), findsOneWidget);
        });
      }
    }
  });

  group('La liste d\'abord', () {
    // Le haut de la premiere ligne, au plus ; le nombre de lignes entieres, au
    // moins. Avant ce lot, a la tablette couchee, trois eleves se voyaient.
    const Map<_Page, List<(Size, double, int)>> attendu =
        <_Page, List<(Size, double, int)>>{
          _Page.eleves: <(Size, double, int)>[
            (_debout, 240, 9),
            (_couchee, 240, 7),
            (Size(1280, 900), 290, 9),
            (Size(1440, 900), 290, 9),
          ],
          _Page.familles: <(Size, double, int)>[
            (_debout, 384, 9),
            (_couchee, 304, 7),
            (Size(1280, 900), 352, 8),
            (Size(1440, 900), 352, 8),
          ],
          _Page.classes: <(Size, double, int)>[
            (_debout, 300, 8),
            (_couchee, 240, 8),
            (Size(1280, 900), 256, 9),
            (Size(1440, 900), 256, 9),
          ],
          _Page.inscriptions: <(Size, double, int)>[
            (_debout, 232, 12),
            (_couchee, 172, 9),
            (Size(1280, 900), 212, 10),
            (Size(1440, 900), 212, 10),
          ],
        };
    for (final _Page page in _Page.values) {
      for (final (Size taille, double haut, int nombre) in attendu[page]!) {
        testWidgets('${page.name} ${taille.width.toInt()}', (
          WidgetTester tester,
        ) async {
          await _ouvrir(tester, page, taille);
          final List<Rect> lignes = _lignes(tester, page, taille);
          expect(lignes.first.top, lessThanOrEqualTo(haut));
          expect(lignes.length, greaterThanOrEqualTo(nombre));
          if (taille.width < 1200) {
            for (final Rect r in lignes) {
              expect(r.height, greaterThanOrEqualTo(64));
            }
          }
        });
      }
    }
  });

  group('Tablette : l\'etat a cote du nom', () {
    for (final (_Page page, Size taille) in <(_Page, Size)>[
      (_Page.eleves, _debout),
      (_Page.eleves, _couchee),
      (_Page.familles, _debout),
      (_Page.familles, _couchee),
      (_Page.classes, _couchee),
    ]) {
      testWidgets(
        '${page.name} ${taille.width.toInt()}, au meme endroit d\'une '
        'ligne a l\'autre',
        (WidgetTester tester) async {
          await _ouvrir(tester, page, taille);
          final List<double> debuts = <double>[];
          for (int i = 0; i < 6; i++) {
            final Finder etats = _dans(page, i, find.byType(StatusPill));
            if (etats.evaluate().isEmpty) continue;
            final Rect etat = tester.getRect(etats.first);
            final Rect nom = tester.getRect(
              _dans(page, i, find.text(_nom(page, i))),
            );
            expect(etat.left, greaterThan(nom.right));
            debuts.add(etat.left);
          }
          expect(debuts.length, greaterThan(3));
          expect(debuts.toSet(), hasLength(1));
        },
      );
    }

    testWidgets('au telephone, il reste sous le nom', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, _Page.familles, _telephone);
      final Rect ligne = tester.getRect(find.byKey(_Page.familles.ligne(0)));
      final Rect etat = tester.getRect(
        _dans(_Page.familles, 0, find.byType(StatusPill)).first,
      );
      expect(etat.center.dy, greaterThan(ligne.center.dy));
      expect(etat.right, lessThan(ligne.center.dx));
    });
  });

  group('Familles : le second filtre se voit', () {
    for (final double largeur in <double>[768, 1024, 1200, 1280, 1440]) {
      testWidgets('${largeur.toInt()}', (WidgetTester tester) async {
        await _ouvrir(tester, _Page.familles, _ecran(largeur));
        for (final Finder filtre in <Finder>[
          find.byKey(FamillesPage.cleAccesEchus),
          find.byKey(FiltreNomsAVerifier.cle),
        ]) {
          expect(filtre.hitTestable(), findsOneWidget);
          expect(tester.getRect(filtre).right, lessThan(largeur));
        }
      });
    }
  });

  group('Classes', () {
    for (final double largeur in <double>[1200, 1280, 1366, 1440]) {
      testWidgets('${largeur.toInt()} : « Pas encore commencee » laisse le nom '
          'sur une ligne', (WidgetTester tester) async {
        await _ouvrir(tester, _Page.classes, _ecran(largeur));
        // La sixieme classe a un enseignant et pas encore de seance ; la
        // premiere est active.
        double hauteurDuNom(int i) => tester
            .getSize(_dans(_Page.classes, i, find.text(_nom(_Page.classes, i))))
            .height;
        expect(hauteurDuNom(5), hauteurDuNom(0));
        expect(
          tester.getSize(find.byKey(_Page.classes.ligne(5))).height,
          // Sur le plus petit ordinateur, la pastille elle-meme passe a la
          // ligne entre ses mots.
          lessThan(largeur < 1280 ? 84 : 72),
        );
        expect(tester.takeException(), isNull);
      });
    }

    for (final Size taille in <Size>[_debout, _couchee]) {
      testWidgets('${taille.width.toInt()} : « Creer une classe » est dans la '
          'tete et ne couvre aucune ligne', (WidgetTester tester) async {
        await _ouvrir(tester, _Page.classes, taille);
        final Rect creer = tester.getRect(find.byKey(ClassesPage.cleCreer));
        final List<Rect> lignes = _lignes(tester, _Page.classes, taille);
        expect(creer.bottom, lessThan(lignes.first.top));
        expect(find.text(t.ge.classes.creer).hitTestable(), findsOneWidget);
      });
    }

    testWidgets('au telephone, il flotte en bas, au bord de fin', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, _Page.classes, _telephone);
      final Rect creer = tester.getRect(find.byKey(ClassesPage.cleCreer));
      expect(creer.right, _telephone.width - 16);
      expect(creer.top, greaterThan(_telephone.height / 2));
      expect(find.text(t.ge.classes.creer), findsNothing);
    });
  });

  group('Classes en cartes : aucun nom coupe, autant de cartes par rangee '
      'd\'une largeur a l\'autre', () {
    // « Par horaire » dit sept nombres par carte : une seule a 768.
    final Finder horaires = find.byWidgetPredicate(
      (Widget w) => switch (w.key) {
        ValueKey<String>(:final String value) => value.startsWith('horaire-'),
        _ => false,
      },
    );
    for (final (String vue, String choix, Finder cartes, int a768)
        in <(String, String, Finder, int)>[
          ('Grille', 'aff=grille', find.byType(CarteClasse), 2),
          ('Par horaire', 'vue=par_horaire', horaires, 1),
        ]) {
      for (final double largeur in <double>[
        390,
        768,
        1024,
        1120,
        1200,
        1280,
        1440,
      ]) {
        for (final AppLocale langue in AppLocale.values) {
          testWidgets('$vue ${largeur.toInt()} ${langue.languageCode}', (
            WidgetTester tester,
          ) async {
            await _ouvrir(
              tester,
              _Page.classes,
              largeur < 600 ? _telephone : _ecran(largeur),
              langue: langue,
              adresse: '${_Page.classes.route}?$choix',
            );
            _sansDefaut(tester);
            final double haut = tester.getTopLeft(cartes.first).dy;
            final int premiere = <int>[
              for (int i = 0; i < cartes.evaluate().length; i++)
                if (tester.getTopLeft(cartes.at(i)).dy == haut) i,
            ].length;
            expect(premiere, switch (largeur) {
              < 600 => 1,
              768 => a768,
              _ => 2,
            });
          });
        }
      }
    }
  });

  group('Eleves : les menus de la tete', () {
    for (final double largeur in <double>[1200, 1280, 1366, 1440]) {
      testWidgets(
        '${largeur.toInt()} : « Absences repetees » retenu, la cloche '
        'reste a l\'ecran et « Paiement » ne s\'allume pas',
        (WidgetTester tester) async {
          await _ouvrir(tester, _Page.eleves, _ecran(largeur));
          await tester.tap(
            find
                .descendant(
                  of: find.byKey(const ValueKey<String>('eleves-filtre-suivi')),
                  matching: find.text(t.ge.eleves.filtre.suivi),
                )
                .first,
          );
          await stabiliser(tester);
          await tester.tap(
            find.text(libelleSignal(SignalEleve.absencesRepetees)).last,
          );
          await stabiliser(tester);
          expect(tester.takeException(), isNull);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey<String>('eleves-filtre-paiement')),
              matching: find.text(t.ge.eleves.filtre.paiement),
            ),
            findsOneWidget,
          );
          for (final Element e in find.byType(RangeeFiltres).evaluate()) {
            final Rect rangee = tester.getRect(
              find.byElementPredicate((Element x) => identical(x, e)),
            );
            expect(rangee.right, lessThanOrEqualTo(largeur));
          }
        },
      );
    }
  });

  group('Barre laterale repliee, sur un ordinateur', () {
    for (final _Page page in _Page.values) {
      testWidgets(page.name, (WidgetTester tester) async {
        await _ouvrir(tester, page, const Size(1200, 900));
        ProviderScope.containerOf(tester.element(find.byType(RewayahApp)))
            .read(navigationReplieeProvider.notifier)
            .choisir(repliee: true);
        await stabiliser(tester);
        _sansDefaut(tester);
      });
    }
  });
}
