// SALLE-1D (reprise du 10/12/2026, `fonctions.json` F02) : les pastilles
// d'etat (« En ligne », « Connecte », « A completer »...) ont le meme style
// sur tous les ecrans du parcours : toutes sont LA pastille du produit
// (`StatusPill`), jamais un point et un texte poses a la main.
//
// Les tests ECHOUENT sur l'ancien code : la ligne d'etat de la salle
// (« Reconnexion »), le statut des eleves du panneau et le « Cahier a
// completer » de la fin etaient trois dessins differents.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_radius.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_eleves.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/seance_demo.dart';
import '../../support/fin_1d.dart';

const Size t390 = Size(390, 844);
const Size t844 = Size(844, 390);
const Size t768 = Size(768, 1024);
const Size t1024 = Size(1024, 768);
const Size t1280 = Size(1280, 800);
const Size t1440 = Size(1440, 900);
const List<Size> toutes = <Size>[t390, t844, t768, t1024, t1280, t1440];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

void _rien() {}
void _aller(String _) {}

/// La signature visuelle d'une pastille : sa forme et la taille de son mot.
/// Deux pastilles du meme produit ont la meme.
String signature(WidgetTester tester, Finder texte) {
  final Finder pastille = find.ancestor(
    of: texte,
    matching: find.byType(StatusPill),
  );
  expect(
    pastille,
    findsOneWidget,
    reason: 'le mot doit etre dans une StatusPill, pas dessine a la main',
  );
  final Container boite = tester.widget<Container>(
    find.descendant(of: pastille, matching: find.byType(Container)).first,
  );
  final BoxDecoration deco = boite.decoration! as BoxDecoration;
  final Text mot = tester.widget<Text>(
    find.descendant(of: pastille, matching: find.byType(Text)).first,
  );
  return '${deco.borderRadius} ${mot.style?.fontSize}';
}

/// SALLE-1E (4) : sous 1200 points le panneau des eleves est par-dessus la
/// page et se demande.
Future<void> _ouvrirEleves(WidgetTester tester) async {
  final Finder tuile = find.byKey(const ValueKey<String>('salle-eleves'));
  if (find.byType(PanneauEleves).evaluate().isEmpty &&
      tuile.evaluate().isNotEmpty) {
    await tester.tap(tuile);
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  // LA signature du produit : le rayon de `StatusPill` et le corps de
  // `labelMedium`. Toute pastille d'etat du parcours porte celle-la.
  final String reference =
      '${AppRadius.arrondiLg} '
      '${AppTheme.pour(InterfaceMode.standard, Brightness.light).textTheme.labelMedium!.fontSize}';

  group('F02 : une seule pastille d etat sur tout le parcours', () {
    for (final Size taille in toutes) {
      testWidgets('salle ${_n(taille)} : « Reconnexion » est une StatusPill '
          '(enseignant)', (WidgetTester tester) async {
        final SalleFin salle = await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: finDemo.subtract(const Duration(minutes: 10)),
          taille: taille,
          seul: false,
        );
        salle.moteur.poser(EtatSalle.reconnexion);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // SALLE-UN-SEUL-CORPS (11/12/2026) : l'ile dit le reseau chez
        // l'enseignant aussi (plus de bandeau) : sa phrase de reconnexion.
        final Finder mot = find.text(t.salle.secours.reconnexion);
        // La ligne d'etat n'existe que dans la salle du telephone et de la
        // tablette en hauteur ; ailleurs la reconnexion se dit autrement
        // (bandeau). Quand elle est la, c'est la pastille du produit.
        if (taille == t390 || taille == t768) expect(mot, findsWidgets);
        if (mot.evaluate().isEmpty) return;
        expect(signature(tester, mot.first), reference);
        expect(tester.takeException(), isNull);
      });
    }

    for (final Size taille in <Size>[t1024, t1280, t1440]) {
      testWidgets('panneau des eleves ${_n(taille)} : « Connecte » et '
          '« Connexion perdue » sont des StatusPill du meme style', (
        WidgetTester tester,
      ) async {
        await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: finDemo.subtract(const Duration(minutes: 10)),
          taille: taille,
          seul: false,
        );
        await tester.pump(const Duration(seconds: 1));
        await _ouvrirEleves(tester);
        final Finder connecte = find.text(t.salle.seance.statut.connecte);
        expect(connecte, findsOneWidget);
        final String a = signature(tester, connecte);
        expect(a, reference);
      });
      testWidgets('panneau des eleves ${_n(taille)} : « Connexion perdue »', (
        WidgetTester tester,
      ) async {
        await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: finDemo.subtract(const Duration(minutes: 10)),
          taille: taille,
        );
        await tester.pump(const Duration(seconds: 1));
        await _ouvrirEleves(tester);
        final Finder perdue = find.text(
          t.salle.seance.statut.connexionInterrompue,
        );
        expect(perdue, findsOneWidget);
        expect(signature(tester, perdue), reference);
      });
    }

    for (final Size taille in <Size>[t390, t844, t1280]) {
      testWidgets('fin de seance ${_n(taille)} : « A completer » est une '
          'StatusPill du meme style', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            FinSeanceEnseignant(
              vue: DonneesSeanceDemo.vue(
                RoleSeance.enseignant,
                EtatDemoSalle.fin,
              ),
              actions: const ActionsSeance(onRetour: _rien, onNaviguer: _aller),
              onOuvrirCahier: _rien,
              onRevenirJournee: _rien,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        final Finder mot = find.text(t.salle.fin.enseignant.cahierACompleter);
        expect(mot, findsOneWidget);
        expect(signature(tester, mot), reference);
      });
    }
  });
}
