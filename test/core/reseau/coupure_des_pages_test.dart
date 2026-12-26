// Le reseau coupe, puis revient, sur les pages qui portaient le bandeau « hors
// ligne » : Annonces de la direction, publieur, annonce d'une Classe,
// Notifications, Communaute, et la liste des messages. Rien n'y bouge (directeur,
// 12/12/2026 : « la barre du reseau coupe ne doit pas pousser le contenu »). Tant
// que dure la coupure, elle se dit a un seul endroit : l'icone du cercle Compte la
// ou on le voit, sinon une ligne sous le titre, dans l'espace deja vide.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/features/com_annonces/administration_communications_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../features/com_annonces/admin_banc.dart';
import '../../features/com_communaute/banc_communaute.dart'
    show monterCommunaute;
import '../../features/notifications/support_cloche.dart';
import '../../support/coupure.dart';
import '../../support/demo/communications/com_annonces_demo.dart'
    hide annoncesDemo;
import '../../support/ecrans_larges.dart';
import '../../support/messages_par_role.dart';

/// Une page, et comment elle s'ouvre.
typedef _Page = ({
  String nom,
  Future<void> Function(
    WidgetTester tester,
    Size taille,
    ReseauPilote reseau, {
    required double echelle,
    required bool arabe,
  })
  ouvrir,
  // Vrai quand c'est le cercle Compte qui dit la coupure, faux quand c'est le
  // titre de la page.
  bool Function(Size taille, double echelle) auCercle,
});

List<Override> _direction(ReseauPilote reseau) => <Override>[
  ...surchargesAdministrationDemo(
    annonces: annoncesBanc(),
    moderation: ModerationAdministrationDemo(maintenant: maintenantBanc),
  ),
  reseau.surcharge,
];

final List<_Page> _pages = <_Page>[
  (
    nom: 'Annonces de la direction',
    ouvrir:
        (
          WidgetTester tester,
          Size taille,
          ReseauPilote reseau, {
          required double echelle,
          required bool arabe,
        }) => monterAdministration(
          tester,
          taille: taille,
          surcharges: _direction(reseau),
          echelleTexte: echelle,
          arabe: arabe,
        ),
    auCercle: (Size _, double _) => true,
  ),
  (
    nom: 'Nouvelle annonce de la direction',
    ouvrir:
        (
          WidgetTester tester,
          Size taille,
          ReseauPilote reseau, {
          required double echelle,
          required bool arabe,
        }) async {
          await monterAdministration(
            tester,
            taille: taille,
            surcharges: _direction(reseau),
            echelleTexte: echelle,
            arabe: arabe,
          );
          await taper(
            tester,
            find.byKey(AdministrationCommunicationsPage.cleNouvelle),
          );
        },
    auCercle: (Size _, double _) => true,
  ),
  (
    // Montee seule, sans coquille : aucun cercle Compte autour d'elle.
    nom: "Annonce d'une Classe",
    ouvrir:
        (
          WidgetTester tester,
          Size taille,
          ReseauPilote reseau, {
          required double echelle,
          required bool arabe,
        }) => monterPublierClasse(
          tester,
          taille: taille,
          surcharges: _direction(reseau),
          echelleTexte: echelle,
          arabe: arabe,
        ),
    auCercle: (Size _, double _) => false,
  ),
  (
    // Le cercle Compte y porte un evenement (une notification a lire).
    nom: 'Notifications',
    ouvrir:
        (
          WidgetTester tester,
          Size taille,
          ReseauPilote reseau, {
          required double echelle,
          required bool arabe,
        }) => monterCloche(
          tester,
          port: FauxNotifsCloche(notifsDemo(arabe: arabe)),
          source: FausseSourceAnnonces(annoncesDemo(arabe: arabe)),
          taille: taille,
          depart: Routes.tuteurNotifications,
          echelle: echelle,
          autres: <Override>[reseau.surcharge],
        ),
    auCercle: (Size _, double _) => false,
  ),
  (
    nom: 'Communauté',
    ouvrir:
        (
          WidgetTester tester,
          Size taille,
          ReseauPilote reseau, {
          required double echelle,
          required bool arabe,
        }) => monterCommunaute(
          tester,
          taille: taille,
          echelleTexte: echelle,
          arabe: arabe,
          autres: <Override>[reseau.surcharge],
        ),
    // Telephone couche, texte agrandi : le cercle est plus bas que la fenetre.
    auCercle: (Size taille, double echelle) =>
        taille.height > 600 || echelle == 1,
  ),
  (
    nom: 'Liste des messages',
    ouvrir:
        (
          WidgetTester tester,
          Size taille,
          ReseauPilote reseau, {
          required double echelle,
          required bool arabe,
        }) => monterMessagesPour(
          tester,
          RoleMessages.famille,
          ouverte: false,
          taille: taille,
          echelle: echelle,
          arabe: arabe,
          surcharges: <Override>[reseau.surcharge],
        ),
    auCercle: (Size _, double _) => true,
  ),
];

