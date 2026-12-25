// Un livre sur un telephone couche. Jusqu'au 25/12/2026, ni fleche ni « Page N
// sur M » : on tournait au doigt, et rien ne le disait. Pilote, le meme jour :
// « la page du livre ne doit pas rapetisser (fleches de chaque cote […]), pas une
// rangee en bas qui mange la hauteur ».
//
// L'endroit, sur une ligne, avec le numero de la page, sur chaque page de chaque
// livre : `entete_du_livre_test.dart`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart' show AppRole;
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_metriques.dart';
import 'package:rewayah_academy/core/widgets/barre_precedent_suivant.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/sous_titre_lecture.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

/// Ou commence le texte d'une page, en part de sa largeur : mesure sur chaque
/// page de chaque livre, aux trois ages (49,7 milliemes au plus pres).
const double _marge = 0.049;

/// Un telephone couche, tel que l'application y pose le livre : le menu de cote
/// (80), ou celui du bas sur le plus petit (76), et la gouttiere du livre.
const List<(Size, double)> _telephones = <(Size, double)>[
  (Size(568, 320), 16),
  (Size(600, 340), 24),
  (Size(740, 360), 24),
  (Size(844, 390), 24),
  (Size(932, 430), 24),
];

const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';

/// Un parent a choisi son enfant.
class _AvecAicha extends SelectionEleveControleur {
  @override
  String? build() => _aicha;
}

Finder _page(int numero) => find.byWidgetPredicate(
  (Widget w) => w is PageLivreClasse && w.numero == numero,
  description: 'la page $numero',
);

Finder _fleche(String libelle) => find.byWidgetPredicate(
  (Widget w) => w is FlecheRonde && w.libelle == libelle && w.onPress != null,
  description: 'la fleche « $libelle »',
);

/// Ce qui se voit d'une fleche : son disque.
Finder _disque(String libelle) =>
    find.descendant(of: _fleche(libelle), matching: find.byType(DecoratedBox));

