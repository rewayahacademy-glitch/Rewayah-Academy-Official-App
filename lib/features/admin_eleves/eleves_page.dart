// La page Eleves de la direction (GESTION-ELEVES, V1-E-ELEVES-FAMILLES,
// maquette B : une liste pleine page).
//
// LOT 3 (13/12/2026, PLAN-MAITRE §2) : une liste par situation (a placer,
// demandes, bloques, en classe, en pause, partis), chacune avec son nombre ;
// la ligne montre la situation, la phrase d'etat du serveur et la ligne
// d'identite (age, langue en toutes lettres, pays) ; toucher une ligne ouvre
// le volet d'apercu (`volet_eleve.dart`), qui mene au dossier. La recherche
// porte sur le nom, le matricule, l'e-mail et le telephone (serveur).
//
// Ce que l'ecran fait : les vues par phase (le serveur calcule la phase et les
// signaux, l'ecran ne devine rien), les filtres en menus sur la ligne du titre
// (classe, paiement, famille), la marque de famille sur chaque ligne, le
// regroupement « par famille » repliable, la recherche faite par le serveur et
// la suite par curseur. Les cinq etats : chargement (squelette), contenu,
// vide, erreur (avec « Reessayer »), hors ligne (bandeau de la page).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/service_comptes.dart' show CompteAdmin;
import '../../core/admin/service_groupes.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/domain/enums.dart';
import '../../core/gestion_eleves/derniere_lecture.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_compteurs.dart';
import '../../core/gestion_eleves/port_eleves.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_comptes/gestes_compte.dart'
    show
        BarreSuppressionComptes,
        BilanSuppression,
        VueBilanSuppression,
        plafondSuppressionComptes,
        supprimerComptes;
import '../admin_familles/familles_donnees.dart';
import '../foyer/photo_eleve.dart';
import '../suivi_foyer/filtres_historique.dart' show dateCourte;
import 'libelles_eleves.dart';
import 'noms_a_verifier_ui.dart';
import 'suppression_compte.dart';
import 'volet_eleve.dart';

/// Ce que la liste demande au serveur. Deux requetes egales partagent la meme
/// lecture ; la suite par curseur repart de zero quand elle change.
@immutable
class RequeteEleves {
  /// Cree une requete.
  const RequeteEleves({
    required this.vue,
    this.recherche = '',
    this.classe,
    this.foyer,
    this.signal,
    this.tri = TriEleves.nom,
    this.mesDossiers = false,
    this.fuseauAConfirmer = false,
  });

  /// Seulement les familles que je suis (« Mes dossiers »).
  final bool mesDossiers;

  /// Seulement les familles dont le fuseau est a confirmer (ligne 73).
  final bool fuseauAConfirmer;

  /// La vue (la situation).
  final VueEleves vue;

  /// Le texte cherche ; vide : aucune recherche.
  final String recherche;

  /// La classe retenue.
  final String? classe;

  /// La famille retenue.
  final String? foyer;

  /// Le signal retenu (`paiement_retard`).
  final String? signal;

  /// Le tri.
  final TriEleves tri;

  /// Le filtre du port.
  FiltreEleves get filtre => FiltreEleves(
    classe: classe,
    foyer: foyer,
    signal: signal,
    mesDossiers: mesDossiers,
    fuseauAConfirmer: fuseauAConfirmer,
  );

  /// Vrai si un filtre ou une recherche reduit la liste.
  bool get reduit =>
      recherche.isNotEmpty ||
      classe != null ||
      foyer != null ||
      signal != null ||
      mesDossiers ||
      fuseauAConfirmer;

  @override
  bool operator ==(Object other) =>
      other is RequeteEleves &&
      other.vue == vue &&
      other.recherche == recherche &&
      other.classe == classe &&
      other.foyer == foyer &&
      other.signal == signal &&
      other.tri == tri &&
      other.mesDossiers == mesDossiers &&
      other.fuseauAConfirmer == fuseauAConfirmer;

  @override
  int get hashCode => Object.hash(
    vue,
    recherche,
    classe,
    foyer,
    signal,
    tri,
    mesDossiers,
    fuseauAConfirmer,
  );
}

/// La premiere page de la requete. Pas de relance automatique : un echec se
/// dit, avec « Reessayer ».
final FutureProviderFamily<PageCurseur<LigneEleve>, RequeteEleves>
elevesPremierePageProvider = FutureProvider.autoDispose
    .family<PageCurseur<LigneEleve>, RequeteEleves>(
      (Ref ref, RequeteEleves r) => ref
          .watch(portElevesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            filtre: r.filtre,
            tri: r.tri,
          ),
      retry: (int _, Object _) => null,
    );

/// La page Eleves.
class ElevesPage extends ConsumerStatefulWidget {
  /// Cree la page ; [vueInitiale] vient de `?vue=` dans l'adresse.
  const ElevesPage({
    this.vueInitiale,
    this.rechercheInitiale = '',
    this.voletInitial,
    super.key,
  });

  /// L'eleve dont le volet d'apercu s'ouvre (`?volet=` dans l'adresse), s'il
  /// est dans la premiere page lue.
  final String? voletInitial;

