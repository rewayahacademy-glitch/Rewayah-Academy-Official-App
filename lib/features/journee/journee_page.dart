/// `ENS-02` Aujourd'hui : la journee de l'enseignant (EN-2, planche 1).
///
/// **Quatre blocs, pas un de plus** (K-42) : la carte « Prochaine seance »,
/// « Ma journee », « A terminer » (trois au plus) et « Alertes utiles », cette
/// derniere rendue seulement quand elle n'est pas vide. La ligne
/// « Communaute enseignants » (QUESTIONS Q2) n'est pas un bloc : son
/// emplacement ([EntreeCommunaute], voie COM-COMU) est pose a la fin de « Ma
/// journee », toujours rendu. Sur bureau, deux
/// colonnes a partir de 840 de largeur utile divisee par le facteur de texte :
/// a gauche ce qui vient (carte puis journee), a droite ce qui reste a faire.
/// L'ordre de lecture reste celui du mobile.
///
/// Retires d'EN-2 (00_MAQUETTES §2, planche 1) : « Eleves en attente » (ancien
/// matching, E1), « Cours individuel » (une seance est celle d'une Classe), la
/// cloche de la maquette, la ligne « Bonjour... » et la pastille « Confirmee ».
/// La page ne pose aucune cloche : celle de l'enseignant est portee par sa
/// coquille, sur chaque page (COM-F, reponse Q5 du directeur du 04/10).
///
/// **Cours, pauses et prieres sont des entrees de meme nature** dans « Ma
/// journee » : le gabarit `TimelineRow` est le meme pour les trois sortes.
///
/// **La carte suit E11** : une ligne de contexte calme, puis un seul bouton
/// qui evolue. Le modele `EmplacementEntree` (CL-4) est reutilise sans fork :
/// [emplacementJournee] ne fait que donner un bouton aux etats ou CL-4 pose une
/// simple ligne (avant la fenetre, apres la seance). Le pre-vol ne se fait plus
/// ici : il appartient a la preparation de la Classe (CL-4).
///
/// **Le cahier a terminer (K-45)** : tout espace qui regroupe des cahiers a
/// terminer porte le point de rappel ([PointRappel]), et une phrase qui aide
/// plutot qu'elle ne reproche.
///
/// Depuis le pivot du 19 septembre 2026, l'ecran lit
/// `seancesEnseignantProvider`, une entree par seance de Classe. Les heures
/// affichees sont celles du fuseau du profil de l'enseignant ([chezMoi],
/// FUSEAUX 04/11/2026), sinon celles de l'appareil : une seule heure, la
/// sienne, puisqu'aucune ne concerne ici un interlocuteur.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/accueil/signaux_accueils.dart';
import '../../core/domain/enums.dart';
import '../../core/enseignant/absence_remplacement.dart';
import '../../core/enseignant/carte_seance.dart';
import '../../core/enseignant/cta_seance.dart';
import '../../core/enseignant/depot_cahiers.dart'
    show cahiersEnFileProvider, soumissionCahierProvider;
import '../../core/enseignant/eleves_a_savoir.dart'
    show EleveASavoir, jeSuisEnSalleProvider;
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/port_remplacements.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/fraicheur/ecran_garde.dart';
import '../../core/i18n/dates_appareil.dart' show jourDansLaPhrase;
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart'
    show enTeteArabe, isolerSens, phraseAvecValeur;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/lieu/ligne_ecart_ville.dart';
import '../../core/livres/moteur_livres.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/planning/journee.dart';
import '../../core/planning/service_planning.dart';
import '../../core/point_seance/coffre_cahiers.dart';
import '../../core/point_seance/envois_cahier.dart';
import '../../core/point_seance/phrase_point_envoye.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/presence/retard_en_direct.dart';
import '../../core/presence/service_presence.dart';
import '../../core/priere/pause_prevue.dart';
import '../../core/priere/service_priere.dart';
import '../../core/regles/service_regles.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_groupe/rejoindre_classe.dart';
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/emplacement_entree.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/port_horloge_seance.dart'
    show depassementClasseProvider;
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/video/pre_vol.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/halo_lumiere.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/lumiere_autour.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/point_rappel.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/timeline_row.dart';
import '../accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider;
import '../accueil_famille/bascule_serveur.dart' show heureDejaServeur;
import '../admin_candidature/entretiens_du_jour.dart';
import '../admin_equipe_direction/bandeau_invitation_equipe.dart';
import '../admin_groupes/genre_classe_libelles.dart' show libellePublicClasse;
import '../bienvenue_enseignant/carte_bienvenue_equipe.dart';
import '../com_communaute/entree_communaute.dart';
import '../fiche_groupe/preparation_seance.dart'
    show PreparationSeance, preparationSeanceProvider;
import '../installer/installer_page.dart' show LienInstallerApplication;
import '../remplacements/remplacements_page.dart'
    show titreRemplacementPreparation, titreRemplacementUrgent;
import '../revenus_enseignant/entree_revenus.dart';
import '../tc_espace_groupe/carte_session.dart' show EmplacementEntreeVue;
import 'absence_remplacement_vue.dart';
import 'avant_de_rentrer.dart' show effectifLisible;
import 'carte_nouvelle_date.dart';
import 'ses_eleves.dart';

/// Combien de cahiers « A terminer » montre au plus (planche 1).
const int maximumATerminer = 3;

/// Combien d'alertes individuelles de presence la page montre a la fois.
///
/// Deux lignes se lisent d'un coup d'oeil avant un cours ; au dela, un lien dit
/// combien d'autres attendent et ouvre [Routes.enseignantAlertes].
const int maximumAlertes = 2;

/// Combien de remplacements confirmes la Journee montre au plus (D6) ; au
/// dela, « Voir tout » ouvre [Routes.enseignantRemplacements].
const int maximumRemplacements = 3;

/// L'horloge de la page. En production, l'heure de l'appareil ; la
/// demonstration (`/demo/enseignant`) la fixe au lundi 28 septembre 2026.
final Provider<DateTime Function()> maintenantJourneeProvider =
    Provider<DateTime Function()>((Ref _) => DateTime.now);

/// L'heure ou l'enseignant agit : celle du serveur des qu'elle est lue, a
/// defaut celle de l'appareil ([maintenantJourneeProvider]).
///
/// Aujourd'hui, le halo, Mes classes et les remplacements la lisent : un
/// telephone en retard d'une heure disait « Preparer » a l'heure du cours, un
/// telephone en avance disait la seance terminee.
final Provider<DateTime Function()> heureEnseignantProvider =
    Provider<DateTime Function()>((Ref ref) {
      final DateTime Function() appareil = ref.watch(maintenantJourneeProvider);
      final AncreServeur? ancre = ref.watch(ancreServeurMesureeProvider).value;
      return ancre == null ? appareil : () => ancre.a(appareil()).toLocal();
    });

/// **La file des cahiers se rejoue ici** (L2-03) : une fois a l'ouverture,
/// apres le premier rendu, puis a chaque retour du reseau (hors ligne vers en
/// ligne). Un cahier qui reste en file n'est pas une erreur pour l'enseignant.
class JourneePage extends ConsumerStatefulWidget {
  /// Cree l'ecran de la journee.
  const JourneePage({super.key});

  @override
  ConsumerState<JourneePage> createState() => _JourneePageEtat();
}

class _JourneePageEtat extends ConsumerState<JourneePage> {
  ProviderSubscription<AsyncValue<bool>>? _reseau;

  /// Le retour local de la file rejouee (L2-03), `null` quand rien n'a ete envoye.
  String? _retour;

  @override
  void initState() {
    super.initState();
    _reseau = ref.listenManual<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      if ((avant?.value ?? false) && apres.value == false) {
        _rejouerCahiers();
      }
    });
    // Apres le premier rendu : l'ecran s'affiche sans attendre la file.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        _rejouerCahiers();
      }
    });
  }

  @override
  void dispose() {
    _reseau?.close();
    super.dispose();
  }

  Future<void> _rejouerCahiers() async {
    try {
      final int n = await ref.read(soumissionCahierProvider).rejouer();
      if (n > 0 && mounted) {
        setState(() => _retour = t.enseignant.journee.cahiersEnvoyes(n: n));
      }
    } on Object catch (erreur) {
      // La file garde le cahier : rien ne s'affiche, l'ecran reste intact.
      journalDev('rejeu des cahiers differe : $erreur');
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime Function() lire = ref.watch(heureEnseignantProvider);
    // Les heures de la page passent par `heureChezMoi`, qui lit le fuseau du
    // profil pose par [monHorlogeProvider]. La page ecoute ce provider
    // elle-meme : quand le fuseau arrive apres son premier rendu, elle se
    // redessine, au lieu de garder l'heure de l'appareil (l'ecoute de
    // `app.dart` ne redessine pas une page `const`).
    ref.watch(monHorlogeProvider);
    // Un seul `PageShell`, quel que soit l'etat : le titre ne disparait pas
    // pendant une charge, et le bandeau hors ligne du shell coiffe la page. Les
    // bascules de chaque seance (ouverture a T-20, debut, fin) se voient a
    // l'instant exact, sans recharger.
    final List<SeanceEnseignant> seances =
        ref.watch(seancesEnseignantProvider).value ??
        const <SeanceEnseignant>[];
    // Une seance prevue, les polices du Coran se prechargent avant l'appel
    // (tache de fond, appareil libre, jamais pendant l'appel).
    if (seances.isNotEmpty) prechargerLivresAvantSeance(ref);
    // T-5 a l'heure du serveur, lue par `ancre.a()` (une seule lecture par
    // session).
    final AncreServeur? ancre = ref.watch(ancreServeurMesureeProvider).value;
    return CadenceSeance(
      lire: lire,
      instants: <DateTime>[
        for (final SeanceEnseignant s in seances)
          ...basculesSeance(
            s.debut,
            s.fin,
            grace: ref.watch(depassementClasseProvider(s.groupeId)),
          ),
      ],
      entreesServeur: <DateTime>[
        for (final SeanceEnseignant s in seances) entreeSeance(s.debut),
      ],
      heureServeur: heureDejaServeur(ancre),
      constructeur: (DateTime maintenant) => PageShell(
        titre: t.enseignant.journee.titre,
        // Sans fuseau de profil lu, les heures sont celles de l'appareil :
        // l'ecran le dit.
        sousTitre: estHeureDeLAppareil(maintenant)
            ? LibellesGroupe.joindre(
                dateLisible(maintenant),
                t.tuteur.accueil.heureAppareil,
              )
            : dateLisible(maintenant),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            LocalFeedback(message: _retour, nature: NatureAvis.reussite),
            // SALLE2-ENTRETIEN : l'entretien que mene cette personne, et sa
            // porte. Rien sans entretien du jour.
            const EntretiensDuJour(),
            // L'invitation de la direction a rejoindre l'equipe, avec «
            // Accepter » et « Refuser ». Rien sans invitation en attente.
            const BandeauInvitationEquipe(),
            // La ville hors du pays declare, dite tant qu'elle n'est ni
            // corrigee ni confirmee ; « Corriger ma ville » ouvre la page de la
            // ville, qui revient ici. Rien sinon.
            LigneEcartVille(
              onCorriger: () => GoRouter.of(context).push<void>(Routes.ville),
            ),
            // Une ligne discrète, rendue seulement sur un téléphone où
            // l'application n'est pas installée ; les alertes urgentes restent
            // au-dessus.
            const LienInstallerApplication(ecartApres: Ecart.vSm),
            _Corps(maintenant: maintenant),
          ],
        ),
      ),
    );
  }
}

/// Le corps : quatre lectures, puis la composition.
class _Corps extends ConsumerWidget {
  const _Corps({required this.maintenant});

  final DateTime maintenant;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LectureAncienne(
    valeurs: <AsyncValue<Object?>>[ref.watch(seancesEnseignantProvider)],
    onReessayer: () => ref.invalidate(seancesEnseignantProvider),
    child: _contenu(context, ref),
  );

