import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/calendrier/libelles_calendrier.dart' show jourEnMots;
import '../../core/communications/modeles_communication.dart';
import '../../core/domain/enums.dart' show StatutSeance;
import '../../core/enseignant/absence_remplacement.dart';
import '../../core/enseignant/cta_seance.dart' show pointSelonStatut;
import '../../core/enseignant/eleves_a_savoir.dart'
    show AbsenceDansLaClasse, absencesDeMaClasseProvider;
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/port_remplacements.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/fraicheur/classe_disparue.dart';
import '../../core/fraicheur/ecran_garde.dart';
import '../../core/i18n/dates_appareil.dart' show dateDeLAppareil;
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/point_seance/phrase_point_envoye.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/cartes_classe.dart'
    show cartesClasseOuvertesProvider;
import '../../core/tc_groupe/concierge_seance.dart';
import '../../core/tc_groupe/group_home_vm.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_groupe/port_groupes.dart';
import '../../core/tc_groupe/rejoindre_classe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi;
import '../../core/tc_horloge/port_horloge_seance.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/genre_classe_libelles.dart' show libellePublicClasse;
import '../com_annonces/annonces_de_classe.dart';
import '../com_messages/entree_messages_contexte.dart';
import '../enseignant_classes/mes_classes_page.dart' show teinteClasse;
import '../foyer/photo_eleve.dart' show PhotoEleve;
import '../journee/absence_remplacement_vue.dart' show PanneauOffreRemplacement;
import '../journee/carte_nouvelle_date.dart';
import '../journee/journee_page.dart' show dateLisible;
import '../revue_groupe/anomalies_revue.dart';
import '../tc_espace_groupe/bloc_cartes_classe.dart';
import '../tc_espace_groupe/carte_session.dart';
import '../tc_espace_groupe/emplacements_groupe.dart';
import '../tc_espace_groupe/espace_groupe_page.dart' show IdentiteGroupe;
import '../tc_flux_academique/tendance_feedback_classe.dart';
import 'bloc_pause_classe.dart';
import 'fiche_eleve_enseignant.dart';
import 'preparation_seance.dart';
import 'seances_annulees_classe.dart';
import 'sourates_retirables_classe.dart';
import 'valider_sourates_classe.dart';

/// **Une pose, jamais une destination.** Elle s'ouvre depuis la Journee, par la
/// carte de seance, et vit donc hors de la coquille de navigation : elle porte
/// pour cela un chemin de sortie visible, en tete de page. L'enseignant a trois
/// destinations, et il atteint un groupe par le cours qu'il donne, pas par un
/// annuaire.
///
/// **Une fiche se lit, elle ne s'edite pas.** Aucune action principale : c'est
/// l'administration qui compose les groupes, et un bouton « ajouter » ici
/// serait une promesse que la base refuserait -- `groupe_membre_ajouter` est
/// bornee a `app_role() = 'admin'`.
///
/// **Aucun nom de famille, aucun courriel, aucun telephone.** La garantie n'est
/// pas dans cet ecran mais dans le modele qu'il lit : [MembreSeance] n'a aucun
/// champ de nom de famille, il n'y a donc rien a oublier de masquer.
/// `MembreGroupe` (`core/admin/service_groupes.dart`) en porte un, parce que
/// l'administration en a le droit : il n'est pas employe ici.
///
/// Le `niveau` affiche vient de `student_profiles.level`, **un texte libre**.
/// Ce n'est pas le niveau institutionnel du programme, qui vit dans
/// `progression_historique` : le libelle dit « niveau indique », et jamais «
/// niveau du programme » (en-tete de `0021`).
///
/// Sans onglets. Le seul bouton principal est celui de la carte de seance.
class FicheGroupePage extends ConsumerWidget {
  /// Cree la fiche d'un groupe.
  const FicheGroupePage({
    required this.groupeId,
    super.key,
    this.onPreparer,
    this.onOuvrirEleve,
  });

  /// Le groupe a montrer.
  final String groupeId;

  /// **Le point d'entree unique vers la fiche eleve.** Avec lui, toute la ligne
  /// d'un eleve se presse et le transmet avec son `studentId`. Sans lui, la
  /// ligne ne se presse pas et ne porte aucun chevron : rien ne promet un ecran
  /// qui n'existe pas encore.
  final void Function(String studentId)? onOuvrirEleve;

  /// Le point d'entree du routeur et de la demonstration : avec lui, toute la
  /// ligne d'un eleve ouvre sa fiche, que l'Espace Classe ouvre lui-meme parce
  /// qu'il detient la projection de l'eleve. Il n'a rien d'autre a faire.
  static void ficheEleve(String studentId) {}

  /// Ce que fait « Preparer l'entree ». Par defaut, le chemin existant vers la
  /// preparation : `/salle` avec son billet, qui ouvre d'abord le pre-vol
  /// complet de l'enseignant. La demonstration le remplace.
  final void Function(String sessionId)? onPreparer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Pas de titre d'ecran : comme chez l'eleve, le nom de la Classe EST le
    // titre, porte par `IdentiteGroupe`. H19-G (enseignant S2-9) : la fleche
    // d'en-tete, comme toute page ; elle recule d'un pas (Aujourd'hui ou
    // Classes, d'ou la fiche a ete ouverte), et sans page d'avant
    // (rechargement, sortie de la salle), « Classes », a qui la fiche
    // appartient.
    return PageShell(
      onRetour: () => retourBureau(context, repli: Routes.enseignantClasses),
      child: _Corps(
        groupeId: groupeId,
        onPreparer: onPreparer,
        onOuvrirEleve: onOuvrirEleve,
      ),
    );
  }
}

/// Les cinq etats de la fiche, plus « ce groupe n'est pas le votre ».
class _Corps extends ConsumerStatefulWidget {
  const _Corps({required this.groupeId, this.onPreparer, this.onOuvrirEleve});

  final String groupeId;
  final void Function(String sessionId)? onPreparer;
  final void Function(String studentId)? onOuvrirEleve;

  @override
  ConsumerState<_Corps> createState() => _CorpsState();
}

class _CorpsState extends ConsumerState<_Corps> {
  /// L'eleve dont la fiche occupe la colonne des eleves, sur bureau.
  String? _ouvert;

  /// « Reglages de la classe » (pause programmee, cartes, sourates a retirer) :
  /// les reglages rares sont replies derriere une seule ligne.
  bool _reglagesOuverts = false;

  /// Vrai quand l'Espace Classe tient sur deux colonnes : la fiche s'ouvre
  /// alors en panneau, a la place du roster ; sinon, en feuille.
  bool _large = false;

