// GESTION-ELEVES, V1-E-EQUIPE : la page « Contacts masques » par le VRAI
// routeur, avec le faux port. Puis les captures R3.
//
// CAPTURE_DIR=docs/current/captures/E2E/GE-E-EQUIPE flutter test \
//   test/features/admin_equipe_direction/contacts_masques_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contacts_masques.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/contacts_masques_page.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_contacts_masques.dart';
import '../../support/harnais.dart' show FausseSourceSession;

Future<void> _pomper(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  FauxContactsMasques port, {
  FauxCapacites? capacites,
  Size taille = const Size(1440, 900),
  bool arabe = false,
  ThemeMode theme = ThemeMode.light,
  bool horsLigne = false,
}) async {
  await monterRouteur(
    tester,
    RoutesGestionEleves.contactsMasques,
    source: FausseSourceSession(sessionActive(AppRole.admin)),
    taille: taille,
    themeMode: theme,
    direction: arabe ? TextDirection.rtl : null,
    surcharges: <Override>[
      portContactsMasquesProvider.overrideWithValue(port),
      portCapacitesDirectionProvider.overrideWithValue(
        capacites ?? FauxCapacites.toutes(),
      ),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    ],
  );
  await _pomper(tester);
}

Future<void> _menu(WidgetTester tester, String idLigne, String action) async {
  final Finder menu = find.descendant(
    of: find.byKey(ValueKey<String>('contact-masque-$idLigne')),
    matching: find.byType(MenuActions),
  );
  await tester.tap(menu);
  await _pomper(tester);
  await tester.tap(find.text(action).last);
  await _pomper(tester);
}

