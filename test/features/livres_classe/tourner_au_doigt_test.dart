// Directeur, 26/12/2026, sur son iPad : « Il y a toujours des pages qui sont
// sautees. Et sur l'iPad, le toucher pour changer de page de gauche a droite
// marche parfois et parfois ca ne marche pas. » Rejoue au doigt dans
// l'application construite ; un essai par cause, dans un livre et dans le Coran,
// aux tailles de l'iPad, par le vrai routeur et dans la vraie coquille (le menu
// de cote prend sa place). Puis le meme geste au telephone.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/mouvement/feuilletage.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/widgets/barre_precedent_suivant.dart'
    show FlecheRonde;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

/// L'iPad, puis le grand iPad, debout et couches.
const List<Size> _ipads = <Size>[
  Size(820, 1180),
  Size(1180, 820),
  Size(1024, 1366),
  Size(1366, 1024),
];

/// Un telephone, debout et couche.
const List<Size> _telephones = <Size>[Size(390, 844), Size(844, 390)];

enum _Quoi {
  livre("Juz 'Amma en grands mots"),
  coran('le Coran');

  const _Quoi(this.nom);
  final String nom;
}

/// Un livre ouvert.
class _Ouvert {
  _Ouvert(this.tester, this.quoi, this.ecran, this.routeur);

  final WidgetTester tester;
  final _Quoi quoi;
  final Size ecran;
  final GoRouter routeur;

  /// La zone ou les pages glissent.
  Rect get zone => tester.getRect(find.byType(PageView));
  double get hauteur => zone.top + zone.height * 0.3;

  /// Les pages du livre sous les yeux. Sur un telephone couche, elles depassent
  /// en bas : seule leur place de gauche a droite compte.
  List<int> get _pages => <int>[
    for (final Element e in find.byType(PageLivreClasse).evaluate())
      if (((e.renderObject! as RenderBox)
                      .localToGlobal(e.size!.center(Offset.zero))
                      .dx -
                  zone.center.dx)
              .abs() <
          zone.width / 2)
        (e.widget as PageLivreClasse).numero,
  ]..sort();

  /// La premiere page montree, telle que l'application la garde.
  int get page => switch (quoi) {
    _Quoi.livre => _pages.first,
    _Quoi.coran => ProviderScope.containerOf(
      tester.element(find.byType(MushafPage)),
    ).read(lectureCoranProvider).page,
  };

  /// Combien de pages d'une ouverture a l'autre.
  int get pas {
    if (quoi == _Quoi.livre) return _pages.length;
    return zone.width > zone.height && ecran.shortestSide >= 600 ? 2 : 1;
  }

  /// La page qui defile de haut en bas (telephone couche) ; `null` : elle tient
  /// a l'ecran.
  ScrollPosition? get defile {
    for (final ScrollableState s in tester.stateList<ScrollableState>(
      find
          .descendant(
            of: find.byType(Feuilletage),
            matching: find.byType(Scrollable),
          )
          .hitTestable(),
    )) {
      if (s.position.axis == Axis.vertical && s.position.maxScrollExtent > 0) {
        return s.position;
      }
    }
    return null;
  }

  Offset fleche({required bool suivante}) => tester.getCenter(
    find.byWidgetPredicate(
      (Widget w) => w is FlecheRonde && w.retourne == suivante,
    ),
  );

  /// Un doigt pose en [de], qui va de [chemin] vers la droite et de [descente]
  /// vers le bas en [ms], puis se leve ; [arret] : il s'arrete avant.
  Future<void> glisser(
    double de,
    double chemin, {
    int ms = 200,
    int arret = 0,
    double descente = 0,
    double? y,
    int retard = 0,
  }) async {
    final TestGesture doigt = await tester.createGesture();
    await doigt.down(Offset(de, y ?? hauteur), timeStamp: _heure);
    final int images = (ms / 16).round().clamp(2, 200);
    for (int i = 1; i <= images; i++) {
      await attendre(16, retard: retard);
      await doigt.moveBy(
        Offset(chemin / images, descente / images),
        timeStamp: _heure,
      );
    }
    if (arret > 0) await attendre(arret);
    if (retard > 0) await attendre(4, retard: retard);
    await doigt.up(timeStamp: _heure);
    await tester.pump();
  }

