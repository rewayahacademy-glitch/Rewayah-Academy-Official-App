import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/noms_sourates.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lignes_page.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/mouvement/passage_salle.dart' show FonduAuChangement;
import '../../core/passage/passage.dart';
import '../../core/passage/reperes_livres.g.dart';
import '../../core/passage/suite_reperes.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/etat_de_page.dart';
import '../../core/widgets/skeleton.dart';
import '../livres_classe/feuilles_livre_classe.dart';
import '../livres_classe/libelles_livre_classe.dart';
import '../livres_classe/page_livre_classe.dart';
import '../tc_mushaf/police_mushaf.dart';
import 'cadre_passage.dart';
import 'mots_du_passage.dart';
import 'page_du_passage.dart';
import 'surface_passage.dart';

/// Un passage d'un de nos livres, sur ses pages : d'une ligne a l'autre dans
/// « Apprendre a lire », d'un verset a l'autre dans le juz 'Amma en grands mots,
/// d'un geste ou d'une parole a l'autre dans un livre
/// dessine (cahier par eleve, valide par le directeur le 25/12/2026).
class PassageLivre extends ConsumerStatefulWidget {
  /// Cree la piece. Sans [onPassage], on lit.
  const PassageLivre({
    required this.passage,
    this.onPassage,
    this.reglage,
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

  /// Le passage montre ; son support est un de nos livres.
  final Passage passage;

  /// Le passage que la personne vient de poser : une fois par geste, le doigt
  /// leve.
  final ValueChanged<Passage>? onPassage;

  /// La taille des lettres, et les dessins ; `null` : ceux que la personne a
  /// choisis dans ses livres. Les lignes sont les memes a tout age.
  final ReglageLivre? reglage;

  @override
  ConsumerState<PassageLivre> createState() => _EtatPassageLivre();
}

final RegExp _arabe = RegExp(r'[\u0621-\u064a]');

/// Les signes que seul le texte du Coran porte : l'alif wasla, son soukoun.
final RegExp _duCoran = RegExp(r'[\u0671\u06e1]');

/// Une page, dans la partie du livre et le fichier qui la portent.
typedef _Lue = ({VoletLivre volet, LivreLu lu, PageLue page});

class _EtatPassageLivre extends ConsumerState<PassageLivre>
    with PageDuPassage<PassageLivre> {
  ReglageLivre? _reglage;

  /// Vrai sur un ecran sombre : la page a d'autres couleurs.
  bool _sombre = false;

  /// Vrai quand la police des livres est la. Sans elle, leurs lettres sont des
  /// carres barres : ni page, ni apercu, ni couleur.
  bool _police = false;

  final GlobalKey _page = GlobalKey();

  /// Les lignes de la liste des gestes, pour savoir ou elles sont.
  late Map<String?, GlobalKey> _gestes = _lesLignes();

  Map<String?, GlobalKey> _lesLignes() => <String?, GlobalKey>{
    for (final (String? ou, int _) in suite.reperes) ou: GlobalKey(),
  };

  LivreClasse get _livre => LivreClasse.deRessource(widget.passage.support)!;

  /// Un livre dessine a un geste par page : on le marque dans la liste de ses
  /// gestes, et on lit ses pages.
  bool get _enListe => _livre.dessine && marque;

  @override
  Passage get donne => widget.passage;

  @override
  ValueChanged<Passage>? get onPassage => widget.onPassage;

  @override
  SuiteDeReperes get suite => SuiteDeReperes.de(donne.support)!;

  /// Vrai quand ce passage parle du livre ouvert ici. Ecrit pour une autre
  /// edition, plus ancienne ou plus recente, ses lignes ne sont pas celles de
  /// ces pages : aucune ne se montre.
  bool get _deCeLivre => _ecart == 0 && suite.accepte(passage);

  /// Combien d'editions separent ce passage de ce livre : plus de zero, il est
  /// plus recent que cette version de l'application.
  int get _ecart {
    final int? ici = editionDuJour(_livre);
    return ici == null ? 0 : (passage.edition ?? ici) - ici;
  }

  @override
  void initState() {
    super.initState();
    _reglage = widget.reglage;
    if (_reglage == null) unawaited(_seSouvenir());
  }

  @override
  void didUpdateWidget(PassageLivre ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.passage.support != widget.passage.support) {
      // Un autre livre : ses pages, ses gestes.
      derniere = null;
      _gestes = _lesLignes();
    }
    recevoir(ancien.passage);
    final ReglageLivre? voulu = widget.reglage;
    if (voulu == null || voulu == _reglage) return;
    // Dans une autre taille, les pages n'ont pas les memes numeros.
    _reglage = voulu;
    tournee = null;
    derniere = null;
  }

  /// La taille que la personne a choisie pour ses livres, telle que l'appareil la
  /// garde : la page n'attend pas le compte. Regarder un passage n'ecrit rien.
  Future<void> _seSouvenir() async {
    final LectureOuverte lecture = ref
        .read(carnetLectureProvider.notifier)
        .ouvrir(_livre.ressourceId);
    await lecture.surAppareil;
    final ReglageLivre? garde = ReglageLivre.depuis(lecture.lecture.mode);
    lecture.fermer();
    if (mounted) setState(() => _reglage ??= garde ?? const ReglageLivre());
  }

  // Ou l'on est ---------------------------------------------------------------

  /// La partie de [b], et le rang de sa lecon ou de son geste, depuis zero.
  (PartieLivre, int)? _place(Borne b) {
    if (_livre == LivreClasse.coran) {
      return (PartieLivre.coran, int.parse(b.ou!) - 1);
    }
    for (final PartieLivre p in _livre.parties) {
      final int i = (_livre.dessine ? codesDesPages : codesDesLecons)[p]!
          .indexOf(b.ou ?? '');
      if (i >= 0) return (p, i);
    }
    return null;
  }

  VoletLivre? _voletDe(Borne b) => _reglage
      ?.plan(_livre)
      .ouverts
      .where((VoletLivre v) => v.partie == _place(b)?.$1)
      .firstOrNull;

  @override
  int? pageDe(Borne b, Bout bout) {
    final ReglageLivre? reglage = _reglage;
    if (reglage == null) return null;
    final VoletLivre? volet = _voletDe(b);
    if (_enListe || volet == null) return reglage.plan(_livre).premier;
    final int premier = volet.etat.premier, rang = _place(b)!.$2;
    if (_livre.dessine) return premier + rang;
    final LivreLu? lu = ref.watch(livreLuProvider(volet.fichier)).value;
    if (lu == null) return null;
    bool ici(PageLue p) =>
        p.lieu.chapitre == rang + 1 &&
        p.lieu.debut <= b.rang &&
        p.lieu.fin >= b.rang;
    // Un long verset, en grands mots, va parfois sur deux pages.
    final List<PageLue> pages = lu.pages(_version);
    final int i = bout == Bout.debut
        ? pages.indexWhere(ici)
        : pages.lastIndexWhere(ici);
    return i < 0 ? premier : premier + i;
  }

  @override
  int? apres(int page) => _enListe ? null : _reglage!.plan(_livre).apres(page);

  @override
  int? avant(int page) => _enListe ? null : _reglage!.plan(_livre).avant(page);

  @override
  String nomDe(int page) => t.tc.coran.navigation.pageNumero(page: page);

  // Ce que la page montre -----------------------------------------------------

  String get _version => _reglage!.version(_livre);

  /// La page [page], si son fichier est deja lu.
  _Lue? _lue(int page) {
    final VoletLivre volet = _reglage!.plan(_livre).voletDe(page);
    final LivreLu? lu = ref.read(livreLuProvider(volet.fichier)).value;
    return lu == null
        ? null
        : (
            volet: volet,
            lu: lu,
            page: lu.page(_version, page - volet.etat.premier + 1),
          );
  }

  @override
  List<Borne>? endroitsDe(int page) => _enListe
      ? <Borne>[for (final String? ou in _gestes.keys) Borne(1, ou: ou)]
      : _zonesDe(page)?.map((ZoneDePage z) => z.borne).toList();

  /// Un petit texte, un tableau : il se prend entier.
  bool _entier(String? ou) =>
      suite.reperes.any(((String?, int) r) => r == (ou, 1));

  /// Les endroits de [page], dans ses unites ; `null` tant qu'elle n'est pas
  /// lue, vide quand il n'y a rien a marquer (l'annonce d'un chapitre).
  List<ZoneDePage>? _zonesDe(int page) {
    final _Lue? ici = _lue(page);
    if (ici == null) return null;
    if (_livre.dessine) return const <ZoneDePage>[];
    final (volet: VoletLivre volet, lu: LivreLu lu, page: PageLue lue) = ici;
    final LieuLivre l = lue.lieu;
    final String ou = lu.coran
        ? '${l.chapitre}'
        : codesDesLecons[volet.partie]![l.chapitre - 1];
    if (suite.place(Borne(1, ou: ou)) == null) return const <ZoneDePage>[];
    final PageALire lire = PageALire.de(lu, _version, lue);
    if (lire.versets.isEmpty) {
      final List<RRect> lignes = lire.lignes;
      return <ZoneDePage>[
        if (_entier(ou))
          ZoneDePage(Borne(1, ou: ou), <Rect>[
            lignes
                .map((RRect r) => r.outerRect)
                .reduce((Rect a, Rect b) => a.expandToInclude(b)),
          ], coin: lignes.first.trRadiusX)
        else
          for (final (int i, RRect r) in lignes.indexed)
            ZoneDePage(Borne(l.debut + i, ou: ou), <Rect>[
              r.outerRect,
            ], coin: r.trRadiusX),
      ];
    }
    final List<PageLue> pages = lu.pages(_version);
    final int rang = page - volet.etat.premier;
    // Un verset commence ou finit parfois sur la page d'a cote.
    bool coupe(int autre, int Function(LieuLivre l) bord, int ici) {
      final LieuLivre? la = autre < 0
          ? null
          : pages.elementAtOrNull(autre)?.lieu;
      return la != null && la.chapitre == l.chapitre && bord(la) == ici;
    }

    return <ZoneDePage>[
      for (final (int i, VersetLu v) in lire.versets.indexed)
        ZoneDePage(
          Borne(v.numero, ou: ou),
          v.bandes,
          commence: i > 0 || !coupe(rang - 1, (LieuLivre l) => l.fin, l.debut),
          finit:
              i < lire.versets.length - 1 ||
              !coupe(rang + 1, (LieuLivre l) => l.debut, l.fin),
          coin: lire.lignes.first.trRadiusX,
          fond: lu.couleursDe(sombre: _sombre)[v.couleur],
        ),
    ];
  }

  List<ZoneDePage> _zones(int page, RenderBox surface) {
    final RenderBox? posee =
        _page.currentContext?.findRenderObject() as RenderBox?;
    final List<ZoneDePage>? zones = _police ? _zonesDe(page) : null;
    if (posee == null || zones == null) return const <ZoneDePage>[];
    final double k = posee.size.width / _lue(page)!.lu.largeur;
    final Matrix4 place = posee.getTransformTo(surface)
      ..scaleByDouble(k, k, 1, 1);
    return <ZoneDePage>[
      for (final ZoneDePage z in zones)
        ZoneDePage(
          z.borne,
          <Rect>[
            for (final Rect r in z.bandes) MatrixUtils.transformRect(place, r),
          ],
          commence: z.commence,
          finit: z.finit,
          fond: z.fond,
          coin: z.coin! * k,
        ),
    ];
  }

  /// Le debut d'un endroit : les premiers mots d'un verset, ou la ligne
  /// elle-meme, telle que le livre la dessine. Un petit texte n'a que son titre.
  Widget? _apercu(
    Borne b, {
    required double taille,
    required AppColorPair fond,
  }) {
    if (_entier(b.ou)) return const SizedBox.shrink();
    if (!_police) return null;
    final int? page = toutPres(b) ?? pageDe(b, Bout.debut);
    final _Lue? ici = page == null ? null : _lue(page);
    if (ici == null) return null;
    final PageALire lire = PageALire.de(ici.lu, _version, ici.page);
    if (lire.versets.isNotEmpty) {
      final VersetLu? v = lire.versets
          .where((VersetLu v) => v.numero == b.rang)
          .firstOrNull;
      return v == null
          ? null
          : MotsDuCoran(v.mots.take(2).join(' '), taille: taille, fond: fond);
    }
    final RRect? ligne = lire.lignes.elementAtOrNull(
      b.rang - ici.page.lieu.debut,
    );
    return ligne == null
        ? null
        : _DebutDeLigne(
            livre: ici.lu,
            page: ici.page,
            ligne: ligne.outerRect,
            hauteur: MediaQuery.textScalerOf(context).scale(taille * 1.6),
          );
  }

  // L'ecran -------------------------------------------------------------------

  /// Choisir un autre endroit du livre, loin de [page].
  void _ailleurs(ReglageLivre reglage, {int? page}) => unawaited(
    FeuilleAllerALivre.ouvrir(
      context,
      livre: _livre,
      reglage: reglage,
      pageEnCours: page,
      titre: t.passage.ouCommence,
      onChoisir: _choisir,
    ),
  );

  /// Une autre lecon : le passage y recommence, a son premier endroit.
  void _choisir(int page) {
    final int? edition = editionDuJour(_livre);
    if (_livre.dessine) {
      final VoletLivre volet = _reglage!.plan(_livre).voletDe(page);
      final int rang = page - volet.etat.premier;
      return recommencer(
        Borne(1, ou: codesDesPages[volet.partie]![rang]),
        edition: edition,
      );
    }
    for (int? ici = page; ici != null; ici = apres(ici)) {
      final List<ZoneDePage>? zones = _zonesDe(ici);
      if (zones == null) return;
      final ZoneDePage? zone = zones
          .where((ZoneDePage z) => z.commence)
          .firstOrNull;
      if (zone != null) {
        return recommencer(zone.borne, page: ici, edition: edition);
      }
    }
  }

  /// Une lecon ecrite pour une autre edition du livre : une phrase, et aucune
  /// page. L'enseignant y choisit ou l'eleve a commence, sauf dans un livre plus
  /// ancien que cette lecon.
  Widget _autreEdition(ReglageLivre? reglage) {
    final bool aRecharger = _ecart > 0;
    return EtatDePage(
      icone: AppIcons.livreOuvert,
      titre: aRecharger ? t.passage.livreNouveau : t.passage.livreChange,
      detail: aRecharger
          ? t.passage.livreNouveauDetail
          : t.passage.livreChangeDetail,
      action: !marque || aRecharger || reglage == null
          ? null
          : ActionPrincipale(
              libelle: t.passage.autreEndroit,
              onPress: () => _ailleurs(reglage),
              pleineLargeur: false,
              niveau: NiveauAction.secondaire,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _sombre = AppPalette.of(context).estSombre;
    _police = ref.watch(policeMushafDisponibleProvider).value ?? false;
    final ReglageLivre? reglage = _reglage;
    if (!_deCeLivre) return _autreEdition(reglage);
    final int? page = pageOuverte();
    if (reglage != null && page != null) {
      // La page elle-meme, et celles d'a cote quand elles sont dans une autre
      // partie.
      for (final int? p in <int?>[page, avant(page), apres(page)]) {
        if (p == null) continue;
        final String fichier = reglage.plan(_livre).voletDe(p).fichier;
        ref.watch(livreLuProvider(fichier));
      }
    }
    final (:VoidCallback? suivante, :VoidCallback? precedente) = fleches(page);
    return CadreDuPassage(
      passage: passage,
      marque: marque,
      tenu: tenu,
      apercu: _livre.dessine ? null : _apercu,
      details: _details,
      ratio: _ratio,
      titre: page == null || _enListe ? null : _nom(page),
      onTitre: !marque || _enListe || page == null
          ? null
          : () => _ailleurs(reglage!, page: page),
      onSuivante: suivante,
      onPrecedente: precedente,
      marge: widget.marge,
      enTete: widget.enTete,
      aCote: widget.aCote,
      page: (double largeur) => _laPage(page, largeur),
    );
  }

  /// Une page de nos livres : 1000 sur 1700.
  static const double _ratio = 1.7;

  String _nom(int page) {
    final _Lue? ici = _lue(page);
    final String lieu = ici == null
        ? ''
        : ici.lu.coran
        ? nomDeSourate(ici.page.lieu.chapitre)
        : lieuxDeLaPage(ref, ici.volet.partie, ici.lu, _version, ici.page).last;
    return lieu.isEmpty
        ? nomDe(page)
        : t.enseignant.journee.sesEleves.pageSourate(page: page, sourate: lieu);
  }

  Widget _laPage(int? page, double largeur) {
    if (page == null) {
      // Sa partie se lit, ou elle n'est pas arrivee.
      final String? fichier = _voletDe(aMontrer.$1)?.fichier;
      return fichier != null && ref.watch(livreLuProvider(fichier)).hasError
          ? PagePasArrivee(fichier: fichier)
          : const Skeleton.texte(lignes: 15);
    }
    if (_enListe) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.marge),
        child: _surface(_lesGestes(), _zonesDesGestes),
      );
    }
    // La place d'un doigt au bord des lignes.
    final double marge = widget.marge + (marque ? AppSpacing.md : 0);
    final Widget laPage = Padding(
      padding: EdgeInsets.symmetric(horizontal: marge),
      child: SizedBox(
        key: _page,
        width: largeur - 2 * marge,
        height: (largeur - 2 * marge) * _ratio,
        child: FonduAuChangement(
          cle: page,
          child: PageLivreClasse(
            livre: _livre,
            reglage: _reglage!,
            numero: page,
          ),
        ),
      ),
    );
    return _livre.dessine
        ? laPage
        : _surface(
            laPage,
            (RenderBox surface) => _zones(page, surface),
            bord: (Bout bout, int sens) => auBord(page, bout, sens),
            margeDesRonds: margeDesRonds(widget.marge),
          );
  }

