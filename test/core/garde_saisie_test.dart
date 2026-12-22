// LG-7 (22/12/2026) : un texte écrit dans une feuille ne se perd pas quand on
// touche à côté, qu'on glisse ou qu'on revient en arrière.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/champ_etiquete.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';

import '../support/harnais.dart';

typedef _Corps = Widget Function(TextEditingController champ);

Future<TextEditingController> _ouvrir(
  WidgetTester tester, {
  _Corps? corps,
  String depart = '',
  Size taille = const Size(390, 844),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final TextEditingController champ = TextEditingController(text: depart);
  addTearDown(champ.dispose);
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => AppBottomSheet.ouvrir<void>(
              context,
              titre: 'Écrire',
              constructeur: (BuildContext _) =>
                  corps?.call(champ) ??
                  ChampEtiquete(libelle: 'Message', controller: champ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  return champ;
}

Future<void> _toucherACote(WidgetTester tester) async {
  await tester.tapAt(const Offset(20, 20));
  await tester.pumpAndSettle();
}

Finder get _titre => find.text('Écrire');
Finder get _question => find.text(t.formulaire.sortie.question);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('sans texte, la feuille se ferme sans question', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester);
    await _toucherACote(tester);
    expect(_titre, findsNothing);
    expect(_question, findsNothing);
  });

  for (final (String nom, Size taille) in const <(String, Size)>[
    ('au téléphone', Size(390, 844)),
    ('sur ordinateur', Size(1440, 900)),
  ]) {
    testWidgets(
      '$nom : un texte écrit fait demander, continuer garde le texte, '
      'abandonner ferme',
      (WidgetTester tester) async {
        final TextEditingController champ = await _ouvrir(
          tester,
          taille: taille,
        );
        await tester.enterText(find.byType(TextField), 'Salam, une question');
        await tester.pump();
        await _toucherACote(tester);
        expect(_question, findsOneWidget);
        await tester.tap(find.text(t.formulaire.sortie.continuer));
        await tester.pumpAndSettle();
        expect(_titre, findsOneWidget);
        expect(champ.text, 'Salam, une question');

        await _toucherACote(tester);
        await tester.tap(find.text(t.formulaire.sortie.abandonner));
        await tester.pumpAndSettle();
        expect(_titre, findsNothing);
      },
    );
  }

  testWidgets('glisser vers le bas demande aussi', (WidgetTester tester) async {
    await _ouvrir(tester);
    await tester.enterText(find.byType(TextField), 'Un signalement');
    await tester.pump();
    await tester.fling(_titre, const Offset(0, 500), 1600);
    await tester.pumpAndSettle();
    expect(_question, findsOneWidget);
  });

  testWidgets('un texte remis comme avant, ou effacé, ne fait rien demander', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, depart: 'Avant');
    await tester.enterText(find.byType(TextField), 'Avant et après');
    await tester.enterText(find.byType(TextField), 'Avant');
    await tester.pump();
    await _toucherACote(tester);
    expect(_titre, findsNothing);
  });

  testWidgets('une recherche ne fait rien demander', (
    WidgetTester tester,
  ) async {
    await _ouvrir(
      tester,
      corps: (TextEditingController c) =>
          ChampRecherche(controleur: c, libelle: 'Chercher', aide: 'Un nom'),
    );
    await tester.enterText(find.byType(TextField), 'Amina');
    await tester.pump();
    await _toucherACote(tester);
    expect(_titre, findsNothing);
    expect(_question, findsNothing);
  });

  testWidgets('une feuille qui porte sa propre question la pose seule', (
    WidgetTester tester,
  ) async {
    int questions = 0;
    await _ouvrir(
      tester,
      corps: (TextEditingController c) => PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (bool _, Object? _) => questions++,
        child: ChampEtiquete(libelle: 'Message', controller: c),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Un texte');
    await tester.pump();
    await _toucherACote(tester);
    expect(questions, 1);
    expect(_question, findsNothing);
  });

  testWidgets('un champ parti de l\'écran après l\'envoi ne se demande plus', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<bool> envoye = ValueNotifier<bool>(false);
    addTearDown(envoye.dispose);
    await _ouvrir(
      tester,
      corps: (TextEditingController c) => ValueListenableBuilder<bool>(
        valueListenable: envoye,
        builder: (BuildContext _, bool fait, Widget? _) => fait
            ? const Text('Envoyé')
            : ChampEtiquete(libelle: 'Message', controller: c),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Un texte');
    envoye.value = true;
    await tester.pumpAndSettle();
    await _toucherACote(tester);
    expect(_titre, findsNothing);
    expect(_question, findsNothing);
  });
}
