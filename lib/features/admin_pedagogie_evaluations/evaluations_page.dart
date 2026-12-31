import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/signaler_manque.dart';
import '../../core/admin/admin_domaine.dart';
import '../../core/admin/personnes_proposables.dart';
import '../../core/admin/service_comptes.dart';
import '../../core/admin/service_evaluations.dart';
import '../../core/admin/service_programme.dart';
import '../../core/domain/enums.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/fraicheur/lectures_vivantes.dart' show tirageDePage;
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/message_serveur.dart';
import '../../core/suivi/texte_programme.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/selecteur_niveau_programme.dart';
import '../../core/widgets/selecteur_personne.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/sous_navigation_domaine.dart';
import '../../core/widgets/status_pill.dart';

/// **Une certification est une evaluation** de type `certification` reussie,
/// jamais un objet separe -- le filtre « Certifications » de cet ecran est une
/// vue sur les memes lignes, pas une seconde liste (migration `0023`). Une
/// reevaluation, de meme, est une nouvelle evaluation planifiee sur le meme
/// niveau apres un `echec`.
class EvaluationsPage extends ConsumerStatefulWidget {
  /// Cree l'ecran des evaluations.
  const EvaluationsPage({super.key});

  @override
  ConsumerState<EvaluationsPage> createState() => _EvaluationsPageEtat();
}

class _EvaluationsPageEtat extends ConsumerState<EvaluationsPage> {
  VueEvaluations _vue = VueEvaluations.toutes;
  final PageApresGestes<PageEvaluations> _gestes =
      PageApresGestes<PageEvaluations>();

  /// [faite] n'est plus a venir : sa ligne le dit. La feuille relit la liste.
  void _apres(EvaluationAdmin faite) {
    if (!mounted) return;
    setState(
      () => _gestes.confirmer((PageEvaluations p) => p.apresGeste(faite)),
    );
  }

