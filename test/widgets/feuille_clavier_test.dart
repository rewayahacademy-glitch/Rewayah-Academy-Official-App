// FLUIDITE-2, revue adverse finale de #821 (arbitrage du pilote du
// 04/12/2026, point 1) : la vue basse d'une feuille se decidait sans le
// clavier. A 375x667 avec un clavier de 260, « Rattacher a une autre
// famille » debordait de 228 px (le champ sous le clavier, la liste de
// hauteur nulle) ; en paysage a 844x390, la liste des pays debordait de
// 22 px.
//
// Chaque cas ouvre la vraie feuille, puis un vrai clavier simule
// (`viewInsets`), et verifie trois choses :
// 1. aucun debordement (aucune exception de mise en page) ;
// 2. le champ entier au-dessus du clavier, et dans la partie visible de la
//    feuille ;
// 3. au moins une ligne de liste visible, ou atteignable en defilant.
//
// Contre-epreuve : sur la tete f34351197e (avant ce correctif), 10 des 12
// cas echouent ; seuls les deux cas « Liste des pays, 375x667 » (natif et
// web) passaient deja. Les quatre cas « 390x844, texte 200 % » echouent
// eux aussi (corrige dans la revue de 82a04da9, point 7).
//
// Revue de 82a04da9 (point 1) : « Rechercher » remettait a zero le premier
// defilement trouve au-dessus du champ ; en vue basse, c'est la feuille
// entiere, et le champ partait sous le haut de l'ecran. Les cas « le champ
// ne bouge pas » mesurent sa place avant et apres « Rechercher », clavier
// ouvert, puis verifient que la premiere famille se voit sous le champ ou
// s'atteint sans que le champ quitte l'ecran. Contre-epreuve sur 82a04da9 :
// voir le message du commit.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/indicatifs_telephoniques.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/menu_corrections_dossier.dart';
import 'package:rewayah_academy/features/inscription/etapes/telephone_etape.dart';

import '../support/gestion_eleves/faux_eleves_familles.dart';
import '../support/harnais.dart';

LigneFamille _famille(int i) => LigneFamille(
  id: 'f$i',
  nom: 'Benali $i',
  etat: EtatFamille.active,
  titulairePrenom: 'Karim',
  titulaireNom: 'Benali',
  secondAdulte: false,
  eleves: 1,
  elevesActifs: 1,
  signaux: const <SignalEleve>[],
  dette: false,
  couleur: i,
);

const CibleCorrection _cible = CibleCorrection(
  id: 'e1',
  prenom: 'Yasmine',
  nom: 'Haddad',
  mineur: true,
  foyerId: 'f0',
);

/// Un cas : la vue, le clavier, l'echelle du texte.
typedef _Cas = ({String nom, Size vue, double clavier, double texte});

const List<_Cas> _cas = <_Cas>[
  (nom: '375x667, clavier 260', vue: Size(375, 667), clavier: 260, texte: 1),
  (nom: '844x390, clavier 200', vue: Size(844, 390), clavier: 200, texte: 1),
  (
    nom: '390x844, texte 200 %, clavier 300',
    vue: Size(390, 844),
    clavier: 300,
    texte: 2,
  ),
];

