import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/age_eleve.dart';
import '../../core/accessibilite/mode_accessibilite.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/coran/service_coran.dart'
    show pageDuVersetProvider, pagesMushafMedine;
import '../../core/coran/vue_lecteur.dart' show EtatLecteur;
import '../../core/cours_direct/cours_direct.dart';
import '../../core/domain/enums.dart';
import '../../core/enseignant/absence_remplacement.dart'
    show EtatAbsence, etatsAbsenceProvider;
import '../../core/enseignant/modeles_enseignant.dart'
    show GroupeEnseignant, SeanceEnseignant;
import '../../core/enseignant/service_enseignant.dart'
    show groupesEnseignantProvider, seancesEnseignantProvider;
import '../../core/fraicheur/avis_ephemere.dart' show avisEphemereProvider;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart' show LivreLu;
import '../../core/livres_classe/livres_classe_providers.dart'
    show livreLuProvider;
import '../../core/mouvement/passage_salle.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/pause_seance/port_pause_seance.dart';
import '../../core/phrase_classe/port_phrase_classe.dart';
import '../../core/planning/service_planning.dart'
    show remplacantDeSeanceProvider, seancesProvider;
import '../../core/presence/service_presence.dart';
import '../../core/presence/vue_presence.dart';
import '../../core/profil/service_profil_enseignant.dart'
    show ProfilEnseignant, profilEnseignantParIdProvider;
import '../../core/reseau/service_reseau.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/salle_attente/port_salle_attente.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_classe/controleur_recitation.dart';
import '../../core/tc_classe/garde_hors_application.dart';
import '../../core/tc_classe/port_rappel_discret.dart';
import '../../core/tc_classe/port_session_persistante.dart';
import '../../core/tc_classe/rappel_discret.dart'
    show RelaisRappelSalle, portRappelDiscretProvider;
import '../../core/tc_classe/roster_classe_vm.dart';
import '../../core/tc_classe/roster_enseignant.dart';
import '../../core/tc_classe/session_persistante.dart';
import '../../core/tc_classe/teacher_student_projection.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/port_groupes.dart';
import '../../core/tc_horloge/chrono_seance.dart' show BornesChrono;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/port_horloge_seance.dart'
    show horlogeClasseLueProvider;
import '../../core/tc_observation/port_annonce_observation.dart';
import '../../core/tc_outils/etat_outils.dart';
import '../../core/tc_outils/operations_personnelles.dart';
import '../../core/tc_outils/port_annotations.dart';
import '../../core/tc_parcours/port_signalement.dart'
    show portSignalementProvider;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/fermeture_salle.dart';
import '../../core/video/garde_fermeture.dart';
import '../../core/video/garde_passage.dart';
import '../../core/video/gestes_salle.dart';
import '../../core/video/livekit_session_provider.dart';
import '../../core/video/politique_camera.dart';
import '../../core/video/pre_vol.dart';
import '../../core/video/publication_differee.dart';
import '../../core/video/releve_qualite.dart';
import '../../core/video/repli_audio.dart';
import '../../core/video/service_video.dart';
import '../../core/video/seuils_reseau.dart';
import '../../core/video/video_session_provider.dart';
import '../../core/video/video_sobre.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/commande_salle.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_presence.dart';
import '../../core/widgets/marque_staff.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/offline_banner.dart' show ReserveCoinFin;
import '../../core/widgets/page_immersive.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/permanent_notice.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/texte_protege.dart';
import '../accueil_eleve/apres_seance_accessibilite.dart';
import '../accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider, horlogeAppareilProvider;
import '../controleur/compte_rendu_controle.dart' show adresseCompteRendu;
import '../cours_direct/barre_direction.dart';
import '../cours_direct/gestes_cours.dart' show ouvrirLaVisite;
import '../fiche_groupe/etape_eleve.dart' show etapesElevesClasseProvider;
import '../fiche_groupe/fiche_eleve_enseignant.dart' show signalementDisponible;
import '../fiche_groupe/observations_eleve.dart'
    show observationsClasseProvider;
import '../fiche_groupe/preparation_seance.dart';
import '../journee/avant_de_rentrer.dart';
import '../livres_classe/feuille_a_dire.dart';
import '../livres_classe/feuilles_livre_classe.dart';
import '../livres_classe/livres_en_salle.dart';
import '../ma_classe_adulte/ma_classe_adulte_page.dart'
    show ParticipantClasseAdulte, maClasseAdulteProvider;
import '../salle_enseignant/page_coran_salle.dart';
import '../salle_enseignant/panneau_enseignant.dart';
import '../salle_enseignant/partage_support.dart';
import '../salle_enseignant/presentation_coran.dart'
    show SortPresentation, contenuPresenteProvider, presentateurCoranProvider;
import '../salle_seance/actions_seance.dart';
import '../salle_seance/annonce_geste.dart';
import '../salle_seance/avis_son_muet.dart';
import '../salle_seance/bornes_salle.dart';
import '../salle_seance/chrono_salle.dart'
    show horlogeChronoProvider, maintenantProvider;
import '../salle_seance/depuis_salle.dart';
import '../salle_seance/ecriture_seance.dart'
    show
        diffusionEcritureProvider,
        diffusionPointeurProvider,
        pointeurDistantProvider;
import '../salle_seance/lecteur_support.dart';
import '../salle_seance/marque_chrono.dart';
import '../salle_seance/media_salle.dart';
import '../salle_seance/notes_deposees.dart';
import '../salle_seance/panneau_bibliotheque_salle.dart';
import '../salle_seance/phrase_classe.dart';
import '../salle_seance/pilote_dynamique.dart';
import '../salle_seance/presentation_observee.dart';
import '../salle_seance/resultat_seance.dart';
import '../salle_seance/salle_seance.dart';
import '../salle_seance/signalement_seance.dart';
import '../salle_seance/vue_seance.dart';
import '../salle_seance/zone_support.dart';
import '../tc_espace_groupe/roster_classe.dart';
import '../tc_flux_academique/carte_feedback_seance.dart';
import '../tc_mes_groupes/chemins_tc_a.dart';
import '../tc_observation_ui/indicateur_observation.dart';
import 'annuaire_seance.dart';
import 'avant_salle.dart';
import 'camarades_salle.dart';
import 'fiche_seance.dart';
import 'fin_seance_salle.dart';
import 'memoire_page_classe.dart';
import 'page_classe.dart';
import 'passage_second_appareil.dart';
import 'pilote_fin_seance.dart';
import 'position_reprise.dart';
import 'preparation_eleve.dart';
import 'preparation_enseignant.dart';
import 'reprise_support.dart';
import 'scene_classe.dart';
import 'seance_vivante.dart';
import 'suivi_fiche_seance.dart';
import 'synchro_salle.dart';
import 'vue_salle.dart';

export '../salle_seance/relais_salle.dart'
    show chargePause, pauseDepuisCharge, sujetPauseSalle;

/// Un telephone ou une tablette (iOS, Android), la ou la camera arriere existe
/// ; l'ordinateur n'en propose pas.
bool get _appareilMobile =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

/// `ELV-03`, `ENS-03`, `CTR-02` : la salle.
///
/// **Un seul ecran pour trois codes, et pour quatre roles.** Ce qui les
/// distingue n'est pas le role du compte, que le client porte, mais le jeton
/// emis par `create-room-token` : son `role` et ses capacites signees. Un ecran
/// qui se fierait a `sessionProvider` promettrait des commandes que le serveur
/// LiveKit refuserait ensuite, et trois ecrans separes auraient fini par
/// divergerer sur le bandeau permanent -- ce que l'ADR-011 interdit.
///
/// Ce que cet ecran ne fait pas, et ou cela vit a la place :
///
/// - il **n'ecrit aucun appel reseau video** : tout passe par `lib/core/video/`,
///   et il n'importe pas `livekit_client` ;
/// - il **ne calcule aucun etat de presence** : les quatorze etats sont derives
///   en base par `etat_presence()` et lus par `presence_seance_v`, bornee a ce
///   que l'appelant a le droit de savoir. L'ecran les **montre**, il ne les
///   decide pas -- et il ne dit jamais « absent » quand il ne sait pas
///   (invariant J3) ;
/// - il **ne presente aucun contenu lui-meme** : le transport existe depuis le
///   20 septembre 2026 -- `ContenuPresente`, `VideoSessionProvider.presenterContenu`
///   et `contenusPresentes`, sur le canal de donnees LiveKit -- mais la surface
///   qui l'emploie est celle de l'enseignant (`lib/features/salle_enseignant/`),
///   posee par-dessus cet ecran en un seul point. Le bouton « Ouvrir le Coran »
///   n'existe donc toujours pas ici, plutot que d'etre grise.
///
/// TB-11a (plan V2 §5, UX-21) : le tuteur observateur et le controleur
/// **lisent** la presentation de l'enseignant (support, page, affichage,
/// notes) par la surface partagee de la salle de seance (`ZoneSupport`), sans
/// aucune commande d'ecriture, de page ou de rangement. La donnee vient de
/// `presentationObserveeProvider` (non branchee avant TB-BR : la salle garde
/// alors sa scene).
class SallePage extends ConsumerStatefulWidget {
  /// Cree la salle pour une seance.
  const SallePage({
    required this.seanceId,
    super.key,
    this.preparation = false,
    this.groupeId,
    this.eleveId,
    this.interfaceGuidee = false,
    this.cheminCompteRenduControle = Routes.controleurCompteRendu,
    this.retour,
    this.tutoiement = false,
    this.verifierAvantEntree = false,
  });

  /// Vrai, la salle deja ouverte montre d'abord l'avant-salle (essai de la
  /// camera et du micro, interrupteurs, cote avant / arriere) et ne se connecte
  /// qu'au toucher de « Rejoindre la salle ». Jamais d'entree sans ce toucher.
  /// La route `/salle` le passe toujours ; faux seulement pour les harnais et
  /// les demonstrations qui entrent d'eux-memes.
  final bool verifierAvantEntree;

  /// Vrai quand l'ecran d'origine tutoie l'eleve (mineur ou Interface guidee :
  /// la regle de l'Accueil de l'eleve), lu dans le billet : les phrases de
  /// l'avant-salle le tutoient aussi.
  final bool tutoiement;

  /// L'ecran d'ou l'on vient (le dossier du candidat pour un entretien), lu
  /// dans le billet. Quand il est la, la sortie y ramene au lieu de la racine
  /// du role. Une adresse interne qui commence par `/`, jamais une adresse
  /// externe.
  final String? retour;

  /// La page [support] rendue par le lecteur de son support, ou l'etat « ce
  /// support ne peut pas encore s'afficher ici ».
  static Widget pageDuSupport(
    BuildContext context,
    List<SupportDeSalle> connus,
    SupportPageFixe support,
  ) {
    for (final SupportDeSalle s in connus) {
      if (s.id == support.id && s.version == support.version) {
        // Le meme fondu court que la page du Coran au changement de page ; rien
        // sous « reduire les animations » (`FonduAuChangement`).
        return FonduAuChangement(
          cle: '${support.id}:${support.page}',
          child: s.page(context, support.page),
        );
      }
    }
    return const SupportIllisibleIci();
  }

  /// La page du Coran que l'eleve lit en salle (D9).
  static const Key pageEleveKey = ValueKey<String>('salle-page-eleve');

  /// L'eleve qui rejoint la salle depuis l'appareil de son tuteur (D6), lu
  /// dans le billet ; `null` quand la personne connectee entre pour elle-meme.
  final String? eleveId;

  /// Vrai quand la salle s'ouvre dans l'Interface guidee de [eleveId] : la
  /// barre « Seance toujours en direct » le redit au retour.
  final bool interfaceGuidee;

  /// La sortie du controleur. La demonstration la redirige vers son compte
  /// rendu fictif.
  final String cheminCompteRenduControle;

  /// Montrer d'abord la preparation de l'enseignant. Vrai seulement depuis «
  /// Preparer l'entree » : rien n'est connecte avant « Entrer dans la classe ».
  final bool preparation;

  /// La classe d'origine, pour « Retour a la Classe » et le contexte.
  final String? groupeId;

  /// La tuile « Coran » du choix des supports (lot salle 2).
  static const Key supportCoranKey = ValueKey<String>('salle-support-coran');

  /// L'annonce du son recu bloque par le navigateur.
  static const Key sonBloqueKey = ValueKey<String>('salle-son-bloque');

  /// Le lien « Activer le son » de cette annonce.
  static const Key activerSonKey = ValueKey<String>('salle-activer-son');

  /// La seance visee, lue dans le billet d'entree. Elle ne transite jamais par
  /// l'URL : une adresse copiee arrive sans billet et repart.
  final String seanceId;

  @override
  ConsumerState<SallePage> createState() => _SallePageEtat();
}

class _SallePageEtat extends ConsumerState<SallePage> {
  /// Le moteur, capture une fois.
  ///
  /// Capture et non relu dans `dispose` : un `ref.read` au demontage arrive
  /// apres que le conteneur a commence a se defaire, et c'est precisement la
  /// que la liberation des pistes doit encore fonctionner.
  late final VideoSessionProvider _moteur = ref.read(moteurSalleProvider);

  /// Le fournisseur dit-il que la salle a ete ouverte ailleurs ?
  bool get _ouverteAilleurs => switch (_moteur) {
    final MotifEchecSalle motif => motif.ouverteAilleurs,
    _ => false,
  };

  /// Le serveur a-t-il ferme la salle elle-meme (seance finie) ? Ni une panne,
  /// ni une exclusion.
  bool get _salleFermee => switch (_moteur) {
    final FermetureParLeServeur fermeture => fermeture.salleFermee,
    _ => false,
  };

  /// Le proprietaire de l'appel hors de l'ecran : la salle lui confie l'appel
  /// ouvert, et le retour arriere ne coupe plus rien.
  late final ControleurSessionPersistante _session = ref.read(
    controleurSessionProvider,
  );

  /// Vrai quand le controleur de session pilote le moteur de cette salle :
  /// toujours en production ; pas dans une demonstration qui surcharge le
  /// moteur sous la racine.
  late final bool _confiable = _session.pilote(_moteur);

  /// L'appel de cette seance est confie au controleur.
  bool get _tenu => _confiable && _session.tient(widget.seanceId);

  StreamSubscription<EtatSalle>? _sEtats;
  StreamSubscription<List<ParticipantSalle>>? _sParticipants;
  StreamSubscription<QualiteLien>? _sQualite;

  /// Les droits de publication que le serveur change pendant la seance
  /// (`DroitsPublicationVivants`).
  StreamSubscription<AccesSalle>? _sAcces;

  /// Le navigateur bloque le son recu (`SonRecuBloque` du moteur).
  StreamSubscription<bool>? _sSon;
  bool _sonBloque = false;

  /// Le micro arrete tout seul, et reste ferme ([MicroPerduDeLaSalle]).
  StreamSubscription<void>? _sMicroPerdu;

  void _direMicroPerdu() => _annoncer(
    AnnonceGeste(
      cle: const ValueKey<String>('micro-perdu-annonce'),
      titre: _tutoieSalle
          ? t.salle.situations.microPerduTitreTutoie
          : t.salle.situations.microPerduTitre,
      message: _tutoieSalle
          ? t.salle.situations.microPerduTutoie
          : t.salle.situations.microPerdu,
      ton: TonEtat.alerte,
    ),
  );

  /// La coupure automatique de la camera (`VideoSobreDeLaSalle` du moteur),
  /// dite par une annonce discrete.
  StreamSubscription<RaisonCoupureCamera?>? _sCoupureCamera;

  /// La coupure automatique en cours, ou `null` : l'image n'est pas envoyee
  /// (arbitrage du pilote du 04/12/2026 : la commande le dit, jamais
  /// « Camera eteinte »).
  RaisonCoupureCamera? _coupureCamera;

  /// Pose au moteur ce que la salle montre ([SceneVideo]) : LA politique
  /// video (`video_sobre.dart`) coupe la camera et les abonnements. Pose
  /// hors du dessin (le moteur publie ensuite ses participants). La scene
  /// de reference est celle du moteur : remise a l'ordinaire a la sortie,
  /// elle est reposee a la prochaine entree.
  void _poserSceneVideo(SceneVideo scene) {
    if (_moteur case final VideoSobreDeLaSalle sobre) {
      if (sobre.sceneVideo == scene) return;
      // Jamais apres la fermeture de l'ecran : la scene « salle fermee »
      // posee par [dispose] ne doit pas etre ecrasee.
      scheduleMicrotask(() {
        if (mounted) sobre.reglerSceneVideo(scene);
      });
    }
  }

  /// VIDEO-SOBRE : l'image de l'enseignant n'est plus envoyee pendant un
  /// partage ; une annonce discrete dit pourquoi et comment l'envoyer de
  /// nouveau. Arbitrage du pilote du 04/12/2026 (« le voyant doit dire la
  /// verite ») : jamais « camera eteinte » ni « camera coupee », la capture
  /// pouvant encore tourner (2 minutes au plus).
  void _direCoupureCamera(RaisonCoupureCamera? raison) {
    if (mounted && raison != _coupureCamera) {
      setState(() => _coupureCamera = raison);
    }
    if (raison == RaisonCoupureCamera.aRallumer) {
      // Revue finale du 04/12 (point 1) : la capture arretee au bout de
      // 2 minutes ne repart que d'un geste ; l'annonce dit lequel.
      _annoncer(
        AnnonceGeste(
          cle: const ValueKey<String>('video-sobre-image-a-renvoyer'),
          titre: _tutoieSalle
              ? t.videoSobre.imageARenvoyerTitreTutoie
              : t.videoSobre.imageARenvoyerTitre,
          message: _tutoieSalle
              ? t.videoSobre.imageARenvoyerTutoie
              : t.videoSobre.imageARenvoyer,
        ),
      );
      return;
    }
    if (raison != RaisonCoupureCamera.partage) return;
    _annoncer(
      AnnonceGeste(
        cle: const ValueKey<String>('video-sobre-camera-coupee'),
        titre: _tutoieSalle
            ? t.videoSobre.imageNonEnvoyeeTitreTutoie
            : t.videoSobre.imageNonEnvoyeeTitre,
        message: _tutoieSalle
            ? t.videoSobre.imageNonEnvoyeePartageTutoie
            : t.videoSobre.imageNonEnvoyeePartage,
      ),
    );
  }

  /// Le controleur de session dit que l'eleve est sorti de la salle apres une
  /// absence hors de l'application
  /// ([EtatSessionPersistante.sortieHorsApplication]).
  StreamSubscription<EtatSessionPersistante>? _sHorsApplication;

  /// L'ecran du retour, si la sortie vise cette seance. Vrai quand il est pose.
  bool _lireSortieHorsApplication(EtatSessionPersistante etat) {
    if (etat.sortieHorsApplication?.sessionId != widget.seanceId) {
      return false;
    }
    _session.oublierSortieHorsApplication();
    _veilleCamera?.cancel();
    _veilleCamera = null;
    // Le controleur a deja libere la seance de l'appel.
    _libererSeanceLocale();
    _enPreparation = false;
    _sortieEleve = IssueSeance.horsApplication;
    return true;
  }

  /// Le premier toucher n'importe ou dans la salle relance le son recu, en
  /// silence : le navigateur ne le lit que sur un geste. Plus aucune carte « Le
  /// son est coupe » : elle etait fausse sur iPad (Safari laisse
  /// `canPlaybackAudio` a faux alors que le son passe).
  bool _sonTouche = false;

  void _debloquerSonAuToucher() {
    if (_sonTouche && !_sonBloque) return;
    _sonTouche = true;
    if (_moteur case final SonRecuBloque son) {
      unawaited(_activerSon(son));
    }
  }

  /// Relance la lecture ; le moteur relit ensuite l'etat REEL des elements
  /// audio du navigateur.
  Future<void> _activerSon(SonRecuBloque son) async {
    await son.activerSon();
    if (mounted) setState(() => _sonBloque = son.sonBloque);
  }

  /// L'avis du son, petit et hors du texte (coin de fin du haut de l'ecran,
  /// au-dessus de la page), seulement quand le son recu reste muet APRES un
  /// toucher. Il disparait seul des que le son passe.
  Widget? get _avisSon => _sonBloque && _sonTouche && _impasse == null
      ? PositionedDirectional(
          key: SallePage.sonBloqueKey,
          top: AppSpacing.xs,
          end: AppSpacing.sm,
          child: SafeArea(
            bottom: false,
            child: AvisSonMuet(
              key: SallePage.activerSonKey,
              onPress: _debloquerSonAuToucher,
            ),
          ),
        )
      : null;

  /// La synchronisation de la salle et LA Dynamique chrono de la seance
  /// (alertes, marques, sonnerie de l'appel, pause proposee, arrivees,
  /// recitation) ne vivent plus dans cette page : le controleur de session les
  /// tient le temps de l'appel ([SeanceVivante]), et la salle reduite lit les
  /// memes. La page s'y abonne a l'ouverture et s'en desabonne a la fermeture ;
  /// elle ne cree rien.
  ///
  /// Sans controleur qui tienne l'appel (demonstration ou test qui surcharge le
  /// moteur sous la racine, [_confiable] faux), la page cree la sienne, liberee
  /// avec elle ([_seanceLocale]) : l'ancienne regle.
  SeanceVivante? get _seance {
    if (_confiable) {
      final SeanceVivante? tenue = seanceTenue(_session, widget.seanceId);
      // Un controleur sans fabrique (test du controleur seul) tient l'appel
      // sans seance : la page garde la sienne.
      if (tenue != null || !_tenu) return tenue;
    }
    final SeanceVivante? locale = _seanceLocale;
    if (locale != null && !locale.libere) return locale;
    final AccesSalle? acces = _acces;
    if (acces == null || _sortieEleve != null) return null;
    // La synchronisation a besoin du profil : tant que la session n'est pas
    // lue, rien n'est cree (la composition suivante reessaie).
    final String? profil = _lireProfil();
    if (profil == null) return null;
    return _seanceLocale = creerSeanceVivante(
      cours: SessionEnCours(
        sessionId: widget.seanceId,
        groupeId: widget.groupeId ?? '',
        libelleGroupe: '',
        eleveId: widget.eleveId,
        interfaceGuidee: widget.interfaceGuidee,
      ),
      acces: acces,
      moteur: _moteur,
      lire: ref.read,
      profilLocalId: profil,
      // Un appel deja tenu (controleur defait sous la page) : la recitation
      // a deja ete relue a l'entree.
      terminerRecitationALEntree: !_tenu,
      relirePause: () {
        if (mounted) ref.invalidate(pauseSeanceProvider(widget.seanceId));
      },
    );
  }

  /// Le profil de cet appareil ; nul tant que la session n'est pas lue.
  String? _lireProfil() {
    try {
      return ref.read(sessionProvider).profileId;
    } on Object {
      return null;
    }
  }

  /// La seance tenue par cette page seule ([_confiable] faux).
  SeanceVivante? _seanceLocale;

  /// La seance a laquelle la page est abonnee.
  SeanceVivante? _seanceSuivie;

  /// S'abonne a la seance courante (et se desabonne de la precedente) : la
  /// page se redessine quand la parole, le tableau ou la pause recue
  /// changent. Aucune logique ici : elle vit dans la seance.
  ///
  /// [redessiner] : appele hors de la construction (adoption de l'appel,
  /// etat du controleur), la page se redessine si la seance a change.
  void _raccorderSeance({bool redessiner = false}) {
    final SeanceVivante? s = _seance;
    if (identical(s, _seanceSuivie)) return;
    _seanceSuivie?.removeListener(_seanceChange);
    _seanceSuivie = s;
    s?.addListener(_seanceChange);
    _piloteFinSuivi?.removeListener(_finChangee);
    _piloteFinSuivi = s?.finSeance;
    _piloteFinSuivi?.addListener(_finChangee);
    _apresLaFin =
        _piloteFinSuivi?.phase != null &&
        _piloteFinSuivi!.phase != PhaseFinSalle.avant;
    if (redessiner && mounted) setState(() {});
  }

  PiloteFinSeance? _piloteFinSuivi;

  /// La fin prevue est passee (`finie`, l'avertissement, le compte a rebours ou
  /// la coupure). Jamais devine : tant que le serveur n'a pas servi l'heure de
  /// la fin, la phase reste `avant`.
  bool _apresLaFin = false;

  void _finChangee() {
    final PiloteFinSeance? pilote = _piloteFinSuivi;
    if (pilote == null || !mounted) return;
    final bool apres = pilote.phase != PhaseFinSalle.avant;
    if (apres == _apresLaFin) return;
    _apresLaFin = apres;
    _seanceChange();
  }

