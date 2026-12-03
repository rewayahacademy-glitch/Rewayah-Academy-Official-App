// NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, directeur, 03/12/2026) : la
// liste des enseignants de l'academie et des candidats en cours, pour les
// familles, les eleves et la direction.
//
// Une liste pleine page (LISTES-1, DEFILEMENT) : la recherche et les trois menus
// de filtre (genre, langue, pays) defilent avec les lignes ; au bureau, une table
// a en-tete colle, au telephone, une ligne dense par personne. Une ligne ouvre la
// fiche. **Aucun drapeau dans la liste** (decision du 03/12, 21 h 40 UTC) : le
// pays, avec son drapeau, vit dans la fiche seulement.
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
import '../../core/widgets/pied_de_liste.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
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
  });

  /// Ouvre la fiche de la personne [id].
  final void Function(BuildContext context, String id) ouvrirFiche;

  /// Le retour vers l'ecran d'avant.
  final VoidCallback? onRetour;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('nos-enseignants');

  /// La cle de la ligne d'une personne.
  static Key cleLigne(String id) => ValueKey<String>('nos-enseignants-$id');

  /// La cle du lien « Voir les enseignants suivants ».
  static const Key cleSuite = ValueKey<String>('nos-enseignants-suite');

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
  String? _genre;
  String? _langue;
  String? _pays;
  final TextEditingController _saisie = TextEditingController();
  Timer? _attente;
  final GlobalKey _cleChamp = GlobalKey();
  final DerniereLecture<PageCurseur<EnseignantVitrine>> _lecture =
      DerniereLecture<PageCurseur<EnseignantVitrine>>();

  // La suite par curseur de la requete en cours.
  RequeteVitrine? _suiteDe;
  List<EnseignantVitrine> _suite = <EnseignantVitrine>[];
  String? _curseur;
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

  Future<void> _chargerSuite(RequeteVitrine requete, String curseur) async {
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
        _suite = <EnseignantVitrine>[..._suite, ...page.lignes];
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
      _suite = <EnseignantVitrine>[];
      _curseur = null;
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
    // Pendant le rechargement, la page affichee est celle d'avant : son
    // curseur n'est pas celui de la nouvelle requete.
    if (!_lecture.recharge) {
      _curseur ??= _suite.isEmpty ? page.suivant : _curseur;
    }
    final List<EnseignantVitrine> lignes = <EnseignantVitrine>[
      ...page.lignes,
      ..._suite,
    ];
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
      key: ValueKey<String>('nos-enseignants-table-${requete.hashCode}'),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      lignes: lignes,
      cle: (EnseignantVitrine e) => NosEnseignantsPage.cleLigne(e.id),
      colonnes: _colonnes(),
      onSelectionner: (EnseignantVitrine e) =>
          widget.ouvrirFiche(context, e.id),
      piedDePage: _suiteOuEchec(requete),
      piedCollant: PiedDeListe(
        key: const ValueKey<String>('nos-enseignants-pied'),
        debut: 1,
        fin: lignes.length,
        total: page.total < lignes.length ? lignes.length : page.total,
      ),
    );
  }

  /// « Voir les enseignants suivants », ou l'echec de cette lecture.
  Widget? _suiteOuEchec(RequeteVitrine requete) {
    final String? curseur = _curseur;
    final TextTheme textes = Theme.of(context).textTheme;
    if (_suiteEchec) {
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
                onPress: () => unawaited(_chargerSuite(requete, curseur)),
              ),
          ],
        ),
      );
    }
    if (curseur == null || _suiteEnCours) return null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: LienFleche(
          key: NosEnseignantsPage.cleSuite,
          libelle: t.nosEnseignants.suite,
          onPress: () => unawaited(_chargerSuite(requete, curseur)),
        ),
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
                cleAvatar: null,
                personneId: e.id,
                diametre: AppAvatar.petit,
              ),
      ),
      ColonneDonnees<EnseignantVitrine>(
        titre: t.nosEnseignants.col.statut,
        // Au telephone, la pastille passe sous le nom (le nom garde la
        // largeur de la ligne) ; au bureau, une colonne comme les autres.
        role: RoleColonne.aPart,
        flex: 2,
        texte: libelleStatutVitrine,
        rendu: (BuildContext _, EnseignantVitrine e) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: StatusPill(
            libelle: libelleStatutVitrine(e),
            ton: e.statut == StatutVitrine.academie
                ? TonEtat.succes
                : TonEtat.neutre,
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
