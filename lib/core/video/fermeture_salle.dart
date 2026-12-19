import 'dart:async';

import '../observabilite/journal_dev.dart';
import 'video_session_provider.dart';

/// FERMETURE-SALLE (decision du directeur du 11/11/2026, seconde moitie du
/// defaut SEC-1 de `docs/current/salle/CONSTAT.md`, journal D-018).
///
/// Apres le depart de l'enseignant et un delai de grace, le serveur retire
/// aux eleves le droit de publier ; quand la seance est finie et que
/// l'enseignant n'est plus la, il ferme la salle pour tous.
///
/// **L'application ne decide rien.** Elle remarque seulement deux moments
/// (l'enseignant n'est plus dans la salle alors que le micro de l'eleve est
/// permis ; la fin du depassement autorise est passee) et demande alors au
/// serveur de relire la regle (`create-room-token`, action `verifier_salle`).
/// Le serveur relit lui-meme la salle chez LiveKit et la seance en base, et
/// applique a toute la salle. Une application qui ne demande rien n'y gagne
/// rien : la tache planifiee du serveur fait le meme passage chaque minute.

/// Le role du jeton d'un eleve (metadonnees signees).
const String roleQuiAttend = 'student';

/// Vrai quand le serveur vient de fermer le droit de publier d'un eleve
/// **parce que son enseignant n'est plus dans la salle** : le droit etait
/// ouvert ([avant]), il est ferme et en attente ([apres]), et l'enseignant ne
/// figure pas parmi les participants.
///
/// Une recitation (« Faire reciter ») ferme aussi le micro des camarades,
/// mais elle ne tient que tant que l'enseignant est dans la salle : elle ne
/// se confond donc pas avec ce cas.
bool microFermeSansEnseignant({
  required AccesSalle? avant,
  required AccesSalle apres,
  required bool enseignantPresent,
}) =>
    avant != null &&
    avant.capacites.peutPublier &&
    !apres.capacites.peutPublier &&
    apres.publicationDifferee &&
    !enseignantPresent;

/// FERMETURE-15 (revue du pilote du 04/12/2026, point 10) : le serveur a
/// refuse la verification parce que la porte de cette seance est fermee pour
/// de bon (« seance close », « salle fermee » : seance finie, annulee,
/// reportee, acces retire). Ce n'est ni une panne ni une reponse a attendre :
/// la seance est finie pour cette personne. Preuve en production : la seance
/// 05deefe6 du 03/12 a recu 182 refus 403, un par minute, de 16 h a 19 h 30.
class FinDefinitiveSalle implements Exception {
  /// [motif] : celui que le serveur a donne (`terminee`, `annulee`...), s'il
  /// en a donne un.
  const FinDefinitiveSalle([this.motif]);

  /// Le motif du refus, tel que le serveur l'a ecrit.
  final String? motif;

  @override
  String toString() => 'FinDefinitiveSalle(${motif ?? 'sans motif'})';
}

/// Les motifs de refus qui ferment la porte de la seance pour de bon, pris
/// dans `supabase/functions/_shared/motif_salle.ts` (arbitrage du pilote du
/// 04/12/2026). Un 403 sans motif (corps d'une passerelle), de motif inconnu,
/// `acces_suspendu` ou `compte_invalide` (l'acces peut etre retabli en cours
/// de seance) et `pas_encore_ouverte` restent passagers : personne n'est
/// sorti de la salle sur eux.
const Set<String> motifsDefinitifs = <String>{
  'terminee',
  'annulee',
  'seance_reportee',
  'non_inscrit',
  'sorti',
  'observation_terminee',
  'acces_perdu',
  'titulaire_entre',
  'remplacant_entre',
  // H28 (19/12/2026) : la seance a ete confiee a un autre enseignant pendant
  // l'absence du remplacant qui l'avait prise ; elle ne lui revient pas.
  'confiee_autre',
};

/// Un refus passager : la salle n'est pas encore ouverte.
const String motifPasEncoreOuverte = 'pas_encore_ouverte';

/// Vrai quand une reponse de `verifier_salle` de statut [statut] et de corps
/// [corps] dit que la porte de la seance est fermee pour de bon : un 403 dont
/// le motif est dans [motifsDefinitifs]. Tout le reste (reseau, 5xx, 409,
/// 401, 403 sans motif connu) est passager.
bool refusDefinitifDeVerification(int statut, Object? corps) {
  if (statut != 403) return false;
  final Object? motif = corps is Map ? corps['motif'] : null;
  return motif is String && motifsDefinitifs.contains(motif);
}

/// Ce qu'a donne une demande de verification.
enum _Issue { reponse, passagere, definitive }

