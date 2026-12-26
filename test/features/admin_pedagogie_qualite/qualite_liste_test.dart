// La page Qualite : une page a la fois, la plus recente d'abord, et les nombres
// du serveur (directeur, 25/12/2026 : « parce que tu n'ajoutes pas la
// pagination […] c'est presque partout »). Le vrai ecran, en LTR et en RTL.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart'
    show indicateursProvider;
import 'package:rewayah_academy/core/admin/service_qualite.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_pedagogie_qualite/qualite_page.dart';

import '../../support/harnais.dart' show FauxServiceReseau, coucheAvisDeTest;
import '../../support/listes_par_pages.dart';
import '../../support/relecture_ratee.dart' show epuiserLesRelances;
import '../../support/sens_et_echelle.dart';

AnomalieQualite _anomalie(
  String id, {
  TypeAnomalieQualite type = TypeAnomalieQualite.rapportManquant,
  StatutControleQualite statut = StatutControleQualite.ouvert,
  String prenom = 'Amina',
}) => AnomalieQualite(
  type: type,
  refId: id,
  studentId: type == TypeAnomalieQualite.rapportManquant ? null : 's-$id',
  studentPrenom: type == TypeAnomalieQualite.rapportManquant ? null : prenom,
  studentNom: null,
  teacherId: 't1',
  teacherPrenom: prenom,
  teacherNom: null,
  depuis: DateTime(2026, 9, 20),
  controleStatut: statut,
  controleNote: null,
);

/// 45 seances sans point, un blocage, et une evaluation deja traitee, dans
/// l'ordre du serveur.
List<AnomalieQualite> _liste() => <AnomalieQualite>[
  for (int i = 1; i <= 45; i++) _anomalie('r$i', prenom: 'Personne $i'),
  _anomalie('b1', type: TypeAnomalieQualite.blocageSansSuivi, prenom: 'Bilal'),
  _anomalie(
    'e1',
    type: TypeAnomalieQualite.evaluationEnRetard,
    statut: StatutControleQualite.traite,
    prenom: 'Evelyne',
  ),
];

/// Le serveur ecrit le geste, puis sa reponse se perd ; [reponse] la tient.
class _ReponsePerdue extends FauxServiceQualite {
  _ReponsePerdue(super.anomalies);

  Completer<void>? reponse;

  @override
  Future<void> traiter({
    required TypeAnomalieQualite type,
    required String refId,
    String? note,
  }) async {
    await super.traiter(type: type, refId: refId, note: note);
    await reponse?.future;
    throw TimeoutException('reponse perdue');
  }
}