  /// Un noeud de focus par ligne d'eleve, pour y rendre le focus quand le
  /// panneau de sa fiche se ferme (UX_REVIEW_04 n° 12 b, W-243).
  final Map<String, FocusNode> _noeuds = <String, FocusNode>{};

  FocusNode _noeud(String studentId) =>
      _noeuds.putIfAbsent(studentId, FocusNode.new);

  @override
  void dispose() {
    for (final FocusNode noeud in _noeuds.values) {
      noeud.dispose();
    }
    super.dispose();
  }

  /// Ferme le panneau et rend le focus a la ligne de l'eleve.
  void _fermer() {
    final String? id = _ouvert;
    setState(() => _ouvert = null);
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) _noeuds[id]?.requestFocus();
    });
  }

  /// Toute la ligne d'un eleve ouvre sa fiche, feuille sous 840, panneau
  /// au-dessus. Le rappel `onOuvrirEleve` est ensuite prevenu.
  void _ouvrir(EleveFiche eleve) {
    if (_large) {
      setState(() => _ouvert = eleve.membre.studentId);
    } else {
      ouvrirFicheEleve(context, eleve);
    }
    widget.onOuvrirEleve?.call(eleve.membre.studentId);
  }

  @override
  Widget build(BuildContext context) => LectureAncienne(
    source: widget.groupeId,
    valeurs: <AsyncValue<Object?>>[
      ref.watch(groupesEnseignantProvider),
      ref.watch(membresGroupeEnseignantProvider(widget.groupeId)),
    ],
    onReessayer: () {
      ref.invalidate(groupesEnseignantProvider);
      ref.invalidate(membresGroupeEnseignantProvider(widget.groupeId));
    },
    child: _contenu(context),
  );

  Widget _contenu(BuildContext context) {
    final String groupeId = widget.groupeId;
    final void Function(String sessionId)? onPreparer = widget.onPreparer;
    final void Function(String studentId)? onOuvrirEleve = widget.onOuvrirEleve;
    // Ligne 7 : la classe etait dans mes classes, la relecture (veille de
    // fraicheur) ne l'y trouve plus : « Cette classe n'existe plus. », retour a
    // la Journee.
    bool contient(List<GroupeEnseignant> lus) =>
        lus.any((GroupeEnseignant g) => g.id == groupeId);
    ref.listen<AsyncValue<List<GroupeEnseignant>>>(groupesEnseignantProvider, (
      AsyncValue<List<GroupeEnseignant>>? avant,
      AsyncValue<List<GroupeEnseignant>> apres,
    ) {
      if (classeDisparue<List<GroupeEnseignant>>(
        avant,
        apres,
        presente: contient,
      )) {
        revenirApresClasseDisparue(context, ref);
      }
    });
    final AsyncValue<List<GroupeEnseignant>> groupes = ref.watch(
      groupesEnseignantProvider,
    );
    final AsyncValue<List<MembreSeance>> membres = ref.watch(
      membresGroupeEnseignantProvider(groupeId),
    );

    // Une relecture ratee ne remplace pas un ecran deja juste ; un refus, oui.
    if (erreurARemplacer(groupes) || erreurARemplacer(membres)) {
      return EmptyState(
        message: t.enseignant.ficheGroupe.erreur,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: () {
          ref.invalidate(groupesEnseignantProvider);
          ref.invalidate(membresGroupeEnseignantProvider(groupeId));
        },
      );
    }

    if (!groupes.hasValue || !membres.hasValue) {
      // Le squelette prend la forme de ce qui arrive : l'identite de la
      // Classe, la carte de seance, puis trois lignes d'eleve. Un seul noeud
      // lu, les os exclus (revue UX n° 10).
      return Semantics(
        label: t.enseignant.ficheGroupe.chargementClasse,
        child: const ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Skeleton.tuileBento(hauteur: 140),
              Ecart.vXl,
              SqueletteCarteSession(),
              Ecart.vXl,
              Skeleton.liste(lignes: 3),
            ],
          ),
        ),
      );
    }

    GroupeEnseignant? trouve;
    for (final GroupeEnseignant groupe in groupes.requireValue) {
      if (groupe.id == groupeId) {
        trouve = groupe;
      }
    }
    final GroupeEnseignant? groupe = trouve;

    if (groupe == null) {
      // `mes_groupes_v` ne rend que les groupes actifs de l'appelant : une
      // absence ici n'est pas une erreur de lecture. C'est peut-etre la Classe
      // d'une seance qu'il remplace, ou qu'on lui propose ; sinon un groupe
      // cloture ou celui d'un collegue.
      return _VueRemplacant(groupeId: groupeId, membres: membres.requireValue);
    }

    // Maquette `enseignant/classe.html` : l'identite de la Classe dans un
    // bandeau teinte (la teinte de la Classe, la meme que sa carte), jamais
    // une barre sur un seul cote.
    final Widget entete = _BandeauClasse(
      teinte: teinteClasse(AppPalette.of(context), groupe.id),
      child: _EnteteGroupe(groupe: groupe),
    );
    final Widget seance = _Seance(groupe: groupe, onPreparer: onPreparer);
    final Widget preparation = _Preparation(groupeId: groupe.id);
    final Widget eleves = _Membres(
      membres: membres.requireValue,
      projections: ref.watch(projectionElevesProvider(groupe.id)),
      absences:
          ref.watch(absencesDeMaClasseProvider(groupe.id)).value ??
          const <String, AbsenceDansLaClasse>{},
      noeud: _noeud,
      onOuvrirEleve: onOuvrirEleve == null
          ? null
          : (String id) {
              final EleveFiche? fiche = _fiche(
                membres.requireValue,
                groupe,
                id,
              );
              if (fiche != null) _ouvrir(fiche);
            },
      // Une revue sans rien a montrer ne s'ouvre pas (pilote, 24/12/2026).
      onRevue:
          anomaliesDuGroupe(
            anomalies:
                ref.watch(anomaliesGroupeProvider(groupe.id)).value ??
                const <AnomalieRevue>[],
            membres: membres.requireValue,
          ).isEmpty
          ? null
          : () => GoRouter.of(context).push(Routes.revuePour(groupe.id)),
    );
    // « Ressources recentes », trois au plus (planche 2). « Voir tout » n'est
    // pas pose : aucune destination enseignant ne liste encore les ressources
    // d'une Classe.
    final Widget ressources = BlocBibliotheque(
      emplacement: SlotBibliotheque(groupeId: groupe.id),
      titre: t.enseignant.ficheGroupe.ressourcesTitre,
      limite: 3,
      ecartAvant: Ecart.vSection,
    );
    // Rendue seulement quand le serveur (ou la demonstration) la fournit.
    final ProgressionCompacte? avancement = ref.watch(
      progressionGroupeProvider(groupe.id),
    );

    // Les cartes de la Classe, que l'enseignant touche pour les modifier (la
    // capacite vient de leur lecture, jamais du role). La prochaine seance,
    // quand elle est lue, devient l'echeance proposee.
    final Widget cartes = BlocCartesClasse(
      groupeId: groupe.id,
      prochaineSeance:
          _prochaineSeance(
            ref.watch(seancesEnseignantProvider).value,
            groupe.id,
          ) ??
          ref
              .watch(groupeProvider(groupe.id))
              .value
              ?.prochaineSeance
              ?.debutUtc
              .toLocal(),
    );

    final bool salleOuverte =
        ref.watch(
          horlogeGroupeProvider(
            groupe.id,
          ).select((AsyncValue<SessionClockVM> h) => h.value?.rejoindreOuvert),
        ) ??
        ref.watch(
          horlogeClasseLueProvider(
            groupe.id,
          ).select((AsyncValue<SessionClockVM?> h) => h.value?.rejoindreOuvert),
        ) ??
        false;
    final Widget? report = blocNouvellesDates(ref, groupeId: groupe.id);

    // La Classe, dans l'ordre de lecture : seance, preparation, cartes,
    // progression, ressources.
    final List<Widget> classe = <Widget>[
      // La salle ouverte passe devant tout le reste : « Rejoindre la salle »
      // reste a l'ecran d'un telephone.
      if (salleOuverte) ...<Widget>[seance, Ecart.vLg],
      // Les seances annulees qui tombent avant la prochaine seance, chacune
      // avec sa raison (la carte de seance lit l'horloge de la Classe, qui ne
      // rend jamais une seance annulee).
      SeancesAnnuleesClasse(groupeId: groupe.id, ecartApres: Ecart.vLg),
      // Une seance reportee se dit ici comme sur l'accueil, avec sa nouvelle date
      // a confirmer.
      if (report != null) ...<Widget>[report, if (!salleOuverte) Ecart.vLg],
      if (!salleOuverte) seance,
      preparation,
      // Les reglages rares sont derriere « Reglages de la classe » ; chacun
      // garde son contenu, sa capacite et ses regles (E-14).
      Ecart.vSection,
      GroupeReglages(
        lignes: <LigneRubrique>[
          LigneRubrique(
            cle: const ValueKey<String>('fiche-reglages-classe'),
            libelle: t.enseignant.ficheGroupe.reglagesClasse,
            legende: t.enseignant.ficheGroupe.reglagesClasseDetail,
            icone: AppIcons.reglages,
            valeur: _reglagesOuverts
                ? t.enseignant.ficheGroupe.reglagesReplier
                : t.enseignant.ficheGroupe.reglagesDeplier,
            onPress: () => setState(() => _reglagesOuverts = !_reglagesOuverts),
          ),
        ],
      ),
      if (_reglagesOuverts) ...<Widget>[
        // Les sourates recitees se valident ici, et « Pret pour le petit bilan ».
        SouratesAValiderClasse(
          groupeId: groupe.id,
          ecartAvant: Ecart.vSection,
          noms: <String, String>{
            for (final MembreSeance m in membres.requireValue)
              m.studentId: m.prenom ?? m.identifiantImmuable,
          },
        ),
        // Les sourates que l'enseignant a validees dans les 24 dernieres heures
        // se retirent ici aussi ; rien quand il n'y en a pas (le serveur en
        // decide, jamais le role).
        SouratesRetirablesClasse(
          groupeId: groupe.id,
          afficherSiVide: false,
          ecartAvant: Ecart.vSection,
          noms: <String, String>{
            for (final MembreSeance m in membres.requireValue)
              m.studentId: m.prenom ?? m.identifiantImmuable,
          },
        ),
        // Sans serveur, ni bloc de cartes ni son ecart.
        if (ref.watch(cartesClasseOuvertesProvider)) ...<Widget>[
          Ecart.vSection,
          cartes,
        ],
        // La pause programmee de la Classe (la capacite vient de la lecture du
        // reglage, jamais du role).
        Ecart.vSection,
        BlocPauseClasse(groupeId: groupe.id),
      ],
      // Le Retour eclair des eleves, agrege et anonyme, au-dessus du seuil du
      // serveur. Une lecture, aucune corvee.
      BlocTendanceFeedback(groupeId: groupe.id, ecartAvant: Ecart.vSection),
      if (avancement != null) ...<Widget>[
        Ecart.vSection,
        _ProgressionClasse(valeur: avancement),
      ],
      ressources,
      // Les emplacements des Communications (annonces de la Classe, entree des
      // Messages), vides tant que leurs voies ne les remplissent pas ; en fin
      // de section, l'ecart entre sections se pose avant eux, rendu seulement
      // quand ils rendent quelque chose.
      AnnoncesDeClasse(classeId: groupe.id, ecartAvant: Ecart.vSection),
      EntreeMessagesContexte(
        type: TypeObjetLie.classe,
        objetId: groupe.id,
        ecartAvant: Ecart.vSection,
      ),
    ];

    // Deux colonnes seulement quand la largeur utile divisee par le facteur de
    // texte atteint 840 ; en dessous, une colonne : la Classe puis les eleves.
    // Chaque colonne est un `FocusTraversalGroup`, le focus suit l'ordre de
    // lecture. Pas d'onglets, pas de troisieme zone.
    final Widget colonnes = LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints contraintes) {
        final double facteur = MediaQuery.textScalerOf(contexte).scale(1);
        final bool deuxColonnes =
            contraintes.maxWidth / facteur >= AppGabarit.seuilEtendu;
        _large = deuxColonnes;
        final EleveFiche? ouverte = deuxColonnes
            ? _fiche(membres.requireValue, groupe, _ouvert)
            : null;

        final Widget colonneClasse = FocusTraversalGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: classe,
          ),
        );
        final Widget colonneEleves = FocusTraversalGroup(child: eleves);

        if (!deuxColonnes) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              entete,
              Ecart.vSection,
              colonneClasse,
              Ecart.vSection,
              colonneEleves,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            entete,
            Ecart.vSection,
            _Rangee(
              debut: colonneClasse,
              fin: switch (ouverte) {
                null => colonneEleves,
                final EleveFiche e => FocusTraversalGroup(
                  child: PanneauFicheEleve(
                    key: ValueKey<String>('panneau-${e.membre.studentId}'),
                    eleve: e,
                    onFermer: _fermer,
                  ),
                ),
              },
            ),
          ],
        );
      },
    );
    // Sur ordinateur, la touche retour ferme d'abord le panneau de l'eleve, pas
    // la Classe. Hors routeur (une fiche montee seule), rien a ecouter.
    if (Router.maybeOf(context)?.backButtonDispatcher == null) return colonnes;
    return BackButtonListener(
      onBackButtonPressed: () async {
        if (_ouvert == null) return false;
        _fermer();
        return true;
      },
      child: colonnes,
    );
  }

  /// La vue de fiche d'un eleve de la Classe, ou nul s'il n'y est plus.
  EleveFiche? _fiche(
    List<MembreSeance> membres,
    GroupeEnseignant groupe,
    String? id,
  ) {
    if (id == null) return null;
    for (final MembreSeance m in membres) {
      if (m.studentId == id) {
        return EleveFiche(
          membre: m,
          classe: groupe.libelle,
          groupeId: groupe.id,
          // Une lecture en echec se dit « Non disponible » dans la fiche,
          // jamais « Non renseigne ».
          projection:
              ref.read(projectionElevesProvider(groupe.id))[id] ??
              (ref.read(projectionsEnEchecProvider(groupe.id))
                  ? const ProjectionEleve(lectureEchouee: true)
                  : null),
        );
      }
    }
    return null;
  }
}