  Widget _contenu(BuildContext context, WidgetRef ref) {
    final String? monId = ref.watch(sessionProvider).profileId;
    if (monId == null) return const _Squelette();

    final AsyncValue<List<SeanceEnseignant>> seances = ref.watch(
      seancesEnseignantProvider,
    );
    // La pause vient de `regle_effective()`, jamais d'une constante.
    final AsyncValue<int> pause = ref.watch(
      valeurRegleProvider((profilId: monId, cle: CleRegle.pauseEntreCours)),
    );
    final AsyncValue<List<CahierEnRetard>> retards = ref.watch(
      cahiersEnRetardProvider,
    );

    // Le bouton d'apres cours choisit entre le point et le cahier : sans cette
    // lecture, il changerait de mot sous le doigt.
    final AsyncValue<EtatsPoints> etatsPoints = ref.watch(etatsPointsProvider);

    final bool premiereCharge =
        <AsyncValue<Object?>>[seances, pause, retards, etatsPoints].any(
          (AsyncValue<Object?> lecture) =>
              !lecture.hasValue && !lecture.hasError && lecture.isLoading,
        );
    if (premiereCharge) return const _Squelette();

    // Une relecture ratee ne remplace pas un ecran deja juste ; un refus, oui.
    if (erreurARemplacer(seances)) {
      return EmptyState(
        message: t.enseignant.journee.erreur,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: () => ref.invalidate(seancesEnseignantProvider),
      );
    }

    final List<SeanceEnseignant> toutes =
        seances.value ?? const <SeanceEnseignant>[];
    // Le pont vers la journee partagee.
    final List<Seance> pont = toutes.map(_versSeance).toList(growable: false);
    final SeanceEnseignant? dominant = _seanceDominante(toutes, maintenant);
    final Seance? annulee = seanceAnnuleeDuJour(pont, maintenant);

    // Les bornes du jour civil local, par le calendrier et non par 24 heures.
    final DateTime debutJour = DateTime(
      maintenant.year,
      maintenant.month,
      maintenant.day,
    );
    final DateTime finJour = DateTime(
      maintenant.year,
      maintenant.month,
      maintenant.day + 1,
    );
    // Les pauses de priere du jour : celles que le serveur a placees dans les
    // seances de l'enseignant. Une seance dont la pause ne se lit pas n'en
    // montre aucune, et l'echec partiel le dit.
    final List<AsyncValue<PausePrevue?>> lecturesPauses =
        <AsyncValue<PausePrevue?>>[
          for (final Seance seance in pont)
            if (!seance.aCreer &&
                !(seance.statut?.estAnnulee ?? false) &&
                seance.debut.isBefore(finJour) &&
                seance.fin.isAfter(debutJour))
              ref.watch(pausePrevueProvider(seance.id)),
        ];
    final List<EntreeJournee> journee = construireJournee(
      seances: pont,
      pauses: <PausePrevue>[
        for (final AsyncValue<PausePrevue?> lecture in lecturesPauses)
          ?lecture.value,
      ],
      debut: debutJour,
      fin: finJour,
      // Une regle illisible ne se remplace pas par une valeur inventee.
      pauseMaximale: Duration(minutes: pause.value ?? 0),
    );

    // Les points de fin de seance a ecrire passent en tete de « A terminer » ;
    // le point tient lieu de cahier, la meme seance n'y figure donc qu'une fois
    // (son point).
    final AsyncValue<List<PointAFaire>> lecturePoints = ref.watch(
      pointsAFaireProvider,
    );
    final List<PointAFaire> points =
        lecturePoints.value ?? const <PointAFaire>[];
    final List<CahierEnRetard> aTerminer = sansPointAEcrire(
      retards.value ?? const <CahierEnRetard>[],
      points,
    );

    // Les alertes utiles : ce qui change ce que l'enseignant fait aujourd'hui.
    // Toutes sont calculees ; la tuile en montre deux, la page les autres.
    // Un cours sans seance en base n'a pas encore de presence a lire.
    final bool enDirect =
        dominant != null && !dominant.aCreer && dominant.enCoursA(maintenant);
    final List<PresenceParticipant> presence = enDirect
        ? ref.watch(presenceSeanceProvider(dominant.id)).value ??
              const <PresenceParticipant>[]
        : const <PresenceParticipant>[];
    // LUMIERE 3 : les eleves pas encore entres, seuil depasse, lus par
    // `retard_en_direct` (port de H). Illisible ou absent : aucune ligne.
    final List<EleveEnRetard> pasEntres = enDirect
        ? ref.watch(retardEnDirectProvider(dominant.id)).value ??
              const <EleveEnRetard>[]
        : const <EleveEnRetard>[];
    // La seance dont le bouton agit maintenant (salle ouverte, cahier manquant,
    // a venir, cahier depose), pas seulement la suivante.
    final CarteSeanceEnseignant? carte = ref.watch(
      carteSeanceEnseignantProvider(maintenant),
    );
    // La grande carte dit deja, eleve par eleve, qui n'est pas arrive : l'alerte
    // ne le repete pas. Un eleve que la carte ne nomme pas, ou dont elle ne dit
    // pas la presence, garde son alerte.
    final Set<String> surLaCarte = <String>{
      if (enDirect && carte != null && carte.seance.id == dominant.id)
        for (final EleveASavoir e
            in elevesDeLaCarte(ref, carte.seance) ?? const <EleveASavoir>[])
          if (presence.any(
            (PresenceParticipant p) =>
                p.profilId == e.id && estEnSalle(p) != null,
          ))
            e.id,
    };
    final List<String> alertes = <String>[
      ...alertesPasEntres(pasEntres, presence, sauf: surLaCarte),
      ...alertesPresence(presence, sauf: surLaCarte),
    ];
    final bool attendusSurLaCarte = pasEntres.any(
      (EleveEnRetard e) => surLaCarte.contains(e.eleveId),
    );
    // L'echec partiel dit ce qui manque, que les seances sont a jour, et se
    // relance d'un bouton.
    final bool horairesIllisibles =
        lecturesPauses.any((AsyncValue<PausePrevue?> l) => l.hasError) ||
        pause.hasError;
    // Un point illisible n'est pas « rien a ecrire » : la paie en depend.
    final bool pointsIllisibles =
        lecturePoints.hasError || etatsPoints.hasError;
    final bool partielle =
        horairesIllisibles || retards.hasError || pointsIllisibles;
    // Le texte cite ce qui manque vraiment.
    final String? phrasePartielle = !partielle
        ? null
        : pointsIllisibles
        ? (horairesIllisibles || retards.hasError
              ? t.enseignant.journee.erreurPartiellePlusieurs
              : t.enseignant.journee.erreurPartiellePoints)
        : horairesIllisibles && retards.hasError
        ? t.enseignant.journee.erreurPartielleTout
        : retards.hasError
        ? t.enseignant.journee.erreurPartielleCahiers
        : t.enseignant.journee.erreurPartielle;

    final List<OffreRemplacement> confirmes = ref.watch(
      remplacementsConfirmesProvider,
    );
    final AsyncValue<List<OffreCommune>> lectureOffres = ref.watch(
      offresCommunesProvider,
    );
    final List<OffreRemplacement> offres = offresUrgentes(
      lectureOffres,
      confirmes,
    );
    final List<OffreRemplacement> preparations = offresEnPreparation(
      lectureOffres,
      confirmes,
    );
    final bool offresIllisibles = offresIllisiblesDans(lectureOffres);

    // Les lumieres, depuis les seuls etats du serveur (offres ouvertes, cahiers
    // en retard). L'arbitre de `NavShell` fait tourner la plus urgente, les
    // autres restent en lueur fixe.
    final List<SignalAccueil<MotifEnseignant>> signaux = signauxAujourdhui(
      offresRemplacement: offres.length,
      cahiersARemplir: aTerminer.length + points.length,
      elevesPasEntres: pasEntres.length,
    );
    NatureHalo? lumiere(MotifEnseignant motif) {
      for (final SignalAccueil<MotifEnseignant> x in signaux) {
        if (x.motif == motif) return x.nature;
      }
      return null;
    }

    // Sans Classe (la lecture a repondu et n'en rend aucune), la carte de
    // bienvenue passe avant tout. Une lecture qui echoue ou qui charge encore
    // n'affiche rien : on ne dit pas « sans Classe » a un doute.
    final AsyncValue<List<GroupeEnseignant>> classes = ref.watch(
      groupesEnseignantProvider,
    );
    final bool sansClasse = classes.hasValue && classes.requireValue.isEmpty;

    // Une seance prise en remplacement : le serveur le dit (tableau commun), ou
    // l'acceptation de cette ouverture.
    final bool enRemplacement =
        carte != null &&
        (confirmes.any(
              (OffreRemplacement o) => o.seanceId == carte.seance.id,
            ) ||
            (lectureOffres.value ?? const <OffreCommune>[]).any(
              (OffreCommune c) =>
                  c.etat == EtatOffreCommune.priseParMoi &&
                  c.offre.seanceId == carte.seance.id,
            ));

    return _Composition(
      // Le remplacement urgent passe avant tout, puis celui qui se prepare.
      urgent: offres.isEmpty && preparations.isEmpty
          ? null
          : _BandeauUrgent(
              offres: offres,
              preparations: preparations,
              maintenant: maintenant,
              lumiere: lumiere(MotifEnseignant.remplacement),
            ),
      bienvenue: sansClasse ? const CarteBienvenueEquipe() : null,
      prochaine: _CarteProchaineSeance(
        carte: carte,
        enRemplacement: enRemplacement,
        maintenant: maintenant,
        // La lumiere suit l'information : la ou l'eleve attendu se lit.
        lumiere: attendusSurLaCarte ? lumiere(MotifEnseignant.absents) : null,
      ),
      // Trois au plus, les plus proches d'abord ; au dela, « Voir tout » sous
      // la troisieme.
      // Celui que la grande carte montre deja ne se repete pas dessous.
      remplacements: _cartesRemplacements(
        trierRemplacements(<OffreRemplacement>[
          for (final OffreRemplacement o in confirmes)
            if (o.seanceId != carte?.seance.id) o,
        ]),
        horloge: ref.watch(heureEnseignantProvider),
        rejoindre: (String seance, String groupe) =>
            entrerEnSalle(GoRouter.of(context), seance, groupe),
      ),
      // Chaque seance reportee de l'enseignant, avec la date proposee ; rien
      // quand il n'y en a pas.
      nouvellesDates: blocNouvellesDates(ref),
      annulee: switch (_retrouverParId(toutes, annulee)) {
        null => null,
        final SeanceEnseignant s => _CarteCoursAnnule(cours: s),
      },
      // Le prochain rendez-vous d'abord, tenu ou non : la regle de l'accueil de
      // l'eleve (`etatAccueilEleve`).
      annuleeAvant:
          annulee != null &&
          (carte == null || annulee.debut.isBefore(carte.seance.debut)),
      maJournee: _MaJournee(
        journee: journee,
        prochain: dominant,
        maintenant: maintenant,
        salleOuverte: carte?.cta.etat == EtatCtaSeance.rejoindre,
        absentes: <String>{
          for (final SeanceEnseignant s in toutes)
            if (_enseignantAbsent(
              ref.watch(etatsAbsenceProvider)[s.id] ?? s.absence,
            ))
              s.id,
        },
      ),
      aTerminer: aTerminer.isEmpty && points.isEmpty
          ? null
          : _ATerminer(
              cahiers: aTerminer,
              points: points,
              lumiere: lumiere(MotifEnseignant.cahier),
              enFile:
                  ref.watch(cahiersEnFileProvider).value ?? const <String>{},
            ),
      alertes: alertes.isEmpty && !offresIllisibles && !partielle
          ? null
          : _AlertesUtiles(
              alertes: alertes.take(maximumAlertes).toList(growable: false),
              autres: alertes.length > maximumAlertes
                  ? alertes.length - maximumAlertes
                  : 0,
              // Les offres de remplacement sont passees en tete de page
              // ([_BandeauUrgent]) ; ici, ce qui reste a savoir.
              offresIllisibles: offresIllisibles,
              lumiere: attendusSurLaCarte
                  ? null
                  : lumiere(MotifEnseignant.absents),
              phrasePartielle: phrasePartielle,
              onReessayerPartiel: partielle
                  ? () {
                      ref
                        ..invalidate(pausePrevueProvider)
                        ..invalidate(
                          valeurRegleProvider((
                            profilId: monId,
                            cle: CleRegle.pauseEntreCours,
                          )),
                        )
                        ..invalidate(cahiersEnRetardProvider)
                        ..invalidate(pointsAFaireProvider)
                        ..invalidate(etatsPointsProvider);
                    }
                  : null,
            ),
    );
  }
}