/// La veille de FERMETURE-SALLE : elle demande la verification au serveur aux
/// deux moments decrits en tete de fichier, et jamais autrement.
class VeilleFermeture {
  /// Cree la veille. [verifier] appelle le serveur et rend le temps qui reste
  /// avant l'echeance, en secondes, quand un delai court (`null` sinon) ; il
  /// leve [FinDefinitiveSalle] quand la porte de la seance est fermee pour de
  /// bon ; ses autres erreurs sont rattrapees ici. [maintenant] : l'horloge
  /// (tests).
  VeilleFermeture(this._verifier, {DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now;

  final Future<int?> Function(AccesSalle acces) _verifier;
  final DateTime Function() _maintenant;

  /// FERMETURE-15 (point 10) : appele une fois quand le serveur dit que la
  /// porte de la seance est fermee pour de bon. Le moteur quitte alors la
  /// salle lui-meme et l'ecran de fin s'affiche.
  void Function()? surFinDefinitive;

  /// Le plus long ecart entre deux demandes sans reponse utile : le recul
  /// double a chaque demande (30 s ou 60 s, puis 2, 4 minutes) et s'arrete la.
  static const Duration plafondRecul = Duration(minutes: 5);

  /// Au-dela de ce nombre de demandes de suite sans reponse utile, la veille
  /// se tait : la tache planifiee du serveur tient la regle chaque minute.
  static const int demandesSansReponseMax = 8;

  /// La seance dont la porte est fermee pour de bon : plus aucune demande
  /// pour elle, meme apres une sortie et une nouvelle entree avec le meme
  /// jeton. Revue adverse du 04/12 (I) : un NOUVEAU jeton accorde pour cette
  /// seance (readmission apres « sorti ») l'efface, et la veille reprend.
  String? _seanceFinie;
  String? _jetonFini;
  int _sansReponse = 0;

  /// Le temps laisse au serveur avant la premiere demande : LiveKit a deja
  /// annonce le depart, le webhook a note l'instant.
  static const Duration delaiPremiereDemande = Duration(seconds: 5);

  /// La marge ajoutee au temps que le serveur dit restant.
  static const Duration margeEcheance = Duration(seconds: 2);

  /// L'ecart avant de redemander quand le serveur n'a rien dit (panne,
  /// reponse sans echeance).
  static const Duration ecartSansReponse = Duration(seconds: 30);

  /// L'ecart entre deux demandes apres la fin du depassement autorise, tant
  /// que la salle reste ouverte (reponse manquee, LiveKit lent).
  static const Duration ecartApresLaFin = Duration(seconds: 60);

  /// FERMETURE-15 (directeur, 03/12/2026 : « Il faut que le chrono et la
  /// coupure coincident ») : la demande part une seconde apres l'heure de la
  /// coupure (celle ou le chrono s'arrete), plus cinq.
  static const Duration margeFin = Duration(seconds: 1);

  /// Deux heures de fin a moins de cet ecart sont la meme heure.
  static const Duration toleranceFin = Duration(seconds: 1);

  AccesSalle? _acces;
  bool _sansEnseignant = false;
  DateTime? _finPorteUtc;
  bool _enCours = false;
  Timer? _minuterieAbsence;
  Timer? _minuterieFin;

  /// La fin du depassement autorise (fin prevue + `grace_after_end_minutes`,
  /// servie par le serveur), ou `null` si elle n'est pas connue. Apres elle,
  /// la veille demande la verification, puis la redemande tant que la salle
  /// reste ouverte.
  ///
  /// FERMETURE-15 (revue du pilote du 04/12/2026) : l'heure arrive convertie
  /// sur l'horloge de l'appareil a chaque construction de la salle, a
  /// quelques microsecondes pres. A moins d'une seconde de la precedente,
  /// c'est la meme : rien n'est rearme, et le rythme des demandes (`reste_s`
  /// du serveur, puis une par minute) n'est pas ecrase.
  set finPorteUtc(DateTime? fin) {
    final DateTime? avant = _finPorteUtc;
    if (fin == avant) return;
    if (fin != null &&
        avant != null &&
        fin.difference(avant).abs() < toleranceFin) {
      return;
    }
    _finPorteUtc = fin;
    _minuterieFin?.cancel();
    _minuterieFin = null;
    _armerFin();
  }

  /// A appeler a chaque changement de la salle ou des droits.
  /// [enseignantPresent] : celui qui conduit la seance figure parmi les
  /// participants.
  void observer({required AccesSalle? acces, required bool enseignantPresent}) {
    if (acces != null &&
        _seanceFinie != null &&
        acces.seanceId == _seanceFinie &&
        acces.jeton != _jetonFini) {
      _seanceFinie = null;
      _jetonFini = null;
      _sansReponse = 0;
    }
    _acces = acces;
    final bool sansEnseignant =
        acces != null &&
        acces.role == roleQuiAttend &&
        acces.capacites.peutPublier &&
        !enseignantPresent;
    if (sansEnseignant != _sansEnseignant) {
      _sansEnseignant = sansEnseignant;
      _minuterieAbsence?.cancel();
      _minuterieAbsence = null;
      if (sansEnseignant) {
        _minuterieAbsence = Timer(
          delaiPremiereDemande,
          () => unawaited(_demanderAbsence()),
        );
      }
    }
    if (acces == null) {
      _minuterieFin?.cancel();
      _minuterieFin = null;
    } else {
      _armerFin();
    }
  }

  /// Revue adverse du 04/12 (C) : [observer] rearme a chaque evenement de
  /// LiveKit. Apres la fin et une demande sans reponse utile, l'ecart vient
  /// du recul ([_recul]), jamais zero, et apres [demandesSansReponseMax]
  /// demandes, rien n'est rearme : le silence tient.
  void _armerFin({Duration? dans}) {
    final DateTime? fin = _finPorteUtc;
    if (fin == null || _acces == null || _minuterieFin != null) return;
    if (_acces?.seanceId != null && _acces?.seanceId == _seanceFinie) return;
    Duration? attente = dans;
    if (attente == null) {
      final Duration avant = fin.difference(_maintenant().toUtc()) + margeFin;
      attente = !avant.isNegative || _sansReponse == 0
          ? avant
          : _recul(ecartApresLaFin);
    }
    if (attente == null) return;
    _minuterieFin = Timer(
      attente.isNegative ? Duration.zero : attente,
      () => unawaited(_demanderFin()),
    );
  }

  Future<void> _demanderAbsence() async {
    _minuterieAbsence = null;
    if (!_sansEnseignant) return;
    final ({_Issue issue, int? reste}) r = await _demander();
    if (r.issue == _Issue.definitive) return;
    // Le droit ferme arrive par l'evenement de permissions de LiveKit, qui
    // repasse par [observer] et arrete tout. Tant que la situation dure, on
    // redemande : a l'echeance annoncee, ou plus tard si rien n'a ete dit.
    final int? reste = r.reste;
    final Duration? ecart = reste != null && reste >= 0
        ? Duration(seconds: reste) + margeEcheance
        : _recul(ecartSansReponse);
    if (ecart != null && _sansEnseignant && _minuterieAbsence == null) {
      _minuterieAbsence = Timer(ecart, () => unawaited(_demanderAbsence()));
    }
  }

  Future<void> _demanderFin() async {
    _minuterieFin = null;
    if (_acces == null || _finPorteUtc == null) return;
    final ({_Issue issue, int? reste}) r = await _demander();
    if (r.issue == _Issue.definitive) return;
    // Salle fermee : LiveKit deconnecte, le moteur sort et [arreter] passe.
    // Encore ouverte : le serveur dit combien de temps reste avant l'heure de
    // la coupure (horloge de l'appareil en avance) ; sinon, plus tard, de
    // plus en plus tard, et plus du tout apres [demandesSansReponseMax].
    final int? reste = r.reste;
    final Duration? ecart = reste != null && reste > 0
        ? Duration(seconds: reste) + margeFin
        : _recul(ecartApresLaFin);
    if (ecart != null) _armerFin(dans: ecart);
  }

  /// L'ecart avant la prochaine demande quand la derniere n'a rien appris :
  /// [base], puis le double a chaque fois, jamais plus de [plafondRecul] ;
  /// `null` (ne plus demander) apres [demandesSansReponseMax] demandes.
  Duration? _recul(Duration base) {
    if (_sansReponse >= demandesSansReponseMax) return null;
    Duration ecart = base;
    for (int i = 1; i < _sansReponse && ecart < plafondRecul; i++) {
      ecart *= 2;
    }
    return ecart > plafondRecul ? plafondRecul : ecart;
  }

  Future<({_Issue issue, int? reste})> _demander() async {
    final AccesSalle? acces = _acces;
    if (acces == null || _enCours) {
      return (issue: _Issue.passagere, reste: null);
    }
    if (acces.seanceId != null && acces.seanceId == _seanceFinie) {
      return (issue: _Issue.definitive, reste: null);
    }
    _enCours = true;
    try {
      final int? reste = await _verifier(acces);
      _sansReponse = reste != null && reste > 0 ? 0 : _sansReponse + 1;
      return (issue: _Issue.reponse, reste: reste);
    } on FinDefinitiveSalle catch (fin) {
      // FERMETURE-15 (point 10) : la porte est fermee pour de bon. Plus
      // aucune demande pour cette seance ; le moteur quitte la salle.
      journalDev('seance close pour de bon : $fin');
      _seanceFinie = acces.seanceId;
      _jetonFini = acces.jeton;
      _arreterMinuteries();
      surFinDefinitive?.call();
      return (issue: _Issue.definitive, reste: null);
    } catch (e) {
      // Une demande manquee n'arrete rien : la suivante reessaie, de plus en
      // plus tard, et le serveur passe de toute facon chaque minute.
      journalDev('verification de la salle non obtenue : $e');
      _sansReponse++;
      return (issue: _Issue.passagere, reste: null);
    } finally {
      _enCours = false;
    }
  }

  void _arreterMinuteries() {
    _minuterieAbsence?.cancel();
    _minuterieAbsence = null;
    _minuterieFin?.cancel();
    _minuterieFin = null;
  }

  /// Arrete tout (sortie de la salle). La fin connue de la seance est
  /// oubliee : elle sera redonnee a la prochaine entree.
  void arreter() {
    _arreterMinuteries();
    _sansReponse = 0;
    _acces = null;
    _sansEnseignant = false;
    _finPorteUtc = null;
  }
}
