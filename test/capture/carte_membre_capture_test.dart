// Captures de la carte de membre : recto, verso, feuille a decouper et images a
// partager, telles que l'application les exporte (memes octets), puis l'ecran
// « Ma carte ». Noms d'exemple, portrait dessine. Sautees sans CAPTURE_DIR.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
// `Override` n'est pas exporte par l'entree principale de Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/format_page.dart';
import 'package:rewayah_academy/core/documents/rendu_hors_ecran.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/carte_membre/carte_membre_page.dart';
import 'package:rewayah_academy/features/carte_membre/dessin_carte.dart';
import 'package:rewayah_academy/features/carte_membre/feuille_carte.dart';
import 'package:rewayah_academy/features/carte_membre/image_partage_carte.dart';

import '../support/carte_membre.dart';
import 'outil_capture.dart';

/// Les mots de chaque langue, charges avant les rendus.
final Map<LangueCarte, Traductions> _mots = <LangueCarte, Traductions>{};

Future<void> chargerMots() async {
  _mots[LangueCarte.fr] = await AppLocale.fr.build();
  _mots[LangueCarte.en] = await AppLocale.en.build();
  _mots[LangueCarte.ar] = await AppLocale.ar.build();
}

Traductions textesDe(LangueCarte l) => _mots[l]!;

Future<void> exporter(
  WidgetTester tester,
  String nom,
  Widget page,
  FormatPage format, {
  double ppp = 400,
}) async {
  await tester.runAsync(() async {
    final PagePeinte p = await peindrePageHorsEcran(
      page,
      taille: format.taille,
      echelle: format.echellePour(ppp),
      sens: TextDirection.ltr,
    );
    final Uint8List png = await p.enPng();
    p.fermer();
    final File f = File('${Platform.environment['CAPTURE_DIR']}/$nom.png');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(png);
  });
}

