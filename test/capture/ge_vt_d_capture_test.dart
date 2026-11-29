// VT-D, captures R3 : la file des choix de classe dans « Classes à ouvrir », le
// refus de la porte, « Ce que la famille voit » et l'interrupteur du placement
// direct. Rendu par les tests de widgets, polices du depot, donnees de test
// (aucun nom reel). Commande :
//   CAPTURE_DIR=docs/current/captures/E2E/VT-D flutter test -j 1 \
//     test/capture/ge_vt_d_capture_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_regroupements_admin.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/carte_lignes.dart';
import 'package:rewayah_academy/features/admin_configuration_fonctionnalites/ligne_placement_direct.dart';
import 'package:rewayah_academy/features/admin_regroupements/apercu_vitrine_feuille.dart';
import 'package:rewayah_academy/features/admin_regroupements/file_choix_classe.dart';
import 'package:rewayah_academy/features/admin_regroupements/regroupements_page.dart';

import '../support/demo/regroupements_demo.dart';
import '../support/demo/vitrine_direction_demo.dart';
import 'outil_capture.dart';

class _SansEnseignants implements PortEnseignantsClasse {
  @override
  Future<List<EnseignantPropose>> pourClasse({
    required TypePublicGroupe public,
  }) async => const <EnseignantPropose>[];
}

class _Moteur implements PortConseils {
  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  }) async => PageCurseur<Conseil>(
    lignes: <Conseil>[
      for (final (int i, String nom) in <String>[
        'Filles du mercredi',
        'Filles du jeudi',
      ].indexed)
        Conseil.depuisJson(<String, Object?>{
          'rang': i + 1,
          'score': 0.9 - i / 10,
          'bande': 'conseille',
          'classe_id': 'classe-autre-$i',
          'libelle': nom,
          'classe': <String, Object?>{'places': 2},
        }),
    ],
    total: 2,
    suivant: null,
    taille: 2,
  );

  @override
  Future<PageCurseur<Conseil>> enseignantsConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  }) => throw UnimplementedError();

  @override
  Future<PageCurseur<Conseil>> profilsSemblables({
    String? eleve,
    String? apprenant,
    Map<String, Object?> filtre = const <String, Object?>{},
    String? curseur,
    int taille = 50,
  }) => throw UnimplementedError();
}

List<Override> _surcharges(VitrineDirectionFausse port) => <Override>[
  portVitrineDirectionProvider.overrideWithValue(port),
  portConseilsProvider.overrideWithValue(_Moteur()),
  portRegroupementsAdminProvider.overrideWithValue(RegroupementsDemo()),
  portEnseignantsClasseProvider.overrideWithValue(_SansEnseignants()),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
];

VitrineDirectionFausse _port({GesteRefuse? refus}) => VitrineDirectionFausse(
  refus: refus,
  lignes: <Map<String, Object?>>[
    choixJson('d1'),
    choixJson('d2', prenom: 'Salma', classe: 'Filles du jeudi'),
    choixJson('d3', prenom: 'Nour', classe: 'Filles du samedi'),
  ],
  vitrine: vitrineJson(
    cartes: <Map<String, Object?>>[
      carteJson('c1', titre: 'Ustadha Maryam'),
      carteJson('c2', etat: 'ouvre_bientot', conseillee: false, jour: 3),
      carteJson('c3', etat: 'en_formation', conseillee: false, jour: 5),
    ],
  ),
);

void main() {
  group('captures VT-D', () {
    setUpAll(chargerPolicesDuDepot);
    final List<(String, Size, AppLocale, ThemeMode, double)> vues =
        <(String, Size, AppLocale, ThemeMode, double)>[
          ('fr-1440', const Size(1440, 900), AppLocale.fr, ThemeMode.light, 1),
          ('fr-1280', const Size(1280, 800), AppLocale.fr, ThemeMode.light, 1),
          ('fr-390', const Size(390, 844), AppLocale.fr, ThemeMode.light, 1),
          ('fr-390-x2', const Size(390, 844), AppLocale.fr, ThemeMode.light, 2),
          ('ar-390', const Size(390, 844), AppLocale.ar, ThemeMode.light, 1),
          (
            'sombre-1440',
            const Size(1440, 900),
            AppLocale.fr,
            ThemeMode.dark,
            1,
          ),
        ];

    Future<void> monter(
      WidgetTester tester,
      Widget ecran,
      VitrineDirectionFausse port,
      (String, Size, AppLocale, ThemeMode, double) v,
    ) async {
      masquerRubanDebug();
      await tester.runAsync(() => LocaleSettings.setLocale(v.$3));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      // Texte a 200 % : une vue haute, les lignes deviennent longues.
      fixerVueCapture(tester, v.$5 > 1 ? Size(v.$2.width, 1800) : v.$2, 1);
      await tester.pumpWidget(
        hoteCapture(
          ecran,
          surcharges: _surcharges(port),
          themeMode: v.$4,
          echelleTexte: v.$5,
        ),
      );
      await stabiliser(tester);
    }

    for (final (String, Size, AppLocale, ThemeMode, double) v in vues) {
      testWidgets('page-${v.$1}', (WidgetTester tester) async {
        await monter(tester, const RegroupementsPage(), _port(), v);
        await capturerVue(tester, 'file-choix-classe-${v.$1}');
      });

      testWidgets('refus-${v.$1}', (WidgetTester tester) async {
        await monter(
          tester,
          const RegroupementsPage(),
          _port(refus: const GesteRefuse('classe_pleine')),
          v,
        );
        await tester.tap(find.byKey(SectionChoixClasse.clePlacer('d1')));
        await stabiliser(tester);
        await capturerVue(tester, 'refus-porte-${v.$1}');
      });

      testWidgets('apercu-${v.$1}', (WidgetTester tester) async {
        await monter(tester, const RegroupementsPage(), _port(), v);
        await tester.tap(find.byKey(SectionChoixClasse.cleVitrine('d1')));
        await stabiliser(tester);
        expect(find.byKey(ApercuVitrineFeuille.cle), findsOneWidget);
        await capturerVue(tester, 'ce-que-la-famille-voit-${v.$1}');
      });

      testWidgets('interrupteur-${v.$1}', (WidgetTester tester) async {
        await monter(
          tester,
          const Scaffold(
            body: SingleChildScrollView(
              child: CarteLignes(lignes: <Widget>[LignePlacementDirect()]),
            ),
          ),
          _port(),
          v,
        );
        await capturerVue(tester, 'interrupteur-${v.$1}');
      });
    }
  }, skip: sautSansCapture);
}
