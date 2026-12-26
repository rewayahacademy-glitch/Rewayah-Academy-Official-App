// Outillage de test de la mise en page du Mushaf de Medine : un corpus fabrique
// depuis les donnees de layout (le texte « Tanzil » n'est pas visible : il ne
// sert qu'a la semantique), la police KFGQPC chargee depuis le fichier (pubspec
// ne la declare pas encore), et le montage d'une page.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_range.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart'
    show delaisReprisePageProvider;
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart'
    show OrigineNavigation;
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../capture/outil_capture.dart';
import '../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

/// La mise en page de Medine du moteur des livres, lue dans `web/livres/`.
LayoutMadina15 layoutMadina15DesTests() =>
    LayoutMadina15(chargeur: ChargeurLivres(depot: DepotLivresMemoire()));

/// Charge UthmanicHafs sous le nom de la famille, comme le ferait `pubspec`.
Future<void> chargerPoliceMadina15() async {
  final FontLoader chargeur = FontLoader(FamilleMushaf15L.nom)
    ..addFont(
      Future<ByteData>.value(
        ByteData.sublistView(
          Uint8List.fromList(File(FamilleMushaf15L.fichier).readAsBytesSync()),
        ),
      ),
    );
  await chargeur.load();
}

/// Un corpus complet fabrique depuis le layout : les versets d'une page sont
/// ceux que la mise en page y pose. Le texte est celui de l'edition, pas celui
/// de Tanzil : il ne sert qu'aux tests.
class CorpusDepuisLayout implements PortCorpusCoran {
  /// Cree le corpus sur [source]. Avec [tanzilSimple], le texte perd les signes
  /// propres a l'ecriture uthmanie du KFGQPC (waqf, petites lettres) : il
  /// figure le texte Tanzil simple de la base, distinct du texte des lignes.
  CorpusDepuisLayout(this.source, {this.tanzilSimple = false});

  /// La source des lignes.
  final LayoutMadina15 source;

  /// Vrai : le texte des versets est le texte Tanzil simple.
  final bool tanzilSimple;

  static final RegExp _signesKfgqpc = RegExp(
    '[\u06D6-\u06DC\u06DE\u06E9\u08D3-\u08FF\u0670]',
  );

  @override
  Future<List<SourateVM>> sourates() async {
    final List<String> noms = (await source.sommaire()).noms;
    return <SourateVM>[
      for (int i = 0; i < noms.length; i++)
        SourateVM(
          numero: i + 1,
          nomArabe: noms[i],
          nomTranslittere: 'Sourate ${i + 1}',
          mecquoise: true,
          nombreVersets: 1,
        ),
    ];
  }

  @override
  Future<PageCorpus?> page(int numeroPage) async {
    final LayoutPage? p = await source.layoutDe(numeroPage);
    if (p == null) return null;
    final Map<String, StringBuffer> textes = <String, StringBuffer>{};
    final List<String> ordre = <String>[];
    for (final SectionLigne l in p.lignes) {
      for (final SegmentVersetLigne s in l.segments) {
        final String cle = '${s.sourate}:${s.ayah}';
        if (!textes.containsKey(cle)) {
          textes[cle] = StringBuffer();
          ordre.add(cle);
        } else {
          textes[cle]!.write(' ');
        }
        textes[cle]!.write(s.texte);
      }
    }
    return PageCorpus(
      numero: numeroPage,
      juzNumero: p.juz,
      versets: <VersetCorpus>[
        for (final String cle in ordre)
          VersetCorpus(
            sourate: int.parse(cle.split(':')[0]),
            numero: int.parse(cle.split(':')[1]),
            texte: tanzilSimple
                ? textes[cle].toString().replaceAll(_signesKfgqpc, '')
                : textes[cle].toString(),
            pageNumero: numeroPage,
          ),
      ],
    );
  }

  @override
  Future<PageCorpus?> pageDeAyah({required int sourate, required int ayah}) =>
      Future<PageCorpus?>.value(null);

  @override
  Future<int?> pageDeDebutDeSourate(int sourate) async => null;

  @override
  Future<int?> pageDeDebutDeJuz(int juz) async => null;

  @override
  Future<List<ResultatRechercheCoran>> rechercher(String requete) async =>
      const <ResultatRechercheCoran>[];
}

