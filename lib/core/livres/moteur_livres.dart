// Le moteur des livres (lot LIVRES-1, directeur, 30/11/2026 : « il faut
// penser des maintenant a un algo ou moteur [...] que l'app marche bien,
// rapidement, sans surcharger la base »). Un seul point d'entree pour les
// ecrans : ces providers. Etat des lieux et regles :
// `docs/current/LIVRES-MOTEUR.md`.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reseau/service_reseau.dart';
import '../video/livekit_session_provider.dart' show moteurSalleProvider;
import '../video/video_session_provider.dart' show EtatSalle;
import 'catalogue_livres.dart';
import 'chargeur_livres.dart';
import 'polices_livres.dart';
import 'prechargement_livres.dart';

/// Le chargeur des ressources lourdes : Cache Storage dans le navigateur.
final Provider<ChargeurLivres> chargeurLivresProvider =
    Provider<ChargeurLivres>((Ref ref) => ChargeurLivres.dePlateforme());

/// Les polices des livres.
final Provider<PolicesLivres> policesLivresProvider = Provider<PolicesLivres>(
  (Ref ref) => PolicesLivres(chargeur: ref.watch(chargeurLivresProvider)),
);

/// Vrai pendant un appel video : de la connexion a la sortie.
bool estEnAppel(EtatSalle etat) => switch (etat) {
  EtatSalle.absent || EtatSalle.echec || EtatSalle.retire => false,
  EtatSalle.connexion ||
  EtatSalle.connecte ||
  EtatSalle.instable ||
  EtatSalle.reconnexion ||
  EtatSalle.retabli => true,
};

/// Le prechargement des polices du Coran, au bon moment.
final Provider<PrechargementLivres> prechargementLivresProvider =
    Provider<PrechargementLivres>((Ref ref) {
      final PrechargementLivres prechargement = PrechargementLivres(
        precharger: () =>
            ref.read(policesLivresProvider).preparer(policesCoran),
        appelEnCours: () =>
            estEnAppel(ref.read(moteurSalleProvider).etatCourant),
        horsLigne: () => ref.read(horsLigneProvider).value ?? false,
        economieDonnees: economieDeDonneesAppareil,
      );
      ref.onDispose(prechargement.arreter);
      return prechargement;
    });

/// A poser sur un ecran qui montre une seance prevue (Journee de
/// l'enseignant, accueil de l'eleve) : les polices du Coran se chargent
/// avant la seance, jamais pendant l'appel. Sans effet avant le premier
/// ecran, donc dans les tests.
void prechargerLivresAvantSeance(WidgetRef ref) =>
    ref.read(prechargementLivresProvider).avantSeance();
