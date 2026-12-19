import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/appairage/service_appairage.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/planning/service_planning.dart';
import '../../core/presence/service_presence.dart';
import '../../core/router/routes.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/suivi/groupes_seances.dart';
import '../../core/suivi/service_suivi.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/enfant_de_l_adresse.dart';
import '../pause_famille/entree_pause.dart';
import '../point_seance/historique_seances.dart';
import 'carte_messages_academie.dart';
import 'carte_suivi_pedagogique.dart';
import 'composants_historique.dart';
import 'donnees_historique.dart';
import 'filtres_historique.dart';
import 'vue_suivi_foyer.dart';

/// L'Historique du tuteur, segment Seances (`/tuteur/suivi`, alias
/// `/tuteur/historique` ; mandat Tuteur V1, lot E sous-paquet 2).
///
/// Composition de la maquette V8 D2 : titre et cloche (coquille), selecteur
/// de profils (contrat K1, meme selection que l'Accueil), segment Seances /
/// Observations, filtres Classe / Periode / Statut, puis UNE carte de lignes
/// separees par un filet. Sur bureau, la meme colonne alignee au debut,
/// bornee a la largeur de lecture.
///
/// Trois regles tenues par test :
///
///   * **le sort du cours passe avant l'etat de l'eleve** (annule, non tenu) ;
///   * **aucune absence deduite d'une deconnexion** : apres la seance, un
///     lien coupe, un depart ou un calcul non confirme se disent « En cours de
///     verification » ;
///   * **aucune action d'ecriture** : l'Historique se lit ; corriger une
///     presence appartient a l'enseignant et a l'administration.
///
/// Le reseau (eleve, enseignant) de l'ancienne capture n'est pas affiche : il
/// n'est pas mesure (DB-HIS-03). La classe vient de `sessions.groupe_id` et
/// de son nom, lus avec la seance cote serveur (point 4, 07/11/2026) : une
/// classe quittee ou close garde son nom.
class SuiviFoyerPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const SuiviFoyerPage({super.key, this.horloge = DateTime.now});

  /// D'ou vient l'instant courant (injectable pour les tests).
  final DateTime Function() horloge;

  @override
  ConsumerState<SuiviFoyerPage> createState() => _SuiviFoyerPageEtat();
}

class _SuiviFoyerPageEtat extends ConsumerState<SuiviFoyerPage> {
  /// L'entree depuis la Classe (lot C) : `?eleve=&classe=`. Une demande,
  /// jamais une autorisation : un eleve inconnu du foyer est ignore par K1.
  /// H19-F (S1-08) : relue a CHAQUE ouverture de la page, plus seulement a la
  /// premiere (`EnfantDeLAdresse` ; l'enfant, lui, y devient le choix).
  void _surDemande(Map<String, String> parametres) {
    final String? classe = parametres['classe'];
    if (classe == null || classe.isEmpty) return;
    ref
        .read(filtresSeancesProvider.notifier)
        .poser(FiltresHistorique<StatutHistorique>(classeId: classe));
  }

