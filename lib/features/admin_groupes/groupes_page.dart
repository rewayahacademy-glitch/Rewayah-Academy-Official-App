import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/creation_classe_refusee.dart';
import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/personnes_proposables.dart';
import '../../core/admin/port_classes_admin.dart';
import '../../core/admin/reglages/reglage.dart';
import '../../core/admin/service_comptes.dart';
import '../../core/admin/service_groupes.dart';
import '../../core/admin/service_plan_classe.dart';
import '../../core/capacites/port_cours_individuel.dart';
import '../../core/capacites/port_creation_classe.dart';
import '../../core/capacites/port_enseignants_classe.dart';
import '../../core/capacites/port_reglages_classe.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/finance/montant.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/dossier_classe.dart';
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/planning/heures_classe.dart';
import '../../core/planning/service_planning.dart' show Creneau;
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/apercu_creneau.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/tc_horloge/mon_horloge.dart' show horlogeAcademie;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/champ_heure.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/selecteur_personne.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../absences_eleve/feuille_absence_eleve.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show ecrireSurWhatsapp, entreeEcrireWhatsapp, whatsappDansLesListes;
import '../admin_classes/ligne_vers_classe.dart' show classeListeDeLigne;
import '../admin_fusion/feuilles_fusion.dart';
import '../admin_reglages/section_reglages.dart';
import '../cours_direct/carte_cours_direct.dart';
import '../cours_direct/feuille_remplacer.dart';
import '../creneaux/plages.dart' show jourCapitalise, nommerHeure;
import '../fiche_groupe/sourates_retirables_classe.dart';
import '../point_seance/historique_seances.dart';
import '../priere_serveur/bloc_priere_classe.dart';
import '../suivi_demandes/libelles_suivi_demandes.dart' show deFuseau;
import 'affecter_enseignant_classe.dart';
import 'bas_de_feuille.dart';
import 'cahiers_classe.dart';
import 'cours_individuel_classe.dart';
import 'dossier_classe_sections.dart';
import 'duree_creneau.dart';
import 'feuille_observation_groupe.dart';
import 'feuille_reglages_classe.dart';
import 'genre_classe_libelles.dart';
import 'interrupteurs_classe.dart';
import 'niveau_classe.dart';
import 'paiements_classe.dart';
import 'refus_creation_classe_libelles.dart';
import 'refus_serveur_libelles.dart';
import 'reglage_partage.dart';

/// La fiche d'une classe (L1, directeur, 01/11/2026) : **une page** de la
/// coquille, au-dessus de la liste, qui defile comme une page
/// (`DECISION-DEFILEMENT-2026-11-01` : une fiche ne defile jamais dans une
/// boite au milieu de l'ecran). Elle remplace l'inspecteur de bureau (AD-X,
/// ADMIN-SHELL-03) et la feuille de telephone, avec le meme contenu : etat,
/// « Informations generales », partage, cahiers, eleves (« Retirer »), puis les
/// actions qui agissent sur la classe. Aucune confirmation n'est remplacee :
/// ajout, seuil, observation et cloture ouvrent leurs feuilles, motif compris.
///
/// Au retour, la liste est restee empilee dessous : recherche, filtres, page
/// et position sont gardes (`DECISION-LISTES-2026-10-23.md` §3.8).
class FicheClasseAdminPage extends ConsumerWidget {
  /// Cree la fiche de la classe [groupeId] ; [classe] : la ligne de la liste
  /// quand on vient d'elle (sinon, la classe est relue).
  const FicheClasseAdminPage({required this.groupeId, this.classe, super.key});

  /// L'identifiant de la classe.
  final String groupeId;

  /// La ligne de la liste, quand on vient d'elle.
  final ClasseListee? classe;

  /// La cle du corps de la fiche.
  static const Key cleFiche = ValueKey<String>('classe-fiche');

  /// « Fermer la classe », en dernier dans la fiche (CL-E3).
  static const Key cleFermer = ValueKey<String>('classe-fiche-fermer');

  /// « Affecter un enseignant », sous la ligne de l'enseignant.
  static const Key cleAffecter = ValueKey<String>('classe-fiche-affecter');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // CL-E3 : la classe est lue par son dossier (`dossier_classe`), qui rend
    // aussi une classe sans enseignant (`groupes_admin()`, qui joint
    // l'enseignant, ne la trouvait pas par un lien direct). La ligne de la
    // liste, quand on vient d'elle, s'affiche en attendant.
    final AsyncValue<DossierClasse?> dossier = ref.watch(
      dossierClasseProvider(groupeId),
    );
    final CapacitesDirection capacites =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final DossierClasse? lu = dossier.value;
    final ClasseListee? fiche = lu == null
        ? classe
        : classeListeDeLigne(lu.classe, capacites);
    final bool gerer =
        lu?.droits.gerer ?? capacites.a(CapaciteDirection.classesGerer);
    // Le libelle du geste suit ce que le serveur dit de la classe (donner une
    // etape, ou changer celle qu'elle a).
    final AsyncValue<EtapeClasse?> etape = ref.watch(
      etapeClasseProvider(groupeId),
    );
    final bool aUneEtape = etape.value?.niveauId != null;
    // La classe close, ou qui a recu son enseignant, change de ligne : retour
    // a la liste, relue.
    // H19-G (direction S2-1) : par le retour commun.
    void retourListe() => WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!context.mounted) return;
        retourBureau(context, repli: Routes.adminOperationsGroupes);
      })
      ..ensureVisualUpdate();

    return PageShell(
      titre: fiche?.nom ?? t.admin.groupes.titre,
      onRetour: () =>
          retourBureau(context, repli: Routes.adminOperationsGroupes),
      child: switch (fiche) {
        final ClasseListee c => _CorpsFiche(
          key: cleFiche,
          classe: c,
          aUneEtape: aUneEtape,
          onRetirer: (String studentId, String prenom) => _ouvrirRetrait(
            context,
            ref,
            c.groupe,
            studentId,
            prenom,
            nom: c.nom,
          ),
          onAjouter: () => _ouvrirAjout(context, ref, c.groupe, nom: c.nom),
          // CL-E3 : nom, capacite et langue en un geste (`regler_classe`).
          onRegler: gerer
              ? () => ouvrirReglerClasse(
                  context,
                  ref,
                  classeId: c.id,
                  nom: lu?.reglages.nom ?? c.groupe.libelle,
                  capacite: lu?.reglages.capacite ?? c.groupe.seuilMax,
                  langue: lu?.reglages.langue,
                )
              : null,
          onAjouterCreneau: () => ouvrirReglagesClasse(
            context,
            ref,
            c.groupe,
            nom: c.nom,
            genre: c.genre,
          ),
          onObservation: () =>
              _ouvrirObservation(context, ref, c.groupe, nom: c.nom),
          onDonnerEtape: () => ouvrirDonnerEtapeClasse(
            context,
            ref,
            groupeId: c.groupe.id,
            nomClasse: c.nom,
          ),
          // La classe qui attend son enseignant le recoit ; CL-E3 : celle qui
          // en a un en change (meme geste, meme feuille).
          onAffecter: c.groupe.actif && gerer
              // La classe qui recoit son premier enseignant change de ligne :
              // retour a la liste. Un changement reste ici.
              ? () => _ouvrirEnseignant(context, ref, c, apres: retourListe)
              : null,
          // CL-E3 : la classe fermee (`fermer_classe`) quitte la vue
          // Ouvertes : retour a la liste, relue.
          onFermer: gerer
              ? () => ouvrirFermerClasse(
                  context,
                  ref,
                  classeId: c.id,
                  nom: c.nom,
                  apres: retourListe,
                )
              : null,
        ),
        null when dossier.hasError => EmptyState(
          message: t.admin.groupes.dossier.erreur,
          icone: AppIcons.avertissement,
          libelleAction: t.commun.reessayer,
          onAction: () => ref.invalidate(dossierClasseProvider(groupeId)),
        ),
        null when dossier.hasValue => EmptyState(
          message: t.admin.groupes.dossier.introuvable,
          icone: AppIcons.rienAAfficher,
        ),
        null => const Skeleton.liste(lignes: 4),
      },
    );
  }
}

/// Le corps de la fiche d'une classe ([FicheClasseAdminPage]).
class _CorpsFiche extends ConsumerWidget {
  const _CorpsFiche({
    required this.classe,
    required this.aUneEtape,
    required this.onRetirer,
    required this.onAjouter,
    required this.onAjouterCreneau,
    required this.onObservation,
    required this.onDonnerEtape,
    this.onRegler,
    this.onFermer,
    this.onAffecter,
    super.key,
  });

  final ClasseListee classe;

  /// « Affecter un enseignant » quand la classe attend le sien ; CL-E3 : «
  /// Changer d'enseignant » quand elle en a un. Rendu seulement quand le geste
  /// est ouvert a la personne (`classes.gerer`).
  final VoidCallback? onAffecter;

