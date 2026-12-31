// « Tirer pour actualiser » relit ce que la page montre, quelle que soit la
// page. Une liste ecrite a la main oubliait des pages, et l'anneau tournait
// sans rien relire : les lectures vivantes se comptent ici toutes seules.
//
// Aucune page n'est importee : les pages chargees en differe le restent.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

/// Le `name` d'une lecture que le geste ne relit pas : une donnee qui ne
/// change jamais (le texte du Coran), l'adresse signee d'une image (elle
/// clignoterait), ou un test de l'appareil (camera, micro).
const String lectureFixe = 'lecture-fixe';

/// Tient la liste des lectures (`FutureProvider`) presentes en memoire, pour
/// que le geste relise celles que l'ecran regarde. Posee par la racine de
/// l'application.
///
/// Les flux (`StreamProvider`) n'y sont pas : certains tiennent la salle ou le
/// reseau. Ceux d'une page s'ajoutent a `lecturesDuGeste`.
final class LecturesVivantes extends ProviderObserver {
  /// Cree l'observateur.
  LecturesVivantes();

  final Expando<Set<ProviderBase<Object?>>> _parPortee =
      Expando<Set<ProviderBase<Object?>>>('lectures-vivantes');

  static bool _seRelit(ProviderBase<Object?> lecture) =>
      lecture is FutureProvider<Object?> && lecture.name != lectureFixe;

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    if (!_seRelit(context.provider)) return;
    (_parPortee[context.container] ??= <ProviderBase<Object?>>{}).add(
      context.provider,
    );
  }

  @override
  void didUnmountProvider(ProviderObserverContext context) {
    _parPortee[context.container]?.remove(context.provider);
  }

  /// Relit chaque lecture vivante de [portee]. Celle qu'aucun ecran visible ne
  /// regarde n'est pas demandee au serveur : elle est seulement marquee, et se
  /// relira quand un ecran la regardera. [sauf] : celles que le geste laisse.
  void relire(
    ProviderContainer portee, {
    Set<ProviderBase<Object?>> sauf = const <ProviderBase<Object?>>{},
  }) {
    final Set<ProviderBase<Object?>>? vivantes = _parPortee[portee];
    if (vivantes == null) return;
    for (final ProviderBase<Object?> lecture in List<ProviderBase<Object?>>.of(
      vivantes,
    )) {
      if (!sauf.contains(lecture)) portee.invalidate(lecture);
    }
  }
}

/// Les lectures vivantes de l'application.
final LecturesVivantes lecturesVivantes = LecturesVivantes();

/// Le geste « tirer pour actualiser », pour une page qui lit elle-meme ses
/// donnees au lieu de passer par un fournisseur.
class TirageDePage extends ChangeNotifier {
  /// Dit que la personne vient de tirer la page.
  void signaler() => notifyListeners();

  /// La liste va se relire apres un geste : si elle n'y arrive pas, elle dit
  /// aussitot l'heure ou elle a ete lue. Deux fois : pour celle qu'on voit, et
  /// pour celle qu'un detail montre de nouveau en se fermant, a l'image suivante.
  void apresUnGeste() {
    signaler();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => signaler());
  }
}

/// Le signal du geste.
final TirageDePage tirageDePage = TirageDePage();

/// Une page (ou un bloc) qui charge elle-meme ses donnees : elle se relit
/// quand la personne tire la page vers le bas, si elle est a l'ecran.
mixin RelitAuTirage<T extends StatefulWidget> on State<T> {
  /// Relit les donnees de la page, sans effacer une saisie en cours.
  @protected
  void relireAuTirage();

  void _auTirage() {
    if (!mounted) return;
    if (TickerMode.getValuesNotifier(context).value.enabled) relireAuTirage();
  }

  @override
  void initState() {
    super.initState();
    tirageDePage.addListener(_auTirage);
  }

  @override
  void dispose() {
    tirageDePage.removeListener(_auTirage);
    super.dispose();
  }
}
