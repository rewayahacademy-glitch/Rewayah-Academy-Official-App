// S01 (reprise du 10/12/2026, SOURCES-DE-VERITE §1) : une seule page courante
// de la Classe, lue par la salle, la Bibliotheque, la page de la classe, le
// cahier et la preparation. Jamais recalculee par un ecran.
//
// Ordre : la page presentee en direct, sinon la memoire de cet appareil
// (reactive), sinon le serveur (relu apres chaque ecriture reussie).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;

import '../../core/video/video_session_provider.dart';
import '../salle_enseignant/presentation_coran.dart';
import 'memoire_page_classe.dart';
import 'position_reprise.dart';

/// La page retenue : [enDirect] d'abord, puis [locale], puis [serveur].
/// Pure, pour les tests.
int? pageClasseRetenue({int? enDirect, int? locale, int? serveur}) =>
    enDirect ?? locale ?? serveur;

/// La Classe lue : [groupeId] et [seanceId] (l'un ou l'autre suffit pour le
/// serveur) ; [suivreDirect] vrai seulement dans la salle.
typedef CleClasse = ({String? groupeId, String? seanceId, bool suivreDirect});

/// La page courante de la Classe, une seule pour tous les ecrans.
final ProviderFamily<int?, CleClasse> pageClasseProvider = Provider.autoDispose
    .family<int?, CleClasse>((Ref ref, CleClasse cle) {
      int? enDirect;
      if (cle.suivreDirect) {
        final ContenuPresente? presente = ref
            .watch(contenuPresenteProvider)
            .value;
        if (presente != null && presente.estCoran) enDirect = presente.page;
      }
      ref.watch(versionMemoirePageProvider);
      final String? groupe = cle.groupeId;
      final int? locale = groupe == null
          ? null
          : ref.watch(memoirePageClasseProvider).lire(groupe);
      final String? seance = cle.seanceId;
      final int? serveur = seance != null
          ? ref.watch(pageRepriseSeanceProvider(seance)).value
          : groupe != null
          ? ref.watch(pageRepriseClasseProvider(groupe)).value
          : null;
      return pageClasseRetenue(
        enDirect: enDirect,
        locale: locale,
        serveur: serveur,
      );
    });