  @override
  Widget build(BuildContext context) {
    // HEURES-PROFIL H4 : la page se redessine quand le fuseau du profil arrive.
    ref.watch(monHorlogeProvider);
    final DateTime maintenant = widget.horloge();
    final FiltresHistorique<StatutHistorique> filtres = ref.watch(
      filtresSeancesProvider,
    );
    return EnfantDeLAdresse(
      chemin: Routes.tuteurSuivi,
      surDemande: _surDemande,
      builder: (BuildContext _, String? _) => PageShell(
        titre: t.historique.titre,
        child: ColonneHistorique(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              EnteteHistorique(
                segment: SegmentHistorique.seances,
                maintenant: maintenant,
              ),
              Ecart.vLg,
              _Corps(
                maintenant: maintenant,
                filtres: filtres,
                onFiltres: ref.read(filtresSeancesProvider.notifier).poser,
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
  final FiltresHistorique<StatutHistorique> filtres;
  final ValueChanged<FiltresHistorique<StatutHistorique>> onFiltres;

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
      return const Skeleton.liste(lignes: 4);
    }
    final ProfilEleveFoyer? retenu = ref.watch(eleveSelectionneProvider).value;
    if (retenu == null) {
      return EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.historique.seances.videTitre,
        phrase: t.historique.seances.videPhraseFoyer,
      );
    }

    final Widget seances = BlocAsynchrone<List<Seance>>(
      valeur: ref.watch(seancesDuSuiviProvider),
      squelette: const Skeleton.liste(lignes: 4),
      onReessayer: () => ref
        ..invalidate(seancesDuSuiviProvider)
        ..invalidate(presenceDuSuiviProvider)
        ..invalidate(groupesDesSeancesProvider),
      construire: (List<Seance> seances) => _Liste(
        seances: seances,
        eleve: retenu,
        maintenant: maintenant,
        filtres: filtres,
        onFiltres: onFiltres,
      ),
    );
    // D1-ter (03/11/2026) : les messages de l'academie sur l'enfant choisi,
    // en tete, s'il y en a (emplacement propose, SM-51).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // SUIVI-ELEVE (07/11/2026) : « Où en est `prénom` », en tete.
        CarteSuiviPedagogique(eleveId: retenu.eleveId, prenom: retenu.prenom),
        // CALENDRIER-ET-PAUSES (12/11/2026) : le tuteur demande la pause.
        EntreePause(eleveId: retenu.eleveId),
        CarteMessagesAcademie(eleveId: retenu.eleveId, prenom: retenu.prenom),
        // POINT-DE-SEANCE : ce qui est a renforcer, ce qui est acquis, ou la
        // classe s'est arretee, seance par seance, ecrit par le systeme.
        BlocHistoriqueSeances(
          eleveId: retenu.eleveId,
          lignesMax: 4,
          seulementPoints: true,
        ),
        seances,
      ],
    );
  }
}

class _Liste extends ConsumerWidget {
  const _Liste({
    required this.seances,
    required this.eleve,
    required this.maintenant,
    required this.filtres,
    required this.onFiltres,
  });

  final List<Seance> seances;
  final ProfilEleveFoyer eleve;
  final DateTime maintenant;
  final FiltresHistorique<StatutHistorique> filtres;
  final ValueChanged<FiltresHistorique<StatutHistorique>> onFiltres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<PresenceParticipant>?> presence = ref.watch(
      presenceDuSuiviProvider,
    );
    final List<PresenceParticipant>? presences = presence.value;
    final bool presenceIllisible =
        !presence.isLoading && (presence.hasError || presences == null);
    final Map<String, String> classeDe = ref.watch(classeDesSeancesProvider);
    final Map<String, GroupSummaryVM> classes = ref.watch(
      classesCourantesProvider,
    );
    final Map<String, String> noms = ref.watch(nomsClassesDesSeancesProvider);