  void _seanceChange() {
    if (!mounted) return;
    // La seance peut finir pendant une construction (conteneur defait) : la
    // page se redessine apres l'image.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  /// Libere la seance tenue par la page seule ; celle du controleur vit et
  /// meurt avec l'appel.
  void _libererSeanceLocale() {
    final SeanceVivante? locale = _seanceLocale;
    _seanceLocale = null;
    if (locale != null) unawaited(locale.liberer());
  }

  /// La synchronisation de la seance, ou `null`.
  SynchroSalle? get _synchro => _seance?.synchro;

  bool _materielPret = false;

  /// La preparation de l'enseignant est a l'ecran : rien n'est connecte.
  bool _enPreparation = false;

  /// L'heure d'ouverture que le serveur a donnee en refusant le jeton
  /// (`pas_encore_ouverte`). Non nulle : l'avant-salle est a l'ecran, rien
  /// n'est connecte a LiveKit, et plus rien n'est demande au serveur avant «
  /// Rejoindre la salle ».
  DateTime? _avantSalle;

  /// Le serveur vient de dire « pas encore ouverte » alors que l'heure connue
  /// disait le contraire : elle est en doute jusqu'a sa relecture.
  bool _heureEnDoute = false;

  /// Une entree est en cours : un second appel concurrent a [_entrer] est
  /// ignore, un seul jeton est demande.
  bool _entreeEnCours = false;

  /// L'heure du serveur, lue par l'ancre deja mesuree (`ancre.a()`), a
  /// defaut celle de l'appareil. Aucune lecture de plus.
  DateTime _maintenantServeur() {
    final DateTime appareil = ref.read(horlogeAppareilProvider)();
    // Jamais de mesure declenchee ici : seulement l'ancre deja lue.
    final AncreServeur? ancre = ref.exists(ancreServeurMesureeProvider)
        ? ref.read(ancreServeurMesureeProvider).value
        : null;
    return (ancre?.a(appareil) ?? appareil).toUtc();
  }

  /// Vrai pour qui suit le cours : l'eleve, et le compte adulte dont le serveur
  /// sert la capacite « eleve autonome ». Un tuteur seul reste observateur,
  /// sans preparation (D-14).
  static bool _suitLesCours(SessionState s) =>
      s.role == AppRole.student ||
      (s.role == AppRole.guardian && s.eleveAutonome);

  /// L'eleve a choisi « Continuer sans micro » : le micro reste coupe, le
  /// blocage materiel ne l'arrete plus.
  bool _sansMicro = false;
  AccesSalle? _acces;

  /// La camera choisie dans l'avant-salle (jusqu'a la sortie).
  ChoixCamera? _cameraChoisie;

  /// Le micro choisi dans l'avant-salle (jusqu'a la sortie), donne au moteur
  /// avant chaque entree.
  String? _microChoisi;

  /// Les interrupteurs de l'avant-salle au moment d'entrer (enseignant) ; `null`
  /// : aucun essai ouvert, rien ne s'ouvre.
  ReglagesEntree? _reglagesEntree;

  /// L'entree en cours vient de « Rejoindre la salle » : son etat se dit une
  /// fois. Une reprise de l'appel garde l'etat de la salle, sans phrase.
  bool _direEtatEntree = false;

  void _poserMicroChoisi() {
    if (_moteur case final MicroChoisiDeLaSalle moteur) {
      moteur.microChoisi = _microChoisi;
    }
  }

  CauseImpasse? _impasse;

  /// K4 n° 13 : la relecture periodique de la politique de camera de
  /// l'eleve, armee une fois la salle ouverte ([_armerVeilleCamera]).
  Timer? _veilleCamera;

  /// Une relecture est en cours : la suivante attend.
  bool _relectureCamera = false;
  EtatSalle _etatMoteur = EtatSalle.absent;

  /// Vrai des que la salle s'est ouverte a cette entree.
  bool _aEteConnecte = false;

  /// Les eleves que cette salle a vus en direct : partis, ils ne sont plus
  /// « pas encore arrives ».
  final Set<String> _elevesVus = <String>{};
  Timer? _presenceApresDepart;

  /// Un eleve n'est plus la : la presence se relit tout de suite, puis une fois
  /// encore, pour dire s'il a quitte ou si sa connexion a coupe, sans attendre
  /// les 20 secondes de la relecture.
  void _retenirEleves(List<ParticipantSalle> liste) {
    Iterable<String> eleves(List<ParticipantSalle> l) => <String>[
      for (final ParticipantSalle p in l)
        if (!p.estLocal &&
            p.identite.isNotEmpty &&
            RoleSalle.depuis(p.role) == RoleSalle.eleve)
          p.identite,
    ];
    final Set<String> presents = eleves(liste).toSet();
    final bool depart = eleves(_participants)
        .any((String e) => !presents.contains(e));
    _elevesVus.addAll(presents);
    if (!depart || RoleSalle.depuis(_acces?.role) != RoleSalle.enseignant) {
      return;
    }
    ref.invalidate(presenceSeanceProvider(widget.seanceId));
    _presenceApresDepart?.cancel();
    _presenceApresDepart = Timer(SuiviArrivees.attenteDepart, () {
      if (mounted) ref.invalidate(presenceSeanceProvider(widget.seanceId));
    });
  }

  /// Lot salle 3 : le repli audio, suivi sur le flux de qualite avec la meme
  /// hysteresis que le moteur ; la pilule d'etat dit « Image coupee... La voix
  /// continue. » tant qu'il dure.
  final RepliAudio _repliAffiche = RepliAudio();

  /// Le reseau de chaque participant, filtre contre le clignotement ; en
  /// memoire seulement, rien n'est conserve.
  late final SuiviReseau _suiviReseau = SuiviReseau(
    quandChange: () {
      if (mounted) setState(_releverQualite);
    },
  );

  /// Le releve de qualite garde comme preuve. L'appareil n'envoie que SA ligne,
  /// a un rythme borne.
  late final EnvoiReleve _envoiReleve = EnvoiReleve(
    port: () => ref.read(portReleveQualiteProvider),
    // Le serveur vient de repondre qu'il tient le releve : l'information
    // peut s'afficher.
    quandTenu: () {
      if (mounted) setState(() {});
    },
  );

  void _releverQualite() => _envoiReleve.observer(
    seanceId: widget.seanceId,
    participants: _participants,
    etats: _suiviReseau.etats(),
  );
  List<ParticipantSalle> _participants = const <ParticipantSalle>[];
  QualiteLien _qualite = QualiteLien.inconnue;

  /// La fin de l'enseignant qui a fait cours, figee a la sortie : le
  /// recapitulatif lit la presence d'AVANT la deconnexion (I-6).
  VueSeance? _finEnseignant;

  bool _cahierIndisponible = false;

  /// L'eleve sorti de la salle.
  IssueSeance? _sortieEleve;

  /// L'heure de fin servie par le serveur, dite par l'ecran de fin de l'eleve
  /// (« La seance s'est terminee a 18:00. »).
  DateTime? _finServeur;

  /// Le motif du dernier refus d'acces, quand le serveur l'a donne.
  DetailRefusSalle? _detailRefus;

  /// Une seule verification de fin a la fois.
  bool _verificationFin = false;

  /// Salle en groupe : le dernier geste sur un eleve qui n'a pas abouti, dit
  /// dans le panneau Eleves, ou `null`.
  String? _echecGeste;

  /// L'etat local de la salle de seance (rien n'est diffuse) : zoom de la page
  /// (paliers 100 a 200 %), page agrandie, panneau et contexte.
  double _zoom = paliersZoom.first;
  bool _agrandi = false;
  PanneauOuvert _panneau = PanneauOuvert.aucun;
  ContexteOuvert _contexte = ContexteOuvert.aucun;

  /// S0.3 : l'enseignant a ouvert le tableau blanc (ferme par defaut).
  bool _tableau = false;

  /// Le document que l'enseignant regarde, pour lui seul, ou `null` : il voit
  /// ce que la classe voit. Jamais envoye : la classe ne recoit que « Partager
  /// ».
  ContenuPresente? _lecture;

  /// Le partage part (aucun geste le temps de l'envoi).
  bool _envoiPartage = false;

  /// L'envoi en cours est une fermeture pour toute la classe.
  bool _fermeture = false;

  /// Le dernier partage n'a pas ete confirme (droit refuse, delai, panne) : «
  /// Reessayer ».
  bool _echecPartage = false;

  /// L'enseignant a cache la page a la classe ; il la garde ouverte.
  bool _cachePartage = false;

  /// La pause en cours, telle que la salle l'a vue a la derniere construction
  /// (pour agir une fois au debut et une fois a la fin).
  bool _pauseVue = false;

  String? _echecRappel;

  /// N3, S2 : le dernier geste sur la pause n'est pas confirme (K-59).
  String? _echecPause;

  /// Ce que le dernier geste dit a la personne (appel recu, recitation, retour
  /// a l'enseignant), ou `null`. Une seule place pour tous les roles et tous
  /// les ecrans ([CoucheAnnonceGeste]) ; elle s'efface seule.
  AnnonceGeste? _annonce;
  Timer? _finAnnonce;

  /// Le tutoiement de la salle affichee (lu a la composition).
  bool _tutoieSalle = false;

  /// La relecture de l'etat d'attente de la seance (eleve, tuteur qui observe),
  /// tant que la salle attend.
  Timer? _relireAttente;

  /// Le rythme de cette relecture : assez court pour que la pancarte suive le
  /// remplacement, assez long pour ne pas charger le serveur (une lecture
  /// courte, seulement quand personne d'autre n'est la).
  static const Duration rythmeAttente = Duration(seconds: 20);

  /// L'etat d'attente servi, pour l'eleve et le tuteur qui observe, seul dans
  /// la salle avant la fin prevue ; `null` ailleurs, avant la premiere lecture
  /// et sans source (la salle garde sa phrase d'avant). Relu toutes les
  /// [rythmeAttente] tant que la salle attend ; la relecture s'arrete des que
  /// quelqu'un arrive, a la fin, et avec la page.
  EtatAttenteSalle? _attenteServie(VueSalle vue) {
    final bool attend =
        !_apresLaFin &&
        (vue.role == RoleSalle.eleve ||
            vue.role == RoleSalle.tuteurObservateur) &&
        vue.dominant == null &&
        vue.autres.isEmpty;
    if (!attend) {
      _arreterRelectureAttente();
      return null;
    }
    final AsyncValue<EtatAttenteSalle> lecture = ref.watch(
      etatAttenteSalleProvider(widget.seanceId),
    );
    if (lecture.error is CapaciteIndisponible) {
      _arreterRelectureAttente();
      return null;
    }
    // La relecture part apres la premiere reponse (valeur ou echec passager),
    // jamais pendant la toute premiere lecture.
    if (!lecture.hasValue && !lecture.hasError) return null;
    _relireAttente ??= Timer.periodic(rythmeAttente, (Timer _) {
      if (mounted) ref.invalidate(etatAttenteSalleProvider(widget.seanceId));
    });
    return lecture.value;
  }

  /// Vrai pendant la premiere lecture de l'attente : le serveur n'a pas encore
  /// dit si l'enseignant est la, l'ecran ne le suppose pas absent.
  bool _attenteEnLecture(VueSalle vue) {
    if (vue.role != RoleSalle.eleve ||
        _apresLaFin ||
        vue.dominant != null ||
        vue.autres.isNotEmpty) {
      return false;
    }
    final AsyncValue<EtatAttenteSalle> lecture = ref.watch(
      etatAttenteSalleProvider(widget.seanceId),
    );
    if (lecture.hasValue || lecture.hasError) {
      _delaiLecture?.cancel();
      _delaiLecture = null;
      return false;
    }
    // Un serveur qui ne repond pas ne retient pas la scene : passe le delai,
    // elle redevient celle d'avant.
    _delaiLecture ??= Timer(AppDelais.requeteMax, () {
      if (mounted) setState(() => _lectureTropLongue = true);
    });
    return !_lectureTropLongue;
  }

  Timer? _delaiLecture;
  bool _lectureTropLongue = false;

  void _arreterRelectureAttente() {
    _relireAttente?.cancel();
    _relireAttente = null;
  }

  /// Le motif d'une seance annulee, quand la salle refuse l'entree pour cette
  /// raison et que le serveur le dit a cette personne (l'eleve, le tuteur) ;
  /// `null` sinon (la phrase d'avant).
  ///
  /// L'enseignant aussi lit pourquoi. `salle_etat_attente` le refuse (il
  /// n'attend personne) ; sa seance, lue dans ses seances
  /// (`mes_seances_enseignant_v`), porte le motif ecrit par le serveur, dit
  /// avec la regle de sa carte d'Aujourd'hui (« Motif non communiqué » plutot
  /// qu'un refus muet). Une seance absente de ses seances : la phrase d'avant.
  String? _motifImpasse() {
    if (_detailRefus?.motif != MotifServeurSalle.annulee) return null;
    if (ref.watch(sessionProvider).role == AppRole.teacher) {
      final SeanceEnseignant? sienne = _maSeance();
      if (sienne == null) return null;
      return phraseRaisonEtSuite(
        raisonAnnulationEnseignant(
          sienne.motifAnnulation,
          apresAbsenceSansRemplacant:
              ref.watch(etatsAbsenceProvider)[sienne.id] ==
              EtatAbsence.seanceAnnulee,
        ),
      );
    }
    final EtatAttenteSalle? etat = ref
        .watch(etatAttenteSalleProvider(widget.seanceId))
        .value;
    final MotifAnnulation? motif = etat?.motif;
    if (etat?.situation != SituationAttente.annulee || motif == null) {
      return null;
    }
    return motif.phrase(
      pour: _tutoieSalle ? LecteurMotif.enfant : LecteurMotif.famille,
    );
  }

  /// Cette seance, lue dans les seances de l'enseignant ; `null` sinon.
  SeanceEnseignant? _maSeance() {
    for (final SeanceEnseignant s
        in ref.watch(seancesEnseignantProvider).value ??
            const <SeanceEnseignant>[]) {
      if (s.id == widget.seanceId) return s;
    }
    return null;
  }

  /// Au debut de la pause, ferme le micro et la camera de cet appareil (le
  /// serveur de visio ne les ferme pas pour tous : chaque appareil le fait pour
  /// lui). Une fois par debut de pause.
  void _suivrePause(
    bool enCours,
    ParticipantSalle? moi, {
    DateTime? reprise,
    bool eleve = false,
  }) {
    if (enCours == _pauseVue) return;
    _pauseVue = enCours;
    // P6-MICRO-PAUSE : la pause finit seule a l'heure de reprise ; l'eleve
    // redemande son droit de publier a ce moment-la, sans attendre
    // « Terminer » ni un evenement de la salle.
    if (enCours && eleve && reprise != null) {
      if (_moteur case final ReveilPublication reveil) {
        final Duration reste = reprise.difference(DateTime.now().toUtc());
        reveil.reveillerPublicationApres(
          (reste.isNegative ? Duration.zero : reste) +
              const Duration(seconds: 1),
        );
      }
    }
    final bool micro = moi?.micro ?? false;
    final bool camera = moi?.camera ?? false;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      // La fin se dit dans la Dynamique chrono (« La pause est finie »,
      // `PilotePause`), avec le micro a rouvrir : une seule annonce.
      if (enCours) {
        unawaited(_fermerPourLaPause(micro: micro, camera: camera));
      }
    });
  }

  Future<void> _fermerPourLaPause({
    required bool micro,
    required bool camera,
  }) async {
    try {
      if (_moteur case final MicroPerduDeLaSalle perdu) {
        perdu.oublierMicroPerdu();
      }
      if (micro) await _moteur.reglerMicro(actif: false);
      if (camera) await _moteur.reglerCamera(actif: false);
    } on Object catch (erreur) {
      // La pause continue ; le micro reste ce qu'il etait, la scene ne dit
      // rien de faux (elle ne parle que de ce qui a ete ferme).
      journalDev('pause : fermeture du micro ou de la camera : $erreur');
    }
  }

  /// Les commandes en direct de la salle (pause, readmettre, gestes sur un
  /// eleve) sont des gestes courants. **Un seul envoi a la fois par geste** : un
  /// double appui ne part pas deux fois. Un tour de page, lui, attend son tour
  /// ([_tournerLaClasse]).
  final Set<String> _gestesEnVol = <String>{};

  Future<void> _unALaFois(String cle, Future<void> Function() geste) async {
    if (!_gestesEnVol.add(cle)) return;
    try {
      await geste();
    } finally {
      _gestesEnVol.remove(cle);
    }
  }

  /// L'avis en haut de l'ecran quand une commande que le serveur ou la salle
  /// n'a pas confirmee est revenue en arriere : une phrase vraie, ce qui n'a
  /// pas change et quoi faire (K-59, D5 : « non confirme »).
  void _gesteNonConfirme(String cle, String titre, String message) => _annoncer(
    AnnonceGeste(
      cle: ValueKey<String>(cle),
      titre: titre,
      message: message,
      ton: TonEtat.alerte,
    ),
  );

  void _annoncer(AnnonceGeste annonce) {
    if (!mounted) return;
    _finAnnonce?.cancel();
    _finAnnonce = Timer(AppMouvement.annonceGesteMaintien, () {
      if (mounted) setState(() => _annonce = null);
    });
    setState(() => _annonce = annonce);
  }

  /// Le transport du rappel discret pendant que cette salle vit
  /// (`RelaisRappelSalle`) : un paquet adresse au seul eleve vise, sur le
  /// canal de donnees de l'enseignant. Le cooldown reste celui du port.
  Future<void> _envoyerRappel({
    required String sessionId,
    required String academyId,
  }) async {
    final SynchroSalle? synchro = _synchro;
    final String? profil = _profilDe(academyId);
    if (synchro == null || profil == null || sessionId != widget.seanceId) {
      throw const EchecRappel(MotifEchecRappel.transport);
    }
    await synchro.emettreRappel(academyId: academyId, profilCible: profil);
  }

  /// D14 (S0) : le dernier refus d'allumer la camera, tel que le navigateur
  /// l'a dit, ou `null`.
  String? _erreurCamera;

  /// Lot salle 3 : tout bandeau d'erreur se ferme. Vrai quand l'usager a ferme
  /// le message de la camera ; un nouvel essai le fait revenir s'il echoue
  /// encore.
  bool _erreurCameraFermee = false;

  /// Les essais de la camera : chacun redit son message.
  int _essaisCamera = 0;

  /// Lot salle 3 : le pre-vol sait qu'il n'y a aucune camera ; un appui sur «
  /// camera » dit la phrase existante sans rien demander au navigateur.
  bool _cameraAbsente = false;

  /// La scene video au premier plan, choisie d'un toucher ; `null` :
  /// automatique (l'eleve sans page presentee la voit en grand).
  bool? _scenePremierPlan;

  /// L'ecran rouvert depuis l'ile (« Retourner dans la salle ») se redeplie
  /// depuis le haut ([FaconPassage.depuisIle]).
  bool _depuisIle = false;

  // Pas de commande « Agrandir le support » dans la salle du controleur tant
  // qu'aucun support n'y est rendu. Elle agrandissait l'enseignant (la personne
  // dominante), pas un support. Elle reviendra avec le rendu du support
  // partage.

  // CTRL-SON-1 (decision du directeur C5 = a) : pas de commande « Son reçu »
  // dans la salle du controleur jusqu'a BR-1. Une bascule locale changeait le
  // mot sans rien couper ; le moteur doit d'abord savoir couper la lecture
  // des pistes recues (ligne BR de CT-BR.md).

  bool _memoireAmorcee = false;

  @override
  void initState() {
    super.initState();
    // On ecoute AVANT d'entrer : le moteur publie son premier etat pendant
    // `rejoindre`, et un abonnement pose apres manquerait la connexion.
    _sEtats = _moteur.etats.listen((EtatSalle etat) {
      if (mounted) {
        setState(() {
          // Une coupure trop courte pour avoir ete dite ne s'annonce pas non
          // plus « retablie ».
          _etatMoteur =
              etat == EtatSalle.retabli &&
                  (_etatMoteur == EtatSalle.connecte ||
                      _etatMoteur == EtatSalle.instable)
              ? EtatSalle.connecte
              : etat;
          // Lot salle 3 : un echec qui suit une salle ouverte est une connexion
          // perdue pour de bon, pas une salle qui n'a pas pu s'ouvrir ; jamais
          // un ecran « Connexion » fige.
          if (etat == EtatSalle.connecte || etat == EtatSalle.retabli) {
            _aEteConnecte = true;
          } else if (etat == EtatSalle.echec && _ouverteAilleurs) {
            // Ouverte ailleurs par le meme compte ; ni panne de reseau, ni fin
            // de seance a verifier.
            _impasse = CauseImpasse.ouverteAilleurs;
          } else if (etat == EtatSalle.echec && _salleFermee) {
            // Le serveur a ferme la salle, la seance est terminee. Ni «
            // connexion perdue », ni « votre enseignant vous a fait sortir » :
            // l'ecran de fin de chaque role le dit.
            _impasse = CauseImpasse.seanceTerminee;
            unawaited(Future<void>.microtask(_seanceFermee));
          } else if (etat == EtatSalle.echec && _aEteConnecte) {
            _impasse = CauseImpasse.connexionPerdue;
            // La connexion est tombee ; le serveur dit-il que la seance est
            // finie ?
            unawaited(Future<void>.microtask(_verifierFin));
          } else if (etat == EtatSalle.retire) {
            // Seul un eleve est sorti par l'enseignant. Un observateur (sans
            // voix), ou qui tenait le cours et que la direction a remplace
            // (01/01/2027) : le serveur dit pourquoi il l'a retire.
            final CapacitesSalle? c = _acces?.capacites;
            final bool tenait = c?.peutModerer ?? false;
            _impasse = tenait ? CauseImpasse.acces : CauseImpasse.retire;
            if (tenait || !(c?.peutPublier ?? true)) {
              unawaited(Future<void>.microtask(_motifDuRetrait));
            }
          }
        });
      }
    });
    _sParticipants = _moteur.participants.listen((
      List<ParticipantSalle> liste,
    ) {
      if (!mounted) return;
      // Lot salle 3, audit reseau (e) : la salle n'affiche pas qui parle ; un
      // changement d'orateur seul (ActiveSpeakersChangedEvent, plusieurs fois
      // par seconde) ne reconstruit pas toute la page.
      if (memesHorsParole(_participants, liste)) {
        _participants = liste;
        return;
      }
      _retenirEleves(liste);
      setState(() {
        _participants = liste;
        _suiviReseau.mesurer(liste);
        _releverQualite();
      });
      _verifierRecitant(liste);
      _veillerEnseignant(liste);
      // Les arrivees (+1, +2) et la pause donnee a un arrivant sont dites par
      // la seance ([SeanceVivante]), salle ouverte ou reduite.
    });
    // Le son recu bloque par le navigateur se dit en tete de la salle, avec son
    // geste (« Activer le son »).
    if (_moteur case final SonRecuBloque son) {
      _sonBloque = son.sonBloque;
      _sSon = son.sonBloqueChange.listen((bool bloque) {
        if (mounted) setState(() => _sonBloque = bloque);
      });
    }
    if (_moteur case final MicroPerduDeLaSalle micro) {
      _sMicroPerdu = micro.microPerdu.listen((_) => _direMicroPerdu());
    }
    // La camera coupee d'elle-meme se dit, une fois.
    if (_moteur case final VideoSobreDeLaSalle sobre) {
      // Une coupure deja en cours (page rouverte pendant l'appel) se lit
      // tout de suite : la commande dit l'image non envoyee.
      _coupureCamera = sobre.raisonCoupureCamera;
      _sCoupureCamera = sobre.coupureCameraChange.listen(_direCoupureCamera);
      // Retour sur la page apres un arret de la capture : l'annonce dit de
      // toucher Camera.
      if (_coupureCamera == RaisonCoupureCamera.aRallumer) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _direCoupureCamera(RaisonCoupureCamera.aRallumer);
        });
      }
    }
    _sQualite = _moteur.qualite.listen((QualiteLien lien) {
      if (mounted) {
        setState(() {
          _qualite = lien;
          // Lot salle 3 : la meme hysteresis que le moteur, pour le dire.
          _repliAffiche.mesurer(lien);
        });
      }
    });
    // Quand le serveur rend a l'eleve son droit de publier (son enseignant est
    // entre), le bouton du micro apparait. Le micro reste ferme : seul l'eleve
    // l'ouvre.
    if (_moteur case final DroitsPublicationVivants vivants) {
      _sAcces = vivants.accesMisAJour.listen((AccesSalle acces) {
        if (!mounted || _acces == null) return;
        final AccesSalle? avant = _acces;
        setState(() => _acces = acces);
        // Le serveur vient de fermer le micro de l'eleve parce que son
        // enseignant n'est plus dans la salle. Il le lit en tete de la salle ;
        // la phrase d'attente reste ensuite a la place du bouton (« Votre micro
        // s'ouvrira quand votre enseignant sera la. »).
        if (microFermeSansEnseignant(
          avant: avant,
          apres: acces,
          enseignantPresent: enseignantDansLaSalle(_participants),
        )) {
          _annoncer(
            AnnonceGeste(
              cle: const ValueKey<String>('micro-ferme-sans-enseignant'),
              titre: _tutoieSalle
                  ? t.salle.fermeture.sansEnseignantTitreTutoie
                  : t.salle.fermeture.sansEnseignantTitre,
              message: _tutoieSalle
                  ? t.salle.fermeture.microFermeTutoie
                  : t.salle.fermeture.microFerme,
            ),
          );
        }
        // La barre « Seance toujours en direct » lit le meme acces.
        if (_tenu) _confier(acces);
      });
    }
    // Le tuteur observateur n'a AUCUNE preparation (D-14) : il n'ouvre ni
    // micro ni camera.
    // Seuls l'eleve et l'enseignant en ont une ; session pas encore lue
    // (role nul) : le choix se refait au `build`.
    final SessionState session0 = ref.read(sessionProvider);
    final AppRole? role = session0.role;
    _enPreparation =
        widget.preparation &&
        (role == null || _suitLesCours(session0) || role == AppRole.teacher);
    RelaisRappelSalle.inscrire(_envoyerRappel);
    // Tant que le controleur tient un appel, fermer ou recharger l'onglet
    // demande la confirmation du navigateur.
    if (_confiable) {
      GardeFermeture.suivre(
        _session.suivre().map((SessionEnCours? cours) => cours != null),
        initial: _session.etatCourant.cours != null,
      );
    }
    // L'eleve sorti pendant son absence hors de l'application trouve l'ecran du
    // retour, ici comme salle ouverte.
    if (_confiable) {
      _sHorsApplication = _session.etats.listen((EtatSessionPersistante e) {
        if (!mounted) return;
        if (_lireSortieHorsApplication(e)) setState(() {});
        // La seance de l'appel nait a l'adoption et meurt a la fin de l'appel ;
        // la page suit celle qui vit.
        _raccorderSeance(redessiner: true);
      });
      if (_lireSortieHorsApplication(_session.etatCourant)) {
        return;
      }
    }
    _depuisIle = _tenu;
    if (_tenu) {
      // Retour par la barre « Seance toujours en direct » : le meme appel,
      // sans pre-vol, sans jeton, sans reconnexion.
      _reprendre();
    } else if (!_enPreparation) {
      _proposerEntree();
    }
  }

  /// L'entree d'une personne qui arrive (jamais une reprise de l'appel tenu).
  /// Avec [SallePage.verifierAvantEntree], l'avant-salle d'abord, salle deja
  /// ouverte ; la connexion ne part qu'au toucher de « Rejoindre la salle »
  /// ([_attenteSalle]). Sans, l'entree directe des harnais.
  void _proposerEntree({bool redessiner = false}) {
    // COURS EN DIRECT (directeur, 01/01/2027) : la direction entre d'un seul
    // toucher, celui de « Rejoindre ».
    if (!widget.verifierAvantEntree || _enDirection) {
      unawaited(_entrer());
      return;
    }
    void poser() {
      _materielPret = false;
      _avantSalle = AvantSalle.ouverteMaintenant;
    }

    redessiner ? setState(poser) : poser();
  }

  /// La direction dans la salle d'un cours (jamais un entretien, qui n'a pas de
  /// classe) : elle entre micro et camera fermes, sans essai prealable.
  bool get _enDirection =>
      widget.groupeId != null && ref.read(sessionProvider).observeEnDirection;

  /// La direction prend ou rend la place de l'enseignant : le serveur lui donne
  /// une autre identite, la salle se rouvre avec elle.
  /// [tient] : elle tient desormais le cours ; sinon elle revient en visiteuse,
  /// et sa visite se rouvre d'abord.
  Future<void> _changerDePlace({required bool tient}) =>
      _unALaFois('place-direction', () async {
        await _quitterAppel();
        _libererSeanceLocale();
        if (!mounted) return;
        if (!tient) await ouvrirLaVisite(ref, widget.seanceId);
        if (!mounted) return;
        await _entrer();
      });

  /// La salle rouverte sur l'appel confie a `controleurSessionProvider`.
  void _reprendre() {
    // L'acces du moteur d'abord, il suit les droits que le serveur a pu changer
    // pendant que l'ecran etait ferme.
    final AccesSalle? acces =
        _moteur.accesCourant ?? _session.etatCourant.acces;
    _enPreparation = false;
    _materielPret = true;
    _acces = acces;
    _aEteConnecte = true;
    _etatMoteur = _moteur.etatCourant;
    if (acces != null) {
      _armerVeilleCamera(acces);
    }
    // La seance de l'appel a continue hors de la page ; le tableau diffuse par
    // l'enseignant pendant ce temps reste ouvert ici.
    _tableau = _synchro?.tableauDiffuse ?? false;
  }

  /// Confie l'appel ouvert au proprietaire applicatif : des lors, quitter
  /// l'ecran ne le coupe plus, et la barre le montre ailleurs.
  void _confier(AccesSalle acces) {
    if (!_confiable) return;
    _session.adopter(
      cours: SessionEnCours(
        sessionId: widget.seanceId,
        groupeId: widget.groupeId ?? '',
        // L'ile hors de la salle nomme la Classe, pour l'eleve comme pour
        // l'enseignant, quand elle est deja lue.
        libelleGroupe: _nomClasse(
          ref,
          RoleSalle.depuis(acces.role),
          ecoute: false,
        ),
        eleveId: widget.eleveId,
        interfaceGuidee: widget.interfaceGuidee,
      ),
      acces: acces,
    );
    // La seance de l'appel vient de naitre (ou reste la meme) ; la page s'y
    // abonne tout de suite.
    _raccorderSeance(redessiner: true);
  }

  /// La sortie de l'appel : par le controleur quand il le tient (annonce,
  /// puis deconnexion, la barre se ferme), sinon directement.
  Future<void> _quitterAppel() async {
    // Une sortie voulue n'est pas a reprendre.
    RepriseSalle.oublier();
    if (_tenu) {
      await _session.quitter();
      return;
    }
    await ref
        .read(serviceVideoProvider)
        .annoncerSortie(widget.seanceId, eleveId: widget.eleveId);
    await _moteur.quitter();
  }

  @override
  void dispose() {
    _verifierAbsence?.cancel();
    _presenceApresDepart?.cancel();
    _delaiLecture?.cancel();
    // La page se desabonne ; la seance de l'appel continue (salle reduite),
    // seule celle de la page seule meurt avec elle.
    _seanceSuivie?.removeListener(_seanceChange);
    _seanceSuivie = null;
    _piloteFinSuivi?.removeListener(_finChangee);
    _piloteFinSuivi = null;
    _seanceLocale?.arreterSonnerie();
    _libererSeanceLocale();
    RelaisRappelSalle.retirer(_envoyerRappel);
    _suiviReseau.fermer();
    _envoiReleve.fermer();
    _finAnnonce?.cancel();
    _arreterRelectureAttente();
    unawaited(_sEtats?.cancel());
    unawaited(_sParticipants?.cancel());
    unawaited(_sQualite?.cancel());
    unawaited(_sAcces?.cancel());
    unawaited(_sSon?.cancel());
    unawaited(_sMicroPerdu?.cancel());
    unawaited(_sCoupureCamera?.cancel());
    unawaited(_sHorsApplication?.cancel());
    _veilleCamera?.cancel();
    // Seule une salle qui n'a pas d'appel confie (preparation, entree
    // inachevee, impasse) se ferme avec l'ecran, pour ne jamais laisser un
    // micro ouvert sans barre.
    if (!_tenu) {
      unawaited(_moteur.quitter());
    } else if (_moteur case final VideoSobreDeLaSalle sobre) {
      // L'appel continue sur un autre ecran ; la camera s'arrete et plus aucune
      // video n'est recue, la voix continue. La salle rouverte repose sa scene.
      final SceneVideo derniere = sobre.sceneVideo;
      sobre.reglerSceneVideo(
        SceneVideo(
          partage: derniere.partage,
          paroleDonnee: derniere.paroleDonnee,
          salleAffichee: false,
        ),
      );
    }
    super.dispose();
  }

  /// Les bornes de la seance, depuis les seances que l'Accueil ou la Journee
  /// ont deja lues (la meme lecture que le chrono de la salle, mise en cache :
  /// aucune lecture de plus quand on arrive de l'Accueil). Lecture en echec ou
  /// trop lente : `null`, et le pre-vol reste.
  Future<BornesChrono?> _bornesConnues({required bool enseignant}) async {
    try {
      await (enseignant
              ? ref.read(seancesEnseignantProvider.future)
              : ref.read(seancesProvider.future))
          .timeout(const Duration(seconds: 2));
    } on Object {
      return null;
    }
    if (!mounted) return null;
    return ref.read(
      bornesSalleProvider((
        seanceId: widget.seanceId,
        groupeId: widget.groupeId,
        enseignant: enseignant,
      )),
    );
  }

  /// Le pre-vol de qui parle : `false` si l'entree s'arrete (impasse du
  /// materiel, ecran parti).
  Future<bool> _preVolAvantJeton() async {
    final ResultatPreVol mesure = await ref.refresh(preVolProvider.future);
    if (!mounted) {
      return false;
    }
    // La permission du micro, lue avant l'entree, nomme la cause de l'impasse ;
    // entre sans micro, la feuille « micro bloque » la dit deja au premier
    // appui.
    _microRefuseAvant = mesure.permissionRefusee;
    if (mesure.permissionRefusee) _causeMicro = CauseMicroBloque.refuse;
    if (!mesure.peutEntrer && !_sansMicro) {
      setState(() => _impasse = CauseImpasse.materiel);
      return false;
    }
    return true;
  }

  /// Les trois temps de l'entree : le materiel, le jeton, la salle.
  ///
  /// Le pre-vol vient **avant** le jeton, et l'ordre n'est pas une preference :
  /// une salle qui echoue apres etre entree laisse deux personnes dedans dont
  /// l'une est muette sans savoir pourquoi. Verifier le micro pendant que l'on
  /// est encore seul devant son ecran coute une seconde et evite cela.
  Future<void> _entrer() async {
    if (_entreeEnCours) return;
    _entreeEnCours = true;
    try {
      await _entrerUneFois();
    } finally {
      _entreeEnCours = false;
    }
  }

  Future<void> _entrerUneFois() async {
    _veilleCamera?.cancel();
    _veilleCamera = null;
    setState(() {
      _impasse = null;
      _detailRefus = null;
      _aEteConnecte = false;
      // Revue de la PR 59 : une nouvelle entree relit le materiel ; une
      // camera branchee entre-temps ne fait plus dire « aucune camera ».
      _cameraAbsente = false;
      _erreurCameraFermee = false;
      _repliAffiche.remettre();
      _suiviReseau.remettre();
      _envoiReleve.remettre();
      _materielPret = false;
      _acces = null;
      _commandesEnCours.clear();
      _commandesEnAttente.clear();
    });

    // **Un seul chemin vers le pre-vol dans tout le produit** :
    // `preVolProvider`. Deux existaient -- ce provider, que personne
    // n'employait, et un appel imperatif a `servicePreVolProvider` -- et un
    // ecran de plus en aurait choisi un au hasard. `refresh` et non `read` : le
    // materiel a pu changer depuis la derniere mesure, et un casque branche
    // apres un « Reessayer » ne servirait a rien si l'on relisait une valeur en
    // cache.
    //
    // Le micro n'est exige que de qui parle. Le controleur, le tuteur temoin et
    // l'administration en observation entrent muets : leur jeton le leur
    // impose. Un compte qui n'est ni eleve ni enseignant n'est donc pas mesure
    // avant le jeton (aucune demande de permission injustifiee, comme
    // `DetailPreCours.aucun`) ; c'est le jeton qui dit ensuite s'il parlera
    // (l'administration visible, elle, a le micro et repasse par le pre-vol).
    // Un compte illisible reste traite comme qui parle : le repli est ferme.
    // Une autre seance encore en direct se ferme d'abord, par la sortie
    // volontaire habituelle : un seul appel a la fois.
    if (_confiable &&
        _session.etatCourant.cours != null &&
        !_session.tient(widget.seanceId)) {
      await _session.quitter();
    }
    // La sortie d'avant se finit d'abord : arrivee apres, elle couperait
    // l'appel que cette entree ouvre.
    final Future<void>? sortie = _confiable ? _session.sortieAAttendre() : null;
    if (sortie != null) {
      await sortie;
      if (!mounted) return;
    }
    final AppRole? compte = await _roleDuCompte();
    if (!mounted) {
      return;
    }
    // FERMETURE-15, revue finale du 04/12 (point 3) : l'heure du serveur se
    // relit a chaque entree dans la salle, pour tous les roles ; une ancre
    // mesuree a l'Accueil il y a longtemps ne decide pas de la coupure.
    ref.invalidate(ancreServeurMesureeProvider);
    final bool observateur =
        compte != null &&
        !_suitLesCours(ref.read(sessionProvider)) &&
        compte != AppRole.teacher;
    // Revue du 04/12/2026, point 3 : avant T-20 (bornes deja servies, heure
    // de l'ancre), aucune permission du micro n'est demandee ; le serveur
    // refusera le jeton et dira l'heure. Bornes inconnues : le pre-vol reste.
    final BornesChrono? bornes = await _bornesConnues(
      enseignant: compte == AppRole.teacher,
    );
    if (!mounted) {
      return;
    }
    final bool avantEssai =
        bornes != null &&
        _maintenantServeur().isBefore(
          bornes.debutUtc.subtract(seuilOuvertureSalle),
        );
    if (!observateur && !avantEssai) {
      if (!await _preVolAvantJeton()) return;
    }
    setState(() => _materielPret = true);

    final AccesSalle acces;
    try {
      acces = await ref
          .read(serviceVideoProvider)
          .acces(widget.seanceId, eleveId: widget.eleveId);
    } on EchecSalle catch (echec) {
      // Un refus du serveur ne se reprend pas au prochain rechargement.
      if (echec.motif == MotifRefusSalle.acces) RepriseSalle.oublier();
      // Avant T-5, le serveur refuse le jeton et donne l'heure d'ouverture. Ce
      // n'est pas une impasse : l'avant-salle l'attend, sans rien redemander au
      // serveur.
      final DateTime? ouverture = echec.detail?.ouvertureUtc;
      if (mounted &&
          echec.detail?.motif == MotifServeurSalle.pasEncoreOuverte &&
          ouverture != null) {
        // Une ancre lue plus tot (a l'Accueil) peut avoir derive ; apres un
        // refus recu alors que l'ecran se croyait ouvert, l'ecart etait faux.
        // Tant que la nouvelle mesure n'est pas arrivee, « Rejoindre la salle »
        // ne s'affiche pas : aucune boucle de demandes de jeton.
        //
        // Revue adverse finale : ouverture a plus de 15 minutes (avant T-20,
        // heure de l'ancre) : l'etat « pas encore ouverte » avec l'heure, comme
        // avant ce lot, a la place de l'avant-salle. L'heure est celle de
        // l'ancre deja lue ; sans ancre, la mesure que l'avant-salle aurait
        // faite de toute facon (aucune lecture de plus).
        final bool ancreLue =
            ref.exists(ancreServeurMesureeProvider) &&
            ref.read(ancreServeurMesureeProvider).hasValue;
        final DateTime maintenant;
        if (ancreLue) {
          maintenant = _maintenantServeur();
          ref.invalidate(ancreServeurMesureeProvider);
          _heureEnDoute = true;
          unawaited(
            ref.read(ancreServeurMesureeProvider.future).whenComplete(() {
              if (mounted) setState(() => _heureEnDoute = false);
            }),
          );
        } else {
          final AncreServeur? ancre = await ref.read(
            ancreServeurMesureeProvider.future,
          );
          if (!mounted) return;
          final DateTime appareil = ref.read(horlogeAppareilProvider)();
          maintenant = (ancre?.a(appareil) ?? appareil).toUtc();
        }
        if (ouverture.difference(maintenant) <=
            seuilOuvertureSalle - seuilEntreeSalle) {
          setState(() {
            _materielPret = false;
            _avantSalle = ouverture;
          });
          return;
        }
      }
      if (mounted) {
        setState(() {
          _impasse = CauseImpasse.depuis(echec.motif);
          _detailRefus = echec.detail;
        });
      }
      return;
    }
    if (!mounted) {
      return;
    }
    // Les bornes disaient « avant T-20 » et le serveur a donne le jeton : le
    // pre-vol saute se fait maintenant, avant toute connexion.
    if (!observateur && avantEssai) {
      if (!await _preVolAvantJeton()) return;
    }
    // Le jeton tranche pour l'observateur presume (l'administration peut
    // entrer visible, micro permis) : s'il autorise la voix, le micro
    // redevient exige, avant toute connexion.
    if (observateur && acces.capacites.peutPublier && !_enDirection) {
      final ResultatPreVol mesure = await ref.refresh(preVolProvider.future);
      if (!mounted) {
        return;
      }
      if (!mesure.peutEntrer) {
        setState(() => _impasse = CauseImpasse.materiel);
        return;
      }
    }
    setState(() => _acces = acces);

    try {
      _poserMicroChoisi();
      _donnerSourceJeton();
      await _moteur.rejoindre(acces, camera: _cameraChoisie);
      if (!mounted) {
        // L'ecran est parti pendant l'entree : rien n'a ete confie, rien ne
        // doit rester ouvert.
        await _moteur.quitter();
        return;
      }
      _confier(acces);
      _armerVeilleCamera(acces);
      // Un rechargement de la page retrouve cette salle ; seuls la seance, la
      // classe et l'eleve sont gardes, jamais le jeton (le serveur en rend un
      // neuf).
      RepriseSalle.retenir(
        BilletSalle(
          sessionId: widget.seanceId,
          emisA: DateTime.now(),
          groupeId: widget.groupeId,
          eleveId: widget.eleveId,
          interfaceGuidee: widget.interfaceGuidee,
        ),
      );
      if (RoleSalle.depuis(acces.role) == RoleSalle.enseignant) {
        await _appliquerReglagesEntree();
      }
    } on EntreeInterrompue {
      // La salle a ete quittee pendant les essais du moteur (sortie, ecran
      // ferme) : ce n'est pas une panne, rien a dire.
      return;
    } catch (erreur) {
      // Le moteur a deja pose son etat d'echec et tout libere, apres ses essais
      // ; il ne reste qu'a nommer la cause pour l'usager. Aucun detail
      // technique ne remonte a l'ecran : « ICE failed » ne se lit pas devant un
      // enfant.
      journalDev('entree en salle impossible : $erreur');
      if (mounted) {
        // Le meme compte est dans la salle sur un autre appareil ; ce n'est pas
        // le reseau. Le jeton est la ([acces]) ; seul l'echec de la liaison
        // audio et video elle-meme ([echecDuLienMedia]) se dit comme tel. Un
        // jeton refuse (401 deux fois, 403) n'accuse pas la connexion ; un
        // delai, une signalisation injoignable gardent leur cause d'avant.
        setState(
          () => _impasse = erreur is EntreeOuverteAilleurs || _ouverteAilleurs
              ? CauseImpasse.ouverteAilleurs
              : const <int>{401, 403}.contains(statutEchecEntree(erreur))
              ? CauseImpasse.entreeRefusee
              : echecDuLienMedia(erreur)
              ? CauseImpasse.lienMedia
              : CauseImpasse.reseau,
        );
      }
    }
  }

  /// La connexion est tombee apres la fin prevue. Le client redemande le jeton
  /// ; si le serveur repond que la seance est finie (`motif_refus_salle`),
  /// l'ecran le dit, avec l'heure de fin du serveur : « Seance terminee » pour
  /// l'eleve, l'ecran de fin et le cahier pour l'enseignant. Sinon (salle
  /// encore ouverte, refus generique, reseau), l'impasse « connexion perdue »
  /// reste, avec son « Reessayer ».
  ///
  /// Seulement apres la fin prevue connue : une coupure en pleine seance n'est
  /// pas une fin, et sans bornes rien n'est suppose ; « Reessayer » dira alors
  /// le motif du serveur.
  Future<void> _verifierFin() async {
    if (_verificationFin || !mounted) return;
    final AccesSalle? acces = _acces;
    final RoleSalle role = RoleSalle.depuis(acces?.role);
    if (role != RoleSalle.eleve && role != RoleSalle.enseignant) return;
    // La fin prevue servie a l'entree d'abord.
    final FinDeSalle? fin = finDeSalle(
      acces: acces,
      bornes: _bornesLues(watch: false),
      depassementLu: _depassementLu(watch: false),
    );
    // Revue adverse finale du 04/12 (point 4) : l'heure du chrono, ancree
    // au serveur, jamais celle de l'appareil.
    final DateTime maintenant = ref.read(horlogeChronoProvider)();
    if (fin == null || maintenant.isBefore(fin.finPrevueUtc)) return;
    _verificationFin = true;
    try {
      await ref
          .read(serviceVideoProvider)
          .acces(widget.seanceId, eleveId: widget.eleveId);
      // Un jeton : la salle est encore ouverte, « Reessayer » y ramene.
    } on EchecSalle catch (echec) {
      final DetailRefusSalle? detail = echec.detail;
      if (!mounted ||
          detail == null ||
          detail.motif == MotifServeurSalle.pasEncoreOuverte ||
          _impasse != CauseImpasse.connexionPerdue) {
        return;
      }
      final bool terminee = detail.motif == MotifServeurSalle.terminee;
      _montrerFin(
        role,
        terminee ? detail.finUtc : null,
        ouvrirCahier: terminee,
      );
    } catch (erreur) {
      journalDev('verification de fin impossible : $erreur');
    } finally {
      _verificationFin = false;
    }
  }

  /// La seance est terminee, le serveur l'a dit : « Seance terminee » pour
  /// l'eleve ; pour l'enseignant, l'ecran de fin puis le cahier, comme apres «
  /// Quitter ». [fin] est l'instant du serveur quand il l'a donne ; l'heure se
  /// forme au dessin.
  void _montrerFin(RoleSalle role, DateTime? fin, {bool ouvrirCahier = true}) {
    if (!mounted) return;
    if (role == RoleSalle.eleve) {
      setState(() {
        _finServeur = fin;
        _sortieEleve = IssueSeance.terminee;
      });
      return;
    }
    // Le point s'ouvre tout seul (directeur, 25/12/2026), meme quand aucun
    // eleve n'est venu : il clot la seance (26/12/2026). Un remplacant entre,
    // un acces perdu, une seance annulee ou reportee n'est pas une fin de
    // seance : l'ecran de fin seul.
    if (ouvrirCahier &&
        cheminPointOuvrable(
              GoRouter.of(context).configuration,
              widget.seanceId,
            ) !=
            null) {
      _ouvrirCahier();
      return;
    }
    final VueSeance? vue = DepuisSalle.vue(
      salle: VueSalle.depuis(
        materielPret: _materielPret,
        acces: _acces,
        etatMoteur: _etatMoteur,
        participants: _participants,
        qualite: _qualite,
        impasse: null,
      ),
      mode: AppMetriques.of(context).mode,
      presence: ref.read(presenceSeanceProvider(widget.seanceId)).value,
      monProfil: widget.eleveId ?? ref.read(sessionProvider).profileId,
      nomClasse: _nomClasse(ref, role, ecoute: false),
      // UX-043 : le serveur a dit la seance terminee. Revue adverse finale
      // du 04/12 (point 6) : l'heure dite est celle de la fin de la seance
      // (la fin prevue servie a l'entree, celle de la cloche), jamais celle
      // de la coupure ; sans fin prevue connue seulement, l'horloge ancree au
      // serveur (arbitrage de 05:20, a).
      fin: FinSeance(
        finA:
            fin ??
            finDeSalle(
              acces: _acces,
              bornes: _bornesLues(watch: false),
            )?.finPrevueUtc ??
            ref.read(horlogeChronoProvider)(),
        cahierACompleter: ouvrirCahier,
        parDirection: _direction,
      ),
    );
    if (vue != null) setState(() => _finEnseignant = vue);
  }

  /// Le serveur a ferme la salle parce que la seance est finie. L'eleve arrive
  /// sur « Seance terminee » et son retour a l'accueil, l'enseignant sur
  /// l'ecran de fin et le cahier de transmission, sans rien avoir a toucher.
  /// Les autres roles (tuteur, controle, direction) lisent « La seance est
  /// terminee. » sur l'ecran d'impasse, avec le retour.
  void _seanceFermee() {
    // Une seule fois : la coupure locale et l'evenement du moteur peuvent
    // arriver ensemble.
    if (!mounted || _etape() == _EtapeSalle.fin) return;
    final RoleSalle role = RoleSalle.depuis(_acces?.role);
    if (role != RoleSalle.eleve && role != RoleSalle.enseignant) return;
    _veilleCamera?.cancel();
    _veilleCamera = null;
    _montrerFin(role, null);
  }

  /// K4 n° 13 : le jeton d'un eleve fige sa camera a l'entree. Si son tuteur
  /// l'ouvre ou la ferme pendant la seance, la salle le voit a la relecture
  /// suivante, redemande un jeton (la base reste seule juge) et rentre avec lui
  /// ; le micro ouvert le reste.
  void _armerVeilleCamera(AccesSalle acces) {
    _veilleCamera?.cancel();
    _veilleCamera = null;
    if (acces.role != 'student') {
      return;
    }
    _veilleCamera = Timer.periodic(
      intervallePolitiqueCamera,
      (Timer _) => unawaited(_relireCamera()),
    );
  }

  /// L'age de l'eleve devant l'ecran (garde-cap et pilote, 11/11/2026 : un
  /// enfant etait vouvoye dans la salle). L'eleve connecte, ou l'enfant du
  /// foyer pour qui le tuteur ouvre la salle ([SallePage.eleveId]) : son
  /// type est lu une fois sur le serveur ([ageEleveProvider]). Tant que la
  /// lecture n'est pas revenue, l'ancien port (inconnu en production :
  /// vouvoiement).
  ///
  /// Revue du garde-cap du 11/11/2026 (B3) : aucune lecture de ROLE ici (un
  /// widget lit une capacite, jamais un role). La personne devant l'ecran,
  /// quelle qu'elle soit : seul un eleve a une fiche d'eleve, donc pour un
  /// enseignant, un tuteur ou la direction le serveur ne rend rien (la RLS en
  /// decide), l'age reste inconnu et la salle vouvoie.
  AgeEleve _ageDeLEleve() {
    final AgeEleve repli = ref.watch(portAgeEleveProvider).ageDeLEleve();
    final String? eleve =
        widget.eleveId ?? ref.watch(sessionProvider).profileId;
    if (eleve == null || repli != AgeEleve.inconnu) return repli;
    return ref.watch(ageEleveProvider(eleve)).value ?? repli;
  }

  Future<void> _relireCamera() async {
    final AccesSalle? courant = _acces;
    final String? eleve = widget.eleveId ?? ref.read(sessionProvider).profileId;
    if (_relectureCamera || courant == null || eleve == null || !mounted) {
      return;
    }
    _relectureCamera = true;
    try {
      final bool? autorisee = await ref
          .read(politiqueCameraProvider)
          .cameraAutorisee(eleve);
      if (!mounted ||
          !identical(_acces, courant) ||
          !jetonCameraPerime(courant, cameraAutorisee: autorisee)) {
        return;
      }
      final AccesSalle neuf = await ref
          .read(serviceVideoProvider)
          .acces(widget.seanceId, eleveId: widget.eleveId);
      if (!mounted ||
          !identical(_acces, courant) ||
          neuf.capacites.peutPublierVideo ==
              courant.capacites.peutPublierVideo) {
        return;
      }
      final bool microOuvert = _participants.any(
        (ParticipantSalle p) => p.estLocal && p.micro,
      );
      setState(() => _acces = neuf);
      // `rejoindre` ferme l'ancienne salle avant d'ouvrir la nouvelle.
      _poserMicroChoisi();
      await _moteur.rejoindre(neuf, camera: _cameraChoisie);
      if (mounted) _confier(neuf);
      if (microOuvert && mounted) {
        await _moteur.reglerMicro(actif: true);
      }
    } catch (erreur) {
      // Une relecture manquee n'arrete pas la seance : la suivante reessaie.
      journalDev('politique de camera non relue : $erreur');
    } finally {
      _relectureCamera = false;
    }
  }

  /// RETOUR-EN-SALLE (01/01/2027) : des la premiere entree, le moteur sait demander
  /// un jeton neuf si le serveur de la salle refuse celui-ci. Sans cela, la
  /// source n'arrivait qu'une fois l'appel confie ([_confier]) : le second
  /// essai d'entree repartait avec le jeton refuse.
  void _donnerSourceJeton() {
    if (_moteur case final RepriseAutomatique moteur) {
      final ServiceVideo service = ref.read(serviceVideoProvider);
      final String seance = widget.seanceId;
      final String? eleve = widget.eleveId;
      moteur.sourceJeton = () => service.acces(seance, eleveId: eleve);
    }
  }

  /// Le role du compte, une fois la session lue.
  ///
  /// L'entree part de `initState`, ou la session peut n'etre pas encore lue :
  /// decider sur un role absent ferait d'un controleur un eleve (bloque sans
  /// micro), ou l'inverse. On attend donc la premiere session resolue.
  Future<AppRole?> _roleDuCompte() async {
    final SessionState lue = ref.read(sessionProvider);
    if (lue.resolue) {
      return lue.role;
    }
    final Completer<AppRole?> resolue = Completer<AppRole?>();
    final ProviderSubscription<SessionState> abonnement = ref
        .listenManual<SessionState>(sessionProvider, (
          SessionState? _,
          SessionState etat,
        ) {
          if (etat.resolue && !resolue.isCompleted) {
            resolue.complete(etat.role);
          }
        });
    try {
      return await resolue.future;
    } finally {
      abonnement.close();
    }
  }

  /// La sortie volontaire, confirmee une fois.
  ///
  /// [vue] est passee plutot que relue : la decision de sortie se prend sur
  /// l'etat d'AVANT la deconnexion. Apres `_moteur.quitter()`, la phase est
  /// retombee et `dansLaSalle` serait faux pour tout le monde.
  ///
  /// [confirme] : la question a deja ete posee (le dock de la salle de seance,
  /// `confirmerQuitterSeance`).
  ///
  /// [apresLaFin] : la fin prevue est passee et la scene le dit : l'enseignant
  /// va droit au cahier de transmission, sans l'ecran de recapitulatif entre
  /// les deux ; l'eleve lit « La seance est terminee. ».
  Future<void> _quitter(
    VueSalle vue, {
    bool confirme = false,
    bool apresLaFin = false,
  }) async {
    if (vue.role == RoleSalle.controleur) {
      return _quitterControle();
    }
    // La direction entre et sort librement ; elle n'est retenue que si les
    // eleves restent seuls.
    final CoursDirect? cours = _enDirection
        ? ref.read(coursDeLaSalleProvider(widget.seanceId)).value
        : null;
    final bool elevesSeuls =
        cours != null &&
        cours.commence &&
        (cours.parMoi || !cours.present) &&
        cours.elevesPresents > 0;
    final bool accepte =
        confirme ||
        (cours != null && !elevesSeuls) ||
        await ConfirmDestructive.demander(
          context,
          question: elevesSeuls
              ? t.coursDirect.seulsQuestion
              : t.salle.confirmerSortie,
          consequence: elevesSeuls
              ? t.coursDirect.seulsConsequence
              : t.salle.consequenceSortie,
          libelleConfirmer: t.salle.quitterLeCours,
        );
    if (!accepte || !mounted) {
      return;
    }
    // Le cours a-t-il eu lieu ? La reponse se lit maintenant, pas apres. Avant
    // l'heure du debut, il n'y a rien a ecrire : le serveur n'attend aucun
    // point, l'ecran ne le reclame pas.
    final bool versLeCahier =
        vue.role == RoleSalle.enseignant && vue.dansLaSalle && !_avantLeDebut();
    // Lu maintenant, comme le reste. Bornes inconnues : l'ecran de fin d'abord.
    final bool coursFini = versLeCahier && _coursFini(siInconnu: false);
    final bool eleveSorti = vue.role == RoleSalle.eleve && vue.dansLaSalle;
    // Le recapitulatif se fige maintenant, sur la presence deja lue (aucun
    // nouvel appel) ; apres la deconnexion, elle ne dirait plus rien.
    final VueSeance? fin = versLeCahier
        ? DepuisSalle.vue(
            salle: vue,
            mode: AppMetriques.of(context).mode,
            presence: ref.read(presenceSeanceProvider(widget.seanceId)).value,
            monProfil: ref.read(sessionProvider).profileId,
            nomClasse: _nomClasse(ref, vue.role, ecoute: false),
            // Apres « Quitter », la seance continue.
            fin: FinSeance(
              finA: ref.read(horlogeChronoProvider)(),
              cahierACompleter: true,
              parDirection: _direction,
              close: false,
              coursFini: apresLaFin || _coursFini(),
            ),
          )
        : null;

    // **L'annonce precede la deconnexion, et cet ordre porte une information
    // que rien d'autre ne porte.** LiveKit envoie le meme evenement `left` dans
    // les deux cas ; seule cette ecriture distingue une sortie volontaire d'une
    // perte de reseau. Annoncer apres s'etre deconnecte laisserait le webhook
    // arriver le premier et inscrire une deconnexion.
    _veilleCamera?.cancel();
    _veilleCamera = null;
    await _quitterAppel();
    // Le controleur a libere la seance de l'appel.
    _libererSeanceLocale();
    if (!mounted) {
      return;
    }
    if (fin != null) {
      // Apres la fin, un seul toucher mene au cahier : le bouton dit « Quitter
      // et ecrire le point ». Si le cahier ne peut pas s'ouvrir, l'ecran de fin
      // le dit.
      if ((apresLaFin || coursFini) &&
          cheminPointOuvrable(
                GoRouter.of(context).configuration,
                widget.seanceId,
              ) !=
              null) {
        _ouvrirCahier();
        return;
      }
      setState(() => _finEnseignant = fin);
      return;
    }
    if (versLeCahier) {
      _ouvrirCahier();
      return;
    }
    if (eleveSorti) {
      // « Vous avez quitte la seance. » (guidee : « La seance est terminee. »),
      // puis le retour a la racine de son role.
      setState(
        () => _sortieEleve = apresLaFin
            ? IssueSeance.terminee
            : IssueSeance.quittee,
      );
      return;
    }
    _rentrer();
  }

  /// L'heure officielle du debut n'est pas encore passee, a l'horloge du chrono
  /// (celle du serveur). Bornes inconnues : faux, rien n'est suppose.
  bool _avantLeDebut() {
    final BornesChrono? bornes = _bornesLues(watch: false);
    return bornes != null &&
        ref.read(horlogeChronoProvider)().isBefore(bornes.debutUtc);
  }

  /// La fin prevue du cours est passee, a l'horloge du chrono. Bornes inconnues :
  /// [siInconnu] ; vrai, le point reste propose et le serveur dit s'il est trop
  /// tot.
  bool _coursFini({bool siInconnu = true}) {
    final DateTime? fin = finDeSalle(
      acces: _acces,
      bornes: _bornesLues(watch: false),
    )?.finPrevueUtc;
    return fin == null
        ? siInconnu
        : !ref.read(horlogeChronoProvider)().isBefore(fin);
  }

  /// La sortie du controleur, sans fenetre de confirmation (UX_REVIEW_08 n° 4 d
  /// : une sortie normale, sans consequence serieuse).
  Future<void> _quitterControle() async {
    await _quitterAppel();
    if (!mounted) {
      return;
    }
    // La visite voyage par l'adresse (`?seance=`) : le compte rendu porte
    // sur CETTE seance, jamais sur la mission courante (revue CT-R B1).
    GoRouter.of(
      context,
    ).go(adresseCompteRendu(widget.cheminCompteRenduControle, widget.seanceId));
  }

  /// Salle en groupe : le geste de l'enseignant sur un eleve de la grille. La
  /// sortie se confirme d'abord (action lourde) ; la base reverifie le droit a
  /// chaque appel (`salle-gestes`).
  Future<void> _geste(ParticipantSalle eleve, GesteSalle geste) async {
    if (geste == GesteSalle.faireSortir) {
      final bool accepte = await ConfirmDestructive.demander(
        context,
        question: t.salle.gestes.confirmerSortie(prenom: eleve.nom),
        consequence: t.salle.gestes.consequenceSortie(prenom: eleve.nom),
        libelleConfirmer: t.salle.gestes.faireSortir(prenom: eleve.nom),
      );
      if (!accepte || !mounted) return;
    }
    // Un seul geste a la fois sur un meme eleve.
    await _unALaFois('geste:${eleve.identite}', () async {
      try {
        final bool applique = await ref
            .read(portGestesSalleProvider)
            .appliquer(widget.seanceId, eleve.identite, geste);
        if (!mounted) return;
        setState(() => _echecGeste = null);
        if (!applique && geste == GesteSalle.couperMicro) {
          _annoncer(
            AnnonceGeste(
              cle: const ValueKey<String>('micro-deja-ferme'),
              titre: t.salle.gestes.microDejaFermeTitre(
                dePrenom: deDevant(eleve.nom),
              ),
              message: t.salle.gestes.microDejaFerme,
            ),
          );
        }
        if (geste == GesteSalle.faireSortir) {
          ref.invalidate(elevesSortisProvider(widget.seanceId));
          if (_synchro?.parole.value?.profilId == eleve.identite) {
            unawaited(_terminerRecitation(partie: true));
          }
        }
      } catch (e) {
        journalDev('geste $geste impossible : $e');
        // La phrase vient en haut de l'ecran (regle 4), pas sous la liste ;
        // rien n'a change chez l'eleve.
        _gesteNonConfirme(
          'geste-echec',
          t.salle.gestes.gesteEchecTitre(prenom: eleve.nom),
          t.salle.gestes.echec,
        );
      }
    });
  }

  /// « Faire reciter Yasmine ».
  ///
  /// **Le serveur d'abord** : il ferme le micro des camarades (droit de publier
  /// retire, `salle-gestes`). Ensuite seulement l'application le dit a la
  /// classe. S'il refuse ou ne repond pas, rien n'est annonce : aucun ecran ne
  /// pretend qu'une recitation a commence.
  Future<void> _faireReciter(ParoleSalle eleve) =>
      _unALaFois('reciter', () => _faireReciterUneFois(eleve));

  Future<void> _faireReciterUneFois(ParoleSalle eleve) async {
    final IssueRecitation issue;
    try {
      issue = await ref
          .read(portGestesSalleProvider)
          .faireReciter(widget.seanceId, eleve.profilId)
          .timeout(AppDelais.requeteMax);
    } on Object catch (e) {
      journalDev('recitation non ouverte : $e');
      _annoncer(
        AnnonceGeste(
          cle: const ValueKey<String>('recitation-echec'),
          titre: t.salle.gestes.recitationEchecTitre,
          message: t.salle.gestes.recitationEchec,
          ton: TonEtat.alerte,
        ),
      );
      return;
    }
    if (!mounted) return;
    if (issue == IssueRecitation.recitantAbsent ||
        issue == IssueRecitation.enseignantAbsent) {
      _annoncer(
        AnnonceGeste(
          cle: const ValueKey<String>('recitation-absent'),
          titre: t.salle.gestes.recitationAbsentTitre(prenom: eleve.prenom),
          message: t.salle.gestes.recitationAbsent(prenom: eleve.prenom),
          ton: TonEtat.alerte,
        ),
      );
      return;
    }
    _donnerLaParole(eleve);
    if (issue == IssueRecitation.ouverteEnPartie) {
      // « Les micros des autres eleves sont fermes » serait faux.
      _annoncer(
        AnnonceGeste(
          cle: const ValueKey<String>('recitation-partielle'),
          titre: t.salle.gestes.recitationPartielleTitre,
          message: t.salle.gestes.recitationPartielle(prenom: eleve.prenom),
          ton: TonEtat.alerte,
        ),
      );
      return;
    }
    final PiloteDynamique? dynamique = _seance?.dynamique;
    dynamique?.annoncer(
      AlerteChrono(
        id: 'recitation-${dynamique.numero}',
        groupe: groupeRecitation,
        titre: titreRecitation(eleve.prenom),
        detail: t.salle.gestes.recitationOuverte(prenom: eleve.prenom),
      ),
    );
  }

  bool _finRecitationEnCours = false;

  /// « Terminer la recitation ». Le serveur rend leur droit a tous (micros
  /// fermes) ; tant qu'il ne l'a pas confirme, la recitation reste affichee et
  /// le geste reste propose. [partie] : le recitant a quitte la salle, la
  /// recitation se termine d'elle-meme.
  Future<void> _terminerRecitation({bool partie = false}) async {
    final ParoleSalle? parole = _synchro?.parole.value;
    if (parole == null || _finRecitationEnCours) return;
    _finRecitationEnCours = true;
    try {
      await ref
          .read(portGestesSalleProvider)
          .terminerRecitation(widget.seanceId, eleveId: parole.profilId)
          .timeout(AppDelais.requeteMax);
    } on Object catch (e) {
      journalDev('recitation non terminee : $e');
      _finRecitationEnCours = false;
      _annoncer(
        AnnonceGeste(
          cle: const ValueKey<String>('recitation-fin-echec'),
          titre: t.salle.gestes.finEchecTitre,
          message: t.salle.gestes.finEchec,
          ton: TonEtat.alerte,
        ),
      );
      return;
    }
    _finRecitationEnCours = false;
    if (!mounted) return;
    _donnerLaParole(null);
    final PiloteDynamique? dynamique = _seance?.dynamique;
    dynamique?.annoncer(
      AlerteChrono(
        id: 'recitation-fin-${dynamique.numero}',
        groupe: groupeRecitation,
        titre: t.salle.gestes.finRecitationTitre,
        detail: partie
            ? t.salle.gestes.recitationFinieSeule(prenom: parole.prenom)
            : t.salle.gestes.recitationTerminee,
        duree: AppMouvement.alerteChronoBreve,
      ),
    );
  }

  /// La recitation ne tient que tant que le recitant est dans la salle. Le
  /// serveur la termine de son cote (webhook de sortie) ; l'appareil de celui
  /// qui conduit le demande aussi, pour que la classe ne reste jamais muette si
  /// ce webhook se perd.
  void _verifierRecitant(List<ParticipantSalle> liste) {
    if (!(_acces?.capacites.peutModerer ?? false)) return;
    final ParoleSalle? parole = _synchro?.parole.value;
    if (parole == null) return;
    if (liste.any((ParticipantSalle p) => p.identite == parole.profilId)) {
      return;
    }
    unawaited(_terminerRecitation(partie: true));
  }

  /// Readmet un eleve sorti ; la liste des sortis se relit.
  Future<void> _readmettre(EleveSorti eleve) =>
      _unALaFois('readmettre:${eleve.profilId}', () async {
        try {
          await ref
              .read(portGestesSalleProvider)
              .readmettre(widget.seanceId, eleve.profilId);
          if (mounted) setState(() => _echecGeste = null);
        } catch (e) {
          journalDev('readmission impossible : $e');
          _gesteNonConfirme(
            'readmission-echec',
            t.salle.gestes.readmettreEchecTitre(prenom: eleve.prenom),
            t.salle.gestes.echec,
          );
        }
        ref.invalidate(elevesSortisProvider(widget.seanceId));
      });

  /// Point 2 : donner la parole agit chez toute la classe. La file locale
  /// (pastille du roster) suit, et le canal de donnees de l'enseignant porte
  /// l'eleve qui recite a chaque appareil. `null` reprend la parole. Ce n'est
  /// plus que l'annonce a la classe ; les micros, eux, sont fermes puis rendus
  /// par le serveur ([_faireReciter], [_terminerRecitation]).
  void _donnerLaParole(ParoleSalle? eleve) {
    final ControleurRecitation file = ref.read(recitationProvider.notifier);
    final String? matricule = eleve == null
        ? null
        : _matriculeDe(eleve.profilId);
    if (matricule != null) {
      file.donnerLaParoleA(matricule);
    } else {
      file.arreter();
    }
    _synchro?.diffuserParole(eleve);
  }

  /// Le matricule d'un profil de la seance, lu dans la presence.
  String? _matriculeDe(String profilId) {
    for (final PresenceParticipant p
        in ref.read(presenceSeanceProvider(widget.seanceId)).value ??
            const <PresenceParticipant>[]) {
      if (p.profilId == profilId && p.identifiantImmuable.isNotEmpty) {
        return p.identifiantImmuable;
      }
    }
    return null;
  }

  /// Le profil d'un matricule de la seance, lu dans la presence.
  String? _profilDe(String matricule) {
    for (final PresenceParticipant p
        in ref.read(presenceSeanceProvider(widget.seanceId)).value ??
            const <PresenceParticipant>[]) {
      if (p.identifiantImmuable == matricule && p.profilId.isNotEmpty) {
        return p.profilId;
      }
    }
    return null;
  }

  /// Le menu des gestes sur un eleve de la grille, pour qui en a la
  /// capacite (`can_moderate` du jeton) ; `null` pour tout autre cadre.
  Widget? _menuGestes(ParticipantSalle p, {required bool recite}) {
    final CapacitesSalle? capacites = _acces?.capacites;
    final bool conduit = capacites?.peutModerer ?? false;
    if (!(capacites?.peutIntervenir ?? false) ||
        p.estLocal ||
        RoleSalle.depuis(p.role) != RoleSalle.eleve) {
      return null;
    }
    return MenuActions(
      points: true,
      surface: AppPalette.of(context).surfaceVisage,
      libelle: t.salle.gestes.menu(prenom: p.nom),
      actions: <EntreeAction>[
        if (conduit && recite)
          EntreeAction(
            libelle: t.salle.gestes.terminerRecitation,
            onChoix: () => unawaited(_terminerRecitation()),
          )
        else if (conduit)
          EntreeAction(
            libelle: t.salle.gestes.faireReciter(prenom: p.nom),
            onChoix: () => unawaited(
              _faireReciter(ParoleSalle(profilId: p.identite, prenom: p.nom)),
            ),
          ),
        // « Appeler » : attirer l'attention d'un eleve present qui ne repond
        // pas. Reserve a qui conduit la seance (ce menu n'existe que pour
        // lui), sur un eleve dans la salle (cette grille ne montre qu'eux).
        if (conduit)
          EntreeAction(
            libelle: t.salle.gestes.appeler(prenom: p.nom),
            onChoix: () => unawaited(_appelerParticipant(p)),
          ),
        if (p.micro)
          EntreeAction(
            libelle: t.salle.gestes.couperMicro(dePrenom: deDevant(p.nom)),
            onChoix: () => unawaited(_geste(p, GesteSalle.couperMicro)),
          ),
        if (p.camera)
          EntreeAction(
            libelle: t.salle.gestes.couperCamera(dePrenom: deDevant(p.nom)),
            onChoix: () => unawaited(_geste(p, GesteSalle.couperCamera)),
          ),
        EntreeAction(
          libelle: t.salle.gestes.faireSortir(prenom: p.nom),
          destructif: true,
          onChoix: () => unawaited(_geste(p, GesteSalle.faireSortir)),
        ),
      ],
    );
  }

  /// Ouvre le point de fin de seance, la seule page de fin. `go` et non `push` :
  /// la salle ne doit rester sous aucune pile (ADR-005).
  ///
  /// `go` ne leve rien pour une adresse inconnue : le chemin est donc verifie
  /// avant ([cheminPointOuvrable]). Sans seance ou sans route, l'ecran de fin
  /// reste et dit d'ou le point s'ecrit (« A terminer »).
  /// Le compte de la direction, qui peut tenir un cours (01/01/2027).
  bool get _direction => ref.read(sessionProvider).role == AppRole.admin;

  void _ouvrirCahier() {
    final GoRouter routeur = GoRouter.of(context);
    final String? chemin = cheminPointOuvrable(
      routeur.configuration,
      widget.seanceId,
    );
    if (chemin == null) {
      journalDev('cahier impossible a ouvrir : ${widget.seanceId}');
      setState(() => _cahierIndisponible = true);
      return;
    }
    // Le cahier garde l'ecran d'origine, et y revient.
    final String? retour = cheminRetourValide(widget.retour);
    routeur.go(
      retour == null
          ? chemin
          : Uri.parse(chemin)
                .replace(
                  queryParameters: <String, String>{
                    ...Uri.parse(chemin).queryParameters,
                    'retour': retour,
                  },
                )
                .toString(),
    );
  }

  /// La guidee garde « Retour a l'accueil » et sa racine. La fleche de la salle
  /// pendant l'appel : l'ecran d'ou l'on vient, sans question et sans couper
  /// l'appel (`_session` le tient).
  void _quitterLEcran() {
    // D'abord l'ecran d'ou l'on vient.
    final String? retour = cheminRetourValide(widget.retour);
    if (retour != null) {
      GoRouter.of(context).go(retour);
      return;
    }
    final String? groupe = widget.groupeId;
    if (ref.read(sessionProvider).role == AppRole.teacher && groupe != null) {
      GoRouter.of(context).go(Routes.groupePour(groupe));
      return;
    }
    _rentrer();
  }

  void _retourClasse() {
    if (AppMetriques.of(context).mode == InterfaceMode.enfant) {
      _rentrer();
      return;
    }
    // H19-F (S1-04) : l'adulte entre depuis son espace d'eleve retrouve sa
    // Classe dans cet espace. `/tc/groupes` le menait, comme tuteur, a
    // l'accueil de la famille : la sortie changeait d'espace sans le dire.
    final String? retour = cheminRetourValide(widget.retour);
    if (retour != null && _dansEspaceEleveAdulte(retour)) {
      GoRouter.of(context).go(Routes.eleveAdulteClasse);
      return;
    }
    GoRouter.of(context).go(Routes.tcGroupes);
  }

  /// Vrai quand [chemin] est une page de l'espace de l'eleve adulte (son
  /// accueil et ses pages, ses paiements).
  static bool _dansEspaceEleveAdulte(String chemin) {
    final String seul = chemin.split('?').first;
    bool sous(String racine) => seul == racine || seul.startsWith('$racine/');
    return sous(Routes.eleveAdulte) || sous(Routes.eleveFinances);
  }

  /// L'enseignant sorti retourne dans la meme salle, par le meme chemin que
  /// l'entree (pre-vol, jeton, salle). Le serveur seul dit si la seance est
  /// close (« salle fermee » : l'impasse le dit).
  void _retournerDansLaSalle() {
    setState(() {
      _finEnseignant = null;
      _cahierIndisponible = false;
    });
    unawaited(_entrer());
  }

  /// Retour a la racine de son role.
  ///
  /// C'est la sortie de qui n'a rien a transmettre : les trois autres roles, et
  /// l'enseignant qui n'est jamais entre -- une impasse ou un abandon pendant la
  /// connexion. Envoyer celui-la au cahier lui demanderait le compte rendu d'un
  /// cours qui n'a pas eu lieu.
  void _rentrer() {
    final String? retour = cheminRetourValide(widget.retour);
    if (retour != null) {
      GoRouter.of(context).go(retour);
      return;
    }
    final AppRole? role = ref.read(sessionProvider).role;
    GoRouter.of(context)
        .go(role == null ? Routes.racine : Routes.racinePour(role));
  }

  /// Un micro que le navigateur refuse n'est plus muet. La cause (refuse, pris,
  /// absent) se dit tout de suite en tete de la salle, avec quoi faire (K-59),
  /// et la feuille « micro bloque » la reprend au geste suivant ; un essai
  /// reussi l'efface. Le micro n'est jamais ouvert sans geste.
  Future<void> _basculerMicro(bool ouvert) => _attendreAppareil(
    CommandeDock.micro,
    () => _basculerMicroUneFois(ouvert),
  );

  /// Les commandes dont l'appareil n'a pas encore repondu, avec leur appui :
  /// un second appui est ignore, il refermerait ce que le premier ouvre.
  final Map<CommandeDock, Object> _commandesEnCours = <CommandeDock, Object>{};

  /// Celles qui montrent leur attente : seulement passe un court delai, sinon
  /// une fermeture immediate ferait clignoter le bouton.
  final Set<CommandeDock> _commandesEnAttente = <CommandeDock>{};

  Future<void> _attendreAppareil(
    CommandeDock commande,
    Future<void> Function() geste,
  ) async {
    if (_commandesEnCours.containsKey(commande)) return;
    final Object appui = Object();
    bool encore() => mounted && identical(_commandesEnCours[commande], appui);
    _commandesEnCours[commande] = appui;
    final Timer attente = Timer(AppMouvement.delaiSquelette, () {
      if (encore()) setState(() => _commandesEnAttente.add(commande));
    });
    try {
      await geste();
    } finally {
      attente.cancel();
      // Une nouvelle entree a pu remettre les commandes a zero.
      if (encore()) {
        setState(() {
          _commandesEnCours.remove(commande);
          _commandesEnAttente.remove(commande);
        });
      }
    }
  }

  /// L'enseignant entre comme sa page d'avant la classe le montre (pilote,
  /// 23/12/2026, au nom du directeur) : l'etat affiche compte toujours, et la
  /// page l'a dit pres du bouton. Essai refuse ou en echec : rien ne s'ouvre.
  /// Dans tous les cas, l'etat se lit en haut, en une phrase : il ne parle
  /// jamais dans le vide.
  Future<void> _appliquerReglagesEntree() async {
    final ReglagesEntree? voulu = _reglagesEntree;
    final bool dire = _direEtatEntree;
    _reglagesEntree = null;
    _direEtatEntree = false;
    if (!dire) return;
    if (voulu?.micro ?? false) await _basculerMicro(false);
    if (!mounted) return;
    if (voulu?.camera ?? false) await _basculerCamera(false);
    // Un echec a deja sa phrase, avec quoi faire : elle ne se recouvre pas.
    if (!mounted || _causeMicro != null || _erreurCamera != null) return;
    final bool micro = voulu?.micro ?? false;
    final bool camera = (voulu?.camera ?? false) && !_cameraAbsente;
    _annoncer(
      AnnonceGeste(
        cle: _cleEtatEntree,
        titre: switch ((micro, camera)) {
          (true, true) => t.salle.entreeAppareils.deuxOuverts,
          (true, false) => t.salle.entreeAppareils.microSeul,
          (false, true) => t.salle.entreeAppareils.cameraSeule,
          (false, false) => t.salle.entreeAppareils.deuxFermes,
        },
        message: micro ? '' : t.salle.entreeAppareils.ouvrirMicro,
      ),
    );
  }

  static const Key _cleEtatEntree = ValueKey<String>('entree-etat-appareils');

  /// Des qu'il touche l'ecran, il a commence : la phrase d'entree ne recouvre
  /// pas ce qu'il lit (320 px, texte double).
  void _retirerEtatEntree() {
    if (_annonce?.cle != _cleEtatEntree) return;
    _finAnnonce?.cancel();
    setState(() => _annonce = null);
  }

  Future<void> _basculerMicroUneFois(bool ouvert) async {
    try {
      await _moteur.reglerMicro(actif: !ouvert);
      if (mounted && !ouvert && _causeMicro != null) {
        setState(() => _causeMicro = null);
      }
    } on Object catch (erreur) {
      journalDev('micro : $erreur');
      if (!mounted || ouvert) return;
      final CauseMicroBloque cause = causeEchecMicro('$erreur');
      setState(() => _causeMicro = cause);
      _annoncer(annonceMicroBloque(cause));
    }
  }

  /// La pause n'est lue au serveur que par l'enseignant (`pause_seance_etat`) ;
  /// son poste la relaie a la classe sur le canal fiable de la salle, a chaque
  /// changement et a chaque arrivant. Le relais, la reception (de qui conduit
  /// seulement, ligne 3.3) et la pause donnee a un arrivant vivent dans la
  /// seance ([SeanceVivante.diffuserPause]), salle ouverte ou reduite.

  /// Ce que l'eleve sait de son enseignant, qu'il soit seul ou avec d'autres
  /// eleves.
  final VeilleEnseignant _veille = VeilleEnseignant();

  /// L'eleve est prevenu, en tete de la salle (jamais sur la page), des que son
  /// enseignant n'est pas dans la salle : pas encore arrive, ou parti. Avant,
  /// la phrase d'attente ne s'affichait que si personne d'autre n'etait
  /// visible.
  ///
  /// [absenceConfirmee] : le serveur vient de dire que l'enseignant n'est pas
  /// en classe ; [dejaVenu] : qu'il y est deja venu.
  void _veillerEnseignant(
    List<ParticipantSalle> liste, {
    bool absenceConfirmee = false,
    bool dejaVenu = false,
  }) {
    if (_acces?.role != AccesSalle.roleEleve) return;
    if (!liste.any((ParticipantSalle p) => p.estLocal)) return;
    // La seance est finie, plus personne n'est attendu.
    if (_apresLaFin) return;
    final bool present = enseignantDansLaSalle(liste);
    final bool seul = !liste.any((ParticipantSalle p) => !p.estLocal);
    final AnnonceGeste? annonce = _veille.observer(
      enseignantPresent: present,
      // Seul dans la salle, la scene d'attente dit deja « Votre enseignant
      // n'est pas encore arrive » : l'annonce de tete ne le redit pas.
      seul: seul,
      absenceConfirmee: absenceConfirmee,
      dejaVenu: dejaVenu,
      tutoie: _tutoieSalle,
    );
    if (annonce != null) _annoncer(annonce);
    // Il est la : une annonce qui le dit absent ne reste pas a l'ecran.
    if (present && VeilleEnseignant.ditAbsent(_annonce)) {
      _finAnnonce?.cancel();
      setState(() => _annonce = null);
    }
    if (present || seul || _veille.dit) {
      _verifierAbsence?.cancel();
      _verifierAbsence = null;
    } else {
      _verifierAbsence ??= Timer(Duration.zero, _confirmerAbsence);
    }
  }

  /// Un camarade peut apparaitre avant l'enseignant dans la liste de la salle :
  /// « pas encore arrive » serait une supposition. La question est posee au
  /// serveur juste avant chaque annonce ; sa reponse ne sert qu'une fois.
  Timer? _verifierAbsence;

  Future<void> _confirmerAbsence() async {
    final Timer? demande = _verifierAbsence;
    bool present = false;
    bool venu = false;
    try {
      final EtatAttenteSalle etat = await ref
          .read(portSalleAttenteProvider)
          .lire(widget.seanceId)
          .timeout(AppDelais.requeteMax);
      present = etat.enseignantPresent ?? false;
      venu = etat.enseignantVenu;
    } on Object {
      // Le serveur ne le dit pas : la liste de la salle decide, comme avant.
    }
    // La question ne se pose plus, ou s'est posee a nouveau depuis.
    if (!mounted || demande == null || _verifierAbsence != demande) return;
    if (present) {
      _verifierAbsence = Timer(rythmeAttente, _confirmerAbsence);
      return;
    }
    _verifierAbsence = null;
    _veillerEnseignant(_participants, absenceConfirmee: true, dejaVenu: venu);
  }

  /// Pourquoi le serveur a retire cette personne. LiveKit ne dit que «
  /// participant retire » ; le motif vient du serveur : une nouvelle demande
  /// d'entree, qu'il refuse avec sa vraie raison (« temps d'observation termine
  /// »). Aucun jeton rendu n'est employe : la salle reste fermee, rien ne se
  /// reconnecte.
  Future<void> _motifDuRetrait() async {
    try {
      await ref
          .read(serviceVideoProvider)
          .acces(widget.seanceId, eleveId: widget.eleveId);
    } on EchecSalle catch (echec) {
      final DetailRefusSalle? detail = echec.detail;
      if (!mounted ||
          (_impasse != CauseImpasse.retire && _impasse != CauseImpasse.acces) ||
          detail == null ||
          detail.motif == MotifServeurSalle.sorti) {
        return;
      }
      setState(() {
        _impasse = CauseImpasse.acces;
        _detailRefus = detail;
      });
    } on Object catch (erreur) {
      journalDev('motif du retrait illisible : $erreur');
    }
  }

  /// La cause du dernier refus du micro, ou `null`.
  CauseMicroBloque? _causeMicro;

  /// Le pre-vol a lu la permission du micro refusee.
  bool _microRefuseAvant = false;

  /// D14 (S0) : un allumage qui echoue n'est plus silencieux. La phrase
  /// exacte du navigateur s'affiche sous l'en-tete, avec sa cause probable et
  /// quoi faire (K-59) ; un essai reussi l'efface.
  Future<void> _basculerCamera(bool ouverte) => _attendreAppareil(
    CommandeDock.camera,
    () => _basculerCameraUneFois(ouverte),
  );

  Future<void> _basculerCameraUneFois(bool ouverte) async {
    if (!ouverte) _essaisCamera++;
    if (_erreurCameraFermee) setState(() => _erreurCameraFermee = false);
    if (!ouverte && ref.read(preVolProvider).value?.cameraDisponible == false) {
      setState(() => _cameraAbsente = true);
      return;
    }
    try {
      await _moteur.reglerCamera(actif: !ouverte);
      if (mounted && (_erreurCamera != null || (!ouverte && _cameraAbsente))) {
        // Une camera allumee : elle existe.
        setState(() {
          _erreurCamera = null;
          if (!ouverte) _cameraAbsente = false;
        });
      }
    } on Object catch (erreur) {
      journalDev('camera : $erreur');
      if (mounted) setState(() => _erreurCamera = '$erreur');
    }
  }

  /// Passe a l'autre camera ; rend la phrase de l'echec (la camera d'avant est
  /// remise, jamais d'ecran noir), ou `null` quand le cote a change.
  Future<String?> _changerCamera() async {
    final Object moteur = _moteur;
    if (moteur is! ChangeurDeCamera) return null;
    try {
      await moteur.changerCamera();
      return null;
    } on EchecChangerCamera catch (echec) {
      journalDev('changer de camera : $echec');
      return echec.cameraPerdue
          ? t.salle.seance.commandes.changerCameraPerdue
          : t.salle.seance.commandes.changerCameraEchec;
    } on Object catch (erreur) {
      journalDev('changer de camera : $erreur');
      return t.salle.seance.commandes.changerCameraEchec;
    }
  }

  /// La feuille du roster se referme avant d'ouvrir la fiche : deux feuilles
  /// empilees sur un telephone ne laisseraient rien voir du cours.
  ///
  /// S0.2 : depuis l'en-tete sur une ligne de la salle de seance, la meme
  /// feuille porte d'abord la presence ([lignes], J3), puis le roster.
  Future<void> _voirEleves({List<_Presence>? lignes}) =>
      AppBottomSheet.ouvrir<void>(
        context,
        titre: t.tc.classe.roster.titre,
        constructeur: (BuildContext feuille) => Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            final Widget roster = PanneauRoster(
              roster: _roster(ref),
              onOuvrirFiche: (String academyId) {
                Navigator.of(feuille).pop();
                unawaited(_voirFiche(academyId));
              },
            );
            final List<_Presence>? presence = lignes;
            if (presence == null) return roster;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _ListePresence(lignes: presence, entete: true),
                Ecart.vLg,
                roster,
              ],
            );
          },
        ),
      );

  Future<void> _voirFiche(String academyId) {
    final TeacherStudentProjection? eleve = _roster(ref)
        .parAcademyId(academyId);
    if (eleve == null) {
      return Future<void>.value();
    }
    return AppBottomSheet.ouvrir<void>(
      context,
      titre: eleve.firstName,
      constructeur: (BuildContext _) =>
          FicheSeance(eleve: eleve, sessionId: widget.seanceId),
    );
  }

  /// Le roster pedagogique de la seance, avec la file de recitation.
  RosterClasseVM _roster(WidgetRef ref) => ref
      .watch(rosterClasseProvider(widget.seanceId))
      .avecFile(ref.watch(recitationProvider));

  final Set<String> _enseignantsRelus = <String>{};

  /// L'enseignant a change pendant le cours : chez l'eleve et sa famille, le
  /// nom vient des seances, lues avant ce changement. Une seule relecture par
  /// personne, et seulement si elle est dans la salle sans nom.
  void _relireLEnseignant(FicheEnseignantSeance? fiche) {
    if (fiche == null || fiche.prenom.isNotEmpty) return;
    if (!_participants.any((ParticipantSalle p) => p.identite == fiche.id) ||
        !_enseignantsRelus.add(fiche.id)) {
      return;
    }
    unawaited(
      Future<void>.microtask(() {
        if (mounted) ref.invalidate(seancesProvider);
      }),
    );
  }

  /// L'enseignant de la seance, lu la ou le role de l'appelant le permet : son
  /// identite dans la salle ou dans la presence ; sa fiche par son profil
  /// (`teacher_profiles` : lui-meme, la direction) ; sinon la Classe de la
  /// famille (`mes_groupes_famille_v` : l'eleve et le tuteur), celle du billet,
  /// ou celle de cette seance quand l'eleve arrive par son accueil, sans Classe
  /// dans le billet. `null` : rien de lisible ; les prenoms de la presence
  /// restent.
  FicheEnseignantSeance? _ficheEnseignant(
    WidgetRef ref,
    List<PresenceParticipant>? presence,
  ) {
    String? id;
    for (final ParticipantSalle p in _participants) {
      if (RoleSalle.depuis(p.role) == RoleSalle.enseignant) {
        if (p.direction) {
          return (
            id: p.identite,
            prenom: t.coursDirect.direction,
            titre: TitreEnseignant.direction,
            clePhoto: null,
            pays: null,
          );
        }
        id = p.identite;
      }
    }
    for (final PresenceParticipant ligne
        in presence ?? const <PresenceParticipant>[]) {
      if (RoleSalle.depuis(ligne.role) == RoleSalle.enseignant &&
          ligne.profilId.isNotEmpty) {
        id ??= ligne.profilId;
      }
    }
    final String? groupe = widget.groupeId;
    final GroupSummaryVM? classe = groupe != null
        ? ref.watch(groupeProvider(groupe)).value
        : _classeDeLaSeance(ref.watch(mesGroupesProvider).value, id);
    final EnseignantVM? deLaClasse = classe?.enseignant;
    // Un remplacant donne la seance : c'est lui qu'on attend et qu'on nomme.
    // Chez la famille, meme quand la classe de la seance n'est pas lue : il n'est
    // l'enseignant d'aucune de ses classes.
    final RoleSalle moi = RoleSalle.depuis(_acces?.role);
    final EnseignantVM? remplacant =
        deLaClasse == null &&
            moi != RoleSalle.eleve &&
            moi != RoleSalle.tuteurObservateur
        ? null
        : ref.watch(remplacantDeSeanceProvider(widget.seanceId));
    final String? attendu = (remplacant ?? deLaClasse)?.enseignantId;
    id ??= attendu == null || attendu.isEmpty ? null : attendu;
    if (id == null) return null;
    // Le nom de la classe ne se pose jamais sur une autre personne.
    final EnseignantVM? connu = remplacant?.enseignantId == id
        ? remplacant
        : deLaClasse?.enseignantId == id
        ? deLaClasse
        : null;
    final ProfilEnseignant? profil = ref
        .watch(profilEnseignantParIdProvider(id))
        .value;
    return (
      id: id,
      prenom: profil?.prenom ?? connu?.nomAffichage ?? '',
      titre: TitreEnseignant.depuisSql(profil?.titre) ?? connu?.titre,
      clePhoto: profil?.clePhoto ?? connu?.photoUrlOuCle,
      // DRAPEAUX : son propre profil pour l'enseignant, sinon la Classe de la
      // famille (`mes_groupes_famille_v.teacher_country`, masque comme le
      // prenom).
      pays: profil?.pays ?? connu?.pays,
    );
  }

  /// Le nom de la Classe de la seance : pour l'enseignant, dans ses Classes
  /// (`mes_groupes_v`) ; pour les familles, la Classe du billet, ou celle de
  /// cette seance ; vide si rien n'est lisible (« Séance en direct »).
  /// [ecoute] faux : lecture seule, hors d'un `build` (l'appel confie a la
  /// session, pour l'ile hors de la salle).
  String _nomClasse(WidgetRef ref, RoleSalle role, {bool ecoute = true}) {
    final String? groupe = widget.groupeId;
    if (role == RoleSalle.enseignant) {
      for (final GroupeEnseignant g
          in (ecoute
                      ? ref.watch(groupesEnseignantProvider)
                      : ref.read(groupesEnseignantProvider))
                  .value ??
              const <GroupeEnseignant>[]) {
        if (g.id == groupe) return g.libelle;
      }
      // Repli par la seance (meme principe que la famille) : `mes_groupes_v`
      // pas encore charge, ou `groupeId` absent de l'adresse. La seance de
      // l'enseignant porte deja le nom de sa Classe (`mes_seances_enseignant_v`),
      // sans nouvelle requete.
      for (final SeanceEnseignant e
          in (ecoute
                      ? ref.watch(seancesEnseignantProvider)
                      : ref.read(seancesEnseignantProvider))
                  .value ??
              const <SeanceEnseignant>[]) {
        if (e.id == widget.seanceId) return e.groupeLibelle ?? '';
      }
      return '';
    }
    final GroupSummaryVM? classe = groupe != null
        ? (ecoute
                  ? ref.watch(groupeProvider(groupe))
                  : ref.read(groupeProvider(groupe)))
              .value
        : _classeDeLaSeance(
            (ecoute
                    ? ref.watch(mesGroupesProvider)
                    : ref.read(mesGroupesProvider))
                .value,
            null,
          );
    return classe?.libelle ?? '';
  }

  /// La Classe de cette seance parmi celles de la famille : par la seance
  /// (prochaine occurrence ou horloge), sinon par l'enseignant [idEnseignant].
  GroupSummaryVM? _classeDeLaSeance(
    List<GroupSummaryVM>? classes,
    String? idEnseignant,
  ) {
    final List<GroupSummaryVM> toutes = classes ?? const <GroupSummaryVM>[];
    for (final GroupSummaryVM c in toutes) {
      if (c.prochaineSeance?.sessionId == widget.seanceId ||
          c.horloge?.sessionId == widget.seanceId) {
        return c;
      }
    }
    if (idEnseignant == null) return null;
    for (final GroupSummaryVM c in toutes) {
      if (c.enseignant.enseignantId == idEnseignant) return c;
    }
    return null;
  }

  /// Ouvre la presence en feuille, pour qui n'a pas la place de la garder
  /// ouverte a cote de la scene.
  Future<void> _voirPresence(List<_Presence> lignes) => AppBottomSheet.ouvrir(
    context,
    titre: t.presence.titre,
    constructeur: (BuildContext _) => _ListePresence(lignes: lignes),
  );

  /// La salle de seance, ses rappels et ses medias reels.
  Widget _salleDeSeance(
    VueSalle vue,
    VueSeance base,
    ContenuPresente? presentee, {
    required ContenuPresente? classe,
    required List<_Presence> lignes,
    required VuePresence mienne,
  }) {
    final bool enseignant = base.role == RoleSeance.enseignant;
    // La seance de l'appel (synchronisation, Dynamique chrono), lue et suivie ;
    // la page ne cree rien.
    _raccorderSeance();
    final SeanceVivante? vivante = _seanceSuivie;
    final SynchroSalle? synchro = vivante?.synchro;
    // S0.3 : le tableau blanc, ouvert par l'enseignant pour toute la classe,
    // prend la place de la page (le tableau libre existant).
    final bool tableau = enseignant
        ? _tableau
        : (synchro?.tableauOuvert.value ?? false);
    final VueSeance seanceSansFiches = tableau
        ? base.copyWith(
            panneau: _panneau,
            contexte: _contexte,
            sansSupportPresente: true,
            // La forme fixe de la classe (16:9), ajustee sans etirement sur
            // chaque appareil.
            tableauLibre: TableauLibre.classe,
            microBloque: _causeMicro != null,
            causeMicro: _causeMicro,
          )
        : base.copyWith(
            panneau: _panneau,
            contexte: _contexte,
            // Le vrai refus du micro alimente la feuille.
            microBloque: _causeMicro != null,
            causeMicro: _causeMicro,
          );
    // N3, S2 : la pause programmee de la classe, lue au serveur pour
    // l'enseignant seulement (`pause_seance_etat` refuse les autres roles).
    // Sans reponse, le chrono reste sans pause : jamais une pause inventee.
    final PauseSeance? pause = enseignant
        ? ref.watch(pauseSeanceProvider(widget.seanceId)).value
        : vivante?.pauseRecue;
    // La barre lit la pause (proposition, debut, fin) ; seule la capacite
    // `peutPiloter` du serveur permet d'agir.
    vivante?.observerPause(
      pause,
      pilote: enseignant && (pause?.peutPiloter ?? false),
    );
    // L'enseignant relaie la pause servie (une fois par changement : la seance
    // retient la derniere relayee).
    if (enseignant && pause != null && vivante != null) {
      unawaited(Future<void>.microtask(() => vivante.diffuserPause(pause)));
    }
    // L'enfant est tutoye jusqu'au bout : l'Interface guidee ou le tutoiement
    // demande par la route le portent aussi.
    _tutoieSalle =
        (base.tutoiement ?? base.role == RoleSeance.guidee) ||
        widget.tutoiement ||
        widget.interfaceGuidee;
    vivante?.tutoie = _tutoieSalle;
    // Chez un camarade du recitant, la phrase du micro dit la vraie raison (le
    // serveur garde son micro ferme le temps de la recitation).
    final ParoleSalle? paroleRecue = synchro?.parole.value;
    final bool camaradeRecite =
        !enseignant &&
        paroleRecue != null &&
        paroleRecue.profilId != synchro?.profilLocalId;
    final VueSeance seanceBrute = enseignant
        ? seanceSansFiches.copyWith(
            eleves: _avecFiches(
              seanceSansFiches.eleves,
              _roster(ref),
              _suiviClasse(ref),
            ),
            pause: pause,
            echecPause: _echecPause ?? vivante?.echecPause,
          )
        : camaradeRecite
        ? seanceSansFiches.copyWith(
            recitantPrenom: paroleRecue.prenom,
            pause: pause,
          )
        // La pause relayee se lit dans la Dynamique chrono.
        : seanceSansFiches.copyWith(pause: pause);
    // Apres la fin prevue, la barre garde Quitter ; la scene redit seulement
    // l'action de fin (cahier, quitter le cours).
    final VueSeance seance = seanceBrute.copyWith(
      // La capsule du partage du document que l'enseignant regarde.
      partageSupport: enseignant
          ? _partageDe(presentee, classe, peutPresenter: vue.peutPresenter)
          : null,
      apresLaFin: _apresLaFin,
      avantLeDebut: _avantLeDebut(),
    );
    final VideoSessionProvider moteur = ref.watch(moteurSalleProvider);
    final double? plus = palierSuivant(_zoom);
    final double? moins = palierPrecedent(_zoom);
    final ParticipantSalle? moi = vue.moi;
    final int? page = presentee?.page;
    // Le support presente, quel qu'il soit. `pageCoran` ne vaut que pour le
    // Coran (etats de lecture du mushaf).
    final List<SupportDeSalle> supportsConnus = ref.watch(
      supportsDeSalleProvider,
    );
    final int? pageCoran = (presentee?.estCoran ?? false) ? page : null;
    // La page du Coran que la classe voit (l'enseignant peut en regarder une
    // autre, pour lui seul).
    final int? pageCoranClasse = (classe?.estCoran ?? false)
        ? classe?.page
        : null;
    final SupportDeSalle? supportClasse = classe == null
        ? null
        : supportDeSalleDe(classe, supportsConnus);
    final SupportDeSalle? supportOuvert = presentee == null
        ? null
        : supportDeSalleDe(presentee, supportsConnus);
    // La page d'avant et celle d'apres : un livre de classe saute une partie
    // pas encore ouverte.
    final int? pageAvant = presentee == null || page == null
        ? null
        : presentee.estCoran
        ? (page > 1 ? page - 1 : null)
        : supportOuvert?.avant(page);
    final int? pageApres = presentee == null || page == null
        ? null
        : presentee.estCoran
        ? (page < pagesMushafMedine ? page + 1 : null)
        : supportOuvert?.apres(page);
    final ActionsSeance actions = ActionsSeance(
      // C'est « Reduire la salle », donne seulement quand l'appel est confie au
      // controleur ; sinon quitter l'ecran couperait l'appel, et le geste n'est
      // pas propose.
      onRetour: _tenu ? _quitterLEcran : null,
      // Le dock de la salle de seance confirme deja la sortie
      // (`confirmerQuitterSeance`) : une seule question.
      onQuitter: () => unawaited(_quitter(vue, confirme: true)),
      // Les commandes suivent le jeton (`peutParler`, `peutMontrer`), jamais
      // le mode d'interface ; pas de bouton sans droit (jamais grise).
      onMicro: vue.peutParler
          ? () => unawaited(_basculerMicro(moi?.micro ?? false))
          : null,
      onCamera: vue.peutMontrer
          ? () => unawaited(_basculerCamera(moi?.camera ?? false))
          : null,
      onAgrandir: () => setState(() => _agrandi = !_agrandi),
      // N3, S2 : demarrer ou terminer la pause ; le chrono ne rend la commande
      // que si le serveur a donne `peut_piloter`.
      onPause: enseignant && pause != null
          ? () => unawaited(_basculerPause(pause))
          : null,
      onZoomPlus: plus == null ? null : () => setState(() => _zoom = plus),
      onZoomMoins: moins == null ? null : () => setState(() => _zoom = moins),
      // B' : un seul affichage, « Avec notes » ; aucun bouton d'affichage.
      onAffichage: null,
      onCommandes: enseignant
          ? () => _basculerPanneau(PanneauOuvert.commandes)
          : null,
      // S0.2 : la colonne Eleves de la salle de seance est repliee d'office
      // hors ordinateur.
      // Le panneau Eleves (colonne, ou panneau sur telephone) porte la
      // presence (J3) et le roster reel (fiche, rappel discret).
      onEleves: enseignant
          ? () => _basculerPanneau(PanneauOuvert.eleves)
          : null,
      // « Noter » n'a pas encore de proprietaire : absente, jamais grisee. «
      // Signaler un besoin », gardee par la capacite de la feuille
      // (`signalementDisponible` : Classe connue, serveur present), la meme que
      // sur la fiche de l'eleve.
      onSignaler:
          signalementDisponible(
            ref.watch(portSignalementProvider),
            widget.groupeId,
          )
          ? (EleveSeance e) => unawaited(
              signalerDepuisSeance(
                context,
                e,
                seance,
                seanceId: widget.seanceId,
                groupeId: widget.groupeId,
              ),
            )
          : null,
      onRappeler: enseignant
          ? (EleveSeance e) => unawaited(_rappeler(e))
          : null,
      onChoisirPourReciter: enseignant
          ? (EleveSeance e) {
              final String? id = e.id;
              if (id == null) return;
              final String? profil = _profilDe(id);
              if (profil == null) {
                // Sans presence lue, la pastille du roster suit quand meme.
                ref.read(recitationProvider.notifier).donnerLaParoleA(id);
                return;
              }
              // Le meme bouton termine la recitation de l'eleve qui recite.
              if (_synchro?.parole.value?.profilId == profil) {
                unawaited(_terminerRecitation());
              } else {
                unawaited(
                  _faireReciter(
                    ParoleSalle(profilId: profil, prenom: e.prenom),
                  ),
                );
              }
            }
          : null,
      // La Bibliotheque des Commandes (et la touche B) ouvre le Coran : une
      // autre sourate se presente a tout moment, comme depuis l'ancien panneau.
      // S0.3 : le tableau blanc, ferme par defaut, ouvert pour la classe.
      // Telephone et tablette, camera ouverte seulement ; camera fermee ou
      // ordinateur, la ligne n'existe pas. L'eleve et l'adulte autonome aussi ;
      // la barre de l'eleve porte le bouton a cote de la camera, l'enseignant
      // garde la ligne de « Plus ».
      onEcrireClasse:
          ref.watch(phraseClasseProvider(widget.seanceId)).value?.peutEcrire ??
              false
          ? () => unawaited(
              ouvrirEcrireALaClasse(
                context,
                seanceId: widget.seanceId,
                page: page,
              ),
            )
          : null,
      onChangerCamera:
          (moi?.camera ?? false) &&
              _appareilMobile &&
              _moteur is ChangeurDeCamera
          ? _changerCamera
          : null,
      onTableau: enseignant && synchro != null
          ? () => setState(() {
              _tableau = !_tableau;
              synchro.diffuserTableau(ouvert: _tableau);
            })
          : null,
      // « Ecrire » et la gomme de l'enseignant ; l'outil s'arme dans
      // `etatOutilsProvider`, l'encre part a la classe (SynchroSalle).
      onOutil: enseignant ? (OutilEnseignement _) {} : null,
      onBibliotheque: enseignant && vue.peutPresenter
          ? () => unawaited(_choisirSupport())
          : null,
      // Lot salle 3 : un support ouvert se ferme ; la classe revient au tableau
      // ou a la scene. Fermer le document que l'enseignant regarde ; si la
      // classe le voit, le partage s'arrete apres confirmation.
      onRanger: enseignant && presentee != null
          ? () => unawaited(_fermerDocument(presentee, classe))
          : null,
      // Aller a une sourate, un verset ou un signet du Coran ouvert : la page
      // choisie suit la regle de « Page suivante » (pour la classe si elle voit
      // la meme page, sinon pour l'enseignant seul).
      onAllerA: !enseignant || presentee == null
          ? null
          : presentee.estCoran
          ? () => unawaited(_allerDansLeCoran(presentee, classe, supportOuvert))
          : supportOuvert is SupportLivreClasse
          ? () => unawaited(_allerDansLeLivre(presentee, classe, supportOuvert))
          : null,
      gestesDocument: enseignant && supportOuvert is SupportLivreClasse
          ? gestesDuLivre(
              supportOuvert,
              onTaille: () => unawaited(_ouvrirReglagesLivre(supportOuvert)),
              onADire: page == null
                  ? null
                  : () => unawaited(
                      FeuilleADire.ouvrir(
                        context,
                        livre: supportOuvert.livre,
                        reglage: supportOuvert.reglage,
                        numero: page,
                      ),
                    ),
            )
          : const <GesteDocument>[],
      onContexte: (ContexteOuvert c) => setState(() {
        _contexte = c;
        if (c != ContexteOuvert.aucun && _panneau == PanneauOuvert.commandes) {
          _panneau = PanneauOuvert.aucun;
        }
      }),
      // La page tourne pour toute la classe, par le canal de donnees. Tourner
      // la page ne sait rien du support ; un support que cet appareil ne
      // connait pas ne se tourne pas d'ici.
      onPagePrecedente: enseignant && presentee != null && pageAvant != null
          ? () => unawaited(
              _tournerLue(presentee, classe, supportOuvert, pageAvant),
            )
          : null,
      onPageSuivante: enseignant && presentee != null && pageApres != null
          ? () => unawaited(
              _tournerLue(presentee, classe, supportOuvert, pageApres),
            )
          : null,
    );
    // La scene en grand : choisie, sinon chez l'eleve tant que rien n'est
    // presente. Le bouton de retour n'existe que si une page (ou le panneau de
    // l'enseignant) attend derriere. Rien de presente : la scene en grand pour
    // tous ; une page presentee prend l'espace principal, la video revient en
    // vignette, et la toucher remet la scene en grand. La demande « voir la
    // classe », calculee a un seul endroit (`voirLaClasse`, `media_salle.dart`)
    // ; le mode de la scene en decoule (`modeSceneDe`, `zone_support.dart`).
    final bool scenePremierPlan = voirLaClasse(
      tableauOuvert: tableau,
      pagePresentee: presentee != null,
      choix: _scenePremierPlan,
    );
    final bool basculable = presentee != null || tableau;
    // Le serveur dit que la pause est en cours (et quand elle finit).
    final bool pauseEnCours =
        pause?.statut == StatutPause.enCours && pause?.repriseUtc != null;
    // Chaque appareil ferme son micro et sa camera au debut de la pause, et dit
    // la fin de la pause.
    _suivrePause(
      pauseEnCours,
      vue.moi,
      reprise: pause?.repriseUtc,
      eleve: !enseignant,
    );
    // Point 2 : l'eleve qui a la parole, chez tous.
    final ParoleSalle? parole = synchro?.parole.value;
    // Ligne 3.1 : qui recite pour la video et le cadre mis en avant, lu a la
    // meme source que le moteur (les metadonnees de la salle, ecrites par le
    // serveur) ; `parole` ne garde que le prenom et les alertes.
    final String? recitant = vivante?.recitant;
    // Ce que la salle montre, pour LA politique video (`video_sobre.dart`), a
    // un seul endroit :
    // - un support presente ou le tableau ouvert pour la classe coupe la camera
    // de l'enseignant (il peut la rallumer) ;
    // - support ou tableau a l'ecran (et non la grille des visages), les
    // vignettes des eleves montrent l'avatar et le halo, sans recevoir leur
    // video ;
    // - la parole donnee (main levee acceptee) : seul cet eleve est en video,
    // avec l'enseignant. L16 : le partage, c'est ce que la classe voit ; le
    // document que l'enseignant regarde seul ne coupe pas sa camera.
    final bool partage = (enseignant ? classe : presentee) != null || tableau;
    // La Bibliotheque dit de la classe ce que la capsule en dit ; du document
    // qu'elle voit encore pendant qu'un autre s'ouvre, seulement le confirme.
    String? reserve({required bool ouvert}) => ouvert
        ? seance.partageSupport?.reserve
        : classe != null && _sansReponse.containsKey(_cleDe(classe))
        ? t.salle.partage.echec
        : null;
    final SceneVideo sceneVideo = SceneVideo(
      partage: partage,
      vignettesSeulement: partage && !scenePremierPlan,
      paroleDonnee: parole?.profilId,
    );
    _poserSceneVideo(sceneVideo);
    return PorteeMediaSalle(
      // S0.2 : l'en-tete tient sur une ligne ; la presence de l'eleve y
      // passe en pastille (section 6.6, la sienne seulement) ; la liste de
      // l'enseignant est sa colonne Eleves.
      pleinCadre: true,
      supports: enseignant && vue.peutPresenter
          ? <SupportBibliotheque>[
              _coranDeLaBibliotheque(
                pageCoranClasse,
                reserve: reserve(ouvert: presentee?.estCoran ?? false),
                onAllerA: (presentee?.estCoran ?? false)
                    ? actions.onAllerA
                    : null,
              ),
              // PARTAGE-GENERIQUE : les autres supports que la salle sait
              // partager (la demonstration), puis les livres de classe que le
              // serveur ouvre a l'enseignant, dans la taille de cette Classe.
              for (final SupportDeSalle s in <SupportDeSalle>[
                ...supportsConnus.where(
                  (SupportDeSalle s) => s is! SupportLivreClasse,
                ),
                ..._livresDeLaClasse(supportClasse ?? supportOuvert),
              ])
                _supportDeLaBibliotheque(
                  s,
                  partage: supportClasse?.id == s.id ? classe?.page : null,
                  reserve: reserve(ouvert: supportOuvert?.id == s.id),
                  onAllerA: supportOuvert?.id == s.id ? actions.onAllerA : null,
                ),
            ]
          : const <SupportBibliotheque>[],
      messageEleves: enseignant ? (_echecGeste ?? _echecRappel) : null,
      // La page presentee ne se lit pas : rien ne se pose par-dessus son
      // constat ni son « Reessayer » (capsule du telephone).
      pageEnErreur: pageCoran != null && pagePresenteeEnErreur(ref, pageCoran),
      // Au telephone, l'enseignant n'a pas de colonne : « Eleves » ouvre la
      // presence (J3) et le roster (fiche, rappel) en feuille. La presence et
      // l'eleve qui recite sont des marques de la Dynamique chrono, plus des
      // pastilles posees a cote. La recitation est une marque chez tous,
      // l'enseignant compris (aucun droit ne change).
      marques: enseignant
          ? <MarqueChrono>[
              if (parole != null)
                MarqueChrono.recitation(
                  libelle: titreRecitation(parole.prenom),
                ),
            ]
          : marquesPresence(mienne: mienne, parole: parole),
      pilote: vivante?.dynamique,
      // Presence confirmee, la pilule d'etat le dit elle-meme (« En salle ») et
      // la pastille ne le repete pas.
      presenceEnSalle: !enseignant && mienne.etat == EtatPresence.presente,
      // Standard des commandes d'appel : l'enseignant n'a pas de colonne ; le
      // bouton rond « Eleves » ouvre la presence (J3) et le roster (fiche,
      // rappel) en feuille.
      boutonEleves: enseignant
          ? (
              nombre: lignes.length,
              onPress: () => unawaited(_voirEleves(lignes: lignes)),
            )
          : null,
      eleves: enseignant
          ? _ElevesSeance(
              lignes: lignes,
              roster: _roster(ref),
              onOuvrirFiche: (String academyId) =>
                  unawaited(_voirFiche(academyId)),
              sortis: vue.peutModerer
                  ? (
                      lecture: ref.watch(elevesSortisProvider(widget.seanceId)),
                      onReadmettre: (EleveSorti e) => unawaited(_readmettre(e)),
                      onRelire: () =>
                          ref.invalidate(elevesSortisProvider(widget.seanceId)),
                    )
                  : null,
              gestesPour: vue.peutModerer
                  ? (String profil) {
                      for (final ParticipantSalle p in vue.participantsListes) {
                        if (p.identite == profil) {
                          return _menuGestes(
                            p,
                            recite: parole?.profilId == profil,
                          );
                        }
                      }
                      return null;
                    }
                  : null,
            )
          : null,
      // Effacee des que la camera publie. L'appel recu ne passe plus ici (cette
      // couche se masque au telephone) ; il se dit en tete de la salle
      // ([CoucheAnnonceGeste]).
      numeroAlerte: _essaisCamera,
      alerte: (moi?.camera ?? false) || _erreurCameraFermee
          ? null
          : _cameraAbsente
          ? _ErreurCamera(
              erreur: null,
              onFermer: () => setState(() => _erreurCameraFermee = true),
            )
          : switch (_erreurCamera ?? _moteur.erreurCameraEntree) {
              final String erreur => _ErreurCamera(
                erreur: erreur,
                onFermer: () => setState(() => _erreurCameraFermee = true),
              ),
              null => null,
            },
      scene: SceneClasse(
        vue: vue,
        pause: pause,
        // Ce qui se passe vraiment (remplacant recherche ou qui arrive, seance
        // reportee ou annulee), lu au serveur pour l'eleve.
        attente: _attenteServie(vue),
        attenteEnLecture: _attenteEnLecture(vue),
        enseignantParti: _veille.vu,
        attendu: enseignant ? null : seance.nomEnseignant,
        // La meme reponse que le panneau des eleves.
        eleveInterrompu:
            enseignant &&
            seance.eleves.any(
              (EleveSeance e) =>
                  e.statut == StatutEleveSeance.connexionInterrompue,
            ) &&
            !seance.eleves.any(
              (EleveSeance e) => e.statut == StatutEleveSeance.connecte,
            ),
        elevesPartis: <String>[
          if (enseignant)
            for (final EleveSeance e in seance.eleves)
              if (e.statut == StatutEleveSeance.parti) e.prenom,
        ],
        // La fin prevue est passee ; seul dans la salle, la scene dit la fin et
        // n'attend plus personne. L'enseignant ouvre le cahier d'un toucher ;
        // l'eleve quitte la salle.
        apresLaFin:
            _apresLaFin &&
            (vue.role == RoleSalle.enseignant || vue.role == RoleSalle.eleve),
        actionApresFin: !_apresLaFin
            ? null
            : vue.role == RoleSalle.enseignant
            ? (
                libelle: t.salle.fin.enseignant.ouvrirCahier,
                onPress: () =>
                    unawaited(_quitter(vue, confirme: true, apresLaFin: true)),
              )
            : vue.role == RoleSalle.eleve
            ? (
                libelle: t.salle.quitterLeCours,
                onPress: () =>
                    unawaited(_quitter(vue, confirme: true, apresLaFin: true)),
              )
            : null,
        tutoie: _tutoieSalle,
        recitant: recitant,
        sceneVideo: sceneVideo,
        menuPour: _menuGestes,
        // Une personne, un cadre : l'image de l'enseignant est deja sa vignette
        // (en tete du panneau des eleves sur ordinateur, capsule au telephone).
        moiDejaEnCadre: enseignant,
        // VISAGES (point 8) : LA scene du mode Classe, avec son fond doux ;
        // elle n'est montree que lorsque ni la page ni le tableau ne
        // l'occupent (`modeSceneDe`).
        fond: true,
      ),
      // La pause en cours prend l'ecran (la scene de la pause), meme si un
      // document ou le tableau etait montre.
      scenePremierPlan: scenePremierPlan || pauseEnCours,
      onBasculerScene: basculable
          ? () => setState(() => _scenePremierPlan = !scenePremierPlan)
          : null,
      // L'enseignant sans page ouvre le Coran depuis la scene : la page
      // choisie prend aussitot l'espace principal.
      actionScene: enseignant && presentee == null && vue.peutPresenter
          ? (
              libelle: t.salle.seance.commandes.bibliotheque,
              onPress: () => unawaited(_ouvrirCoranPourSoi()),
            )
          : null,
      // CAMARADES : la vignette, la capsule et la bande de cote suivent la meme
      // regle que la grille ([videoMontree]) : chez un eleve, la camera d'un
      // camarade seulement pendant qu'il recite.
      video: (String identite) =>
          videoMontree(vue, identite, recitant: recitant, scene: sceneVideo)
          ? moteur.renduVideo(identite)
          : null,
      // La parole de chacun, pour l'anneau des cadres du panneau des Eleves
      // (seul le cadre l'ecoute, jamais la page).
      parle: (String identite) => moteur.participants
          .map(
            (List<ParticipantSalle> l) => l.any(
              (ParticipantSalle p) => p.identite == identite && p.parle,
            ),
          )
          .distinct(),
      // L'enseignant chez l'eleve ; sa propre image chez l'enseignant. Chez
      // l'eleve, la vignette montre TOUJOURS l'enseignant (c'est lui qui
      // corrige ; le camarade qui recite s'entend, et sur un ecran large il a
      // son cadre dans la bande de cote).
      identiteVignette: (enseignant ? moi : vue.dominant)?.identite,
      identiteRecitant: recitant,
      identiteMoi: moi?.identite,
      // LE cadre de la grille, hors de la grille.
      cadre:
          (
            String identite, {
            String? libelleNom,
            Widget? coin,
            bool detache = false,
          }) => SceneClasse.cadreHorsGrille(
            vue,
            identite,
            recitant: recitant,
            libelleNom: libelleNom,
            coin: coin,
            detache: detache,
            sceneVideo: sceneVideo,
          ),
      // La photo de la vignette se lit par identiteVignette (l'id), dans
      // VignetteVideo ; plus de cle copiee. L'enseignant garde les etats de
      // lecture de son panneau (page indisponible, texte non installe) ;
      // l'eleve lit la page (D9). Le Coran garde le sien ; un support connu
      // rend sa page ; un support inconnu de cette application le dit, jamais
      // une page vide ni une page du Coran.
      page: (SupportPageFixe support) =>
          support.id != ContenuPresente.supportCoran
          ? KeyedSubtree(
              key: SallePage.pageEleveKey,
              child: _pageDuSupport(context, supportsConnus, support),
            )
          : enseignant && presentee != null
          ? PageCoranPresentee(contenu: presentee, surCarte: true)
          : PageCoranSalle(
              key: SallePage.pageEleveKey,
              numero: support.page,
              surCarte: true,
              // Revue finale (04/12) : qui ne presente pas la page est
              // renvoye vers son enseignant, jamais vers la direction.
              pourEleve: !_panneauEnseignant(vue),
              tutoie: _tutoieSalle,
            ),
      onZoom: (double z) => setState(() => _zoom = z),
      // Reference 4 : les grandes fleches de part et d'autre de la page.
      onPagePrecedente: actions.onPagePrecedente,
      onPageSuivante: actions.onPageSuivante,
      child: _AvecSynchro(
        synchro: synchro,
        // Point 6 : toucher l'ecran arrete la sonnerie.
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (PointerDownEvent _) {
            vivante?.arreterSonnerie();
            // Le premier toucher relance le son, en silence.
            _debloquerSonAuToucher();
            _retirerEtatEntree();
          },
          child: AvecPhraseClasse(
            seanceId: widget.seanceId,
            grande: widget.interfaceGuidee,
            child: CoucheAnnonceGeste(
              // Le son bloque passe avant l'annonce d'un geste.
              annonce: _annonce,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  SalleSeance(
                    key: const ValueKey<String>('salle-de-seance'),
                    vue: seance,
                    actions: actions,
                    local: EtatLocalSeance(
                      microOuvert: moi?.micro ?? false,
                      cameraAllumee: moi?.camera ?? false,
                      imageRetenue: _coupureCamera != null,
                      microEnAttente: _commandesEnAttente.contains(
                        CommandeDock.micro,
                      ),
                      cameraEnAttente: _commandesEnAttente.contains(
                        CommandeDock.camera,
                      ),
                      zoom: _zoom,
                      agrandi: _agrandi,
                    ),
                  ),
                  ?_avisSon,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Un fait que le serveur ne projette pas reste vide (la carte ne le montre
  /// pas) ; un eleve que le roster ne rend pas (lecture en echec) garde une
  /// fiche vide : sa carte se deplie quand meme et porte ses actions (rappel,
  /// recitation), qui ne visent que son matricule.
  static List<EleveSeance> _avecFiches(
    List<EleveSeance> eleves,
    RosterClasseVM roster,
    SuiviClasseSalle? suivi,
  ) => <EleveSeance>[
    for (final EleveSeance e in eleves)
      switch (e.id == null ? null : roster.parAcademyId(e.id!)) {
        final TeacherStudentProjection p => EleveSeance(
          prenom: e.prenom,
          statut: e.statut,
          id: e.id,
          cleAvatar: e.cleAvatar,
          profilId: e.profilId,
          peutEcrire: e.peutEcrire,
          // Le reseau et le micro lus du moteur (`depuis_salle.dart`) ne se
          // perdent plus en route.
          reseau: e.reseau,
          microOuvert: e.microOuvert,
          fiche: _completer(ficheDeSeance(p), e.profilId, suivi),
        ),
        null when e.id != null => EleveSeance(
          prenom: e.prenom,
          statut: e.statut,
          id: e.id,
          cleAvatar: e.cleAvatar,
          profilId: e.profilId,
          peutEcrire: e.peutEcrire,
          reseau: e.reseau,
          microOuvert: e.microOuvert,
          fiche: _completer(
            const FicheEleveSeance(
              niveau: '',
              objectifActuel: '',
              derniereSeance: '',
              aReprendre: '',
              presenceRecente: '',
              travailActuel: '',
            ),
            e.profilId,
            suivi,
          ),
        ),
        null => e,
      },
  ];

  static FicheEleveSeance _completer(
    FicheEleveSeance base,
    String? profilId,
    SuiviClasseSalle? suivi,
  ) => suivi == null
      ? base
      : ficheAvecSuivi(base, profilId: profilId, suivi: suivi);

  /// Les trois lectures du suivi de la Classe de la seance (deja branchees
  /// pour la fiche de la classe et le cahier), ou `null` quand la salle ne
  /// connait pas sa Classe.
  SuiviClasseSalle? _suiviClasse(WidgetRef ref) {
    final String? groupe = widget.groupeId;
    if (groupe == null) return null;
    return (
      etapes: ref.watch(etapesElevesClasseProvider(groupe)),
      observations: ref.watch(observationsClasseProvider(groupe)),
      // La page de la Classe est celle de `pageClasseProvider` ; l'etat d'echec
      // du serveur ne se dit que si aucune page n'est connue.
      pageClasse: switch (ref.watch(
        pageClasseProvider((
          groupeId: groupe,
          seanceId: widget.seanceId,
          suivreDirect: true,
        )),
      )) {
        final int page => AsyncData<int?>(page),
        null => ref.watch(pageRepriseClasseProvider(groupe)),
      },
    );
  }

  /// Le rappel discret depuis le panneau Eleves ; l'echec se dit sous son
  /// titre, la reussite ne dit rien (spec section 10.2).
  /// N3, S2 : demarre la pause programmee, ou la termine si elle est en
  /// cours. Le serveur horodate ; on relit son etat dans tous les cas.
  Future<void> _basculerPause(PauseSeance pause) =>
      _unALaFois('pause', () => _basculerPauseUneFois(pause));

  Future<void> _basculerPauseUneFois(PauseSeance pause) async {
    final PortPauseSeance port = ref.read(portPauseSeanceProvider);
    final String cle = const Uuid().v4();
    String? echec;
    setState(() => _echecPause = null);
    try {
      if (pause.statut == StatutPause.enCours) {
        await port
            .terminer(seanceId: widget.seanceId, cleIdempotence: cle)
            .timeout(AppDelais.requeteMax);
      } else {
        await port
            .demarrer(seanceId: widget.seanceId, cleIdempotence: cle)
            .timeout(AppDelais.requeteMax);
      }
    } on Object {
      // Non confirme : la phrase le dit, et l'etat relu ci-dessous dit ce
      // que le serveur sait.
      echec = t.salle.seance.pause.echec;
    }
    if (!mounted) return;
    setState(() => _echecPause = echec);
    ref.invalidate(pauseSeanceProvider(widget.seanceId));
  }

  Future<void> _rappeler(EleveSeance eleve) async {
    final String? id = eleve.id;
    if (id == null) return;
    final String? echec = await rappelerDiscretement(
      ref.read(portRappelDiscretProvider),
      sessionId: widget.seanceId,
      academyId: id,
    );
    if (!mounted) return;
    setState(() => _echecRappel = echec);
    _retourAppel(eleve.prenom, echec);
  }

  /// « Appeler » rend toujours un retour a qui conduit la seance. Parti :
  /// l'eleve a recu un son et un message. Pas parti : la raison et quoi faire.
  void _retourAppel(String prenom, String? echec) {
    if (echec == null) {
      // L'appel parti se dit dans la barre, en bref, et laisse une marque
      // courte.
      final String titre = t.salle.gestes.appelEnvoyeTitre(prenom: prenom);
      final PiloteDynamique? dynamique = _seance?.dynamique;
      dynamique?.annoncer(
        AlerteChrono(
          id: 'appel-envoye-${dynamique.numero}',
          groupe: 'appel-envoye',
          titre: titre,
          detail: t.salle.gestes.appelEnvoye,
          duree: AppMouvement.alerteChronoBreve,
          trace: MarqueChrono.evenement(libelle: titre),
          cleTrace: 'appel-envoye',
          dureeTrace: AppMouvement.marqueAppelEnvoye,
        ),
      );
      return;
    }
    _annoncer(
      AnnonceGeste(
        cle: const ValueKey<String>('appel-echec'),
        titre: t.salle.gestes.appelEchecTitre(prenom: prenom),
        message: echec,
        ton: TonEtat.alerte,
      ),
    );
  }

  /// « Appeler » depuis le menu d'un cadre de la grille.
  Future<void> _appelerParticipant(ParticipantSalle p) async {
    final String? matricule = _matriculeDe(p.identite);
    if (matricule == null) {
      _retourAppel(
        p.nom,
        t.salle.gestes.appelEchec(quePrenom: queDevant(p.nom)),
      );
      return;
    }
    final String? echec = await rappelerDiscretement(
      ref.read(portRappelDiscretProvider),
      sessionId: widget.seanceId,
      academyId: matricule,
    );
    if (mounted) _retourAppel(p.nom, echec);
  }

  /// La page retenue pour la Classe : celle de cet appareil d'abord, sinon
  /// celle du serveur.
  ///
  /// Une seule lecture, [pageClasseProvider] ; [ecoute] vrai depuis une
  /// construction (abonnement), faux depuis un geste.
  int? _pageRetenue({bool ecoute = false}) {
    final CleClasse cle = (
      groupeId: widget.groupeId,
      seanceId: widget.seanceId,
      suivreDirect: true,
    );
    return ecoute
        ? ref.watch(pageClasseProvider(cle))
        : ref.read(pageClasseProvider(cle));
  }

  /// Le Coran dans la Bibliotheque de la salle. L16 : la couverture (ou
  /// « Ouvrir » du dernier document) ouvre le Coran pour l'enseignant seul, a
  /// la page que la classe voit, sinon a la page ou elle s'est arretee, sinon
  /// au choix de la sourate et du verset. [pageClasse] : la page du Coran que
  /// la classe voit, ou `null`.
  SupportBibliotheque _coranDeLaBibliotheque(
    int? pageClasse, {
    String? reserve,
    VoidCallback? onAllerA,
  }) {
    final int? retenue = _pageRetenue(ecoute: true);
    final int? arret = pageClasse ?? retenue;
    return SupportBibliotheque(
      id: 'coran',
      // Partage veut dire que la classe voit une page du Coran.
      partage: pageClasse != null,
      reserve: reserve,
      onAllerA: onAllerA,
      titre: t.salle.supports.coran,
      detail: retenue == null
          ? t.salle.etagere.jamaisOuvert
          // La page retenue au serveur se dit « On reprend page N », pour le
          // titulaire comme pour le remplacant qui entre dans la salle.
          : t.cahierC1.onReprendPage(page: retenue),
      couverture: const CouvertureRessource.coran(),
      pageArret: arret,
      // Dans l'etagere, toucher la couverture ouvre ET partage, une seule
      // action (pas d'apercu a part).
      onOuvrir: arret == null
          ? () => unawaited(_ouvrirCoranPourSoi(partager: true))
          : () => _ouvrirEtPartager(_contenuCoran(arret)),
    );
  }

  /// Ouvre [contenu] au centre et le partage aussitot a la classe (le droit
  /// reste celui du jeton : [_partagerLue]).
  void _ouvrirEtPartager(ContenuPresente contenu) {
    _ouvrirPourSoi(contenu);
    unawaited(_partagerLue(contenu));
  }

  /// Une page du Coran, pour l'enseignant seul (rien ne part).
  ContenuPresente _contenuCoran(int page) => ContenuPresente(
    page: page,
    sourate: 0,
    verset: 0,
    presentePar: ref.read(sessionProvider).profileId ?? '',
    emisLe: DateTime.now(),
  );

  /// La meme adresse que [contenu], a la page [page].
  ContenuPresente _contenuALaPage(ContenuPresente contenu, int page) =>
      contenu.estCoran
      ? _contenuCoran(page)
      : ContenuPresente.deSupport(
          support: contenu.support,
          version: contenu.version,
          page: page,
          total: contenu.total ?? page,
          presentePar: ref.read(sessionProvider).profileId ?? '',
          emisLe: DateTime.now(),
        );

  /// Le document s'ouvre au centre pour l'enseignant seul ; la classe garde ce
  /// qu'elle voit. Au telephone, le tiroir se referme.
  void _ouvrirPourSoi(ContenuPresente contenu) => setState(() {
    _lecture = contenu;
    _scenePremierPlan = null;
    _envoiPartage = false;
    _echecPartage = false;
    _cachePartage = false;
    if (_panneau == PanneauOuvert.commandes) _panneau = PanneauOuvert.aucun;
  });

  /// Le choix de la sourate et du verset, puis leur page, pour l'enseignant
  /// seul.
  Future<void> _ouvrirCoranPourSoi({bool partager = false}) async {
    final ({int sourate, int verset})? choix = await choisirVersetCoran(
      context,
    );
    if (choix == null || !mounted) return;
    final int? page = await _pageDuChoix(choix);
    if (page == null || !mounted) return;
    if (partager) {
      _ouvrirEtPartager(_contenuCoran(page));
      return;
    }
    _ouvrirPourSoi(_contenuCoran(page));
  }

  /// La page de l'endroit choisi ; illisible, un avis le dit et rien ne bouge.
  Future<int?> _pageDuChoix(({int sourate, int verset}) choix) async {
    int? page;
    try {
      page = await ref.read(pageDuVersetProvider(choix).future);
    } on Object {
      page = null;
    }
    if (page == null && mounted) {
      ref
          .read(avisEphemereProvider.notifier)
          .echec(t.tc.coran.navigation.endroitIllisible);
    }
    return page;
  }

  Future<void> _allerDansLeCoran(
    ContenuPresente lue,
    ContenuPresente? classe,
    SupportDeSalle? support,
  ) async {
    final ({int sourate, int verset})? choix = await choisirVersetCoran(
      context,
      pageEnCours: lue.page,
    );
    if (choix == null || !mounted) return;
    final int? page = await _pageDuChoix(choix);
    if (page == null || page == lue.page || !mounted) return;
    await _tournerLue(lue, classe, support, page);
  }

  /// L'etat du partage du document [lue] que l'enseignant regarde, face a ce
  /// que la classe voit ([classe]) ; `null` sans document.
  PartageSupport? _partageDe(
    ContenuPresente? lue,
    ContenuPresente? classe, {
    required bool peutPresenter,
  }) {
    if (lue == null) return null;
    final bool connu =
        lue.estCoran ||
        supportDeSalleDe(lue, ref.read(supportsDeSalleProvider)) != null;
    final bool partageable = peutPresenter && connu;
    final bool memeDocument = classe != null && classe.support == lue.support;
    final bool doute = memeDocument && _sansReponse.containsKey(_cleDe(classe));
    return PartageSupport(
      etat: etatPartage(
        supportMoi: lue.support,
        pageMoi: lue.page,
        supportClasse: classe?.support,
        pageClasse: classe?.page,
        partageable: partageable,
        envoi: _envoiPartage,
        enRoute: _memePage(lue, _classeVa),
        echec: _echecPartage || doute,
        cache: _cachePartage,
      ),
      pageMoi: lue.page,
      pageClasse: memeDocument ? classe.page : null,
      onPartager: partageable ? () => unawaited(_partagerLue(lue)) : null,
      onCacher: partageable ? () => unawaited(_cacherLue(lue)) : null,
      onRevenirClasse: memeDocument
          ? () => setState(() => _lecture = null)
          : null,
    );
  }

  /// « Partager », « Montrer », « Amener la classe ici », « Reessayer » : la
  /// classe recoit la page que l'enseignant regarde. Action instantanee :
  /// l'etat le dit tout de suite ; sans confirmation dans le delai, « Reessayer
  /// ».
  Future<void> _partagerLue(ContenuPresente lue) async {
    // Un second appui sur la meme page ne part pas (l'etat « Envoi en cours »
    // est deja a l'ecran) ; une autre taille, elle, prend sa place.
    if (_envoiPartage && _memePage(lue, _classeVa)) return;
    final bool Function() encore = _demander();
    // La classe va voir la page : le tableau se range, pour elle aussi.
    if (_tableau) {
      _tableau = false;
      _synchro?.diffuserTableau(ouvert: false);
    }
    final _TourDeClasse partage = (
      vers: lue,
      support: supportDeSalleDe(lue, ref.read(supportsDeSalleProvider)),
    );
    setState(() {
      _lecture ??= lue;
      _tourEnVol = partage;
      _envoiPartage = true;
      _echecPartage = false;
      _cachePartage = false;
      _scenePremierPlan = null;
    });
    final bool envoye = await _envoyerTour(partage, encore);
    if (!encore()) return;
    if (!envoye) {
      // Dite « pas partie », la page ne part plus apres coup.
      _demander();
      setState(() => _echecPartage = true);
      // L'etat « Reessayer » reste sur l'objet ; l'avis en haut dit pourquoi,
      // une fois (regle 4).
      _gesteNonConfirme(
        'partage-echec',
        t.salle.gestes.partageEchecTitre,
        t.salle.gestes.partageEchec,
      );
      return;
    }
    final _TourDeClasse? suivant = _tourSuivant;
    setState(() {
      _tourEnVol = null;
      _envoiPartage = false;
    });
    // La page tournee pendant l'envoi part ensuite.
    if (suivant != null) await _tournerLaClasse(suivant.vers, suivant.support);
  }

  /// « Cacher » : la classe ne voit plus la page ; l'enseignant la garde
  /// ouverte, et « Montrer » la rend a la classe.
  Future<void> _cacherLue(ContenuPresente lue) async {
    if (_envoiPartage) return;
    final bool Function() encore = _demander();
    setState(() {
      _lecture ??= lue;
      _envoiPartage = true;
      _echecPartage = false;
    });
    bool cachee = false;
    try {
      await ref
          .read(presentateurCoranProvider)
          .fermer()
          .timeout(AppDelais.requeteMax);
      cachee = true;
    } on Object {
      cachee = false;
    }
    if (!encore()) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final bool reussi = cachee;
    setState(() {
      _envoiPartage = false;
      _cachePartage = reussi;
    });
    if (!reussi) {
      _gesteNonConfirme(
        'cacher-echec',
        t.salle.gestes.cacherEchecTitre,
        t.salle.gestes.cacherEchec,
      );
    }
  }

  /// Fermer le document que l'enseignant regarde. Si la classe le voit, le
  /// partage s'arrete pour toute la classe, apres confirmation.
  Future<void> _fermerDocument(
    ContenuPresente lue,
    ContenuPresente? classe,
  ) async {
    if (classe != null && classe.support == lue.support) {
      final bool accepte = await ConfirmDestructive.demander(
        context,
        question: t.salle.partage.fermerTitre,
        consequence: t.salle.partage.fermerDetail,
        libelleConfirmer: t.salle.partage.fermerConfirmer,
      );
      if (!accepte || !mounted) return;
      // Elle part deja. Un partage encore en route, lui, lui cede la place.
      if (_fermeture) return;
      // Le partage s'arrete par le serveur ; tant qu'il n'a pas repondu, l'etat
      // « Envoi en cours » est a l'ecran, un second appui ne part pas, et un
      // refus laisse le document ouvert avec sa phrase.
      final bool Function() encore = _demander();
      setState(() {
        _fermeture = true;
        _envoiPartage = true;
        _echecPartage = false;
      });
      try {
        await ref
            .read(presentateurCoranProvider)
            .fermer()
            .timeout(AppDelais.requeteMax);
      } on Object {
        if (!encore()) return;
        setState(() => _fermeture = _envoiPartage = false);
        _gesteNonConfirme(
          'fermer-echec',
          t.salle.gestes.fermerEchecTitre,
          t.salle.gestes.fermerEchec,
        );
        return;
      }
      if (!encore()) return;
    }
    if (!mounted) return;
    // Sa page encore en route ne part plus.
    if (_classeVa?.support == lue.support) _demander();
    setState(() {
      _lecture = null;
      _fermeture = _envoiPartage = false;
      _echecPartage = false;
      _cachePartage = false;
    });
  }

  /// Tourner la page du document que l'enseignant regarde. Quand la classe voit
  /// la meme page, elle tourne pour toute la classe (D9) ; sinon pour
  /// l'enseignant seul (l'ecart se dit dans la capsule).
  Future<void> _tournerLue(
    ContenuPresente lue,
    ContenuPresente? classe,
    SupportDeSalle? support,
    int numero,
  ) async {
    // La page de l'enseignant est locale et se voit tout de suite.
    if (_lecture case final ContenuPresente privee) {
      final ContenuPresente? la = _classeVa ?? classe;
      final bool suit =
          la != null &&
          la.support == privee.support &&
          la.page == privee.page &&
          !_cachePartage;
      setState(() => _lecture = _contenuALaPage(privee, numero));
      if (!suit) return;
    }
    await _tournerLaClasse(_contenuALaPage(_lecture ?? lue, numero), support);
  }

  /// Le rang de la derniere demande de l'enseignant pour la classe.
  int _demande = 0;

  /// Partager, cacher, fermer : une demande prend la place de la precedente et
  /// des tours de page qui la suivaient. Rend « elle est encore la derniere ? » :
  /// sinon, une page du Coran lue trop tard ne part plus, et la reponse qui
  /// arrive ne touche plus l'ecran.
  bool Function() _demander() {
    _tourEnVol = null;
    _tourSuivant = null;
    _envoiPartage = false;
    _fermeture = false;
    _demande++;
    return _encore();
  }

  bool Function() _encore() {
    final int demande = _demande;
    return () => mounted && demande == _demande;
  }

  /// Les pages parties a la classe, chacune avec son dernier envoi, qu'aucune
  /// reponse n'a confirme : jamais dites « La classe voit la page 7 ».
  final Map<_ClePage, Object> _sansReponse = <_ClePage, Object>{};

  /// La page qui part a la classe (un partage, puis ses tours), et celle
  /// demandee pendant ce temps.
  _TourDeClasse? _tourEnVol;
  _TourDeClasse? _tourSuivant;

  /// La page ou va la classe pendant qu'un envoi part ; `null` : aucun ne part.
  ContenuPresente? get _classeVa => (_tourSuivant ?? _tourEnVol)?.vers;

  /// Un seul envoi a la fois : deux tours qui se croisent feraient reculer la
  /// classe. Mais un tour demande pendant qu'un autre part ne se perd pas : le
  /// dernier part ensuite, et l'eleve arrive sur la bonne page. La meme page du
  /// meme document ne part pas deux fois.
  Future<void> _tournerLaClasse(
    ContenuPresente vers,
    SupportDeSalle? support,
  ) async {
    final _TourDeClasse tour = (vers: vers, support: support);
    if (_tourEnVol case final _TourDeClasse enVol) {
      final bool ailleurs = !_memePage(vers, enVol.vers);
      setState(() {
        _tourSuivant = ailleurs ? tour : null;
        // L'enseignant, lui, voit tout de suite la page qu'il demande.
        if (ailleurs) _lecture ??= vers;
      });
      return;
    }
    final bool Function() encore = _encore();
    for (_TourDeClasse? x = tour; x != null; x = _tourSuivant) {
      final _TourDeClasse cours = x;
      setState(() {
        _tourEnVol = cours;
        _tourSuivant = null;
      });
      final bool envoye = await _envoyerTour(cours, encore);
      if (!encore()) return;
      if (!envoye) return _tourSansSuite(cours.vers);
      setState(() {
        _tourEnVol = null;
        _echecPartage = false;
      });
    }
  }

  /// Le tour vers [vers] est refuse, ou sans reponse : il ne part plus apres
  /// coup, et une phrase le dit en haut de l'ecran. La page de l'enseignant
  /// revient avec celle de la classe, sauf s'il lit un autre document.
  void _tourSansSuite(ContenuPresente vers) {
    _demander();
    setState(() {
      if (_lecture?.support == vers.support) _lecture = null;
    });
    _gesteNonConfirme(
      'page-echec',
      t.salle.gestes.pageEchecTitre,
      t.salle.gestes.pageEchec,
    );
  }

  /// La page [support] rendue par le lecteur de son support
  /// ([SallePage.pageDuSupport]).
  static Widget _pageDuSupport(
    BuildContext context,
    List<SupportDeSalle> connus,
    SupportPageFixe support,
  ) => SallePage.pageDuSupport(context, connus, support);

  /// La page retenue du support [id] pour la Classe : celle de cet appareil
  /// d'abord, sinon celle du serveur.
  PageRetenue? _retenueDe(String id) {
    final String? groupe = widget.groupeId;
    return (groupe == null
            ? null
            : ref.read(memoireRepriseSupportProvider).lire(groupe, id)) ??
        ref.read(pagesRepriseSupportsProvider(widget.seanceId)).value?[id];
  }

  /// La derniere page a retenir : une page d'avant, dont le livre arrive plus
  /// tard, ne la remplace pas.
  int _rangRetenu = 0;

  /// Retient la page montree a la Classe [groupe]. D'un livre de classe, elle
  /// retient aussi l'endroit : ses pages changent quand il est corrige.
  Future<void> _retenirPage(
    String? groupe,
    SupportDeSalle ouvert,
    int page,
  ) async {
    final MemoireRepriseSupport memoire = ref.read(
      memoireRepriseSupportProvider,
    );
    final int rang = ++_rangRetenu;
    final String version = ouvert is SupportLivreClasse
        ? await ouvert.versionRetenue(
            page,
            (String fichier) => ref.read(livreLuProvider(fichier).future),
          )
        : ouvert.version;
    if (rang != _rangRetenu) return;
    memoire.ecrire(
      groupe,
      support: ouvert.id,
      version: version,
      page: page,
      pages: ouvert.pages,
      sessionId: widget.seanceId,
    );
  }

  /// La page ou rouvrir [support], et si la Classe s'y etait bien arretee. Un
  /// livre dont la taille ou les pages ont change depuis se rouvre au meme
  /// endroit, pas au meme numero ; tant que cet endroit n'est pas trouve, ou si
  /// son fichier n'arrive pas, il s'ouvre a son debut, et l'etagere le dit. Un
  /// livre dessine a les memes pages dans tout reglage.
  ({int page, bool connue})? _pageRetenueDe(SupportDeSalle support) {
    final PageRetenue? retenue = _retenueDe(support.id);
    if (retenue == null) return null;
    if (support is SupportLivreClasse && !support.memesPages(retenue.version)) {
      final int? page =
          support.pageRetenue(retenue.version, retenue.page) ??
          ref
              .watch(
                pageRetenueLivreProvider((
                  livre: support.livre,
                  version: retenue.version,
                  page: retenue.page,
                  reglage: support.reglage,
                )),
              )
              .value;
      return (page: page ?? support.borner(1), connue: page != null);
    }
    return retenue.page > support.pages
        ? null
        : (page: retenue.page, connue: true);
  }

  /// La cle du reglage des livres : la Classe, sinon la seance.
  String get _cleReglage => widget.groupeId ?? widget.seanceId;

  /// Les livres de classe que le serveur ouvre a l'enseignant, chacun comme il
  /// s'ouvre dans cette Classe ; [montre] est celui qui est ouvert.
  List<SupportDeSalle> _livresDeLaClasse(SupportDeSalle? montre) {
    final List<LivreClasse> livres =
        ref.watch(livresOuvertsProvider).value ?? const <LivreClasse>[];
    if (livres.isEmpty) return const <SupportDeSalle>[];
    final ReglageLivre? choisi = ref
        .watch(reglageDeClasseProvider(_cleReglage))
        .value;
    final ReglageLivre depart = _reglageDeDepart();
    return <SupportDeSalle>[
      for (final LivreClasse livre in livres)
        SupportLivreClasse(
          livre,
          reglageDuLivre(
            livre,
            montre: montre,
            choisi: choisi,
            derniere: _retenueDe(livre.ressourceId)?.version,
            depart: depart,
          ),
        ),
    ];
  }

  /// Le premier reglage d'une Classe : son age et son genre, lus dans les
  /// Classes de l'enseignant, sinon dans sa seance.
  ReglageLivre _reglageDeDepart() {
    for (final GroupeEnseignant g
        in ref.watch(groupesEnseignantProvider).value ??
            const <GroupeEnseignant>[]) {
      if (g.id == widget.groupeId) {
        return reglageDeLaClasse(type: g.type, genre: g.genre);
      }
    }
    for (final SeanceEnseignant s
        in ref.watch(seancesEnseignantProvider).value ??
            const <SeanceEnseignant>[]) {
      if (s.id == widget.seanceId) {
        return reglageDeLaClasse(type: s.typePublic, genre: s.groupeGenre);
      }
    }
    return reglageDeLaClasse();
  }

  /// « Aller a » dans le livre ouvert : sa table. La page choisie suit la regle
  /// de « Page suivante ».
  Future<void> _allerDansLeLivre(
    ContenuPresente lue,
    ContenuPresente? classe,
    SupportLivreClasse ouvert,
  ) => FeuilleAllerALivre.ouvrir(
    context,
    livre: ouvert.livre,
    reglage: ouvert.reglage,
    pageEnCours: lue.page,
    onChoisir: (int page) {
      if (page != lue.page) unawaited(_tournerLue(lue, classe, ouvert, page));
    },
  );

  /// La taille des mots du livre ouvert, et ses dessins. Chaque choix se voit
  /// tout de suite derriere la feuille.
  Future<void> _ouvrirReglagesLivre(SupportLivreClasse ouvert) =>
      FeuilleReglagesLivre.ouvrir(
        context,
        livre: ouvert.livre,
        reglage: ouvert.reglage,
        onChange: (ReglageLivre r) => _reglerLivre(ouvert.livre, r),
      );

  /// Le dernier reglage touche, pas encore a l'ecran ; `null` sinon.
  ReglageLivre? _reglageVoulu;

  /// Le changement en route.
  Future<ReglageLivre>? _reglageEnRoute;

  static const String _tailleEchec = 'taille-echec';

  /// Le choix de l'enseignant vaut pour cette Classe, tout de suite et la
  /// prochaine fois. Le livre garde le meme endroit ; si la classe voit la meme
  /// page, elle suit. De deux choix rapproches, le dernier reste. Rend le
  /// reglage qui vaut ensuite : celui d'avant quand ces pages n'arrivent pas.
  Future<ReglageLivre> _reglerLivre(LivreClasse livre, ReglageLivre reglage) {
    _reglageVoulu = reglage;
    return _reglageEnRoute ??= _suivreLeChoix(livre)
        .whenComplete(() => _reglageEnRoute = null);
  }

  Future<ReglageLivre> _suivreLeChoix(LivreClasse livre) async {
    ReglageLivre vers, ici;
    do {
      vers = _reglageVoulu!;
      _reglageVoulu = null;
      ici = await _appliquerReglage(livre, vers);
    } while (mounted && _reglageVoulu != null);
    if (mounted && ici != vers) {
      _gesteNonConfirme(
        _tailleEchec,
        t.salle.gestes.tailleEchecTitre,
        t.salle.gestes.tailleEchec,
      );
    }
    return ici;
  }

  Future<ReglageLivre> _appliquerReglage(
    LivreClasse livre,
    ReglageLivre vers,
  ) async {
    ContenuPresente? classe() => ref.read(contenuPresenteProvider).value;
    Future<LivreLu> lire(String fichier) {
      // Un fichier qui n'etait pas arrive se redemande.
      if (ref.read(livreLuProvider(fichier)).hasError) {
        ref.invalidate(livreLuProvider(fichier));
      }
      return ref.read(livreLuProvider(fichier).future);
    }

    final SupportLivreClasse nouveau = SupportLivreClasse(livre, vers);
    final List<SupportDeSalle> connus = ref.read(supportsDeSalleProvider);
    ContenuPresente? lue;
    int page;
    // Une page tournee pendant l'attente : on repart d'elle.
    do {
      lue = _lecture ?? classe();
      final SupportDeSalle? ouvert = lue == null
          ? null
          : supportDeSalleDe(lue, connus);
      if (lue == null ||
          ouvert is! SupportLivreClasse ||
          ouvert.livre != livre ||
          ouvert.version == nouveau.version) {
        _retenirReglage(vers);
        return vers;
      }
      try {
        page = await pageAuMemeEndroit(
          livre,
          de: ouvert.reglage,
          vers: vers,
          page: lue.page,
          lire: lire,
        );
        // La page est la avant de prendre la place de l'autre.
        await lire(vers.plan(livre).voletDe(page).fichier);
      } on Object catch (erreur) {
        journalDev('taille pas arrivee : $erreur');
        return ouvert.reglage;
      }
      if (!mounted) return vers;
    } while (!_memePage(lue, _lecture ?? classe()));
    _retenirReglage(vers);
    final ContenuPresente? voit = _classeVa ?? classe();
    final bool suit =
        voit != null &&
        voit.support == lue.support &&
        voit.page == lue.page &&
        !_cachePartage;
    final ContenuPresente la = nouveau.contenu(
      numero: page,
      presentePar: ref.read(sessionProvider).profileId ?? '',
      emisLe: DateTime.now(),
    );
    setState(() {
      _lecture = la;
      // L'avis d'un essai d'avant ne dit plus vrai.
      if (_annonce?.cle == const ValueKey<String>(_tailleEchec)) {
        _annonce = null;
      }
    });
    if (suit) await _partagerLue(la);
    return vers;
  }

  /// Vrai quand [a] et [b] montrent la meme page du meme document.
  static bool _memePage(ContenuPresente a, ContenuPresente? b) =>
      b != null && _cleDe(a) == _cleDe(b);

  static _ClePage _cleDe(ContenuPresente c) => (c.support, c.version, c.page);

  void _retenirReglage(ReglageLivre reglage) =>
      ref.read(reglageDeClasseProvider(_cleReglage).notifier).choisir(reglage);

  /// Un support de la salle sur l'etagere, avec le meme mecanisme que le Coran.
  /// La couverture l'ouvre pour l'enseignant seul, a la page que la classe voit
  /// ([partage]), sinon a la page retenue, sinon a la premiere.
  SupportBibliotheque _supportDeLaBibliotheque(
    SupportDeSalle support, {
    required int? partage,
    String? reserve,
    VoidCallback? onAllerA,
  }) {
    final ({int page, bool connue})? retenue = _pageRetenueDe(support);
    final int? arret = partage ?? retenue?.page;
    // Le serveur ne sait pas encore retenir la page de ce support (migration
    // non installee) : une phrase le dit, jamais une erreur.
    final bool nonRetenue = ref.watch(repriseSupportNonRetenueProvider);
    return SupportBibliotheque(
      id: support.id,
      partage: partage != null,
      reserve: reserve,
      onAllerA: onAllerA,
      titre: support.titre,
      detail: support.detail ?? t.salle.etagere.jamaisOuvert,
      note: nonRetenue ? t.salle.support.repriseNonRetenue : null,
      couverture: support.couverture,
      aValider: support.aValider,
      repere: support.repere,
      pageArret: arret,
      auDebut: partage == null && !(retenue?.connue ?? true),
      // Ouvrir et partager, une seule action.
      onOuvrir: () => _ouvrirEtPartager(
        support.contenu(
          numero: arret ?? 1,
          presentePar: ref.read(sessionProvider).profileId ?? '',
          emisLe: DateTime.now(),
        ),
      ),
    );
  }

  /// Partage la page [numero] de [support] a la classe. Le droit reste celui du
  /// jeton : sans `can_publish_data`, le moteur refuse en silence et rien ne
  /// part.
  Future<void> _partagerSupport(SupportDeSalle support, int numero) async {
    setState(() => _scenePremierPlan = null);
    await ref
        .read(moteurSalleProvider)
        .presenterContenu(
          support.contenu(
            numero: numero,
            presentePar: ref.read(sessionProvider).profileId ?? '',
            emisLe: DateTime.now(),
          ),
        );
  }

  /// Envoie [tour] a la classe, quel que soit le support. Le Coran passe par son
  /// presentateur (il situe sourate et verset). Faux : refuse, ou sans reponse.
  Future<bool> _envoyerTour(_TourDeClasse tour, bool Function() encore) async {
    final ContenuPresente vers = tour.vers;
    final _ClePage cle = _cleDe(vers);
    final Object envoi = _sansReponse[cle] = Object();
    try {
      if (vers.estCoran) {
        final SortPresentation sort = await ref
            .read(presentateurCoranProvider)
            .presenterPage(vers.page, encore: encore)
            .timeout(AppDelais.requeteMax);
        if (sort != SortPresentation.envoye) return false;
      } else if (tour.support case final SupportDeSalle support) {
        await _partagerSupport(
          support,
          vers.page,
        ).timeout(AppDelais.requeteMax);
      } else {
        return false;
      }
    } on Object {
      return false;
    }
    if (mounted && identical(_sansReponse[cle], envoi)) {
      setState(() => _sansReponse.remove(cle));
    }
    return true;
  }

  /// La bibliotheque du Coran, puis la page presentee a la classe ; la scene
  /// cede la place a la page. Lot salle 2 : la Bibliotheque montre le choix des
  /// supports (aujourd'hui le Coran seul) au lieu d'ouvrir le Coran d'office.
  /// Le Coran reprend a la derniere page presentee dans la classe, sinon le
  /// choix de la sourate et du verset.
  Future<void> _choisirSupport() async {
    final bool coran =
        await AppBottomSheet.ouvrir<bool>(
          context,
          // Plan de composition du 26/10/2026 : « Bibliotheque » partout,
          // et aucune promesse de supports a venir.
          titre: t.tc.bibliotheque.titre,
          constructeur: (BuildContext feuille) => CarteLignes(
            lignes: <Widget>[
              SettingRow(
                key: SallePage.supportCoranKey,
                icon: AppIcons.coran,
                title: t.salle.supports.coran,
                description: t.salle.supports.coranDetail,
                lien: true,
                onPress: () => Navigator.of(feuille).pop(true),
              ),
            ],
          ),
        ) ??
        false;
    if (!coran || !mounted) return;
    // Le Coran s'ouvre pour l'enseignant seul ; « Partager » est accroche au
    // document.
    final int? retenue = _pageRetenue();
    if (retenue == null) return _ouvrirCoranPourSoi();
    _ouvrirPourSoi(_contenuCoran(retenue));
  }

  void _basculerPanneau(PanneauOuvert cible) => setState(() {
    _panneau = _panneau == cible ? PanneauOuvert.aucun : cible;
    if (_panneau == PanneauOuvert.commandes) _contexte = ContexteOuvert.aucun;
  });

  @override
  Widget build(BuildContext context) {
    // La salle se redessine quand le fuseau du profil arrive ; chaque heure
    // (fin de seance, refus) est formee au dessin par `DepuisSalle.heure`, a
    // partir d'un instant garde.
    ref.watch(monHorlogeProvider);
    // Le garde (connexion video) a fait sortir cet appareil proprement ; la
    // page le dit : « Vous continuez sur l'autre appareil ».
    ref.listen<String?>(gardePassageProvider.select((e) => e.cedeSeance), (
      String? _,
      String? seance,
    ) {
      if (seance == widget.seanceId && mounted) {
        setState(() => _impasse = CauseImpasse.cedeAutreAppareil);
        ref.read(gardePassageProvider.notifier).acquitterCession();
      }
    });
    return _dessiner(context);
  }

  Widget _dessiner(BuildContext context) =>
      // Selection du texte : la salle en entier est hors de la selection,
      // l'appui long y a un role.
      TexteProtege(
        // Le retour du telephone quand la salle est la seule page de la pile
        // (entree par `go`) fermerait l'application et couperait l'appel ; il
        // reduit la salle a la place. Le retour du navigateur, lui, change
        // d'adresse sans passer ici : la page se demonte et l'appel confie
        // continue.
        child: PopScope<Object?>(
          canPop: !_tenu || (GoRouter.maybeOf(context)?.canPop() ?? true),
          onPopInvokedWithResult: (bool fait, Object? _) {
            if (!fait && _tenu) _quitterLEcran();
          },
          // Le passage d'une etape a l'autre (l'arche passe la main, la
          // sortie), sans jamais retarder l'ecran. Le battement qui garde la
          // place, le dialogue du premier appareil et l'attente du second.
          child: PasserelleSecondAppareil(
            child: PassageSalle(
              etape: _etape(),
              arrivee: _depuisIle
                  ? FaconPassage.depuisIle
                  : FaconPassage.aucune,
              choisir: _passage,
              child: SalleDeLaDirection(
                seanceId: widget.seanceId,
                visible:
                    widget.groupeId != null && _etape() == _EtapeSalle.salle,
                // La direction readmet aussi un eleve sorti ; quand elle tient
                // le cours, le panneau des eleves le montre deja.
                sortis:
                    (_acces?.capacites.peutIntervenir ?? false) &&
                        !(_acces?.capacites.peutModerer ?? false)
                    ? _ElevesSortis(
                        sortis: (
                          lecture: ref.watch(
                            elevesSortisProvider(widget.seanceId),
                          ),
                          onReadmettre: (EleveSorti e) =>
                              unawaited(_readmettre(e)),
                          onRelire: () => ref.invalidate(
                            elevesSortisProvider(widget.seanceId),
                          ),
                        ),
                      )
                    : null,
                onPlaceChangee: ({required bool tient}) =>
                    unawaited(_changerDePlace(tient: tient)),
                child: _finDeSeance(_construireSalle(context)),
              ),
            ),
          ),
        ),
      );

  /// FERMETURE-15 (directeur, 03/12/2026) : la cloche a la fin prevue, puis
  /// l'avertissement et le compte a rebours, sur l'heure de la coupure servie
  /// par le serveur (`fin_seance_salle.dart`). Rien hors de la salle.
  ///
  /// Revue du pilote du 04/12/2026 : la fin et la coupure viennent de la
  /// reponse du serveur qui a ouvert la salle (point 2, jamais une valeur de
  /// repli) ; l'avertissement et le grand compte a rebours vont a celui qui
  /// a la capacite d'animer, jamais au role (point 7) ; la coupure passee
  /// sans nouvelle du serveur, la salle se quitte d'elle-meme (point 4).
  Widget _finDeSeance(Widget salle) {
    final AccesSalle? acces = _acces;
    return CoucheFinSeance(
      seanceId: widget.seanceId,
      enseignant: acces?.capacites.peutModerer ?? false,
      actif: _etape() == _EtapeSalle.salle,
      fin: finDeSalle(
        acces: acces,
        bornes: _bornesLues(watch: true),
        depassementLu: _depassementLu(watch: true),
      ),
      surCoupure: () => unawaited(_coupureLocale()),
      pilote: _seance?.finSeance,
      child: salle,
    );
  }

  /// Le depassement regle par la direction pour cette Classe, tel que le
  /// serveur l'a servi (`horloge_classe`), ou `null` tant qu'il n'est pas lu.
  Duration? _depassementLu({required bool watch}) {
    final String? groupe = widget.groupeId;
    if (groupe == null) return null;
    return (watch
            ? ref.watch(horlogeClasseLueProvider(groupe))
            : ref.read(horlogeClasseLueProvider(groupe)))
        .value
        ?.graceApresFin;
  }

  /// Les bornes que les lectures de seances servent deja, sans la coupure
  /// servie a l'entree.
  BornesChrono? _bornesLues({required bool watch}) {
    final CleBornesSalle cle = (
      seanceId: widget.seanceId,
      groupeId: widget.groupeId,
      enseignant: RoleSalle.depuis(_acces?.role) == RoleSalle.enseignant,
    );
    return watch
        ? ref.watch(bornesSalleProvider(cle))
        : ref.read(bornesSalleProvider(cle));
  }

  /// Point 4 : l'heure de la coupure est passee et la salle est encore la
  /// (reseau coupe a la coupure, serveur muet). Le moteur la quitte sur cet
  /// appareil, et l'ecran de fin de chaque role prend la main (le cahier de
  /// transmission pour l'enseignant), meme sans reseau.
  Future<void> _coupureLocale() async {
    if (!mounted) return;
    if (_moteur case final FermetureParLeServeur fermeture) {
      // Revue finale du 04/12 (point 1) : le pilote de l'appel a deja fait
      // sortir le moteur ; la page ne fait que prendre son ecran de fin.
      if (!fermeture.salleFermee) {
        if (_etape() != _EtapeSalle.salle) return;
        await fermeture.fermerLocalement();
      }
    } else {
      await _moteur.quitter();
    }
    if (!mounted || _etape() == _EtapeSalle.fin) return;
    setState(() => _impasse = CauseImpasse.seanceTerminee);
    _seanceFermee();
  }

  /// L'etape de l'ecran, lue sur l'etat deja tenu.
  _EtapeSalle _etape() {
    if (_finEnseignant != null || _sortieEleve != null) return _EtapeSalle.fin;
    if (_enPreparation || _avantSalle != null) return _EtapeSalle.preparation;
    final PhaseSalle phase = VueSalle.depuis(
      materielPret: _materielPret,
      acces: _acces,
      etatMoteur: _etatMoteur,
      participants: _participants,
      qualite: _qualite,
      impasse: _impasse,
    ).phase;
    return switch (phase) {
      // L'attente de l'entree est le meme ecran que l'avant-salle (l'image et
      // le micro y restent) : une seule etape, aucun passage.
      PhaseSalle.materiel ||
      PhaseSalle.ouverture ||
      PhaseSalle.connexion => _EtapeSalle.preparation,
      PhaseSalle.refus => _EtapeSalle.refus,
      PhaseSalle.enSalle ||
      PhaseSalle.instable ||
      PhaseSalle.reconnexion ||
      PhaseSalle.retabli => _EtapeSalle.salle,
    };
  }

  /// Toute sortie (volontaire ou subie, impasse comprise) est un fondu court,
  /// jamais un moment de marque. L'entree n'a plus d'arche : l'attente passe a
  /// la salle sans voile.
  FaconPassage _passage(Object avant, Object apres) {
    if (avant == _EtapeSalle.salle &&
        (apres == _EtapeSalle.fin || apres == _EtapeSalle.refus)) {
      return FaconPassage.fondu;
    }
    return FaconPassage.aucune;
  }

  /// L'etape de l'entree que dit l'attente, ou `null` hors attente (la salle,
  /// une impasse).
  EtapeEntree? _etapeEntree() {
    if (_enPreparation || _avantSalle != null) return null;
    final PhaseSalle phase = VueSalle.depuis(
      materielPret: _materielPret,
      acces: _acces,
      etatMoteur: _etatMoteur,
      participants: _participants,
      qualite: _qualite,
      impasse: _impasse,
    ).phase;
    return switch (phase) {
      PhaseSalle.materiel => EtapeEntree.materiel,
      PhaseSalle.ouverture => EtapeEntree.ouverture,
      PhaseSalle.connexion => EtapeEntree.connexion,
      _ => null,
    };
  }

  /// L'ecran d'attente : l'avant-salle de T-20 a T-5 ([ouverture]), et
  /// l'entree en cours ([entree]). C'est UN seul ecran, au meme endroit de
  /// l'arbre : l'essai de la camera et du micro y reste ouvert d'un instant a
  /// l'autre. Le moteur n'ouvre ni camera ni micro en rejoignant (ils s'ouvrent
  /// au geste) : l'essai est rendu quand l'ecran s'en va.
  Widget _attenteSalle(
    SessionState session, {
    DateTime? ouverture,
    EtapeEntree? entree,
  }) {
    // Revue du pilote (04/12/2026, point 6) : l'essai de la camera et du micro
    // est offert a toute personne qui arrive en avant-salle (tuteur seul,
    // direction compris) ; il reste sur l'appareil. A l'entree, l'image et le
    // micro ne restent que pour qui parle : le serveur dit le reste.
    final bool parle =
        !_sansMicro &&
        (_suitLesCours(session) || session.role == AppRole.teacher);
    // Salle deja ouverte, l'essai est celui de qui parlera ; la visite muette
    // n'ouvre ni camera ni micro. Sur iOS, pendant l'entree, plus d'essai : la
    // camera et le micro sont rendus avant la connexion
    // (`AvantSalle._rejoindre`), et rien ne les rouvre tant qu'elle dure.
    final bool apercu = AvantSalle.rendreEssaiAvantEntree
        ? entree == null && (ouverture != AvantSalle.ouverteMaintenant || parle)
        : (entree == null && ouverture != AvantSalle.ouverteMaintenant) ||
              parle;
    final SeanceEnseignant? sienne = session.role == AppRole.teacher
        ? _maSeance()
        : null;
    return PageShell(
      defilante: false,
      actionsCoquille: false,
      // L'attente porte son propre message hors ligne.
      bandeauHorsLigne: const SizedBox.shrink(),
      child: AvantSalleAncree(
        key: const ValueKey<String>('salle-attente'),
        // Sans heure d'ouverture (entree en cours), la salle est ouverte.
        ouvertureUtc: ouverture ?? AvantSalle.ouverteMaintenant,
        testerMateriel: apercu,
        entree: entree,
        heureEnDoute: _heureEnDoute,
        // R-12 : le nom de la Classe, sous le titre de l'avant-salle.
        nomClasse: _nomClasse(
          ref,
          session.role == AppRole.teacher
              ? RoleSalle.enseignant
              : RoleSalle.eleve,
        ),
        suitLeCours: _suitLesCours(session),
        debutUtc: sienne?.debut.toUtc(),
        preparation: sienne == null || entree != null
            ? null
            : AvantDeRentrer(
                effectif: effectifLisible(sienne.nbParticipants),
                prevu: switch (sienne.groupeId) {
                  null => null,
                  final String g => switch (ref.watch(
                    preparationSeanceProvider(g),
                  )) {
                    null => null,
                    final PreparationSeance p => textePrevu(p),
                  },
                },
              ),
        onMicroChoisi: (String? micro) => _microChoisi = micro,
        // L'enseignant seulement : ses interrupteurs d'avant la classe sont son
        // geste.
        onReglages: session.role != AppRole.teacher
            ? null
            : (ReglagesEntree? r) {
                _reglagesEntree = r;
                _direEtatEntree = true;
              },
        onRejoindre: (ChoixCamera? camera) {
          _cameraChoisie = camera;
          setState(() {
            _avantSalle = null;
          });
          unawaited(_entrer());
        },
        onRetour: _rentrer,
        // Le billet le dit (Accueil de l'eleve, standard et Accessibilite ;
        // tuteur pour son enfant) ; a defaut, l'age lu sur le serveur, celui
        // que la salle lit deja, ou l'Interface guidee du compte.
        tutoiement:
            widget.tutoiement ||
            widget.interfaceGuidee ||
            ref.watch(sessionProvider).interfaceMode == InterfaceMode.enfant ||
            _ageDeLEleve().tutoiement,
      ),
    );
  }

  Widget _construireSalle(BuildContext context) {
    // La session est **observee**, pas lue au dernier moment : `_rentrer` a
    // besoin du role, et un `ref.read` au moment du clic trouverait le provider
    // encore en chargement s'il n'avait jamais ete observe. La sortie tomberait
    // alors sur la racine, qui redirige, au lieu de l'accueil du role.
    // Dans l'appel : l'eleve pour qui le tuteur a ouvert la salle, sinon la
    // personne connectee. Sa presence et son nom sont les siens, jamais ceux du
    // tuteur, qui n'est pas dans la seance.
    final String? monProfil =
        widget.eleveId ?? ref.watch(sessionProvider).profileId;

    // La preparation de l'enseignant, avant toute connexion. « Entrer dans la
    // classe » lance l'entree existante.
    final SessionState session = ref.watch(sessionProvider);
    // Session pas encore lue : aucune preparation n'est choisie a l'aveugle.
    if (_enPreparation && !session.resolue) {
      return const PageShell(actionsCoquille: false, child: SizedBox.shrink());
    }
    // Seuls l'eleve et l'enseignant ont une preparation. Le tuteur observateur
    // n'en a AUCUNE (D-14), et un autre role (admin, controleur) garde le
    // comportement de son role : l'entree directe, jamais la preparation
    // enseignant par defaut.
    if (_enPreparation &&
        !_suitLesCours(session) &&
        session.role != AppRole.teacher) {
      _enPreparation = false;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) _proposerEntree(redessiner: true);
      });
    }
    // La preparation presque silencieuse de l'eleve.
    if (_enPreparation && _suitLesCours(session)) {
      final String? groupe = widget.groupeId;
      final bool guidee = session.interfaceMode == InterfaceMode.enfant;
      return _PreparationEleveBranchee(
        guidee: guidee,
        onEntrer: ({required bool sansMicro}) {
          setState(() {
            _enPreparation = false;
            _sansMicro = sansMicro;
          });
          unawaited(_entrer());
        },
        // En Interface guidee, « Retour a l'accueil » mene a l'accueil de
        // l'eleve ; en standard, « Retour a la Classe ».
        onRetour: guidee
            ? _rentrer
            : () => GoRouter.of(context).go(
                groupe == null
                    ? Routes.racine
                    : CheminsTcA.espaceGroupe(groupe),
              ),
      );
    }
    if (_enPreparation && session.role == AppRole.teacher) {
      return _PreparationBranchee(
        groupeId: widget.groupeId,
        seanceId: widget.seanceId,
        onEntrer: () {
          setState(() => _enPreparation = false);
          unawaited(_entrer());
        },
        // L'ecran d'origine, sinon la classe, sinon la racine.
        onRetour: _quitterLEcran,
      );
    }

    // L'avant-salle, de T-20 a T-5 (aucune connexion).
    final DateTime? ouvertureSalle = _avantSalle;
    if (ouvertureSalle != null) {
      return _attenteSalle(session, ouverture: ouvertureSalle);
    }

    // Les ecrans de sortie de la salle de seance (T7).
    final VueSeance? fin = _finEnseignant;
    if (fin != null) {
      return FinSeanceEnseignant(
        vue: fin,
        actions: ActionsSeance(
          onRetour: _rentrer,
          onNaviguer: (String route) => GoRouter.of(context).go(route),
        ),
        onOuvrirCahier: (fin.fin?.cahierACompleter ?? true)
            ? _ouvrirCahier
            : null,
        // Seance close par le serveur, aucun retour propose.
        onRetournerSalle: (fin.fin?.close ?? false)
            ? null
            : _retournerDansLaSalle,
        onRevenirJournee: (fin.fin?.parDirection ?? false)
            ? _rentrer
            : () => GoRouter.of(context).go(Routes.enseignantJournee),
        cahierIndisponible: _cahierIndisponible,
      );
    }
    final IssueSeance? sortie = _sortieEleve;
    if (sortie != null) {
      // MA-APRES-1 (decision A7 = a) : en Mode Accessibilite, UN SEUL ecran
      // de fin, celui de MA-6, monte ici par la vraie salle.
      // HORS-SALLE-1 : l'ecran du retour apres une absence hors de
      // l'application n'est pas une fin de seance ; il garde sa phrase et
      // son « Retourner dans la salle » en Mode Accessibilite aussi.
      if (sortie != IssueSeance.horsApplication &&
          ref.watch(modeAccessibiliteActifProvider)) {
        final String? groupe = widget.groupeId;
        return ApresSeanceSalle(
          groupeId: groupe,
          // MA-APRES-1b : la seance quittee n'est jamais « la prochaine ».
          seanceQuitteeId: widget.seanceId,
          quittee: sortie == IssueSeance.quittee,
          // MA-TUTOIEMENT-1 : le tutoiement suit l'age, jamais la
          // presentation ; port neutre (K-09) avant BR-1, age inconnu :
          // vouvoiement.
          tutoiement: _ageDeLEleve().tutoiement,
          // « Retour a la Classe » : la destination Ma classe du Mode
          // Accessibilite.
          onRetourClasse: () => GoRouter.of(context).go(Routes.eleveSuivi),
          onClasse: () => GoRouter.of(context).go(
            groupe == null
                ? Routes.eleveSuivi
                : CheminsTcA.espaceGroupe(groupe),
          ),
          // L'aide vit dans Mon espace.
          onAide: () => GoRouter.of(context).go(Routes.compte),
        );
      }
      return ResultatSeance(
        issue: sortie,
        finA: _finServeur,
        // Le Retour eclair apres une seance terminee. Le serveur decide s'il
        // pose une question (une seance sur quatre en moyenne) ; sans question,
        // la carte n'occupe aucune place.
        complement: sortie == IssueSeance.terminee
            ? CarteFeedbackSeance(sessionId: widget.seanceId)
            : null,
        onRetour: _retourClasse,
        // Lot salle 2 : apres « Quitter », revenir par le meme chemin que
        // l'entree (pre-vol, jeton, salle).
        secondesHorsApplication: ref
            .read(delaiHorsApplicationProvider)
            .inSeconds,
        onRevenir:
            sortie == IssueSeance.quittee ||
                sortie == IssueSeance.horsApplication
            ? () {
                setState(() => _sortieEleve = null);
                unawaited(_entrer());
              }
            : null,
        onAccueil: _rentrer,
      );
    }

    // L'attente de l'entree est l'avant-salle elle-meme, avec l'image et le
    // micro de la personne devant elle et une phrase qui dit ce qu'on attend.
    // Plus d'arche claire, plus d'ecran « Verification de votre micro ».
    final EtapeEntree? entree = _etapeEntree();
    if (entree != null) return _attenteSalle(session, entree: entree);

    // **`.value`, et surtout pas un filtrage par le type de l'AsyncValue**
    // (piege de l'etape 3, Riverpod 3). Les trois cas qui rendent `null` --
    // pas encore charge, lecture refusee, reseau coupe -- se disent de la meme
    // facon a l'ecran : inconnu. C'est J3, et c'est ce qui le rend simple.
    final List<PresenceParticipant>? presence = ref
        .watch(presenceSeanceProvider(widget.seanceId))
        .value;
    // Directeur, 26/10/2026 (test en production) : le jeton ne porte aucun
    // nom. L'annuaire de la seance nomme chaque participant (« Sayyida
    // Amina », « Yasmine ») et donne sa photo ; l'identite technique n'est
    // jamais rendue.
    final FicheEnseignantSeance? ficheEnseignant = _ficheEnseignant(
      ref,
      presence,
    );
    _relireLEnseignant(ficheEnseignant);
    // CAMARADES : TOUT eleve, enfant compris, nomme ses camarades par leur
    // prenom, lu sur le serveur (`camarades_classe_eleve`), jamais leur nom de
    // famille. L'eleve adulte garde aussi la lecture de sa Classe. Hors de
    // cette liste, un inconnu reste sans nom chez l'eleve et le tuteur ; seuls
    // l'enseignant et le controleur, qui lisent la liste, gardent « Participant
    // ».
    final RoleSalle roleSalle = RoleSalle.depuis(_acces?.role);
    final List<CamaradeSeance> camarades = <CamaradeSeance>[
      // Le compte de l'eleve seul : depuis celui du parent qui a ouvert la salle
      // pour lui, le serveur refuse les prenoms des autres enfants (D-040).
      if (roleSalle == RoleSalle.eleve && widget.eleveId == null)
        ...?ref.watch(camaradesSalleProvider).value,
      if (ref.watch(
        sessionProvider.select((SessionState s) => s.eleveAutonome),
      ))
        for (final ParticipantClasseAdulte c
            in ref.watch(maClasseAdulteProvider).value?.participants ??
                const <ParticipantClasseAdulte>[])
          (id: c.id, prenom: c.prenom),
    ];
    final AnnuaireSeance annuaire = AnnuaireSeance(
      presence: presence,
      enseignant: ficheEnseignant,
      camarades: camarades,
      nommerLesInconnus:
          roleSalle == RoleSalle.enseignant ||
          roleSalle == RoleSalle.controleur ||
          roleSalle == RoleSalle.administrateurVisible,
      nommerLesEleves: widget.eleveId != null,
    );
    final VueSalle vue = VueSalle.depuis(
      materielPret: _materielPret,
      acces: _acces,
      etatMoteur: _etatMoteur,
      participants: <ParticipantSalle>[
        for (final ParticipantSalle p in _participants)
          annuaire.nommer(p, designationStaff: MarqueStaff.designation),
      ],
      qualite: _qualite,
      impasse: _impasse,
    );
    final bool enImpasse = vue.phase == PhaseSalle.refus;
    // Les textes de la salle prennent l'encre du registre `salle` (celle que
    // `PageImmersive` pose en fond) pour TOUS les roles, hors Mode
    // Accessibilite aussi (`_encreSalle`). Ce drapeau ne garde que le bandeau
    // permanent pose sur la surface des vignettes : le bandeau n'est pas du
    // perimetre.
    final bool encreAccessible =
        vue.role == RoleSalle.eleve &&
        ref.watch(modeAccessibiliteActifProvider);

    // L'heure de la seance, lue a une seule source.
    final DateTime maintenantSeance = ref.watch(maintenantProvider)();
    final List<_Presence> lignes = _Presence.composer(
      presence: presence,
      vue: vue,
      monProfil: monProfil,
      maintenant: maintenantSeance,
      annuaire: annuaire,
    );
    final VuePresence mienne = VuePresence.depuis(
      ligne: maPresence(presence, monProfil),
      maintenant: maintenantSeance,
    );

    // **Le tuteur de cet enfant observe-t-il ?** Question posee au serveur, qui
    // ne rend que la ligne de l'appelant (`annonce_observation_pour_moi`,
    // `0040`). La condition de role n'ajoute aucune securite -- le serveur
    // refuse deja qui n'est pas membre du groupe -- elle evite de battre la RPC
    // sur l'appareil de l'enseignant, du controleur et de l'observateur, qui
    // montent tous cette meme salle.
    final bool monTuteurObserve =
        vue.role == RoleSalle.eleve &&
        // Depuis le compte du tuteur, le serveur refuse la question.
        widget.eleveId == null &&
        (ref.watch(monTuteurObserveProvider(widget.seanceId)).value ?? false);

    // **L'annonce a l'enseignant, ici.** C'est la seule salle d'enseignant, ou
    // mene le bouton « Lancer » de sa journee. Sans elle, un enseignant ferait
    // cours devant un parent sans le savoir.
    //
    // Meme raison qu'au-dessus pour la condition de role : elle n'ajoute aucune
    // securite -- `annonces_observation` leve `insufficient_privilege` pour qui
    // n'est pas l'enseignant de la seance -- elle evite de battre la RPC toutes
    // les dix secondes sur l'appareil de chaque eleve.
    final List<AnnonceObservation> annonces = vue.role == RoleSalle.enseignant
        ? ref.watch(annoncesObservationProvider(widget.seanceId)).value ??
              const <AnnonceObservation>[]
        : const <AnnonceObservation>[];

    // TB-11a : la presentation lue par l'observateur (tuteur, controleur), ou
    // `null` (role qui ne la suit pas, rien de presente, source absente). La
    // condition evite de lire la source sur l'appareil des participants.
    final VueSeance? presentation =
        vue.suitLaPresentationEnLecture && !enImpasse
        ? DepuisSalle.presentationObservee(
            salle: vue,
            presentation: ref.watch(
              presentationObserveeProvider(widget.seanceId),
            ),
          )
        : null;

    // L'eleve lit la page du Coran que l'enseignant presente (canal de donnees,
    // `contenuPresenteProvider`), en lecture seule, dans la meme composition
    // que la presentation lue (le document, puis la scene).
    final ContenuPresente? pageEleve =
        (vue.role == RoleSalle.eleve ||
                vue.role == RoleSalle.administrateurVisible) &&
            !enImpasse
        ? ref.watch(contenuPresenteProvider).value
        : null;
    // Les etats de lecture du mushaf ne valent que pour le Coran ; un autre
    // support a son lecteur.
    final bool coranEleve = pageEleve?.estCoran ?? false;
    // L'enseignant presente une page (le flux qu'il lit lui-meme) : sur
    // telephone, la page prend alors toute la largeur ou toute la hauteur.
    final ContenuPresente? pagePresentee = _panneauEnseignant(vue) && !enImpasse
        ? ref.watch(contenuPresenteProvider).value
        : null;
    // Le panneau de l'enseignant lit d'abord la page (etats de lecture) : la
    // page ne prend la place que si elle est lue. Dans le meme cache que le
    // rendu (`etatPagePresentee`), plus de seconde lecture.
    final bool pageEnseignant =
        pagePresentee != null &&
        pagePresentee.estCoran &&
        etatPagePresentee(ref, pagePresentee.page) == EtatLecteur.lecture &&
        pageCoranLisible(ref, pagePresentee.page);
    final bool pageEleveLisible =
        pageEleve != null &&
        coranEleve &&
        pageCoranLisible(ref, pageEleve.page);

    // Une fois dans la salle, l'eleve, la guidee et l'enseignant passent par la
    // salle de seance (`SalleSeance`), raccordee par `DepuisSalle`. L'entree,
    // l'impasse, l'observateur et le controleur gardent leur rendu.
    if (vue.dansLaSalle) {
      final ContenuPresente? presentee =
          vue.role == RoleSalle.eleve || _panneauEnseignant(vue)
          ? ref.watch(contenuPresenteProvider).value
          : null;
      // Ce que l'enseignant regarde : le document ouvert pour lui seul, sinon
      // ce que la classe voit. L'eleve voit ce que la classe voit.
      final ContenuPresente? lue = _panneauEnseignant(vue)
          ? (_lecture ?? presentee)
          : presentee;
      // Lot salle 2 : la page que l'enseignant presente est retenue pour la
      // classe. Lot salle 3 : elle ne se rouvre plus seule a l'entree ; «
      // Ouvrir le Coran » la propose (choix de l'enseignant). La page part
      // aussi au serveur, pour la preparation de la seance suivante et pour le
      // remplacant ; le serveur retrouve la classe par la seance.
      final String? groupe = widget.groupeId;
      // La page d'un autre support ne s'ecrit jamais dans la memoire du Coran
      // (elle ecraserait la page du Coran de la Classe) ; elle a la sienne, par
      // Classe et par support. L'ecriture de la memoire sort de `build()` ;
      // elle part par un ecouteur, a chaque page presentee (et a l'entree,
      // `fireImmediately`).
      if (vue.role == RoleSalle.enseignant) {
        void retenir(ContenuPresente? presentee) {
          if (presentee == null) return;
          if (presentee.estCoran) {
            ref
                .read(memoirePageClasseProvider)
                .ecrire(groupe, presentee.page, sessionId: widget.seanceId);
          } else if (supportDeSalleDe(
                presentee,
                ref.read(supportsDeSalleProvider),
              )
              case final SupportDeSalle ouvert) {
            unawaited(_retenirPage(groupe, ouvert, presentee.page));
          }
        }

        ref.listen<AsyncValue<ContenuPresente?>>(
          contenuPresenteProvider,
          (AsyncValue<ContenuPresente?>? _, AsyncValue<ContenuPresente?> n) =>
              retenir(n.value),
        );
        // La page deja presentee a l'entree : une fois, apres la
        // construction (jamais pendant).
        if (!_memoireAmorcee && presentee != null) {
          _memoireAmorcee = true;
          WidgetsBinding.instance.addPostFrameCallback((Duration _) {
            if (mounted) retenir(ref.read(contenuPresenteProvider).value);
          });
        }
      }
      // La page retenue au serveur, lue une fois a l'entree, pour « Reprendre
      // page N » sur un autre appareil.
      if (vue.role == RoleSalle.enseignant) {
        ref.watch(pageRepriseSeanceProvider(widget.seanceId));
        // Les pages retenues des autres supports : les livres de classe.
        ref.watch(pagesRepriseSupportsProvider(widget.seanceId));
      }
      final String nomClasse = _nomClasse(ref, vue.role);
      final VueSeance? seance = DepuisSalle.vue(
        salle: vue,
        mode: AppMetriques.of(context).mode,
        nomEnseignantConnu: annuaire.enseignant,
        prenomEnseignantConnu: annuaire.prenomEnseignant,
        paysEnseignant: annuaire.paysEnseignant,
        idEnseignant: ficheEnseignant?.id,
        nomClasse: nomClasse,
        titreEnseignant: ficheEnseignant?.titre,
        presence: presence,
        monProfil: monProfil,
        monTuteurObserve: monTuteurObserve,
        annonces: annonces,
        groupeId: widget.groupeId,
        age: _ageDeLEleve(),
        releveTenu: _envoiReleve.tenuParLeServeur,
        // Le support presente, quel qu'il soit.
        supportPresente: lue == null
            ? null
            : supportPresenteDe(lue, ref.watch(supportsDeSalleProvider)),
        videoSuspendue: _repliAffiche.videoSuspendue,
        // Le reseau de chacun, filtre (barres, alerte).
        reseaux: _suiviReseau.etats(),
        dejaVus: _elevesVus,
        // La Dynamique chrono dit le reseau partout. Au telephone de
        // l'enseignant aussi (l'ile y a sa place en haut) ; aucun bandeau de
        // reseau sur la page.
        reseauDansIle: true,
        // Le chrono du temps restant, sur les bornes que le serveur sert deja
        // (seances de l'enseignant ou de l'eleve). Le chrono s'arrete a l'heure
        // de la coupure servie a l'entree quand le serveur l'a donnee.
        chrono: bornesDuChrono(_bornesLues(watch: true), _acces),
      );
      // Le moteur apprend la fin du depassement autorise (servie par le
      // serveur) ; a ce moment, il demande au serveur de relire la regle. Il ne
      // ferme rien lui-meme.
      if (_moteur case final FermetureParLeServeur fermeture) {
        // L'heure du serveur, dite sur l'horloge de l'appareil (la veille
        // compte sur celle-ci, le chrono sur celle du serveur). Sans liste lue
        // (tuteur, direction, seance hors Classe), la veille est quand meme
        // armee.
        fermeture.finPorteUtc = heureServeurSurAppareil(
          _acces?.coupureUtc ?? seance?.chrono?.finDepassementUtc,
          ref.read(horlogeChronoProvider),
        );
      }
      if (seance != null) {
        return _salleDeSeance(
          vue,
          seance,
          lue,
          classe: presentee,
          lignes: lignes,
          mienne: mienne,
        );
      }
    }

    // CTR-02 : la salle du controleur, la MEME salle (R-salle unique), avec
    // sa zone haute (« Quitter » y vit). Aucune commande en bas : « Son reçu »
    // attend BR-1 (CTRL-SON-1), « Agrandir le support » attend le rendu d'un
    // support (CTRL-AGRANDIR-1). Aucune commande interdite n'est rendue, pas
    // meme grisee (UX_REVIEW_08 n° 4 f).
    if (vue.role == RoleSalle.controleur && !enImpasse) {
      return CoucheAnnonceGeste(
        annonce: null,
        child: PageImmersive(
          registre: RegistreImmersif.salle,
          entete: _EnteteControle(
            vue: vue,
            onQuitter: () => unawaited(_quitter(vue)),
          ),
          bandeau: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _Bandeaux(vue: vue),
              BandePhraseClasse(seanceId: widget.seanceId),
            ],
          ),
          child: presentation != null
              ? _CorpsDocument(
                  vue: vue,
                  lignes: lignes,
                  document: _PresentationLue(vue: presentation),
                  presentationLue: true,
                )
              : _Corps(vue: vue, lignes: lignes),
        ),
      );
    }

    // La meme annonce du son bloque que dans la salle de seance (tuteur
    // observateur, autres roles).
    return CoucheAnnonceGeste(
      annonce: null,
      child: PageImmersive(
        registre: RegistreImmersif.salle,
        lateraleEnPaysage: pageEleveLisible || pageEnseignant,
        entete: _Entete(
          vue: vue,
          monTuteurObserve: monTuteurObserve,
          annonces: annonces,
          // L'eleve lit SON etat, et lui seul : la section 6.6 le dit deux
          // fois, et la vue en base le lui impose de toute facon.
          // L'observateur, lui, n'a aucun etat pedagogique a lire -- il
          // assiste. Quand ce compte est deja dans la salle sur un autre
          // appareil, « Votre presence : a quitte le cours » contredirait le
          // message de l'impasse (la personne EST dans la salle, ailleurs) :
          // l'etat n'est pas affiche.
          mienne:
              vue.role == RoleSalle.eleve &&
                  _impasse != CauseImpasse.ouverteAilleurs &&
                  !etatAvantEntree(mienne.etat)
              ? mienne
              : null,
          // Le bouton n'existe que pour qui a droit a la liste ET n'a pas la
          // place de la garder ouverte. Ailleurs il ferait doublon avec la
          // colonne, et un doublon finit par diverger.
          onVoirPresence:
              vue.voitLesParticipants && !_colonneDePresence(context, vue)
              ? () => unawaited(_voirPresence(lignes))
              : null,
          // La fiche de seance n'est qu'a l'enseignant, et seulement quand le
          // roster pedagogique se lit (jamais un compteur invente).
          eleves: vue.role == RoleSalle.enseignant && !enImpasse
              ? _roster(ref)
              : null,
          onVoirEleves: () => unawaited(_voirEleves()),
        ),
        // Le bandeau disparait dans la seule situation ou il serait faux : une
        // impasse n'est pas une salle, rien n'y est enregistre. Partout ailleurs
        // il est present, y compris pendant l'attente : la regle se lit donc
        // AVANT que le micro puisse s'ouvrir.
        bandeau: enImpasse
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _Bandeaux(vue: vue, encreAccessible: encreAccessible),
                  // Le tuteur qui observe lit la phrase en meme temps.
                  BandePhraseClasse(seanceId: widget.seanceId),
                ],
              ),
        commandes: enImpasse
            ? null
            : _Commandes(
                vue: vue,
                enAttente: _commandesEnAttente,
                onMicro: _basculerMicro,
                onCamera: _basculerCamera,
                onQuitter: () => _quitter(vue),
              ),
        child: enImpasse
            ? _Impasse(
                cause: vue.cause,
                detail: _detailRefus,
                motifAnnulation: _motifImpasse(),
                microRefuse: _microRefuseAvant,
                // L'age lu au serveur : l'appareil d'un enfant, en presentation
                // standard, le connait aussi.
                tutoie: _tutoieSalle || _ageDeLEleve().tutoiement,
                onReessayer: _entrer,
                onRentrer: _rentrer,
              )
            // `ENS-03` : la surface de presentation de l'enseignant, en UN SEUL
            // point. Les deux conditions comptent. Le role vient du **jeton**
            // (`vue.role`), jamais de `sessionProvider.role` : c'est le jeton qui
            // decide ce qu'on peut faire dans une salle. Et `peutPresenter`
            // conditionne l'affichage, plutot que de montrer des commandes que le
            // moteur refuserait en silence -- `presenterContenu` refuse sans rien
            // dire quand `can_publish_data` est absent.
            : _panneauEnseignant(vue)
            ? _CorpsDocument(
                vue: vue,
                lignes: lignes,
                document: PanneauEnseignantSalle(seanceId: widget.seanceId),
                pageCoran: pageEnseignant,
              )
            // L'eleve voit la page du Coran presentee.
            : pageEleve != null
            ? _CorpsDocument(
                vue: vue,
                lignes: lignes,
                menuPour: _menuGestes,
                document: coranEleve
                    ? PageCoranSalle(
                        key: SallePage.pageEleveKey,
                        numero: pageEleve.page,
                        // L'eleve : « dites-le a votre enseignant ».
                        pourEleve: true,
                        tutoie: _tutoieSalle,
                      )
                    : KeyedSubtree(
                        key: SallePage.pageEleveKey,
                        child: _pageDuSupport(
                          context,
                          ref.watch(supportsDeSalleProvider),
                          supportPresenteDe(
                            pageEleve,
                            ref.watch(supportsDeSalleProvider),
                          ),
                        ),
                      ),
                presentationLue: true,
                pageCoran: pageEleveLisible,
              )
            : presentation != null
            ? _CorpsDocument(
                vue: vue,
                lignes: lignes,
                document: _PresentationLue(vue: presentation),
                presentationLue: true,
              )
            // Le tuteur qui observe lit la meme verite que l'eleve (remplacant,
            // report, annulation et son motif).
            : _Corps(
                vue: vue,
                lignes: lignes,
                attente: _attenteServie(vue),
                menuPour: _menuGestes,
              ),
      ),
    );
  }
}

