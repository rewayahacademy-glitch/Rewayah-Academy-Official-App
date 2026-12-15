// LOT 7 : captures des fiches avec les vraies polices (donnees fictives) : la
// feuille A4 et la story des quatre scenarios, la feuille en arabe et en
// anglais, et la page a 1440 et 390. Sautees sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md) ; sortie versionnee :
// docs/current/captures/E2E/LOT7-FICHES/.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/fiche_partage/fiche_partage.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/feuille_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/fiche_partage_page.dart';
import 'package:rewayah_academy/features/fiche_partage/story_fiche.dart';

import '../../capture/outil_capture.dart';
import 'fiche_partage_test.dart'
    show
        classeLongue,
        fichePour,
        lien,
        niveauLong,
        pireCas,
        prenomLong,
        prenomLongArabe,
        surchargesPageFiche,
        surchargesWhatsappFiche;

/// Une photo fictive (aucune personne reelle : des aplats et deux formes),
/// pour voir la photo decoupee dans l'arc du logo.
Future<ImageProvider> _photoFictive(WidgetTester tester) async {
  final Uint8List? octets = await tester.runAsync(() async {
    final ui.PictureRecorder enregistreur = ui.PictureRecorder();
    Canvas(enregistreur)
      ..drawRect(
        const Rect.fromLTWH(0, 0, 300, 400),
        Paint()..color = const Color(0xFFB9C7D6),
      )
      ..drawCircle(
        const Offset(150, 170),
        72,
        Paint()..color = const Color(0xFF7A6152),
      )
      ..drawOval(
        const Rect.fromLTWH(30, 262, 240, 260),
        Paint()..color = const Color(0xFF34506B),
      );
    final ui.Image image = await enregistreur.endRecording().toImage(300, 400);
    final ByteData? donnees = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    return donnees!.buffer.asUint8List();
  });
  return MemoryImage(octets!);
}

/// Monte [fiche] avec la photo fictive, chargee avant la capture.
Future<void> _monterAvecPhoto(
  WidgetTester tester,
  Widget Function(ImageProvider photo) fiche,
) async {
  final ImageProvider photo = await _photoFictive(tester);
  await tester.pumpWidget(hoteCapture(fiche(photo)));
  final Element el = tester.element(find.byType(AvatarArc));
  await tester.runAsync(() => precacheImage(photo, el));
  await stabiliser(tester);
}

const Map<PhaseEleve, String> _noms = <PhaseEleve, String>{
  PhaseEleve.enClasse: '1-en-classe',
  PhaseEleve.accepteSansClasse: '2-sans-classe',
  PhaseEleve.enPause: '3-en-pause',
  PhaseEleve.suspendu: '4-suspendu',
};

