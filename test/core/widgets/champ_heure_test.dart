// Le champ d'heure au quart d'heure.
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';

String _l(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:'
    '${(m % 60).toString().padLeft(2, '0')}';

Widget _ecran({
  required ValueChanged<int?> onChange,
  int? minutes,
  Brightness luminosite = Brightness.light,
  TextDirection sens = TextDirection.ltr,
}) => MaterialApp(
  theme: AppTheme.pour(InterfaceMode.standard, luminosite),
  home: Directionality(
    textDirection: sens,
    child: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ChampHeure.minutes(
          libelle: 'Heure de debut',
          minutes: minutes,
          indice: 'Par exemple 21:30',
          erreurIllisible: 'Ecrivez l heure et ses minutes',
          libelleMinutes: _l,
          onChangeMinutes: onChange,
        ),
      ),
    ),
  ),
);

Finder get _champ => find.descendant(
  of: find.byKey(ChampHeure.champKey),
  matching: find.byType(TextField),
);

void main() {
  group('lireMinutes', () {
    test('les formes ecrites de 21:30', () {
      for (final String s in <String>[
        '21:30',
        '21h30',
        '21H30',
        '21 h 30',
        '21\u00a0h\u00a030',
        '21.30',
        '21 30',
        '2130',
        ' 21:30 ',
        '٢١:٣٠',
        '۲۱:۳۰',
        // Le libelle arabe d'une ligne du menu, isole par U+2066 a U+2069.
        '\u2066\u206821\u2069:\u206830\u2069\u2069',
      ]) {
        expect(ChampHeure.lireMinutes(s), 21 * 60 + 30, reason: s);
      }
    });

    test('l heure seule est a la minute 0', () {
      expect(ChampHeure.lireMinutes('21'), 1260);
      expect(ChampHeure.lireMinutes('21h'), 1260);
      expect(ChampHeure.lireMinutes('9'), 540);
      expect(ChampHeure.lireMinutes('930'), 570);
      expect(ChampHeure.lireMinutes('0'), 0);
      expect(ChampHeure.lireMinutes('23:45'), 1425);
    });

    test('refus : hors bornes, hors pas, texte', () {
      for (final String s in <String>[
        '',
        '24',
        '25:00',
        '21:60',
        '21:20',
        '21:05',
        '21:3',
        'midi',
        '21:30:00',
        '12345',
      ]) {
        expect(ChampHeure.lireMinutes(s), isNull, reason: s);
      }
      expect(ChampHeure.lireMinutes('21:20', pas: 5), 1280);
    });

    test(
      'le champ a l heure entiere refuse une minute au lieu de la perdre',
      () {
        expect(ChampHeure.lire('17'), 17);
        expect(ChampHeure.lire('17:00'), 17);
        expect(ChampHeure.lire('9 h'), 9);
        expect(ChampHeure.lire('١٧'), 17);
        expect(ChampHeure.lire('17:30'), isNull);
        expect(ChampHeure.lire('25'), isNull);
      },
    );
  });

  group('valeursPour : le menu se filtre sur les nombres', () {
    test('vide : tous les quarts d heure', () {
      expect(ChampHeure.valeursPour(''), hasLength(96));
    });
    test('« 21 » : les quatre quarts de 21 h, rien d autre', () {
      expect(ChampHeure.valeursPour('21'), <int>[1260, 1275, 1290, 1305]);
      expect(ChampHeure.valeursPour('21:'), <int>[1260, 1275, 1290, 1305]);
    });
    test('« 21:3 » : 21:30 ; « 2130 » : 21:30', () {
      expect(ChampHeure.valeursPour('21:3'), <int>[1290]);
      expect(ChampHeure.valeursPour('2130'), <int>[1290]);
    });
    test('« 2 » : les quarts de 2 h puis 20:00 a 23:00', () {
      expect(ChampHeure.valeursPour('2'), <int>[
        120,
        135,
        150,
        165,
        1200,
        1260,
        1320,
        1380,
      ]);
    });
    test('jamais une boite vide', () {
      // Hors du pas : les quarts de l'heure ecrite.
      expect(ChampHeure.valeursPour('21:20'), <int>[1260, 1275, 1290, 1305]);
      // Ecrit sans separateur, en cours : « 213 » est 21:3.
      expect(ChampHeure.valeursPour('213'), <int>[1290]);
      // Illisible ou hors bornes : tout.
      expect(ChampHeure.valeursPour('midi'), hasLength(96));
      expect(ChampHeure.valeursPour('25'), hasLength(96));
    });
  });

  group('le champ', () {
    for (final Brightness b in Brightness.values) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('ecrire « 21:30 » rend 1290 ($b, $sens)', (
          WidgetTester tester,
        ) async {
          int? lu;
          await tester.pumpWidget(
            _ecran(onChange: (int? m) => lu = m, luminosite: b, sens: sens),
          );
          await tester.enterText(_champ, '21:30');
          await tester.pumpAndSettle();
          expect(lu, 1290);
          expect(find.text('Ecrivez l heure et ses minutes'), findsNothing);
        });
      }
    }

    testWidgets('une minute a moitie ecrite n est pas une erreur', (
      WidgetTester tester,
    ) async {
      final List<int?> lus = <int?>[];
      await tester.pumpWidget(_ecran(onChange: lus.add, minutes: 1260));
      await tester.enterText(_champ, '21:3');
      await tester.pumpAndSettle();
      // Pas encore une heure : la page le sait (bouton inactif), sans erreur.
      expect(lus, <int?>[null]);
      expect(find.text('Ecrivez l heure et ses minutes'), findsNothing);
      await tester.enterText(_champ, '21:20');
      await tester.pumpAndSettle();
      expect(find.text('Ecrivez l heure et ses minutes'), findsOneWidget);
    });

    testWidgets('« 21: » ouvre le menu sur 21:00 a 21:45 ; 21:15 se touche', (
      WidgetTester tester,
    ) async {
      int? lu;
      await tester.pumpWidget(_ecran(onChange: (int? m) => lu = m));
      await tester.tap(_champ);
      await tester.pumpAndSettle();
      await tester.enterText(_champ, '21:');
      await tester.pumpAndSettle();
      for (final String h in <String>['21:00', '21:15', '21:30', '21:45']) {
        expect(find.text(h), findsWidgets, reason: h);
      }
      expect(find.text('02:15'), findsNothing);
      expect(find.text('20:45'), findsNothing);
      await tester.tap(find.text('21:15').last);
      await tester.pumpAndSettle();
      expect(lu, 1275);
    });

    testWidgets('la valeur connue s affiche', (WidgetTester tester) async {
      await tester.pumpWidget(_ecran(onChange: (int? _) {}, minutes: 1290));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '21:30'), findsOneWidget);
    });

    // La frappe chiffre par chiffre, avec un ecran qui garde la valeur : le
    // menu ne reecrit jamais le texte en cours (« 2 » restait « 02:00 »).
    for (final bool aLaMinute in <bool>[true, false]) {
      testWidgets('chiffre par chiffre, le texte reste celui ecrit '
          '(${aLaMinute ? 'minute' : 'heure'})', (WidgetTester tester) async {
        int? valeur;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (BuildContext _, StateSetter changer) => aLaMinute
                    ? ChampHeure.minutes(
                        libelle: 'Heure',
                        minutes: valeur,
                        libelleMinutes: _l,
                        onChangeMinutes: (int? m) => changer(() => valeur = m),
                      )
                    : ChampHeure(
                        libelle: 'Heure',
                        valeur: valeur,
                        libelleHeure: (int h) => _l(h * 60),
                        onChange: (int? h) => changer(() => valeur = h),
                      ),
              ),
            ),
          ),
        );
        final List<String> frappes = aLaMinute
            ? <String>['2', '21', '21:', '21:3', '21:30']
            : <String>['1', '17'];
        for (final String f in frappes) {
          await tester.enterText(_champ, f);
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(_champ).controller!.text,
            f,
            reason: 'frappe $f',
          );
        }
        expect(valeur, aLaMinute ? 1290 : 17);
      });
    }
  });

  // 01/01/2027 : toucher un champ pres d'un bord, ou que le clavier couvre,
  // fait glisser la page ; la liste se fermait a l'instant ou elle s'ouvrait.
  group(
    'la liste reste ouverte quand la page glisse pour montrer le champ',
    () {
      const Key champ = ValueKey<String>('heure-en-page');
      Future<void> monter(
        WidgetTester tester, {
        required double alignement,
      }) async {
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            home: Scaffold(
              body: ListView(
                children: <Widget>[
                  const SizedBox(height: 1200),
                  ChampHeure.minutes(
                    key: champ,
                    libelle: 'Heure de debut',
                    minutes: null,
                    indice: 'Par exemple 21:30',
                    libelleMinutes: _l,
                    onChangeMinutes: (int? _) {},
                  ),
                  const SizedBox(height: 1200),
                ],
              ),
            ),
          ),
        );
        await tester.scrollUntilVisible(find.byKey(champ), 300);
        await Scrollable.ensureVisible(
          tester.element(find.byKey(champ)),
          alignment: alignement,
        );
        await tester.pumpAndSettle();
      }

      for (final (String ou, double alignement, double clavier)
          in <(String, double, double)>[
            ('colle en haut', 0, 0),
            ('colle en bas', 1, 0),
            ('couvert par le clavier', 1, 300),
          ]) {
        testWidgets(ou, (WidgetTester tester) async {
          await monter(tester, alignement: alignement);
          final double avant = tester.getTopLeft(find.byKey(champ)).dy;
          await tester.tap(_champ);
          await tester.pump();
          tester.view.viewInsets = FakeViewPadding(bottom: clavier);
          await tester.pumpAndSettle();
          // La page a bien glisse, et la liste est la.
          expect(tester.getTopLeft(find.byKey(champ)).dy, isNot(avant));
          expect(find.text('00:00').hitTestable(), findsOneWidget);
          await tester.ensureVisible(find.text('23:00').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('23:00').last);
          await tester.pumpAndSettle();
          expect(tester.widget<TextField>(_champ).controller!.text, '23:00');
          expect(find.text('00:15'), findsNothing);
        });
      }

      testWidgets('la personne fait defiler la page : la liste se ferme', (
        WidgetTester tester,
      ) async {
        await monter(tester, alignement: .5);
        await tester.tap(_champ);
        await tester.pumpAndSettle();
        expect(find.text('00:00'), findsOneWidget);
        await tester.sendEventToBinding(
          const PointerScrollEvent(
            position: Offset(380, 20),
            scrollDelta: Offset(0, 80),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('00:00'), findsNothing);
      });
    },
  );
}
