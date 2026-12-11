// INSCRIPTION-MESURE : les etapes de l'entree sont notees, sans donnee
// personnelle, et une mesure en panne ne change rien a l'ecran.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/mesure/entonnoir.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/saisie_code_courriel.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../support/harnais.dart';

class _Note implements PortEntonnoir {
  final List<String> etapes = <String>[];

  @override
  void noter(String etape) => etapes.add(etape);
}

Future<void> _monter(
  WidgetTester tester,
  FauxServiceAuth auth,
  _Note note,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1200);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    hote(
      const ConnexionPage(),
      surcharges: <Override>[
        serviceAuthProvider.overrideWithValue(auth),
        demoAuthActiveProvider.overrideWithValue(false),
        environnementConnexionProvider.overrideWithValue('production'),
        portEntonnoirProvider.overrideWithValue(note),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la page d\'entree, le mode courriel, le courriel parti, le code', (
    WidgetTester tester,
  ) async {
    final _Note note = _Note();
    await _monter(tester, FauxServiceAuth(), note);
    expect(note.etapes, <String>[EtapesEntonnoir.accueilVue]);

    await tester.enterText(
      find.byKey(const ValueKey<String>('connexion-courriel')),
      'famille@exemple.com',
    );
    await tester.pump();
    await tester.tap(find.text(t.connexion.envoyerLien));
    await tester.pumpAndSettle();
    expect(note.etapes, <String>[
      EtapesEntonnoir.accueilVue,
      EtapesEntonnoir.modeCourriel,
      EtapesEntonnoir.courrielEnvoye,
    ]);

    await tester.enterText(find.byKey(SaisieCodeCourriel.cleChamp), '123456');
    await tester.pump();
    await tester.ensureVisible(find.byKey(SaisieCodeCourriel.cleBouton));
    await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(note.etapes, contains(EtapesEntonnoir.codeSaisi));
    expect(note.etapes, isNot(contains(EtapesEntonnoir.codeRefuse)));
    // Rien de personnel : seuls des noms de la liste blanche.
    for (final String e in note.etapes) {
      expect(EtapesEntonnoir.toutes, contains(e));
    }
  });

  testWidgets('un code refuse est note comme refuse', (
    WidgetTester tester,
  ) async {
    final _Note note = _Note();
    final FauxServiceAuth auth = FauxServiceAuth();
    await _monter(tester, auth, note);
    await tester.enterText(
      find.byKey(const ValueKey<String>('connexion-courriel')),
      'famille@exemple.com',
    );
    await tester.pump();
    await tester.tap(find.text(t.connexion.envoyerLien));
    await tester.pumpAndSettle();
    auth.erreurAJeter = const AuthException('Token has expired');
    await tester.enterText(find.byKey(SaisieCodeCourriel.cleChamp), '654321');
    await tester.pump();
    await tester.ensureVisible(find.byKey(SaisieCodeCourriel.cleBouton));
    await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
    await tester.pumpAndSettle();
    expect(note.etapes, containsAllInOrder(<String>[
      EtapesEntonnoir.codeSaisi,
      EtapesEntonnoir.codeRefuse,
    ]));
    // L'ecran dit son erreur comme avant : la mesure n'ajoute aucun message.
    expect(find.text(t.connexion.code.erreurCode), findsOneWidget);
  });
}
