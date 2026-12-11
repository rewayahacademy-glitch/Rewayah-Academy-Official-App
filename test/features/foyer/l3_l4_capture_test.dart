// L3 et L4 (maquettes famille, 11/12/2026) : captures R3 avant / apres du
// foyer et de la fiche d'un enfant. Sautees sans CAPTURE_DIR.
//
// Donnees fictives : le foyer de demonstration de la Finance (trois enfants,
// un a regulariser), une couleur par profil, une dette de la famille, des
// classes pour deux profils. Regenerer :
// `CAPTURE_DIR=<dossier> flutter test test/features/foyer/l3_l4_capture_test.dart`.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_accents_profils.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_dette_famille.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/dette_famille.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/accent_profil.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/foyer/role_foyer.dart';

import '../../capture/outil_capture.dart';
import '../../fixtures/tuteur/faux_classes_foyer.dart';
import '../../router/support_routeur.dart' hide stabiliser;
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

final DateTime _maintenant = DateTime(2026, 10, 4, 12);

const JeuFoyerFinance _jeu = JeuFoyerFinance.unARegulariser;

class _AppairageEnEchec extends FauxServiceAppairage {
  @override
  Future<List<EleveDuFoyer>> eleves() async =>
      throw Exception('lecture refusee');
}

class _Dette implements PortDetteFamille {
  const _Dette();
  @override
  Future<DetteFamille> lire() async =>
      DetteFamille.depuisJson(const <String, Object?>{
        'ouverte': true,
        'total_mineur': 1500,
        'lignes': <Object?>[
          <String, Object?>{
            'id': 'd1',
            'montant_mineur': 1500,
            'devise': 'USD',
            'motif': 'frais_contestation_perdue',
            'cree_le': '2026-09-24T10:00:00Z',
          },
        ],
      });
}

Future<void> _monter(
  WidgetTester tester, {
  required String depart,
  required Size taille,
  required ThemeMode theme,
  bool vide = false,
  bool erreur = false,
  bool horsLigne = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final List<FinancesProfil> profils = DonneesFinanceDemo.profils(_jeu);
  final FauxServiceAppairage service =
      (erreur ? _AppairageEnEchec() : FauxServiceAppairage())
        ..elevesRendus = vide
            ? <EleveDuFoyer>[]
            : <EleveDuFoyer>[
                for (final FinancesProfil p in profils)
                  EleveDuFoyer(
                    id: p.profilId,
                    prenom: p.prenom,
                    identifiantImmuable: 'STUD-FI-${p.profilId}',
                    mode: InterfaceMode.standard,
                    camera: CameraPolicy.allowed,
                    finAcces: DateTime(2026, 12, 31, 12),
                  ),
              ];
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: service,
        ),
        horlogeFoyerProvider.overrideWithValue(() => _maintenant),
        if (!vide && !erreur) ...<Override>[
          roleFoyerProvider.overrideWith(
            (Ref _) async =>
                const RoleFoyerLu(role: RoleFoyer.titulaire, femme: false),
          ),
          portPaiementsFoyerProvider.overrideWithValue(
            const PaiementsFoyerFinanceDemo(_jeu),
          ),
          portPolitiquesCommercialesProvider.overrideWithValue(
            const PolitiquesCommercialesDemo(),
          ),
          portPolitiqueFamilleProvider.overrideWithValue(
            const PolitiqueFamilleDemo(),
          ),
          portDetteFamilleProvider.overrideWithValue(const _Dette()),
          portAccentsProfilsProvider.overrideWithValue(
            AccentsProfilsEnMemoire(<String, AccentProfil>{
              profils[0].profilId: AccentProfil.menthe,
              profils[1].profilId: AccentProfil.lavande,
              profils[2].profilId: AccentProfil.peche,
            }),
          ),
          portClassesFoyerProvider.overrideWithValue(
            FauxClassesFoyer(
              classes: <ClasseFoyer>[
                ClasseFoyer(
                  eleveId: profils[0].profilId,
                  classe: classeFictive(libelle: 'Classe An-Nour'),
                ),
                ClasseFoyer(
                  eleveId: profils[1].profilId,
                  classe: classeFictive(
                    groupeId: 'classe-b',
                    libelle: 'Classe Al-Fajr',
                  ),
                ),
              ],
            ),
          ),
        ],
        if (horsLigne)
          horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(true)),
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
              themeMode: theme,
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(
    depart == 'fiche'
        ? Routes.ficheElevePour(profils[0].profilId)
        : Routes.tuteurFoyer,
  );
  await stabiliser(tester);
}

void main() {
  group('captures L3 L4 foyer', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    const List<(String, Size)> tailles = <(String, Size)>[
      ('390', Size(390, 844)),
      ('768', Size(768, 1024)),
      ('1280', Size(1280, 800)),
      ('1440', Size(1440, 900)),
      ('390-page', Size(390, 2400)),
      ('768-page', Size(768, 2200)),
      ('1280-page', Size(1280, 1500)),
      ('1440-page', Size(1440, 1500)),
    ];
    for (final String ecran in <String>['foyer', 'fiche']) {
      for (final (String nom, Size taille) in tailles) {
        for (final ThemeMode theme in <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          final String th = theme == ThemeMode.light ? 'clair' : 'sombre';
          testWidgets('$ecran $nom $th', (WidgetTester tester) async {
            await _monter(tester, depart: ecran, taille: taille, theme: theme);
            expect(tester.takeException(), isNull);
            await capturerVue(tester, '$ecran-$nom-$th');
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
    for (final (String etat, bool vide, bool erreur, bool horsLigne) e
        in <(String, bool, bool, bool)>[
          ('vide', true, false, false),
          ('erreur', false, true, false),
          ('hors-ligne', false, true, true),
        ]) {
      for (final (String nom, Size taille) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('1280', const Size(1280, 800)),
      ]) {
        testWidgets('foyer etat ${e.$1} $nom', (WidgetTester tester) async {
          await _monter(
            tester,
            depart: 'foyer',
            taille: taille,
            theme: ThemeMode.dark,
            vide: e.$2,
            erreur: e.$3,
            horsLigne: e.$4,
          );
          await capturerVue(tester, 'foyer-etat-${e.$1}-$nom-sombre');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
