// La page Classes de la direction.
//
// Ce que l'ecran fait : une liste de classes d'abord, lue par pages a curseur
// (`lister_classes`, contrat CL-S2). Le serveur calcule la phase, les signaux,
// les compteurs des vues et les valeurs des menus ; l'ecran ne trie ni ne
// filtre rien. Trois presentations : la liste (en tableau au bureau), la
// grille, et « Par horaire » (l'ancien Pilotage). Une quatrieme page, la
// projection sur grand ecran, a son adresse (`projection_classes.dart`).
//
// Cinq etats : chargement (squelette), contenu, vide, erreur (« Reessayer »),
// hors ligne (le bandeau de la page, et la derniere lecture qui reste). Une
// seule barre de defilement : celle de la page.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/documents/liste_imprimee.dart'
    show SourceListe, portListeImprimeeProvider;
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/derniere_lecture.dart';
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/gestion_eleves/port_classes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/router/routes.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pied_de_liste.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/puce_filtre_actif.dart';
import '../../core/widgets/rangee_commandes.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/sous_navigation_domaine.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/groupes_page.dart'
    show entreesGestesClasse, ouvrirCreationClasse;
import '../creneaux/plages.dart' show jourCapitalise;
import '../exporter/exporter.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/barre_choix.dart';
import '../selection_personnes/lien_exporter.dart';
import 'libelles_classes.dart';
import 'ligne_vers_classe.dart';
import 'par_horaire_classes.dart';
import 'reglages_classes.dart';
import 'vues_classes.dart';

/// La presentation de la page : la meme liste vue de trois facons.
enum PresentationClasses {
  /// Une ligne par classe (tableau au bureau).
  liste,

  /// Une carte par classe.
  grille,

  /// Par horaire et par public (l'ex Pilotage).
  parHoraire,
}

/// La page Classes.
class ClassesPage extends ConsumerStatefulWidget {
  /// Cree la page ; [vueInitiale] (`?vue=`, dont `par_horaire`),
  /// [presentationInitiale] (`?aff=grille`) et [rechercheInitiale] (`?q=`)
  /// viennent de l'adresse.
  const ClassesPage({
    this.vueInitiale,
    this.presentationInitiale,
    this.rechercheInitiale = '',
    super.key,
  });

  /// La vue ouverte (valeur serveur), ou « Ouvertes ».
  final String? vueInitiale;

  /// La presentation ouverte (`liste`, `grille`).
  final String? presentationInitiale;

  /// Le texte cherche a l'ouverture.
  final String rechercheInitiale;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('classes-page');

  /// La cle d'une ligne de classe.
  static Key cleLigne(String id) => ValueKey<String>('classe-$id');

  /// La cle du bouton « Creer une classe ».
  static const Key cleCreer = ValueKey<String>('classes-creer');

  /// La cle du bouton de la projection.
  static const Key cleProjection = ValueKey<String>('classes-projection');

  /// « Reglages des classes », avec la capacite seulement.
  static const Key cleReglages = ValueKey<String>('classes-reglages');

  /// La cle de la recherche.
  static const Key cleRecherche = ValueKey<String>('classes-recherche');

  /// La cle du bouton des filtres.
  static const Key cleFiltres = ValueKey<String>('classes-bascule-filtres');

