// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS (decision du directeur du
// 28/11/2026, etude §7 et §9, CONTRAT-V1 §3.2) : « Inscriptions », la seule
// page des personnes qui ne sont pas encore dans l'effectif officiel. Une
// liste pleine page, une file a la fois (a decider, a completer, acceptees,
// refusees, retirees, interrompues, toutes), la demande s'ouvre en page
// (`dossier_inscription_page.dart`). La liste est la page : une seule barre de
// defilement, la tete defile avec elle (DECISION-DEFILEMENT-2026-11-01).
//
// Le serveur decide de tout (`lister_arrivees`, curseur par cle) ; l'ecran lit
// le port des arrivees (`PortArrivees`) et ne lit jamais un role : chaque geste
// se montre selon une capacite (`CapacitesDirection`).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/admission/port_admissions_direction.dart';
import '../../core/documents/liste_imprimee.dart'
    show SourceListe, portListeImprimeeProvider;
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/capacites_effectives.dart';
import '../../core/gestion_eleves/derniere_lecture.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart' show LigneEleve;
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/gestion_eleves/port_compteurs.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pied_de_liste.dart';
import '../../core/widgets/puce_filtre_actif.dart';
import '../../core/widgets/rangee_commandes.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_demandes_creneaux/ligne_creneau_choisi.dart';
import '../exporter/exporter.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/actions_groupees.dart';
import '../selection_personnes/barre_choix.dart';
import '../selection_personnes/lecture_personnes.dart';
import 'etat_inscriptions.dart';
import 'libelles_inscriptions.dart';
import 'panneau_ecrire_groupe.dart';
import 'panneaux_groupes.dart';

enum _Mode { liste, placer, ecrire }

/// « Inscriptions » : les demandes des familles et des eleves adultes.
class InscriptionsPage extends ConsumerStatefulWidget {
  /// Cree la page, ouverte sur [vue] et sur la recherche [recherche].
  const InscriptionsPage({
    super.key,
    this.vue = VueArrivees.aDecider,
    this.recherche = '',
    this.type,
  });

  /// La file ouverte (`?vue=`).
  final VueArrivees vue;

  /// Ce qui est cherche d'avance (`?q=`).
  final String recherche;

  /// Un type d'avance (`?type=famille|eleve_adulte`).
  final PopulationAdmission? type;

  /// La cle de la ligne d'une demande, pour les tests.
  static ValueKey<String> cleLigne(String reference) =>
      ValueKey<String>('inscription-$reference');

  /// La cle du champ de recherche, pour les tests.
  static const ValueKey<String> cleRecherche = ValueKey<String>(
    'inscriptions-recherche',
  );

  @override
  ConsumerState<InscriptionsPage> createState() => _InscriptionsPageState();
}

