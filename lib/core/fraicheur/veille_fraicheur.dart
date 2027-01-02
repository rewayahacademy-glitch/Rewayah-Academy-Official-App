// La veille de fraicheur : un seul service, ouvert des qu'une personne est
// connectee, ferme a la deconnexion, qui invalide les lectures Riverpod de la
// famille concernee a chaque signal du serveur. Au retour du reseau, il se
// reabonne et relit tout (ligne 2).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../features/acces_finance/acces_finance.dart' show monAccesProvider;
import '../../features/accueil_adulte/accueil_adulte_page.dart'
    show accueilAdulteProvider;
import '../../features/accueil_famille/accueil_famille_page.dart'
    show classeDeLEleveProvider;
import '../../features/admin_demandes_creneaux/demande_entiere.dart'
    show demandeEntiereProvider;
import '../../features/admin_eleves/requete_eleves.dart'
    show elevesPremierePageProvider;
import '../../features/admin_familles/familles_donnees.dart'
    show familleProvider, famillesChoixProvider;
import '../../features/admin_familles/requete_familles.dart'
    show famillesPremierePageProvider;
import '../../features/admin_inscriptions/etat_inscriptions.dart'
    show dossierInscriptionProvider, pageArriveesProvider;
import '../../features/admin_personnes/dossier/fournisseurs_dossier.dart'
    show conseilsEleveProvider, dossierEleveProvider, familleDossierProvider;
import '../../features/classe_tuteur/contexte_classe.dart'
    show contexteClasseProvider;
import '../../features/classe_tuteur/planning_classe_page.dart'
    show planningClasseProvider;
import '../../features/com_annonces/port_annonces.dart'
    show annoncesDeClasseProvider;
import '../../features/com_annonces/port_annonces_direction.dart'
    show mesAnnoncesProvider;
import '../../features/com_messages/non_lus_messages.dart'
    show nonLusMessagesProvider;
import '../../features/compte/donnees_compte.dart' show accesFoyerProvider;
import '../../features/dossier/apprenants_demande.dart'
    show apprenantsDemandeProvider, demandeFamilleProvider;
import '../../features/foyer/foyer_page.dart' show classesMembreProvider;
import '../../features/foyer/invitation_conjoint.dart'
    show invitationRecueProvider;
import '../../features/ma_classe_adulte/ma_classe_adulte_page.dart'
    show maClasseAdulteProvider;
import '../../features/notifications/notifications_page.dart'
    show notificationsTuteurProvider;
import '../accessibilite/port_reponse_presentation.dart'
    show demandesPresentationProvider;
import '../admin/fiche_eleve_direction.dart' show ficheEleveDirectionProvider;
import '../admin/port_classes_admin.dart' show pageClassesAdminProvider;
import '../admin/port_planning_direction.dart' show planningSemaineProvider;
import '../admin/port_remplacements_direction.dart'
    show remplacementsSemaineProvider;
import '../admin/port_seances_reportees.dart' show seancesReporteesProvider;
import '../admin/service_groupes.dart'
    show groupesProvider, membresGroupeProvider;
import '../admin/service_plan_classe.dart' show placementsAFaireProvider;
import '../alertes/port_alertes.dart' show alertesProvider;
import '../appairage/service_appairage.dart'
    show appareilsDuFoyerProvider, elevesDuFoyerProvider;
import '../apprendre/documents_apprendre.dart'
    show
        documentsApprendreProvider,
        documentsDeLaClasseProvider,
        rayonsApprendreProvider;
import '../attente_classe/modele_attente.dart' show suivisAttenteProvider;
import '../calendrier/port_calendrier.dart'
    show filePausesProvider, lecturePausesProvider;
import '../candidature/entretien_candidat.dart' show monEntretienProvider;
import '../capacites/consentements_supabase.dart' show accordsTitulaireProvider;
import '../capacites/paiements_attendus.dart'
    show paiementsAttendusProvider, paiementsClasseProvider;
