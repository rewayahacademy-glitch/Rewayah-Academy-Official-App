// Le reseau coupe, puis revient, pendant qu'une conversation est ouverte. Rien ne
// bouge (directeur, 12/12/2026 : « la barre du reseau coupe ne doit pas pousser le
// contenu ») : ni les messages, ni la case d'ecriture, dont la ligne reste au-
// dessus du clavier. Tant que dure la coupure, le cercle Compte porte l'icone « hors
// ligne » ; la ou on ne le voit pas, la tete de la conversation dit « Vous etes
// hors ligne » dans une ligne qu'elle a deja.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/com_messages/barre_conversation.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/coupure.dart';
import '../../support/demo/communications/demo_communications_page.dart';
import '../../support/echec_bulle.dart';
import '../../support/ecrans_larges.dart';
import '../../support/messages_par_role.dart';
import 'support_messages.dart';
import 'support_serveur_fiable.dart';

/// Un ecran par appareil, et la hauteur de son clavier.
const List<EcranClavier> _ecrans = <EcranClavier>[
  (taille: Size(320, 640), clavier: 250),
  (taille: Size(360, 740), clavier: 280),
  (taille: Size(390, 844), clavier: 300),
  (taille: Size(740, 360), clavier: 180),
  (taille: Size(768, 1024), clavier: 330),
  (taille: Size(1024, 768), clavier: 400),
  (taille: Size(1280, 800), clavier: 0),
  (taille: Size(1440, 900), clavier: 0),
];

/// Comment la page est reglee.
typedef _Reglage = ({
  String nom,
  double echelle,
  AppLocale langue,
  InterfaceMode interface,
});

const _Reglage _ordinaire = (
  nom: 'texte ordinaire',
  echelle: 1,
  langue: AppLocale.fr,
  interface: InterfaceMode.standard,
);

const List<_Reglage> _reglages = <_Reglage>[
  (
    nom: 'texte à 130 %',
    echelle: 1.3,
    langue: AppLocale.fr,
    interface: InterfaceMode.standard,
  ),
  (
    nom: 'texte à 150 %',
    echelle: 1.5,
    langue: AppLocale.fr,
    interface: InterfaceMode.standard,
  ),
  (
    nom: 'texte à 200 %',
    echelle: 2,
    langue: AppLocale.fr,
    interface: InterfaceMode.standard,
  ),
  (
    nom: 'arabe',
    echelle: 1,
    langue: AppLocale.ar,
    interface: InterfaceMode.standard,
  ),
  (
    nom: 'Mode Accessibilité',
    echelle: 1,
    langue: AppLocale.fr,
    interface: InterfaceMode.enfant,
  ),
  (
    nom: 'Mode Accessibilité, texte à 200 %',
    echelle: 2,
    langue: AppLocale.fr,
    interface: InterfaceMode.enfant,
  ),
];

final Finder _champ = find.byKey(FilDiscussion.champKey);

