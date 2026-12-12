// NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, directeur, 03/12/2026) : la
// liste des enseignants de l'academie, pour les familles, les eleves et la
// direction. Aucun statut ni « en recrutement » (directeur, 04/12/2026 : le
// recrutement est un terme interne ; pour les familles, ils sont recrutes).
//
// Une liste pleine page (LISTES-1, DEFILEMENT) : la recherche et les trois menus
// de filtre (genre, langue, pays) defilent avec les lignes ; au bureau, une table
// a en-tete colle, au telephone, une ligne dense par personne. Une ligne ouvre la
// fiche. Le pays du fuseau, avec son drapeau, se lit sur la ligne de legende,
// avant les langues (directeur, 12/12/2026, amendement de DECISION-DRAPEAUX-
// 2026-12-03) ; jamais sur l'avatar. La suite se lit page par page : pied
// « Precedents · tranche · Suivants », la pile des pages deja lues rendant le
// retour sans nouvel appel.
//
// Les cinq etats : chargement (squelette), contenu, vide (avec « Tout effacer »
// quand un filtre reduit la liste), erreur (« Reessayer »), hors ligne (bandeau
// de la page). La suite se lit par le curseur du serveur, sous la derniere ligne.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/derniere_lecture.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/pays_iso.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pays_enseignant.dart';
import '../../core/widgets/pied_de_liste.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/skeleton.dart';
import '../foyer/photo_eleve.dart';
import 'libelles_nos_enseignants.dart';
import 'port_nos_enseignants.dart';

/// La page « Nos enseignants ».
class NosEnseignantsPage extends ConsumerStatefulWidget {
  /// Cree la page. [ouvrirFiche] ouvre la fiche d'une personne ; [onRetour]
  /// ramene au Compte.
  const NosEnseignantsPage({
    required this.ouvrirFiche,
    super.key,
    this.onRetour,
    this.genreInitial,
  });

  /// Le genre pose au depart (`female` ou `male`), quand la page est ouverte
  /// depuis le choix d'un creneau (LIEN-NOS-ENSEIGNANTS) ; `null` : sans filtre.
  /// La personne le change comme n'importe quel filtre.
  final String? genreInitial;

  /// Ouvre la fiche de la personne [id].
  final void Function(BuildContext context, String id) ouvrirFiche;

  /// Le retour vers l'ecran d'avant.
  final VoidCallback? onRetour;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('nos-enseignants');

  /// La cle de la ligne d'une personne.
  static Key cleLigne(String id) => ValueKey<String>('nos-enseignants-$id');

  /// La cle du pied de liste (« Precedents », la tranche, « Suivants »).
  static const Key clePied = ValueKey<String>('nos-enseignants-pied');

  /// Les cles des trois menus.
  static const Key cleGenre = ValueKey<String>('nos-enseignants-genre');

  /// Le menu des langues.
  static const Key cleLangue = ValueKey<String>('nos-enseignants-langue');

  /// Le menu des pays.
  static const Key clePays = ValueKey<String>('nos-enseignants-pays');

  /// Le champ de recherche.
  static const Key cleRecherche = ValueKey<String>('nos-enseignants-recherche');

  @override
  ConsumerState<NosEnseignantsPage> createState() => _NosEnseignantsPageState();
}

class _NosEnseignantsPageState extends ConsumerState<NosEnseignantsPage> {
  String _recherche = '';
  late String? _genre = widget.genreInitial;
  String? _langue;
  String? _pays;
  final TextEditingController _saisie = TextEditingController();
  Timer? _attente;
  final GlobalKey _cleChamp = GlobalKey();
  final DerniereLecture<PageCurseur<EnseignantVitrine>> _lecture =
      DerniereLecture<PageCurseur<EnseignantVitrine>>();

  // La navigation par pages de la requete en cours. Le curseur du serveur
  // n'avance que dans un sens : chaque page lue (a partir de la deuxieme) est
  // gardee ici avec son propre curseur `suivant`, ce qui rend « Precedents »
  // sans nouvel appel. La premiere page vient du fournisseur.
  RequeteVitrine? _suiteDe;
  final Map<int, PageCurseur<EnseignantVitrine>> _pages =
      <int, PageCurseur<EnseignantVitrine>>{};
  int _indexPage = 0;
  bool _suiteEnCours = false;
  bool _suiteEchec = false;

  @override
  void dispose() {
    _attente?.cancel();
    _saisie.dispose();
    super.dispose();
  }