/// Les etapes d'un ecran de salle, pour ses passages.
enum _EtapeSalle { preparation, salle, refus, fin }

/// L'annonce de tete d'une pause qui commence.
AnnonceGeste annoncePause() => AnnonceGeste(
  cle: const ValueKey<String>('pause-annonce'),
  titre: t.salle.situations.pauseTitre,
  message: t.salle.situations.pause,
);

/// Ce que l'eleve sait de son enseignant. Une annonce par changement, jamais en
/// boucle : « pas encore arrive » a la premiere observation sans lui, « n'est
/// plus dans la salle » quand il part ; rien quand il est la. Seule la presence
/// lue dans la salle decide : la fermeture de la salle et les micros restent au
/// serveur.
class VeilleEnseignant {
  bool _vu = false;
  bool _dit = false;

  /// L'enseignant est deja venu dans la salle.
  bool get vu => _vu;

  /// Son absence est deja dite.
  bool get dit => _dit;

  /// Cette annonce dit-elle l'enseignant absent ?
  static bool ditAbsent(AnnonceGeste? annonce) =>
      annonce?.cle == const ValueKey<String>('enseignant-parti') ||
      annonce?.cle == const ValueKey<String>('enseignant-attendu');

  /// L'annonce a poser pour cette observation, ou `null`.
  ///
  /// [seul] : personne d'autre n'est dans la salle. Tant que l'enseignant
  /// n'est jamais venu, la scene d'attente le dit deja en grand : aucune
  /// annonce, et rien n'est retenu (l'annonce viendra si un camarade entre).
  AnnonceGeste? observer({
    required bool enseignantPresent,
    bool seul = false,
    bool absenceConfirmee = true,
    bool dejaVenu = false,
    bool tutoie = false,
  }) {
    if (enseignantPresent) {
      _vu = true;
      _dit = false;
      return null;
    }
    if (_dit) return null;
    if (dejaVenu) _vu = true;
    if (!_vu && (seul || !absenceConfirmee)) return null;
    _dit = true;
    return _vu
        ? AnnonceGeste(
            cle: const ValueKey<String>('enseignant-parti'),
            titre: tutoie
                ? t.salle.fermeture.sansEnseignantTitreTutoie
                : t.salle.situations.enseignantPartiTitre,
            message: tutoie
                ? t.salle.situations.enseignantPartiTutoie
                : t.salle.situations.enseignantParti,
          )
        : AnnonceGeste(
            cle: const ValueKey<String>('enseignant-attendu'),
            titre: tutoie
                ? t.salle.seulEnseignantTutoie
                : t.salle.seulEnseignant,
            message: tutoie
                ? t.salle.seulEnseignantDetailTutoie
                : t.salle.seulEnseignantDetail,
          );
  }
}

