// COURS-INDIVIDUEL (directeur, 22/12/2026) : le cours individuel se cree
// depuis la feuille des classes, son prix se lit et se change sur la page de
// sa classe, et le prix de depart se regle dans les Regles.
//
// Avec CAPTURE_DIR, les memes parcours ecrivent leurs images (390 et 1440,
// francais et arabe) pour `docs/current/captures/E2E/cours-individuel/`.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_comptes.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/cours_individuel_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_cours_individuel.dart';
import 'package:rewayah_academy/core/capacites/port_creation_classe.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/heures_classe.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/core/widgets/selecteur_motif.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_page.dart';
import 'package:rewayah_academy/features/admin_groupes/cours_individuel_classe.dart';
import 'package:rewayah_academy/features/admin_groupes/dossier_classe_sections.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_classes.dart';
import '../../support/gestion_eleves/faux_dossier_classe.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/harnais.dart';
import '../../support/routes_classes_admin.dart';
import '../support_form_l2.dart';

const Montant _prix79 = Montant(7900, 'USD');
const String _id = 'cours-1';

/// Le serveur des cours individuels, en memoire.
class _FauxCours implements PortCoursIndividuel {
  _FauxCours({this.absent = false, this.echec});

  /// Un serveur d'avant la migration.
  final bool absent;

  /// Leve au changement de prix.
  final Exception? echec;

  CoursIndividuel cours = CoursIndividuel(
    prix: _prix79,
    effetLe: DateTime(2027),
    enseignantHeure: const Montant(820, 'USD'),
  );

  final List<({Montant prix, List<Creneau> creneaux, List<int?> durees})>
  crees = <({Montant prix, List<Creneau> creneaux, List<int?> durees})>[];

  @override
  Future<DepartCoursIndividuel> depart() async => absent
      ? throw const CapaciteIndisponible(dependanceIndividuel)
      : const DepartCoursIndividuel(
          prix: _prix79,
          dureeMinutes: 30,
          seancesParSemaine: 2,
        );

  @override
  Future<CoursIndividuel?> lire(String classeId) async => absent ? null : cours;

  @override
  Future<CoursIndividuel> fixerPrix(String classeId, Montant prix) async {
    if (echec case final Exception e) throw e;
    return cours = CoursIndividuel(
      prix: cours.prix,
      effetLe: cours.effetLe,
      enseignantHeure: cours.enseignantHeure,
      suivant: (prix: prix, des: cours.effetLe),
    );
  }

  @override
  Future<String> creer({
    required String? teacherId,
    required TypePublicGroupe type,
    required GenreClasse genre,
    required List<Creneau> creneaux,
    required List<int?> durees,
    required Montant prix,
  }) async {
    crees.add((prix: prix, creneaux: creneaux, durees: durees));
    return _id;
  }
}

class _Config implements ServiceConfiguration {
  final Map<String, Object?> ecrits = <String, Object?>{};

  static const Map<String, Object?> _valeurs = <String, Object?>{
    clePaiementMoisMax: 1,
    cleIndividuelPrix: 7900,
    cleDeviseReference: 'USD',
  };

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles) ValeurConfig(cle: c, valeur: _valeurs[c]),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async => ecrits[cle] = valeur;
}

