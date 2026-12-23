// Ce qu'un texte de la version des magasins ne dit jamais.

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

/// Un prix, un paiement, un remboursement ou une facture, en francais, en
/// anglais et en arabe.
final RegExp motsDePaiement = RegExp(
  r'[$€£]\s?\d|\d\s?[$€£]|\bUSD\b|\bEUR\b|\bGBP\b|stripe'
  r'|\bpay(er|ez|é|ée|és|ées|ons|ent|e)\b|paiement|\bprix\b|\btarif|factur'
  r'|\bsolde|abonnement|mensualit|rembours|\bachet|\bachat|\bdette|impay'
  r'|\brecharger? (un|le|les|plusieurs|pour)\b|\bfinanc|carte bancaire'
  r'|\bpay(ment|ments|ing)?\b|\bpaid\b|\bunpaid\b|\bprices?\b|\bpricing'
  r'|\binvoice|\brefund|\bpurchase|\bbuy\b|subscription|\bbalance\b|\btop up'
  r'|\bdebt|\bfees?\b'
  'دولار|السعر|سعر|أسعار|الدفع|ادفع|دفعة|دفعات|مدفوع|فاتورة|فواتير'
  '|رصيد|الرصيد|استرداد|اشتراك|شراء|دَين',
  caseSensitive: false,
);

/// Un montant : jamais, nulle part, textes legaux compris.
final RegExp montants = RegExp(
  r'[$€£]\s?\d|\d\s?[$€£]|\d\s?(USD|EUR|GBP|dollars?|euros?|دولار)',
  caseSensitive: false,
);

/// Les phrases gardees a dessein, avec leur raison. Aucune ne porte un
/// montant, ni ne dit de payer.
Set<String> phrasesTolerees() => <String>{
  // Ce que contient la copie des donnees, et ce qui se garde apres une
  // suppression : la personne a le droit de le savoir avant de demander.
  t.compte.donnees.copie.intro,
  t.compte.donnees.suppression.conservation,
  t.ficheEleve.supprimer.consequence,
};

/// Tout ce que l'ecran montre ou fait lire.
Set<String> textesMontres(WidgetTester tester) {
  final Set<String> r = <String>{};
  void ajouter(String? s) {
    final String v = (s ?? '').trim();
    if (v.isNotEmpty) r.add(v);
  }

  for (final RichText x in tester.widgetList<RichText>(find.byType(RichText))) {
    ajouter(x.text.toPlainText(includePlaceholders: false));
  }
  for (final EditableText x in tester.widgetList<EditableText>(
    find.byType(EditableText),
  )) {
    ajouter(x.controller.text);
  }
  for (final Semantics x in tester.widgetList<Semantics>(
    find.byType(Semantics),
  )) {
    final SemanticsProperties p = x.properties;
    ajouter(p.label);
    ajouter(p.value);
    ajouter(p.hint);
    ajouter(p.tooltip);
  }
  for (final Tooltip x in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
    ajouter(x.message);
  }
  return r;
}
