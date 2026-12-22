import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/strings.g.dart';

/// Ce qu'un échec dit à la personne, à placer après « ... n'a pas abouti : ».
///
/// Un refus du serveur donne son message, sans son enveloppe (« code: ...,
/// details: ... »). LG-9 (22/12/2026) : sans réponse (réseau coupé, délai
/// passé), personne ne sait si c'est enregistré ; la phrase le dit et demande
/// de vérifier avant de recommencer.
String messageServeur(Object erreur) {
  if (erreur case PostgrestException(:final String message)) return message;
  if (erreur is TimeoutException || erreur is http.ClientException) {
    return t.commun.sansReponse;
  }
  final String brut = erreur.toString();
  const String marque = 'message: ';
  final int debut = brut.indexOf(marque);
  if (debut >= 0) {
    final int fin = brut.indexOf(', code:', debut);
    return brut.substring(debut + marque.length, fin < 0 ? null : fin);
  }
  final int deuxPoints = brut.indexOf(': ');
  return deuxPoints >= 0 && deuxPoints + 2 < brut.length
      ? brut.substring(deuxPoints + 2)
      : brut;
}