/// Toutes les absences et coupures du cours en direct, en phrases.
///
/// Une presence illisible (`null`) n'est pas une liste vide : « je ne sais
/// pas » ne s'annonce pas comme une absence (invariant J3) ; l'appelant
/// decide (la Journee se tait, la page des alertes dit l'echec). Seuls
/// `absente` et `deconnectee` deviennent une alerte.
List<String> alertesPresence(
  List<PresenceParticipant> lignes, {
  Set<String> sauf = const <String>{},
}) => <String>[
  for (final PresenceParticipant ligne in lignes)
    if (!ligne.estEnseignant &&
        ligne.etat == EtatPresence.absente &&
        !(sauf.contains(ligne.profilId) && ligne.entreLe == null))
      t.enseignant.journee.pasEncoreRejoint(eleve: _nommer(ligne))
    else if (!ligne.estEnseignant && ligne.etat == EtatPresence.deconnectee)
      t.enseignant.journee.coupureDetectee(eleve: _nommer(ligne)),
];

/// Les eleves pas encore entres dans la seance en direct (LUMIERE 3), en
/// phrases, dans l'ordre rendu par le serveur.
///
/// [pasEntres] vient de `retard_en_direct` : l'appareil ne compare ni heure ni
/// seuil. La phrase est neutre, sans accord (« n'a pas encore rejoint la salle
/// ») : le genre de l'eleve n'est pas servi ici. Le prenom est lu dans la
/// presence de la meme seance ; une ligne que la presence ne nomme pas (lecture
/// en retard ou illisible) n'est pas ecrite, plutot que d'afficher un
/// identifiant interne.
List<String> alertesPasEntres(
  List<EleveEnRetard> pasEntres,
  List<PresenceParticipant> presence, {
  Set<String> sauf = const <String>{},
}) {
  final Map<String, PresenceParticipant> parId = <String, PresenceParticipant>{
    for (final PresenceParticipant ligne in presence) ligne.profilId: ligne,
  };
  return <String>[
    for (final EleveEnRetard eleve in pasEntres)
      if (!sauf.contains(eleve.eleveId))
        if (parId[eleve.eleveId] case final PresenceParticipant ligne)
          t.enseignant.journee.pasEncoreRejoint(eleve: _nommer(ligne)),
  ];
}

/// La seance qui domine la journee : la prochaine (ou celle en cours), hors
/// annulees, retrouvee riche par son identifiant.
SeanceEnseignant? _seanceDominante(
  List<SeanceEnseignant> toutes,
  DateTime maintenant,
) {
  final Seance? relais = prochainCours(
    toutes.map(_versSeance).toList(growable: false),
    maintenant,
  );
  return _retrouverParId(toutes, relais);
}

/// La seance riche (Classe, groupe) qui porte le meme identifiant que [relais],
/// lue dans le pont vers la journee partagee. La carte du cours annule en a
/// besoin pour nommer sa Classe et y mener.
SeanceEnseignant? _retrouverParId(
  List<SeanceEnseignant> toutes,
  Seance? relais,
) {
  if (relais == null) return null;
  for (final SeanceEnseignant seance in toutes) {
    if (seance.id == relais.id) return seance;
  }
  return null;
}

/// REMPL-1b : les offres de l'Alerte utile « Remplacement urgent », lues dans
/// le tableau commun ([offresCommunesProvider], seule source des offres) :
/// celles que le serveur dit ouvertes, hors celles deja confirmees a
/// l'enseignant, les plus proches d'abord. Pendant le chargement, ou si la
/// lecture a echoue sans valeur, aucune : rien n'est invente (D10), et
/// l'echec se dit par [offresIllisiblesDans].
List<OffreRemplacement> offresUrgentes(
  AsyncValue<List<OffreCommune>> lecture,
  List<OffreRemplacement> confirmes,
) => _offresA(EtatOffreCommune.ouverte, lecture, confirmes);

/// Les remplacements qui se preparent (l'enseignant de la seance n'est pas
/// encore dans sa salle) et que personne n'a pris : meme source et memes regles
/// que [offresUrgentes].
List<OffreRemplacement> offresEnPreparation(
  AsyncValue<List<OffreCommune>> lecture,
  List<OffreRemplacement> confirmes,
) => _offresA(EtatOffreCommune.preparation, lecture, confirmes);

List<OffreRemplacement> _offresA(
  EtatOffreCommune etat,
  AsyncValue<List<OffreCommune>> lecture,
  List<OffreRemplacement> confirmes,
) => trierRemplacements(<OffreRemplacement>[
  for (final OffreCommune c in lecture.value ?? const <OffreCommune>[])
    if (c.etat == etat &&
        !confirmes.any((OffreRemplacement o) => o.seanceId == c.offre.seanceId))
      c.offre,
]);

/// Vrai quand le tableau commun n'a pas pu etre lu et qu'aucune offre n'est
/// connue : l'Alerte utile le dit et mene a l'ecran commun, qui porte
/// « Reessayer » (K-59). Jamais « aucun remplacement » sur un echec (D10).
bool offresIllisiblesDans(AsyncValue<List<OffreCommune>> lecture) =>
    lecture.hasError && !lecture.hasValue;

/// Les remplacements confirmes, les plus proches d'abord (D6).
List<OffreRemplacement> trierRemplacements(List<OffreRemplacement> offres) =>
    List<OffreRemplacement>.of(offres)..sort(
      (OffreRemplacement a, OffreRemplacement b) => a.debut.compareTo(b.debut),
    );

/// Les tuiles de remplacement de la Journee : [maximumRemplacements] au plus ;
/// au dela, la derniere porte « Voir tout » vers la liste entiere.
List<Widget> _cartesRemplacements(
  List<OffreRemplacement> tries, {
  required DateTime Function() horloge,
  required void Function(String seance, String groupe) rejoindre,
}) {
  CarteRemplacement carte(OffreRemplacement o) => CarteRemplacement(
    offre: o,
    date: dateLisible(o.debut),
    horloge: horloge,
    onRejoindre: switch (o.groupeId) {
      null => null,
      final String groupe => () => rejoindre(o.seanceId, groupe),
    },
  );
  final int montres = tries.length < maximumRemplacements
      ? tries.length
      : maximumRemplacements;
  return <Widget>[
    for (int i = 0; i < montres; i++)
      if (i == montres - 1 && tries.length > maximumRemplacements)
        _AvecVoirTousRemplacements(nombre: tries.length, child: carte(tries[i]))
      else
        carte(tries[i]),
  ];
}

/// La troisieme carte de remplacement, et sous elle le lien vers les autres.
class _AvecVoirTousRemplacements extends StatelessWidget {
  const _AvecVoirTousRemplacements({required this.nombre, required this.child});

  final int nombre;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      child,
      Ecart.vSm,
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: LienFleche(
          key: const ValueKey<String>('journee-remplacements-voir-tout'),
          libelle: t.tuteur.accueil.voirTout,
          // « Voir tout » seul ne dit pas quoi : le lecteur d'ecran entend
          // la liste et son nombre.
          libelleSemantique: t.enseignant.journee.voirTousRemplacements(
            nombre: '$nombre',
          ),
          alignerEnFin: true,
          onPress: () => unawaited(
            GoRouter.of(context).push<void>(Routes.enseignantRemplacements),
          ),
        ),
      ),
    ],
  );
}

/// Le retour d'une liste de la Journee : la page precedente, ou la Journee
/// quand la liste a ete ouverte directement (rechargement, lien).
void _retourVersJournee(BuildContext context) =>
    retourBureau(context, repli: Routes.enseignantJournee);

/// La page en une pile triee et un volet d'appui.
///
/// **La pile**, par priorite : 1. le remplacement urgent, avant tout ;
/// 2. la carte de la seance, avec « Avant de rentrer » ; les remplacements
/// confirmes ; 3. « A terminer » (obligatoire). **Le volet d'appui** : « Ma
/// journee », puis « Alertes utiles ». Un element occasionnel sans contenu ne
/// se rend pas (`null`).
///
/// A partir de [seuilColonnes] de largeur utile (divisee par le facteur de
/// texte), la pile et le volet se posent cote a cote : le volet a sa largeur
/// fixe, la pile prend le reste. Dessous, une seule colonne dans l'ordre :
/// urgent, seance, a terminer, ma journee, alertes. Aucune hauteur fixe, la
/// page defile.
class _Composition extends StatelessWidget {
  const _Composition({
    required this.prochaine,
    required this.maJournee,
    required this.aTerminer,
    required this.alertes,
    this.urgent,
    this.remplacements = const <Widget>[],
    this.bienvenue,
    this.nouvellesDates,
    this.annulee,
    this.annuleeAvant = false,
  });

  /// La largeur utile, a texte 100 %, a partir de laquelle le volet d'appui se
  /// pose a cote de la pile.
  static const double seuilColonnes = 880;

  /// La largeur du volet d'appui sur ordinateur (maquette : 360).
  static const double largeurVolet = 360;

  /// La carte « Bienvenue dans l'equipe », en tete, tant que l'enseignant n'a
  /// aucune Classe.
  final Widget? bienvenue;

  /// Le remplacement urgent, avant tout, ou `null`.
  final Widget? urgent;

  final Widget prochaine;

  /// Le cours annule du jour, ou `null` : avec les seances, jamais sous les
  /// revenus. [annuleeAvant] : il devait commencer avant la seance de la carte.
  final Widget? annulee;
  final bool annuleeAvant;
  final List<Widget> remplacements;

  /// Les seances reportees qui attendent leur nouvelle date, apres les
  /// remplacements et avant « A terminer » ; `null` sans seance reportee.
  final Widget? nouvellesDates;
  final Widget maJournee;
  final Widget? aTerminer;
  final Widget? alertes;

  @override
  Widget build(BuildContext context) {
    final Widget? cahiers = aTerminer;
    final Widget? signaux = alertes;
    final Widget? reportees = nouvellesDates;
    final List<Widget> pile = <Widget>[
      ?urgent,
      ?bienvenue,
      if (annuleeAvant) ?annulee,
      prochaine,
      if (!annuleeAvant) ?annulee,
      ...remplacements,
      ?reportees,
      ?cahiers,
    ];
    final List<Widget> volet = <Widget>[maJournee, ?signaux];
    Widget empiler(List<Widget> blocs, double ecart) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < blocs.length; i++) ...<Widget>[
          if (i > 0) SizedBox(height: ecart),
          blocs[i],
        ],
      ],
    );
    return LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints contraintes) {
        final double facteur = math.max(
          1,
          MediaQuery.textScalerOf(contexte).scale(1),
        );
        final bool colonnes = contraintes.maxWidth / facteur >= seuilColonnes;
        if (!colonnes) {
          return empiler(<Widget>[...pile, ...volet], AppSpacing.xxl);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: empiler(pile, AppSpacing.xxl)),
            const SizedBox(width: AppSpacing.xxl),
            SizedBox(
              width: largeurVolet * facteur,
              child: empiler(volet, AppSpacing.xxl),
            ),
          ],
        );
      },
    );
  }
}