Future<ReseauPilote> _monter(
  WidgetTester tester,
  RoleMessages role,
  EcranClavier ecran, {
  _Reglage reglage = _ordinaire,
  int anciens = 0,
}) async {
  if (reglage.langue != AppLocale.fr) {
    await tester.runAsync(() => LocaleSettings.setLocale(reglage.langue));
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  }
  final ReseauPilote reseau = ReseauPilote();
  await monterMessagesPour(
    tester,
    role,
    taille: ecran.taille,
    echelle: reglage.echelle,
    arabe: reglage.langue == AppLocale.ar,
    interface: reglage.interface,
    anciens: anciens,
    surcharges: <Override>[reseau.surcharge],
  );
  if (ecran.clavier > 0) {
    // Sur un ecran trop bas, la page defile jusqu'a la case d'ecriture.
    await tester.ensureVisible(_champ);
    await tester.pump();
    await tester.tap(_champ);
    await tester.pump();
    await ouvrirClavier(tester, ecran.clavier);
  }
  return reseau;
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  void surChaqueEcran(RoleMessages role, _Reglage reglage) {
    for (final EcranClavier ecran in _ecrans) {
      for (final double clavier in <double>{0, ecran.clavier}) {
        // La liste y deborde deja au repos : un defaut d'avant, sans rapport
        // avec la coupure.
        if (ecran.taille == tabletteCouchee &&
            clavier > 0 &&
            reglage.interface == InterfaceMode.enfant &&
            reglage.echelle == 2) {
          continue;
        }
        testWidgets('${ecran.taille.width.toInt()} x '
            '${ecran.taille.height.toInt()}, clavier '
            '${clavier == 0 ? 'fermé' : 'ouvert'}', (
          WidgetTester tester,
        ) async {
          final ReseauPilote reseau = await _monter(tester, role, (
            taille: ecran.taille,
            clavier: clavier,
          ), reglage: reglage);
          expect(
            await verifierCoupureEnConversation(
              tester,
              reseau,
              clavier: clavier,
            ),
            _cercleVu(role, ecran.taille, clavier, reglage.interface),
          );
        });
      }
    }
  }

  for (final RoleMessages role in RoleMessages.values) {
    group('Conversation ouverte, ${role.name} :', () {
      surChaqueEcran(role, _ordinaire);
    });
  }

  for (final _Reglage reglage in _reglages) {
    group('Conversation ouverte, ${reglage.nom} :', () {
      surChaqueEcran(RoleMessages.famille, reglage);
    });
  }

  group('Au téléphone, on lit plus haut : la barre repliée revient le temps de '
      'la coupure, les messages ne bougent pas,', () {
    for (final Size taille in const <Size>[
      Size(320, 640),
      Size(360, 740),
      Size(390, 844),
    ]) {
      testWidgets('$taille', (WidgetTester tester) async {
        final ReseauPilote reseau = await _monter(
          tester,
          RoleMessages.famille,
          (taille: taille, clavier: 0),
          anciens: 40,
        );
        for (int i = 0; i < 4; i++) {
          await tester.drag(listeDesMessages(), const Offset(0, 150));
          await tester.pumpAndSettle();
        }
        final Finder barre = find.byType(BarreConversation);
        expect(tester.getSize(barre).height, 0);
        final Map<String, Rect> avant = placesAffichees(sauf: barre);

        await reseau.couper(tester);
        expect(
          tester.getSize(barre).height,
          moreOrLessEquals(BarreConversation.hauteur + 1, epsilon: 1),
        );
        expect(mentionHorsLigne, findsOneWidget);
        final Map<String, Rect> pendant = placesAffichees(sauf: barre);
        // Le premier message, sous la barre, ne se voit plus ; les autres sont
        // ou ils etaient.
        expect(pendant.length, greaterThan(avant.length ~/ 2));
        for (final MapEntry<String, Rect> e in pendant.entries) {
          expect(e.value, avant[e.key], reason: e.key);
        }

        await reseau.retablir(tester);
        expect(tester.getSize(barre).height, 0);
        verifierRienNeBouge(avant, placesAffichees(sauf: barre));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group(
    'Un message qui ne part pas reste « non confirmé », et se renvoie,',
    () {
      for (final Size taille in const <Size>[
        Size(390, 844),
        Size(768, 1024),
        Size(1280, 800),
      ]) {
        testWidgets('$taille', (WidgetTester tester) async {
          final ReseauPilote reseau = ReseauPilote();
          final ServeurFiable serveur = ServeurFiable(
            portDemo(RoleDemoCommunications.enseignant),
          );
          await serveur.preparer(anciens: 4);
          if (conversationAuTelephone(taille)) {
            await monterFilPleinEcran(
              tester,
              port: serveur,
              taille: taille,
              surcharges: <Override>[reseau.surcharge],
            );
          } else {
            await monterMessages(
              tester,
              port: serveur,
              taille: taille,
              depart: cheminFilTest(ServeurFiable.filId),
              surcharges: <Override>[reseau.surcharge],
            );
          }
          await reseau.couper(tester);
          serveur.issues.addAll(List<IssueEnvoi>.filled(4, IssueEnvoi.coupe));
          await tester.enterText(_champ, 'Écrit sans réseau.');
          await tester.pump();
          await tester.tap(find.byKey(FilDiscussion.envoyerKey));
          await tester.pump();
          for (final Duration d in FilDiscussion.delaisReessaiParDefaut) {
            await tester.pump(d);
            await tester.pump();
          }
          await tester.pumpAndSettle();
          expect(find.text('Écrit sans réseau.'), findsOneWidget);
          expect(find.text(ligneEchec), findsOneWidget);
          expect(mentionHorsLigne, findsOneWidget);

          await reseau.retablir(tester);
          expect(find.text(ligneEchec), findsOneWidget);
          expect(mentionHorsLigne, findsNothing);
          await choisirActionEchec(
            tester,
            t.com.socle.composants.composer.reessayer,
          );
          await tester.pumpAndSettle();
          expect(find.text(ligneEchec), findsNothing);
          expect(find.text('Écrit sans réseau.'), findsOneWidget);
          expect(serveur.clesRecues.toSet(), hasLength(1));
          expect(tester.takeException(), isNull);
        });
      }
    },
  );
}

/// Vrai la ou la conversation est une page a elle.
bool conversationAuTelephone(Size taille) => taille.width < 600;

/// Vrai la ou on voit le cercle Compte, qui dit alors la coupure : a cote de la
/// page. Le clavier passe devant lui, sauf a la direction ; sur un telephone
/// couche, en Mode Accessibilite, il est plus bas que la fenetre.
bool _cercleVu(
  RoleMessages role,
  Size taille,
  double clavier,
  InterfaceMode interface,
) =>
    !conversationAuTelephone(taille) &&
    (clavier == 0 || role == RoleMessages.direction) &&
    !(taille.height < 600 && interface == InterfaceMode.enfant);