void _preparer(WidgetTester tester, _Cas cas, {required bool web}) {
  final bool avant = AppBottomSheet.clavierAnime;
  AppBottomSheet.clavierAnime = web;
  addTearDown(() => AppBottomSheet.clavierAnime = avant);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = cas.vue;
  addTearDown(tester.view.reset);
  if (cas.texte != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = cas.texte;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
}

Future<void> _ouvrirAvec(
  WidgetTester tester,
  void Function(BuildContext context) ouvrir, {
  List<Override> surcharges = const <Override>[],
}) async {
  await tester.pumpWidget(
    hote(
      Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            onPressed: () => ouvrir(context),
            child: const Text('Ouvrir'),
          ),
        ),
      ),
      surcharges: <Override>[
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        ...surcharges,
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ouvrir'));
  await tester.pumpAndSettle();
}

/// Le rectangle visible de [cible] : coupe par chaque defilement qui la
/// contient, par le haut de la feuille et par le bord du clavier.
Rect _partieVisible(WidgetTester tester, Finder cible, double bordClavier) {
  Rect r = tester.getRect(cible);
  final Rect feuille = tester.getRect(find.byType(AppBottomSheet));
  r = r.intersect(
    Rect.fromLTRB(feuille.left, feuille.top, feuille.right, bordClavier),
  );
  for (final Element e
      in find
          .ancestor(of: cible, matching: find.byType(Scrollable))
          .evaluate()) {
    final RenderBox vue = e.findRenderObject()! as RenderBox;
    r = r.intersect(vue.localToGlobal(Offset.zero) & vue.size);
  }
  return r;
}

Future<void> _verifier(
  WidgetTester tester, {
  required Finder champ,
  required Finder ligne,
  required _Cas cas,
}) async {
  // 1. Aucun debordement.
  expect(tester.takeException(), isNull);
  final double bordClavier = cas.vue.height - cas.clavier;
  // 2. Le champ entier, au-dessus du clavier et dans la partie visible.
  final Rect rChamp = tester.getRect(champ);
  expect(
    rChamp.bottom,
    lessThanOrEqualTo(bordClavier + 0.5),
    reason: 'le champ passe sous le clavier ($rChamp, bord $bordClavier)',
  );
  final Rect vu = _partieVisible(tester, champ, bordClavier);
  expect(
    vu.height,
    closeTo(rChamp.height, 0.5),
    reason: 'le champ est coupe ($rChamp, visible $vu)',
  );
  // 3. Une ligne de liste visible, ou atteignable en defilant.
  final Finder premiere = ligne.first;
  expect(premiere, findsOneWidget);
  if (_partieVisible(tester, premiere, bordClavier).height <
      tester.getRect(premiere).height - 0.5) {
    await tester.ensureVisible(premiere);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
  final Rect rLigne = tester.getRect(premiere);
  final Rect vueLigne = _partieVisible(tester, premiere, bordClavier);
  expect(
    vueLigne.height,
    closeTo(rLigne.height, 0.5),
    reason: 'aucune ligne de liste atteignable ($rLigne, visible $vueLigne)',
  );
}

void main() {
  for (final bool web in <bool>[false, true]) {
    final String plateforme = web ? 'web' : 'natif';
    for (final _Cas cas in _cas) {
      testWidgets('Rattacher a une famille, $plateforme, ${cas.nom} : rien ne '
          'deborde, le champ reste au-dessus du clavier, une famille se voit', (
        WidgetTester tester,
      ) async {
        _preparer(tester, cas, web: web);
        await _ouvrirAvec(
          tester,
          (BuildContext context) => FeuilleCorrection.ouvrir(
            context,
            geste: GesteCorrection.rattacherEnfant,
            cible: _cible,
          ),
          surcharges: <Override>[
            portFamillesProvider.overrideWithValue(
              FauxFamilles(
                familles: <LigneFamille>[
                  for (int i = 1; i <= 6; i++) _famille(i),
                ],
              ),
            ),
          ],
        );
        final Finder champ = find.descendant(
          of: find.byKey(
            const ValueKey<String>('correction-recherche-famille'),
          ),
          matching: find.byType(TextField),
        );
        await tester.showKeyboard(champ);
        tester.view.viewInsets = FakeViewPadding(bottom: cas.clavier);
        await tester.pumpAndSettle();
        await tester.enterText(champ, 'Benali');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        await _verifier(
          tester,
          champ: champ,
          ligne: find.byKey(const ValueKey<String>('correction-famille-f1')),
          cas: cas,
        );
      });

      testWidgets('Liste des pays, $plateforme, ${cas.nom} : rien ne '
          'deborde, le champ reste au-dessus du clavier, un pays se voit', (
        WidgetTester tester,
      ) async {
        _preparer(tester, cas, web: web);
        await _ouvrirAvec(
          tester,
          (BuildContext context) => choisirPays(context, 'FR'),
        );
        final Finder champ = find.byKey(TelephoneEtape.rechercheKey);
        await tester.showKeyboard(champ);
        tester.view.viewInsets = FakeViewPadding(bottom: cas.clavier);
        await tester.pumpAndSettle();
        await _verifier(
          tester,
          champ: champ,
          ligne: find.byKey(
            TelephoneEtape.paysKey(chercherPaysTelephone('').first.code),
          ),
          cas: cas,
        );
        // Le clavier se ferme : la feuille reprend sa forme, sans
        // debordement.
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  // Revue de 82a04da9 (point 1).
  for (final bool web in <bool>[false, true]) {
    final String plateforme = web ? 'web' : 'natif';
    for (final _Cas cas in _cas) {
      testWidgets('Rattacher, $plateforme, ${cas.nom} : « Rechercher » clavier '
          'ouvert ne deplace pas le champ', (WidgetTester tester) async {
        _preparer(tester, cas, web: web);
        await _ouvrirAvec(
          tester,
          (BuildContext context) => FeuilleCorrection.ouvrir(
            context,
            geste: GesteCorrection.rattacherEnfant,
            cible: _cible,
          ),
          surcharges: <Override>[
            portFamillesProvider.overrideWithValue(
              FauxFamilles(
                familles: <LigneFamille>[
                  for (int i = 1; i <= 10; i++) _famille(i),
                ],
              ),
            ),
          ],
        );
        final Finder champ = find.descendant(
          of: find.byKey(
            const ValueKey<String>('correction-recherche-famille'),
          ),
          matching: find.byType(TextField),
        );
        final Finder f1 = find.byKey(
          const ValueKey<String>('correction-famille-f1'),
        );
        final double bordClavier = cas.vue.height - cas.clavier;
        await tester.showKeyboard(champ);
        tester.view.viewInsets = FakeViewPadding(bottom: cas.clavier);
        await tester.pumpAndSettle();
        // Deux recherches : la premiere, puis une seconde apres avoir fait
        // defiler la liste jusqu'a une famille.
        for (int tour = 1; tour <= 2; tour++) {
          await tester.enterText(champ, tour == 1 ? 'Benali' : 'Benali ');
          await tester.pumpAndSettle();
          final double avant = tester.getRect(champ).top;
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final Rect apres = tester.getRect(champ);
          expect(
            apres.top - avant,
            closeTo(0, 1),
            reason:
                'tour $tour : le champ a bouge de ${apres.top - avant} px '
                'a « Rechercher »',
          );
          // Le champ entier reste visible, au-dessus du clavier.
          expect(apres.top, greaterThanOrEqualTo(-0.5), reason: 'tour $tour');
          expect(
            _partieVisible(tester, champ, bordClavier).height,
            closeTo(apres.height, 0.5),
            reason: 'tour $tour : le champ est coupe ($apres)',
          );
          // La premiere famille s'atteint en defilant (le plus petit
          // defilement : elle arrive par le bas, au-dessus du clavier).
          // NON TENU, mesure le 04/12/2026 : dans ces trois cas, la feuille
          // est en vue basse et il n'y a pas la place de montrer a la fois
          // le champ entier et la premiere famille. Du haut du champ au bas
          // de la premiere famille : 444 px pour 340 px visibles (375x667),
          // 252 pour 190 (844x390), 1 132 pour 460 (390x844, 200 %). La
          // famille vue, le champ est donc hors de l'ecran ; il revient d'un
          // geste vers le bas.
          expect(f1, findsOneWidget);
          if (_partieVisible(tester, f1, bordClavier).height <
              tester.getRect(f1).height - 0.5) {
            await Scrollable.ensureVisible(
              tester.element(f1),
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
            await tester.pumpAndSettle();
          }
          expect(
            _partieVisible(tester, f1, bordClavier).height,
            closeTo(tester.getRect(f1).height, 0.5),
            reason: 'tour $tour : la premiere famille ne s atteint pas',
          );
          if (tour == 1) {
            final Finder f6 = find.byKey(
              const ValueKey<String>('correction-famille-f6'),
            );
            await tester.ensureVisible(f6);
            await tester.pumpAndSettle();
          }
        }
      });
    }
  }
}