/// E11 : l'emplacement de la carte « Prochaine seance », depuis celui de CL-4.
///
/// **CTA-FIN-1 : le bouton ne se grise jamais, il change de sens** selon
/// [cta] (calcule par `ctaSeance`, `lib/core/enseignant/cta_seance.dart`) :
/// - avant l'heure : « Preparer la seance » ;
/// - pendant le creneau, et tant que la salle est ouverte : « Rejoindre la
///   salle » ;
/// - temps ecoule, cahier non depose : « Remplir le cahier de transmission »,
///   avec le rappel qu'il est obligatoire ;
/// - cahier depose : une ligne seule ; « Voir le cahier » est un lien discret
///   que la carte pose sous la ligne (K-56, un seul bouton plein) ;
/// - seance annulee ou absence declaree : « Voir la Classe ».
///
/// Ce que CL-4 propose en « Reessayer » (hors ligne, lecture) et la ligne de
/// preparation restent tels quels : sans information fiable, on ne propose pas
/// d'entrer.
EmplacementEntree emplacementJournee(
  EmplacementEntree base, {
  required String nomClasse,
  required EtatCtaSeance cta,
  EtatAbsence? absence,
  bool parSeance = false,
  bool essaiSeulement = false,
  Duration? retard,
}) {
  // Une absence declaree (hors « Demande annulee », ou l'enseignant assure de
  // nouveau la seance) ne laisse que « Voir la Classe ».
  final bool absent = _enseignantAbsent(absence);
  if (base.reessayer || base.etat == EtatEntree.preparation) {
    return base;
  }
  // Le cours a commence sans l'enseignant : l'heure de debut passee se dit, a la
  // place du calme « Seance en direct » (la pastille le dit deja).
  final bool enRetard = retard != null && retard.inMinutes >= 1;
  final String? contexte = enRetard
      ? phraseAvecValeur(
          (String d) => t.enseignant.journee.commenceDepuis(duree: d),
          LibellesGroupe.dureeLisible(retard),
        )
      : base.estBouton
      ? base.detail
      : base.libelle;
  final EtatCtaSeance voulu = absent ? EtatCtaSeance.voirClasse : cta;
  final bool essai = essaiSeulement && voulu == EtatCtaSeance.rejoindre;
  final (String libelle, String lecteur, String? detail) = switch (voulu) {
    EtatCtaSeance.preparer => (
      t.enseignant.journee.preparerSeance,
      t.enseignant.journee.preparerSeanceLecteur(classe: deDevant(nomClasse)),
      contexte,
    ),
    // De T-20 a T-5, le bouton dit ce qu'il fait ; « Rejoindre la salle » a
    // T-5.
    EtatCtaSeance.rejoindre when essai => (
      t.avantSalle.essayerBouton,
      t.avantSalle.essayerLecteur(classe: nomClasse),
      contexte,
    ),
    EtatCtaSeance.rejoindre => (
      t.enseignant.journee.rejoindreSalle,
      t.enseignant.journee.rejoindreSalleLecteur(classe: nomClasse),
      contexte,
    ),
    EtatCtaSeance.remplirPoint => (
      t.pointSeance.ecrire,
      t.pointSeance.ecrireLecteur(classe: nomClasse),
      t.pointSeance.paieAttend,
    ),
    EtatCtaSeance.voirPoint => (
      t.pointSeance.voir,
      t.pointSeance.voirLecteur(classe: nomClasse),
      null,
    ),
    EtatCtaSeance.remplirCahier => (
      t.enseignant.journee.remplirCahier,
      t.enseignant.journee.remplirCahierLecteur(classe: nomClasse),
      // A partir de la coupure (le serveur le dit par `par_seance`), le cahier
      // se remplit apres chaque seance.
      parSeance
          ? t.enseignant.journee.cahierObligatoireSeance(
              classe: deDevant(nomClasse),
            )
          : t.enseignant.journee.cahierObligatoire(classe: deDevant(nomClasse)),
    ),
    EtatCtaSeance.voirCahier => (
      t.enseignant.journee.voirCahier(classe: deDevant(nomClasse)),
      t.enseignant.journee.voirCahierLecteur(classe: nomClasse),
      null,
    ),
    EtatCtaSeance.voirClasse => (
      t.enseignant.journee.voirClasse,
      t.enseignant.journee.voirClasseLecteur(classe: nomClasse),
      contexte,
    ),
  };
  if (voulu.complete) {
    // Une ligne seule : le lien « Voir le point » (ou le cahier) est rendu par
    // la carte.
    return EmplacementEntree(
      role: base.role,
      etat: EtatEntree.terminee,
      forme: FormeEntree.ligne,
      libelle: t.classe.entree.terminee,
      libelleLecteur: lecteur,
      annonce: t.classe.entree.terminee,
      avisDst: base.avisDst,
    );
  }
  return EmplacementEntree(
    role: base.role,
    etat: voulu.aCompleter
        ? EtatEntree.terminee
        : enRetard && voulu == EtatCtaSeance.rejoindre
        ? EtatEntree.attente
        : base.etat,
    forme: FormeEntree.bouton,
    libelle: libelle,
    libelleLecteur: lecteur,
    detail: detail,
    annonce: base.annonce,
    avisDst: base.avisDst,
    essaiSeulement: essai,
  );
}

/// La carte « Prochaine seance » : peu de choses (E12), un seul emplacement
/// (E11), au style de la carte de seance CL-4.
class _CarteProchaineSeance extends ConsumerWidget {
  const _CarteProchaineSeance({
    required this.carte,
    required this.maintenant,
    this.enRemplacement = false,
    this.lumiere,
  });

  final CarteSeanceEnseignant? carte;

  /// La lumiere « un eleve attendu n'est pas entre », ou `null`.
  final NatureHalo? lumiere;

  /// La seance d'un collegue, prise en remplacement : la pastille le dit, et
  /// l'absence ne s'y declare pas (seul le titulaire le peut).
  final bool enRemplacement;

  final DateTime maintenant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final SeanceEnseignant? cours = carte?.seance;