/// Une rangee de deux colonnes (deux tiers, un tiers), separees de 24. Un groupe de focus.
class _Rangee extends StatelessWidget {
  const _Rangee({required this.debut, required this.fin});

  final Widget debut;
  final Widget fin;

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Maquette 1280 : la Classe sur deux tiers, les eleves sur un tiers.
          Expanded(flex: 2, child: debut),
          Ecart.hXxl,
          Expanded(child: fin),
        ],
      ),
    );
  }
}

/// La carte de la prochaine seance, vue par l'enseignant.
///
/// La **meme** `CarteSession` que l'eleve, avec `RoleEntree.enseignant` : a
/// l'ouverture, l'emplacement devient « Preparer l'entree », qui mene a la
/// preparation (le pre-vol de la salle), jamais directement dans la salle.
class _Seance extends ConsumerWidget {
  const _Seance({required this.groupe, this.onPreparer});

  /// La Classe telle que l'enseignant la lit (`mes_groupes_v`).
  final GroupeEnseignant groupe;
  final void Function(String sessionId)? onPreparer;

  String get groupeId => groupe.id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Lot salle 3 : la carte ne depend plus de `groupeProvider`. Celui-ci lit
    // `mes_groupes_famille_v`, qui ne rend une ligne qu'a l'eleve ou a son
    // foyer : pour l'enseignant, la carte disait « Aucune seance prevue »
    // pendant une seance en cours, sans jamais lire l'horloge. L'identite vient
    // de la fiche ; la seance, de l'horloge de la Classe (`horloge_classe`) ; «
    // Aucune seance prevue » seulement quand l'horloge ne rend rien.
    final GroupSummaryVM classe = GroupSummaryVM(
      groupeId: groupe.id,
      libelle: groupe.libelle,
      couleurJeton: const JetonCouleurGroupe(index: 0, codeStable: 'g00'),
      enseignant: const EnseignantVM(
        enseignantId: '',
        titre: null,
        nomAffichage: '',
      ),
      nombreMembres: groupe.nbMembres,
      seuilMax: groupe.seuilMax,
      typePublic: groupe.type == TypePublicGroupe.adulte
          ? TypePublicGroupeVM.adulte
          : TypePublicGroupeVM.enfant,
      genre: groupe.genre?.name,
      actif: true,
    );