  /// CL-E3 : « Regler la classe » (`classes.gerer`).
  final VoidCallback? onRegler;

  /// CL-E3 : « Fermer la classe » (`classes.gerer`).
  final VoidCallback? onFermer;

  /// Vrai quand le serveur dit que la classe porte deja une etape.
  final bool aUneEtape;
  final void Function(String studentId, String prenom) onRetirer;
  final VoidCallback onAjouter;
  final VoidCallback onAjouterCreneau;
  final VoidCallback onObservation;

  /// Donner (ou changer) l'etape de la classe.
  final VoidCallback onDonnerEtape;

  GroupeAdmin get groupe => classe.groupe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Le cours de cette classe, quand il se tient.
        SectionCoursDirect(classeId: classe.id),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _PastilleEtat(etat: classe.etat),
        ),
        Ecart.vXxl,
        Text(t.admin.groupes.inspecteurInfos, style: textes.titleMedium),
        Ecart.vSm,
        LigneCleValeur(
          cle: t.admin.groupes.colonneEnseignant,
          valeur: classe.enseignant ?? t.admin.groupes.liste.sansEnseignant,
        ),
        if (onAffecter case final VoidCallback affecter) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ActionPrincipale(
              key: FicheClasseAdminPage.cleAffecter,
              libelle: classe.sansEnseignant
                  ? t.admin.groupes.affecter.action
                  : t.coursDirect.remplacer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: affecter,
            ),
          ),
        ],
        Ecart.vMd,
        LigneCleValeur(
          cle: t.admin.groupes.colonneType,
          valeur: _nomType(groupe.type),
        ),
        Ecart.vMd,
        LigneCleValeur(
          cle: t.admin.groupes.colonneCreneau,
          valeur: _creneau(
            groupe,
            fuseauxDesCreneaux(ref, <String>[groupe.creneau.fuseau]),
          ),
        ),
        Ecart.vMd,
        // Le prix, a cote de l'horaire dont il depend.
        if (groupe.seuilMax == 1)
          PrixCoursIndividuel(
            classeId: groupe.id,
            modifiable: groupe.actif && onRegler != null,
          ),
        LigneCleValeur(
          cle: t.admin.groupes.colonneMembres,
          valeur: t.admin.groupes.membresSur(
            actifs: '${groupe.nombreMembres}',
            seuil: '${groupe.seuilMax}',
          ),
          chiffres: true,
        ),
        Ecart.vMd,
        // L'etape du programme de la classe, lue du serveur.
        LigneEtapeClasse(groupeId: groupe.id),
        Ecart.vXxl,
        // CL-E3 : seances a reprogrammer, prochaines seances, journal.
        SectionsDossierClasse(classeId: groupe.id),
        Ecart.vXxl,
        _FeuilleDetail(groupe: groupe, onRetirer: onRetirer),
        if (groupe.actif) ...<Widget>[
          // Les eleves, 16, puis les actions qui agissent sur la classe.
          Ecart.vLg,
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              MenuActions(
                // Le menu d'une ligne ou d'un panneau, « ... ».
                points: true,
                objet: classe.nom,
                actions: <EntreeAction>[
                  if (onRegler case final VoidCallback regler)
                    EntreeAction(
                      libelle: t.admin.groupes.dossier.regler.action,
                      onChoix: regler,
                    ),
                  EntreeAction(
                    libelle: t.admin.groupes.reglagesClasse.action,
                    onChoix: onAjouterCreneau,
                  ),
                  EntreeAction(
                    libelle: aUneEtape
                        ? t.admin.planClasse.changerEtape
                        : t.admin.planClasse.donnerEtape,
                    onChoix: onDonnerEtape,
                  ),
                  EntreeAction(
                    libelle: t.admin.groupes.actionObservation,
                    onChoix: onObservation,
                  ),
                  ..._actionsFusion(context, classe),
                ],
              ),
              Ecart.hSm,
              Flexible(
                child: ActionPrincipale(
                  libelle: t.admin.groupes.actionAjouter,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  onPress: onAjouter,
                ),
              ),
            ],
          ),
          // Constat du directeur (01/11/2026) : fermer la classe ne se
          // trouvait pas, range dans le menu. Il est ici en dernier, a part,
          // destructif ; CL-E3 : le geste `fermer_classe` (raison et motif),
          // le meme que le menu de la ligne.
          if (onFermer case final VoidCallback fermer) ...<Widget>[
            Ecart.vXxl,
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ActionPrincipale(
                key: FicheClasseAdminPage.cleFermer,
                libelle: t.admin.groupes.dossier.fermer.action,
                niveau: NiveauAction.destructive,
                // Pleine (pilule d'alerte douce), jamais un simple texte.
                doux: true,
                pleineLargeur: false,
                onPress: fermer,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Les actions de fusion (R9), de transfert (R10) et l'historique d'une classe.
/// Une action n'est rendue que si le serveur dit que la personne connectee peut
/// la faire (`peutFusionner`, `peutTransferer`), jamais selon un role ;
/// l'historique suit l'une ou l'autre.
List<EntreeAction> _actionsFusion(BuildContext context, ClasseListee c) =>
    <EntreeAction>[
      if (c.peutFusionner)
        EntreeAction(
          libelle: t.admin.fusion.actionFusionner,
          onChoix: () => unawaited(ouvrirFusion(context, c)),
        ),
      if (c.peutTransferer)
        EntreeAction(
          libelle: t.admin.fusion.actionTransferer,
          onChoix: () => unawaited(ouvrirTransfert(context, c)),
        ),
      if (c.peutFusionner || c.peutTransferer)
        EntreeAction(
          libelle: t.admin.fusion.actionHistorique,
          onChoix: () => unawaited(ouvrirHistorique(context, c)),
        ),
    ];

/// L'etat d'une classe : le mot et le ton, jamais la couleur seule.
class _PastilleEtat extends StatelessWidget {
  const _PastilleEtat({required this.etat});

  final EtatClasseListee etat;

  @override
  Widget build(BuildContext context) => StatusPill(
    libelle: _libelleEtat(etat),
    ton: switch (etat) {
      EtatClasseListee.active => TonEtat.succes,
      EtatClasseListee.attenteEnseignant => TonEtat.avertissement,
      EtatClasseListee.cloturee => TonEtat.neutre,
    },
  );
}

String _libelleEtat(EtatClasseListee etat) => switch (etat) {
  EtatClasseListee.active => t.admin.groupes.etatActif,
  EtatClasseListee.attenteEnseignant => t.admin.groupes.liste.etatAttente,
  EtatClasseListee.cloturee => t.admin.groupes.etatCloture,
};

String _nomType(TypePublicGroupe type) => switch (type) {
  TypePublicGroupe.enfant => t.admin.groupes.typeEnfant,
  TypePublicGroupe.adulte => t.admin.groupes.typeAdulte,
};

/// « Mercredi 19:00 · Heure de La Mecque : 21:00 » : l'heure de la personne,
/// puis celle de La Mecque. Sans lecture du fuseau du creneau, son heure avec
/// la ville de son fuseau.
String _creneau(GroupeAdmin groupe, Map<String, FuseauVu?> fuseaux) =>
    libelleCreneauLu(fuseaux, (
      jour: groupe.creneau.jour.clamp(1, 7),
      heure: groupe.creneau.heure,
      fuseau: groupe.creneau.fuseau,
    ), minute: groupe.creneau.minute);

/// La phrase d'un echec venu du serveur : jamais le texte brut de l'exception,
/// ni un code (`P0001`), ni le mot interne « groupe ».
String _message(Object erreur) => phraseEchecServeurClasse(erreur);

/// La feuille « Nouvelle classe ».
void ouvrirCreationClasse(BuildContext context, WidgetRef ref) =>
    _ouvrirCreation(context, ref);

/// Les gestes d'une ligne de la liste, les memes que le dossier de la classe
/// (CL-E3) : enseignant, ajouter un eleve, regler, creneaux et genre,
/// observation, fusion, transfert et historique, puis fermer (destructif, en
/// dernier). Les gestes de `classes.gerer` ne sont rendus qu'avec elle.
List<EntreeAction> entreesGestesClasse(
  BuildContext context,
  WidgetRef ref,
  ClasseListee c,
) {
  final bool gerer =
      ref
          .read(capacitesDirectionProvider)
          .value
          ?.a(CapaciteDirection.classesGerer) ??
      false;
  return _entreesGestes(context, ref, c, gerer: gerer);
}

List<EntreeAction> _entreesGestes(
  BuildContext context,
  WidgetRef ref,
  ClasseListee c, {
  required bool gerer,
}) => <EntreeAction>[
  // La classe qui attend son enseignant le recoit ici ; CL-E3 : celle qui en a
  // un en change.
  if (gerer && c.groupe.actif)
    EntreeAction(
      libelle: c.sansEnseignant
          ? t.admin.groupes.affecter.action
          : t.coursDirect.remplacer,
      onChoix: () => _ouvrirEnseignant(context, ref, c),
    ),
  EntreeAction(
    libelle: t.admin.groupes.actionAjouter,
    onChoix: () => _ouvrirAjout(context, ref, c.groupe, nom: c.nom),
  ),
  if (gerer)
    EntreeAction(
      libelle: t.admin.groupes.dossier.regler.action,
      onChoix: () => ouvrirReglerClasse(
        context,
        ref,
        classeId: c.id,
        nom: c.groupe.libelle,
        capacite: c.groupe.seuilMax,
      ),
    ),
  EntreeAction(
    libelle: t.admin.groupes.reglagesClasse.action,
    onChoix: () => ouvrirReglagesClasse(
      context,
      ref,
      c.groupe,
      nom: c.nom,
      genre: c.genre,
    ),
  ),
  EntreeAction(
    libelle: t.admin.groupes.actionObservation,
    onChoix: () => _ouvrirObservation(context, ref, c.groupe, nom: c.nom),
  ),
  ..._actionsFusion(context, c),
  if (gerer)
    EntreeAction(
      libelle: t.admin.groupes.dossier.fermer.action,
      destructif: true,
      onChoix: () =>
          ouvrirFermerClasse(context, ref, classeId: c.id, nom: c.nom),
    ),
];

/// Le premier enseignant d'une classe s'affecte ; celui qu'elle a deja se
/// remplace, par la seule feuille qui le fasse. Un cours qui se tient se confie
/// depuis sa carte ; ici, la classe entiere est proposee d'abord.
void _ouvrirEnseignant(
  BuildContext context,
  WidgetRef ref,
  ClasseListee c, {
  VoidCallback? apres,
}) {
  if (c.sansEnseignant) {
    ouvrirAffecterEnseignant(context, ref, c, apres: apres);
    return;
  }
  ouvrirRemplacerEnseignant(
    context,
    classe: c.nom,
    classeId: c.id,
    titulaire: c.enseignant,
    seanceId: ref.exists(coursDirectProvider(c.id))
        ? ref.read(coursDirectProvider(c.id)).value?.firstOrNull?.seanceId
        : null,
    portee: PorteeRemplacement.prochains,
  );
}

void _ouvrirCreation(BuildContext context, WidgetRef ref) {
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.groupes.creerTitre,
    constructeur: (BuildContext contexte) => _FeuilleCreation(
      onCree: () {
        ref
          ..invalidate(groupesProvider)
          ..invalidate(pageClassesAdminProvider)
          ..invalidate(listeClassesProvider)
          ..invalidate(horairesClassesProvider);
        // Toute la famille : la charge, les creneaux pris et les
        // creneaux libres de l'enseignant changent avec la classe creee
        // (sans cela, la collision D4 ne se verrait plus a la
        // reouverture de la feuille).
        ref.invalidate(enseignantsDuPortProvider);
      },
    ),
  );
}

void _ouvrirAjout(
  BuildContext context,
  WidgetRef ref,
  GroupeAdmin groupe, {
  String? nom,
}) {
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.groupes.ajouterTitre(libelle: nom ?? groupe.libelle),
    constructeur: (BuildContext contexte) => _FeuilleAjout(
      groupe: groupe,
      onAjoute: () {
        ref
          ..invalidate(groupesProvider)
          ..invalidate(pageClassesAdminProvider)
          ..invalidate(listeClassesProvider)
          ..invalidate(horairesClassesProvider);
        ref.invalidate(membresGroupeProvider(groupe.id));
      },
    ),
  );
}