  /// La vue ouverte, ou « Tous ».
  final VueEleves? vueInitiale;

  /// Le texte cherche a l'ouverture (`?q=` : un matricule venu de la
  /// recherche, par exemple).
  final String rechercheInitiale;

  /// Une valeur d'adresse (`sans_classe`) vers la vue, nulle si inconnue.
  static VueEleves? vueDeAdresse(String? valeur) {
    for (final VueEleves v in VueEleves.values) {
      if (v.valeurSql == valeur) return v;
    }
    return null;
  }

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('eleves-page');

  /// La barre de la selection groupee.
  static const Key cleBarreSelection = ValueKey<String>(
    'eleves-barre-selection',
  );

  /// Le bouton « Supprimer » de la selection groupee.
  static const Key cleSupprimerSelection = ValueKey<String>(
    'eleves-supprimer-selection',
  );

  /// La cle d'une ligne d'eleve.
  static Key cleLigne(String id) => ValueKey<String>('eleve-$id');

  /// La cle de la case « Par famille ».
  static const Key cleParFamille = ValueKey<String>('eleves-par-famille');

  /// La cle du lien « Voir la suite ».
  static const Key cleSuite = ValueKey<String>('eleves-suite');

  /// La cle du filtre « Mes dossiers ».
  static const Key cleMesDossiers = ValueKey<String>('eleves-mes-dossiers');

  /// La cle du filtre « Fuseau a confirmer ».
  static const Key cleFuseau = ValueKey<String>('eleves-fuseau');

  /// Les onglets, dans l'ordre du plan maitre : d'abord ce qui demande un
  /// geste. « Sans classe » ne garde que les anciennes adresses.
  static const List<VueEleves> onglets = <VueEleves>[
    VueEleves.tous,
    VueEleves.aPlacer,
    VueEleves.demandes,
    VueEleves.suspendus,
    VueEleves.enClasse,
    VueEleves.enPause,
    VueEleves.partis,
  ];

  /// La cle d'une famille repliable.
  static Key cleGroupe(String foyer) =>
      ValueKey<String>('eleves-groupe-$foyer');

  @override
  ConsumerState<ElevesPage> createState() => _ElevesPageState();
}

class _ElevesPageState extends ConsumerState<ElevesPage> {
  late VueEleves _vue = widget.vueInitiale ?? VueEleves.tous;
  late String _recherche = widget.rechercheInitiale.trim().length >= 2
      ? widget.rechercheInitiale.trim()
      : '';
  BilanSuppression? _bilan;
  bool _suppressionEnCours = false;

  /// Les eleves coches pour une suppression groupee (la case n'existe que
  /// parce que l'operation est reelle : LISTES-1).
  final Map<String, LigneEleve> _choisis = <String, LigneEleve>{};
  String? _classe;
  String? _foyer;
  String? _signal;
  bool _mesDossiers = false;
  bool _fuseau = false;
  late String? _voletInitial = widget.voletInitial;
  bool _parFamille = false;

  /// La vue « Noms a verifier » (V1-BRANCHER-NOMS) : exactement les lignes de
  /// `noms_a_verifier` pour les eleves, a la place de la liste.
  bool _nomsVue = false;
  late final TextEditingController _saisie = TextEditingController(
    text: widget.rechercheInitiale,
  );
  Timer? _attente;

  /// La derniere liste lue : elle reste affichee pendant qu'une recherche ou un
  /// filtre recharge (le champ de recherche n'est jamais detruit).
  final DerniereLecture<PageCurseur<LigneEleve>> _lecture =
      DerniereLecture<PageCurseur<LigneEleve>>();

  /// Le champ de recherche garde son etat et son focus, ou qu'il soit pose.
  final GlobalKey _cleChampRecherche = GlobalKey();

  // La suite par curseur de la requete en cours.
  RequeteEleves? _suiteDe;
  List<LigneEleve> _suite = <LigneEleve>[];
  String? _curseur;
  bool _suiteEnCours = false;
  bool _suiteEchec = false;

  @override
  void dispose() {
    _attente?.cancel();
    _saisie.dispose();
    super.dispose();
  }

  RequeteEleves get _requete => RequeteEleves(
    vue: _vue,
    recherche: _recherche,
    classe: _classe,
    foyer: _foyer,
    signal: _signal,
    tri: _parFamille ? TriEleves.famille : TriEleves.nom,
    mesDossiers: _mesDossiers,
    fuseauAConfirmer: _fuseau,
  );

  void _chercher(String texte) {
    _attente?.cancel();
    _attente = Timer(AppMouvement.delaiRecherche, () {
      final String q = texte.trim();
      final String applique = q.length >= 2 ? q : '';
      if (mounted && applique != _recherche) {
        setState(() => _recherche = applique);
      }
    });
  }

  void _toutEffacer() {
    _attente?.cancel();
    _saisie.clear();
    setState(() {
      _recherche = '';
      _classe = null;
      _foyer = null;
      _signal = null;
      _mesDossiers = false;
      _fuseau = false;
    });
  }

