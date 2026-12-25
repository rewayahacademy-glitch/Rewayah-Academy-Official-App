// PAIEMENT-ECRANS (relecture du 25/12/2026) : seul un etat rendu par le serveur
// peut dire « Rien n'a ete paye ». Un refus, une verification ou le formulaire
// ne le savent pas : le mois vient peut-etre d'etre paye dans un autre onglet.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ce que chaque langue ne dit pas.
final Map<String, RegExp> _interdit = <String, RegExp>{
  'fr': RegExp("rien n['’]a été (payé|débité)|aucun paiement n['’]a été"),
  'en': RegExp('nothing (was|has been) (paid|charged)|no payment was made'),
  'ar': RegExp(
    'لم يُدفع (شيء|أي)|لم تدفع شيئ|لم (يتم|يتمّ|تتم|تتمّ|يُجر|تُجر) أي',
  ),
};

/// Les motifs que le serveur ecrit sur une commande qu'il sait non payee : ils
/// peuvent le dire, sans y etre tenus.
const Set<String> _motifsDuServeur = <String>{
  'adulte.recharge.source.motifs.paiementRefuse',
  'adulte.recharge.source.motifs.sessionExpiree',
};

/// Echec, annulation, peremption : le serveur a relu la commande.
const Set<String> _etatsDuServeur = <String>{
  'adulte.recharge.resultat.echecPhrase',
  'adulte.recharge.resultat.annulePhrase',
  'adulte.recharge.resultat.perimePhrase',
};

void _parcourir(Object? noeud, String cle, void Function(String, String) voir) {
  switch (noeud) {
    case final Map<String, dynamic> m:
      m.forEach((String k, Object? v) => _parcourir(v, '$cle.$k', voir));
    case final String texte:
      voir(cle, texte);
  }
}

void main() {
  for (final MapEntry<String, RegExp> langue in _interdit.entries) {
    test('${langue.key} : seul un etat du serveur dit que rien n est paye', () {
      final Map<String, dynamic> textes = jsonDecode(
        File('assets/i18n/${langue.key}.i18n.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final Set<String> disent = <String>{};
      void voir(String cle, String texte) {
        final String simple = texte.replaceAll('\u00a0', ' ').toLowerCase();
        if (langue.value.hasMatch(simple)) disent.add(cle);
      }

      _parcourir(
        (textes['adulte'] as Map<String, dynamic>)['recharge'],
        'adulte.recharge',
        voir,
      );
      _parcourir(textes['payUx'], 'payUx', voir);
      // Les trois etats servent aussi de temoin : l'expression reconnait bien la
      // phrase dans cette langue.
      expect(disent.difference(_motifsDuServeur), _etatsDuServeur);
    });
  }
}