/// L'annonce de tete d'un micro que le navigateur refuse : ce qui se passe,
/// puis quoi faire.
AnnonceGeste annonceMicroBloque(CauseMicroBloque cause) => AnnonceGeste(
  cle: const ValueKey<String>('micro-bloque-annonce'),
  titre: t.salle.situations.microEchecTitre,
  message: texteCauseMicro(cause),
  ton: TonEtat.alerte,
);

/// D14 (S0) : la cause probable d'un refus de camera, lue dans la phrase du
/// navigateur (`getUserMedia`), et ce qu'il faut faire (K-59).
String causeEchecCamera(String erreur) {
  bool dit(List<String> mots) => mots.any(erreur.contains);
  if (dit(<String>['NotAllowedError', 'Permission', 'permission'])) {
    return t.salle.cameraEchecRefus;
  }
  if (dit(<String>['NotReadableError', 'TrackStartError', 'Could not start'])) {
    return t.salle.cameraEchecOccupee;
  }
  if (dit(<String>['NotFoundError', 'DevicesNotFound', 'not found'])) {
    return t.salle.cameraEchecAbsente;
  }
  return t.salle.cameraEchecAutre;
}

/// Une page a faire partir vers la classe, et le support qui la porte (`null`
/// pour le Coran).
typedef _TourDeClasse = ({ContenuPresente vers, SupportDeSalle? support});

