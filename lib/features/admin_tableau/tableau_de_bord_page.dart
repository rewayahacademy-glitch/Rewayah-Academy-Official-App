import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accueil/signaux_accueils.dart';
import '../../core/admin/service_admin.dart';
import '../../core/admin/sous_liens_coquille.dart';
import '../../core/alertes/alerte.dart';
import '../../core/alertes/port_alertes.dart';
import '../../core/candidature/attentes_recrutement.dart';
import '../../core/candidature/creneaux_direction.dart';
import '../../core/candidature/modeles_candidature.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/candidature/port_candidatures_direction.dart';
import '../../core/candidature/port_prevenir_candidats.dart';
import '../../core/capacites/revue_dossiers_depuis_validation.dart';
import '../../core/dossier/service_validation.dart';
import '../../core/fluidite/premier_contenu.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/port_compteurs.dart';
import '../../core/gestion_eleves/port_demandes_creneaux.dart'
    show nombreDemandesCreneauxATraiterProvider;
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/halo_lumiere.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../alertes/section_alertes.dart';
import '../com_messages/non_lus_messages.dart';
import 'activite_recente.dart';
import 'bento_vivant.dart';
import 'dernier_non_lu.dart';
import 'phrase_praxis.dart';

/// `ADM-01` : le centre de commande.
///
/// **Le zero s'affiche comme les autres valeurs** (invariant I9). Un compteur
/// qui disparait a zero laisse douter s'il a ete charge ou s'il est reellement
/// nul, et cette hesitation coute plus cher que la place qu'elle economise.
class TableauDeBordPage extends ConsumerStatefulWidget {
  /// Cree le centre de commande.
  const TableauDeBordPage({super.key, this.horloge = DateTime.now});

  /// D'ou vient l'instant courant.
  ///
  /// Injectable pour la meme raison que sur `ELV-02` et `TUT-01` : l'anciennete
  /// des lignes se dit en jours, et un test cale sur l'horloge de la machine
  /// changerait de resultat selon l'heure a laquelle la CI le lance.
  final DateTime Function() horloge;

  /// La date du jour, dans la case de Praxis (tablette et ordinateur).
  static const Key cleDate = BentoVivant.cleDate;

  /// Le lien « Les chiffres de l'academie », sous la grille (21/11/2026).
  static const Key cleChiffres = ValueKey<String>('tableau-chiffres');

  /// Le lien « Inviter une personne », sous la grille (29/11/2026).
  static const Key cleInviter = ValueKey<String>('tableau-inviter');

  /// La section « Eleves : a faire aujourd'hui » (LOT 3, lignes 22 et 23).
  static const Key cleEleves = ValueKey<String>('tableau-eleves');

  @override
  ConsumerState<TableauDeBordPage> createState() => _EtatTableauDeBord();
}

/// H7 (17/12/2026) : le premier contenu d'abord. A l'ouverture, la page ne
/// lit que ce qu'elle montre en premier (capacites, indicateurs, alertes,
/// deja lues par la coquille) ; les autres lectures (dossiers, recrutement,
/// courriels, messages, creneaux, candidatures) et les compteurs de la barre
/// ([attendrePremierContenu]) partent apres l'image ou les chiffres
/// s'affichent, ou leur echec. Chaque case garde son etat de chargement.
class _EtatTableauDeBord extends ConsumerState<TableauDeBordPage> {
  late final PremierContenu _passage = ref.read(premierContenuProvider);

  /// Vrai une fois le premier contenu affiche : les lectures secondaires
  /// sont demandees.
  bool _secondaire = false;

  /// Le plus long que les lectures secondaires attendent les chiffres (pilote,
  /// 18/12/2026) : la lecture des indicateurs n'a pas de delai de reponse ; si
  /// elle ne repond pas, la cloche, les messages et les compteurs de la barre
  /// partent quand meme apres ce temps, jamais retenus indefiniment.
  static const Duration _attenteMaxPremierContenu = Duration(seconds: 3);

  Timer? _garde;

  @override
  void initState() {
    super.initState();
    _passage.demander();
    _garde = Timer(_attenteMaxPremierContenu, _libererSecondaire);
  }

