import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/sommaire_sourates.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_coran/navigation_coran.dart';
import '../../core/tc_coran/port_corpus_coran.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/selecteur_section.dart';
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

/// Les onglets de la feuille « Aller a » (MUSHAF-L19).
enum OngletAllerA {
  /// La table des 114 sourates.
  sourates,

  /// La grille des 30 juz.
  juz,

  /// Les marque-pages, la reprise en tete.
  marquePages,
}

/// La feuille « Aller a » : la table des sourates, et la recherche par page,
/// sourate, juz ou reference.
///
/// **Une seule entree pour les quatre navigations**, parce qu'un lecteur qui
/// cherche « Al-Kahf », « 18 », « juz 15 » ou « 2:255 » fait le meme geste. Le
/// tri se fait a la lecture de ce qu'il a tape, pas par quatre onglets.
///
/// **Ce qu'elle ne sait pas faire, elle le dit.** La recherche dans le texte du
/// Coran n'est pas branchee. L'index existe pourtant en base (mesure le
/// 21/09/2026 : `pg_trgm` installee, colonne generee `verset.texte_recherche`,
/// index trigramme `verset_recherche_idx`), mais aucun code ne l'interroge
/// encore. Afficher « aucun resultat » a un lecteur qui cherche un mot du Coran
/// serait faux : il croirait que le mot n'y est pas.
class FeuilleNavigationCoran extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleNavigationCoran({
    required this.onAller,
    required this.saisie,
    this.onAPropos,
    this.pageReprise,
    this.ongletInitial = OngletAllerA.sourates,
    super.key,
  });

  /// La page de la reprise personnelle, en tete des marque-pages ; `null`
  /// sans reprise.
  final int? pageReprise;

  /// L'onglet ouvert a l'ouverture.
  final OngletAllerA ongletInitial;

  /// La cle du choix des onglets.
  static const Key ongletsKey = ValueKey<String>('mushaf-aller-a-onglets');

  /// La cle de la grille des juz.
  static const Key grilleJuzKey = ValueKey<String>('mushaf-aller-a-juz');

  /// La cle de la liste des marque-pages.
  static const Key marquePagesKey = ValueKey<String>(
    'mushaf-aller-a-marque-pages',
  );

  /// La saisie, posee dans l'en-tete fixe de la feuille (FLUIDITE-2) : elle
  /// reste en haut quand on fait defiler les resultats ou les sourates.
  final TextEditingController saisie;

  /// Appele avec la page choisie.
  final void Function(int page) onAller;

  /// Ouvre la feuille « A propos de cette edition » (MUSHAF-15L) : `null` hors
  /// de la page du Mushaf de Medine, l'entree n'est alors pas rendue.
  final VoidCallback? onAPropos;

  /// La cle de l'entree « A propos de cette edition ».
  static const Key aProposKey = ValueKey<String>('mushaf-a-propos-entree');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required void Function(int page) onAller,
    VoidCallback? onAPropos,
    int? pageReprise,
    OngletAllerA ongletInitial = OngletAllerA.sourates,
  }) {
    final TextEditingController saisie = TextEditingController();
    return AppBottomSheet.ouvrir<void>(
      context,
      titre: t.tc.coran.navigation.titre,
      // FLUIDITE-2 (directeur, 03/12/2026) : la feuille garde sa hauteur
      // quand les resultats changent, et la recherche reste en haut.
      hauteurPleine: true,
      rechercheFixe: saisie,
      enteteFixe: (BuildContext _) => LibererAvecLaFeuille(
        objets: <ChangeNotifier>[saisie],
        child: TextField(
          controller: saisie,
          // SOMMAIRE-SOURATES : plus de clavier ouvert d'office, il cachait
          // la table des sourates au telephone. On touche le champ pour
          // chercher, ou une sourate pour y aller.
          textInputAction: TextInputAction.search,
          // Arbitrage du pilote du 04/12/2026 (revue finale de #821, point
          // 3c) : l'aide reste dans le champ, comme sur `main`.
          decoration: InputDecoration(
            labelText: t.tc.coran.navigation.champ,
            helperText: t.tc.coran.navigation.indice,
            helperMaxLines: 2,
          ),
        ),
      ),
      constructeur: (BuildContext context) => FeuilleNavigationCoran(
        onAller: onAller,
        onAPropos: onAPropos,
        saisie: saisie,
        pageReprise: pageReprise,
        ongletInitial: ongletInitial,
      ),
    );
  }

  @override
  ConsumerState<FeuilleNavigationCoran> createState() =>
      _FeuilleNavigationCoranEtat();
}