    final List<LigneSuivi> toutes = seancesPassees(
      seances: seances,
      presences: presences,
      maintenant: maintenant,
      eleveId: eleve.eleveId,
    );
    if (toutes.isEmpty) {
      return EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.historique.seances.videTitre,
        phrase: t.historique.seances.videPhrase(
          dePrenom: deDevant(eleve.prenom),
        ),
      );
    }

    // Les choix des menus se derivent de la lecture : une classe ou un statut
    // sans ligne serait une impasse construite a la main.
    final Map<String, String> classesPresentes = <String, String>{
      for (final LigneSuivi l in toutes)
        if (classeDe[l.seance.id] case final String id)
          if (nomClasseDeSeance(l.seance.id, classes[id], noms)
              case final String nom)
            id: nom,
    };
    final Map<StatutHistorique, int> parStatut = <StatutHistorique, int>{};
    for (final LigneSuivi l in toutes) {
      parStatut.update(statutDe(l), (int n) => n + 1, ifAbsent: () => 1);
    }
    final List<LigneSuivi> retenues = filtrerSeances(
      toutes,
      filtres,
      classeDe: (String id) => classeDe[id],
      maintenant: maintenant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BarreFiltresHistorique<StatutHistorique>(
          filtres: filtres,
          classes: classesPresentes,
          statuts: <(StatutHistorique, int)>[
            for (final StatutHistorique s in StatutHistorique.values)
              if (parStatut[s] case final int n) (s, n),
          ],
          onFiltres: onFiltres,
        ),
        Ecart.vLg,
        if (retenues.isEmpty)
          EtatSysteme(
            nature: NatureEtat.aucunResultat,
            titre: t.historique.seances.filtreVideTitre,
            phrase: t.historique.seances.filtreVidePhrase,
            onAction: () =>
                onFiltres(const FiltresHistorique<StatutHistorique>()),
          )
        else ...<Widget>[
          if (presenceIllisible) ...<Widget>[
            NoteHistorique(t.historique.presenceIllisible),
            Ecart.vMd,
          ],
          ListeHistorique(
            entetes: (
              date: t.historique.table.date,
              classe: t.historique.table.classe,
              statut: t.historique.table.presence,
            ),
            entrees: <EntreeHistorique>[
              for (final LigneSuivi l in retenues)
                _ligne(
                  context,
                  l,
                  classes[classeDe[l.seance.id]],
                  nomClasseDeSeance(
                    l.seance.id,
                    classes[classeDe[l.seance.id]],
                    noms,
                  ),
                ),
            ],
          ),
          Ecart.vMd,
          // HEURES-PROFIL H4 (garde-cap, 12/11/2026) : les heures sont au
          // fuseau du profil ; la mention ne dit l'appareil que s'il sert.
          if (estHeureDeLAppareil(DateTime.now()))
            NoteHistorique(t.historique.fuseauListe),
          if (seances.length >= plafondSuiviFoyer) ...<Widget>[
            Ecart.vXs,
            NoteHistorique(
              t.historique.seances.tronquee(nombre: plafondSuiviFoyer),
            ),
          ],
        ],
      ],
    );
  }

  EntreeHistorique _ligne(
    BuildContext context,
    LigneSuivi l,
    GroupSummaryVM? classe,
    String? nomLu,
  ) {
    final String nom = nomLu ?? t.historique.classeInconnue;
    final String statut = libelleStatut(l);
    final bool annulee = statutDe(l) == StatutHistorique.annule;
    // H26 (18/12/2026) : la raison d'une annulation se lit aussi dans la
    // liste, la meme phrase que le detail (ELV-2-BIS), coupee a quatre
    // lignes ; sans raison connue, rien de plus, comme le detail.
    final String? raison = annulee
        ? l.seance.motifAnnulation?.phrase(pour: LecteurMotif.famille)
        : null;
    return EntreeHistorique(
      cle: ValueKey<String>('seance-${l.seance.id}-${l.seance.eleveId}'),
      date: dateCourte(chezMoi(l.seance.debut)),
      meta: plageHoraire(chezMoi(l.seance.debut), chezMoi(l.seance.fin)),
      titre: nom,
      sousTitre: enseignantAffiche(l.seance, classe),
      statut: statut,
      ton: statutDe(l).ton,
      annulee: annulee,
      raison: raison,
      semantique: t.historique.seances.ouvrir(
        date: dateLongueHistorique(l.seance.debut),
        classe: nom,
        etat: raison == null
            ? statut
            : t.historique.seances.etatAvecMotif(etat: statut, motif: raison),
      ),
      // NAV-FAMILLE-ENSEIGNANT : empile (la liste, ses filtres et sa
      // position restent dessous) ; l'adresse du detail reste la vraie.
      onPress: () => unawaited(
        GoRouter.of(context).push<void>(
          Uri(
            path: Routes.seancePour(l.seance.id),
            queryParameters: <String, String>{'eleve': l.seance.eleveId},
          ).toString(),
        ),
      ),
    );
  }
}