class _LecteurALaPage extends ControleurLectureCoran {
  _LecteurALaPage(this.page, this.mode, this.zoom, this.plage, this.origine);

  final OrigineNavigation origine;
  final int page;
  final ModeRenduCoran mode;
  final double zoom;
  final ContentRange? plage;

  @override
  EtatLectureCoran build() {
    final EtatLectureCoran base = EtatLectureCoran.ouverture(
      page: page,
      zoom: zoom,
    ).versMode(mode);
    return EtatLectureCoran(
      page: base.page,
      mode: base.mode,
      zoomLocal: base.zoomLocal,
      origine: origine,
      plageFocus: plage,
    );
  }
}

/// Les surcharges qui posent la mise en page de Medine et un corpus complet,
/// le lecteur a la page [page]. [origine] : par defaut, la personne y est venue
/// d'elle-meme ; `ouverture`, le Coran vient de s'ouvrir la (il propose alors le
/// debut, et va a la derniere page lue).
List<Override> surchargesMadina15({
  required int page,
  OrigineNavigation origine = OrigineNavigation.personnelle,
  bool miseEnPage = true,
  ModeRenduCoran mode = ModeRenduCoran.mushaf,
  double zoom = 1,
  bool tanzilSimple = false,
  bool policeMushaf = true,
  bool policeParLeMoteur = false,
  bool policeEnAttente = false,
  ContentRange? plageFocus,
  PortLayoutMushaf? layout,
  PortCorpusCoran? corpus,
  List<Duration> delaisReprise = const <Duration>[],
}) {
  final LayoutMadina15 source = layoutMadina15DesTests();
  return <Override>[
    // Revue finale (04/12, point A) : par defaut, aucune reprise automatique
    // (un echec se dit tout de suite) ; un test de reprise donne ses delais.
    delaisReprisePageProvider.overrideWithValue(delaisReprise),
    portLayoutMushafProvider.overrideWithValue(
      layout ?? (miseEnPage ? source : const LayoutLignesIndisponible()),
    ),
    portCorpusCoranProvider.overrideWithValue(
      corpus ?? CorpusDepuisLayout(source, tanzilSimple: tanzilSimple),
    ),
    // `policeParLeMoteur`, le moteur des livres repond (aucune surcharge) ;
    // `policeEnAttente`, la police se charge encore.
    if (!policeParLeMoteur)
      policeMushafDisponibleProvider.overrideWith(
        (Ref ref) => policeEnAttente
            ? Completer<bool>().future
            : Future<bool>.value(policeMushaf),
      ),
    lectureCoranProvider.overrideWith(
      () => _LecteurALaPage(page, mode, zoom, plageFocus, origine),
    ),
  ];
}

/// Monte la vue du mushaf a la page [page], dans la fenetre [taille].
Future<void> monterPageMadina15(
  WidgetTester tester, {
  required int page,
  required Size taille,
  ThemeMode theme = ThemeMode.light,
  double echelleTexte = 1,
  bool miseEnPage = true,
  ModeRenduCoran mode = ModeRenduCoran.mushaf,
  double zoom = 1,
  bool tanzilSimple = false,
  bool policeMushaf = true,
  bool policeParLeMoteur = false,
  bool policeEnAttente = false,
  ContentRange? plageFocus,
  bool ecranComplet = false,
  Widget Function(Widget vue)? enrober,
  PortLayoutMushaf? layout,
  bool stabiliserApres = true,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      ecranComplet
          ? const MushafPage()
          : Scaffold(
              body: SizedBox(
                height: taille.height,
                child: (enrober ?? (Widget v) => v)(const VuePageMushaf()),
              ),
            ),
      surcharges: <Override>[
        ...surchargesMadina15(
          page: page,
          miseEnPage: miseEnPage,
          mode: mode,
          zoom: zoom,
          tanzilSimple: tanzilSimple,
          policeMushaf: policeMushaf,
          policeParLeMoteur: policeParLeMoteur,
          policeEnAttente: policeEnAttente,
          plageFocus: plageFocus,
          layout: layout,
        ),
        if (ecranComplet)
          portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
      ],
      themeMode: theme,
      echelleTexte: echelleTexte,
      interfaceMode: InterfaceMode.standard,
    ),
  );
  if (stabiliserApres) await stabiliser(tester);
}
