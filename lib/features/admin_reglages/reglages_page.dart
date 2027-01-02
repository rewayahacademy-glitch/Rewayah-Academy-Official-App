// « Reglages » : l'accueil court de la direction. Une recherche en mots
// simples, puis dix rubriques, chacune sur une ligne avec ce qu'elle contient.
// Aucun reglage n'est ici : ils sont dans leur rubrique, et dans la chose
// qu'ils reglent.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/reglages/catalogue_reglages.dart';
import '../../core/admin/reglages/port_reglages.dart';
import '../../core/admin/reglages/reglage.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/recherche/normalisation_recherche.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'ligne_reglage.dart';

/// Vrai pour un reglage que cette version de l'application montre : celle des
/// magasins ne dit aucun montant.
bool reglageMontre(Reglage r) =>
    !VersionMagasin.active ||
    (r.genre != GenreReglage.montant &&
        r.rubrique != RubriqueReglages.familles);

/// L'accueil des reglages.
class ReglagesPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const ReglagesPage({super.key});

  /// La cle du champ de recherche.
  static const Key cleRecherche = ValueKey<String>('reglages-recherche');

  /// La cle de la ligne d'une rubrique.
  static Key cleRubrique(RubriqueReglages r) =>
      ValueKey<String>('reglages-rubrique-${r.name}');

  @override
  ConsumerState<ReglagesPage> createState() => _ReglagesPageEtat();
}

class _ReglagesPageEtat extends ConsumerState<ReglagesPage> {
  final TextEditingController _recherche = TextEditingController();

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  void _aller(String chemin) =>
      unawaited(GoRouter.of(context).push<void>(chemin));

  @override
  Widget build(BuildContext context) {
    final k = t.admin.reglages;
    final String requete = normaliserPourRecherche(_recherche.text);
    return PageShell(
      titre: k.titre,
      sousTitre: k.intro,
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.configuration,
        chemin: Routes.adminConfiguration,
      ),
      mentionHorsLigne: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ChampRecherche(
            controleur: _recherche,
            libelle: k.chercher,
            aide: k.chercherAide,
            cleChamp: ReglagesPage.cleRecherche,
            onChange: (String _) => setState(() {}),
          ),
          Ecart.vLg,
          if (requete.isEmpty) _rubriques() else _Resultats(requete: requete),
        ],
      ),
    );
  }

  Widget _rubriques() {
    final k = t.admin.reglages;
    final List<Widget> lignes = <Widget>[
      for (final RubriqueReglages r in RubriqueReglages.values)
        if (!VersionMagasin.active || r != RubriqueReglages.familles)
          SettingRow(
            key: ReglagesPage.cleRubrique(r),
            title: r.textes.titre,
            description: r.textes.contenu,
            lien: true,
            onPress: () => _aller(Routes.reglagesRubrique(r.name)),
          ),
      SettingRow(
        key: const ValueKey<String>('reglages-changements'),
        title: k.changements,
        description: k.changementsDetail,
        lien: true,
        onPress: () => _aller(Routes.adminConfigurationChangements),
      ),
    ];
    return DeuxColonnes(
      debut: <Widget>[CarteLignes(lignes: lignes.sublist(0, 6))],
      fin: <Widget>[CarteLignes(lignes: lignes.sublist(6))],
    );
  }
}

/// Deux colonnes des 840 de large, une seule en dessous.
class DeuxColonnes extends StatelessWidget {
  /// Cree les colonnes.
  const DeuxColonnes({required this.debut, required this.fin, super.key});

  /// Les blocs de chaque colonne, separes par un ecart.
  final List<Widget> debut;

  /// Voir [debut].
  final List<Widget> fin;

  static Widget _colonne(List<Widget> blocs) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final (int i, Widget b) in blocs.indexed) ...<Widget>[
        if (i > 0) Ecart.vXl,
        b,
      ],
    ],
  );

  @override
  Widget build(BuildContext context) =>
      fin.isNotEmpty &&
          AppGabarit.classe(MediaQuery.sizeOf(context).width).index >=
              ClasseLargeur.etendue.index
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: _colonne(debut)),
            const SizedBox(width: AppSpacing.xl),
            Expanded(child: _colonne(fin)),
          ],
        )
      : _colonne(<Widget>[...debut, ...fin]);
}

