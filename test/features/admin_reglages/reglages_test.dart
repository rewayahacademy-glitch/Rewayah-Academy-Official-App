// Les reglages de la direction : un accueil court, dix rubriques, une seule
// ligne de reglage, et la meme valeur dans la page d'une classe.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/reglages/catalogue_reglages.dart';
import 'package:rewayah_academy/core/admin/reglages/exceptions_reglages.dart';
import 'package:rewayah_academy/core/admin/reglages/reglage.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_effectives.dart'
    show capacitesToutes;
import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/selecteur_motif.dart';
import 'package:rewayah_academy/features/admin_reglages/ligne_reglage.dart';
import 'package:rewayah_academy/features/admin_reglages/reglages_page.dart';
import 'package:rewayah_academy/features/admin_reglages/rubrique_reglages_page.dart';
import 'package:rewayah_academy/features/admin_reglages/section_reglages.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'jeu_reglages.dart';

class _FauxDossier implements PortDossierClasse {
  final List<int?> capacites = <int?>[];

  @override
  Future<ReponseGeste> reglerClasse(
    String classe,
    ChangementsClasse changements, {
    required String motif,
    required String cle,
  }) async {
    capacites.add(changements.capacite);
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Object? noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<GoRouter> _monter(
  WidgetTester tester, {
  String depart = Routes.adminConfiguration,
  Size taille = const Size(1280, 900),
  double echelle = 1,
  List<Override>? surcharges,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GoRouter routeur = routeurReglages(depart);
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    hoteReglages(
      routeur,
      surcharges: surcharges ?? surchargesReglages(),
      echelle: echelle,
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _ligne(String id) => find.byKey(LigneReglage.cleDe(id));
Finder _rubrique(RubriqueReglages r) => find.byKey(ReglagesPage.cleRubrique(r));
String _adresse(RubriqueReglages r) => Routes.reglagesRubrique(r.name);

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });

  group('catalogue', () {
    test(
      'chaque reglage a sa phrase et son effet, dans les trois langues',
      () async {
        for (final AppLocale l in AppLocale.values) {
          await LocaleSettings.setLocale(l);
          for (final Reglage r in catalogueReglages) {
            expect(r.titre, isNotEmpty, reason: '${r.id} $l');
            expect(r.effet, isNotEmpty, reason: '${r.id} $l');
            expect(r.titreGroupe, isNotEmpty, reason: '${r.id} $l');
          }
        }
        await LocaleSettings.setLocale(AppLocale.fr);
      },
    );

    test('aucun reglage deux fois, aucune cle qui ne doit pas se voir', () {
      final List<String> ids = <String>[
        for (final Reglage r in catalogueReglages) r.id,
      ];
      expect(ids.toSet(), hasLength(ids.length));
      final Set<String> cles = <String>{
        for (final Reglage r in catalogueReglages) r.cle,
      };
      expect(
        cles.intersection(const <String>{
          'feedback_empreinte_sel',
          'securite.turnstile_cle_site',
          'kyc_exception_super_admin',
          'paiement.afrique_ouverte',
          'controle.missions_par_semaine',
          'vitrine.placement_direct_famille',
          'devise_reference',
          'fuseau_academie',
          'max_concurrent_sessions_per_profile',
          'video_active_provider',
        }),
        isEmpty,
      );
    });

    test('ce qui touche a l argent se confirme', () {
      for (final Reglage r in catalogueReglages) {
        if (r.cle.startsWith('paie.') ||
            r.cle.startsWith('paiement.') ||
            r.genre == GenreReglage.montant) {
          expect(r.sensible, SensibiliteReglage.argent, reason: r.id);
        }
      }
    });

    test('aller et retour : ce qui est lu se reecrit a l identique', () {
      final Map<String, Object?> v = valeursFictives();
      for (final Reglage r in catalogueReglages) {
        final Object? lisible = r.lire(v[r.cle]);
        expect(lisible, isNotNull, reason: r.id);
        expect(r.lire(r.ecrire(lisible!, v[r.cle])), lisible, reason: r.id);
      }
      // L'autre jour de la paie n'est pas perdu.
      expect(
        reglageParId('paie.fenetre_versement#jourFin')!
            .ecrire(12, <String, dynamic>{'jourDebut': 2, 'jourFin': 10}),
        <String, Object?>{'jourDebut': 2, 'jourFin': 12},
      );
      expect(
        reglageParId('presence.seuil_retard_secondes')!.ecrire(6, 300),
        360,
      );
    });

    test('les bornes se tiennent', () {
      int? v(String id) => const <String, int>{
        'groupe.minimum_lancement': 3,
        'groupe.capacite_enfant': 5,
        'groupe.capacite_adulte': 6,
        'groupe.capacite_debutant': 4,
        'remplacement.avertissement_minutes': 3,
        'remplacement.debut_remplacant_minutes': 11,
      }[id];
      expect(reglageParId('groupe.minimum_lancement')!.bornes(v), (
        min: 1,
        max: 4,
      ));
      expect(reglageParId('groupe.capacite_enfant')!.bornes(v), (
        min: 3,
        max: 1000,
      ));
      expect(reglageParId('remplacement.perte_acces_minutes')!.bornes(v), (
        min: 4,
        max: 10,
      ));
    });

    test('valeurs proposees : celle en vigueur, rien hors des bornes', () {
      expect(valeursProposees(5, (min: 1, max: 6)), contains(5));
      for (final int n in valeursProposees(900, (min: 1, max: 1000))) {
        expect(n, inInclusiveRange(1, 1000));
      }
      expect(valeursProposees(3, (min: 1, max: 4)), <int>[1, 2, 3, 4]);
    });
  });

  group('accueil', () {
    testWidgets('une rubrique s ouvre, et l autre adresse reste', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await _toucher(tester, _rubrique(RubriqueReglages.absences));
      expect(find.byType(RubriqueReglagesPage), findsOneWidget);
      expect(_ligne('remplacement.avertissement_minutes'), findsOneWidget);
    });

    testWidgets('la recherche trouve avec des mots simples', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await tester.enterText(find.byKey(ReglagesPage.cleRecherche), 'retard');
      await tester.pumpAndSettle();
      expect(_ligne('presence.seuil_retard_secondes'), findsOneWidget);
      expect(_rubrique(RubriqueReglages.classes), findsNothing);
      await tester.enterText(find.byKey(ReglagesPage.cleRecherche), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text(t.admin.reglages.aucun), findsOneWidget);
    });
  });