void _vue(WidgetTester tester, Size taille) {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _presser(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> _heure(WidgetTester tester, String champ, int heure) async {
  await _presser(tester, _cle(champ));
  await _presser(
    tester,
    find
        .text(
          t.admin.groupes.formulaire.heureValeur(
            heure: heureClasseDeuxChiffres(heure),
          ),
        )
        .last,
  );
}

Future<void> _ouvrirCreation(
  WidgetTester tester,
  _FauxCours cours,
  FauxCreationClasse creation, {
  Size taille = const Size(1440, 1600),
}) async {
  _vue(tester, taille);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesFormL2(comptes: FauxComptesFormL2(comptesFormL2)),
        portEnseignantsClasseProvider.overrideWithValue(
          FauxEnseignantsClasse(const <EnseignantPropose>[]),
        ),
        portCreationClasseProvider.overrideWithValue(creation),
        portCoursIndividuelProvider.overrideWithValue(cours),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      ],
      child: TranslationProvider(
        child: Builder(
          builder: (BuildContext context) => MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: TranslationProvider.of(context).flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const ClassesPage(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _presser(tester, find.byKey(ClassesPage.cleCreer));
}

Future<void> _ouvrirClasse(
  WidgetTester tester,
  _FauxCours cours, {
  int capacite = 1,
  Size taille = const Size(1440, 1600),
  TextDirection? direction,
}) async {
  _vue(tester, taille);
  final Map<String, Object?> dossier = dossierJson(
    id: _id,
    libelle: 'Classe Ar-Rahma',
    phase: 'active',
    enseignant: const <String, Object?>{
      'id': 'ens-1',
      'prenom': 'Yusuf',
      'nom': 'Exemple',
    },
    capacite: capacite,
  );
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.adminOperationsGroupePour(_id),
      routes: routesClassesAdmin(),
      direction: direction,
      surcharges: <Override>[
        serviceComptesProvider.overrideWithValue(
          FauxComptesFormL2(comptesFormL2),
        ),
        portPlacementProvider.overrideWithValue(FauxPlacement()),
        portClassesDepuisGroupes(),
        serviceGroupesProvider.overrideWithValue(FauxGroupesFormL2()),
        portDossierClasseProvider.overrideWithValue(
          FauxDossierClasse(<String, Map<String, Object?>>{_id: dossier}),
        ),
        horlogeFormulairesProvider.overrideWithValue(() => aujourdhuiFormL2),
        capacitesDirectionProvider.overrideWith(
          (Ref _) => FauxCapacites.toutes().lire(),
        ),
        portCoursIndividuelProvider.overrideWithValue(cours),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final i = t.admin.groupes.individuel;

  group('adaptateur', () {
    late List<(String, Map<String, dynamic>?)> appels;
    CoursIndividuelSupabase port(Object? Function(String) rendre) {
      appels = <(String, Map<String, dynamic>?)>[];
      return CoursIndividuelSupabase.avecAppel((
        String f,
        Map<String, dynamic>? p,
      ) async {
        appels.add((f, p));
        return rendre(f);
      });
    }

    test(
      'valeurs de depart, cours, prix a venir et part de l\'enseignant',
      () async {
        final DepartCoursIndividuel depart = await port(
          (_) => <String, Object?>{
            'devise': 'USD',
            'prix_mineur': 7900,
            'duree_minutes': 30,
            'seances_par_semaine': 2,
          },
        ).depart();
        expect(depart.prix, _prix79);
        expect(appels.single.$2, <String, Object?>{'p_classe': null});

        final CoursIndividuel? cours = await port(
          (_) => <String, Object?>{
            'devise': 'USD',
            'prix_mineur': 7900,
            'prix_suivant_mineur': 8900,
            'prix_suivant_le': '2027-01-01',
            'effet_le': '2027-01-01',
            'enseignant_heure_mineur': 820,
          },
        ).lire(_id);
        expect(cours!.enseignantHeure, const Montant(820, 'USD'));
        expect(cours.suivant!.prix, const Montant(8900, 'USD'));
        expect(cours.suivant!.des, DateTime(2027));

        expect(await port((_) => null).lire(_id), isNull);
      },
    );

    test('la creation envoie les creneaux, leur duree et le prix', () async {
      await port((_) => _id).creer(
        teacherId: null,
        type: TypePublicGroupe.adulte,
        genre: GenreClasse.femmes,
        creneaux: const <Creneau>[
          Creneau(jour: 1, heure: 18, minute: 30, fuseau: 'Asia/Riyadh'),
          Creneau(jour: 4, heure: 18, fuseau: 'Asia/Riyadh'),
        ],
        durees: <int?>[30, 30],
        prix: _prix79,
      );
      expect(appels.single.$1, 'creer_cours_individuel');
      expect(appels.single.$2!['p_prix_mineur'], 7900);
      expect(appels.single.$2!['p_timezone_iana'], 'Asia/Riyadh');
      expect(appels.single.$2!['p_creneaux'], <Map<String, int>>[
        <String, int>{'jour': 1, 'heure': 18, 'minute': 30, 'duree': 30},
        <String, int>{'jour': 4, 'heure': 18, 'duree': 30},
      ]);
    });

    test(
      'un refus du prix et un serveur sans cette fonction se distinguent',
      () {
        expect(
          port(
            (_) => throw const PostgrestException(
              message: 'PrixInvalide',
              code: '22023',
            ),
          ).fixerPrix(_id, _prix79),
          throwsA(isA<PrixCoursRefuse>()),
        );
        expect(
          port(
            (_) =>
                throw const PostgrestException(message: 'x', code: 'PGRST202'),
          ).depart(),
          throwsA(isA<CapaciteIndisponible>()),
        );
      },
    );
  });

  group('creation', () {
    testWidgets('un cours individuel : deux creneaux de 30 minutes, aucune '
        'place a choisir, 79 dollars au depart, prix change avant l\'envoi', (
      WidgetTester tester,
    ) async {
      final _FauxCours cours = _FauxCours();
      final FauxCreationClasse creation = FauxCreationClasse();
      await _ouvrirCreation(tester, cours, creation);
      expect(find.text(t.admin.groupes.formulaire.titreSeuil), findsOneWidget);
      expect(find.byType(ChoixPrixCours), findsNothing);

      await _presser(tester, _cle('classe-format-individuel'));
      expect(find.text(t.admin.groupes.formulaire.titreSeuil), findsNothing);
      expect(find.byType(ChoixPrixCours), findsOneWidget);
      expect(_cle('classe-autre-2-retirer'), findsOneWidget);

      await _presser(tester, _cle('classe-genre-femmes'));
      await _presser(tester, _cle('classe-enseignant-sans'));
      await _presser(tester, _cle('classe-jour-1'));
      await _heure(tester, 'classe-heure', 18);
      await _presser(tester, _cle('classe-autre-2-jour-4'));
      await _heure(tester, 'classe-autre-2-heure', 18);
      await _presser(tester, find.byKey(SelecteurEntier.clePuce(89)));
      await _presser(tester, find.text(i.creer));

      expect(creation.creations, isEmpty);
      expect(cours.crees.single.prix, const Montant(8900, 'USD'));
      expect(cours.crees.single.durees, <int?>[30, 30]);
      expect(
        <int>[for (final Creneau c in cours.crees.single.creneaux) c.jour],
        <int>[1, 4],
      );
    });

    testWidgets('revenir a une classe de groupe rend la feuille d\'avant', (
      WidgetTester tester,
    ) async {
      await _ouvrirCreation(tester, _FauxCours(), FauxCreationClasse());
      await _presser(tester, _cle('classe-format-individuel'));
      await _presser(tester, _cle('classe-format-groupe'));
      expect(find.text(t.admin.groupes.formulaire.titreSeuil), findsOneWidget);
      expect(find.byType(ChoixPrixCours), findsNothing);
      expect(_cle('classe-autre-2-retirer'), findsNothing);
      expect(find.text(t.admin.groupes.creerEnvoyer), findsOneWidget);
    });

    testWidgets('serveur d\'avant la migration : aucun choix de format', (
      WidgetTester tester,
    ) async {
      await _ouvrirCreation(
        tester,
        _FauxCours(absent: true),
        FauxCreationClasse(),
      );
      expect(find.text(i.formatTitre), findsNothing);
      expect(find.text(t.admin.groupes.formulaire.titreSeuil), findsOneWidget);
    });
  });

  group('page de la classe', () {
    testWidgets('le prix, la part de l\'enseignant, puis le nouveau prix et '
        'son mois', (WidgetTester tester) async {
      await _ouvrirClasse(tester, _FauxCours());
      expect(find.text(i.nom), findsOneWidget);
      expect(find.textContaining('79'), findsWidgets);
      expect(find.textContaining('8,20'), findsOneWidget);

      await _presser(tester, find.byKey(PrixCoursIndividuel.cleChanger));
      await _presser(tester, find.text(i.enregistrer));
      expect(find.text(i.rienAChanger), findsOneWidget);
      await _presser(tester, find.byKey(SelecteurEntier.clePuce(99)));
      await _presser(tester, find.text(i.enregistrer));
      expect(find.text(i.enregistrer), findsNothing);
      expect(find.text(i.prixSuivant(mois: 'janvier')), findsOneWidget);
      expect(find.textContaining('99'), findsWidgets);
    });

    testWidgets('« Régler la classe » ne propose pas la capacite d\'un cours '
        'individuel', (WidgetTester tester) async {
      final r = t.admin.groupes.dossier.regler;
      await _ouvrirClasse(tester, _FauxCours());
      await _presser(tester, find.byType(MenuActions).last);
      await _presser(tester, find.text(r.action).last);
      expect(find.byKey(FeuilleReglerClasse.cleNom), findsOneWidget);
      expect(find.text(r.champCapacite), findsNothing);
    });

    testWidgets('un refus se dit et la feuille reste ouverte', (
      WidgetTester tester,
    ) async {
      await _ouvrirClasse(tester, _FauxCours(echec: const PrixCoursRefuse()));
      await _presser(tester, find.byKey(PrixCoursIndividuel.cleChanger));
      await _presser(tester, find.byKey(SelecteurEntier.clePuce(99)));
      await _presser(tester, find.text(i.enregistrer));
      expect(find.text(i.prixRefuse), findsOneWidget);
    });

    testWidgets('une classe de groupe ne montre aucun prix', (
      WidgetTester tester,
    ) async {
      await _ouvrirClasse(tester, _FauxCours(), capacite: 6);
      expect(find.byType(PrixCoursIndividuel), findsNothing);
    });
  });

  testWidgets('regles : le prix de depart se change en dollars entiers', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config();
    _vue(tester, const Size(1440, 1600));
    await tester.pumpWidget(
      hoteCapture(
        const ReglesPage(),
        surcharges: <Override>[
          serviceConfigurationProvider.overrideWithValue(config),
          peutReglerPolitiqueKycProvider.overrideWithValue(false),
        ],
      ),
    );
    await stabiliser(tester);
    final Finder ligne = _cle('regles-prix-individuel');
    await tester.ensureVisible(ligne);
    await stabiliser(tester);
    await tester.tap(ligne);
    await stabiliser(tester);
    await tester.tap(find.byTooltip(t.choix.augmenter).last);
    await stabiliser(tester);
    await tester.tap(find.text(t.admin.regles.envoyer).last);
    await stabiliser(tester);
    expect(config.ecrits, <String, Object?>{cleIndividuelPrix: 8000});
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String nom, Size taille, AppLocale langue)
        in const <(String, Size, AppLocale)>[
          ('390-fr', Size(390, 844), AppLocale.fr),
          ('1440-fr', Size(1440, 900), AppLocale.fr),
          ('390-ar', Size(390, 844), AppLocale.ar),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _ouvrirCreation(
          tester,
          _FauxCours(),
          FauxCreationClasse(),
          taille: taille,
        );
        await _presser(tester, _cle('classe-format-individuel'));
        await capturerVue(tester, 'creation-format-$nom');
        await tester.ensureVisible(find.byType(ChoixPrixCours));
        await tester.pumpAndSettle();
        await capturerVue(tester, 'creation-prix-$nom');

        await tester.pumpWidget(const SizedBox());
        await _ouvrirClasse(
          tester,
          _FauxCours(),
          taille: taille,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
        );
        await tester.runAsync(
          () => Scrollable.ensureVisible(
            tester.element(find.byKey(PrixCoursIndividuel.cleChanger)),
            alignment: 0.6,
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(tester, 'classe-$nom');
        await _presser(tester, find.byKey(PrixCoursIndividuel.cleChanger));
        await capturerVue(tester, 'changer-prix-$nom');
      });
    }
  });
}