    final AsyncValue<SessionClockVM> flux = ref.watch(
      horlogeGroupeProvider(groupeId),
    );
    final AsyncValue<SessionClockVM?> lue = ref.watch(
      horlogeClasseLueProvider(groupeId),
    );
    // Rien encore de lu, ni par le flux ni par la lecture ponctuelle.
    if (!flux.hasValue && !flux.hasError && !lue.hasValue && !lue.hasError) {
      return const SqueletteCarteSession();
    }
    // Un refus de l'horloge vivante ne se remplace pas par l'autre lecture.
    final bool refusee = lectureRefusee(flux);
    final SessionClockVM? tic = refusee
        ? null
        : flux.value ?? valeurGardee(lue);
    if (tic == null && (refusee || lue.hasError)) {
      // La seance n'a pas pu etre lue : la carte le dit, et n'offre qu'une
      // relecture. Le reste de la fiche reste lisible.
      return AppCard(
        dominante: true,
        child: EmptyState(
          // Le message, en style titre, dit seulement ce qui a echoue ; la
          // cause probable et quoi faire passent dans la ligne d'invitation.
          message: t.classe.entree.indisponibleCourt,
          invitation: t.classe.entree.indisponibleInvitation,
          icone: AppIcons.cours,
          registre: RegistreVide.actionnable,
          libelleAction: t.classe.entree.reessayer,
          onAction: () => ref
            ..invalidate(horlogeClasseLueProvider(groupeId))
            ..invalidate(horlogeGroupeProvider(groupeId)),
        ),
      );
    }
    final GroupSummaryVM identite = tic == null
        ? classe
        : classe.avecHorloge(tic);
    final GroupHomeVM espace = GroupHomeVM.pourRole(
      identite: identite,
      role: RoleEspaceGroupe.enseignant,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final String? sessionId =
        identite.horloge?.sessionId ?? identite.prochaineSeance?.sessionId;
    final void Function(String sessionId) preparer =
        onPreparer ?? _versPreparation(context, groupeId);

    final bool annulee = ref.watch(seanceAnnuleeProvider(groupeId));
    final bool lectureEchouee = flux.hasError && tic == null;
    int? numero;
    for (final SeanceEnseignant s
        in ref.watch(seancesEnseignantProvider).value ??
            const <SeanceEnseignant>[]) {
      if (sessionId != null && s.id == sessionId) numero = s.numero;
    }
    return CarteSession(
      numero: numero,
      espace: espace,
      // NAV-REFONTE 2c : la meme fonction pure, avec les entrees de la fiche
      // (dette ecrite : sa classe et son horloge ne viennent pas encore de
      // `entreeGroupeProvider`).
      emplacement: CarteSession.emplacementPour(
        espace: espace,
        horsLigne: horsLigne,
        annulee: annulee,
        lectureEchouee: lectureEchouee,
        seanceParServeur: true,
      ),
      horsLigne: horsLigne,
      annulee: annulee,
      lectureEchouee: lectureEchouee,
      onReessayer: () => ref
        ..invalidate(horsLigneProvider)
        ..invalidate(horlogeGroupeProvider(groupeId))
        ..invalidate(horlogeClasseLueProvider(groupeId)),
      // B2.2 bis (b) : seance connue, on entre sans appel serveur ; fenetre
      // ouverte sans seance lisible, le bouton reste et demande la seance au
      // concierge (`seance_a_rejoindre`), puis entre avec elle. Sans seance
      // rendue, ou refus, la phrase est dite sous le bouton.
      seanceParServeur: true,
      refusEntree: ref.watch(refusEntreeProvider)[groupeId],
      onRejoindre: horsLigne
          ? null
          : () => unawaited(
              rejoindreClasse(
                context,
                groupeId: groupeId,
                sessionId: sessionId,
                entrer: preparer,
              ),
            ),
    );
  }

