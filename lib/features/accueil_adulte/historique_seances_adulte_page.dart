// L'historique des seances passees de l'eleve adulte : la page dediee qu'ouvre
// « Voir tout » des dernieres seances de l'Accueil adulte. Un mois a la fois,
// la meme carte que l'Historique d'une famille ([CoursDuMois]).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/session/session_controleur.dart';
import '../../core/widgets/page_shell.dart';
import '../suivi_foyer/composants_historique.dart' show ColonneHistorique;
import '../suivi_foyer/cours_du_mois.dart';

/// L'historique des seances passees de l'eleve adulte.
class HistoriqueSeancesAdultePage extends ConsumerWidget {
  /// Cree la page.
  const HistoriqueSeancesAdultePage({
    required this.onRetour,
    super.key,
    this.horloge = DateTime.now,
  });

  /// Le retour vers l'Accueil.
  final VoidCallback onRetour;

  /// Horloge injectable : le mois ouvert.
  final DateTime Function() horloge;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageShell(
    titre: t.adulte.historique.titre,
    onRetour: onRetour,
    child: ColonneHistorique(
      child: switch (ref.watch(sessionProvider).profileId) {
        final String moi => CoursDuMois(
          eleveId: moi,
          maintenant: horloge(),
          avantLePremier: t.historique.mois.avantLePremier,
        ),
        _ => const SizedBox.shrink(),
      },
    ),
  );
}
