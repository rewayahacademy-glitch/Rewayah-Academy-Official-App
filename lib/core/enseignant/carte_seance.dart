// NAV-REFONTE 2b (directeur, 10/11/2026 ; condition du garde-cap) : la seance
// que la carte « Prochaine seance » de la Journee montre, et son bouton
// (CTA-FIN-1), se calculent ici une seule fois. La Journee et le halo vert du
// cercle Compte de l'enseignant lisent ce meme provider.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show ProviderFamily, ProviderOrFamily;

import '../controle/service_controle.dart' show graceApresFin;
import '../point_seance/port_point_seance.dart';
import '../tc_horloge/port_horloge_seance.dart' show depassementClasseProvider;
import '../video/pre_vol.dart' show seuilOuvertureSalle;
import 'cta_seance.dart';
import 'modeles_enseignant.dart';
import 'service_enseignant.dart';

/// La seance de la carte et son bouton.
typedef CarteSeanceEnseignant = ({SeanceEnseignant seance, CtaSeance cta});

/// La seance de la carte a l'instant [maintenant] ([seanceDeLaCarte]) et son
/// bouton ([ctaDeSeance]), `null` sans seance (ou tant que les seances ne se
/// lisent pas). La salle est rejoignable quand le bouton est
/// [EtatCtaSeance.rejoindre].
final ProviderFamily<CarteSeanceEnseignant?, DateTime>
carteSeanceEnseignantProvider = Provider.autoDispose
    .family<CarteSeanceEnseignant?, DateTime>(
      (Ref ref, DateTime maintenant) {
        final List<SeanceEnseignant>? seances = ref
            .watch(seancesEnseignantProvider)
            .value;
        if (seances == null) return null;
        // Le depassement de chaque Classe, lu une fois.
        final Map<String?, Duration> graces = <String?, Duration>{
          for (final String? g in <String?>{
            for (final SeanceEnseignant s in seances) s.groupeId,
          })
            g: ref.watch(depassementClasseProvider(g)),
        };
        Duration graceDe(String? g) => graces[g] ?? graceApresFin;
        // Le point ou le cahier : la regle vient du serveur. Pas encore lue ou
        // illisible, le bouton mene au point, jamais a un cahier inutile.
        final AsyncValue<EtatsPoints> lecture = ref.watch(etatsPointsProvider);
        final Set<String> recus = ref.watch(pointsRecusProvider);
        final EtatsPoints etats = (lecture.value ?? EtatsPoints.illisible).avec(
          recus,
        );
        EtatPoint pointDe(SeanceEnseignant s) => etats.pour(s.id, s.debut);
        // Ce que « A terminer » montre deja, sur la meme page.
        final Set<String> aTerminer = <String>{
          for (final PointAFaire p in pointsRestants(
            ref.watch(pointsAFaireProvider),
            recus,
          ))
            p.seanceId,
          for (final CahierEnRetard c in cahiersRestants(
            ref.watch(cahiersEnRetardProvider),
            recus,
          ))
            c.seanceId,
        };
        final SeanceEnseignant? seance = seanceDeLaCarte(
          seances,
          maintenant,
          fenetreAcces: seuilOuvertureSalle,
          graceApresFin: graceApresFin,
          graceDe: graceDe,
          pointDe: pointDe,
          dejaDansATerminer: (SeanceEnseignant s) => aTerminer.contains(s.id),
        );
        if (seance == null) return null;
        return (
          seance: seance,
          cta: ctaDeSeance(
            seance,
            maintenant,
            fenetreAcces: seuilOuvertureSalle,
            graceApresFin: graceApresFin,
            graceDe: graceDe,
            pointDe: pointDe,
          ),
        );
      },
      // La demonstration de l'enseignant surcharge les seances dans un
      // ProviderScope imbrique : la carte suit leur portee.
      dependencies: <ProviderOrFamily>[seancesEnseignantProvider],
    );
