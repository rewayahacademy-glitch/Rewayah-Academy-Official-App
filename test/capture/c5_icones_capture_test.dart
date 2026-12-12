// C5-ICONES (03/12/2026, consigne 34) : Phosphor gardee, une icone dans les
// boutons Accueillir, Ecrire et Planifier l'entretien. Captures des vrais
// composants (`ActionPrincipale` avec son prefixe, entrees de `AppIcons`) et de
// la vraie barre de navigation (`NavShell`, onglet actif plein, les autres au
// repos), sur une page de test : 412, 1280 et 1440, clair et sombre ; arabe a
// l'envers (RTL) a 412 et a 1280, avec les icones retour, suivant, ouvrir et
// envoyer qui se miroitent. Donnees de test seulement.
//
// Saute sans CAPTURE_DIR (test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/candidature/modeles_autres_competences.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/choice_card_group.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import 'package:rewayah_academy/features/talents/libelles_talents.dart';

import '../support/harnais.dart' show sansPersonneConnectee;
import 'outil_capture.dart';

Widget _page() => Builder(
  builder: (BuildContext context) => PageShell(
    titre: t.admin.candidatures.entretien.planifier,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.lg,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: <Widget>[
            ActionPrincipale(
              libelle: t.admin.candidatures.decision.accepter,
              prefixe: Icon(AppIcons.succes.repos, size: AppSpacing.xl),
              pleineLargeur: false,
              onPress: () {},
            ),
            ActionPrincipale(
              libelle: t.admin.candidatures.lot.ecrire,
              prefixe: Icon(AppIcons.ecrire.repos, size: AppSpacing.xl),
              niveau: NiveauAction.secondaire,
              compacte: true,
              pleineLargeur: false,
              onPress: () {},
            ),
            ActionPrincipale(
              libelle: t.admin.candidatures.entretien.planifier,
              prefixe: Icon(AppIcons.calendrier.repos, size: AppSpacing.xl),
              niveau: NiveauAction.secondaire,
              compacte: true,
              pleineLargeur: false,
              onPress: () {},
            ),
          ],
        ),
        // Les quatre icones directionnelles : retour, suivant, ouvrir, envoyer.
        Row(
          spacing: AppSpacing.xl,
          children: <Widget>[
            Icon(AppIcons.retour.repos, size: AppSpacing.xxl),
            Icon(AppIcons.flecheAction.repos, size: AppSpacing.xxl),
            Icon(AppIcons.chevron.repos, size: AppSpacing.xxl),
            Icon(AppIcons.envoyerMessage.repos, size: AppSpacing.xxl),
          ],
        ),
      ],
    ),
  ),
);

/// Les icones des barres (eleve, direction) et l'illustration Pedagogie des
/// talents, lues dans les vraies tables.
Widget _planche() => PageShell(
  titre: 'Icônes',
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.xl,
    children: <Widget>[
      Wrap(
        spacing: AppSpacing.xl,
        runSpacing: AppSpacing.lg,
        children: <Widget>[
          for (final Destination d in destinationsPour(
            role: AppRole.student,
            mode: InterfaceMode.standard,
          ))
            Column(
              children: <Widget>[
                Icon(d.icone.repos, size: AppSpacing.xxxl),
                Text(d.libelle),
              ],
            ),
          Column(
            children: <Widget>[
              Icon(AppIcons.coran.repos, size: AppSpacing.xxxl),
              const Text('Coran'),
            ],
          ),
        ],
      ),
      Wrap(
        spacing: AppSpacing.xl,
        runSpacing: AppSpacing.lg,
        children: <Widget>[
          for (final AdminDomaine d in AdminDomaine.values)
            Column(
              children: <Widget>[
                Icon(d.icone.repos, size: AppSpacing.xxxl),
                Text(d.name),
              ],
            ),
        ],
      ),
      VueIllustrationChoix(
        illustration: illustrationFamille(FamilleCompetence.pedagogie),
        taille: VueIllustrationChoix.tailleLarge,
      ),
    ],
  ),
);

void main() {
  group('Capture : C5-ICONES', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (double largeur, ThemeMode theme, AppLocale langue)
        in <(double, ThemeMode, AppLocale)>[
          for (final double l in <double>[412, 1280, 1440])
            for (final ThemeMode m in <ThemeMode>[
              ThemeMode.light,
              ThemeMode.dark,
            ])
              (l, m, AppLocale.fr),
          for (final double l in <double>[412, 1280])
            (l, ThemeMode.light, AppLocale.ar),
        ]) {
      final String nom =
          '${largeur.toInt()}_${langue.name}_${theme.name == 'light' ? 'clair' : 'sombre'}';
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(tester, Size(largeur, 800), 1);
        await tester.pumpWidget(
          hoteCapture(
            NavShell(
              destinations: destinationsPour(
                role: AppRole.student,
                mode: InterfaceMode.standard,
              ),
              indexActif: 0,
              onAller: (_) {},
              child: _page(),
            ),
            surcharges: <Override>[sansPersonneConnectee()],
            themeMode: theme,
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'c5_$nom')}');
      });
    }
    testWidgets('planche_1280_clair', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(1280, 800), 1);
      await tester.pumpWidget(
        hoteCapture(
          _planche(),
          surcharges: <Override>[sansPersonneConnectee()],
        ),
      );
      await stabiliser(tester);
      expect(tester.takeException(), isNull);
      debugPrint(
        'PNG ${await capturer(tester, 'c5_barres_talents_1280_clair')}',
      );
    });
  });
}
