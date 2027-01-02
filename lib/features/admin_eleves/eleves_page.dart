// La page Eleves de la direction.
//
// Une liste par situation (a placer, demandes, bloques, en classe, en pause,
// partis), chacune avec son nombre ; la ligne montre la situation, la phrase
// d'etat du serveur et la ligne d'identite (age, langue en toutes lettres,
// pays) ; toucher une ligne ouvre le volet d'apercu (`volet_eleve.dart`), qui
// mene au dossier. La recherche porte sur le nom, le matricule, l'e-mail et le
// telephone (serveur).
//
// Ce que l'ecran fait : les vues par phase (le serveur calcule la phase et les
// signaux, l'ecran ne devine rien), les filtres en menus sur la ligne du titre
// (classe, paiement, famille), la marque de famille sur chaque ligne, le
// regroupement « par famille » repliable, la recherche faite par le serveur et
// la suite par curseur. Les cinq etats : chargement (squelette), contenu, vide,
// erreur (avec « Reessayer »), hors ligne (bandeau de la page).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/service_comptes.dart' show CompteAdmin;
import '../../core/admin/service_groupes.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/domain/enums.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/capacites_effectives.dart';
import '../../core/gestion_eleves/derniere_lecture.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_compteurs.dart';
import '../../core/gestion_eleves/port_eleves.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart' show NatureAvis, RetourAvis;
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/rangee_commandes.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show ecrireSurWhatsapp, entreeEcrireWhatsapp, whatsappDansLesListes;
import '../admin_comptes/gestes_compte.dart'
    show BilanSuppression, VueBilanSuppression;
import '../admin_demandes_creneaux/ligne_creneau_choisi.dart';
import '../admin_familles/familles_donnees.dart';
import '../admin_inscriptions/panneaux_groupes.dart' show PanneauPlacerGroupe;
import '../admin_inscriptions/selecteur_classes.dart' show SujetAPlacer;
import '../admin_personnes/dossier/feuille_confirmation.dart'
    show messageDeRefus;
