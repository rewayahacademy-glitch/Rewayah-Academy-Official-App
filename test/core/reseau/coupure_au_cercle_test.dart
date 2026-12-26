// Tant que dure une coupure du reseau, le cercle Compte porte l'icone « hors
// ligne », partout ou il est : barre du telephone, tuile du Mode Accessibilite,
// colonne repliee ou ouverte de la tablette et de l'ordinateur, barre du haut de
// la direction. Il le dit aussi a l'oreille. Rien ne bouge (directeur,
// 12/12/2026), rien ne s'ajoute au repos, un evenement garde sa place, et la page
// ne le dit a la place du cercle que la ou on ne le voit pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/avatar_compte.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../support/coupure.dart';
import '../../support/ecrans_larges.dart';
import '../../support/harnais.dart';

/// Une coquille : son role, sa fenetre et son mode.
typedef _Coquille = ({AppRole role, Size taille, InterfaceMode mode});

const Size _couche = Size(740, 360);

final List<_Coquille> _coquilles = <_Coquille>[
  for (final AppRole role in const <AppRole>[
    AppRole.guardian,
    AppRole.student,
    AppRole.teacher,
    AppRole.controller,
    AppRole.accountant,
    AppRole.admin,
  ])
    for (final InterfaceMode mode in const <InterfaceMode>[
      InterfaceMode.standard,
      InterfaceMode.enfant,
    ])
      for (final Size taille in const <Size>[
        telephone,
        tabletteDebout,
        tabletteCouchee,
        ordinateur,
        grandOrdinateur,
      ])
        (role: role, taille: taille, mode: mode),
];

String _nom(_Coquille c) =>
    '${c.role.name}, ${c.taille.width.toInt()} x ${c.taille.height.toInt()}'
    '${c.mode == InterfaceMode.enfant ? ', Mode Accessibilité' : ''}';

final EtatHaloCompte _evenement = EtatHaloCompte.nouveau(
  nombre: 2,
  chemin: Routes.tuteurNotifications,
);

/// Ce que le lecteur d'ecran lit du cercle pendant la coupure, et de lui seul.
final Finder _dite = find.bySemanticsLabel(
  RegExp(RegExp.escape(t.commun.etats.horsLigne.titre)),
);

final Finder _pastille = find.byKey(HaloCompte.pastilleReglagesKey);

/// La place de [signe] sur la photo du compte.
Rect _surLaPhoto(WidgetTester tester, Finder signe) =>
    tester.getRect(signe).shift(-tester.getTopLeft(find.byType(AvatarCompte)));

