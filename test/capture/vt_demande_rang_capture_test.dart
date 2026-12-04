// VT-DEMANDE-RANG (R3) : « Ce creneau ouvre plus vite » sur la carte d'une
// place qui porte deja des demandes d'autres familles, la ou la famille
// choisit (« Choisir un creneau », etape des places) et la ou la direction
// regarde la vitrine (« Creneaux de la vitrine »). A 390, 1280 et 1440, en
// clair et en sombre, en francais et en arabe ; les etats de l'etape des
// places : chargement (la recherche), contenu (le badge), vide, erreur, hors
// ligne.
//
// Directeur, 01/12/2026 : « est-ce que le creneau signale que "ce creneau
// ouvre plus vite" pour inciter a completer ? »
//
// Donnees de demonstration seulement (VitrineDemo, prenoms inventes). Sans
// CAPTURE_DIR ces tests sont sautes (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/VT-DEMANDE-RANG/2026-12-03 \
//     flutter test test/capture/vt_demande_rang_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart'
    show portVitrineDirectionProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/offres_admin_demo.dart';
import 'package:rewayah_academy/core/offres/port_offres_admin.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/features/admin_offres/admin_offres_page.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/vitrine_carte.dart';

import '../support/demo/vitrine_direction_demo.dart';
import '../support/tarifs_faux.dart';
import 'outil_capture.dart';

/// La recherche echoue (le serveur ne repond pas) : l'etat d'erreur.
class _VitrineEnEchec extends VitrineDemo {
  _VitrineEnEchec() : super(fille: true);

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) {
    if (voeu != null) return Future<PageVitrine>.error(StateError('lecture'));
    return super.lire(eleveId: eleveId, fuseau: fuseau, voeu: voeu);
  }
}

const List<(int, ThemeMode, bool)> _vues = <(int, ThemeMode, bool)>[
  (390, ThemeMode.light, false),
  (390, ThemeMode.dark, true),
  (1280, ThemeMode.light, false),
  (1440, ThemeMode.light, false),
  (1440, ThemeMode.dark, true),
];

String _suffixe((int, ThemeMode, bool) v) =>
    '${v.$1}_${v.$2 == ThemeMode.dark ? 'sombre' : 'clair'}_'
    '${v.$3 ? 'ar' : 'fr'}';