void _ouvrirRetrait(
  BuildContext context,
  WidgetRef ref,
  GroupeAdmin groupe,
  String studentId,
  String prenom, {
  String? nom,
}) {
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.groupes.retirerTitre(
      prenom: prenom,
      deLibelle: deDevant(nom ?? groupe.libelle),
    ),
    constructeur: (BuildContext contexte) => _FeuilleMotif(
      motifs: MotifsProposes.retraitEleve(),
      libelleEnvoyer: t.admin.groupes.retirerEnvoyer,
      onEnvoyer: (String motif) => ref
          .read(serviceGroupesProvider)
          .retirerEleve(
            groupeId: groupe.id,
            studentId: studentId,
            motif: motif,
          ),
      messageErreur: t.admin.groupes.retirerErreur,
      onSucces: () {
        ref
          ..invalidate(groupesProvider)
          ..invalidate(pageClassesAdminProvider)
          ..invalidate(listeClassesProvider)
          ..invalidate(horairesClassesProvider);
        ref.invalidate(membresGroupeProvider(groupe.id));
      },
    ),
  );
}

/// Le reglage de l'observation par les tuteurs, groupe par groupe.
///
/// **Ici et pas dans Configuration** : la RPC `definir_politique_observation_
/// groupe` prend un `p_groupe_id` et n'ecrit que sur `public.groupes`. Les
/// defauts de l'Academie, eux, vivent dans `app_config` et n'ont aujourd'hui
/// aucune fonction d'ecriture dediee -- les inscrire dans
/// `ongletsConfiguration()` ferait un onglet sans geste possible.
void _ouvrirObservation(
  BuildContext context,
  WidgetRef ref,
  GroupeAdmin groupe, {
  String? nom,
}) {
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.groupes.observationTitre(libelle: nom ?? groupe.libelle),
    constructeur: (BuildContext contexte) => FeuilleObservationGroupe(
      groupeId: groupe.id,
      onEnregistre: () => ref
        ..invalidate(groupesProvider)
        ..invalidate(pageClassesAdminProvider)
        ..invalidate(listeClassesProvider)
        ..invalidate(horairesClassesProvider),
    ),
  );
}

/// Le seuil propose par defaut selon le public : celui que `creer_groupe`
/// applique quand on ne lui en donne aucun (5 enfants, 6 adultes, `0033`).
int _seuilParDefaut(TypePublicGroupe type) => switch (type) {
  TypePublicGroupe.enfant => 5,
  TypePublicGroupe.adulte => 6,
};

/// Les seuils proposes : tout le domaine SQL `seuil_max between 1 and 6`.
const List<int> _seuilsProposes = <int>[1, 2, 3, 4, 5, 6];

/// Le formulaire de creation d'une classe.
///
/// Semi-automatique (K-57) : le public et le genre se choisissent, la liste des
/// enseignants se classe d'elle-meme (le plus adapte en premier, D5), le
/// creneau se choisit dans les creneaux libres de l'enseignant ou dans une
/// grille 6 h - 21 h (D6), le seuil est prerempli selon le public (D7) et le
/// nom se deduit du reste (D8), seul champ qui se tape. Le bouton ne se grise
/// jamais (K-56) : presse trop tot, il dit le premier champ qui manque.
class _FeuilleCreation extends ConsumerStatefulWidget {
  const _FeuilleCreation({required this.onCree});

  final VoidCallback onCree;

  @override
  ConsumerState<_FeuilleCreation> createState() => _FeuilleCreationEtat();
}

class _FeuilleCreationEtat extends ConsumerState<_FeuilleCreation> {
  TypePublicGroupe _type = TypePublicGroupe.enfant;
  GenreClasse? _genre;
  String? _enseignantId;

  /// « Sans enseignant pour l'instant », choisi par la direction. Ne compte que
  /// si l'adaptateur l'accepte ([_sans]).
  bool _sansEnseignant = false;

  /// « Alertes d'absence et de retard », allumees d'office.
  bool _alertes = true;

  /// « Paiement demande », allume d'office.
  bool _paiement = true;
  int? _jour;

  /// L'heure du premier creneau, en minutes depuis minuit, au quart d'heure :
  /// 1110 pour 18:30.
  int? _minutes;

  /// La duree du premier creneau, en minutes ; nulle pour celle de la classe.
  int? _duree;

  /// Les creneaux suivants de la semaine. La feuille s'ouvre sur un seul
  /// creneau ; « Ajouter un creneau » en pose d'autres, aucune ligne vide n'est
  /// imposee.
  final List<({int? jour, int? minutes, int? duree})> _autres =
      <({int? jour, int? minutes, int? duree})>[];
  late int? _seuil = _seuilParDefaut(_type);
  bool _seuilChoisi = false;

  /// Les valeurs de depart quand la direction a choisi un cours individuel, et
  /// le prix retenu ; nul pour une classe.
  DepartCoursIndividuel? _individuel;
  Montant? _prix;
  bool _envoi = false;

