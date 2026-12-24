import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/sommaire_sourates.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_coran/corpus_service_coran.dart'
    show CorpusDepuisServiceCoran;
import '../../core/tc_coran/navigation_coran.dart';
import '../../core/tc_coran/port_corpus_coran.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import 'preferences_mushaf.dart';

/// Les pages ou commencent les trente juz du Mushaf de Medine (604 pages).
///
/// Une donnee de l'edition, pas un calcul : un juz commence parfois au milieu
/// d'une page (7 : page 121 ; 11 : page 201 ; 26 : page 502), dont la tete
/// porte encore le juz precedent. `test/features/tc_mushaf/mushaf_l18_l20_test`
/// la confronte aux tetes de page de `web/livres/`.
const List<int> pagesDebutJuzMedine = <int>[
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182, //
  201, 222, 242, 262, 282, 302, 322, 342, 362, 382, //
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582, //
];

/// Les onglets de la feuille « Aller a ».
enum OngletAllerA {
  /// La table des 114 sourates.
  sourates,

  /// La grille des 30 juz.
  juz,

  /// Les marque-pages, la reprise en tete.
  marquePages,
}

/// La feuille « Aller a » : la table des sourates, et la recherche.
///
/// **Une seule entree pour toutes les navigations** : « Al-Kahf », « 18 »,
/// « juz 15 », « 2:255 » ou des mots du Coran se tapent dans le meme champ ; le
/// tri se fait a la lecture de ce qui est tape.
///
/// La meme feuille sert au lecteur (`mushaf_page.dart`) et a la salle, ou
/// l'enseignant choisit ce qu'il ouvre (`panneau_enseignant.dart`).
class FeuilleNavigationCoran extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleNavigationCoran({
    required this.onAller,
    required this.saisie,
    required this.onglet,
    this.onVerset,
    this.onAPropos,
    this.pageReprise,
    this.pageEnCours,
    this.libelleSourate,
    this.souratesIndisponibles,
    super.key,
  });

  /// La page de la reprise personnelle, en tete des marque-pages ; `null`
  /// sans reprise.
  final int? pageReprise;

  /// La page ouverte : la table s'ouvre sur sa sourate.
  final int? pageEnCours;

  /// L'onglet montre, change depuis l'en-tete fixe.
  final ValueNotifier<OngletAllerA> onglet;

  /// La cle du choix des onglets.
  static const Key ongletsKey = ValueKey<String>('mushaf-aller-a-onglets');

  /// La cle du champ.
  static const Key champKey = ValueKey<String>('mushaf-aller-a-champ');

  /// La cle de la grille des juz.
  static const Key grilleJuzKey = ValueKey<String>('mushaf-aller-a-juz');

  /// La cle de la liste des marque-pages.
  static const Key marquePagesKey = ValueKey<String>(
    'mushaf-aller-a-marque-pages',
  );

  /// La cle du nombre de versets trouves.
  static const Key nombreKey = ValueKey<String>('mushaf-aller-a-nombre');

  /// La cle du nom du groupe des versets proches.
  static const Key prochesKey = ValueKey<String>('mushaf-versets-proches');

  /// La cle de « Voir la suite ».
  static const Key suiteKey = ValueKey<String>('mushaf-aller-a-suite');

  /// La cle d'un resultat, par son lieu (« 2:255 », « 18 »).
  static Key cleResultat(String lieu) =>
      ValueKey<String>('mushaf-resultat-$lieu');

  /// La saisie, posee dans l'en-tete fixe de la feuille : elle reste en haut
  /// quand on fait defiler les resultats ou les sourates.
  final TextEditingController saisie;

  /// Appele avec la page choisie.
  final void Function(int page) onAller;

  /// Appele a la place d'[onAller] quand le choix designe un verset precis, avec
  /// sa page ; `null` : la page suffit.
  final void Function(int sourate, int verset, int page)? onVerset;

  /// Ce que le lecteur d'ecran dit d'une sourate, quand le geste n'est pas
  /// « Aller a » (la salle : « Presenter le debut de ... »).
  final String Function(Sourate sourate)? libelleSourate;

  /// La phrase sous « La liste des sourates n'a pas pu etre lue » quand
  /// l'endroit a mieux a dire.
  final String? souratesIndisponibles;

  /// Ouvre la feuille « A propos de cette edition » : `null` hors de la page du
  /// Mushaf de Medine, l'entree n'est alors pas rendue.
  final VoidCallback? onAPropos;

  /// La cle de l'entree « A propos de cette edition ».
  static const Key aProposKey = ValueKey<String>('mushaf-a-propos-entree');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required void Function(int page) onAller,
    void Function(int sourate, int verset, int page)? onVerset,
    VoidCallback? onAPropos,
    int? pageReprise,
    int? pageEnCours,
    String? titre,
    String Function(Sourate sourate)? libelleSourate,
    String? souratesIndisponibles,
    OngletAllerA ongletInitial = OngletAllerA.sourates,
  }) {
    final TextEditingController saisie = TextEditingController();
    final ValueNotifier<OngletAllerA> onglet = ValueNotifier<OngletAllerA>(
      ongletInitial,
    );
    return AppBottomSheet.ouvrir<void>(
      context,
      titre: titre ?? t.tc.coran.navigation.titre,
      libelleFermer: t.commun.fermer,
      // La feuille garde sa hauteur quand les resultats changent, et la
      // recherche reste en haut.
      hauteurPleine: true,
      rechercheFixe: saisie,
      enteteFixe: (BuildContext _) => LibererAvecLaFeuille(
        objets: <ChangeNotifier>[saisie, onglet],
        child: _EnteteAllerA(saisie: saisie, onglet: onglet),
      ),
      constructeur: (BuildContext context) => FeuilleNavigationCoran(
        onAller: onAller,
        onVerset: onVerset,
        onAPropos: onAPropos,
        saisie: saisie,
        onglet: onglet,
        pageReprise: pageReprise,
        pageEnCours: pageEnCours,
        libelleSourate: libelleSourate,
        souratesIndisponibles: souratesIndisponibles,
      ),
    );
  }

  @override
  ConsumerState<FeuilleNavigationCoran> createState() =>
      _FeuilleNavigationCoranEtat();
}