/// Une page d'un document : support, version, numero.
typedef _ClePage = (String support, String version, int page);

/// S0.2 : le panneau Eleves de l'enseignant dans la salle de seance : la
/// presence de chacun (J3 : jamais « absent » sans le savoir, consolide ou
/// non), puis le roster reel de la seance (fiche, rappel discret). Salle en
/// groupe : les eleves sortis de la seance, pour qui peut les readmettre.
typedef SortisSalle = ({
  AsyncValue<List<EleveSorti>> lecture,
  ValueChanged<EleveSorti> onReadmettre,
  VoidCallback onRelire,
});

class _ElevesSeance extends StatelessWidget {
  const _ElevesSeance({
    required this.lignes,
    required this.roster,
    required this.onOuvrirFiche,
    this.sortis,
    this.gestesPour,
  });

  final List<_Presence> lignes;
  final RosterClasseVM roster;
  final ValueChanged<String> onOuvrirFiche;

  /// Les eleves sortis et la readmission ; `null` sans `can_moderate`.
  final SortisSalle? sortis;

  /// Le menu des gestes sur un eleve connecte, par son profil ; `null` sans
  /// `can_moderate`. Le meme que sur son cadre : atteignable aussi quand une
  /// page du Coran occupe l'ecran.
  final Widget? Function(String profilId)? gestesPour;

