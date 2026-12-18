// H4-BIS (directeur, 18/12/2026 : « si le texte est long, d'écrire une portion
// et proposer un lien pour lire le reste ») : le composant commun
// `TexteToutLire`. Le resume se lit seul, « Lire la suite » deplie la suite
// sur place, « Réduire » la replie ; l'apercu court n'a pas de lien. La carte
// de la verite du candidat (`CarteRienAFaire.verite`) s'en sert : le resume,
// puis le texte entier derriere « Lire la suite ».
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/candidature/onglet_dossier.dart';

Future<void> _monter(WidgetTester tester, Widget enfant) => tester.pumpWidget(
  TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(padding: const EdgeInsets.all(16), child: enfant),
        ),
      ),
    ),
  ),
);

Future<void> _toucher(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(TexteToutLire.cleLien));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(TexteToutLire.cleLien));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

  testWidgets('resume : la suite se deplie puis se replie', (tester) async {
    await _monter(
      tester,
      const TexteToutLire.resume('Le resume.', suite: 'La suite entiere.'),
    );
    expect(find.text('Le resume.'), findsOneWidget);
    expect(find.byKey(TexteToutLire.cleSuite), findsNothing);
    expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);

    await _toucher(tester);
    expect(find.byKey(TexteToutLire.cleSuite), findsOneWidget);
    expect(find.text('La suite entiere.'), findsOneWidget);
    expect(find.text(t.commun.texteLong.reduire), findsOneWidget);

    await _toucher(tester);
    expect(find.byKey(TexteToutLire.cleSuite), findsNothing);
    expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('apercu court : aucun lien, le texte se lit en entier', (
    tester,
  ) async {
    await _monter(tester, const TexteToutLire('Courte note.'));
    expect(find.text('Courte note.'), findsOneWidget);
    expect(find.byKey(TexteToutLire.cleLien), findsNothing);
  });

  // H24 (regle 7 du directeur, 18/12/2026 : « écrire une portion et proposer
  // un lien pour lire le reste ») : la portion montre quatre lignes, puis
  // « Lire la suite » ouvre le texte entier ; « Réduire » le replie.
  testWidgets('portion : quatre lignes, puis « Lire la suite » ouvre tout', (
    tester,
  ) async {
    final String long = List<String>.filled(
      30,
      'Une phrase de la bio, assez longue pour depasser.',
    ).join(' ');
    await _monter(tester, TexteToutLire.portion(long));
    Text texte() => tester.widget<Text>(find.text(long));
    expect(texte().maxLines, TexteToutLire.lignesPortion);
    expect(TexteToutLire.lignesPortion, 4);
    final double ligne = tester.getSize(find.text(long)).height / 4;
    expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);
    expect(find.text(t.commun.texteLong.toutLire), findsNothing);

    await _toucher(tester);
    expect(texte().maxLines, isNull);
    // Le texte entier tient bien plus de quatre lignes, sans cadre qui
    // defile : sa hauteur suit son contenu.
    expect(tester.getSize(find.text(long)).height, greaterThan(ligne * 8));
    expect(find.byType(Scrollable), findsOneWidget);
    expect(find.text(t.commun.texteLong.reduire), findsOneWidget);

    await _toucher(tester);
    expect(texte().maxLines, TexteToutLire.lignesPortion);
    expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('portion courte : aucun lien, le texte se lit en entier', (
    tester,
  ) async {
    await _monter(tester, const TexteToutLire.portion('Ma bio, courte.'));
    expect(find.text('Ma bio, courte.'), findsOneWidget);
    expect(find.byKey(TexteToutLire.cleLien), findsNothing);
  });

  testWidgets('portion en arabe : « اقرأ المزيد »', (tester) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    final String long = List<String>.filled(
      30,
      'أحب تعليم القرآن للصغار والكبار، بصبر ولطف.',
    ).join(' ');
    await _monter(tester, TexteToutLire.portion(long));
    expect(find.text('اقرأ المزيد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la verite du candidat : resume, puis le texte entier', (
    tester,
  ) async {
    await _monter(tester, CarteRienAFaire.verite());
    expect(find.text(t.recrutement.verite.resume), findsOneWidget);
    expect(find.text(t.recrutement.verite.suite), findsNothing);
    await _toucher(tester);
    expect(find.text(t.recrutement.verite.suite), findsOneWidget);
    // Aucune promesse : ni delai, ni entretien promis, ni « nous vous écrirons ».
    final String tout =
        '${t.recrutement.verite.resume} ${t.recrutement.verite.suite}';
    for (final String interdit in <String>[
      'écrirons',
      'jours',
      'semaines',
      '%',
      'Arabes',
    ]) {
      expect(tout, isNot(contains(interdit)), reason: interdit);
    }
    expect(tout, contains('arabophones'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('en arabe : le resume et « Lire la suite » en arabe', (
    tester,
  ) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    await _monter(tester, CarteRienAFaire.verite());
    expect(find.text(t.recrutement.verite.resume), findsOneWidget);
    expect(find.text('اقرأ المزيد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
