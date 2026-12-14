// LOT 7, verificateur du 14/12 : la feuille A4 n'est jamais reduite dans son
// ensemble ; aucun texte sous 9 points sur papier, quel que soit le cas (pire
// cas : suspendu, noms de 60 signes, cinq horaires, six seances, mot long ;
// en francais, en anglais et en arabe). Mesure avec les vraies polices du
// depot : la taille rendue de chaque texte dessine, echelle comprise.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fiche_partage/fiche_partage.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/fiche_partage/feuille_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/textes_fiche.dart'
    show resumePresence;

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import 'fiche_partage_test.dart'
    show
        classe60,
        fichePour,
        lien,
        monterImage,
        classeLongue,
        motLong,
        niveauLong,
        pireCas,
        prenom60,
        prenom60Arabe,
        prenomLong,
        prenomLongArabe;

/// Une image PNG de 1 x 1 point, transparente : la photo d'un test de mise
/// en page (le portrait a la meme hauteur, photo ou initiales).
final Uint8List _png1x1 = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

/// Le nombre de seances listees sur la feuille montee (0 sans tableau).
int _seancesListees(WidgetTester tester) {
  final Finder table = find.descendant(
    of: find.byKey(FeuilleFiche.clePresence),
    matching: find.byType(Table),
  );
  if (table.evaluate().isEmpty) return 0;
  return tester.widget<Table>(table).children.length - 1;
}

/// La plus petite taille de texte rendue sous [racine] (echelle comprise).
double _plusPetiteTaille(WidgetTester tester, Finder racine) {
  final RenderBox feuille = tester.renderObject<RenderBox>(
    find.byType(FeuilleFiche),
  );
  double plusPetit = double.infinity;
  for (final Element el
      in find
          .descendant(of: racine, matching: find.byType(RichText))
          .evaluate()) {
    final RenderParagraph rp = el.renderObject! as RenderParagraph;
    final double echelle = rp.getTransformTo(feuille).getMaxScaleOnAxis();
    void visite(InlineSpan span, double? taille) {
      final double? propre = span.style?.fontSize ?? taille;
      if (span is TextSpan) {
        if ((span.text ?? '').trim().isNotEmpty && propre != null) {
          final double rendu = rp.textScaler.scale(propre) * echelle;
          if (rendu < plusPetit) plusPetit = rendu;
        }
        for (final InlineSpan enfant in span.children ?? const <InlineSpan>[]) {
          visite(enfant, propre);
        }
      }
    }

    visite(rp.text, null);
  }
  return plusPetit;
}

