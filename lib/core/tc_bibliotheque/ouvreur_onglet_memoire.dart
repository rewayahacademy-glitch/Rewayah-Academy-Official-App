import 'dart:async';

import '../fichiers/ouvrir_onglet_memoire.dart';
import '../telephone/telephone_android.dart';
import 'ouvreur_onglet.dart' show OngletEnAttente;

/// Hors navigateur : le telephone ouvre le lien dans l'application installee
/// sur Android. Ailleurs (iPhone, bureau, tests), rien ne l'ouvre : l'ecran ne
/// pose alors aucun bouton « Ouvrir » (jamais un bouton qui ne peut pas
/// aboutir).
bool Function(Uri)? ouvreurOngletNatif() =>
    TelephoneAndroid.ici ? _ouvrir : null;

/// Le telephone repond apres coup ; s'il refuse, le lien est copie.
bool _ouvrir(Uri lien) {
  unawaited(ouvrirDansUnOnglet(lien));
  return true;
}

/// Hors navigateur, aucun onglet d'avance : rien n'y est bloque.
OngletEnAttente? ouvrirOngletEnAttente() => null;
