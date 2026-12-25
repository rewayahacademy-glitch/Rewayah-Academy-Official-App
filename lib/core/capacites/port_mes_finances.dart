// Les finances de l'eleve adulte autonome (FI-9b, guide Finance V4 §4
// « Eleve adulte » ; FI-BR-17) : les memes donnees que FI-BR-03 et
// FI-BR-05, pour SON SEUL profil.
//
// Pourquoi un port a part plutot qu'un filtre a l'ecran : `PortPaiementsFoyer`
// rend le foyer entier (`finances()`), pour le titulaire. Filtrer a l'ecran
// chargerait quand meme les soldes et les prenoms des autres membres sur
// l'appareil de l'adulte. Ici, le perimetre est celui de la session : le
// serveur ne rend que le profil de la personne connectee, et l'ecran n'a
// aucun identifiant a fournir (donc aucun a falsifier). La recharge reste le
// moteur unique (`PortRechargeFoyer`), dont la source rend, pour l'adulte
// autonome, son seul profil comme beneficiaire (FI-BR-17).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../finance/finances_profil.dart';
import '../finance/mouvements_profil.dart';
import '../gestion_eleves/page_curseur.dart';
import '../session/session_controleur.dart';
import 'capacite_indisponible.dart';

/// Les finances de la personne connectee, eleve adulte autonome.
abstract interface class PortMesFinances {
  /// La finance du seul profil eleve de la personne connectee (solde,
  /// periode financee, prochain debit, mensualite et ses lignes rendues,
  /// etat), `null` quand aucune n'est encore rendue (pas encore inscrit).
  Future<FinancesProfil?> finances();

  /// Les mouvements de ce seul profil, le plus recent d'abord, la page qui suit
  /// [curseur] : historique en ajout seul, aucune ecriture exposee.
  Future<PageCurseur<MouvementProfil>> mouvements({String? curseur});
}

/// **Aucune source serveur a ce jour**.
class MesFinancesIndisponible implements PortMesFinances {
  /// Cree l'implementation.
  const MesFinancesIndisponible();

  @override
  Future<FinancesProfil?> finances() =>
      Future<FinancesProfil?>.error(const CapaciteIndisponible('FI-BR-17'));

  @override
  Future<PageCurseur<MouvementProfil>> mouvements({String? curseur}) =>
      Future<PageCurseur<MouvementProfil>>.error(
        const CapaciteIndisponible('FI-BR-17'),
      );
}

/// Le port employe par l'application ; la demonstration le surcharge.
final Provider<PortMesFinances> portMesFinancesProvider =
    Provider<PortMesFinances>((Ref _) => const MesFinancesIndisponible());

/// Mes finances, relues a chaque ouverture : `autoDispose`, la lecture est
/// liberee des que plus aucun ecran ne la regarde, et un retour de recharge
/// relit donc le solde au lieu de montrer l'ancien.
final FutureProvider<FinancesProfil?> mesFinancesProvider =
    FutureProvider.autoDispose<FinancesProfil?>((Ref ref) {
      surveillerPersonneConnectee(ref);
      return ref.watch(portMesFinancesProvider).finances();
    });

/// Mes mouvements, la page qui suit ce curseur (`null` : la premiere), relus a
/// chaque ouverture (`autoDispose`, comme [mesFinancesProvider]).
final FutureProviderFamily<PageCurseur<MouvementProfil>, String?>
mesMouvementsProvider = FutureProvider.autoDispose
    .family<PageCurseur<MouvementProfil>, String?>((Ref ref, String? curseur) {
      surveillerPersonneConnectee(ref);
      return ref.watch(portMesFinancesProvider).mouvements(curseur: curseur);
    });