void main() {
  group('Capture : VT-DEMANDE-RANG', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    // --- La famille : l'etape des places ------------------------------------
    for (final (int, ThemeMode, bool) v in _vues) {
      final String suffixe = _suffixe(v);
      for (final String etat in <String>[
        'contenu',
        'vide',
        'erreur',
        'hors_ligne',
      ]) {
        testWidgets('famille $etat $suffixe', (WidgetTester tester) async {
          if (v.$3) LocaleSettings.setLocaleSync(AppLocale.ar);
          fixerVueCapture(tester, Size(v.$1.toDouble(), 900), 1);
          final StreamController<bool> reseau = StreamController<bool>();
          addTearDown(reseau.close);
          reseau.add(false);
          final VitrineDemo port = switch (etat) {
            'vide' => VitrineDemo(fille: true, sansCarte: true),
            'erreur' => _VitrineEnEchec(),
            _ => VitrineDemo(fille: true),
          };
          final List<EleveDuFoyer> eleves = <EleveDuFoyer>[
            const EleveDuFoyer(
              id: 'e1',
              prenom: 'Mariam',
              identifiantImmuable: 'RA-26-0001',
              mode: InterfaceMode.standard,
              camera: CameraPolicy.allowed,
              cleAvatar: 'photo-1',
            ),
          ];
          await tester.pumpWidget(
            hoteCapture(
              Directionality(
                textDirection: v.$3 ? TextDirection.rtl : TextDirection.ltr,
                child: ChoisirClassePage(
                  eleveId: 'e1',
                  fuseau: 'Europe/Paris',
                  prenom: 'Mariam',
                  langue: 'francais',
                  tranche: libelleTranche('enfant_6_9'),
                  onQuitter: () {},
                ),
              ),
              themeMode: v.$2,
              surcharges: <Override>[
                portVitrineProvider.overrideWithValue(port),
                horsLigneProvider.overrideWith((Ref _) => reseau.stream),
                suivisAttenteProvider.overrideWith(
                  (Ref _) =>
                      Stream<List<SuiviAttente>>.value(const <SuiviAttente>[]),
                ),
                elevesDuFoyerProvider.overrideWith((Ref _) async => eleves),
                photoPersonneProvider.overrideWith(
                  (Ref _, String _) async => null,
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          for (final int j in <int>[2, 4, 6]) {
            final Finder f = find.byKey(ValueKey<String>('vitrine-jour-$j'));
            await tester.ensureVisible(f);
            await tester.pumpAndSettle();
            await tester.tap(f);
            await tester.pumpAndSettle();
          }
          await tester.enterText(
            find.descendant(
              of: find.byKey(ChampHeure.champKey),
              matching: find.byType(TextField),
            ),
            '17:00',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(t.vitrine.chercher));
          await tester.pump();
          await tester.pump(AppMouvement.vitrineEtape * 2);
          if (etat == 'contenu') {
            debugPrint(
              'PNG ${await capturerVue(tester, 'famille_chargement_$suffixe')}',
            );
          }
          await tester.pump(AppMouvement.vitrineRechercheMin);
          await tester.pump();
          if (etat == 'erreur') {
            // La lecture en echec est relancee (Riverpod) et l'etat d'echec
            // s'anime : on avance l'horloge jusqu'a la phrase de l'echec.
            for (
              int i = 0;
              i < 400 && find.text(t.vitrine.erreur).evaluate().isEmpty;
              i++
            ) {
              await tester.pump(AppMouvement.vitrineEtape);
            }
            expect(find.text(t.vitrine.erreur), findsOneWidget);
            expect(
              find.byKey(
                const ValueKey<String>('carte-ouvre-plus-vite-demo-b'),
              ),
              findsNothing,
            );
          } else {
            await tester.pumpAndSettle();
          }
          final Finder badge = find.byKey(
            const ValueKey<String>('carte-ouvre-plus-vite-demo-b'),
          );
          if (etat == 'contenu' || etat == 'hors_ligne') {
            expect(badge, findsOneWidget);
            expect(find.text(t.vtDemandeRang.ouvrePlusVite), findsOneWidget);
            await tester.ensureVisible(badge);
            await tester.pumpAndSettle();
          }
          if (etat == 'hors_ligne') {
            reseau.add(true);
            await tester.pumpAndSettle();
          }
          debugPrint(
            'PNG ${await capturerVue(tester, 'famille_${etat}_$suffixe')}',
          );
        });
      }
    }

    // --- La direction : « Creneaux de la vitrine » --------------------------
    for (final (int, ThemeMode, bool) v in _vues) {
      final String suffixe = _suffixe(v);
      testWidgets('direction $suffixe', (WidgetTester tester) async {
        if (v.$3) LocaleSettings.setLocaleSync(AppLocale.ar);
        fixerVueCapture(
          tester,
          Size(v.$1.toDouble(), v.$1 < 600 ? 1700 : 1000),
          1,
        );
        await tester.pumpWidget(
          hoteCapture(
            Directionality(
              textDirection: v.$3 ? TextDirection.rtl : TextDirection.ltr,
              child: const AdminOffresPage(),
            ),
            themeMode: v.$2,
            surcharges: <Override>[
              portOffresAdminProvider.overrideWithValue(OffresAdminDemo()),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
              portVitrineDirectionProvider.overrideWithValue(
                VitrineDirectionFausse(
                  cartesProfil: <Map<String, Object?>>[
                    carteProfilJson(
                      'k-classe',
                      sorte: 'classe',
                      heure: 18,
                      enseignants: null,
                      groupe: 'g1',
                    ),
                    <String, Object?>{
                      ...carteProfilJson(
                        'k-offre',
                        sorte: 'offre',
                        offre: 'o1',
                      ),
                      'ouvre_plus_vite': true,
                    },
                    <String, Object?>{
                      ...carteProfilJson(
                        'k-cellule',
                        jours: <int>[1, 3, 5],
                        heure: 19,
                      ),
                      'ouvre_plus_vite': true,
                    },
                    carteProfilJson(
                      'k-autre',
                      jours: <int>[1, 3, 5],
                      heure: 20,
                    ),
                  ],
                ),
              ),
              surchargeTarifs(),
            ],
          ),
        );
        await stabiliser(tester);
        expect(
          find.byKey(const ValueKey<String>('carte-ouvre-plus-vite-k-offre')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('carte-ouvre-plus-vite-k-autre')),
          findsNothing,
        );
        debugPrint('PNG ${await capturerVue(tester, 'direction_$suffixe')}');
      });
    }

    // --- La carte a 320 points : « Dernieres places », « Choisie » et le
    // badge ensemble. Avant ce lot, les deux premieres debordaient de la carte
    // (119 points a texte x1) ; elles passent maintenant a la ligne.
    for (final (ThemeMode, bool, double) v in <(ThemeMode, bool, double)>[
      (ThemeMode.light, false, 1),
      (ThemeMode.light, false, 2),
      (ThemeMode.dark, true, 1),
      (ThemeMode.dark, true, 2),
    ]) {
      final String suffixe =
          '320_${v.$1 == ThemeMode.dark ? 'sombre' : 'clair'}_'
          '${v.$2 ? 'ar' : 'fr'}_x${v.$3.toInt()}';
      testWidgets('carte $suffixe', (WidgetTester tester) async {
        if (v.$2) LocaleSettings.setLocaleSync(AppLocale.ar);
        fixerVueCapture(tester, Size(320, v.$3 > 1 ? 1100 : 640), 1);
        await tester.pumpWidget(
          hoteCapture(
            Directionality(
              textDirection: v.$2 ? TextDirection.rtl : TextDirection.ltr,
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: CarteVitrineVue(
                    carte: CarteVitrine.depuisJson(<String, dynamic>{
                      'carte': 'c320',
                      'sorte': 'cellule',
                      'etat': 'place',
                      'langue': 'francais',
                      'cote': 'filles',
                      'nb_enseignants': 6,
                      'dernieres_places': true,
                      'ouvre_plus_vite': true,
                      'creneaux': <Object?>[
                        for (final int j in <int>[2, 4, 6])
                          <String, Object?>{
                            'jour': j,
                            'heure': 19,
                            'minute': 0,
                            'duree': 60,
                          },
                      ],
                    }),
                    choisie: true,
                    onChoisir: () {},
                  ),
                ),
              ),
            ),
            themeMode: v.$1,
            echelleTexte: v.$3,
            surcharges: <Override>[
              languesCoursProvider.overrideWith(
                (_) => Future<List<LangueCours>>.value(const <LangueCours>[]),
              ),
              surchargeTarifs(),
            ],
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('carte-ouvre-plus-vite-c320')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('carte-dernieres-places')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('carte-choisie')),
          findsOneWidget,
        );
        debugPrint('PNG ${await capturerVue(tester, 'carte_$suffixe')}');
      });
    }
  });
}