  /// Le chemin vers la salle : on entre directement, camera et micro fermes,
  /// sans page de preparation. Le billet passe par `extra`, jamais par l'URL.
  static void Function(String) _versPreparation(
    BuildContext context,
    String groupeId,
  ) =>
      (String sessionId) => GoRouter.of(context).go(
        Routes.salle,
        extra: BilletSalle(
          sessionId: sessionId,
          emisA: DateTime.now(),
          // Lot salle 3 : entree directe, sans page de preparation.
          preparation: false,
          groupeId: groupeId,
          retour: cheminCourant(GoRouter.of(context)),
        ),
      );
}

/// Le debut de la prochaine seance prevue de la Classe [groupeId], ou `null`.
DateTime? _prochaineSeance(List<SeanceEnseignant>? seances, String groupeId) {
  final DateTime maintenant = DateTime.now();
  DateTime? retenue;
  for (final SeanceEnseignant s in seances ?? const <SeanceEnseignant>[]) {
    if (s.groupeId != groupeId ||
        s.statut != StatutSeance.planifiee ||
        !s.debut.isAfter(maintenant)) {
      continue;
    }
    if (retenue == null || s.debut.isBefore(retenue)) retenue = s.debut;
  }
  return retenue;
}

/// Le point de la seance [s] reste a ecrire.
bool _pointManque(SeanceEnseignant s, EtatsPoints points) =>
    switch (pointSelonStatut(points.pour(s.id, s.debut), s.statut)) {
      EtatPoint.aEcrire => true,
      EtatPoint.envoye || EtatPoint.inconnu => false,
      EtatPoint.sansPresent || EtatPoint.horsRegle => s.attendSonCahier,
    };

/// La derniere seance terminee de la Classe [groupeId], dont le point
/// reste a ecrire ([points]), comme le dit sa carte dans « Classes » ; sinon la
/// derniere terminee ; `null` sans seance de ce genre.
SeanceEnseignant? _derniereATransmettre(
  List<SeanceEnseignant>? seances,
  String groupeId,
  EtatsPoints points,
) {
  bool attendu(SeanceEnseignant s) => _pointManque(s, points);
  SeanceEnseignant? retenue;
  for (final SeanceEnseignant s in seances ?? const <SeanceEnseignant>[]) {
    if (s.groupeId != groupeId || s.aCreer) continue;
    // Seule une seance terminee a un cahier : jamais une seance a venir.
    final bool terminee =
        s.statut == StatutSeance.terminee ||
        s.statut == StatutSeance.eleveAbsent ||
        s.statut == StatutSeance.incidentTechnique;
    if (!terminee) continue;
    if (retenue == null ||
        (attendu(s) == attendu(retenue)
            ? s.fin.isAfter(retenue.fin)
            : attendu(s))) {
      retenue = s;
    }
  }
  return retenue;
}

/// La preparation de la prochaine seance : support prevu, position de
/// reprise, objectif. Aucun lien « Modifier » : aucune destination d'edition
/// n'existe encore. Sans seance a venir et sans rien a dire, le bloc ne prend
/// aucune place (il pose lui-meme son ecart au-dessus).
class _Preparation extends ConsumerWidget {
  const _Preparation({required this.groupeId});

  final String groupeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PreparationSeance? preparation = ref.watch(
      preparationSeanceProvider(groupeId),
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);

    // Le point de la derniere seance de la Classe.
    final EtatsPoints points =
        ref.watch(etatsPointsProvider).value ?? EtatsPoints.illisible;
    final SeanceEnseignant? derniere = _derniereATransmettre(
      ref.watch(seancesEnseignantProvider).value,
      groupeId,
      points,
    );
    // Tant que son etat n'est pas connu, la ligne se tait.
    final EtatPoint point = derniere == null
        ? EtatPoint.horsRegle
        : pointSelonStatut(
            points.pour(derniere.id, derniere.debut),
            derniere.statut,
          );
    final String? transmission = derniere == null || point == EtatPoint.inconnu
        ? null
        : _pointManque(derniere, points)
        // De quel cours : ce n'est pas toujours le dernier.
        ? LibellesGroupe.joindre(
            dateDeLAppareil(chezMoi(derniere.debut)),
            t.enseignant.ficheGroupe.pointAttendu,
          )
        : pointEnvoyeDe(ref, derniere.id, maintenant: DateTime.now());

