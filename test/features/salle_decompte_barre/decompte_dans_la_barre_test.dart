// « Regarde ou est pose le compte a rebours alors que la barre du haut est
// justement faite pour ca ? [...] Le decompte s'affiche a la place du compteur
// principal qui ne sert plus a rien lorsque la seance est terminee. Donc toute
// la barre joue le role de decompte [...] qui se deplie horizontalement, de la
// gauche vers la droite [...] J'ai dit qu'il est interdit d'afficher des choses
// sur un document, au milieu de la page. »
//
// La vraie salle (`SallePage`, la page 42 presentee), a « 0:06 » :
// - telephone 390 et 320, texte x1 et x2, francais et arabe, enseignant et
// eleve : aucun bandeau ni carte de fin dans l'arbre ; « 0:06 » est dans la
// barre ; la barre a la hauteur de la barre repliee, sa largeur est celle de
// l'ecran moins les deux marges, son bord de debut n'a pas bouge ; elle reste
// visible, commandes masquees ;
// - ordinateur 1280 et 1440 : la colonne et la barre ne changent ni de place ni
// de largeur (la phrase entiere peut allonger la barre vers le bas, dans la
// colonne) ;
// - l'heure passee, de 390 a 1280 : la barre « La seance est finie » a la meme
// place et la meme largeur pour l'eleve qui etait deja la et pour celui qui
// entre, ou recharge, apres (revue de la PR 1113 : 480 pour l'un, 200 pour
// l'autre).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_gabarit.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/bandeau_attention.dart';
import 'package:rewayah_academy/core/widgets/ile_liquide.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/salle_ordinateur.dart';

import '../../capture/outil_capture.dart';
import 'harnais_decompte.dart';

final DateTime _avant = finDecompte.subtract(const Duration(minutes: 5));
final DateTime _reference = coupureDecompte.subtract(
  const Duration(seconds: 70),
);

/// Trois secondes apres l'heure de fin : la barre dit « La seance est finie ».
final DateTime _finie = finDecompte.add(const Duration(seconds: 3));

/// Vrai si aucune opacite au-dessus de [cible] ne la cache.
bool _visible(WidgetTester tester, Finder cible) {
  bool visible = true;
  tester.element(cible).visitAncestorElements((Element e) {
    final Widget w = e.widget;
    if (w is Opacity && w.opacity == 0) visible = false;
    if (w is AnimatedOpacity && w.opacity == 0) visible = false;
    if (w is Visibility && !w.visible) visible = false;
    if (w is Offstage && w.offstage) visible = false;
    return visible;
  });
  return visible;
}

