// LOT 7, verificateur du 14/12 : la feuille A4 n'est jamais reduite dans son
// ensemble ; aucun texte sous 9 points sur papier, quel que soit le cas (pire
// cas : suspendu, noms de 60 signes, cinq horaires, six seances, mot long ;
// en francais, en anglais et en arabe). Mesure avec les vraies polices du
// depot : la taille rendue de chaque texte dessine, echelle comprise.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fiche_partage/fiche_partage.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/fiche_partage/feuille_fiche.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import 'fiche_partage_test.dart'
    show
        classe60,
        fichePour,
        lien,
        monterImage,
        motLong,
        niveauLong,
        pireCas,
        prenom60,
        prenom60Arabe;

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
}
