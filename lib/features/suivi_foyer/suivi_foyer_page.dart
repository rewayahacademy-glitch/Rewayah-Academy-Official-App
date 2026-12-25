import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/appairage/service_appairage.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/planning/service_planning.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/enfant_de_l_adresse.dart';
import '../pause_famille/entree_pause.dart';
import '../point_seance/historique_seances.dart';
import 'carte_messages_academie.dart';
import 'carte_suivi_pedagogique.dart';
import 'composants_historique.dart';
import 'cours_du_mois.dart';

/// L'Historique du tuteur, segment Seances (`/tuteur/suivi`, alias
/// `/tuteur/historique`).
///
/// Titre et cloche (coquille), selecteur de profils (contrat K1, meme
/// selection que l'Accueil), segment Seances / Observations, ou en est
/// l'enfant, puis ses cours, un mois a la fois ([CoursDuMois], directeur,
/// 25/12/2026 : la page ne s'allonge plus cours apres cours).
///
/// Trois regles tenues par test :
///
///   * **le sort du cours passe avant l'etat de l'eleve** (annule, non tenu) ;
///   * **aucune absence deduite d'une deconnexion** : apres la seance, un
///     lien coupe, un depart ou un calcul non confirme se disent « En cours de
///     verification » ;
///   * **aucune action d'ecriture** : l'Historique se lit ; corriger une
///     presence appartient a l'enseignant et a l'administration.
class SuiviFoyerPage extends ConsumerWidget {
  /// Cree la page.
  const SuiviFoyerPage({super.key, this.horloge = DateTime.now});

  /// D'ou vient l'instant courant (injectable pour les tests).
  final DateTime Function() horloge;

  @override
  Widget build(BuildContext context, WidgetRef ref) => EnfantDeLAdresse(
    chemin: Routes.tuteurSuivi,
    builder: (BuildContext _, String? _) => PageShell(
      titre: t.nav.tuteur.suivi,
      child: ColonneHistorique(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const EnteteHistorique(segment: SegmentHistorique.seances),
            Ecart.vLg,
            _Corps(maintenant: horloge()),
          ],
        ),
      ),
    ),
  );
}

class _Corps extends ConsumerWidget {
  const _Corps({required this.maintenant});

  final DateTime maintenant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La note de fuseau se relit avec l'horloge de la personne.
    ref.watch(monHorlogeProvider);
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // « Où en est `prénom` », en tete.
        CarteSuiviPedagogique(eleveId: retenu.eleveId, prenom: retenu.prenom),
        // Le tuteur demande la pause.
        EntreePause(eleveId: retenu.eleveId),
        // Les messages de l'academie sur l'enfant choisi, s'il y en a.
        CarteMessagesAcademie(eleveId: retenu.eleveId, prenom: retenu.prenom),
        // Ce qui est a renforcer et ce qui est acquis, ecrit par le systeme ;
        // le detail de chaque cours est dans son jour, plus bas.
        BlocHistoriqueSeances(
          eleveId: retenu.eleveId,
          lignesMax: 0,
          seulementPoints: true,
          avecTitre: false,
        ),
        CoursDuMois(
          // Un enfant, un calendrier : le choix d'un autre repart du mois
          // courant.
          key: ValueKey<String>('cours-du-mois-${retenu.eleveId}'),
          eleveId: retenu.eleveId,
          titre: t.historique.mois.sesCours,
          maintenant: maintenant,
          avantLePremier: t.historique.seances.videPhrase(
            dePrenom: deDevant(retenu.prenom),
          ),
          // Empile (la page, son mois et sa position restent dessous) ;
          // l'adresse du detail reste la vraie.
          onSeance: (Seance s) => unawaited(
            GoRouter.of(context).push<void>(
              Uri(
                path: Routes.seancePour(s.id),
                queryParameters: <String, String>{'eleve': s.eleveId},
              ).toString(),
            ),
          ),
        ),
        // Une phrase dit que l'heure est celle de l'appareil, quand c'est le
        // cas.
        if (estHeureDeLAppareil(maintenant)) ...<Widget>[
          Ecart.vMd,
          NoteHistorique(t.historique.fuseauListe),
        ],
      ],
    );
  }
}
