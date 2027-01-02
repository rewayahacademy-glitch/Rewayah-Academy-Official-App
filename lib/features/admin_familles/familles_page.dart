// La page Familles de la direction : une liste pleine page, une ligne ouvre la
// famille (son arbre) a la place de la liste. Memes regles que la page Eleves :
// vues choisies par le serveur, recherche faite par le serveur, suite par
// curseur, cinq etats.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/service_comptes.dart' show CompteAdmin;
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/documents/liste_imprimee.dart' show SourceListe;
import '../../core/domain/enums.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/capacites_effectives.dart';
import '../../core/gestion_eleves/derniere_lecture.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_eleves.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/rangee_commandes.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_comptes/changements_heure.dart';
import '../admin_comptes/gestes_compte.dart'
    show BilanSuppression, VueBilanSuppression;
import '../admin_eleves/libelles_eleves.dart';
import '../admin_eleves/noms_a_verifier_ui.dart';
import '../admin_eleves/suppression_compte.dart';
import '../exporter/exporter.dart';
import '../foyer/photo_eleve.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/actions_groupees.dart';
import '../selection_personnes/barre_choix.dart';
import '../selection_personnes/feuille_ecrire_familles.dart';
import '../selection_personnes/lien_exporter.dart';
import 'requete_familles.dart';

/// La page Familles.
class FamillesPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const FamillesPage({super.key, this.signalInitial});

  /// Le signal de l'adresse (`?signal=acces_echu`) ; seul celui-la est lu.
  final String? signalInitial;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('familles-page');

  /// La cle d'une ligne de famille.
  static Key cleLigne(String id) => ValueKey<String>('famille-$id');

  /// La barre de la selection groupee.
  static const Key cleBarreSelection = ValueKey<String>(
    'familles-barre-selection',
  );

  /// Le bouton « Supprimer » de la selection groupee.
  static const Key cleSupprimerSelection = ValueKey<String>(
    'familles-supprimer-selection',
  );

  /// La cle du filtre « Acces echus ».
  static const Key cleAccesEchus = ValueKey<String>('familles-acces-echus');

  /// La cle du lien « Voir la suite ».
  static const Key cleSuite = ValueKey<String>('familles-suite');

  @override
  ConsumerState<FamillesPage> createState() => _FamillesPageState();
}

class _FamillesPageState extends ConsumerState<FamillesPage> {
  late VueFamilles _vue = widget.signalInitial == 'acces_echu'
      ? VueFamilles.toutes
      : VueFamilles.actives;
  late bool _accesEchus = widget.signalInitial == 'acces_echu';
  String _recherche = '';

  /// La vue « Noms a verifier » : exactement les lignes de `noms_a_verifier`
  /// pour les titulaires, a la place de la liste.
  bool _nomsVue = false;
  final TextEditingController _saisie = TextEditingController();
  Timer? _attente;

  /// La derniere liste lue : elle reste affichee pendant le rechargement.
  final DerniereLecture<PageCurseur<LigneFamille>> _lecture =
      DerniereLecture<PageCurseur<LigneFamille>>();

  /// Le champ de recherche garde son etat et son focus, ou qu'il soit pose.
  final GlobalKey _cleChampRecherche = GlobalKey();

  /// Les familles cochees (`BarreChoix` : ce qu'on en fait).
  final Map<String, LigneFamille> _choisies = <String, LigneFamille>{};
  BilanSuppression? _bilan;
  bool _suppressionEnCours = false;

  RequeteFamilles? _suiteDe;
  List<LigneFamille> _suite = <LigneFamille>[];
  String? _curseur;
  bool _suiteEnCours = false;
  bool _suiteEchec = false;