  @override
  void dispose() {
    _garde?.cancel();
    _passage.liberer();
    super.dispose();
  }

  /// Les lectures secondaires partent (une fois).
  void _libererSecondaire() {
    if (!mounted || _secondaire) return;
    _garde?.cancel();
    _passage.liberer();
    setState(() => _secondaire = true);
  }

  /// Apres l'image du premier contenu : les lectures secondaires partent.
  void _apresPremierContenu() {
    if (_secondaire) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (Duration _) => _libererSecondaire(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DateTime Function() horloge = widget.horloge;
    final bool secondaire = _secondaire;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    final AsyncValue<CapacitesDirection> lectureCapacites = ref.watch(
      capacitesDirectionProvider,
    );
    final CapacitesDirection? capacites = lectureCapacites.value;
    final bool peutInviter =
        capacites != null &&
        capacites.a(CapaciteDirection.equipeVoir) &&
        capacites.a(CapaciteDirection.equipeInviter);

    final AsyncValue<IndicateursAdmin> indicateurs = ref.watch(
      indicateursProvider,
    );
    if (indicateurs.hasValue || indicateurs.hasError) _apresPremierContenu();
    final IndicateursAdmin? valeurs = indicateurs.value;
    // H10-BIS : la file de « Dossiers à valider » (rien de ce que le parcours
    // des candidats compte deja), lue seulement quand le compteur dit qu'un
    // dossier attend : la case n'existe pas a zero.
    final AsyncValue<List<DossierAValider>> dossiers =
        secondaire && (valeurs?.dossiersAValider ?? 0) > 0
        ? ref.watch(dossiersAValiderProvider)
        : const AsyncLoading<List<DossierAValider>>();

    // A lire une seule fois pour tout l'apercu : l'anciennete de chaque ligne
    // se dit en jours par rapport au meme instant, sinon une ligne cramee par
    // la seconde changerait seule.
    final DateTime maintenant = horloge();

    // Les trois plus anciens dossiers, en apercu dans la grande tuile
    // (DASH_STRATEGIE §3.1, D6). K-47 (HL-A-6) : seulement des enseignants,
    // comme la file ADM-02 qu'ils ouvrent. Une personne, une ligne (sa piece
    // la plus ancienne), comme la page : H10-BIS, une personne a deux pieces
    // n'est comptee qu'une fois. Chaque nom ouvre SON dossier par `extra`,
    // jamais par l'URL (spec l.1933), et jamais le premier de la file
    // (modification UX n°2, D4 (a)).
    final Set<String> personnesVues = <String>{};
    final List<DossierAValider> plusAnciens = <DossierAValider>[
      for (final DossierAValider d
          in RevueDossiersDepuisValidation.enseignantsSeulement(
            dossiers.value ?? const <DossierAValider>[],
          ).toList()..sort(
            (DossierAValider a, DossierAValider b) =>
                a.deposeLe.compareTo(b.deposeLe),
          ))
        if (personnesVues.add(d.profilId)) d,
    ];
    // ALERTE-1 : une alerte urgente va en tete de la page, au-dessus de tout
    // autre contenu, jusqu'a son traitement. Sans alerte urgente, la section
    // suit les compteurs (D2 : agir, savoir, aller). Lit la capacite (le flux
    // des alertes), jamais un role.
    final List<Alerte>? alertes = ref.watch(alertesProvider).value;
    final bool urgence = (ref.watch(alertesUrgentesProvider) ?? 0) > 0;
    // H10-BIS : le nombre de personnes de la page qu'ouvre la case, une
    // seule definition au serveur (`dossiers_a_valider`) ; le compteur
    // (`indicateurs_direction`) tant que la file n'est pas lue.
    final int? dossiersAffiches = dossiers.hasValue
        ? personnesVues.length
        : valeurs?.dossiersAValider;

    // H10 (directeur, 18/12/2026 : « il affiche des doublons ») : une donnee,
    // un seul nombre sur la page, celui de la liste qu'ouvre sa case.
    //
    // « Demandes à trancher » : le nombre « a traiter » de la page Demandes de
    // creneaux, celui de la barre laterale (la meme lecture, partagee avec la
    // coquille : aucune lecture de plus). H10-BIS : plus de second nombre ;
    // sans la capacite, ou quand il ne se lit pas, la case ne s'affiche pas
    // (comme « Élèves à placer » ; l'ancien compteur des indicateurs comptait
    // les demandes d'avant les classes). Sa forme tant qu'il est en lecture,
    // jamais un nombre qui changerait a l'arrivee du bon.
    final bool capacitesEnLecture =
        !lectureCapacites.hasValue && !lectureCapacites.hasError;
    final bool voitClasses =
        capacites?.a(CapaciteDirection.classesVoir) ?? false;
    final AsyncValue<int?>? lectureATraiter = secondaire && voitClasses
        ? ref.watch(nombreDemandesCreneauxATraiterProvider)
        : null;
    final bool demandesEnLecture =
        capacitesEnLecture ||
        (voitClasses && !(lectureATraiter?.hasValue ?? false));
    final int? demandesVues = demandesEnLecture ? null : lectureATraiter?.value;

    // « Élèves à placer » : la vue « À placer » de la page Eleves, la meme
    // lecture que la section des eleves et la barre (deja demandee, apres le
    // premier contenu). Hors lecture (capacite absente, echec, serveur ancien)
    // la case ne s'affiche pas ; la section des eleves dit l'echec.
    final AsyncValue<CompteursGestion> lectureCompteurs = ref.watch(
      compteursGestionProvider,
    );
    final SituationsEleves? situations = lectureCompteurs.value?.situations;
    final int? elevesAPlacer = situations == null || situations.vide
        ? null
        : situations.aPlacer;
    final bool elevesEnLecture =
        !lectureCompteurs.hasValue && !lectureCompteurs.hasError;

    // LUMIERE-ACCUEILS 4 : les lumieres, depuis les seuls etats du serveur
    // (signalements, indicateurs) ; l'arbitre de `NavShell` fait tourner la
    // plus urgente, les autres restent en lueur fixe.
    // Les nombres que la page affiche : la lumiere et Praxis les suivent.
    final List<SignalAccueil<MotifDirection>> signaux = signauxDirection(
      alertes: alertes,
      indicateurs: valeurs,
      // Le chiffre de la case « Dossiers à valider ».
      dossiersAffiches: dossiersAffiches,
      // H10 : « Demandes à trancher » s'allume sur le nombre affiche.
      demandes: demandesVues,
    );
    NatureHalo? lumiere(MotifDirection motif) {
      for (final SignalAccueil<MotifDirection> x in signaux) {
        if (x.motif == motif) return x.nature;
      }
      return null;
    }

    final Widget sectionAlertes = SectionAlertes(
      lumiere: lumiere(MotifDirection.signalement),
      // H19-G (direction S2-11) : l'objet d'une alerte, et la page des
      // alertes, s'empilent ; le retour rend le tableau de bord.
      onOuvrir: (String chemin) =>
          unawaited(GoRouter.of(context).push<void>(chemin)),
      onVoirTout: () =>
          unawaited(GoRouter.of(context).push<void>(Routes.adminAlertes)),
    );

    // La phrase calme n'est vraie que si les quatre files d'action sont
    // vides, et qu'aucune alerte urgente ou importante n'est ouverte.
    // Incidents et acces echus, rapports sans action, n'y comptent pas. Un
    // nombre encore en lecture, ou qui ne s'est pas lu, n'est jamais un zero.
    // Sans situations servies (capacite absente, serveur ancien), la file
    // des eleves a placer n'est pas celle de cette personne.
    final bool aucunAPlacer =
        elevesAPlacer == 0 ||
        (lectureCompteurs.hasValue && elevesAPlacer == null);
    // De meme, sans la capacite des classes, les demandes ne sont pas les
    // siennes.
    final bool aucuneDemande =
        demandesVues == 0 || (!capacitesEnLecture && !voitClasses);
    final bool calme =
        indicateurs.hasValue &&
        dossiersAffiches == 0 &&
        aucuneDemande &&
        aucunAPlacer &&
        valeurs!.rapportsManquants == 0 &&
        !(alertes ?? const <Alerte>[]).any(
          (Alerte a) => a.gravite != GraviteAlerte.info,
        );

    // VIVANT (20/11/2026) : une seule page, une seule grammaire. Chaque case
    // lit une lecture qui existe deja ; une lecture absente (capacite
    // indisponible : `hasValue` faux) n'affiche pas sa case. Praxis dit le
    // blocage du moment, calcule sur ces seuls compteurs (`phrase_praxis`).
    final AttentesRecrutement? attentes = secondaire
        ? ref.watch(attentesRecrutementProvider).value
        : null;
    final AsyncValue<EtatFileCourriels>? lectureCourriels = secondaire
        ? ref.watch(etatFileCourrielsProvider)
        : null;
    final EtatFileCourriels? courriels = lectureCourriels?.value;
    // L'outil « E-mails » remplace la case des courriels quand elle ne se lit
    // pas : il n'apparait qu'une fois la lecture finie sans valeur, jamais
    // pendant qu'elle se fait (il disparaissait a l'arrivee de la case).
    final bool sansCaseCourriels =
        lectureCourriels != null &&
        !lectureCourriels.hasValue &&
        (lectureCourriels.hasError || !lectureCourriels.isLoading);
    final int? messagesNonLus = secondaire
        ? ref.watch(nonLusMessagesProvider).value
        : null;
    final (String, String)? dernierMessage = (messagesNonLus ?? 0) > 0
        ? ref.watch(dernierNonLuProvider).value
        : null;
    // Les creneaux ne se lisent que la ou le recrutement se lit.
    final List<CreneauDirection>? creneaux = attentes == null
        ? null
        : ref.watch(creneauxDirectionProvider).value;
    // La file des pieces : lue seulement quand une piece attend (chaque
    // lecture de la file est journalisee au serveur). PE-LISTE-CANDIDATURES :
    // le serveur la trie de la plus ancienne a la plus recente
    // (`requetePieces`) : la premiere page commence par les plus anciennes,
    // quelle que soit la longueur de la file.
    final PageCandidatures? pagePieces =
        (attentes?.pieceAValider.nombre ?? 0) > 0
        ? ref.watch(pageCandidaturesProvider(requetePieces)).value
        : null;
    final List<LigneCandidature>? pieces = pagePieces?.lignes;
    // Les visages des trois plus anciens d'un etat : les trois premieres
    // lignes de sa file triee par anciennete au serveur (`requeteEtat`), une
    // lecture de 3 lignes affichees quel que soit le nombre de personnes.
    final Map<EtatCandidature, List<String>> visages =
        <EtatCandidature, List<String>>{};
    if (attentes != null) {
      for (final EtatCandidature etat in ParcoursCandidats.chemin) {
        if (attentes.etat(etat).nombre <= 0) continue;
        final PageCandidatures? page = ref
            .watch(pageCandidaturesProvider(requeteEtat(etat)))
            .value;
        if (page == null) continue;
        visages[etat] = <String>[
          for (final LigneCandidature l in page.lignes.take(3)) l.nomComplet,
        ];
      }
    }
    // 3. ALLER : au telephone, le menu ne montre pas les pages d'un domaine ;
    // les destinations qui n'ont que l'Accueil pour entree restent, dans une
    // case d'outils (jamais une liste a part). Sur tablette et ordinateur,
    // le panneau de navigation les porte toutes (NAV-SOUS-LIENS) : la case
    // ne s'affiche pas. Les E-mails n'y sont pas repetes quand leur case est
    // lue.
    //
    // H10 : une destination, une seule entree. « Classes à ouvrir » ouvrait
    // la page de la case « Demandes à trancher » ; « Pilotage des horaires »
    // ouvrait la page Classes (sa vue « Par horaire » s'y choisit) : l'outil
    // « Classes » suffit.
    final List<OutilAccueil> tousLesOutils = <OutilAccueil>[
      // L2-05 : les creneaux de la vitrine.
      (
        cle: const ValueKey<String>('tableau-offres'),
        icone: AppIcons.creneaux,
        libelle: t.admin.tableau.outilsOffres,
        adresse: Routes.adminOperationsOffres,
      ),
      // AVIS-PUBLICS : les liens de collecte des avis, et leur moderation.
      (
        cle: const ValueKey<String>('tableau-avis'),
        icone: AppIcons.etoile,
        libelle: t.avis.admin.outil,
        adresse: Routes.adminOperationsAvis,
      ),
      // COURRIELS-1 : seulement si la case des courriels n'est pas la.
      if (sansCaseCourriels)
        (
          cle: const ValueKey<String>('tableau-courriels'),
          icone: AppIcons.envoyerMessage,
          libelle: t.courriels.admin.outil,
          adresse: Routes.adminOperationsCourriels,
        ),
      // DASH-ADM-PLANNING : les seances de la semaine, toutes classes.
      (
        cle: const ValueKey<String>('tableau-planning'),
        icone: AppIcons.planningGlobal,
        libelle: t.admin.tableau.outilsPlanning,
        adresse: Routes.adminOperationsPlanning,
      ),
      (
        cle: null,
        icone: AppIcons.classes,
        libelle: t.admin.groupes.titre,
        adresse: Routes.adminOperationsGroupes,
      ),
      // COM-F-b (UX_REV-03, QUESTIONS Q4) : sans cette entree, au telephone,
      // les Communications ne s'atteignent que par la recherche.
      (
        cle: const ValueKey<String>('tableau-communications'),
        icone: AppIcons.annonce,
        libelle: t.com.socle.navigation.communications,
        adresse: Routes.adminOperationsCommunications,
      ),
      (
        cle: null,
        icone: AppIcons.profil,
        libelle: t.admin.tableau.outilsComptes,
        adresse: Routes.adminPersonnesComptes,
      ),
      (
        cle: null,
        icone: AppIcons.controleQualite,
        libelle: t.admin.tableau.outilsAccesAgents,
        adresse: Routes.adminSecuriteAuditAccesAgents,
      ),
    ];
    final bool outilsDansPanneau = SousLiensCoquille.couvre(context, <String>[
      for (final OutilAccueil o in tousLesOutils) o.adresse,
    ]);
    final bool outilsVisibles =
        !outilsDansPanneau &&
        MediaQuery.sizeOf(context).width < BentoVivant.seuilDeux;

    final Widget vivant = indicateurs.hasValue
        ? BentoVivant(
            maintenant: maintenant,
            indicateurs: valeurs!,
            demandes: demandesVues,
            demandesEnLecture: demandesEnLecture,
            elevesAPlacer: elevesAPlacer,
            elevesEnLecture: elevesEnLecture,
            dossiers: dossiersAffiches ?? 0,
            // K-47 : des noms d'enseignants, comme la file qu'ouvre la case.
            // Chaque nom ouvre SON dossier par `extra`, jamais par l'URL
            // (spec l.1933), et jamais le premier de la file (modification
            // UX n°2, D4 (a)). La file illisible (genre du lecteur inconnu)
            // n'emporte que les noms.
            nomsDossiers: <NomDossier>[
              for (final DossierAValider d in plusAnciens.take(3))
                (
                  libelle:
                      '${d.libelleCourt} · '
                      '${_anciennete(maintenant, d.deposeLe)}',
                  onOuvrir: () => unawaited(
                    GoRouter.of(context).push<void>(
                      Routes.adminPersonnesDossiers,
                      extra: d.profilId,
                    ),
                  ),
                ),
            ],
            dossiersErreur: dossiers.hasError
                ? t.admin.tableau.apercuErreur
                : null,
            activite: ({required bool deuxColonnes}) =>
                ActiviteRecente(deuxColonnes: deuxColonnes),
            attentes: attentes,
            courriels: courriels,
            creneaux: creneaux,
            pieces: pieces,
            piecesPlusAncienneDabord: pieces != null,
            visages: visages,
            messagesNonLus: messagesNonLus,
            dernierMessage: dernierMessage,
            date: _dateDuJour(maintenant),
            lumieres: <MotifDirection, NatureHalo?>{
              for (final MotifDirection m in MotifDirection.values)
                m: lumiere(m),
            },
            // Sans alerte urgente, les alertes ouvertes suivent les cases.
            // Une source absente ou une liste vide ne montre rien ici : la
            // page des alertes (icone de l'en-tete) dit ces etats.
            alertes: !urgence && (alertes?.isNotEmpty ?? false)
                ? sectionAlertes
                : null,
            outils: outilsVisibles ? tousLesOutils : const <OutilAccueil>[],
            phrase: PhrasePraxis.depuis(
              calme: calme,
              entretiensAPlanifier: attentes
                  ?.etat(EtatCandidature.entretienAPlanifier)
                  .nombre,
              creneauxOuverts: attentes?.creneauxOuverts,
              pieces: attentes?.pieceAValider.nombre,
              dossiers: dossiersAffiches,
              demandes: demandesVues,
              messages: messagesNonLus,
            ),
          )
        : indicateurs.hasError
        // Une seule source pour les chiffres de la grille : une phrase a la
        // place de toute la grille, jamais des cases a 0 (D10). L'encre
        // d'alerte, jamais la paire : `surfaceAlert` ecrit en blanc.
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: <Widget>[
              Text(
                t.admin.tableau.compteursErreur,
                style: palette.inkAlert.applyTo(
                  textes.bodySmall ?? const TextStyle(),
                ),
              ),
              const ActiviteRecente(),
            ],
          )
        // La forme de la grille, pour que la page ne saute pas (D11).
        : const _SqueletteBento();

    return PageShell(
      // VIVANT : plus de titre ni de sous-titre, la case de Praxis est
      // l'en-tete de la page (« Bonjour. » y est le titre lu en premier).
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // ALERTE-1 : une alerte urgente va en tete, avant tout.
          if (urgence) ...<Widget>[sectionAlertes, Ecart.vXxl],
          vivant,
          // LOT 3 (lignes 22, 23) : le tableau de bord parle des eleves, avec
          // les nombres de la page Eleves ; chaque nombre ouvre sa liste.
          const _AFaireEleves(),
          // CHIFFRES-ACADEMIE (directeur, 21/11/2026 : il ne trouvait pas la
          // page) : une entree visible a toutes les largeurs, en plus du
          // dernier sous-lien d'Operations, qui ne se voit que dans ce
          // domaine, et de la recherche.
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: TableauDeBordPage.cleChiffres,
              alignerEnDebut: true,
              icone: AppIcons.tableauDeBord,
              libelle: t.admin.chiffres.lien,
              onPress: () => unawaited(
                GoRouter.of(context).push<void>(Routes.adminOperationsChiffres),
              ),
            ),
          ),
          // EQUIPE-INVITER (29/11/2026) : le directeur ne retrouvait plus
          // « Inviter ». Une entree ici, pour qui peut voir l'equipe ET inviter :
          // elle ouvre la feuille de la page Equipe, il n'y en a qu'une.
          if (peutInviter) ...<Widget>[
            Ecart.vSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: TableauDeBordPage.cleInviter,
                alignerEnDebut: true,
                icone: AppIcons.profil,
                libelle: t.ge.equipe.invitation.inviterUnePersonne,
                onPress: () => unawaited(
                  GoRouter.of(context)
                      .push<void>(RoutesGestionEleves.equipeInviter()),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// « Eleves : a faire aujourd'hui » : les acces coupes pour paiement, qui
/// ouvrent leur liste filtree ; puis l'effectif. Rien quand un serveur plus
/// ancien ne sert pas les situations ; une forme en chargement, une phrase et
/// « Reessayer » en echec (verificateur de #951 : chaque etat a son rendu).
///
/// H10 (directeur, 18/12/2026 : « il affiche des doublons ») : « À placer »
/// est la case « Élèves à placer » de la grille, et « Demandes d'horaire en
/// attente » la case « Demandes à trancher » : ils n'y sont plus repetes.
class _AFaireEleves extends ConsumerWidget {
  const _AFaireEleves();

  /// La phrase d'echec de la lecture des nombres.
  static const Key cleEchec = ValueKey<String>('tableau-eleves-echec');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lecture = ref.watch(compteursGestionProvider);
    final k = t.admin.tableau.eleves;
    final TextTheme textes = Theme.of(context).textTheme;
    Widget cadre(List<Widget> enfants) => Padding(
      key: TableauDeBordPage.cleEleves,
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: <Widget>[
          Text(k.titre, style: textes.titleMedium),
          ...enfants,
        ],
      ),
    );
    if (!lecture.hasValue) {
      if (lecture.hasError) {
        return cadre(<Widget>[
          Text(k.echec, key: cleEchec, style: textes.bodyMedium),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              alignerEnDebut: true,
              fleche: false,
              libelle: t.commun.reessayer,
              onPress: () => ref.invalidate(compteursGestionProvider),
            ),
          ),
        ]);
      }
      return cadre(const <Widget>[Skeleton.texte(lignes: 2)]);
    }
    final SituationsEleves? s = lecture.value?.situations;
    if (s == null || s.vide) return const SizedBox.shrink();
    Widget lien(String vue, String libelle) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: LienFleche(
        key: ValueKey<String>('tableau-eleves-$vue'),
        alignerEnDebut: true,
        libelle: libelle,
        onPress: () => unawaited(
          GoRouter.of(context)
              .push<void>('${RoutesGestionEleves.eleves}?vue=$vue'),
        ),
      ),
    );
    final int aPlacer = s.aPlacer ?? 0;
    final int demandes = s.demandes ?? 0;
    final int bloques = s.bloques ?? 0;
    return cadre(<Widget>[
      if (bloques > 0) lien('suspendus', k.bloques(n: '$bloques')),
      // « Rien a faire » reste vrai pour les trois files, meme celles que la
      // grille montre.
      if (aPlacer + demandes + bloques == 0)
        Text(k.rien, style: textes.bodyMedium),
      Text(
        k.effectif(
          tous: '${s.tous ?? 0}',
          enClasse: '${s.enClasse ?? 0}',
          enPause: '${s.enPause ?? 0}',
        ),
        style: textes.bodyMedium,
      ),
    ]);
  }
}

