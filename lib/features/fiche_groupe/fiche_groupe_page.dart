import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/communications/modeles_communication.dart';
import '../../core/domain/enums.dart' show StatutSeance;
import '../../core/enseignant/absence_remplacement.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/port_remplacements.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/fraicheur/classe_disparue.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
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
import '../journee/journee_page.dart' show dateLisible;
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

/// `ENS-07` : la fiche d'un groupe, telle que son enseignant la lit.
///
/// **Une pose, jamais une destination.** Elle s'ouvre depuis la Journee, par la
/// carte de seance, et vit donc hors de la coquille de navigation : elle porte
/// pour cela un chemin de sortie visible, en tete de page. L'enseignant a trois
/// destinations, et il atteint un groupe par le cours qu'il donne, pas par un
/// annuaire.
///
/// **Une fiche se lit, elle ne s'edite pas.** Aucune action principale : c'est
/// l'administration qui compose les groupes (`ADM-09`), et un bouton
/// « ajouter » ici serait une promesse que la base refuserait --
/// `groupe_membre_ajouter` est bornee a `app_role() = 'admin'`.
///
/// **Aucun nom de famille, aucun courriel, aucun telephone.** La garantie n'est
/// pas dans cet ecran mais dans le modele qu'il lit : [MembreSeance] n'a aucun
/// champ de nom de famille, il n'y a donc rien a oublier de masquer.
/// `MembreGroupe` (`core/admin/service_groupes.dart`) en porte un, parce que
/// l'administration en a le droit : il n'est pas employe ici (ADR-008).
///
/// Le `niveau` affiche vient de `student_profiles.level`, **un texte libre**.
/// Ce n'est pas le niveau institutionnel du programme, qui vit dans
/// `progression_historique` : le libelle dit « niveau indique », et jamais
/// « niveau du programme » (en-tete de `0021`).
///
/// **CL-4.4 : l'Espace Classe enseignant (CLS-ENS-01 et 02).** La fiche porte
/// desormais, dans cet ordre : l'identite de la Classe, la carte de seance
/// (`CarteSession` partagee avec l'eleve, « Preparer l'entree »), la
/// preparation de la prochaine seance, les eleves, les supports recents. Sans
/// onglets. Le seul bouton principal est celui de la carte de seance.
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

  /// **Le point d'entree unique vers la fiche eleve (`ENS-11`, etape EN-4).**
  /// Avec lui, toute la ligne d'un eleve se presse et le transmet avec son
  /// `studentId`. Sans lui, la ligne ne se presse pas et ne porte aucun
  /// chevron : rien ne promet un ecran qui n'existe pas encore.
  final void Function(String studentId)? onOuvrirEleve;

  /// Le point d'entree du routeur et de la demonstration (EN-4) : avec lui,
  /// toute la ligne d'un eleve ouvre sa fiche (ENS-11), que l'Espace Classe
  /// ouvre lui-meme parce qu'il detient la projection de l'eleve. Il n'a rien
  /// d'autre a faire.
  static void ficheEleve(String studentId) {}

  /// Ce que fait « Preparer l'entree ». Par defaut, le chemin existant vers la
  /// preparation : `/salle` avec son billet, qui ouvre d'abord le pre-vol
  /// complet de l'enseignant. La demonstration le remplace.
  final void Function(String sessionId)? onPreparer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Pas de titre d'ecran (CL-4.4b) : comme chez l'eleve, le nom de la
    // Classe EST le titre, porte par `IdentiteGroupe`. Le chemin de sortie,
    // visible et en haut, au bord de debut : cet ecran n'a pas de barre de
    // navigation pour le porter.
    return PageShell(
      entete: const SortieEspaceClasse(),
      child: _Corps(
        groupeId: groupeId,
        onPreparer: onPreparer,
        onOuvrirEleve: onOuvrirEleve,
      ),
    );
  }
}

/// Le retour vers la Journee, au bord de debut (contrat B). La revue de la
/// Classe le reprend tel quel (EN-RC).
class SortieEspaceClasse extends StatelessWidget {
  /// Cree le retour.
  const SortieEspaceClasse({super.key});

