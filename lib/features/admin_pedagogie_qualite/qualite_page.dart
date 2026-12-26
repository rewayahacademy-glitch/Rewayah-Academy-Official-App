import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/service_admin.dart' show indicateursProvider;
import '../../core/admin/service_qualite.dart';
import '../../core/fraicheur/lectures_vivantes.dart' show tirageDePage;
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/message_serveur.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/sous_navigation_domaine.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/zone_saisie.dart';

/// `ADM-14` : Pedagogie > Qualite.
///
/// Trois groupes : les seances qui attendent encore le point de leur
/// enseignant, les blocages sans suivi, les evaluations en retard. Le serveur
/// en rend une page a la fois ([PageQualite]), la plus recente d'abord ; les
/// memes seances que « A terminer » de l'enseignant et que la case du tableau
/// de bord. La page defile entiere, d'une seule barre.
class QualitePage extends ConsumerStatefulWidget {
  /// Cree l'ecran de qualite.
  const QualitePage({super.key});

  @override
  ConsumerState<QualitePage> createState() => _QualitePageEtat();
}

class _QualitePageEtat extends ConsumerState<QualitePage> {
  VueQualite _vue = VueQualite.ouvertes;
  final PageApresGestes<PageQualite> _gestes = PageApresGestes<PageQualite>();

