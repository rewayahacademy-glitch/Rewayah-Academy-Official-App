// « La salle est ouverte » sur les vraies pages de chaque role, a 360, 390 et
// 1280 de large. CAPTURE_DIR=... pour ecrire les images.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/cours_du_moment.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart'
    show classeDeLEleveProvider;
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle_seance/avis_salle_ouverte.dart';

import '../fixtures/tuteur/faux_seances_famille.dart';
import '../router/support_routeur.dart';
import '../support/harnais.dart';
import 'outil_capture.dart' hide stabiliser;

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final DateTime debut = DateTime.now().add(const Duration(minutes: 4));
  for (final (String nom, AppRole role, String depart)
      in const <(String, AppRole, String)>[
        ('page-eleve', AppRole.student, Routes.eleveSuivi),
        ('page-famille', AppRole.guardian, Routes.tuteurCompte),
        ('page-enseignant', AppRole.teacher, Routes.enseignantClasses),
      ]) {
    for (final Size taille in const <Size>[
      Size(360, 640),
      Size(390, 844),
      Size(1280, 800),
    ]) {
      testWidgets('$nom ${taille.width.toInt()}', (WidgetTester tester) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        late GoRouter routeur;
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...surchargesRouteur(FausseSourceSession(sessionActive(role))),
              ancreServeurMesureeProvider.overrideWith((Ref _) async {
                final DateTime m = DateTime.now();
                return AncreServeur(serveurUtc: m.toUtc(), appareil: m);
              }),
              seancesProvider.overrideWith(
                (Ref _) async => <Seance>[
                  Seance(
                    id: 's1',
                    debut: debut,
                    fin: debut.add(const Duration(hours: 1)),
                    statut: StatutSeance.planifiee,
                    eleveId: 'e1',
                    elevePrenom: 'Adam',
                    eleveIdentifiant: 'RA-DEMO-001',
                    enseignantId: 't1',
                    enseignantPrenom: 'Idris',
                    enseignantIdentifiant: 'RA-DEMO-002',
                  ),
                ],
              ),
              coursDuMomentProvider.overrideWith(
                (Ref _) async => const <Map<String, dynamic>>[],
              ),
              seancesEnseignantProvider.overrideWith(
                (Ref _) async => <SeanceEnseignant>[
                  seanceDeTest(debut: debut, groupeId: 'g1'),
                ],
              ),
              profilsElevesFoyerProvider.overrideWith(
                (Ref _) async => const <ProfilEleveFoyer>[
                  ProfilEleveFoyer(
                    eleveId: 'e1',
                    prenom: 'Adam',
                    nature: NatureProfilEleve.membreDuFoyer,
                    mode: InterfaceMode.standard,
                    camera: CameraPolicy.allowed,
                  ),
                ],
              ),
              prochaineSeanceProvider('e1').overrideWith(
                (Ref _) async => seanceFictive(
                  eleveId: 'e1',
                  debutUtc: debut.toUtc(),
                  statut: null,
                ),
              ),
              classeDeLEleveProvider('e1').overrideWith((Ref _) async => null),
            ],
            child: TranslationProvider(
              child: Consumer(
                builder: (BuildContext _, WidgetRef ref, Widget? _) {
                  routeur = ref.read(routeurProvider);
                  return MaterialApp.router(
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.pour(
                      InterfaceMode.standard,
                      Brightness.light,
                    ),
                    routerConfig: routeur,
                    builder: (BuildContext _, Widget? app) => Overlay.wrap(
                      child: Builder(
                        builder: (BuildContext c) => ColoredBox(
                          color: Theme.of(c).scaffoldBackgroundColor,
                          child: CoucheAvis(
                            avis: <Widget>[AvisSalleOuverte(routeur: routeur)],
                            child: app!,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await stabiliser(tester);
        routeur.go(depart);
        await stabiliser(tester);
        await stabiliser(tester);
        expect(find.byKey(AvisSalleOuverte.cle), findsOneWidget);
        await capturerVue(tester, '$nom-${taille.width.toInt()}');
        await tester.pumpWidget(const SizedBox());
      }, skip: sautSansCapture != false);
    }
  }
}