import '../capacites/port_recharge_foyer.dart'
    show beneficiairesRechargeProvider;
import '../communications/visibilite_onglet.dart';
import '../cours_direct/cours_direct.dart' show coursDirectProvider;
import '../dossier/service_dossier.dart' show etatDossierProvider;
import '../enseignant/eleves_a_savoir.dart';
import '../enseignant/port_remplacements.dart' show offresCommunesProvider;
import '../enseignant/service_enseignant.dart';
import '../foyer/selection_eleve.dart' show profilsElevesFoyerProvider;
import '../gestion_eleves/absences_eleve.dart';
import '../gestion_eleves/corrections_dossier.dart' show relanceFamilleProvider;
import '../gestion_eleves/dossier_classe.dart' show dossierClasseProvider;
import '../gestion_eleves/lecture_classes.dart'
    show horairesClassesProvider, listeClassesProvider;
import '../gestion_eleves/port_compteurs.dart'
    show compteursGestionProvider, nombreNomsAVerifierProvider;
import '../gestion_eleves/port_demandes_creneaux.dart'
    show
        demandesCreneauxProvider,
        groupesCreneauxProvider,
        nombreDemandesCreneauxATraiterProvider;
import '../gestion_eleves/port_vitrine_direction.dart'
    show fileChoixClasseProvider;
import '../gestion_eleves/reponse_geste.dart' show gestesAboutis;
import '../observabilite/journal_dev.dart';
import '../observabilite/supervision.dart';
import '../offres/port_frise_demande.dart' show frisesDemandesProvider;
import '../offres/port_suivi_demandes.dart' show suiviDemandesProvider;
import '../offres/service_offres.dart'
    show parcoursFoyerProvider, reglesAcademieProvider;
import '../planning/service_planning.dart' show seancesProvider;
import '../point_seance/lecon_du_jour.dart' show leconDuJourProvider;
import '../point_seance/port_point_seance.dart'
    show etatsPointsProvider, historiqueSeancesProvider;
import '../priere/service_priere.dart' show pausePrevueProvider;
import '../reseau/service_reseau.dart';
import '../salle_attente/port_salle_attente.dart'
    show enseignantEnClasseProvider;
import '../seance_famille/port_seances_famille.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../suivi/ma_progression.dart' show maProgressionProvider;
import '../suivi/port_messages_academie.dart' show messagesAcademieProvider;
import '../suivi/service_suivi.dart';
import '../tc_bibliotheque/donnees_catalogue.dart'
    show donneesCatalogueProvider;
import '../tc_groupe/port_groupes.dart';
import '../tc_horloge/port_horloge_seance.dart' show horlogeGroupeProvider;
import '../theme/app_delais.dart';
import 'generation_veille.dart';
import 'port_veille.dart';
import 'relectures_accueil.dart' show aleaRelecture;