void main() {
  group('Captures LOT7-FICHES', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final MapEntry<PhaseEleve, String> e in _noms.entries) {
      final FichePartage f = fichePour(
        e.key,
        etatPaiement: e.key == PhaseEleve.suspendu ? 'en_retard' : 'paye',
      );
      testWidgets('a4_${e.value}', (WidgetTester tester) async {
        fixerVueCapture(
          tester,
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
          2,
        );
        await tester.pumpWidget(
          hoteCapture(FeuilleFiche(fiche: f, lien: lien)),
        );
        await stabiliser(tester);
        await capturer(tester, 'a4-${e.value}');
      });
      testWidgets('story_${e.value}', (WidgetTester tester) async {
        fixerVueCapture(
          tester,
          const Size(StoryFiche.largeur, StoryFiche.hauteur),
          StoryFiche.echelleExport,
        );
        await tester.pumpWidget(hoteCapture(StoryFiche(fiche: f, lien: lien)));
        await stabiliser(tester);
        await capturer(tester, 'story-${e.value}');
      });
    }

    for (final (String nom, Size taille) in <(String, Size)>[
      ('page-1440', const Size(1440, 1100)),
      ('page-390', const Size(390, 1500)),
    ]) {
      testWidgets(nom, (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            const FichePartagePage(eleveId: 'e1'),
            surcharges: surchargesPageFiche(),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, nom);
      });
    }

    // Textes tres longs (directeur, 13/12) : prenom, classe et niveau, dans
    // les trois langues, sur la feuille et la story.
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      final FichePartage longue = fichePour(
        PhaseEleve.enClasse,
        prenom: langue == AppLocale.ar ? prenomLongArabe : prenomLong,
        libelleClasse: classeLongue,
        niveau: niveauLong,
        genre: 'male',
        mot: 'Très bonne semaine, la récitation est régulière et sûre.',
      );
      final Uri lienLangue = Uri.parse(
        'https://rewayahacademy.com/${langue.languageCode}/',
      );
      testWidgets('a4_long_${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
          2,
        );
        await tester.pumpWidget(
          hoteCapture(FeuilleFiche(fiche: longue, lien: lienLangue)),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        await capturer(tester, 'a4-5-noms-longs-${langue.languageCode}');
      });
      testWidgets('story_long_${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(StoryFiche.largeur, StoryFiche.hauteur),
          StoryFiche.echelleExport,
        );
        await tester.pumpWidget(
          hoteCapture(StoryFiche(fiche: longue, lien: lienLangue)),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        await capturer(tester, 'story-5-noms-longs-${langue.languageCode}');
      });
    }

    // Le pire cas (verificateur, 14/12) : suspendu, noms de 60 signes, cinq
    // horaires, six seances, mot long ; aucun texte de l'A4 sous 9 points.
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      final Uri lienLangue = Uri.parse(
        'https://rewayahacademy.com/${langue.languageCode}/',
      );
      testWidgets('a4_pire_${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
          2,
        );
        await tester.pumpWidget(
          hoteCapture(
            FeuilleFiche(
              fiche: pireCas(arabe: langue == AppLocale.ar),
              lien: lienLangue,
            ),
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        await capturer(tester, 'a4-6-pire-cas-${langue.languageCode}');
      });
      testWidgets('story_pire_${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(StoryFiche.largeur, StoryFiche.hauteur),
          StoryFiche.echelleExport,
        );
        await tester.pumpWidget(
          hoteCapture(
            StoryFiche(
              fiche: pireCas(arabe: langue == AppLocale.ar),
              lien: lienLangue,
            ),
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        await capturer(tester, 'story-6-pire-cas-${langue.languageCode}');
      });
    }

    // Le portrait dans l'arc du logo, avec une photo (fictive), dans les trois
    // langues ; les autres captures montrent l'eleve sans photo (initiales).
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      final Uri lienLangue = Uri.parse(
        'https://rewayahacademy.com/${langue.languageCode}/',
      );
      final FichePartage f = fichePour(
        PhaseEleve.enClasse,
        mot: 'Belle lecture.',
      );
      testWidgets('a4_photo_${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
          2,
        );
        await _monterAvecPhoto(
          tester,
          (ImageProvider photo) =>
              FeuilleFiche(fiche: f, lien: lienLangue, photo: photo),
        );
        expect(tester.takeException(), isNull);
        await capturer(tester, 'a4-7-photo-${langue.languageCode}');
      });
      testWidgets('story_photo_${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(StoryFiche.largeur, StoryFiche.hauteur),
          StoryFiche.echelleExport,
        );
        await _monterAvecPhoto(
          tester,
          (ImageProvider photo) =>
              StoryFiche(fiche: f, lien: lienLangue, photo: photo),
        );
        expect(tester.takeException(), isNull);
        await capturer(tester, 'story-7-photo-${langue.languageCode}');
      });
    }

    for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.en]) {
      testWidgets('a4_${langue.languageCode}', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
          2,
        );
        await tester.pumpWidget(
          hoteCapture(
            FeuilleFiche(
              fiche: fichePour(PhaseEleve.enClasse),
              lien: Uri.parse(
                'https://rewayahacademy.com/${langue.languageCode}/',
              ),
            ),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'a4-1-en-classe-${langue.languageCode}');
      });
      testWidgets('story_${langue.languageCode}', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          const Size(StoryFiche.largeur, StoryFiche.hauteur),
          StoryFiche.echelleExport,
        );
        await tester.pumpWidget(
          hoteCapture(
            StoryFiche(
              fiche: fichePour(PhaseEleve.enClasse),
              lien: Uri.parse(
                'https://rewayahacademy.com/${langue.languageCode}/',
              ),
            ),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'story-1-en-classe-${langue.languageCode}');
      });
    }
  });

  // WHATSAPP-FICHE (plan WHATSAPP-LIENS §6.3) : le bouton « Envoyer par
  // WhatsApp » apres les gestes de la feuille A4, a 1440 (ordinateur) et 390
  // (telephone : partage de l'image et texte seul), en francais et en arabe.
  // Sortie versionnee : docs/current/captures/E2E/WHATSAPP-FICHE/.
  group('Captures WHATSAPP-FICHE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (String nom, Size taille, SystemeAppareil systeme)
          in <(String, Size, SystemeAppareil)>[
            ('whatsapp-1440', const Size(1440, 1100), SystemeAppareil.autre),
            ('whatsapp-390', const Size(390, 1600), SystemeAppareil.android),
          ]) {
        testWidgets('${nom}_${langue.languageCode}', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const FichePartagePage(eleveId: 'e1'),
              surcharges: <Override>[
                ...surchargesPageFiche(),
                ...surchargesWhatsappFiche(systeme),
              ],
            ),
          );
          await stabiliser(tester);
          expect(find.byKey(ClesFichePartage.whatsapp), findsOneWidget);
          expect(tester.takeException(), isNull);
          await capturer(tester, '$nom-${langue.languageCode}');
        });
      }
    }
  });
}