  Widget _surface(
    Widget child,
    List<ZoneDePage> Function(RenderBox surface) zones, {
    PageAuBord? Function(Bout bout, int sens)? bord,
    double margeDesRonds = 0,
  }) => SurfaceDuPassage(
    margeDesRonds: margeDesRonds,
    passage: passage,
    suite: suite,
    zones: zones,
    apercu: _livre.dessine
        ? (Borne b, {required double taille, required AppColorPair fond}) =>
              _detail(b, fond.applyTo)
        : _apercu,
    details: _details,
    auBord: bord,
    onChange: marque ? changer : null,
    onPose: poser,
    onMontrer: montrer,
    onTenu: tenir,
    onAnnule: annuler,
    child: child,
  );

  // Les gestes d'un livre dessine ---------------------------------------------

  /// Ce qui distingue les gestes qui portent le meme nom : huit pages de suite
  /// s'appellent « Debout ». Un nom porte une seule fois se suffit.
  Map<Borne, String> get _details {
    if (!_livre.dessine) return const <Borne, String>{};
    final PartieLivre partie = _livre.parties.single;
    final List<String> noms = momentsDesPages[partie]!;
    return <Borne, String>{
      for (final (int i, String ou) in codesDesPages[partie]!.indexed)
        if (noms.indexOf(noms[i]) != noms.lastIndexOf(noms[i]))
          Borne(1, ou: ou): detailsDuLivre(partie)[i],
    };
  }