  @override
  Widget build(BuildContext context) {
    return _EnDebut(
      child: ActionPrincipale(
        // Libelle neutre : la fiche s'ouvre depuis Mes classes comme depuis
        // Aujourd'hui, et le retour ramene la ou l'on etait (R1).
        libelle: t.commun.retour,
        niveau: NiveauAction.tertiaire,
        pleineLargeur: false,
        // `pop` quand la pile le permet ; sinon `go` vers la Journee : la
        // fiche peut avoir ete ouverte par une adresse, et une sortie qui ne
        // fonctionne que sur une pile existante laisserait l'enseignant
        // enferme.
        onPress: () => retourBureau(context, repli: Routes.enseignantJournee),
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
  /// L'eleve dont la fiche occupe la colonne des eleves, sur bureau (EN-4).
  String? _ouvert;

  /// L11 : « Reglages de la classe » (pause programmee, cartes, sourates a
  /// retirer) : les reglages rares sont replies derriere une seule ligne.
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

  /// ENS-11 : toute la ligne d'un eleve ouvre sa fiche, feuille sous 840,
  /// panneau au-dessus. Le rappel `onOuvrirEleve` est ensuite prevenu.
  void _ouvrir(EleveFiche eleve) {
    if (_large) {
      setState(() => _ouvert = eleve.membre.studentId);
    } else {
      ouvrirFicheEleve(context, eleve);
    }
    widget.onOuvrirEleve?.call(eleve.membre.studentId);
  }

  @override
  Widget build(BuildContext context) {
    final String groupeId = widget.groupeId;
    final void Function(String sessionId)? onPreparer = widget.onPreparer;
    final void Function(String studentId)? onOuvrirEleve = widget.onOuvrirEleve;
    // Ligne 7 (27/10/2026) : la classe etait dans mes classes, la relecture
    // (veille de fraicheur) ne l'y trouve plus : « Cette classe n'existe
    // plus. », retour a la Journee.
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

    if (groupes.hasError || membres.hasError) {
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
      // absence ici n'est pas une erreur de lecture. H23 (18/12/2026) : c'est
      // peut-etre la Classe d'une seance qu'il remplace, ou qu'on lui propose ;
      // sinon un groupe cloture ou celui d'un collegue.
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
      onRevue: () => GoRouter.of(context).push(Routes.revuePour(groupe.id)),
    );
    // EN-3 : « Ressources recentes », trois au plus (planche 2). « Voir tout »
    // n'est pas pose : aucune destination enseignant ne liste encore les
    // ressources d'une Classe.
    final Widget ressources = BlocBibliotheque(
      emplacement: SlotBibliotheque(groupeId: groupe.id),
      titre: t.enseignant.ficheGroupe.ressourcesTitre,
      limite: 3,
    );
    // Rendue seulement quand le serveur (ou la demonstration) la fournit.
    final ProgressionCompacte? avancement = ref.watch(
      progressionGroupeProvider(groupe.id),
    );

    // CARTES-PERSO-1 : les cartes de la Classe, que l'enseignant touche pour
    // les modifier (la capacite vient de leur lecture, jamais du role). La
    // prochaine seance, quand elle est lue, devient l'echeance proposee.
    final Widget cartes = BlocCartesClasse(
      groupeId: groupe.id,
      prochaineSeance: ref
          .watch(groupeProvider(groupe.id))
          .value
          ?.prochaineSeance
          ?.debutUtc
          .toLocal(),
    );

    // La Classe, dans l'ordre de lecture : seance, preparation, cartes,
    // progression, ressources.
    final List<Widget> classe = <Widget>[
      // H26 (18/12/2026) : les seances annulees qui tombent avant la
      // prochaine seance, chacune avec sa raison (la carte de seance lit
      // l'horloge de la Classe, qui ne rend jamais une seance annulee).
      SeancesAnnuleesClasse(groupeId: groupe.id, ecartApres: Ecart.vLg),
      seance,
      Ecart.vSection,
      preparation,
      // L11 (maquette `enseignant/classe.html`, `LOTS-MAQUETTES` L11) : les
      // reglages rares sont derriere « Reglages de la classe » ; chacun garde
      // son contenu, sa capacite et ses regles (E-14).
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
        // CORRIGER-SOURATE-DIRECTION : les sourates que l'enseignant a validees
        // dans les 24 dernieres heures se retirent ici aussi ; rien quand il n'y
        // en a pas (le serveur en decide, jamais le role).
        SouratesRetirablesClasse(
          groupeId: groupe.id,
          afficherSiVide: false,
          ecartAvant: Ecart.vSection,
          noms: <String, String>{
            for (final MembreSeance m in membres.requireValue)
              m.studentId: m.prenom ?? m.identifiantImmuable,
          },
        ),
        // PORTS-CARTES-CLASSE : sans serveur, ni bloc de cartes ni son ecart.
        if (ref.watch(cartesClasseOuvertesProvider)) ...<Widget>[
          Ecart.vSection,
          cartes,
        ],
        // LIVE-PAUSE-01 : la pause programmee de la Classe (la capacite vient de
        // la lecture du reglage, jamais du role).
        Ecart.vSection,
        BlocPauseClasse(groupeId: groupe.id),
      ],
      // NON-BRANCHE-LIVRAISON 5 : le Retour eclair des eleves, agrege et
      // anonyme, au-dessus du seuil du serveur. Une lecture, aucune corvee.
      BlocTendanceFeedback(groupeId: groupe.id, ecartAvant: Ecart.vSection),
      if (avancement != null) ...<Widget>[
        Ecart.vSection,
        _ProgressionClasse(valeur: avancement),
      ],
      Ecart.vSection,
      ressources,
      // COM-F : les emplacements des Communications (annonces de la Classe,
      // entree des Messages), vides tant que leurs voies ne les remplissent
      // pas ; en fin de section, l'ecart entre sections se pose avant eux,
      // rendu seulement quand ils rendent quelque chose.
      AnnoncesDeClasse(classeId: groupe.id, ecartAvant: Ecart.vSection),
      EntreeMessagesContexte(
        type: TypeObjetLie.classe,
        objetId: groupe.id,
        ecartAvant: Ecart.vSection,
      ),
    ];

    // [RESPONSIVE] EN-3 (planche 2, rectification 5) : sur bureau, deux
    // colonnes, la Classe au debut et les eleves a la fin. Deux colonnes
    // seulement quand la largeur utile divisee par le facteur de texte
    // atteint 840 ; en dessous, une colonne : la Classe puis les eleves.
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
    // NAV-FAMILLE-ENSEIGNANT (contrat de navigation §4) : sur ordinateur, la
    // touche retour ferme d'abord le panneau de l'eleve, pas la Classe. Hors
    // routeur (une fiche montee seule), rien a ecouter.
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

/// Pose une action au bord de debut, a sa largeur naturelle.
///
/// `IntrinsicWidth` : sans lui, `ActionPrincipale` s'etirerait sur toute la
/// largeur et centrerait son libelle. Borne par la largeur disponible, le
/// libelle passe a la ligne a 200 % au lieu de deborder.
class _EnDebut extends StatelessWidget {
  const _EnDebut({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: IntrinsicWidth(child: child),
    );
  }
}

/// La carte de la prochaine seance, vue par l'enseignant (CLS-ENS-01, 02).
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
    // Lot salle 3 (pilote, 25/10/2026, test K4 du directeur) : la carte ne
    // depend plus de `groupeProvider`. Celui-ci lit `mes_groupes_famille_v`,
    // qui ne rend une ligne qu'a l'eleve ou a son foyer : pour l'enseignant,
    // la carte disait « Aucune seance prevue » pendant une seance en cours,
    // sans jamais lire l'horloge. L'identite vient de la fiche ; la seance,
    // de l'horloge de la Classe (`horloge_classe`) ; « Aucune seance prevue »
    // seulement quand l'horloge ne rend rien.
    final GroupSummaryVM classe = GroupSummaryVM(
      groupeId: groupe.id,
      libelle: groupe.libelle,
      couleurJeton: const JetonCouleurGroupe(index: 0, codeStable: 'g00'),
      enseignant: const EnseignantVM(
        enseignantId: '',
        titre: TitreEnseignant.sayyid,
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
    final SessionClockVM? tic = flux.value ?? lue.value;
    if (tic == null && lue.hasError) {
      // La seance n'a pas pu etre lue : la carte le dit, et n'offre qu'une
      // relecture. Le reste de la fiche reste lisible.
      return AppCard(
        dominante: true,
        child: EmptyState(
          // FINITIONS-CORR2-1 : le message, en style titre, dit seulement ce
          // qui a echoue ; la cause probable et quoi faire passent dans la
          // ligne d'invitation.
          message: t.classe.entree.indisponibleCourt,
          invitation: t.classe.entree.indisponibleInvitation,
          icone: AppIcons.cours,
          // EA-HL-DOUBLE-1f : « Reessayez dans un instant » a son bouton.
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
    // P6-SEANCE-NUMERO : le rang de la seance, lu sur les seances de
    // l'enseignant (calcule par le serveur) ; rien tant qu'il n'est pas rendu.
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

  /// Le chemin vers la salle : on entre directement (lot salle 3, pilote,
  /// 25/10/2026), camera et micro fermes, sans page de preparation. Le billet passe par `extra`, jamais par l'URL (ADR-005).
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

/// SALLE-1D (F04) : la derniere seance terminee de la Classe [groupeId], dont
/// le cahier est depose, couvert par la semaine ou attendu ; `null` sans seance de ce genre.
SeanceEnseignant? _derniereATransmettre(
  List<SeanceEnseignant>? seances,
  String groupeId,
) {
  SeanceEnseignant? retenue;
  for (final SeanceEnseignant s in seances ?? const <SeanceEnseignant>[]) {
    if (s.groupeId != groupeId || s.aCreer) continue;
    // Seule une seance terminee a un cahier : jamais une seance a venir.
    final bool terminee =
        s.statut == StatutSeance.terminee ||
        s.statut == StatutSeance.eleveAbsent ||
        s.statut == StatutSeance.incidentTechnique;
    if (!terminee) continue;
    if (retenue == null || s.fin.isAfter(retenue.fin)) retenue = s;
  }
  return retenue;
}

/// La preparation de la prochaine seance : support prevu, position de
/// reprise, objectif. Aucun lien « Modifier » : aucune destination d'edition
/// n'existe encore.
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

    // SALLE-1D (F04) : la transmission de la derniere seance de la Classe,
    // lue sur les seances de l'enseignant (le serveur dit si son cahier est
    // depose) ; « En attente d'envoi » tant qu'il reste sur cet appareil.
    final SeanceEnseignant? derniere = _derniereATransmettre(
      ref.watch(seancesEnseignantProvider).value,
      groupeId,
    );
    final String? transmission = derniere == null
        ? null
        : derniere.attendSonCahier
        ? t.enseignant.ficheGroupe.cahierAttendu
        : t.enseignant.ficheGroupe.cahierEnvoye;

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
          (AppIcons.cahier, t.enseignant.ficheGroupe.cahierTitre, transmission),
        ];
    final List<(AppIcon, String, String)> lignes = <(AppIcon, String, String)>[
      for (final (AppIcon icone, String libelle, String? valeur) in candidates)
        if (valeur != null && valeur.trim().isNotEmpty)
          (icone, libelle, valeur.trim()),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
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

/// L'identite de la Classe, la **meme** que chez l'eleve (CL-4.4b).
///
/// `IdentiteGroupe` partage : le nom de la Classe en titre, le cours et le
/// niveau, l'enseignant, puis la capacite en petite `StatusPill`
/// (« 3 eleves sur 6 places »). Le rendez-vous hebdomadaire tient sur une
/// ligne discrete. Aucune tuile « places libres » pleine largeur.
///
/// Tant que le resume de la Classe n'est pas lu, ou s'il ne peut pas l'etre,
/// le nom, l'horaire et la capacite se lisent sur `mes_groupes_v`, dans le
/// meme ordre et la meme forme.
class _EnteteGroupe extends ConsumerWidget {
  const _EnteteGroupe({required this.groupe});

  final GroupeEnseignant groupe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Une seule visio commune par semaine depuis le pivot : le creneau du
    // groupe EST l'heure du cours.
    // HORLOGE-ET-LIEU (B1) : l'heure de la personne d'abord, « Heure de La
    // Mecque » en second ; jamais l'heure enregistree de la classe, brute.
    final CleCreneau cle = (
      jour: groupe.creneau.jour,
      heure: groupe.creneau.heure,
      fuseau: groupe.creneau.fuseau,
    );
    // HORAIRES-MINUTES (04/12/2026) : une classe a 18:30 se lit a 18:30.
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
    // contexte discrete (revue CL-4.R, m7). Cles existantes, aucune jumelle.
    // P6-AGE-GENRE-CLASSE : le genre de la classe y rejoint le public
    // (« Filles », « Enfants · Mixte »).
    final String typePublic =
        libellePublicClasse(groupe.type, groupe.genre) ?? '';
    final GroupSummaryVM? resume = ref.watch(groupeProvider(groupe.id)).value;
    if (resume != null) {
      // Initiales en repli, jamais de pastille « Photo a fournir » ici :
      // l'enseignant lit sa Classe, pas son dossier (CL-4.4).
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

/// H23 (18/12/2026) : l'offre de remplacement de la Classe [groupeId] que
/// l'enseignant connecte lit, ou nulle. Celle qu'il assure d'abord (la plus
/// proche), puis celle ou il est retenu, puis celle qu'on lui propose, puis
/// celle qui se prepare. Une seance prise par un collegue n'ouvre rien : la
/// Classe n'est pas la sienne.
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

/// H23 (18/12/2026, plainte du directeur) : « Voir la classe » ne dit plus au
/// remplacant « Cette classe n'est pas l'une des votres ». La fiche montre la
/// seance qu'il assure, avec les eleves que le serveur lui ouvre
/// (`mon_groupe_detail`, migration 20261220300000), ou celle qu'on lui
/// propose, avec seulement ce que montre sa carte (Classe, date, heure,
/// duree, effectif). La phrase dit la verite de l'objet ; le geste reste dans
/// Remplacements, jamais ici. Sans offre lue pour cette Classe, l'etat d'avant.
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
    this.onRevue,
    this.onOuvrirEleve,
    this.noeud,
  });

  final List<MembreSeance> membres;
  final Map<String, ProjectionEleve> projections;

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
          // Une seule surface groupee, une ligne par eleve (CL-4.4b), jamais
          // une carte par eleve.
          GroupeReglages(
            lignes: <LigneRubrique>[
              for (final MembreSeance membre in membres)
                _ligneMembre(
                  membre,
                  projections[membre.studentId],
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

/// Un eleve, une ligne : sa photo (`PhotoEleve`, initiales en repli ; E5,
/// K-44), son prenom en titre, puis une seule ligne secondaire « niveau ·
/// reprise ». Aucun indicateur par eleve (N2 du directeur, 27/09, EN-IND). En
/// texte neutre : rien de ce que R15 interdit, le modele n'en porte pas.
///
/// L'identifiant immuable reste lisible, discret, en fin de ligne.
///
/// Avec [onOuvrirEleve], **toute la ligne** est une seule cible, lue d'un bloc,
/// sans icone d'action concurrente (UX_REVIEW_04 n° 9 d). Sans lui, la ligne
/// ne se presse pas (`MergeSemantics`).
LigneRubrique _ligneMembre(
  MembreSeance membre,
  ProjectionEleve? projection,
  void Function(String studentId)? onOuvrirEleve,
  FocusNode? focusNode,
  TextDirection sens,
) {
  final String? niveau = membre.niveau?.trim();
  final String? page = projection?.pageReprise?.trim();
  // Une seule ligne secondaire (K-42 style §4) : le dernier point reste dans
  // la fiche eleve (ENS-11), qu'une pression sur la ligne ouvre.
  // RTL-ISOL-1 : chaque segment ecrit dans l'autre sens que l'interface
  // (« Niveau 1 » en arabe), et la page dans l'autre sens que sa phrase
  // (« الاستئناف: Page 24 »), est isole : le separateur suit le sens de
  // l'interface et rien ne se melange. Ordre des segments : celui de
  // l'interface, niveau d'abord (option la plus prudente, decide par
  // delegation le 09/10, regle DIR-REP-1).
  final String legende = <String>[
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
    // La photo de l'eleve, visible de son enseignant (E5, decision du
    // directeur du 26/09/2026, K-44). La ligne est lue par le prenom.
    meneur: ExcludeSemantics(
      child: PhotoEleve(
        prenom: membre.libelle,
        cleAvatar: projection?.cleAvatar,
        personneId: membre.studentId,
        diametre: AppAvatar.petit,
      ),
    ),
    // L'identifiant immuable reste lisible, discret, en fin de ligne. [A11Y]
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
/// ecrites, puis la barre, en un seul noeud (UX_REVIEW_04 n° 9 b). Une
/// barre, jamais un anneau.
///
/// COUPE-MOTS-3 : le texte a la moitie de la ligne, la barre l'autre. Quand
/// le mot le plus long du texte n'y tient pas (« Chapit / re 1 » a 320 px,
/// texte x2, Interface guidee), la barre passe dessous et le texte prend
/// toute la ligne : il passe a la ligne entre les mots, jamais dans un mot.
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
