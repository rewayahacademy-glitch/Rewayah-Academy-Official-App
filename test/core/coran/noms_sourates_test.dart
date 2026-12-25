// Le nom de chaque sourate, le meme partout (pilote, 24/12/2026 : « en français,
// la table du Coran prend l'écriture de l'académie […] ; anglais et arabe selon
// leur usage »).
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/noms_sourates.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/recherche_au_son.dart';

import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';

/// Les dix-sept sourates des bases, telles que la competence `programme-rewayah`
/// les ecrit (partie 2) : l'ecriture de l'academie.
const Map<int, String> _academie = <int, String>{
  1: 'Al-Fatiha',
  114: 'An-Nâs',
  113: 'Al-Falaq',
  112: 'Al-Ikhlâs',
  111: 'Al-Masad',
  110: 'An-Nasr',
  109: 'Al-Kâfirûn',
  108: 'Al-Kawthar',
  107: "Al-Mâ'ûn",
  106: 'Quraysh',
  105: 'Al-Fîl',
  104: 'Al-Humaza',
  103: "Al-'Asr",
  102: 'At-Takâthur',
  101: "Al-Qâri'a",
  100: "Al-'Âdiyât",
  99: 'Az-Zalzalah',
};

/// Sans les signes de voyelle : le Mushaf en met quelques-uns dans ses titres.
String _nu(String arabe) => arabe
    .replaceAll(RegExp('[\u064B-\u0655\u0670\u06D6-\u06ED]'), '')
    // Son dessin ecrit le « ى » final avec le code du « ي », sans points.
    .replaceFirst(RegExp(r'ي$'), 'ى');

String _sansLongues(String nom) => nom
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('û', 'u')
    .replaceAll('Â', 'A')
    .replaceAll('Î', 'I')
    .replaceAll('Û', 'U');

void main() {
  servirLeTexteDuCoran();
  late List<Sourate> corpus;
  late List<String> mushaf;
  setUpAll(() async {
    // Une langue se charge avant de servir.
    for (final AppLocale langue in AppLocale.values) {
      await LocaleSettings.setLocale(langue);
    }
    corpus = (await CorpusTanzil(
      chargeur: ChargeurLivres(depot: DepotLivresMemoire()),
    ).sommaire()).sourates;
    mushaf = (await layoutMadina15DesTests().sommaire()).noms;
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('en francais : les 114, dans l ecriture de l academie', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(t.tc.coran.nomsSourates, hasLength(114));
    expect(t.tc.coran.nomsSourates.toSet(), hasLength(114));
    _academie.forEach((int n, String nom) => expect(nomDeSourate(n), nom));
    // Jamais l'ecriture anglaise du corpus.
    for (final String nom in t.tc.coran.nomsSourates) {
      expect(nom, isNot(matches(RegExp('aa|ee|oo'))), reason: nom);
    }
  });

  test('en anglais : la meme, sans accent sur les voyelles longues', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    final List<String> francais = t.tc.coran.nomsSourates;
    LocaleSettings.setLocaleSync(AppLocale.en);
    expect(t.tc.coran.nomsSourates, francais.map(_sansLongues).toList());
  });

  test('en arabe : les noms du Mushaf de Medine, lettre pour lettre ; le grand '
      'nom de la table est le meme dans toutes les langues', () {
    LocaleSettings.setLocaleSync(AppLocale.ar);
    expect(t.tc.coran.nomsSourates.map(_nu), mushaf.map(_nu));
    final List<String> arabe = t.tc.coran.nomsSourates;
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(<String>[for (final Sourate s in corpus) s.titreArabe], arabe);
  });

  // Les quatre titres arabes corriges (14, 76, 82, 84) sont des titres : le
  // texte des versets, lui, n'a pas change d'un signe (pilote, 24/12/2026).
  test('les noms changent, le texte non : les fichiers du Coran servis sont '
      'ceux d avant ce lot, octet pour octet', () {
    final List<File> fichiers = <File>[
      for (final File f in Directory('web/livres').listSync().whereType<File>())
        if (f.uri.pathSegments.last.startsWith(RegExp('tanzil-|madina15-'))) f,
    ]..sort((File a, File b) => a.path.compareTo(b.path));
    // Le texte de Tanzil et celui du Mushaf de Medine : deux sommaires, et
    // trente et une tranches de vingt pages chacun.
    expect(fichiers, hasLength(64));
    expect(
      sha256.convert(<int>[
        for (final File f in fichiers)
          ...sha256.convert(f.readAsBytesSync()).bytes,
      ]).toString(),
      // Calculee sur `main` avant ce lot (6f02af924).
      '5e3ee506e6c0c25aeb2963f040aadcbde487370e75d1367eafaf157c79fda7cd',
    );
  });

  test('chaque sourate se trouve par le nom que l ecran montre', () {
    final NomsDesSourates noms = NomsDesSourates(<SourateVM>[
      for (final Sourate s in corpus)
        SourateVM(
          numero: s.numero,
          nomArabe: s.nomArabe,
          nomTranslittere: s.nomTranslittere,
          mecquoise: s.mecquoise,
          nombreVersets: s.nombreVersets,
        ),
    ]);
    final List<String> perdues = <String>[];
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.en]) {
      LocaleSettings.setLocaleSync(langue);
      for (int n = 1; n <= 114; n++) {
        if (noms.chercher(nomDeSourate(n)).firstOrNull?.numero != n) {
          perdues.add('$n ${nomDeSourate(n)}');
        }
      }
    }
    expect(perdues, isEmpty);
  });

  test('le nom du corpus ne sert qu a chercher : aucun ecran ne le montre', () {
    const Set<String> permis = <String>{
      'lib/core/coran/corpus_tanzil.dart',
      'lib/core/coran/noms_sourates.dart',
      'lib/core/coran/service_coran.dart',
      'lib/core/tc_coran/corpus_service_coran.dart',
      'lib/core/tc_coran/page_mushaf_vm.dart',
      'lib/core/tc_coran/port_corpus_coran.dart',
      'lib/core/tc_coran/recherche_au_son.dart',
      // Cherche aussi par l'ecriture du corpus.
      'lib/features/cahier/selecteur_reprise.dart',
      // Reconnait la sourate que le serveur nomme.
      'lib/features/journee/ses_eleves.dart',
    };
    final List<String> ailleurs = <String>[
      for (final File f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') &&
            !permis.contains(f.path.replaceAll(r'\', '/')) &&
            f.readAsStringSync().contains('nomTranslittere'))
          f.path,
    ];
    expect(ailleurs, isEmpty);
  });
}