/// Les lectures de chaque famille : ce que la veille invalide quand le
/// serveur signale un changement. **Toute nouvelle lecture des classes ou des
/// seances s'ajoute ICI**, comme `memoiresDeSalle` pour la memoire de la
/// salle : c'est la seule liste qui decide de ce qui se met a jour sans geste.
final Map<FamilleLecture, List<void Function(Ref)>>
lecturesVeillees = <FamilleLecture, List<void Function(Ref)>>{
  FamilleLecture.classes: <void Function(Ref)>[
    (Ref ref) => ref.invalidate(mesGroupesProvider),
    (Ref ref) => ref.invalidate(groupeProvider),
    (Ref ref) => ref.invalidate(classesMembreProvider),
    (Ref ref) => ref.invalidate(classeDeLEleveProvider),
    (Ref ref) => ref.invalidate(contexteClasseProvider),
    (Ref ref) => ref.invalidate(maClasseAdulteProvider),
    // L'accueil de l'adulte porte sa classe et « Rejoindre » ; la lumiere
    // d'appel l'ecoute sans arret, il ne se relirait jamais seul.
    (Ref ref) => ref.invalidate(accueilAdulteProvider),
    (Ref ref) => ref.invalidate(groupesEnseignantProvider),
    (Ref ref) => ref.invalidate(membresGroupeEnseignantProvider),
    // Un profil retire par la direction quitte ses classes ; une session
    // deja ouverte le montrait jusqu'a la reconnexion. Relus aussi au
    // retour sur un onglet ou dans l'application, et a « tirer pour
    // rafraichir » (relecture generale).
    (Ref ref) => ref.invalidate(elevesDuFoyerProvider),
    // Entrer dans une classe ou en sortir change ce qui reste a payer.
    (Ref ref) => ref.invalidate(paiementsAttendusProvider),
    (Ref ref) => ref.invalidate(paiementsClasseProvider),
    // L'accueil de l'eleve en Interface guidee (classe et prochaine
    // seance), sur l'appareil appaire comme ailleurs : une lecture a
    // portee, qui suit le rang de la veille.
    (Ref ref) => ref.read(generationVeilleProvider.notifier).avancer(),
  ],
  FamilleLecture.seances: <void Function(Ref)>[
    // L'historique : le mois montre, le nombre de cours de chaque enfant, le
    // cours ouvert. Seul ce qui est a l'ecran se relit.
    (Ref ref) => ref.invalidate(moisDeCoursProvider),
    (Ref ref) => ref.invalidate(nombresDeCoursProvider),
    (Ref ref) => ref.invalidate(coursDuSuiviProvider),
    (Ref ref) => ref.invalidate(prochaineSeanceProvider),
    (Ref ref) => ref.invalidate(derniereSeanceProvider),
    // « La derniere fois », la page ou l'on reprend et le chemin : ce que le
    // point de fin de seance ecrit.
    (Ref ref) => ref.invalidate(historiqueSeancesProvider),
    (Ref ref) => ref.invalidate(leconDuJourProvider),
    (Ref ref) => ref.invalidate(maProgressionProvider),
    (Ref ref) => ref.invalidate(planningClasseProvider),
    (Ref ref) => ref.invalidate(seancesProvider),
    (Ref ref) => ref.invalidate(seancesEnseignantProvider),
    (Ref ref) => ref.invalidate(rosterSeanceProvider),
    (Ref ref) => ref.invalidate(elevesASavoirProvider),
    // Une seance qui se termine attend son point : le bouton de l'accueil
    // et « A terminer » le disent sans geste.
    (Ref ref) => ref.invalidate(aTerminerProvider),
    (Ref ref) => ref.invalidate(etatsPointsProvider),
    (Ref ref) => ref.invalidate(accueilAdulteProvider),
    (Ref ref) => ref.read(generationVeilleProvider.notifier).avancer(),
  ],
  // Lignes 12 et 14 : la liste du centre de notifications porte aussi le
  // point de non-lus de la cloche (`nonLuesProvider`) ; une insertion ou
  // une lecture sur l'autre appareil la fait relire.
  FamilleLecture.notifications: <void Function(Ref)>[
    (Ref ref) => ref.invalidate(notificationsTuteurProvider),
    // Un paiement demande, recu, ou une entree fermee arrive par une
    // notification.
    (Ref ref) => ref.invalidate(paiementsAttendusProvider),
    // Une offre proposee ou prise arrive par une notification
    // (`remplacement_propose`, `remplacement_pris`, posee par le
    // declencheur de remplacements_seance) ; le tableau commun se relit
    // aussitot au lieu d'attendre sa relecture de 30 s. Le signal ne dit
    // pas quel evenement est arrive : toute notification le relit. Sans
    // ecran qui l'ecoute, l'invalidation ne lit rien.
    (Ref ref) => ref.invalidate(offresCommunesProvider),
    // L'enseignant nomme ou designe pendant un cours lit ce cours et
    // « Rejoindre la salle » sans recharger (01/01/2027).
    (Ref ref) => ref.invalidate(seancesEnseignantProvider),
    (Ref ref) => ref.invalidate(groupesEnseignantProvider),
    // La famille l'apprend de meme (`remplacement_pris`) : l'enseignant de la
    // seance se relit.
    (Ref ref) => ref.invalidate(seancesProvider),
    // Une annonce de la classe et un message de l'academie arrivent par une
    // notification : la liste ou elle mene se relit, meme deja ouverte une
    // fois.
    (Ref ref) => ref.invalidate(annoncesDeClasseProvider),
    (Ref ref) => ref.invalidate(messagesAcademieProvider),
  ],
};