  /// La parole ou la phrase d'un geste, en entier : une attestation ne se coupe
  /// pas.
  Widget _detail(Borne b, TextStyle Function(TextStyle style) couleur) {
    final (PartieLivre partie, int rang) = _place(b)!;
    final String texte = detailsDuLivre(partie)[rang];
    final TextStyle style = couleur(Theme.of(context).textTheme.bodyMedium!);
    return Text(
      texte,
      textDirection: _arabe.hasMatch(texte)
          ? TextDirection.rtl
          : TextDirection.ltr,
      textAlign: TextAlign.center,
      // Une parole du Coran garde l'ecriture du Mushaf.
      style: _duCoran.hasMatch(texte)
          ? AppTypography.arabeContenu(style)
          : style,
    );
  }

  Widget _lesGestes() {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      // La place des ronds, au bord des lignes et sous la derniere : hors de la
      // piece, le doigt ferait defiler la page.
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        SurfaceDuPassage.sousLaDerniereLigne,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final MapEntry<String?, GlobalKey> geste in _gestes.entries)
            // Chaque geste se lit seul, au lecteur d'ecran.
            Semantics(
              container: true,
              child: DecoratedBox(
                key: geste.value,
                decoration: BoxDecoration(
                  border: Border(bottom: palette.borderHairline.asBorderSide()),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppTouchTarget.standard,
                  ),
                  child: Padding(
                    // Les ronds sont aux deux bords.
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          passage.borneEnMots(Borne(1, ou: geste.key)),
                          textAlign: TextAlign.center,
                          style: palette.inkStrong.applyTo(
                            Theme.of(context).textTheme.titleSmall!,
                          ),
                        ),
                        _detail(
                          Borne(1, ou: geste.key),
                          palette.inkStrong.applyTo,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<ZoneDePage> _zonesDesGestes(RenderBox surface) => <ZoneDePage>[
    for (final MapEntry<String?, GlobalKey> geste in _gestes.entries)
      if (geste.value.currentContext?.findRenderObject()
          case final RenderBox ligne)
        ZoneDePage(Borne(1, ou: geste.key), <Rect>[
          MatrixUtils.transformRect(
            ligne.getTransformTo(surface),
            Offset.zero & ligne.size,
          ),
        ], coin: AppRadius.xs),
  ];
}

/// Le debut d'une ligne, telle que le livre la dessine : elle se lit de droite a
/// gauche.
class _DebutDeLigne extends StatelessWidget {
  const _DebutDeLigne({
    required this.livre,
    required this.page,
    required this.ligne,
    required this.hauteur,
  });

  final LivreLu livre;
  final PageLue page;
  final Rect ligne;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final double k = hauteur / ligne.height;
    return Directionality(
      // Une ligne commence a droite, quelle que soit la langue de l'ecran.
      textDirection: TextDirection.rtl,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: SizedBox(
          // Le debut d'une longue ligne suffit a la reconnaitre.
          width: math.min(ligne.width * k, hauteur * 4),
          height: hauteur,
          child: ClipRRect(
            borderRadius: AppRadius.arrondiXs,
            child: OverflowBox(
              alignment: AlignmentDirectional.topStart,
              minWidth: livre.largeur * k,
              maxWidth: livre.largeur * k,
              minHeight: livre.hauteur * k,
              maxHeight: livre.hauteur * k,
              child: Transform.translate(
                offset: Offset(livre.largeur - ligne.right, -ligne.top) * k,
                child: PagePeinte(
                  livre: livre,
                  // Les seuls mots de cette ligne : le reste n'a pas a se
                  // composer.
                  page: PageLue(
                    lieu: page.lieu,
                    ordres: <OrdreDessin>[
                      for (final OrdreDessin o in page.ordres)
                        if (o is! OrdreTexte || ligne.contains(o.ancre)) o,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
