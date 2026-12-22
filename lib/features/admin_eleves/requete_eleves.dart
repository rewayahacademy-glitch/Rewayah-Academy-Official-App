import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_eleves.dart';

/// Ce que la liste demande au serveur. Deux requetes egales partagent la meme
/// lecture ; la suite par curseur repart de zero quand elle change.
@immutable
class RequeteEleves {
  /// Cree une requete.
  const RequeteEleves({
    required this.vue,
    this.recherche = '',
    this.classe,
    this.foyer,
    this.signal,
    this.tri = TriEleves.nom,
    this.mesDossiers = false,
    this.fuseauAConfirmer = false,
    this.responsable,
  });

  /// « Qui s'en occupe » : un membre de l'equipe, ou
  /// [FiltreEleves.aucunResponsable].
  final String? responsable;

  /// Seulement les familles que je suis (« Mes dossiers »).
  final bool mesDossiers;

  /// Seulement les familles dont le fuseau est a confirmer (ligne 73).
  final bool fuseauAConfirmer;

  /// La vue (la situation).
  final VueEleves vue;

  /// Le texte cherche ; vide : aucune recherche.
  final String recherche;

  /// La classe retenue.
  final String? classe;

  /// La famille retenue.
  final String? foyer;

  /// Le signal retenu (`paiement_retard`).
  final String? signal;

  /// Le tri.
  final TriEleves tri;

  /// Le filtre du port.
  FiltreEleves get filtre => FiltreEleves(
    classe: classe,
    foyer: foyer,
    signal: signal,
    mesDossiers: mesDossiers,
    fuseauAConfirmer: fuseauAConfirmer,
    responsable: responsable,
  );

  /// Ce qu'une vue enregistree remet en place (ligne 86) : la situation, le
  /// tri et les filtres, jamais la recherche.
  Map<String, Object?> versVue() => <String, Object?>{
    'vue': vue.valeurSql,
    'tri': tri.valeurSql,
    'filtre': filtre.versJson(),
  };

  /// Vrai si un filtre ou une recherche reduit la liste.
  bool get reduit =>
      recherche.isNotEmpty ||
      classe != null ||
      foyer != null ||
      signal != null ||
      mesDossiers ||
      fuseauAConfirmer ||
      responsable != null;

  @override
  bool operator ==(Object other) =>
      other is RequeteEleves &&
      other.vue == vue &&
      other.recherche == recherche &&
      other.classe == classe &&
      other.foyer == foyer &&
      other.signal == signal &&
      other.tri == tri &&
      other.mesDossiers == mesDossiers &&
      other.fuseauAConfirmer == fuseauAConfirmer &&
      other.responsable == responsable;

  @override
  int get hashCode => Object.hash(
    vue,
    recherche,
    classe,
    foyer,
    signal,
    tri,
    mesDossiers,
    fuseauAConfirmer,
    responsable,
  );
}

/// La premiere page de la requete. Pas de relance automatique : un echec se
/// dit, avec « Reessayer ».
final FutureProviderFamily<PageCurseur<LigneEleve>, RequeteEleves>
elevesPremierePageProvider = FutureProvider.autoDispose
    .family<PageCurseur<LigneEleve>, RequeteEleves>(
      (Ref ref, RequeteEleves r) => ref
          .watch(portElevesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            filtre: r.filtre,
            tri: r.tri,
          ),
      retry: (int _, Object _) => null,
    );