    if (cours == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(titre: t.enseignant.journee.prochaineSeance),
          Ecart.vSm,
          AppCard(
            dominante: true,
            child: EmptyState(
              message: t.enseignant.journee.aucuneSeance,
              invitation: t.enseignant.journee.aucuneSeanceDetail,
              icone: AppIcons.cours,
              registre: RegistreVide.subi,
            ),
          ),
        ],
      );
    }

    // « Essayer » ou « Rejoindre la salle » a l'heure du serveur ; sans elle, «
    // Essayer ».
    final CtaSeance cta = ctaSelonServeur(
      carte!.cta,
      debut: cours.debut,
      maintenantAppareil: maintenant,
      // Deja l'heure du serveur, quand elle est lue.
      maintenantServeur: maintenant,
    );
    final bool enCours = cta.enDirect;
    final bool terminee = cta.etat.aCompleter || cta.etat.complete;
    final String nom = _nomClasse(cours.groupeLibelle);
    final DeclarationAbsence? declaration = ref.watch(
      declarationAbsenceProvider,
    );
    // La reponse du geste de cette session d'abord, sinon l'etat que le serveur
    // a ecrit sur la seance (`absence_etat`) : la carte le garde apres un
    // rechargement.
    final EtatAbsence? absence =
        ref.watch(etatsAbsenceProvider)[cours.id] ?? cours.absence;
    // L'absence s'ouvre depuis sa seance (E3), une fois, avant la seance.
    final bool peutDeclarer =
        declaration != null &&
        absence == null &&
        !enCours &&
        !enRemplacement &&
        !cours.aCreer &&
        cours.statut == StatutSeance.planifiee &&
        cours.debut.isAfter(maintenant);
    // Tant que la reponse est inconnue, l'appareil est repute en ligne.
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final SessionClockVM horloge = SessionClockVM.depuisFenetre(
      fenetre: FenetreSeance(
        debutUtc: cours.debut.toUtc(),
        finPrevueUtc: cours.fin.toUtc(),
        // Le seuil de la base, jamais redeclare ici.
        fenetreAcces: seuilOuvertureSalle,
        // Le depassement de la Classe (celui de la salle), le repli de core
        // tant qu'il n'est pas lu.
        graceApresFin: ref.watch(depassementClasseProvider(cours.groupeId)),
      ),
      maintenantServeurUtc: maintenant.toUtc(),
      horlogeUtilisateur: HorlogeAffichee(
        fuseauIana: '',
        libelleVille: '',
        heureLocaleRendue: _hhmm(cours.debut),
        dateLocaleRendue: dateLisible(cours.debut),
      ),
      sessionId: cours.id,
      seanceOuverte: salleOuverteSelon(cours.statut),
    );
    // Une seance annulee (par le serveur, ou parce que l'absence declaree n'a
    // trouve aucun remplacant) : surface enfoncee, horaire barre, et la ligne
    // qui dit pourquoi.
    final bool seanceAnnulee =
        absence == EtatAbsence.seanceAnnulee ||
        cours.statut == StatutSeance.annulee;
    // « Avant de rentrer » ne parle que d'une seance a venir ou en cours ; une
    // seance finie ou annulee n'a plus rien a preparer.
    final bool avant = !terminee && !seanceAnnulee;
    final String? idGroupe = cours.groupeId;
    final PreparationSeance? preparation = avant && idGroupe != null
        ? ref.watch(preparationSeanceProvider(idGroupe))
        : null;
    // Le serveur ouvre la seance quand l'enseignant y entre : passe l'heure, une
    // seance encore prevue dit qu'il n'y est pas.
    final Duration? retard =
        enCours &&
            (cours.statut == StatutSeance.planifiee ||
                cours.statut == StatutSeance.preflight) &&
            maintenant.isBefore(cours.fin)
        ? maintenant.difference(cours.debut)
        : null;
    final bool enRetard = retard != null && retard.inMinutes >= 1;
    // « En direct » se dit seulement quand l'enseignant est vraiment dans la
    // salle, sur cet appareil ou un autre ; avant, ou s'il vient d'en sortir,
    // la seance est « commencee ».
    final bool enSalle =
        enCours &&
        !cours.aCreer &&
        cours.statut == StatutSeance.enCours &&
        (ref.watch(jeSuisEnSalleProvider(cours.id)).value ?? false);
    final EmplacementEntree lu = emplacementJournee(
      EmplacementEntree.pour(
        role: RoleEntree.enseignant,
        horloge: horloge,
        nomClasse: nom,
        annulee: cours.statut == StatutSeance.annulee,
        horsLigne: horsLigne,
      ),
      nomClasse: nom,
      cta: cta.etat,
      essaiSeulement: cta.essaiSeulement,
      absence: absence,
      retard: retard,
      // La regle de CETTE seance, rendue par le serveur.
      parSeance:
          ref
              .watch(cahiersEnRetardProvider)
              .value
              ?.any(
                (CahierEnRetard c) => c.seanceId == cours.id && c.parSeance,
              ) ??
          false,
    );
    // Le temps se lit en tete de la carte, a cote de l'heure : la phrase au-
    // dessus du bouton ne le redit pas.
    final EmplacementEntree emplacement = avant || seanceAnnulee
        ? lu.sansDetail()
        : lu;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          titre: enSalle
              ? t.enseignant.journee.coursEnCours
              : enCours
              ? t.enseignant.journee.seanceCommencee
              : terminee
              ? t.enseignant.journee.derniereSeance
              : t.enseignant.journee.prochaineSeance,
        ),
        Ecart.vSm,
        LumiereAutour(
          nature: lumiere,
          arrondi: AppRadius.arrondiLg,
          child: AppCard(
            dominante: true,
            surface: seanceAnnulee
                ? surfaceCarteSeance(palette, annulee: true)
                : null,
            entete: _EnTeteSeance(
              nom: nom,
              precision: <String>[
                ?libellePublicClasse(cours.typePublic, cours.groupeGenre),
                // P6-SEANCE-NUMERO : sans rang, rien (jamais « Seance 0 »).
                if (cours.numero != null && cours.numero! > 0)
                  t.tc.groupe.carte.seanceRang(n: cours.numero!),
              ].map(isolerSens).join(' · '),
              // La date seulement si ce n'est pas aujourd'hui : l'en-tete de la
              // page la dit deja (K-42).
              date: _memeJour(cours.debut, maintenant)
                  ? null
                  : horloge.horlogeUtilisateur.dateLocaleRendue,
              pastille: seanceAnnulee && absence != EtatAbsence.seanceAnnulee
                  ? EtatPastilleSeance.annulee
                  : enSalle
                  ? EtatPastilleSeance.enDirect
                  : null,
              remplacement: enRemplacement,
              heure: terminee ? null : _hhmm(cours.debut),
              annulee: seanceAnnulee,
              alerte: enRetard,
              enCours: enCours,
              temps: !avant
                  ? null
                  : enRetard
                  ? phraseAvecValeur(
                      (String d) =>
                          t.enseignant.journee.sesEleves.depuis(duree: d),
                      LibellesGroupe.dureeLisible(retard),
                    )
                  : enCours
                  ? (maintenant.isBefore(cours.fin)
                        ? LibellesGroupe.tempsRestant(
                            cours.fin.difference(maintenant),
                          )
                        : t.classe.entree.tempsEcoule)
                  : dansEnseignant(
                      _positive(cours.debut.difference(maintenant)),
                      chezMoi(cours.debut),
                    ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // L'etat de l'absence, sous le nom.
                if (absence != null) ...<Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PastilleAbsence(etat: absence),
                  ),
                  Ecart.vMd,
                ],
                // La verite de l'absence, sur la seance, quand aucun eleve ne
                // peut entrer (elle n'est proposee a personne).
                if (absence == EtatAbsence.sansEleve) ...<Widget>[
                  Text(
                    t.enseignant.journee.absence.sansElevePhrase,
                    key: const ValueKey<String>('journee-absence-sans-eleve'),
                    style: palette.inkMuted.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                  Ecart.vMd,
                ],
                if (seanceAnnulee) ...<Widget>[
                  // Le motif ecrit sur la seance (code ou texte de la direction)
                  // d'abord ; sans lui, la phrase d'avant.
                  LigneRaisonSeance(
                    key: const ValueKey<String>('journee-carte-motif'),
                    raison:
                        cours.motifAnnulation?.phrase(
                          pour: LecteurMotif.enseignant,
                        ) ??
                        (absence == EtatAbsence.seanceAnnulee
                            ? t.etat.aucunRemplacantTrouve
                            : t.etat.motifNonCommunique),
                    suite:
                        cours.motifAnnulation == null &&
                            absence == EtatAbsence.seanceAnnulee
                        ? t.etat.seanceNonFacturee
                        : null,
                    repliable: true,
                  ),
                  Ecart.vMd,
                ],
                if (avant) ...<Widget>[
                  SesEleves(
                    cours: cours,
                    enCours: enCours,
                    retard: enRetard,
                    remplacement: enRemplacement,
                    preparation: preparation,
                    maintenant: maintenant,
                  ),
                  Ecart.vXl,
                ],
                if (terminee && !seanceAnnulee) ...<Widget>[
                  _PanneauHoraire(
                    heure: t.enseignant.journee.plage(
                      debut: _hhmm(cours.debut),
                      fin: _hhmm(cours.fin),
                    ),
                    duree: LibellesGroupe.dureeSeule(
                      cours.fin.difference(cours.debut),
                    ),
                    eleves: effectifLisible(cours.nbParticipants),
                  ),
                  Ecart.vLg,
                ],
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Une seance annulee n'a plus rien a faire : sa classe
                    // s'ouvre par un lien, jamais un bouton plein.
                    if (seanceAnnulee && emplacement.estBouton)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: LienFleche(
                          libelle: emplacement.libelle,
                          libelleSemantique: emplacement.libelleLecteur,
                          alignerEnDebut: true,
                          onPress: () =>
                              _agir(context, ref, cours, emplacement, cta.etat),
                        ),
                      )
                    else
                      EmplacementEntreeVue(
                        emplacement: emplacement,
                        onEntrer: () =>
                            _agir(context, ref, cours, emplacement, cta.etat),
                        onReessayer: () =>
                            ref.invalidate(seancesEnseignantProvider),
                        affirmee:
                            cta.etat == EtatCtaSeance.rejoindre &&
                            !cta.essaiSeulement &&
                            !seanceAnnulee,
                        // L'absence s'ouvre depuis sa seance (E3), une fois, avant
                        // la seance. Ensuite, l'etat rendu par le serveur reste
                        // lisible sur la pastille.
                        accompagnement: !peutDeclarer
                            ? null
                            : ActionPrincipale(
                                key: const ValueKey<String>(
                                  'journee-declarer-absence',
                                ),
                                libelle: t.enseignant.journee.absence.ouvrir,
                                niveau: NiveauAction.tertiaire,
                                pleineLargeur: false,
                                affleurant:
                                    AppGabarit.de(context) != Gabarit.mobile,
                                onPress: () async {
                                  final EtatAbsence? etat =
                                      await ouvrirFeuilleAbsence(
                                        context,
                                        port: declaration,
                                        seanceId: cours.id,
                                        classe: nom,
                                        debut: cours.debut,
                                        fin: cours.fin,
                                        date: dateLisible(cours.debut),
                                        suite: SuiteAbsence(seanceId: cours.id),
                                      );
                                  if (etat != null) {
                                    ref
                                        .read(etatsAbsenceProvider.notifier)
                                        .retenir(cours.id, etat);
                                  }
                                },
                              ),
                      ),
                    // Point ou cahier envoye, le revoir est un lien discret,
                    // jamais un bouton plein (K-56).
                    if (cta.etat.complete &&
                        !emplacement.reessayer &&
                        absence == null) ...<Widget>[
                      Ecart.vSm,
                      // Ce que la seance porte : l'envoi et son heure.
                      if (cta.etat == EtatCtaSeance.voirPoint) ...<Widget>[
                        Text(
                          pointEnvoyeDe(ref, cours.id, maintenant: maintenant),
                          key: const ValueKey<String>('journee-point-envoye'),
                        ),
                        Ecart.vSm,
                      ],
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: cta.etat == EtatCtaSeance.voirPoint
                            ? LienFleche(
                                key: const ValueKey<String>(
                                  'journee-voir-point',
                                ),
                                libelle: t.pointSeance.voir,
                                libelleSemantique: t.pointSeance.voirLecteur(
                                  classe: nom,
                                ),
                                onPress: () => unawaited(
                                  GoRouter.of(context).push<void>(
                                    Routes.pointSeancePour(cours.id),
                                  ),
                                ),
                              )
                            : LienFleche(
                                key: const ValueKey<String>(
                                  'journee-voir-cahier',
                                ),
                                libelle: t.enseignant.journee.voirCahier(
                                  classe: deDevant(nom),
                                ),
                                onPress: () => unawaited(
                                  GoRouter.of(context)
                                      .push<void>(Routes.cahierPour(cours.id)),
                                ),
                              ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Ou mene le bouton unique : le point de fin de seance, le cahier, sinon la
  /// Classe (sa preparation).
  Future<void> _agir(
    BuildContext context,
    WidgetRef ref,
    SeanceEnseignant cours,
    EmplacementEntree emplacement,
    EtatCtaSeance etat,
  ) async {
    final GoRouter routeur = GoRouter.of(context);
    if (etat == EtatCtaSeance.remplirPoint &&
        emplacement.libelle == t.pointSeance.ecrire) {
      await routeur.push<void>(Routes.pointSeancePour(cours.id));
      if (context.mounted) relireApresPoint(ref.invalidate);
      return;
    }
    if (emplacement.libelle == t.enseignant.journee.remplirCahier) {
      await routeur.push<void>(Routes.cahierPour(cours.id));
      if (context.mounted) {
        ref.invalidate(cahiersEnRetardProvider);
        ref.invalidate(seancesEnseignantProvider);
      }
      return;
    }
    final String? idGroupe = cours.groupeId;
    if (idGroupe == null) {
      routeur.go(Routes.enseignantClasses);
      return;
    }
    if (emplacement.libelle == t.enseignant.journee.rejoindreSalle) {
      await rejoindreSeanceEnseignant(context, cours);
      return;
    }
    // `push` : le retour de l'Espace Classe se referme sur Aujourd'hui (R1).
    await routeur.push<void>(Routes.groupePour(idGroupe));
  }
}

/// La tete de la grande carte : le nom et sa precision au bord de debut,
/// l'heure et le temps qui reste au bord de fin. A 320 px ou en texte x2,
/// l'heure passe dessous : rien ne deborde (K-54).
class _EnTeteSeance extends StatelessWidget {
  const _EnTeteSeance({
    required this.nom,
    required this.precision,
    required this.date,
    required this.pastille,
    required this.remplacement,
    required this.heure,
    required this.temps,
    required this.annulee,
    required this.alerte,
    required this.enCours,
  });

  final bool enCours;
  final String nom;
  final String precision;
  final String? date;
  final EtatPastilleSeance? pastille;
  final bool remplacement;
  final String? heure;
  final String? temps;
  final bool annulee;
  final bool alerte;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle titre = textes.titleLarge ?? const TextStyle();
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    nom,
                    key: const ValueKey<String>('journee-carte-classe'),
                    style: titre,
                  ),
                ),
                if (pastille case final EtatPastilleSeance p)
                  PastilleEtatSeance(etat: p),
              ],
            ),
            if (precision.isNotEmpty) ...<Widget>[
              Ecart.vXs,
              Text(
                precision,
                key: const ValueKey<String>('journee-carte-precision'),
                style: discret,
              ),
            ],
            if (date case final String d) ...<Widget>[
              Ecart.vXs,
              Text(d, style: discret),
            ],
            if (remplacement) ...<Widget>[
              Ecart.vSm,
              StatusPill(
                key: const ValueKey<String>('journee-carte-remplacement'),
                libelle: t.enseignant.classes.remplacement,
                ton: TonEtat.accent,
              ),
            ],
          ],
        ),
        if (heure case final String h)
          Column(
            key: const ValueKey<String>('journee-carte-heure'),
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                h,
                style: (annulee ? palette.inkMuted.applyTo(titre) : titre)
                    .copyWith(
                      decoration: annulee ? TextDecoration.lineThrough : null,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
              ),
              if (temps case final String reste) ...<Widget>[
                Ecart.vXs,
                Text(
                  reste,
                  key: const ValueKey<String>('journee-carte-temps'),
                  style:
                      (alerte
                              ? palette.inkAlert
                              : enCours
                              ? palette.inkMuted
                              : palette.inkAccent)
                          .applyTo(textes.titleSmall ?? const TextStyle()),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// L'heure et la duree (et, une fois la seance finie, les eleves) dans un
/// panneau enfonce, cote a cote, la cle au-dessus de sa valeur (maquette
/// Aujourd'hui). Chaque cellule se replie sous la precedente quand la carte est
/// trop etroite ou le texte agrandi : rien ne deborde.
class _PanneauHoraire extends StatelessWidget {
  const _PanneauHoraire({
    required this.heure,
    required this.duree,
    this.eleves,
  });

  final String heure;
  final String duree;
  final String? eleves;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    Widget cellule(String cle, String valeur) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          cle,
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(
          valeur,
          style: palette.inkStrong
              .applyTo(textes.titleMedium ?? const TextStyle())
              .copyWith(
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
    return DecoratedBox(
      key: const ValueKey<String>('journee-panneau-horaire'),
      decoration: BoxDecoration(
        // Clair : la surface enfoncee. Sombre, elle se confond avec la carte :
        // le fond de la page, plus profond, la distingue nettement.
        color: Theme.of(context).brightness == Brightness.dark
            ? palette.surfaceCanvas.background
            : palette.surfaceSunken.background,
        borderRadius: AppRadius.arrondiSm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Wrap(
          spacing: AppSpacing.xxl,
          runSpacing: AppSpacing.lg,
          children: <Widget>[
            cellule(t.enseignant.journee.heure, heure),
            cellule(LibellesGroupe.dureeLibelle, duree),
            if (eleves != null) cellule(t.enseignant.journee.eleves, eleves!),
          ],
        ),
      ),
    );
  }
}

/// « Ma journee » : cours, pauses et prieres, du haut vers le bas.
class _MaJournee extends ConsumerWidget {
  const _MaJournee({
    required this.journee,
    required this.prochain,
    required this.maintenant,
    this.salleOuverte = false,
    this.absentes = const <String>{},
  });

  /// Une salle est encore ouverte : la journee n'est pas « donnee ».
  final bool salleOuverte;

  /// Les seances ou l'enseignant est absent : il ne les a pas donnees.
  final Set<String> absentes;

  final List<EntreeJournee> journee;
  final SeanceEnseignant? prochain;
  final DateTime maintenant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EtatsPoints etats =
        ref.watch(etatsPointsProvider).value ?? EtatsPoints.illisible;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<EntreeJournee> cours = journee
        .where((EntreeJournee entree) => entree.sorte == SorteEntree.cours)
        .toList(growable: false);
    final bool finie =
        !salleOuverte &&
        cours.isNotEmpty &&
        cours.every((EntreeJournee entree) => !maintenant.isBefore(entree.fin));
    final int donnes = cours
        .where((EntreeJournee e) => !absentes.contains(e.seance?.id))
        .length;

    return Column(
      key: const ValueKey<String>('journee-ma-journee'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: t.enseignant.journee.maJournee),
        Ecart.vSm,
        // Une seule carte pour la journee, la Communaute et les revenus,
        // separes par un filet fin (maquette, K-55).
        AppCard(
          marge: AppSpacing.md,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (journee.isEmpty)
                _RienAujourdhui(prochain: prochain)
              else
                for (int i = 0; i < journee.length; i++) ...<Widget>[
                  if (i > 0) Ecart.vMd,
                  TimelineRow(entree: journee[i]),
                  // La seance finie porte son point ; le lien l'ouvre, pour le
                  // relire ou le corriger.
                  if (journee[i].seance case final Seance seance
                      when etats.seances[seance.id] == EtatPoint.envoye)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: AppSpacing.xl + AppSpacing.md,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: LienFleche(
                          key: ValueKey<String>(
                            'ma-journee-point-${seance.id}',
                          ),
                          libelle: pointEnvoyeDe(
                            ref,
                            seance.id,
                            maintenant: maintenant,
                          ),
                          libelleSemantique: <String>[
                            pointEnvoyeDe(
                              ref,
                              seance.id,
                              maintenant: maintenant,
                            ),
                            t.pointSeance.voirLecteur(
                              classe: _nomClasse(seance.elevePrenom),
                            ),
                          ].join('. '),
                          alignerEnDebut: true,
                          onPress: () => unawaited(
                            GoRouter.of(context)
                                .push<void>(Routes.pointSeancePour(seance.id)),
                          ),
                        ),
                      ),
                    ),
                ],
              if (finie && donnes > 0) ...<Widget>[
                Ecart.vMd,
                Text(
                  donnes == 1
                      ? t.enseignant.journee.journeeTermineeUn
                      : t.enseignant.journee.journeeTerminee(nombre: '$donnes'),
                  style: palette.inkMuted.applyTo(
                    textes.bodySmall ?? const TextStyle(),
                  ),
                ),
                if (prochain case final SeanceEnseignant p
                    when p.debut.isAfter(maintenant)) ...<Widget>[
                  Ecart.vXs,
                  Text(
                    phraseProchainCours(p.debut),
                    key: const ValueKey<String>('journee-prochain-cours'),
                    style: textes.bodyMedium,
                  ),
                ],
              ],
              // La ligne « Communaute enseignants », dans ce bloc toujours
              // rendu, jamais un cinquieme bloc (K-42). Rien tant que la
              // Communaute ne repond pas : son filet avec elle.
              const EntreeCommunaute(ecartAvant: _SeparateurCarte()),
              // Ses revenus estimes, une ligne de ce meme bloc (K-42), toujours
              // rendue ; la page d'arrivee dit l'etat honnete.
              const EntreeRevenus(ecartAvant: _SeparateurCarte()),
            ],
          ),
        ),
      ],
    );
  }
}