  Future<void> _supprimer(LigneEleve e, RequeteEleves requete) async {
    if (_suppressionEnCours) return;
    final BilanSuppression? bilan = await supprimerUnCompte(
      context,
      ref,
      compteASupprimer(
        profilId: e.id,
        identifiant: e.matricule,
        prenom: e.prenom,
        nom: e.nom,
        role: AppRole.student,
      ),
      onDebut: () => setState(() {
        _suppressionEnCours = true;
        _bilan = null;
      }),
    );
    if (bilan == null || !mounted) return;
    ref.invalidate(elevesPremierePageProvider(requete));
    setState(() {
      _suppressionEnCours = false;
      _bilan = bilan;
      _suite = <LigneEleve>[];
      _curseur = null;
    });
  }

  CompteAdmin _compteDe(LigneEleve e) => compteASupprimer(
    profilId: e.id,
    identifiant: e.matricule,
    prenom: e.prenom,
    nom: e.nom,
    role: AppRole.student,
  );

  /// Supprime les eleves coches : le meme geste, la meme confirmation et la
  /// meme double verification que la suppression d'un seul compte.
  Future<void> _supprimerSelection(RequeteEleves requete) async {
    if (_suppressionEnCours || _choisis.isEmpty) return;
    final BilanSuppression? bilan = await supprimerComptes(
      context,
      ref,
      <CompteAdmin>[for (final LigneEleve e in _choisis.values) _compteDe(e)],
      onDebut: () => setState(() {
        _suppressionEnCours = true;
        _bilan = null;
      }),
    );
    if (bilan == null || !mounted) return;
    ref.invalidate(elevesPremierePageProvider(requete));
    setState(() {
      _suppressionEnCours = false;
      _bilan = bilan;
      // Rien n'est parti (hors connexion avant l'envoi) : la selection reste.
      if (!bilan.avantEnvoi) _choisis.clear();
      _suite = <LigneEleve>[];
      _curseur = null;
    });
  }

  /// Une ligne ouvre son volet d'apercu (CONTRAT-COMPORTEMENT §3) ; le
  /// volet mene au dossier par « Ouvrir le dossier ».
  void _ouvrir(LigneEleve e) => unawaited(ouvrirVoletEleve(context, e));

  void _ouvrirFamille(MarqueFamille m) =>
      context.push(RoutesGestionEleves.famillePour(m.id));

  Future<void> _chargerSuite(RequeteEleves requete, String curseur) async {
    setState(() {
      _suiteEnCours = true;
      _suiteEchec = false;
    });
    try {
      final PageCurseur<LigneEleve> page = await ref
          .read(portElevesProvider)
          .lister(
            requete.vue,
            recherche: requete.recherche.isEmpty ? null : requete.recherche,
            filtre: requete.filtre,
            tri: requete.tri,
            curseur: curseur,
          );
      if (!mounted || _suiteDe != requete) return;
      setState(() {
        _suite = <LigneEleve>[..._suite, ...page.lignes];
        _curseur = page.suivant;
        _suiteEnCours = false;
      });
    } on Object {
      if (!mounted || _suiteDe != requete) return;
      setState(() {
        _suiteEnCours = false;
        _suiteEchec = true;
      });
    }
  }

  String _libelleVue(VueEleves v) => switch (v) {
    VueEleves.tous => t.ge.eleves.vue.tous,
    VueEleves.sansClasse => t.ge.eleves.vue.sansClasse,
    VueEleves.aPlacer => t.ge.eleves.vue.aPlacer,
    VueEleves.demandes => t.ge.eleves.vue.demandes,
    VueEleves.enClasse => t.ge.eleves.vue.enClasse,
    VueEleves.enPause => t.ge.eleves.vue.enPause,
    VueEleves.suspendus => t.ge.eleves.vue.suspendus,
    VueEleves.partis => t.ge.eleves.vue.partis,
  };

