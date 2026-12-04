// HORAIRES-MINUTES (R3) : le champ d'heure au quart d'heure, la ou la famille
// ecrit son voeu (« Choisir un creneau », etape de l'heure) et la ou la
// direction cree un creneau de la vitrine (« Nouvelle offre »). A 390, 1280 et
// 1440, en clair et en sombre, en francais et en arabe ; les etats de la page
// de la direction (chargement, contenu, erreur, hors ligne) et ceux du champ
// (vide, menu filtre, saisie refusee, 21:30 retenu).
//
// Directeur, 01/12/2026 : « Je veux changer un creneau et choisir 21h 30 mais
// je ne vois nulle part ou choisir les minutes alors que je l'avais
// explicitement demande. »
//
// Donnees de demonstration seulement (prenoms inventes). Sans CAPTURE_DIR ces
// tests sont sautes (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/HORAIRES-MINUTES/2026-12-03 \
//     flutter test test/capture/horaires_minutes_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offres_admin_demo.dart';
import 'package:rewayah_academy/core/offres/port_offres_admin.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/features/admin_offres/nouvelle_offre_page.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';

import 'outil_capture.dart';

/// Les regles de la page de la direction : lues, en attente ou en echec.
class _Regles extends OffresAdminDemo {
  _Regles({this.attente = false, this.echec = false});

  final bool attente;
  final bool echec;

  @override
  Future<ReglesCreationOffre> reglesCreation() {
    if (attente) return Completer<ReglesCreationOffre>().future;
    if (echec) return Future<ReglesCreationOffre>.error(StateError('lecture'));
    return super.reglesCreation();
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

Finder get _champ => find.descendant(
  of: find.byKey(ChampHeure.champKey),
  matching: find.byType(TextField),
);

void main() {
  group('Capture : HORAIRES-MINUTES', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    // --- La famille : l'heure du voeu ---------------------------------------
    for (final (int, ThemeMode, bool) v in _vues) {
      final String suffixe = _suffixe(v);
      for (final bool horsLigne in <bool>[false, true]) {
        if (horsLigne && v.$1 == 1280) continue;
        testWidgets('famille ${horsLigne ? 'hors ligne ' : ''}$suffixe', (
          WidgetTester tester,
        ) async {
          if (v.$3) LocaleSettings.setLocaleSync(AppLocale.ar);
          fixerVueCapture(tester, Size(v.$1.toDouble(), 900), 1);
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
                portVitrineProvider.overrideWithValue(VitrineDemo(fille: true)),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(horsLigne),
                ),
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
          Future<void> capture(String ecran) async {
            await tester.pumpAndSettle();
            debugPrint(
              'PNG ${await capturerVue(tester, 'famille_${ecran}_${horsLigne ? 'hors_ligne_' : ''}$suffixe')}',
            );
          }

          await capture('1_vide');
          if (horsLigne) return;
          await tester.tap(_champ);
          await tester.pumpAndSettle();
          await tester.enterText(_champ, '21:');
          await tester.pumpAndSettle();
          await capture('2_menu_21');
          await tester.enterText(_champ, '21:20');
          await tester.pumpAndSettle();
          await capture('3_refus_2120');
          await tester.enterText(_champ, '21:30');
          await tester.pumpAndSettle();
          await capture('4_2130');
          await tester.tap(find.text(t.vitrine.chercher));
          await tester.pump();
          await tester.pump(AppMouvement.vitrineEtape * 2);
          debugPrint(
            'PNG ${await capturerVue(tester, 'famille_5_recherche_$suffixe')}',
          );
          await tester.pump(AppMouvement.vitrineRechercheMin);
          await tester.pump();
          await capture('6_places_2130');
        });
      }
    }

    // --- La direction : « Nouvelle offre » ----------------------------------
    for (final (int, ThemeMode, bool) v in _vues) {
      final String suffixe = _suffixe(v);
      for (final String etat in <String>[
        'chargement',
        'contenu',
        'erreur',
        'hors_ligne',
      ]) {
        testWidgets('direction $etat $suffixe', (WidgetTester tester) async {
          if (v.$3) LocaleSettings.setLocaleSync(AppLocale.ar);
          fixerVueCapture(
            tester,
            Size(v.$1.toDouble(), v.$1 < 600 ? 1900 : 1500),
            1,
          );
          await tester.pumpWidget(
            hoteCapture(
              Directionality(
                textDirection: v.$3 ? TextDirection.rtl : TextDirection.ltr,
                child: const NouvelleOffrePage(),
              ),
              themeMode: v.$2,
              surcharges: <Override>[
                portOffresAdminProvider.overrideWithValue(
                  _Regles(
                    attente: etat == 'chargement',
                    echec: etat == 'erreur' || etat == 'hors_ligne',
                  ),
                ),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(etat == 'hors_ligne'),
                ),
              ],
            ),
          );
          await stabiliser(tester);
          Future<void> capture(String nom) async {
            await stabiliser(tester);
            debugPrint(
              'PNG ${await capturerVue(tester, 'direction_${nom}_$suffixe')}',
            );
          }

          if (etat != 'contenu') {
            await capture(etat);
            return;
          }
          await tester.ensureVisible(_champ);
          await stabiliser(tester);
          await tester.tap(_champ);
          await stabiliser(tester);
          await tester.enterText(_champ, '21:');
          await capture('contenu_menu_21');
          await tester.enterText(_champ, '21:20');
          await capture('contenu_refus_2120');
          await tester.enterText(_champ, '21:30');
          await capture('contenu_2130');
        });
      }
    }
  });
}