  @override
  Widget build(BuildContext context) {
    // S0.2c : une ligne par personne (prenom, etat, micro) ; toucher un eleve
    // du roster ouvre sa fiche (rappel discret, recitation). S0.2d : la carte
    // prend la hauteur de son contenu, avec son rembourrage ; au-dela, elle
    // defile (rien de coupe, rien de colle au bord).
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.sm,
        0,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: <Widget>[
          for (final _Presence personne in lignes)
            _LigneEleve(
              personne: personne,
              onFiche:
                  roster.disponible &&
                      personne.academyId != null &&
                      roster.parAcademyId(personne.academyId!) != null
                  ? () => onOuvrirFiche(personne.academyId!)
                  : null,
              gestes: personne.profilId == null
                  ? null
                  : gestesPour?.call(personne.profilId!),
            ),
          if (sortis case final SortisSalle s) _ElevesSortis(sortis: s),
        ],
      ),
    );
  }
}

/// Salle en groupe : « Sortis du cours » et « Readmettre ». Rien pendant la
/// lecture ni quand personne n'est sorti (le cas courant) ; une lecture en
/// echec (reseau coupe compris) le dit, avec « Reessayer ».
class _ElevesSortis extends StatelessWidget {
  const _ElevesSortis({required this.sortis});

  final SortisSalle sortis;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<EleveSorti>> lecture = sortis.lecture;
    if (!lecture.hasValue && lecture.hasError) {
      return Column(
        key: const ValueKey<String>('sortis-erreur'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            t.salle.gestes.sortisErreur,
            style: palette.inkAlert.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
          LienFleche(libelle: t.commun.reessayer, onPress: sortis.onRelire),
        ],
      );
    }
    final List<EleveSorti> liste = lecture.value ?? const <EleveSorti>[];
    if (liste.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('sortis'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.salle.gestes.sortis,
          style: palette.inkStrong.applyTo(
            textes.labelLarge ?? const TextStyle(),
          ),
        ),
        for (final EleveSorti e in liste)
          LienFleche(
            key: ValueKey<String>('readmettre-${e.profilId}'),
            libelle: t.salle.gestes.readmettre(prenom: e.prenom),
            onPress: () => sortis.onReadmettre(e),
          ),
      ],
    );
  }
}

