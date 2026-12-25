// Une relecture rate : l'ecran garde ce qu'il montre, ou il cede la place
// (pilote, 25/12/2026).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Vrai quand l'erreur de [lecture] remplace l'ecran : rien n'a encore ete lu, ou
/// le serveur refuse maintenant cette page a la personne. Une panne (reseau,
/// serveur occupe) garde l'ecran deja juste ; le « Reessayer » reste celui de
/// l'erreur.
bool erreurARemplacer(AsyncValue<Object?> lecture) {
  final Object? erreur = lecture.error;
  return erreur != null && (!lecture.hasValue || refusDAcces(erreur));
}

/// Vrai pour un refus de droits de la base (`42501`), meme rapporte par une
/// lecture qui en suit une autre.
bool refusDAcces(Object erreur) => switch (erreur) {
  PostgrestException(:final String? code) => code == '42501',
  ProviderException(:final Object exception) => refusDAcces(exception),
  _ => false,
};