Future<void> _valider(WidgetTester tester) async {
  final Finder f = find.byKey(
    const ValueKey<String>('equipe-direction-valider'),
  );
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f);
  await _pomper(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('liste les signalements a examiner, sans le texte du message', (
    WidgetTester tester,
  ) async {
    await _monter(tester, FauxContactsMasques());
    expect(find.byType(ContactsMasquesPage), findsOneWidget);
    expect(find.text('Leila Test'), findsOneWidget);
    expect(find.textContaining('Numéro de téléphone'), findsOneWidget);
    // La vue « a examiner » ne montre pas le signalement traite.
    expect(find.text('Karim Test'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changer de vue : les traites', (WidgetTester tester) async {
    await _monter(tester, FauxContactsMasques());
    await tester.tap(find.text('Traités'));
    await _pomper(tester);
    expect(find.text('Karim Test'), findsOneWidget);
    expect(find.text('Leila Test'), findsNothing);
    expect(find.textContaining('Sans suite'), findsOneWidget);
  });

  testWidgets('vide : une phrase par vue', (WidgetTester tester) async {
    await _monter(
      tester,
      FauxContactsMasques(signalements: <SignalementContact>[]),
    );
    expect(
      find.text("Aucun contact masqué n'attend d'examen."),
      findsOneWidget,
    );
  });

  testWidgets('chargement puis contenu', (WidgetTester tester) async {
    final Completer<void> retenue = Completer<void>();
    await _monter(tester, FauxContactsMasques(retenue: retenue));
    expect(find.text('Leila Test'), findsNothing);
    retenue.complete();
    await _pomper(tester);
    expect(find.text('Leila Test'), findsOneWidget);
  });

  testWidgets('erreur : rien de devine, pas d\'exception', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      FauxContactsMasques(
        erreurLecture: const CapaciteIndisponible('GE-ANTIFUITE'),
      ),
    );
    expect(find.text('Leila Test'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hors ligne : aucune commande', (WidgetTester tester) async {
    await _monter(tester, FauxContactsMasques(), horsLigne: true);
    expect(find.text('Leila Test'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('contact-masque-s-1')),
        matching: find.byType(MenuActions),
      ),
      findsNothing,
    );
  });

  testWidgets('sans la capacite, la page dit qu\'elle est reservee', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      FauxContactsMasques(),
      capacites: FauxCapacites.aucune(),
    );
    expect(
      find.byKey(const ValueKey<String>('contacts-masques-droits')),
      findsOneWidget,
    );
    expect(find.text('Leila Test'), findsNothing);
  });

  testWidgets('la suite : « Afficher la suite » ajoute la page suivante', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      FauxContactsMasques(
        suite: <SignalementContact>[
          SignalementContact(
            id: 's-3',
            messageId: 'm-3',
            types: const <String>['courriel'],
            nombre: 1,
            creeLe: DateTime.utc(2026, 11, 20),
            auteurPrenom: 'Nour',
            auteurNom: 'Test',
          ),
        ],
      ),
    );
    expect(find.text('Nour Test'), findsNothing);
    await tester.ensureVisible(find.byKey(ContactsMasquesPage.cleSuite));
    await tester.tap(find.byKey(ContactsMasquesPage.cleSuite));
    await _pomper(tester);
    expect(find.text('Nour Test'), findsOneWidget);
    expect(find.byKey(ContactsMasquesPage.cleSuite), findsNothing);
  });

  testWidgets('lire : le motif est obligatoire, puis l\'original se montre', (
    WidgetTester tester,
  ) async {
    final FauxContactsMasques port = FauxContactsMasques();
    await _monter(tester, port);
    await _menu(tester, 's-1', 'Lire le message');
    await _valider(tester);
    expect(port.gestes, isEmpty);
    expect(find.text("Écrivez un motif d'au moins 3 signes."), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey<String>('equipe-direction-motif')),
      'Plainte de la famille',
    );
    await _valider(tester);
    expect(port.gestes.single.nom, 'lire');
    expect(port.gestes.single.valeurs['motif'], 'Plainte de la famille');
    expect(find.textContaining('06 12 34 56 78'), findsOneWidget);
    expect(find.textContaining('⟦contact masqué⟧'), findsOneWidget);
  });

  testWidgets('traiter : une decision est obligatoire, la note facultative', (
    WidgetTester tester,
  ) async {
    final FauxContactsMasques port = FauxContactsMasques();
    await _monter(tester, port);
    await _menu(tester, 's-1', 'Traiter');
    await _valider(tester);
    expect(port.gestes, isEmpty);
    expect(find.text('Choisissez une décision.'), findsOneWidget);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('equipe-direction-decision-rappel_fait'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _valider(tester);
    expect(port.gestes.single.nom, 'traiter');
    expect(port.gestes.single.valeurs['decision'], 'rappel_fait');
    expect(port.gestes.single.valeurs['note'], isNull);
    expect(port.gestes.single.valeurs['cle'], isA<String>());
  });

  group('captures GE-E-EQUIPE contacts masques', () {
    setUpAll(chargerPolicesDuDepot);
    final List<(String, Size, AppLocale, ThemeMode)> vues =
        <(String, Size, AppLocale, ThemeMode)>[
          ('fr-1440', const Size(1440, 900), AppLocale.fr, ThemeMode.light),
          ('fr-1280', const Size(1280, 800), AppLocale.fr, ThemeMode.light),
          ('fr-390', const Size(390, 844), AppLocale.fr, ThemeMode.light),
          ('ar-390', const Size(390, 844), AppLocale.ar, ThemeMode.light),
          ('sombre-1440', const Size(1440, 900), AppLocale.fr, ThemeMode.dark),
        ];
    for (final (String, Size, AppLocale, ThemeMode) v in vues) {
      testWidgets('contacts-masques-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(v.$3));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await _monter(
          tester,
          FauxContactsMasques(),
          taille: v.$2,
          arabe: v.$3 == AppLocale.ar,
          theme: v.$4,
        );
        await capturerVue(tester, 'contacts-masques-${v.$1}');
      });
    }
  }, skip: sautSansCapture);
}
