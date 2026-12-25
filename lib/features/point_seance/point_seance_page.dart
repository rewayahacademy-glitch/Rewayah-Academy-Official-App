// La page du cahier de la seance : la lecture, ses etats, le retour. Les cartes
// sont dans `cartes_cahier.dart`. Le serveur decide de tout (presents, tirage,
// delai, proposition). Guide de l'enseignant, partie 5 : tant que ce cahier
// manque, la paie du mois attend ; la page le dit avant l'envoi.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/dates_appareil.dart' show jourDansLaPhrase;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/point_seance/brouillon_point.dart';
import '../../core/point_seance/envois_cahier.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import 'cartes_cahier.dart';

export 'cartes_cahier.dart' show libelleReponsePoint;

/// La page du point de fin de seance de [seanceId].
class PointSeancePage extends ConsumerWidget {
  /// Cree la page.
  const PointSeancePage({required this.seanceId, super.key});

  /// La seance.
  final String seanceId;

  void _retour(BuildContext context) {
    final GoRouter routeur = GoRouter.of(context);
    // Le point ouvert depuis la salle revient la ou la salle avait ete ouverte
    // (`?retour=`).
    final String? origine = cheminRetourValide(
      routeur.routeInformationProvider.value.uri.queryParameters['retour'],
    );
    // A la place de l'entree du point (la page fermee ne se rouvre pas) ; sinon
    // le retour commun.
    if (origine != null) {
      sansEntreeNouvelle(context, () => routeur.go(origine));
    } else {
      retourBureau(context, repli: Routes.enseignantJournee);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<PointSeance?> lecture = ref.watch(
      pointSeanceProvider(seanceId),
    );
    void relire() => ref.invalidate(pointSeanceProvider(seanceId));

    final PointSeance? point = lecture.value;
    final Widget corps;
    // Les gestes gardes sur l'appareil se relisent avant que la page s'ouvre.
    final bool prets =
        ref.watch(brouillonsPretsProvider).hasValue &&
        ref.watch(envoisPretsProvider).hasValue;
    if (!prets || (!lecture.hasValue && !lecture.hasError)) {
      corps = const Skeleton.liste(
        key: ValueKey<String>('point-seance-chargement'),
        lignes: 4,
      );
    } else if (point == null) {
      // Hors ligne, le bandeau de la page le dit ; le bloc dit ce qui manque.
      final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
      corps = horsLigne
          ? EtatSysteme.sansDonnees(
              key: const ValueKey<String>('point-seance-erreur'),
              quoi: t.pointSeance.sansDonnees,
              onAction: relire,
            )
          : EtatSysteme(
              key: const ValueKey<String>('point-seance-erreur'),
              nature: NatureEtat.echecServeur,
              phrase: t.pointSeance.erreur,
              libelleAction: t.commun.reessayer,
              onAction: relire,
            );
    } else if (!point.tenue) {
      corps = EmptyState(
        key: const ValueKey<String>('point-seance-non-tenue'),
        message: t.pointSeance.nonTenueTitre,
        invitation: t.pointSeance.nonTenue,
        icone: AppIcons.attente,
        registre: RegistreVide.subi,
      );
    } else if (point.eleves.isEmpty) {
      corps = EmptyState(
        key: const ValueKey<String>('point-seance-vide'),
        message: t.pointSeance.aucunPresent,
        icone: AppIcons.suivi,
        registre: RegistreVide.subi,
      );
    } else {
      corps = CartesCahier(
        // Une page relue garde ce qui est saisi ; seul un cahier qui passe
        // d'« a envoyer » a « envoye » repart de ce que le serveur a recu.
        key: ValueKey<String>('point-${point.seanceId}-${point.envoye}'),
        point: point,
        onRelire: relire,
        onFermer: () {
          if (context.mounted) _retour(context);
        },
      );
    }

    return PageShell(
      titre: t.pointSeance.titre,
      sousTitre: point == null
          ? null
          : t.pointSeance.sousTitre(
              classe: point.classe,
              jour: jourDansLaPhrase(point.debut.weekday),
              numero: '${point.debut.day}',
              mois: t.commun.dates.mois[point.debut.month - 1],
            ),
      onRetour: () => _retour(context),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppPage.largeurMaxContenu,
          ),
          child: corps,
        ),
      ),
    );
  }
}
