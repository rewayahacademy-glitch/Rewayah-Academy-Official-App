// CAMARADES (directeur, 12/11/2026) : « la vraie video, c'est seulement
// celui qui recite ; sinon on ne voit que sa photo. »
//
// Chez un ELEVE qui regarde, la camera d'un camarade (un autre eleve) n'est
// recue que pendant que ce camarade a la parole ; celle de l'enseignant qui
// conduit la seance l'est toujours. Le son n'est jamais concerne.
//
// VIDEO-SOBRE (directeur, 03/12/2026) : la regle s'etend a tous les roles et
// vit desormais dans LA politique (`video_sobre.dart`) ; ce fichier garde la
// lecture du recitant, la lecture d'affichage ([videoRecue]) et l'alignement
// des abonnements ([accorderAbonnementsVideo]). Le moteur (`LiveKitSession
// Provider`) s'en sert pour ne pas s'ABONNER a la piste, l'ecran
// (`videoMontree`, `media_salle.dart`) pour ne pas la montrer. Une seule
// regle, deux endroits qui la tiennent.
//
// Limite, dite au directeur (journal D-040) : c'est le client qui choisit
// ses abonnements. Le jeton signe de chaque eleve garde `can_subscribe`, et
// un client modifie pourrait encore s'abonner a la camera d'un camarade.
// Pour le fermer cote serveur, il faudrait que la fonction de la recitation
// (ou une fonction de la salle) pose les permissions d'abonnement LiveKit
// (`UpdateSubscriptions` / permissions de piste) depuis le serveur.

import 'dart:convert';

import 'publication_differee.dart' show roleQuiConduit;
import 'video_session_provider.dart' show AccesSalle;
import 'video_sobre.dart';

/// La cle des metadonnees de la salle LiveKit qui porte la recitation,
/// ecrite par le serveur seul (`supabase/functions/_shared/recitation.ts`).
const String cleRecitationSalle = 'recitation';

/// L'identite de l'eleve qui recite, lue dans les metadonnees de la salle
/// ([metadonnees], ecrites par le serveur), ou `null` : aucune recitation,
/// ou metadonnees illisibles (dans le doute, aucun camarade n'est montre en
/// video).
String? recitantDesMetadonnees(String? metadonnees) {
  if (metadonnees == null || metadonnees.isEmpty) return null;
  try {
    final Object? brut = jsonDecode(metadonnees);
    if (brut is! Map<String, dynamic>) return null;
    final Object? recitation = brut[cleRecitationSalle];
    if (recitation is! Map<String, dynamic>) return null;
    final Object? recitant = recitation['recitant'];
    if (recitant is! String || recitant.trim().isEmpty) return null;
    return recitant.trim();
  } on FormatException {
    return null;
  }
}

/// LA regle d'affichage : la video de [identite] (role [roleDistant] dans
/// la seance) est-elle recue et montree chez la personne qui regarde ?
///
/// VIDEO-SOBRE (03/12/2026) : ce n'est qu'une lecture de LA politique
/// ([qualiteVideoRecue]) ; recue a une qualite quelconque, elle est montree.
///
/// - soi-meme ([local]) : toujours (sa propre image) ;
/// - chez un eleve : l'enseignant qui conduit ([roleQuiConduit]), et le
///   camarade qui a la parole ([recitant], ou la parole donnee de la
///   [scene]) ; personne d'autre ;
/// - chez l'enseignant, le tuteur, le controleur : tous les eleves, sauf
///   quand un eleve a la parole (lui seul) ou que le support ou le tableau
///   occupe la scene (aucun, sauf celui qui a la parole).
bool videoRecue({
  required bool regardEleve,
  required bool local,
  required String roleDistant,
  required String identite,
  required String? recitant,
  SceneVideo scene = SceneVideo.ordinaire,
}) {
  if (local) return true;
  return qualiteVideoRecue(
        roleLocal: regardEleve ? AccesSalle.roleEleve : roleQuiConduit,
        roleDistant: roleDistant,
        identite: identite,
        parole: aLaParole(recitant: recitant, paroleDonnee: scene.paroleDonnee),
        vignettesSeulement: scene.vignettesSeulement,
        horsEcran: !scene.salleAffichee,
      ) !=
      QualiteVideoRecue.aucune;
}

/// Vrai quand le role du jeton ([role]) est celui d'un eleve.
bool roleEleve(String? role) => role == AccesSalle.roleEleve;

/// Une piste distante, vue par la regle : ce qu'il faut pour decider de s'y
/// abonner ou non, sans SDK. Le moteur adapte les publications LiveKit ; les
/// tests passent un faux.
abstract interface class PisteDistante {
  /// L'identite du participant qui publie (son profil).
  String get identite;

  /// Son role dans la seance, signe par le serveur.
  String get role;

  /// Vrai pour une piste d'image (camera) ; faux pour le son, jamais
  /// touche par la regle.
  bool get estVideo;

  /// Vrai quand la piste est recue.
  bool get abonnee;

  /// S'abonner a la piste.
  Future<void> abonner();

  /// Se desabonner de la piste.
  Future<void> desabonner();

  /// VIDEO-SOBRE : la couche recue maintenant ([QualiteVideoRecue.basse] ou
  /// [QualiteVideoRecue.haute]) ; elle n'est redemandee que si elle change.
  QualiteVideoRecue get qualite;

  /// VIDEO-SOBRE : demander au serveur la couche [qualite] d'une piste
  /// recue ([QualiteVideoRecue.basse] ou [QualiteVideoRecue.haute]).
  Future<void> reglerQualite(QualiteVideoRecue qualite);
}

/// Aligne les abonnements VIDEO de la personne qui regarde sur LA politique
/// ([qualite], calculee par [qualiteVideoRecue]).
///
/// - une piste de son n'est jamais touchee ;
/// - une camera qui ne doit pas etre recue est desabonnee : rien ne
///   descend plus, rien n'est paye ;
/// - une camera qui doit l'etre est rabonnee si besoin, puis recue a la
///   couche voulue (basse ou haute), demandee seulement si elle change.
Future<void> accorderAbonnementsVideo({
  required QualiteVideoRecue Function(PisteDistante piste) qualite,
  required Iterable<PisteDistante> pistes,
}) async {
  for (final PisteDistante piste in pistes.toList()) {
    if (!piste.estVideo) continue;
    final QualiteVideoRecue voulue = qualite(piste);
    if (voulue == QualiteVideoRecue.aucune) {
      if (piste.abonnee) await piste.desabonner();
      continue;
    }
    if (!piste.abonnee) await piste.abonner();
    if (piste.qualite != voulue) await piste.reglerQualite(voulue);
  }
}