/// S0.2c : la ligne d'une personne dans la colonne Eleves : le prenom en
/// ellipse (jamais coupe ni debordant), son etat en pastille (le mot entier,
/// J7), le micro coupe ; « consolide » dessous quand une decision l'a fige.
class _LigneEleve extends StatelessWidget {
  const _LigneEleve({required this.personne, this.onFiche, this.gestes});

  final _Presence personne;
  final VoidCallback? onFiche;

  /// Salle en groupe : le menu des gestes de l'enseignant sur cet eleve, au
  /// bord de fin, ou `null`.
  final Widget? gestes;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget ligne = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Fiche 1, ligne 14 : etroit ou texte agrandi, l'etat passe sous le
          // prenom plutot que de le tronquer.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                personne.nom,
                style: palette.inkStrong.applyTo(
                  textes.labelLarge ?? const TextStyle(),
                ),
              ),
              StatusPill(
                libelle: LignePresence.libelle(
                  personne.vue.etat,
                  annoncee: !personne.vue.consolide,
                ),
                ton: personne.vue.ton,
              ),
              if (personne.micro == false) ...<Widget>[
                IconTheme(
                  data: palette.inkMuted.asIconTheme(size: AppSpacing.lg),
                  child: Icon(
                    AppIcons.microCoupe.repos,
                    semanticLabel: t.salle.microCoupe,
                  ),
                ),
              ],
            ],
          ),
          if (personne.vue.consolide)
            Text(
              t.presence.consolide,
              style: palette.inkMuted.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
        ],
      ),
    );
    final VoidCallback? fiche = onFiche;
    final Widget corps = fiche == null
        ? MergeSemantics(child: ligne)
        : Pressable(
            onPress: fiche,
            libelleSemantique: personne.nom,
            child: ligne,
          );
    final Widget? menu = gestes;
    if (menu == null) return corps;
    return Row(
      children: <Widget>[
        Expanded(child: corps),
        menu,
      ],
    );
  }
}

/// La portee de la synchronisation autour de la salle de seance : le depot
/// local de la seance, l'emission de l'ecriture, et des outils neufs pour cette
/// salle (jamais ceux de la precedente). Sans synchronisation (pas de jeton),
/// la salle est rendue telle quelle.
class _AvecSynchro extends StatelessWidget {
  const _AvecSynchro({required this.synchro, required this.child});

  final SynchroSalle? synchro;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final SynchroSalle? s = synchro;
    if (s == null) return child;
    return ProviderScope(
      key: ValueKey<String>('synchro-${s.sessionId}'),
      overrides: <Override>[
        portAnnotationsProvider.overrideWithValue(s.depot),
        notesDeposeesProvider.overrideWith2(NotesDeposees.new),
        traitsNonPartagesProvider.overrideWith(TraitsNonPartages.new),
        etatOutilsProvider.overrideWith(ControleurOutils.new),
        historiquePersonnelProvider.overrideWith(ControleurHistorique.new),
        diffusionEcritureProvider.overrideWithValue(s.diffuser),
        diffusionPointeurProvider.overrideWithValue(s.diffuserPointeur),
        pointeurDistantProvider.overrideWithValue(s.pointeurDistant),
      ],
      child: child,
    );
  }
}

/// S0.2 : l'etat de presence de l'eleve dans la salle de seance (section 6.6 :
/// le sien, et aucun autre), et l'eleve qui recite.
///
/// Ce ne sont plus des pastilles posees a cote de la barre, sur la page, mais
/// des marques de la Dynamique chrono (point de couleur lu, en clair quand elle
/// est depliee).
@visibleForTesting
List<MarqueChrono> marquesPresence({
  required VuePresence mienne,
  ParoleSalle? parole,
}) {
  // « En salle » est deja dit par la ligne d'etat ; la marque ne reste que pour
  // ce qui s'en ecarte (« Pas encore la », « En retard »...). La reconnexion et
  // la coupure de ma propre connexion sont dites par la ligne d'etat ; la
  // marque ne les redit pas. Qui est dans la salle n'y est plus « pas encore la
  // » ; tant que la vue du serveur n'a pas rattrape l'entree, ni point ni mot
  // ne le disent.
  final bool ditAilleurs =
      etatAvantEntree(mienne.etat) ||
      mienne.etat == EtatPresence.presente ||
      mienne.etat == EtatPresence.enReconnexion ||
      mienne.etat == EtatPresence.deconnectee;
  final ParoleSalle? p = parole;
  return <MarqueChrono>[
    if (!ditAilleurs)
      MarqueChrono.presence(
        libelle: LignePresence.libelle(
          mienne.etat,
          annoncee: !mienne.consolide,
        ),
        ton: mienne.ton,
      ),
    // Prenom inconnu de qui regarde, « Un eleve recite ».
    if (p != null) MarqueChrono.recitation(libelle: titreRecitation(p.prenom)),
  ];
}

/// Un etat « avant l'entree » ; dans la salle, il ne se montre ni ne se lit (le
/// lecteur d'ecran n'a pas a entendre « Pas encore la » d'une personne qui est
/// en ligne).
@visibleForTesting
bool etatAvantEntree(EtatPresence etat) =>
    etat == EtatPresence.planifiee ||
    etat == EtatPresence.enAttente ||
    etat == EtatPresence.enConnexion;

/// D14 : la camera n'a pas pu s'allumer ; sa cause probable et quoi faire
/// (K-59), sous l'en-tete. La phrase exacte du navigateur ne s'affiche plus
/// (directeur, 12/11/2026 au soir : un eleve ne lit jamais un message
/// technique en anglais) ; le moteur l'envoie a la supervision
/// (`signalerMediaImpossible`).
///
/// Lot salle 3 (directeur, 25/10/2026) : le message se ferme (croix au bord
/// de fin, cible de 48, « Fermer »).
class _ErreurCamera extends StatelessWidget {
  const _ErreurCamera({required this.erreur, required this.onFermer});

  /// La phrase du navigateur, ou `null` quand le pre-vol a vu qu'aucune
  /// camera n'existe (rien n'a ete demande au navigateur).
  final String? erreur;
  final VoidCallback onFermer;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? navigateur = erreur;
    final String cause = navigateur == null
        ? t.salle.cameraEchecAbsente
        : causeEchecCamera(navigateur);
    // L'erreur de camera est une carte opaque (elle passe sur des visages)
    // sous la ligne d'etat, dans la couche qui se masque, jamais un bloc qui pousse la page. Ce qui
    // manque, la cause et quoi faire (K-59) ; le message du navigateur va a la
    // supervision, pas a l'ecran.
    final TextStyle style = palette.surfaceRaised.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    // Le message et sa croix sont deux noeuds : le message s'annonce, la
    // croix est un bouton a part (sinon tout le message devenait le bouton).
    return Semantics(
      key: const ValueKey<String>('salle-erreur-camera'),
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: DecoratedBox(
          decoration: palette.surfaceRaised.decoration(
            borderRadius: AppRadius.arrondiLg,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Semantics(
                      liveRegion: true,
                      container: true,
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        children: <Widget>[
                          Text(
                            t.salle.cameraEchec,
                            style: palette.surfaceRaised.applyTo(
                              textes.labelMedium ?? const TextStyle(),
                            ),
                          ),
                          Text(cause, style: style),
                        ],
                      ),
                    ),
                  ),
                ),
                BoutonIcone(
                  key: const ValueKey<String>('salle-erreur-camera-fermer'),
                  icone: AppIcons.fermer,
                  libelle: t.commun.fermer,
                  onPress: onFermer,
                  forme: FormeBoutonIcone.nue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La ligne de contexte : ou l'on en est, ce que vaut le lien, et -- pour
/// l'eleve -- comment sa presence est notee.
///
/// **Deux faits distincts, deux lignes.** La pastille du haut dit l'etat de la
/// **connexion** temps reel, ce que le moteur sait ; celle du bas dit l'etat de
/// **presence**, ce que la base derive. Les confondre serait faux : on peut
/// etre parfaitement connecte et note « en retard », et on peut avoir perdu le
/// lien depuis dix secondes sans etre encore note « deconnecte ».
class _Entete extends StatelessWidget {
  const _Entete({
    required this.vue,
    this.mienne,
    this.monTuteurObserve = false,
    this.annonces = const <AnnonceObservation>[],
    this.onVoirPresence,
    this.eleves,
    this.onVoirEleves,
  });

  final VueSalle vue;

  /// Ma propre presence, pour l'eleve et lui seul. `null` ailleurs.
  final VuePresence? mienne;

  /// Vrai quand le tuteur de l'eleve qui regarde cet ecran observe la seance.
  /// Faux pour tout autre role : c'est une information sur SON foyer.
  final bool monTuteurObserve;

  /// Les tuteurs qui observent, pour l'enseignant et lui seul. Vide ailleurs :
  /// cette liste porte les prenoms de TOUS les enfants observes.
  final List<AnnonceObservation> annonces;

  /// Ouvre la liste de presence, quand elle ne tient pas en colonne.
  final VoidCallback? onVoirPresence;

  /// Le roster pedagogique, pour l'enseignant seulement ; `null` ailleurs.
  final RosterClasseVM? eleves;

  /// Ouvre la feuille des eleves.
  final VoidCallback? onVoirEleves;

  /// Le bouton « 3/4 » des eleves, s'il a lieu d'etre.
  Widget? _boutonEleves(BuildContext context) {
    final RosterClasseVM? roster = eleves;
    final VoidCallback? ouvrir = onVoirEleves;
    if (roster == null || ouvrir == null || !roster.disponible) {
      return null;
    }
    return BoutonRoster(
      key: const ValueKey<String>('salle-eleves'),
      compteur: roster.compteurCompact,
      presents: roster.presents,
      attendus: roster.attendus,
      onOuvrir: ouvrir,
      encre: AppPalette.of(context).surfaceInverse.applyTo,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;

    final _EtatLien? etatDuLien = _etatDuLien(vue);

    // Texte agrandi au-dela du seuil, l'en-tete se resserre en une seule rangee
    // qui passe a la ligne au lieu de s'empiler (pastille du lien, ma presence,
    // lien vers la liste) : le support garde la hauteur.
    if (!motEtatVisible(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              ?_pastilleDuLien(etatDuLien),
              // La fin, sur la rangee du haut.
              if (PorteeFinSeance.aDire(context))
                DecompteFinSeance(
                  surface: AppPalette.of(context).surfaceInverse,
                ),
              if (vue.lienADire && vue.phase != PhaseSalle.instable)
                Text(
                  vue.qualite == QualiteLien.perdue
                      ? t.salle.lienPerdu
                      : t.salle.lienMediocre,
                  style: _encreSalle(context, textes.labelMedium),
                ),
              // Ma presence en pastille seule : « Votre presence » est lu avec
              // l'etat, et la pastille porte deja le mot de l'etat (J7).
              if (mienne case final VuePresence etat)
                MergeSemantics(
                  child: Semantics(
                    label: t.presence.mienne,
                    child: StatusPill(
                      libelle: LignePresence.libelle(
                        etat.etat,
                        annoncee: !etat.consolide,
                      ),
                      ton: etat.ton,
                    ),
                  ),
                ),
              if (onVoirPresence != null)
                LienFleche(
                  libelle: t.presence.titre,
                  libelleSemantique: t.presence.voir,
                  onPress: onVoirPresence,
                  fleche: false,
                  encre: AppPalette.of(context).surfaceInverse.applyTo,
                ),
              ?_boutonEleves(context),
            ],
          ),
          if (monTuteurObserve) ...<Widget>[
            Ecart.vSm,
            const IndicateurObservationEnfant(visible: true),
          ],
          if (annonces.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            IndicateurObservation(annonces: annonces),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            // Une reconnexion n'est pas une absence, et un retablissement n'est
            // pas un silence : la seance continue, et l'ecran le dit sans
            // dramatiser.
            ?_pastilleDuLien(etatDuLien),
            // La qualite du lien se dit en MOTS. Une pastille de couleur seule
            // ne represente jamais un etat critique (invariant J7). La pastille
            // porte deja le mot quand la phase est `instable` : on ne le repete
            // pas a cote d'elle. Chez qui n'a pas la barre du chrono (tuteur
            // observateur, controleur), la fin se dit dans la rangee du haut,
            // sur une ligne, jamais sur la page.
            if (PorteeFinSeance.aDire(context)) ...<Widget>[
              Ecart.hSm,
              Flexible(
                child: DecompteFinSeance(
                  surface: AppPalette.of(context).surfaceInverse,
                ),
              ),
            ],
            if (vue.lienADire && vue.phase != PhaseSalle.instable) ...<Widget>[
              Ecart.hSm,
              Flexible(
                child: Text(
                  vue.qualite == QualiteLien.perdue
                      ? t.salle.lienPerdu
                      : t.salle.lienMediocre,
                  style: _encreSalle(context, textes.labelMedium),
                ),
              ),
            ],
            if (onVoirPresence != null) ...<Widget>[
              const Spacer(),
              // **Un mot, pas une icone.** Aucune icone du catalogue ne dit
              // « presence » : emprunter celle du foyer lui donnerait un
              // second sens, et `AppIcons` n'existe que pour qu'un signe garde
              // le sien. Le mot suffit : `LienFleche` lui donne sa cible tactile
              // et son centrage (K-54).
              LienFleche(
                libelle: t.presence.titre,
                libelleSemantique: t.presence.voir,
                onPress: onVoirPresence,
                fleche: false,
                encre: AppPalette.of(context).surfaceInverse.applyTo,
              ),
            ],
            if (_boutonEleves(context) case final Widget bouton) ...<Widget>[
              if (onVoirPresence == null) const Spacer() else Ecart.hMd,
              bouton,
            ],
          ],
        ),
        // Visible en permanence, discrete, jamais superposee au contenu.
        if (mienne case final VuePresence etat) ...<Widget>[
          Ecart.vSm,
          _SurLaSalle(
            active: true,
            child: LignePresence(nom: t.presence.mienne, vue: etat),
          ),
        ],
        // **L'enfant apprend que son tuteur regarde, ici.** C'est la seule
        // salle cote eleve (l'ancienne `/tc/classe` est supprimee depuis le
        // 17/10/2026), ou mene « Rejoindre » depuis l'accueil `ELV-02`.
        //
        // La borne de vie privee est en base : `annonce_observation_pour_moi`
        // (`0040`) porte `enfant_profile_id = auth.uid()` dans son WHERE, donc
        // les quatre autres enfants du groupe ne lisent rien (spec 11.3).
        if (monTuteurObserve) ...<Widget>[
          Ecart.vSm,
          const IndicateurObservationEnfant(visible: true),
        ],
        // Le composant partage de l'observation, pas une seconde ecriture : il
        // porte deja la regle (rien quand personne n'observe, aucune
        // notification de sortie).
        if (annonces.isNotEmpty) ...<Widget>[
          Ecart.vSm,
          IndicateurObservation(annonces: annonces),
        ],
      ],
    );
  }
}

/// L'etat du lien : le mot, le ton et, quand l'etat du lien est celui d'une
/// seance qui se deroule, **l'etat de seance qu'il represente** (le type,
/// jamais une comparaison de mots traduits).
typedef _EtatLien = (String, TonEtat, EtatPastilleSeance?);

/// L'etat du lien, en mot et en ton.
///
/// **Chaque etat porte son mot** (invariant J7) : une pastille jaune sans
/// libelle ne dirait rien a qui ne distingue pas les couleurs, et rien du tout
/// a qui ecoute l'ecran. Les cinq etats du protocole sont donc cinq libelles,
/// et « instable » reprend le mot que la qualite du lien emploie deja plutot
/// que d'en inventer un jumeau.
///
/// En impasse (`refus` : seance terminee, salle fermee, acces retire), aucun
/// etat du lien. « En direct » au-dessus de « Seance terminee » contredisait
/// l'ecran.
_EtatLien? _etatDuLien(VueSalle vue) => switch (vue.phase) {
  PhaseSalle.reconnexion => (
    t.salle.reconnexionCourt,
    TonEtat.avertissement,
    null,
  ),
  PhaseSalle.instable => (
    vue.qualite == QualiteLien.perdue
        ? t.salle.lienPerdu
        : t.salle.lienMediocre,
    TonEtat.avertissement,
    null,
  ),
  PhaseSalle.retabli => (t.reseau.retabli, TonEtat.succes, null),
  PhaseSalle.refus => null,
  PhaseSalle.enSalle ||
  PhaseSalle.materiel ||
  PhaseSalle.ouverture ||
  PhaseSalle.connexion => (
    t.etat.enDirect,
    TonEtat.succes,
    EtatPastilleSeance.enDirect,
  ),
};

/// La pastille de l'etat du lien : « En direct » passe par le composant partage
/// d'etat de seance, les autres etats par `StatusPill`. `null` en impasse :
/// rien a dire sur le lien.
Widget? _pastilleDuLien(_EtatLien? etat) {
  if (etat == null) return null;
  final EtatPastilleSeance? seance = etat.$3;
  return seance == null
      ? StatusPill(libelle: etat.$1, ton: etat.$2)
      : PastilleEtatSeance(etat: seance);
}

/// CTR-02 : la zone haute du controleur, visible de lui seul.
///
/// « Contrôle Rewayah », l'etat reseau (le meme mot que pour tous : une
/// reconnexion n'est jamais un faux direct, R12) et « Quitter » en action
/// secondaire au bord de fin, jamais en rouge plein (UX_REVIEW_08 n° 4 d). Le
/// titre passe sur deux lignes plutot que de se tronquer (n° 20 d). Aucune
/// duree de presence : reportee avec LIVE-CHRONO-01.
class _EnteteControle extends StatelessWidget {
  const _EnteteControle({required this.vue, required this.onQuitter});

  final VueSalle vue;
  final VoidCallback onQuitter;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    // L'encre de la paire du registre `salle` (celle que `PageImmersive` pose
    // en fond) : un style du theme porte l'encre des surfaces claires, qui
    // ecrase le `DefaultTextStyle` de la coquille et disparait sur le fond.
    final AppColorPair salle = AppPalette.of(context).surfaceInverse;
    final _EtatLien? lien = _etatDuLien(vue);
    // TB-RC (TB_RAPPORT §d n. 14) : en demonstration, le ruban d'angle
    // (`ReserveCoinFin`) ne recouvre jamais « Quitter » ; en production, la
    // reserve vaut 0.
    final Widget reserve = SizedBox(width: ReserveCoinFin.de(context));

    // Texte agrandi au-dela du seuil, la zone haute tient sur une ligne :
    // l'etat du lien, puis « Quitter » en icone seule (nom lu et infobulle),
    // toujours au bord de fin. Le titre reste annonce comme en-tete au lecteur
    // d'ecran ; le rappel du controleur, au-dessus des commandes, dit deja la
    // visite en toutes lettres.
    if (!motEtatVisible(context)) {
      return Row(
        children: <Widget>[
          Semantics(header: true, label: t.salle.visiteControle.titre),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Semantics(
                    liveRegion: true,
                    child: _pastilleDuLien(lien) ?? const SizedBox.shrink(),
                  ),
                  // Le controleur voit la fin, dans sa zone haute, jamais sur
                  // la page.
                  if (PorteeFinSeance.aDire(context))
                    DecompteFinSeance(surface: salle),
                ],
              ),
            ),
          ),
          Ecart.hMd,
          BoutonIcone(
            icone: AppIcons.sortie,
            libelle: t.salle.quitter,
            onPress: onQuitter,
          ),
          reserve,
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  t.salle.visiteControle.titre,
                  style: salle.applyTo(textes.titleMedium ?? const TextStyle()),
                ),
              ),
              Ecart.vXs,
              Semantics(
                liveRegion: true,
                child: _pastilleDuLien(lien) ?? const SizedBox.shrink(),
              ),
              // Le controleur voit la fin, dans sa zone haute, jamais sur la
              // page.
              if (PorteeFinSeance.aDire(context)) ...<Widget>[
                Ecart.vXs,
                DecompteFinSeance(surface: salle),
              ],
            ],
          ),
        ),
        Ecart.hMd,
        ActionPrincipale(
          libelle: t.salle.quitter,
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          onPress: onQuitter,
        ),
        reserve,
      ],
    );
  }
}

/// Le bandeau permanent, et le rappel propre a qui observe.
class _Bandeaux extends StatelessWidget {
  const _Bandeaux({required this.vue, this.encreAccessible = false});

  final VueSalle vue;

  /// L'eleve en Mode Accessibilite lit la salle avec l'encre du registre
  /// (`surfaceInverse`) ; les autres gardent leur rendu.
  final bool encreAccessible;

  @override
  Widget build(BuildContext context) {
    // La mention « Cours enregistre, visite de controle possible » s'adresse
    // aux participants (enseignant, eleves), jamais au controleur, qui EST la
    // visite. Il ne garde que son propre rappel, en registre doux
    // (`washWarning`). `PermanentNotice` reste intacte et sans parametre :
    // c'est le choix de la rendre ou non qui se fait ici, par role, jamais une
    // variante de son texte. Un entretien n'est pas un cours, la mention du
    // cours n'y a pas sa place. Et aucune mention a l'ecran pendant l'entretien
    // : ni rappel ni bandeau, pour le candidat comme pour les personnes qui
    // menent l'entretien.
    if (vue.role == RoleSalle.candidat || vue.role == RoleSalle.intervieweur) {
      return const SizedBox.shrink();
    }
    if (vue.role == RoleSalle.controleur) {
      return _Rappel(
        texte: t.salle.bandeauControle,
        titre: t.salle.bandeauControleTitre,
        ton: TonEtat.avertissement,
        icone: AppIcons.controleQualite,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Un SECOND bandeau, jamais une variante du premier. `PermanentNotice`
        // n'accepte aucun parametre, et c'est ce qui garantit qu'il affiche la
        // meme ligne pour les quatre roles. Le rappel d'invisibilite, lui, ne
        // concerne que l'ecran de qui observe. (Le rappel du controleur est
        // rendu plus haut, avec la mention.)
        if (vue.role == RoleSalle.tuteurObservateur)
          _Rappel(
            texte: t.salle.observationMuette,
            titre: t.salle.observationMuetteTitre,
            ton: TonEtat.accent,
            icone: AppIcons.microCoupe,
          ),
        // La mention se pose dans la gouttiere du gabarit, comme l'entete et
        // les commandes, jamais collee au bord de l'ecran.
        Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: AppGabarit.de(context).gouttiere,
          ),
          child: _SurLaSalle(
            active: encreAccessible,
            child: encreAccessible
                ? const PermanentNotice()
                : const _EncreDeLaSalle(child: PermanentNotice()),
          ),
        ),
      ],
    );
  }
}

/// Une ligne de rappel pleine largeur, en registre doux.
class _Rappel extends StatelessWidget {
  const _Rappel({
    required this.texte,
    required this.titre,
    required this.ton,
    required this.icone,
  });

  final String texte;

  /// La premiere phrase de [texte], seule montree en texte tres agrandi.
  final String titre;
  final TonEtat ton;
  final AppIcon icone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Registre DOUX, jamais un aplat : la seule zone pleine d'un ecran est son
    // action principale, et une salle n'en a pas. Le « bandeau noir » du
    // catalogue visait une salle sur fond creme ; la salle est desormais en
    // registre inverse, ou un bandeau noir serait invisible -- ironique, pour
    // un rappel d'invisibilite.
    final AppColorPair paire = switch (ton) {
      TonEtat.avertissement => palette.washWarning,
      TonEtat.accent => palette.washAccent,
      TonEtat.neutre || TonEtat.succes || TonEtat.alerte => palette.washAccent,
    };
    final TextTheme textes = Theme.of(context).textTheme;

    // Le rappel propre a qui observe (controleur, tuteur) garde TOUJOURS son
    // titre, meme en texte tres agrandi : la reduction a la seule icone rendait
    // le rappel muet. TB-RC (TB_RAPPORT §d n° 6, WCAG 1.4.4) : au-dela du
    // seuil, il ne se reduit plus a son titre (« Vous n'etes pas entendu. » et
    // l'inscription au journal disparaissaient) : les deux phrases se lisent,
    // chacune sur sa ligne, dans une bande serree. Le lecteur d'ecran lit la
    // phrase entiere, une fois.
    final bool serre = !motEtatVisible(context);
    final String suite = texte.startsWith(titre)
        ? texte.substring(titre.length).trimLeft()
        : '';
    final TextStyle style = paire.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final Widget bande = DecoratedBox(
      decoration: paire.decoration(),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: serre ? AppSpacing.md : AppSpacing.lg,
          vertical: serre ? AppSpacing.xs : AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            IconTheme(
              data: IconThemeData(
                color: paire.onBackground,
                size: AppSpacing.xl,
              ),
              child: Icon(icone.repos),
            ),
            Ecart.hSm,
            Flexible(
              child: serre && suite.isNotEmpty
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(titre, style: style),
                        Text(suite, style: style),
                      ],
                    )
                  : Text(texte, style: style),
            ),
          ],
        ),
      ),
    );
    if (!serre) return bande;
    return Semantics(label: texte, excludeSemantics: true, child: bande);
  }
}

/// Vrai quand la salle rend la surface de presentation de l'enseignant.
///
/// Les deux conditions ensemble, en un seul endroit, parce que trois endroits
/// s'en servent et qu'une seule des trois qui se tromperait suffirait a rendre
/// la presence injoignable.
bool _panneauEnseignant(VueSalle vue) =>
    vue.role == RoleSalle.enseignant && vue.peutPresenter;

/// Vrai quand la liste de presence est REELLEMENT posee a cote du contenu.
///
/// **Deux facons d'ouvrir la meme liste sur un meme ecran, c'est une de trop** :
/// l'entete n'offre son bouton que si cette fonction est fausse, et la liste
/// n'est posee que si elle est vraie. Elles doivent donc repondre ensemble, et
/// c'est pour cela que la reponse est ici et non recalculee de chaque cote.
///
/// L'enseignant qui presente l'a TOUJOURS sous les yeux, quel que soit le
/// gabarit : sa colonne defile, donc la liste y tient meme sur un telephone, la
/// ou `_Corps` doit renoncer a la poser faute de largeur. C'est la bonne reponse
/// pour lui, et pas un effet de bord : savoir qui manque est la premiere chose
/// qu'on regarde en ouvrant un cours de groupe.
bool _colonneDePresence(BuildContext context, VueSalle vue) {
  if (!vue.voitLesParticipants) {
    return false;
  }
  return _panneauEnseignant(vue) || AppGabarit.de(context).estLarge;
}

/// Le document d'abord, la scene ensuite : la salle de l'enseignant (son
/// panneau de presentation), et celle de l'observateur qui lit la
/// presentation (TB-11a, [_PresentationLue]).
///
/// **La hierarchie de `ENS-03` en une classe.** Le contenu pedagogique est le
/// premier niveau, le media le deuxieme : c'est l'ordre du protocole. Une
/// seule composition pour les deux, jamais une copie (K-10).
///
/// `[RESPONSIVE]` Sur telephone ET sur tablette, le document prend la plus
/// grande part et la scene garde la sienne DESSOUS -- jamais par-dessus : aucune
/// barre d'outils ne couvre le Coran. Au desktop seulement, les trois surfaces
/// se posent cote a cote, le document en tete parce qu'il est le premier niveau
/// de la hierarchie.
///
/// Elle compose `_Scene` et `_ListePresence` directement plutot que `_Corps` :
/// `_Corps` reserve 256 px fixes a la presence, et les lui laisser prendre sur
/// une demi-largeur est exactement ce qui etranglait la scene.
/// Le menu d'un participant dans la scene.
typedef MenuParticipant = Widget? Function(
  ParticipantSalle p, {
  required bool recite,
});

class _CorpsDocument extends StatelessWidget {
  const _CorpsDocument({
    required this.vue,
    required this.lignes,
    required this.document,
    this.presentationLue = false,
    this.pageCoran = false,
    this.menuPour,
  });

  /// Le menu des gestes sur un eleve, ou `null`.
  final MenuParticipant? menuPour;

  final VueSalle vue;
  final List<_Presence> lignes;

  /// Une page du Coran est presentee. Sur telephone, en portrait, elle prend
  /// toute la largeur (sa hauteur suit le ratio de l'edition de Medine, la
  /// colonne defile, jamais la page) ; en paysage, toute la hauteur, la scene
  /// reduite a cote.
  final bool pageCoran;

  /// La largeur de la scene a cote de la page, sur un telephone en paysage.
  static const double largeurSceneLaterale = AppSpacing.respiration * 3;

  /// Le premier niveau : le panneau de l'enseignant, ou la presentation lue.
  final Widget document;

  /// Vrai pour la presentation lue par l'observateur : son plancher est
  /// [plancherPresentationLue], sa scene montre toutes ses rangees, et la
  /// tablette en paysage pose les surfaces cote a cote.
  final bool presentationLue;

  /// La hauteur sous laquelle le document ne descend pas (la colonne defile
  /// alors) : [_hauteurPlancherDocument] pour le panneau de l'enseignant,
  /// [plancherPresentationLue] pour la presentation lue.
  double get _plancherDocument =>
      presentationLue ? plancherPresentationLue : _hauteurPlancherDocument;

  /// La page se pose en `BoxFit.contain` dans toute hauteur : elle n'exige pas
  /// le plancher des `EmptyState` du panneau. Cinq respirations : la ligne du
  /// titre et de la page (deux ou trois lignes a 320 et texte x2) et la page
  /// sous elle.
  static const double plancherPresentationLue = AppSpacing.respiration * 5;

  /// La hauteur minimale du document, en dessous de laquelle la colonne defile.
  ///
  /// **Mesuree, pas choisie.** Deux etats du panneau ne defilent pas d'eux-memes
  /// -- ce sont des `EmptyState`, c'est-a-dire un `Center` sur une colonne de
  /// taille minimale : « rien n'est presente » demande un peu plus de quatre
  /// respirations et huit suffisent au plus haut des deux, celui du corpus
  /// absent, qui porte en plus un bouton. La page elle-meme, quand le corpus
  /// existe, defile dans son propre `ListView` et ne pese donc rien ici.
  ///
  /// **Le partage en fractions ne pouvait pas marcher, et c'est ce que la mesure
  /// a montre.** A 800 sur 600 -- la surface par defaut de `flutter_test`, donc
  /// une tablette en paysage -- trois cinquiemes de la place donnaient 269 points
  /// au document pour 464 demandes. Un plancher repond a la question une fois
  /// pour toutes, la ou une fraction la repose a chaque gabarit et a chaque
  /// echelle de texte.
  static const double _hauteurPlancherDocument = AppSpacing.respiration * 8;

  /// La bande reservee a la scene sous le document.
  ///
  /// Elle est FIXE et non proportionnelle, parce que le media est le deuxieme
  /// niveau de la hierarchie : il lui faut de quoi reconnaitre qui parle, pas une
  /// part de l'ecran. Trois respirations et non deux -- le plancher de la galerie
  /// -- parce que la vignette locale flotte a deux respirations de haut et se pose
  /// a `lg` du bord : une bande au plancher exact la ferait deborder de sa propre
  /// marge. Au dela de quatre visages la galerie defile a l'interieur, ce qu'elle
  /// sait faire seule (`GrilleVisages`, en pages sous son plancher).
  static const double _hauteurScene = AppSpacing.respiration * 3;

  @override
  Widget build(BuildContext context) {
    final Widget panneau = Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: document,
    );

    final Gabarit gabarit = AppGabarit.de(context);
    if (pageCoran && PageImmersive.telephonePaysage(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: panneau),
          SizedBox(
            width: largeurSceneLaterale,
            child: SceneClasse(vue: vue, menuPour: menuPour),
          ),
        ],
      );
    }
    if (pageCoran &&
        !gabarit.estLarge &&
        MediaQuery.orientationOf(context) == Orientation.portrait) {
      // La page a sa hauteur naturelle (largeur moins les gouttieres) ; la
      // scene se reduit en bande dessous ; la colonne seule defile.
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: document,
            ),
            SizedBox(
              height: _hauteurScene,
              child: SceneClasse(vue: vue, menuPour: menuPour),
            ),
            if (_colonneDePresence(context, vue))
              _FondPresence(vue: vue, lignes: lignes),
          ],
        ),
      );
    }
    // TB-RC (TB_RAPPORT §d n° 23) : sur une tablette en paysage, empiler la
    // page et la scene reduisait la page de l'observateur a une vignette
    // (140 points de large a 1100 x 700) : la presentation lue y prend la
    // composition du bureau, la page a cote de la scene. L'orientation vient
    // de l'ecran, jamais d'une largeur comparee a un nombre.
    final bool coteACote =
        gabarit == Gabarit.desktop ||
        (presentationLue &&
            gabarit.estLarge &&
            MediaQuery.orientationOf(context) == Orientation.landscape);
    if (coteACote) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(flex: 3, child: panneau),
          Expanded(
            flex: 2,
            child: SceneClasse(vue: vue, menuPour: menuPour),
          ),
          if (_colonneDePresence(context, vue))
            _ColonnePresence(vue: vue, lignes: lignes),
        ],
      );
    }
    // Posee sous la scene, elle n'etait atteignable qu'en defilant. Le panneau
    // de l'enseignant garde sa composition.
    final bool presenceLaterale =
        gabarit.estLarge &&
        !_panneauEnseignant(vue) &&
        _colonneDePresence(context, vue);
    final Widget empile = _empiler(
      context,
      panneau,
      presenceSous: !presenceLaterale,
    );
    if (!presenceLaterale) {
      return empile;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: empile),
        _ColonnePresence(vue: vue, lignes: lignes),
      ],
    );
  }

  /// Le document, puis la scene dessous, puis (si [presenceSous]) la
  /// presence, dans une colonne qui defile.
  Widget _empiler(
    BuildContext context,
    Widget panneau, {
    required bool presenceSous,
  }) {
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        // Le document prend tout ce qui reste sous la bande de la scene, sans
        // jamais descendre sous son plancher. Sur un telephone de reference --
        // 390 sur 844 -- le compte est juste et rien ne defile : le groupe reste
        // visible sans un geste. Sur une surface courte, c'est la scene qui passe
        // sous la ligne de flottaison, et non le Coran qui se rogne.
        final double plancher = _plancherDocument;
        final double scene = presentationLue
            ? _hauteurSceneLue(context)
            : _hauteurScene;
        final double document = presentationLue
            ? _documentLu(contraintes, scene, plancher)
            : _borne(contraintes, scene, plancher);
        // Le defilement est toujours pose, et ne defile que s'il le faut : quand
        // la place suffit, la colonne fait exactement la hauteur offerte et rien
        // ne bouge. C'est ce qui met l'echelle de texte a 200 % hors de danger --
        // le contenu grandit, la colonne defile, rien ne se rogne.
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(height: document, child: panneau),
              SizedBox(
                height: scene,
                child: SceneClasse(vue: vue, menuPour: menuPour),
              ),
              // La presence sous la scene, et non en feuille : la colonne
              // defile deja, elle a donc la place que `_Corps` n'a pas en
              // largeur. `_ListePresence` est une colonne de taille minimale,
              // elle vit sans hauteur bornee. La meme surface que la colonne
              // laterale.
              if (presenceSous && _colonneDePresence(context, vue))
                _FondPresence(vue: vue, lignes: lignes),
            ],
          ),
        );
      },
    );
  }

  /// Le document sous la bande de la scene, jamais sous son plancher.
  static double _borne(BoxConstraints c, double scene, double plancher) {
    final double reste = c.hasBoundedHeight ? c.maxHeight - scene : plancher;
    return reste < plancher ? plancher : reste;
  }

  /// Le nombre de visages de la galerie (comme [_Scene]).
  int get _distants => (vue.dominant != null ? 1 : 0) + vue.autres.length;

  /// TB-RC (TB_RAPPORT §d n° 5 et 11) : la bande de la scene de
  /// l'observateur montre TOUTES ses rangees a leur plancher, sans
  /// defilement interne. Une bande fixe de trois respirations coupait la
  /// seconde rangee de quatre visages au ras du rappel, sans nom ni indice.
  double _hauteurSceneLue(BuildContext context) => _distants <= 1
      ? _hauteurScene
      : SceneClasse.hauteurEntiere(_distants, AppGabarit.de(context)) +
            AppSpacing.lg;

  /// TB-RC (TB_RAPPORT §d n° 5 et 11) : la ligne de flottaison ne tranche
  /// jamais une tuile. Trois cas, dans l'ordre :
  /// 1. tout tient : le document prend le reste, rien ne defile ;
  /// 2. sinon, si le document garde son plancher, la premiere rangee entiere
  ///    finit a la ligne de flottaison et la suivante commence dessous ;
  /// 3. sinon, le document remplit exactement la hauteur visible et la scene
  ///    commence sous la ligne de flottaison.
  /// La colonne defile dans les cas 2 et 3 (une seule zone qui defile).
  double _documentLu(BoxConstraints c, double scene, double plancher) {
    if (!c.hasBoundedHeight) return plancher;
    final double hauteur = c.maxHeight;
    if (hauteur - scene >= plancher) return hauteur - scene;
    final double premiere = _distants <= 1 ? scene : SceneClasse.premiereRangee;
    if (hauteur - premiere >= plancher) return hauteur - premiere;
    return hauteur;
  }
}

