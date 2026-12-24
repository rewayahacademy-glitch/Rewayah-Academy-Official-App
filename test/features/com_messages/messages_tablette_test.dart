// TABLETTE-ORDINATEUR, lot 3 (directeur, 24/12/2026 : « pour chaque appareil, les
// elements doivent etre dessines pour cet appareil, pas adaptes […] surtout pour
// les tablettes ») : Messages, pour la famille, l'enseignant et la direction.
//
// Sur une tablette debout de 768, la liste prenait 360 points et n'en laissait
// que 256 a la conversation : le nom sur quatre lignes, l'etat d'un document
// absent une lettre par ligne, « Ecrire un message » sans son texte.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/espace_travail_adaptatif.dart';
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

      for (final Size taille in const <Size>[tabletteDebout, Size(820, 1180)]) {
        for (final double echelle in <double>[1.3, 2]) {
          testWidgets('${taille.width.toInt()} debout, texte x $echelle : une '
              'surface a la fois, et la fleche rend la liste', (
            WidgetTester tester,
          ) async {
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

            await tester.tap(
              find.byKey(ListeFils.cleLigne(filMessagesParRole)),
            );
            await stabiliser(tester);
            expect(_liste, findsNothing);
            expect(_conversation, findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }

      // Rien ne bouge ailleurs : le telephone, debout et couche, la tablette
      // couchee et l'ordinateur.
      testWidgets('telephone debout : la conversation seule', (
        WidgetTester tester,
      ) async {
        await monterMessagesPour(tester, role, taille: telephone);
        expect(_liste, findsNothing);
        expect(_conversation, findsOneWidget);
      });

      for (final Size taille in const <Size>[
        Size(740, 360),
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
