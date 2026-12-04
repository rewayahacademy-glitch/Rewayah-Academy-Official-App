import 'package:flutter_riverpod/flutter_riverpod.dart';
// Comme partout ailleurs : le type d'une famille de providers n'est pas
// exporte par l'entree principale de Riverpod 3, il vit dans `misc.dart`.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../coran/service_coran.dart' show pagesMushafMedine;
import '../coran/vue_lecteur.dart' show CauseEchecPage;
import '../livres/chargeur_livres.dart' show MotifEchecLivre, motifEchecDe;
import '../livres/moteur_livres.dart' show chargeurLivresProvider;
import '../livres/polices_livres.dart' show PolicesLivres;
import '../reseau/service_reseau.dart' show horsLigneProvider;
import 'corpus_service_coran.dart';
import 'layout_lignes_indisponible.dart';
import 'page_mushaf_vm.dart';
import 'port_corpus_coran.dart';
import 'port_layout_mushaf.dart';

/// Les 114 sourates, chargees une fois.
final FutureProvider<List<SourateVM>> souratesCoranProvider =
    FutureProvider<List<SourateVM>>(
      (Ref ref) => ref.watch(portCorpusCoranProvider).sourates(),
    );

/// Ce que la source de layout peut promettre, resolu une fois.
/// Revue finale (04/12, point 2) : ces trois lectures n'ont pas de reprise
/// automatique de Riverpod. Une reprise automatique repasse par
/// `AsyncLoading` en gardant l'erreur, exactement comme « Reessayer » : on ne
/// pourrait plus dire si l'ecran attend une relance voulue ou masque un
/// echec. L'echec reste affiche, et « Reessayer » (ou le retour du reseau)
/// relit.
Duration? _sansReprise(int _, Object _) => null;

final FutureProvider<DisponibiliteLayout> disponibiliteLayoutProvider =
    FutureProvider<DisponibiliteLayout>(
      (Ref ref) => ref.watch(portLayoutMushafProvider).disponibilite(),
      retry: _sansReprise,
    );

/// Une page du corpus.
///
/// **Une famille par numero de page** : un lecteur ouvre une page a la fois.
/// Meme choix que `pageCoranProvider`, dont celui-ci est l'equivalent au
/// niveau du moteur. Depuis LIVRES-2, la page vient d'une tranche de vingt
/// pages du moteur des livres (aucune requete en base) ; le livre entier se
/// telecharge en tache de fond, au bon moment, jamais pour afficher une page.
final FutureProviderFamily<PageCorpus?, int> pageCorpusProvider =
    FutureProvider.family<PageCorpus?, int>(
      (Ref ref, int numero) => ref.watch(portCorpusCoranProvider).page(numero),
      retry: _sansReprise,
    );

/// PAGES-FLUIDES (directeur, 12/11/2026) : les pages a lire en avance quand
/// la page [numero] s'affiche, pour que le tour suivant soit immediat : la
/// precedente et la suivante, bornees a l'edition. **Pas plus loin.** Depuis
/// LIVRES-2, lire une voisine ne coute rien a la base : elle est le plus
/// souvent dans la tranche deja lue.
List<int> pagesVoisines(int numero, {int nombrePages = pagesMushafMedine}) =>
    <int>[
      if (numero > 1 && numero <= nombrePages) numero - 1,
      if (numero >= 1 && numero < nombrePages) numero + 1,
    ];

/// La mise en page d'une page, quand une source la fournit.
final FutureProviderFamily<LayoutPage?, int> layoutPageProvider =
    FutureProvider.family<LayoutPage?, int>(
      (Ref ref, int numero) =>
          ref.watch(portLayoutMushafProvider).layoutDe(numero),
      retry: _sansReprise,
    );