/// La scene, et la presence quand l'ecran a la place de la garder ouverte.
class _Corps extends StatelessWidget {
  const _Corps({
    required this.vue,
    required this.lignes,
    this.attente,
    this.menuPour,
  });

  /// Le menu des gestes sur un eleve, ou `null`.
  final MenuParticipant? menuPour;

  final VueSalle vue;
  final List<_Presence> lignes;

  /// L'etat d'attente servi (tuteur qui observe), ou `null`.
  final EtatAttenteSalle? attente;

  @override
  Widget build(BuildContext context) {
    final Gabarit gabarit = AppGabarit.de(context);
    final bool colonne = gabarit.estLarge && vue.voitLesParticipants;

    // VISAGES (point 8) : rien n'est presente ici, la scene est en mode
    // Classe : son fond doux.
    if (!colonne) {
      return SceneClasse(
        vue: vue,
        fond: true,
        attente: attente,
        menuPour: menuPour,
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: SceneClasse(
            vue: vue,
            fond: true,
            attente: attente,
            menuPour: menuPour,
          ),
        ),
        _ColonnePresence(vue: vue, lignes: lignes),
      ],
    );
  }
}

/// La colonne de presence posee a cote du contenu, la meme pour `_Corps` et
/// `_CorpsDocument` : une seule mesure de colonne dans ce fichier.
class _ColonnePresence extends StatelessWidget {
  const _ColonnePresence({required this.vue, required this.lignes});

  final VueSalle vue;
  final List<_Presence> lignes;

  @override
  Widget build(BuildContext context) => SizedBox(
    // Une largeur de chrome, deja posee pour la barre laterale : la
    // reutiliser evite d'en inventer une seconde.
    width: AppGabarit.largeurBarreLaterale,
    child: _FondPresence(vue: vue, lignes: lignes, defile: true),
  );
}

/// La liste de presence sur sa surface : une seule decoration pour la colonne
/// laterale et la liste posee sous la scene.
class _FondPresence extends StatelessWidget {
  const _FondPresence({
    required this.vue,
    required this.lignes,
    this.defile = false,
  });

  final VueSalle vue;
  final List<_Presence> lignes;

  /// TB-11a (CT-3, texte x2) : la colonne laterale a la hauteur de l'ecran,
  /// pas celle de sa liste. Sur une tablette en paysage (700 ou 768 de
  /// haut) et le texte agrandi, la liste depasse de 184 a 252 points : elle
  /// defile alors dans sa colonne, sous un fond qui garde toute la hauteur.
  /// Posee sous la scene, la liste vit deja dans une colonne qui defile.
  final bool defile;

  @override
  Widget build(BuildContext context) {
    final Widget liste = Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: _ListePresence(lignes: lignes, entete: true),
    );
    final AppColorPair sunken = AppPalette.of(context).surfaceSunken;
    return DecoratedBox(
      decoration: sunken.decoration(),
      child: IconTheme.merge(
        data: IconThemeData(color: sunken.onBackground),
        child: defile
            ? SingleChildScrollView(
                key: const ValueKey<String>('presence-defile'),
                primary: false,
                child: liste,
              )
            : liste,
      ),
    );
  }
}

/// **Reutilisation, aucune copie (K-10)** : la surface est celle de la salle de
/// seance (`ZoneSupport`, qui pose `SurfacePageFixe` : la page dans son ratio,
/// l'affichage partage, le calque des notes). Au-dessus, une ligne dit le titre
/// du support et la page (« titre, page 3 sur 12 »). **Aucune commande** : ni
/// pagination, ni zoom, ni affichage, ni outil d'ecriture, ni rangement ; les
/// commandes de l'observateur restent celles de son role, en bas ou dans sa
/// zone haute.
class _PresentationLue extends StatelessWidget {
  const _PresentationLue({required this.vue});

  /// La vue de lecture (`DepuisSalle.presentationObservee`).
  final VueSeance vue;

  /// La cle de la presentation lue (tests et captures).
  static const Key cle = ValueKey<String>('presentation-lue');

  /// La ligne du titre et de la page (tests et captures).
  static const Key cleTitre = ValueKey<String>('presentation-lue-titre');

  @override
  Widget build(BuildContext context) {
    final SupportPageFixe? page = vue.supportPresente;
    // L'encre du registre `salle` (fond de `PageImmersive`), comme la zone
    // haute du controleur : un style du theme porterait l'encre des surfaces
    // claires, illisible sur le fond de la salle.
    final AppColorPair salle = AppPalette.of(context).surfaceInverse;
    return Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (page != null) ...<Widget>[
          // TB-RC (TB_RAPPORT §d n° 18) : la position se dit en mots, dans la
          // ligne du titre (« Les bonnes manieres, page 3 sur 12 »), et non par
          // la pastille `IndicateurPage`, qui avait ici le style d'un bouton
          // plein a cote de « Quitter » sans rien commander. La ligne passe a
          // la ligne a texte agrandi, jamais rognee. Revue TB-R m12 : la
          // surface dit deja ce titre et cette page au lecteur d'ecran
          // (`SurfacePageFixe`) ; la ligne n'est donc pas relue (trois lectures
          // avant : titre, page, surface).
          ExcludeSemantics(
            child: Text(
              t.salle.seance.surface.page(
                titre: page.titre,
                page: page.page,
                pages: page.total,
              ),
              key: cleTitre,
              style: salle.applyTo(
                Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vMd,
        ],
        Expanded(child: ZoneSupport(vue: vue)),
      ],
    );
  }
}

// La scene en mode Classe (`SceneClasse`, la grille des visages, le cadre d'une
// personne, l'attente quand on est seul) vit dans `scene_classe.dart`.

/// Une personne de la seance, telle que la liste la montre.
///
/// **Les inscrits comme ossature, la video comme complement, et l'ordre
/// compte.** Celui qui n'est jamais arrive n'a aucune piste LiveKit, donc
/// aucune ligne cote moteur -- et c'est justement de lui que l'enseignant a
/// besoin de savoir quelque chose. Batir la liste sur les participants
/// connectes reviendrait a ne montrer que ceux dont on n'a pas a s'inquieter.
@immutable
class _Presence {
  const _Presence({
    required this.nom,
    required this.role,
    required this.vue,
    this.micro,
    this.academyId,
    this.profilId,
  });

  /// Compose la liste que l'ecran affiche.
  ///
  /// Quand la presence est indisponible, la liste retombe sur les participants
  /// que le moteur connait, chacun avec un etat **inconnu** -- et non « absent »
  /// (invariant J3). Une salle ne perd pas sa liste parce qu'une requete a
  /// echoue ; elle perd ce qu'elle ne sait pas, et le dit.
  static List<_Presence> composer({
    required List<PresenceParticipant>? presence,
    required VueSalle vue,
    required String? monProfil,
    required DateTime maintenant,
    AnnuaireSeance? annuaire,
  }) {
    if (presence == null) {
      return <_Presence>[
        for (final ParticipantSalle personne in vue.participantsListes)
          _Presence(
            nom: personne.estLocal ? t.salle.vousMeme : personne.nom,
            role: estStaff(personne.role) || estDirection(personne)
                ? ''
                : _libelleRole(personne.role),
            vue: VuePresence.depuis(ligne: null, maintenant: maintenant),
            micro: personne.micro,
          ),
      ];
    }

    return <_Presence>[
      for (final PresenceParticipant ligne in tableauDePresence(presence))
        _Presence(
          // La direction est « Direction » dans un cours, « #Ra_staff » dans un
          // entretien, jamais son prenom.
          nom: ligne.profilId == monProfil
              ? t.salle.vousMeme
              : RoleSalle.depuis(ligne.role) == RoleSalle.administrateurVisible
              ? t.coursDirect.direction
              : estStaff(ligne.role)
              ? MarqueStaff.designation
              : annuaire?.personne(ligne.profilId)?.nom ?? ligne.prenom,
          role: estStaff(ligne.role) ? '' : _libelleRole(ligne.role),
          vue: VuePresence.depuis(ligne: ligne, maintenant: maintenant),
          // La base emet `identity = profile_id` : le rapprochement se fait
          // donc sans table de correspondance. `null` quand la personne n'est
          // pas dans la salle -- et « pas de micro » ne se dit pas alors, parce
          // que ce serait un fait, la ou il n'y a qu'une absence de fait.
          micro: _microDe(vue.participantsListes, ligne.profilId),
          academyId: ligne.identifiantImmuable,
          profilId: ligne.profilId,
        ),
    ];
  }

  /// L'etat du micro d'une personne, si le moteur la connait.
  static bool? _microDe(List<ParticipantSalle> connectes, String profilId) {
    for (final ParticipantSalle personne in connectes) {
      if (personne.identite == profilId) {
        return personne.micro;
      }
    }
    return null;
  }

  /// Le role de seance, en mots. Un role inconnu ne s'affiche pas du tout
  /// plutot que de s'afficher faux : le vocabulaire vit en base et grandira.
  ///
  /// `administrateurVisible` porte « Direction » : c'est une identite ouvertement declaree, pas une observation
  /// masquee. `administrateurIncognito` reste muet comme `controleur` -- lui
  /// afficher un nom romprait le masquage que `entrer_observation` applique
  /// cote base.
  static String _libelleRole(String brut) => switch (RoleSalle.depuis(brut)) {
    RoleSalle.enseignant => t.salle.roleEnseignant,
    RoleSalle.eleve => t.salle.roleEleve,
    RoleSalle.tuteurObservateur => t.salle.roleTuteur,
    RoleSalle.administrateurVisible => t.coursDirect.direction,
    RoleSalle.candidat => t.salle.roleCandidat,
    RoleSalle.intervieweur => t.salle.roleIntervieweur,
    RoleSalle.controleur ||
    RoleSalle.administrateurIncognito ||
    RoleSalle.inconnu => '',
  };

  final String nom;
  final String role;
  final VuePresence vue;

  /// Micro ouvert, ferme, ou absent de la salle.
  final bool? micro;

  /// L'identifiant immuable (matricule) de la personne, qui relie sa ligne a
  /// sa fiche du roster ; `null` sans presence lue.
  final String? academyId;

  /// Son profil, qui est son identite dans la salle ; `null` sans presence
  /// lue.
  final String? profilId;
}

/// La presence de la seance, pour qui a le droit de la lire.
///
/// Le meme corps en colonne et en feuille : deux rendus d'une meme liste
/// finiraient par ne plus dire la meme chose, et c'est precisement ce que le
/// lot N3 a evite en refusant trois ecrans de salle.
class _ListePresence extends StatelessWidget {
  const _ListePresence({required this.lignes, this.entete = false});

  final List<_Presence> lignes;

  /// L'en-tete de section, en colonne seulement : la feuille a deja son titre.
  final bool entete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (entete) ...<Widget>[
          SectionHeader(titre: t.presence.titre, compteur: lignes.length),
          Ecart.vMd,
        ],
        for (final _Presence personne in lignes) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: LignePresence(
                  nom: personne.nom,
                  role: personne.role,
                  vue: personne.vue,
                ),
              ),
              // Le micro n'apparait que pour qui est dans la salle : un micro
              // barre a cote de « Pas encore la » dirait deux fois la meme
              // chose, et la deuxieme serait fausse.
              if (personne.micro case final bool ouvert) ...<Widget>[
                Ecart.hSm,
                Icon(
                  ouvert ? AppIcons.micro.repos : AppIcons.microCoupe.repos,
                  semanticLabel: ouvert
                      ? t.presence.etatMicroOuvert
                      : t.presence.etatMicroCoupe,
                  size: AppSpacing.xl,
                ),
              ],
            ],
          ),
          Ecart.vMd,
        ],
      ],
    );
  }
}

/// Les commandes, selon ce que le jeton permet.
///
/// **Le nombre de commandes decoule du jeton, jamais du mode d'interface.** La
/// fiche produit annonce « deux commandes seulement » en mode enfant : c'est le
/// resultat, pas la regle. Un mineur a `camera_policy` a `forbidden` par
/// defaut, donc son jeton refuse l'image, donc le bouton n'existe pas -- il
/// reste le micro et la sortie. Coder le mode plutot que le jeton priverait de
/// sa camera l'enfant dont le tuteur l'a justement autorisee.
class _Commandes extends StatelessWidget {
  const _Commandes({
    required this.vue,
    required this.onMicro,
    required this.onCamera,
    required this.onQuitter,
    this.enAttente = const <CommandeDock>{},
  });

  /// Les commandes dont l'appareil n'a pas encore repondu.
  final Set<CommandeDock> enAttente;

  final VueSalle vue;
  final Future<void> Function(bool ouvert) onMicro;
  final Future<void> Function(bool ouverte) onCamera;
  final Future<void> Function() onQuitter;

  @override
  Widget build(BuildContext context) {
    final bool microOuvert = vue.moi?.micro ?? false;
    final bool cameraOuverte = vue.moi?.camera ?? false;
    // Les quatre phases ou la seance continue, reunies par la vue : un lien
    // instable ou un retour de coupure ne ferme pas un micro.
    final bool enSalle = vue.dansLaSalle;

    // A 320 px, la rangee de l'enseignant (micro, camera, quitter) debordait de
    // 8 px. Elle se serre d'abord (ecart reduit entre les disques, libelles
    // intacts) ; si cela ne suffit pas encore, elle passe en rangee compacte.
    final int bascules = (vue.peutParler ? 1 : 0) + (vue.peutMontrer ? 1 : 0);
    // En Mode Accessibilite, texte au-dela de 130 %, les commandes passent sur
    // deux rangees ; les bascules y gardent leur mot d'etat.
    if (bascules > 0 && commandesSurDeuxRangees(context)) {
      return CommandesSurDeuxRangees(
        diametre: AppMetriques.of(context).cibleTactile,
        commandes: _commandes(microOuvert, cameraOuverte, enSalle, 0),
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // La largeur de la rangee, avec [cotes] d'ecart autour de chaque disque.
        double besoin(double cotes) =>
            bascules * (largeurCaseCommande(context, bascule: true) + cotes) +
            math.max(
              diametreCommandeSalle(context),
              _largeurMot(context, t.salle.quitter),
            ) +
            cotes;
        final double ecart = besoin(2 * AppSpacing.sm) <= contraintes.maxWidth
            ? AppSpacing.sm
            : AppSpacing.xs;
        return _RangeeCompacte(
          serree: besoin(2 * ecart) > contraintes.maxWidth,
          child: _rangee(microOuvert, cameraOuverte, enSalle, ecart),
        );
      },
    );
  }

  Widget _rangee(
    bool microOuvert,
    bool cameraOuverte,
    bool enSalle,
    double ecart,
  ) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: _commandes(microOuvert, cameraOuverte, enSalle, ecart),
  );

  List<Widget> _commandes(
    bool microOuvert,
    bool cameraOuverte,
    bool enSalle,
    double ecart,
  ) => <Widget>[
    // Un controle que le jeton refuse n'est PAS rendu, et n'est jamais
    // grise : un bouton visible mais inactif invite a appuyer dessus, son
    // absence ne pose pas la question.
    if (vue.peutParler)
      _Commande(
        ecart: ecart,
        icone: microOuvert ? AppIcons.micro : AppIcons.microCoupe,
        libelle: microOuvert ? t.salle.microOuvert : t.salle.microCoupe,
        acte: microOuvert ? t.salle.fermerMicro : t.salle.ouvrirMicro,
        bascule: microOuvert,
        enCours: enAttente.contains(CommandeDock.micro),
        onPress: enSalle ? () => unawaited(onMicro(microOuvert)) : null,
      ),
    if (vue.peutMontrer)
      _Commande(
        ecart: ecart,
        icone: cameraOuverte ? AppIcons.camera : AppIcons.cameraCoupee,
        libelle: cameraOuverte ? t.salle.cameraAllumee : t.salle.cameraCoupee,
        acte: cameraOuverte ? t.salle.fermerCamera : t.salle.ouvrirCamera,
        bascule: cameraOuverte,
        enCours: enAttente.contains(CommandeDock.camera),
        onPress: enSalle ? () => unawaited(onCamera(cameraOuverte)) : null,
      ),
    _Commande(
      ecart: ecart,
      icone: AppIcons.sortie,
      libelle: t.salle.quitter,
      acte: t.salle.quitterLeCours,
      onPress: () => unawaited(onQuitter()),
    ),
  ];
}

/// La largeur d'un mot de commande, au style et a l'echelle de texte courants.
double _largeurMot(BuildContext context, String mot) {
  final TextPainter peintre = TextPainter(
    text: TextSpan(text: mot, style: Theme.of(context).textTheme.labelMedium),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final double largeur = peintre.width;
  peintre.dispose();
  return largeur;
}

/// Texte agrandi au-dela du seuil, les commandes de la salle passent en icones
/// seules, compactes, a la cible tactile (le nom reste lu et montre en
/// infobulle, [CommandeSalle]). Elles laissent la hauteur au support partage. A
/// x1 et jusqu'au seuil, rien ne change. [serree] : la rangee ne tient pas sa
/// largeur meme a ecart reduit, meme repli.
class _RangeeCompacte extends StatelessWidget {
  const _RangeeCompacte({required this.child, this.serree = false});

  final Widget child;
  final bool serree;

  @override
  Widget build(BuildContext context) {
    if (motEtatVisible(context) && !serree) return child;
    return CommandeSalleCompacte(
      diametre: AppMetriques.of(context).cibleTactile,
      child: child,
    );
  }
}

/// Une commande de la salle : [CommandeSalle] (core), le meme composant que le
/// dock de la seance. Un disque, une icone, un mot, et l'acte pour qui ecoute.
///
/// Deux libelles, et ils ne disent pas la meme chose. **Le mot visible dit
/// l'ETAT** d'une bascule (« Micro ouvert » / « Micro coupe ») ou le nom d'une
/// commande ordinaire (« Quitter ») ; **le libelle parle dit l'ACTE** (« Fermer
/// le micro »), parce qu'un bouton se lit par ce qu'il declenche.
///
/// L'etat d'une bascule se lit par trois signaux cumules, jamais par la couleur
/// seule : le disque (plein actif, contour seul inactif), l'icone (micro /
/// micro barre) et le mot d'etat.
class _Commande extends StatelessWidget {
  const _Commande({
    required this.icone,
    required this.libelle,
    required this.acte,
    required this.onPress,
    this.bascule,
    this.ecart = AppSpacing.sm,
    this.enCours = false,
  });

  /// Voir [CommandeSalle.enCours].
  final bool enCours;

  final AppIcon icone;
  final String libelle;
  final String acte;

  /// `null` : commande ordinaire (Quitter). Sinon l'etat de la bascule.
  final bool? bascule;
  final VoidCallback? onPress;

  /// L'ecart de chaque cote du disque (reduit quand la rangee est serree).
  final double ecart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: ecart),
      child: CommandeSalle(
        icone: icone.resoudre(selectionne: bascule ?? false),
        libelle: libelle,
        libelleSemantique: acte,
        bascule: bascule,
        enCours: enCours,
        onPress: onPress,
        // La rangee se pose TOUJOURS sur le fond du registre `salle`
        // (`surfaceInverse`, `PageImmersive`). L'encre du theme (`inkStrong`) y
        // ecrivait sombre sur sombre en clair, clair sur clair en sombre ; le
        // mot et l'icone d'une bascule a contour seul prennent donc l'encre de
        // la paire du registre, pour tous les roles (avant : controleur et Mode
        // Accessibilite seuls).
        encreLibelle: AppPalette.of(context).surfaceInverse,
      ),
    );
  }
}

/// L'impasse : ce qui bloque, et la seule chose a faire.
class _Impasse extends StatelessWidget {
  const _Impasse({
    required this.cause,
    required this.onReessayer,
    required this.onRentrer,
    this.detail,
    this.microRefuse = false,
    this.tutoie = false,
    this.motifAnnulation,
  });

  final CauseImpasse cause;

  /// Un enfant : l'entree fermee se dit avec la phrase de son accueil.
  final bool tutoie;

  /// Pourquoi la seance est annulee, quand le serveur le dit a cette personne ;
  /// `null` : la phrase d'avant.
  final String? motifAnnulation;

  /// Le navigateur refuse le micro (lu avant l'entree) ; l'impasse du materiel
  /// dit cette cause-la.
  final bool microRefuse;

  /// Le motif servi par le serveur a qui avait droit a la salle.
  final DetailRefusSalle? detail;

  /// « Heure de cet appareil », sur une petite ligne sous un refus qui dit une
  /// heure, quand cette heure n'est pas celle du profil.
  static String? _mentionAcces(DetailRefusSalle? detail) =>
      switch (detail?.motif) {
        MotifServeurSalle.terminee when detail?.finUtc != null =>
          DepuisSalle.mentionAppareil(detail!.finUtc!),
        MotifServeurSalle.pasEncoreOuverte when detail?.ouvertureUtc != null =>
          DepuisSalle.mentionAppareil(detail!.ouvertureUtc!),
        _ => null,
      };

  /// Le refus dit sa raison et l'heure du serveur, quand le serveur les donne ;
  /// sinon le refus generique.
  static (String, String) _ditAcces(
    DetailRefusSalle? detail, {
    String? motifAnnulation,
    bool tutoie = false,
  }) {
    final DateTime? fin = detail?.finUtc;
    final DateTime? ouverture = detail?.ouvertureUtc;
    return switch (detail?.motif) {
      MotifServeurSalle.terminee when fin != null => (
        t.salle.fin.titre,
        t.salle.refusTerminee(heure: DepuisSalle.heure(fin)),
      ),
      MotifServeurSalle.pasEncoreOuverte when ouverture != null => (
        t.salle.refusAcces,
        t.salle.refusPasEncoreOuverte(heure: DepuisSalle.heure(ouverture)),
      ),
      // Une seance annulee dit pourquoi, quand on le sait.
      MotifServeurSalle.annulee when motifAnnulation != null => (
        t.salle.refusAnnulee,
        motifAnnulation,
      ),
      MotifServeurSalle.annulee => (t.salle.refusAcces, t.salle.refusAnnulee),
      MotifServeurSalle.accesPerdu => (
        t.salle.refusAccesPerduTitre,
        t.salle.refusAccesPerdu,
      ),
      // Le refus dit qui est entre le premier.
      MotifServeurSalle.titulaireEntre => (
        t.a3bis.salle.titulaireEntreTitre,
        t.a3bis.salle.titulaireEntre,
      ),
      MotifServeurSalle.remplacantEntre => (
        t.a3bis.salle.remplacantEntreTitre,
        t.a3bis.salle.remplacantEntre,
      ),
      // Le remplacant parti qui revient lit que la seance a ete confiee a un
      // autre enseignant pendant son absence.
      MotifServeurSalle.confieeAutre => (
        t.a3bis.salle.confieeAutreTitre,
        t.a3bis.salle.confieeAutre,
      ),
      // COURS EN DIRECT : la direction a confie ce cours a quelqu'un d'autre.
      MotifServeurSalle.confieeDirection => (
        detail?.tenuParDirection ?? false
            ? t.coursDirect.salle.confieeDirection
            : switch (detail?.tenuPar) {
                final String nom => t.coursDirect.salle.confiee(nom: nom),
                null => t.coursDirect.salle.confieeInconnu,
              },
        detail?.titulaire ?? false
            ? t.coursDirect.salle.resteLaVotre
            : t.coursDirect.salle.remplacantDetail,
      ),
      MotifServeurSalle.visiteTerminee => (
        t.coursDirect.salle.visiteTitre,
        t.coursDirect.salle.visiteDetail,
      ),
      // SNT : la seance n'a pas ete tenue, elle est reportee.
      MotifServeurSalle.seanceReportee => (
        t.snt.salle.reporteeTitre,
        t.snt.salle.reportee,
      ),
      // Chaque refus dit sa vraie raison et quoi faire, sans detail d'argent.
      MotifServeurSalle.nonInscrit => (
        t.salle.situations.nonInscritTitre,
        t.salle.situations.nonInscrit,
      ),
      MotifServeurSalle.accesSuspendu when tutoie => (
        t.argent.acces.enfantTitre,
        t.argent.acces.enfantMessage,
      ),
      MotifServeurSalle.accesSuspendu => (
        t.salle.situations.accesSuspenduTitre,
        t.salle.situations.accesSuspendu,
      ),
      MotifServeurSalle.sorti => (t.salle.retire, t.salle.retireDetail),
      MotifServeurSalle.observationTerminee => (
        t.salle.situations.observationTermineeTitre,
        t.salle.situations.observationTerminee,
      ),
      MotifServeurSalle.compteInvalide => (
        t.salle.situations.compteInvalideTitre,
        t.salle.situations.compteInvalide,
      ),
      _ => (t.salle.refusAcces, t.salle.refusAccesDetail),
    };
  }

  final Future<void> Function() onReessayer;
  final VoidCallback onRentrer;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;

    // Une cause, un message, une reparation. Le detail dit ou se trouve la
    // faute : sur l'appareil, dans l'heure, ou chez nous. Sans cela, l'usager
    // cherche toujours de son cote.
    final (String, String) dit = switch (cause) {
      CauseImpasse.materiel when microRefuse => (
        t.salle.situations.microEchecTitre,
        t.salle.situations.microRefuseEntree,
      ),
      CauseImpasse.materiel => (
        t.salle.refusMateriel,
        t.salle.refusMaterielDetail,
      ),
      CauseImpasse.acces => _ditAcces(
        detail,
        motifAnnulation: motifAnnulation,
        tutoie: tutoie,
      ),
      CauseImpasse.configuration => (
        t.salle.refusConfiguration,
        t.salle.refusConfigurationDetail,
      ),
      CauseImpasse.reseau => (t.salle.refusReseau, t.salle.refusReseauDetail),
      CauseImpasse.lienMedia => (
        t.salle.refusLienMedia,
        t.salle.refusLienMediaDetail,
      ),
      CauseImpasse.entreeRefusee => (
        t.salle.refusEntree,
        t.salle.refusEntreeDetail,
      ),
      // Lot salle 3 : la salle etait ouverte ; « Reessayer » rentre avec un
      // nouveau jeton.
      CauseImpasse.connexionPerdue => (t.salle.perdue, t.salle.secours.echec),
      CauseImpasse.retire => (t.salle.retire, t.salle.retireDetail),
      // La seance est finie, le serveur a ferme la salle.
      CauseImpasse.seanceTerminee => (
        t.salle.fermeture.seanceTerminee,
        t.salle.fermeture.seanceTermineeDetail,
      ),
      // Ce qui s'est passe, et quoi faire.
      CauseImpasse.ouverteAilleurs => (
        t.salle.ouverteAilleurs,
        t.salle.ouverteAilleursDetail,
      ),
      // Jamais de coupure brusque ; chaque issue dit ce qui s'est passe et quoi
      // faire.
      CauseImpasse.cedeAutreAppareil => (
        t.salle.passage.cede,
        t.salle.passage.cedeDetail,
      ),
      CauseImpasse.passageRefuse => (
        t.salle.passage.refuse,
        t.salle.passage.refuseDetail,
      ),
      CauseImpasse.passageSansReponse => (
        t.salle.passage.sansReponse,
        t.salle.passage.sansReponseDetail,
      ),
      CauseImpasse.passageAnnule => (
        t.salle.passage.annule,
        t.salle.passage.annuleDetail,
      ),
    };

    // C7-BUGS 4 (directeur, 01/12/2026 : « j'ai interdit ces elements mobiles
    // qui s'etirent sur web ») : la colonne de l'impasse garde la largeur
    // d'un ecran resultat (`AppPage.largeurEtatVide`, celle d'EcranResultat) ;
    // a 1280, « Reessayer » prenait toute la largeur de la fenetre.
    return Center(
      // Telephone couche, texte agrandi : « Reessayer » passait sous l'ecran ;
      // la page defile.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        // SALLE-1B et C7-BUGS 4 : une fenetre centree a la largeur d'un ecran
        // resultat, jamais deux boutons etires sur un ordinateur.
        child: ConstrainedBox(
          key: const ValueKey<String>('salle-impasse-fenetre'),
          constraints: const BoxConstraints(maxWidth: AppPage.largeurEtatVide),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                dit.$1,
                textAlign: TextAlign.center,
                style: _encreSalle(context, textes.titleMedium),
              ),
              Ecart.vSm,
              Text(
                dit.$2,
                textAlign: TextAlign.center,
                style: _encreSalle(context, textes.bodyMedium),
              ),
              if (cause == CauseImpasse.acces)
                if (_mentionAcces(detail)
                    case final String mention) ...<Widget>[
                  Ecart.vXs,
                  Text(
                    mention,
                    textAlign: TextAlign.center,
                    style: _encreSalle(context, textes.bodySmall),
                  ),
                ],
              Ecart.vXxl,
              // Une seule action principale : reessayer quand cela a un sens,
              // rentrer sinon. Un refus d'acces ne se reessaye pas, l'heure
              // n'aura pas change.
              if (cause.seReessaye) ...<Widget>[
                ActionPrincipale(
                  libelle: t.commun.reessayer,
                  onPress: () => unawaited(onReessayer()),
                ),
                Ecart.vMd,
                ActionPrincipale(
                  libelle: t.salle.retourAccueil,
                  onPress: onRentrer,
                  niveau: NiveauAction.secondaire,
                ),
              ] else
                ActionPrincipale(
                  libelle: t.salle.retourAccueil,
                  onPress: onRentrer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le chemin du point de fin de seance de [seanceId], ou `null` s'il ne peut
/// pas s'ouvrir : seance inconnue, ou aucune route du [routeur] ne le reconnait.
@visibleForTesting
String? cheminPointOuvrable(RouteConfiguration routeur, String seanceId) {
  if (seanceId.isEmpty) return null;
  final String chemin = Routes.pointSeancePour(seanceId);
  return routeur.findMatch(Uri.parse(chemin)).isEmpty ? null : chemin;
}

/// La preparation de l'enseignant sur les vraies lectures : le pre-vol
/// (`preVolProvider`, seul chemin), la connectivite, et la preparation de la
/// seance deja affichee dans la Classe. Aucun jeton n'est demande ici.
class _PreparationBranchee extends ConsumerWidget {
  const _PreparationBranchee({
    required this.groupeId,
    required this.seanceId,
    required this.onEntrer,
    required this.onRetour,
  });

  final String? groupeId;

  /// La seance : la position de reprise se lit par elle, pour le remplacant qui
  /// n'a pas recu la Classe.
  final String seanceId;
  final VoidCallback onEntrer;
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> horsLigne = ref.watch(horsLigneProvider);
    final String? groupe = groupeId;
    final PreparationSeance? preparation = groupe == null
        ? null
        : ref.watch(preparationSeanceProvider(groupe));
    // « On reprend page N », lue au serveur par la seance, pour le titulaire
    // comme pour le remplacant.
    final int? pageReprise =
        preparation?.pageReprise ??
        ref.watch(pageRepriseSeanceProvider(seanceId)).value;
    return PageShell(
      defilante: false,
      actionsCoquille: false,
      // La preparation porte son propre message hors ligne (L3-07-reprise).
      bandeauHorsLigne: const SizedBox.shrink(),
      child: PreparationEnseignant(
        resultat: ref.watch(preVolProvider).value,
        reseau: switch (horsLigne.value) {
          null => horsLigne.hasError ? ReseauPreparation.bonne : null,
          true => ReseauPreparation.horsLigne,
          false => ReseauPreparation.bonne,
        },
        contexte: ContextePreparation(
          support: preparation?.supportPrevu,
          reprise:
              preparation?.positionReprise ??
              (pageReprise == null
                  ? null
                  : t.cahierC1.onReprendPage(page: pageReprise)),
        ),
        onEntrer: onEntrer,
        onRetour: onRetour,
        onReessayer: () => ref.invalidate(preVolProvider),
      ),
    );
  }
}

/// La preparation de l'eleve sur les vraies lectures : le pre-vol
/// (`preVolProvider`, seul chemin) et la connectivite (une erreur de lecture
/// vaut « en ligne »). Aucun jeton n'est demande ici.
class _PreparationEleveBranchee extends ConsumerWidget {
  const _PreparationEleveBranchee({
    required this.guidee,
    required this.onEntrer,
    required this.onRetour,
  });

  final bool guidee;
  final void Function({required bool sansMicro}) onEntrer;
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> horsLigne = ref.watch(horsLigneProvider);
    return PageShell(
      defilante: false,
      actionsCoquille: false,
      // La preparation porte son propre message hors ligne (L3-07-reprise).
      bandeauHorsLigne: const SizedBox.shrink(),
      child: PreparationEleve(
        guidee: guidee,
        resultat: ref.watch(preVolProvider).value,
        reseau: switch (horsLigne.value) {
          null => horsLigne.hasError ? ReseauPreparation.bonne : null,
          true => ReseauPreparation.horsLigne,
          false => ReseauPreparation.bonne,
        },
        onEntrer: () => onEntrer(sansMicro: false),
        onContinuerSansMicro: () => onEntrer(sansMicro: true),
        onRetour: onRetour,
        onReessayer: () => ref
          ..invalidate(preVolProvider)
          ..invalidate(horsLigneProvider),
      ),
    );
  }
}

/// Un style de texte avec l'encre du registre `salle` (`surfaceInverse`), pour
/// tous les roles : le style du theme porte l'encre des surfaces claires,
/// sombre sur sombre en clair, clair sur clair en sombre.
TextStyle _encreSalle(BuildContext context, TextStyle? style) =>
    AppPalette.of(context).surfaceInverse.applyTo(style ?? const TextStyle());

/// La mention permanente se lit sur le fond de la salle.
///
/// `PermanentNotice` n'a aucun parametre et ecrit en `inkMuted`, l'encre
/// secondaire des surfaces claires : grise sur le fond sombre de la salle en
/// clair, peu lisible dans les deux themes. Plutot que de toucher son API, la
/// salle lui prete, pour ses descendants seulement, une palette dont l'encre
/// secondaire est celle du registre `salle` (`surfaceInverse`), comme
/// `_encreSalle` pour les autres textes. Aucune couleur nouvelle.
class _EncreDeLaSalle extends StatelessWidget {
  const _EncreDeLaSalle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = AppPalette.of(context);
    final List<ThemeExtension<ThemeExtension<dynamic>>> extensions =
        <ThemeExtension<ThemeExtension<dynamic>>>[
          ...theme.extensions.values
              .where((ThemeExtension<dynamic> e) => e is! AppPalette)
              .cast<ThemeExtension<ThemeExtension<dynamic>>>(),
          palette.copyWith(
            inkMuted: AppInkColor(palette.surfaceInverse.onBackground),
          ),
        ];
    return Theme(
      data: theme.copyWith(extensions: extensions),
      child: child,
    );
  }
}

/// Un composant partage fait pour une surface claire se pose, pour l'eleve en
/// Mode Accessibilite, sur la surface des vignettes (`surfaceSunken`), comme la
/// colonne de presence du controleur.
class _SurLaSalle extends StatelessWidget {
  const _SurLaSalle({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    final AppColorPair sunken = AppPalette.of(context).surfaceSunken;
    return DecoratedBox(
      decoration: sunken.decoration(),
      child: IconTheme.merge(
        data: IconThemeData(color: sunken.onBackground),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: child,
        ),
      ),
    );
  }
}
