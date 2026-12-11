import 'dart:js_interop';

@JS('window.sessionStorage.setItem')
external void _ecrire(String cle, String valeur);

@JS('window.sessionStorage.getItem')
external String? _lire(String cle);

const String _cle = 'rewayah.ouverture.miseAJour';

/// Pose la marque juste avant le rechargement. Stockage refuse (navigation
/// privee bloquee) : sans marque, l'ouverture dit « Ouverture ».
void poserMarqueMiseAJour() {
  try {
    _ecrire(_cle, '1');
  } on Object {
    // Sans marque : la phrase d'ouverture ordinaire.
  }
}

/// Vrai quand ce demarrage suit un « Mettre a jour ».
bool marqueMiseAJour() {
  try {
    return _lire(_cle) == '1';
  } on Object {
    return false;
  }
}
