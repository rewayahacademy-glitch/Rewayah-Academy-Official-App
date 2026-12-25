// PAIEMENT-ECRANS (relecture du 25/12/2026) : seul un etat rendu par le serveur
// peut dire « Rien n'a ete paye ». Un refus, une verification ou le formulaire
// ne le savent pas : le mois vient peut-etre d'etre paye dans un autre onglet.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ce que chaque langue ne dit pas (minuscules, espaces simples, voyelles arabes
/// retirees).
final Map<String, RegExp> _interdit = <String, RegExp>{
  'fr': RegExp(
    "rien n['’]a été (payé|débité|prélevé)"
    "|aucun (paiement|débit|prélèvement|montant) n['’]a été"
    "|n['’]avez (pas été débité|rien payé)",
  ),
  'en': RegExp(
    'nothing (was|has been) (paid|charged|debited|taken)'
    '|no (payment|charge|amount) (was|has been) (made|taken|charged|paid)'
    '|(not been|were not) charged',
  ),
  'ar': RegExp(
    'لم (يدفع|يخصم|يقتطع|يسحب|يحصل|تدفع) (أي|شيء|شيئ|منك)'
    '|لم (يجر|يتم|تتم) (أي )?(دفع|خصم)',
  ),
};

/// Echec, annulation, peremption, et les motifs que le serveur ecrit sur une
/// commande qu'il sait non payee.
const Set<String> _etatsDuServeur = <String>{
  'adulte.recharge.resultat.echecPhrase',
  'adulte.recharge.resultat.annulePhrase',
  'adulte.recharge.resultat.perimePhrase',
  'adulte.recharge.source.motifs.paiementRefuse',
  'adulte.recharge.source.motifs.sessionExpiree',
};

void _parcourir(Object? noeud, String cle, void Function(String, String) voir) {
  switch (noeud) {
    case final Map<String, dynamic> m:
      m.forEach(
        (String k, Object? v) =>
            _parcourir(v, cle.isEmpty ? k : '$cle.$k', voir),
      );
    case final List<dynamic> l:
      for (final Object? v in l) {
        _parcourir(v, cle, voir);
      }
    case final String texte:
      voir(cle, texte);
  }
}

void main() {
  for (final MapEntry<String, RegExp> langue in _interdit.entries) {
    test('${langue.key} : seul un etat du serveur dit que rien n est paye', () {
      final Set<String> disent = <String>{};
      _parcourir(
        jsonDecode(
          File('assets/i18n/${langue.key}.i18n.json').readAsStringSync(),
        ),
        '',
        (String cle, String texte) {
          final String simple = texte
              .replaceAll(RegExp('[\u064B-\u0652]'), '')
              .replaceAll('\u00a0', ' ')
              .toLowerCase();
          if (langue.value.hasMatch(simple)) disent.add(cle);
        },
      );
      // Ces etats servent aussi de temoin : l'expression reconnait bien la
      // phrase dans cette langue.
      expect(disent, _etatsDuServeur);
    });
  }
}