/// PE-D12 : ce que la relecture generale relit EN PLUS des familles veillees,
/// quand on tire une page vers le bas (et au retour sur un onglet ou dans
/// l'application, au plus toutes les 10 s). **Jamais sur un signal du serveur**
/// : la veille garde exactement ses familles et ses delais. Une lecture
/// d'accueil qui doit suivre le geste s'ajoute ICI. Sans ecran qui l'ecoute,
/// l'invalidation ne lit rien.
final List<void Function(Ref)> lecturesDuGeste = <void Function(Ref)>[
  // L'accueil du candidat (`/attente`) : son dossier et sa candidature, la
  // demande d'une famille et ses apprenants (comme « Actualiser l'etat du
  // dossier »), son entretien, les annonces de l'academie.
  (Ref ref) => ref.invalidate(etatDossierProvider),
  (Ref ref) => ref.invalidate(demandeFamilleProvider),
  (Ref ref) => ref.invalidate(apprenantsDemandeProvider),
  (Ref ref) => ref.invalidate(monEntretienProvider),
  (Ref ref) => ref.invalidate(mesAnnoncesProvider),
  // Toutes les coquilles : les conversations non lues (icone des messages).
  (Ref ref) => ref.invalidate(nonLusMessagesProvider),
  // L'accueil de la famille : profils, parcours, demandes d'horaire et de
  // presentation, invitation, appareils, accords, acces, regles.
  (Ref ref) => ref.invalidate(profilsElevesFoyerProvider),
  (Ref ref) => ref.invalidate(parcoursFoyerProvider),
  (Ref ref) => ref.invalidate(demandesPresentationProvider),
  (Ref ref) => ref.invalidate(invitationRecueProvider),
  (Ref ref) => ref.invalidate(appareilsDuFoyerProvider),
  (Ref ref) => ref.invalidate(accordsTitulaireProvider),
  (Ref ref) => ref.invalidate(accesFoyerProvider),
  (Ref ref) => ref.invalidate(reglesAcademieProvider),
  // Paiement laisse ouvert : un mois a pu etre paye entre-temps, par l'autre
  // parent ou sur un autre appareil ; il ne se repropose jamais.
  (Ref ref) => ref.invalidate(beneficiairesRechargeProvider),
  (Ref ref) => ref.invalidate(paiementsAttendusProvider),
  (Ref ref) => ref.invalidate(paiementsClasseProvider),
  // La Bibliotheque, chez l'eleve comme chez sa famille : un livre ouvert par
  // la direction, un acces rouvert apres un paiement, se voient au retour, sans
  // relancer l'application.
  (Ref ref) => ref.invalidate(documentsApprendreProvider),
  // Avec elle, l'acces de l'eleve : l'entree en cours rouverte apres un paiement
  // se voit au retour.
  (Ref ref) => ref.invalidate(monAccesProvider),
  (Ref ref) => ref.invalidate(documentsDeLaClasseProvider),
  (Ref ref) => ref.invalidate(rayonsApprendreProvider),
  (Ref ref) => ref.invalidate(donneesCatalogueProvider),
  // La Journee de l'enseignant : la pause de priere prevue d'une seance.
  (Ref ref) => ref.invalidate(pausePrevueProvider),
];

