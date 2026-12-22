// LIENS-PROMOTION (directeur, 22/12/2026) : un lien par personne ou page, créé
// seul ou en lot, copié prêt à envoyer, et ses résultats classés ou rangés par
// endroit.
//
// Avec CAPTURE_DIR, les mêmes parcours écrivent leurs images pour
// `docs/current/captures/E2E/liens-promotion/`.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/liens_promotion_supabase.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_liens_promotion.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_liens/liens_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart';
import '../../support/sens_et_echelle.dart';

const List<LienPromotion> _liens = <LienPromotion>[
  LienPromotion(
    fin: 'amina',
    nom: 'Amina',
    source: SourceLien.personne,
    promotion: 'Inscriptions 2027',
    visites: 148,
    clics: 21,
    inscriptions: 9,
    eleves: 14,
    payes: 4,
  ),
  LienPromotion(
    fin: 'page-coran-et-famille',
    nom: 'Page Coran et famille',
    source: SourceLien.facebook,
    promotion: 'Inscriptions 2027',
    visites: 412,
    clics: 30,
    inscriptions: 6,
    eleves: 8,
    payes: 1,
    candidats: 2,
  ),
  LienPromotion(
    fin: 'bilal',
    nom: 'Bilal',
    source: SourceLien.personne,
    visites: 37,
    clics: 3,
    inscriptions: 1,
    eleves: 1,
  ),
  LienPromotion(fin: 'mosquee-lyon', visites: 12),
  LienPromotion(
    fin: 'ancien',
    nom: 'Ancien lien',
    source: SourceLien.autre,
    range: true,
  ),
];

class _FauxLiens implements PortLiensPromotion {
  _FauxLiens({this.echec});

  final Exception? echec;
  final List<int?> lectures = <int?>[];
  final List<
    ({
      List<({String fin, String nom})> liens,
      SourceLien source,
      String? promotion,
    })
  >
  crees =
      <
        ({
          List<({String fin, String nom})> liens,
          SourceLien source,
          String? promotion,
        })
      >[];
  final List<(String, bool)> ranges = <(String, bool)>[];

  @override
  Future<LecturePromotion> lire({int? jours}) async {
    lectures.add(jours);
    return const LecturePromotion(liens: _liens, sansLien: 5);
  }

  @override
  Future<List<String>> creer(
    List<({String fin, String nom})> liens, {
    required SourceLien source,
    required PageLien page,
    required String langue,
    String? promotion,
  }) async {
    if (echec case final Exception e) throw e;
    crees.add((liens: liens, source: source, promotion: promotion));
    return <String>[for (final (:String fin, nom: _) in liens) fin];
  }

