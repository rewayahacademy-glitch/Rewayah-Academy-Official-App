// Ce que la famille lit d'une situation apres verification : la meme phrase
// dans l'avis et sur la page de resultat.

import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/finance/situation_paiement.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../compte/donnees_compte.dart' show dateLongue;

String _m(Montant m) => sansAncre(formaterMontant(m));

/// Ce qui reste a payer, et avant quand. Jamais « rien » sans que le serveur
/// l'ait dit.
String phraseSituation(SituationPaiement s) {
  final v = t.adulte.recharge.situation;
  final DateTime? avant = s.avant;
  final Montant? reste = s.reste;
  final Montant? frais = s.frais;
  if (reste != null || frais != null) {
    return <String>[
      if (reste != null)
        avant == null
            ? v.reste(reste: _m(reste))
            : v.resteAvant(reste: _m(reste), date: dateLongue(avant)),
      if (frais != null) v.frais(frais: _m(frais)),
    ].join(' ');
  }
  return switch (s.aJour) {
    true => v.aJour,
    false when avant != null => v.sommeAvant(date: dateLongue(avant)),
    false => v.somme,
    null => v.inconnue,
  };
}