/// « lundi 5 octobre 2026 » : la date du jour de l'en-tete (ADMIN-SHELL-01).
String _dateDuJour(DateTime jour) => enTeteArabe(
  t.historique.dateLongue(
    jourSemaine: t.commun.dates.jours[jour.weekday - 1].toLowerCase(),
    jour: jour.day,
    mois: t.commun.dates.mois[jour.month - 1],
    annee: jour.year,
  ),
);

/// La forme de la grille le temps de la premiere lecture : la grande case,
/// puis deux rangs de cases (D11, DESIGN-GOV §4 bis.6 regle 3).
class _SqueletteBento extends StatelessWidget {
  const _SqueletteBento();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.lg,
    children: <Widget>[
      Skeleton.tuileBento(hauteur: 240),
      Row(
        spacing: AppSpacing.lg,
        children: <Widget>[
          Expanded(child: Skeleton.tuileBento()),
          Expanded(child: Skeleton.tuileBento()),
        ],
      ),
      Row(
        spacing: AppSpacing.lg,
        children: <Widget>[
          Expanded(child: Skeleton.tuileBento()),
          Expanded(child: Skeleton.tuileBento()),
        ],
      ),
    ],
  );
}

/// Depuis quand une ligne attend, dit en jours, jamais en heures : une ligne
/// deposee ce matin et une deposee la veille se lisent d'un coup d'oeil.
String _anciennete(DateTime maintenant, DateTime depuis) =>
    switch (maintenant.difference(depuis).inDays) {
      <= 0 => t.admin.tableau.attenteAujourdhui,
      1 => t.admin.tableau.attenteUnJour,
      final int jours => LibellesGroupe.insecable(
        t.admin.tableau.attenteJours(jours: jours),
      ),
    };
