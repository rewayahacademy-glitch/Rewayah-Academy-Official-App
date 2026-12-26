// Le reseau coupe, puis revient, sur les pages qui portaient le bandeau « hors
// ligne » : Annonces de la direction, publieur, annonce d'une Classe,
// Notifications, Communaute, et la liste des messages. Rien n'y bouge (directeur,
// 12/12/2026 : « la barre du reseau coupe ne doit pas pousser le contenu »). Tant
// que dure la coupure, elle se dit a un seul endroit : l'icone du cercle Compte la
// ou il la montre, sinon une ligne sous le titre, dans l'espace deja vide.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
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

/// Ce qui dit la coupure, tant qu'elle dure.
enum _Dit {
  /// L'icone « hors ligne » du cercle Compte, dans la barre du bas.
  cercle,

  /// « Vous etes hors ligne », sous le titre.
  titre,

  /// Ni l'un ni l'autre : la page n'a pas de titre, et le bouton du compte de la
  /// direction ne porte pas encore l'icone.
  avisSeul,
}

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
  _Dit Function(Size taille) dit,
});

bool _telephone(Size taille) => taille.width < 600;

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
    dit: (Size taille) => _telephone(taille) ? _Dit.avisSeul : _Dit.titre,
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
    dit: (Size _) => _Dit.titre,
  ),
  (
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
    dit: (Size _) => _Dit.titre,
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
    dit: (Size _) => _Dit.titre,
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
    dit: (Size taille) => _telephone(taille) ? _Dit.cercle : _Dit.titre,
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
    dit: (Size taille) => _telephone(taille) ? _Dit.cercle : _Dit.titre,
  ),
];

/// La roue du cercle Compte, que l'icone « hors ligne » remplace un moment.
final Finder _pastille = find.byKey(HaloCompte.pastilleReglagesKey);

/// La coupure, puis le retour, sur la page affichee ; [dit] : ce qui le dit.
Future<void> _verifierLaCoupure(
  WidgetTester tester,
  ReseauPilote reseau,
  _Dit dit,
) async {
  // Le cercle Compte se retourne a l'arrivee d'un evenement.
  await tester.pump(AppMouvement.retournementHalo);
  await tester.pump();
  expect(mentionHorsLigne, findsNothing);
  final Map<String, Rect> avant = placesAffichees(sauf: _pastille);
  expect(avant, isNotEmpty);

  await reseau.couper(tester);
  final Map<String, Rect> pendant = placesAffichees(
    sauf: find.byWidgetPredicate(
      (Widget w) =>
          w.key == HaloCompte.pastilleReglagesKey ||
          w.key == MentionHorsLigne.cle,
    ),
  );
  verifierRienNeBouge(avant, pendant);
  expect(coupureAuCercle, dit == _Dit.cercle ? findsOneWidget : findsNothing);
  expect(mentionHorsLigne, dit == _Dit.titre ? findsOneWidget : findsNothing);
  if (dit == _Dit.titre) {
    final Rect mention = tester.getRect(mentionHorsLigne);
    final Rect ecran = Offset.zero & tester.view.physicalSize;
    expect(ecran.expandToInclude(mention), ecran);
    verifierNeRecouvreRien(
      mention,
      placesAffichees(sauf: mentionHorsLigne, rognees: true),
    );
  }

  await reseau.retablir(tester);
  verifierRienNeBouge(avant, placesAffichees(sauf: _pastille));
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
              await _verifierLaCoupure(tester, reseau, page.dit(taille));
            },
          );
        }
      }
    });
  }

  testWidgets('Mode Accessibilité, au téléphone : le cercle Compte y est une '
      "tuile sans icône d'état, le titre dit la coupure", (
    WidgetTester tester,
  ) async {
    final ReseauPilote reseau = ReseauPilote();
    await monterMessagesPour(
      tester,
      RoleMessages.famille,
      ouverte: false,
      taille: telephone,
      interface: InterfaceMode.enfant,
      surcharges: <Override>[reseau.surcharge],
    );
    await _verifierLaCoupure(tester, reseau, _Dit.titre);
  });

  group('La cloche ouverte :', () {
    final Finder ligne = find.text(t.notifications.cloche.horsLigne);
    final Finder signaux = find.byWidgetPredicate(
      (Widget w) =>
          w.key == HaloCompte.pastilleReglagesKey ||
          (w is Text && w.data == t.notifications.cloche.horsLigne),
    );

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
        final Map<String, Rect> avant = placesAffichees(sauf: signaux);
        await reseau.couper(tester);
        verifierRienNeBouge(avant, placesAffichees(sauf: signaux));
        await reseau.retablir(tester);
        verifierRienNeBouge(avant, placesAffichees(sauf: signaux));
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
          final Map<String, Rect> avant = placesAffichees(sauf: signaux);
          await reseau.retablir(tester);
          expect(dite(), isFalse);
          verifierRienNeBouge(avant, placesAffichees(sauf: signaux));
          await reseau.couper(tester);
          expect(dite(), isTrue);
          verifierRienNeBouge(avant, placesAffichees(sauf: signaux));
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