void main() {
  group('Capture : carte de membre', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      declarerPolicesCoranPretes();
      await chargerMots();
    });

    testWidgets('recto et verso', (WidgetTester tester) async {
      final ui.Image photo = (await tester.runAsync(portraitDessine))!;
      final List<(String, FaitsCarte, bool)> cas = <(String, FaitsCarte, bool)>[
        ('eleve-fr-sans-photo', faitsExemple(mineur: true), false),
        (
          'eleve-ar-photo',
          faitsExemple(langue: LangueCarte.ar, feminin: true),
          true,
        ),
        (
          'enseignant-fr-photo',
          faitsExemple(
            espace: EspaceCarte.enseignant,
            prenom: 'Idris',
            nom: 'Modèle',
          ),
          true,
        ),
        (
          'enseignant-ar-nom-arabe',
          faitsExemple(
            espace: EspaceCarte.enseignant,
            langue: LangueCarte.ar,
            prenom: 'إدريس',
            nom: 'النموذجي',
          ),
          false,
        ),
        (
          'tuteur-fr',
          faitsExemple(
            espace: EspaceCarte.tuteur,
            feminin: true,
            prenom: 'Khadidja',
            nom: 'Exemple-Modèle',
          ),
          true,
        ),
        (
          'equipe-en',
          faitsExemple(
            espace: EspaceCarte.equipe,
            fonction: FonctionCarte.comptable,
            langue: LangueCarte.en,
            prenom: 'Yahya',
          ),
          false,
        ),
        (
          'direction-fr',
          faitsExemple(espace: EspaceCarte.direction, prenom: 'Salman'),
          false,
        ),
        (
          'direction-ar',
          faitsExemple(
            espace: EspaceCarte.direction,
            langue: LangueCarte.ar,
            prenom: 'Salman',
          ),
          true,
        ),
        (
          'nom-long-fr',
          faitsExemple(
            prenom: 'Mohammed El-Moustapha Abdourahmane',
            nom: 'Benabdelkader-Exemple Aït-Modèle',
          ),
          true,
        ),
        (
          'nom-long-ar',
          faitsExemple(
            langue: LangueCarte.ar,
            prenom: 'محمد المصطفى عبد الرحمن',
            nom: 'بن عبد القادر النموذجي الأنصاري',
          ),
          true,
        ),
      ];
      for (final (String nom, FaitsCarte f, bool avec) in cas) {
        final Traductions t = textesDe(f.langue);
        await exporter(
          tester,
          'recto-$nom',
          RectoCarte(faits: f, textes: t, photo: avec ? photo : null),
          FormatPage.carte,
        );
        await exporter(
          tester,
          'verso-$nom',
          VersoCarte(faits: f, textes: t),
          FormatPage.carte,
        );
      }
      photo.dispose();
    });

    testWidgets('feuille a decouper', (WidgetTester tester) async {
      final ui.Image photo = (await tester.runAsync(portraitDessine))!;
      for (final (String nom, FaitsCarte f, bool avec)
          in <(String, FaitsCarte, bool)>[
            ('fr', faitsExemple(mineur: true), false),
            ('ar', faitsExemple(langue: LangueCarte.ar), true),
            (
              'equipe-en',
              faitsExemple(espace: EspaceCarte.equipe, langue: LangueCarte.en),
              true,
            ),
          ]) {
        await exporter(
          tester,
          'feuille-a4-$nom',
          FeuilleCarte(
            faits: f,
            textes: textesDe(f.langue),
            photo: avec ? photo : null,
          ),
          FormatPage.a4,
          ppp: 127,
        );
      }
      photo.dispose();
    });

    testWidgets('images a partager', (WidgetTester tester) async {
      final ui.Image photo = (await tester.runAsync(portraitDessine))!;
      for (final (String nom, FaitsCarte f) in <(String, FaitsCarte)>[
        ('enfant-fr', faitsExemple(mineur: true)),
        (
          'enfant-ar',
          faitsExemple(mineur: true, feminin: true, langue: LangueCarte.ar),
        ),
        (
          'enseignant-fr',
          faitsExemple(
            espace: EspaceCarte.enseignant,
            prenom: 'Idris',
            nom: 'Modèle',
          ),
        ),
        (
          'tuteur-ar',
          faitsExemple(
            espace: EspaceCarte.tuteur,
            langue: LangueCarte.ar,
            feminin: true,
            prenom: 'خديجة',
            nom: 'النموذجي',
          ),
        ),
        (
          'nom-long-fr',
          faitsExemple(
            espace: EspaceCarte.direction,
            prenom: 'Mohammed El-Moustapha Abdourahmane',
            nom: 'Benabdelkader-Exemple Aït-Modèle',
          ),
        ),
      ]) {
        for (final FormeImageCarte forme in FormeImageCarte.values) {
          await tester.runAsync(() async {
            final PagePeinte p = await peindrePageHorsEcran(
              ImagePartageCarte(
                faits: f,
                textes: textesDe(f.langue),
                forme: forme,
                photo: photo,
              ),
              taille: forme.taille,
              echelle: 1,
              sens: TextDirection.ltr,
            );
            final Uint8List png = await p.enPng();
            p.fermer();
            await File(
              '${Platform.environment['CAPTURE_DIR']}/partage-${forme.name}-$nom.png',
            ).writeAsBytes(png);
          });
        }
      }
      photo.dispose();
    });

    // La page, telle que chacun l'ouvre : la hauteur de la vue tient toute la
    // page, pour la voir d'un coup.
    for (final (String nom, DossierCartes dossier, AppLocale langue, bool moi)
        in <(String, DossierCartes, AppLocale, bool)>[
          ('creee-fr', dossierExemple(creee: true), AppLocale.fr, true),
          (
            'creee-ar',
            dossierExemple(creee: true, langue: LangueCarte.ar),
            AppLocale.ar,
            true,
          ),
          ('a-creer-fr', dossierExemple(), AppLocale.fr, true),
          (
            'a-creer-tuteur-ar',
            dossierExemple(
              espaces: <EspaceCarte>[EspaceCarte.tuteur, EspaceCarte.eleve],
              aUnePhoto: false,
            ),
            AppLocale.ar,
            true,
          ),
          (
            'enfant-par-son-tuteur-fr',
            dossierExemple(droit: DroitCarte.tuteur, creee: true, mineur: true),
            AppLocale.fr,
            false,
          ),
          (
            'enfant-lui-meme-fr',
            dossierExemple(
              droit: DroitCarte.lecture,
              creee: true,
              mineur: true,
            ),
            AppLocale.fr,
            true,
          ),
          (
            'direction-fr',
            dossierExemple(
              droit: DroitCarte.direction,
              espaces: <EspaceCarte>[EspaceCarte.enseignant],
              creee: true,
              aRefaire: true,
            ),
            AppLocale.fr,
            false,
          ),
        ]) {
      for (final (Size vue, double densite) in <(Size, double)>[
        (Size(390, moi ? 1560 : 1640), 2),
        (const Size(1440, 1120), 1),
      ]) {
        final String n = 'page-$nom-${vue.width.round()}';
        testWidgets(n, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, vue, densite);
          final ui.Image photo = (await tester.runAsync(portraitDessine))!;
          await tester.pumpWidget(
            hoteCapture(
              CarteMembrePage(
                onRetour: () {},
                personneId: moi ? null : 'personne-exemple',
              ),
              surcharges: <Override>[
                ...surchargesCarteMembre(
                  FauxPortCarteMembre(dossier),
                  photo: photo,
                ),
              ],
            ),
          );
          // La peinture de l'image a partager est un vrai travail du moteur.
          for (int i = 0; i < 6; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 60)),
            );
            await stabiliser(tester);
          }
          await capturer(tester, n);
        });
      }
    }
  });
}