  /// Le fuseau dans lequel les heures de la feuille sont saisies, et les
  /// fuseaux lus des classes : pour comparer une heure saisie a l'horaire d'une
  /// classe enregistre dans un autre fuseau.
  String _fuseauSaisie = fuseauAcademieDefaut;
  Map<String, FuseauVu?> _fuseauxLus = const <String, FuseauVu?>{};

  String? _erreur;

  /// Le dernier refus est le maximum de Classes de l'enseignant ; la feuille
  /// propose alors d'ouvrir les Regles.
  bool _plafondClasses = false;

  /// Applique un choix et efface le message.
  ///
  /// La direction ne saisit plus le nom ; le serveur le choisit dans la banque
  /// des noms.
  void _maj(VoidCallback changement) {
    setState(() {
      changement();
      _erreur = null;
    });
  }

  /// Passe d'une classe de groupe a un cours individuel ([depart]), ou
  /// l'inverse (nul). Les creneaux deja choisis restent ; les lignes vides
  /// posees par le cours individuel partent avec lui.
  void _choisirFormat(DepartCoursIndividuel? depart) => _maj(() {
    _individuel = depart;
    _prix = depart?.prixPour(_type);
    _duree = depart?.dureeMinutes;
    if (depart == null) {
      _autres.removeWhere(
        (({int? jour, int? minutes, int? duree}) c) =>
            c.jour == null && c.minutes == null,
      );
    }
    for (int i = 0; i < _autres.length; i++) {
      _autres[i] = (
        jour: _autres[i].jour,
        minutes: _autres[i].minutes,
        duree: depart?.dureeMinutes,
      );
    }
    while (_autres.length + 1 < (depart?.seancesParSemaine ?? 0)) {
      _autres.add((jour: null, minutes: null, duree: depart?.dureeMinutes));
    }
  });

  /// Le fuseau du creneau, deduit (D6) : celui de l'enseignant quand
  /// l'adaptateur le transmet, sinon celui que le serveur retient.
  ({String fuseau, String phrase}) _fuseau(
    PortCreationClasse creation,
    EnseignantPropose? enseignant,
  ) {
    // La ville en clair, jamais l'identifiant IANA.
    final c1 = t.admin.groupes.c1;
    if (!creation.retientFuseau) {
      return (
        fuseau: fuseauServeurParDefaut,
        phrase: c1.fuseauNonTransmis(
          deVille: deFuseau(
            fuseauServeurParDefaut,
            cle: 'admin.groupes.c1.fuseauNonTransmis',
          ),
        ),
      );
    }
    final String? propre = enseignant?.fuseauIana;
    // Sans fuseau connu pour l'enseignant, les heures se lisent a l'heure de
    // l'academie (La Mecque), jamais a une heure de Paris inventee.
    return propre == null
        ? (
            fuseau: horlogeAcademie?.fuseau ?? fuseauAcademieDefaut,
            phrase: c1.fuseauAcademie,
          )
        : (
            fuseau: propre,
            phrase: c1.fuseauEnseignant(
              deVille: deFuseau(
                propre,
                cle: 'admin.groupes.c1.fuseauEnseignant',
              ),
            ),
          );
  }

  /// Le premier champ qui manque, dans l'ordre de la feuille ; nul quand
  /// tout est la.
  ///
  /// Un enseignant choisi mais absent de la liste classee (elle se recharge
  /// apres un changement de public, ou sa lecture a echoue) n'a pas pu etre
  /// verifie (genre, collision) : rien ne part, et le fuseau n'est pas
  /// devine.
  String? _manque(EnseignantClasse? choisi) {
    final f = t.admin.groupes.formulaire;
    final GenreClasse? genre = _genre;
    final bool sans = _sans;
    if (genre == null) return f.manqueGenre;
    if (!sans && _enseignantId == null) {
      return t.admin.groupes.manqueEnseignant;
    }
    if (_jour == null || _minutes == null) return f.manqueCreneau;
    for (int i = 0; i < _autres.length; i++) {
      if (_autres[i].jour == null || _autres[i].minutes == null) {
        return f.manqueAutreCreneau(n: i + 2);
      }
    }
    final Set<(int?, int?)> vus = <(int?, int?)>{(_jour, _minutes)};
    for (final ({int? jour, int? minutes, int? duree}) c in _autres) {
      if (!vus.add((c.jour, c.minutes))) return f.creneauEnDouble;
    }
    // Sans enseignant, rien a verifier de son cote.
    if (sans) return _seuil == null ? f.manqueSeuil : null;
    if (choisi == null) return f.manqueListeEnseignants;
    if (!choisi.choisissable) {
      final String? classe = _classePrise(choisi);
      if (classe != null) {
        // La classe qui occupe deja ce creneau, nommee.
        return t.admin.groupes.c1.prisNommee(
          nom: choisi.enseignant.libelle,
          classe: classe,
          quand: quandConflit(
            ConflitHoraire(
              jour: _jour!,
              heure: _minutes! ~/ 60,
              fuseau: _fuseauSaisie,
            ),
          ),
        );
      }
      return manqueEnseignantClasse(choisi, genre, _type);
    }
    if (_seuil == null) return f.manqueSeuil;
    return null;
  }

  /// Le nom de la classe active de [choisi] au creneau choisi, lu dans la liste
  /// des classes deja chargee ; nul si l'enseignant n'est pas « pris » a ce
  /// creneau ou si la liste ne la montre pas (rien n'est invente, la phrase
  /// d'avant reste).
  String? _classePrise(EnseignantClasse choisi) {
    if (!choisi.pris ||
        choisi.genreInconnu ||
        choisi.genreCompatible == false) {
      return null;
    }
    final List<GroupeAdmin>? groupes = ref.read(groupesProvider).value;
    return groupes
        ?.where(
          (GroupeAdmin g) =>
              g.actif && g.teacherId == choisi.enseignant.id && _memeCreneau(g),
        )
        .map((GroupeAdmin g) => g.libelle)
        .where((String l) => l.trim().isNotEmpty)
        .firstOrNull;
  }

  /// Le creneau de [g] est-il celui qui est saisi ? L'horaire d'une classe est
  /// enregistre a l'heure de La Mecque, l'heure saisie l'est dans le fuseau de
  /// la feuille : on les compare dans le meme fuseau, jamais heure contre heure.
  bool _memeCreneau(GroupeAdmin g) {
    final int? minutes = _minutes;
    if (minutes == null) return false;
    if (g.creneau.fuseau == _fuseauSaisie) {
      return g.creneau.jour == _jour &&
          g.creneau.heure * 60 + g.creneau.minute == minutes;
    }
    final FuseauVu? origine = _fuseauxLus[g.creneau.fuseau];
    final FuseauVu? vers = _fuseauxLus[_fuseauSaisie];
    if (origine == null || vers == null) return false;
    final ({int jour, int heure, int minute})? lu = creneauDansFuseau(
      jour: g.creneau.jour,
      heure: g.creneau.heure,
      minute: g.creneau.minute,
      origine: origine,
      vers: vers,
      maintenant: maintenantDesCreneaux(),
    );
    return lu != null &&
        lu.jour == _jour &&
        lu.heure * 60 + lu.minute == minutes;
  }

  /// Vrai quand la classe part sans enseignant : choisi par la direction, et
  /// accepte par l'adaptateur.
  bool get _sans =>
      _sansEnseignant &&
      ref.read(portCreationClasseProvider).accepteSansEnseignant;

