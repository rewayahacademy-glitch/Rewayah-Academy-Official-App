/// Les capacites de la personne connectee, pour la gestion des eleves
/// (CONTRAT-V1 section 2.2).
///
/// Un widget lit une capacite, jamais un role : `capacitesDirectionProvider`,
/// jamais `sessionProvider.role`. Le serveur decide (`public.mes_capacites()`),
/// l'ecran n'en cache que ce que le serveur a deja refuse ; un retrait vaut a
/// la lecture suivante (rien dans le jeton).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session_controleur.dart';
import '../session/session_state.dart';

/// Une valeur par code du catalogue des capacites (section 2.2).
enum CapaciteDirection {
  /// Voir les demandes, les inscriptions interrompues, les refus.
  inscriptionsVoir('inscriptions.voir'),

  /// Accepter, refuser, annuler une decision, accepter et placer.
  inscriptionsDecider('inscriptions.decider'),

  /// Ecrire a une famille en demande, demander des precisions.
  inscriptionsContacter('inscriptions.contacter'),

  /// Envoyer et relancer une invitation.
  inscriptionsInviter('inscriptions.inviter'),

  /// Voir les listes Eleves et Familles, le dossier, le journal.
  elevesVoir('eleves.voir'),

  /// Voir courriel, telephone et WhatsApp d'une famille.
  elevesVoirContact('eleves.voir_contact'),

  /// Enregistrer ou annuler le depart date d'un eleve.
  elevesEnregistrerDepart('eleves.enregistrer_depart'),

  /// Voir les signalements d'un eleve.
  elevesSignalements('eleves.signalements'),

  /// Clore ou transmettre un signalement.
  elevesTraiterSignalements('eleves.traiter_signalements'),

  /// Ecrire une note interne.
  elevesNoter('eleves.noter'),

  /// Accorder ou terminer une pause.
  elevesPause('eleves.pause'),

  /// Suspendre par decision de la direction.
  elevesSuspendre('eleves.suspendre'),

  /// Radier, reinscrire.
  elevesRadier('eleves.radier'),

  /// Changer le titulaire d'une famille.
  elevesChangerTitulaire('eleves.changer_titulaire'),

  /// Voir les classes, leurs places, les classes et enseignants conseilles.
  classesVoir('classes.voir'),

  /// Placer un eleve, en placer plusieurs, le retirer d'une classe.
  classesPlacer('classes.placer'),

  /// Transferer un eleve vers une classe parallele.
  classesTransferer('classes.transferer'),

  /// Creer, clore, fusionner une classe, changer d'enseignant ou de creneau.
  classesGerer('classes.gerer'),

  /// Fixer la date d'une seance reportee, designer un remplacant (CL-S3).
  seancesGerer('seances.gerer'),

  /// Organiser une classe d'evaluation.
  evaluationOrganiser('evaluation.organiser'),

  /// Evaluer un eleve.
  evaluationEvaluer('evaluation.evaluer'),

  /// Rendre un resultat visible de la famille.
  evaluationPublier('evaluation.publier'),

  /// Voir ce que doit un eleve, une famille.
  argentVoir('argent.voir'),

  /// Consigner un paiement recu.
  argentEncaisser('argent.encaisser'),

  /// Decider un remboursement.
  argentRembourser('argent.rembourser'),

  /// Accorder une bourse, un tarif particulier.
  argentTarifs('argent.tarifs'),

  /// Annuler une facture, regler une dette.
  argentAnnulerFacture('argent.annuler_facture'),

  /// Ecrire a une famille au nom de l'equipe.
  messagesEcrireFamilles('messages.ecrire_familles'),

  /// Publier une annonce.
  messagesAnnoncer('messages.annoncer'),

  /// Voir les messages ou un contact a ete masque.
  messagesSignalementsContact('messages.signalements_contact'),

  /// Lire un fil enseignant-famille sur litige (lecture tracee).
  messagesLireLitige('messages.lire_litige'),

  /// Voir les collaborateurs et leurs capacites.
  equipeVoir('equipe.voir'),

  /// Inviter un collaborateur, revoquer une invitation.
  equipeInviter('equipe.inviter'),

  /// Donner et retirer une capacite.
  equipeCapacites('equipe.capacites'),

  /// Attribuer le dossier d'une famille a un collaborateur.
  equipeAttribuerDossiers('equipe.attribuer_dossiers'),