  @override
  void didUpdateWidget(FamillesPage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.signalInitial != widget.signalInitial) {
      // L'adresse a change (la tuile du tableau de bord, une alerte) : la page
      // la suit.
      _accesEchus = widget.signalInitial == 'acces_echu';
      if (_accesEchus) _vue = VueFamilles.toutes;
    }
  }

  @override
  void dispose() {
    _attente?.cancel();
    _saisie.dispose();
    super.dispose();
  }

  void _appliquer(String texte) {
    final String q = texte.trim();
    final String applique = q.length >= 2 ? q : '';
    if (mounted && applique != _recherche) {
      setState(() => _recherche = applique);
    }
  }

  void _basculerTous(List<LigneFamille> lignes, {required bool cocher}) =>
      setState(() {
        _bilan = null;
        for (final LigneFamille f in lignes) {
          if (cocher) {
            _choisies[f.id] = f;
          } else {
            _choisies.remove(f.id);
          }
        }
      });

  /// Les comptes des titulaires des familles cochees, quand le serveur les a
  /// rendus.
  List<CompteAdmin> _comptes() => <CompteAdmin>[
    for (final LigneFamille f in _choisies.values)
      if (f.titulaireId case final String titulaire)
        compteASupprimer(
          profilId: titulaire,
          identifiant: '',
          prenom: f.titulairePrenom,
          nom: f.titulaireNom,
          role: AppRole.guardian,
        ),
  ];

  /// La liste de l'ecran, a exporter : memes vue et recherche, et les familles
  /// cochees.
  SourceListe _source(RequeteFamilles r, List<LigneFamille> lues, int total) =>
      sourceFamilles(
        lues: lues,
        total: total,
        cochees: _choisies.values,
        precision: _libelleVue(r.vue),
        page: (String? curseur) => ref
            .read(portFamillesProvider)
            .lister(
              r.vue,
              recherche: r.recherche.isEmpty ? null : r.recherche,
              signal: r.accesEchus ? SignalEleve.accesEchu : null,
              curseur: curseur,
              taille: 100,
            ),
      );

  /// Vrai : « Exporter » tient sur la ligne du titre (texte non agrandi).
  bool get _exporterAuTitre =>
      AppGabarit.de(context) != Gabarit.mobile &&
      MediaQuery.textScalerOf(context).scale(1) <= 1.3;

  Widget _lienExporter(
    RequeteFamilles requete,
    List<LigneFamille> lignes,
    int total,
  ) => LienExporter(
    sujet: SujetExport.famille,
    liste: () => _source(requete, lignes, total),
  );

  Future<void> _ecrire() async {
    final Set<String> servis = await ecrireAuxFamilles(
      context,
      familles: <FamilleAEcrire>[
        for (final LigneFamille f in _choisies.values)
          (foyer: f.id, nom: f.nom),
      ],
    );
    if (servis.isEmpty || !mounted) return;
    setState(() => servis.forEach(_choisies.remove));
  }

  /// La barre des familles cochees ; [lignes] : celles qui sont a l'ecran.
  Widget? _barre(RequeteFamilles requete, List<LigneFamille> lignes) {
    if (_choisies.isEmpty) return null;
    final CapacitesDirection cap =
        ref.watch(capacitesEffectivesProvider).value ??
        CapacitesDirection.aucune;
    final verbes = t.choisir.actions;
    final int ici = lignes
        .where((LigneFamille f) => _choisies.containsKey(f.id))
        .length;
    return BarreChoix(
      cleBarre: FamillesPage.cleBarreSelection,
      compte: t.choisir.familles(n: _choisies.length),
      nombre: _choisies.length,
      surLaPage: ici,
      nombreTout: lignes.length,
      onToutCocher: ici == lignes.length
          ? null
          : () => _basculerTous(lignes, cocher: true),
      onRelacher: () => setState(_choisies.clear),
      actions: <ActionChoix>[
        ...actionExporter(
          context,
          ref,
          sujet: SujetExport.famille,
          liste: () => _source(requete, lignes, lignes.length),
        ),
        if (cap.a(CapaciteDirection.messagesEcrireFamilles))
          ActionChoix(
            libelle: verbes.ecrire,
            onPress: () => unawaited(_ecrire()),
          ),
        ActionChoix(
          cle: FamillesPage.cleSupprimerSelection,
          libelle: verbes.supprimer,
          destructive: true,
          enCours: _suppressionEnCours,
          onPress: () => unawaited(_supprimerSelection(requete)),
        ),
      ],
    );
  }

  /// Supprime les comptes des titulaires coches : le meme geste, la meme
  /// confirmation et la meme double verification que la page Famille.
  Future<void> _supprimerSelection(RequeteFamilles requete) async {
    if (_suppressionEnCours || _choisies.isEmpty) return;
    final BilanSuppression? bilan = await supprimerLesChoisis(
      context,
      ref,
      comptes: _comptes(),
      exclues: <Exclue>[
        for (final LigneFamille f in _choisies.values)
          if (f.titulaireId == null)
            (nom: f.nom, raison: t.choisir.raisons.sansTitulaire),
      ],
      onDebut: () => setState(() {
        _suppressionEnCours = true;
        _bilan = null;
      }),
    );
    if (bilan == null || !mounted) return;
    ref.invalidate(famillesPremierePageProvider(requete));
    setState(() {
      _suppressionEnCours = false;
      _bilan = bilan;
      if (!bilan.avantEnvoi) _choisies.clear();
      _suite = <LigneFamille>[];
      _curseur = null;
    });
  }

  Future<void> _chargerSuite(RequeteFamilles r, String curseur) async {
    setState(() {
      _suiteEnCours = true;
      _suiteEchec = false;
    });
    try {
      final PageCurseur<LigneFamille> page = await ref
          .read(portFamillesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            signal: r.accesEchus ? SignalEleve.accesEchu : null,
            curseur: curseur,
          );
      if (!mounted || _suiteDe != r) return;
      setState(() {
        _suite = <LigneFamille>[..._suite, ...page.lignes];
        _curseur = page.suivant;
        _suiteEnCours = false;
      });
    } on Object {
      if (!mounted || _suiteDe != r) return;
      setState(() {
        _suiteEnCours = false;
        _suiteEchec = true;
      });
    }
  }

  String _libelleVue(VueFamilles v) => switch (v) {
    VueFamilles.actives => t.ge.familles.vue.actives,
    VueFamilles.aSuivre => t.ge.familles.vue.aSuivre,
    VueFamilles.enDemande => t.ge.familles.vue.enDemande,
    VueFamilles.parties => t.ge.familles.vue.parties,
    VueFamilles.refusees => t.ge.familles.vue.refusees,
    VueFamilles.interrompues => t.ge.familles.vue.interrompues,
    VueFamilles.toutes => t.ge.familles.vue.toutes,
  };

  Widget _filtreNoms() => FiltreNomsAVerifier(
    role: roleNomTitulaire,
    retenu: _nomsVue,
    onPress: () => setState(() => _nomsVue = !_nomsVue),
  );

  @override
  Widget build(BuildContext context) {
    if (_nomsVue) {
      return PageShell(
        entete: const SousNavigationDuDomaine(
          domaine: AdminDomaine.elevesFamilles,
          chemin: RoutesGestionEleves.familles,
        ),
        key: FamillesPage.clePage,
        titre: t.ge.familles.titre,
        teteAvecLaListe: true,
        listeBureau: true,
        defilante: false,
        child: ColonneCorps(
          children: <Widget>[
            Expanded(
              child: VueNomsAVerifier(
                role: roleNomTitulaire,
                tete: _filtreNoms(),
              ),
            ),
          ],
        ),
      );
    }
    final RequeteFamilles requete = RequeteFamilles(
      vue: _vue,
      recherche: _recherche,
      accesEchus: _accesEchus,
    );
    if (_suiteDe != requete) {
      _suiteDe = requete;
      _suite = <LigneFamille>[];
      _curseur = null;
      _suiteEnCours = false;
      _suiteEchec = false;
      // Une autre liste : la selection ne suit pas.
      _choisies.clear();
    }
    final AsyncValue<PageCurseur<LigneFamille>> premiere = _lecture.lire(
      ref.watch(famillesPremierePageProvider(requete)),
    );
    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.elevesFamilles,
        chemin: RoutesGestionEleves.familles,
      ),
      key: FamillesPage.clePage,
      titre: t.ge.familles.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      actionsEntete: <Widget>[
        if (_exporterAuTitre)
          if (premiere.value case final PageCurseur<LigneFamille> p
              when p.lignes.isNotEmpty)
            _lienExporter(requete, <LigneFamille>[
              ...p.lignes,
              ..._suite,
            ], p.total),
      ],
      defilante: false,
      // La barre des familles cochees reste a l'ecran, sous la liste.
      actions: _barre(requete, <LigneFamille>[
        ...?premiere.value?.lignes,
        ..._suite,
      ]),
      child: ColonneCorps(
        children: <Widget>[
          BarreRechargement(actif: _lecture.recharge),
          Expanded(
            child: BlocAsynchrone<PageCurseur<LigneFamille>>(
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
              titreEchec: t.ge.familles.erreur,
              onReessayer: () =>
                  ref.invalidate(famillesPremierePageProvider(requete)),
              construire: (PageCurseur<LigneFamille> page) =>
                  _corps(page, requete),
            ),
          ),
        ],
      ),
    );
  }

  /// [exporter] : le lien « Exporter », au telephone ; plus large, il est sur la
  /// ligne du titre, sans prendre de place a la liste.
  Widget _commandes(Widget exporter) {
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    final Widget vues = SelecteurSection<VueFamilles>(
      key: const ValueKey<String>('familles-vues'),
      libelle: t.ge.familles.vues,
      menuAuContenu: !telephone,
      epouseSegments: !telephone,
      valeur: _vue,
      onChange: (VueFamilles v) => setState(() => _vue = v),
      sections: <Segment<VueFamilles>>[
        for (final VueFamilles v in VueFamilles.values)
          Segment<VueFamilles>(valeur: v, libelle: _libelleVue(v)),
      ],
    );
    final Widget recherche = KeyedSubtree(
      key: _cleChampRecherche,
      child: ChampRecherche(
        cleChamp: const ValueKey<String>('familles-recherche'),
        cleEffacer: const ValueKey<String>('familles-recherche-effacer'),
        controleur: _saisie,
        libelle: t.ge.familles.recherche,
        aide: t.ge.familles.rechercheAide,
        onChange: (String s) {
          _attente?.cancel();
          _attente = Timer(AppMouvement.delaiRecherche, () => _appliquer(s));
        },
        onValider: (String s) {
          _attente?.cancel();
          _appliquer(s);
        },
      ),
    );
    final Widget accesEchus = FilterPill(
      key: FamillesPage.cleAccesEchus,
      libelle: t.ge.familles.filtreAccesEchu,
      retenue: _accesEchus,
      onPress: () => setState(() => _accesEchus = !_accesEchus),
    );
    if (!telephone) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
        child: RangeeCommandes(
          vues: vues,
          recherche: recherche,
          largeurMinRecherche: ChampRecherche.largeurMinimale(
            context,
            t.ge.familles.recherche,
            aide: t.ge.familles.rechercheAide,
          ),
          largeurMaxRecherche: DataCollection.enTableau(context)
              ? AppPage.largeurVolet
              : AppPage.largeurFormulaire,
          filtres: RangeeFiltres(filtres: <Widget>[accesEchus, _filtreNoms()]),
          actions: _exporterAuTitre ? const <Widget>[] : <Widget>[exporter],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        vues,
        Ecart.vMd,
        recherche,
        Ecart.vSm,
        Align(alignment: AlignmentDirectional.centerStart, child: exporter),
        Ecart.vSm,
        RangeeFiltres(
          replier: false,
          filtres: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: accesEchus,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _filtreNoms(),
            ),
          ],
        ),
        Ecart.vMd,
      ],
    );
  }

  Widget _corps(PageCurseur<LigneFamille> page, RequeteFamilles requete) {
    // Pendant le rechargement, la page affichee est celle d'avant : son curseur
    // n'est pas celui de la nouvelle requete.
    if (!_lecture.recharge) {
      _curseur ??= _suite.isEmpty ? page.suivant : _curseur;
    }
    final List<LigneFamille> lignes = <LigneFamille>[...page.lignes, ..._suite];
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
        // Les changements d'heure a venir, par fuseau des familles (le bloc de
        // l'ancienne vue Familles de Comptes, reporte ici).
        const BlocChangementsHeure(),
        _commandes(
          lignes.isEmpty
              ? const SizedBox.shrink()
              : _lienExporter(requete, lignes, page.total),
        ),
      ],
    );
    if (lignes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          commandes,
          EmptyState(
            key: const ValueKey<String>('familles-vide'),
            message: requete.recherche.isEmpty
                ? t.ge.familles.vide
                : t.ge.familles.videRecherche,
            invitation: requete.recherche.isEmpty
                ? t.ge.familles.videDetail
                : t.ge.familles.videRechercheDetail,
            registre: RegistreVide.subi,
            icone: AppIcons.rienAAfficher,
          ),
        ],
      );
    }
    final String? curseur = _curseur;
    final Map<String, LigneNomAVerifier> noms =
        ref.watch(nomsAVerifierParIdProvider).value ??
        const <String, LigneNomAVerifier>{};
    final Widget pied = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.ge.familles.position(
              n: '${lignes.length}',
              total: '${page.total}',
            ),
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
              key: FamillesPage.cleSuite,
              libelle: t.ge.familles.suite,
              onPress: () => _chargerSuite(requete, curseur),
            ),
          ],
        ],
      ),
    );
    return DataCollection<LigneFamille>(
      key: ValueKey<String>('familles-table-${requete.hashCode}'),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      lignesCartes: true,
      lignes: lignes,
      cle: (LigneFamille f) => FamillesPage.cleLigne(f.id),
      selection: SelectionCollection<LigneFamille>(
        estCochee: (LigneFamille f) => _choisies.containsKey(f.id),
        onBasculer: (LigneFamille f) => setState(() {
          _bilan = null;
          if (_choisies.remove(f.id) == null) _choisies[f.id] = f;
        }),
        onBasculerPage: (bool cocher) => _basculerTous(lignes, cocher: cocher),
        libelleLigne: (LigneFamille f) => f.nom,
      ),
      colonnes: <ColonneDonnees<LigneFamille>>[
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.famille,
          role: RoleColonne.identifiante,
          flex: 6,
          partTablette: 6,
          texte: (LigneFamille f) => f.nom,
          rendu: DataCollection.enTableau(context)
              ? (BuildContext _, LigneFamille f) => AvatarNom.enLigne(
                  prenom: f.titulairePrenom.isEmpty ? f.nom : f.titulairePrenom,
                  avatar: PhotoEleve(
                    prenom: f.titulairePrenom.isEmpty
                        ? f.nom
                        : f.titulairePrenom,
                    cleAvatar: null,
                    personneId: f.titulaireId,
                    diametre: AppAvatar.petit,
                  ),
                  nom: f.nom,
                  diametre: AppAvatar.petit,
                )
              : null,
          portrait: DataCollection.enTableau(context)
              ? null
              : (BuildContext _, LigneFamille f) => PhotoEleve(
                  prenom: f.titulairePrenom.isEmpty ? f.nom : f.titulairePrenom,
                  cleAvatar: null,
                  personneId: f.titulaireId,
                  diametre: AppAvatar.petit,
                ),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.titulaire,
          flex: 4,
          texte: (LigneFamille f) =>
              nomComplet(f.titulairePrenom, f.titulaireNom),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.eleves,
          flex: 3,
          // « 4 eleves, aucun en classe » sur une ligne.
          largeurMin: 158,
          // En classe : le compte du serveur (elevesEnClasse), jamais les
          // eleves actifs, qui comptent aussi ceux qui attendent une classe.
          // Sans le compte (serveur pas encore a jour), la ligne se tait.
          texte: (LigneFamille f) {
            final String eleves = t.ge.familles.elevesCompte(n: f.eleves);
            final int? enClasse = f.elevesEnClasse;
            if (enClasse == null) return eleves;
            return t.ge.familles.elevesEtClasse(
              eleves: eleves,
              enClasse: t.ge.familles.enClasseCompte(n: enClasse),
            );
          },
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.etat,
          role: RoleColonne.aPart,
          flex: 8,
          // « Active avec un signal » sur une ligne.
          largeurMin: 174,
          partTablette: 5,
          texte: (LigneFamille f) => <String>[
            libelleEtatFamille(f.etat),
            ...f.signaux.map(libelleSignal),
            if (f.dette) t.ge.familles.dette,
            if (noms.containsKey(f.titulaireId)) t.nomsDoubles.verif.pastille,
          ].join(', '),
          rendu: (BuildContext _, LigneFamille f) => Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              StatusPill(
                libelle: libelleEtatFamille(f.etat),
                ton: tonEtatFamille(f.etat),
              ),
              if (noms[f.titulaireId] case final LigneNomAVerifier n)
                PastilleNomAVerifier(ligne: n),
              if (f.dette)
                StatusPill(libelle: t.ge.familles.dette, ton: TonEtat.alerte),
              for (final SignalEleve s in f.signaux.take(1))
                StatusPill(libelle: libelleSignal(s), ton: tonSignal(s)),
            ],
          ),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.responsable,
          flex: 3,
          // « Aucun responsable » sur une ligne.
          largeurMin: 124,
          ligneDense: false,
          texte: (LigneFamille f) =>
              f.responsable ?? t.ge.familles.sansResponsable,
        ),
      ],
      onSelectionner: (LigneFamille f) =>
          context.push(RoutesGestionEleves.famillePour(f.id)),
      piedDePage: pied,
    );
  }
}
