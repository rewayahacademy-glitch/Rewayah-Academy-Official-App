// La page des evaluations : une page a la fois, celles a venir d'abord, et les
// nombres du serveur (directeur, 25/12/2026 : « parce que tu n'ajoutes pas la
// pagination […] c'est presque partout »). Le vrai ecran, en LTR et en RTL.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_evaluations.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/formulaires/motifs_proposes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_pedagogie_evaluations/evaluations_page.dart';

import '../../support/harnais.dart' show FauxServiceReseau;
import '../../support/listes_par_pages.dart';
import '../../support/sens_et_echelle.dart';
import '../support_form_l2.dart' show FauxEvaluationsFormL2;

EvaluationAdmin _evaluation(
  int n,
  StatutEvaluation statut, {
  TypeEvaluation type = TypeEvaluation.periodique,
}) => EvaluationAdmin(
  id: 'e$n',
  studentId: 's$n',
  identifiant: 'RA-26-${1000 + n}',
  prenom: 'Personne $n',
  nom: null,
  niveauId: 'n1',
  niveauNomHumain: 'Lecture',
  type: type,
  statut: statut,
  datePrevue: DateTime(2026, 10, 12),
  dateRealisee: null,
  resultat: statut == StatutEvaluation.realisee
      ? ResultatEvaluation.reussi
      : null,
  notes: null,
);

/// 45 evaluations dans l'ordre du serveur : 25 a venir, 15 faites, 5 annulees,
/// dont trois certifications.
List<EvaluationAdmin> _liste() => <EvaluationAdmin>[
  for (int i = 1; i <= 45; i++)
    _evaluation(
      i,
      i <= 25
          ? StatutEvaluation.planifiee
          : i <= 40
          ? StatutEvaluation.realisee
          : StatutEvaluation.annulee,
      type: i > 42 ? TypeEvaluation.certification : TypeEvaluation.periodique,
    ),
];

class _Service extends FauxEvaluationsFormL2 {
  _Service(this.toutes);

  List<EvaluationAdmin> toutes;
  final List<(VueEvaluations, String?)> lues = <(VueEvaluations, String?)>[];
  Error? panne;

  @override
  Future<PageEvaluations> page(VueEvaluations vue, {String? curseur}) async {
    lues.add((vue, curseur));
    if (panne case final Error e) throw e;
    return pageEvaluationsDe(toutes, vue, curseur: curseur);
  }

  @override
  Future<void> enregistrerResultat({
    required String evaluationId,
    required ResultatEvaluation resultat,
    String? notes,
  }) async {
    final int n = int.parse(evaluationId.substring(1));
    toutes = <EvaluationAdmin>[
      for (final EvaluationAdmin e in toutes)
        e.id == evaluationId ? _evaluation(n, StatutEvaluation.realisee) : e,
    ];
  }
}