  Future<void> _creer(EnseignantClasse? choisi, String fuseau) async {
    final String? manque = _manque(choisi);
    final GenreClasse? genre = _genre;
    final bool sans = _sans;
    final String? enseignantId = sans ? null : _enseignantId;
    final int? jour = _jour;
    final int? minutes = _minutes;
    final int? seuil = _seuil;
    if (manque != null ||
        genre == null ||
        (!sans && enseignantId == null) ||
        jour == null ||
        minutes == null ||
        seuil == null) {
      setState(() => _erreur = manque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
      _plafondClasses = false;
    });
    try {
      final List<Creneau> creneaux = <Creneau>[
        for (final (int j, int m) in <(int, int)>[
          (jour, minutes),
          for (final ({int? jour, int? minutes, int? duree}) c in _autres)
            (c.jour!, c.minutes!),
        ])
          Creneau(jour: j, heure: m ~/ 60, minute: m % 60, fuseau: fuseau),
      ];
      final List<int?> durees = <int?>[
        _duree,
        for (final ({int? jour, int? minutes, int? duree}) c in _autres)
          c.duree,
      ];
      final String classe;
      if (_prix case final Montant prix) {
        classe = await ref
            .read(portCoursIndividuelProvider)
            .creer(
              teacherId: enseignantId,
              type: _type,
              genre: genre,
              creneaux: creneaux,
              durees: durees,
              prix: prix,
            );
      } else {
        classe = await ref
            .read(portCreationClasseProvider)
            .creer(
              teacherId: enseignantId,
              type: _type,
              genre: genre,
              // Vide, le serveur nomme la classe (banque des noms, migration
              // 20261121100000).
              libelle: '',
              creneau: creneaux.first,
              seuilMax: seuil,
              autresCreneaux: creneaux.sublist(1),
              durees: durees,
            );
      }
      // La classe existe : un reglage qui echoue ne la fait jamais recreer.
      bool regle = true;
      final PortReglagesClasse reglages = ref.read(portReglagesClasseProvider);
      try {
        if (!_paiement) await reglages.reglerPaiement(classe, demande: false);
        if (!_alertes) await reglages.reglerAlertes(classe, actives: false);
      } on Object {
        regle = false;
      }
      widget.onCree();
      if (mounted) {
        if (!regle) {
          ref
              .read(avisEphemereProvider.notifier)
              .echec(t.admin.groupes.interrupteurs.creationEchecPaiement);
        }
        setState(() => _fermeture = true);
        Navigator.of(context).pop();
      }
    } on CreationClasseRefusee catch (refus) {
      // Le serveur a refuse l'enseignant ou le creneau. Une phrase par motif,
      // jamais le texte SQL ; la feuille garde les choix.
      if (mounted) {
        setState(() {
          _erreur = phraseRefusCreationClasse(
            refus.motif,
            actives: refus.actives,
            maximum: refus.maximum,
            conflit: refus.conflit,
          );
          _plafondClasses =
              refus.motif == MotifRefusCreationClasse.plafondClasses;
        });
      }
    } catch (erreur) {
      if (mounted) {
        setState(
          () =>
              _erreur = t.admin.groupes.creerErreur(message: _message(erreur)),
        );
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final f = t.admin.groupes.formulaire;
    final individuel = t.admin.groupes.individuel;
    final PortCreationClasse creation = ref.watch(portCreationClasseProvider);
    final DepartCoursIndividuel? depart = ref
        .watch(departCoursIndividuelProvider)
        .value;
    // La liste des classes, pour nommer celle qui occupe deja le creneau de
    // l'enseignant choisi.
    ref.watch(groupesProvider);
    final AsyncValue<List<EnseignantPropose>> source = ref.watch(
      enseignantsPourClasseProvider(_type),
    );
    final int? jour = _jour;
    final int? minutes = _minutes;
    final int? heure = minutes == null ? null : minutes ~/ 60;
    final Creneau? creneau = jour == null || minutes == null
        ? null
        : Creneau(
            jour: jour,
            heure: minutes ~/ 60,
            minute: minutes % 60,
            fuseau: fuseauServeurParDefaut,
          );

    // L'echec d'abord, comme la source : un echec de lecture se voit.
    final AsyncValue<List<EnseignantClasse>> classes = source.hasError
        ? AsyncError<List<EnseignantClasse>>(
            source.error!,
            source.stackTrace ?? StackTrace.empty,
          )
        : source.hasValue
        ? AsyncData<List<EnseignantClasse>>(
            classerEnseignants(
              source.requireValue,
              genre: _genre,
              creneau: creneau,
            ),
          )
        : const AsyncLoading<List<EnseignantClasse>>();
    // Sans enseignant, aucun n'est choisi (ni creneaux libres, ni fuseau de
    // l'enseignant : celui de l'academie).
    final bool sans = _sansEnseignant && creation.accepteSansEnseignant;
    final EnseignantClasse? choisi = sans
        ? null
        : classes.value
              ?.where((EnseignantClasse l) => l.enseignant.id == _enseignantId)
              .firstOrNull;
    final ({String fuseau, String phrase}) fuseau = _fuseau(
      creation,
      choisi?.enseignant,
    );
    _fuseauSaisie = fuseau.fuseau;
    _fuseauxLus = fuseauxDesCreneaux(ref, <String>[
      fuseau.fuseau,
      ...(ref.watch(groupesProvider).value ?? const <GroupeAdmin>[]).map(
        (GroupeAdmin g) => g.creneau.fuseau,
      ),
    ]);
    // Ce que la source sait vraiment : les phrases qui promettent un filtre
    // par genre ou un classement par creneau libre n'apparaissent que si
    // elle le dit (repli sur les comptes : ni l'un ni l'autre).
    final List<EnseignantPropose> lus =
        source.value ?? const <EnseignantPropose>[];
    final bool genreConnu = lus.any((EnseignantPropose e) => e.genre != null);
    final bool disposConnues = lus.any(
      (EnseignantPropose e) => e.creneauxLibres != null,
    );

    final AsyncValue<List<PersonneProposee>> personnes = classes.hasValue
        ? AsyncData<List<PersonneProposee>>(<PersonneProposee>[
            for (final EnseignantClasse l in classes.requireValue)
              PersonneProposee(
                id: l.enseignant.id,
                nom: l.enseignant.libelle,
                identifiant: l.enseignant.identifiant,
                mention: mentionEnseignant(l, avecCreneau: creneau != null),
                raisonIndisponible: raisonEnseignant(l, _genre, _type),
              ),
          ])
        : classes.hasError
        ? AsyncError<List<PersonneProposee>>(
            classes.error!,
            classes.stackTrace ?? StackTrace.empty,
          )
        : const AsyncLoading<List<PersonneProposee>>();

    final Widget contenu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // K-58 : une phrase de contexte ouvre la feuille.
        TexteSansCoupure(f.contexte, style: textes.bodyMedium),
        Ecart.vSm,
        TexteSansCoupure(
          t.formulaire.legendeObligatoire,
          style: textes.bodySmall,
        ),
        Ecart.vXxl,

        // Le format d'abord, il decide des places, de la duree et du prix.
        // Absent quand le serveur ne sert que des classes.
        // La version des magasins ne montre aucun prix : le cours individuel se
        // cree sur ordinateur.
        if (depart != null && !VersionMagasin.active) ...<Widget>[
          TitreChamp(
            individuel.formatTitre,
            style: textes.titleMedium,
            obligatoire: true,
          ),
          Ecart.vMd,
          ChoiceCardGroup(
            // Une cle par choix : le format n'arrive qu'une fois lu, et prenait
            // sinon la carte retenue du public.
            key: const ValueKey<String>('classe-choix-format'),
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(
              valeurs: <String>{_individuel == null ? 'groupe' : 'individuel'},
            ),
            options: <OptionChoix>[
              OptionChoix(
                cle: const ValueKey<String>('classe-format-groupe'),
                valeur: 'groupe',
                libelle: individuel.groupe,
                description: individuel.groupeDetail,
              ),
              OptionChoix(
                cle: const ValueKey<String>('classe-format-individuel'),
                valeur: 'individuel',
                libelle: individuel.nom,
                description: individuel.detail,
              ),
            ],
            onChange: (ReponseChoix r) => _choisirFormat(
              r.valeurs.contains('individuel') ? depart : null,
            ),
          ),
          Ecart.vXs,
        ],

        // 1. Public : choisi, deux cartes qui disent leur consequence.
        TitreChamp(f.titrePublic, style: textes.titleMedium, obligatoire: true),
        Ecart.vMd,
        ChoiceCardGroup(
          key: const ValueKey<String>('classe-choix-public'),
          autoriserSaisieLibre: false,
          valeurInitiale: ReponseChoix(valeurs: <String>{_type.name}),
          options: <OptionChoix>[
            OptionChoix(
              cle: const ValueKey<String>('classe-public-enfant'),
              valeur: TypePublicGroupe.enfant.name,
              libelle: t.admin.groupes.typeEnfant,
              // Un cours individuel n'a pas de seuil a annoncer.
              description: _individuel == null ? f.publicEnfantDetail : null,
            ),
            OptionChoix(
              cle: const ValueKey<String>('classe-public-adulte'),
              valeur: TypePublicGroupe.adulte.name,
              libelle: t.admin.groupes.typeAdulte,
              description: _individuel == null ? f.publicAdulteDetail : null,
            ),
          ],
          onChange: (ReponseChoix r) {
            final TypePublicGroupe? type = TypePublicGroupe.values
                .where((TypePublicGroupe v) => r.valeurs.contains(v.name))
                .firstOrNull;
            if (type == null) return;
            _maj(() {
              // Un prix que la direction n'a pas change suit le public.
              if (_individuel case final DepartCoursIndividuel depart
                  when _prix == depart.prixPour(_type)) {
                _prix = depart.prixPour(type);
              }
              _type = type;
              if (!_seuilChoisi) _seuil = _seuilParDefaut(type);
            });
          },
        ),
        Ecart.vXs,

        // 2. Genre : choisi, obligatoire, aucune presélection (D1).
        TitreChamp(f.titreGenre, style: textes.titleMedium, obligatoire: true),
        Ecart.vMd,
        ChoiceCardGroup(
          key: const ValueKey<String>('classe-choix-genre'),
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            // Une classe nouvelle a un genre, ou elle est rendue mixte
            // explicitement ; jamais « non determine ».
            for (final GenreClasse g in GenreClasse.values)
              if (g != GenreClasse.indetermine)
                OptionChoix(
                  cle: ValueKey<String>('classe-genre-${g.name}'),
                  valeur: g.name,
                  libelle: libelleGenreClasse(g, _type),
                  description: detailGenreClasse(
                    g,
                    _type,
                    genreConnu: genreConnu,
                  ),
                ),
          ],
          onChange: (ReponseChoix r) {
            final GenreClasse? genre = GenreClasse.values
                .where((GenreClasse g) => r.valeurs.contains(g.name))
                .firstOrNull;
            _maj(() => _genre = genre);
          },
        ),
        if (!creation.retientGenre) ...<Widget>[
          TexteSansCoupure(f.genreNonEnregistre, style: textes.bodySmall),
          Ecart.vXl,
        ] else
          Ecart.vXs,

        // 3. Enseignant : avec lui, ou sans enseignant pour l'instant, puis
        // choisi dans une liste classee (D2, D4, D5).
        if (creation.accepteSansEnseignant) ...<Widget>[
          TitreChamp(
            f.titreEnseignantChoix,
            style: textes.titleMedium,
            obligatoire: true,
          ),
          Ecart.vMd,
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(
              valeurs: <String>{_sansEnseignant ? 'sans' : 'avec'},
            ),
            options: <OptionChoix>[
              OptionChoix(
                cle: const ValueKey<String>('classe-enseignant-avec'),
                valeur: 'avec',
                libelle: f.avecEnseignant,
                description: f.avecEnseignantDetail,
              ),
              OptionChoix(
                cle: const ValueKey<String>('classe-enseignant-sans'),
                valeur: 'sans',
                libelle: f.sansEnseignant,
                description: f.sansEnseignantDetail,
              ),
            ],
            onChange: (ReponseChoix r) =>
                _maj(() => _sansEnseignant = r.valeurs.contains('sans')),
          ),
          Ecart.vLg,
        ],
        if (sans)
          TexteSansCoupure(
            f.sansEnseignantPhrase,
            key: const ValueKey<String>('classe-sans-enseignant-phrase'),
            style: textes.bodyMedium,
          )
        else
          SelecteurPersonne(
            sorte: SortePersonne.enseignant,
            personnes: personnes,
            choisie: _enseignantId,
            obligatoire: true,
            aide: genreConnu && disposConnues
                ? f.aideEnseignant
                : f.aideEnseignantSansSource,
            onChoix: (PersonneProposee p) => _maj(() => _enseignantId = p.id),
            onReessayer: () {
              ref.invalidate(enseignantsDuPortProvider(_type));
              ref.invalidate(comptesProvider);
            },
          ),
        Ecart.vXl,

        // 4. Creneau : choisi, jamais tape (D6).
        TitreChamp(
          f.titreCreneau,
          style: textes.titleMedium,
          obligatoire: true,
        ),
        Ecart.vXs,
        TexteSansCoupure(f.creneauContexte, style: textes.bodySmall),
        Ecart.vMd,
        if (choisi != null) ...<Widget>[
          ..._creneauxLibres(choisi.enseignant, textes),
          Ecart.vLg,
        ],
        TexteSansCoupure(f.jour, style: textes.labelLarge),
        Ecart.vSm,
        // Choix de formulaire, pas un filtre : le jour de la classe a creer.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (int j = 1; j <= 7; j++)
              FilterPill(
                key: ValueKey<String>('classe-jour-$j'),
                libelle: jourCapitalise(j),
                retenue: _jour == j,
                onPress: () => _maj(() => _jour = j),
              ),
          ],
        ),
        Ecart.vLg,
        TexteSansCoupure(f.heure, style: textes.labelLarge),
        Ecart.vSm,
        // Le meme champ que les offres et les demandes, au quart d'heure
        // (18:30), a la place du menu des heures pleines ; meme place, meme
        // cle.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: contrainteChampHeureClasse(context),
            child: ChampHeure.minutes(
              key: const ValueKey<String>('classe-heure'),
              libelle: f.heure,
              minutes: _minutes,
              indice: t.horairesMinutes.indice,
              erreurIllisible: t.horairesMinutes.invalide,
              libelleMinutes: libelleHeureClasse,
              onChangeMinutes: (int? m) => _maj(() => _minutes = m),
            ),
          ),
        ),
        Ecart.vLg,
        TexteSansCoupure(f.duree, style: textes.labelLarge),
        Ecart.vXs,
        TexteSansCoupure(f.dureeContexte, style: textes.bodySmall),
        Ecart.vSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MenuDureeCreneau(
            key: const ValueKey<String>('classe-duree'),
            duree: _duree,
            onChoix: (int? d) => _maj(() => _duree = d),
          ),
        ),
        Ecart.vSm,
        TexteSansCoupure(fuseau.phrase, style: textes.bodySmall),
        // A quelle heure de La Mecque le creneau sera enregistre, et ce que
        // devient l'heure de l'enseignant au prochain changement d'heure.
        // `apercu_creneau_academie` ne lit que l'heure pleine ; a 18:30, aucune
        // phrase plutot qu'une heure fausse.
        if (jour != null &&
            heure != null &&
            minutes! % 60 == 0 &&
            choisi != null)
          if (choisi.enseignant.fuseauIana case final String fuseauEnseignant)
            LigneApercuClasse(
              fuseauEnseignant: fuseauEnseignant,
              jour: jour,
              heure: heure,
            ),
        Ecart.vXl,

        // 4 bis. Les autres creneaux de la semaine.
        TitreChamp(f.autresCreneauxTitre, style: textes.titleMedium),
        Ecart.vXs,
        // La phrase suit la feuille a un seul creneau.
        TexteSansCoupure(switch (_individuel) {
          final DepartCoursIndividuel d => individuel.creneauxContexte(
            n: d.seancesParSemaine,
          ),
          null => t.admin.groupes.c1.autresCreneauxContexte,
        }, style: textes.bodySmall),
        Ecart.vMd,
        for (int i = 0; i < _autres.length; i++) ...<Widget>[
          _LigneAutreCreneau(
            key: ValueKey<String>('classe-autre-creneau-$i'),
            numero: i + 2,
            jour: _autres[i].jour,
            minutes: _autres[i].minutes,
            duree: _autres[i].duree,
            onJour: (int j) => _maj(
              () => _autres[i] = (
                jour: j,
                minutes: _autres[i].minutes,
                duree: _autres[i].duree,
              ),
            ),
            onMinutes: (int? m) => _maj(
              () => _autres[i] = (
                jour: _autres[i].jour,
                minutes: m,
                duree: _autres[i].duree,
              ),
            ),
            onDuree: (int? d) => _maj(
              () => _autres[i] = (
                jour: _autres[i].jour,
                minutes: _autres[i].minutes,
                duree: d,
              ),
            ),
            onRetirer: () => _maj(() => _autres.removeAt(i)),
          ),
          Ecart.vLg,
        ],
        if (_autres.length < 6)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: const ValueKey<String>('classe-ajouter-creneau'),
              libelle: f.ajouterCreneauLigne,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              onPress: () => _maj(
                () => _autres.add((
                  jour: null,
                  minutes: null,
                  duree: _individuel?.dureeMinutes,
                )),
              ),
            ),
          ),
        Ecart.vXl,

        // 5. Seuil : deduit puis choisi, 1 a 6 (D7). Un cours individuel n'a
        // qu'une place ; son prix se regle ici.
        if (_prix case final Montant prix) ...<Widget>[
          TitreChamp(
            individuel.prixTitre,
            style: textes.titleMedium,
            obligatoire: true,
          ),
          Ecart.vXs,
          TexteSansCoupure(individuel.prixDetail, style: textes.bodySmall),
          Ecart.vMd,
          ChoixPrixCours(
            // Les raccourcis et le champ repartent du prix de ce public.
            key: ValueKey<String>('classe-prix-${_type.name}'),
            depart: _individuel!.prixPour(_type),
            prix: prix,
            onChange: (Montant p) => _maj(() => _prix = p),
          ),
        ] else ...<Widget>[
          TitreChamp(
            f.titreSeuil,
            style: textes.titleMedium,
            obligatoire: true,
          ),
          Ecart.vXs,
          TexteSansCoupure(f.seuilDetail, style: textes.bodySmall),
          Ecart.vMd,
          SelecteurEntier(
            // Repart de la valeur du parent quand le public la change.
            key: ValueKey<String>('classe-seuil-$_seuil'),
            proposees: _seuilsProposes,
            min: 1,
            max: 6,
            affichage: (int n) => f.seuilValeur(n: n),
            valeurInitiale: _seuil,
            onChange: (int? v) => _maj(() {
              _seuil = v;
              _seuilChoisi = true;
            }),
          ),
        ],
        Ecart.vXl,

        // Les alertes, allumees d'office (directeur, 31/12/2026).
        GroupeReglages(
          lignes: <LigneRubrique>[
            lignePaiementClasse(
              demande: _paiement,
              onChange: (bool v) => _maj(() => _paiement = v),
            ),
            ligneAlertesClasse(
              actives: _alertes,
              onChange: (bool v) => _maj(() => _alertes = v),
            ),
          ],
        ),
        Ecart.vXl,

        // 6. Nom : choisi par le serveur ; la direction le change ensuite («
        // Changer le nom »).
        TexteSansCoupure(
          f.nomAutomatique,
          key: const ValueKey<String>('classe-nom-automatique'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_erreur case final String erreur) ...<Widget>[
          Ecart.vMd,
          MessageAlerte(erreur),
          // Le maximum de Classes se releve dans les Regles.
          if (_plafondClasses) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: const ValueKey<String>('classe-refus-regles'),
              libelle: t.admin.groupes.refusCreation.releverMaximum,
              onPress: () {
                final GoRouter routeur = GoRouter.of(context);
                Navigator.of(context).pop();
                routeur.go(
                  Routes.reglagesRubrique(RubriqueReglages.classes.name),
                );
              },
            ),
          ],
        ],
        Ecart.vXxl,
        BasDeFeuille(
          libelle: _individuel == null
              ? t.admin.groupes.creerEnvoyer
              : individuel.creer,
          enCours: _envoi,
          horsLigne: f.horsLigne,
          onPress: () => _creer(choisi, fuseau.fuseau),
        ),
        Ecart.vMd,
        TexteSansCoupure(
          t.admin.groupes.journalisation,
          style: textes.bodySmall,
        ),
      ],
    );

    // Echap, le voile ou le retour ne perdent jamais une saisie sans le
    // demander.
    return PopScope(
      canPop: !_saisie || _fermeture,
      onPopInvokedWithResult: (bool fait, Object? _) {
        if (!fait) unawaited(_demanderAbandon());
      },
      child: contenu,
    );
  }

  /// Vrai des que la feuille porte un choix de la personne ; la fermer demande
  /// alors une confirmation.
  bool get _saisie =>
      _type != TypePublicGroupe.enfant ||
      _genre != null ||
      _enseignantId != null ||
      _sansEnseignant ||
      _jour != null ||
      _minutes != null ||
      _duree != null ||
      _autres.isNotEmpty ||
      _individuel != null ||
      _seuilChoisi;

  /// Vrai quand la feuille se ferme d'elle-meme (classe creee, ou abandon
  /// confirme) : le retour passe alors sans question.
  bool _fermeture = false;

  /// Demande s'il faut abandonner la saisie, et ferme la feuille si oui.
  Future<void> _demanderAbandon() async {
    final c1 = t.admin.groupes.c1;
    final bool abandon = await ConfirmDestructive.demander(
      context,
      question: c1.abandonQuestion,
      consequence: c1.abandonConsequence,
      libelleConfirmer: c1.abandonConfirmer,
      libelleAnnuler: c1.abandonContinuer,
    );
    if (!abandon || !mounted) return;
    setState(() => _fermeture = true);
    Navigator.of(context).pop();
  }

  /// Les creneaux libres de l'enseignant choisi, mis en avant (D6) : une
  /// puce par creneau, qui regle le jour et l'heure d'un coup.
  List<Widget> _creneauxLibres(EnseignantPropose e, TextTheme textes) {
    final f = t.admin.groupes.formulaire;
    final List<Creneau>? libres = e.creneauxLibres;
    if (libres == null) {
      return <Widget>[
        TexteSansCoupure(
          f.disponibilitesInconnues(deNom: deDevant(e.libelle)),
          style: textes.bodySmall,
        ),
      ];
    }
    if (libres.isEmpty) {
      return <Widget>[
        TexteSansCoupure(
          f.aucunCreneauLibre(nom: e.libelle),
          style: textes.bodySmall,
        ),
      ];
    }
    final List<Creneau> tries = <Creneau>[...libres]
      ..sort(
        (Creneau a, Creneau b) => a.jour != b.jour
            ? a.jour.compareTo(b.jour)
            : a.heure.compareTo(b.heure),
      );
    return <Widget>[
      TexteSansCoupure(
        f.creneauxLibresDe(deNom: deDevant(e.libelle)),
        style: textes.labelLarge,
      ),
      Ecart.vSm,
      // Choix de formulaire, pas un filtre : un creneau libre de l'enseignant.
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          for (final Creneau c in tries)
            FilterPill(
              key: ValueKey<String>('classe-libre-${c.jour}-${c.heure}'),
              libelle: nommerHeure((jour: c.jour, heure: c.heure)),
              retenue: _jour == c.jour && _minutes == c.heure * 60,
              onPress: () => _maj(() {
                _jour = c.jour;
                _minutes = c.heure * 60;
              }),
            ),
        ],
      ),
    ];
  }
}

