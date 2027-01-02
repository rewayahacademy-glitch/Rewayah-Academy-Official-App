// Changer un eleve de classe, au meme horaire ou a un autre (lot
// CHANGER-DE-CLASSE, 02/01/2027). Personnes inventees. Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_fusion_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_fusion/feuilles_fusion.dart';

import '../support/banc_absences_eleve.dart';
import '../support/faux_absences_eleve.dart';
import '../support/gestion_eleves/faux_conseils.dart';
import 'outil_capture.dart';

Conseil _c(
  String id,
  String nom,
  int jour,
  int heure, {
  String? bloque,
  String? prof,
}) => Conseil.depuisJson(<String, Object?>{
  'classe_id': id,
  'libelle': nom,
  'bande': bloque == null ? 'possible' : 'ne_convient_pas',
  'blocages': <Object?>[
    if (bloque != null) <String, Object?>{'code': bloque},
  ],
  'classe': <String, Object?>{
    'places': 2,
    if (prof != null) 'enseignant': <String, Object?>{'id': 'p', 'nom': prof},
    'creneaux': <Object?>[
      <String, Object?>{
        'jour': jour,
        'heure': heure,
        'minute': 30,
        'fuseau': 'Europe/Paris',
      },
    ],
  },
});

void main() {
  group('Capture : changer de classe', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (AppLocale langue, ThemeMode theme, double largeur)
        in const <(AppLocale, ThemeMode, double)>[
          (AppLocale.fr, ThemeMode.light, 390),
          (AppLocale.fr, ThemeMode.dark, 390),
          (AppLocale.ar, ThemeMode.light, 390),
          (AppLocale.fr, ThemeMode.light, 1280),
        ]) {
      final String suite =
          '${largeur.toInt()}-${langue.languageCode}-${theme.name}';
      testWidgets(suite, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await monterAbsences(
          tester,
          Builder(
            builder: (BuildContext context) => Scaffold(
              body: TextButton(
                key: const ValueKey<String>('ouvrir'),
                onPressed: () => ouvrirTransfertEleve(
                  context,
                  eleve: const MembreTransferable(
                    eleveId: 'e1',
                    prenom: 'Amina',
                  ),
                  sourceId: 's1',
                  surFait: () {},
                ),
                child: const SizedBox(width: 80, height: 48),
              ),
            ),
          ),
          port: FauxAbsencesEleve(
            const AbsencesLues(eleves: <EleveEtAbsences>[]),
          ),
          theme: theme,
          taille: Size(largeur, 900),
          plus: <Override>[
            portConseilsProvider.overrideWithValue(
              FauxConseils(<Conseil>[
                _c('a', 'Classe du jasmin', 2, 18, prof: 'Salma I.'),
                _c('b', 'Classe des palmiers', 4, 19),
                _c(
                  'c',
                  'Classe de la lune',
                  6,
                  15,
                  bloque: 'fratrie_meme_classe',
                ),
              ]),
            ),
          ],
        );
        await tester.tap(find.byKey(const ValueKey<String>('ouvrir')));
        await laisserAbsences(tester);
        await tester.tap(
          find.byKey(const ValueKey<String>('transfert-cible-b')),
        );
        await laisserAbsences(tester);
        final Finder autres = find.byKey(
          const ValueKey<String>('transfert-autres-classes'),
        );
        await tester.ensureVisible(autres);
        await tester.tap(autres);
        await laisserAbsences(tester);
        await capturerVue(tester, 'feuille-$suite');
      });
    }
  });
}