  /// L'heure des doigts : leur vitesse en depend.
  Duration _heure = Duration.zero;

  /// Il passe [ms] pour le doigt ; l'ecran, lui, met [retard] de plus a dessiner
  /// son image.
  Future<void> attendre(int ms, {int retard = 0}) async {
    _heure += Duration(milliseconds: ms);
    await tester.pump(Duration(milliseconds: ms + retard));
  }

  Future<void> repos() => tester.pumpAndSettle();
}

/// Ouvre [quoi] ([livre], quand c'est un livre) a [depart] : au milieu, il y a de
/// la place de chaque cote.
Future<_Ouvert> _ouvrir(
  WidgetTester tester,
  _Quoi quoi,
  Size ecran, {
  LivreClasse livre = LivreClasse.coran,
  int depart = 5,
}) async {
  final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
  final GoRouter routeur = await monterRouteur(
    tester,
    quoi == _Quoi.coran
        ? Routes.eleveCoran
        : '${Routes.tcBibliotheque}/${livre.ressourceId}',
    source: FausseSourceSession(sessionActive(AppRole.student)),
    taille: ecran,
    surcharges: <Override>[
      if (quoi == _Quoi.coran) ...<Override>[
        ...surchargesMadina15(page: depart),
        portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
      ] else ...<Override>[
        memoireLivresClasseProvider.overrideWithValue(
          MemoireLivresClasse(appareil, 'moi'),
        ),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        ...lecteurConnecte(appareil: appareil),
      ],
    ],
  );
  await tester.pumpAndSettle();
  final _Ouvert o = _Ouvert(tester, quoi, ecran, routeur);
  while (o.page < depart) {
    await tester.tapAt(o.fleche(suivante: true));
    await tester.pumpAndSettle();
  }
  return o;
}