    final List<(AppIcon, String, String?)> candidates =
        <(AppIcon, String, String?)>[
          (
            AppIcons.livreOuvert,
            t.enseignant.ficheGroupe.supportPrevu,
            preparation?.supportPrevu,
          ),
          (
            AppIcons.marqueur,
            t.enseignant.ficheGroupe.positionReprise,
            preparation?.positionReprise ??
                switch (preparation?.pageReprise) {
                  final int page => t.cahierC1.onReprendPage(page: page),
                  null => null,
                },
          ),
          (
            AppIcons.objectifs,
            t.enseignant.ficheGroupe.objectif,
            preparation?.objectif,
          ),
          (AppIcons.suivi, t.enseignant.ficheGroupe.pointTitre, transmission),
        ];
    // Le point s'ecrit d'ici ; envoye, il se relit et se corrige.
    final Map<AppIcon, VoidCallback> ouvertures = <AppIcon, VoidCallback>{
      if (derniere != null)
        AppIcons.suivi: () => unawaited(
          GoRouter.of(context).push<void>(Routes.pointSeancePour(derniere.id)),
        ),
    };
    final List<(AppIcon, String, String)> lignes = <(AppIcon, String, String)>[
      for (final (AppIcon icone, String libelle, String? valeur) in candidates)
        if (valeur != null && valeur.trim().isNotEmpty)
          (icone, libelle, valeur.trim()),
    ];
    if (lignes.isEmpty) {
      final AsyncValue<GroupSummaryVM?> classe = ref.watch(
        groupeProvider(groupeId),
      );
      if (classe.hasValue && classe.requireValue?.prochaineSeance == null) {
        return const SizedBox.shrink();
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vSection,
        SectionHeader(titre: t.enseignant.ficheGroupe.preparationTitre),
        Ecart.vSm,
        AppCard(
          child: lignes.isEmpty
              ? TexteSansCoupure(
                  t.enseignant.ficheGroupe.preparationVide,
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Maquette : une ligne par chose (icone, titre,
                    // precision) separees par un filet fin.
                    for (final (int i, (AppIcon, String, String) ligne)
                        in lignes.indexed) ...<Widget>[
                      if (i > 0) const FiletCarte(),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: SettingRow(
                          nue: true,
                          icon: ligne.$1,
                          title: ligne.$2,
                          description: ligne.$3,
                          onPress: ouvertures[ligne.$1],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Le bandeau teinte de l'identite de la Classe (maquette `classe.html`).
class _BandeauClasse extends StatelessWidget {
  const _BandeauClasse({required this.teinte, required this.child});

  final AppColorPair teinte;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Sombre : les teintes douces (fond 0,2 de luminosite au plus) tombent a
    // 1,0 a 1,4 : 1 du fond de la page et le bandeau disparait. Meme regle que
    // la carte de « Classes » : le bandeau repose sur la surface relevee
    // (teintee a moitie) et un filet de la teinte l'entoure sur ses quatre
    // cotes, jamais sur un seul. Clair : inchange.
    final AppPalette palette = AppPalette.of(context);
    final bool sombre = palette.estSombre;
    final Color fond = sombre
        ? Color.alphaBlend(
            teinte.background.withValues(alpha: 0.5),
            palette.surfaceRaised.background,
          )
        : teinte.background;
    final Widget bandeau = DecoratedBox(
      decoration: BoxDecoration(
        color: fond,
        borderRadius: AppRadius.arrondiMd,
        border: sombre ? Border.all(color: teinte.onBackground) : null,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.arrondiMd,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: child,
        ),
      ),
    );
    // Sur ordinateur, jamais un bandeau etire sur toute la largeur autour d'un
    // contenu tasse a gauche : il prend la largeur de son contenu.
    final double facteur = MediaQuery.textScalerOf(context).scale(1);
    final bool large =
        MediaQuery.sizeOf(context).width / facteur >= AppGabarit.seuilEtendu;
    return large
        ? Align(
            alignment: AlignmentDirectional.centerStart,
            child: IntrinsicWidth(child: bandeau),
          )
        : bandeau;
  }
}

/// L'identite de la Classe, la **meme** que chez l'eleve.
///
/// `IdentiteGroupe` partage : le nom de la Classe en titre, le cours et le
/// niveau, l'enseignant, puis la capacite en petite `StatusPill` (« 3 eleves
/// sur 6 places »). Le rendez-vous hebdomadaire tient sur une ligne discrete.
/// Aucune tuile « places libres » pleine largeur.
///
/// Tant que le resume de la Classe n'est pas lu, ou s'il ne peut pas l'etre, le
/// nom, l'horaire et la capacite se lisent sur `mes_groupes_v`, dans le meme
/// ordre et la meme forme.
class _EnteteGroupe extends ConsumerWidget {
  const _EnteteGroupe({required this.groupe});

  final GroupeEnseignant groupe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Une seule visio commune par semaine depuis le pivot : le creneau du
    // groupe EST l'heure du cours. L'heure de la personne d'abord, « Heure de
    // La Mecque » en second ; jamais l'heure enregistree de la classe, brute.
    final CleCreneau cle = (
      jour: groupe.creneau.jour,
      heure: groupe.creneau.heure,
      fuseau: groupe.creneau.fuseau,
    );
    // Une classe a 18:30 se lit a 18:30.
    final int minute = groupe.creneau.minute;
    final ({String jour, String heure}) parties = partiesDuCreneau(
      creneauLu(
        fuseauxDesCreneaux(ref, <String>[groupe.creneau.fuseau]),
        cle,
        minute: minute,
      ),
      cle,
      minute: minute,
    );
    final String horaire = t.enseignant.ficheGroupe.creneauHebdo(
      jour: parties.jour,
      heure: parties.heure,
    );
    // Enfants ou Adultes : une information pedagogique, sur la ligne de
    // contexte discrete. Cles existantes, aucune jumelle.
    final String typePublic =
        libellePublicClasse(groupe.type, groupe.genre) ?? '';
    final GroupSummaryVM? resume = ref.watch(groupeProvider(groupe.id)).value;
    if (resume != null) {
      // Initiales en repli, jamais de pastille « Photo a fournir » ici :
      // l'enseignant lit sa Classe, pas son dossier.
      return IdentiteGroupe(
        groupe: resume,
        repliInitiales: true,
        ligneDiscrete: horaire,
        typePublic: typePublic,
      );
    }

    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            groupe.libelle,
            style: textes.headlineSmall ?? const TextStyle(),
          ),
          Ecart.vXs,
          Text(
            typePublic,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
          Ecart.vXs,
          Text(
            horaire,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
          // Le seuil affiche est celui du groupe, jamais un chiffre calcule
          // ici : cinq enfants, six adultes, et c'est la base qui le tient.
          // COUPE-MOTS-3b : jamais « élèves sur 6 places 3 » en arabe.
          StatusPill(
            libelle: isolerSiAutreSens(
              LibellesGroupe.capacitePhrase(
                membres: groupe.nbMembres,
                seuil: groupe.seuilMax,
              ),
              Directionality.of(context),
            ),
            ton: groupe.complet ? TonEtat.avertissement : TonEtat.neutre,
          ),
        ],
      ),
    );
  }
}

/// L'offre de remplacement de la Classe [groupeId] que l'enseignant connecte
/// lit, ou nulle. Celle qu'il assure d'abord (la plus proche), puis celle ou il
/// est retenu, puis celle qu'on lui propose, puis celle qui se prepare. Une
/// seance prise par un collegue n'ouvre rien : la Classe n'est pas la sienne.
OffreCommune? offreRemplacementDeLaClasse(
  List<OffreCommune> offres,
  String groupeId,
) {
  const List<EtatOffreCommune> ordre = <EtatOffreCommune>[
    EtatOffreCommune.priseParMoi,
    EtatOffreCommune.pretParMoi,
    EtatOffreCommune.ouverte,
    EtatOffreCommune.preparation,
  ];
  for (final EtatOffreCommune etat in ordre) {
    OffreCommune? retenue;
    for (final OffreCommune o in offres) {
      if (o.etat != etat || o.offre.groupeId != groupeId) continue;
      if (retenue == null || o.offre.debut.isBefore(retenue.offre.debut)) {
        retenue = o;
      }
    }
    if (retenue != null) return retenue;
  }
  return null;
}

/// « Voir la classe » ne dit plus au remplacant « Cette classe n'est pas l'une
/// des votres ». La fiche montre la seance qu'il assure, avec les eleves que le
/// serveur lui ouvre (`mon_groupe_detail`, migration 20261220300000), ou celle
/// qu'on lui propose, avec seulement ce que montre sa carte (Classe, date,
/// heure, duree, effectif). La phrase dit la verite de l'objet ; le geste reste
/// dans Remplacements, jamais ici. Sans offre lue pour cette Classe, l'etat
/// d'avant.
class _VueRemplacant extends ConsumerWidget {
  const _VueRemplacant({required this.groupeId, required this.membres});

  final String groupeId;

  /// Les eleves rendus par le serveur ; vides tant que la seance n'est pas a
  /// l'enseignant (le serveur ne les ouvre qu'au remplacant retenu).
  final List<MembreSeance> membres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<OffreCommune>> offres = ref.watch(
      offresCommunesProvider,
    );
    if (offres.hasError && !offres.hasValue) {
      return EmptyState(
        key: const ValueKey<String>('fiche-remplacant-erreur'),
        message: t.enseignant.ficheGroupe.erreur,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: () => ref.invalidate(offresCommunesProvider),
      );
    }
    if (!offres.hasValue) {
      return Semantics(
        label: t.enseignant.ficheGroupe.remplacant.chargement,
        child: const ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Skeleton.tuileBento(hauteur: 140),
              Ecart.vXl,
              Skeleton.liste(lignes: 3),
            ],
          ),
        ),
      );
    }
    final OffreCommune? trouvee = offreRemplacementDeLaClasse(
      offres.requireValue,
      groupeId,
    );
    if (trouvee == null) {
      // Un groupe cloture ou celui d'un collegue : un etat subi.
      return EmptyState(
        key: const ValueKey<String>('fiche-introuvable'),
        message: t.enseignant.ficheGroupe.introuvable,
        invitation: t.enseignant.ficheGroupe.introuvableDetail,
        icone: AppIcons.rienAAfficher,
        registre: RegistreVide.subi,
      );
    }
    final OffreRemplacement offre = trouvee.offre;
    final bool assuree = trouvee.etat == EtatOffreCommune.priseParMoi;
    final String phrase = switch (trouvee.etat) {
      EtatOffreCommune.priseParMoi =>
        t.enseignant.ficheGroupe.remplacant.confirme,
      EtatOffreCommune.pretParMoi => t.enseignant.remplacements.pretPhrase,
      EtatOffreCommune.preparation =>
        t.enseignant.remplacements.preparationPhrase,
      _ => t.enseignant.ficheGroupe.remplacant.proposee,
    };
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);

    final Widget entete = _BandeauClasse(
      teinte: teinteClasse(palette, groupeId),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Semantics(
              header: true,
              child: TexteSansCoupure(
                offre.classeDistincte,
                style: textes.headlineSmall ?? const TextStyle(),
              ),
            ),
            Ecart.vSm,
            StatusPill(
              libelle: t.enseignant.classes.remplacement,
              ton: TonEtat.accent,
            ),
          ],
        ),
      ),
    );
    final Widget seance = Column(
      key: ValueKey<String>('fiche-remplacant-${offre.seanceId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          phrase,
          key: const ValueKey<String>('fiche-remplacant-phrase'),
          style: palette.inkStrong.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        Ecart.vLg,
        PanneauOffreRemplacement(
          offre: offre,
          date: dateLisible(offre.debut),
          heureLocale: true,
          avecClasse: false,
        ),
        if (!assuree) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: const ValueKey<String>('fiche-remplacant-repondre'),
              libelle: t.enseignant.ficheGroupe.remplacant.repondre,
              alignerEnDebut: true,
              onPress: () => unawaited(
                GoRouter.of(context).push<void>(Routes.enseignantRemplacements),
              ),
            ),
          ),
        ],
      ],
    );
    // Les eleves, seulement pour la seance qu'il assure : la ligne ne s'ouvre
    // pas (la fiche d'un eleve reste a son enseignant) et la revue n'est pas
    // proposee.
    final Widget? eleves = assuree
        ? _Membres(
            membres: membres,
            projections: const <String, ProjectionEleve>{},
          )
        : null;
    return LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints contraintes) {
        final double facteur = MediaQuery.textScalerOf(contexte).scale(1);
        final bool deuxColonnes =
            contraintes.maxWidth / facteur >= AppGabarit.seuilEtendu;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            entete,
            Ecart.vSection,
            if (deuxColonnes)
              _Rangee(
                debut: FocusTraversalGroup(child: seance),
                fin: FocusTraversalGroup(
                  child: eleves ?? const SizedBox.shrink(),
                ),
              )
            else ...<Widget>[
              seance,
              if (eleves != null) ...<Widget>[Ecart.vSection, eleves],
            ],
          ],
        );
      },
    );
  }
}