  void _ouvrirTraitement(AnomalieQualite anomalie) => unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.qualite.traiterTitre(personne: anomalie.personneLibelle),
      constructeur: (BuildContext _) => _FeuilleTraitement(
        onEnvoyer: (String? note) => ref
            .read(serviceQualiteProvider)
            .traiter(type: anomalie.type, refId: anomalie.refId, note: note),
        // La ligne se dit traitee et passe dans « Traitées ».
        onSucces: () {
          if (!mounted) return;
          setState(
            () => _gestes.confirmer(
              (PageQualite p) => p.apresTraitement(anomalie),
            ),
          );
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PageShell(
    titre: t.admin.qualite.titre,
    entete: SousNavigationDomaine(onglets: ongletsPedagogie(), indexActif: 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.admin.qualite.intro,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Ecart.vXl,
        ListeParPages<PageQualite>(
          lecture: (String? curseur) =>
              pageQualiteProvider((vue: _vue, curseur: curseur)),
          filtre: _vue,
          gestes: _gestes,
          tete: _filtres,
          titreEchec: t.admin.qualite.erreur,
          piedToujours: true,
          vide: EmptyState(
            // Rien a traiter est une bonne nouvelle ; rien de traite, non.
            message: _vue == VueQualite.traitees
                ? t.admin.qualite.aucuneTraitee
                : t.admin.qualite.aucune,
            invitation: _vue == VueQualite.traitees
                ? t.admin.qualite.aucuneTraiteeDetail
                : t.admin.qualite.aucuneDetail,
            icone: _vue == VueQualite.traitees
                ? AppIcons.rienAAfficher
                : AppIcons.succes,
            registre: _vue == VueQualite.traitees
                ? RegistreVide.subi
                : RegistreVide.bonneNouvelle,
          ),
          construire: (PageQualite page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, (TypeAnomalieQualite, List<AnomalieQualite>) g)
                  in _groupes(page).indexed) ...<Widget>[
                if (i > 0) Ecart.vXl,
                Text(
                  _libelleGroupe(g.$1),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Ecart.vSm,
                _GroupeAnomalies(anomalies: g.$2, onTraiter: _ouvrirTraitement),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  /// Les trois vues et leur nombre, celui du serveur ; sans nombre tant qu'il
  /// n'a pas repondu.
  Widget _filtres(PageQualite? derniere) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: RangeeFiltres(
      // Trois vues, une seule retenue : elle se voit toujours, jamais sous
      // « Plus ».
      replier: false,
      filtres: <Widget>[
        for (final VueQualite v in VueQualite.values)
          FilterPill(
            libelle: _libelleVue(v),
            compteur: derniere?.comptes[v],
            retenue: _vue == v,
            onPress: () => setState(() => _vue = v),
          ),
      ],
    ),
  );
}

/// Les lignes de la page, groupe par groupe, dans l'ordre du serveur.
List<(TypeAnomalieQualite, List<AnomalieQualite>)> _groupes(PageQualite page) =>
    <(TypeAnomalieQualite, List<AnomalieQualite>)>[
      for (final TypeAnomalieQualite type in TypeAnomalieQualite.values)
        if (page.lignes.where((AnomalieQualite a) => a.type == type).toList()
            case final List<AnomalieQualite> l when l.isNotEmpty)
          (type, l),
    ];

String _libelleVue(VueQualite v) => switch (v) {
  VueQualite.toutes => t.admin.qualite.filtreToutes,
  VueQualite.ouvertes => t.admin.qualite.filtreOuvertes,
  VueQualite.traitees => t.admin.qualite.filtreTraitees,
};

String _libelleGroupe(TypeAnomalieQualite type) => switch (type) {
  TypeAnomalieQualite.rapportManquant => t.admin.qualite.groupeRapportManquant,
  TypeAnomalieQualite.blocageSansSuivi =>
    t.admin.qualite.groupeBlocageSansSuivi,
  TypeAnomalieQualite.evaluationEnRetard =>
    t.admin.qualite.groupeEvaluationEnRetard,
};

class _GroupeAnomalies extends StatelessWidget {
  const _GroupeAnomalies({required this.anomalies, required this.onTraiter});

  final List<AnomalieQualite> anomalies;
  final void Function(AnomalieQualite anomalie) onTraiter;

  @override
  Widget build(BuildContext context) {
    return DataCollection<AnomalieQualite>(
      // Une section de la page, qui defile entiere.
      defileSeule: false,
      lignes: anomalies,
      cle: (AnomalieQualite a) =>
          ValueKey<String>('${a.type.valeurSql}-${a.refId}'),
      colonnes: <ColonneDonnees<AnomalieQualite>>[
        ColonneDonnees<AnomalieQualite>(
          titre: t.admin.qualite.colonnePersonne,
          role: RoleColonne.identifiante,
          flex: 2,
          texte: (AnomalieQualite a) => a.personneLibelle,
        ),
        ColonneDonnees<AnomalieQualite>(
          titre: t.admin.qualite.colonneDepuis,
          tabulaire: true,
          texte: (AnomalieQualite a) => _depuis(a.joursDepuis(DateTime.now())),
        ),
        ColonneDonnees<AnomalieQualite>(
          titre: t.admin.qualite.colonneStatut,
          texte: (AnomalieQualite a) =>
              a.controleStatut == StatutControleQualite.traite
              ? t.admin.qualite.statutTraite
              : t.admin.qualite.statutOuvert,
          rendu: (BuildContext _, AnomalieQualite a) => StatusPill(
            libelle: a.controleStatut == StatutControleQualite.traite
                ? t.admin.qualite.statutTraite
                : t.admin.qualite.statutOuvert,
            ton: a.controleStatut == StatutControleQualite.traite
                ? TonEtat.succes
                : TonEtat.avertissement,
          ),
        ),
      ],
      actionsLigne: (BuildContext _, AnomalieQualite a) =>
          a.controleStatut == StatutControleQualite.ouvert
          ? MenuActions(
              points: true,
              objet: a.personneLibelle,
              actions: <EntreeAction>[
                EntreeAction(
                  libelle: t.admin.qualite.actionTraiter,
                  onChoix: () => onTraiter(a),
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
  }
}

String _depuis(int jours) => switch (jours) {
  <= 0 => t.admin.qualite.depuisAujourdhui,
  1 => t.admin.qualite.depuisUnJour,
  final int j => LibellesGroupe.valeurSeule(
    t.admin.qualite.depuisJours(jours: j),
  ),
};

/// Le formulaire de traitement : une note optionnelle, un bouton.
class _FeuilleTraitement extends StatefulWidget {
  const _FeuilleTraitement({required this.onEnvoyer, required this.onSucces});

  final Future<void> Function(String? note) onEnvoyer;
  final VoidCallback onSucces;

  @override
  State<_FeuilleTraitement> createState() => _FeuilleTraitementEtat();
}

class _FeuilleTraitementEtat extends State<_FeuilleTraitement> {
  final TextEditingController _note = TextEditingController();
  bool _envoi = false;
  String? _erreur;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    // Pris avant l'attente : la feuille a pu se fermer.
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await widget.onEnvoyer(
        _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      widget.onSucces();
      if (mounted) Navigator.of(context).pop();
    } catch (erreur) {
      if (mounted) {
        setState(
          () => _erreur = phraseEnvoiRate(
            erreur,
            sansReponse: t.admin.qualite.traiterErreur,
          ),
        );
      }
    } finally {
      // Meme sans reponse : la phrase invite a verifier, la liste et la case du
      // tableau de bord disent donc ce que le serveur a garde.
      tirageDePage.apresUnGeste();
      conteneur
        ..invalidate(pageQualiteProvider)
        ..invalidate(indicateursProvider);
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ZoneSaisie(
          controleur: _note,
          minLignes: 2,
          libelle: t.admin.qualite.champNote,
        ),
        if (_erreur != null) ...<Widget>[
          Ecart.vMd,
          Text(
            _erreur!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        Ecart.vLg,
        ActionPrincipale(
          libelle: t.admin.qualite.traiterEnvoyer,
          enCours: _envoi,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
