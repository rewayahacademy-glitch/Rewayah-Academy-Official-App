// La feuille « A dire » de l'enseignant : dans quelle police s'ecrit chaque mot
// arabe.
//
// Le nom d'une regle n'est pas du Coran : la police du Mushaf lui prendrait les
// deux points de son ya final (pilote, 24/12/2026 : « les deux noms gardent leurs
// deux points ; un mot du Mushaf garde la police du Mushaf »). Aucun autre mot de
// la feuille ne quitte la police du Mushaf.

import 'dart:convert' show jsonDecode;
import 'dart:io' show File;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/theme/app_typography.dart'
    show AppFontFamily;
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';

import '../../capture/outil_capture.dart';
import '../../support/livres_du_site.dart';

/// Les neuf noms arabes des regles, tels que le directeur les a valides.
Set<String> _noms() {
  final Map<String, Object?> liste = jsonDecode(
    File('outils/supports-classe/noms-des-regles.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return <String>{
    for (final Object? n in liste['noms']! as List<Object?>)
      (n! as Map<String, Object?>)['nom']! as String,
  };
}

final RegExp _arabe = RegExp('[\u0600-\u06FF\u08A0-\u08FF]');

void main() {
  setUpAll(servirLesLivresParDefaut);

  testWidgets('les noms des regles dans l ecriture de tous les jours, tous les '
      'autres mots dans celle du Mushaf', (WidgetTester tester) async {
    final Set<String> noms = _noms();
    expect(noms, hasLength(9));

    // Toute la feuille, partie par partie : chaque mot arabe, et sa police.
    final Map<String, Set<String?>> polices = <String, Set<String?>>{};
    for (final LivreClasse livre in <LivreClasse>[
      LivreClasse.apprendre,
      LivreClasse.coran,
    ]) {
      for (final VoletLivre volet in const ReglageLivre().plan(livre).volets) {
        await tester.pumpWidget(const SizedBox.shrink());
        fixerVueCapture(tester, const Size(390, 844), 1);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: SingleChildScrollView(
                child: FeuilleADire(
                  livre: livre,
                  reglage: const ReglageLivre(),
                  numero: volet.etat.premier,
                ),
              ),
            ),
            surcharges: const <Override>[],
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(FeuilleADire.toutKey));
        await tester.tap(find.byKey(FeuilleADire.toutKey));
        await tester.pumpAndSettle();
        for (final RichText r in tester.widgetList<RichText>(
          find.descendant(
            of: find.byType(FeuilleADire),
            matching: find.byType(RichText),
          ),
        )) {
          r.text.visitChildren((InlineSpan s) {
            if (s is TextSpan && (s.text ?? '').startsWith(_arabe)) {
              (polices[s.text!] ??= <String?>{}).add(s.style?.fontFamily);
            }
            return true;
          });
        }
      }
    }

    // Les neuf noms, signe pour signe, et eux seuls.
    expect(<String>{
      for (final MapEntry<String, Set<String?>> p in polices.entries)
        if (p.value.contains(AppFontFamily.arabeDocument)) p.key,
    }, noms);
    // Le piege : dans le Mushaf, le meme signe est sur un alif ou un waw qu'on
    // ne dit pas (lecons 45 a 47). Ces mots sont dans la feuille.
    expect(
      polices.keys.where(
        (String m) => m.contains('\u0652') && !noms.contains(m),
      ),
      isNotEmpty,
    );
    for (final MapEntry<String, Set<String?>> p in polices.entries) {
      expect(p.value, <String?>{
        noms.contains(p.key)
            ? AppFontFamily.arabeDocument
            : AppFontFamily.arabeMushaf,
      }, reason: p.key);
    }
  });
}
