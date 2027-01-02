/// Elle remplace l'onglet Invitations de Personnes (`DEC:27` : pas de septieme
/// onglet) sans casser les invitations existantes : la page des invitations
/// reste atteignable par un lien.
///
/// **Tout vient du serveur, rien n'est recalcule ici** : la portee de genre
/// (une candidature hors portee n'apparait ni dans la liste ni dans un
/// compteur), le filtre, le tri, la pagination de 50, le total reel du filtre,
/// les compteurs d'etapes et les quatre alertes. L'ecran lit ces champs. Les
/// droits (gestes, exception de lecture du super-admin) sont des capacites lues
/// au serveur (`capacites_candidatures`), jamais un role.
///
/// **Ce que le serveur sert aujourd'hui, et rien de plus** : le tri par
/// derniere activite et par date de reception ; les filtres etape (puces des
/// salles), etat, issue, pause, versement, pays de residence ; la recherche
/// (nom, reference, courriel entier). Ce que la fiche prevoit au-dela (tri «
/// Besoin, niveau, disponibilite », date d'entretien, filtres responsable,
/// besoin ouvert, provenance, alerte posee en filtre, etat du courriel,
/// entretien de la ligne) n'est pas rendu : un controle qui ne peut pas aboutir
/// n'est pas affiche.
///
/// Etats : chargement (`Skeleton` dans `BlocAsynchrone`), contenu, vide, aucun
/// resultat (filtres rappeles, « Effacer les filtres »), erreur (« Reessayer
/// »), hors ligne (bandeau de `PageShell`, la derniere lecture reste,
/// `EtatSansDonnees` quand rien n'a pu etre lu), capacite indisponible, acces
/// refuse, genre du lecteur inconnu, exception du super-admin, mode selection,
/// alertes a zero, compteur non servi.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/admin_domaine.dart';
import '../../core/admin/service_comptes.dart' show CompteAdmin;
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/candidature/attentes_recrutement.dart';
import '../../core/candidature/gestes_candidature.dart';
import '../../core/candidature/modeles_candidature.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/candidature/modeles_lot_candidatures.dart';
import '../../core/candidature/port_candidatures_direction.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/documents/liste_imprimee.dart' show SourceListe;
import '../../core/enseignants/modeles_enseignants.dart' show LigneEnseignant;
import '../../core/fraicheur/ecran_garde.dart' show valeurGardee;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/vus/vus_compte.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_candidature/blocs_candidature.dart'
    show ecrireSurWhatsappCandidat;
import '../admin_candidature/entretiens_du_jour.dart';
import '../admin_comptes/gestes_compte.dart'
    show BilanSuppression, VueBilanSuppression;
import '../exporter/exporter.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/actions_enseignants.dart';
import '../selection_personnes/actions_groupees.dart';
import '../selection_personnes/barre_choix.dart';
import '../selection_personnes/lecture_personnes.dart';
import '../selection_personnes/lien_exporter.dart';
import 'adresse_candidatures.dart';
import 'entretiens_premier.dart';
import 'feuille_filtres.dart';
import 'files_candidatures.dart';
import 'libelles_candidatures.dart';
import 'ligne_candidature.dart';
import 'marque_travail_praxis.dart';
import 'menu_ligne_candidature.dart';
import 'outils_candidatures.dart';
import 'selection_lot.dart';

/// L'ecran « Candidatures ».
class CandidaturesPage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  ///
  /// [ouvrirCandidature] mene au detail d'une candidature ; sans lui, la ligne
  /// n'est pas pressable hors selection.
  ///
  /// Le traitement groupe vit dans la page : chaque ligne a sa case, et la barre
  /// propose l'export, puis les gestes du lot que les capacites ouvrent (mettre en pause,
  /// lever la pause, refuser), chacun dans la feuille `ouvrirFeuilleLot`.
  ///
  /// [requete] est la requete d'adresse (BE-LISTE) : filtre, tri, page et
  /// recherche y sont lus et reportes, comme Comptes.
  const CandidaturesPage({
    super.key,
    this.ouvrirCandidature,
    this.requete = const <String, String>{},
  });

  /// Les parametres de l'adresse de la liste.
  final Map<String, String> requete;

  /// Ouvre une candidature, ou `null` : la ligne ne s'ouvre pas.
  final void Function(LigneCandidature ligne)? ouvrirCandidature;

  /// La cle de la barre du traitement groupe.
  static const Key cleBarreLot = ValueKey<String>('candidatures-barre-lot');

  /// La cle de « Supprimer » dans la barre.
  static const Key cleSupprimerSelection = ValueKey<String>(
    'candidatures-supprimer-selection',
  );

  /// Le retour de la page apres un lot : le compte rendu par le serveur.
  static const Key cleRetourLot = ValueKey<String>('candidatures-retour-lot');

  /// La lecture du dossier avant un geste du menu d'une ligne.
  static const Key cleOuverture = ValueKey<String>('candidatures-ouverture');

  /// L'echec d'un geste du menu d'une ligne.
  static const Key cleEchecLigne = ValueKey<String>('candidatures-echec-ligne');

  /// La cle de l'operation de lot [geste] dans la barre.
  static Key cleOperationLot(GesteLot geste) =>
      ValueKey<String>('candidatures-lot-${geste.name}');

  /// BE-LISTE : le menu « Outils » de la liste.
  static const Key cleOutils = ValueKey<String>('candidatures-outils');

  static const Key cleFiltres = ValueKey<String>('candidatures-filtres');

  /// Le nombre de filtres poses, sur l'icone « Filtres ».
  static const Key cleNombreFiltres = ValueKey<String>(
    'candidatures-filtres-nombre',
  );

  static const Key cleTri = ValueKey<String>('candidatures-tri');

  /// La loupe, qui ouvre le champ de recherche.
  static const Key cleLoupe = ValueKey<String>('candidatures-loupe');

  /// « J'ai compris », qui ferme le bandeau.
  static const Key cleJaiCompris = ValueKey<String>('candidatures-jai-compris');

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('candidatures-page');

  @override
  ConsumerState<CandidaturesPage> createState() => _CandidaturesPageEtat();
}

