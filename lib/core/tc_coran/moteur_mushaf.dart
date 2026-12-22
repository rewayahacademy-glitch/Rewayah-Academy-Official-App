import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Comme partout ailleurs : le type d'une famille de providers n'est pas
// exporte par l'entree principale de Riverpod 3, il vit dans `misc.dart`.
import 'package:flutter_riverpod/misc.dart'
    show
        FutureProviderFamily,
        ProviderBase,
        ProviderListenable,
        ProviderOrFamily;

import '../coran/service_coran.dart' show pagesMushafMedine;
import '../coran/vue_lecteur.dart' show CauseEchecPage;
import '../fraicheur/lectures_vivantes.dart' show lectureFixe;
import '../livres/chargeur_livres.dart'
    show
        EchecLivre,
        MotifEchecLivre,
        RefusServeurLivre,
        motifEchecDe,
        refusDefinitif;
import '../livres/moteur_livres.dart' show chargeurLivresProvider;
import '../livres/polices_livres.dart' show PolicesLivres;
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../theme/app_delais.dart';
import 'corpus_service_coran.dart';
import 'layout_lignes_indisponible.dart';
import 'page_mushaf_vm.dart';
import 'port_corpus_coran.dart';
import 'port_layout_mushaf.dart';

/// Les 114 sourates, chargees une fois.
final FutureProvider<List<SourateVM>> souratesCoranProvider =
    FutureProvider<List<SourateVM>>(
      (Ref ref) => ref.watch(portCorpusCoranProvider).sourates(),
      name: lectureFixe,
    );

/// Les attentes de la reprise quand rien ne les regle : en production,
/// [AppDelais.reprisePage].
///
/// **Reserve aux tests** : `test/flutter_test_config.dart` les vide pour toute
/// la suite (un echec s'y dit tout de suite, aucun minuteur ne reste en
/// attente) ; un test de la reprise donne ses delais par
/// [delaisReprisePageProvider]. Jamais touche par l'application.
@visibleForTesting
List<Duration> delaisReprisePageParDefaut = AppDelais.reprisePage;

/// Revue finale (04/12, point A) : les attentes avant chaque essai automatique
/// de lecture d'une page ([AppDelais.reprisePage]). Un provider pour que les
/// tests la reglent ; en production, la constante.
final Provider<List<Duration>> delaisReprisePageProvider =
    Provider<List<Duration>>((Ref ref) => delaisReprisePageParDefaut);

/// La reprise automatique de Riverpod est coupee sur ces trois lectures : elle
/// laisse l'echec affiche entre deux essais, un echec qui va disparaitre. La
/// reprise est faite ici, par [_avecReprise] : tant qu'elle dure, la lecture
/// reste en attente (le squelette), et l'echec n'est dit qu'une fois les essais
/// finis.
Duration? _sansRepriseRiverpod(int _, Object _) => null;

/// Une erreur qui vaut un nouvel essai : tout, sauf un fichier qui n'est pas
/// celui du catalogue (relire rend le meme fichier), et sauf un refus 4xx du
/// serveur hors 408 et 429 (revue adverse finale, 04/12, point 4 : relire
/// rendrait le meme refus ; il se dit tout de suite). Les 5xx, les delais
/// depasses, 408 et 429 sont repris.
bool _reprisable(Object erreur) {
  final MotifEchecLivre motif = erreur is EchecCorpusCoran
      ? erreur.cause ?? MotifEchecLivre.inconnue
      : motifEchecDe(erreur);
  final int? statut = switch (erreur) {
    EchecCorpusCoran(:final int? statut) => statut,
    EchecLivre(:final int? statut) => statut,
    RefusServeurLivre(:final int statut) => statut,
    _ => null,
  };
  return motif != MotifEchecLivre.integrite && !refusDefinitif(statut);
}

/// Lit avec [lire], et le relit apres chaque delai de
/// [delaisReprisePageProvider] tant qu'il echoue. « Reessayer » invalide le
/// provider : un nouveau passage, compteur a zero ; l'attente en cours est
/// annulee avec lui.
Future<T> _avecReprise<T>(Ref ref, Future<T> Function() lire) async {
  final List<Duration> delais = ref.read(delaisReprisePageProvider);
  int essai = 0;
  while (true) {
    try {
      return await lire();
    } on Object catch (erreur) {
      if (essai >= delais.length || !_reprisable(erreur)) rethrow;
      final Completer<void> attente = Completer<void>();
      final Timer minuteur = Timer(delais[essai++], attente.complete);
      ref.onDispose(minuteur.cancel);
      await attente.future;
      if (!ref.mounted) rethrow;
    }
  }
}