  /// Se declarer responsable d'un dossier libre.
  equipePrendreDossier('equipe.prendre_dossier'),

  /// Regler qui recoit quelle alerte.
  equipeNotifications('equipe.notifications'),

  /// Corriger un compte (K1 a K5).
  comptesCorriger('comptes.corriger'),

  /// Fusionner deux comptes.
  comptesFusionner('comptes.fusionner'),

  /// Supprimer des comptes.
  comptesSupprimer('comptes.supprimer'),

  /// Importer des inscrits.
  comptesImporter('comptes.importer'),

  /// Activer les classes mixtes pour les enfants.
  reglagesMixiteEnfants('reglages.mixite_enfants'),

  /// Les autres reglages.
  reglagesGeneraux('reglages.generaux');

  const CapaciteDirection(this.code);

  /// Le code du catalogue serveur (`eleves.voir`).
  final String code;
}

/// Ce que la personne connectee peut faire.
@immutable
class CapacitesDirection {
  /// Cree un ensemble de capacites.
  const CapacitesDirection({
    this.superAdministrateur = false,
    this.codes = const <String>{},
    this.missionCandidatures = false,
  });

  /// Aucune capacite : la valeur sure tant que rien n'est lu.
  static const CapacitesDirection aucune = CapacitesDirection();

  /// Lit la reponse de `mes_capacites()`. Une reponse illisible vaut aucune
  /// capacite, jamais toutes.
  factory CapacitesDirection.depuisJson(Object? json) {
    if (json is! Map) {
      return aucune;
    }
    final Object? liste = json['capacites'];
    return CapacitesDirection(
      superAdministrateur: json['superAdministrateur'] == true,
      codes: Set<String>.unmodifiable(<String>{
        if (liste is List)
          for (final Object? c in liste)
            if (c is String) c,
      }),
      missionCandidatures: json['missionCandidatures'] == true,
    );
  }

  /// Vrai pour un compte `admin` : toutes les capacites, toujours.
  final bool superAdministrateur;

  /// Les codes que le serveur a rendus.
  final Set<String> codes;

  /// EQUIPE-UNE-ENTREE : vrai si la personne porte une mission active, le seul
  /// droit sur les candidatures des enseignants (CONTRAT-V1 §2.3). Ce n'est pas
  /// une capacite du catalogue : le serveur le dit a part (`mes_capacites`), et
  /// chaque lecture des candidatures garde sa propre barriere.
  final bool missionCandidatures;

  /// Vrai si la personne a cette capacite.
  bool a(CapaciteDirection c) => superAdministrateur || codes.contains(c.code);

  /// Vrai si la personne a au moins une de ces capacites.
  bool aUneDe(Iterable<CapaciteDirection> cs) => cs.any(a);

  /// Vrai si la personne n'a aucune capacite (ni super administrateur).
  bool get vide => !superAdministrateur && codes.isEmpty;

  /// Vrai si quelque chose ouvre une page de la direction : une capacite, ou une
  /// mission sur les candidatures.
  bool get ouvreLeBureau => !vide || missionCandidatures;
}

/// La lecture des capacites : `public.mes_capacites()`.
abstract interface class PortCapacitesDirection {
  /// Lit les capacites de la personne connectee.
  Future<CapacitesDirection> lire();
}

/// Le port par defaut : aucune capacite. `main.dart` le remplace par
/// l'adaptateur Supabase ; sans surcharge, rien n'est ouvert.
class _SansCapacites implements PortCapacitesDirection {
  const _SansCapacites();

  @override
  Future<CapacitesDirection> lire() async => CapacitesDirection.aucune;
}

/// Le port des capacites (surcharge a la racine de l'application).
final Provider<PortCapacitesDirection> portCapacitesDirectionProvider =
    Provider<PortCapacitesDirection>((Ref ref) => const _SansCapacites());

/// Les capacites de la personne connectee. Relues a chaque changement de
/// session ; a invalider a la reception de la notification
/// `capacites_changees`.
final FutureProvider<CapacitesDirection> capacitesDirectionProvider =
    FutureProvider<CapacitesDirection>((Ref ref) {
      ref.watch(sessionProvider.select((SessionState s) => s.profileId));
      return ref.watch(portCapacitesDirectionProvider).lire();
    });