  @override
  Widget build(BuildContext context) {
    if (_nomsVue) return _pageNoms();
    final RequeteEleves requete = _requete;
    if (_suiteDe != requete) {
      // Un autre tri garde la selection ; une autre liste la vide.
      final RequeteEleves? avant = _suiteDe;
      if (avant == null ||
          avant.vue != requete.vue ||
          avant.recherche != requete.recherche ||
          avant.classe != requete.classe ||
          avant.foyer != requete.foyer ||
          avant.signal != requete.signal ||
          avant.mesDossiers != requete.mesDossiers ||
          avant.fuseauAConfirmer != requete.fuseauAConfirmer) {
        _choisis.clear();
      }
      _suiteDe = requete;
      _suite = <LigneEleve>[];
      _curseur = null;
      _suiteEnCours = false;
      _suiteEchec = false;
    }
    final AsyncValue<PageCurseur<LigneEleve>> premiere = _lecture.lire(
      ref.watch(elevesPremierePageProvider(requete)),
    );
    final Widget barre = BarreRechargement(actif: _lecture.recharge);
    final bool bureau = DataCollection.enTableau(context);
    final Widget menus = _menus();
    final Widget bloc = BlocAsynchrone<PageCurseur<LigneEleve>>(
      valeur: premiere,
      squelette: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints c) {
          final double pas =
              AppMetriques.of(context).cibleTactile + AppSpacing.sm;
          final int n = c.hasBoundedHeight
              ? (c.maxHeight / pas).floor().clamp(2, 12)
              : 8;
          return Skeleton.tableDense(lignes: n);
        },
      ),
      titreEchec: t.ge.eleves.erreur,
      onReessayer: () => ref.invalidate(elevesPremierePageProvider(requete)),
      construire: (PageCurseur<LigneEleve> page) =>
          _corps(page, requete, bureau, menus),
    );
    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.elevesFamilles,
        chemin: RoutesGestionEleves.eleves,
      ),
      key: ElevesPage.clePage,
      titre: t.ge.eleves.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      // Les filtres sont sur la ligne du titre (directeur, 28/11/2026).
      actionsEntete: <Widget>[
        if (bureau) ...<Widget>[menus],
      ],
      // Le tableau porte son propre defilement (la tete de la page avec lui) ;
      // le regroupement par famille, lui, defile avec la page : une seule
      // barre de defilement par ecran.
      defilante: _parFamille,
      child: _parFamille
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[barre, bloc],
            )
          : ColonneCorps(
              children: <Widget>[
                barre,
                Expanded(child: bloc),
              ],
            ),
    );
  }

  Widget _filtreNoms() => FiltreNomsAVerifier(
    role: roleNomEleve,
    retenu: _nomsVue,
    onPress: () => setState(() => _nomsVue = !_nomsVue),
  );

  /// La vue des noms a verifier : la meme page, la meme coque, la liste est
  /// celle de `noms_a_verifier`.
  Widget _pageNoms() => PageShell(
    entete: const SousNavigationDuDomaine(
      domaine: AdminDomaine.elevesFamilles,
      chemin: RoutesGestionEleves.eleves,
    ),
    key: ElevesPage.clePage,
    titre: t.ge.eleves.titre,
    teteAvecLaListe: true,
    listeBureau: true,
    defilante: false,
    child: ColonneCorps(
      children: <Widget>[
        Expanded(
          child: VueNomsAVerifier(role: roleNomEleve, tete: _filtreNoms()),
        ),
      ],
    ),
  );

  /// Les trois menus : classe, paiement, famille.
  Widget _menus() {
    final List<GroupeAdmin> classes =
        ref.watch(groupesProvider).value ?? const <GroupeAdmin>[];
    final List<FamilleChoix> familles =
        ref.watch(famillesChoixProvider).value ?? const <FamilleChoix>[];
    final List<Widget> menus = <Widget>[
      if (classes.isNotEmpty || _classe != null)
        MenuFiltre<String>(
          key: const ValueKey<String>('eleves-filtre-classe'),
          libelle: t.ge.eleves.filtre.classe,
          valeur: _classe,
          onChoix: (String? v) => setState(() => _classe = v),
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: null,
              libelle: t.ge.eleves.filtre.classeToutes,
            ),
            for (final GroupeAdmin g in classes)
              EntreeFiltre<String>(valeur: g.id, libelle: g.libelle),
          ],
        ),
      MenuFiltre<String>(
        key: const ValueKey<String>('eleves-filtre-paiement'),
        libelle: t.ge.eleves.filtre.paiement,
        valeur: _signal,
        onChoix: (String? v) => setState(() => _signal = v),
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(
            valeur: null,
            libelle: t.ge.eleves.filtre.paiementTous,
          ),
          EntreeFiltre<String>(
            valeur: 'paiement_retard',
            libelle: t.ge.eleves.filtre.paiementRetard,
          ),
        ],
      ),
      // Le suivi (ligne 80) : absences repetees, seances a rattraper. Le
      // serveur ne filtre qu'un signal a la fois : le menu partage la valeur
      // du filtre de paiement.
      MenuFiltre<String>(
        key: const ValueKey<String>('eleves-filtre-suivi'),
        libelle: t.ge.eleves.filtre.suivi,
        valeur: _signal == 'paiement_retard' ? null : _signal,
        onChoix: (String? v) => setState(() => _signal = v),
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(
            valeur: null,
            libelle: t.ge.eleves.filtre.suiviTous,
          ),
          for (final SignalEleve s in const <SignalEleve>[
            SignalEleve.absencesRepetees,
            SignalEleve.seanceARattraper,
          ])
            EntreeFiltre<String>(valeur: s.code, libelle: libelleSignal(s)),
        ],
      ),
      if (familles.isNotEmpty || _foyer != null)
        MenuFiltre<String>(
          key: const ValueKey<String>('eleves-filtre-famille'),
          libelle: t.ge.eleves.filtre.famille,
          valeur: _foyer,
          onChoix: (String? v) => setState(() => _foyer = v),
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: null,
              libelle: t.ge.eleves.filtre.familleToutes,
            ),
            for (final FamilleChoix f in familles)
              EntreeFiltre<String>(valeur: f.id, libelle: f.nom),
          ],
        ),
    ];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: menus,
    );
  }

  Widget _parFamilleFiltre() => FilterPill(
    key: ElevesPage.cleParFamille,
    libelle: t.ge.eleves.parFamille,
    retenue: _parFamille,
    onPress: () => setState(() => _parFamille = !_parFamille),
  );

  Widget _champRecherche() => KeyedSubtree(
    key: _cleChampRecherche,
    child: ChampRecherche(
      cleChamp: const ValueKey<String>('eleves-recherche'),
      cleEffacer: const ValueKey<String>('eleves-recherche-effacer'),
      controleur: _saisie,
      libelle: t.ge.eleves.recherche,
      aide: t.ge.eleves.rechercheAide,
      onChange: _chercher,
      onValider: (String s) {
        _attente?.cancel();
        final String q = s.trim();
        setState(() => _recherche = q.length >= 2 ? q : '');
      },
    ),
  );

  Widget _commandes(RequeteEleves requete, bool bureau, Widget menus) {
    final Widget vues = SelecteurSection<VueEleves>(
      key: const ValueKey<String>('eleves-vues'),
      libelle: t.ge.eleves.vues,
      valeur: _vue,
      onChange: (VueEleves v) => setState(() => _vue = v),
      sections: <Segment<VueEleves>>[
        for (final VueEleves v in <VueEleves>[
          ...ElevesPage.onglets,
          if (_vue == VueEleves.sansClasse) VueEleves.sansClasse,
        ])
          Segment<VueEleves>(
            valeur: v,
            // « En pause ou vacances » est lu en entier ; l'onglet dit
            // « En pause » pour que les sept situations tiennent en ligne a
            // 1280.
            libelle: v == VueEleves.enPause
                ? t.ge.eleves.phase.enPause
                : _libelleVue(v),
            libelleLu: v == VueEleves.enPause ? _libelleVue(v) : null,
            compteur: _nombre(v),
          ),
      ],
    );
    final Widget recherche = _champRecherche();
    final Widget parFamille = _parFamilleFiltre();
    final List<Widget> pastilles = <Widget>[
      _filtreNoms(),
      FilterPill(
        key: ElevesPage.cleMesDossiers,
        libelle: t.ge.eleves.filtre.mesDossiers,
        retenue: _mesDossiers,
        onPress: () => setState(() => _mesDossiers = !_mesDossiers),
      ),
      FilterPill(
        key: ElevesPage.cleFuseau,
        libelle: t.ge.eleves.filtre.fuseau,
        retenue: _fuseau,
        onPress: () => setState(() => _fuseau = !_fuseau),
      ),
    ];
    if (bureau) {
      // La ligne du titre ne garde que les menus (avec la recherche, la coque
      // ecrasait le titre a 1280 et debordait a 1440) ; la recherche et
      // « Par famille » partagent la rangee des vues.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // LOT 3 : les sept situations ont leur rangee, leurs nombres
          // visibles (a cote de la recherche, elles se repliaient en menu).
          vues,
          Ecart.vMd,
          Row(
            children: <Widget>[
              SizedBox(width: _largeurRecherche, child: recherche),
              Ecart.hMd,
              Expanded(
                child: RangeeFiltres(
                  replier: false,
                  filtres: <Widget>[parFamille, ...pastilles],
                ),
              ),
            ],
          ),
          Ecart.vMd,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        vues,
        Ecart.vMd,
        recherche,
        Ecart.vSm,
        RangeeFiltres(
          replier: false,
          filtres: <Widget>[parFamille, ...pastilles, ..._puces(menus)],
        ),
        Ecart.vMd,
      ],
    );
  }

  /// Le nombre d'eleves d'une situation, lu dans les compteurs de la barre
  /// (le meme appel, hors comptes de test) : l'onglet et la barre disent le
  /// meme nombre.
  int? _nombre(VueEleves v) {
    final SituationsEleves? s = ref
        .watch(compteursGestionProvider)
        .value
        ?.situations;
    if (s == null) return null;
    return switch (v) {
      VueEleves.tous => s.tous,
      VueEleves.aPlacer => s.aPlacer,
      VueEleves.demandes => s.demandes,
      VueEleves.suspendus => s.bloques,
      VueEleves.enClasse => s.enClasse,
      VueEleves.enPause => s.enPause,
      VueEleves.partis => s.partis,
      VueEleves.sansClasse =>
        s.aPlacer == null ? null : s.aPlacer! + (s.demandes ?? 0),
    };
  }

  /// Sur telephone, les menus passent dans la rangee de filtres : on reprend
  /// les enfants du `Wrap`.
  List<Widget> _puces(Widget menus) =>
      menus is Wrap ? menus.children : <Widget>[menus];

  Widget _corps(
    PageCurseur<LigneEleve> page,
    RequeteEleves requete,
    bool bureau,
    Widget menus,
  ) {
    // Pendant le rechargement, la page affichee est celle d'avant : son curseur
    // n'est pas celui de la nouvelle requete.
    if (!_lecture.recharge) {
      _curseur ??= _suite.isEmpty ? page.suivant : _curseur;
    }
    final List<LigneEleve> lignes = <LigneEleve>[...page.lignes, ..._suite];
    // `?volet=` : le volet de cet eleve s'ouvre une fois, s'il est lu.
    final String? voletId = _voletInitial;
    if (voletId != null && !_lecture.recharge) {
      _voletInitial = null;
      for (final LigneEleve e in lignes) {
        if (e.id == voletId) {
          WidgetsBinding.instance.addPostFrameCallback((Duration _) {
            if (mounted) _ouvrir(e);
          });
          break;
        }
      }
    }
    final Widget commandes = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_choisis.isNotEmpty && !_parFamille) ...<Widget>[
          BarreSuppressionComptes(
            cleBarre: ElevesPage.cleBarreSelection,
            cleSupprimer: ElevesPage.cleSupprimerSelection,
            nombre: _choisis.length,
            surLaPage: lignes
                .where((LigneEleve e) => _choisis.containsKey(e.id))
                .length,
            enCours: _suppressionEnCours,
            onRelacher: () => setState(_choisis.clear),
            onSupprimer: () => unawaited(_supprimerSelection(requete)),
          ),
          if (_choisis.length > plafondSuppressionComptes) ...<Widget>[
            Ecart.vSm,
            Text(
              t.admin.comptes.retrait.tropGrand(
                n: '$plafondSuppressionComptes',
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          Ecart.vMd,
        ],
        if (_bilan case final BilanSuppression bilan) ...<Widget>[
          VueBilanSuppression(
            bilan: bilan,
            onFermer: () => setState(() => _bilan = null),
          ),
          Ecart.vMd,
        ],
        _commandes(requete, bureau, menus),
      ],
    );

    if (lignes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          commandes,
          if (requete.reduit)
            EmptyState(
              key: const ValueKey<String>('eleves-vide-recherche'),
              message: t.ge.eleves.videRecherche,
              invitation: t.ge.eleves.videRechercheDetail,
              libelleAction: t.ge.eleves.effacerFiltres,
              onAction: _toutEffacer,
              registre: RegistreVide.actionnable,
              icone: AppIcons.rienAAfficher,
            )
          else
            EmptyState(
              key: const ValueKey<String>('eleves-vide'),
              message: t.ge.eleves.vide,
              invitation: t.ge.eleves.videDetail,
              registre: RegistreVide.subi,
              icone: AppIcons.rienAAfficher,
            ),
        ],
      );
    }

    final Widget pied = _pied(lignes.length, page.total, requete);
    final Map<String, LigneNomAVerifier> noms =
        ref.watch(nomsAVerifierParIdProvider).value ??
        const <String, LigneNomAVerifier>{};
    if (_parFamille) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[commandes, _groupes(lignes, noms), Ecart.vMd, pied],
      );
    }
    return DataCollection<LigneEleve>(
      key: ValueKey<String>('eleves-table-${requete.hashCode}'),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      lignes: lignes,
      cle: (LigneEleve e) => ElevesPage.cleLigne(e.id),
      colonnes: _colonnes(noms),
      onSelectionner: _ouvrir,
      // La suppression groupee : une case par ligne, « Cocher la page » =
      // la page lue seulement.
      selection: SelectionCollection<LigneEleve>(
        estCochee: (LigneEleve e) => _choisis.containsKey(e.id),
        onBasculer: (LigneEleve e) => setState(() {
          _bilan = null;
          if (_choisis.remove(e.id) == null) _choisis[e.id] = e;
        }),
        onBasculerPage: (bool cocher) => setState(() {
          _bilan = null;
          for (final LigneEleve e in lignes) {
            if (cocher) {
              _choisis[e.id] = e;
            } else {
              _choisis.remove(e.id);
            }
          }
        }),
        libelleLigne: (LigneEleve e) => nomComplet(e.prenom, e.nom),
      ),
      // « Supprimer ce compte » : le geste de l'ancienne page Comptes, avec
      // sa confirmation et sa double verification.
      actionsLigne: (BuildContext _, LigneEleve e) => MenuActions(
        points: true,
        objet: nomComplet(e.prenom, e.nom),
        actions: <EntreeAction>[
          entreeSupprimerCompte(() => unawaited(_supprimer(e, requete))),
        ],
      ),
      piedDePage: pied,
    );
  }

  Widget _pied(int affichees, int total, RequeteEleves requete) {
    final String? curseur = _curseur;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.ge.eleves.position(n: affichees, total: '$total'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (_suiteEchec) ...<Widget>[
            Ecart.vSm,
            Text(
              t.ge.eleves.suiteErreur,
              style: AppPalette.of(context).inkAlert
                  .applyTo(Theme.of(context).textTheme.bodyMedium!),
            ),
          ],
          if (curseur != null && !_suiteEnCours) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: ElevesPage.cleSuite,
              libelle: t.ge.eleves.suite,
              onPress: () => _chargerSuite(requete, curseur),
            ),
          ],
        ],
      ),
    );
  }

  /// La largeur de la recherche quand elle partage la rangee des vues.
  static const double _largeurRecherche = 280;

  List<ColonneDonnees<LigneEleve>> _colonnes(
    Map<String, LigneNomAVerifier> noms,
  ) => <ColonneDonnees<LigneEleve>>[
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.eleve,
      role: RoleColonne.identifiante,
      flex: 3,
      texte: (LigneEleve e) => nomComplet(e.prenom, e.nom),
      // Au bureau : le cercle (la photo de la personne) puis le nom.
      rendu: DataCollection.enTableau(context)
          ? (BuildContext _, LigneEleve e) => AvatarNom.enLigne(
              prenom: e.prenom,
              avatar: PhotoEleve(
                prenom: e.prenom,
                cleAvatar: null,
                personneId: e.id,
                diametre: AppAvatar.petit,
              ),
              nom: nomComplet(e.prenom, e.nom),
              role: ligneIdentite(e),
              diametre: AppAvatar.petit,
            )
          : null,
      portrait: DataCollection.enTableau(context)
          ? null
          : (BuildContext _, LigneEleve e) => PhotoEleve(
              prenom: e.prenom,
              cleAvatar: null,
              personneId: e.id,
              diametre: AppAvatar.petit,
            ),
    ),
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.famille,
      role: RoleColonne.aPart,
      flex: 3,
      texte: (LigneEleve e) => e.famille == null
          ? ''
          : t.ge.eleves.marque(nom: e.famille!.nom, n: '${e.famille!.membres}'),
      rendu: (BuildContext _, LigneEleve e) {
        final MarqueFamille? m = e.famille;
        if (m == null) return Text(t.ge.eleves.sansFamille);
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: MarqueFamilleChip(
            marque: m,
            onOuvrir: () => _ouvrirFamille(m),
          ),
        );
      },
    ),
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.classe,
      flex: 2,
      // Sans classe : la phrase d'etat de la colonne Situation le dit deja.
      // Au telephone, la phrase d'etat dit deja la classe : pas de redite.
      texte: (LigneEleve e) =>
          DataCollection.enTableau(context) ? e.classe?.libelle ?? '' : '',
    ),
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.situation,
      role: RoleColonne.aPart,
      flex: 4,
      texte: (LigneEleve e) => <String>[
        libelleSituation(situationDe(e)),
        phraseEtat(e.etat, phase: e.phase, classe: e.classe?.libelle),
        ...e.signaux.map(libelleSignal),
        if (noms.containsKey(e.id)) t.nomsDoubles.verif.pastille,
      ].join(', '),
      rendu: (BuildContext _, LigneEleve e) =>
          _EtatLigne(eleve: e, nom: noms[e.id], classeColonne: true),
    ),
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.entree,
      tabulaire: true,
      ligneDense: false,
      texte: (LigneEleve e) => e.entreLe == null ? '' : dateCourte(e.entreLe!),
    ),
  ];

  /// Le regroupement « par famille » : une carte par famille, ses eleves en
  /// dessous. Le serveur trie par titulaire (`tri=famille`) : les membres
  /// d'une famille se suivent.
  Widget _groupes(
    List<LigneEleve> lignes,
    Map<String, LigneNomAVerifier> noms,
  ) {
    final List<(MarqueFamille?, List<LigneEleve>)> groupes =
        <(MarqueFamille?, List<LigneEleve>)>[];
    for (final LigneEleve e in lignes) {
      if (groupes.isNotEmpty && groupes.last.$1?.id == e.famille?.id) {
        groupes.last.$2.add(e);
      } else {
        groupes.add((e.famille, <LigneEleve>[e]));
      }
    }
    return _GrilleFamilles(
      cartes: <Widget>[
        for (final (MarqueFamille?, List<LigneEleve>) g in groupes)
          _CarteFamille(
            key: ElevesPage.cleGroupe(g.$1?.id ?? 'sans'),
            marque: g.$1,
            eleves: g.$2,
            noms: noms,
            onOuvrir: _ouvrir,
            onOuvrirFamille: _ouvrirFamille,
          ),
      ],
    );
  }
}

