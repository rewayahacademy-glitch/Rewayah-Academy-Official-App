// H19-F (18/12/2026) : captures du lot (docs/current/captures/E2E/h19f-famille/),
// a 390, 1280 et 1440, en francais et en arabe, sur les vrais ecrans et le
// vrai routeur. Donnees fictives seulement.
//
// 1. S1-02 : la recharge ouverte depuis « Mes finances » de l'eleve adulte,
//    sous SA barre (Aujourd'hui, Apprendre, Suivi, Profil).
// 2. S1-05 : son parcours, etape photo : la photo se pose sur place.
// 3. S1-07 : A2 choisi dans Suivi ; l'onglet Accueil montre A2.
// 4. S1-08 : « Historique » depuis la Classe de A1 (Suivi deja ouvert sur A2) :
//    A1 et sa classe.
//
// Saute sans CAPTURE_DIR. Usage :
//   CAPTURE_DIR=docs/current/captures/E2E flutter test --no-pub \
//     test/capture/h19f_famille_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart';
import 'package:rewayah_academy/features/classe_tuteur/contexte_classe.dart'
    show cheminClasse;
import 'package:rewayah_academy/features/demo/finance_demo.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart'
    show RechargeFoyerPage;
import 'package:rewayah_academy/features/foyer/photo_eleve.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/suivi_foyer_page.dart';

import '../features/accueil_adulte/support_accueil_adulte_route.dart';
import '../features/historique/support_historique.dart' hide seanceFictive;
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../support/harnais.dart';
import '../support/monter_recrutement.dart';
import '../support/tarifs_faux.dart';
import 'outil_capture.dart';

const String _a1 = 'foyer-a-eleve-1';
const String _a2 = 'foyer-a-eleve-2';

final FinancesProfil _moi = DonneesFinanceDemo.financesAdulte(
  profilId: 'p-guardian',
  prenom: 'Karim',
);

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _profil(String nom) => find.descendant(
  of: find.byType(SelecteurProfils),
  matching: find.text(nom),
);

void main() {
  group('Captures H19-F', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(390, 844),
        Size(1280, 800),
        Size(1440, 900),
      ]) {
        final String code = langue.languageCode;
        final int largeur = taille.width.toInt();
        final TextDirection sens = langue == AppLocale.ar
            ? TextDirection.rtl
            : TextDirection.ltr;
        String nom(String quoi) => 'h19f-famille/h19f_${quoi}_${code}_$largeur';

        testWidgets('$code $largeur : S1-02 recharge dans l espace eleve', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          await monterAccueilAdulteReel(
            tester,
            taille: taille,
            direction: sens,
            surcharges: <Override>[
              ...surchargesAccueilAdulte(),
              portMesFinancesProvider.overrideWithValue(MesFinancesDemo(_moi)),
              portRechargeFoyerProvider.overrideWithValue(
                RechargeAdulteDemo(_moi),
              ),
            ],
            depart: Routes.eleveFinances,
          );
          await _toucher(tester, find.byKey(FinancesElevePage.rechargerKey));
          expect(find.byType(RechargeFoyerPage), findsOneWidget);
          debugPrint(
            'PNG ${await capturerVue(tester, nom('s102_recharge_eleve'))}',
          );
        });

        testWidgets('$code $largeur : S1-05 photo posee sur place', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          await monterRecrutement(
            tester,
            chemin: Routes.eleveAdulteParcours,
            ecran: (_) => ChoisirClassePage(
              eleveId: 'e1',
              soi: true,
              fuseau: 'Europe/Paris',
              prenom: 'Bocar',
              langue: 'francais',
              onQuitter: () {},
            ),
            surcharges: <Override>[
              portVitrineProvider.overrideWithValue(
                VitrineDemo(photoManquante: true),
              ),
              elevesDuFoyerProvider.overrideWith(
                (Ref _) async => const <EleveDuFoyer>[],
              ),
              photoPersonneProvider.overrideWith(
                (Ref _, String _) async => null,
              ),
              sansPersonneConnectee(),
              surchargeTarifs(),
            ],
            largeur: taille.width,
            hauteur: taille.height,
            direction: sens,
          );
          await tester.pumpAndSettle();
          for (final int j in <int>[2, 4, 6]) {
            await _toucher(
              tester,
              find.byKey(ValueKey<String>('vitrine-jour-$j')),
            );
          }
          await _toucher(tester, find.text(t.commun.continuer));
          await tester.enterText(
            find.descendant(
              of: find.byKey(ChampHeure.champKey),
              matching: find.byType(TextField),
            ),
            '17',
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(t.vitrine.chercher));
          await tester.pumpAndSettle();
          await tester.tap(find.text(t.vitrine.chercher));
          for (int i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          await tester.pumpAndSettle();
          await _toucher(
            tester,
            find.byKey(const ValueKey<String>('carte-demo-a')),
          );
          await _toucher(tester, find.text(t.vitrine.choisir));
          await tester.pumpAndSettle();
          expect(find.byType(EditeurPhotoEleve), findsOneWidget);
          await tester.ensureVisible(find.byType(EditeurPhotoEleve));
          await tester.pumpAndSettle();
          debugPrint('PNG ${await capturerVue(tester, nom('s105_photo_soi'))}');
        });

        Future<GoRouter> famille(WidgetTester tester, String depart) =>
            monterHistorique(
              tester,
              depart: depart,
              taille: taille,
              autres: <Override>[
                portClassesFoyerProvider.overrideWithValue(
                  FauxClassesFoyer(
                    classes: <ClasseFoyer>[
                      ClasseFoyer(eleveId: _a1, classe: classeFictive()),
                      ClasseFoyer(
                        eleveId: _a2,
                        classe: classeFictive(
                          groupeId: 'classe-b',
                          libelle: 'Classe fictive B',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );

        testWidgets(
          '$code $largeur : S1-07 l Accueil garde le choix de Suivi',
          (WidgetTester tester) async {
            masquerRubanDebug();
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
            await famille(tester, '${Routes.tuteurAccueil}?eleve=$_a1');
            await toucherDestination(tester, t.nav.tuteur.suivi);
            await _toucher(tester, _profil('Élève A2'));
            await toucherDestination(tester, t.nav.tuteur.accueil);
            expect(find.byType(AccueilFamillePage), findsOneWidget);
            expect(
              tester
                  .widget<SelecteurProfils>(find.byType(SelecteurProfils))
                  .selectionId,
              _a2,
            );
            debugPrint(
              'PNG ${await capturerVue(tester, nom('s107_accueil_garde_a2'))}',
            );
          },
        );

        testWidgets('$code $largeur : S1-08 Historique depuis la Classe de A1', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          // Suivi deja ouvert sur A2 ; puis la Classe de A1, et « Historique ».
          final GoRouter routeur = await famille(
            tester,
            '${Routes.tuteurAccueil}?eleve=$_a2',
          );
          await toucherDestination(tester, t.nav.tuteur.suivi);
          await toucherDestination(tester, t.nav.tuteur.accueil);
          unawaited(routeur.push(cheminClasse(classeA.groupeId, _a1)));
          for (int i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await _toucher(tester, find.text(t.classe.historique));
          expect(find.byType(SuiviFoyerPage), findsOneWidget);
          expect(
            tester
                .widget<SelecteurProfils>(find.byType(SelecteurProfils))
                .selectionId,
            _a1,
          );
          debugPrint(
            'PNG ${await capturerVue(tester, nom('s108_suivi_depuis_classe_a1'))}',
          );
        });
      }
    }
  });
}