/// Le filet fin entre deux sections d'une meme carte, avec son air de chaque
/// cote (la forme de `CarteGroupee`, pour une ligne qui peut ne pas etre rendue).
class _SeparateurCarte extends StatelessWidget {
  const _SeparateurCarte();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[Ecart.vLg, FiletCarte(), Ecart.vLg],
  );
}

/// « A terminer » : les cahiers non valides, trois au plus (K-45).
class _ATerminer extends ConsumerWidget {
  const _ATerminer({
    required this.cahiers,
    this.points = const <PointAFaire>[],
    this.enFile = const <String>{},
    this.lumiere,
  });

  final List<CahierEnRetard> cahiers;

  /// Les points de fin de seance a ecrire, en tete.
  final List<PointAFaire> points;

  /// La lumiere « a preparer », ou `null`.
  final NatureHalo? lumiere;

  /// Les seances dont le cahier valide attend l'envoi (file locale).
  final Set<String> enFile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    // Doc 04 §11.4 et §33 n. 9 : du plus ancien au plus recent, trois au
    // plus ; au-dela, « Voir tout » ouvre la liste complete.
    final List<CahierEnRetard> tries = trierCahiersATerminer(cahiers);
    final int total = points.length + tries.length;
    final Widget entete = Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  t.enseignant.journee.aTerminer,
                  // Un titre de section : `titleLarge`, comme `SectionHeader` ;
                  // la page porte son titre d'ecran au rang `headline*`.
                  style: palette.surfaceCanvas.applyTo(
                    textes.titleLarge ?? const TextStyle(),
                  ),
                ),
              ),
            ),
            Ecart.hXs,
            PointRappel(
              key: const ValueKey<String>('journee-point-rappel'),
              libelle: points.isNotEmpty
                  ? t.pointSeance.rappel
                  : t.enseignant.journee.rappelCahier,
            ),
          ],
        ),
        // Le caractere obligatoire se voit sur la carte.
        StatusPill(
          key: const ValueKey<String>('journee-cahier-obligatoire'),
          libelle: t.enseignant.cahier.obligatoire,
          ton: TonEtat.avertissement,
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Le titre au style de `SectionHeader`, le point colle a lui : dans
        // `SectionHeader`, qui occupe toute la ligne, il partirait au bout.
        // Titre et point forment UN enfant du `Wrap` (le point ne reste
        // jamais seul en tete de ligne) ; la pastille passe a la ligne au
        // lieu de serrer le titre (« À termi/ner », BENTO-2b).
        // BENTO-2c : « Voir tout » n'est plus dans une `Row` qui laissait au
        // titre ce qu'il restait (320 px, texte double : « termi/ner »,
        // « Obligatoi/re ») : un `OverflowBar` le met au bout de la ligne
        // quand tout tient, sous l'en-tete sinon, comme `SectionHeader`.
        if (total > maximumATerminer)
          OverflowBar(
            key: const ValueKey<String>('journee-a-terminer-entete'),
            alignment: MainAxisAlignment.spaceBetween,
            spacing: AppSpacing.lg,
            overflowSpacing: AppSpacing.sm,
            children: <Widget>[
              entete,
              LienFleche(
                key: const ValueKey<String>('journee-a-terminer-voir-tout'),
                libelle: t.tuteur.accueil.voirTout,
                legende: true,
                // Une adresse, pour qu'un rechargement Web ou un lien garde la
                // liste.
                onPress: () => unawaited(
                  GoRouter.of(context).push<void>(Routes.enseignantATerminer),
                ),
              ),
            ],
          )
        else
          KeyedSubtree(
            key: const ValueKey<String>('journee-a-terminer-entete'),
            child: entete,
          ),
        Ecart.vXs,
        Text(
          points.isNotEmpty
              ? t.pointSeance.aTerminerAide
              : t.enseignant.journee.aTerminerAide,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        LumiereAutour(
          nature: lumiere,
          child: _LignesATerminer(
            points: points.take(maximumATerminer).toList(growable: false),
            cahiers: tries
                .take(
                  maximumATerminer -
                      (points.length < maximumATerminer
                          ? points.length
                          : maximumATerminer),
                )
                .toList(growable: false),
            enFile: enFile,
          ),
        ),
      ],
    );
  }
}

/// Les cahiers « A terminer » sans ceux des seances dont le point de fin de
/// seance est a ecrire : le point tient lieu de cahier, la seance n'a qu'une
/// ligne, celle du point.
List<CahierEnRetard> sansPointAEcrire(
  List<CahierEnRetard> cahiers,
  List<PointAFaire> points,
) {
  if (points.isEmpty) return cahiers;
  final Set<String> ids = <String>{
    for (final PointAFaire p in points) p.seanceId,
  };
  return <CahierEnRetard>[
    for (final CahierEnRetard c in cahiers)
      if (!ids.contains(c.seanceId)) c,
  ];
}

/// Les cahiers « A terminer », du plus ancien au plus recent.
List<CahierEnRetard> trierCahiersATerminer(List<CahierEnRetard> cahiers) =>
    List<CahierEnRetard>.of(
      cahiers,
    )..sort((CahierEnRetard a, CahierEnRetard b) => a.debut.compareTo(b.debut));

/// La liste complete « A terminer », a son adresse [Routes.enseignantATerminer]
/// : ouverte par « Voir tout », ou directement (rechargement, lien). Elle lit
/// elle-meme les cahiers en retard, avec ses etats : chargement, erreur, vide,
/// contenu, et hors ligne (un echec sans reseau se dit « hors ligne », sous le
/// bandeau de [PageShell]).
class ListeATerminerPage extends ConsumerWidget {
  /// Cree la page.
  const ListeATerminerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CahierEnRetard>> lecture = ref.watch(
      cahiersEnRetardProvider,
    );
    // Les seances tenues qui attendent leur point de fin de seance, en tete ;
    // une lecture ratee le dit sur sa ligne.
    final AsyncValue<List<PointAFaire>> lecturePoints = ref.watch(
      pointsAFaireProvider,
    );
    final List<PointAFaire> points =
        lecturePoints.value ?? const <PointAFaire>[];
    final bool pointsIllisibles =
        lecturePoints.hasError && !lecturePoints.hasValue;
    final Widget corps;
    if (!lecture.hasValue && lecture.isLoading) {
      corps = const Skeleton.liste(lignes: 3);
    } else if (lecture.hasError && !lecture.hasValue) {
      // Jamais « rien a terminer » sur une lecture ratee (D10). Sans reseau,
      // l'echec se dit « hors ligne », pas « le serveur n'a pas repondu ».
      corps = _EchecLecture(
        cle: 'a-terminer-erreur',
        phraseServeur: t.enseignant.journee.aTerminerErreur,
        quoiHorsLigne: t.enseignant.journee.aTerminerSansDonnees,
        onReessayer: () => ref.invalidate(cahiersEnRetardProvider),
      );
    } else if (lecture.requireValue.isEmpty &&
        points.isEmpty &&
        !pointsIllisibles) {
      corps = EmptyState(
        key: const ValueKey<String>('a-terminer-vide'),
        message: t.enseignant.journee.aTerminerVide,
        icone: AppIcons.cahier,
      );
    } else {
      corps = _LignesATerminer(
        // Relue au retour d'un cahier : une ligne validee disparait.
        cahiers: trierCahiersATerminer(
          sansPointAEcrire(lecture.requireValue, points),
        ),
        points: points,
        pointsIllisibles: pointsIllisibles,
        enFile: ref.watch(cahiersEnFileProvider).value ?? const <String>{},
      );
    }
    return PageShell(
      titre: t.enseignant.journee.aTerminer,
      onRetour: () => _retourVersJournee(context),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: corps,
        ),
      ),
    );
  }
}