void main() {
  servirLeTexteDuCoran();
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });

  for (final _Quoi quoi in _Quoi.values) {
    for (final Size ecran in _ipads) {
      group(
        '${quoi.nom}, ${ecran.width.round()} x ${ecran.height.round()} :',
        () {
          testWidgets('un geste tourne une page, meme d un bout a l autre de l '
              'ecran', (WidgetTester tester) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int pas = o.pas;
            for (final int ms in <int>[120, 400, 1200]) {
              final int avant = o.page;
              final Rect z = o.zone;
              await o.glisser(z.left + 6, ecran.width - 4 - z.left - 6, ms: ms);
              await o.repos();
              expect(o.page, avant + pas, reason: 'suivante, $ms ms');
              await o.glisser(z.right - 6, 4 - z.right + 6, ms: ms);
              await o.repos();
              expect(o.page, avant, reason: 'precedente, $ms ms');
            }
            expect(tester.takeException(), isNull);
          });

          testWidgets('le doigt peut partir de n importe ou : menu de cote, '
              'marge, fleche, page', (WidgetTester tester) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int pas = o.pas;
            final Rect z = o.zone;
            final double fleche = o.fleche(suivante: true).dx;
            for (final (String ou, double x, double? y)
                in <(String, double, double?)>[
                  ('le bord de l ecran', 4, null),
                  ('le menu de cote', 60, null),
                  ('au-dessus de la fleche', fleche, null),
                  ('la fleche', fleche, o.fleche(suivante: true).dy),
                  ('la marge', (fleche + 24 + z.left) / 2, null),
                  ('la page', z.center.dx - 60, null),
                ]) {
              final int avant = o.page;
              await o.glisser(x, 170, y: y);
              await o.repos();
              expect(o.page, avant + pas, reason: ou);
            }
            for (final (String ou, double x) in <(String, double)>[
              ('le bord droit', ecran.width - 3),
              ('la fleche de droite', o.fleche(suivante: false).dx),
            ]) {
              final int avant = o.page;
              await o.glisser(x, -170);
              await o.repos();
              expect(o.page, avant - pas, reason: ou);
            }
            // On est toujours dans le livre.
            expect(find.byType(Feuilletage), findsOneWidget);
            expect(tester.takeException(), isNull);
          });

          testWidgets('un doigt lent, arrete avant de se lever ou en biais '
              'tourne des un cinquieme ; en dessous, la page revient', (
            WidgetTester tester,
          ) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int pas = o.pas;
            final double x = o.zone.center.dx - 60;
            // Un cinquieme de la page, ou deux centimetres sur une grande.
            final double assez = math.min(o.zone.width * 0.18, 100);
            for (final (
                  String geste,
                  double chemin,
                  int ms,
                  int arret,
                  double bas,
                )
                in <(String, double, int, int, double)>[
                  ('lent', assez * 1.1, 1600, 0, 0),
                  ('arrete avant de se lever', assez * 1.1, 500, 160, 0),
                  ('en biais', 170, 240, 0, 170),
                ]) {
              final int avant = o.page;
              await o.glisser(x, chemin, ms: ms, arret: arret, descente: bas);
              await o.repos();
              expect(o.page, avant + pas, reason: geste);
            }
            final int avant = o.page;
            await o.glisser(x, assez * 0.8, ms: 500, arret: 160);
            await o.repos();
            expect(o.page, avant, reason: 'a peine tiree');
            // Le doigt change d'avis : il repart vite d'ou il vient, sans se lever.
            final TestGesture doigt = await tester.createGesture();
            await doigt.down(Offset(x, o.hauteur), timeStamp: o._heure);
            for (final double dx in <double>[60, 60, 60, -20, -20, -20]) {
              await o.attendre(16);
              await doigt.moveBy(Offset(dx, 0), timeStamp: o._heure);
            }
            for (int i = 0; i < 3; i++) {
              await o.attendre(40);
              await doigt.moveBy(const Offset(-20, 0), timeStamp: o._heure);
            }
            await doigt.up(timeStamp: o._heure);
            await o.repos();
            expect(o.page, avant, reason: 'il a change d avis');
            expect(tester.takeException(), isNull);
          });

          testWidgets('deux gestes rapproches tournent deux pages, un toucher '
              'pendant le tour ne le ramene pas', (WidgetTester tester) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int pas = o.pas;
            final double x = o.zone.center.dx - 60;
            for (final int ecart in <int>[16, 60, 120, 200, 300, 450, 650]) {
              for (final double chemin in <double>[80, 240]) {
                final int avant = o.page;
                await o.glisser(x, chemin, ms: 90);
                await tester.pump(Duration(milliseconds: ecart));
                await o.glisser(x, chemin, ms: 90);
                await o.repos();
                expect(o.page, avant + 2 * pas, reason: '$chemin, $ecart ms');
                await o.glisser(x, -chemin, ms: 90);
                await tester.pump(Duration(milliseconds: ecart));
                await o.glisser(x, -chemin, ms: 90);
                await o.repos();
                expect(o.page, avant, reason: 'retour, $chemin, $ecart ms');
              }
              // Un toucher sur la page pendant le tour.
              final int avant = o.page;
              await o.glisser(x, 80, ms: 90);
              await tester.pump(Duration(milliseconds: ecart));
              await tester.tapAt(Offset(o.zone.center.dx, o.hauteur));
              await o.repos();
              expect(o.page, avant + pas, reason: 'un toucher, $ecart ms');
              // Un glisse puis une fleche, une fleche puis un glisse.
              await o.glisser(x, -80, ms: 90);
              await tester.pump(Duration(milliseconds: ecart));
              await tester.tapAt(o.fleche(suivante: true));
              await o.repos();
              expect(o.page, avant + pas, reason: 'puis la fleche, $ecart ms');
              await tester.tapAt(o.fleche(suivante: false));
              await tester.pump();
              await tester.pump(Duration(milliseconds: ecart));
              await o.glisser(x, 80, ms: 90);
              await o.repos();
              expect(o.page, avant + pas, reason: 'puis le doigt, $ecart ms');
              await tester.tapAt(o.fleche(suivante: false));
              await o.repos();
            }
            expect(tester.takeException(), isNull);
          });

          testWidgets('un geste court et vif tourne, meme quand l ecran met du '
              'temps a dessiner', (WidgetTester tester) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int pas = o.pas;
            final double x = o.zone.center.dx - 30;
            for (final int retard in <int>[0, 20, 45, 80]) {
              for (final double chemin in <double>[60, 90]) {
                final int avant = o.page;
                await o.glisser(x, chemin, ms: 90, retard: retard);
                await o.repos();
                expect(o.page, avant + pas, reason: '$chemin, $retard ms');
                await o.glisser(x, -chemin, ms: 90, retard: retard);
                await o.repos();
                expect(o.page, avant, reason: 'retour, $chemin, $retard ms');
              }
            }
            // Un toucher qui a tremble n'est pas un geste.
            final int avant = o.page;
            await o.glisser(x, 12, ms: 48);
            await o.repos();
            expect(o.page, avant);
            expect(tester.takeException(), isNull);
          });

          testWidgets('un pouce qui tient l iPad ne gene pas ; deux doigts qui '
              'pincent ne tournent rien', (WidgetTester tester) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int pas = o.pas;
            final Rect z = o.zone;
            final double bas = z.top + z.height * 0.75;
            for (final (String ou, double x) in <(String, double)>[
              ('la marge gauche', z.left - 12),
              ('le bord de la page', z.left + 20),
              ('le bord droit de l ecran', ecran.width - 6),
            ]) {
              final int avant = o.page;
              final TestGesture pouce = await tester.startGesture(
                Offset(x, bas),
              );
              await tester.pump(const Duration(milliseconds: 200));
              await pouce.moveBy(const Offset(6, 3));
              await tester.pump(const Duration(milliseconds: 200));
              await o.glisser(z.center.dx - 60, 170);
              await o.repos();
              // Le pouce est encore pose.
              expect(o.page, avant + pas, reason: ou);
              await pouce.up();
              await o.repos();
              expect(o.page, avant + pas, reason: '$ou, pouce leve');
            }
            final int avant = o.page;
            final TestGesture a = await tester.startGesture(z.center);
            final TestGesture b = await tester.startGesture(
              z.center + const Offset(40, 0),
            );
            for (int i = 0; i < 12; i++) {
              await tester.pump(const Duration(milliseconds: 16));
              await a.moveBy(const Offset(-14, 0));
              await b.moveBy(const Offset(14, 0));
            }
            await a.up();
            await b.up();
            await o.repos();
            expect(o.page, avant, reason: 'pince');
            expect(tester.takeException(), isNull);
          });

          testWidgets('un doigt qui monte ou descend, meme en derivant, ne '
              'tourne rien', (WidgetTester tester) async {
            final _Ouvert o = await _ouvrir(tester, quoi, ecran);
            final int avant = o.page;
            final Offset milieu = o.zone.center;
            for (final double derive in <double>[0, 24, -45, 80]) {
              for (final double descente in <double>[320, -320]) {
                for (final int ms in <int>[180, 420]) {
                  await o.glisser(
                    milieu.dx,
                    derive,
                    descente: descente,
                    y: milieu.dy - descente / 2,
                    ms: ms,
                  );
                  await o.repos();
                  expect(o.page, avant, reason: '$derive, $descente, $ms ms');
                }
              }
            }
            expect(tester.takeException(), isNull);
          });

          testWidgets(
            'l iPad pivote pendant le tour : la page tournee, et elle '
            'seule',
            (WidgetTester tester) async {
              for (final int ecart in <int>[0, 60, 160]) {
                final _Ouvert o = await _ouvrir(tester, quoi, ecran);
                final int avant = o.page;
                final int voulue = avant + o.pas;
                await o.glisser(o.zone.center.dx - 60, 170);
                await tester.pump(Duration(milliseconds: ecart));
                tester.view.physicalSize = ecran.flipped;
                await o.repos();
                // Couche, l'ouverture commence par la page impaire.
                expect(
                  o.page,
                  anyOf(voulue, voulue.isEven ? voulue - 1 : voulue),
                  reason: '$ecart ms',
                );
                expect(tester.takeException(), isNull);
              }
            },
          );
        },
      );
    }
  }

  for (final _Quoi quoi in _Quoi.values) {
    for (final Size ecran in _telephones) {
      testWidgets('${quoi.nom}, telephone ${ecran.width.round()} x '
          '${ecran.height.round()} : le meme geste ; un doigt qui monte ou '
          'descend fait defiler la page, il ne la tourne pas', (
        WidgetTester tester,
      ) async {
        final _Ouvert o = await _ouvrir(tester, quoi, ecran);
        final Rect z = o.zone;
        final int depart = o.page;
        for (final (String geste, double de, double chemin, int ms, int arret)
            in <(String, double, double, int, int)>[
              ('court et vif', z.width / 2 - 35, 70, 90, 0),
              ('lent', z.width / 2 - 55, 110, 1400, 0),
              ('arrete avant de se lever', z.width / 2 - 55, 110, 500, 160),
              ('d un bout a l autre', 24, z.width - 40, 160, 0),
            ]) {
          await o.glisser(z.left + de, chemin, ms: ms, arret: arret);
          await o.repos();
          expect(o.page, depart + 1, reason: geste);
          await o.glisser(z.right - de, -chemin, ms: ms, arret: arret);
          await o.repos();
          expect(o.page, depart, reason: 'retour, $geste');
        }
        // Deux gestes rapproches, un pouce pose.
        final TestGesture pouce = await tester.startGesture(
          Offset(z.right - 8, z.top + z.height * 0.7),
        );
        for (int i = 0; i < 2; i++) {
          await o.glisser(z.center.dx - 45, 90, ms: 90);
          await o.attendre(60);
        }
        await o.repos();
        expect(o.page, depart + 2);
        await pouce.up();
        await o.repos();
        expect(o.page, depart + 2);

        // Couche, la page depasse : elle defile sous le doigt.
        final ScrollPosition? page = o.defile;
        expect(page, ecran.width > ecran.height ? isNotNull : isNull);
        for (final double derive in <double>[0, 12, -30]) {
          for (final double monte in <double>[-160, 160]) {
            final double avant = page?.pixels ?? 0;
            await o.glisser(
              z.center.dx,
              derive,
              descente: monte,
              y: z.center.dy - monte / 2,
              ms: 260,
            );
            await o.repos();
            expect(o.page, depart + 2, reason: '$derive, $monte');
            if (page != null) {
              expect(
                page.pixels - avant,
                monte < 0 ? greaterThan(80) : lessThan(-80),
              );
            }
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  // La derniere page rebondit sous le doigt sur un iPad ; sur Android, elle ne
  // bouge pas, et la coquille prenait le doigt pour un retour.
  for (final _Quoi quoi in _Quoi.values) {
    testWidgets(
      '${quoi == _Quoi.coran ? quoi.nom : 'Les ablutions'} : a la derniere '
      'page, un doigt parti du bord ne ferme pas le livre',
      (WidgetTester tester) async {
        final int derniere = quoi == _Quoi.coran
            ? 604
            : const ReglageLivre().plan(LivreClasse.ablutions).dernier;
        final _Ouvert o = await _ouvrir(
          tester,
          quoi,
          _telephones.first,
          livre: LivreClasse.ablutions,
          depart: derniere,
        );
        String ou() => '${o.routeur.routerDelegate.currentConfiguration.uri}';
        final String livre = ou();
        for (final (double chemin, int ms) in <(double, int)>[
          (70, 60),
          (180, 200),
          (340, 260),
        ]) {
          await o.glisser(4, chemin, ms: ms);
          await o.repos();
          expect(ou(), livre, reason: '$chemin points en $ms ms');
          expect(o.page, derniere);
        }
        // Le meme doigt tourne la page d'avant, puis revient.
        await o.glisser(o.zone.right - 4, -180);
        await o.repos();
        expect(o.page, derniere - 1);
        await o.glisser(4, 180);
        await o.repos();
        expect(o.page, derniere);
        expect(ou(), livre);
        expect(tester.takeException(), isNull);
      },
      variant: const TargetPlatformVariant(<TargetPlatform>{
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets('le menu de cote garde ses boutons', (WidgetTester tester) async {
    final _Ouvert o = await _ouvrir(tester, _Quoi.livre, const Size(820, 1180));
    await tester.tap(find.text(t.nav.eleve.accueil));
    await tester.pumpAndSettle();
    expect(
      o.routeur.routerDelegate.currentConfiguration.uri.path,
      Routes.eleve,
    );
    // Aucun livre a l'ecran : glisser sur le menu ne fait rien.
    await o.glisser(60, 170, y: 400);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
