// Le moteur des livres (lot LIVRES-1, directeur, 30/11/2026 : « il faut
// penser des maintenant a un algo ou moteur [...] que l'app marche bien,
// rapidement, sans surcharger la base »). Un seul point d'entree pour les
// ecrans : ces providers. Etat des lieux et regles :
// `docs/current/LIVRES-MOTEUR.md`.

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Le type d'une famille de providers vit dans `misc.dart` (Riverpod 3).
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;

import '../config/env.dart';
import '../reseau/service_reseau.dart';
import '../video/livekit_session_provider.dart' show moteurSalleProvider;
import '../video/video_session_provider.dart' show EtatSalle;
import 'catalogue_livres.dart';
import 'catalogue_madina15.g.dart';
import 'catalogue_tanzil.g.dart';
import 'chargeur_livres.dart';
import 'livre_tranches.dart';
import 'polices_livres.dart';
import 'prechargement_livres.dart';

/// Le chargeur des ressources lourdes : Cache Storage dans le navigateur.
final Provider<ChargeurLivres> chargeurLivresProvider =
    Provider<ChargeurLivres>((Ref ref) => ChargeurLivres.dePlateforme());

/// Les cles de version ([RessourceLivre.cle]) des fichiers qu'il faut pour
/// ouvrir la page [numero] du Coran : le sommaire et la tranche de la mise en
/// page de Medine, le sommaire et la tranche du texte.
List<String> clesRessourcesDeLaPage(int numero) => <String>[
  for (final LivreTranches livre in <LivreTranches>[livreMadina15, livreTanzil])
    if (livre.indiceDe(numero) case final int indice) ...<String>[
      livre.sommaire.cle,
      livre.tranches[indice].cle,
    ],
];

/// CHARGEMENT-CODE-1 (revue adverse finale, 04/12, point 2) : le signal de
/// progres des seuls fichiers de la page [numero]
/// ([ChargeurLivres.progresDe]). Un ecran qui attend cette page ne la dit
/// « pas arrivee » qu'apres un delai **sans aucun octet recu pour elle** ; un
/// autre telechargement (le livre en tache de fond, une police, une voisine)
/// ne le repousse pas.
final ProviderFamily<Listenable, int> progresPageCoranProvider =
    Provider.family<Listenable, int>((Ref ref, int numero) {
      final ChargeurLivres chargeur = ref.watch(chargeurLivresProvider);
      return Listenable.merge(<Listenable>[
        for (final String cle in clesRessourcesDeLaPage(numero))
          chargeur.progresDe(cle),
      ]);
    });

/// Les polices des livres.
final Provider<PolicesLivres> policesLivresProvider = Provider<PolicesLivres>(
  (Ref ref) => PolicesLivres(chargeur: ref.watch(chargeurLivresProvider)),
);

/// Les livres du Coran (lot LIVRES-2) : le texte Tanzil, et la mise en page
/// de Medine quand elle est active (`MUSHAF_15L`, vrai en production).
List<LivreTranches> livresDuCoran({bool madina15 = true}) => <LivreTranches>[
  livreTanzil,
  if (madina15) livreMadina15,
];

/// Vrai pendant un appel video : de la connexion a la sortie.
bool estEnAppel(EtatSalle etat) => switch (etat) {
  EtatSalle.absent || EtatSalle.echec || EtatSalle.retire => false,
  EtatSalle.connexion ||
  EtatSalle.connecte ||
  EtatSalle.instable ||
  EtatSalle.reconnexion ||
  EtatSalle.retabli => true,
};

/// Le prechargement du Coran, au bon moment : ses polices, puis ses livres
/// entiers (texte et mise en page, tranche par tranche), pour que toute page
/// s'ouvre ensuite depuis l'appareil, hors ligne compris.
final Provider<PrechargementLivres> prechargementLivresProvider =
    Provider<PrechargementLivres>((Ref ref) {
      final PrechargementLivres prechargement = PrechargementLivres(
        precharger: () async {
          final bool polices = await ref
              .read(policesLivresProvider)
              .preparer(policesCoran);
          bool livres = true;
          for (final LivreTranches livre in livresDuCoran(
            madina15: Env.mushaf15LActif,
          )) {
            livres =
                await prechargerLivre(
                  ref.read(chargeurLivresProvider),
                  livre,
                ) &&
                livres;
          }
          return polices && livres;
        },
        appelEnCours: () =>
            estEnAppel(ref.read(moteurSalleProvider).etatCourant),
        horsLigne: () => ref.read(horsLigneProvider).value ?? false,
        economieDonnees: economieDeDonneesAppareil,
      );
      ref.onDispose(prechargement.arreter);
      return prechargement;
    });

/// A poser sur un ecran qui montre une seance prevue (Journee de
/// l'enseignant, accueil de l'eleve) : le Coran (polices, texte, mise en
/// page) se charge avant la seance, jamais pendant l'appel. Sans effet avant
/// le premier ecran, donc dans les tests.
void prechargerLivresAvantSeance(WidgetRef ref) =>
    ref.read(prechargementLivresProvider).avantSeance();

/// A l'ouverture du Coran (lot LIVRES-2) : la page demandee se lit tout de
/// suite (sa tranche seule) ; le reste du livre suit en tache de fond, aux
/// memes conditions (appareil libre, ni appel, ni hors ligne, ni economie de
/// donnees). Une seule fois par visite, comme avant une seance.
void prechargerLivresALaLecture(WidgetRef ref) =>
    ref.read(prechargementLivresProvider).avantSeance();
