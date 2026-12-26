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
import '../../core/theme/app_color_pair.dart';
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
import 'page_du_passage.dart';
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
  const PassageCoran({
    required this.passage,
    this.onPassage,
    this.marge = 0,
    this.enTete,
    this.aCote,
    super.key,
  });

  /// Voir [CadreDuPassage.marge].
  final double marge;

  /// Voir [CadreDuPassage.aCote].
  final Widget? aCote;

  /// Voir [CadreDuPassage.enTete].
  final Widget? enTete;

  /// Le passage montre.
  final Passage passage;

  /// Le passage que la personne vient de poser : une fois par geste, le doigt
  /// leve.
  final ValueChanged<Passage>? onPassage;

  @override
  ConsumerState<PassageCoran> createState() => _EtatPassageCoran();
}

class _EtatPassageCoran extends ConsumerState<PassageCoran>
    with PageDuPassage<PassageCoran> {
  final GlobalKey _page = GlobalKey();

  @override
  Passage get donne => widget.passage;

  @override
  ValueChanged<Passage>? get onPassage => widget.onPassage;

  @override
  SuiteDeReperes get suite => SuiteDeReperes.coran;

  @override
  void didUpdateWidget(PassageCoran ancien) {
    super.didUpdateWidget(ancien);
    recevoir(ancien.passage);
  }

  /// Illisible, la pagination ouvre la page ou commence la sourate : c'est elle
  /// qui dira pourquoi.
  @override
  int? pageDe(Borne b, Bout _) {
    final ({int sourate, int verset}) v = _verset(b);
    final AsyncValue<int?> page = ref.watch(pageDuVersetProvider(v));
    if (page.hasValue && page.value != null) return page.value;
    return page.hasError || page.hasValue
        ? pageDeDepartDeLaSourate(v.sourate)
        : null;
  }

  @override
  List<Borne>? endroitsDe(int page) {
    final PageMushafVM? vue = ref.read(pageMushafProvider(page)).value;
    if (vue == null || !vue.estMadina15) return null;
    return <Borne>[
      for (final SectionLigne ligne in vue.lignes)
        for (final SegmentVersetLigne s in ligne.segments)
          Borne(s.ayah, ou: '${s.sourate}'),
    ];
  }

  @override
  int? apres(int page) => page < pagesMushafMedine ? page + 1 : null;

  @override
  int? avant(int page) => page > 1 ? page - 1 : null;

  @override
  String nomDe(int page) => t.tc.coran.navigation.pageNumero(page: page);

  /// Les premiers mots d'un bout, lus sur sa page.
  Widget? _apercu(
    Borne b, {
    required double taille,
    required AppColorPair fond,
  }) {
    final int? page = toutPres(b) ?? pageDe(b, Bout.debut);
    final PageMushafVM? vue = page == null
        ? null
        : ref.watch(pageMushafProvider(page)).value;
    final String? mots = vue == null ? null : premiersMotsDuVerset(vue, b);
    return mots == null ? null : MotsDuCoran(mots, taille: taille, fond: fond);
  }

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

  Future<void> _choisir(int? page) async {
    final ({int sourate, int verset})? ou = await choisirVersetCoran(
      context,
      pageEnCours: page,
      titre: t.passage.ouCommence,
    );
    if (ou != null && mounted) {
      recommencer(Borne(ou.verset, ou: '${ou.sourate}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final int? page = pageOuverte();
    if (page != null) {
      for (final int voisine in pagesVoisines(page)) {
        ref.read(pageMushafProvider(voisine));
      }
    }
    final PageMushafVM? vue = page == null
        ? null
        : ref.watch(pageMushafProvider(page)).value;
    final (:VoidCallback? suivante, :VoidCallback? precedente) = fleches(page);
    final Widget piece = CadreDuPassage(
      passage: passage,
      marque: marque,
      tenu: tenu,
      apercu: _apercu,
      ratio: ratioHauteurPageMadina15,
      titre: vue == null ? null : _nom(vue),
      onTitre: marque ? () => unawaited(_choisir(page)) : null,
      onSuivante: suivante,
      onPrecedente: precedente,
      marge: widget.marge,
      enTete: widget.enTete,
      aCote: widget.aCote,
      page: (double largeur) => _laPage(vue, largeur),
    );
    // Une page qui n'arrive pas parle a l'enseignant ; en lecture, c'est
    // l'ecran de l'eleve ou de sa famille qui donne le ton.
    final Widget dite = marque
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
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.marge),
        child: CadrePageMushaf(vue: vue, largeur: largeur - 2 * widget.marge),
      );
    }
    return SurfaceDuPassage(
      margeDesRonds: margeDesRonds(widget.marge),
      passage: passage,
      suite: suite,
      zones: _zones,
      apercu: _apercu,
      auBord: (Bout bout, int sens) => auBord(vue.numero, bout, sens),
      onChange: marque ? changer : null,
      onPose: poser,
      onMontrer: montrer,
      onTenu: tenir,
      onAnnule: annuler,
      child: Padding(
        // La place d'un doigt au bord des lignes.
        padding: EdgeInsets.symmetric(horizontal: widget.marge + AppSpacing.md),
        child: FonduAuChangement(
          cle: vue.numero,
          child: PageMadina15(
            key: _page,
            vue: vue,
            largeur: largeur - 2 * (widget.marge + AppSpacing.md),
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