/// La decoration de la capsule est pleine (aucune transparence) et cernee.
void _opaque(WidgetTester tester) {
  final IleLiquide ile = tester.widget<IleLiquide>(capsuleBarre());
  expect(ile.decoration.color, isNotNull);
  expect(ile.decoration.color!.a, 1.0);
  expect(ile.decoration.border, isNotNull);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    for (final double largeur in <double>[390, 320]) {
      for (final double texte in <double>[1, 2]) {
        for (final String role in <String>['teacher', 'student']) {
          final String nom =
              '${largeur.toInt()} ${langue.name} texte x${texte.toInt()} '
              '$role';
          testWidgets('telephone $nom : le decompte a la place du temps, la '
              'barre etiree a l horizontale, rien sur la page', (
            WidgetTester tester,
          ) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            final (
              _,
              void Function(DateTime) regler,
            ) = await monterSalleDecompte(
              tester,
              role,
              cadre: Size(largeur, 844),
              echelleTexte: texte,
            );
            expect(capsuleBarre(), findsOneWidget);
            // La barre repliee de reference : soixante-dix secondes avant la
            // coupure, la fin n'a rien a dire (le chrono dans le meme etat,
            // depassement).
            await allerA(tester, regler, _avant, _reference);
            expect(find.byKey(CoucheFinSeance.cleCompte), findsNothing);
            expect(find.byKey(CoucheFinSeance.cleCompteFort), findsNothing);
            final Rect repliee = tester.getRect(capsuleBarre());
            final Rect zone = tester.getRect(find.byType(ZoneChrono));
            await allerA(tester, regler, _reference, instantDecompte);

            // Rien sur la page : ni bandeau, ni carte de fin.
            expect(find.byType(BandeauAttention), findsNothing);
            // « 0:06 » dans la barre.
            expect(
              find.descendant(of: capsuleBarre(), matching: find.text('0:06')),
              findsOneWidget,
            );
            expect(
              find.byKey(
                role == 'teacher'
                    ? CoucheFinSeance.cleCompteFort
                    : CoucheFinSeance.cleCompte,
              ),
              findsOneWidget,
            );
            final Rect barre = tester.getRect(capsuleBarre());
            // La meme hauteur (a l'arrondi pres du texte agrandi : les
            // chiffres du chrono cache ne sont pas les memes), la meme place
            // en hauteur : la barre ne grandit jamais vers le bas.
            expect(barre.top, repliee.top);
            expect(
              barre.height,
              moreOrLessEquals(repliee.height, epsilon: 0.5),
            );
            // Toute la largeur utile : l'ecran moins les deux marges.
            final double marge = zone.left;
            expect(marge, greaterThan(0));
            expect(largeur - zone.right, marge);
            expect(barre.width, largeur - 2 * marge);
            // Le bord de debut n'a pas bouge (gauche en francais, droite en
            // arabe).
            if (langue == AppLocale.ar) {
              expect(barre.right, repliee.right);
            } else {
              expect(barre.left, repliee.left);
            }
            // Commandes masquees, la barre reste visible tant qu'elle compte.
            expect(_visible(tester, capsuleBarre()), isTrue);
            // Posee sur le haut de la page, la barre etiree est opaque et
            // cernee : rien de la page ne se lit au travers.
            _opaque(tester);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
  }

  // La scene sans page : chez l'eleve, la mention « Visite de controle
  // possible. » partageait la rangee de la barre. Pendant la fin, la barre
  // prend toute la rangee, avec sa phrase ; la mention passe sous elle, jamais
  // cachee, et la rangee ne grandit pas.
  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    for (final String role in <String>['teacher', 'student']) {
      testWidgets('scene 390 ${langue.name} $role : toute la largeur, la '
          'phrase dans la barre, la mention sous elle', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final (_, void Function(DateTime) regler) = await monterSalleDecompte(
          tester,
          role,
          page: false,
        );
        await allerA(tester, regler, _avant, _reference);
        final Rect repliee = tester.getRect(capsuleBarre());
        final Rect zone = tester.getRect(find.byType(ZoneChrono));
        await allerA(tester, regler, _reference, instantDecompte);

        expect(find.byType(BandeauAttention), findsNothing);
        expect(
          find.descendant(of: capsuleBarre(), matching: find.text('0:06')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: capsuleBarre(),
            matching: find.text(t.salle.finSeance.fermeDansMoinsUneMinute),
          ),
          findsOneWidget,
        );
        final Rect barre = tester.getRect(capsuleBarre());
        expect(barre.top, repliee.top);
        expect(barre.height, moreOrLessEquals(repliee.height, epsilon: 0.5));
        final double marge = langue == AppLocale.ar
            ? 390 - zone.right
            : zone.left;
        expect(barre.width, 390 - 2 * marge);
        _opaque(tester);
        expect(_visible(tester, capsuleBarre()), isTrue);
        // La rangee de la barre ne grandit pas : rien ne descend.
        expect(
          tester.getRect(find.byType(ZoneChrono)).height,
          moreOrLessEquals(zone.height, epsilon: 0.5),
        );
        final Finder mention = find.text(t.salle.bandeauPermanent);
        if (role == 'student') {
          expect(mention, findsOneWidget);
          final Rect m = tester.getRect(mention);
          expect(m.top, greaterThanOrEqualTo(barre.bottom));
          expect(_visible(tester, mention), isTrue);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final double largeur in <double>[1280, 1440]) {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      testWidgets('ordinateur ${largeur.toInt()} ${langue.name} : la colonne '
          'et la barre ne changent ni de place ni de largeur', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final (_, void Function(DateTime) regler) = await monterSalleDecompte(
          tester,
          'teacher',
          cadre: Size(largeur, largeur == 1280 ? 800 : 900),
          densite: 1,
        );
        await tester.pump(const Duration(seconds: 4));
        final Rect tete = tester.getRect(find.byKey(SalleOrdinateur.cleTete));
        final Rect barreAvant = tester.getRect(capsuleBarre());
        await allerA(tester, regler, _avant, instantDecompte);
        expect(find.byType(BandeauAttention), findsNothing);
        expect(
          find.descendant(of: capsuleBarre(), matching: find.text('0:06')),
          findsOneWidget,
        );
        // La colonne garde sa place et sa largeur ; la barre aussi (son haut,
        // ses bords). La phrase entiere peut l'allonger vers le bas, dans la
        // colonne seulement (jamais sur la page).
        final Rect teteApres = tester.getRect(
          find.byKey(SalleOrdinateur.cleTete),
        );
        expect(teteApres.top, tete.top);
        expect(teteApres.left, tete.left);
        expect(teteApres.right, tete.right);
        final Rect barreApres = tester.getRect(capsuleBarre());
        expect(barreApres.top, barreAvant.top);
        expect(barreApres.left, barreAvant.left);
        expect(barreApres.right, barreAvant.right);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final Size cadre in const <Size>[
    Size(390, 844),
    Size(844, 390),
    Size(768, 1024),
    Size(1024, 768),
    Size(1120, 800),
    Size(1199, 800),
    Size(1280, 800),
  ]) {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final bool page in <bool>[true, false]) {
        testWidgets(
          '${cadre.width.toInt()} ${langue.name}, '
          '${page ? 'une page presentee' : 'aucune page'} : la seance finie a '
          'une seule largeur, deja la ou arrive apres',
          (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            Rect barre() {
              expect(
                find.descendant(
                  of: capsuleBarre(),
                  matching: find.text(t.salle.finSeance.finieTitre),
                ),
                findsOneWidget,
              );
              return tester.getRect(capsuleBarre());
            }

            final (
              _,
              void Function(DateTime) regler,
            ) = await monterSalleDecompte(
              tester,
              'student',
              cadre: cadre,
              densite: 1,
              page: page,
            );
            await allerA(tester, regler, _avant, _finie);
            final Rect dejaLa = barre();
            await tester.pumpWidget(const SizedBox());

            await monterSalleDecompte(
              tester,
              'student',
              cadre: cadre,
              densite: 1,
              page: page,
              arrivee: _finie,
            );
            await tester.pump(const Duration(seconds: 3));
            await tester.pump(const Duration(seconds: 1));
            final Rect arriveApres = barre();

            expect(arriveApres, dejaLa);
            // Toute la largeur utile au telephone ; des la tablette couchee,
            // jamais d'un bord a l'autre de l'ecran.
            if (cadre.width == 390) {
              expect(dejaLa.width, 390 - 2 * AppSpacing.lg);
            }
            if (cadre.width >= AppGabarit.seuilEtendu) {
              expect(dejaLa.width, inInclusiveRange(240, 480));
            }
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  }
}