Future<FauxServiceQualite> _monter(
  WidgetTester tester, {
  FauxServiceQualite? service,
  Size vue = const Size(1440, 900),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
  void Function()? surIndicateurs,
  bool avis = false,
}) async {
  tester.view.physicalSize = vue;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FauxServiceQualite faux = service ?? FauxServiceQualite(_liste());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        serviceQualiteProvider.overrideWithValue(faux),
        if (surIndicateurs != null)
          indicateursProvider.overrideWith((Ref _) async {
            surIndicateurs();
            throw StateError('sans importance ici');
          }),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: AppLocale.fr.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: avis
              ? coucheAvisDeTest
              : sensEtEchelle(direction: sens, echelle: echelle),
          home: surIndicateurs == null
              ? const QualitePage()
              : Consumer(
                  builder: (BuildContext _, WidgetRef ref, Widget? page) {
                    ref.watch(indicateursProvider);
                    return page!;
                  },
                  child: const QualitePage(),
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return faux;
}

/// Les nombres ecrits sur les trois vues.
Map<String, int?> _comptes(WidgetTester tester) => <String, int?>{
  for (final FilterPill f in tester.widgetList<FilterPill>(
    find.byType(FilterPill),
  ))
    if (<String>[
      t.admin.qualite.filtreToutes,
      t.admin.qualite.filtreOuvertes,
      t.admin.qualite.filtreTraitees,
    ].contains(f.libelle))
      f.libelle: f.compteur,
};

Future<void> _voir(WidgetTester tester, String vue) async {
  final Finder puce = find.byWidgetPredicate(
    (Widget w) => w is FilterPill && w.libelle == vue,
  );
  await tester.ensureVisible(puce);
  await tester.tap(puce);
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  // A 390, en francais, « Ouvertes » se cachait sous « Plus, 1 ».
  for (final (double largeur, double echelle) in <(double, double)>[
    (390, 1),
    (320, 2),
  ]) {
    testWidgets('la vue retenue se voit, a ${largeur.toInt()} px, texte a '
        '${(echelle * 100).toInt()} %', (WidgetTester tester) async {
      await _monter(tester, vue: Size(largeur, 844), echelle: echelle);
      for (final String vue in <String>[
        t.admin.qualite.filtreOuvertes,
        t.admin.qualite.filtreTraitees,
        t.admin.qualite.filtreToutes,
      ]) {
        await _voir(tester, vue);
        final Rect puce = tester.getRect(
          find.byWidgetPredicate(
            (Widget w) => w is FilterPill && w.libelle == vue && w.retenue,
          ),
        );
        expect(puce.left, greaterThanOrEqualTo(0), reason: vue);
        expect(puce.right, lessThanOrEqualTo(largeur), reason: vue);
      }
      expect(find.textContaining(t.commun.filtres.plus), findsNothing);
    });
  }

  group('une page a la fois', () {
    testWidgets('« Ouvertes » montre vingt lignes et le nombre du serveur', (
      WidgetTester tester,
    ) async {
      final FauxServiceQualite service = await _monter(tester);
      expect(service.lues, <(VueQualite, String?)>[
        (VueQualite.ouvertes, null),
      ]);
      expect(trancheMontree(tester), '1-20 sur 46');
      expect(_comptes(tester), <String, int?>{
        t.admin.qualite.filtreToutes: 47,
        t.admin.qualite.filtreOuvertes: 46,
        t.admin.qualite.filtreTraitees: 1,
      });
      // L'ordre du serveur, la premiere ligne en tete.
      expect(find.text('Personne 1'), findsOneWidget);
      expect(find.text('Personne 21'), findsNothing);
      expect(find.text(t.admin.qualite.groupeRapportManquant), findsOneWidget);
      expect(find.text(t.admin.qualite.groupeBlocageSansSuivi), findsNothing);
    });

    testWidgets('les fleches menent jusqu a la derniere ligne', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await _toucher(tester, pageSuivante);
      expect(trancheMontree(tester), '21-40 sur 46');
      expect(find.text('Personne 21'), findsOneWidget);
      await _toucher(tester, pageSuivante);
      expect(trancheMontree(tester), '41-46 sur 46');
      // Deux groupes sur la meme page, chacun sous son titre.
      expect(find.text('Personne 45'), findsOneWidget);
      expect(find.text(t.admin.qualite.groupeBlocageSansSuivi), findsOneWidget);
      expect(find.text('Bilal'), findsOneWidget);
      expect(pageSuivante, findsNothing);
      await _toucher(tester, pagePrecedente);
      expect(trancheMontree(tester), '21-40 sur 46');
    });

    testWidgets('changer de vue repart de sa premiere page', (
      WidgetTester tester,
    ) async {
      final FauxServiceQualite service = await _monter(tester);
      await _toucher(tester, pageSuivante);
      await _voir(tester, t.admin.qualite.filtreToutes);
      expect(service.lues.last, (VueQualite.toutes, null));
      expect(trancheMontree(tester), '1-20 sur 47');
      await _voir(tester, t.admin.qualite.filtreTraitees);
      expect(find.text('Evelyne'), findsOneWidget);
      expect(find.text(t.admin.qualite.statutTraite), findsOneWidget);
      // Rien ne se traite deux fois.
      expect(find.byType(MenuActions), findsNothing);
    });
  });

  testWidgets(
    'les colonnes restent droites, avec et sans menu ; au telephone le '
    'menu est sur la ligne du nom',
    (WidgetTester tester) async {
      FauxServiceQualite deux() => FauxServiceQualite(<AnomalieQualite>[
        _anomalie('r1', prenom: 'Personne 1'),
        _anomalie(
          'r2',
          prenom: 'Personne 2',
          statut: StatutControleQualite.traite,
        ),
      ]);
      await _monter(tester, service: deux());
      await _voir(tester, t.admin.qualite.filtreToutes);
      // « Depuis » : la meme date pour les deux lignes, la meme colonne.
      double debut(String personne) => tester
          .getRect(
            find.descendant(
              of: find
                  .ancestor(of: find.text(personne), matching: find.byType(Row))
                  .first,
              matching: find.textContaining(RegExp('jours')),
            ),
          )
          .left;
      expect(debut('Personne 1'), debut('Personne 2'));
      expect(find.byType(MenuActions), findsOneWidget);

      await _monter(tester, service: deux(), vue: const Size(390, 900));
      await _voir(tester, t.admin.qualite.filtreToutes);
      final Offset menu = tester.getCenter(find.byType(MenuActions));
      expect(
        (menu.dy - tester.getCenter(find.text('Personne 1')).dy).abs(),
        lessThan(4),
      );
      expect(menu.dx, greaterThan(300));
    },
  );

  testWidgets('« Marquer traité » : la ligne part, les nombres suivent, le '
      'tableau de bord se relit', (WidgetTester tester) async {
    int lectures = 0;
    final FauxServiceQualite service = await _monter(
      tester,
      surIndicateurs: () => lectures++,
    );
    expect(lectures, 1);
    await _toucher(tester, find.byType(MenuActions).first);
    await tester.tap(find.text(t.admin.qualite.actionTraiter));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Vu avec elle');
    await tester.tap(
      find.widgetWithText(ActionPrincipale, t.admin.qualite.traiterEnvoyer),
    );
    await tester.pumpAndSettle();

    expect(find.text('Personne 1'), findsNothing);
    expect(find.text('Personne 21'), findsOneWidget);
    expect(trancheMontree(tester), '1-20 sur 45');
    expect(_comptes(tester)[t.admin.qualite.filtreTraitees], 2);
    expect(service.anomalies.first.controleNote, 'Vu avec elle');
    expect(lectures, 2);
  });

  test('« Marquer traité » ne change que les nombres d une page ou la ligne '
      'etait encore ouverte : ailleurs, le serveur la compte deja', () async {
    final FauxServiceQualite service = FauxServiceQualite(_liste());
    final AnomalieQualite ligne = _anomalie('r1');
    final PageQualite une = await service.page(VueQualite.toutes);
    final PageQualite apres = une.apresTraitement(ligne);
    expect(une.comptes[VueQualite.ouvertes], 46);
    expect(apres.comptes[VueQualite.ouvertes], 45);
    expect(apres.comptes[VueQualite.traitees], 2);
    // On a tourne la page, ou elle a ete relue, avant la reponse.
    for (final PageQualite autre in <PageQualite>[
      await service.page(VueQualite.toutes, curseur: une.suivant),
      apres,
    ]) {
      expect(autre.apresTraitement(ligne).comptes, autre.comptes);
    }
  });

  testWidgets('« Marquer traité », mais la relecture rate : la ligne dit '
      '« Traitée », sans geste, et les nombres suivent', (
    WidgetTester tester,
  ) async {
    final FauxServiceQualite service = await _monter(tester);
    expect(find.byType(MenuActions), findsNWidgets(20));
    await _toucher(tester, find.byType(MenuActions).first);
    await tester.tap(find.text(t.admin.qualite.actionTraiter));
    await tester.pumpAndSettle();
    service.erreur = TimeoutException('panne');
    await tester.tap(
      find.widgetWithText(ActionPrincipale, t.admin.qualite.traiterEnvoyer),
    );
    await tester.pumpAndSettle();
    expect(find.text('Personne 1'), findsOneWidget);
    expect(find.text(t.admin.qualite.statutTraite), findsOneWidget);
    expect(find.text(t.admin.qualite.statutOuvert), findsNWidgets(19));
    expect(find.byType(MenuActions), findsNWidgets(19));
    expect(_comptes(tester), <String, int?>{
      t.admin.qualite.filtreToutes: 47,
      t.admin.qualite.filtreOuvertes: 45,
      t.admin.qualite.filtreTraitees: 2,
    });
  });

  testWidgets('« Marquer traité » dont la reponse se perd : la phrase invite a '
      'verifier, la liste et le tableau de bord sont relus', (
    WidgetTester tester,
  ) async {
    int lectures = 0;
    final _ReponsePerdue service = _ReponsePerdue(_liste());
    await _monter(tester, service: service, surIndicateurs: () => lectures++);
    final Finder envoyer = find.widgetWithText(
      ActionPrincipale,
      t.admin.qualite.traiterEnvoyer,
    );
    Future<void> ouvrir() async {
      await _toucher(tester, find.byType(MenuActions).first);
      await tester.tap(find.text(t.admin.qualite.actionTraiter));
      await tester.pumpAndSettle();
    }

    await ouvrir();
    await tester.tap(envoyer);
    await tester.pumpAndSettle();
    expect(find.text(t.admin.qualite.traiterErreur), findsOneWidget);
    expect(_comptes(tester)[t.admin.qualite.filtreOuvertes], 45);
    expect(lectures, 2);
    Navigator.of(tester.element(envoyer)).pop();
    await tester.pumpAndSettle();
    expect(find.text('Personne 1'), findsNothing);

    // La feuille fermee avant la reponse.
    service.reponse = Completer<void>();
    await ouvrir();
    await tester.tap(envoyer);
    await tester.pump();
    Navigator.of(tester.element(envoyer)).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(envoyer, findsNothing);
    service.reponse!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_comptes(tester)[t.admin.qualite.filtreOuvertes], 44);
  });

  testWidgets('« Marquer traité » sans reponse, et la liste ne se relit plus : '
      'elle dit l heure ou elle a ete lue', (WidgetTester tester) async {
    final _ReponsePerdue service = _ReponsePerdue(_liste());
    await _monter(tester, service: service, avis: true);
    await _toucher(tester, find.byType(MenuActions).first);
    await tester.tap(find.text(t.admin.qualite.actionTraiter));
    await tester.pumpAndSettle();
    expect(find.byKey(LectureAncienne.cle), findsNothing);
    service.erreur = TimeoutException('panne');
    await tester.tap(
      find.widgetWithText(ActionPrincipale, t.admin.qualite.traiterEnvoyer),
    );
    await tester.pumpAndSettle();
    await epuiserLesRelances(tester);
    expect(find.text(t.admin.qualite.traiterErreur), findsOneWidget);
    expect(find.byKey(LectureAncienne.cle), findsOneWidget);
  });

  group('les vues vides', () {
    testWidgets('rien d ouvert : tout va bien ; rien de traite : le dit', (
      WidgetTester tester,
    ) async {
      await _monter(tester, service: FauxServiceQualite(<AnomalieQualite>[]));
      expect(find.text(t.admin.qualite.aucune), findsOneWidget);
      expect(piedDeListe, findsNothing);
      await _voir(tester, t.admin.qualite.filtreTraitees);
      expect(find.text(t.admin.qualite.aucuneTraitee), findsOneWidget);
      expect(find.text(t.admin.qualite.aucune), findsNothing);
    });
  });

  for (final Size vue in const <Size>[Size(320, 640), Size(1440, 900)]) {
    for (final double echelle in const <double>[1, 2]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${vue.width.toInt()} texte x${echelle.toInt()} '
            '${sens.name} : une seule barre, chaque ligne se voit', (
          WidgetTester tester,
        ) async {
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
          await tester.ensureVisible(find.text('Bilal'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await _voir(tester, t.admin.qualite.filtreToutes);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
