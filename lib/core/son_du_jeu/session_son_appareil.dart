import 'session_son.dart';

/// Sur un telephone, l'application installee : le lecteur et le micro reglent
/// deja la session eux-memes.
SessionDeLAppareil sessionDeLAppareil() => const _SansSession();

class _SansSession implements SessionDeLAppareil {
  const _SansSession();

  @override
  set type(String valeur) {}

  @override
  set microPris(bool pris) {}
}
