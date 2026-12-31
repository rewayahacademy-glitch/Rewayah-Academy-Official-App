import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../capacites/permission_insuffisante.dart';
import '../i18n/strings.g.dart';

/// Vrai quand le serveur refuse a ce compte : un droit retire, une page qui n'est
/// pas la sienne. Les fonctions d'avant les codes d'erreur le disent en toutes
/// lettres.
bool refusDeDroit(Object erreur) =>
    erreur is PermissionInsuffisante ||
    erreur is PostgrestException &&
        (erreur.code == '42501' ||
            erreur.message.contains("a l'administration"));

/// Ce que dit un envoi qui n'a pas abouti, jamais avec les mots du serveur : le
/// geste est reserve a la direction ; ou [refus], quand la fonction appelee a
/// repondu non ; sinon [sansReponse], qui demande de verifier : c'est peut-etre
/// fait.
String phraseEnvoiRate(
  Object erreur, {
  required String sansReponse,
  String? refus,
}) {
  if (refusDeDroit(erreur)) return t.commun.gesteReserve;
  final bool non = erreur is PostgrestException && erreur.code == 'P0001';
  return (non ? refus : null) ?? sansReponse;
}

/// Ce qu'un échec dit à la personne, à placer après « ... n'a pas abouti : ».
///
/// Un refus du serveur donne son message, sans son enveloppe (« code: ...,
/// details: ... »). Sans réponse (réseau coupé, délai passé), personne ne sait
/// si c'est enregistré ; la phrase le dit et demande de vérifier avant de
/// recommencer.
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
