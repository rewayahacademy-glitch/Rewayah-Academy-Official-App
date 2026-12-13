// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : ce que la liste et le dossier
// lisent du port des arrivees. Une page de la liste est gardee tant que
// l'ecran vit ; un geste la relit (`ref.invalidate`).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/fraicheur/veille_fraicheur.dart' show apresGeste;
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_arrivees.dart';

/// La cle d'une page de la liste des arrivees.
typedef CleArrivees = ({
  VueArrivees vue,
  String recherche,
  FiltreArrivees filtre,
  String? curseur,
  int taille,
});

/// La taille de page demandee au serveur (la limite haute est 100).
const int taillePageInscriptions = 50;

/// Une page de la liste des arrivees.
final FutureProviderFamily<PageCurseur<LigneArrivee>, CleArrivees>
pageArriveesProvider =
    FutureProvider.family<PageCurseur<LigneArrivee>, CleArrivees>(
      (Ref ref, CleArrivees cle) => ref
          .watch(portArriveesProvider)
          .lister(
            cle.vue,
            recherche: cle.recherche.isEmpty ? null : cle.recherche,
            filtre: cle.filtre,
            curseur: cle.curseur,
            taille: cle.taille,
          ),
    );

/// Une demande, et ses voisines dans la file d'ou l'on vient.
class DossierInscription {
  /// Cree le dossier.
  const DossierInscription({
    required this.ligne,
    this.rang,
    this.total,
    this.precedente,
    this.suivante,
  });

  /// La demande.
  final LigneArrivee ligne;

  /// Son rang dans la file, a partir de 1 (seulement dans la premiere page).
  final int? rang;

  /// Le nombre de demandes de la file.
  final int? total;

  /// La reference de la demande qui la precede dans la file.
  final String? precedente;

  /// La reference de la demande qui la suit.
  final String? suivante;
}

/// La cle d'un dossier : sa reference, et la file d'ou l'on vient.
typedef CleDossier = ({String reference, VueArrivees vue, String recherche});

/// Lit une demande par sa reference. Precedent et Suivant ne valent que pour
/// les 100 premieres demandes de la file ; au-dela, la demande s'ouvre sans
/// voisines (limite dite : une page de 100 au plus).
final FutureProviderFamily<DossierInscription?, CleDossier>
dossierInscriptionProvider = FutureProvider.autoDispose
    .family<DossierInscription?, CleDossier>((Ref ref, CleDossier cle) async {
      final PortArrivees port = ref.watch(portArriveesProvider);
      final PageCurseur<LigneArrivee> file = await port.lister(
        cle.vue,
        recherche: cle.recherche.isEmpty ? null : cle.recherche,
        taille: 100,
      );
      final int i = file.lignes.indexWhere(
        (LigneArrivee l) => l.reference == cle.reference,
      );
      if (i >= 0) {
        return DossierInscription(
          ligne: file.lignes[i],
          rang: i + 1,
          total: file.total,
          precedente: i > 0 ? file.lignes[i - 1].reference : null,
          suivante: i + 1 < file.lignes.length
              ? file.lignes[i + 1].reference
              : null,
        );
      }
      final PageCurseur<LigneArrivee> seule = await port.lister(
        VueArrivees.toutes,
        recherche: cle.reference,
        taille: 5,
      );
      for (final LigneArrivee l in seule.lignes) {
        if (l.reference == cle.reference) return DossierInscription(ligne: l);
      }
      return null;
    });

/// Relit la liste, le dossier ouvert et les compteurs de la barre, apres un
/// geste.
///
/// Ligne 53 (lot 2, 13/12/2026) : la liste des lectures relues vit en un seul
/// endroit, [apresGeste] ; elle contient la file, le dossier et les compteurs.
void relireInscriptions(WidgetRef ref) => apresGeste(ref.invalidate);
