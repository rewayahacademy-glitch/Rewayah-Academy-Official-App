// La famille sait a chaque etape ce qu'est devenu un cours que personne n'a
// donne, sur port fictif.
//
// Ce que le test prouve :
// - la meme phrase partout : « Séance reportée · Nouvelle date à venir », puis
// la nouvelle date, qui l'a fixee (l'enseignant, la direction, l'application)
// et quand ; jamais « rattrapage » ;
// - le tuteur ne lit que les seances de l'enfant choisi ; l'eleve adulte,
// toutes les siennes ; rien sans port ni seance reportee ;
// - la carte se lit seulement (aucun bouton) ; une lecture en echec le dit ;
// - 320 px et texte a 200 %, 1440 px de droite a gauche.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/accueil_famille/seances_reportees_famille.dart';
import 'package:rewayah_academy/features/admin_planning/feuille_nouvelle_date.dart'
    show quandSeanceReportee;

final DateTime _debut = DateTime(2030, 1, 9, 18);
final DateTime _nouvelle = DateTime(2030, 1, 16, 18);
final DateTime _fixeeLe = DateTime(2030, 1, 11, 18);

ReportFamille _aVenir() => ReportFamille(
  id: 'a',
  classe: 'Alif',
  debut: _debut.toUtc(),
  eleves: const <String>['e1'],
);

ReportFamille _fixe(AuteurNouvelleDate? par, {List<String>? eleves}) =>
    ReportFamille(
      id: 'b',
      classe: 'Alif',
      debut: _debut.toUtc(),
      eleves: eleves ?? const <String>['e2'],
      nouvelleDebut: _nouvelle.toUtc(),
      fixeeLe: _fixeeLe.toUtc(),
      fixeePar: par,
    );

class _Port implements PortSeancesReportees {
  _Port({this.reports, this.echec = false});

  final List<ReportFamille>? reports;
  final bool echec;

  @override
  Future<PageCurseur<SeanceReportee>> lister({String? curseur}) async =>
      const PageCurseur<SeanceReportee>.vide();

  @override
  Future<List<SeanceReportee>> mesReports() async => const <SeanceReportee>[];

  @override
  Future<List<ReportFamille>> reportsFamille() async {
    if (echec) throw StateError('lecture');
    return reports ??
        <ReportFamille>[_aVenir(), _fixe(AuteurNouvelleDate.enseignant)];
  }

  @override
  Future<String> fixer({
    required String reportId,
    required DateTime debut,
  }) async => throw StateError('une famille ne fixe pas de date');
}

Future<void> _monter(
  WidgetTester tester, {
  PortSeancesReportees? port,
  String? eleveId,
  Size taille = const Size(390, 2000),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portSeancesReporteesProvider.overrideWithValue(port),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: Directionality(textDirection: sens, child: enfant!),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: BlocSeancesReporteesFamille(eleveId: eleveId),
            ),
          ),
        ),
      ),
    ),
  );
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final h = t.h18.famille;

  group('la phrase, la meme partout', () {
    test('a venir, puis fixee : qui, quoi, depuis quand', () {
      final ({String titre, String phrase}) aVenir = phraseReportFamille(
        _aVenir(),
      );
      expect(aVenir.titre, h.titre);
      expect(aVenir.phrase, h.aVenir(quand: quandSeanceReportee(_debut)));
      for (final (AuteurNouvelleDate? par, String qui)
          in <(AuteurNouvelleDate?, String)>[
            (AuteurNouvelleDate.enseignant, h.quiEnseignant),
            (AuteurNouvelleDate.direction, h.quiDirection),
            (AuteurNouvelleDate.application, h.quiApplication),
            // Un report fixe avant H18 l'a ete par la direction.
            (null, h.quiDirection),
          ]) {
        final ({String titre, String phrase}) f = phraseReportFamille(
          _fixe(par),
        );
        expect(f.titre, h.titreFixee);
        expect(
          f.phrase,
          h.fixee(
            quand: quandSeanceReportee(_debut),
            nouvelle: quandSeanceReportee(_nouvelle),
            qui: qui,
            le: quandSeanceReportee(_fixeeLe),
          ),
        );
        expect(f.phrase.toLowerCase(), isNot(contains('rattrap')));
        expect(f.phrase.toLowerCase(), isNot(contains('offert')));
      }
    });
  });

  testWidgets('sans port, rien', (WidgetTester tester) async {
    await _monter(tester);
    expect(find.text(h.titre), findsNothing);
  });

  testWidgets('sans seance reportee, rien', (WidgetTester tester) async {
    await _monter(tester, port: _Port(reports: const <ReportFamille>[]));
    expect(
      find.byKey(const ValueKey<String>('famille-seances-reportees')),
      findsNothing,
    );
  });

  testWidgets('le tuteur ne lit que l enfant choisi', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: _Port(), eleveId: 'e1');
    expect(find.text(h.titre), findsOneWidget);
    expect(find.text(h.titreFixee), findsNothing);
  });

  testWidgets('l eleve adulte lit toutes les siennes, sans un seul bouton', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: _Port());
    expect(find.text(h.titre), findsOneWidget);
    expect(find.text(h.titreFixee), findsOneWidget);
    expect(find.byType(ActionPrincipale), findsNothing);
  });

  testWidgets('une lecture en echec le dit', (WidgetTester tester) async {
    await _monter(tester, port: _Port(echec: true));
    expect(
      find.byKey(const ValueKey<String>('famille-seances-reportees-erreur')),
      findsOneWidget,
    );
    expect(find.text(h.erreurLecture), findsOneWidget);
  });

  for (final (String nom, Size taille, double echelle, TextDirection sens)
      in <(String, Size, double, TextDirection)>[
        ('320 px, texte a 200 %', const Size(320, 3000), 2, TextDirection.ltr),
        (
          '1440 px, de droite a gauche',
          const Size(1440, 2000),
          1,
          TextDirection.rtl,
        ),
      ]) {
    testWidgets('lisible : $nom', (WidgetTester tester) async {
      await _monter(
        tester,
        port: _Port(),
        taille: taille,
        echelle: echelle,
        sens: sens,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(h.titreFixee), findsOneWidget);
    });
  }
}