Future<_Service> _monter(
  WidgetTester tester, {
  List<EvaluationAdmin>? toutes,
  Size vue = const Size(1440, 900),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = vue;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Service service = _Service(toutes ?? _liste());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        serviceEvaluationsProvider.overrideWithValue(service),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: AppLocale.fr.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: sensEtEchelle(direction: sens, echelle: echelle),
          home: const EvaluationsPage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

Finder _puce(String vue) =>
    find.byWidgetPredicate((Widget w) => w is FilterPill && w.libelle == vue);

/// Les nombres ecrits sur les vues.
Map<String, int?> _comptes(WidgetTester tester) => <String, int?>{
  for (final FilterPill f in tester.widgetList<FilterPill>(
    find.byType(FilterPill),
  ))
    f.libelle: f.compteur,
};

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void main() {
  final e = t.admin.evaluations;

  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('vingt lignes, les nombres du serveur, une seule lecture', (
    WidgetTester tester,
  ) async {
    final _Service service = await _monter(tester);
    expect(service.lues, <(VueEvaluations, String?)>[
      (VueEvaluations.toutes, null),
    ]);
    expect(trancheMontree(tester), '1-20 sur 45');
    expect(_comptes(tester), <String, int?>{
      e.filtreToutes: 45,
      e.filtrePlanifiees: 25,
      e.filtreRealisees: 15,
      e.filtreAnnulees: 5,
      e.filtreCertifications: 3,
    });
    expect(find.text('Personne 1'), findsOneWidget);
    expect(find.text('Personne 21'), findsNothing);
  });

  testWidgets('les fleches menent jusqu a la derniere ligne', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _toucher(tester, pageSuivante);
    expect(trancheMontree(tester), '21-40 sur 45');
    await _toucher(tester, pageSuivante);
    expect(trancheMontree(tester), '41-45 sur 45');
    expect(find.text('Personne 45'), findsOneWidget);
    expect(pageSuivante, findsNothing);
    await _toucher(tester, pagePrecedente);
    expect(trancheMontree(tester), '21-40 sur 45');
  });

  testWidgets('changer de vue repart de sa premiere page', (
    WidgetTester tester,
  ) async {
    final _Service service = await _monter(tester);
    await _toucher(tester, pageSuivante);
    await _toucher(tester, _puce(e.filtrePlanifiees));
    expect(service.lues.last, (VueEvaluations.planifiees, null));
    expect(trancheMontree(tester), '1-20 sur 25');
    await _toucher(tester, _puce(e.filtreCertifications));
    expect(service.lues.last, (VueEvaluations.certifications, null));
    expect(trancheMontree(tester), '1-3 sur 3');
    expect(find.text('Personne 43'), findsOneWidget);
    // Une evaluation passee n'a plus de geste.
    expect(find.byType(MenuActions), findsNothing);
  });

  testWidgets('un resultat enregistre : la ligne quitte « Planifiées », les '
      'nombres suivent, la page reste', (WidgetTester tester) async {
    await _monter(tester);
    await _toucher(tester, _puce(e.filtrePlanifiees));
    await _toucher(tester, pageSuivante);
    expect(trancheMontree(tester), '21-25 sur 25');
    await _toucher(tester, find.byType(MenuActions).first);
    await tester.tap(find.text(e.actionEnregistrerResultat));
    await tester.pumpAndSettle();
    await tester.tap(find.text(e.resultatReussi).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionPrincipale, e.resultatEnvoyer));
    await tester.pumpAndSettle();
    expect(trancheMontree(tester), '21-24 sur 24');
    expect(find.text('Personne 21'), findsNothing);
    expect(find.text('Personne 22'), findsOneWidget);
    expect(_comptes(tester)[e.filtrePlanifiees], 24);
    expect(_comptes(tester)[e.filtreRealisees], 16);
  });

  for (final bool annulee in <bool>[false, true]) {
    testWidgets(
      '${annulee ? 'annulee' : 'resultat enregistre'}, mais la '
      'relecture rate : la ligne le dit, sans geste, et les nombres suivent',
      (WidgetTester tester) async {
        final _Service service = await _monter(tester);
        expect(find.byType(MenuActions), findsNWidgets(20));
        await _toucher(tester, find.byType(MenuActions).first);
        await tester.tap(
          find.text(annulee ? e.actionAnnuler : e.actionEnregistrerResultat),
        );
        await tester.pumpAndSettle();
        service.panne = StateError('panne');
        if (annulee) {
          await _toucher(
            tester,
            find.text(MotifsProposes.annulationEvaluation().first),
          );
          await _toucher(
            tester,
            find.widgetWithText(ActionPrincipale, e.annulerEnvoyer),
          );
        } else {
          await tester.tap(find.text(e.resultatReussi).last);
          await tester.pumpAndSettle();
          await _toucher(
            tester,
            find.widgetWithText(ActionPrincipale, e.resultatEnvoyer),
          );
        }
        expect(find.byType(MenuActions), findsNWidgets(19));
        expect(
          find.text(annulee ? e.statutAnnulee : e.statutRealisee),
          findsOneWidget,
        );
        expect(
          find.text(e.resultatReussi),
          annulee ? findsNothing : findsOneWidget,
        );
        expect(_comptes(tester), <String, int?>{
          e.filtreToutes: 45,
          e.filtrePlanifiees: 24,
          e.filtreRealisees: annulee ? 15 : 16,
          e.filtreAnnulees: annulee ? 6 : 5,
          e.filtreCertifications: 3,
        });
      },
    );
  }

  // Images du 25/12/2026 : le menu elargissait sa seule ligne, et les colonnes
  // des lignes sans menu tombaient a cote ; au telephone, il ouvrait une ligne
  // vide sous chaque evaluation.
  for (final TextDirection sens in TextDirection.values) {
    testWidgets(
      'les colonnes restent droites, avec et sans menu ; au telephone '
      'le menu est sur la ligne du nom, ${sens.name}',
      (WidgetTester tester) async {
        final List<EvaluationAdmin> deux = <EvaluationAdmin>[
          _evaluation(1, StatutEvaluation.planifiee),
          _evaluation(2, StatutEvaluation.realisee),
        ];
        await _monter(tester, toutes: deux, sens: sens);
        for (final String colonne in <String>[
          'Lecture',
          t.admin.evaluations.typePeriodique,
          '12/10/2026',
        ]) {
          expect(find.text(colonne), findsNWidgets(2));
          expect(
            tester.getRect(find.text(colonne).at(0)).left,
            tester.getRect(find.text(colonne).at(1)).left,
            reason: colonne,
          );
        }
        expect(find.byType(MenuActions), findsOneWidget);

        await _monter(
          tester,
          toutes: deux,
          sens: sens,
          vue: const Size(390, 900),
        );
        final Offset menu = tester.getCenter(find.byType(MenuActions));
        expect(
          (menu.dy - tester.getCenter(find.text('Personne 1')).dy).abs(),
          lessThan(4),
        );
        expect(
          menu.dx,
          sens == TextDirection.ltr ? greaterThan(300) : lessThan(90),
        );
      },
    );
  }

  test('un resultat ne change que les nombres d une page ou l evaluation etait '
      'encore a venir : ailleurs, le serveur la compte deja', () {
    final EvaluationAdmin faite = _evaluation(1, StatutEvaluation.realisee);
    PageEvaluations page([String? curseur]) =>
        pageEvaluationsDe(_liste(), VueEvaluations.toutes, curseur: curseur);
    final PageEvaluations apres = page().apresGeste(faite);
    expect(apres.comptes[VueEvaluations.planifiees], 24);
    expect(apres.comptes[VueEvaluations.realisees], 16);
    // On a tourne la page, ou elle a ete relue, avant la reponse.
    for (final PageEvaluations autre in <PageEvaluations>[page('20'), apres]) {
      expect(autre.apresGeste(faite).comptes, autre.comptes);
    }
  });

  testWidgets('aucune evaluation, et aucune dans cette vue : deux phrases', (
    WidgetTester tester,
  ) async {
    await _monter(tester, toutes: <EvaluationAdmin>[]);
    expect(find.text(e.aucune), findsOneWidget);
    expect(piedDeListe, findsNothing);
    await _toucher(tester, _puce(e.filtreAnnulees));
    expect(find.text(e.aucuneAvecCeFiltre), findsOneWidget);
    expect(find.text(e.aucune), findsNothing);
  });

  for (final Size vue in const <Size>[Size(320, 640), Size(1440, 900)]) {
    for (final double echelle in const <double>[1, 2]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${vue.width.toInt()} texte x${echelle.toInt()} '
            '${sens.name} : une seule barre, chaque ligne et la vue retenue se '
            'voient', (WidgetTester tester) async {
          await _monter(tester, vue: vue, echelle: echelle, sens: sens);
          expect(tester.takeException(), isNull);
          // La page defile entiere, jamais une liste dans un cadre.
          expect(
            tester
                .stateList<ScrollableState>(find.byType(Scrollable))
                .where(
                  (ScrollableState s) =>
                      axisDirectionToAxis(s.axisDirection) == Axis.vertical &&
                      s.position.maxScrollExtent > 0,
                ),
            hasLength(1),
          );
          await _toucher(tester, pageSuivante);
          await _toucher(tester, pageSuivante);
          await tester.ensureVisible(find.text('Personne 45'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await _toucher(tester, _puce(e.filtreAnnulees));
          final Rect puce = tester.getRect(_puce(e.filtreAnnulees));
          expect(puce.left, greaterThanOrEqualTo(0));
          expect(puce.right, lessThanOrEqualTo(vue.width));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