/// La section « Eleves », ou le fait qu'il n'y en ait aucun.
class _Membres extends StatelessWidget {
  const _Membres({
    required this.membres,
    required this.projections,
    this.absences = const <String, AbsenceDansLaClasse>{},
    this.onRevue,
    this.onOuvrirEleve,
    this.noeud,
  });

  final List<MembreSeance> membres;
  final Map<String, ProjectionEleve> projections;

  /// Les absences annoncees, par eleve.
  final Map<String, AbsenceDansLaClasse> absences;

  /// « Ouvrir la revue de la classe » ; nul chez le remplacant (H23), qui
  /// n'a que la seance qu'il assure.
  final VoidCallback? onRevue;
  final void Function(String studentId)? onOuvrirEleve;

  /// Le noeud de focus de la ligne d'un eleve.
  final FocusNode Function(String studentId)? noeud;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          titre: t.enseignant.ficheGroupe.elevesTitre,
          compteur: membres.length,
        ),
        Ecart.vSm,
        if (membres.isEmpty)
          EmptyState(
            message: t.enseignant.ficheGroupe.aucunMembre,
            invitation: t.enseignant.ficheGroupe.aucunMembreDetail,
            icone: AppIcons.rienAAfficher,
            // Un etat subi : c'est l'administration qui compose les groupes,
            // l'enseignant ne peut pas y remedier. Aucun bouton, donc.
            registre: RegistreVide.subi,
          )
        else
          // Une seule surface groupee, une ligne par eleve, jamais une carte
          // par eleve.
          GroupeReglages(
            lignes: <LigneRubrique>[
              for (final MembreSeance membre in membres)
                _ligneMembre(
                  membre,
                  projections[membre.studentId],
                  absences[membre.studentId],
                  onOuvrirEleve,
                  noeud?.call(membre.studentId),
                  Directionality.of(context),
                ),
            ],
          ),
        if (onRevue case final VoidCallback revue) ...<Widget>[
          Ecart.vSm,
          // Au bord de fin, sous la carte : un lien, pas une action
          // principale.
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IntrinsicWidth(
              child: ActionPrincipale(
                libelle: t.enseignant.ficheGroupe.revue,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: false,
                onPress: revue,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// « Absent, prévenu jusqu'au 3 janvier 2027 », « … le 5 janvier 2027 ».
String phraseAbsenceEleve(AbsenceDansLaClasse a) => a.enCours
    ? t.absenceEleve.jusquau(jour: jourEnMots(a.au))
    : a.du == a.au
    ? t.absenceEleve.leJour(jour: jourEnMots(a.du))
    : t.absenceEleve.duAu(du: jourEnMots(a.du), au: jourEnMots(a.au));

/// Un eleve, une ligne : sa photo (`PhotoEleve`, initiales en repli ; E5,
/// K-44), son prenom en titre, puis une seule ligne secondaire « niveau ·
/// reprise ». Aucun indicateur par eleve. En texte neutre : rien de ce que R15
/// interdit, le modele n'en porte pas.
///
/// L'identifiant immuable reste lisible, discret, en fin de ligne.
///
/// Avec [onOuvrirEleve], **toute la ligne** est une seule cible, lue d'un bloc,
/// sans icone d'action concurrente (UX_REVIEW_04 n° 9 d). Sans lui, la ligne ne
/// se presse pas (`MergeSemantics`).
LigneRubrique _ligneMembre(
  MembreSeance membre,
  ProjectionEleve? projection,
  AbsenceDansLaClasse? absence,
  void Function(String studentId)? onOuvrirEleve,
  FocusNode? focusNode,
  TextDirection sens,
) {
  final String? niveau = membre.niveau?.trim();
  final String? page = projection?.pageReprise?.trim();
  // Une seule ligne secondaire : le dernier point reste dans la fiche eleve,
  // qu'une pression sur la ligne ouvre. Chaque segment ecrit dans l'autre sens
  // que l'interface (« Niveau 1 » en arabe), et la page dans l'autre sens que
  // sa phrase (« الاستئناف: Page 24 »), est isole : le separateur suit le sens
  // de l'interface et rien ne se melange. Ordre des segments : celui de
  // l'interface, niveau d'abord.
  final String legende = <String>[
    // L'absence annoncee d'abord : elle dit qui ne sera pas la.
    if (absence != null) phraseAbsenceEleve(absence),
    if (niveau != null && niveau.isNotEmpty) isolerSiAutreSens(niveau, sens),
    if (page != null && page.isNotEmpty)
      isolerSiAutreSens(
        phraseAvecValeur(
          (String p) => t.enseignant.ficheGroupe.repriseEleve(page: p),
          page,
        ),
        sens,
      ),
  ].join(' · ');

  return LigneRubrique(
    // `libelle` rend le prenom, ou l'identifiant immuable quand la base l'a
    // masque en observation.
    libelle: membre.libelle,
    // La photo de l'eleve, visible de son enseignant. La ligne est lue par le
    // prenom.
    meneur: ExcludeSemantics(
      child: PhotoEleve(
        prenom: membre.libelle,
        cleAvatar: projection?.cleAvatar,
        personneId: membre.studentId,
        diametre: AppAvatar.petit,
      ),
    ),
    // L'identifiant immuable reste lisible, discret, en fin de ligne.
    valeur: membre.identifiantImmuable == membre.libelle
        ? null
        : membre.identifiantImmuable,
    legende: legende.isEmpty ? null : legende,
    onPress: onOuvrirEleve == null
        ? null
        : () => onOuvrirEleve(membre.studentId),
    focusNode: focusNode,
  );
}

/// « Progression de la Classe » en une ligne : l'etape commune et sa valeur
/// ecrites, puis la barre, en un seul noeud (UX_REVIEW_04 n° 9 b). Une barre,
/// jamais un anneau.
///
/// Le texte a la moitie de la ligne, la barre l'autre. Quand le mot le plus
/// long du texte n'y tient pas (« Chapit / re 1 » a 320 px, texte x2, Interface
/// guidee), la barre passe dessous et le texte prend toute la ligne : il passe
/// a la ligne entre les mots, jamais dans un mot.
class _ProgressionClasse extends StatelessWidget {
  const _ProgressionClasse({required this.valeur});

  final ProgressionCompacte valeur;

  @override
  Widget build(BuildContext context) {
    final String texte = t.classe.entree.progressionValeur(
      chapitre: valeur.chapitre,
      pourcentage: (valeur.fraction * 100).round(),
    );
    // COUPE-MOTS-3b : une etape ecrite dans l'autre sens que l'interface
    // (« Chapitre 1 · 60 % » en arabe) est isolee a l'affichage : elle ne se
    // lit plus « % 1 · 60 ». Le lecteur d'ecran lit le texte nu.
    final String affiche = isolerSiAutreSens(texte, Directionality.of(context));
    final TextStyle? style = Theme.of(context).textTheme.titleSmall;
    // Maquette : une carte, l'etape ecrite puis la barre sur toute la largeur.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: t.enseignant.ficheGroupe.progressionTitre),
        Ecart.vSm,
        AppCard(
          child: Semantics(
            label: texte,
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TexteSansCoupure(affiche, style: style),
                  Ecart.vSm,
                  // Piste visible : le fond de la page, distinct de la carte
                  // en clair comme en sombre.
                  LinearProgressIndicator(
                    value: valeur.fraction,
                    backgroundColor: AppPalette.of(context)
                        .surfaceCanvas
                        .background,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
