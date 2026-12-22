import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_eleves.dart';

/// Ce que la liste demande au serveur.
@immutable
class RequeteFamilles {
  /// Cree une requete.
  const RequeteFamilles({
    required this.vue,
    this.recherche = '',
    this.accesEchus = false,
  });

  /// La vue.
  final VueFamilles vue;

  /// Le texte cherche.
  final String recherche;

  /// Vrai : seules les familles au titulaire a l'acces echu.
  final bool accesEchus;

  @override
  bool operator ==(Object other) =>
      other is RequeteFamilles &&
      other.vue == vue &&
      other.recherche == recherche &&
      other.accesEchus == accesEchus;

  @override
  int get hashCode => Object.hash(vue, recherche, accesEchus);
}

/// La premiere page de la requete (pas de relance automatique).
final FutureProviderFamily<PageCurseur<LigneFamille>, RequeteFamilles>
famillesPremierePageProvider = FutureProvider.autoDispose
    .family<PageCurseur<LigneFamille>, RequeteFamilles>(
      (Ref ref, RequeteFamilles r) => ref
          .watch(portFamillesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            signal: r.accesEchus ? SignalEleve.accesEchu : null,
          ),
      retry: (int _, Object _) => null,
    );
