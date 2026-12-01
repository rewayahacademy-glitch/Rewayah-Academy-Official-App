// VT-STOCK-E (R3) : le parcours « Choisir un creneau », ecran par ecran, dans
// l'ordre (genre, jours, heure, recherche, places, photo, verifier, demande
// envoyee), a 390 et 1440, en clair et en sombre, en francais et en arabe.
//
// Donnees de demonstration seulement (VitrineDemo, prenoms inventes). Sans
// CAPTURE_DIR ces tests sont sautes (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/VT-STOCK-E/2026-12-01 \
//     flutter test test/capture/vt_stock_e_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';

import 'outil_capture.dart';

List<EleveDuFoyer> _eleves = <EleveDuFoyer>[];

EleveDuFoyer _eleve({String? cleAvatar}) => EleveDuFoyer(
  id: 'e1',
  prenom: 'Mariam',
  identifiantImmuable: 'RA-26-0001',
  mode: InterfaceMode.standard,
  camera: CameraPolicy.allowed,
  cleAvatar: cleAvatar,
);

void main() {
  group('Capture : VT-STOCK-E, Choisir un creneau', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (int, ThemeMode, bool) v in <(int, ThemeMode, bool)>[
      (390, ThemeMode.light, false),
      (390, ThemeMode.dark, true),
      (1440, ThemeMode.light, false),
      (1440, ThemeMode.dark, true),
    ]) {
      final String suffixe =
          '${v.$1}_${v.$2 == ThemeMode.dark ? 'sombre' : 'clair'}_'
          '${v.$3 ? 'ar' : 'fr'}';
      testWidgets(suffixe, (WidgetTester tester) async {
        if (v.$3) LocaleSettings.setLocaleSync(AppLocale.ar);
        _eleves = <EleveDuFoyer>[_eleve()];
        fixerVueCapture(tester, Size(v.$1.toDouble(), 900), 1);
        final VitrineDemo port = VitrineDemo(
          fille: true,
          genreInconnu: true,
          photoManquante: true,
        );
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
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
              suivisAttenteProvider.overrideWith(
                (Ref _) => Stream<List<SuiviAttente>>.value(
                  const <SuiviAttente>[],
                ),
              ),
              elevesDuFoyerProvider.overrideWith((Ref _) async => _eleves),
              photoPersonneProvider.overrideWith(
                (Ref _, String _) async => null,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        Future<void> toucher(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        Future<void> capture(String ecran) async {
          await tester.pumpAndSettle();
          debugPrint('PNG ${await capturerVue(tester, '${ecran}_$suffixe')}');
        }

        await capture('1_genre');
        await toucher(find.byKey(const ValueKey<String>('vitrine-genre-female')));
        await toucher(find.text(t.commun.continuer));
        await toucher(find.byKey(const ValueKey<String>('vitrine-jour-2')));
        await capture('2_jours');
        await toucher(find.byKey(const ValueKey<String>('vitrine-jour-4')));
        await toucher(find.byKey(const ValueKey<String>('vitrine-jour-6')));
        await tester.enterText(
          find.descendant(
            of: find.byKey(ChampHeure.champKey),
            matching: find.byType(TextField),
          ),
          '17',
        );
        await tester.pumpAndSettle();
        await capture('3_heure');
        await tester.tap(find.text(t.vitrine.chercher));
        await tester.pump();
        await tester.pump(AppMouvement.vitrineEtape * 2);
        debugPrint(
          'PNG ${await capturerVue(tester, '4_recherche_$suffixe')}',
        );
        await tester.pump(AppMouvement.vitrineRechercheMin);
        await tester.pump();
        await tester.pumpAndSettle();
        await toucher(find.byKey(const ValueKey<String>('carte-demo-a')));
        await capture('5_places');
        await toucher(find.text(t.vitrine.choisir));
        await capture('6_photo');
        _eleves = <EleveDuFoyer>[_eleve(cleAvatar: 'photo-1')];
        ProviderScope.containerOf(
          tester.element(find.byType(ChoisirClassePage)),
        ).invalidate(elevesDuFoyerProvider);
        await tester.pumpAndSettle();
        await toucher(find.text(t.commun.continuer));
        await capture('7_verifier');
        await toucher(find.text(t.vitrine.envoyer));
        await capture('8_envoyee');
      });
    }
  });
}
