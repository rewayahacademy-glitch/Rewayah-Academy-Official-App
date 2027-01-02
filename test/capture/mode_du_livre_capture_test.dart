// Pour qui un livre est montre : le petit signe de l'age, toujours visible en
// haut, et le choix ouvert dessous, sans voile (directeur, 24/12/2026 : « il
// faut juste afficher un petit icône en haut qui désigne l'enfant ou l'adulte »
// et « quand tu cliques entre les différents types d'affichage, rien ne change
// sur l'écran »).
//
// Le vrai lecteur, les vraies pages, les vraies polices, des telephones
// (360 x 640 et 390 x 844) a l'ordinateur (1440 x 900). Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/mode_du_livre_capture_test.dart

import 'dart:async' show unawaited;
import 'dart:convert' show jsonDecode, utf8;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';

import '../support/captures_livres.dart';
import '../support/faux_ma_lecture.dart';
import '../support/livres_du_site.dart';
import 'outil_capture.dart';

const Map<int, Size> _ecrans = <int, Size>{
  360: Size(360, 640),
  390: Size(390, 844),
  768: Size(768, 1024),
  1024: Size(1024, 768),
  1280: Size(1280, 800),
  1440: Size(1440, 900),
};

Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre,
  Size ecran, {
  ReglageLivre? reglage = const ReglageLivre(),
  int page = 1,
  ThemeMode theme = ThemeMode.light,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
  if (reglage != null) {
    final VoletLivre volet = reglage.plan(livre).voletDe(page);
    await carnetSurAppareil(
      appareil,
      LectureDe(
        mode: reglage.garde,
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: livre.ressourceId,
            le: DateTime.now().toUtc(),
            endroit: PlaceLivre(
              partie: volet.partie,
              pages: PlaceLivre.pagesDe(livre, volet),
              page: page,
              lieu: const LieuLivre(1),
            ).garde,
          ),
        ]),
      ),
    );
  }
  fixerVueCapture(tester, ecran, 1);
  await tester.pumpWidget(
    hoteCapture(
      LecteurLivrePage(livre: livre, onRetour: () {}),
      surcharges: <Override>[
        feuilleEnseignantPermiseProvider.overrideWithValue(true),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        ...lecteurConnecte(appareil: appareil),
      ],
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _mode(WidgetTester tester) async {
  await tester.tap(find.byKey(LecteurLivrePage.reglagesKey));
  await tester.pumpAndSettle();
}

void main() {
  servirLeTexteDuCoran();

  group('Capture du mode d un livre', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    _ecrans.forEach((int l, Size ecran) {
      testWidgets('un livre dessine $l', (WidgetTester tester) async {
        await _ouvrir(tester, LivreClasse.priere, ecran, page: 9);
        await capturerLivre(tester, 'priere-$l-ferme');
        await _mode(tester);
        await capturerLivre(tester, 'priere-$l-enfants');
        await tester.tap(find.text(t.livresClasse.tailles.adultes).last);
        await tester.pumpAndSettle();
        await capturerLivre(tester, 'priere-$l-adultes');
      });

      testWidgets('un livre que l on lit $l', (WidgetTester tester) async {
        await _ouvrir(tester, LivreClasse.coran, ecran, page: 9);
        await _mode(tester);
        await capturerLivre(tester, 'coran-$l-enfants');
        await tester.tap(find.text(t.livresClasse.tailles.adultes).last);
        await tester.pumpAndSettle();
        await capturerLivre(tester, 'coran-$l-adultes');
      });
    });

    testWidgets('la premiere fois', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        LivreClasse.ablutions,
        _ecrans[390]!,
        reglage: null,
      );
      await capturerLivre(tester, 'premiere-fois-390');
      await _ouvrir(
        tester,
        LivreClasse.ablutions,
        _ecrans[1280]!,
        reglage: null,
      );
      await capturerLivre(tester, 'premiere-fois-1280');
    });

    testWidgets('« A dire » : le signe de l allongement, sur une lettre', (
      WidgetTester tester,
    ) async {
      const ReglageLivre reglage = ReglageLivre();
      final VoletLivre volet = reglage
          .plan(LivreClasse.apprendre)
          .volets
          .firstWhere((VoletLivre v) => v.partie == PartieLivre.lecture);
      final LivreLu lu = LivreLu.depuisJson(
        jsonDecode(
          utf8.decode(
            fichiersDuSite[(volet.etat.ressource!.source as SourceWeb).chemin]!,
          ),
        ) as Map<String, Object?>,
      );
      final int page =
          volet.etat.premier +
          lu
              .chapitres('')
              .firstWhere((ChapitreLivre c) => c.code == 'L38')
              .page -
          1;
      await _ouvrir(tester, LivreClasse.apprendre, _ecrans[390]!, page: page);
      unawaited(
        FeuilleADire.ouvrir(
          tester.element(find.byType(LecteurLivrePage)),
          livre: LivreClasse.apprendre,
          reglage: reglage,
          numero: page,
        ),
      );
      await tester.pumpAndSettle();
      await capturerLivre(tester, 'a-dire-390');
    });

    testWidgets('sombre, et une fille', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        LivreClasse.priere,
        _ecrans[390]!,
        reglage: const ReglageLivre(age: AgeLivre.adolescents, femme: true),
        page: 9,
        theme: ThemeMode.dark,
      );
      await _mode(tester);
      await capturerLivre(tester, 'priere-390-sombre');
    });
  });
}