class _CandidaturesPageEtat extends ConsumerState<CandidaturesPage>
    with
        GesteDeLigneEtat<CandidaturesPage>,
        LectureDesChoisis<CandidaturesPage> {
  /// Le filtre courant : recherche, etape, etat, issue, pause, versement, pays.
  late FiltreCandidatures _filtre;

  /// OF-E0 : vrai, la page montre « Entretiens a faire en premier » a la place
  /// de la liste (`vue=entretiens` dans l'adresse).
  bool _vueEntretiens = false;

  /// Le tri, fait au serveur.
  late TriCandidatures _tri;

  /// La page courante, a partir de 1. Revient a 1 a chaque changement de
  /// filtre ou de tri.
  late int _page;

  /// La derniere page lue : ses compteurs (toute la portee, sans les autres
  /// filtres) restent affiches pendant qu'une autre page se charge.
  PageCandidatures? _derniere;

  /// Le nombre de « Toutes » : le total d'une page lue sans filtre, garde tant
  /// qu'on filtre (sinon la puce n'a pas de nombre).
  int? _totalToutes;

  /// La place que veut le titre-selecteur pour se lire entier (« Candidatures »
  /// avec son menu).
  static const double _largeurTitre = 176;

  /// La cle de l'entree « Entretiens en premier » du menu « File ».
  static const String _cleVueEntretiens = 'entretiens-premier';

  late final TextEditingController _recherche;

  /// Vrai : le champ de recherche est ouvert (la loupe a ete touchee).
  bool _rechercheOuverte = false;

  /// Le champ se voit ouvert par la loupe, ou tant qu'un texte est cherche.
  bool get _rechercheVisible => _rechercheOuverte || _recherche.text.isNotEmpty;
  final GlobalKey _cleListe = GlobalKey(debugLabel: 'candidatures-liste');

  /// L'attente qui suit la derniere frappe : une page n'est demandee qu'une
  /// fois la saisie posee. Ce n'est pas un mouvement (aucune animation), donc
  /// pas un jeton d'`AppMouvement`.
  Timer? _attenteSaisie;

  static const Duration _delaiSaisie = Duration(
    microseconds: 300 * Duration.microsecondsPerMillisecond,
  );

  /// Ce qui est retenu pour un lot, garde d'une page a l'autre
  /// (`selection_lot.dart`, partage avec la page « Personnes »).
  final SelectionLot<LigneCandidature> _selection =
      SelectionLot<LigneCandidature>();

  Set<String> get _retenues => _selection.ids;

  BilanSuppression? _bilan;
  bool _suppressionEnCours = false;

  @override
  void initState() {
    super.initState();
    final RequeteCandidatures r = requeteDepuisAdresse(widget.requete);
    _filtre = r.filtre;
    _tri = r.tri;
    _page = r.page;
    _vueEntretiens = widget.requete['vue'] == vueEntretiensPremier;
    _recherche = TextEditingController();
  }

  /// L'adresse porte le filtre, le tri et la page, et go_router garde ce
  /// `State` d'une requete a l'autre : un lien ou un retour qui change
  /// l'adresse remet la liste dans l'etat qu'elle dit (entree « Candidatures »
  /// nue comprise). Une adresse deja celle de la liste ne fait rien.
  @override
  void didUpdateWidget(CandidaturesPage ancien) {
    super.didUpdateWidget(ancien);
    if (mapEquals(ancien.requete, widget.requete)) return;
    final bool vueLue = widget.requete['vue'] == vueEntretiensPremier;
    if (vueLue != _vueEntretiens) setState(() => _vueEntretiens = vueLue);
    // Le texte cherche n'est pas dans l'adresse : il reste celui de la page.
    final RequeteCandidatures lue = requeteDepuisAdresse(widget.requete);
    final FiltreCandidatures filtreLu = lue.filtre.avec(
      recherche: _filtre.recherche,
    );
    final RequeteCandidatures ici = RequeteCandidatures(
      filtre: _filtre,
      tri: _tri,
      page: _page,
    );
    if (RequeteCandidatures(filtre: filtreLu, tri: lue.tri, page: lue.page) ==
        ici) {
      return;
    }
    _attenteSaisie?.cancel();
    setState(() {
      if (filtreLu != _filtre && _retenues.isNotEmpty) {
        _selection.vider();
        retourLigne = t.admin.candidatures.lot.selectionRetiree;
        natureRetourLigne = NatureAvis.information;
      }
      _filtre = filtreLu;
      _tri = lue.tri;
      _page = lue.page;
    });
  }

  @override
  void dispose() {
    _attenteSaisie?.cancel();
    _recherche.dispose();
    super.dispose();
  }

  /// Reporte filtre, tri et page dans l'adresse (lien partage, retour,
  /// rechargement) ; jamais le texte cherche. `replace` : la pile ne change pas, le retour ramene
  /// d'ou l'on vient, pas a l'etat precedent du filtre. Hors routeur (tests
  /// montes sans GoRouter), rien a faire.
  void _ecrireAdresse() {
    final GoRouter? routeur = GoRouter.maybeOf(context);
    if (routeur == null) return;
    final Uri actuelle = routeur.routerDelegate.currentConfiguration.uri;
    final Map<String, String> requete = <String, String>{
      for (final MapEntry<String, String> e in actuelle.queryParameters.entries)
        if (!clesAdresseCandidatures.contains(e.key)) e.key: e.value,
      ...requeteEnAdresse(
        RequeteCandidatures(filtre: _filtre, tri: _tri, page: _page),
      ),
      if (_vueEntretiens) 'vue': vueEntretiensPremier,
    };
    if (mapEquals(requete, actuelle.queryParameters)) return;
    unawaited(
      routeur.replace<void>(
        Uri(
          path: actuelle.path,
          queryParameters: requete.isEmpty ? null : requete,
        ).toString(),
      ),
    );
  }

  /// OF-E0 : ouvre ou ferme « Entretiens a faire en premier ».
  void _poserVue({required bool entretiens}) {
    if (_vueEntretiens == entretiens) return;
    setState(() => _vueEntretiens = entretiens);
    _ecrireAdresse();
  }

  /// OF-E0 : « Voir les N » : la liste complete des candidats qui attendent
  /// l'entretien, la file qui existe deja.
  void _voirTousLesEntretiens() {
    _attenteSaisie?.cancel();
    setState(() => _vueEntretiens = false);
    _filtrer(filtreEntretienAPlanifier(_filtre));
    _ecrireAdresse();
  }

  void _chercher(String texte) {
    _attenteSaisie?.cancel();
    _attenteSaisie = Timer(_delaiSaisie, () {
      if (mounted) _filtrer(_filtre.avec(recherche: texte));
    });
  }

  void _chercherTout(String texte) {
    _attenteSaisie?.cancel();
    _filtrer(_filtre.avec(recherche: texte));
  }

  /// Pose un filtre (recherche comprise). Une selection faite sous l'ancien
  /// filtre ne dit plus ce qu'elle retient : elle est retiree, et la page le
  /// dit (`lot.selectionRetiree`), jamais en silence. Un filtre egal a
  /// l'actuel ne fait rien : ni selection retiree, ni retour a la premiere page.
  /// Le tri ne change pas les candidatures retenues : il garde la selection.
  void _filtrer(FiltreCandidatures filtre) {
    if (filtre == _filtre) return;
    setState(() {
      if (_retenues.isNotEmpty) {
        _selection.vider();
        retourLigne = t.admin.candidatures.lot.selectionRetiree;
        natureRetourLigne = NatureAvis.information;
      }
      _selection.oublierTous();
      _filtre = filtre;
      _page = 1;
    });
    _ecrireAdresse();
  }

  void _effacer() {
    _attenteSaisie?.cancel();
    _recherche.clear();
    _filtrer(_filtre.efface);
  }

  void _relire() => ref
    ..invalidate(pageCandidaturesProvider)
    ..invalidate(capacitesCandidaturesProvider)
    ..invalidate(attentesRecrutementProvider);

  void _allerAPage(int numero) {
    setState(() => _page = numero);
    _ecrireAdresse();
    // Une nouvelle page commence en haut de la liste, pas au pied de la
    // precedente.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final BuildContext? c = _cleListe.currentContext;
      if (mounted && c != null && c.mounted) {
        unawaited(Scrollable.ensureVisible(c));
      }
    });
  }

  void _basculerLigne(LigneCandidature ligne) => setState(() {
    _bilan = null;
    _selection.basculer(ligne.id, ligne);
  });

  void _relacherTout() => setState(_selection.relacherTout);

  /// « Selectionner la page » : les lignes de la page lue s'ajoutent.
  void _retenirPage(PageCandidatures page) => setState(() {
    for (final LigneCandidature l in page.lignes) {
      _selection.retenir(l.id, l);
    }
    _selection.oublierTous();
  });

  /// « Selectionner les N resultats » (`retenirTousLesResultats`).
  Future<void> _retenirTous() async {
    final PortCandidaturesDirection? port = ref.read(
      portCandidaturesDirectionProvider,
    );
    if (port == null) return;
    final FiltreCandidatures filtre = _filtre;
    final TriCandidatures tri = _tri;
    await retenirTousLesResultats<LigneCandidature>(
      selection: _selection,
      port: port,
      filtre: filtre,
      tri: tri,
      // Le filtre ou le tri a change pendant la lecture : la reponse ne vaut
      // plus (l'ordre des identifiants serait celui d'avant).
      encoreCourant: () => filtre == _filtre && tri == _tri,
      maj: setState,
      monte: () => mounted,
    );
  }

  // --- Un geste depuis le menu d'une ligne --------------

  /// Le geste d'une ligne (`GesteDeLigneEtat`). Recherche, filtres, tri et
  /// page sont dans l'etat de cette page : la relecture les garde.
  Future<void> _gesteDeLigne(
    LigneCandidature ligne,
    GesteCandidature geste,
    CapacitesCandidatures capacites,
  ) => jouerGesteDeLigne(ligne, geste, capacites, relire: _relire);

  // --- Le traitement groupe ----------------------------------------------

  Future<void> _lancerLot(GesteLot geste, CapacitesCandidatures caps) =>
      lancerLotDeLaSelection<LigneCandidature>(
        context,
        selection: _selection,
        geste: geste,
        capacites: caps,
        onRapport: _apresLot,
        onAucunEligible: _reporterEnFin,
      );

  /// Elles restent retenues, en fin d'ordre.
  void _reporterEnFin(List<String> ids) {
    if (!mounted) return;
    setState(() => _selection.reporterEnFin(ids));
  }

  /// Le serveur a rendu son rapport : la liste se relit (filtres, tri et page
  /// gardes) ; ce qui reste retenu est decide par `SelectionLot.apresRapport`.
  /// La page dit le compte, seulement apres la reponse du serveur.
  void _apresLot(RapportLot rapport) {
    if (!mounted) return;
    _relire();
    setState(() {
      retourLigne = _selection.apresRapport(rapport);
      natureRetourLigne = natureRapportLot(rapport);
    });
  }

  /// Les dossiers coches, relus par la liste des enseignants, qui porte aussi
  /// les candidats.
  Future<List<LigneEnseignant>?> _lireChoisis() {
    final Set<String> ids = _retenues.toSet();
    return lireLesChoisis(() => lireEnseignants(ref, ids: ids));
  }

  /// La liste de l'ecran, a exporter : memes filtres, meme tri.
  SourceListe _source(
    PageCandidatures page,
    Iterable<LigneCandidature> cochees,
  ) {
    final PortCandidaturesDirection port = ref.read(
      portCandidaturesDirectionProvider,
    )!;
    return sourceCandidatures(
      lue: page,
      cochees: cochees,
      page: (int n) => port.lister(filtre: _filtre, tri: _tri, page: n),
    );
  }

  /// La meme, avec les candidatures cochees ; celles qu'aucune page n'a montrees
  /// (« Tout cocher » tous les resultats) se lisent d'abord.
  Future<SourceListe?> _sourceCochee(PageCandidatures page) async {
    final Map<String, LigneCandidature> connues = _selection.lignes;
    if (_retenues.every(connues.containsKey)) {
      return _source(page, <LigneCandidature>[
        for (final String id in _retenues) connues[id]!,
      ]);
    }
    final List<LigneEnseignant>? lus = await _lireChoisis();
    return lus == null
        ? null
        : _source(page, <LigneCandidature>[
            for (final LigneEnseignant l in lus) l.dossier,
          ]);
  }

  /// « Supprimer » : les comptes des candidats coches ; ceux qui n'en ont pas
  /// sont nommes.
  Future<void> _supprimer() async {
    if (_suppressionEnCours) return;
    // Une page deja lue porte la reference du dossier : rien a relire.
    final Map<String, LigneCandidature> connues = _selection.lignes;
    final List<LigneCandidature>? choisis = _retenues.every(connues.containsKey)
        ? <LigneCandidature>[for (final String id in _retenues) connues[id]!]
        : (await _lireChoisis())
              ?.map((LigneEnseignant l) => l.dossier)
              .toList();
    if (choisis == null || !mounted) return;
    final ({List<CompteAdmin> comptes, List<Exclue> sans})? lus =
        await lireLesChoisis(() => comptesDesEnseignants(ref, choisis));
    if (lus == null || !mounted) return;
    final BilanSuppression? bilan = await supprimerLesChoisis(
      context,
      ref,
      comptes: lus.comptes,
      exclues: lus.sans,
      onDebut: () => setState(() => _suppressionEnCours = true),
    );
    if (bilan == null || !mounted) return;
    setState(() {
      _suppressionEnCours = false;
      _bilan = bilan;
      if (!bilan.avantEnvoi) _selection.relacherTout();
    });
    _relire();
  }

  /// La barre des candidatures cochees (`BarreLot`). « Tout cocher » coche la
  /// page ; la page cochee et d'autres resultats au-dela, il coche tous les
  /// resultats, avec leur nombre exact rendu par le serveur.
  Widget _barreLot(
    PageCandidatures? page,
    CapacitesCandidatures caps,
    bool horsLigne,
  ) {
    final s = t.admin.candidatures.selection;
    final List<LigneCandidature> lignes =
        page?.lignes ?? const <LigneCandidature>[];
    final int ici = lignes
        .where((LigneCandidature x) => _retenues.contains(x.id))
        .length;
    final int total = page?.total ?? 0;
    final bool pageCochee = ici == lignes.length;
    final int? totalTous = _selection.totalTous;
    return BarreLot(
      cleBarre: CandidaturesPage.cleBarreLot,
      nombre: _retenues.length,
      surLaPage: ici,
      nombreTout: pageCochee ? total : lignes.length,
      onToutCocher: page == null || _selection.lectureTous
          ? null
          : !pageCochee
          ? () => _retenirPage(page)
          : total > lignes.length && !_selection.tousRetenus
          ? () => unawaited(_retenirTous())
          : null,
      phrase: _selection.lectureTous
          ? s.lectureTous
          : _selection.echecTous
          ? s.echecTous
          : _selection.tousRetenus &&
                totalTous != null &&
                _retenues.length < totalTous
          ? s.tousPlafond(plafond: _retenues.length, n: totalTous)
          : '',
      capacites: caps,
      horsLigne: horsLigne,
      lecture: lectureEnCours,
      avant: <ActionChoix>[
        if (page != null)
          ...actionExporter(
            context,
            ref,
            sujet: SujetExport.candidat,
            enCours: lectureEnCours && !_suppressionEnCours,
            liste: () => _sourceCochee(page),
          ),
      ],
      apres: <ActionChoix>[
        ActionChoix(
          cle: CandidaturesPage.cleSupprimerSelection,
          libelle: t.choisir.actions.supprimer,
          destructive: true,
          enCours: _suppressionEnCours,
          onPress: () => unawaited(_supprimer()),
        ),
      ],
      onRelacher: _relacherTout,
      onLancer: (GesteLot g) => unawaited(_lancerLot(g, caps)),
      cleOperation: CandidaturesPage.cleOperationLot,
    );
  }

  // --- Rangees -------------------------------------------------------------

  /// La ligne de texte sous les files : « 383 candidatures ». Le tri est l'icone
  /// de la rangee de la recherche.
  Widget _ligneNombre(PageCandidatures page) {
    final r = t.admin.candidatures;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Wrap(
      key: _cleListe,
      spacing: AppSpacing.lg,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Semantics(
          header: true,
          liveRegion: true,
          child: TexteSansCoupure(
            r.total(n: page.total),
            key: const ValueKey<String>('candidatures-total'),
            style: palette.inkStrong.applyTo(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
        ),
        if (page.lignes.isNotEmpty)
          LienExporter(
            sujet: SujetExport.candidat,
            // Coche par « Tout cocher », hors de la page : lu d'abord.
            liste: () => _sourceCochee(page),
          ),
      ],
    );
  }

  /// Les files : **un seul menu deroulant « File »**. Il dit la file choisie et
  /// son nombre (« En examen · 176 ») et s'ouvre sur toutes les files avec
  /// leurs nombres. Les alertes que le serveur compte sans savoir les filtrer
  /// restent des pastilles d'etat, sous le menu, seulement quand leur nombre
  /// n'est pas zero.
  Widget _zoneFiles(
    List<FileCandidatures> files, {
    required bool avecEntretiens,
  }) {
    final List<FileCandidatures> choix = <FileCandidatures>[
      for (final FileCandidatures x in files)
        if (x.appliquer != null) x,
    ];
    final List<FileCandidatures> alertes = <FileCandidatures>[
      for (final FileCandidatures x in files)
        if (x.appliquer == null) x,
    ];
    final FileCandidatures? courante = _vueEntretiens
        ? null
        : choix
              .where((FileCandidatures x) => x.estChoisie(_filtre))
              .firstOrNull;
    final String libelleEntretiens =
        t.admin.candidatures.entretiensPremier.menu;
    final String texte = _vueEntretiens
        ? libelleEntretiens
        : courante == null
        ? t.recrutement.file.fileMenu
        : '${courante.libelle} · ${courante.nombre ?? ''}'.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MenuFiltre<String>(
          key: const ValueKey<String>('candidatures-file-menu'),
          libelle: texte,
          valeur: _vueEntretiens ? _cleVueEntretiens : courante?.cle,
          entrees: <EntreeFiltre<String>>[
            if (avecEntretiens)
              EntreeFiltre<String>(
                valeur: _cleVueEntretiens,
                libelle: libelleEntretiens,
              ),
            for (final FileCandidatures x in choix)
              EntreeFiltre<String>(
                valeur: x.cle,
                libelle: '${x.libelle} · ${x.nombre ?? ''}'.trim(),
              ),
          ],
          onChoix: (String? cle) {
            if (cle == null) return;
            if (cle == _cleVueEntretiens) {
              _attenteSaisie?.cancel();
              _poserVue(entretiens: true);
              return;
            }
            final FileCandidatures x = choix.firstWhere(
              (FileCandidatures f) => f.cle == cle,
            );
            _attenteSaisie?.cancel();
            // Une file de la liste ferme la vue des entretiens.
            if (_vueEntretiens) setState(() => _vueEntretiens = false);
            _filtrer(x.appliquer!(_filtre));
            _ecrireAdresse();
          },
        ),
        if (alertes.isNotEmpty) ...<Widget>[
          Ecart.vSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              for (final FileCandidatures x in alertes)
                StatusPill(
                  key: ValueKey<String>('candidatures-file-${x.cle}'),
                  libelle: '${x.libelle} ${x.nombre ?? ''}'.trim(),
                  ton: TonEtat.avertissement,
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// L'icone « Filtres » : le nombre de filtres poses se lit dessus et se dit.
  Widget _boutonFiltres(
    List<FileCandidatures> Function() files,
    CapacitesCandidatures caps,
  ) {
    final int n = nombreFiltresPoses(_filtre, files());
    final AppPalette palette = AppPalette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        BoutonIcone(
          key: CandidaturesPage.cleFiltres,
          icone: AppIcons.filtrer,
          libelle: n == 0
              ? t.recrutement.file.filtres
              : t.recrutement.file.filtresPoses(n: n),
          selectionne: n > 0,
          onPress: () => unawaited(
            ouvrirFeuilleFiltres(
              context,
              lire: () => _filtre,
              poser: _filtrer,
              files: files,
              garderPourSuivi: caps.peutGarderPourSuivi,
            ),
          ),
        ),
        if (n > 0)
          PositionedDirectional(
            top: AppSpacing.xs,
            end: AppSpacing.xs,
            child: ExcludeSemantics(
              child: DecoratedBox(
                key: CandidaturesPage.cleNombreFiltres,
                decoration: palette.washAccent.decoration(
                  borderRadius: AppRadius.arrondiFull,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: Text(
                    '$n',
                    style: TextStyle(
                      color: palette.washAccent.onBackground,
                      fontSize: AppSpacing.md,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// La loupe : le champ de recherche ne s'ouvre qu'au toucher.
  Widget _boutonRecherche() => BoutonIcone(
    key: CandidaturesPage.cleLoupe,
    icone: AppIcons.recherche,
    libelle: t.recrutement.file.rechercher,
    selectionne: _rechercheVisible,
    onPress: () => setState(() {
      // Ouverte et vide : on la referme ; avec un texte, le champ reste.
      _rechercheOuverte = _recherche.text.isNotEmpty || !_rechercheOuverte;
    }),
  );

  /// L'icone « Trier ».
  Widget _boutonTri() => BoutonIcone(
    key: CandidaturesPage.cleTri,
    icone: AppIcons.triNeutre,
    libelle: t.admin.candidatures.tri.titre,
    onPress: () => unawaited(
      ouvrirFeuilleTri(
        context,
        lire: () => _tri,
        poser: (TriCandidatures tri) {
          setState(() {
            _tri = tri;
            _page = 1;
          });
          _ecrireAdresse();
        },
      ),
    ),
  );

  // --- Liste --------------------------------------------------------------

  Widget _liste(PageCandidatures page, GestesLigne gestes) {
    final bool bureau =
        DataCollection.enTableau(context) &&
        MediaQuery.textScalerOf(context).scale(1) <= 1;
    if (bureau) {
      return DataCollection<LigneCandidature>(
        colonnes: colonnesCandidatures(),
        lignes: page.lignes,
        defileAvecLaPage: true,
        cle: (LigneCandidature l) => cleCandidature(l.id),
        onSelectionner: gestes.ouvrir,
        selection: SelectionCollection<LigneCandidature>(
          estCochee: gestes.estRetenue,
          onBasculer: gestes.basculer,
          onBasculerPage: (bool cocher) => cocher
              ? _retenirPage(page)
              : setState(() {
                  for (final LigneCandidature l in page.lignes) {
                    _selection.relacher(l.id);
                  }
                  _selection.oublierTous();
                }),
          libelleLigne: nomAffiche,
        ),
        actionsLigne: gestes.menu,
      );
    }
    return PileCartes(
      children: <Widget>[
        for (final LigneCandidature l in page.lignes)
          CarteCandidature(ligne: l, gestes: gestes),
      ],
    );
  }

  Widget _contenu(PageCandidatures page, GestesLigne gestes) {
    final r = t.admin.candidatures;
    if (page.lignes.isEmpty) {
      final String? rappel = rappelFiltres(_filtre);
      return EmptyState(
        key: const ValueKey<String>('candidatures-aucun-resultat'),
        message: r.aucunResultat,
        invitation: rappel,
        icone: AppIcons.rienAAfficher,
        libelleAction: t.admin.journal.effacerFiltres,
        onAction: _effacer,
      );
    }
    return Column(
      key: const ValueKey<String>('candidatures-contenu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _liste(page, gestes),
        Ecart.vLg,
        TexteSansCoupure(
          r.resume(
            debut: '${page.debut}',
            fin: '${page.fin}',
            total: '${page.total}',
          ),
          key: const ValueKey<String>('candidatures-resume'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (page.pages > 1) ...<Widget>[
          Ecart.vSm,
          BarrePrecedentSuivant(
            key: const ValueKey<String>('candidatures-pagination'),
            position: t.commun.formats.pageSur(
              page: '${page.page}',
              total: '${page.pages}',
            ),
            positionSemantique: r.pagination.positionSemantique(
              page: '${page.page}',
              total: '${page.pages}',
            ),
            libellePrecedent: r.pagination.precedente,
            libelleSuivant: r.pagination.suivante,
            onPrecedent: page.page > 1
                ? () => _allerAPage(page.page - 1)
                : null,
            onSuivant: page.page < page.pages
                ? () => _allerAPage(page.page + 1)
                : null,
          ),
        ],
      ],
    );
  }

  /// Les etats propres a la file, avant le cas par defaut de [BlocAsynchrone].
  Widget? _etatErreur(Object erreur, VoidCallback? reessayer, bool horsLigne) {
    final r = t.admin.candidatures;
    if (erreur is CapaciteIndisponible) {
      return EtatSysteme(
        key: const ValueKey<String>('candidatures-indisponible'),
        nature: NatureEtat.indisponible,
        titre: t.commun.etats.branchementServeur,
        phrase: '',
        dependance: erreur.dependance,
      );
    }
    if (erreur is GenreLecteurInconnu) {
      return EtatSysteme(
        key: const ValueKey<String>('candidatures-genre-inconnu'),
        nature: NatureEtat.accesRefuse,
        titre: r.genreInconnuTitre,
        phrase: r.genreInconnu,
      );
    }
    if (erreur is PermissionInsuffisante) {
      return EtatSysteme(
        key: const ValueKey<String>('candidatures-acces-refuse'),
        nature: NatureEtat.accesRefuse,
        titre: r.accesRefuse,
        phrase: '',
      );
    }
    if (horsLigne) {
      return EtatSansDonnees(
        key: const ValueKey<String>('candidatures-sans-donnees'),
        quoi: r.sansDonnees,
        onAction: reessayer,
      );
    }
    return EtatSysteme(
      key: const ValueKey<String>('candidatures-erreur'),
      nature: NatureEtat.echecServeur,
      titre: r.lectureEchec,
      // Les essais epuises : la phrase le dit a la place du bouton.
      phrase: reessayer == null ? t.commun.etats.reessaisEpuises : '',
      onAction: reessayer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final RequeteCandidatures requete = RequeteCandidatures(
      filtre: _filtre,
      tri: _tri,
      page: _page,
    );
    final AsyncValue<PageCandidatures> valeur = ref.watch(
      pageCandidaturesProvider(requete),
    );
    if (valeur.hasValue) _derniere = valeur.requireValue;
    if (valeur.hasValue && _filtre.estVide) {
      _totalToutes = valeur.requireValue.total;
    }
    // Un refus du serveur (droit retire) : ni nombre ni commande ne restent
    // au-dessus de sa phrase. Une panne, elle, garde la derniere lecture.
    final Object? erreur = valeur.error;
    final PageCandidatures? reference =
        erreur != null && refusSansRelance(erreur)
        ? null
        : valeur.value ?? _derniere;
    final CapacitesCandidatures caps =
        ref.watch(capacitesCandidaturesProvider).value ??
        CapacitesCandidatures.aucune;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Sans la lecture serveur (migration non installee, refus), la carte ne
    // s'affiche pas ; apres une panne, la derniere lecture reste.
    final AttentesRecrutement? attentes = valeurGardee(
      ref.watch(attentesRecrutementProvider),
    );
    final r = t.admin.candidatures;

    // Rien du tout dans la portee du lecteur (aucun filtre, zero candidature) :
    // ni alertes, ni recherche, ni filtres, seulement le constat.
    final bool porteeVide =
        valeur.hasValue && valeur.requireValue.total == 0 && _filtre.estVide;
    final bool commandes = reference != null && !porteeVide;

    final void Function(LigneCandidature)? ouvrir = widget.ouvrirCandidature;
    // Hors ligne : seul le dossier s'ouvre, aucun geste n'est propose.
    final CapacitesCandidatures capsMenu = horsLigne
        ? CapacitesCandidatures.aucune
        : caps;
    final GestesLigne gestes = GestesLigne(
      retenues: _retenues,
      basculer: _basculerLigne,
      ouvrir: ouvrir,
      menu: (BuildContext _, LigneCandidature l) => MenuLigneCandidature(
        ligne: l,
        capacites: capsMenu,
        onOuvrir: ouvrir == null ? null : () => ouvrir(l),
        onGeste: (GesteCandidature g) => unawaited(_gesteDeLigne(l, g, caps)),
        onWhatsapp: !horsLigne && caps.peutVoirContact
            ? () => unawaited(ecrireSurWhatsappCandidat(ref, l.id))
            : null,
      ),
    );

    // Les outils du recrutement (`outils_candidatures.dart`, partages avec le
    // menu « Outils » de la page « Personnes »).
    final List<EntreeAction> outils = outilsDuRecrutement(context, ref, caps);

    // Trois rangees au plus avant le premier nom. Le titre EST le selecteur de
    // section (le mot n'apparait qu'une fois), plus « Outils » ; la recherche
    // et deux icones, « Filtres » et « Trier » ; les files.
    final List<FileCandidatures> files = filesDe(
      attentes: attentes,
      alertes: reference?.compteursAlertes ?? const CompteursAlertes(),
      totalToutes: _totalToutes,
      maintenant: DateTime.now(),
      compteurNouveaux: reference?.compteurNouveaux ?? 0,
    );
    // Le bandeau se voit une seule fois dans la vie du compte (serveur, aucune
    // memoire d'appareil). Cache tant que le serveur n'a pas repondu : il ne
    // clignote jamais pour un compte qui l'a deja ferme.
    final bool lectureComprise = ref
        .watch(vusProvider)
        .maybeWhen(
          data: (Set<String> vus) => vus.contains(ClesVu.deuxCotes),
          orElse: () => true,
        );
    final Widget? menuOutils = outils.isEmpty
        ? null
        : MenuActions(
            key: CandidaturesPage.cleOutils,
            libelle: t.recrutement.file.outilsDe,
            icone: AppIcons.reglages,
            actions: outils,
          );

    return PageShell(
      key: CandidaturesPage.clePage,
      // La page n'a pas de grand titre : le selecteur de section en tient lieu
      // (sur ordinateur, le panneau porte deja les sections).
      // La barre des personnes cochees, collee en bas. Ses operations sont
      // compactes et non pleines (K-56).
      actionsCollees: true,
      actions: _retenues.isNotEmpty
          ? _barreLot(_derniere, caps, horsLigne)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Rangee 1 : le titre-selecteur, la loupe, « Filtres », « Trier » et
          // « Outils » sur une seule rangee. Le champ de recherche ne s'ouvre
          // qu'au toucher de la loupe. A texte agrandi (au-dela de 130 %), les
          // icones passent sous le titre pour que rien ne soit coupe.
          LayoutBuilder(
            builder: (BuildContext contexte, BoxConstraints contraintes) {
              final Widget titre = Semantics(
                header: true,
                label: r.titre,
                child: const SousNavigationDuDomaine(
                  domaine: AdminDomaine.equipe,
                  chemin: Routes.adminPersonnesCandidatures,
                ),
              );
              final List<Widget> icones = <Widget>[
                if (commandes && !_vueEntretiens) _boutonRecherche(),
                if (commandes && !_vueEntretiens)
                  _boutonFiltres(() => files, caps),
                if (commandes && !_vueEntretiens) _boutonTri(),
              ];
              // Les icones de 48 et le titre entier ne tiennent sur une rangee
              // que si la place suffit (le mot « Candidatures » veut environ
              // 176 : en dessous, il serait coupe au milieu d'un mot). Plus
              // etroit, ou a texte agrandi (au-dela de 130 %), le titre garde
              // sa rangee avec « Outils », et les trois icones passent juste
              // dessous.
              final double besoin =
                  _largeurTitre +
                  AppTouchTarget.standard *
                      (icones.length + (menuOutils == null ? 0 : 1));
              final bool uneRangee =
                  contraintes.maxWidth >= besoin &&
                  MediaQuery.textScalerOf(contexte).scale(1) <= 1.3;
              if (uneRangee) {
                return Row(
                  children: <Widget>[
                    Expanded(child: titre),
                    ...icones,
                    ?menuOutils,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(child: titre),
                      ?menuOutils,
                    ],
                  ),
                  if (icones.isNotEmpty) ...<Widget>[
                    Ecart.vXs,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: icones,
                    ),
                  ],
                ],
              );
            },
          ),
          Ecart.vSm,
          if (commandes && !_vueEntretiens && _rechercheVisible) ...<Widget>[
            Semantics(
              label: r.recherche,
              child: ChampRecherche(
                cleChamp: const ValueKey<String>('candidatures-recherche'),
                cleEffacer: const ValueKey<String>(
                  'candidatures-recherche-effacer',
                ),
                controleur: _recherche,
                autofocus: true,
                // Un mot court dans le champ : le libelle complet reste dit aux
                // lecteurs d'ecran (`Semantics` ci-dessus).
                libelle: t.recrutement.file.rechercher,
                compact: true,
                aide: r.rechercheAide,
                onChange: _chercher,
                onValider: _chercherTout,
              ),
            ),
            Ecart.vSm,
          ],
          // L'exception de lecture du super-admin se dit en tete, quand le
          // serveur la rend active (jamais deduite du role) ; « J'ai compris »
          // la fait disparaitre pour de bon (aucune icone de rappel).
          if (caps.peutLireHorsGenre && !lectureComprise) ...<Widget>[
            BandeauAttention(
              key: const ValueKey<String>('candidatures-exception'),
              titre: r.exception.titre,
              message: r.exception.message,
              action: LienFleche(
                key: CandidaturesPage.cleJaiCompris,
                libelle: t.recrutement.file.jaiCompris,
                fleche: false,
                legende: true,
                onPress: () => unawaited(
                  ref.read(vusProvider.notifier).marquer(ClesVu.deuxCotes),
                ),
              ),
            ),
            Ecart.vSm,
          ],
          // SALLE2-ENTRETIEN : les entretiens du jour et leur porte, en tete de
          // la file.
          const EntretiensDuJour(ficheOuverte: true),
          // Le lien vers le travail de Praxis (piles, avis, objectifs), avec le
          // nombre de dossiers ranges ; rien sans lecture.
          if (commandes) const LienTravailPraxis(),
          if (ouvertureLigne != null) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Row(
                key: CandidaturesPage.cleOuverture,
                children: <Widget>[
                  const SizedBox.square(
                    dimension: AppSpacing.lg,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  Ecart.hSm,
                  Flexible(
                    child: TexteSansCoupure(
                      r.liste.ouverture(nom: ouvertureLigne!),
                      style: AppPalette.of(context).inkMuted.applyTo(
                        Theme.of(context).textTheme.bodyMedium ??
                            const TextStyle(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Ecart.vSm,
          ],
          if (_bilan case final BilanSuppression bilan) ...<Widget>[
            VueBilanSuppression(
              bilan: bilan,
              onFermer: () => setState(() => _bilan = null),
            ),
            Ecart.vSm,
          ],
          if (echecLigne != null) ...<Widget>[
            BandeauAttention(
              key: CandidaturesPage.cleEchecLigne,
              titre: r.liste.titreGesteNonFait,
              message: echecLigne!,
            ),
            Ecart.vSm,
          ],
          if (retourLigne != null) ...<Widget>[
            LocalFeedback(
              key: CandidaturesPage.cleRetourLot,
              message: retourLigne,
              nature: natureRetourLigne,
            ),
            Ecart.vSm,
          ],
          if (commandes) ...<Widget>[
            // Rangee 2 : le menu « File ».
            _zoneFiles(
              files,
              avecEntretiens:
                  (attentes?.etat(EtatCandidature.entretienAPlanifier).nombre ??
                      0) >
                  0,
            ),
            Ecart.vMd,
            if (!_vueEntretiens) ...<Widget>[
              _ligneNombre(reference),
              Ecart.vMd,
            ],
          ],
          // OF-E0 : la vue « Entretiens a faire en premier » prend la place de
          // la liste ; elle se lit sur le serveur, jamais sur le role.
          if (_vueEntretiens)
            SectionEntretiensPremier(
              nombreListe: switch (attentes
                  ?.etat(EtatCandidature.entretienAPlanifier)
                  .nombre) {
                null || 0 => null,
                final int n => n,
              },
              lecteurSuperAdmin: caps.peutLireHorsGenre,
              voirTous: _voirTousLesEntretiens,
            )
          else
            BlocAsynchrone<PageCandidatures>(
              key: const ValueKey<String>('candidatures-bloc'),
              valeur: valeur,
              squelette: const Skeleton.liste(lignes: 4),
              onReessayer: _relire,
              estVide: (PageCandidatures p) => p.total == 0 && _filtre.estVide,
              vide: EmptyState(
                key: const ValueKey<String>('candidatures-vide'),
                message: r.vide,
                invitation: r.videDetail,
                // Rien a faire pour la direction : le constat et la raison,
                // sans bouton.
                registre: RegistreVide.subi,
                icone: AppIcons.dossiers,
              ),
              erreurVersEtat: (Object erreur, VoidCallback? reessayer) =>
                  _etatErreur(erreur, reessayer, horsLigne),
              construire: (PageCandidatures page) => _contenu(page, gestes),
            ),
        ],
      ),
    );
  }
}