  group('un reglage', () {
    testWidgets('avant, apres, puis enregistre', (WidgetTester tester) async {
      final FausseConfiguration c = FausseConfiguration();
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.classes),
        surcharges: surchargesReglages(configuration: c),
      );
      await _toucher(tester, _ligne('enseignant.classes_max'));
      expect(find.byKey(FeuilleReglage.cleEnvoyer), findsNothing);
      await _toucher(tester, find.byKey(SelecteurEntier.clePuce(8)));
      expect(find.text(t.admin.reglages.avant), findsOneWidget);
      expect(find.text(t.admin.reglages.apres), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleReglage.cleEnvoyer));
      expect(c.ecritures, <(String, Object)>[('enseignant.classes_max', 8)]);
      expect(find.byType(FeuilleReglage), findsNothing);
      // La ligne dit la nouvelle valeur.
      expect(
        find.descendant(
          of: _ligne('enseignant.classes_max'),
          matching: find.text(t.admin.reglages.unites.classes(n: 8)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('l argent se relit avant de s ecrire', (
      WidgetTester tester,
    ) async {
      final FausseConfiguration c = FausseConfiguration();
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.familles),
        surcharges: surchargesReglages(configuration: c),
      );
      await _toucher(tester, _ligne('paiement.premier_avant_cours'));
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('reglage-choix-false')),
      );
      await _toucher(tester, find.byKey(FeuilleReglage.cleEnvoyer));
      expect(c.ecritures, isEmpty);
      expect(find.text(t.admin.reglages.argent), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleReglage.cleConfirmer));
      expect(c.ecritures, <(String, Object)>[
        ('paiement.premier_avant_cours', false),
      ]);
    });

    testWidgets('qui et quand, et revenir a la valeur d avant', (
      WidgetTester tester,
    ) async {
      final FausseConfiguration c = FausseConfiguration();
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.classes),
        surcharges: surchargesReglages(
          configuration: c,
          historique: changementsFictifs,
        ),
      );
      await _toucher(tester, _ligne('groupe.capacite_enfant'));
      expect(find.textContaining('Personne Fictive'), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleReglage.cleRevenir));
      await _toucher(tester, find.byKey(FeuilleReglage.cleEnvoyer));
      expect(c.ecritures, <(String, Object)>[('groupe.capacite_enfant', 4)]);
    });

    testWidgets('un refus du serveur se dit, rien ne change', (
      WidgetTester tester,
    ) async {
      final FausseConfiguration c = FausseConfiguration()
        ..refus = const PostgrestException(message: 'bornes', code: '23514');
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.classes),
        surcharges: surchargesReglages(configuration: c),
      );
      await _toucher(tester, _ligne('enseignant.classes_max'));
      await _toucher(tester, find.byKey(SelecteurEntier.clePuce(8)));
      await _toucher(tester, find.byKey(FeuilleReglage.cleEnvoyer));
      expect(find.text(t.admin.reglages.refus), findsOneWidget);
      expect(find.byType(FeuilleReglage), findsOneWidget);
    });

    testWidgets('un reglage que le serveur ignore ne se montre pas', (
      WidgetTester tester,
    ) async {
      final FausseConfiguration c = FausseConfiguration();
      c.valeurs.remove('vitrine.cartes_max');
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.classes),
        surcharges: surchargesReglages(configuration: c),
      );
      expect(_ligne('vitrine.cartes_max'), findsNothing);
      expect(_ligne('groupe.capacite_enfant'), findsOneWidget);
    });

    testWidgets('lecture en panne : une phrase et Reessayer', (
      WidgetTester tester,
    ) async {
      final FausseConfiguration c = FausseConfiguration()..enPanne = true;
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.classes),
        surcharges: surchargesReglages(configuration: c),
      );
      expect(find.text(t.admin.reglages.erreur), findsOneWidget);
      c.enPanne = false;
      await _toucher(tester, find.text(t.commun.reessayer));
      expect(_ligne('groupe.capacite_enfant'), findsOneWidget);
    });
  });

  group('partout, sauf', () {
    test('les classes a part d un reglage', () {
      List<String> noms(String id, int? commune) => <String>[
        for (final ClasseReglee c in classesAPart(
          id,
          commune,
          classesFictives,
          debutants: 4,
        ))
          c.nom,
      ];
      expect(noms('groupe.capacite_enfant', 5), <String>['Al-Fajr']);
      expect(noms('groupe.capacite_adulte', 6), isEmpty);
      expect(noms('observation.max_visits_per_session', 2), <String>[
        'An-Nour',
      ]);
      expect(noms('grace_after_end_minutes', 5), isEmpty);
    });

    testWidgets('la ligne le dit, la feuille les ouvre', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: _adresse(RubriqueReglages.classes),
        surcharges: surchargesReglages(classes: classesFictives),
      );
      await _toucher(tester, find.text(t.admin.reglages.partoutSauf(n: 1)));
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('reglage-exception-g-1')),
      );
      expect(
        find.text('ailleurs ${Routes.adminOperationsGroupePour('g-1')}'),
        findsOneWidget,
      );
    });
  });

  group('dans la page d une classe', () {
    Future<_FauxDossier> monterClasse(
      WidgetTester tester, {
      int places = 6,
      CapacitesDirection? capacites,
    }) async {
      final _FauxDossier dossier = _FauxDossier();
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final GoRouter routeur = GoRouter(
        errorBuilder: (BuildContext _, GoRouterState e) =>
            Scaffold(body: Text('ailleurs ${e.uri}')),
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext _, GoRouterState _) => Scaffold(
              body: SingleChildScrollView(
                child: SectionReglagesClasse(
                  classeId: 'g-1',
                  type: TypePublicGroupe.enfant,
                  places: places,
                  onVisites: () {},
                  onChange: () {},
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(routeur.dispose);
      await tester.pumpWidget(
        hoteReglages(
          routeur,
          surcharges: <Override>[
            ...surchargesReglages(classes: classesFictives),
            portDossierClasseProvider.overrideWithValue(dossier),
            capacitesDirectionProvider.overrideWith(
              (_) async => capacites ?? capacitesToutes,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return dossier;
    }

    Finder ligne(String id) => find.byKey(SectionReglages.cleLigne(id));

    testWidgets('repliee ; ouverte, elle dit ce qui vaut ici', (
      WidgetTester tester,
    ) async {
      await monterClasse(tester);
      expect(ligne('groupe.capacite_enfant'), findsNothing);
      await _toucher(tester, find.byKey(SectionReglages.cleOuvrir));
      expect(
        find.descendant(
          of: ligne('groupe.capacite_enfant'),
          matching: find.text(t.admin.reglages.classeSeulement),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ligne('seance.duree_minutes_enfant'),
          matching: find.text(t.admin.reglages.commePartout),
        ),
        findsOneWidget,
      );
      // Rien d'une classe d'adultes, ni d'un cours individuel.
      expect(ligne('groupe.capacite_adulte'), findsNothing);
      expect(ligne('individuel.duree_minutes'), findsNothing);
    });

    testWidgets('revenir a comme partout ecrit la valeur commune', (
      WidgetTester tester,
    ) async {
      final _FauxDossier dossier = await monterClasse(tester);
      await _toucher(tester, find.byKey(SectionReglages.cleOuvrir));
      await _toucher(tester, find.textContaining('comme partout').first);
      expect(dossier.capacites, <int>[5]);
    });

    testWidgets('sans exception possible : la page des reglages', (
      WidgetTester tester,
    ) async {
      await monterClasse(tester);
      await _toucher(tester, find.byKey(SectionReglages.cleOuvrir));
      await _toucher(
        tester,
        find.text(reglageParId('seance.duree_minutes_enfant')!.titre),
      );
      expect(
        find.text('ailleurs ${_adresse(RubriqueReglages.cours)}'),
        findsOneWidget,
      );
    });

    testWidgets('sans le droit de regler l academie : rien', (
      WidgetTester tester,
    ) async {
      await monterClasse(
        tester,
        capacites: CapacitesDirection(
          codes: <String>{CapaciteDirection.classesGerer.code},
        ),
      );
      expect(find.byKey(SectionReglages.cleOuvrir), findsNothing);
    });
  });

  testWidgets('derniers changements : qui, quoi, quand', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      depart: Routes.adminConfigurationChangements,
      surcharges: surchargesReglages(historique: changementsFictifs),
    );
    expect(find.textContaining('Personne Fictive'), findsOneWidget);
    expect(
      find.text(reglageParId('grace_after_end_minutes')!.titre),
      findsOneWidget,
    );
  });
}