import '../exporter/exporter.dart';
import '../foyer/photo_eleve.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/actions_groupees.dart';
import '../selection_personnes/barre_choix.dart';
import '../selection_personnes/feuille_ecrire_familles.dart';
import '../selection_personnes/lien_exporter.dart';
import '../selection_personnes/ligne_cochable.dart';
import 'libelles_eleves.dart';
import 'noms_a_verifier_ui.dart';
import 'requete_eleves.dart';
import 'suppression_compte.dart';
import 'volet_eleve.dart';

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

  /// La cle de « Envoyer les horaires » de la selection.
  static const Key cleRelancer = ValueKey<String>('eleves-relancer');

  /// La cle du menu « Qui s'en occupe » (ligne 86).
  static const Key cleResponsable = ValueKey<String>(
    'eleves-filtre-responsable',
  );

  /// La cle du bouton « Mes vues » (ligne 86).
  static const Key cleMesVues = ValueKey<String>('eleves-mes-vues');

  /// Au plus 50 eleves par relance : la limite du geste serveur
  /// (`relancer_eleves_a_placer`), pas un reglage.
  static const int plafondRelance = 50;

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

  /// Les eleves coches (`BarreChoix` : ce qu'on en fait).
  final Map<String, LigneEleve> _choisis = <String, LigneEleve>{};

  /// « Ajouter a une classe » ouvert sur ces eleves, ou `null`.
  List<SujetAPlacer>? _aPlacer;

  /// Un eleve au moins a ete place : la liste est perimee meme sans « Fermer ».
  bool _placementEcrit = false;
  String? _classe;
  String? _foyer;
  String? _signal;
  bool _mesDossiers = false;
  bool _fuseau = false;
  late String? _voletInitial = widget.voletInitial;
  bool _parFamille = false;
  String? _responsable;

  /// Les personnes de l'equipe vues sur les lignes lues : les choix du menu
  /// « Qui s'en occupe » (le serveur filtre, l'ecran ne devine rien).
  final Map<String, String> _responsablesVus = <String, String>{};
  bool _relanceEnCours = false;

  /// Le volet ouvert (`?volet=`) et sa route : l'adresse qui perd `volet`
  /// (retour arriere) le ferme.
  String? _voletOuvert;
  Route<Object?>? _routeVolet;

  /// La vue « Noms a verifier » : exactement les lignes de `noms_a_verifier`
  /// pour les eleves, a la place de la liste.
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
    responsable: _responsable,
  );

  @override
  void didUpdateWidget(covariant ElevesPage avant) {
    super.didUpdateWidget(avant);
    final String? volet = widget.voletInitial;
    if (volet == avant.voletInitial) return;
    if (volet == null) {
      // Retour arriere : l'adresse n'a plus de volet, le volet se ferme.
      _fermerVolet();
    } else if (volet != _voletOuvert) {
      // Une adresse avec un autre volet : il s'ouvre quand la ligne est lue.
      _fermerVolet();
      setState(() => _voletInitial = volet);
    }
  }

  void _fermerVolet() {
    final Route<Object?>? r = _routeVolet;
    _routeVolet = null;
    _voletOuvert = null;
    if (r == null || !r.isActive) return;
    final NavigatorState? nav = r.navigator;
    if (nav == null) return;
    if (r.isCurrent) {
      nav.pop();
    } else {
      nav.removeRoute(r);
    }
  }

  /// L'adresse de la page avec (ou sans) `?volet=` ; les autres parametres
  /// restent.
  Uri _adresseVolet(GoRouter routeur, String? id) {
    final Uri ici = routeur.routerDelegate.currentConfiguration.uri;
    final Map<String, String> qp = <String, String>{...ici.queryParameters}
      ..remove('volet');
    if (id != null) qp['volet'] = id;
    return Uri(path: ici.path, queryParameters: qp.isEmpty ? null : qp);
  }

  /// Vrai si l'adresse affichee est encore celle de la liste avec ce volet.
  bool _adresseAEncoreLeVolet(GoRouter routeur, String id) {
    final Uri ici = routeur.routerDelegate.currentConfiguration.uri;
    return ici.path == RoutesGestionEleves.eleves &&
        ici.queryParameters['volet'] == id;
  }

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
      _responsable = null;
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
    final BilanSuppression? bilan = await supprimerLesChoisis(
      context,
      ref,
      comptes: <CompteAdmin>[
        for (final LigneEleve e in _choisis.values) _compteDe(e),
      ],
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

  /// Une ligne ouvre son volet d'apercu ; le volet mene au dossier par « Ouvrir
  /// le dossier ».
  ///
  /// Le volet ouvert s'ecrit dans l'adresse (`?volet=<id>`) ; le retour arriere
  /// le ferme, le fermer retire `volet` de l'adresse.
  void _ouvrir(LigneEleve e) => unawaited(_ouvrirVolet(e));

  Future<void> _ouvrirVolet(LigneEleve e) async {
    final GoRouter? routeur = GoRouter.maybeOf(context);
    _fermerVolet();
    _voletOuvert = e.id;
    if (routeur != null && !_adresseAEncoreLeVolet(routeur, e.id)) {
      routeur.go(_adresseVolet(routeur, e.id).toString());
    }
    final bool versAutrePage = await ouvrirVoletEleve(
      context,
      e,
      surOuverture: (Route<Object?> r) => _routeVolet = r,
    );
    if (_voletOuvert != e.id) return;
    _voletOuvert = null;
    _routeVolet = null;
    // Ferme par la personne (croix, Echap, fond) : l'adresse perd `volet`.
    // Vers une autre page : la liste reste dessous telle quelle.
    if (!mounted || versAutrePage || routeur == null) return;
    if (_adresseAEncoreLeVolet(routeur, e.id)) {
      routeur.go(_adresseVolet(routeur, null).toString());
    }
  }

  /// Envoie aux familles des eleves choisis les horaires ouverts. Un bouton qui
  /// porte son verbe ; la verite s'ecrit sur chaque ligne (« Horaires envoyes
  /// le ... ») ; l'avis en haut le redit.
  Future<void> _relancer(RequeteEleves requete) async {
    if (_relanceEnCours || _choisis.isEmpty) return;
    final List<String> ids = <String>[..._choisis.keys];
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    setState(() => _relanceEnCours = true);
    try {
      final ReponseGeste r = await ref
          .read(portPlacementProvider)
          .relancerAPlacer(ids, cle: const Uuid().v4());
      avis.dire(phraseRelance(r));
      if (!mounted) return;
      ref.invalidate(elevesPremierePageProvider(requete));
      setState(() {
        _relanceEnCours = false;
        _choisis.clear();
        _suite = <LigneEleve>[];
        _curseur = null;
      });
    } on Object catch (e) {
      avis.dire(t.ge.eleves.relance.echec(cause: messageDeRefus(e)));
      if (mounted) setState(() => _relanceEnCours = false);
    }
  }

  void _basculer(LigneEleve e) => setState(() {
    _bilan = null;
    if (_choisis.remove(e.id) == null) _choisis[e.id] = e;
  });

  void _basculerTous(List<LigneEleve> lignes, {required bool cocher}) =>
      setState(() {
        _bilan = null;
        for (final LigneEleve e in lignes) {
          if (cocher) {
            _choisis[e.id] = e;
          } else {
            _choisis.remove(e.id);
          }
        }
      });

  static String _nomDe(LigneEleve e) => nomComplet(e.prenom, e.nom);

  Future<void> _ecrireAuxFamilles() async {
    final Set<String> servis = await ecrireAuxFamilles(
      context,
      familles: <FamilleAEcrire>[
        for (final LigneEleve e in _choisis.values)
          if (e.famille case final MarqueFamille m)
            (foyer: m.id, nom: t.ge.eleves.familleNom(nom: m.nom)),
      ],
      exclues: <Exclue>[
        for (final LigneEleve e in _choisis.values)
          if (e.famille == null)
            (nom: _nomDe(e), raison: t.choisir.raisons.sansFamille),
      ],
    );
    if (servis.isEmpty || !mounted) return;
    setState(
      () => _choisis.removeWhere(
        (String _, LigneEleve e) => servis.contains(e.famille?.id),
      ),
    );
  }

  /// « Ajouter a une classe » : les eleves acceptes et sans classe ; les
  /// autres sont nommes, avec leur situation.
  Future<void> _ouvrirPlacement() async {
    final List<LigneEleve> possibles = <LigneEleve>[
      for (final LigneEleve e in _choisis.values)
        if (e.phase == PhaseEleve.accepteSansClasse) e,
    ];
    final bool oui = await annoncerExclues(
      context,
      titre: t.choisir.actions.classe,
      faisables: possibles.length,
      exclues: <Exclue>[
        for (final LigneEleve e in _choisis.values)
          if (e.phase != PhaseEleve.accepteSansClasse)
            (
              nom: _nomDe(e),
              raison: e.phase == PhaseEleve.enClasse
                  ? t.choisir.raisons.dejaEnClasse
                  : '${libellePhase(e.phase).toLowerCase()}.',
            ),
      ],
    );
    if (!oui || !mounted) return;
    setState(() {
      _placementEcrit = false;
      _aPlacer = <SujetAPlacer>[
        for (final LigneEleve e in possibles)
          SujetAPlacer(
            cle: e.id,
            prenom: e.prenom,
            eleveId: e.id,
            enfant: e.mineur,
            photo: e.photo,
          ),
      ];
    });
  }

  void _fermerPlacement(RequeteEleves requete, {bool fait = false}) {
    final bool ecrit = fait || _placementEcrit;
    setState(() {
      _aPlacer = null;
      _placementEcrit = false;
      if (!ecrit) return;
      _choisis.clear();
      _suite = <LigneEleve>[];
      _curseur = null;
    });
    if (ecrit) ref.invalidate(elevesPremierePageProvider(requete));
  }

  Widget _pagePlacement(RequeteEleves requete, List<SujetAPlacer> sujets) =>
      PageShell(
        titre: t.ge.placement.titreGroupe(n: sujets.length),
        onRetour: () => _fermerPlacement(requete),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppPage.largeurReglages,
            ),
            child: PanneauPlacerGroupe(
              sujets: sujets,
              motif: t.choisir.motifPlacer,
              onEcrit: () => _placementEcrit = true,
              onFait: (RetourAvis r) {
                final AvisEphemereControleur avis = ref.read(
                  avisEphemereProvider.notifier,
                );
                if (r.nature == NatureAvis.reussite) {
                  avis.reussite(r.message);
                } else {
                  avis.echec(r.message);
                }
                _fermerPlacement(requete, fait: true);
              },
            ),
          ),
        ),
      );

  /// La barre des eleves coches ; [lignes] : ceux qui sont a l'ecran.
  Widget? _barre(RequeteEleves requete, List<LigneEleve> lignes) {
    if (_choisis.isEmpty) return null;
    final CapacitesDirection cap =
        ref.watch(capacitesEffectivesProvider).value ??
        CapacitesDirection.aucune;
    final verbes = t.choisir.actions;
    final int ici = lignes
        .where((LigneEleve e) => _choisis.containsKey(e.id))
        .length;
    return BarreChoix(
      cleBarre: ElevesPage.cleBarreSelection,
      compte: t.ge.eleves.choisis(n: _choisis.length),
      nombre: _choisis.length,
      surLaPage: ici,
      nombreTout: lignes.length,
      onToutCocher: ici == lignes.length
          ? null
          : () => _basculerTous(lignes, cocher: true),
      onRelacher: () => setState(_choisis.clear),
      actions: <ActionChoix>[
        ...actionExporter(
          context,
          ref,
          sujet: SujetExport.eleve,
          liste: () => _sourceImprimee(requete, lignes, lignes.length),
        ),
        if (cap.a(CapaciteDirection.messagesEcrireFamilles))
          ActionChoix(
            libelle: verbes.ecrire,
            onPress: () => unawaited(_ecrireAuxFamilles()),
          ),
        if (cap.a(CapaciteDirection.classesPlacer))
          ActionChoix(
            libelle: verbes.classe,
            onPress: () => unawaited(_ouvrirPlacement()),
          ),
        // La relance groupee, seulement quand tous les eleves choisis sont
        // « A placer ».
        if (_choisis.length <= ElevesPage.plafondRelance &&
            _choisis.values.every(
              (LigneEleve e) => situationDe(e) == SituationEleve.aPlacer,
            ))
          ActionChoix(
            cle: ElevesPage.cleRelancer,
            libelle: t.ge.eleves.relance.envoyer,
            enCours: _relanceEnCours,
            onPress: () => unawaited(_relancer(requete)),
          ),
        ActionChoix(
          cle: ElevesPage.cleSupprimerSelection,
          libelle: verbes.supprimer,
          destructive: true,
          enCours: _suppressionEnCours,
          onPress: () => unawaited(_supprimerSelection(requete)),
        ),
      ],
    );
  }

  /// Ouvre « Mes vues » (ligne 86).
  Future<void> _ouvrirVues(RequeteEleves requete) async {
    final Map<String, Object?>? choisie =
        await AppBottomSheet.ouvrir<Map<String, Object?>>(
          context,
          titre: t.ge.eleves.vuesListe.titre,
          libelleFermer: t.ge.eleves.vuesListe.fermer,
          constructeur: (BuildContext _) =>
              FeuilleVuesEleves(requete: requete.versVue()),
        );
    if (choisie == null || !mounted) return;
    _appliquerVue(choisie);
  }

  void _appliquerVue(Map<String, Object?> v) {
    final Object? f = v['filtre'];
    final FiltreEleves filtre = f is Map
        ? FiltreEleves.depuisJson(Map<String, Object?>.from(f))
        : const FiltreEleves();
    setState(() {
      _vue = ElevesPage.vueDeAdresse(v['vue'] as String?) ?? VueEleves.tous;
      _parFamille = v['tri'] == TriEleves.famille.valeurSql;
      _classe = filtre.classe;
      _foyer = filtre.foyer;
      _signal = filtre.signal;
      _mesDossiers = filtre.mesDossiers;
      _fuseau = filtre.fuseauAConfirmer;
      _responsable = filtre.responsable;
    });
  }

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
          avant.fuseauAConfirmer != requete.fuseauAConfirmer ||
          avant.responsable != requete.responsable) {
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
    for (final LigneEleve e in <LigneEleve>[
      ...?premiere.value?.lignes,
      ..._suite,
    ]) {
      if ((e.responsableId, e.responsable)
          case (final String id, final String nom) when nom.isNotEmpty) {
        _responsablesVus[id] = nom;
      }
    }
    if (_aPlacer case final List<SujetAPlacer> sujets) {
      return _pagePlacement(requete, sujets);
    }
    final Widget barre = BarreRechargement(actif: _lecture.recharge);
    final bool bureau = DataCollection.enTableau(context);
    final List<Widget> menus = _menus();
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
          _corps(page, requete, bureau, bureau ? const <Widget>[] : menus),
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
      // Les menus sont sur la ligne du titre ; ceux qui n'y tiennent pas
      // (une valeur longue retenue, un texte agrandi) sont sous « Plus ».
      actionsEntete: <Widget>[
        if (bureau) RangeeFiltres(visiblesMax: menus.length, filtres: menus),
      ],
      // Le tableau porte son propre defilement (la tete de la page avec lui) ;
      // le regroupement par famille, lui, defile avec la page : une seule
      // barre de defilement par ecran.
      defilante: _parFamille,
      // La barre des personnes cochees reste a l'ecran : posee en tete de la
      // liste, elle poussait les lignes sous le doigt puis partait en defilant.
      actionsCollees: true,
      actions: _barre(requete, <LigneEleve>[
        ...?premiere.value?.lignes,
        ..._suite,
      ]),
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

  /// Les menus : classe, paiement, suivi, famille, « Qui s'en occupe ».
  List<Widget> _menus() {
    final List<GroupeAdmin> classes =
        ref.watch(groupesProvider).value ?? const <GroupeAdmin>[];
    final List<FamilleChoix> familles =
        ref.watch(famillesChoixProvider).value ?? const <FamilleChoix>[];
    return <Widget>[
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
        // Un suivi retenu n'allume pas le paiement.
        valeur: _signal == 'paiement_retard' ? _signal : null,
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
      _filtreResponsable(),
    ];
  }

  /// « Qui s'en occupe ».
  Widget _filtreResponsable() => MenuFiltre<String>(
    key: ElevesPage.cleResponsable,
    libelle: t.ge.eleves.filtre.responsable,
    valeur: _responsable,
    onChoix: (String? v) => setState(() => _responsable = v),
    entrees: <EntreeFiltre<String>>[
      EntreeFiltre<String>(
        valeur: null,
        libelle: t.ge.eleves.filtre.responsableTous,
      ),
      EntreeFiltre<String>(
        valeur: FiltreEleves.aucunResponsable,
        libelle: t.ge.eleves.filtre.responsableAucun,
      ),
      for (final MapEntry<String, String> r
          in _responsablesVus.entries.toList()
            ..sort((a, b) => a.value.compareTo(b.value)))
        EntreeFiltre<String>(valeur: r.key, libelle: r.value),
    ],
  );

  /// « Mes vues ».
  Widget _boutonVues(RequeteEleves requete) => ActionPrincipale(
    key: ElevesPage.cleMesVues,
    libelle: t.ge.eleves.vuesListe.bouton,
    niveau: NiveauAction.secondaire,
    compacte: true,
    pleineLargeur: false,
    onPress: () => unawaited(_ouvrirVues(requete)),
  );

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

  /// La liste de l'ecran, a imprimer : memes filtres, meme ordre.
  SourceListe _sourceImprimee(
    RequeteEleves requete,
    List<LigneEleve> lues,
    int total,
  ) => sourceEleves(
    lues: lues,
    total: total,
    cochees: _choisis.values,
    precision: requete.vue == VueEleves.tous ? null : _libelleVue(requete.vue),
    page: (String? curseur) => ref
        .read(portElevesProvider)
        .lister(
          requete.vue,
          recherche: requete.recherche.isEmpty ? null : requete.recherche,
          filtre: requete.filtre,
          tri: requete.tri,
          curseur: curseur,
          taille: 100,
        ),
  );

  /// [menus] : ceux que la ligne du titre ne porte pas ; ils suivent les puces.
  Widget _commandes(
    RequeteEleves requete,
    bool bureau,
    List<Widget> menus,
    PageCurseur<LigneEleve> page,
  ) {
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    final Widget vues = SelecteurSection<VueEleves>(
      key: const ValueKey<String>('eleves-vues'),
      libelle: t.ge.eleves.vues,
      menuAuContenu: !telephone,
      epouseSegments: !telephone,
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
            // Un effectif s'ecrit en entier.
            compteurEntier: true,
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
    // Une liste vide ne s'imprime pas.
    final Widget imprimer = page.lignes.isEmpty
        ? const SizedBox.shrink()
        : LienExporter(
            sujet: SujetExport.eleve,
            liste: () => _sourceImprimee(requete, <LigneEleve>[
              ...page.lignes,
              ..._suite,
            ], page.total),
          );
    if (!telephone) {
      // Au bureau, la ligne du titre garde les menus (avec la recherche, la
      // coque ecrasait le titre a 1280 et debordait a 1440) ; sur une tablette,
      // ils suivent les quatre puces, sous « Plus ».
      return Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
        child: RangeeCommandes(
          vues: vues,
          recherche: recherche,
          largeurMinRecherche: ChampRecherche.largeurMinimale(
            context,
            t.ge.eleves.recherche,
            aide: t.ge.eleves.rechercheAide,
          ),
          filtres: RangeeFiltres(
            visiblesMax: bureau
                ? 1 + pastilles.length
                : RenduRangeeFiltres.puces,
            filtres: <Widget>[parFamille, ...pastilles, ...menus],
          ),
          actions: bureau
              ? <Widget>[imprimer, _boutonVues(requete)]
              : <Widget>[_boutonVues(requete), imprimer],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        vues,
        Ecart.vMd,
        // La recherche garde toute la largeur (son indication n'est jamais
        // coupee a 320 px) ; « Mes vues » dessous, au debut de la ligne : la
        // rangee ne porte que des puces de filtre.
        recherche,
        Ecart.vSm,
        Wrap(
          spacing: AppSpacing.lg,
          children: <Widget>[_boutonVues(requete), imprimer],
        ),
        Ecart.vSm,
        // Verificateur de #951 : au telephone, le mode liste (trois puces puis
        // « Plus ») ; la rangee ne defile plus en largeur et aucune puce n'est
        // coupee.
        RangeeFiltres(filtres: <Widget>[parFamille, ...pastilles, ...menus]),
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

  Widget _corps(
    PageCurseur<LigneEleve> page,
    RequeteEleves requete,
    bool bureau,
    List<Widget> menus,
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
        if (_bilan case final BilanSuppression bilan) ...<Widget>[
          VueBilanSuppression(
            bilan: bilan,
            onFermer: () => setState(() => _bilan = null),
          ),
          Ecart.vMd,
        ],
        _commandes(requete, bureau, menus, page),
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
    // L'entree se propose selon la capacite et le reseau, lus ici, dans le
    // build ; le numero n'est lu qu'au toucher.
    final bool whatsapp = whatsappDansLesListes(ref);
    return DataCollection<LigneEleve>(
      key: ValueKey<String>('eleves-table-${requete.hashCode}'),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      lignes: lignes,
      cle: (LigneEleve e) => ElevesPage.cleLigne(e.id),
      colonnes: _colonnes(noms),
      onSelectionner: _ouvrir,
      // Une case par ligne ; « Cocher la page » = la page lue seulement.
      selection: SelectionCollection<LigneEleve>(
        estCochee: (LigneEleve e) => _choisis.containsKey(e.id),
        onBasculer: _basculer,
        onBasculerPage: (bool cocher) => _basculerTous(lignes, cocher: cocher),
        libelleLigne: (LigneEleve e) => nomComplet(e.prenom, e.nom),
      ),
      // « Supprimer ce compte » : le geste de l'ancienne page Comptes, avec sa
      // confirmation et sa double verification. « Ecrire sur WhatsApp » avant
      // lui (les destructives en dernier), la meme entree dans la liste filtree
      // « Paiement en retard ».
      actionsLigne: (BuildContext _, LigneEleve e) => MenuActions(
        points: true,
        objet: nomComplet(e.prenom, e.nom),
        actions: <EntreeAction>[
          if (whatsapp)
            entreeEcrireWhatsapp(
              () => unawaited(
                ecrireSurWhatsapp(ref, (candidatureId: null, profilId: e.id)),
              ),
            ),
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

  List<ColonneDonnees<LigneEleve>> _colonnes(
    Map<String, LigneNomAVerifier> noms,
  ) => <ColonneDonnees<LigneEleve>>[
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.eleve,
      role: RoleColonne.identifiante,
      flex: 238,
      // Le cercle et « Amine Exemple » sur une ligne.
      largeurMin: 176,
      partTablette: 4,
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
      flex: 212,
      largeurMin: 182,
      partTablette: 3,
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
      flex: 100,
      // Un nom de classe (« Souleymane ») entier.
      largeurMin: 86,
      // Sans classe : la phrase d'etat de la colonne Situation le dit deja.
      // Au telephone, la phrase d'etat dit deja la classe : pas de redite.
      texte: (LigneEleve e) => DataCollection.enTableau(context)
          // « dimanche 15 h » ne laisse pas « h » seul a la ligne.
          ? LibellesGroupe.insecable(e.classe?.libelle ?? '')
          : '',
    ),
    ColonneDonnees<LigneEleve>(
      titre: t.ge.eleves.col.situation,
      role: RoleColonne.aPart,
      flex: 340,
      // « Sans classe depuis le 6 sept. 2026 » sur une ligne.
      largeurMin: 208,
      partTablette: 4,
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
      flex: 98,
      // Une date entiere, a la taille des autres (« 20 sept. 2026 »).
      largeurMin: 94,
      tabulaire: true,
      ligneDense: false,
      texte: (LigneEleve e) =>
          e.entreLe == null ? '' : dateInsecable(e.entreLe!),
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
            estCoche: (LigneEleve e) => _choisis.containsKey(e.id),
            onBasculer: _basculer,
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
/// d'etat du serveur, qui dit la phase : elle n'est plus une pastille. Un
/// signal qui reprend le mot de la phase n'est pas redit.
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
    // (ligne 16) ; la classe, ecrite dans sa colonne, n'y est pas repetee. Tue
    // quand elle ne redirait que la pastille.
    final String? phrase = classeColonne && DataCollection.enTableau(context)
        ? phraseEtatLigne(eleve)
        : phraseSousPastille(
            eleve.etat,
            phase: eleve.phase,
            classe: eleve.classe?.libelle,
            classeAPart: classe != null,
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
        if (choixAMontrer(eleve.choixCours, eleve.phase)
            case final String choix) ...<Widget>[
          Ecart.vXs,
          Text(choix, style: Theme.of(context).textTheme.bodySmall),
          LigneCreneauChoisi(
            eleveId: eleve.id,
            haut: AppSpacing.xs,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        // La relance, ecrite sur la ligne.
        if (eleve.relanceLe case final DateTime d
            when situation == SituationEleve.aPlacer) ...<Widget>[
          Ecart.vXs,
          Text(
            t.ge.eleves.relance.envoyesLe(date: dateInsecable(d)),
            key: ValueKey<String>('eleves-relance-${eleve.id}'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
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
    required this.estCoche,
    required this.onBasculer,
    super.key,
  });

  final bool Function(LigneEleve) estCoche;
  final void Function(LigneEleve) onBasculer;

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
          LigneCochable(
            cochee: estCoche(e),
            nom: nomComplet(e.prenom, e.nom),
            onBasculer: () => onBasculer(e),
            child: _LigneEleveCarte(
              key: ElevesPage.cleLigne(e.id),
              eleve: e,
              nom: noms[e.id],
              onOuvrir: () => onOuvrir(e),
            ),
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

/// « Mes vues » : les vues enregistrees de la personne, chacune ouvre la liste
/// telle qu'elle a ete gardee (situation, tri, filtres ; jamais la recherche) ;
/// « Enregistrer cette vue » garde la liste courante sous un nom. La feuille
/// rend la vue choisie, ou rien.
class FeuilleVuesEleves extends ConsumerStatefulWidget {
  /// Cree la feuille ; [requete] est la liste courante (`versVue`).
  const FeuilleVuesEleves({required this.requete, super.key});

  /// La liste courante, a enregistrer.
  final Map<String, Object?> requete;

  /// La cle du champ du nom.
  static const Key cleNom = ValueKey<String>('vues-nom');

  /// La cle de « Enregistrer cette vue ».
  static const Key cleEnregistrer = ValueKey<String>('vues-enregistrer');

  /// La cle d'une vue a ouvrir.
  static Key cleVue(String id) => ValueKey<String>('vues-ouvrir-$id');

  /// La cle de « Retirer » d'une vue.
  static Key cleRetirer(String id) => ValueKey<String>('vues-retirer-$id');

  @override
  ConsumerState<FeuilleVuesEleves> createState() => _FeuilleVuesElevesState();
}

class _FeuilleVuesElevesState extends ConsumerState<FeuilleVuesEleves> {
  late Future<List<VueEnregistree>> _vues = _lire();
  final TextEditingController _nom = TextEditingController();
  String? _erreurNom;
  bool _enCours = false;

  /// La vue dont le retrait attend le serveur. Retirer est un retrait : on
  /// attend, l'attente se voit sur la ligne, un second appui ne part pas.
  String? _retrait;

  Future<List<VueEnregistree>> _lire() =>
      ref.read(portElevesProvider).mesVues();

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  String _phraseRefus(Object e) {
    final k = t.ge.eleves.vuesListe;
    if (e is GesteRefuse) {
      switch (e.code) {
        case 'nom_invalide':
          return k.nomInvalide;
        case 'trop_de_vues':
          return k.tropDeVues(max: '${e.params['max'] ?? ''}');
      }
    }
    return k.echec(cause: messageDeRefus(e));
  }

  Future<void> _enregistrer() async {
    if (_enCours) return;
    final String nom = _nom.text.trim();
    final k = t.ge.eleves.vuesListe;
    if (nom.isEmpty || nom.length > 60) {
      setState(() => _erreurNom = k.nomInvalide);
      return;
    }
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    setState(() {
      _enCours = true;
      _erreurNom = null;
    });
    try {
      final ReponseGeste r = await ref
          .read(portElevesProvider)
          .enregistrerVue(nom, widget.requete);
      avis.dire(
        r.code == 'remplacee' ? k.remplacee(nom: nom) : k.enregistree(nom: nom),
      );
      if (!mounted) return;
      _nom.clear();
      setState(() {
        _enCours = false;
        _vues = _lire();
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreurNom = _phraseRefus(e);
      });
    }
  }

  Future<void> _retirer(VueEnregistree v) async {
    if (_retrait != null) return;
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    setState(() => _retrait = v.id);
    try {
      await ref.read(portElevesProvider).retirerVue(v.id);
      avis.dire(t.ge.eleves.vuesListe.retiree(nom: v.nom));
    } on Object catch (e) {
      avis.echec(_phraseRefus(e));
    }
    if (!mounted) return;
    setState(() {
      _retrait = null;
      _vues = _lire();
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.vuesListe;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.intro, style: textes.bodyMedium),
        Ecart.vLg,
        FutureBuilder<List<VueEnregistree>>(
          future: _vues,
          builder: (BuildContext _, AsyncSnapshot<List<VueEnregistree>> s) {
            if (s.hasError) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(k.echecLecture, style: textes.bodyMedium),
                  Ecart.vSm,
                  LienFleche(
                    libelle: k.reessayer,
                    fleche: false,
                    onPress: () => setState(() {
                      _vues = _lire();
                    }),
                  ),
                ],
              );
            }
            final List<VueEnregistree>? vues = s.data;
            if (vues == null) return const Skeleton.texte(lignes: 2);
            if (vues.isEmpty) return Text(k.vide, style: textes.bodyMedium);
            return CarteLignes(
              lignes: <Widget>[
                for (final VueEnregistree v in vues)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: LienFleche(
                          key: FeuilleVuesEleves.cleVue(v.id),
                          libelle: v.nom,
                          libelleSemantique: k.ouvrir(nom: v.nom),
                          onPress: () => Navigator.of(context).pop(v.requete),
                        ),
                      ),
                      Ecart.hSm,
                      // Verificateur de #954 : le lien ne redit pas le nom
                      // (un nom de 60 signes debordait ; a 320 px le nom
                      // s'ecrivait une lettre par ligne) ; le lecteur d'ecran
                      // l'entend dans le libelle semantique.
                      LienFleche(
                        key: FeuilleVuesEleves.cleRetirer(v.id),
                        libelle: k.retirerCourt,
                        libelleSemantique: k.retirer(nom: v.nom),
                        fleche: false,
                        enCours: _retrait == v.id,
                        // Jamais grise (regle `bouton-grise`) : pendant un
                        // retrait, `_retirer` ignore tout autre appui.
                        onPress: () => unawaited(_retirer(v)),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
        Ecart.vXl,
        ChampEtiquete(
          cleChamp: FeuilleVuesEleves.cleNom,
          libelle: k.nom,
          controller: _nom,
          erreur: _erreurNom,
          onChanged: (String _) => setState(() => _erreurNom = null),
        ),
        Ecart.vMd,
        ActionPrincipale(
          key: FeuilleVuesEleves.cleEnregistrer,
          libelle: k.enregistrer,
          niveau: NiveauAction.secondaire,
          enCours: _enCours,
          onPress: () => unawaited(_enregistrer()),
        ),
      ],
    );
  }
}