void main() {
  // Verificateur du 14/12 : aucune reduction d'ensemble ; aucun texte de
  // l'A4 sous 9 points sur papier, quel que soit le cas (1 point logique de
  // la feuille = 1 point imprime). La page replie son contenu (moins de
  // seances), jamais sa taille.
  group('A4 : aucun texte sous 9 points (verificateur, 14/12)', () {
    setUpAll(chargerPolicesDuDepot);

    final Map<String, FichePartage Function(bool arabe)> cas =
        <String, FichePartage Function(bool arabe)>{
          'ordinaire, 6 seances, sans mot': (_) =>
              fichePour(PhaseEleve.enClasse, seances: 6),
          'suspendu, noms longs, 6 seances, mot court': (bool arabe) =>
              fichePour(
                PhaseEleve.suspendu,
                etatPaiement: 'en_retard',
                prenom: arabe ? prenom60Arabe : prenom60,
                libelleClasse: classe60,
                niveau: niveauLong,
                genre: 'male',
                seances: 6,
                mot: 'Belle lecture.',
              ),
          '5 horaires et mot long': (_) => fichePour(
            PhaseEleve.enClasse,
            creneaux: 5,
            seances: 6,
            mot: motLong,
          ),
          'pire cas': (bool arabe) => pireCas(arabe: arabe),
        };
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      for (final MapEntry<String, FichePartage Function(bool arabe)> e
          in cas.entries) {
        testWidgets('${langue.languageCode} : ${e.key}', (
          WidgetTester tester,
        ) async {
          final bool arabe = langue == AppLocale.ar;
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await monterImage(
            tester,
            FeuilleFiche(fiche: e.value(arabe), lien: lien),
            const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
            sens: arabe ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), isNull);
          // La mise en page choisie tient : rien n'est coupe au bord.
          final RenderPremierQuiTient milieu = tester
              .renderObject<RenderPremierQuiTient>(
                find.byKey(FeuilleFiche.cleMilieu),
              );
          expect(milieu.tient, isTrue);
          final RenderBox feuille = tester.renderObject<RenderBox>(
            find.byType(FeuilleFiche),
          );
          double plusPetit = double.infinity;
          String lequel = '';
          for (final Element el
              in find
                  .descendant(
                    of: find.byType(FeuilleFiche),
                    matching: find.byType(RichText),
                  )
                  .evaluate()) {
            final RenderParagraph rp = el.renderObject! as RenderParagraph;
            final double echelle = rp
                .getTransformTo(feuille)
                .getMaxScaleOnAxis();
            void visite(InlineSpan span, double? taille) {
              final double? propre = span.style?.fontSize ?? taille;
              if (span is TextSpan) {
                if ((span.text ?? '').trim().isNotEmpty && propre != null) {
                  final double rendu = rp.textScaler.scale(propre) * echelle;
                  if (rendu < plusPetit) {
                    plusPetit = rendu;
                    lequel = span.text!;
                  }
                }
                for (final InlineSpan enfant
                    in span.children ?? const <InlineSpan>[]) {
                  visite(enfant, propre);
                }
              }
            }

            visite(rp.text, null);
          }
          expect(
            plusPetit,
            greaterThanOrEqualTo(9),
            reason: '« $lequel » a ${plusPetit.toStringAsFixed(1)} points',
          );
        });
      }
    }

    testWidgets('quatre seances au plus, et toutes quand elles tiennent', (
      WidgetTester tester,
    ) async {
      await monterImage(
        tester,
        FeuilleFiche(
          fiche: fichePour(PhaseEleve.enClasse, seances: 6),
          lien: lien,
        ),
        const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
      );
      final Table table = tester.widget<Table>(
        find.descendant(
          of: find.byKey(FeuilleFiche.clePresence),
          matching: find.byType(Table),
        ),
      );
      // L'en-tete et quatre seances.
      expect(table.children, hasLength(1 + FeuilleFiche.seancesSurFeuille));
    });
  });

  // Coordinateur, 14/12 : la page liste autant de seances (quatre au plus)
  // que la place reelle le permet, et ne replie que si cela deborde
  // vraiment. Dans les cas ordinaires, au moins deux seances.
  group('A4 : les seances listees dans les cas ordinaires (14/12)', () {
    setUpAll(chargerPolicesDuDepot);

    final Map<String, FichePartage Function(bool arabe)> cas =
        <String, FichePartage Function(bool arabe)>{
          'sans photo': (_) => fichePour(PhaseEleve.enClasse),
          'photo, mot court': (_) =>
              fichePour(PhaseEleve.enClasse, mot: 'Belle lecture.'),
          'noms longs, mot': (bool arabe) => fichePour(
            PhaseEleve.enClasse,
            prenom: arabe ? prenomLongArabe : prenomLong,
            libelleClasse: classeLongue,
            niveau: niveauLong,
            genre: 'male',
            mot: 'Très bonne semaine, la récitation est régulière et sûre.',
          ),
        };
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      for (final MapEntry<String, FichePartage Function(bool arabe)> e
          in cas.entries) {
        testWidgets('${langue.languageCode} : ${e.key}', (
          WidgetTester tester,
        ) async {
          final bool arabe = langue == AppLocale.ar;
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          final FichePartage fiche = e.value(arabe);
          await monterImage(
            tester,
            FeuilleFiche(
              fiche: fiche,
              lien: lien,
              photo: e.key.startsWith('photo') ? MemoryImage(_png1x1) : null,
            ),
            const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
            sens: arabe ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), isNull);
          expect(fiche.dernieresSeances.length, greaterThanOrEqualTo(2));
          final RenderPremierQuiTient milieu = tester
              .renderObject<RenderPremierQuiTient>(
                find.byKey(FeuilleFiche.cleMilieu),
              );
          expect(milieu.tient, isTrue);
          expect(_seancesListees(tester), greaterThanOrEqualTo(2));
        });
      }
    }
  });

  // Coordinateur, 14/12 : en arabe, les heures, les en-tetes des tableaux et
  // le resume de la presence sont au moins de la taille du francais, et
  // jamais sous 12 points.
  group('A4 arabe : tableaux et resume a la taille du francais (14/12)', () {
    setUpAll(chargerPolicesDuDepot);

    testWidgets('heures, en-tetes et resume', (WidgetTester tester) async {
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      final FichePartage fiche = fichePour(PhaseEleve.enClasse);
      final Map<AppLocale, List<double>> tailles = <AppLocale, List<double>>{};
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await monterImage(
          tester,
          FeuilleFiche(fiche: fiche, lien: lien),
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
          sens: langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
        );
        tailles[langue] = <double>[
          _plusPetiteTaille(tester, find.byKey(FeuilleFiche.cleHoraire)),
          _plusPetiteTaille(tester, find.byKey(FeuilleFiche.clePresence)),
          _plusPetiteTaille(tester, find.text(resumePresence(fiche))),
        ];
      }
      for (int i = 0; i < 3; i++) {
        final double ar = tailles[AppLocale.ar]![i];
        expect(ar, greaterThanOrEqualTo(12), reason: 'element $i');
        expect(
          ar,
          greaterThanOrEqualTo(tailles[AppLocale.fr]![i]),
          reason:
              'element $i : arabe $ar, francais ${tailles[AppLocale.fr]![i]}',
        );
      }
    });
  });
}