/// La coupure, puis le retour, sur la page affichee ; [auCercle] : le cercle
/// Compte la dit, et non le titre.
Future<void> _verifierLaCoupure(
  WidgetTester tester,
  ReseauPilote reseau, {
  required bool auCercle,
}) async {
  // Le cercle Compte se retourne a l'arrivee d'un evenement.
  await tester.pump(AppMouvement.retournementHalo);
  await tester.pump();
  expect(mentionHorsLigne, findsNothing);
  expect(coupureAuCercle, findsNothing);
  final Map<String, Rect> avant = placesAffichees();
  expect(avant, isNotEmpty);

  await reseau.couper(tester);
  verifierRienNeBouge(avant, placesAffichees());
  expect(verifierUnSeulSigne(tester), auCercle);

  await reseau.retablir(tester);
  verifierRienNeBouge(avant, placesAffichees());
  expect(mentionHorsLigne, findsNothing);
  expect(coupureAuCercle, findsNothing);
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final _Page page in _pages) {
    group('${page.nom} :', () {
      for (final Size taille in const <Size>[
        telephone,
        Size(740, 360),
        tabletteDebout,
        ordinateur,
      ]) {
        for (final (String nom, double echelle, bool arabe)
            in const <(String, double, bool)>[
              ('texte ordinaire', 1, false),
              ('texte à 200 %', 2, false),
              ('arabe', 1, true),
            ]) {
          testWidgets(
            '${taille.width.toInt()} x ${taille.height.toInt()}, $nom',
            (WidgetTester tester) async {
              if (arabe) {
                await tester.runAsync(
                  () => LocaleSettings.setLocale(AppLocale.ar),
                );
                addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
              }
              final ReseauPilote reseau = ReseauPilote();
              await page.ouvrir(
                tester,
                taille,
                reseau,
                echelle: echelle,
                arabe: arabe,
              );
              await _verifierLaCoupure(
                tester,
                reseau,
                auCercle: page.auCercle(taille, echelle),
              );
            },
          );
        }
      }
    });
  }

  group('La cloche ouverte :', () {
    final Finder ligne = find.text(t.notifications.cloche.horsLigne);

    for (final Size taille in const <Size>[
      telephone,
      Size(740, 360),
      tabletteDebout,
      ordinateur,
    ]) {
      Future<ReseauPilote> ouvrir(
        WidgetTester tester, {
        required bool coupe,
      }) async {
        final ReseauPilote reseau = ReseauPilote(coupe: coupe);
        await monterCloche(
          tester,
          port: FauxNotifsCloche(notifsDemo()),
          source: FausseSourceAnnonces(annoncesDemo()),
          taille: taille,
          autres: <Override>[reseau.surcharge],
        );
        await ouvrirLaCloche(tester);
        return reseau;
      }

      testWidgets('$taille, le réseau coupe pendant la lecture : la liste ne '
          'bouge pas', (WidgetTester tester) async {
        final ReseauPilote reseau = await ouvrir(tester, coupe: false);
        final Map<String, Rect> avant = placesAffichees(sauf: ligne);
        await reseau.couper(tester);
        verifierRienNeBouge(avant, placesAffichees(sauf: ligne));
        await reseau.retablir(tester);
        verifierRienNeBouge(avant, placesAffichees(sauf: ligne));
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        "$taille, ouverte sans réseau : elle date ce qu'elle montre ; "
        'au retour, la phrase part sans que la liste remonte',
        (WidgetTester tester) async {
          final ReseauPilote reseau = await ouvrir(tester, coupe: true);
          bool dite() => tester
              .widget<Visibility>(
                find
                    .ancestor(of: ligne, matching: find.byType(Visibility))
                    .first,
              )
              .visible;
          expect(dite(), isTrue);
          final Map<String, Rect> avant = placesAffichees(sauf: ligne);
          await reseau.retablir(tester);
          expect(dite(), isFalse);
          verifierRienNeBouge(avant, placesAffichees(sauf: ligne));
          await reseau.couper(tester);
          expect(dite(), isTrue);
          verifierRienNeBouge(avant, placesAffichees(sauf: ligne));
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  testWidgets('Le clavier cache le cercle Compte : le titre prend le relais, '
      'un seul signal à la fois', (WidgetTester tester) async {
    final ReseauPilote reseau = ReseauPilote();
    await monterMessagesPour(
      tester,
      RoleMessages.famille,
      ouverte: false,
      taille: telephone,
      surcharges: <Override>[reseau.surcharge],
    );
    await reseau.couper(tester);
    expect(coupureAuCercle, findsOneWidget);
    expect(mentionHorsLigne, findsNothing);
    await ouvrirClavier(tester, 300);
    expect(mentionHorsLigne, findsOneWidget);
    await fermerClavier(tester, 300);
    expect(coupureAuCercle, findsOneWidget);
    expect(mentionHorsLigne, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