/// Les cartes de famille en grille a hauteur libre : une colonne au
/// telephone, deux vers 1280, trois quand la place le permet. La page defile,
/// la grille n'a aucune hauteur fixe.
class _GrilleFamilles extends StatelessWidget {
  const _GrilleFamilles({required this.cartes});

  final List<Widget> cartes;

  /// La largeur minimale d'une carte pour qu'un nom et son etat tiennent.
  static const double _largeurCarte = 420;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final int colonnes = c.maxWidth.isFinite
          ? ((c.maxWidth + AppSpacing.lg) / (_largeurCarte + AppSpacing.lg))
                .floor()
                .clamp(1, 3)
          : 1;
      final List<Widget> rangees = <Widget>[];
      for (int i = 0; i < cartes.length; i += colonnes) {
        rangees.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.lg,
            children: <Widget>[
              for (int j = i; j < i + colonnes; j++)
                Expanded(
                  child: j < cartes.length
                      ? cartes[j]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        );
      }
      return PileCartes(children: rangees);
    },
  );
}

/// La situation d'une ligne (tableau et liste du telephone), la classe (carte
/// d'une famille), les signaux (deux au plus, puis « +n »), puis la phrase
/// d'etat du serveur (LOT 3, ligne 16), qui dit la phase : elle n'est plus
/// une pastille. Un signal qui reprend le mot de la phase n'est pas redit.
class _EtatLigne extends StatelessWidget {
  const _EtatLigne({
    required this.eleve,
    this.nom,
    this.avecClasse = false,
    this.classeColonne = false,
  });