/// Les reglages dont la phrase, l'effet ou le groupe portent les mots cherches.
List<Reglage> chercherReglages(String requete) => <Reglage>[
  for (final bool dansLeTitre in const <bool>[true, false])
    for (final Reglage r in catalogueReglages)
      if (reglageMontre(r) &&
          correspondTousLesTermes(normaliserPourRecherche(r.titre), requete) ==
              dansLeTitre &&
          correspondTousLesTermes(
            normaliserPourRecherche(
              '${r.titre} ${r.effet} ${r.titreGroupe} '
              '${r.rubrique.textes.titre}',
            ),
            requete,
          ))
        r,
];

class _Resultats extends ConsumerWidget {
  const _Resultats({required this.requete});

  final String requete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.admin.reglages;
    final List<Reglage> trouves = chercherReglages(requete);
    if (trouves.isEmpty) {
      return EmptyState(
        key: const ValueKey<String>('reglages-aucun'),
        message: k.aucun,
        invitation: k.aucunAide,
        icone: AppIcons.reglages,
      );
    }
    return BlocAsynchrone<ValeursReglages>(
      valeur: ref.watch(valeursReglagesProvider),
      squelette: const Skeleton.liste(lignes: 4),
      titreEchec: k.erreur,
      onReessayer: () => ref.invalidate(valeursReglagesProvider),
      construire: (ValeursReglages v) => CarteLignes(
        lignes: <Widget>[
          for (final Reglage r in trouves)
            if (v.de(r) != null)
              LigneReglage(
                reglage: r,
                valeurs: v,
                precision: r.rubrique.textes.titre,
              ),
        ],
      ),
    );
  }
}

/// « Derniers changements » : qui a change quoi, et quand.
class ChangementsReglagesPage extends ConsumerWidget {
  /// Cree la page.
  const ChangementsReglagesPage({required this.onRetour, super.key});

  /// La fleche.
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.admin.reglages;
    return PageShell(
      titre: k.changements,
      onRetour: onRetour,
      mentionHorsLigne: true,
      child: BlocAsynchrone<List<ChangementReglage>>(
        valeur: ref.watch(changementsReglagesProvider),
        squelette: const Skeleton.liste(lignes: 6),
        titreEchec: k.changementsErreur,
        onReessayer: () => ref.invalidate(changementsReglagesProvider),
        construire: (List<ChangementReglage> tous) {
          final ValeursReglages v =
              ref.watch(valeursReglagesProvider).value ??
              const ValeursReglages(<String, Object?>{});
          final List<Widget> lignes = <Widget>[
            for (final ChangementReglage c in tous)
              for (final Reglage r in catalogueReglages)
                if (r.cle == c.cle &&
                    reglageMontre(r) &&
                    r.lire(c.avant) != r.lire(c.apres))
                  _ligne(context, r, c, v),
          ];
          return lignes.isEmpty
              ? EmptyState(
                  message: k.changementsVide,
                  invitation: k.changementsVideAide,
                  icone: AppIcons.reglages,
                  registre: RegistreVide.subi,
                )
              : CarteLignes(lignes: lignes);
        },
      ),
    );
  }

  static Widget _ligne(
    BuildContext context,
    Reglage r,
    ChangementReglage c,
    ValeursReglages v,
  ) {
    final k = t.admin.reglages;
    final String avant = isolerSens(v.dire(r, r.lire(c.avant)));
    final String apres = isolerSens(v.dire(r, r.lire(c.apres)));
    final String quand = dateHeureDuGeste(c.quand);
    return SettingRow(
      title: r.titre,
      description: c.par == null
          ? k.dernierSansNom(quand: quand, avant: avant, apres: apres)
          : k.dernier(
              quand: quand,
              qui: isolerSens(c.par!),
              avant: avant,
              apres: apres,
            ),
      onPress: () => ouvrirReglage(context, r),
    );
  }
}