/// Toutes les « Alertes utiles », a l'adresse [Routes.enseignantAlertes] :
/// ouverte par le lien « Voir les N autres alertes » de la Journee, ou
/// directement.
///
/// Elle lit ce que lit le bloc de la Journee : les seances (pour le cours en
/// direct et le cours annule), la presence du cours en direct, les offres de
/// remplacement. Etats : chargement, erreur (une seance ou une presence
/// illisible le dit, jamais « aucune alerte », D10), vide, contenu ; le bandeau
/// hors ligne vient de [PageShell].
class ListeAlertesPage extends ConsumerWidget {
  /// Cree la page.
  const ListeAlertesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime maintenant = ref.watch(heureEnseignantProvider)();
    final AsyncValue<List<SeanceEnseignant>> seances = ref.watch(
      seancesEnseignantProvider,
    );
    final Widget corps;
    if (!seances.hasValue && seances.isLoading) {
      corps = const Skeleton.liste(lignes: 3);
    } else if (seances.hasError && !seances.hasValue) {
      corps = _ErreurAlertes(
        onReessayer: () => ref.invalidate(seancesEnseignantProvider),
      );
    } else {
      final List<SeanceEnseignant> toutes = seances.requireValue;
      final SeanceEnseignant? dominant = _seanceDominante(toutes, maintenant);
      final SeanceEnseignant? enDirect =
          dominant != null && !dominant.aCreer && dominant.enCoursA(maintenant)
          ? dominant
          : null;
      final AsyncValue<List<PresenceParticipant>?>? presence = enDirect == null
          ? null
          : ref.watch(presenceSeanceProvider(enDirect.id));
      final List<OffreRemplacement> confirmes = ref.watch(
        remplacementsConfirmesProvider,
      );
      final AsyncValue<List<OffreCommune>> lectureOffres = ref.watch(
        offresCommunesProvider,
      );
      final List<OffreRemplacement> offres = offresUrgentes(
        lectureOffres,
        confirmes,
      );
      final List<OffreRemplacement> preparations = offresEnPreparation(
        lectureOffres,
        confirmes,
      );
      final bool offresIllisibles = offresIllisiblesDans(lectureOffres);
      final Seance? annulee = seanceAnnuleeDuJour(
        toutes.map(_versSeance).toList(growable: false),
        maintenant,
      );
      if (presence != null && !presence.hasValue && presence.isLoading) {
        corps = const Skeleton.liste(lignes: 3);
      } else if (presence != null && presence.value == null) {
        // Presence illisible : on ne dit pas « aucune absence » (J3, D10).
        corps = _ErreurAlertes(
          onReessayer: () =>
              ref.invalidate(presenceSeanceProvider(enDirect!.id)),
        );
      } else {
        final List<PresenceParticipant> lignes =
            presence?.value ?? const <PresenceParticipant>[];
        // LUMIERE 3 : les memes lignes que l'Aujourd'hui, sans lumiere ici.
        final List<EleveEnRetard> pasEntres = enDirect == null
            ? const <EleveEnRetard>[]
            : ref.watch(retardEnDirectProvider(enDirect.id)).value ??
                  const <EleveEnRetard>[];
        final List<String> alertes = <String>[
          ...alertesPasEntres(pasEntres, lignes),
          ...alertesPresence(lignes),
        ];
        corps =
            alertes.isEmpty &&
                offres.isEmpty &&
                preparations.isEmpty &&
                !offresIllisibles &&
                annulee == null
            ? EmptyState(
                key: const ValueKey<String>('alertes-vide'),
                message: t.enseignant.journee.alertesVide,
                icone: AppIcons.avertissement,
              )
            : _AlertesUtiles(
                key: const ValueKey<String>('alertes-liste'),
                entete: false,
                alertes: alertes,
                offres: offres,
                preparations: preparations,
                offresIllisibles: offresIllisibles,
                coursAnnule: _retrouverParId(toutes, annulee),
              );
      }
    }
    return PageShell(
      titre: t.enseignant.journee.alertesUtiles,
      onRetour: () => _retourVersJournee(context),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: corps,
        ),
      ),
    );
  }
}

/// L'echec de lecture des alertes (K-59) : ce qui manque, la cause probable,
/// et « Reessayer ».
class _ErreurAlertes extends StatelessWidget {
  const _ErreurAlertes({required this.onReessayer});

  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) => _EchecLecture(
    cle: 'alertes-erreur',
    phraseServeur: t.enseignant.journee.alertesErreur,
    quoiHorsLigne: t.enseignant.journee.alertesSansDonnees,
    onReessayer: onReessayer,
  );
}

/// L'echec de lecture d'une liste de la Journee : quand le reseau manque, le
/// bandeau de `PageShell` le dit deja et le bloc dit seulement ce qui manque ;
/// sinon l'echec serveur et sa phrase (K-59). Les deux proposent de relire ;
/// aucun ne dit « rien a afficher » (D10).
class _EchecLecture extends ConsumerWidget {
  const _EchecLecture({
    required this.cle,
    required this.phraseServeur,
    required this.quoiHorsLigne,
    required this.onReessayer,
  });

  final String cle;
  final String phraseServeur;
  final String quoiHorsLigne;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    if (horsLigne) {
      return EtatSansDonnees(
        key: ValueKey<String>(cle),
        quoi: quoiHorsLigne,
        onAction: onReessayer,
      );
    }
    return EtatSysteme(
      key: ValueKey<String>(cle),
      nature: NatureEtat.echecServeur,
      phrase: phraseServeur,
      onAction: onReessayer,
    );
  }
}

/// Une ligne par cahier ; l'appui ouvre le cahier de la seance.
class _LignesATerminer extends ConsumerWidget {
  const _LignesATerminer({
    required this.cahiers,
    required this.enFile,
    this.points = const <PointAFaire>[],
    this.pointsIllisibles = false,
  });

  final List<CahierEnRetard> cahiers;
  final Set<String> enFile;

  /// Les seances qui attendent leur point de fin de seance.
  final List<PointAFaire> points;

  /// La lecture des points a echoue : une ligne le dit et relit au toucher.
  final bool pointsIllisibles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Confirmes sans reseau : ils partiront seuls, la ligne reste jusque-la.
    final Map<String, EnvoiCahier> enRoute = points.isEmpty
        ? const <String, EnvoiCahier>{}
        : ref.watch(envoisCahierProvider);
    final Set<PlaceCoffre> pasGardes = enRoute.isEmpty
        ? const <PlaceCoffre>{}
        : ref.watch(pasGardesProvider);
    return GroupeReglages(
      lignes: <LigneRubrique>[
        if (pointsIllisibles)
          LigneRubrique(
            cle: const ValueKey<String>('a-terminer-points-illisibles'),
            icone: AppIcons.suivi,
            libelle: t.pointSeance.titre,
            legende: t.pointSeance.aFaireIllisible,
            onPress: () => ref.invalidate(pointsAFaireProvider),
          ),
        for (final PointAFaire point in points)
          LigneRubrique(
            cle: ValueKey<String>('a-terminer-point-${point.seanceId}'),
            icone: AppIcons.suivi,
            libelle: t.pointSeance.aFaireLigne(
              classe: deDevant(_nomClasse(point.classe)),
            ),
            legende: enRoute[point.seanceId] != null
                ? pasGardes.contains((RayonCahier.envois, point.seanceId))
                      ? t.pointSeance.pasGardeLigne
                      : enRoute[point.seanceId]!.ancien
                      ? t.pointSeance.ancienLigne
                      : t.pointSeance.enRouteLigne
                : t.enseignant.journee.cahierDetail(
                    jour: jourDansLaPhrase(chezMoi(point.debut).weekday),
                    numero: '${chezMoi(point.debut).day}',
                    mois: t.commun.dates.mois[chezMoi(point.debut).month - 1],
                    heure: _hhmm(point.debut),
                  ),
            onPress: () async {
              // `push` : au retour, la liste se relit et la ligne disparait.
              await GoRouter.of(context)
                  .push<void>(Routes.pointSeancePour(point.seanceId));
              if (context.mounted) relireApresPoint(ref.invalidate);
            },
          ),
        for (final CahierEnRetard cahier in cahiers)
          LigneRubrique(
            icone: AppIcons.cahier,
            libelle: t.enseignant.journee.cahierLigne(
              classe: deDevant(_nomClasse(cahier.groupeLibelle)),
            ),
            legende: enFile.contains(cahier.seanceId)
                ? t.enseignant.cahier.enFileTitre
                : t.enseignant.journee.cahierDetail(
                    // Le jour, comme l'heure, au fuseau du profil : jamais le
                    // jour de l'appareil avec l'heure du profil.
                    jour: jourDansLaPhrase(chezMoi(cahier.debut).weekday),
                    numero: '${chezMoi(cahier.debut).day}',
                    mois: t.commun.dates.mois[chezMoi(cahier.debut).month - 1],
                    heure: _hhmm(cahier.debut),
                  ),
            onPress: () async {
              // `push` et non `go` : au retour, la file se relit et la
              // ligne disparait d'elle-meme.
              await GoRouter.of(context)
                  .push<void>(Routes.cahierPour(cahier.seanceId));
              if (context.mounted) {
                ref.invalidate(cahiersEnRetardProvider);
                ref.invalidate(seancesEnseignantProvider);
                ref.invalidate(cahiersEnFileProvider);
              }
            },
          ),
      ],
    );
  }
}

/// « Alertes utiles » : une ligne par alerte, sans destination, sauf l'offre de
/// remplacement « Remplacement urgent », qui mene a l'ecran commun des
/// remplacements ([Routes.enseignantRemplacements]) : c'est la qu'elle
/// s'accepte, premier arrive, premier servi.
class _AlertesUtiles extends StatelessWidget {
  const _AlertesUtiles({
    required this.alertes,
    super.key,
    this.autres = 0,
    this.entete = true,
    this.offres = const <OffreRemplacement>[],
    this.preparations = const <OffreRemplacement>[],
    this.offresIllisibles = false,
    this.lumiere,
    this.coursAnnule,
    this.phrasePartielle,
    this.onReessayerPartiel,
  });

  /// La lumiere de la carte, choisie par l'appelant, ou `null`.
  final NatureHalo? lumiere;

  /// Combien d'alertes de presence ne sont pas montrees : au-dela de zero, un
  /// lien ouvre la page qui les liste toutes.
  final int autres;

  /// Faux sur la page des alertes, qui porte deja le titre.
  final bool entete;

  /// Relance des lectures secondaires (prieres, pauses, cahiers en retard)
  /// quand elles ont echoue, ou `null` si tout a ete lu.
  final String? phrasePartielle;
  final VoidCallback? onReessayerPartiel;

  /// Le cours annule du jour : une carte attenuee avant toute autre alerte,
  /// avec la pastille « Annulee », l'horaire barre et la ligne « pourquoi ».
  final SeanceEnseignant? coursAnnule;
  final List<String> alertes;

  /// Les offres ouvertes du tableau commun (`offresUrgentes`).
  final List<OffreRemplacement> offres;

  /// Les remplacements qui se preparent ([offresEnPreparation]).
  final List<OffreRemplacement> preparations;

  /// Le tableau commun n'a pas pu etre lu : une ligne le dit et mene a
  /// l'ecran commun, qui propose de relire.
  final bool offresIllisibles;