  RequeteVitrine get _requete => RequeteVitrine(
    recherche: _recherche,
    genre: _genre,
    langue: _langue,
    pays: _pays,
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
      _genre = null;
      _langue = null;
      _pays = null;
    });
  }

  Future<void> _chargerSuite(
    RequeteVitrine requete,
    String curseur,
    int index,
  ) async {
    setState(() {
      _suiteEnCours = true;
      _suiteEchec = false;
    });
    try {
      final ValeursFiltresVitrine valeurs = await ref.read(
        filtresVitrineProvider.future,
      );
      final String? pays = requete.pays;
      final PageCurseur<EnseignantVitrine> page = await ref
          .read(portNosEnseignantsProvider)
          .lister(
            recherche: requete.recherche.isEmpty ? null : requete.recherche,
            genre: requete.genre,
            langue: requete.langue,
            fuseaux: pays == null ? null : valeurs.fuseauxDuPays(pays),
            curseur: curseur,
          );
      if (!mounted || _suiteDe != requete) return;
      setState(() {
        _pages[index] = page;
        _indexPage = index;
        _suiteEnCours = false;
      });
      _remonter();
    } on Object {
      if (!mounted || _suiteDe != requete) return;
      setState(() {
        _suiteEnCours = false;
        _suiteEchec = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool permis = ref.watch(peutOuvrirNosEnseignantsProvider);
    if (!permis) {
      return PageShell(
        key: NosEnseignantsPage.clePage,
        titre: t.nosEnseignants.titre,
        onRetour: widget.onRetour,
        child: EmptyState(
          key: const ValueKey<String>('nos-enseignants-indisponible'),
          message: t.nosEnseignants.indisponible,
          registre: RegistreVide.subi,
          icone: AppIcons.verrou,
        ),
      );
    }
    final RequeteVitrine requete = _requete;
    if (_suiteDe != requete) {
      _suiteDe = requete;
      _pages.clear();
      _indexPage = 0;
      _suiteEnCours = false;
      _suiteEchec = false;
    }
    final AsyncValue<PageCurseur<EnseignantVitrine>> premiere = _lecture.lire(
      ref.watch(premierePageVitrineProvider(requete)),
    );
    final Widget bloc = BlocAsynchrone<PageCurseur<EnseignantVitrine>>(
      valeur: premiere,
      squelette: const Skeleton.tableDense(lignes: 8),
      titreEchec: t.nosEnseignants.erreur,
      onReessayer: () {
        ref.invalidate(filtresVitrineProvider);
        ref.invalidate(premierePageVitrineProvider(requete));
      },
      construire: (PageCurseur<EnseignantVitrine> page) =>
          _corps(page, requete),
    );
    return PageShell(
      key: NosEnseignantsPage.clePage,
      titre: t.nosEnseignants.titre,
      sousTitre: t.nosEnseignants.intro,
      onRetour: widget.onRetour,
      teteAvecLaListe: true,
      defilante: false,
      child: ColonneCorps(
        children: <Widget>[
          BarreRechargement(actif: _lecture.recharge),
          Expanded(child: bloc),
        ],
      ),
    );
  }

  /// La recherche et les trois menus, qui defilent avec la liste.
  Widget _commandes() {
    final ValeursFiltresVitrine valeurs =
        ref.watch(filtresVitrineProvider).value ??
        const ValeursFiltresVitrine();
    final Widget recherche = KeyedSubtree(
      key: _cleChamp,
      child: ChampRecherche(
        cleChamp: NosEnseignantsPage.cleRecherche,
        controleur: _saisie,
        libelle: t.nosEnseignants.recherche,
        aide: t.nosEnseignants.recherche,
        onChange: _chercher,
        onValider: (String s) {
          _attente?.cancel();
          final String q = s.trim();
          setState(() => _recherche = q.length >= 2 ? q : '');
        },
      ),
    );
    final List<Widget> menus = <Widget>[
      MenuFiltre<String>(
        key: NosEnseignantsPage.cleGenre,
        libelle: t.nosEnseignants.filtres.genre,
        valeur: _genre,
        onChoix: (String? v) => setState(() => _genre = v),
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(
            valeur: null,
            libelle: t.nosEnseignants.filtres.tousGenres,
          ),
          if (valeurs.genres.contains('female') || _genre == 'female')
            EntreeFiltre<String>(
              valeur: 'female',
              libelle: t.nosEnseignants.filtres.femmes,
            ),
          if (valeurs.genres.contains('male') || _genre == 'male')
            EntreeFiltre<String>(
              valeur: 'male',
              libelle: t.nosEnseignants.filtres.hommes,
            ),
        ],
      ),
      MenuFiltre<String>(
        key: NosEnseignantsPage.cleLangue,
        libelle: t.nosEnseignants.filtres.langue,
        valeur: _langue,
        onChoix: (String? v) => setState(() => _langue = v),
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(
            valeur: null,
            libelle: t.nosEnseignants.filtres.toutesLangues,
          ),
          for (final (String code, String nom) l in _langues(valeurs))
            EntreeFiltre<String>(valeur: l.$1, libelle: l.$2),
        ],
      ),
      MenuFiltre<String>(
        key: NosEnseignantsPage.clePays,
        libelle: t.nosEnseignants.filtres.pays,
        valeur: _pays,
        onChoix: (String? v) => setState(() => _pays = v),
        entrees: <EntreeFiltre<String>>[
          EntreeFiltre<String>(
            valeur: null,
            libelle: t.nosEnseignants.filtres.tousPays,
          ),
          for (final (String code, String nom) p in _paysProposes(valeurs))
            EntreeFiltre<String>(valeur: p.$1, libelle: p.$2),
        ],
      ),
    ];
    if (DataCollection.enTableau(context)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Row(
          children: <Widget>[
            SizedBox(width: _largeurRecherche, child: recherche),
            Ecart.hMd,
            Expanded(child: RangeeFiltres(replier: false, filtres: menus)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          recherche,
          Ecart.vSm,
          RangeeFiltres(replier: false, filtres: menus),
        ],
      ),
    );
  }

  /// Les langues presentes, nommees, dans l'ordre alphabetique ; un code sans
  /// texte n'est pas propose.
  List<(String, String)> _langues(ValeursFiltresVitrine v) {
    final List<(String, String)> l = <(String, String)>[
      for (final String code in v.langues)
        if (nomLangueVitrine(code) case final String nom) (code, nom),
    ]..sort(((String, String) a, (String, String) b) => a.$2.compareTo(b.$2));
    return l;
  }

  /// Les pays presents (ceux des fuseaux), nommes dans la langue de
  /// l'interface, dans l'ordre alphabetique.
  List<(String, String)> _paysProposes(ValeursFiltresVitrine v) {
    final List<(String, String)> l = <(String, String)>[
      for (final String code in v.pays) (code, nomDuPays(code)),
    ]..sort(((String, String) a, (String, String) b) => a.$2.compareTo(b.$2));
    return l;
  }

  Widget _corps(PageCurseur<EnseignantVitrine> page, RequeteVitrine requete) {
    // La page affichee : la premiere vient du fournisseur, les suivantes de
    // la pile des pages deja lues.
    final PageCurseur<EnseignantVitrine> courante = _indexPage == 0
        ? page
        : (_pages[_indexPage] ?? page);
    final List<EnseignantVitrine> lignes = courante.lignes;
    final Widget commandes = _commandes();
    if (lignes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          commandes,
          if (requete.reduite)
            EmptyState(
              key: const ValueKey<String>('nos-enseignants-vide-recherche'),
              message: t.nosEnseignants.videRecherche,
              invitation: t.nosEnseignants.videRechercheDetail,
              libelleAction: t.nosEnseignants.effacer,
              onAction: _toutEffacer,
              icone: AppIcons.rienAAfficher,
            )
          else
            EmptyState(
              key: const ValueKey<String>('nos-enseignants-vide'),
              message: t.nosEnseignants.vide,
              invitation: t.nosEnseignants.videDetail,
              registre: RegistreVide.subi,
              icone: AppIcons.rienAAfficher,
            ),
        ],
      );
    }
    return DataCollection<EnseignantVitrine>(
      key: ValueKey<String>(
        'nos-enseignants-table-${requete.hashCode}-$_indexPage',
      ),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      legendeSousLeNom: true,
      lignes: lignes,
      cle: (EnseignantVitrine e) => NosEnseignantsPage.cleLigne(e.id),
      colonnes: _colonnes(),
      onSelectionner: (EnseignantVitrine e) =>
          widget.ouvrirFiche(context, e.id),
      piedDePage: _echecSuite(requete, courante),
      piedCollant: _pied(requete, page, courante),
    );
  }

  /// Au changement de page, la liste remonte en haut : le defileur de la page
  /// (celui que la collection lit), sans nouveau cadre de defilement.
  void _remonter() {
    final ScrollController? c = PrimaryScrollController.maybeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (c != null && c.hasClients) c.jumpTo(0);
    });
  }

  /// Le pied : « Precedents », la tranche, « Suivants » ; un bouton sans page
  /// n'est pas rendu.
  Widget _pied(
    RequeteVitrine requete,
    PageCurseur<EnseignantVitrine> premiere,
    PageCurseur<EnseignantVitrine> courante,
  ) {
    int debut = 1;
    for (int i = 0; i < _indexPage; i++) {
      debut += (i == 0 ? premiere : _pages[i]!).lignes.length;
    }
    final int fin = debut + courante.lignes.length - 1;
    final String? suivant = courante.suivant;
    final int index = _indexPage;
    return PiedDeListe(
      key: NosEnseignantsPage.clePied,
      debut: debut,
      fin: fin,
      total: courante.total < fin ? fin : courante.total,
      onPrecedent: index == 0 || _suiteEnCours
          ? null
          : () {
              setState(() => _indexPage = index - 1);
              _remonter();
            },
      onSuivant: suivant == null || _suiteEnCours
          ? null
          : () {
              if (_pages.containsKey(index + 1)) {
                setState(() => _indexPage = index + 1);
                _remonter();
              } else {
                unawaited(_chargerSuite(requete, suivant, index + 1));
              }
            },
    );
  }

  /// L'echec de la lecture de la page suivante, avec « Reessayer ».
  Widget? _echecSuite(
    RequeteVitrine requete,
    PageCurseur<EnseignantVitrine> courante,
  ) {
    if (!_suiteEchec) return null;
    final String? curseur = courante.suivant;
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.nosEnseignants.suiteErreur,
            style: AppPalette.of(context).inkAlert
                .applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
          if (curseur != null)
            LienFleche(
              libelle: t.commun.reessayer,
              onPress: () =>
                  unawaited(_chargerSuite(requete, curseur, _indexPage + 1)),
            ),
        ],
      ),
    );
  }

  List<ColonneDonnees<EnseignantVitrine>> _colonnes() {
    final bool tableau = DataCollection.enTableau(context);
    return <ColonneDonnees<EnseignantVitrine>>[
      ColonneDonnees<EnseignantVitrine>(
        titre: t.nosEnseignants.col.personne,
        role: RoleColonne.identifiante,
        flex: 3,
        // Un nom d'une autre ecriture garde son point a sa place (« .Aminata
        // D » en arabe sans isolat).
        texte: (EnseignantVitrine e) => isolerSens(e.nomAffiche),
        rendu: tableau
            ? (BuildContext _, EnseignantVitrine e) => AvatarNom.enLigne(
                prenom: e.prenom,
                nom: isolerSens(e.nomAffiche),
                personneId: e.id,
                diametre: AppAvatar.petit,
              )
            : null,
        portrait: tableau
            ? null
            : (BuildContext _, EnseignantVitrine e) => PhotoEleve(
                prenom: e.prenom,
                cleAvatar: e.photoCle,
                personneId: e.id,
                diametre: AppAvatar.moyen,
              ),
      ),
      // Le pays du fuseau, avec son drapeau, sur la ligne de legende avant les
      // langues (directeur, 12/12/2026, amendement de DECISION-DRAPEAUX) ; jamais
      // sur l'avatar. Sans pays connu, la colonne disparait de la ligne.
      ColonneDonnees<EnseignantVitrine>(
        titre: t.nosEnseignants.fiche.pays,
        role: RoleColonne.aPart,
        flex: 2,
        texte: (EnseignantVitrine e) {
          final String? code = paysDuFuseau(e.fuseau);
          return code == null ? '' : nomDuPays(code);
        },
        rendu: (BuildContext contexte, EnseignantVitrine e) =>
            PaysEnseignant.duFuseau(
              key: ValueKey<String>('nos-enseignants-pays-${e.id}'),
              fuseau: e.fuseau,
              style: AppPalette.of(contexte).inkMuted.applyTo(
                Theme.of(contexte).textTheme.bodySmall ?? const TextStyle(),
              ),
            ),
      ),
      ColonneDonnees<EnseignantVitrine>(
        titre: t.nosEnseignants.col.langues,
        flex: 3,
        texte: (EnseignantVitrine e) => languesVitrine(e.langues),
      ),
    ];
  }

  /// La largeur de la recherche quand elle partage la rangee des menus.
  static const double _largeurRecherche = 280;
}
