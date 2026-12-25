import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/noms_sourates.dart';
import '../../core/coran/pages_depart_sourates.dart';
import '../../core/coran/service_coran.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/mouvement/passage_salle.dart' show FonduAuChangement;
import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart';
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/tc_coran/port_layout_mushaf.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/skeleton.dart';
import '../salle_enseignant/panneau_enseignant.dart' show choisirVersetCoran;
import '../tc_mushaf/page_madina_15.dart';
import '../tc_mushaf/page_non_arrivee.dart' show RelectureALArrivee;
import '../tc_mushaf/police_mushaf.dart';
import '../tc_mushaf/preparation_pages_madina15.dart';
import '../tc_mushaf/textes_lecteur_coran.dart';
import '../tc_mushaf/vue_page_mushaf.dart' show CadrePageMushaf;
import 'cadre_passage.dart';
import 'surface_passage.dart';

/// Le verset d'une borne du Coran.
({int sourate, int verset}) _verset(Borne b) =>
    (sourate: int.parse(b.ou!), verset: b.rang);

/// Les premiers mots du verset [b], tels que le Mushaf les ecrit ; `null` quand
/// il n'est pas sur [page].
String? premiersMotsDuVerset(PageMushafVM page, Borne b, {int combien = 2}) {
  final ({int sourate, int verset}) v = _verset(b);
  final List<String> mots = <String>[
    for (final SectionLigne ligne in page.lignes)
      for (final SegmentVersetLigne s in ligne.segments)
        if (s.sourate == v.sourate && s.ayah == v.verset)
          for (final String mot in s.texte.split(' '))
            // Le signe d'un quart de hizb, seul entre deux espaces, n'est pas un
            // mot.
            if (_lettre.hasMatch(mot)) mot,
  ];
  return mots.isEmpty ? null : mots.take(combien).join(' ');
}

final RegExp _lettre = RegExp('[\u0621-\u064A\u0671]');

/// Un passage du Coran, sur les pages du Mushaf de Medine : l'enseignant y pose
/// le debut et la fin, l'eleve et sa famille y lisent la lecon en couleur
/// (cahier par eleve, valide par le directeur le 25/12/2026).
class PassageCoran extends ConsumerStatefulWidget {
  /// Cree la piece. Sans [onPassage], on lit.
  const PassageCoran({required this.passage, this.onPassage, super.key});

  /// Le passage montre.
  final Passage passage;

  /// Le passage que la personne vient de poser : une fois par geste, le doigt
  /// leve.
  final ValueChanged<Passage>? onPassage;

  @override
  ConsumerState<PassageCoran> createState() => _EtatPassageCoran();
}

class _EtatPassageCoran extends ConsumerState<PassageCoran> {
  static final SuiteDeReperes _suite = SuiteDeReperes.coran;

  final GlobalKey _page = GlobalKey();

  /// Le passage a l'ecran : il suit le doigt, puis se donne ([_poser]).
  late Passage _passage = widget.passage;

  /// La page ouverte ; `null` : celle du bout a montrer.
  int? _tournee;

  /// La derniere page montree : elle reste pendant que la pagination se lit.
  int? _derniere;

  /// Le bout a montrer ; `null` : la fin quand on marque (l'enseignant la
  /// confirme), le debut quand on lit.
  Bout? _montre;

  bool get _marque => widget.onPassage != null;

  @override
  void didUpdateWidget(PassageCoran ancien) {
    super.didUpdateWidget(ancien);
    // Un autre passage, donne par l'ecran (« le meme pour toute la classe »).
    if (widget.passage != ancien.passage && widget.passage != _passage) {
      _passage = widget.passage;
      _tournee = null;
      _montre = null;
    }
  }

  void _poser() {
    if (_passage != widget.passage) widget.onPassage?.call(_passage);
  }

  Borne get _aMontrer => switch (_montre ?? (_marque ? Bout.fin : Bout.debut)) {
    Bout.debut => _passage.debut,
    Bout.fin => _passage.fin ?? _passage.debut,
  };

  /// La page d'un verset ; `null` tant que la pagination se lit. Illisible, on
  /// ouvre la page ou commence sa sourate : c'est elle qui dira pourquoi.
  int? _pageDe(Borne b) {
    final ({int sourate, int verset}) v = _verset(b);
    final AsyncValue<int?> page = ref.watch(pageDuVersetProvider(v));
    if (page.hasValue && page.value != null) return page.value;
    return page.hasError || page.hasValue
        ? pageDeDepartDeLaSourate(v.sourate)
        : null;
  }

  /// La page de [b] quand c'est la page montree ou l'une de ses voisines, deja
  /// lues ; `null` : elle est plus loin.
  int? _toutPres(Borne b) {
    final int? ici = _derniere;
    if (ici == null) return null;
    for (final int page in <int>[ici, ...pagesVoisines(ici)]) {
      final PageMushafVM? vue = ref.read(pageMushafProvider(page)).value;
      if (vue != null && _versets(vue).contains(b)) return page;
    }
    return null;
  }

  /// Les premiers mots d'un bout, lus sur sa page.
  String? _mots(Borne b) {
    final int? page = _toutPres(b) ?? _pageDe(b);
    final PageMushafVM? vue = page == null
        ? null
        : ref.watch(pageMushafProvider(page)).value;
    return vue == null ? null : premiersMotsDuVerset(vue, b);
  }

  static List<Borne> _versets(PageMushafVM vue) => <Borne>[
    for (final SectionLigne ligne in vue.lignes)
      for (final SegmentVersetLigne s in ligne.segments)
        Borne(s.ayah, ou: '${s.sourate}'),
  ];

