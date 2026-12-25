// TABLETTE-ORDINATEUR, lot 3 (directeur, 24/12/2026 : « pour chaque appareil, les
// elements doivent etre dessines pour cet appareil, pas adaptes […] surtout pour
// les tablettes ») : Messages, pour la famille, l'enseignant et la direction.
//
// Sur une tablette debout de 768, la liste prenait 360 points et n'en laissait
// que 256 a la conversation : le nom sur quatre lignes, l'etat d'un document
// absent une lettre par ligne, « Ecrire un message » sans son texte. Un petit
// telephone couche avait le meme defaut (228 points a 740).

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/espace_travail_adaptatif.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/com_annonces/administration_communications_page.dart';
import 'package:rewayah_academy/features/com_communaute/flux_publications.dart';
import 'package:rewayah_academy/features/com_communaute/publication_detail.dart';
import 'package:rewayah_academy/features/com_messages/liste_fils.dart';
import 'package:rewayah_academy/features/com_messages/messages_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart' show stabiliser;
import '../../support/aucun_mot_coupe.dart';
import '../../support/ecrans_larges.dart';
import '../../support/messages_par_role.dart';
import '../com_annonces/admin_banc.dart' as administration;
import '../com_communaute/banc_communaute.dart' as communaute;

final Finder _liste = find.byKey(EspaceTravailAdaptatif.cleListe);
final Finder _conversation = find.byKey(
  EspaceTravailAdaptatif.cleColonnePrincipale,
);

double _large(WidgetTester tester, Finder ou) => tester.getSize(ou).width;

final Finder _champ = find.byKey(FilDiscussion.champKey);
final Finder _messages = find.byKey(FilDiscussion.cleMessages);

/// Le message le plus bas dont la fin se lit dans la liste, et ce qui le separe
/// du bas de la liste.
(Finder, double) _dernierLu(WidgetTester tester) {
  final Rect liste = tester.getRect(_messages);
  Finder? message;
  double reste = double.infinity;
  for (final Element e
      in find
          .byWidgetPredicate(
            (Widget w) => switch (w.key) {
              ValueKey<String>(:final String value) => value.startsWith(
                'message-',
              ),
              _ => false,
            },
          )
          .evaluate()) {
    final Finder ici = find.byKey(e.widget.key!);
    final double ecart = liste.bottom - tester.getRect(ici).bottom;
    if (ecart >= 0 && ecart < reste) (message, reste) = (ici, ecart);
  }
  return (message!, reste);
}

/// Dans la conversation deja ouverte, touche le champ : le [clavier] s'ouvre.
Future<void> _ecrire(
  WidgetTester tester,
  double clavier, {
  OuvertureClavier facon = OuvertureClavier.dUnCoup,
}) async {
  await tester.ensureVisible(_champ);
  await tester.pump();
  await tester.tap(_champ);
  await tester.pump();
  await ouvrirClavier(tester, clavier, ouverture: facon);
}

