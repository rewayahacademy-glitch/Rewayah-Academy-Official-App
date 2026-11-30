// VT-F (R3) : « Choisir la classe », l'ecran de la vitrine cote famille.
//
// Etats captures : contenu (trois cartes), vide, erreur, hors ligne, photo a
// ajouter (prerequis), question « Quels jours et a quelle heure ? », demande
// envoyee. 390, 1280 et 1440 de large, clair et sombre, francais et arabe.
// Donnees de test seulement. Sans CAPTURE_DIR ces tests sont sautes
// (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/VT-F \
//     flutter test test/capture/vt_f_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';

import 'outil_capture.dart';

/// La demonstration, avec un prerequis, un voeu inconnu ou une panne.
class _PortCapture extends VitrineDemo {
  _PortCapture({
    this.prerequis = const <PrerequisVitrine>[],
    this.mode,
    this.panne = false,
  });

  final List<PrerequisVitrine> prerequis;
  final ModeVoeuVitrine? mode;
  final bool panne;

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    if (panne) throw StateError('serveur');
    final PageVitrine p = await super.lire(
      eleveId: eleveId,
      fuseau: fuseau,
      voeu: voeu,
      curseur: curseur,
    );
    return PageVitrine(
      sujet: SujetVitrine(
        prenom: p.sujet.prenom,
        typePublic: p.sujet.typePublic,
        fuseau: p.sujet.fuseau,
        modeVoeu: mode ?? p.sujet.modeVoeu,
        voeu: mode == ModeVoeuVitrine.inconnu
            ? const <CreneauVoeu>[]
            : p.sujet.voeu,
        prerequis: prerequis,
      ),
      cartes: p.cartes,
      suite: p.suite,
    );
  }
}

const List<(String, double, double, bool, bool)> _variantes =
    <(String, double, double, bool, bool)>[
      // (nom, largeur, hauteur, clair, arabe)
      ('390_fr_clair', 390, 1500, true, false),
      ('390_fr_sombre', 390, 1500, false, false),
      ('390_ar_clair', 390, 1500, true, true),
      ('1280_fr_clair', 1280, 900, true, false),
      ('1440_fr_clair', 1440, 900, true, false),
      ('1440_fr_sombre', 1440, 900, false, false),
      ('1440_ar_clair', 1440, 900, true, true),
    ];

void main() {
  group('Capture : VT-F, Choisir la classe', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.en);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (String, double, double, bool, bool) v in _variantes) {
      for (final (String, PortVitrine, bool) etat
          in <(String, PortVitrine, bool)>[
            ('contenu', VitrineDemo(), false),
            ('vide', VitrineDemo(sansCarte: true), false),
            ('erreur', _PortCapture(panne: true), false),
            ('hors_ligne', _PortCapture(panne: true), true),
            (
              'photo',
              _PortCapture(
                prerequis: const <PrerequisVitrine>[
                  PrerequisVitrine.photoManquante,
                ],
              ),
              false,
            ),
            (
              'question',
              _PortCapture(mode: ModeVoeuVitrine.inconnu),
              false,
            ),
          ]) {
        final String nom = 'vt_f_${etat.$1}_${v.$1}';
        testWidgets(nom, (WidgetTester tester) async {
          if (v.$5) LocaleSettings.setLocaleSync(AppLocale.ar);
          fixerVueCapture(tester, Size(v.$2, v.$3), 1);
          await tester.pumpWidget(
            hoteCapture(
              ChoisirClassePage(
                eleveId: 'e1',
                fuseau: 'Europe/Paris',
                prenom: 'Amina',
                onRetour: () {},
              ),
              surcharges: <Override>[
                portVitrineProvider.overrideWithValue(etat.$2),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(etat.$3),
                ),
              ],
              themeMode: v.$4 ? ThemeMode.light : ThemeMode.dark,
            ),
          );
          await stabiliser(tester);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
