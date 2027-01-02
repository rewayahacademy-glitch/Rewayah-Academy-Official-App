// La presence d'une personne a une seance FINIE : une seule lecture et une seule
// phrase, partout (Accueil et Historique de la famille, suivi de l'eleve,
// historique lu par l'enseignant et la direction, cahier).
//
// Une seance finie se lit par sa presence consolidee (`presence_temps`,
// `retard_minutes`), jamais par l'etat du lien : « A quitte le cours » et « Lien
// coupe » ne disent rien d'un eleve qui a suivi tout le cours.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../i18n/strings.g.dart';
import '../tc_groupe/libelles_tc_groupe.dart';
import 'service_presence.dart';

/// « Présence », « Retard 6 min », « Présence partielle · 23 min », « Absence »,
/// « Absence excusée » ; `null` quand la presence n'est pas mesuree.
///
/// [retardMinutes] vient du serveur, au-dela du seuil regle par la direction
/// (`presence.seuil_retard_secondes`) : aucun seuil ici.
String? phrasePresenceFinie(
  PresenceTemps temps, {
  int? retardMinutes,
  int? minutesConnectees,
  CorrigePar? corrigePar,
}) => switch (temps) {
  PresenceTemps.presente =>
    retardMinutes == null
        ? t.historique.etat.presence
        : phraseRetard(retardMinutes),
  PresenceTemps.partielle =>
    minutesConnectees == null || minutesConnectees <= 0
        ? t.historique.seance.presencePartielle
        : LibellesGroupe.insecable(
            t.historique.etat.avecDuree(
              etat: t.historique.seance.presencePartielle,
              duree: dureeLisible(Duration(minutes: minutesConnectees)),
            ),
          ),
  PresenceTemps.absente => t.presence.absente,
  PresenceTemps.excusee => phraseExcusee(corrigePar),
  PresenceTemps.inconnue => null,
};

/// « Absent, prévenu » quand l'absence etait annoncee ; « Absence excusée » quand
/// une personne a corrige la presence a la main ([corrigePar]).
String phraseExcusee(CorrigePar? corrigePar) =>
    corrigePar == null ? t.absenceEleve.absent : t.presence.excusee;

/// « Retard 6 min », ou « Retard » sans duree connue.
String phraseRetard(int? minutes) => minutes == null || minutes <= 0
    ? t.historique.etat.retardSansDuree
    : LibellesGroupe.insecable(t.historique.etat.retard(minutes: minutes));

/// « corrigé par la direction », la meme phrase pour tous, en petit apres l'etat
/// corrige ; nul quand la presence est mesuree.
String? phraseCorrection(CorrigePar? par) => switch (par) {
  CorrigePar.direction => t.presence.corrigeParDirection,
  CorrigePar.enseignant => t.presence.corrigeParEnseignant,
  null => null,
};

/// La presence de chacun a une seance finie, lue une fois, par identifiant ;
/// vide quand elle ne se lit pas (l'ecran garde alors ce qu'il savait).
final FutureProviderFamily<Map<String, PresenceParticipant>, String>
presencesFiniesProvider = FutureProvider.autoDispose
    .family<Map<String, PresenceParticipant>, String>(
      (Ref ref, String seanceId) async => <String, PresenceParticipant>{
        for (final PresenceParticipant p
            in await ref.watch(servicePresenceProvider).presence(seanceId) ??
                const <PresenceParticipant>[])
          p.profilId: p,
      },
      retry: (int _, Object _) => null,
    );

String _deux(int n) => n.toString().padLeft(2, '0');

/// Une duree lisible : « 48 s », « 2 min », « 1 min 42 s », « 1 h », « 1 h 05
/// ». Insecable : jamais scindee sur deux lignes.
String dureeLisible(Duration duree) =>
    LibellesGroupe.insecable(_dureeSecable(duree));

String _dureeSecable(Duration duree) {
  final int secondes = duree.inSeconds < 0 ? 0 : duree.inSeconds;
  if (secondes < 60) {
    return LibellesGroupe.insecable(t.historique.duree.secondes(s: secondes));
  }
  if (secondes < 3600) {
    final int m = secondes ~/ 60;
    final int s = secondes % 60;
    return s == 0
        ? LibellesGroupe.insecable(t.historique.duree.minutes(m: m))
        : LibellesGroupe.insecable(
            t.historique.duree.minutesSecondes(m: m, s: s),
          );
  }
  final int h = secondes ~/ 3600;
  final int m = (secondes % 3600) ~/ 60;
  return m == 0
      ? LibellesGroupe.insecable(t.historique.duree.heures(h: h))
      : LibellesGroupe.insecable(
          t.historique.duree.heuresMinutes(h: h, m: _deux(m)),
        );
}
