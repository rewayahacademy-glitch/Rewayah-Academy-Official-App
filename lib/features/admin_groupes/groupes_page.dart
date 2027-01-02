import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/port_classes_admin.dart';
import '../../core/admin/service_groupes.dart';
import '../../core/admin/service_plan_classe.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/dossier_classe.dart';
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../absences_eleve/feuille_absence_eleve.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show ecrireSurWhatsapp, entreeEcrireWhatsapp, whatsappDansLesListes;
import '../admin_classes/ligne_vers_classe.dart' show classeListeDeLigne;
import '../admin_fusion/feuilles_fusion.dart';
import '../cours_direct/carte_cours_direct.dart';
import '../cours_direct/feuille_remplacer.dart';
import '../fiche_groupe/sourates_retirables_classe.dart';
import '../point_seance/historique_seances.dart';
import '../priere_serveur/bloc_priere_classe.dart';
import 'affecter_enseignant_classe.dart';
import 'cahiers_classe.dart';
import 'cours_individuel_classe.dart';
import 'dossier_classe_sections.dart';
import 'feuille_observation_groupe.dart';
import 'feuille_reglages_classe.dart';
import 'interrupteurs_classe.dart';
import 'niveau_classe.dart';
import 'paiements_classe.dart';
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
          onAjouter: () => _ouvrirAPlacer(context),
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
    onChoix: () => _ouvrirAPlacer(context),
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

/// « Ajouter un eleve » mene a ceux qui attendent : un eleve se place a un seul
/// endroit, dans une classe qui existe ou chez un enseignant.
void _ouvrirAPlacer(BuildContext context) =>
    unawaited(context.push<void>(RoutesGestionEleves.aPlacer));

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