class _FeuilleNavigationCoranEtat
    extends ConsumerState<FeuilleNavigationCoran> {
  List<ResultatRechercheCoran> _resultats = const <ResultatRechercheCoran>[];
  bool _aCherche = false;
  String _derniere = '';
  late OngletAllerA _onglet = widget.ongletInitial;

  void _aller(int page) {
    widget.onAller(page);
    Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
    widget.saisie.addListener(_surSaisie);
  }

  @override
  void dispose() {
    // Permis meme si l'en-tete a deja libere la saisie.
    widget.saisie.removeListener(_surSaisie);
    super.dispose();
  }

  /// La saisie change (frappe, effacement) : on cherche. Un simple
  /// deplacement du curseur ne relance rien.
  void _surSaisie() {
    final String texte = widget.saisie.text;
    if (texte == _derniere) return;
    _derniere = texte;
    _chercher(texte);
  }

  Future<void> _chercher(String requete) async {
    final List<ResultatRechercheCoran> trouves = await ref
        .read(portNavigationCoranProvider)
        .rechercheRapide(requete);
    if (!mounted) {
      return;
    }
    setState(() {
      _resultats = trouves;
      _aCherche = requete.trim().isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.tc.coran.navigation.limite,
          style: palette.inkMuted.applyTo(
            textes.labelSmall ?? const TextStyle(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_resultats.isEmpty && _aCherche)
          EmptyState(
            message: t.tc.coran.navigation.aucunResultat,
            invitation: t.tc.coran.navigation.aucunResultatDetail,
            icone: AppIcons.recherche,
          )
        else
          for (final ResultatRechercheCoran resultat in _resultats) ...<Widget>[
            _LigneResultat(
              resultat: resultat,
              onPress: () => _aller(resultat.page),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        if (widget.onAPropos != null)
          ActionPrincipale(
            key: FeuilleNavigationCoran.aProposKey,
            libelle: t.tc.coran.mushaf.page15.aProposOuvrir,
            niveau: NiveauAction.tertiaire,
            onPress: () {
              Navigator.of(context).pop();
              widget.onAPropos!();
            },
          ),
        // MUSHAF-L19 (directeur, PDF du 01/12, p. 11 : « ses fonctionnalites
        // sont nulles ») : tant que rien n'est cherche, trois onglets, comme
        // Quran.com et Ayah : Sourates (SOMMAIRE-SOURATES, de 1 a 114), Juz
        // (une grille de 30), Marque-pages. La feuille entiere defile
        // (DEFIL-FEUILLE) : aucune liste n'a de cadre.
        if (!_aCherche) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SelecteurSection<OngletAllerA>(
            key: FeuilleNavigationCoran.ongletsKey,
            libelle: t.tc.coran.navigation.onglets.choisir,
            valeur: _onglet,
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
            onChange: (OngletAllerA o) => setState(() => _onglet = o),
          ),
          const SizedBox(height: AppSpacing.md),
          switch (_onglet) {
            OngletAllerA.sourates => SommaireSourates(
              libelleSemantique: (Sourate sourate, int page) => t
                  .tc
                  .coran
                  .sommaire
                  .allerA(sourate: sourate.nomTranslittere, page: page),
              onChoisir: (Sourate _, int page) => _aller(page),
            ),
            OngletAllerA.juz => _GrilleJuz(onAller: _aller),
            OngletAllerA.marquePages => _ListeMarquePages(
              pageReprise: widget.pageReprise,
              onAller: _aller,
            ),
          },
        ],
      ],
    );
  }
}

/// Un resultat de la feuille « Aller a ».
class _LigneResultat extends StatelessWidget {
  const _LigneResultat({required this.resultat, required this.onPress});

  final ResultatRechercheCoran resultat;
  final VoidCallback onPress;

  /// LANGUES-1 : « Juz 18 » et « Page 18 » viennent du corpus en francais ;
  /// l'ecran les ecrit dans la langue choisie (le nom d'une sourate, lui, est
  /// celui de l'edition).
  String get _libelle {
    switch (resultat.type) {
      case TypeResultatRecherche.juz:
        final int? juz = resultat.juz;
        if (juz != null) return t.eleve.coran.juz(juz: '$juz');
      case TypeResultatRecherche.page:
        return t.tc.coran.navigation.pageNumero(page: '${resultat.page}');
      default:
        break;
    }
    return resultat.libelle;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return AppCard(
      onPress: onPress,
      libelleSemantique: _libelle,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _libelle,
                  style: palette.inkStrong.applyTo(
                    textes.labelLarge ?? const TextStyle(),
                  ),
                ),
                Text(
                  t.tc.coran.navigation.pageNumero(page: resultat.page),
                  style: palette.inkMuted.applyTo(
                    AppTypography.tabulaire(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Icon(AppIcons.chevron.repos, size: AppSpacing.xl),
        ],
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
        // Dit vrai : aucune table en base, rien ne suit sur un autre appareil.
        Text(
          t.tc.coran.marquePages.surAppareil,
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