/// Une page du mushaf, prete a rendre.
///
/// C'est le seul point ou corpus, sourates et layout se rencontrent. Un ecran
/// n'assemble jamais ces trois sources lui-meme : il en resterait toujours un
/// qui oublierait d'interroger la disponibilite du layout, et afficherait une
/// page approximee sans le dire.
///
/// LIVRES-2 (30/11/2026) : la mise en page arrive par le reseau (une tranche
/// de vingt pages du moteur des livres), plus du code compile. Tant qu'une
/// source qui promet des lignes reelles ne les a pas rendues, la page est
/// **en chargement** (le squelette), jamais composee en texte continu pour
/// sauter ensuite en page de Medine sous les yeux du lecteur ; si elle n'a
/// pas pu les lire, la page est **indisponible** (« Reessayer »).
final FutureProviderFamily<PageMushafVM, int>
pageMushafProvider = FutureProvider.family<PageMushafVM, int>((
  Ref ref,
  int numero,
) async {
  final AsyncValue<PageCorpus?> page = ref.watch(pageCorpusProvider(numero));
  final AsyncValue<List<SourateVM>> sourates = ref.watch(souratesCoranProvider);
  final AsyncValue<DisponibiliteLayout> disponibilite = ref.watch(
    disponibiliteLayoutProvider,
  );
  final AsyncValue<LayoutPage?> layout = ref.watch(layoutPageProvider(numero));

  // `hasValue` et non le type d'execution : Riverpod 3 relance un provider en
  // echec tout seul, et l'etat repasse par `AsyncLoading` en conservant
  // `hasError` (piege deja paye, `lib/CLAUDE.md`).
  //
  // Revue finale (04/12, point 2) : une relecture (« Reessayer ») garde
  // l'ancienne erreur avec `isLoading` a vrai. Sans valeur, c'est une attente :
  // l'ancienne cause ne reste pas a l'ecran sans signe de relance. Les trois
  // sources n'ont plus de reprise automatique (voir `_sansReprise`) : un
  // chargement qui garde une erreur est donc toujours une relance voulue.
  bool attend(AsyncValue<Object?> v) =>
      (!v.hasValue && !v.hasError) || (v.isLoading && !v.hasValue);
  final bool lignesPromises =
      attend(disponibilite) ||
      disponibilite.value == DisponibiliteLayout.fidele;
  final bool layoutEnLecture =
      lignesPromises && (attend(disponibilite) || attend(layout));
  final bool layoutEnEchec =
      lignesPromises &&
      layout.hasError &&
      !layout.hasValue &&
      !layout.isLoading;

  // CHARGEMENT-CODE-1 (K-59) : la cause de l'echec n'est plus perdue ici.
  // La mise en page d'abord (c'est elle qui rend la page indisponible quand
  // elle manque), puis le texte.
  final Object? erreur = layoutEnEchec
      ? layout.error
      : (page.hasError && !page.hasValue ? page.error : null);

  // Revue du pilote (04/12, point 5) : le texte peut arriver sans la
  // composition de Medine (disponibilite illisible). Sa cause ne se perd pas.
  final Object? erreurComposition =
      disponibilite.hasError && !disponibilite.hasValue
      ? disponibilite.error
      : (layout.hasError && !layout.hasValue ? layout.error : null);
  bool horsLigne() => ref.watch(horsLigneProvider).value ?? false;

  return PageMushafVM.depuis(
    causeEchec: erreur == null
        ? null
        : causeEchecDe(erreur, horsLigne: horsLigne()),
    causeComposition: erreurComposition == null
        ? null
        : causeEchecDe(erreurComposition, horsLigne: horsLigne()),
    pageDemandee: numero,
    page: page.hasValue && !layoutEnLecture && !layoutEnEchec
        ? page.value
        : null,
    chargementEnCours: !layoutEnEchec && (page.isLoading || layoutEnLecture),
    sourates: sourates.hasValue ? sourates.value : null,
    fidelite: disponibilite.hasValue
        ? disponibilite.value ?? DisponibiliteLayout.indisponible
        : DisponibiliteLayout.indisponible,
    layout: layout.hasValue ? layout.value : null,
  );
});

/// La cause d'un echec de lecture d'une page, d'apres l'erreur levee par le
/// corpus ou la mise en page (CHARGEMENT-CODE-1, 03/12/2026, K-59).
///
/// Une erreur dont on ne connait pas la cause rend
/// [CauseEchecPage.inconnue] : la phrase ne devine jamais le reseau. Seul un
/// fait le dit : l'appareil se sait hors ligne ([horsLigne], lu dans
/// `horsLigneProvider`), ou le transport a prouve la coupure (`motifEchecDe`).
CauseEchecPage causeEchecDe(Object? erreur, {bool horsLigne = false}) {
  final MotifEchecLivre motif = switch (erreur) {
    EchecCorpusCoran(:final MotifEchecLivre? cause) =>
      cause ?? MotifEchecLivre.inconnue,
    _ => motifEchecDe(erreur),
  };
  return switch (motif) {
    MotifEchecLivre.reseau => CauseEchecPage.reseau,
    MotifEchecLivre.serveur => CauseEchecPage.serveur,
    MotifEchecLivre.integrite => CauseEchecPage.integrite,
    MotifEchecLivre.inconnue =>
      horsLigne ? CauseEchecPage.reseau : CauseEchecPage.inconnue,
  };
}

/// « Reessayer » sur la page [numero] : relit chacune de ses sources (corpus,
/// sourates, mise en page), pas seulement celle qui a echoue (RECHARGE-1,
/// 03/11/2026 : une source en echec restait en echec si on n'invalidait que
/// la page).
void relireSourcesDeLaPage(WidgetRef ref, int numero) {
  // CHARGEMENT-CODE-1 (revue finale, 04/12) : la lecture bloquee qui tenait la
  // place est abandonnee, pour que « Reessayer » envoie une nouvelle requete
  // au lieu de se raccrocher a elle.
  // Globale : les cles de ressources de la page ne sont pas joignables d'ici
  // (corpus et mise en page les gardent), donc toutes les lectures en vol sont
  // abandonnees, police comprise.
  ref.read(chargeurLivresProvider).relancer();
  PolicesLivres.relancer();
  ref
    ..invalidate(pageCorpusProvider(numero))
    ..invalidate(layoutPageProvider(numero))
    ..invalidate(souratesCoranProvider)
    ..invalidate(disponibiliteLayoutProvider)
    ..invalidate(pageMushafProvider(numero));
}
