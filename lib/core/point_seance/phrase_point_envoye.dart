// « Point envoyé à 14:43 » : la meme phrase partout ou la seance se montre
// (l'accueil de l'enseignant, sa Classe, la page du point). L'heure est celle
// que le serveur a ecrite sur le point, a l'heure du profil.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../tc_horloge/mon_horloge.dart' show chezMoi, heureChezMoi;
import 'port_point_seance.dart';

/// La phrase d'un point envoye a [envoyeLe] : l'heure seule le jour meme, le
/// jour et l'heure ensuite. Sans heure lue, « Point envoyé ».
String phrasePointEnvoye(DateTime? envoyeLe, {required DateTime maintenant}) {
  if (envoyeLe == null) return t.pointSeance.envoyeTitre;
  final DateTime envoi = chezMoi(envoyeLe);
  final DateTime jour = chezMoi(maintenant);
  final String heure = heureChezMoi(envoyeLe);
  return envoi.year == jour.year &&
          envoi.month == jour.month &&
          envoi.day == jour.day
      ? t.pointSeance.envoyeA(heure: heure)
      : t.pointSeance.envoyeLe(
          numero: '${envoi.day}',
          mois: t.commun.dates.mois[envoi.month - 1],
          heure: heure,
        );
}

/// La phrase du point envoye de la seance [seanceId], lue sur ce point.
String pointEnvoyeDe(
  WidgetRef ref,
  String seanceId, {
  required DateTime maintenant,
}) {
  final PointSeance? point = ref.watch(pointSeanceProvider(seanceId)).value;
  return phrasePointEnvoye(
    point?.envoyeLe ?? point?.closeLe,
    maintenant: maintenant,
  );
}
