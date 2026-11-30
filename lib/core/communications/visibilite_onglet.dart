// PERSONNES-PERF (20/11/2026) : savoir si l'application est vue (onglet au
// premier plan, application ouverte) ou cachee (autre onglet, fenetre reduite,
// ecran verrouille), pour que la veille des messages espace ses relectures de
// repli quand personne ne regarde, et relise tout de suite au retour.
//
// En production, le navigateur annonce la visibilite du document au moteur
// Flutter, qui la rend comme un etat du cycle de vie (`hidden` quand l'onglet
// est cache). Muette par defaut (toujours vue) : tests, galerie,
// demonstration ; l'adaptateur Flutter est branche au demarrage reel
// (`lib/main.dart`).

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Par ou l'application sait si elle est vue.
abstract interface class PortVisibilite {
  /// Vrai si l'application est vue en ce moment.
  bool get visible;

  /// Chaque changement de visibilite (vrai : vue), sans repetition.
  Stream<bool> changements();
}

/// Toujours vue, ne change jamais : tests, galerie, demonstration.
class VisibiliteToujours implements PortVisibilite {
  /// Cree la visibilite muette.
  const VisibiliteToujours();

  @override
  bool get visible => true;

  @override
  Stream<bool> changements() => const Stream<bool>.empty();
}

/// La visibilite lue dans le cycle de vie de Flutter.
class VisibiliteFlutter implements PortVisibilite {
  /// Cree l'adaptateur (le lien au cycle de vie se pose a la premiere ecoute).
  const VisibiliteFlutter();

  /// Vue : au premier plan (`resumed`), ou visible sans le clavier
  /// (`inactive`, une fenetre a cote a le focus). Cachee sinon. Pure.
  static bool estVue(AppLifecycleState? etat) =>
      etat == null ||
      etat == AppLifecycleState.resumed ||
      etat == AppLifecycleState.inactive;

  @override
  bool get visible => estVue(WidgetsBinding.instance.lifecycleState);

  @override
  Stream<bool> changements() {
    AppLifecycleListener? ecoute;
    late final StreamController<bool> flux;
    flux = StreamController<bool>(
      onListen: () {
        ecoute = AppLifecycleListener(
          onStateChange: (AppLifecycleState etat) {
            if (!flux.isClosed) flux.add(estVue(etat));
          },
        );
      },
      onCancel: () async {
        ecoute?.dispose();
        ecoute = null;
        await flux.close();
      },
    );
    return flux.stream.distinct();
  }
}

/// Le port employe par l'application : toujours vue par defaut.
final Provider<PortVisibilite> portVisibiliteProvider =
    Provider<PortVisibilite>((Ref ref) => const VisibiliteToujours());

/// PERF-C (directeur, 29/11/2026 : « il faut penser au jour ou on va
/// ouvrir ») : relit le fournisseur de [ref] apres [delai], seulement si
/// l'application est vue. Cachee a l'echeance (autre onglet, fenetre reduite,
/// ecran verrouille), la relecture attend son retour, une seule fois.
///
/// En production, le 29/11, un onglet du bureau laisse ouvert relisait ses
/// compteurs et ses photos toute la nuit, sans personne devant. Avec
/// [VisibiliteToujours] (tests, galerie), rien ne change : relu a l'echeance.
void relireApresSiVue(Ref ref, Duration delai) {
  final PortVisibilite visibilite = ref.read(portVisibiliteProvider);
  StreamSubscription<bool>? retour;
  final Timer minuteur = Timer(delai, () {
    if (visibilite.visible) {
      ref.invalidateSelf();
      return;
    }
    retour = visibilite.changements().where((bool vue) => vue).listen((bool _) {
      unawaited(retour?.cancel());
      retour = null;
      ref.invalidateSelf();
    });
  });
  ref.onDispose(() {
    minuteur.cancel();
    unawaited(retour?.cancel());
  });
}

/// PERF-C (29/11/2026) : le flux de [source] tant que l'application est vue.
/// Cachee, l'abonnement est rendu : une source qui relit a intervalle fixe
/// cesse de relire. Au retour, un nouvel abonnement (la source relit tout de
/// suite) ; entre-temps, le fournisseur garde la derniere valeur recue.
///
/// Une erreur pour laquelle [definitive] rend vrai (capacite indisponible)
/// est transmise, puis la source n'est plus jamais rouverte : un refus ne se
/// redemande pas a chaque retour sur l'onglet.
Stream<T> fluxQuandVue<T>(
  PortVisibilite visibilite,
  Stream<T> Function() source, {
  bool Function(Object erreur)? definitive,
}) {
  late final StreamController<T> flux;
  StreamSubscription<T>? abonnement;
  StreamSubscription<bool>? vue;
  bool fini = false;

  void ouvrir() {
    if (fini || abonnement != null) return;
    abonnement = source().listen(
      (T valeur) {
        if (!flux.isClosed) flux.add(valeur);
      },
      onError: (Object erreur, StackTrace pile) {
        if (definitive?.call(erreur) ?? false) fini = true;
        if (!flux.isClosed) flux.addError(erreur, pile);
      },
      onDone: () => abonnement = null,
    );
  }

  void fermer() {
    unawaited(abonnement?.cancel());
    abonnement = null;
  }

  flux = StreamController<T>(
    onListen: () {
      if (visibilite.visible) ouvrir();
      vue = visibilite.changements().listen(
        (bool v) => v ? ouvrir() : fermer(),
      );
    },
    onCancel: () async {
      fini = true;
      await vue?.cancel();
      await abonnement?.cancel();
      vue = null;
      abonnement = null;
      await flux.close();
    },
  );
  return flux.stream;
}