/// Ce que la source de layout peut promettre, resolu une fois.
final FutureProvider<DisponibiliteLayout> disponibiliteLayoutProvider =
    FutureProvider<DisponibiliteLayout>(
      (Ref ref) {
        final PortLayoutMushaf port = ref.watch(portLayoutMushafProvider);
        return _avecReprise(ref, port.disponibilite);
      },
      retry: _sansRepriseRiverpod,
      name: lectureFixe,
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
      (Ref ref, int numero) {
        final PortCorpusCoran port = ref.watch(portCorpusCoranProvider);
        return _avecReprise(ref, () => port.page(numero));
      },
      retry: _sansRepriseRiverpod,
      name: lectureFixe,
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
      (Ref ref, int numero) {
        final PortLayoutMushaf port = ref.watch(portLayoutMushafProvider);
        return _avecReprise(ref, () => port.layoutDe(numero));
      },
      retry: _sansRepriseRiverpod,
      name: lectureFixe,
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
  ref.read(_pagesDemandeesProvider).add(numero);
  ref.read(_relectureAuRetourDuReseauProvider);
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
  // sources n'ont plus la reprise de Riverpod (voir `_sansRepriseRiverpod`),
  // qui repasserait par `AsyncLoading` en gardant l'erreur : un chargement qui
  // garde une erreur est donc toujours un « Reessayer ».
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
}, name: lectureFixe);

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
  // Revue finale (04/12, point D) : en double page, « Reessayer » relit aussi
  // la page d'en face si elle a echoue : aucune page ne garde une cause
  // perimee pendant que l'autre se relit.
  final int droite = GeometrieMushaf.pageDeDroiteDe(numero);
  final int? gauche = GeometrieMushaf.pageDeGaucheDe(droite);
  for (final int jumelle in <int>[droite, ?gauche]) {
    if (jumelle != numero) relireSiEnEchec(ref, jumelle);
  }
}

/// Relit sans appui les sources en echec de la page [numero] : une voisine
/// preparee qui a echoue pendant une coupure ne reste pas en echec pour toute
/// la session. Ne touche qu'aux sources deja lues et en echec ; rend vrai si
/// elle en a relu une.
bool relireSiEnEchec(WidgetRef ref, int numero) => _relireSiEnEchec(
  numero,
  existe: ref.exists,
  lire: (ProviderListenable<AsyncValue<Object?>> p) => ref.read(p),
  invalider: ref.invalidate,
);

/// Les sources de la page [numero], relues si elles ont echoue (voir
/// [relireSiEnEchec]) ; ecrit une fois pour un `WidgetRef` comme pour un `Ref`.
bool _relireSiEnEchec(
  int numero, {
  required bool Function(ProviderBase<Object?>) existe,
  required AsyncValue<Object?> Function(ProviderListenable<AsyncValue<Object?>>)
  lire,
  required void Function(ProviderOrFamily) invalider,
}) {
  bool echec(ProviderBase<AsyncValue<Object?>> source) {
    if (!existe(source)) return false;
    final AsyncValue<Object?> v = lire(source);
    return v.hasError && !v.hasValue && !v.isLoading;
  }

  final bool corpus = echec(pageCorpusProvider(numero));
  final bool layout = echec(layoutPageProvider(numero));
  final bool disponibilite = echec(disponibiliteLayoutProvider);
  if (!corpus && !layout && !disponibilite) return false;
  if (corpus) invalider(pageCorpusProvider(numero));
  if (layout) invalider(layoutPageProvider(numero));
  if (disponibilite) invalider(disponibiliteLayoutProvider);
  invalider(pageMushafProvider(numero));
  // Une voisine preparee n'est ecoutee par personne : sans cette lecture,
  // l'invalidation attendrait le tour de page pour relire.
  lire(pageMushafProvider(numero));
  return true;
}

/// Les pages deja demandees au moteur pendant la visite (604 au plus).
final Provider<Set<int>> _pagesDemandeesProvider = Provider<Set<int>>(
  (Ref ref) => <int>{},
);

/// Revue adverse finale (04/12, point 3) : au retour du reseau, toute page
/// deja demandee dont une source a echoue est relue, qu'un ecran la montre ou
/// non (la page quittee pendant la coupure, une voisine preparee). L'ecoute
/// vit dans le moteur, et non dans un ecran monte : la phrase « elle
/// s'ouvrira d'elle-meme » est tenue partout. Ecoute par chaque page du
/// moteur ([pageMushafProvider]).
final Provider<void> _relectureAuRetourDuReseauProvider = Provider<void>((
  Ref ref,
) {
  // Ecoute posee sur le conteneur : une ecoute de provider se met en pause
  // quand aucun ecran n'ecoute ce provider (Riverpod 3), et ce relais doit
  // entendre le retour du reseau meme quand la page en echec n'est plus a
  // l'ecran.
  final ProviderContainer conteneur = ref.container;
  // Une page du Coran ne doit jamais echouer parce que le relais du reseau est
  // absent (plugin de connectivite manquant : web, tests, plateforme sans
  // service) : sans relais, la page se lit comme avant, le bouton
  // « Reessayer » reste.
  try {
    final ProviderSubscription<AsyncValue<bool>> ecoute = conteneur
        .listen<AsyncValue<bool>>(horsLigneProvider, (
          AsyncValue<bool>? avant,
          AsyncValue<bool> apres,
        ) {
          if (avant?.value != true || apres.value != false) return;
          for (final int numero
              in conteneur.read(_pagesDemandeesProvider).toList()) {
            _relireSiEnEchec(
              numero,
              existe: conteneur.exists,
              lire: conteneur.read,
              invalider: conteneur.invalidate,
            );
          }
        }, onError: (Object _, StackTrace _) {});
    ref.onDispose(ecoute.close);
  } on Object {
    // Relais indisponible : voir ci-dessus.
  }
});
