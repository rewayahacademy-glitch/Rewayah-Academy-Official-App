// H11 (directeur, 18/12/2026 : « les états de chargement partout […] Ils
// existaient avant, mais tu en as supprimé quelques-uns. Par exemple, les
// boutons de connexion ») : les deux boutons de la page d'entree qui attendent
// le serveur montrent leur attente.
//
// Ce que le test prouve, pour « Recevoir le lien » et « Continuer avec
// Google » :
// - pendant l'appel, le bouton est inactif et montre l'anneau qui tourne
//   (« Envoi du lien… » pour le lien) ;
// - un second toucher pendant l'appel n'envoie rien ;
// - l'echec rend la main (bouton actif) avec une phrase vraie ;
// - Google : au retour sur la page sans session (fenetre fermee, bouton
//   « Retour » du navigateur), le bouton redevient pressable.
//
// Contre-preuve : sans la correction d'`ActionPrincipale` (anneau retire de
// l'attente pleine le 20/11, aeed714742), le premier test echoue (aucun
// `CircularProgressIndicator` dans le bouton) ; sans `enCours` sur le bouton
// de Google, le deuxieme echoue (bouton actif, deux appels).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

const ValueKey<String> _cleCourriel = ValueKey<String>('connexion-courriel');

/// Un service qui ne repond qu'a la demande du test.
class _AuthLente implements ServiceAuth {
  Completer<void> lien = Completer<void>();
  Completer<void> google = Completer<void>();
  int envois = 0;
  int googles = 0;

  @override
  Future<void> envoyerLienCourriel(String courriel, {String? jetonControle}) {
    envois++;
    return lien.future;
  }

  @override
  Future<void> connexionGoogle() {
    googles++;
    return google.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Reseau implements ServiceReseau {
  @override
  Stream<bool> horsLigne() => Stream<bool>.value(false);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Future<void> _monter(
  WidgetTester tester,
  _AuthLente auth, {
  bool reduit = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        serviceAuthProvider.overrideWithValue(auth),
        serviceReseauProvider.overrideWithValue(_Reseau()),
        demoAuthActiveProvider.overrideWithValue(false),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduit),
            child: enfant!,
          ),
          home: ConnexionPage(
            urlRetour: Uri.parse('https://exemple.test/connexion'),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Finder get _lien => find.byWidgetPredicate(
  (Widget w) => w is ActionPrincipale && w.niveau == NiveauAction.principale,
);

Finder get _google => find.byWidgetPredicate(
  (Widget w) => w is ActionPrincipale && w.libelle == t.connexion.avecGoogle,
);

Finder _anneauDans(Finder bouton) =>
    find.descendant(of: bouton, matching: find.byType(AttenteVivante));

Future<void> _toucher(WidgetTester tester, Finder bouton) async {
  await tester.ensureVisible(bouton);
  await tester.pump();
  await tester.tap(bouton, warnIfMissed: false);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _passer(WidgetTester tester) async {
  for (int i = 0; i < 200; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('« Recevoir le lien » : attente visible, un seul envoi, la main '
      'rendue avec une phrase vraie', (WidgetTester tester) async {
    final _AuthLente auth = _AuthLente();
    await _monter(tester, auth);
    await tester.enterText(find.byKey(_cleCourriel), 'amina.b@exemple.com');
    await tester.pump();
    await _toucher(tester, _lien);

    final ActionPrincipale enAttente = tester.widget<ActionPrincipale>(_lien);
    expect(enAttente.enCours, isTrue);
    expect(_anneauDans(_lien), findsOneWidget);
    expect(
      find.descendant(
        of: _lien,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(find.text(t.connexion.envoiEnCours), findsOneWidget);

    await _toucher(tester, _lien);
    expect(auth.envois, 1, reason: 'un second toucher n envoie rien');

    auth.lien.completeError(const AuthException('panne', statusCode: '500'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final ActionPrincipale apres = tester.widget<ActionPrincipale>(_lien);
    expect(apres.enCours, isFalse);
    expect(apres.onPress, isNotNull);
    expect(_anneauDans(_lien), findsNothing);
    expect(find.text(t.connexion.erreurServeur), findsOneWidget);
    await _passer(tester);
  });

  testWidgets('« Recevoir le lien » sous « Réduire les effets » : l attente '
      'reste visible (pictogramme fixe)', (WidgetTester tester) async {
    final _AuthLente auth = _AuthLente();
    await _monter(tester, auth, reduit: true);
    await tester.enterText(find.byKey(_cleCourriel), 'amina.b@exemple.com');
    await tester.pump();
    await _toucher(tester, _lien);
    expect(_anneauDans(_lien), findsOneWidget);
    auth.lien.complete();
    await tester.pump();
    await _passer(tester);
  });

  testWidgets('« Continuer avec Google » : attente visible, un seul appel, la '
      'main rendue avec la phrase du fournisseur', (WidgetTester tester) async {
    final _AuthLente auth = _AuthLente();
    await _monter(tester, auth);
    await _toucher(tester, _google);

    final ActionPrincipale enAttente = tester.widget<ActionPrincipale>(_google);
    expect(enAttente.enCours, isTrue);
    expect(_anneauDans(_google), findsOneWidget);

    await _toucher(tester, _google);
    expect(auth.googles, 1, reason: 'un second toucher ne relance rien');

    auth.google.completeError(
      const AuthException('Le fournisseur refuse la connexion.'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final ActionPrincipale apres = tester.widget<ActionPrincipale>(_google);
    expect(apres.enCours, isFalse);
    expect(_anneauDans(_google), findsNothing);
    expect(find.text('Le fournisseur refuse la connexion.'), findsOneWidget);
    await _passer(tester);
  });

  testWidgets('Google demande puis retour sur la page sans session : le bouton '
      'redevient pressable', (WidgetTester tester) async {
    final _AuthLente auth = _AuthLente();
    await _monter(tester, auth);
    await _toucher(tester, _google);
    // Sur le web, la page part vers Google : l'appel rend la main, le bouton
    // reste en attente jusqu'au depart.
    auth.google.complete();
    await tester.pump();
    expect(tester.widget<ActionPrincipale>(_google).enCours, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.widget<ActionPrincipale>(_google).enCours, isFalse);

    auth.google = Completer<void>();
    await _toucher(tester, _google);
    expect(auth.googles, 2);
    auth.google.complete();
    await tester.pump();
    await _passer(tester);
  });
}
