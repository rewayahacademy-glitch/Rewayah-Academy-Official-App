import 'dart:async';

import '../telephone/telephone_android.dart';
import 'ecran_eveille.dart';

/// Dans l'application installee sur Android, l'ecran reste allume pendant la
/// seance (`TelephoneAndroid.garderAllume`). Sur iPhone et sur ordinateur,
/// aucun verrou : rien n'est encore ecrit pour eux.
VerrouEcranNavigateur? verrouEcranDeLaPlateforme() =>
    TelephoneAndroid.ici ? const VerrouEcranAndroid() : null;

/// Le verrou d'Android : un reglage de la fenetre. Il tient tout seul quand la
/// personne quitte l'application puis revient ; rien n'est a redemander.
class VerrouEcranAndroid implements VerrouEcranNavigateur {
  /// Cree le verrou.
  const VerrouEcranAndroid();

  static const Object _jeton = 'ecran-allume';

  @override
  bool get disponible => true;

  @override
  bool get visible => true;

  @override
  Stream<void> get changementsDeVisibilite => const Stream<void>.empty();

  @override
  Future<Object> demander() async {
    await TelephoneAndroid.garderAllume(allume: true);
    return _jeton;
  }

  @override
  bool estRelache(Object verrou) => false;

  @override
  Future<void> relacher(Object verrou) =>
      TelephoneAndroid.garderAllume(allume: false);
}