  @override
  ConsumerState<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends ConsumerState<ClassesPage> {
  late PresentationClasses _presentation = _presentationDe(widget);
  late VueClasses _vue = _vueDe(widget);
  late String _recherche = widget.rechercheInitiale.trim().length >= 2
      ? widget.rechercheInitiale.trim()
      : '';
  FiltreListeClasses _filtre = const FiltreListeClasses();
  bool _filtresOuverts = false;

  /// Les curseurs des pages deja lues (la premiere n'en a pas) : « Page
  /// precedente » revient au curseur d'avant, sans decalage.
  List<String?> _curseurs = <String?>[null];
  int _index = 0;

  /// Les classes cochees, gardees d'une page a l'autre ; une autre liste les
  /// relache.
  final Map<String, LigneClasse> _choisies = <String, LigneClasse>{};

  /// Les fuseaux des lignes affichees, lus au dernier rendu.
  Map<String, FuseauVu?> _fuseaux = const <String, FuseauVu?>{};

  late final TextEditingController _saisie = TextEditingController(
    text: _recherche,
  );
  Timer? _attente;
  final GlobalKey _cleChampRecherche = GlobalKey();

  /// La derniere liste lue : elle reste affichee pendant qu'une recherche, un
  /// filtre ou une page recharge.
  final DerniereLecture<PageListeClasses> _lecture =
      DerniereLecture<PageListeClasses>();
  final DerniereLecture<PageHoraires> _lectureHoraires =
      DerniereLecture<PageHoraires>();

  static PresentationClasses _presentationDe(ClassesPage w) {
    if (w.vueInitiale == VueClasses.parHoraire.valeurSql) {
      return PresentationClasses.parHoraire;
    }
    return w.presentationInitiale == 'grille'
        ? PresentationClasses.grille
        : PresentationClasses.liste;
  }

  static VueClasses _vueDe(ClassesPage w) {
    final VueClasses? v = VueClasses.depuisSql(w.vueInitiale);
    return v == null || v == VueClasses.parHoraire ? VueClasses.ouvertes : v;
  }

  @override
  void dispose() {
    _attente?.cancel();
    _saisie.dispose();
    super.dispose();
  }

  void _repartir() {
    _choisies.clear();
    _curseurs = <String?>[null];
    _index = 0;
  }

  void _filtrer(FiltreListeClasses f) => setState(() {
    _filtre = f;
    _repartir();
  });

  void _chercher(String texte) {
    _attente?.cancel();
    _attente = Timer(AppMouvement.delaiRecherche, () {
      final String q = texte.trim();
      final String applique = q.length >= 2 ? q : '';
      if (mounted && applique != _recherche) {
        setState(() {
          _recherche = applique;
          _repartir();
        });
      }
    });
  }

  void _toutEffacer() {
    _attente?.cancel();
    _saisie.clear();
    setState(() {
      _recherche = '';
      _filtre = const FiltreListeClasses();
      _repartir();
    });
  }

  bool get _horaire => _presentation == PresentationClasses.parHoraire;

  RequeteListeClasses get _requete => RequeteListeClasses(
    vue: _vue,
    recherche: _recherche,
    filtre: _filtre,
    curseur: _curseurs[_index],
  );

  RequeteHorairesClasses get _requeteHoraires =>
      RequeteHorairesClasses(filtre: _filtre, curseur: _curseurs[_index]);

  CapacitesDirection get _capacites =>
      ref.read(capacitesDirectionProvider).value ?? CapacitesDirection.aucune;

  void _ouvrir(LigneClasse c) => unawaited(
    context.push<void>(
      Routes.adminOperationsGroupePour(c.id),
      extra: classeListeDeLigne(c, _capacites),
    ),
  );

  void _relire() => relireListesClasses(ref);

  void _suivante(String? curseur) {
    if (curseur == null) return;
    setState(() {
      if (_curseurs.length <= _index + 1) _curseurs.add(curseur);
      _index++;
    });
  }

  void _precedente() => setState(() => _index = _index > 0 ? _index - 1 : 0);

  String _heure(int heure) =>
      LibellesGroupe.insecable(t.admin.regroupements.heure(heure: '$heure'));

  String _libelleGenre(String genre) => switch (genre) {
    'hommes' => t.admin.groupes.liste.genreMasculin,
    'femmes' => t.admin.groupes.liste.genreFeminin,
    'mixte' => t.admin.groupes.formulaire.genreMixte,
    _ => t.admin.groupes.formulaire.genreIndetermine,
  };

  // ---------------------------------------------------------------- menus

  List<Widget> _menus(FacettesClasses f) {
    final l = t.admin.groupes.liste;
    final List<Widget> menus = <Widget>[
      MenuFiltre<String>(
        key: const ValueKey<String>('classes-filtre-public'),
        libelle: t.admin.groupes.filtrePublic,
        valeur: _filtre.type,
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(
            valeur: null,
            libelle: t.admin.groupes.filtreTousTypes,
          ),
          EntreeFiltre<String>(
            valeur: 'enfant',
            libelle: libelleTypeClasse('enfant'),
          ),
          EntreeFiltre<String>(
            valeur: 'adulte',
            libelle: libelleTypeClasse('adulte'),
          ),
        ],
        onChoix: (String? v) => _filtrer(_filtre.avec(type: () => v)),
      ),
      if (!_horaire && (f.genres.isNotEmpty || _filtre.genre != null))
        MenuFiltre<String>(
          key: const ValueKey<String>('classes-filtre-genre'),
          libelle: l.filtreGenre,
          valeur: _filtre.genre,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(valeur: null, libelle: l.filtreTousGenres),
            for (final String g in f.genres)
              EntreeFiltre<String>(valeur: g, libelle: _libelleGenre(g)),
          ],
          onChoix: (String? v) => _filtrer(_filtre.avec(genre: () => v)),
        ),
      if (!_horaire && (f.langues.isNotEmpty || _filtre.langue != null))
        MenuFiltre<String>(
          key: const ValueKey<String>('classes-filtre-langue'),
          libelle: t.ge.classes.filtre.langue,
          valeur: _filtre.langue,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: null,
              libelle: t.ge.classes.filtre.langueToutes,
            ),
            for (final FacetteLangue g in f.langues)
              EntreeFiltre<String>(valeur: g.code, libelle: g.nom),
          ],
          onChoix: (String? v) => _filtrer(_filtre.avec(langue: () => v)),
        ),
      MenuFiltre<int>(
        key: const ValueKey<String>('classes-filtre-jour'),
        libelle: l.filtreJour,
        valeur: _filtre.jour,
        entrees: <EntreeFiltre<int>>[
          EntreeFiltre<int>(valeur: null, libelle: l.filtreTousJours),
          for (final int j in f.jours)
            EntreeFiltre<int>(valeur: j, libelle: jourCapitalise(j)),
        ],
        onChoix: (int? v) => _filtrer(_filtre.avec(jour: () => v)),
      ),
      MenuFiltre<int>(
        key: const ValueKey<String>('classes-filtre-heure'),
        libelle: l.filtreHeure,
        valeur: _filtre.heure,
        entrees: <EntreeFiltre<int>>[
          EntreeFiltre<int>(valeur: null, libelle: l.filtreToutesHeures),
          for (final int h in f.heures)
            EntreeFiltre<int>(valeur: h, libelle: _heure(h)),
        ],
        onChoix: (int? v) => _filtrer(_filtre.avec(heure: () => v)),
      ),
      MenuFiltre<String>(
        key: const ValueKey<String>('classes-filtre-fuseau'),
        libelle: l.filtreFuseau,
        valeur: _filtre.fuseau,
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(valeur: null, libelle: l.filtreTousFuseaux),
          for (final String z in f.fuseaux)
            EntreeFiltre<String>(valeur: z, libelle: nomFuseauClasse(z)),
        ],
        onChoix: (String? v) => _filtrer(_filtre.avec(fuseau: () => v)),
      ),
      if (!_horaire && (f.enseignants.isNotEmpty || _filtre.enseignant != null))
        MenuFiltre<String>(
          key: const ValueKey<String>('classes-filtre-enseignant'),
          libelle: l.filtreEnseignant,
          valeur: _filtre.enseignant,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: null,
              libelle: l.filtreTousEnseignants,
            ),
            for (final FacetteEnseignant e in f.enseignants)
              EntreeFiltre<String>(valeur: e.id, libelle: e.libelle),
          ],
          onChoix: (String? v) => _filtrer(_filtre.avec(enseignant: () => v)),
        ),
      if (!_horaire)
        MenuFiltre<String>(
          key: const ValueKey<String>('classes-filtre-remplissage'),
          libelle: l.filtreRemplissage,
          valeur: _filtre.remplissage,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: null,
              libelle: l.filtreTousRemplissages,
            ),
            EntreeFiltre<String>(
              valeur: 'pleine',
              libelle: l.remplissagePleines,
            ),
            EntreeFiltre<String>(
              valeur: 'avec_places',
              libelle: l.remplissagePlaces,
            ),
          ],
          onChoix: (String? v) => _filtrer(_filtre.avec(remplissage: () => v)),
        ),
      if (_horaire)
        MenuFiltre<String>(
          key: const ValueKey<String>('classes-filtre-signal'),
          libelle: t.admin.pilotage.colonneEtat,
          valeur: _filtre.signal,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: null,
              libelle: t.admin.pilotage.filtreTous,
            ),
            EntreeFiltre<String>(
              valeur: 'penurie',
              libelle: t.admin.pilotage.filtrePenurie,
            ),
            EntreeFiltre<String>(
              valeur: 'sous_minimum',
              libelle: t.admin.pilotage.filtreSousMinimum,
            ),
            EntreeFiltre<String>(
              valeur: 'attente_enseignant',
              libelle: t.admin.pilotage.filtreAttente,
            ),
          ],
          onChoix: (String? v) => _filtrer(_filtre.avec(signal: () => v)),
        ),
    ];
    return menus;
  }

  /// Les filtres retenus, quand le panneau est replie : rien n'est cache sans
  /// le dire.
  List<FiltreActif> _filtresActifs(FacettesClasses f) {
    final l = t.admin.groupes.liste;
    String axe(String nom, String valeur) =>
        t.commun.filtres.axeValeur(axe: nom, valeur: valeur);
    final FiltreListeClasses x = _filtre;
    return <FiltreActif>[
      if (_recherche.isNotEmpty && !_horaire)
        FiltreActif(
          libelle: axe(t.admin.groupes.liste.rechercheLibelle, _recherche),
          onRetirer: () {
            _saisie.clear();
            setState(() {
              _recherche = '';
              _repartir();
            });
          },
        ),
      if (x.type != null)
        FiltreActif(
          libelle: axe(
            t.admin.groupes.filtrePublic,
            libelleTypeClasse(x.type!),
          ),
          onRetirer: () => _filtrer(x.avec(type: () => null)),
        ),
      if (x.genre != null)
        FiltreActif(
          libelle: axe(l.filtreGenre, _libelleGenre(x.genre!)),
          onRetirer: () => _filtrer(x.avec(genre: () => null)),
        ),
      if (x.langue != null)
        FiltreActif(
          libelle: axe(
            t.ge.classes.filtre.langue,
            f.langues
                    .where((FacetteLangue g) => g.code == x.langue)
                    .map((FacetteLangue g) => g.nom)
                    .firstOrNull ??
                x.langue!,
          ),
          onRetirer: () => _filtrer(x.avec(langue: () => null)),
        ),
      if (x.jour != null)
        FiltreActif(
          libelle: axe(l.filtreJour, jourCapitalise(x.jour!)),
          onRetirer: () => _filtrer(x.avec(jour: () => null)),
        ),
      if (x.heure != null)
        FiltreActif(
          libelle: axe(l.filtreHeure, _heure(x.heure!)),
          onRetirer: () => _filtrer(x.avec(heure: () => null)),
        ),
      if (x.fuseau != null)
        FiltreActif(
          libelle: axe(l.filtreFuseau, nomFuseauClasse(x.fuseau!)),
          onRetirer: () => _filtrer(x.avec(fuseau: () => null)),
        ),
      if (x.enseignant != null)
        FiltreActif(
          libelle: axe(
            l.filtreEnseignant,
            f.enseignants
                    .where((FacetteEnseignant e) => e.id == x.enseignant)
                    .map((FacetteEnseignant e) => e.libelle)
                    .firstOrNull ??
                l.filtreEnseignant,
          ),
          onRetirer: () => _filtrer(x.avec(enseignant: () => null)),
        ),
      if (x.remplissage != null)
        FiltreActif(
          libelle: axe(
            l.filtreRemplissage,
            x.remplissage == 'pleine'
                ? l.remplissagePleines
                : l.remplissagePlaces,
          ),
          onRetirer: () => _filtrer(x.avec(remplissage: () => null)),
        ),
      if (x.signal != null)
        FiltreActif(
          libelle: axe(t.admin.pilotage.colonneEtat, switch (x.signal) {
            'penurie' => t.admin.pilotage.filtrePenurie,
            'sous_minimum' => t.admin.pilotage.filtreSousMinimum,
            _ => t.admin.pilotage.filtreAttente,
          }),
          onRetirer: () => _filtrer(x.avec(signal: () => null)),
        ),
    ];
  }

  // ----------------------------------------------------------- commandes

  Widget _champRecherche({bool compact = false}) => KeyedSubtree(
    key: _cleChampRecherche,
    child: ChampRecherche(
      cleChamp: ClassesPage.cleRecherche,
      cleEffacer: const ValueKey<String>('classes-recherche-effacer'),
      controleur: _saisie,
      compact: compact,
      libelle: t.admin.groupes.liste.rechercheLibelle,
      aide: t.ge.classes.rechercheAide,
      onChange: _chercher,
      onValider: (String s) {
        _attente?.cancel();
        final String q = s.trim();
        setState(() {
          _recherche = q.length >= 2 ? q : '';
          _repartir();
        });
      },
    ),
  );

  Widget _presentations() => SelecteurSection<PresentationClasses>(
    key: const ValueKey<String>('classes-presentation'),
    libelle: t.ge.classes.affichage,
    valeur: _presentation,
    epouseSegments: true,
    onChange: (PresentationClasses p) => setState(() {
      _presentation = p;
      _repartir();
      // Les filtres propres a une presentation ne suivent pas dans l'autre.
      if (p == PresentationClasses.parHoraire) {
        _filtre = FiltreListeClasses(
          type: _filtre.type,
          jour: _filtre.jour,
          heure: _filtre.heure,
          fuseau: _filtre.fuseau,
        );
      } else {
        _filtre = _filtre.avec(signal: () => null);
      }
    }),
    sections: <Segment<PresentationClasses>>[
      Segment<PresentationClasses>(
        valeur: PresentationClasses.liste,
        libelle: t.ge.classes.presentation.liste,
      ),
      Segment<PresentationClasses>(
        valeur: PresentationClasses.grille,
        libelle: t.ge.classes.presentation.grille,
      ),
      Segment<PresentationClasses>(
        valeur: PresentationClasses.parHoraire,
        libelle: t.ge.classes.presentation.parHoraire,
      ),
    ],
  );

  /// Les vues. Au bureau, des pastilles avec leur compteur sur une rangee
  /// (maquette) ; au telephone, le selecteur de section.
  Widget _vues(bool bureau, CompteursVuesClasses? compteurs) {
    final List<VueClasses> vues = <VueClasses>[
      for (final VueClasses v in VueClasses.values)
        if (v != VueClasses.parHoraire) v,
    ];
    void choisir(VueClasses v) => setState(() {
      _vue = v;
      _repartir();
    });
    if (bureau) {
      // Sept pastilles ne tiennent pas toutes sur une rangee de 1088 : celles
      // qui ne tiennent pas passent sous « Plus » (jamais de rangee qui
      // defile).
      return RangeeFiltres(
        key: const ValueKey<String>('classes-vues'),
        visiblesMax: vues.length,
        filtres: <Widget>[
          for (final VueClasses v in vues)
            FilterPill(
              key: ValueKey<String>('classes-vue-${v.valeurSql}'),
              libelle: libelleVueClasses(v),
              compteur: compteurs?.pour(v),
              retenue: v == _vue,
              onPress: () => choisir(v),
            ),
        ],
      );
    }
    return SelecteurSection<VueClasses>(
      key: const ValueKey<String>('classes-vues'),
      libelle: t.ge.classes.vues,
      menuAuContenu: !_telephone,
      epouseSegments: !_telephone,
      valeur: _vue,
      onChange: choisir,
      sections: <Segment<VueClasses>>[
        for (final VueClasses v in vues)
          Segment<VueClasses>(
            valeur: v,
            libelle: libelleVueClasses(v),
            compteur: compteurs?.pour(v),
          ),
      ],
    );
  }

  Widget _boutonFiltres(int retenus) => RangeeFiltres.bascule(
    key: ClassesPage.cleFiltres,
    ouverts: _filtresOuverts,
    retenus: retenus,
    onBasculer: () => setState(() => _filtresOuverts = !_filtresOuverts),
  );

  Widget _boutonProjection() => BoutonIcone(
    key: ClassesPage.cleProjection,
    icone: AppIcons.tabletteOuOrdinateur,
    forme: FormeBoutonIcone.carre,
    libelle: t.ge.classes.projection.ouvrir,
    onPress: () => unawaited(context.push<void>(Routes.adminClassesProjection)),
  );

  /// « Reglages des classes » : rendu seulement avec la capacite que les deux
  /// gestes exigent.
  bool get _peutRegler =>
      ref
          .watch(capacitesDirectionProvider)
          .value
          ?.a(CapaciteDirection.reglagesMixiteEnfants) ??
      false;

  Widget _boutonReglages() => BoutonIcone(
    key: ClassesPage.cleReglages,
    icone: AppIcons.reglages,
    forme: FormeBoutonIcone.carre,
    libelle: t.ge.classes.reglages.action,
    onPress: () => ouvrirReglagesClasses(context),
  );

  /// Au telephone seulement : la page garde sa colonne et son bouton flottant.
  bool get _telephone => AppGabarit.de(context) == Gabarit.mobile;

  Widget _boutonCreer() => ActionPrincipale(
    key: ClassesPage.cleCreer,
    libelle: t.ge.classes.creer,
    pleineLargeur: false,
    onPress: () => ouvrirCreationClasse(context, ref),
  );

  /// Ce qui defile avec la liste : les vues, le panneau des filtres, les
  /// filtres retenus. Au telephone, la recherche et le choix de presentation
  /// en premier.
  Widget _tete(
    bool bureau,
    CompteursVuesClasses? compteurs,
    FacettesClasses facettes,
  ) {
    final List<FiltreActif> actifs = _filtresActifs(facettes);
    final bool aVues = _presentation == PresentationClasses.liste;
    final Widget panneau = RangeeFiltres(
      key: const ValueKey<String>('classes-panneau-filtres'),
      enPanneau: true,
      filtres: _menus(facettes),
    );
    // Sous le bureau, la rangee de filtres de la liste : trois puces au plus,
    // puis « Plus ».
    final RangeeFiltres rangee = RangeeFiltres(
      key: const ValueKey<String>('classes-filtres-rangee'),
      filtres: _menus(facettes),
    );
    final Widget? reglages = _peutRegler
        ? LienFleche(
            key: ClassesPage.cleReglages,
            libelle: t.ge.classes.reglages.action,
            alignerEnDebut: true,
            onPress: () => ouvrirReglagesClasses(context),
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!bureau) ...<Widget>[
          if (_telephone) ...<Widget>[
            if (!_horaire) ...<Widget>[_champRecherche(), Ecart.vMd],
            _presentations(),
            Ecart.vMd,
            if (aVues) ...<Widget>[_vues(false, compteurs), Ecart.vMd],
            rangee,
            Ecart.vMd,
          ] else ...<Widget>[
            RangeeCommandes(
              recherche: _horaire ? null : _champRecherche(),
              largeurMinRecherche: ChampRecherche.largeurMinimale(
                context,
                t.admin.groupes.liste.rechercheLibelle,
                aide: t.ge.classes.rechercheAide,
              ),
              actions: <Widget>[_presentations()],
            ),
            Ecart.vMd,
            RangeeCommandes(
              vues: aVues ? _vues(false, compteurs) : null,
              filtres: rangee,
              actions: <Widget>[?reglages],
            ),
            Ecart.vMd,
          ],
          if (actifs.isNotEmpty) ...<Widget>[
            FiltresActifs(filtres: actifs, onToutEffacer: _toutEffacer),
            Ecart.vMd,
          ],
          // Au telephone, « Reglages des classes » en lien, sous les filtres.
          if (_telephone && reglages != null) ...<Widget>[
            Align(alignment: AlignmentDirectional.centerStart, child: reglages),
            Ecart.vMd,
          ],
        ] else ...<Widget>[
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.md,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (!_horaire)
                SizedBox(
                  width: _largeurRecherche,
                  child: _champRecherche(compact: true),
                ),
              _presentations(),
            ],
          ),
          Ecart.vSm,
          if (aVues) ...<Widget>[_vues(true, compteurs), Ecart.vSm],
        ],
        if (bureau && _filtresOuverts) ...<Widget>[
          panneau,
          Ecart.vLg,
        ] else if (bureau && actifs.isNotEmpty) ...<Widget>[
          FiltresActifs(filtres: actifs, onToutEffacer: _toutEffacer),
          Ecart.vLg,
        ],
      ],
    );
  }

  // ------------------------------------------------------------ rendu

  @override
  Widget build(BuildContext context) {
    final bool bureau = DataCollection.enTableau(context);
    final Widget page = _horaire
        ? _pageHoraire(context, bureau)
        : _pageListe(context, bureau);
    // Des la tablette, « Creer une classe » est dans la tete de la page : son
    // bouton flottant couvrait le menu d'une ligne.
    // Au telephone, il flotte en bas, au bord de fin ; pas sur la barre des
    // classes cochees.
    if (!_telephone || _choisies.isNotEmpty) return page;
    return Stack(
      children: <Widget>[
        page,
        PositionedDirectional(
          end: AppSpacing.lg,
          bottom: AppSpacing.lg,
          child: SafeArea(
            child: BoutonIcone(
              key: ClassesPage.cleCreer,
              icone: AppIcons.ajouter,
              forme: FormeBoutonIcone.appel,
              tonAppel: TonAppel.ouvert,
              libelle: t.ge.classes.creer,
              onPress: () => ouvrirCreationClasse(context, ref),
            ),
          ),
        ),
      ],
    );
  }

  Widget _enteteTitre(bool bureau, int? total, {required bool horaire}) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    // AD-X : au telephone, le selecteur de pages d'Operations et des Classes
    // (`pagesOperations`), qui tient lieu de titre ; au bureau, la barre
    // laterale porte deja ces pages et le selecteur ne se pose pas.
    final List<SousLien> pages = pagesOperations();
    final Widget navigation = SousNavigationDomaine(
      onglets: pages,
      indexActif: pages.indexWhere(
        (SousLien o) => o.chemin == Routes.adminOperationsGroupes,
      ),
    );
    if (!bureau) return navigation;
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        navigation,
        Text(t.admin.groupes.titre, style: textes.headlineSmall),
        if (horaire || total != null)
          Text(
            horaire
                ? t.ge.classes.compteParHoraire
                : t.ge.classes.compte(n: total!),
            style: palette.inkMuted.applyTo(textes.bodyMedium!),
          ),
      ],
    );
  }

  List<Widget> _actionsEntete(bool bureau, int retenus) => <Widget>[
    if (bureau) ...<Widget>[
      _boutonFiltres(retenus),
      if (_peutRegler) _boutonReglages(),
      _boutonProjection(),
    ],
    if (!_telephone) _boutonCreer(),
  ];

  /// La largeur de la recherche, sur sa ligne avec le choix de presentation.
  static const double _largeurRecherche = 360;

  /// Hors ligne, sans lecture a montrer : ce qui manque et une relecture, sans
  /// redire l'absence de reseau que le bandeau de la page porte deja.
  Widget? _etatHorsLigne(Object erreur, VoidCallback? reessayer) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    if (!horsLigne || erreur is CapaciteIndisponible) return null;
    return EtatSansDonnees(
      key: const ValueKey<String>('classes-sans-donnees'),
      quoi: t.admin.groupes.sansDonnees,
      onAction: reessayer,
    );
  }

  Widget _squelette() => LayoutBuilder(
    builder: (BuildContext _, BoxConstraints c) {
      final double pas = AppMetriques.of(context).cibleTactile + AppSpacing.sm;
      final int n = c.hasBoundedHeight
          ? (c.maxHeight / pas).floor().clamp(2, 12)
          : 8;
      return Skeleton.tableDense(lignes: n);
    },
  );

  Widget _pageListe(BuildContext context, bool bureau) {
    final RequeteListeClasses requete = _requete;
    final AsyncValue<PageListeClasses> lecture = _lecture.lire(
      ref.watch(listeClassesProvider(requete)),
    );
    final PageListeClasses? connue = lecture.value;
    final FacettesClasses facettes =
        connue?.facettes ?? const FacettesClasses();
    final bool grille = _presentation == PresentationClasses.grille;
    final Widget barre = BarreRechargement(actif: _lecture.recharge);
    final Widget bloc = BlocAsynchrone<PageListeClasses>(
      valeur: lecture,
      squelette: _squelette(),
      titreEchec: t.ge.classes.erreur,
      onReessayer: _relire,
      erreurVersEtat: _etatHorsLigne,
      construire: (PageListeClasses page) => _corpsListe(page, bureau, grille),
    );
    final List<FiltreActif> actifs = _filtresActifs(facettes);
    return PageShell(
      key: ClassesPage.clePage,
      entete: _enteteTitre(bureau, connue?.total, horaire: false),
      titre: t.admin.groupes.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      actionsEntete: _actionsEntete(bureau, actifs.length),
      // Le tableau porte son propre defilement (la tete de la page avec lui) ;
      // la grille defile avec la page : une seule barre de defilement.
      defilante: grille,
      actions: grille || connue == null ? null : _barre(connue),
      child: grille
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

  /// La liste de l'ecran, a exporter : memes vue, recherche et filtres, et les
  /// classes cochees.
  SourceListe _source(PageListeClasses page) => sourceClasses(
    lues: page.lignes,
    total: page.total,
    cochees: _choisies.values,
    precision: libelleVueClasses(_vue),
    horaire: (LigneClasse c) => horaireDeClasse(c, _fuseaux),
    page: (String? curseur) => ref
        .read(portClassesProvider)
        .lister(
          _vue,
          recherche: _recherche.isEmpty ? null : _recherche,
          filtre: _filtre,
          curseur: curseur,
          taille: 100,
        ),
  );

  void _basculerPage(List<LigneClasse> lignes, {required bool cocher}) =>
      setState(() {
        for (final LigneClasse c in lignes) {
          if (cocher) {
            _choisies[c.id] = c;
          } else {
            _choisies.remove(c.id);
          }
        }
      });

  /// La barre des classes cochees. Une classe ne se supprime pas et ne recoit pas
  /// de message en lot : elle s'exporte.
  Widget? _barre(PageListeClasses page) {
    if (_choisies.isEmpty) return null;
    final int ici = page.lignes
        .where((LigneClasse c) => _choisies.containsKey(c.id))
        .length;
    return BarreChoix(
      compte: t.choisir.classes(n: _choisies.length),
      nombre: _choisies.length,
      surLaPage: ici,
      nombreTout: page.lignes.length,
      onToutCocher: ici == page.lignes.length
          ? null
          : () => _basculerPage(page.lignes, cocher: true),
      onRelacher: () => setState(_choisies.clear),
      actions: actionExporter(
        context,
        ref,
        sujet: SujetExport.classe,
        liste: () => _source(page),
      ),
    );
  }

  Widget _corpsListe(PageListeClasses page, bool bureau, bool grille) {
    _fuseaux = fuseauxDesLignes(ref, page.lignes);
    final Widget commandes = _tete(bureau, page.compteurs, page.facettes);
    final Widget tete = page.lignes.isEmpty
        ? commandes
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              commandes,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienExporter(
                  sujet: SujetExport.classe,
                  liste: () => _source(page),
                ),
              ),
              Ecart.vSm,
            ],
          );
    final bool reduit = _recherche.isNotEmpty || !_filtre.vide;
    if (page.lignes.isEmpty) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            tete,
            if (reduit || _vue != VueClasses.ouvertes)
              EmptyState(
                key: const ValueKey<String>('classes-vide-filtre'),
                message: t.ge.classes.videFiltre,
                invitation: t.ge.classes.videFiltreDetail,
                libelleAction: reduit ? t.commun.listes.toutEffacer : null,
                onAction: reduit ? _toutEffacer : null,
                registre: RegistreVide.actionnable,
                icone: AppIcons.rienAAfficher,
              )
            else
              EmptyState(
                key: const ValueKey<String>('classes-vide'),
                message: t.ge.classes.vide,
                invitation: t.ge.classes.videDetail,
                libelleAction: t.ge.classes.voirAOuvrir,
                onAction: () => unawaited(
                  context.push<void>(Routes.adminOperationsDemandesCreneaux),
                ),
                registre: RegistreVide.actionnable,
                icone: AppIcons.classes,
              ),
          ],
        ),
      );
    }
    final Widget pied = _pied(page);
    if (grille) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          tete,
          _Grille(lignes: page.lignes, onOuvrir: _ouvrir),
          Ecart.vMd,
          pied,
          const MentionHeures(),
        ],
      );
    }
    return _Tableau(
      lignes: page.lignes,
      tete: tete,
      pied: pied,
      cleTable: 'classes-table-${_vue.name}-$_recherche-$_index',
      onOuvrir: _ouvrir,
      // Une case seulement si l'export existe : c'est lui qui en fait quelque
      // chose.
      selection: ref.watch(portListeImprimeeProvider) == null
          ? null
          : SelectionCollection<LigneClasse>(
              estCochee: (LigneClasse c) => _choisies.containsKey(c.id),
              onBasculer: (LigneClasse c) => setState(() {
                if (_choisies.remove(c.id) == null) _choisies[c.id] = c;
              }),
              onBasculerPage: (bool cocher) =>
                  _basculerPage(page.lignes, cocher: cocher),
              libelleLigne: nomDeClasse,
            ),
    );
  }

  PiedDeListe _pied(PageListeClasses page) {
    final int debut = _index * page.taille + 1;
    return PiedDeListe(
      key: const ValueKey<String>('classes-pagination'),
      debut: debut,
      fin: debut - 1 + page.lignes.length,
      total: page.total,
      onPrecedent: _index > 0 ? _precedente : null,
      onSuivant: page.suivant == null ? null : () => _suivante(page.suivant),
      mention: t.commun.listes.parPage(n: '${page.taille}'),
    );
  }

  Widget _pageHoraire(BuildContext context, bool bureau) {
    final RequeteHorairesClasses requete = _requeteHoraires;
    final AsyncValue<PageHoraires> lecture = _lectureHoraires.lire(
      ref.watch(horairesClassesProvider(requete)),
    );
    // Les valeurs des menus viennent des classes (toutes) : une seule ligne
    // lue pour les avoir.
    final AsyncValue<PageListeClasses> pourMenus = ref.watch(
      listeClassesProvider(
        const RequeteListeClasses(vue: VueClasses.toutes, taille: 1),
      ),
    );
    final FacettesClasses facettes =
        pourMenus.value?.facettes ?? const FacettesClasses();
    final Widget barre = BarreRechargement(actif: _lectureHoraires.recharge);
    final Widget bloc = BlocAsynchrone<PageHoraires>(
      valeur: lecture,
      squelette: _squelette(),
      titreEchec: t.ge.classes.horaire.erreur,
      onReessayer: _relire,
      erreurVersEtat: _etatHorsLigne,
      construire: (PageHoraires page) {
        final Widget tete = _tete(bureau, null, facettes);
        if (page.lignes.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              tete,
              if (!_filtre.vide)
                EmptyState(
                  key: const ValueKey<String>('classes-horaire-vide-filtre'),
                  message: t.ge.classes.videFiltre,
                  invitation: t.ge.classes.videFiltreDetail,
                  libelleAction: t.commun.listes.toutEffacer,
                  onAction: _toutEffacer,
                  registre: RegistreVide.actionnable,
                  icone: AppIcons.rienAAfficher,
                )
              else
                EmptyState(
                  key: const ValueKey<String>('classes-horaire-vide'),
                  message: t.ge.classes.horaire.vide,
                  invitation: t.ge.classes.horaire.videDetail,
                  registre: RegistreVide.subi,
                  icone: AppIcons.rienAAfficher,
                ),
            ],
          );
        }
        final int debut = _index * 50 + 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            tete,
            VueParHoraire(page: page),
            Ecart.vMd,
            PiedDeListe(
              key: const ValueKey<String>('classes-horaire-pagination'),
              debut: debut,
              fin: debut - 1 + page.lignes.length,
              total: page.total,
              onPrecedent: _index > 0 ? _precedente : null,
              onSuivant: page.suivant == null
                  ? null
                  : () => _suivante(page.suivant),
            ),
          ],
        );
      },
    );
    return PageShell(
      key: ClassesPage.clePage,
      entete: _enteteTitre(bureau, null, horaire: true),
      titre: t.admin.groupes.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      actionsEntete: _actionsEntete(bureau, _filtresActifs(facettes).length),
      defilante: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[barre, bloc],
      ),
    );
  }
}