/// Les flux que le geste « tirer pour actualiser » relit, et lui seul : au
/// retour sur un onglet, ils tournent deja. Tout nouveau flux affiche par une
/// page s'ajoute ICI, ou dit pourquoi il n'en a pas besoin dans
/// `test/core/fraicheur/anneau_relit_chaque_page_test.dart`.
final List<void Function(Ref)> fluxRelusAuTirage = <void Function(Ref)>[
  (Ref ref) => ref.invalidate(suivisAttenteProvider),
  (Ref ref) => ref.invalidate(frisesDemandesProvider),
  (Ref ref) => ref.invalidate(suiviDemandesProvider),
  (Ref ref) => ref.invalidate(alertesProvider),
  (Ref ref) => ref.invalidate(horlogeGroupeProvider),
  (Ref ref) => ref.invalidate(enseignantEnClasseProvider),
  (Ref ref) => ref.invalidate(coursDirectProvider),
];

/// Invalide les lectures du geste ([lecturesDuGeste]).
void invaliderLecturesDuGeste(Ref ref) {
  for (final void Function(Ref) invalider in lecturesDuGeste) {
    invalider(ref);
  }
}

/// Les familles a relire pour un signal : la famille de la table, ou toutes
/// quand le canal vient d'etre (re)joint. Pure.
Set<FamilleLecture> famillesPourSignal(SignalVeille signal) => switch (signal) {
  ChangementTable(:final String table) => switch (familleDeLaTable(table)) {
    final FamilleLecture famille => <FamilleLecture>{famille},
    null => const <FamilleLecture>{},
  },
  CanalRejoint() => FamilleLecture.values.toSet(),
};

/// Invalide toutes les lectures d'une famille.
void invaliderFamille(Ref ref, FamilleLecture famille) {
  for (final void Function(Ref) invalider
      in lecturesVeillees[famille] ?? const <void Function(Ref)>[]) {
    invalider(ref);
  }
}

/// Le hasard des relectures de repli, fixe dans les tests.
final Provider<math.Random> hasardVeilleProvider = Provider<math.Random>(
  (Ref ref) => math.Random(),
);