Future<ReseauPilote> _monter(
  WidgetTester tester,
  _Coquille c, {
  EtatHaloCompte? halo,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = c.taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ReseauPilote reseau = ReseauPilote();
  const Widget page = PageShell(
    titre: 'Page',
    mentionHorsLigne: true,
    child: SizedBox(),
  );
  const Widget bouton = SizedBox.square(dimension: AppTouchTarget.standard);
  await tester.pumpWidget(
    hote(
      Directionality(
        textDirection: sens,
        child: c.role == AppRole.admin
            ? AdminShell(
                domaines: domainesAdmin(voitDirection: true),
                domaineActif: AdminDomaine.accueil,
                onAller: (String _) {},
                onCompte: () {},
                // La barre du telephone au complet, comme dans l'application.
                messages: bouton,
                cloche: bouton,
                onNotifications: () {},
                clocheNotifications: bouton,
                child: page,
              )
            : NavShell(
                destinations: destinationsPour(role: c.role, mode: c.mode),
                indexActif: 0,
                onAller: (String _) {},
                halo: halo,
                libellesDansLeRail: c.role != AppRole.guardian,
                child: page,
              ),
      ),
      surcharges: <Override>[sansPersonneConnectee(), reseau.surcharge],
      mode: c.mode,
    ),
  );
  await tester.pumpAndSettle();
  return reseau;
}

void main() {
  group(
    'Le réseau coupe, le cercle Compte le dit, puis se tait au retour :',
    () {
      for (final _Coquille c in _coquilles) {
        testWidgets(_nom(c), (WidgetTester tester) async {
          final ReseauPilote reseau = await _monter(tester, c);
          // Au repos : l'engrenage de la barre du telephone, rien ailleurs.
          expect(
            _pastille,
            c.role != AppRole.admin &&
                    c.taille == telephone &&
                    c.mode == InterfaceMode.standard
                ? findsOneWidget
                : findsNothing,
          );
          expect(_dite, findsNothing);
          final Map<String, Rect> avant = placesAffichees();

          await reseau.couper(tester);
          verifierRienNeBouge(avant, placesAffichees());
          expect(verifierUnSeulSigne(tester), isTrue);
          expect(_dite, findsOneWidget);
          // L'icone tient dans la cible du compte.
          final Rect cible = tester.getRect(_dite);
          expect(cible.expandToInclude(tester.getRect(_pastille)), cible);

          await reseau.retablir(tester);
          verifierRienNeBouge(avant, placesAffichees());
          expect(coupureAuCercle, findsNothing);
          expect(_dite, findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    },
  );

  group("L'icône prend la place d'un événement, et la lui laisse :", () {
    for (final _Coquille c in _coquilles) {
      if (c.role != AppRole.guardian) continue;
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${_nom(c)}, ${sens.name}', (WidgetTester tester) async {
          final ReseauPilote reseau = await _monter(tester, c, sens: sens);
          await reseau.couper(tester);
          final Rect coupure = _surLaPhoto(tester, _pastille);

          final ReseauPilote autre = await _monter(
            tester,
            c,
            sens: sens,
            halo: _evenement,
          );
          expect(
            _surLaPhoto(tester, find.byKey(HaloCompte.pastilleKey)),
            coupure,
          );
          await autre.couper(tester);
          expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);
          expect(_pastille, findsNothing);
          expect(verifierUnSeulSigne(tester), isFalse);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('Direction, au téléphone, en Mode Accessibilité : le compte est '
      "dans le menu, c'est le Menu qui le dit", (WidgetTester tester) async {
    final ReseauPilote reseau = await _monter(tester, (
      role: AppRole.admin,
      taille: telephone,
      mode: InterfaceMode.enfant,
    ));
    expect(find.byIcon(AppIcons.profil.repos), findsNothing);
    await reseau.couper(tester);
    expect(
      find.bySemanticsLabel(
        t.com.messages.entete.avecAttention(
          entete: t.nav.admin.menu,
          attention: t.commun.etats.horsLigne.titre,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Fenêtre trop basse : le titre le dit tant que le cercle est plus '
    'bas, le cercle dès que la colonne le montre',
    (WidgetTester tester) async {
      final ReseauPilote reseau = await _monter(tester, (
        role: AppRole.teacher,
        taille: _couche,
        mode: InterfaceMode.enfant,
      ));
      await reseau.couper(tester);
      expect(verifierUnSeulSigne(tester), isFalse);
      final Finder colonne = find.byKey(NavShell.railKey);
      await tester.drag(colonne, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(verifierUnSeulSigne(tester), isTrue);
      await tester.drag(colonne, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(verifierUnSeulSigne(tester), isFalse);
      // Une fenetre plus haute le montre sans rien toucher.
      tester.view.physicalSize = tabletteDebout;
      await tester.pumpAndSettle();
      expect(verifierUnSeulSigne(tester), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  for (final AppRole role in const <AppRole>[AppRole.teacher, AppRole.admin]) {
    testWidgets('Le clavier s’ouvre sur la tablette, ${role.name} : un seul '
        'signe, au-dessus du clavier', (WidgetTester tester) async {
      final ReseauPilote reseau = await _monter(tester, (
        role: role,
        taille: tabletteDebout,
        mode: InterfaceMode.standard,
      ));
      await reseau.couper(tester);
      expect(verifierUnSeulSigne(tester), isTrue);
      await ouvrirClavier(tester, 330);
      // La colonne de la direction se raccourcit, celle des roles passe derriere.
      expect(verifierUnSeulSigne(tester, clavier: 330), role == AppRole.admin);
      await fermerClavier(tester, 330);
      expect(verifierUnSeulSigne(tester), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