void main() {
  servirLeTexteDuCoran();
  setUpAll(chargerPolicesDuDepot);

  final String suivante = t.eleve.coran.pageSuivante;
  final String precedente = t.eleve.coran.pagePrecedente;

  Future<void> ouvrir(
    WidgetTester tester,
    LivreClasse livre,
    Size ecran, {
    int page = 1,
    double texte = 1,
    bool avecAicha = false,
  }) async {
    // Il y lisait la page [page].
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    const ReglageLivre reglage = ReglageLivre();
    final VoletLivre volet = reglage.plan(livre).voletDe(page);
    final LectureDe lecture = LectureDe(
      id: avecAicha ? _aicha : null,
      prenom: avecAicha ? 'Aïcha' : '',
      mode: reglage.garde,
      places: placesDe(<PlaceLecture>[
        PlaceLecture(
          ressource: livre.ressourceId,
          le: DateTime.utc(2026, 12, 25, 9),
          endroit: PlaceLivre(
            partie: volet.partie,
            pages: PlaceLivre.pagesDe(livre, volet),
            page: page,
            lieu: const LieuLivre(1),
          ).garde,
        ),
      ]),
    );
    if (!avecAicha) await carnetSurAppareil(appareil, lecture);
    fixerVueCapture(tester, ecran, dossierCapture == null ? 1 : 2);
    final Widget lecteur = LecteurLivrePage(livre: livre, onRetour: () {});
    await tester.pumpWidget(
      hoteCapture(
        ecran.width < 600
            ? Column(
                children: <Widget>[
                  Expanded(child: lecteur),
                  const SizedBox(height: 76),
                ],
              )
            : Row(
                children: <Widget>[
                  const SizedBox(width: 80),
                  Expanded(child: lecteur),
                ],
              ),
        echelleTexte: texte,
        surcharges: <Override>[
          feuilleEnseignantPermiseProvider.overrideWithValue(false),
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(appareil, 'moi'),
          ),
          accesLivreClasseProvider.overrideWith(
            (Ref _, LivreClasse _) async => true,
          ),
          ...lecteurConnecte(
            appareil: appareil,
            role: avecAicha ? AppRole.guardian : AppRole.student,
            compte: avecAicha
                ? FauxMaLecture(enfants: <LectureDe>[lecture])
                : null,
          ),
          if (avecAicha) selectionEleveProvider.overrideWith(_AvecAicha.new),
        ],
      ),
    );
    await tester.pumpAndSettle();
    // Plus haute que l'ecran, son milieu n'y est pas.
    final Rect vue = tester.getRect(find.byType(PageView));
    expect(tester.getRect(_page(page)).left, greaterThanOrEqualTo(vue.left));
    expect(tester.getRect(_page(page)).right, lessThanOrEqualTo(vue.right));
  }

  /// La fleche [libelle] : son disque entre [mur] et le texte, au milieu de la
  /// hauteur, et la place du doigt.
  void auBord(WidgetTester tester, String libelle, int page, String quoi) {
    final Rect vue = tester.getRect(find.byType(PageView));
    final Rect feuille = tester.getRect(_page(page));
    final Rect disque = tester.getRect(_disque(libelle));
    final double marge = feuille.width * _marge;
    if (disque.center.dx < vue.center.dx) {
      expect(disque.left, greaterThanOrEqualTo(vue.left), reason: quoi);
      expect(
        disque.right,
        lessThanOrEqualTo(feuille.left + marge),
        reason: '$quoi : la fleche ne touche pas le texte',
      );
    } else {
      expect(disque.right, lessThanOrEqualTo(vue.right), reason: quoi);
      expect(
        disque.left,
        greaterThanOrEqualTo(feuille.right - marge),
        reason: '$quoi : la fleche ne touche pas le texte',
      );
    }
    expect(disque.center.dy, moreOrLessEquals(vue.center.dy, epsilon: 1));
    final Size doigt = tester.getSize(
      find.descendant(of: _fleche(libelle), matching: find.byType(Pressable)),
    );
    final double cible = AppMetriques.of(tester.element(_fleche(libelle)))
        .cibleTactile;
    expect(doigt.width, greaterThanOrEqualTo(cible), reason: quoi);
    expect(doigt.height, greaterThanOrEqualTo(cible), reason: quoi);
  }

  for (final (Size ecran, double gouttiere) in _telephones) {
    final String nom = '${ecran.width.toInt()} x ${ecran.height.toInt()}';

    testWidgets(
      '$nom : une fleche de chaque cote, hors du texte ; la page garde '
      'toute sa largeur, et rien ne prend sa hauteur',
      (WidgetTester tester) async {
        for (final double texte in <double>[1, 2]) {
          for (final (LivreClasse livre, int page) in <(LivreClasse, int)>[
            (LivreClasse.apprendre, 5),
            (LivreClasse.coran, 9),
            (LivreClasse.priere, 9),
          ]) {
            final String quoi = '$nom, ${livre.name}, texte x $texte';
            await ouvrir(tester, livre, ecran, page: page, texte: texte);
            final Rect vue = tester.getRect(find.byType(PageView));
            expect(
              tester.getSize(_page(page)).width,
              moreOrLessEquals(vue.width - 2 * gouttiere, epsilon: 2),
              reason: quoi,
            );
            expect(
              vue.bottom,
              tester.getRect(find.byType(LecteurLivrePage)).bottom,
              reason: '$quoi : aucune rangee sous la page',
            );
            expect(find.byType(BarrePrecedentSuivant), findsNothing);
            auBord(tester, suivante, page, quoi);
            auBord(tester, precedente, page, quoi);
            // Un livre arabe : la page suivante est a gauche, en toute langue.
            expect(
              tester.getCenter(_disque(suivante)).dx,
              lessThan(tester.getCenter(_disque(precedente)).dx),
            );
            expect(tester.takeException(), isNull, reason: quoi);
            await tester.pumpWidget(const SizedBox.shrink());
          }
        }
      },
    );
  }

  testWidgets(
    'les fleches tournent la page ; la suivante s ouvre par le haut ; '
    'aux deux bouts, celle qui ne menerait nulle part n y est pas',
    (WidgetTester tester) async {
      const Size ecran = Size(740, 360);
      await ouvrir(tester, LivreClasse.apprendre, ecran);
      final int fin = const ReglageLivre().plan(LivreClasse.apprendre).dernier;
      void dit(int page) => expect(
        find.textContaining(t.commun.formats.pageSur(page: page, total: fin)),
        findsOneWidget,
      );
      dit(1);
      expect(_fleche(precedente), findsNothing);

      for (int page = 1; page < 4; page++) {
        final double haut = tester.getRect(_page(page)).top;
        // On lit jusqu'en bas, le pouce parti de la fleche : elle ne retient pas
        // la page, ne tourne rien, et reste la.
        final Offset pouce = tester.getCenter(_fleche(suivante));
        await tester.dragFrom(pouce, const Offset(0, -2000));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(_page(page)).bottom,
          moreOrLessEquals(ecran.height),
        );
        dit(page);
        expect(tester.getCenter(_fleche(suivante)), pouce);
        await tester.tap(_fleche(suivante));
        await tester.pumpAndSettle();
        expect(tester.getRect(_page(page + 1)).top, haut);
        dit(page + 1);
      }
      await tester.tap(_fleche(precedente));
      await tester.pumpAndSettle();
      dit(3);

      await tester.pumpWidget(const SizedBox.shrink());
      await ouvrir(tester, LivreClasse.apprendre, ecran, page: fin);
      dit(fin);
      expect(_fleche(suivante), findsNothing);
      expect(_fleche(precedente), findsOneWidget);
    },
  );

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    testWidgets(
      'un parent lit avec Aicha, ${langue.languageCode} : son nom et le '
      'numero de la page, sur la meme ligne',
      (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        final int fin = const ReglageLivre()
            .plan(LivreClasse.apprendre)
            .dernier;
        for (final (Size ecran, double _) in _telephones) {
          await tester.pumpWidget(const SizedBox.shrink());
          await ouvrir(
            tester,
            LivreClasse.apprendre,
            ecran,
            page: 35,
            avecAicha: true,
          );
          final String dit = tester
              .widget<RichText>(
                find.descendant(
                  of: find.byType(SousTitreDeLecture),
                  matching: find.byType(RichText),
                ),
              )
              .text
              .toPlainText();
          expect(
            dit,
            startsWith(
              '${t.eleve.accueil.avec(prenom: 'Aïcha')}'
              '${SousTitreDeLecture.entre}'
              '${t.commun.formats.pageSur(page: 35, total: fin)}',
            ),
            reason: '$ecran',
          );
          if (dossierCapture != null) {
            await capturer(
              tester,
              'avec-aicha-${ecran.width.round()}-${langue.languageCode}',
            );
          }
        }
      },
    );
  }

  testWidgets('au plus petit telephone, le disque est plus petit ; le doigt '
      'garde toute sa place', (WidgetTester tester) async {
    await ouvrir(tester, LivreClasse.apprendre, const Size(568, 320), page: 5);
    final Rect doigt = tester.getRect(
      find.descendant(of: _fleche(suivante), matching: find.byType(Pressable)),
    );
    final Rect disque = tester.getRect(_disque(suivante));
    expect(disque.width, inInclusiveRange(40, 47));
    expect(disque.width, moreOrLessEquals(disque.height));
    final Offset aCote = doigt.bottomRight - const Offset(2, 2);
    expect(disque.contains(aCote), isFalse);
    await tester.tapAt(aCote);
    await tester.pumpAndSettle();
    final int fin = const ReglageLivre().plan(LivreClasse.apprendre).dernier;
    expect(
      find.textContaining(t.commun.formats.pageSur(page: 6, total: fin)),
      findsOneWidget,
    );
  });

  testWidgets('au doigt, le numero suit ; a la lecture d ecran, chaque page '
      'tournee se dit', (WidgetTester tester) async {
    final SemanticsHandle lecture = tester.ensureSemantics();
    await ouvrir(tester, LivreClasse.apprendre, const Size(844, 390), page: 5);
    final int fin = const ReglageLivre().plan(LivreClasse.apprendre).dernier;
    // La page suivante arrive de la gauche.
    await tester.fling(find.byType(PageView), const Offset(400, 0), 1500);
    await tester.pumpAndSettle();
    final Finder endroit = find.bySemanticsLabel(
      RegExp('^${t.commun.formats.pageSur(page: 6, total: fin)}'),
    );
    expect(endroit, findsOneWidget);
    expect(
      tester.getSemantics(endroit),
      isSemantics(isLiveRegion: true),
      reason: 'debout, c est la rangee du bas qui le dit',
    );
    expect(find.bySemanticsLabel(suivante), findsOneWidget);
    expect(find.bySemanticsLabel(precedente), findsOneWidget);
    lecture.dispose();
  });

  testWidgets(
    'on redresse le telephone : la rangee du bas revient, avec la meme '
    'page',
    (WidgetTester tester) async {
      await ouvrir(
        tester,
        LivreClasse.apprendre,
        const Size(844, 390),
        page: 5,
      );
      await tester.tap(_fleche(suivante));
      await tester.pumpAndSettle();
      fixerVueCapture(tester, const Size(390, 844), 1);
      await tester.pumpAndSettle();
      expect(
        _page(6).hitTestable(),
        findsOneWidget,
        reason: 'la page que l on lisait, pas une autre',
      );
      expect(find.byType(BarrePrecedentSuivant), findsOneWidget);
      expect(_fleche(suivante), findsOneWidget, reason: 'celle de la rangee');
      final int fin = const ReglageLivre().plan(LivreClasse.apprendre).dernier;
      expect(
        find.text(t.commun.formats.pageSur(page: 6, total: fin)),
        findsOneWidget,
      );
      // Et on le recouche : toujours elle.
      fixerVueCapture(tester, const Size(844, 390), 1);
      await tester.pumpAndSettle();
      final Rect vue = tester.getRect(find.byType(PageView));
      expect(tester.getRect(_page(6)).left, greaterThanOrEqualTo(vue.left));
      expect(tester.getRect(_page(6)).right, lessThanOrEqualTo(vue.right));
      expect(tester.takeException(), isNull);
    },
  );
}