/// Ce qui reste en haut de la feuille : le champ et, tant que rien n'est
/// cherche, les trois onglets. La table s'ouvre sur la sourate en cours : poses
/// dans le defilement, les onglets seraient partis avec les sourates d'avant.
class _EnteteAllerA extends StatelessWidget {
  const _EnteteAllerA({required this.saisie, required this.onglet});

  final TextEditingController saisie;
  final ValueNotifier<OngletAllerA> onglet;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      // Pas de clavier ouvert d'office : il cachait la table des sourates.
      ChampRecherche(
        controleur: saisie,
        libelle: t.tc.coran.navigation.champ,
        aide: t.tc.coran.navigation.champ,
        cleChamp: FeuilleNavigationCoran.champKey,
        compact: true,
      ),
      ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[saisie, onglet]),
        builder: (BuildContext context, Widget? _) =>
            saisie.text.trim().isNotEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
                child: SelecteurSection<OngletAllerA>(
                  key: FeuilleNavigationCoran.ongletsKey,
                  libelle: t.tc.coran.navigation.onglets.choisir,
                  valeur: onglet.value,
                  sections: <Segment<OngletAllerA>>[
                    Segment<OngletAllerA>(
                      valeur: OngletAllerA.sourates,
                      libelle: t.tc.coran.navigation.onglets.sourates,
                    ),
                    Segment<OngletAllerA>(
                      valeur: OngletAllerA.juz,
                      libelle: t.tc.coran.navigation.onglets.juz,
                    ),
                    Segment<OngletAllerA>(
                      valeur: OngletAllerA.marquePages,
                      libelle: t.tc.coran.navigation.onglets.marquePages,
                    ),
                  ],
                  onChange: (OngletAllerA o) => onglet.value = o,
                ),
              ),
      ),
    ],
  );
}