/// La veille de fraicheur. **Montee par `RewayahApp` seulement**, comme les
/// persistances : un ecran teste seul n'ouvre aucun canal.
///
/// Ouverte quand la session porte un profil, fermee (abonnement annule, canal
/// retire) quand il disparait : la veille suit la personne. Chaque signal
/// invalide les lectures de sa famille ; les ecrans qui les regardent relisent
/// sous RLS, et l'objectif mesurable de la fiche (a jour en moins de 3 s sur
/// l'autre appareil, sans geste) tient a la latence du serveur.
///
/// REPLI (25/12/2026) : un reseau qui refuse le temps reel laissait un ecran
/// ouvert sans nouvelle d'une seance annulee ou deplacee. Tant que le canal est
/// absent, et seulement alors, les memes familles se relisent toutes les
/// [AppDelais.repliFraicheur] : ecran vu, appareil en ligne, et serveur qui
/// repond ([PortVeille.serveurRepond]). Une seule relecture prevue a la fois ;
/// le canal rejoint l'annule et relit ce qui a ete manque, a un instant tire au
/// hasard : une panne du temps reel finit pour tous en meme temps. Un canal ferme ou en erreur est rouvert, de plus en plus
/// tard ([AppDelais.reouvertureCanalMin] a [AppDelais.reouvertureCanalMax]).
final Provider<void> veilleFraicheurProvider = Provider<void>((Ref ref) {
  final String? profil = ref.watch(
    sessionProvider.select((SessionState s) => s.profileId),
  );
  if (profil == null) {
    return;
  }
  final PortVeille port = ref.watch(portVeilleProvider);
  final PortVisibilite visibilite = ref.watch(portVisibiliteProvider);
  StreamSubscription<SignalVeille>? abonnement;
  Timer? nonRejointe;
  // Cachee, l'application note la jointure et relit tout une fois, a son
  // retour. Un changement signale par le serveur (une ligne precise) reste relu
  // tout de suite.
  bool visible = visibilite.visible;
  bool aRelireAuRetour = false;
  // Le canal n'est pas (ou plus) rejoint : le repli prend le relais.
  bool canalAbsent = false;
  Timer? repli;
  Timer? fenetreRetour;
  bool retourEnAttente = false;
  Timer? reouverture;
  Timer? stable;
  // La relecture d'un canal retrouve, decalee d'un appareil a l'autre.
  Timer? retrouve;
  bool dejaJoint = false;
  bool reouvrirAuRetour = false;
  Duration attenteReouverture = AppDelais.reouvertureCanalMin;
  final math.Random hasard = ref.watch(hasardVeilleProvider);
  bool ferme = false;
  // Une fois par ouverture de l'application : la suite n'apprend rien.
  bool dejaDit = false;

  void toutRelire() {
    for (final FamilleLecture famille in FamilleLecture.values) {
      invaliderFamille(ref, famille);
    }
  }

  bool horsLigne() => ref.read(horsLigneProvider).value ?? false;

  void arreterRepli() {
    repli?.cancel();
    repli = null;
  }

  // Un canal qui echoue en boucle ne repousse pas le tic deja prevu.
  void armerRepli() {
    if (repli != null || !canalAbsent || !visible || horsLigne()) return;
    late final Timer minuteur;
    minuteur = Timer(AppDelais.repliFraicheur + aleaRelecture(hasard), () async {
      final bool repond = await port.serveurRepond();
      // Entre-temps, le canal a rejoint, l'ecran est cache, le reseau perdu
      // ou la session fermee : ce tic ne vaut plus. Les trois premiers relisent
      // a leur tour ; une session fermee n'a plus rien a relire.
      if (ferme || !identical(repli, minuteur)) return;
      repli = null;
      if (repond) toutRelire();
      armerRepli();
    });
    repli = minuteur;
  }

  // Des retours repetes : une relecture tout de suite, puis au plus une par
  // fenetre ; la derniere n'est pas perdue.
  void relireAuRetour() {
    if (fenetreRetour != null) {
      retourEnAttente = true;
      return;
    }
    toutRelire();
    fenetreRetour = Timer(AppDelais.retourFraicheurMin, () {
      fenetreRetour = null;
      if (!retourEnAttente) return;
      retourEnAttente = false;
      if (visible) {
        relireAuRetour();
      } else {
        aRelireAuRetour = true;
      }
    });
  }

  void surveiller(String statut) {
    if (dejaDit || nonRejointe != null || !Supervision.ecoutee) return;
    nonRejointe = Timer(AppDelais.veilleNonRejointe, () {
      nonRejointe = null;
      // Cachee ou hors ligne, l'absence du canal est normale.
      if (!visible || horsLigne()) return;
      dejaDit = true;
      Supervision.signaler(
        categorie: 'veille',
        message: 'Veille temps reel : canal non rejoint',
        donnees: <String, Object?>{
          'statut': statut,
          'role': ref.read(sessionProvider).role?.name ?? 'inconnu',
        },
      );
    });
  }

  late final void Function() ouvrir;

  // Un canal ferme par le serveur ne se rejoint jamais seul, et un canal que le
  // serveur dit en erreur peut rester joint sans plus rien livrer : sans
  // nouvelle jointure, on en ouvre un autre, de plus en plus tard.
  void rouvrirPlusTard() {
    if (reouverture != null) return;
    final Duration delai = attenteReouverture;
    final Duration double = delai * 2;
    attenteReouverture = double > AppDelais.reouvertureCanalMax
        ? AppDelais.reouvertureCanalMax
        : double;
    reouverture = Timer(delai + aleaRelecture(hasard), () {
      reouverture = null;
      // Hors ligne, le retour du reseau rouvre ; cachee, le retour a l'ecran.
      if (horsLigne()) return;
      if (visible) {
        ouvrir();
      } else {
        reouvrirAuRetour = true;
      }
    });
  }

  ouvrir = () {
    reouverture?.cancel();
    reouverture = null;
    reouvrirAuRetour = false;
    unawaited(abonnement?.cancel());
    // 27/10/2026 : le temps reel n'avait pas prevenu un appareil, sans trace. Un
    // canal qui ne se rejoint pas se dit desormais a la supervision, avec le
    // role seulement (jamais une personne). Sans supervision demarree (tests,
    // poste sans DSN), rien a prevenir.
    nonRejointe?.cancel();
    nonRejointe = null;
    surveiller('ouverture');
    // Un tic deja prevu garde son heure : des reouvertures repetees ne le
    // repoussent pas.
    canalAbsent = true;
    armerRepli();
    abonnement = port.ecouter().listen(
      (SignalVeille signal) {
        if (signal is CanalRejoint) {
          nonRejointe?.cancel();
          nonRejointe = null;
          final bool perdu = dejaJoint && canalAbsent;
          dejaJoint = true;
          canalAbsent = false;
          reouverture?.cancel();
          reouverture = null;
          reouvrirAuRetour = false;
          // L'attente ne repart de zero qu'apres un canal reste joint : un
          // canal qui se joint et tombe en boucle ne fait pas tout relire.
          stable ??= Timer(AppDelais.rejointeMessagesMin, () {
            stable = null;
            attenteReouverture = AppDelais.reouvertureCanalMin;
          });
          arreterRepli();
          if (!visible) {
            aRelireAuRetour = true;
            return;
          }
          if (perdu) {
            retrouve ??= Timer(aleaRelecture(hasard), () {
              retrouve = null;
              if (visible) {
                toutRelire();
              } else {
                aRelireAuRetour = true;
              }
            });
            return;
          }
        }
        for (final FamilleLecture famille in famillesPourSignal(signal)) {
          invaliderFamille(ref, famille);
        }
      },
      onError: (Object erreur) {
        journalDev('Veille de fraicheur en erreur : ${erreur.runtimeType}');
        // Un telephone qui se met en veille coupe le canal, qui se rejoint
        // seul : seul un canal qui reste coupe se dit a la supervision.
        if (erreur is ErreurCanalVeille) {
          surveiller(erreur.statut);
          canalAbsent = true;
          armerRepli();
          stable?.cancel();
          stable = null;
          rouvrirPlusTard();
        }
      },
      // Un port muet (tests, demonstration) n'a rien a relayer.
      onDone: () {
        canalAbsent = false;
        arreterRepli();
      },
    );
  };

  ouvrir();
  final StreamSubscription<bool> vue = visibilite.changements().listen((
    bool v,
  ) {
    visible = v;
    if (!v) {
      // Cachee, plus aucun tic ; sans canal, le retour relit une fois.
      arreterRepli();
      if (canalAbsent) aRelireAuRetour = true;
      return;
    }
    if (aRelireAuRetour) {
      aRelireAuRetour = false;
      relireAuRetour();
    }
    if (reouvrirAuRetour) ouvrir();
    armerRepli();
  });
  ref.onDispose(() {
    ferme = true;
    arreterRepli();
    fenetreRetour?.cancel();
    reouverture?.cancel();
    stable?.cancel();
    retrouve?.cancel();
    nonRejointe?.cancel();
    unawaited(vue.cancel());
    unawaited(abonnement?.cancel());
  });

  // Ligne 2 : au retour du reseau, re-souscription et relecture de tout, car
  // ce qui a change pendant la coupure n'a pas ete signale.
  ref.listen<AsyncValue<bool>>(horsLigneProvider, (
    AsyncValue<bool>? avant,
    AsyncValue<bool> apres,
  ) {
    final bool etaitHorsLigne = avant?.value ?? false;
    final bool estHorsLigne = apres.value ?? false;
    if (estHorsLigne) {
      arreterRepli();
      // Le retour du reseau relit deja tout.
      retrouve?.cancel();
      retrouve = null;
    }
    if (etaitHorsLigne && !estHorsLigne) {
      ouvrir();
      if (visible) {
        toutRelire();
      } else {
        aRelireAuRetour = true;
      }
    }
  });
});