  void _ouvrirResultat(EvaluationAdmin evaluation) => unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.evaluations.resultatTitre(
        deEleve: deDevant(evaluation.eleveLibelle),
      ),
      constructeur: (BuildContext _) =>
          _FeuilleResultat(evaluation: evaluation, onEnregistre: _apres),
    ),
  );

  void _ouvrirAnnulation(EvaluationAdmin evaluation) => unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.evaluations.annulerTitre(
        deEleve: deDevant(evaluation.eleveLibelle),
      ),
      constructeur: (BuildContext _) => _FeuilleMotif(
        motifs: MotifsProposes.annulationEvaluation(),
        libelleEnvoyer: t.admin.evaluations.annulerEnvoyer,
        onEnvoyer: (String motif) => ref
            .read(serviceEvaluationsProvider)
            .annuler(evaluationId: evaluation.id, motif: motif),
        sansReponse: t.admin.evaluations.annulerErreur,
        onSucces: () => _apres(evaluation.apres(StatutEvaluation.annulee)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PageShell(
    titre: t.admin.evaluations.titre,
    entete: SousNavigationDomaine(onglets: ongletsPedagogie(), indexActif: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.admin.evaluations.intro,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Ecart.vLg,
        ActionPrincipale(
          libelle: t.admin.evaluations.planifier,
          pleineLargeur: false,
          niveau: NiveauAction.secondaire,
          onPress: () => _ouvrirPlanification(context),
        ),
        Ecart.vXl,
        ListeParPages<PageEvaluations>(
          lecture: (String? curseur) =>
              pageEvaluationsProvider((vue: _vue, curseur: curseur)),
          filtre: _vue,
          gestes: _gestes,
          tete: _filtres,
          titreEchec: t.admin.evaluations.erreur,
          piedToujours: true,
          vide: _vue == VueEvaluations.toutes
              ? EmptyState(
                  message: t.admin.evaluations.aucune,
                  invitation: t.admin.evaluations.aucuneDetail,
                  registre: RegistreVide.subi,
                  icone: AppIcons.rienAAfficher,
                )
              : EmptyState(
                  message: t.admin.evaluations.aucuneAvecCeFiltre,
                  invitation: t.admin.evaluations.aucuneAvecCeFiltreDetail,
                  registre: RegistreVide.subi,
                  icone: AppIcons.rienAAfficher,
                ),
          construire: (PageEvaluations page) => _Tableau(
            evaluations: page.lignes,
            onEnregistrerResultat: _ouvrirResultat,
            onAnnuler: _ouvrirAnnulation,
          ),
        ),
      ],
    ),
  );

  /// Les vues et leur nombre, celui du serveur ; sans nombre tant qu'il n'a pas
  /// repondu.
  Widget _filtres(PageEvaluations? derniere) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: RangeeFiltres(
      // Une seule vue retenue : elle se voit toujours, jamais sous « Plus ».
      replier: false,
      filtres: <Widget>[
        for (final VueEvaluations v in VueEvaluations.values)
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

String _libelleVue(VueEvaluations v) => switch (v) {
  VueEvaluations.toutes => t.admin.evaluations.filtreToutes,
  VueEvaluations.planifiees => t.admin.evaluations.filtrePlanifiees,
  VueEvaluations.realisees => t.admin.evaluations.filtreRealisees,
  VueEvaluations.annulees => t.admin.evaluations.filtreAnnulees,
  VueEvaluations.certifications => t.admin.evaluations.filtreCertifications,
};

class _Tableau extends StatelessWidget {
  const _Tableau({
    required this.evaluations,
    required this.onEnregistrerResultat,
    required this.onAnnuler,
  });

  final List<EvaluationAdmin> evaluations;
  final void Function(EvaluationAdmin evaluation) onEnregistrerResultat;
  final void Function(EvaluationAdmin evaluation) onAnnuler;

  @override
  Widget build(BuildContext context) => DataCollection<EvaluationAdmin>(
    // Une section de la page, qui defile entiere.
    defileSeule: false,
    lignes: evaluations,
    cle: (EvaluationAdmin e) => ValueKey<String>(e.id),
    colonnes: <ColonneDonnees<EvaluationAdmin>>[
      ColonneDonnees<EvaluationAdmin>(
        titre: t.admin.evaluations.colonneEleve,
        role: RoleColonne.identifiante,
        flex: 2,
        texte: (EvaluationAdmin e) => e.eleveLibelle,
      ),
      ColonneDonnees<EvaluationAdmin>(
        titre: t.admin.evaluations.colonneNiveau,
        texte: (EvaluationAdmin e) => texteProgramme(e.niveauNomHumain),
      ),
      ColonneDonnees<EvaluationAdmin>(
        titre: t.admin.evaluations.colonneType,
        texte: (EvaluationAdmin e) => _libelleType(e.type),
      ),
      ColonneDonnees<EvaluationAdmin>(
        titre: t.admin.evaluations.colonneDatePrevue,
        tabulaire: true,
        texte: (EvaluationAdmin e) => _jour(e.datePrevue),
      ),
      ColonneDonnees<EvaluationAdmin>(
        titre: t.admin.evaluations.colonneStatut,
        texte: (EvaluationAdmin e) => _libelleStatut(e.statut),
        rendu: (BuildContext _, EvaluationAdmin e) => StatusPill(
          libelle: _libelleStatut(e.statut),
          ton: switch (e.statut) {
            StatutEvaluation.planifiee => TonEtat.avertissement,
            StatutEvaluation.realisee => TonEtat.succes,
            StatutEvaluation.annulee => TonEtat.neutre,
          },
        ),
      ),
      ColonneDonnees<EvaluationAdmin>(
        titre: t.admin.evaluations.colonneResultat,
        texte: (EvaluationAdmin e) =>
            e.resultat == null ? '' : _libelleResultat(e.resultat!),
      ),
    ],
    actionsLigne: (BuildContext _, EvaluationAdmin e) =>
        e.statut == StatutEvaluation.planifiee
        ? MenuActions(
            points: true,
            objet: e.eleveLibelle,
            actions: <EntreeAction>[
              EntreeAction(
                libelle: t.admin.evaluations.actionEnregistrerResultat,
                onChoix: () => onEnregistrerResultat(e),
              ),
              EntreeAction(
                libelle: t.admin.evaluations.actionAnnuler,
                destructif: true,
                onChoix: () => onAnnuler(e),
              ),
            ],
          )
        : const SizedBox.shrink(),
  );
}

String _libelleType(TypeEvaluation type) => switch (type) {
  TypeEvaluation.initiale => t.admin.evaluations.typeInitiale,
  TypeEvaluation.periodique => t.admin.evaluations.typePeriodique,
  TypeEvaluation.reevaluation => t.admin.evaluations.typeReevaluation,
  TypeEvaluation.certification => t.admin.evaluations.typeCertification,
};

String _libelleStatut(StatutEvaluation statut) => switch (statut) {
  StatutEvaluation.planifiee => t.admin.evaluations.statutPlanifiee,
  StatutEvaluation.realisee => t.admin.evaluations.statutRealisee,
  StatutEvaluation.annulee => t.admin.evaluations.statutAnnulee,
};

String _libelleResultat(ResultatEvaluation resultat) => switch (resultat) {
  ResultatEvaluation.reussi => t.admin.evaluations.resultatReussi,
  ResultatEvaluation.echec => t.admin.evaluations.resultatEchec,
  ResultatEvaluation.aRevoir => t.admin.evaluations.resultatARevoir,
};

String _jour(DateTime quand) =>
    '${quand.day.toString().padLeft(2, '0')}/'
    '${quand.month.toString().padLeft(2, '0')}/${quand.year}';

/// La liste, relue apres chaque geste, reussi ou non : une reponse perdue invite
/// a verifier, la liste dit donc ce que le serveur a garde, ou l'heure ou elle a
/// ete lue. Prise avant l'attente, elle vaut meme si la feuille s'est fermee.
VoidCallback _relecture(BuildContext context) {
  final ProviderContainer conteneur = ProviderScope.containerOf(
    context,
    listen: false,
  );
  return () {
    tirageDePage.apresUnGeste();
    conteneur.invalidate(pageEvaluationsProvider);
  };
}

void _ouvrirPlanification(BuildContext context) {
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.evaluations.planifierTitre,
    constructeur: (BuildContext _) => const _FeuillePlanification(),
  );
}

/// Le formulaire de planification : eleve, niveau, type, date.
class _FeuillePlanification extends ConsumerStatefulWidget {
  const _FeuillePlanification();

  @override
  ConsumerState<_FeuillePlanification> createState() =>
      _FeuillePlanificationEtat();
}

class _FeuillePlanificationEtat extends ConsumerState<_FeuillePlanification> {
  /// Le jour choisi dans le calendrier : plus de date tapee.
  DateTime? _datePrevue;

  /// L'eleve choisi dans la liste : plus d'identifiant tape.
  String? _eleveId;
  String? _niveauId;
  TypeEvaluation _type = TypeEvaluation.periodique;
  bool _envoi = false;
  String? _erreur;

  /// Ce qui manque encore, nul quand tout est la (bouton jamais grise, K-56).
  String? get _manque => _eleveId == null
      ? t.admin.evaluations.manqueEleve
      : _niveauId == null
      ? t.admin.evaluations.manqueNiveau
      : _datePrevue == null
      ? t.admin.evaluations.manqueDate
      : null;

  Future<void> _envoyer() async {
    final DateTime? date = _datePrevue;
    final String? niveauId = _niveauId;
    final String? eleveId = _eleveId;
    if (date == null || niveauId == null || eleveId == null) {
      setState(() => _erreur = _manque);
      return;
    }
    final VoidCallback relire = _relecture(context);
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(serviceEvaluationsProvider)
          .planifier(
            studentId: eleveId,
            niveauId: niveauId,
            type: _type,
            datePrevue: date,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (erreur) {
      if (mounted) {
        setState(
          () => _erreur = phraseEnvoiRate(
            erreur,
            sansReponse: t.admin.evaluations.planifierErreur,
            refus: t.admin.evaluations.planifierRefus,
          ),
        );
      }
    } finally {
      relire();
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<VersionProgramme?> versionActive = ref.watch(
      versionActiveProgrammeProvider,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SelecteurPersonne(
          sorte: SortePersonne.eleve,
          personnes: ref.watch(personnesProposablesProvider(AppRole.student)),
          choisie: _eleveId,
          onChoix: (PersonneProposee p) => setState(() {
            _eleveId = p.id;
            _erreur = null;
          }),
          onReessayer: () => ref.invalidate(comptesProvider),
        ),
        Ecart.vLg,
        Text(
          t.admin.evaluations.champType,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Ecart.vSm,
        // Choix de formulaire, pas un filtre : le type de l'evaluation a planifier.
        Wrap(
          spacing: AppSpacing.sm,
          children: <Widget>[
            for (final TypeEvaluation valeur in TypeEvaluation.values)
              FilterPill(
                libelle: _libelleType(valeur),
                retenue: _type == valeur,
                onPress: () => setState(() => _type = valeur),
              ),
          ],
        ),
        Ecart.vLg,
        Text(
          t.admin.evaluations.champNiveau,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Ecart.vSm,
        switch (versionActive) {
          AsyncValue<VersionProgramme?>(hasValue: true) =>
            versionActive.requireValue == null
                ? Text(t.admin.diagnostics.aucunProgrammeDetail)
                : _NiveauxVersion(
                    versionId: versionActive.requireValue!.id,
                    selectionne: _niveauId,
                    onSelectionner: (String id) =>
                        setState(() => _niveauId = id),
                  ),
          AsyncValue<VersionProgramme?>(hasError: true) => Text(
            t.admin.evaluations.erreur,
          ),
          _ => const Skeleton.liste(lignes: 2),
        },
        Ecart.vLg,
        ChampDate(
          libelle: t.admin.evaluations.champDatePrevue,
          valeur: _datePrevue,
          aujourdhui: ref.watch(horlogeFormulairesProvider)(),
          onChoix: (DateTime jour) => setState(() {
            _datePrevue = jour;
            _erreur = null;
          }),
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
          libelle: t.admin.evaluations.planifierEnvoyer,
          enCours: _envoi,
          onPress: _envoyer,
        ),
      ],
    );
  }
}

class _NiveauxVersion extends ConsumerWidget {
  const _NiveauxVersion({
    required this.versionId,
    required this.selectionne,
    required this.onSelectionner,
  });

  final String versionId;
  final String? selectionne;
  final void Function(String niveauId) onSelectionner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<NiveauProgramme>> niveaux = ref.watch(
      niveauxProgrammeProvider(versionId),
    );
    return switch (niveaux) {
      AsyncValue<List<NiveauProgramme>>(hasValue: true) =>
        SelecteurNiveauProgramme(
          niveaux: niveaux.requireValue,
          selectionne: selectionne,
          onSelectionner: onSelectionner,
        ),
      AsyncValue<List<NiveauProgramme>>(hasError: true) => Text(
        t.admin.evaluations.erreur,
      ),
      _ => const Skeleton.liste(lignes: 2),
    };
  }
}

/// Le formulaire de resultat : trois valeurs, puis des notes optionnelles.
class _FeuilleResultat extends StatefulWidget {
  const _FeuilleResultat({
    required this.evaluation,
    required this.onEnregistre,
  });

  final EvaluationAdmin evaluation;

  /// Recoit l'evaluation, avec son resultat.
  final ValueChanged<EvaluationAdmin> onEnregistre;

  @override
  State<_FeuilleResultat> createState() => _FeuilleResultatEtat();
}

class _FeuilleResultatEtat extends State<_FeuilleResultat> {
  final TextEditingController _notes = TextEditingController();
  ResultatEvaluation? _resultat;
  bool _envoi = false;
  String? _erreur;

  /// La premiere valeur du resultat : le focus y revient quand il manque.
  final FocusNode _focusResultat = FocusNode(debugLabel: 'resultat');

  @override
  void dispose() {
    _notes.dispose();
    _focusResultat.dispose();
    super.dispose();
  }

  Future<void> _envoyer(WidgetRef ref) async {
    final ResultatEvaluation? resultat = _resultat;
    if (resultat == null) {
      // Jamais grise : l'appui dit ce qui manque, l'annonce et rend le focus au
      // choix du resultat.
      final String message = t.admin.evaluations.manqueResultat;
      setState(() => _erreur = message);
      signalerManque(context, message, champ: _focusResultat);
      return;
    }
    final VoidCallback relire = _relecture(context);
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final String? notes = _notes.text.trim().isEmpty
        ? null
        : _notes.text.trim();
    try {
      await ref
          .read(serviceEvaluationsProvider)
          .enregistrerResultat(
            evaluationId: widget.evaluation.id,
            resultat: resultat,
            notes: notes,
          );
      widget.onEnregistre(
        widget.evaluation.apres(
          StatutEvaluation.realisee,
          realiseeLe: DateTime.now(),
          resultat: resultat,
          notes: notes,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (erreur) {
      if (mounted) {
        setState(
          () => _erreur = phraseEnvoiRate(
            erreur,
            sansReponse: t.admin.evaluations.resultatErreur,
            refus: t.admin.evaluations.dejaFaite,
          ),
        );
      }
    } finally {
      relire();
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Choix de formulaire, pas un filtre : le resultat a enregistrer.
          Wrap(
            spacing: AppSpacing.sm,
            children: <Widget>[
              for (final ResultatEvaluation valeur in ResultatEvaluation.values)
                FilterPill(
                  libelle: _libelleResultat(valeur),
                  retenue: _resultat == valeur,
                  focusNode: valeur == ResultatEvaluation.values.first
                      ? _focusResultat
                      : null,
                  onPress: () => setState(() {
                    _resultat = valeur;
                    _erreur = null;
                  }),
                ),
            ],
          ),
          Ecart.vMd,
          ChampEtiquete(
            libelle: t.admin.evaluations.champNotes,
            controller: _notes,
            maxLines: 2,
          ),
          if (_erreur != null) ...<Widget>[
            Ecart.vMd,
            Semantics(
              liveRegion: true,
              child: Text(
                _erreur!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
          Ecart.vLg,
          ActionPrincipale(
            libelle: t.admin.evaluations.resultatEnvoyer,
            enCours: _envoi,
            onPress: () => _envoyer(ref),
          ),
        ],
      ),
    );
  }
}

/// Une feuille generique « motif requis, un bouton ».
///
/// Meme forme que `admin_groupes/groupes_page.dart::_FeuilleMotif`.
class _FeuilleMotif extends StatefulWidget {
  const _FeuilleMotif({
    required this.motifs,
    required this.libelleEnvoyer,
    required this.onEnvoyer,
    required this.sansReponse,
    required this.onSucces,
  });

  /// Les motifs proposes en puces, « Autre » en dernier.
  final List<String> motifs;
  final String libelleEnvoyer;
  final Future<void> Function(String motif) onEnvoyer;

  /// Ce qui se dit quand la reponse s'est perdue.
  final String sansReponse;
  final VoidCallback onSucces;

  @override
  State<_FeuilleMotif> createState() => _FeuilleMotifEtat();
}

class _FeuilleMotifEtat extends State<_FeuilleMotif> {
  final TextEditingController _motif = TextEditingController();
  bool _envoi = false;
  bool _motifManquant = false;
  String? _erreur;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    // Bouton jamais grise (K-56) : sans motif, on dit ce qui manque.
    if (_motif.text.trim().isEmpty) {
      setState(() => _motifManquant = true);
      return;
    }
    final VoidCallback relire = _relecture(context);
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await widget.onEnvoyer(_motif.text.trim());
      widget.onSucces();
      if (mounted) Navigator.of(context).pop();
    } catch (erreur) {
      if (mounted) {
        setState(
          () => _erreur = phraseEnvoiRate(
            erreur,
            sansReponse: widget.sansReponse,
            refus: t.admin.evaluations.dejaFaite,
          ),
        );
      }
    } finally {
      relire();
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          t.admin.evaluations.motifRequis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Ecart.vSm,
        SelecteurMotif(
          motifs: widget.motifs,
          controleur: _motif,
          libelleChamp: t.admin.evaluations.champMotif,
          erreur: _motifManquant ? t.formulaire.motif.manque : null,
          onChange: (String _) => setState(() => _motifManquant = false),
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
          libelle: widget.libelleEnvoyer,
          enCours: _envoi,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
