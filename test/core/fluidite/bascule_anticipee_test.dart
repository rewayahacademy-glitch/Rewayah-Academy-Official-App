// H11-SUITE (directeur, 18/12/2026 : « tout geste courant se voit tout de
// suite ») : `BasculeAnticipee`, l'interrupteur de reglage pose au toucher et
// remis en arriere si le serveur ne confirme pas (DECISION-FLUIDITE §1).
//
// Contre-epreuve (18/12) : une bascule qui attend le serveur avant de changer
// (l'ancien comportement des pages Camera, Notifications, Reglages) fait
// echouer le premier test ; une bascule qui ne revient pas en arriere fait
// echouer le deuxieme ; une phrase unique pour toutes les causes fait echouer
// le quatrieme.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fluidite/bascule_anticipee.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/hote_theme.dart';

class _Serveur {
  final List<bool> ecrits = <bool>[];
  final List<Completer<void>> reponses = <Completer<void>>[];

  Future<void> ecrire(bool v) {
    ecrits.add(v);
    final Completer<void> c = Completer<void>();
    reponses.add(c);
    return c.future;
  }
}

Widget _hote(_Serveur serveur, {bool valeur = false}) => hoteTheme(
  Center(
    child: BasculeAnticipee(
      valeur: valeur,
      ecrire: serveur.ecrire,
      construire:
          (BuildContext _, bool affichee, ValueChanged<bool>? basculer) =>
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(affichee ? 'Autorisée' : 'Interdite'),
                  Switch.adaptive(
                    key: const ValueKey<String>('bascule'),
                    value: affichee,
                    onChanged: basculer,
                  ),
                ],
              ),
    ),
  ),
);

bool _valeur(WidgetTester tester) =>
    tester.widget<Switch>(find.byKey(const ValueKey<String>('bascule'))).value;

String? _avis(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BasculeAnticipee)))
        .read(avisEphemereProvider);

void main() {
  testWidgets('au toucher : la valeur et ce qui en depend changent avant la '
      'reponse du serveur', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    await tester.pumpWidget(_hote(serveur));
    await tester.tap(find.byKey(const ValueKey<String>('bascule')));
    await tester.pump();
    expect(_valeur(tester), isTrue);
    expect(find.text('Autorisée'), findsOneWidget);
    expect(serveur.ecrits, <bool>[true]);
    serveur.reponses.single.complete();
    await tester.pump();
    expect(_valeur(tester), isTrue);
    expect(_avis(tester), isNull);
  });

  testWidgets('echec : la valeur revient, et l avis dit la cause', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    await tester.pumpWidget(_hote(serveur));
    await tester.tap(find.byKey(const ValueKey<String>('bascule')));
    await tester.pump();
    expect(_valeur(tester), isTrue);
    serveur.reponses.single.completeError(TimeoutException('lent'));
    await tester.pump();
    expect(_valeur(tester), isFalse);
    expect(find.text('Interdite'), findsOneWidget);
    expect(_avis(tester), t.commun.changementNonConfirme.reseau);
  });

  testWidgets('retouchee pendant l envoi : un seul envoi a la fois, la '
      'derniere valeur part ensuite', (WidgetTester tester) async {
    final _Serveur serveur = _Serveur();
    await tester.pumpWidget(_hote(serveur));
    final Finder bascule = find.byKey(const ValueKey<String>('bascule'));
    await tester.tap(bascule);
    await tester.pump();
    await tester.tap(bascule);
    await tester.pump();
    // Montree tout de suite, mais rien ne part tant que le premier vole.
    expect(_valeur(tester), isFalse);
    expect(serveur.ecrits, <bool>[true]);
    serveur.reponses.first.complete();
    await tester.pump();
    expect(serveur.ecrits, <bool>[true, false]);
    serveur.reponses.last.complete();
    await tester.pump();
    expect(_valeur(tester), isFalse);
  });

  test('une phrase vraie par cause, jamais « connexion » pour un refus', () {
    final c = t.commun.changementNonConfirme;
    expect(phraseChangementNonConfirme(TimeoutException('x')), c.reseau);
    expect(
      phraseChangementNonConfirme(
        const PostgrestException(message: 'denied', code: '42501'),
      ),
      c.refuse,
    );
    expect(
      phraseChangementNonConfirme(const AuthException('jwt expired')),
      c.session,
    );
    expect(
      phraseChangementNonConfirme(
        const PostgrestException(message: 'busy', code: '503'),
      ),
      c.indisponible,
    );
    expect(phraseChangementNonConfirme(Exception('?')), c.autre);
    expect(c.refuse.toLowerCase(), isNot(contains('connexion')));
  });

  testWidgets('la relecture du serveur fait foi des qu elle change', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    await tester.pumpWidget(_hote(serveur));
    await tester.tap(find.byKey(const ValueKey<String>('bascule')));
    await tester.pump();
    serveur.reponses.single.complete();
    await tester.pump();
    // La relecture rend la valeur ecrite, puis une autre (un autre appareil).
    await tester.pumpWidget(_hote(serveur, valeur: true));
    expect(_valeur(tester), isTrue);
    await tester.pumpWidget(_hote(serveur));
    expect(_valeur(tester), isFalse);
  });
}
