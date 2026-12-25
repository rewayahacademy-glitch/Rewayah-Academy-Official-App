import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart' show portAgeEleveProvider;
import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/widgets/nav_shell.dart';
import '../../core/widgets/page_shell.dart';
import '../pause_famille/entree_pause.dart';
import '../point_seance/historique_seances.dart';
import '../suivi_foyer/carte_messages_academie.dart';
import '../suivi_foyer/carte_suivi_pedagogique.dart';
import '../suivi_foyer/composants_historique.dart' show ColonneHistorique;
import '../suivi_foyer/cours_du_mois.dart';
import 'entree_bibliotheque.dart';

/// Le suivi de l'eleve : ou il en est, puis ses cours, un mois a la fois
/// ([CoursDuMois], la meme carte que l'Historique de sa famille).
///
/// La borne d'acces vient du serveur : cette page ne filtre rien et ne rend
/// aucune donnee d'un autre participant.
class SuiviElevePage extends ConsumerWidget {
  /// Cree le suivi de l'eleve.
  const SuiviElevePage({super.key, this.horloge = DateTime.now});

  /// Horloge injectable : le mois ouvert.
  final DateTime Function() horloge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    return PageShell(
      // Le titre de la page est le libelle de son onglet, lu dans la meme
      // fonction que la barre : une seule source.
      titre: titreOngletSuivi(session),
      child: ColonneHistorique(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // La Bibliotheque en tete de « Ma classe » : un raccourci vers
            // l'espace Apprendre, qui n'a qu'une Bibliotheque.
            const EntreeBibliothequeMaClasse(chemin: Routes.eleveApprendre),
            const CarteSuiviPedagogique(),
            // L'eleve adulte demande sa pause ; jamais rendue a un enfant.
            const EntreePause(),
            // Ce qui est a renforcer et ce qui est acquis (rien pour le compte
            // d'un enfant de 6 a 9 ans : le serveur ne l'ouvre pas).
            const BlocHistoriqueSeances(
              lignesMax: 0,
              seulementPoints: true,
              avecTitre: false,
            ),
            const CarteMessagesAcademie(),
            if (session.profileId case final String moi)
              CoursDuMois(
                eleveId: moi,
                titre: t.historique.mois.mesCours,
                maintenant: horloge(),
                avantLePremier: t.historique.mois.avantLePremier,
                // La raison d'une annulation, a « tu » pour l'enfant (mineur ou
                // Interface guidee), la regle de l'Accueil de l'eleve.
                lecteur:
                    AppMetriques.of(context).estEnfant ||
                        ref.read(portAgeEleveProvider).ageDeLEleve().tutoiement
                    ? LecteurMotif.enfant
                    : LecteurMotif.famille,
              ),
          ],
        ),
      ),
    );
  }
}

/// Le libelle de l'onglet qui mene a cette page, lu dans [destinationsPour],
/// la fonction qui construit la barre (« Ma classe » pour l'eleve, « Suivi »
/// pour l'eleve adulte). Repli sur « Ma classe » hors coquille eleve.
String titreOngletSuivi(SessionState session) {
  final AppRole? role = session.role;
  if (role == null) return t.nav.eleve.maClasse;
  for (final Destination d in destinationsPour(
    role: role,
    mode: InterfaceMode.standard,
    eleveAdulte: session.barreEleveAdulte,
  )) {
    if (d.chemin == Routes.eleveSuivi) return d.libelle;
  }
  return t.nav.eleve.maClasse;
}