class _FeuilleNavigationCoranEtat
    extends ConsumerState<FeuilleNavigationCoran> {
  /// Les versets montres d'un coup ; « Voir la suite » en montre autant.
  static const int _parPage = 20;

  Timer? _minuterie;

  /// `null` tant que la recherche en cours n'a pas repondu.
  List<ResultatRechercheCoran>? _resultats;
  bool _echec = false;
  String _derniere = '';
  int _montres = _parPage;

  bool get _cherche => _derniere.trim().isNotEmpty;

  void _choisir(int page, {int? sourate, int? verset}) {
    final void Function(int, int, int)? surVerset = widget.onVerset;
    if (surVerset != null && sourate != null && verset != null) {
      surVerset(sourate, verset, page);
    } else {
      widget.onAller(page);
    }
    Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
    widget.saisie.addListener(_surSaisie);
    widget.onglet.addListener(_surOnglet);
  }

  @override
  void dispose() {
    _minuterie?.cancel();
    // Permis meme si l'en-tete a deja libere la saisie.
    widget.saisie.removeListener(_surSaisie);
    widget.onglet.removeListener(_surOnglet);
    super.dispose();
  }

  void _surOnglet() {
    setState(() {});
    // Chaque onglet commence en haut ; la table des sourates revient seule sur
    // la sourate en cours.
    AppBottomSheet.remonterLeCorps(context);
  }

  /// La saisie change (frappe, effacement) : on cherche. Un simple
  /// deplacement du curseur ne relance rien.
  void _surSaisie() {
    final String texte = widget.saisie.text;
    if (texte == _derniere) return;
    _minuterie?.cancel();
    setState(() {
      _derniere = texte;
      _montres = _parPage;
      // Les resultats de la saisie d'avant ne sont pas ceux de celle-ci :
      // l'attente se montre, rien d'ancien ne se touche.
      _resultats = null;
      _echec = false;
    });
    // La recherche part quand la frappe se pose, pas a chaque lettre.
    if (_cherche) {
      _minuterie = Timer(
        AppMouvement.delaiFrappe,
        () => unawaited(_chercher(texte)),
      );
    }
  }

  Future<void> _chercher(String requete) async {
    List<ResultatRechercheCoran>? trouves;
    try {
      trouves = await ref
          .read(portNavigationCoranProvider)
          .rechercheRapide(requete);
    } on Object {
      // Le texte n'a pas pu etre lu : ce n'est pas « aucun resultat ».
      trouves = null;
    }
    // Une reponse en retard ne remplace pas celle de la saisie courante.
    if (!mounted || requete != _derniere) return;
    setState(() {
      _resultats = trouves;
      _echec = trouves == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_cherche)
          ..._reponse(context)
        else
          switch (widget.onglet.value) {
            OngletAllerA.sourates => SommaireSourates(
              pageEnCours: widget.pageEnCours,
              invitationIndisponible: widget.souratesIndisponibles,
              libelleSemantique: (Sourate sourate, int page) =>
                  widget.libelleSourate?.call(sourate) ??
                  t.tc.coran.sommaire.allerA(sourate: sourate.nom, page: page),
              onChoisir: (Sourate s, int page) =>
                  _choisir(page, sourate: s.numero, verset: 1),
            ),
            OngletAllerA.juz => _GrilleJuz(onAller: _choisir),
            OngletAllerA.marquePages => _ListeMarquePages(
              pageReprise: widget.pageReprise,
              onAller: _choisir,
            ),
          },
        if (widget.onAPropos != null && !_cherche) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          ActionPrincipale(
            key: FeuilleNavigationCoran.aProposKey,
            libelle: t.tc.coran.mushaf.page15.aProposOuvrir,
            niveau: NiveauAction.tertiaire,
            onPress: () {
              Navigator.of(context).pop();
              widget.onAPropos!();
            },
          ),
        ],
      ],
    );
  }

  List<Widget> _reponse(BuildContext context) {
    if (_echec) {
      return <Widget>[
        EmptyState(
          message: t.tc.coran.navigation.echec,
          invitation: t.tc.coran.navigation.echecDetail,
          icone: AppIcons.horsLigne,
          libelleAction: t.commun.reessayer,
          onAction: () {
            setState(() => _echec = false);
            unawaited(_chercher(_derniere));
          },
        ),
      ];
    }
    final List<ResultatRechercheCoran>? resultats = _resultats;
    if (resultats == null) return const <Widget>[Skeleton.liste(lignes: 4)];
    if (resultats.isEmpty) {
      return <Widget>[
        EmptyState(
          message: CorpusDepuisServiceCoran.sourateHorsBornes(_derniere)
              ? t.tc.coran.navigation.sourateHorsBornes
              : t.tc.coran.navigation.aucunResultat,
          invitation: t.tc.coran.navigation.aucunResultatDetail,
          icone: AppIcons.recherche,
        ),
      ];
    }
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Map<int, Sourate> sourates = <int, Sourate>{
      for (final Sourate s
          in ref.watch(souratesProvider).value ?? const <Sourate>[])
        s.numero: s,
    };
    final int versets = resultats
        .where((ResultatRechercheCoran r) => r.texte != null && !r.approchant)
        .length;
    final int premierProche = resultats.indexWhere(
      (ResultatRechercheCoran r) => r.approchant,
    );
    Widget legende(String texte, {Key? key}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Text(
        texte,
        key: key,
        style: palette.inkMuted.applyTo(
          AppTypography.tabulaire(textes.bodySmall ?? const TextStyle()),
        ),
      ),
    );
    return <Widget>[
      if (versets > 0)
        legende(
          versets == 1
              ? t.tc.coran.navigation.versetTrouve
              : t.tc.coran.navigation.versetsTrouves(n: versets),
          key: FeuilleNavigationCoran.nombreKey,
        ),
      for (final (int i, ResultatRechercheCoran resultat)
          in resultats.take(_montres).indexed) ...<Widget>[
        // Un verset proche ne se donne jamais pour un verset trouve : son
        // groupe porte son nom, meme quand il est seul.
        if (i == premierProche)
          legende(
            versets > 0
                ? t.tc.coran.navigation.versetsProches
                : _derniere.trim().contains(' ')
                ? t.tc.coran.navigation.prochesMots
                : t.tc.coran.navigation.prochesMot,
            key: FeuilleNavigationCoran.prochesKey,
          ),
        _LigneResultat(
          // « 18 » rend la sourate 18 et la page 18 : deux cles.
          key: FeuilleNavigationCoran.cleResultat(switch (resultat) {
            ResultatRechercheCoran(:final int sourate, :final int ayah) =>
              '$sourate:$ayah',
            ResultatRechercheCoran(:final int sourate) => '$sourate',
            _ => '${resultat.type.name} ${resultat.page}',
          }),
          resultat: resultat,
          sourate: sourates[resultat.sourate],
          onPress: () => _choisir(
            resultat.page,
            sourate: resultat.sourate,
            verset: resultat.ayah ?? (resultat.sourate == null ? null : 1),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (resultats.length > _montres)
        ActionPrincipale(
          key: FeuilleNavigationCoran.suiteKey,
          libelle: t.tc.coran.navigation.voirSuite,
          niveau: NiveauAction.secondaire,
          onPress: () => setState(() => _montres += _parPage),
        ),
    ];
  }
}

/// Un resultat de la feuille « Aller a ».
class _LigneResultat extends StatelessWidget {
  const _LigneResultat({
    required this.resultat,
    required this.sourate,
    required this.onPress,
    super.key,
  });

  final ResultatRechercheCoran resultat;

  /// La sourate du resultat, ou `null` tant que la liste n'est pas lue.
  final Sourate? sourate;
  final VoidCallback onPress;

  /// Les lignes d'un verset montrees ; le verset entier se lit sur sa page.
  static const int _lignesVerset = 2;
  static const double _tailleVerset = 22;
  static const double _interligneVerset = 1.8;

  /// « Juz 18 » et « Page 18 » viennent du corpus en francais ; l'ecran les
  /// ecrit dans la langue choisie, comme le nom d'une sourate.
  String get _libelle => switch (resultat.type) {
    TypeResultatRecherche.juz => t.eleve.coran.juz(juz: '${resultat.juz}'),
    TypeResultatRecherche.page => t.tc.coran.navigation.pageNumero(
      page: '${resultat.page}',
    ),
    TypeResultatRecherche.reference || TypeResultatRecherche.texte =>
      sourate == null
          ? resultat.libelle
          : '${sourate!.nom} · ${isolerSens(resultat.libelle)}',
    TypeResultatRecherche.sourate => resultat.libelle,
  };

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String page = t.tc.coran.navigation.pageNumero(page: resultat.page);
    final String? nomArabe = resultat.type == TypeResultatRecherche.sourate
        ? sourate?.titreArabe
        : null;
    final String? verset = resultat.texte;

    return AppCard(
      onPress: onPress,
      libelleSemantique: <String>[_libelle, page, ?verset].join('. '),
      child: ExcludeSemantics(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (nomArabe != null || verset != null)
                    // Le texte du corpus, a la lettre : seule la fin d'un long
                    // verset n'est pas montree ici.
                    Text(
                      nomArabe ?? verset!,
                      textDirection: TextDirection.rtl,
                      maxLines: _lignesVerset,
                      overflow: TextOverflow.ellipsis,
                      style: palette.surfaceRaised.applyTo(
                        AppTypography.document(
                          taille: _tailleVerset,
                          interligne: _interligneVerset,
                        ),
                      ),
                    ),
                  Text(
                    _libelle,
                    style: palette.inkStrong.applyTo(
                      AppTypography.tabulaire(
                        textes.labelLarge ?? const TextStyle(),
                      ),
                    ),
                  ),
                  if (resultat.type != TypeResultatRecherche.page)
                    Text(
                      page,
                      style: palette.inkMuted.applyTo(
                        AppTypography.tabulaire(
                          textes.bodySmall ?? const TextStyle(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Ecart.hSm,
            Icon(AppIcons.chevron.repos, size: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

/// La grille des 30 juz : un bouton carre par juz, son numero seul.
class _GrilleJuz extends StatelessWidget {
  const _GrilleJuz({required this.onAller});

  final void Function(int page) onAller;

  @override
  Widget build(BuildContext context) {
    final double cote = AppMetriques.of(context).cibleTactile;
    return Wrap(
      key: FeuilleNavigationCoran.grilleJuzKey,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        for (int juz = 1; juz <= pagesDebutJuzMedine.length; juz++)
          SizedBox(
            // Deux chiffres et les marges du bouton, sans retour a la ligne.
            width: cote + AppSpacing.xl,
            child: ActionPrincipale(
              libelle: '$juz',
              libelleSemantique:
                  '${t.eleve.coran.juz(juz: '$juz')} · '
                  '${t.tc.coran.navigation.pageNumero(page: '${pagesDebutJuzMedine[juz - 1]}')}',
              niveau: NiveauAction.secondaire,
              pleineLargeur: true,
              onPress: () => onAller(pagesDebutJuzMedine[juz - 1]),
            ),
          ),
      ],
    );
  }
}

/// Les marque-pages : la reprise en tete, puis ceux poses a la main, le plus
/// recent d'abord. Chacun mene a sa page ; une croix le retire.
class _ListeMarquePages extends ConsumerWidget {
  const _ListeMarquePages({required this.pageReprise, required this.onAller});

  final int? pageReprise;
  final void Function(int page) onAller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final List<MarquePageMushaf> marques = ref.watch(
      preferencesMushafProvider.select((PreferencesMushaf p) => p.marquePages),
    );
    final bool? dansLeCompte = ref.watch(
      preferencesMushafProvider.select((PreferencesMushaf p) => p.dansLeCompte),
    );
    final int? reprise = pageReprise;
    return Column(
      key: FeuilleNavigationCoran.marquePagesKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (reprise != null)
          _LigneMarque(
            libelle: t.tc.coran.marquePages.reprise(page: '$reprise'),
            onPress: () => onAller(reprise),
          ),
        for (final MarquePageMushaf m in marques) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _LigneMarque(
            libelle: _lieu(m),
            onPress: () => onAller(m.page),
            onRetirer: () =>
                ref.read(preferencesMushafProvider.notifier).retirer(m),
          ),
        ],
        if (marques.isEmpty)
          EmptyState(
            message: t.tc.coran.marquePages.vide,
            invitation: t.tc.coran.marquePages.videDetail,
            icone: AppIcons.signet,
          ),
        const SizedBox(height: AppSpacing.sm),
        // Dit vrai : dans le compte, ou encore sur cet appareil seulement.
        if (dansLeCompte != null && marques.isNotEmpty)
          Text(
            dansLeCompte
                ? t.tc.coran.marquePages.dansLeCompte
                : t.tc.coran.marquePages.surAppareil,
            style: palette.inkMuted.applyTo(
              textes.labelSmall ?? const TextStyle(),
            ),
          ),
      ],
    );
  }

  static String _lieu(MarquePageMushaf m) {
    final String page = t.tc.coran.navigation.pageNumero(page: '${m.page}');
    return m.verset == null ? page : '$page · ${m.verset}';
  }
}

/// Une ligne de marque-page : toute la ligne mene a la page ; la croix, a
/// part, retire le marque-page. Un fond doux au survol, aucun trait de
/// couleur sur un cote.
class _LigneMarque extends StatelessWidget {
  const _LigneMarque({
    required this.libelle,
    required this.onPress,
    this.onRetirer,
  });

  final String libelle;
  final VoidCallback onPress;
  final VoidCallback? onRetirer;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: AppCard(
            onPress: onPress,
            libelleSemantique: libelle,
            child: Text(
              libelle,
              style: palette.inkStrong.applyTo(
                AppTypography.tabulaire(textes.bodyMedium ?? const TextStyle()),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        if (onRetirer != null)
          BoutonIcone(
            icone: AppIcons.fermer,
            libelle: t.tc.coran.marquePages.retirerUn(lieu: libelle),
            onPress: onRetirer!,
          ),
      ],
    );
  }
}