// ------------------------------------------------------------------ vues

/// Vrai quand la colonne Enseignant dit deja « Sans enseignant » ; la phase
/// n'est alors pas redite a cote du nom.
bool _phaseDiteParEnseignant(LigneClasse c) =>
    c.phase == PhaseClasse.sansEnseignant &&
    !c.fermee &&
    nomEnseignantClasse(c) == null;

/// La liste en tableau (cartes sur telephone) : `DataCollection`, le composant
/// des listes de la direction.
class _Tableau extends ConsumerWidget {
  const _Tableau({
    required this.lignes,
    required this.tete,
    required this.pied,
    required this.cleTable,
    required this.onOuvrir,
    required this.selection,
  });

  final List<LigneClasse> lignes;
  final Widget tete;
  final Widget pied;
  final String cleTable;
  final SelectionCollection<LigneClasse>? selection;
  final void Function(LigneClasse c) onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool bureau = DataCollection.enTableau(context);
    final fuseaux = fuseauxDesLignes(ref, lignes);
    final CapacitesDirection capacites =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    return DataCollection<LigneClasse>(
      key: ValueKey<String>(cleTable),
      prendTeteDePage: true,
      tete: tete,
      densiteTelephone: true,
      lignesCartes: true,
      lignes: lignes,
      cle: (LigneClasse c) => ClassesPage.cleLigne(c.id),
      onSelectionner: onOuvrir,
      selection: selection,
      // Au telephone, la place du bouton flottant sous le pied.
      piedDePage: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const MentionHeures(),
          if (AppGabarit.de(context) == Gabarit.mobile)
            const SizedBox(height: AppTouchTarget.standard + AppSpacing.lg),
        ],
      ),
      piedCollant: pied,
      actionsLigne: (BuildContext contexte, LigneClasse c) => c.fermee
          ? const SizedBox.shrink()
          : MenuActions(
              points: true,
              objet: nomDeClasse(c),
              actions: <EntreeAction>[
                EntreeAction(
                  libelle: t.ge.classes.menuOuvrir,
                  onChoix: () => onOuvrir(c),
                ),
                ...entreesGestesClasse(
                  contexte,
                  ref,
                  classeListeDeLigne(c, capacites),
                ),
              ],
            ),
      colonnes: <ColonneDonnees<LigneClasse>>[
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.classe,
          role: RoleColonne.identifiante,
          flex: 310,
          // Le cercle, « Khadija » et « Active » sur une ligne.
          largeurMin: 200,
          // Sur une tablette, « Garçons · Mercredi 18:00 · Heure de La Mecque :
          // 20:00 · 3 / 5 · Français » sur une ligne.
          partTablette: 16,
          texte: nomDeClasse,
          // Au bureau : le cercle, le nom, la phase a cote, ou dessous quand
          // les deux ne tiennent pas. « Sans enseignant » n'y est pas redit, la
          // colonne Enseignant le dit deja.
          rendu: bureau
              ? (BuildContext _, LigneClasse c) => AvatarNom.enLigne(
                  prenom: c.libelle,
                  nom: nomDeClasse(c),
                  diametre: AppAvatar.petit,
                  finSousLeNom: true,
                  fin: _phaseDiteParEnseignant(c)
                      ? null
                      : PastillePhase(phase: c.phase),
                )
              : null,
        ),
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.public,
          flex: 70,
          // « Hommes ».
          largeurMin: 65.5,
          texte: libellePublicClasse,
        ),
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.horaire,
          flex: 160,
          // « Dimanche 19:00 · Heure de La Mecque : 21:00 » sur deux lignes.
          largeurMin: 150,
          texte: (LigneClasse c) =>
              c.fermee ? (c.motifFin ?? '') : horaireDeClasse(c, fuseaux),
        ),
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.enseignant,
          flex: 150,
          // « Sans enseignant » : un mot par ligne au plus etroit, une seule
          // ligne des que la place le permet.
          largeurMin: 116,
          partTablette: 6,
          texte: (LigneClasse c) => c.fermee
              ? ''
              : (nomEnseignantClasse(c) ?? t.ge.classes.sansEnseignant),
          // Au telephone, le texte seul : une pastille a cote du nom ne
          // tient pas a 320.
          rendu: (BuildContext _, LigneClasse c) {
            if (c.fermee) return const SizedBox.shrink();
            final String? ens = nomEnseignantClasse(c);
            if (ens != null) return EnseignantDeLaClasse(classe: c);
            if (!bureau) return Text(t.ge.classes.sansEnseignant);
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusPill(
                libelle: t.ge.classes.sansEnseignant,
                ton: TonEtat.alerte,
              ),
            );
          },
        ),
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.eleves,
          flex: 56,
          largeurMin: 50,
          tabulaire: true,
          texte: (LigneClasse c) =>
              c.fermee ? '' : '${c.effectif} / ${c.capacite}',
          rendu: !bureau
              ? null
              : (BuildContext _, LigneClasse c) => c.fermee
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.xs,
                        children: <Widget>[
                          EffectifSur(classe: c),
                          JaugeEffectif(
                            effectif: c.effectif,
                            capacite: c.capacite,
                          ),
                        ],
                      ),
        ),
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.langue,
          flex: 66,
          // « Français ».
          largeurMin: 61,
          texte: (LigneClasse c) =>
              c.langue?.nom ?? (c.fermee ? '' : t.ge.classes.langueAPoser),
        ),
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.signaux,
          role: RoleColonne.aPart,
          flex: 216,
          largeurMin: 142,
          partTablette: 7,
          texte: (LigneClasse c) =>
              signauxDeClasse(c).map((SignalDit s) => s.libelle).join(', '),
          rendu: (BuildContext _, LigneClasse c) =>
              PastillesSignaux(classe: c, max: bureau ? 2 : 3),
        ),
      ],
    );
  }
}

/// La vue « Grille » : une carte par classe.
class _Grille extends ConsumerWidget {
  const _Grille({required this.lignes, required this.onOuvrir});

  final List<LigneClasse> lignes;
  final void Function(LigneClasse c) onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fuseaux = fuseauxDesLignes(ref, lignes);
    final bool bureau = DataCollection.enTableau(context);
    return GrilleCartes(
      // Deux cartes par rangee sur une tablette, debout comprise ; l'ordinateur
      // garde ses cartes de 360 au moins.
      largeurMinimale: bureau ? 360 : AppGabarit.largeurMinCarte,
      colonnesMax: bureau ? 4 : 2,
      suitTexte: !bureau,
      children: <Widget>[
        for (final LigneClasse c in lignes)
          CarteClasse(
            key: ClassesPage.cleLigne(c.id),
            classe: c,
            horaire: c.fermee ? '' : horaireDeClasse(c, fuseaux),
            onOuvrir: () => onOuvrir(c),
          ),
      ],
    );
  }
}
