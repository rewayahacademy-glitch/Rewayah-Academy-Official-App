import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/appairage/service_appairage.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_observation/port_historique_observations.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/enfant_de_l_adresse.dart';
import 'composants_historique.dart';
import 'donnees_historique.dart';
import 'filtres_historique.dart';

/// L'Historique du tuteur, segment Observations (`/tuteur/suivi/observations`,
/// maquette V8 D2, lot E sous-paquet 2).
///
/// Une ligne par seance observee et par eleve : date, nombre de visites et
/// duree totale **ecrite par le serveur** (sinon « Duree non confirmee »),
/// classe, eleve, statut. Le motif de fin n'est jamais affiche : le serveur
/// ecrit toujours « sortie volontaire » (DB-OBS-04) ; « Limite atteinte » de
/// la maquette n'est donc pas reproduit. Une visite sans sortie reste
/// « Sortie non enregistree » (DB-OBS-03).
///
/// Source : `guardian_session_visit` (port K4), vingt seances a la fois ; les
/// filtres et les nombres sont ceux du serveur.
class ObservationsPage extends ConsumerWidget {
  /// Cree la page.
  const ObservationsPage({super.key, this.horloge = DateTime.now});

  /// D'ou vient l'instant courant (injectable pour les tests).
  final DateTime Function() horloge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(monHorlogeProvider);
    final DateTime maintenant = horloge();
    final FiltresHistorique<StatutObservation> filtres = ref.watch(
      filtresObservationsProvider,
    );
    // H19-F (S1-07) : l'adresse dit l'enfant choisi, et une ouverture qui en
    // nomme un le demande (`EnfantDeLAdresse`, comme la page des seances).
    return EnfantDeLAdresse(
      chemin: Routes.tuteurSuiviObservations,
      builder: (BuildContext _, String? _) => PageShell(
        titre: t.nav.tuteur.suivi,
        child: ColonneHistorique(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const EnteteHistorique(segment: SegmentHistorique.observations),
              Ecart.vLg,
              _Corps(
                maintenant: maintenant,
                filtres: filtres,
                onFiltres: ref.read(filtresObservationsProvider.notifier).poser,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Corps extends ConsumerWidget {
  const _Corps({
    required this.maintenant,
    required this.filtres,
    required this.onFiltres,
  });

  final DateTime maintenant;
  final FiltresHistorique<StatutObservation> filtres;
  final ValueChanged<FiltresHistorique<StatutObservation>> onFiltres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ProfilEleveFoyer>> profils = ref.watch(
      profilsElevesFoyerProvider,
    );
    if (profils.hasError && !profils.hasValue) {
      return EtatSysteme(
        nature: NatureEtat.echecServeur,
        onAction: () => ref.invalidate(elevesDuFoyerProvider),
      );
    }
    if (!profils.hasValue) {
      return const Skeleton.liste(lignes: 3);
    }
    final ProfilEleveFoyer? retenu = ref.watch(eleveSelectionneProvider).value;
    if (retenu == null) {
      return EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.historique.observations.videTitre,
        phrase: t.historique.observations.videPhraseFoyer,
      );
    }

    final DateTime? borne = filtres.periode.debut(chezMoi(maintenant));
    final DemandeObservations demande = (
      enfantId: retenu.eleveId,
      groupeId: filtres.classeId,
      // Minuit a l'heure que l'ecran montre, comme les dates des lignes.
      depuis: borne == null
          ? null
          : instantChezMoi(borne.year, borne.month, borne.day),
      ouvertes: switch (filtres.statut) {
        StatutObservation.terminee => false,
        StatutObservation.sortieNonEnregistree => true,
        null => null,
      },
    );
    final AsyncValue<PageObservations> premiere = ref.watch(
      pageObservationsProvider((demande: demande, curseur: null)),
    );
    if (premiere.error case final CapaciteIndisponible e) {
      return EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: t.historique.observations.indisponibleTitre,
        phrase: t.historique.observations.indisponiblePhrase,
        dependance: e.dependance,
      );
    }
    final Map<String, GroupSummaryVM> classes = ref.watch(
      classesCourantesProvider,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ListeParPages<PageObservations>(
          // Un enfant, une liste : rien de l'un ne reste sous le nom de l'autre.
          key: ValueKey<String>('observations-${retenu.eleveId}'),
          lecture: (String? curseur) =>
              pageObservationsProvider((demande: demande, curseur: curseur)),
          filtre: demande,
          squelette: const Skeleton.liste(lignes: 3),
          titreEchec: t.historique.observations.echec,
          tete: (PageObservations? derniere) =>
              _filtres(derniere, classes) ?? const SizedBox.shrink(),
          vide: filtres.actifs
              ? EtatSysteme(
                  nature: NatureEtat.aucunResultat,
                  titre: t.historique.observations.filtreVideTitre,
                  phrase: t.historique.observations.filtreVidePhrase,
                  onAction: () =>
                      onFiltres(const FiltresHistorique<StatutObservation>()),
                )
              : EtatSysteme(
                  nature: NatureEtat.aucunResultat,
                  titre: t.historique.observations.videTitre,
                  phrase: t.historique.observations.videPhrase(
                    dePrenom: deDevant(retenu.prenom),
                  ),
                ),
          construire: (PageObservations page) => ListeHistorique(
            entetes: (
              date: t.historique.table.date,
              classe: t.historique.table.classe,
              statut: t.historique.table.statut,
            ),
            entrees: <EntreeHistorique>[
              for (final ObservationsSeance o in page.lignes)
                _ligne(context, o, retenu, classes[o.groupeId]),
            ],
          ),
        ),
        // HEURES-PROFIL H4 (garde-cap, 12/11/2026) : les heures sont au fuseau
        // du profil ; la mention ne dit l'appareil que s'il sert.
        if ((premiere.value?.total ?? 0) > 0 &&
            estHeureDeLAppareil(maintenant)) ...<Widget>[
          Ecart.vMd,
          NoteHistorique(t.historique.fuseauListe),
        ],
      ],
    );
  }

  /// Les menus, remplis par le serveur ; aucun tant que rien n'est lu, ou que
  /// l'enfant n'a aucune observation.
  Widget? _filtres(
    PageObservations? derniere,
    Map<String, GroupSummaryVM> classes,
  ) {
    if (derniere == null || derniere.terminees + derniere.ouvertes == 0) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: BarreFiltresHistorique<StatutObservation>(
        filtres: filtres,
        classes: <String, String>{
          for (final MapEntry<String, String> c in derniere.classes.entries)
            c.key: classes[c.key]?.libelle ?? c.value,
        },
        statuts: <(StatutObservation, int)>[
          if (derniere.terminees > 0)
            (StatutObservation.terminee, derniere.terminees),
          if (derniere.ouvertes > 0)
            (StatutObservation.sortieNonEnregistree, derniere.ouvertes),
        ],
        onFiltres: onFiltres,
      ),
    );
  }

  EntreeHistorique _ligne(
    BuildContext context,
    ObservationsSeance o,
    ProfilEleveFoyer eleve,
    GroupSummaryVM? classe,
  ) {
    final String nom =
        classe?.libelle ?? o.classe ?? t.historique.classeInconnue;
    final StatutObservation statut = statutObservationDe(o);
    final DateTime entree = chezMoi(o.premiereEntreeUtc);
    return EntreeHistorique(
      cle: ValueKey<String>('observation-${o.seanceId}-${o.enfantId}'),
      date: dateCourte(entree),
      meta: resumeVisites(o),
      titre: nom,
      sousTitre: eleve.prenom,
      statut: statut.libelle,
      ton: statut.ton,
      semantique: t.historique.observations.ouvrir(
        date: dateLongueHistorique(entree),
        classe: nom,
        etat: statut.libelle,
      ),
      // Empile ; la liste reste dessous.
      onPress: () => unawaited(
        GoRouter.of(context).push<void>(
          Routes.observationsSeancePour(o.seanceId, eleveId: o.enfantId),
        ),
      ),
    );
  }
}