  @override
  Future<void> ranger(String fin, {required bool ranger}) async =>
      ranges.add((fin, ranger));
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _presser(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await _laisser(tester);
  await tester.tap(f);
  await _laisser(tester);
}

Future<void> _ecrire(WidgetTester tester, String cle, String texte) async {
  final Finder champ = find.descendant(
    of: _cle(cle),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(champ);
  await tester.enterText(champ, texte);
  await _laisser(tester);
}

Future<void> _ouvrir(
  WidgetTester tester,
  _FauxLiens liens, {
  Size taille = const Size(1440, 1600),
  TextDirection? direction,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portLiensPromotionProvider.overrideWithValue(liens),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          builder: sensEtEchelle(direction: direction, echelle: 1),
          home: const LiensPromotionPage(),
        ),
      ),
    ),
  );
  await _laisser(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final l = t.admin.liensPromotion;

  group('adresse et fin d\'un lien', () {
    test('un nom donne une fin lisible, sans accent ni espace', () {
      expect(finLienDepuis('Mosquée de Lyon !'), 'mosquee-de-lyon');
      expect(finLienDepuis('  Page « Cœur & Coran » '), 'page-coeur-coran');
      expect(finLienDepuis('أمينة'), '');
      expect(finLienDepuis('a' * 60), hasLength(48));
      expect(formeFinLien.hasMatch(finLienDepuis('Éléonore d\'Arc')), isTrue);
    });

    test('courte pour l\'accueil français, suivie de la langue et de la page '
        'sinon', () {
      expect('${adresseLien('amina')}', 'https://rewayahacademy.com/l/amina');
      expect(
        '${adresseLien('amina', langue: 'ar')}',
        'https://rewayahacademy.com/l/amina/ar',
      );
      expect(
        '${adresseLien('amina', page: PageLien.tarifs)}',
        'https://rewayahacademy.com/l/amina/fr/tarifs',
      );
    });
  });

  group('adaptateur', () {
    test('lit les liens et les inscriptions sans lien', () async {
      final LecturePromotion v = await LiensPromotionSupabase.avecAppel(
        (String f, Map<String, dynamic>? p) async => <String, Object?>{
          'liens': <Object?>[
            <String, Object?>{
              'ref': 'amina', 'nom': 'Amina', 'source': 'personne', //
              'page': 'tarifs', 'langue': 'ar', 'promotion': null,
              'cree_le': '2026-12-22T04:00:00Z', 'range': false, 'visites': 4,
              'clics': 2, 'inscriptions': 1, 'candidats': 0, 'eleves': 2,
              'payes': 1,
            },
            <String, Object?>{
              'ref': 'a-la-main', 'nom': null, 'source': null, //
              'page': null, 'langue': null, 'promotion': null, 'range': false,
              'cree_le': null, 'visites': 1, 'clics': 0, 'inscriptions': 0,
              'candidats': 0, 'eleves': 0, 'payes': 0,
            },
          ],
          'sans_lien': <String, Object?>{'inscriptions': 3},
        },
      ).lire(jours: 7);
      expect(v.sansLien, 3);
      expect(v.liens.first.source, SourceLien.personne);
      expect('${v.liens.first.adresse}', endsWith('/l/amina/ar/tarifs'));
      expect(v.liens.last.titre, 'a-la-main');
    });

    test('une fin prise et un refus se distinguent', () {
      LiensPromotionSupabase port(PostgrestException e) =>
          LiensPromotionSupabase.avecAppel(
            (String _, Map<String, dynamic>? _) async => throw e,
          );
      Future<void> creer(LiensPromotionSupabase p) => p.creer(
        <({String fin, String nom})>[(fin: 'a', nom: 'A')],
        source: SourceLien.autre,
        page: PageLien.accueil,
        langue: 'fr',
      );
      expect(
        creer(
          port(const PostgrestException(message: 'FinPrise', code: '23505')),
        ),
        throwsA(isA<FinLienPrise>()),
      );
      expect(
        creer(port(const PostgrestException(message: 'x', code: '42501'))),
        throwsA(isA<PermissionInsuffisante>()),
      );
      expect(
        creer(port(const PostgrestException(message: 'x', code: 'PGRST202'))),
        throwsA(isA<CapaciteIndisponible>()),
      );
    });
  });

  group('page', () {
    testWidgets('le meilleur en tête, le total, les inscriptions sans lien ; '
        'un lien rangé ne se montre qu\'à la demande', (
      WidgetTester tester,
    ) async {
      final _FauxLiens liens = _FauxLiens();
      await _ouvrir(tester, liens);
      expect(
        find.text(l.enTeteInscriptions(nom: isolerSens('Amina'), n: 9)),
        findsOne,
      );
      expect(find.textContaining('609'), findsOne);
      expect(find.text('5'), findsOne);
      expect(find.text(isolerSens('Ancien lien')), findsNothing);
      await _presser(tester, find.text(l.montrerRanges(n: 1)));
      expect(find.text(isolerSens('Ancien lien')), findsOne);
      await _presser(tester, find.byKey(LiensPromotionPage.clePeriode(7)));
      expect(liens.lectures, <int?>[30, 7]);
    });

    testWidgets('par endroit : chaque endroit a son total', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, _FauxLiens());
      await _presser(tester, find.text(l.parEndroit));
      expect(
        find.text(
          l.total(visites: '185', clics: '24', inscriptions: '10', payes: '4'),
        ),
        findsOne,
      );
      expect(find.text(l.sources.inconnue), findsOne);
    });

    testWidgets('copier donne « nom : adresse » ligne par ligne', (
      WidgetTester tester,
    ) async {
      String? copie;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall m) async {
          if (m.method == 'Clipboard.setData') {
            copie = (m.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      await _ouvrir(tester, _FauxLiens());
      await _presser(tester, find.byType(MenuActions));
      await _presser(tester, find.text(l.copierLiens));
      expect(
        copie!.split('\n').first,
        'Amina : https://rewayahacademy.com/l/amina',
      );
      expect(copie!.split('\n'), hasLength(4));
    });

    test('les textes à copier', () {
      expect(
        listeDesLiens(_liens.take(2).toList()),
        'Amina : https://rewayahacademy.com/l/amina\n'
        'Page Coran et famille : '
        'https://rewayahacademy.com/l/page-coran-et-famille',
      );
      final List<String> tableau = tableauDesLiens(_liens).split('\n');
      expect(tableau, hasLength(_liens.length + 1));
      expect(tableau[1].split('\t').take(7), <String>[
        'Amina', l.sources.personne, 'Inscriptions 2027', //
        '148', '21', '9', '4',
      ]);
    });
  });

  group('création', () {
    testWidgets('un lien : la fin suit le nom, puis sa feuille s\'ouvre', (
      WidgetTester tester,
    ) async {
      final _FauxLiens liens = _FauxLiens();
      await _ouvrir(tester, liens);
      await _presser(tester, find.byKey(LiensPromotionPage.cleCreer));
      await _presser(tester, find.text(l.formulaire.envoyer).last);
      expect(find.text(l.formulaire.manqueNom), findsOne);
      await _ecrire(tester, 'lien-nom', 'Page Sœurs du Rhône');
      expect(find.text('rewayahacademy.com/l/page-soeurs-du-rhone'), findsOne);
      await _presser(tester, _cle('lien-source-facebook'));
      await _presser(tester, find.text(l.formulaire.envoyer).last);
      expect(liens.crees.single.source, SourceLien.facebook);
      expect(liens.crees.single.liens, <({String fin, String nom})>[
        (fin: 'page-soeurs-du-rhone', nom: 'Page Sœurs du Rhône'),
      ]);
      expect(_cle('lien-copier'), findsOne);
      expect(_cle('lien-adresse'), findsOne);
    });

    testWidgets('en lot : un nom par ligne, un lien par nom, la promotion '
        'pour tous', (WidgetTester tester) async {
      final _FauxLiens liens = _FauxLiens();
      await _ouvrir(tester, liens);
      await _presser(tester, find.byKey(LiensPromotionPage.cleCreer));
      await _presser(tester, _cle('lien-plusieurs'));
      await _ecrire(tester, 'lien-nom', 'Amina\n\nBilal D.\n أمينة ');
      await _presser(tester, _cle('lien-source-personne'));
      await _ecrire(tester, 'lien-promotion', 'Inscriptions 2027');
      expect(_cle('lien-fin'), findsNothing);
      await _presser(tester, find.text(l.formulaire.envoyerPlusieurs(n: 3)));
      expect(liens.crees.single.promotion, 'Inscriptions 2027');
      expect(liens.crees.single.liens, <({String fin, String nom})>[
        (fin: 'amina', nom: 'Amina'),
        (fin: 'bilal-d', nom: 'Bilal D.'),
        (fin: 'personne', nom: 'أمينة'),
      ]);
      expect(_cle('lien-nom'), findsNothing);
    });

    testWidgets('une fin prise se dit, la feuille garde les choix', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, _FauxLiens(echec: const FinLienPrise()));
      await _presser(tester, find.byKey(LiensPromotionPage.cleCreer));
      await _ecrire(tester, 'lien-nom', 'Amina');
      await _presser(tester, _cle('lien-source-personne'));
      await _presser(tester, find.text(l.formulaire.envoyer).last);
      expect(find.text(l.formulaire.finPrise), findsOne);
      expect(_cle('lien-nom'), findsOne);
    });
  });

  testWidgets('ranger un lien le dit au serveur et relit la liste', (
    WidgetTester tester,
  ) async {
    final _FauxLiens liens = _FauxLiens();
    await _ouvrir(tester, liens);
    await _presser(tester, find.text(isolerSens('Bilal')));
    await _presser(tester, _cle('lien-ranger'));
    expect(liens.ranges, <(String, bool)>[('bilal', true)]);
    expect(liens.lectures, hasLength(2));
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String nom, Size taille, AppLocale langue)
        in const <(String, Size, AppLocale)>[
          ('390-fr', Size(390, 844), AppLocale.fr),
          ('1440-fr', Size(1440, 900), AppLocale.fr),
          ('390-ar', Size(390, 844), AppLocale.ar),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final p = t.admin.liensPromotion;
        await _ouvrir(
          tester,
          _FauxLiens(),
          taille: taille,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
        );
        await capturerVue(tester, 'classement-$nom');
        await _presser(tester, find.text(p.parEndroit));
        await capturerVue(tester, 'par-endroit-$nom');
        await _presser(tester, find.byKey(LiensPromotionPage.cleLien('amina')));
        await capturerVue(tester, 'lien-$nom');
        await tester.pumpWidget(const SizedBox());
        await _ouvrir(
          tester,
          _FauxLiens(),
          taille: taille,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
        );
        await _presser(tester, find.byKey(LiensPromotionPage.cleCreer));
        await _presser(tester, _cle('lien-plusieurs'));
        await _ecrire(tester, 'lien-nom', 'Amina\nBilal\nPage Coran');
        await _presser(tester, _cle('lien-source-personne'));
        await capturerVue(tester, 'creer-$nom');
      });
    }
  });
}