  List<ZoneDePage> _zones(RenderBox surface) {
    final BuildContext? page = _page.currentContext;
    if (page == null) return const <ZoneDePage>[];
    return <ZoneDePage>[
      for (final MapEntry<String, List<Rect>> v in bandesDesVersets(
        page,
        repere: surface,
      ).entries)
        if (v.key.split(':') case <String>[
          final String sourate,
          final String rang,
        ])
          ZoneDePage(Borne(int.parse(rang), ou: sourate), v.value),
    ];
  }

  void _changer(Passage passage, Bout bout) {
    _passage = passage;
    _montrer(bout);
  }

  /// Ouvre la page de [bout] : celle qu'on voit, le plus souvent.
  void _montrer(Bout bout) => setState(() {
    _montre = bout;
    _tournee = _toutPres(_aMontrer);
  });

  /// L'eleve a recite ailleurs : le passage recommence la ou l'enseignant le
  /// dit, et il ne reste qu'a toucher la fin.
  Future<void> _choisir(int? page) async {
    final ({int sourate, int verset})? ou = await choisirVersetCoran(
      context,
      pageEnCours: page,
      titre: t.passage.ouCommence,
    );
    if (ou == null || !mounted) return;
    setState(() {
      _passage = Passage(
        support: _passage.support,
        edition: _passage.edition,
        debut: Borne(ou.verset, ou: '${ou.sourate}'),
      );
      _tournee = null;
      _montre = Bout.debut;
    });
  }

  /// La page d'a cote de [page], quand [bout] peut y aller : elle est deja lue,
  /// et l'autre bout n'est pas entre les deux.
  PageAuBord? _auBord(int page, Bout bout, int sens) {
    final int autre = page + sens;
    if (autre < 1 || autre > pagesMushafMedine) return null;
    final PageMushafVM? vue = ref.read(pageMushafProvider(autre)).value;
    if (vue == null || !vue.estMadina15) return null;
    final List<Borne> versets = _versets(vue);
    final Borne la = sens > 0 ? versets.first : versets.last;
    final Passage p = _suite.glisser(_passage, bout, la);
    if ((bout == Bout.debut ? p.debut : p.fin) != la) return null;
    return (
      nom: t.tc.coran.navigation.pageNumero(page: autre),
      tourner: () => setState(() {
        _tournee = autre;
        _passage = p;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int? page = _tournee ?? _pageDe(_aMontrer) ?? _derniere;
    if (page != null) {
      _derniere = page;
      for (final int voisine in pagesVoisines(page)) {
        ref.read(pageMushafProvider(voisine));
      }
    }
    final PageMushafVM? vue = page == null
        ? null
        : ref.watch(pageMushafProvider(page)).value;
    // On lit : les pages de la lecon, pas les autres.
    final int? premiere = _marque ? 1 : _pageDe(_passage.debut);
    final int? derniere = _marque
        ? pagesMushafMedine
        : _pageDe(_passage.fin ?? _passage.debut);
    final Widget piece = CadreDuPassage(
      passage: _passage,
      marque: _marque,
      mots: _mots,
      ratio: ratioHauteurPageMadina15,
      titre: vue == null ? null : _nom(vue),
      onTitre: _marque ? () => unawaited(_choisir(page)) : null,
      onSuivante: page != null && derniere != null && page < derniere
          ? () => setState(() => _tournee = page + 1)
          : null,
      onPrecedente: page != null && premiere != null && page > premiere
          ? () => setState(() => _tournee = page - 1)
          : null,
      page: (double largeur) => _laPage(vue, largeur),
    );
    // Une page qui n'arrive pas parle a l'enseignant ; en lecture, c'est
    // l'ecran de l'eleve ou de sa famille qui donne le ton.
    final Widget dite = _marque
        ? TextesLecteurCoran(
            vouvoiement: true,
            absentDetail: t.accessibilite.coran.absentDetailVous,
            child: piece,
          )
        : piece;
    return page == null
        ? dite
        : RelectureALArrivee(
            pages: <int>[page],
            child: PreparationPagesMadina15(page: page, portee: 1, child: dite),
          );
  }

  Widget _laPage(PageMushafVM? vue, double largeur) {
    if (vue == null) return const Skeleton.texte(lignes: 15);
    final bool police =
        ref.watch(policeMushafDisponibleProvider).value ?? false;
    if (!vue.estMadina15 || !police) {
      return CadrePageMushaf(vue: vue, largeur: largeur);
    }
    return SurfaceDuPassage(
      passage: _passage,
      suite: _suite,
      zones: _zones,
      mots: (Borne b) => premiersMotsDuVerset(vue, b),
      auBord: (Bout bout, int sens) => _auBord(vue.numero, bout, sens),
      onChange: _marque ? _changer : null,
      onPose: _poser,
      onMontrer: _montrer,
      child: Padding(
        // La place d'un doigt au bord des lignes.
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: FonduAuChangement(
          cle: vue.numero,
          child: PageMadina15(
            key: _page,
            vue: vue,
            largeur: largeur - 2 * AppSpacing.md,
            reperee: true,
          ),
        ),
      ),
    );
  }

  static String _nom(PageMushafVM vue) {
    final int? sourate = seuleSourateDeLaPage(vue.numero);
    return sourate == null
        ? t.tc.coran.navigation.pageNumero(page: vue.numero)
        : t.enseignant.journee.sesEleves.pageSourate(
            page: vue.numero,
            sourate: nomDeSourate(sourate),
          );
  }
}
