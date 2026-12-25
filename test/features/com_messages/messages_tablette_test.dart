// TABLETTE-ORDINATEUR, lot 3 (directeur, 24/12/2026 : « pour chaque appareil, les
// elements doivent etre dessines pour cet appareil, pas adaptes […] surtout pour
// les tablettes ») : Messages, pour la famille, l'enseignant et la direction.
//
// Sur une tablette debout de 768, la liste prenait 360 points et n'en laissait
// que 256 a la conversation : le nom sur quatre lignes, l'etat d'un document
// absent une lettre par ligne, « Ecrire un message » sans son texte. Un petit
// telephone couche avait le meme defaut (228 points a 740).

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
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

      // La ou la liste est a cote de la conversation, et au telephone quand le
      // texte est agrandi : les noms etaient coupes (pilote, 24 et 25/12/2026).
      for (final (Size taille, bool ouverte, List<double> echelles)
          in const <(Size, bool, List<double>)>[
            (telephone, false, <double>[1.5, 2]),
            (Size(744, 1133), true, <double>[1]),
            (tabletteDebout, true, <double>[1]),
            (Size(820, 1180), true, <double>[1]),
            (Size(834, 1194), true, <double>[1]),
            (tabletteCouchee, true, <double>[1.5, 2]),
            (ordinateur, true, <double>[1.5, 2]),
            (grandOrdinateur, true, <double>[1.5, 2]),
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
            for (final String nom in autresConversations) {
              await tester.scrollUntilVisible(
                find.text(nom),
                120,
                scrollable: defilement,
              );
              expect(
                motsCoupes(tester, find.text(nom), traitDUnionPermis: true),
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
            final Finder champ = find.byKey(FilDiscussion.champKey);
            await tester.ensureVisible(champ);
            await tester.pump();
            await tester.tap(champ);
            await tester.pump();
            await ouvrirClavier(tester, clavier, ouverture: ouverture);

            final Rect vu = tester.getRect(champ);
            expect(vu.top, greaterThanOrEqualTo(0));
            expect(
              vu.bottom,
              lessThanOrEqualTo(
                taille.height - clavier + precisionErrorTolerance,
              ),
            );
            expect(tester.takeException(), isNull);
          });
        }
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
