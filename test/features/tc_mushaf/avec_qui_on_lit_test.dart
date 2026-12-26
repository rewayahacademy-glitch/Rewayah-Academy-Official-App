// Un parent lit le Coran avec son enfant : l'en-tete le dit sous le titre, comme
// dans un livre (pilote, 25/12/2026 : « le meme « Avec … », au meme endroit et avec
// le meme composant »). Sans cela, un parent arrive par le suivi ou un lien
// faisait avancer la place de sa fille en croyant lire pour lui.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/sous_titre_lecture.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/mushaf_15l.dart';

const String _enfant = '5f0c4a1e-0000-4000-8000-0000000000a1';

/// Ouvre le Coran page 294 ; [prenom] : l'enfant qu'un parent a choisi, ou
/// personne.
Future<void> _ouvrir(
  WidgetTester tester, {
  required Size ecran,
  AppLocale langue = AppLocale.fr,
  double texte = 1,
  String? prenom,
  ModeRenduCoran mode = ModeRenduCoran.mushaf,
  String? seance,
}) async {
  fixerVueCapture(tester, ecran, 1);
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    hoteCapture(
      MushafPage(sessionId: seance),
      echelleTexte: texte,
      surcharges: [
        ...surchargesMadina15(
          page: 294,
          mode: mode,
          origine: OrigineNavigation.ouverture,
        ),
        ...lecteurConnecte(
          role: AppRole.guardian,
          appareil: StockagePreferencesMemoire(),
          compte: FauxMaLecture(
            enfants: <LectureDe>[
              if (prenom != null) LectureDe(id: _enfant, prenom: prenom),
            ],
          ),
        ),
        portNavigationCoranProvider.overrideWith(
          (Ref ref) => NavigationCoran(
            corpus: ref.watch(portCorpusCoranProvider),
            carnet: () => ref.read(carnetLectureProvider.notifier),
          ),
        ),
        if (prenom != null) selectionEleveProvider.overrideWith(_ChoixFait.new),
      ],
    ),
  );
  for (int i = 0; i < 3; i++) {
    await stabiliser(tester);
  }
}

/// Le parent a choisi son enfant.
class _ChoixFait extends SelectionEleveControleur {
  @override
  String? build() => _enfant;
}

final Finder _entete = find.byKey(MushafPage.enteteKey);

final Finder _sousTitre = find.descendant(
  of: _entete,
  matching: find.byType(SousTitreDeLecture),
);

/// Le texte du sous-titre, tel qu'il est peint.
RenderParagraph _peint(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: _sousTitre, matching: find.byType(RichText)),
    );

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (AppLocale langue, String prenom) in const <(AppLocale, String)>[
    (AppLocale.fr, 'Aïcha'),
    (AppLocale.en, 'Abdoulrahmane'),
    (AppLocale.ar, 'Aïcha'),
    (AppLocale.ar, 'عبد الرحمن'),
  ]) {
    for (final Size ecran in const <Size>[
      Size(320, 568),
      Size(390, 844),
      Size(740, 360),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      for (final double texte in const <double>[1, 1.3, 2]) {
        testWidgets('${langue.languageCode}, $prenom, '
            '${ecran.width.toInt()} x ${ecran.height.toInt()}, texte $texte : '
            'on le lit en entier, rien ne deborde ni ne se touche', (
          WidgetTester tester,
        ) async {
          for (final ModeRenduCoran mode in <ModeRenduCoran>[
            ModeRenduCoran.mushaf,
            ModeRenduCoran.versetAgrandi,
          ]) {
            await _ouvrir(
              tester,
              ecran: ecran,
              langue: langue,
              texte: texte,
              prenom: prenom,
              mode: mode,
            );
            expect(tester.takeException(), isNull);
            final RenderParagraph dit = _peint(tester);
            expect(
              dit.text.toPlainText(),
              contains(t.eleve.accueil.avec(prenom: prenom)),
            );
            expect(dit.didExceedMaxLines, isFalse);
            final Rect la = tester.getRect(_sousTitre);
            expect(
              (Offset.zero & ecran).contains(la.topLeft) &&
                  (Offset.zero & ecran).contains(la.bottomRight),
              isTrue,
              reason: '$la',
            );
            for (final Element e
                in find
                    .descendant(of: _entete, matching: find.byType(BoutonIcone))
                    .evaluate()) {
              final RenderBox b = e.renderObject! as RenderBox;
              expect(
                (b.localToGlobal(Offset.zero) & b.size).overlaps(la),
                isFalse,
                reason: '${e.widget} sur le sous-titre',
              );
            }
          }
        });
      }
    }
  }

  testWidgets('au telephone, l en-tete ne grandit pas pour le dire', (
    WidgetTester tester,
  ) async {
    const Size ecran = Size(390, 844);
    await _ouvrir(tester, ecran: ecran);
    final double seul = tester.getSize(_entete).height;
    expect(tester.getSize(_sousTitre), Size.zero, reason: 'rien a dire');
    await _ouvrir(tester, ecran: ecran, prenom: 'Aïcha');
    expect(tester.getSize(_entete).height, seul);
  });

  testWidgets('en seance, chacun suit la classe : personne n est nomme', (
    WidgetTester tester,
  ) async {
    await _ouvrir(
      tester,
      ecran: const Size(390, 844),
      prenom: 'Aïcha',
      seance: 'seance-1',
    );
    expect(
      find.textContaining(t.eleve.accueil.avec(prenom: 'Aïcha')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