  @override
  Widget build(BuildContext context) {
    final bool lignes =
        alertes.isNotEmpty ||
        offres.isNotEmpty ||
        preparations.isNotEmpty ||
        offresIllisibles;
    void versRemplacements() => unawaited(
      GoRouter.of(context).push<void>(Routes.enseignantRemplacements),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (entete) ...<Widget>[
          SectionHeader(titre: t.enseignant.journee.alertesUtiles),
          Ecart.vSm,
        ],
        if (coursAnnule != null) ...<Widget>[
          _CarteCoursAnnule(cours: coursAnnule!),
          if (lignes) Ecart.vLg,
        ],
        if (lignes)
          LumiereAutour(
            nature: lumiere,
            child: GroupeReglages(
              lignes: <LigneRubrique>[
                // REMPL-1b : une seule source d'offres, une seule destination.
                // L'appui mene a l'ecran commun meme sans remplacement confirme.
                for (final OffreRemplacement offre in offres)
                  LigneRubrique(
                    icone: AppIcons.cours,
                    libelle: titreRemplacementUrgent(offre.debut),
                    legende: offre.classe,
                    onPress: versRemplacements,
                  ),
                for (final OffreRemplacement offre in preparations)
                  LigneRubrique(
                    icone: AppIcons.cours,
                    libelle: titreRemplacementPreparation(offre.debut),
                    legende: offre.classe,
                    onPress: versRemplacements,
                  ),
                if (offresIllisibles)
                  LigneRubrique(
                    icone: AppIcons.avertissement,
                    libelle: t.enseignant.remplacements.sansDonnees,
                    onPress: versRemplacements,
                  ),
                for (final String alerte in alertes)
                  LigneRubrique(icone: AppIcons.avertissement, libelle: alerte),
              ],
            ),
          ),
        // « et N autres » devient un lien vers la page qui les liste toutes
        // (l'exception D6 b tombe).
        if (autres > 0) ...<Widget>[
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LienFleche(
              key: const ValueKey<String>('journee-alertes-voir-autres'),
              libelle: autres == 1
                  ? t.enseignant.journee.voirAutreAlerte
                  : t.enseignant.journee.voirAutresAlertes(nombre: '$autres'),
              alignerEnFin: true,
              onPress: () => unawaited(
                GoRouter.of(context).push<void>(Routes.enseignantAlertes),
              ),
            ),
          ),
        ],
        if (onReessayerPartiel != null) ...<Widget>[
          if (coursAnnule != null || lignes) Ecart.vLg,
          Text(
            phrasePartielle ?? t.enseignant.journee.erreurPartielle,
            key: const ValueKey<String>('journee-erreur-partielle'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          // Le bouton se pose 16 sous le contenu qu'il confirme (R20).
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IntrinsicWidth(
              child: ActionPrincipale(
                key: const ValueKey<String>(
                  'journee-erreur-partielle-reessayer',
                ),
                libelle: t.commun.reessayer,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: onReessayerPartiel,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Le remplacement urgent, en tete de la page, avant la carte de la seance.
///
/// Une ligne par offre ouverte du tableau commun ([offresUrgentes], seule
/// source des offres), sur un fond entier tres legerement teinte : la gravite
/// se dit par l'ordre et par le mot, jamais par une levre. Toute la ligne mene
/// a l'ecran commun des remplacements, la ou l'offre s'accepte (premier arrive,
/// premier servi) ; aucun bouton plein ici (K-56).
class _BandeauUrgent extends StatelessWidget {
  const _BandeauUrgent({
    required this.offres,
    required this.maintenant,
    this.preparations = const <OffreRemplacement>[],
    this.lumiere,
  });

  final List<OffreRemplacement> offres;

  /// Sous les offres ouvertes, d'un ton moins grave : l'enseignant de la seance
  /// peut encore arriver.
  final List<OffreRemplacement> preparations;
  final DateTime maintenant;

  /// La lumiere « remplacement », ou `null`.
  final NatureHalo? lumiere;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Column(
      key: const ValueKey<String>('journee-bandeau-urgent'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // La lumiere entoure l'urgence seule.
        if (offres.isNotEmpty)
          LumiereAutour(
            nature: lumiere,
            child: PileCartes(
              children: <Widget>[
                for (final OffreRemplacement offre in offres)
                  _ligne(
                    context,
                    offre,
                    titre: titreRemplacementUrgent(
                      offre.debut,
                      maintenant: maintenant,
                    ),
                    surface: palette.washAlert,
                  ),
              ],
            ),
          ),
        if (offres.isNotEmpty && preparations.isNotEmpty) Ecart.vLg,
        if (preparations.isNotEmpty)
          PileCartes(
            children: <Widget>[
              for (final OffreRemplacement offre in preparations)
                _ligne(
                  context,
                  offre,
                  titre: titreRemplacementPreparation(offre.debut),
                  surface: palette.washWarning,
                ),
            ],
          ),
      ],
    );
  }

  Widget _ligne(
    BuildContext context,
    OffreRemplacement offre, {
    required String titre,
    required AppColorPair surface,
  }) {
    final TextTheme textes = Theme.of(context).textTheme;
    return AppCard(
      surface: surface,
      lien: true,
      libelleSemantique: '$titre. ${offre.classe}',
      onPress: () => unawaited(
        GoRouter.of(context).push<void>(Routes.enseignantRemplacements),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TexteSansCoupure(
                  titre,
                  style: surface.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
                Ecart.vXs,
                TexteSansCoupure(
                  offre.classe,
                  style: surface.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ],
            ),
          ),
          Ecart.hMd,
          ExcludeSemantics(
            child: Icon(
              AppIcons.chevron.repos,
              size: AppSpacing.xl,
              color: surface.onBackground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Le cours annule du jour : la surface enfoncee (jamais une opacite), la
/// pastille « Annulee », l'horaire barre et la ligne qui dit pourquoi.
///
/// Le serveur ne rend pas encore le motif de l'annulation : la ligne le dit («
/// Motif non communique ») plutot que d'en inventer un. La suite (« seance non
/// facturee », remplacant) viendra avec la donnee.
///
/// Comme la carte de seance, elle nomme sa Classe et y mene par « Voir la
/// Classe » (un lien, K-56 : le seul bouton plein de la page reste celui de la
/// carte de seance).
class _CarteCoursAnnule extends StatelessWidget {
  const _CarteCoursAnnule({required this.cours});

  final SeanceEnseignant cours;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String nom = _nomClasse(cours.groupeLibelle);
    return AppCard(
      key: const ValueKey<String>('journee-cours-annule'),
      surface: surfaceCarteSeance(palette, annulee: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const PastilleEtatSeance(etat: EtatPastilleSeance.annulee),
          Ecart.vMd,
          Semantics(
            header: true,
            child: Text(
              nom,
              style: palette.inkStrong.applyTo(
                textes.titleMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vXs,
          TexteHeureSeance(
            heure: t.enseignant.journee.plage(
              debut: _hhmm(cours.debut),
              fin: _hhmm(cours.fin),
            ),
            annulee: true,
            style: AppTypography.tabulaire(
              palette.inkStrong.applyTo(
                textes.titleMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vXs,
          // Pourquoi, tel que le serveur l'ecrit sur la seance.
          LigneRaisonSeance(
            key: const ValueKey<String>('journee-cours-annule-motif'),
            raison: phraseMotifAnnulation(
              cours.motifAnnulation,
              pour: LecteurMotif.enseignant,
            ),
            repliable: true,
          ),
          Ecart.vMd,
          LienFleche(
            key: const ValueKey<String>('journee-cours-annule-classe'),
            libelle: t.enseignant.journee.voirClasse,
            libelleSemantique: t.enseignant.journee.voirClasseLecteur(
              classe: nom,
            ),
            onPress: () {
              final String? idGroupe = cours.groupeId;
              if (idGroupe == null) {
                GoRouter.of(context).go(Routes.enseignantClasses);
                return;
              }
              // `push` : le retour de l'Espace Classe se referme sur
              // Aujourd'hui (R1), comme la carte de seance.
              unawaited(
                GoRouter.of(context).push<void>(Routes.groupePour(idGroupe)),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// « Votre prochain cours est jeudi a 14:38. », le jour au fuseau du profil,
/// comme l'heure.
String phraseProchainCours(DateTime debut) =>
    t.enseignant.journee.rienAujourdhuiDetail(
      jour: t.disponibilites.joursLongs[chezMoi(debut).weekday - 1],
      heure: _hhmm(debut),
    );

/// Ce que « Ma journee » dit quand elle est vide.
class _RienAujourdhui extends StatelessWidget {
  const _RienAujourdhui({required this.prochain});

  final SeanceEnseignant? prochain;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final SeanceEnseignant? cours = prochain;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(t.enseignant.journee.rienAujourdhui, style: textes.bodyLarge),
        if (cours != null) ...<Widget>[
          Ecart.vXs,
          Text(
            phraseProchainCours(cours.debut),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}

/// Le squelette : la forme de la page qui arrive, sans fausse donnee.
class _Squelette extends StatelessWidget {
  const _Squelette();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Skeleton.tuileBento(hauteur: 240),
      Ecart.vXxl,
      Skeleton.ligneTimeline(lignes: 3),
    ],
  );
}

/// La seance d'enseignant, vue comme la `Seance` que la journee partagee sait
/// lire. `elevePrenom` porte le nom de la Classe et `eleveIdentifiant`
/// l'effectif, ce que `TimelineRow` doit dire d'une seance de Classe.
///
/// `ponytail:` dette assumee (champ de modele partage employe pour un libelle).
Seance _versSeance(SeanceEnseignant seance) => Seance(
  id: seance.id,
  debut: seance.debut,
  fin: seance.fin,
  statut: seance.statut,
  eleveId: '',
  // Le nom de la Classe tel que la carte « Prochaine seance » le dit
  // ([_nomClasse]) : jamais « Classe » devant un nom qui le porte deja.
  elevePrenom: _nomClasse(seance.groupeLibelle),
  eleveIdentifiant: effectifLisible(seance.nbParticipants),
  enseignantId: '',
  enseignantPrenom: '',
  enseignantIdentifiant: '',
  minutesInterruption: seance.minutesInterruption,
);

/// L'enseignant ne donne pas cette seance (« Demande annulee » : il la donne).
bool _enseignantAbsent(EtatAbsence? absence) =>
    absence != null && absence != EtatAbsence.demandeAnnulee;

/// Le nom d'une Classe, « Classe » quand la base n'en donne pas.
String _nomClasse(String? libelle) =>
    libelle == null || libelle.isEmpty ? t.enseignant.journee.classe : libelle;

/// Comment nommer un eleve dans une alerte : son prenom, sinon son identifiant
/// immuable. **Jamais un nom de famille.**
String _nommer(PresenceParticipant ligne) =>
    ligne.prenom.trim().isEmpty ? ligne.identifiantImmuable : ligne.prenom;

/// « Lundi 28 septembre » : la date d'un instant, en toutes lettres, a
/// l'heure du profil ([chezMoi]).
String dateLisible(DateTime instant) {
  final DateTime quand = chezMoi(instant);
  return enTeteArabe(
    t.enseignant.journee.date(
      jour: t.commun.dates.jours[quand.weekday - 1],
      numero: '${quand.day}',
      mois: t.commun.dates.mois[quand.month - 1],
    ),
  );
}

Duration _positive(Duration d) => d.isNegative ? Duration.zero : d;

/// Vrai quand deux instants tombent le meme jour civil, a l'heure du profil.
bool _memeJour(DateTime a, DateTime b) {
  final DateTime x = chezMoi(a);
  final DateTime y = chezMoi(b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// L'heure d'un instant, a l'heure du profil ([heureChezMoi]).
String _hhmm(DateTime quand) => heureChezMoi(quand);

/// « Rejoindre la salle » de la seance [cours] : le seul geste, partage par la
/// carte de la Journee et la feuille « En ce moment » du halo vert. Sans
/// Classe, Mes classes ; une seance en base, la salle ; le cours du moment sans
/// seance, le concierge la cree, puis l'enseignant entre avec elle.
Future<void> rejoindreSeanceEnseignant(
  BuildContext context,
  SeanceEnseignant cours,
) async {
  final GoRouter routeur = GoRouter.of(context);
  final String? idGroupe = cours.groupeId;
  if (idGroupe == null) {
    routeur.go(Routes.enseignantClasses);
    return;
  }
  if (!cours.aCreer) {
    entrerEnSalle(routeur, cours.id, idGroupe);
    return;
  }
  final ProviderContainer conteneur = ProviderScope.containerOf(context);
  await rejoindreClasse(
    context,
    groupeId: idGroupe,
    sessionId: null,
    entrer: (String seance) => entrerEnSalle(routeur, seance, idGroupe),
  );
  conteneur.invalidate(seancesEnseignantProvider);
}

/// « Rejoindre la salle » entre directement dans la salle : camera et micro y
/// sont fermes, il n'y a plus rien a verifier avant. Meme chemin depuis la
/// Journee, Mes classes et la fiche de la Classe.
void entrerEnSalle(GoRouter routeur, String sessionId, String groupeId) =>
    routeur.go(
      Routes.salle,
      // Le billet passe par `extra`, jamais par l'URL.
      extra: BilletSalle(
        sessionId: sessionId,
        emisA: DateTime.now(),
        // Lot salle 3 : entree directe, sans page de preparation.
        preparation: false,
        groupeId: groupeId,
        retour: cheminCourant(routeur),
      ),
    );
