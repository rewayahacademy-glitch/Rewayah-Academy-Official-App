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
import '../../core/documents/liste_imprimee.dart' show SourceListe;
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
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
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
import '../../core/widgets/puce_filtre_actif.dart';
import '../../core/widgets/rangee_commandes.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/sous_navigation_domaine.dart';
import '../creneaux/plages.dart' show jourCapitalise;
import '../exporter/exporter.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/lien_exporter.dart';
import 'en_ce_moment.dart';
import 'libelles_classes.dart';
import 'ligne_vers_classe.dart';
import 'par_horaire_classes.dart';
import 'reglages_classes.dart';
import 'table_classes.dart';
import 'vues_classes.dart';

/// Les trois pages de « Classes ».
enum PresentationClasses {
  /// Les cours qui se tiennent.
  enCeMoment,

  /// Une ligne par classe (tableau au bureau).
  liste,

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

  /// La presentation ouverte (`liste` ; sinon « En ce moment »).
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

  /// Le menu de la liste, a 1400 et plus.
  static const Key cleOutils = ValueKey<String>('classes-outils');

  /// « Chercher une classe ».
  static const Key cleRechercher = ValueKey<String>('classes-rechercher');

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
    // `?aff=grille` est l'ancienne grille. Une adresse qui cherche ou qui filtre
    // ouvre la liste.
    final bool liste =
        w.presentationInitiale == 'liste' ||
        w.vueInitiale != null ||
        w.rechercheInitiale.trim().isNotEmpty;
    return liste ? PresentationClasses.liste : PresentationClasses.enCeMoment;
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
      if (!_horaire && DataCollection.enTableau(context))
        MenuFiltre<VueClasses>(
          key: const ValueKey<String>('classes-filtre-vue'),
          libelle: t.coursDirect.moment.liste.etat,
          valeur: _vuesRangees.contains(_vue) ? _vue : null,
          entrees: <EntreeFiltre<VueClasses>>[
            EntreeFiltre<VueClasses>(
              valeur: null,
              libelle: libelleVueClasses(VueClasses.ouvertes),
            ),
            for (final VueClasses v in _vuesRangees)
              EntreeFiltre<VueClasses>(
                valeur: v,
                libelle: libelleVueClasses(v),
              ),
          ],
          onChoix: (VueClasses? v) => _choisirVue(v ?? VueClasses.ouvertes),
        ),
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
        valeur: PresentationClasses.enCeMoment,
        libelle: t.ge.classes.presentation.enCeMoment,
      ),
      Segment<PresentationClasses>(
        valeur: PresentationClasses.liste,
        libelle: _telephone
            ? t.ge.classes.presentation.toutesCourt
            : t.ge.classes.presentation.toutes,
      ),
      Segment<PresentationClasses>(
        valeur: PresentationClasses.parHoraire,
        libelle: _telephone
            ? t.ge.classes.presentation.horairesCourt
            : t.ge.classes.presentation.parHoraire,
      ),
    ],
  );

  void _choisirVue(VueClasses v) => setState(() {
    _vue = v;
    _repartir();
  });

  static const Set<VueClasses> _vuesRangees = <VueClasses>{
    VueClasses.sousMinimum,
    VueClasses.fermees,
    VueClasses.toutes,
  };

  /// Les vues. Au bureau, des pastilles avec leur compteur sur une rangee
  /// (maquette) ; au telephone, le selecteur de section.
  Widget _vues(
    bool bureau,
    CompteursVuesClasses? compteurs, {
    int retenus = 0,
  }) {
    // Au bureau, les quatre vues de chaque jour ; les autres sont dans « Plus de
    // filtres », sauf celle qui est ouverte.
    final List<VueClasses> vues = <VueClasses>[
      for (final VueClasses v in VueClasses.values)
        if (v != VueClasses.parHoraire &&
            (!bureau || !_vuesRangees.contains(v) || v == _vue))
          v,
    ];
    if (bureau) {
      return RangeeFiltres(
        key: const ValueKey<String>('classes-vues'),
        visiblesMax: vues.length + 1,
        filtres: <Widget>[
          for (final VueClasses v in vues)
            FilterPill(
              key: ValueKey<String>('classes-vue-${v.valeurSql}'),
              libelle: libelleVueClasses(v),
              compteur: compteurs?.pour(v),
              retenue: v == _vue,
              onPress: () => _choisirVue(v),
            ),
          FilterPill(
            key: ClassesPage.cleFiltres,
            libelle: t.coursDirect.moment.liste.plusDeFiltres,
            compteur: retenus == 0 ? null : retenus,
            retenue: _filtresOuverts,
            onPress: () => setState(() => _filtresOuverts = !_filtresOuverts),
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
      onChange: _choisirVue,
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

  /// Une classe nait quand un eleve recoit son enseignant.
  void _placer() => unawaited(context.push<void>(RoutesGestionEleves.aPlacer));

  Widget _boutonCreer() => ActionPrincipale(
    key: ClassesPage.cleCreer,
    libelle: t.placer.titre,
    pleineLargeur: false,
    onPress: _placer,
  );

  /// Ce qui defile avec la liste : les vues, le panneau des filtres, les
  /// filtres retenus. Au telephone, la recherche et le choix de presentation
  /// en premier.
  Widget _tete(
    bool bureau,
    CompteursVuesClasses? compteurs,
    FacettesClasses facettes, {
    Widget? exporter,
  }) {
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
        if (!_telephone && !_auTitre && exporter != null)
          Align(alignment: AlignmentDirectional.centerStart, child: exporter),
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
          // Au telephone, « Exporter » et « Reglages des classes » en liens, sous
          // les filtres.
          if (_telephone && (reglages ?? exporter) != null) ...<Widget>[
            Wrap(
              spacing: AppSpacing.lg,
              children: <Widget>[?exporter, ?reglages],
            ),
            Ecart.vMd,
          ],
        ] else ...<Widget>[
          if (!_auTitre) ...<Widget>[
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.md,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                _presentations(),
                if (!_horaire)
                  SizedBox(
                    width: _largeurRecherche,
                    child: _champRecherche(compact: true),
                  ),
              ],
            ),
            Ecart.vSm,
          ] else if (!_horaire && _champVisible) ...<Widget>[
            _champRecherche(compact: true),
            Ecart.vSm,
          ],
          if (aVues) ...<Widget>[
            Row(
              spacing: AppSpacing.sm,
              children: <Widget>[
                Expanded(child: _vues(true, compteurs, retenus: actifs.length)),
                if (_auTitre) ...<Widget>[?exporter, _outils()],
              ],
            ),
            Ecart.vSm,
          ],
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
    if (_presentation == PresentationClasses.enCeMoment) return _pageMoment();
    final Widget page = _horaire
        ? _pageHoraire(context, bureau)
        : _pageListe(context, bureau);
    // Des la tablette, « Creer une classe » est dans la tete de la page : son
    // bouton flottant couvrait le menu d'une ligne.
    if (!_telephone) return page;
    // Au telephone, il flotte en bas, au bord de fin.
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
              libelle: t.placer.titre,
              onPress: _placer,
            ),
          ),
        ),
      ],
    );
  }

  /// « Rechercher » depuis « En ce moment » : la liste, le curseur dans le champ.
  void _rechercher() {
    setState(() {
      _presentation = PresentationClasses.liste;
      _champOuvert = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final BuildContext? c = _cleChampRecherche.currentContext;
      if (!mounted || c == null) return;
      void visiter(Element e) {
        if (e.widget is EditableText) {
          (e.widget as EditableText).focusNode.requestFocus();
          return;
        }
        e.visitChildElements(visiter);
      }

      (c as Element).visitChildElements(visiter);
    });
  }

  /// A partir de cette largeur, les trois pages et « Rechercher » tiennent sur la
  /// ligne du titre (texte non agrandi).
  static const double _largeurAuTitre = 1400;

  /// A 1400 et plus, le champ de recherche s'ouvre a la demande.
  bool _champOuvert = false;

  bool get _champVisible => _champOuvert || _recherche.isNotEmpty;

  Widget _boutonRechercher() => ActionPrincipale(
    key: ClassesPage.cleRechercher,
    libelle: t.ge.classes.rechercher,
    niveau: NiveauAction.secondaire,
    pleineLargeur: false,
    compacte: !_auTitre,
    onPress: _rechercher,
  );

  bool get _auTitre =>
      MediaQuery.sizeOf(context).width >= _largeurAuTitre &&
      MediaQuery.textScalerOf(context).scale(1) <= 1;

  Widget _pageMoment() {
    final bool bureau = !_telephone;
    final bool auTitre = _auTitre;
    final Widget rechercher = _boutonRechercher();
    return PageShell(
      key: ClassesPage.clePage,
      entete: _enteteTitre(bureau, null, horaire: false),
      titre: t.admin.groupes.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      actionsEntete: <Widget>[
        if (auTitre) ...<Widget>[_presentations(), rechercher],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_telephone) ...<Widget>[
            _presentations(),
            Ecart.vLg,
          ] else if (!auTitre) ...<Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.sm,
              children: <Widget>[_presentations(), rechercher],
            ),
            Ecart.vLg,
          ],
          EnCeMoment(fin: bureau ? _boutonProjection() : null),
        ],
      ),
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

  /// Vrai : « Exporter » tient sur la ligne du titre (texte non agrandi).
  bool get _exporterAuTitre =>
      !_telephone && MediaQuery.textScalerOf(context).scale(1) <= 1.3;

  Widget _lienExporter(PageListeClasses page) =>
      LienExporter(sujet: SujetExport.classe, liste: () => _source(page));

  /// A 1400 et plus : ce qui se fait de toute la liste, au bout des vues.
  Widget _outils() => KeyedSubtree(
    key: ClassesPage.cleOutils,
    child: MenuActions(
      points: true,
      libelle: t.coursDirect.moment.liste.outils,
      actions: <EntreeAction>[
        EntreeAction(libelle: t.placer.titre, onChoix: _placer),
        EntreeAction(
          libelle: t.ge.classes.projection.ouvrir,
          onChoix: () =>
              unawaited(context.push<void>(Routes.adminClassesProjection)),
        ),
        if (_peutRegler)
          EntreeAction(
            libelle: t.ge.classes.reglages.action,
            onChoix: () => ouvrirReglagesClasses(context),
          ),
      ],
    ),
  );

  /// A 1400 et plus, les trois pages et la recherche ; en dessous, les outils,
  /// et les pages passent sous le titre.
  List<Widget> _actionsEntete(bool bureau, int retenus, {Widget? exporter}) =>
      _auTitre && bureau
      ? <Widget>[
          _presentations(),
          if (_horaire) ...<Widget>[_boutonFiltres(retenus), _outils()] else
            _boutonRechercher(),
        ]
      : <Widget>[
          if (_exporterAuTitre) ?exporter,
          if (bureau) ...<Widget>[
            if (_horaire) _boutonFiltres(retenus),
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
    final Widget barre = BarreRechargement(actif: _lecture.recharge);
    final Widget bloc = BlocAsynchrone<PageListeClasses>(
      valeur: lecture,
      squelette: _squelette(),
      titreEchec: t.ge.classes.erreur,
      onReessayer: _relire,
      erreurVersEtat: _etatHorsLigne,
      construire: (PageListeClasses page) => _corpsListe(page, bureau),
    );
    final List<FiltreActif> actifs = _filtresActifs(facettes);
    return PageShell(
      key: ClassesPage.clePage,
      // A 1400 et plus, la vue porte deja son compte.
      entete: _enteteTitre(
        bureau,
        _auTitre ? null : connue?.total,
        horaire: false,
      ),
      titre: t.admin.groupes.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      actionsEntete: _actionsEntete(
        bureau,
        actifs.length,
        exporter: connue == null || connue.lignes.isEmpty
            ? null
            : _lienExporter(connue),
      ),
      // Le tableau porte son propre defilement, la tete de la page avec lui.
      defilante: false,
      child: ColonneCorps(
        children: <Widget>[
          barre,
          Expanded(child: bloc),
        ],
      ),
    );
  }

  /// La liste de l'ecran, a exporter : memes vue, recherche et filtres. Pas de case :
  /// une classe ne fait que s'exporter, et la case coutait une ligne visible.
  SourceListe _source(PageListeClasses page) => sourceClasses(
    lues: page.lignes,
    total: page.total,
    cochees: const <LigneClasse>[],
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

  Widget _corpsListe(PageListeClasses page, bool bureau) {
    _fuseaux = fuseauxDesLignes(ref, page.lignes);
    final Widget tete = _tete(
      bureau,
      page.compteurs,
      page.facettes,
      exporter: page.lignes.isEmpty || (_exporterAuTitre && !_auTitre)
          ? null
          : _lienExporter(page),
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
                onAction: () =>
                    unawaited(context.push<void>(RoutesGestionEleves.aPlacer)),
                registre: RegistreVide.actionnable,
                icone: AppIcons.classes,
              ),
          ],
        ),
      );
    }
    final Widget pied = _pied(page);
    return TableClasses(
      lignes: page.lignes,
      tete: tete,
      pied: pied,
      cleTable: 'classes-table-${_vue.name}-$_recherche-$_index',
      onOuvrir: _ouvrir,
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