/// Le detail d'un groupe : le partage des comptes rendus, puis ses membres.
class _FeuilleDetail extends ConsumerWidget {
  const _FeuilleDetail({required this.groupe, required this.onRetirer});

  final GroupeAdmin groupe;
  final void Function(String studentId, String prenom) onRetirer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<MembreGroupe>> membres = ref.watch(
      membresGroupeProvider(groupe.id),
    );
    // La famille de chaque membre, numero lu au toucher.
    final bool whatsapp = whatsappDansLesListes(ref);
    final bool gereSeances =
        ref
            .watch(capacitesDirectionProvider)
            .value
            ?.a(CapaciteDirection.seancesGerer) ??
        false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Le partage des comptes rendus, au meme endroit sur bureau
        // (inspecteur) et sur telephone (feuille).
        PaiementsClasse(classeId: groupe.id),
        InterrupteursClasse(classeId: groupe.id),
        SectionReglagesClasse(
          classeId: groupe.id,
          type: groupe.type,
          places: groupe.seuilMax,
          onVisites: () => _ouvrirObservation(context, ref, groupe),
          onChange: () => ref
            ..invalidate(groupesProvider)
            ..invalidate(pageClassesAdminProvider),
        ),
        Ecart.vMd,
        GroupePartageClasse(classeId: groupe.id, nomClasse: groupe.libelle),
        Ecart.vMd,
        // Les cahiers de la classe, en lecture seule.
        LienCahiersClasse(classeId: groupe.id),
        Ecart.vXl,
        // Ce que les creneaux de la classe croisent des prieres de
        // l'enseignant, sur 12 mois (lecture seule, un avertissement).
        BlocPriereClasse(classeId: groupe.id),
        Ecart.vXxl,
        Text(
          t.admin.groupes.detailMembres,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Ecart.vMd,
        switch (membres) {
          AsyncValue<List<MembreGroupe>>(hasValue: true) =>
            membres.requireValue.isEmpty
                ? Text(t.admin.groupes.detailAucunMembre)
                : Column(
                    children: <Widget>[
                      for (final MembreGroupe membre in membres.requireValue)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(membre.libelle),
                          trailing: MenuActions(
                            // Le menu d'une ligne ou d'un panneau, « ... ».
                            points: true,
                            objet: membre.libelle,
                            actions: <EntreeAction>[
                              EntreeAction(
                                libelle: t.admin.planClasse.dateAction,
                                onChoix: () => ouvrirDaterEntreeEtape(
                                  context,
                                  ref,
                                  studentId: membre.studentId,
                                  libelleEleve: membre.libelle,
                                  groupeId: groupe.id,
                                ),
                              ),
                              // L'historique des seances de l'eleve, le meme
                              // bloc que chez l'enseignant et le tuteur.
                              EntreeAction(
                                libelle: t.historiqueSeances.titre,
                                onChoix: () => AppBottomSheet.ouvrir<void>(
                                  context,
                                  titre: t.historiqueSeances.titre,
                                  constructeur: (BuildContext _) =>
                                      BlocHistoriqueSeances(
                                        eleveId: membre.studentId,
                                        lignesMax: 12,
                                        avecTitre: false,
                                      ),
                                ),
                              ),
                              if (gereSeances)
                                EntreeAction(
                                  libelle: t.absenceEleve.section.noter,
                                  onChoix: () => unawaited(
                                    ouvrirFeuilleAbsenceEleve(
                                      context,
                                      cible: (
                                        eleveId: membre.studentId,
                                        seanceId: null,
                                      ),
                                    ),
                                  ),
                                ),
                              if (whatsapp)
                                entreeEcrireWhatsapp(
                                  () => unawaited(
                                    ecrireSurWhatsapp(ref, (
                                      candidatureId: null,
                                      profilId: membre.studentId,
                                    )),
                                  ),
                                ),
                              EntreeAction(
                                libelle: t.admin.groupes.actionRetirer,
                                destructif: true,
                                onChoix: () =>
                                    onRetirer(membre.studentId, membre.libelle),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          AsyncValue<List<MembreGroupe>>(hasError: true) => Text(
            t.admin.groupes.erreur,
          ),
          _ => const Skeleton.liste(lignes: 3),
        },
        // Les sourates validees par erreur, que la direction retire sans limite
        // de temps (le serveur en decide).
        Ecart.vXxl,
        SouratesRetirablesClasse(
          groupeId: groupe.id,
          noms: <String, String>{
            for (final MembreGroupe m
                in membres.value ?? const <MembreGroupe>[])
              m.studentId: m.libelle,
          },
        ),
      ],
    );
  }
}

/// Le formulaire d'ajout d'un eleve a un groupe.
class _FeuilleAjout extends StatefulWidget {
  const _FeuilleAjout({required this.groupe, required this.onAjoute});

  final GroupeAdmin groupe;
  final VoidCallback onAjoute;

  @override
  State<_FeuilleAjout> createState() => _FeuilleAjoutEtat();
}

class _FeuilleAjoutEtat extends State<_FeuilleAjout> {
  final TextEditingController _motif = TextEditingController();

  /// L'eleve choisi dans la liste : plus d'identifiant tape.
  String? _eleveId;
  bool _envoi = false;
  String? _erreur;

  /// Vrai quand le motif manque : il se dit sous les puces.
  bool _motifManquant = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _ajouter(WidgetRef ref) async {
    final String? eleveId = _eleveId;
    final bool sansMotif = _motif.text.trim().isEmpty;
    // Bouton jamais grise (K-56) : il dit ce qui manque, chaque chose a sa
    // place (l'eleve sous la liste, le motif sous les puces).
    if (eleveId == null || sansMotif) {
      setState(() {
        _erreur = eleveId == null ? t.admin.groupes.manqueEleve : null;
        _motifManquant = sansMotif;
      });
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
      _motifManquant = false;
    });
    try {
      await ref
          .read(serviceGroupesProvider)
          .ajouterEleve(
            groupeId: widget.groupe.id,
            studentId: eleveId,
            motif: _motif.text.trim(),
          );
      widget.onAjoute();
      if (mounted) Navigator.of(context).pop();
    } catch (erreur) {
      setState(
        () =>
            _erreur = t.admin.groupes.ajouterErreur(message: _message(erreur)),
      );
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SelecteurPersonne(
            sorte: SortePersonne.eleve,
            // Les eleves, et l'adulte titulaire si la classe est adulte et de
            // son genre.
            personnes: ref.watch(
              elevesProposablesClasseProvider(widget.groupe.id),
            ),
            choisie: _eleveId,
            onChoix: (PersonneProposee p) => setState(() {
              _eleveId = p.id;
              _erreur = null;
            }),
            onReessayer: () => ref.invalidate(
              elevesProposablesClasseProvider(widget.groupe.id),
            ),
          ),
          Ecart.vLg,
          Text(
            t.admin.groupes.motifRequis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Ecart.vSm,
          SelecteurMotif(
            motifs: MotifsProposes.ajoutEleve(),
            controleur: _motif,
            libelleChamp: t.admin.groupes.champMotif,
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
            libelle: t.admin.groupes.ajouterEnvoyer,
            enCours: _envoi,
            onPress: () => _ajouter(ref),
          ),
          Ecart.vMd,
          Text(
            t.admin.groupes.journalisation,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Une feuille generique « motif requis, un bouton » : le retrait d'un eleve.
class _FeuilleMotif extends StatefulWidget {
  const _FeuilleMotif({
    required this.motifs,
    required this.libelleEnvoyer,
    required this.onEnvoyer,
    required this.messageErreur,
    required this.onSucces,
  });

  /// Les motifs proposes en puces, « Autre » en dernier.
  final List<String> motifs;
  final String libelleEnvoyer;
  final Future<void> Function(String motif) onEnvoyer;
  final String Function({required String message}) messageErreur;
  final VoidCallback onSucces;

  @override
  State<_FeuilleMotif> createState() => _FeuilleMotifEtat();
}

class _FeuilleMotifEtat extends State<_FeuilleMotif> {
  final TextEditingController _motif = TextEditingController();

  /// Pour ramener le focus sur les motifs quand il en manque un.
  final GlobalKey<SelecteurMotifEtat> _cleMotifs =
      GlobalKey<SelecteurMotifEtat>();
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
      // Le focus va sur la liste des motifs. Aucun motif n'est choisi a la
      // place de la personne.
      _cleMotifs.currentState?.focaliser();
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await widget.onEnvoyer(_motif.text.trim());
      widget.onSucces();
      if (mounted) Navigator.of(context).pop();
    } catch (erreur) {
      setState(() => _erreur = widget.messageErreur(message: _message(erreur)));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          t.admin.groupes.motifRequis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        // Une erreur du serveur se dit avant les motifs : le message « il
        // manque le motif » reste toujours juste au-dessus du bouton.
        if (_erreur != null) ...<Widget>[
          Ecart.vSm,
          Text(
            _erreur!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        Ecart.vSm,
        // Motif manquant : la liste des motifs est entouree d'un filet
        // d'alerte, en plus du message et du focus. L'anneau de focus ne se
        // peint qu'au clavier ; apres un clic, c'est ce filet qui montre ou
        // agir.
        DecoratedBox(
          key: const ValueKey<String>('feuille-motif-cadre'),
          decoration: BoxDecoration(
            borderRadius: AppRadius.arrondiSm,
            border: _motifManquant
                ? Border.fromBorderSide(
                    AppPalette.of(context).inkAlert
                        .asBorderSide(width: Pressable.epaisseurFocus),
                  )
                : null,
          ),
          child: Padding(
            padding: _motifManquant
                ? const EdgeInsets.all(AppSpacing.sm)
                : EdgeInsets.zero,
            child: SelecteurMotif(
              key: _cleMotifs,
              motifs: widget.motifs,
              controleur: _motif,
              libelleChamp: t.admin.groupes.champMotif,
              erreur: _motifManquant ? t.formulaire.motif.manque : null,
              onChange: (String _) => setState(() => _motifManquant = false),
            ),
          ),
        ),
        Ecart.vLg,
        ActionPrincipale(
          key: const ValueKey<String>('feuille-motif-envoyer'),
          libelle: widget.libelleEnvoyer,
          enCours: _envoi,
          onPress: _envoyer,
        ),
      ],
    );
  }
}

/// Un creneau de plus dans la creation d'une classe : le jour en puces, l'heure
/// et la duree en menus, et « Retirer ce creneau ».
class _LigneAutreCreneau extends StatelessWidget {
  const _LigneAutreCreneau({
    required this.numero,
    required this.jour,
    required this.minutes,
    required this.duree,
    required this.onJour,
    required this.onMinutes,
    required this.onDuree,
    required this.onRetirer,
    super.key,
  });

  final int numero;
  final int? jour;

  /// L'heure en minutes depuis minuit, au quart d'heure.
  final int? minutes;
  final int? duree;
  final ValueChanged<int> onJour;
  final ValueChanged<int?> onMinutes;
  final ValueChanged<int?> onDuree;
  final VoidCallback onRetirer;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final f = t.admin.groupes.formulaire;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TexteSansCoupure(f.creneauNumero(n: numero), style: textes.labelLarge),
        Ecart.vSm,
        // Choix de formulaire, pas un filtre : le jour d'un creneau de plus.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (int j = 1; j <= 7; j++)
              FilterPill(
                key: ValueKey<String>('classe-autre-$numero-jour-$j'),
                libelle: jourCapitalise(j),
                retenue: jour == j,
                onPress: () => onJour(j),
              ),
          ],
        ),
        Ecart.vSm,
        // Choix de formulaire, pas un filtre : l'heure d'un creneau de plus.
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            ConstrainedBox(
              constraints: contrainteChampHeureClasse(
                context,
                largeur: largeurChampHeureCreneauSuivant,
              ),
              child: ChampHeure.minutes(
                key: ValueKey<String>('classe-autre-$numero-heure'),
                libelle: f.heure,
                minutes: minutes,
                indice: t.horairesMinutes.indice,
                erreurIllisible: t.horairesMinutes.invalide,
                libelleMinutes: libelleHeureClasse,
                onChangeMinutes: onMinutes,
              ),
            ),
            MenuDureeCreneau(
              key: ValueKey<String>('classe-autre-$numero-duree'),
              duree: duree,
              onChoix: onDuree,
            ),
            ActionPrincipale(
              key: ValueKey<String>('classe-autre-$numero-retirer'),
              libelle: f.retirerCreneau(n: numero),
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              onPress: onRetirer,
            ),
          ],
        ),
      ],
    );
  }
}