// Apres un geste de la gestion des eleves (placer, creer une classe depuis des
// demandes, transferer, corriger, prendre en charge, pause...), les listes
// Eleves, Familles, Classes, Demandes, Arrivees, le dossier de l'eleve, le
// dossier de la classe et les compteurs de la barre se relisent ensemble.
//
// UN seul endroit : la liste [lecturesApresGeste]. Les ecrans n'y recopient
// rien. Les gestes qui passent par `appelerGeste` (et les quelques adaptateurs
// qui ne passent pas par lui) emettent [signalerGeste] ; le relais
// [relaisGestesProvider], monte par `RewayahApp`, appelle [apresGeste]. Une
// lecture qu'aucun ecran ne regarde n'est pas relue (Riverpod la marque
// seulement a relire) : le cout d'un geste reste celui des listes affichees.

/// Ce qu'un geste de la gestion des eleves peut changer : **toute nouvelle
/// liste ou tout nouveau compteur de la direction qui montre un eleve, une
/// famille, une classe ou une demande s'ajoute ICI**, et nulle part ailleurs.
final List<ProviderOrFamily> lecturesApresGeste = <ProviderOrFamily>[
  // La barre laterale : ses pastilles.
  compteursGestionProvider,
  nombreNomsAVerifierProvider,
  nombreDemandesCreneauxATraiterProvider,
  // Eleves, Familles, Arrivees : les listes et leurs dossiers.
  elevesPremierePageProvider,
  dossierEleveProvider,
  ficheEleveDirectionProvider,
  conseilsEleveProvider,
  // Ce qui manque et la derniere relance.
  relanceFamilleProvider,
  famillesPremierePageProvider,
  famillesChoixProvider,
  familleProvider,
  familleDossierProvider,
  pageArriveesProvider,
  dossierInscriptionProvider,
  // Classes : la liste, les horaires, le dossier d'une classe, ses membres,
  // les placements a faire.
  groupesProvider,
  pageClassesAdminProvider,
  listeClassesProvider,
  horairesClassesProvider,
  dossierClasseProvider,
  membresGroupeProvider,
  // Les absences annoncees des eleves, et le planning qui les dit.
  absencesEleveProvider,
  planningSemaineProvider,
  remplacementsSemaineProvider,
  seancesReporteesProvider,
  placementsAFaireProvider,
  // Demandes de creneaux et choix de classe de la vitrine.
  demandesCreneauxProvider,
  groupesCreneauxProvider,
  demandeEntiereProvider,
  fileChoixClasseProvider,
  // Pauses.
  filePausesProvider,
  lecturePausesProvider,
];

/// Relit tout ce qu'un geste peut avoir change. [invalider] est
/// `ref.invalidate`, d'un `Ref` comme d'un `WidgetRef`.
void apresGeste(void Function(ProviderOrFamily) invalider) {
  for (final ProviderOrFamily p in lecturesApresGeste) {
    invalider(p);
  }
}

/// Le relais : a chaque [signalerGeste], [apresGeste]. **Monte par
/// `RewayahApp` seulement**, comme la veille de fraicheur.
final Provider<void> relaisGestesProvider = Provider<void>((Ref ref) {
  void relire() => apresGeste(ref.invalidate);
  gestesAboutis.addListener(relire);
  ref.onDispose(() => gestesAboutis.removeListener(relire));
});
