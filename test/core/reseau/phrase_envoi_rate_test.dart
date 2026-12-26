// Ce que dit un envoi qui n'a pas abouti : jamais les mots du serveur, et jamais
// « rien n'est fait » quand sa reponse s'est perdue.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/message_serveur.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

void main() {
  const String verifier = 'Verifiez la liste.';
  const String refus = 'Deja fait.';
  String phrase(Object erreur, {String? non = refus}) =>
      phraseEnvoiRate(erreur, sansReponse: verifier, refus: non);
  PostgrestException serveur(String message, String? code) =>
      PostgrestException(message: message, code: code);

  test('sans reponse, ou serveur en panne : verifier', () {
    for (final Object perdue in <Object>[
      TimeoutException('delai'),
      http.ClientException('coupure'),
      serveur('canceling statement', '57014'),
      serveur('too many connections', '53300'),
      serveur('Bad Gateway', null),
      ArgumentError('reponse illisible'),
    ]) {
      expect(phrase(perdue), verifier, reason: '$perdue');
    }
  });

  test('la fonction a repondu non : la phrase du refus, sinon verifier', () {
    final PostgrestException non = serveur(
      "cette evaluation n'est plus planifiee",
      'P0001',
    );
    expect(phrase(non), refus);
    expect(phrase(non, non: null), verifier);
  });

  test('un droit retire se dit, avec ou sans code', () {
    for (final Object droit in <Object>[
      const PermissionInsuffisante('essai'),
      serveur('permission denied for function', '42501'),
      serveur(
        "annulation d'une evaluation reservee a l'administration",
        'P0001',
      ),
      serveur(
        "enregistrement d'un resultat reserve a l'administration",
        'P0001',
      ),
    ]) {
      expect(refusDeDroit(droit), isTrue, reason: '$droit');
      expect(phrase(droit), t.commun.gesteReserve, reason: '$droit');
    }
    expect(refusDeDroit(TimeoutException('delai')), isFalse);
    expect(refusDeDroit(serveur('evaluation introuvable', 'P0001')), isFalse);
  });
}
