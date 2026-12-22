import 'dart:math';

import '../../features/inscription/questionnaire/memoire_appareil.dart';
import '../router/reprise_salle_natif.dart'
    if (dart.library.js_interop) '../router/reprise_salle_web.dart'
    as onglet;

/// La cle du stockage de l'onglet.
const String _cle = 'rewayah.appareil_salle';

String? _enMemoire;

/// L'identifiant de CET appareil (en navigateur : de cet onglet, qui survit a
/// un rechargement). Il ne designe personne : une valeur au hasard, jamais un
/// droit. Deux onglets ont deux identifiants, donc le second demande la
/// permission du premier.
String identifiantAppareilSalle() {
  final String? vu = _enMemoire ?? onglet.lireDansOnglet(_cle);
  if (vu != null && vu.length == 36) {
    return _enMemoire = vu;
  }
  final Random hasard = Random.secure();
  String hex(int n) => List<String>.generate(
    n,
    (_) => hasard.nextInt(16).toRadixString(16),
  ).join();
  final String variante = '89ab'[hasard.nextInt(4)];
  final String neuf =
      '${hex(8)}-${hex(4)}-4${hex(3)}-$variante${hex(3)}-${hex(12)}';
  onglet.ecrireDansOnglet(_cle, neuf);
  return _enMemoire = neuf;
}

/// Au-dela, l'onglet qui tenait la place est tenu pour ferme (il la redit toutes
/// les cinq secondes).
const Duration _ongletVivant = Duration(seconds: 40);

String _clePlace(String? eleveId) =>
    'rewayah.salle_ouverte.${eleveId ?? 'moi'}';

/// Cet onglet est dans la salle de [seanceId] : le navigateur le retient, pour
/// ses autres onglets.
void retenirPlaceDansNavigateur(
  String seanceId, {
  String? eleveId,
  DateTime? maintenant,
}) => ecrireMemoireAppareil(
  _clePlace(eleveId),
  '$seanceId|${identifiantAppareilSalle()}|'
  '${(maintenant ?? DateTime.now()).millisecondsSinceEpoch}',
);

/// Vrai quand la place est tenue par un autre onglet de CE navigateur : la
/// personne est la, elle vient d'ouvrir la salle ici. Lui demander la
/// permission de l'autre onglet, qu'elle ne voit pas, la laisserait dehors.
bool placeTenueParUnAutreOnglet(
  String seanceId, {
  String? eleveId,
  DateTime? maintenant,
}) {
  final List<String>? vu = lireMemoireAppareil(_clePlace(eleveId))?.split('|');
  if (vu == null || vu.length != 3 || vu[0] != seanceId) return false;
  final int? quand = int.tryParse(vu[2]);
  if (quand == null || vu[1] == identifiantAppareilSalle()) return false;
  final int age = (maintenant ?? DateTime.now()).millisecondsSinceEpoch - quand;
  return age >= 0 && age < _ongletVivant.inMilliseconds;
}