class _InscriptionsPageState extends ConsumerState<InscriptionsPage>
    with LectureDesChoisis<InscriptionsPage> {
  /// La largeur de la recherche dans le panneau des filtres, au bureau.
  static const double _largeurRecherche = 320;

  late VueArrivees _vue = widget.vue;
  late final TextEditingController _recherche = TextEditingController(
    text: widget.recherche,
  );
  late String _rechercheAppliquee = widget.recherche.trim();
  late FiltreArrivees _filtre = FiltreArrivees(type: widget.type);
  bool _filtresOuverts = false;
  _Mode _mode = _Mode.liste;
  String? _retour;
  NatureAvis _natureRetour = NatureAvis.information;

  /// Le numero du dernier retour d'un geste : un meme message redit (deux
  /// echecs de suite) est remontre, le retour etant recree.
  int _numeroRetour = 0;

  /// Les curseurs des pages deja lues : `_curseurs[i]` ouvre la page `i`.
  List<String?> _curseurs = <String?>[null];
  int _page = 0;
  Timer? _delaiRecherche;

  /// La derniere page lue : elle reste affichee pendant le rechargement.
  final DerniereLecture<PageCurseur<LigneArrivee>> _lecture =
      DerniereLecture<PageCurseur<LigneArrivee>>();

  /// Le champ de recherche garde son etat et son focus, ou qu'il soit pose.
  final GlobalKey _cleChampRecherche = GlobalKey();

  /// La selection : la demande par son identifiant.
  final Map<String, LigneArrivee> _choisies = <String, LigneArrivee>{};

  /// Un placement groupe a deja ecrit (au moins un eleve place) : revenir a
  /// la liste, meme sans « Fermer », la relit et retire la selection.
  bool _groupeEcrit = false;

  /// Les demandes dont l'e-mail est parti : elles ne restent pas cochees.
  final Set<String> _servies = <String>{};

  /// Un envoi groupe est en cours : la page ne se quitte pas au milieu.
  bool _envoiGroupe = false;

  @override
  void didUpdateWidget(InscriptionsPage ancien) {
    super.didUpdateWidget(ancien);
    // Un lien de la barre laterale change la file sans reconstruire la page.
    if (ancien.vue != widget.vue) _changerVue(widget.vue, depuisAdresse: true);
  }

  @override
  void dispose() {
    _delaiRecherche?.cancel();
    _recherche.dispose();
    super.dispose();
  }

  CleArrivees get _cle => (
    vue: _vue,
    recherche: _rechercheAppliquee,
    filtre: _filtre,
    curseur: _curseurs[_page],
    taille: taillePageInscriptions,
  );

  /// Un filtre, une recherche ou une file qui change retire la selection, et le
  /// dit ; un changement de page la garde.
  void _repartir() {
    _curseurs = <String?>[null];
    _page = 0;
    if (_choisies.isNotEmpty) {
      _choisies.clear();
      _retour = t.ge.inscriptions.selection.retiree;
      _natureRetour = NatureAvis.information;
    }
  }

  void _changerVue(VueArrivees v, {bool depuisAdresse = false}) {
    if (v == _vue) return;
    setState(() {
      _vue = v;
      _repartir();
    });
    if (!depuisAdresse) {
      // L'adresse suit la file : un lien la rouvre, le retour y revient.
      GoRouter.of(context)
          .replace<void>(RoutesGestionEleves.inscriptionsVue(v.code));
    }
  }

  /// Le texte cherche : en dessous de deux lettres, rien ne part.
  static String _termeRecherche(String saisie) {
    final String q = saisie.trim();
    return q.length >= 2 ? q : '';
  }

  void _chercher(String texte) {
    _delaiRecherche?.cancel();
    _delaiRecherche = Timer(AppMouvement.delaiRecherche, () {
      if (!mounted) return;
      final String q = _termeRecherche(texte);
      if (q == _rechercheAppliquee) return;
      setState(() {
        _rechercheAppliquee = q;
        _repartir();
      });
    });
  }

  void _appliquer(FiltreArrivees f) => setState(() {
    _filtre = f;
    _repartir();
  });

  void _toutEffacer() {
    _recherche.clear();
    setState(() {
      _rechercheAppliquee = '';
      _filtre = const FiltreArrivees();
      _repartir();
    });
  }

  void _ouvrir(LigneArrivee l) {
    unawaited(
      GoRouter.of(context).push(
        RoutesGestionEleves.inscriptionPour(
          l.reference,
          vue: _vue.code,
          recherche: _rechercheAppliquee,
        ),
      ),
    );
  }

  void _relire() => ref.invalidate(pageArriveesProvider);

  /// La nature vient de l'appelant, selon le code rendu : un refus (meme
  /// partiel) ou un envoi non fait est un echec, jamais une coche.
  void _apresGeste(RetourAvis retour) {
    setState(() {
      _relacherServies(tout: _mode == _Mode.placer);
      _mode = _Mode.liste;
      _groupeEcrit = false;
      _numeroRetour++;
      _retour = retour.message;
      _natureRetour = retour.nature;
    });
    relireInscriptions(ref);
  }

  /// Le retour de la page d'une operation groupee. Si un placement a deja
  /// ete ecrit, la liste et la selection d'avant sont perimees : on relit et
  /// on retire la selection ; sinon la selection reste, rien n'a change.
  /// Seules les demandes qui n'ont rien recu restent cochees.
  void _relacherServies({required bool tout}) {
    tout ? _choisies.clear() : _servies.forEach(_choisies.remove);
    _servies.clear();
  }

  void _revenirALaListe() {
    final bool ecrit = _groupeEcrit;
    setState(() {
      _mode = _Mode.liste;
      _groupeEcrit = false;
      _relacherServies(tout: ecrit);
    });
    if (ecrit) relireInscriptions(ref);
  }

  int get _retenus =>
      (_filtre.type != null ? 1 : 0) + (_filtre.mesDossiers ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final CapacitesDirection cap =
        ref.watch(capacitesEffectivesProvider).value ??
        CapacitesDirection.aucune;
    if (_mode != _Mode.liste) {
      return _pageGroupe(cap);
    }
    final AsyncValue<PageCurseur<LigneArrivee>> lecture = _lecture.lire(
      ref.watch(pageArriveesProvider(_cle)),
    );
    return PageShell(
      // Avec l'adresse nue, la sous-navigation du telephone prenait la file par
      // defaut et disait « A decider » sur Acceptees, Retirees ou Toutes.
      entete: SousNavigationDuDomaine(
        domaine: AdminDomaine.inscriptions,
        chemin: RoutesGestionEleves.inscriptionsVue(_vue.code),
        // LOT 4 quater : Acceptees, Retirees et Toutes ne sont pas dans la
        // barre laterale (CONTRAT-V1 §4.5) ; au telephone, le selecteur nomme
        // quand meme la file ouverte, jamais « Sections de la page ».
        pageHorsTable: (
          libelle: libelleVue(_vue),
          chemin: RoutesGestionEleves.inscriptionsVue(_vue.code),
        ),
      ),
      titre: t.ge.inscriptions.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      actionsEntete: <Widget>[
        if (DataCollection.enTableau(context))
          RangeeFiltres.bascule(
            key: const ValueKey<String>('inscriptions-bascule-filtres'),
            ouverts: _filtresOuverts,
            retenus: _retenus,
            onBasculer: () =>
                setState(() => _filtresOuverts = !_filtresOuverts),
          ),
      ],
      // `DataCollection` porte son propre defilement.
      defilante: false,
      // La barre des demandes cochees reste a l'ecran, sous la liste.
      actions: _barreSelection(
        cap,
        lecture.value?.lignes ?? const <LigneArrivee>[],
      ),
      child: ColonneCorps(
        children: <Widget>[
          BarreRechargement(actif: _lecture.recharge),
          Expanded(
            child: BlocAsynchrone<PageCurseur<LigneArrivee>>(
              valeur: lecture,
              squelette: LayoutBuilder(
                builder: (BuildContext _, BoxConstraints contraintes) {
                  final double pas =
                      AppMetriques.of(context).cibleTactile + AppSpacing.sm;
                  final int n = contraintes.hasBoundedHeight
                      ? (contraintes.maxHeight / pas).floor().clamp(2, 10)
                      : 6;
                  return Skeleton.tableDense(lignes: n);
                },
              ),
              titreEchec: t.ge.inscriptions.erreurLecture,
              onReessayer: _relire,
              construire: (PageCurseur<LigneArrivee> page) => _corps(page, cap),
            ),
          ),
        ],
      ),
    );
  }

  // ----- la liste -----

  Widget _commandes(PageCurseur<LigneArrivee> page, CapacitesDirection cap) {
    final bool bureau = DataCollection.enTableau(context);
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    final CompteursGestion? compteurs = ref
        .watch(compteursGestionProvider)
        .value;
    int? nombre(VueArrivees v) => switch (v) {
      VueArrivees.aDecider => compteurs?.aDecider,
      VueArrivees.aCompleter => compteurs?.aCompleter,
      VueArrivees.interrompues => compteurs?.interrompues,
      _ => null,
    };
    final Widget vues = SelecteurSection<VueArrivees>(
      key: const ValueKey<String>('inscriptions-vues'),
      libelle: t.ge.inscriptions.vuesLibelle,
      menuAuContenu: !telephone,
      epouseSegments: !telephone,
      valeur: _vue,
      onChange: _changerVue,
      sections: <Segment<VueArrivees>>[
        for (final VueArrivees v in VueArrivees.values)
          Segment<VueArrivees>(
            valeur: v,
            libelle: libelleVue(v),
            // Le nombre est une pastille, jamais « (3) » dans le texte ; le
            // lecteur d'ecran entend la phrase entiere.
            compteur: nombre(v),
            libelleLu: (nombre(v) ?? 0) > 0
                ? t.ge.inscriptions.vueNombre(
                    vue: libelleVue(v),
                    n: '${nombre(v)}',
                  )
                : null,
          ),
      ],
    );
    final Widget recherche = KeyedSubtree(
      key: _cleChampRecherche,
      child: ChampRecherche(
        cleChamp: InscriptionsPage.cleRecherche,
        cleEffacer: const ValueKey<String>('inscriptions-recherche-effacer'),
        controleur: _recherche,
        libelle: t.ge.inscriptions.rechercher,
        aide: t.ge.inscriptions.rechercheAide,
        onChange: _chercher,
        onValider: (String v) {
          _delaiRecherche?.cancel();
          final String q = _termeRecherche(v);
          if (q == _rechercheAppliquee) return;
          setState(() {
            _rechercheAppliquee = q;
            _repartir();
          });
        },
      ),
    );
    final RangeeFiltres filtres = RangeeFiltres(
      replier: !telephone && !bureau,
      enPanneau: bureau,
      filtres: <Widget>[
        MenuFiltre<PopulationAdmission>(
          key: const ValueKey<String>('inscriptions-filtre-type'),
          libelle: t.ge.inscriptions.filtres.type,
          valeur: _filtre.type,
          onChoix: (PopulationAdmission? p) =>
              _appliquer(_filtre.avec(type: p, sansType: p == null)),
          entrees: <EntreeFiltre<PopulationAdmission>>[
            EntreeFiltre<PopulationAdmission>(
              valeur: null,
              libelle: t.ge.inscriptions.filtres.typeTous,
            ),
            EntreeFiltre<PopulationAdmission>(
              valeur: PopulationAdmission.famille,
              libelle: t.ge.inscriptions.filtres.typeFamille,
            ),
            EntreeFiltre<PopulationAdmission>(
              valeur: PopulationAdmission.eleveAdulte,
              libelle: t.ge.inscriptions.filtres.typeAdulte,
            ),
          ],
        ),
        FilterPill(
          key: const ValueKey<String>('inscriptions-filtre-mes-dossiers'),
          libelle: t.ge.inscriptions.filtres.mesDossiers,
          retenue: _filtre.mesDossiers,
          onPress: () =>
              _appliquer(_filtre.avec(mesDossiers: !_filtre.mesDossiers)),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LocalFeedback(
          key: ValueKey<String>('inscriptions-retour-$_numeroRetour'),
          message: _retour,
          nature: _natureRetour,
        ),
        // L'avis reste en haut de l'ecran ; la page ne le fait plus descendre
        // sous ses controles.
        if (bureau) ...<Widget>[
          vues,
          if (_filtresOuverts) ...<Widget>[
            Ecart.vMd,
            SizedBox(width: _largeurRecherche, child: recherche),
            Ecart.vMd,
            filtres,
          ],
        ] else if (telephone) ...<Widget>[
          vues,
          Ecart.vMd,
          recherche,
          Ecart.vSm,
          filtres,
        ] else
          RangeeCommandes(
            vues: vues,
            recherche: recherche,
            largeurMinRecherche: ChampRecherche.largeurMinimale(
              context,
              t.ge.inscriptions.rechercher,
              aide: t.ge.inscriptions.rechercheAide,
            ),
            filtres: filtres,
            // « Eleve adulte » et « Mes dossiers », les deux seuls filtres.
            largeurMinFiltres: 320,
          ),
        FiltresActifs(
          filtres: <FiltreActif>[
            if (_filtre.type != null)
              FiltreActif(
                libelle: libelleTypeDemande(_filtre.type!),
                onRetirer: () => _appliquer(_filtre.avec(sansType: true)),
              ),
            if (_filtre.mesDossiers)
              FiltreActif(
                libelle: t.ge.inscriptions.filtres.mesDossiers,
                onRetirer: () => _appliquer(_filtre.avec(mesDossiers: false)),
              ),
            if (_rechercheAppliquee.isNotEmpty)
              FiltreActif(
                libelle: t.admin.comptes.filtreActifRecherche(
                  texte: _rechercheAppliquee,
                ),
                onRetirer: () {
                  _recherche.clear();
                  setState(() {
                    _rechercheAppliquee = '';
                    _repartir();
                  });
                },
              ),
          ],
          onToutEffacer: _toutEffacer,
        ),
        Ecart.vSm,
      ],
    );
  }

  /// Les eleves sans classe des demandes retenues : ce que « Placer » place.
  int get _aPlacerRetenus => _choisies.values.fold<int>(
    0,
    (int n, LigneArrivee l) => n + l.aPlacer.length,
  );

  void _basculerPage(List<LigneArrivee> lignes, {required bool cocher}) =>
      setState(() {
        _retour = null;
        for (final LigneArrivee l in lignes) {
          if (cocher) {
            _choisies[l.id] = l;
          } else {
            _choisies.remove(l.id);
          }
        }
      });

  /// Les eleves des demandes cochees qui ont deja leur compte : leur fiche
  /// existe. Les autres sont nommes.
  ({List<String> ids, List<Exclue> sans}) _elevesDesDemandes() {
    final List<String> ids = <String>[];
    final List<Exclue> sans = <Exclue>[];
    for (final LigneArrivee l in _choisies.values) {
      if (l.apprenants.isEmpty) {
        sans.add((nom: l.nom, raison: t.choisir.raisons.demandeNonAcceptee));
      }
      for (final ApprenantArrivee a in l.apprenants) {
        if (a.eleveId case final String id) {
          ids.add(id);
        } else {
          sans.add((
            nom: '${a.detail.prenom} (${l.nom})',
            raison: t.choisir.raisons.demandeNonAcceptee,
          ));
        }
      }
    }
    return (ids: ids, sans: sans);
  }

  /// Les eleves des demandes cochees, relus par la liste des eleves.
  Future<SourceListe?> _sourceCochee() async {
    final List<LigneEleve>? lus = await lireLesChoisis(
      () => lireEleves(ref, _elevesDesDemandes().ids),
    );
    if (lus == null) return null;
    return sourceEleves(
      lues: lus,
      total: lus.length,
      cochees: lus,
      page: (String? _) async => PageCurseur<LigneEleve>(
        lignes: lus,
        total: lus.length,
        suivant: null,
        taille: lus.length,
      ),
    );
  }

  /// « Ajouter a une classe » : les eleves acceptes et sans classe des demandes
  /// cochees ; les demandes qui n'en ont pas sont nommees.
  Future<void> _placer() async {
    final bool oui = await annoncerExclues(
      context,
      titre: t.choisir.actions.classe,
      faisables: _aPlacerRetenus,
      exclues: <Exclue>[
        for (final LigneArrivee l in _choisies.values)
          if (l.aPlacer.isEmpty)
            (
              nom: l.nom,
              raison:
                  l.apprenants.any((ApprenantArrivee a) => a.eleveId != null)
                  ? t.choisir.raisons.dejaEnClasse
                  : t.choisir.raisons.pasAcceptee,
            ),
      ],
    );
    if (oui && mounted) setState(() => _mode = _Mode.placer);
  }

  /// La barre des demandes cochees ; [lignes] : celles de la page.
  Widget? _barreSelection(CapacitesDirection cap, List<LigneArrivee> lignes) {
    if (_choisies.isEmpty) return null;
    final verbes = t.choisir.actions;
    final int ici = lignes
        .where((LigneArrivee l) => _choisies.containsKey(l.id))
        .length;
    return BarreChoix(
      compte: t.ge.inscriptions.selection.titre(n: _choisies.length),
      nombre: _choisies.length,
      surLaPage: ici,
      nombreTout: lignes.length,
      onToutCocher: ici == lignes.length
          ? null
          : () => _basculerPage(lignes, cocher: true),
      onRelacher: () => setState(_choisies.clear),
      phrase: lectureEnCours ? t.choisir.lecture : '',
      actions: <ActionChoix>[
        ...actionExporter(
          context,
          ref,
          sujet: SujetExport.eleve,
          enCours: lectureEnCours,
          liste: _sourceCochee,
          exclues: () => _elevesDesDemandes().sans,
        ),
        if (cap.a(CapaciteDirection.inscriptionsContacter))
          ActionChoix(
            cle: const ValueKey<String>('inscriptions-selection-ecrire'),
            libelle: verbes.ecrire,
            onPress: () => setState(() => _mode = _Mode.ecrire),
          ),
        if (cap.a(CapaciteDirection.classesPlacer))
          ActionChoix(
            cle: const ValueKey<String>('inscriptions-selection-placer'),
            libelle: verbes.classe,
            onPress: () => unawaited(_placer()),
          ),
      ],
    );
  }

  Widget _corps(PageCurseur<LigneArrivee> page, CapacitesDirection cap) {
    final Widget commandes = _commandes(page, cap);
    if (page.lignes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          commandes,
          EmptyState(
            key: ValueKey<String>('inscriptions-vide-${_vue.code}'),
            message: _rechercheAppliquee.isNotEmpty || !_filtre.vide
                ? t.ge.inscriptions.videRecherche
                : _phraseVide(_vue),
            invitation: t.ge.inscriptions.videDetail,
            registre: RegistreVide.bonneNouvelle,
          ),
        ],
      );
    }
    final bool selectionnable =
        cap.a(CapaciteDirection.inscriptionsContacter) ||
        cap.a(CapaciteDirection.classesPlacer) ||
        ref.watch(portListeImprimeeProvider) != null;
    final int debut = _page * taillePageInscriptions + 1;
    final int fin = debut + page.lignes.length - 1;
    return DataCollection<LigneArrivee>(
      key: ValueKey<String>('inscriptions-table-${_vue.code}-$_page'),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      lignesCartes: true,
      lignes: page.lignes,
      cle: (LigneArrivee l) => InscriptionsPage.cleLigne(l.reference),
      colonnes: _colonnes(),
      onSelectionner: _ouvrir,
      // Une case des qu'il existe une operation groupee : exporter, ecrire ou
      // placer.
      selection: selectionnable
          ? SelectionCollection<LigneArrivee>(
              estCochee: (LigneArrivee l) => _choisies.containsKey(l.id),
              onBasculer: (LigneArrivee l) => setState(() {
                _retour = null;
                if (_choisies.remove(l.id) == null) _choisies[l.id] = l;
              }),
              onBasculerPage: (bool cocher) =>
                  _basculerPage(page.lignes, cocher: cocher),
              libelleLigne: (LigneArrivee l) =>
                  t.ge.inscriptions.selection.cocher(nom: l.nom),
            )
          : null,
      piedCollant: PiedDeListe(
        debut: debut,
        fin: fin,
        total: page.total,
        // Pendant le rechargement, la page affichee est celle d'avant : on ne
        // tourne pas la page sur son curseur.
        onPrecedent: _page > 0 && !_lecture.recharge
            ? () => setState(() => _page--)
            : null,
        onSuivant: page.suivant == null || _lecture.recharge
            ? null
            : () => setState(() {
                if (_curseurs.length <= _page + 1) {
                  _curseurs = <String?>[
                    ..._curseurs.take(_page + 1),
                    page.suivant,
                  ];
                }
                _page++;
              }),
        mention: t.ge.inscriptions.taillePage(n: '$taillePageInscriptions'),
      ),
    );
  }

  String _phraseVide(VueArrivees v) {
    final vide = t.ge.inscriptions.vide;
    return switch (v) {
      VueArrivees.aDecider => vide.aDecider,
      VueArrivees.aCompleter => vide.aCompleter,
      VueArrivees.acceptees => vide.acceptees,
      VueArrivees.refusees => vide.refusees,
      VueArrivees.retirees => vide.retirees,
      VueArrivees.interrompues => vide.interrompues,
      VueArrivees.toutes => vide.toutes,
    };
  }

  List<ColonneDonnees<LigneArrivee>> _colonnes() {
    final bool bureau = DataCollection.enTableau(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final c = t.ge.inscriptions.colonnes;
    return <ColonneDonnees<LigneArrivee>>[
      ColonneDonnees<LigneArrivee>(
        titre: c.nom,
        role: RoleColonne.identifiante,
        flex: 351,
        // Trois prenoms et leur age sur une ligne.
        largeurMin: 258,
        texte: (LigneArrivee l) => l.nom,
        // Au bureau : le nom, et dessous ce que la famille demande.
        rendu: bureau
            ? (BuildContext _, LigneArrivee l) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(l.nom, style: textes.titleSmall),
                  if (l.apprenants.isNotEmpty)
                    Text(
                      apprenantsEnUneLigne(l),
                      style: textes.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (choixDeLaDemande(l) case final String choix
                      when choix.isNotEmpty)
                    Text(choix, style: textes.bodySmall),
                  for (final ApprenantArrivee a in l.apprenants)
                    if (a.eleveId case final String id)
                      LigneCreneauChoisi(
                        eleveId: id,
                        prenom: l.apprenants.length > 1
                            ? a.detail.prenom
                            : null,
                        style: textes.bodySmall,
                      ),
                ],
              )
            : null,
      ),
      ColonneDonnees<LigneArrivee>(
        titre: c.reference,
        flex: 104,
        largeurMin: 96,
        tabulaire: true,
        texte: (LigneArrivee l) => l.reference,
      ),
      ColonneDonnees<LigneArrivee>(
        titre: c.type,
        flex: 92,
        // « Élève adulte ».
        largeurMin: 84,
        ligneDense: false,
        texte: (LigneArrivee l) => libelleTypeDemande(l.type),
      ),
      if (!bureau)
        ColonneDonnees<LigneArrivee>(
          titre: c.apprenants,
          texte: apprenantsEnUneLigne,
        ),
      if (!bureau)
        ColonneDonnees<LigneArrivee>(
          titre: t.choixCours.recapFormat,
          texte: choixDeLaDemande,
        ),
      ColonneDonnees<LigneArrivee>(
        titre: c.recueLe,
        // « Dimanche 22 novembre » sur une ligne des 1280, sur deux avant.
        flex: 189,
        largeurMin: 92,
        ligneDense: false,
        tabulaire: true,
        texte: (LigneArrivee l) => dateEnMots(l.recueLe),
      ),
      ColonneDonnees<LigneArrivee>(
        titre: c.etat,
        flex: 136,
        // « Interrompue » et « A completer » sur une ligne.
        largeurMin: 126,
        texte: (LigneArrivee l) {
          final int n = l.aPlacer.length;
          return n > 0
              ? '${libelleEtatLigne(l)} · ${t.ge.inscriptions.aPlacer(n: '$n')}'
              : libelleEtatLigne(l);
        },
        rendu: (BuildContext _, LigneArrivee l) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: StatusPill(
            libelle: l.aPlacer.isEmpty
                ? libelleEtatLigne(l)
                : '${libelleEtatLigne(l)} · ${t.ge.inscriptions.aPlacer(n: '${l.aPlacer.length}')}',
            ton: tonEtatLigne(l),
          ),
        ),
      ),
      if (bureau)
        ColonneDonnees<LigneArrivee>(
          titre: c.responsable,
          // « Aucun responsable » sur une ligne des 1280, sur deux avant.
          flex: 156,
          largeurMin: 86,
          texte: (LigneArrivee l) =>
              l.responsable ?? t.ge.inscriptions.dossier.aucunResponsable,
        ),
    ];
  }

  // ----- les operations groupees : une page, jamais une feuille -----

  Widget _pageGroupe(CapacitesDirection cap) {
    final List<LigneArrivee> lignes = _choisies.values.toList();
    final Widget page = PageShell(
      titre: _mode == _Mode.placer
          ? t.ge.placement.titreGroupe(n: _aPlacerRetenus)
          : t.ge.inscriptions.ecrire.groupe(n: lignes.length),
      onRetour: _envoiGroupe ? null : _revenirALaListe,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: _mode == _Mode.placer
              ? PanneauPlacerGroupe.desDemandes(
                  demandes: lignes,
                  onFait: _apresGeste,
                  onEcrit: () => _groupeEcrit = true,
                )
              : PanneauEcrireGroupe(
                  demandes: lignes,
                  onFait: _apresGeste,
                  onServie: _servies.add,
                  onEnvoi: (bool enCours) =>
                      setState(() => _envoiGroupe = enCours),
                ),
        ),
      ),
    );
    return _envoiGroupe ? PopScope<Object?>(canPop: false, child: page) : page;
  }
}