/// Le champ est a l'ecran, entier, au-dessus de [bas].
void _verifierChampEntier(WidgetTester tester, double bas) {
  expect(_champ, findsOneWidget);
  final Rect vu = tester.getRect(_champ);
  expect(vu.top, greaterThanOrEqualTo(0));
  expect(vu.bottom, lessThanOrEqualTo(bas + precisionErrorTolerance));
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final RoleMessages role in RoleMessages.values) {
    group(role.name, () {
      for (final AppLocale langue in AppLocale.values) {
        for (final Size taille in const <Size>[
          Size(744, 1133),
          tabletteDebout,
          Size(820, 1180),
          Size(834, 1194),
        ]) {
          testWidgets('${taille.width.toInt()} debout, ${langue.name} : la '
              'conversation se lit', (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(
              () =>
                  tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
            );
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              arabe: langue == AppLocale.ar,
            );
            expect(
              _large(tester, _conversation),
              greaterThan(_large(tester, _liste)),
            );
            expect(
              _large(tester, _conversation),
              greaterThanOrEqualTo(EspaceTravailAdaptatif.largeurContenuMin),
            );
            verifierAucunMotCoupe(tester, _conversation);
            expect(
              find.text(t.com.socle.composants.composer.aide),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          });
        }
      }

      // Le texte agrandi sur une tablette debout, et un telephone couche ou la
      // liste ne laisse pas sa place a la conversation (pilote, 24/12/2026).
      for (final (String cas, Size taille, double echelle)
          in const <(String, Size, double)>[
            ('768 debout', tabletteDebout, 1.3),
            ('768 debout', tabletteDebout, 2),
            ('820 debout', Size(820, 1180), 1.3),
            ('820 debout', Size(820, 1180), 2),
            ('740 couche', Size(740, 360), 1),
            ('740 couche', Size(740, 360), 1.3),
            ('812 couche', Size(812, 375), 1),
            ('844 couche', telephoneCouche, 1.3),
          ]) {
        testWidgets('$cas, texte x $echelle : une surface a la fois, et la '
            'fleche rend la liste', (WidgetTester tester) async {
          await monterMessagesPour(
            tester,
            role,
            taille: taille,
            echelle: echelle,
          );
          expect(_liste, findsNothing);
          verifierAucunMotCoupe(tester, _conversation);
          expect(
            find.text(t.com.socle.composants.composer.aide),
            findsOneWidget,
          );

          await tester.tap(find.byType(DisqueRetour));
          await stabiliser(tester);
          expect(_liste, findsOneWidget);
          expect(_conversation, findsNothing);

          await tester.tap(find.byKey(ListeFils.cleLigne(filMessagesParRole)));
          await stabiliser(tester);
          expect(_liste, findsNothing);
          expect(_conversation, findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }

      // 768 debout : la place est de 640, deux colonnes en demandent 600 au texte
      // de l'usager. La bascule tombe entre 6 et 8 % (pilote, 25/12/2026).
      testWidgets('768 debout, texte x 1.06 : la liste reste a cote, tout se '
          'lit ; x 1.08 : une surface a la fois', (WidgetTester tester) async {
        await monterMessagesPour(
          tester,
          role,
          taille: tabletteDebout,
          echelle: 1.06,
        );
        expect(
          _large(tester, _conversation),
          greaterThanOrEqualTo(EspaceTravailAdaptatif.largeurContenuMin),
        );
        verifierAucunMotCoupe(tester, _conversation);
        expect(
          motsCoupes(
            tester,
            find.descendant(
              of: _liste,
              matching: find.text(autresConversations[1]),
            ),
          ),
          isEmpty,
        );
        expect(tester.takeException(), isNull);

        await monterMessagesPour(
          tester,
          role,
          taille: tabletteDebout,
          echelle: 1.08,
        );
        expect(_liste, findsNothing);
        expect(_conversation, findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      // Les noms etaient coupes a cote de la conversation (pilote, 24 et
      // 25/12/2026) : ils sont entiers sur une tablette et un ordinateur, a
      // toute taille de texte, et sur un telephone au texte agrandi.
      for (final (Size taille, bool ouverte, List<double> echelles)
          in const <(Size, bool, List<double>)>[
            (telephone, false, <double>[1.5, 2]),
            (Size(744, 1133), true, <double>[1]),
            (tabletteDebout, true, <double>[1]),
            (Size(820, 1180), true, <double>[1]),
            (Size(834, 1194), true, <double>[1]),
            (telephoneCouche, true, <double>[1]),
            (Size(932, 430), true, <double>[1]),
            (tabletteCouchee, true, <double>[1, 1.3, 1.5, 2]),
            (ordinateur, true, <double>[1, 1.3, 1.5, 2]),
            (grandOrdinateur, true, <double>[1, 1.3, 1.5, 2]),
          ]) {
        for (final double echelle in echelles) {
          testWidgets('${taille.width.toInt()}, texte x $echelle : chaque nom '
              'de la liste est entier', (WidgetTester tester) async {
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              echelle: echelle,
              ouverte: ouverte,
              familles: true,
            );
            final Finder defilement = find
                .descendant(
                  of: _liste,
                  matching: find.byWidgetPredicate(
                    (Widget w) =>
                        w is Scrollable &&
                        w.axisDirection == AxisDirection.down,
                  ),
                )
                .first;
            for (final String nom in <String>[
              // Au telephone, le nom s'arrete a deux lignes.
              if (taille != telephone) ...<String>[
                '${role.interlocuteur.nomAffiche}, '
                    '${role.interlocuteur.fonction}',
                for (final String enfants in enfantsDesFamilles)
                  'Famille, $enfants',
              ],
              ...autresConversations,
            ]) {
              final Finder ligne = find.descendant(
                of: _liste,
                matching: find.text(nom),
              );
              await tester.scrollUntilVisible(
                ligne,
                120,
                scrollable: defilement,
              );
              expect(
                motsCoupes(tester, ligne, traitDUnionPermis: true),
                isEmpty,
              );
            }
            expect(tester.takeException(), isNull);
          });
        }
      }

      // Ce qu'on ecrit reste au-dessus du clavier (pilote, 25/12/2026) : couche,
      // la page changeait encore de forme apres l'ouverture du clavier, et le
      // champ finissait dessous.
      for (final (Size taille, double clavier) in const <(Size, double)>[
        (Size(667, 375), 200),
        (Size(740, 360), 180),
        (telephoneCouche, 200),
        (Size(932, 430), 210),
        (tabletteCouchee, 400),
      ]) {
        for (final (double echelle, OuvertureClavier ouverture)
            in <(double, OuvertureClavier)>[
              for (final double echelle in <double>[1, 1.5, 2])
                for (final OuvertureClavier o in OuvertureClavier.values)
                  (echelle, o),
            ]) {
          testWidgets('$taille, texte x $echelle : le champ se voit au-dessus '
              'du clavier, ouvert ${ouverture.libelle}', (
            WidgetTester tester,
          ) async {
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              echelle: echelle,
            );
            await _ecrire(tester, clavier, facon: ouverture);
            _verifierChampEntier(tester, taille.height - clavier);
          });

          // Le clavier se referme : la liste reculait de sa hauteur, et le
          // champ passait sous l'ecran (pilote, 25/12/2026).
          testWidgets('$taille, texte x $echelle : le clavier se referme, le '
              'champ se voit entier, ${ouverture.libelle}', (
            WidgetTester tester,
          ) async {
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              echelle: echelle,
            );
            await _ecrire(tester, clavier, facon: ouverture);
            await fermerClavier(tester, clavier, ouverture: ouverture);
            _verifierChampEntier(tester, taille.height);
          });
        }
      }

      // Toucher un message quitte le champ, et le clavier se referme.
      for (final double echelle in <double>[1, 1.5, 2]) {
        testWidgets('740 x 360, texte x $echelle : le champ quitte, le clavier '
            'se referme, le champ se voit entier', (WidgetTester tester) async {
          const Size taille = Size(740, 360);
          await monterMessagesPour(
            tester,
            role,
            taille: taille,
            echelle: echelle,
          );
          await _ecrire(tester, 180);
          FocusManager.instance.primaryFocus!.unfocus();
          await fermerClavier(tester, 180);
          _verifierChampEntier(tester, taille.height);
        });
      }

      // Une conversation plus longue que l'ecran : ce qu'on lit au bas de la
      // liste y reste, clavier ouvert puis referme.
      for (final (Size taille, double clavier) in const <(Size, double)>[
        (tabletteDebout, 330),
        (tabletteCouchee, 400),
        // La meme, sous la barre du navigateur : la liste ne recoit sa hauteur
        // qu'a la seconde image.
        (Size(1024, 690), 400),
      ]) {
        for (final OuvertureClavier facon in OuvertureClavier.values) {
          for (final bool plusHaut in <bool>[false, true]) {
            testWidgets('$taille, longue conversation, '
                '${plusHaut ? 'lue plus haut' : 'lue a la fin'} : le clavier '
                's ouvre puis se referme, la lecture reste, ${facon.libelle}', (
              WidgetTester tester,
            ) async {
              await monterMessagesPour(
                tester,
                role,
                taille: taille,
                anciens: 40,
              );
              if (plusHaut) {
                await tester.drag(_messages, const Offset(0, 600));
                await tester.pumpAndSettle();
              }
              final (Finder lu, double reste) = _dernierLu(tester);
              void verifierLecture() => expect(
                tester.getRect(_messages).bottom - tester.getRect(lu).bottom,
                moreOrLessEquals(reste, epsilon: 1),
              );

              await _ecrire(tester, clavier, facon: facon);
              verifierLecture();
              await fermerClavier(tester, clavier, ouverture: facon);
              verifierLecture();
              expect(tester.takeException(), isNull);
            });
          }
        }
      }

      // La liste glisse encore vers le message parti quand le clavier se
      // referme : elle va jusqu'a sa fin.
      for (final (Size taille, double clavier, int anciens)
          in const <(Size, double, int)>[
            (Size(740, 360), 180, 0),
            (tabletteDebout, 330, 40),
          ]) {
        testWidgets(
          '$taille : un message part, le clavier se referme aussitot, '
          'le message et le champ se voient',
          (WidgetTester tester) async {
            const String texte = 'Merci beaucoup.';
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              anciens: anciens,
            );
            await _ecrire(tester, clavier);
            await tester.enterText(_champ, texte);
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(FilDiscussion.envoyerKey));
            await tester.pump();
            await fermerClavier(tester, clavier);
            _verifierChampEntier(tester, taille.height);
            final Rect parti = tester.getRect(find.text(texte));
            expect(parti.top, greaterThanOrEqualTo(0));
            expect(parti.bottom, lessThan(tester.getRect(_champ).top));
          },
        );
      }

      // Rien ne bouge ailleurs : le telephone debout, un telephone couche ou les
      // deux tiennent, la tablette couchee et l'ordinateur.
      testWidgets('telephone debout : la conversation seule', (
        WidgetTester tester,
      ) async {
        await monterMessagesPour(tester, role, taille: telephone);
        expect(_liste, findsNothing);
        expect(_conversation, findsOneWidget);
      });

      for (final Size taille in const <Size>[
        telephoneCouche,
        tabletteCouchee,
        ordinateur,
        grandOrdinateur,
      ]) {
        testWidgets('$taille : la liste garde sa largeur', (
          WidgetTester tester,
        ) async {
          await monterMessagesPour(tester, role, taille: taille);
          expect(_large(tester, _liste), largeurListeConversations);
        });
      }
    });
  }

  group('le clavier se referme', () {
    // La premiere zone qui defile : le champ, dans la liste, a la sienne.
    double place(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(of: _messages, matching: find.byType(Scrollable))
              .first,
        )
        .position
        .pixels;

    testWidgets('le doigt qui fait defiler les messages garde la main', (
      WidgetTester tester,
    ) async {
      await monterMessagesPour(
        tester,
        RoleMessages.famille,
        taille: tabletteCouchee,
        anciens: 40,
      );
      await tester.drag(_messages, const Offset(0, 1000));
      await tester.pumpAndSettle();
      await _ecrire(tester, 400);
      final TestGesture doigt = await tester.startGesture(
        tester.getCenter(_messages),
      );
      Future<void> glisser(int images) async {
        for (int i = 0; i < images; i++) {
          await doigt.moveBy(const Offset(0, 20));
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      await glisser(3);
      final double lecture = place(tester);
      tester.view.viewInsets = FakeViewPadding.zero;
      await glisser(6);
      expect(place(tester), lecture - 120);
      await doigt.up();
    });

    testWidgets('champ quitte, les messages ne bougent ensuite que si on les '
        'fait defiler', (WidgetTester tester) async {
      await monterMessagesPour(
        tester,
        RoleMessages.famille,
        taille: tabletteDebout,
        echelle: 2,
      );
      await _ecrire(tester, 330);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      final double lecture = place(tester);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(_messages),
          scrollDelta: const Offset(0, -100),
        ),
      );
      await tester.pumpAndSettle();
      expect(place(tester), lecture - 100);
      // Sans lecteur d'ecran, comme chez presque tous : rien d'autre que le fil
      // ne redemande alors une image.
    }, semanticsEnabled: false);
  });

  // La Communaute des enseignants et la file de moderation comptent leurs
  // colonnes au meme endroit.
  group('820 debout, texte x 1.3 : la meme regle ailleurs', () {
    const Size taille = Size(820, 1180);

    testWidgets('communaute : une publication seule, la fleche rend le flux', (
      WidgetTester tester,
    ) async {
      await communaute.monterCommunaute(
        tester,
        taille: taille,
        echelleTexte: 1.3,
      );
      final Finder carte = find.byKey(
        FluxPublications.cleCarte('pub-memorisation'),
      );
      await communaute.taper(tester, carte);
      expect(find.byType(PublicationDetail), findsOneWidget);
      expect(carte, findsNothing);
      await communaute.taper(tester, find.byType(DisqueRetour));
      expect(find.byType(PublicationDetail), findsNothing);
      expect(carte, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('moderation : un signalement seul, la fleche rend la file', (
      WidgetTester tester,
    ) async {
      final d = t.com.annonces.demoPublication;
      await administration.monterAdministration(
        tester,
        onglet: OngletCommunications.moderation,
        taille: taille,
        echelleTexte: 1.3,
      );
      await administration.taper(tester, find.text(d.signalementAffilie));
      expect(find.text(d.extraitAffilie), findsOneWidget);
      expect(find.text(d.signalementVente), findsNothing);
      await administration.taper(
        tester,
        find.byKey(EspaceTravailAdaptatif.cleRetourListe),
      );
      expect(find.text(d.extraitAffilie), findsNothing);
      expect(find.text(d.signalementVente), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
