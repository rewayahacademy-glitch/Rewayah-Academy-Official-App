// H11 (directeur, 18/12/2026 : « Il faut que tout soit fluide, rapide » ;
// DECISION-FLUIDITE-2026-11-07 §1 : marquer une notification comme lue est un
// geste instantane) : la cloche montre la lecture tout de suite, avant la
// reponse du serveur, et revient en arriere si le serveur refuse.
//
// Ce que le test prouve :
// - toucher une notification non lue fait tomber le point de la cloche et le
//   nombre de son onglet AVANT la reponse du serveur ;
// - « Tout marquer comme lu » eteint tout AVANT la reponse ;
// - un refus du serveur rend la notification non lue (le nombre revient) et
//   l'avis dit « non confirmee ».
//
// Contre-preuve : avant H11, la lecture n'etait montree qu'apres la reponse
// et la relecture de la liste ; les deux premiers tests echouent (le nombre
// reste a 3 tant que le serveur n'a pas repondu).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/notifications/cloche/contenu_cloche.dart';

import '../../support/harnais.dart' show attendreAvisEchec;
import 'support_cloche.dart';

/// Le port des notifications qui ne repond qu'a la demande du test.
class _PortLent extends FauxNotifsCloche {
  _PortLent() : super(notifsDemo());

  Completer<void> reponse = Completer<void>();

  @override
  Future<void> marquerLue(String id) async {
    await reponse.future;
    await super.marquerLue(id);
  }

  @override
  Future<void> marquerToutesLues() async {
    await reponse.future;
    await super.marquerToutesLues();
  }
}

int? _point(WidgetTester tester) => tester
    .widget<ClocheNotifications>(find.byType(ClocheNotifications).first)
    .nonLues;

void main() {
  // Au depart : deux notifications non lues (n1, n2) et une annonce non vue
  // (a1).
  testWidgets('toucher une notification non lue : le point tombe tout de '
      'suite, avant la reponse du serveur', (WidgetTester tester) async {
    final _PortLent port = _PortLent();
    await monterCloche(
      tester,
      taille: const Size(1440, 900),
      port: port,
      source: FausseSourceAnnonces(annoncesDemo()),
    );
    expect(_point(tester), 3);
    await ouvrirLaCloche(tester);
    await tester.tap(find.byKey(ContenuCloche.cleLigne('n-n2')));
    await tester.pump();
    expect(port.lues, isEmpty, reason: 'le serveur n a pas encore repondu');
    expect(_point(tester), 2);

    port.reponse.complete();
    await pas(tester);
    expect(port.lues, <String>['n2']);
    expect(_point(tester), 2);
  });

  testWidgets('refus du serveur : la notification redevient non lue, l avis '
      'le dit', (WidgetTester tester) async {
    final _PortLent port = _PortLent();
    await monterCloche(
      tester,
      taille: const Size(1440, 900),
      port: port,
      source: FausseSourceAnnonces(annoncesDemo()),
      avis: true,
    );
    await ouvrirLaCloche(tester);
    await tester.tap(find.byKey(ContenuCloche.cleLigne('n-n2')));
    await tester.pump();
    expect(_point(tester), 2);

    port.reponse.completeError(StateError('serveur'));
    await pas(tester, fois: 3);
    expect(_point(tester), 3);
    attendreAvisEchec(tester, t.notifications.lectureNonConfirmee);
  });

  testWidgets('« Tout marquer comme lu » : tout s eteint avant la reponse ; '
      'un refus rallume les notifications', (WidgetTester tester) async {
    final _PortLent port = _PortLent();
    await monterCloche(
      tester,
      taille: const Size(1440, 900),
      port: port,
      source: FausseSourceAnnonces(annoncesDemo()),
    );
    await ouvrirLaCloche(tester);
    await tester.tap(find.byKey(ContenuCloche.cleToutLire));
    await tester.pump();
    expect(port.toutesLues, 0, reason: 'le serveur n a pas encore repondu');
    expect(_point(tester), 0);
    expect(find.byKey(ContenuCloche.cleToutLu), findsOneWidget);

    port.reponse.completeError(StateError('serveur'));
    await pas(tester, fois: 3);
    // Les deux notifications reviennent ; l'annonce vue le reste (sa vue
    // n'est jamais retiree, DECISION-ANNONCES-NOTIFS).
    expect(_point(tester), 2);
    expect(find.text(t.notifications.lectureNonConfirmee), findsOneWidget);
  });
}
