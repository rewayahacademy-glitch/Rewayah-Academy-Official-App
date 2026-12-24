// Le prix mensuel public d'une place, lu au serveur, jamais ecrit en dur. Meme
// lecture que le delai de retractation (`delai_retractation.dart`).
//
// Non lu (hors ligne, lecture en erreur, reponse d'une autre forme), le prix
// est `null` : la carte n'a alors pas de ligne de prix, jamais un nombre
// invente.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../magasin/version_magasin.dart';
import 'montant.dart';

/// Les prix mensuels publics, hors taxes, de la politique en vigueur.
@immutable
class PrixPublics {
  /// Cree les prix.
  const PrixPublics({required this.enfant, required this.adulte});

  /// Le prix mensuel d'un enfant (6-17 ans).
  final Montant enfant;

  /// Le prix mensuel d'un adulte (18 ans et plus).
  final Montant adulte;

  /// Le prix du public d'une carte.
  Montant pour({required bool adulte}) => adulte ? this.adulte : enfant;
}

/// Les prix lus dans la reponse de `tarifs_publics()`, ou `null` quand elle
/// ne les porte pas (cles absentes, d'un autre type, ou negatives).
PrixPublics? prixDepuisTarifs(Object? reponse) {
  if (reponse is! Map) return null;
  final Object? courante = reponse['courante'];
  if (courante is! Map) return null;
  final Object? devise = courante['devise'];
  final Object? enfant = courante['tarifEnfantMineur'];
  final Object? adulte = courante['tarifAdulteMineur'];
  if (devise is! String || devise.isEmpty) return null;
  if (enfant is! int || adulte is! int || enfant < 0 || adulte < 0) {
    return null;
  }
  return PrixPublics(
    enfant: Montant(enfant, devise),
    adulte: Montant(adulte, devise),
  );
}

/// L'offre du cours individuel, telle que la direction la regle.
@immutable
class OffreIndividuelle {
  /// Cree l'offre.
  const OffreIndividuelle({
    required this.prix,
    required this.dureeMinutes,
    required this.seancesParSemaine,
  });

  /// Le prix mensuel, enfant ou adulte.
  final PrixPublics prix;

  /// La duree d'une seance.
  final int dureeMinutes;

  /// Les seances par semaine ; la famille propose autant de jours.
  final int seancesParSemaine;
}

/// L'offre individuelle lue dans la reponse de `tarifs_publics()` (cle
/// `individuel`), ou `null` : l'application ne montre alors que la classe.
OffreIndividuelle? offreIndividuelleDepuisTarifs(Object? reponse) {
  if (reponse is! Map) return null;
  final Object? courante = reponse['courante'];
  final Object? offre = reponse['individuel'];
  if (courante is! Map || offre is! Map) return null;
  final Object? devise = courante['devise'];
  final Object? enfant = offre['prixEnfantMineur'];
  final Object? adulte = offre['prixAdulteMineur'];
  final Object? duree = offre['dureeMinutes'];
  final Object? seances = offre['seancesParSemaine'];
  if (devise is! String || devise.isEmpty) return null;
  if (enfant is! int || adulte is! int || enfant <= 0 || adulte <= 0) {
    return null;
  }
  if (duree is! int || duree <= 0) return null;
  if (seances is! int || seances < 1 || seances > 7) return null;
  return OffreIndividuelle(
    prix: PrixPublics(
      enfant: Montant(enfant, devise),
      adulte: Montant(adulte, devise),
    ),
    dureeMinutes: duree,
    seancesParSemaine: seances,
  );
}

/// Les nombres d'eleves au plus d'une classe, lus au meme endroit ; `null`
/// quand le serveur ne les rend pas : aucun nombre n'est alors ecrit.
({int enfant, int adulte})? taillesDepuisTarifs(Object? reponse) {
  if (reponse is! Map) return null;
  final Object? courante = reponse['courante'];
  final Object? classes = courante is Map ? courante['classes'] : null;
  if (classes is! Map) return null;
  final Object? enfant = classes['tailleEnfant'];
  final Object? adulte = classes['tailleAdulte'];
  if (enfant is! int || adulte is! int || enfant < 1 || adulte < 1) return null;
  return (enfant: enfant, adulte: adulte);
}

/// La lecture brute de `tarifs_publics()`.
abstract interface class PortTarifsPublics {
  /// La reponse du serveur, telle quelle. Leve si la lecture n'a pas abouti.
  Future<Object?> lire();

  /// Vrai quand ce serveur sait recevoir une demande de cours individuel. Une
  /// fonction absente (migration pas encore installee) ou une panne disent non.
  Future<bool> coursIndividuelOuvert();
}

/// L'adaptateur reel : `tarifs_publics()`, ouverte sans connexion.
class TarifsPublicsSupabase implements PortTarifsPublics {
  /// Cree l'adaptateur.
  const TarifsPublicsSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<Object?> lire() => _client.rpc<Object?>('tarifs_publics');

  @override
  Future<bool> coursIndividuelOuvert() async {
    try {
      return await _client.rpc<Object?>('cours_individuel_ouvert') == true;
    } on Object {
      return false;
    }
  }
}

/// Le port employe par l'application.
final Provider<PortTarifsPublics> portTarifsPublicsProvider =
    Provider<PortTarifsPublics>(
      (Ref ref) => TarifsPublicsSupabase(Supabase.instance.client),
    );

/// Ce que l'ecran du choix lit, en une fois : les prix d'une classe, sa taille
/// et l'offre individuelle. Dans la version des magasins, aucun prix n'est
/// montre (`VersionMagasin`) : l'ecran les tait, il ne les demande pas moins
/// pour connaitre l'offre.
final FutureProvider<
  ({
    PrixPublics? classe,
    ({int enfant, int adulte})? tailles,
    OffreIndividuelle? individuel,
  })
>
offreDesCoursProvider = FutureProvider((Ref ref) async {
  try {
    final PortTarifsPublics port = ref.watch(portTarifsPublicsProvider);
    final Object? lu = await port.lire();
    final OffreIndividuelle? offre = offreIndividuelleDepuisTarifs(lu);
    return (
      classe: VersionMagasin.active ? null : prixDepuisTarifs(lu),
      tailles: taillesDepuisTarifs(lu),
      // Le site montre deja l'offre ; l'application ne la propose que si le
      // serveur sait en recevoir la demande.
      individuel: offre != null && await port.coursIndividuelOuvert()
          ? offre
          : null,
    );
  } on Object {
    return (classe: null, tailles: null, individuel: null);
  }
});

/// Les prix mensuels publics, ou `null` quand ils n'ont pas pu etre lus (la
/// carte n'a alors pas de ligne de prix).
final FutureProvider<PrixPublics?> prixPublicsProvider =
    FutureProvider<PrixPublics?>((Ref ref) async {
      // La version des magasins ne montre aucun prix : il n'est pas demande.
      if (VersionMagasin.active) return null;
      try {
        return prixDepuisTarifs(
          await ref.watch(portTarifsPublicsProvider).lire(),
        );
      } on Object {
        return null;
      }
    });