  final LigneEleve eleve;

  /// Ce que `noms_a_verifier` dit de l'eleve, quand son nom est a verifier.
  final LigneNomAVerifier? nom;

  /// Vrai : la classe est dite dans la ligne (la carte d'une famille).
  final bool avecClasse;

  /// Vrai : la classe a sa propre colonne (le tableau et la liste du
  /// telephone), la phase « En classe » ou « Sans classe » n'est pas redite.
  final bool classeColonne;

  @override
  Widget build(BuildContext context) {
    final String? classe = avecClasse ? eleve.classe?.libelle : null;
    final String phase = libellePhase(eleve.phase);
    final List<SignalEleve> signaux = eleve.signaux
        .where((SignalEleve s) => libelleSignal(s) != phase)
        .toList();
    final int places = nom == null ? 1 : 0;
    final SituationEleve situation = situationDe(eleve);
    final Widget pastilles = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        // La situation (ligne 21) : la liste ou l'eleve se trouve.
        if (classeColonne)
          StatusPill(
            libelle: libelleSituation(situation),
            ton: tonSituation(situation),
          ),
        if (classe != null) StatusPill(libelle: classe, ton: TonEtat.neutre),
        // La phase n'est plus une pastille : la phrase d'etat la dit.
        if (nom case final LigneNomAVerifier n) PastilleNomAVerifier(ligne: n),
        for (final SignalEleve s in signaux.take(places))
          StatusPill(libelle: libelleSignal(s), ton: tonSignal(s)),
        if (signaux.length > places)
          Text(
            t.ge.eleves.plusSignaux(n: '${signaux.length - places}'),
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    );
    // La phrase d'etat du serveur, la meme que dans le volet et le dossier
    // (ligne 16) ; la classe, ecrite dans sa colonne, n'y est pas repetee.
    final String? phrase = classeColonne && DataCollection.enTableau(context)
        ? phraseEtatLigne(eleve)
        : phraseEtat(
            eleve.etat,
            phase: eleve.phase,
            classe: eleve.classe?.libelle,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        pastilles,
        if (phrase != null) ...<Widget>[
          Ecart.vXs,
          Text(phrase, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// Une famille et ses eleves, en une carte : l'en-tete donne le nom et le
/// nombre d'eleves de la page, et c'est le seul lien vers la page Famille ;
/// chaque ligne d'eleve ouvre son dossier. Une famille absente (`marque`
/// nulle) a une carte « Sans famille » dont l'en-tete n'ouvre rien.
class _CarteFamille extends StatelessWidget {
  const _CarteFamille({
    required this.marque,
    required this.eleves,
    required this.noms,
    required this.onOuvrir,
    required this.onOuvrirFamille,
    super.key,
  });

  final MarqueFamille? marque;
  final List<LigneEleve> eleves;
  final Map<String, LigneNomAVerifier> noms;
  final void Function(LigneEleve) onOuvrir;
  final void Function(MarqueFamille) onOuvrirFamille;

  @override
  Widget build(BuildContext context) {
    final MarqueFamille? m = marque;
    return CarteLignes(
      lignes: <Widget>[
        if (m == null)
          SettingRow(
            title: t.ge.eleves.sansFamille,
            description: t.ge.eleves.groupeNombre(n: eleves.length),
          )
        else
          SettingRow(
            title: t.ge.eleves.familleNom(nom: m.nom),
            description: t.ge.eleves.groupeNombre(n: eleves.length),
            libelleSemantique: t.ge.eleves.ouvrirFamille(nom: m.nom),
            lien: true,
            onPress: () => onOuvrirFamille(m),
          ),
        for (final LigneEleve e in eleves)
          _LigneEleveCarte(
            key: ElevesPage.cleLigne(e.id),
            eleve: e,
            nom: noms[e.id],
            onOuvrir: () => onOuvrir(e),
          ),
      ],
    );
  }
}

/// La ligne d'un eleve dans la carte d'une famille : avatar a initiales, nom,
/// une ligne d'etat. Toucher la ligne ouvre le dossier.
class _LigneEleveCarte extends StatelessWidget {
  const _LigneEleveCarte({
    required this.eleve,
    required this.onOuvrir,
    this.nom,
    super.key,
  });

  final LigneEleve eleve;
  final LigneNomAVerifier? nom;
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String complet = nomComplet(eleve.prenom, eleve.nom);
    return Pressable.selon(
      onPress: onOuvrir,
      libelleSemantique: t.ge.eleves.ouvrir(nom: complet),
      lien: true,
      respecterCibleTactile: false,
      arrondiFocus: AppRadius.arrondiSm,
      constructeur: (BuildContext context, EtatPression etat) => ColoredBox(
        color: etat.survole || etat.presse
            ? Color.alphaBlend(
                palette.calqueInteraction(presse: etat.presse),
                palette.surfaceRaised.background,
              )
            : palette.surfaceRaised.background,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: AvatarNom.enLigne(
            prenom: eleve.prenom,
            nom: complet,
            avatar: PhotoEleve(
              prenom: eleve.prenom,
              cleAvatar: null,
              personneId: eleve.id,
              diametre: AppAvatar.petit,
            ),
            diametre: AppAvatar.petit,
            roleWidget: _EtatLigne(eleve: eleve, nom: nom, avecClasse: true),
          ),
        ),
      ),
    );
  }
}
