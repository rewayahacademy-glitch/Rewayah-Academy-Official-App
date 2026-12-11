// B2.2 bis (c), plan de nuit du pilote (24/10/2026) : l'ecran Classes de la
// direction ajoute un creneau a une Classe. Le serveur
// (`ajouter_creneau_classe_admin`) est prouve par
// supabase/tests/scenarios_seances_cloche_concierge.sql ; ici, l'ecran : le
// geste, le jour et l'heure envoyes, la phrase d'un refus, jamais le SQL.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/creneaux_classe.dart';
import 'package:rewayah_academy/core/capacites/port_creation_classe.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/affectation_refusee.dart';
import 'package:rewayah_academy/core/planning/heures_classe.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart'
    show FuseauVu;
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_groupes/duree_creneau.dart';
import 'package:rewayah_academy/features/admin_groupes/feuille_reglages_classe.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show FauxServiceReseau;
import '../support_form_l2.dart';

class _FauxCreneaux implements ServiceCreneauxClasse {
  final List<(String, int, int)> ajouts = <(String, int, int)>[];

  /// Le fuseau de l'heure saisie et celui de la Classe, pour chaque ajout et
  /// chaque deplacement (HORLOGE-ET-LIEU, correction B2).
  final List<(String?, String?)> fuseauxAjouts = <(String?, String?)>[];
  final List<(String?, String?)> fuseauxModifications = <(String?, String?)>[];
  Exception? echec;
  int rendu = 4;

  /// RESTES-CL R-08 : la minute de chaque creneau ajoute.
  final List<int> minutesAjoutees = <int>[];

  @override
  Future<int> ajouter({
    required String groupeId,
    required int jour,
    required int heure,
    int minute = 0,
    String? fuseau,
    String? fuseauClasse,
  }) async {
    if (echec case final Exception e) throw e;
    ajouts.add((groupeId, jour, heure));
    minutesAjoutees.add(minute);
    fuseauxAjouts.add((fuseau, fuseauClasse));
    return rendu;
  }

  /// D2 (29/10/2026) : les creneaux de la Classe et les gestes recus.
  List<CreneauClasse> creneaux = <CreneauClasse>[
    (jour: 2, heure: 18, minute: 0, duree: null),
  ];
  final List<(CreneauClasse, CreneauClasse, String)> modifications =
      <(CreneauClasse, CreneauClasse, String)>[];
  final List<(CreneauClasse, String)> retraits = <(CreneauClasse, String)>[];
  final List<(GenreClasse, String)> genres = <(GenreClasse, String)>[];

  @override
  Future<List<CreneauClasse>> lister(String groupeId) async => creneaux;

  @override
  Future<int> modifier({
    required String groupeId,
    required CreneauClasse ancien,
    required CreneauClasse nouveau,
    required String motif,
    String? fuseau,
    String? fuseauClasse,
  }) async {
    if (echec case final Exception e) throw e;
    modifications.add((ancien, nouveau, motif));
    fuseauxModifications.add((fuseau, fuseauClasse));
    return rendu;
  }

  @override
  Future<int> retirer({
    required String groupeId,
    required CreneauClasse creneau,
    required String motif,
  }) async {
    if (echec case final Exception e) throw e;
    retraits.add((creneau, motif));
    return rendu;
  }

  @override
  Future<void> reglerGenre({
    required String groupeId,
    required GenreClasse genre,
    required String motif,
  }) async {
    if (echec case final Exception e) throw e;
    genres.add((genre, motif));
  }
}

/// Le libelle attendu d'un creneau quand le serveur ne rend pas le fuseau (la
/// classe de ces fixtures est a Paris) : son heure et la ville de son fuseau.
String _lib(CreneauClasse c) => libelleCreneauClasse(
  c,
  fuseaux: const <String, FuseauVu?>{},
  fuseauClasse: 'Europe/Paris',
);

Widget _hote(_FauxCreneaux creneaux) => ProviderScope(
  overrides: <Override>[
    ...surchargesFormL2(comptes: FauxComptesFormL2(comptesFormL2)),
    portEnseignantsClasseProvider.overrideWithValue(
      FauxEnseignantsClasse(const []),
    ),
    portCreationClasseProvider.overrideWithValue(FauxCreationClasse()),
    serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    serviceCreneauxClasseProvider.overrideWithValue(creneaux),
  ],
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const ClassesPage(),
    ),
  ),
);

Future<void> _presser(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Future<void> _ouvrirFeuille(
  WidgetTester tester,
  _FauxCreneaux creneaux,
  Size taille,
) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_hote(creneaux));
  await tester.pumpAndSettle();
  await _ouvrirReglages(tester);
  await _presser(
    tester,
    find.byKey(const ValueKey<String>('reglages-ajouter-creneau')),
  );
}

/// D2 et D1 (29/10/2026) : « Creneaux et genre », depuis le menu de la Classe.
Future<void> _ouvrirReglages(WidgetTester tester) async {
  await _presser(tester, find.byType(MenuActions).first);
  await _presser(tester, find.text(t.admin.groupes.reglagesClasse.action).last);
}

Future<void> _monter(
  WidgetTester tester,
  _FauxCreneaux creneaux, [
  Size taille = const Size(1440, 1600),
]) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_hote(creneaux));
  await tester.pumpAndSettle();
  await _ouvrirReglages(tester);
}

/// Ouvre le menu d'un creneau de la liste, puis l'entree [libelle].
Future<void> _gesteCreneau(WidgetTester tester, String libelle) async {
  await _presser(
    tester,
    find
        .descendant(
          of: find.byType(FeuilleReglagesClasse),
          matching: find.byType(MenuActions),
        )
        .first,
  );
  await _presser(tester, find.text(libelle).last);
}

/// Saisit [texte] dans le champ d'heure de cle [cle] (RESTES-CL R-08 : l'heure
/// se tape, au quart d'heure).
Future<void> _saisir(WidgetTester tester, String cle, String texte) async {
  final Finder champ = find.descendant(
    of: find.byKey(ValueKey<String>(cle)),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(champ);
  await tester.enterText(champ, texte);
  await tester.pumpAndSettle();
}

Future<void> _choisir(
  WidgetTester tester,
  int jour,
  int heure, [
  int minute = 0,
]) async {
  await _presser(tester, find.byKey(ValueKey<String>('creneau-jour-$jour')));
  await _saisir(
    tester,
    'creneau-heure',
    '${heure.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
  );
}

void main() {
  final c = t.admin.groupes.creneau;

  /// F0 (29/11/2026) : les 24 heures, nuit comprise, dans chaque champ d'heure
  /// (RESTES-CL R-08 : le champ se tape ; 00:00 et 23:45 passent, 24:00 non).
  Future<void> peutChoisirNuit(WidgetTester tester, String cle) async {
    for (final String ok in <String>['00:00', '23:45']) {
      await _saisir(tester, cle, ok);
      expect(find.text(t.horairesMinutes.invalide), findsNothing, reason: ok);
    }
    await _saisir(tester, cle, '24:00');
    expect(find.text(t.horairesMinutes.invalide), findsOneWidget);
  }

  test('F0 : la plage va de 0 h a 23 h, dans l\'ordre, sans doublon', () {
    expect(heuresClasse.first, 0);
    expect(heuresClasse.last, 23);
    expect(heuresClasse, hasLength(24));
    expect(heuresClasse, orderedEquals(<int>[for (int h = 0; h < 24; h++) h]));
    expect(heureClasseDeuxChiffres(0), '00');
    expect(heureClasseDeuxChiffres(23), '23');
  });

  testWidgets('F0 : « Ajouter un creneau » propose 00:00 et 23:00', (
    WidgetTester tester,
  ) async {
    await _ouvrirFeuille(tester, _FauxCreneaux(), const Size(390, 1600));
    await peutChoisirNuit(tester, 'creneau-heure');
  });

  // R3 (F0) : le menu d'heure ouvert sur la nuit, a 390 et 1280. Saute sans
  // CAPTURE_DIR.
  group(
    'F0 capture : le menu d\'heure ouvert sur la nuit',
    skip: sautSansCapture,
    () {
      setUpAll(chargerPolicesDuDepot);
      setUp(masquerRubanDebug);
      for (final (String nom, Size taille) in <(String, Size)>[
        ('f0_menu_heure_390', const Size(390, 844)),
        ('f0_menu_heure_1280', const Size(1280, 900)),
      ]) {
        testWidgets(nom, (WidgetTester tester) async {
          await _ouvrirFeuille(tester, _FauxCreneaux(), taille);
          await _saisir(tester, 'creneau-heure', '23:30');
          await capturerVue(tester, nom);
        });
      }
    },
  );

  // R3 (RESTES-CL R-08, CAPTURE_DIR=docs/current/captures/E2E/RESTES-CL-HORAIRES) :
  // modifier l'horaire d'une classe existante, a la minute (18:00 -> 18:30),
  // et l'ajout d'un creneau a 20:45, a 390 et 1440.
  group(
    'RESTES-CL capture : l\'horaire d\'une classe a la minute',
    skip: sautSansCapture,
    () {
      setUpAll(chargerPolicesDuDepot);
      setUp(masquerRubanDebug);
      for (final (String nom, Size taille) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('1440', const Size(1440, 900)),
      ]) {
        testWidgets('modifier $nom', (WidgetTester tester) async {
          await _monter(tester, _FauxCreneaux(), taille);
          await capturerVue(tester, 'r08_1_creneaux_classe_fr_$nom');
          await _gesteCreneau(
            tester,
            t.admin.groupes.reglagesClasse.modifierCreneau,
          );
          await _saisir(tester, 'reglages-heure', '18:30');
          await capturerVue(tester, 'r08_2_modifier_18h30_fr_$nom');
        });
        testWidgets('ajouter $nom', (WidgetTester tester) async {
          await _ouvrirFeuille(tester, _FauxCreneaux(), taille);
          await _presser(
            tester,
            find.byKey(const ValueKey<String>('creneau-jour-4')),
          );
          await _saisir(tester, 'creneau-heure', '20:45');
          await capturerVue(tester, 'r08_3_ajouter_20h45_fr_$nom');
        });
      }
    },
  );

  testWidgets('F0 : « Modifier un creneau » propose 00:00 et 23:00', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _FauxCreneaux());
    await _gesteCreneau(tester, t.admin.groupes.reglagesClasse.modifierCreneau);
    await peutChoisirNuit(tester, 'reglages-heure');
  });

  testWidgets('RESTES-CL R-08 : un creneau a 20:45 part avec sa minute ; '
      'une minute hors du quart d\'heure ne part pas', (
    WidgetTester tester,
  ) async {
    final _FauxCreneaux creneaux = _FauxCreneaux();
    await _ouvrirFeuille(tester, creneaux, const Size(1440, 1600));
    await _presser(
      tester,
      find.byKey(const ValueKey<String>('creneau-jour-4')),
    );
    await _saisir(tester, 'creneau-heure', '20:20');
    expect(find.text(t.horairesMinutes.invalide), findsOneWidget);
    await _presser(tester, find.text(c.envoyer).last);
    expect(creneaux.ajouts, isEmpty);
    await _saisir(tester, 'creneau-heure', '20:45');
    await _presser(tester, find.text(c.envoyer).last);
    expect(creneaux.ajouts.single.$3, 20);
    expect(creneaux.minutesAjoutees.single, 45);
  });

  testWidgets('le menu de la Classe ouvre « Ajouter un créneau » : jour et '
      'heure partent au serveur, la feuille se ferme', (
    WidgetTester tester,
  ) async {
    final _FauxCreneaux creneaux = _FauxCreneaux();
    await _ouvrirFeuille(tester, creneaux, const Size(1440, 1600));
    expect(find.text(c.contexte), findsOneWidget);

    await _choisir(tester, 4, 18);
    await _presser(tester, find.text(c.envoyer).last);
    expect(creneaux.ajouts.single.$2, 4);
    expect(creneaux.ajouts.single.$3, 18);
    expect(find.text(c.contexte), findsNothing);
  });

  testWidgets(
    'sans jour ni heure : la phrase dit ce qui manque, rien ne part',
    (WidgetTester tester) async {
      final _FauxCreneaux creneaux = _FauxCreneaux();
      await _ouvrirFeuille(tester, creneaux, const Size(320, 900));
      await _presser(tester, find.text(c.envoyer).last);
      expect(
        find.text(t.admin.groupes.formulaire.manqueCreneau),
        findsOneWidget,
      );
      expect(creneaux.ajouts, isEmpty);
    },
  );

  testWidgets('le serveur avait deja ce creneau : la phrase le dit, la '
      'feuille reste ouverte', (WidgetTester tester) async {
    final _FauxCreneaux creneaux = _FauxCreneaux()..rendu = 0;
    await _ouvrirFeuille(tester, creneaux, const Size(1440, 1600));
    await _choisir(tester, 5, 10);
    await _presser(tester, find.text(c.envoyer).last);
    expect(find.text(c.dejaLa), findsOneWidget);
    expect(find.text(c.contexte), findsOneWidget);
  });

  testWidgets('refus du predicat (chevauchement) : sa phrase, jamais le SQL', (
    WidgetTester tester,
  ) async {
    final _FauxCreneaux creneaux = _FauxCreneaux()
      ..echec = const AffectationRefusee(
        MotifRefusAffectation.chevauchementSeance,
      );
    await _ouvrirFeuille(tester, creneaux, const Size(1440, 1600));
    await _choisir(tester, 3, 9);
    await _presser(tester, find.text(c.envoyer).last);
    expect(
      find.text(t.admin.groupes.refusDeplacement.chevauchementSeance),
      findsOneWidget,
    );
    expect(find.textContaining('chevauchement avec'), findsNothing);
    expect(find.text(c.contexte), findsOneWidget);
  });

  testWidgets('autre echec : la phrase dit quoi faire', (
    WidgetTester tester,
  ) async {
    final _FauxCreneaux creneaux = _FauxCreneaux()..echec = Exception('x');
    await _ouvrirFeuille(tester, creneaux, const Size(1440, 1600));
    await _choisir(tester, 1, 8);
    await _presser(tester, find.text(c.envoyer).last);
    expect(find.text(c.erreur), findsOneWidget);
  });

  group('D2 et D1 (29/10/2026) : creneaux et genre de la Classe', () {
    final r = t.admin.groupes.reglagesClasse;

    testWidgets('la liste dit les creneaux de la semaine et le genre', (
      WidgetTester tester,
    ) async {
      final _FauxCreneaux creneaux = _FauxCreneaux()
        ..creneaux = <CreneauClasse>[
          (jour: 1, heure: 18, minute: 0, duree: null),
          (jour: 3, heure: 18, minute: 0, duree: null),
        ];
      await _monter(tester, creneaux);
      expect(find.text(r.creneauxTitre), findsOneWidget);
      expect(
        find.text(_lib((jour: 1, heure: 18, minute: 0, duree: null))),
        findsOneWidget,
      );
      expect(
        find.text(_lib((jour: 3, heure: 18, minute: 0, duree: null))),
        findsOneWidget,
      );
      expect(find.text(r.genreTitre), findsOneWidget);
      expect(find.byType(ActionPrincipale), findsWidgets);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('modifier un creneau : nouveau jour, nouvelle heure et motif '
        'partent ; la consequence est dite avant', (WidgetTester tester) async {
      final _FauxCreneaux creneaux = _FauxCreneaux();
      await _monter(tester, creneaux);
      await _gesteCreneau(tester, r.modifierCreneau);
      expect(find.text(r.consequence), findsOneWidget);
      // Sans motif : la phrase le dit, rien ne part.
      await _presser(tester, find.text(r.envoyerModifier).last);
      expect(find.text(r.manqueMotif), findsOneWidget);
      expect(creneaux.modifications, isEmpty);

      await _presser(
        tester,
        find.byKey(const ValueKey<String>('reglages-jour-4')),
      );
      await _saisir(tester, 'reglages-heure', '20:00');
      await tester.enterText(
        find.byKey(const ValueKey<String>('reglages-motif')),
        'Enseignant indisponible le mardi',
      );
      await _presser(tester, find.text(r.envoyerModifier).last);
      expect(creneaux.modifications.single.$1, (
        jour: 2,
        heure: 18,
        minute: 0,
        duree: null,
      ));
      expect(creneaux.modifications.single.$2, (
        jour: 4,
        heure: 20,
        minute: 0,
        duree: null,
      ));
      expect(
        creneaux.modifications.single.$3,
        'Enseignant indisponible le mardi',
      );
      expect(find.text(r.faitModifie(n: 4)), findsOneWidget);
    });

    testWidgets(
      'RESTES-CL R-08 : la minute change seule (18:00 devient 18:30)',
      (WidgetTester tester) async {
        final _FauxCreneaux creneaux = _FauxCreneaux();
        await _monter(tester, creneaux);
        await _gesteCreneau(tester, r.modifierCreneau);
        await _saisir(tester, 'reglages-heure', '18:30');
        await tester.enterText(
          find.byKey(const ValueKey<String>('reglages-motif')),
          'Moins de retard pour les familles',
        );
        await _presser(tester, find.text(r.envoyerModifier).last);
        expect(creneaux.modifications.single.$1, (
          jour: 2,
          heure: 18,
          minute: 0,
          duree: null,
        ));
        expect(creneaux.modifications.single.$2, (
          jour: 2,
          heure: 18,
          minute: 30,
          duree: null,
        ));
        // Heure et jour inchanges : la phrase ne parle pas d'un seul changement
        // de duree.
        expect(find.text(r.faitDuree(n: 4)), findsNothing);
        expect(find.text(r.faitModifie(n: 4)), findsOneWidget);
      },
    );

    testWidgets('duree par creneau (30/10/2026) : un creneau deplace garde '
        'sa duree', (WidgetTester tester) async {
      final _FauxCreneaux creneaux = _FauxCreneaux()
        ..creneaux = <CreneauClasse>[
          (jour: 2, heure: 18, minute: 0, duree: 45),
        ];
      await _monter(tester, creneaux);
      await _gesteCreneau(tester, r.modifierCreneau);
      await _presser(
        tester,
        find.byKey(const ValueKey<String>('reglages-jour-4')),
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('reglages-motif')),
        'Enseignant indisponible le mardi',
      );
      await _presser(tester, find.text(r.envoyerModifier).last);
      expect(creneaux.modifications.single.$1, (
        jour: 2,
        heure: 18,
        minute: 0,
        duree: 45,
      ));
      expect(creneaux.modifications.single.$2, (
        jour: 4,
        heure: 18,
        minute: 0,
        duree: 45,
      ));
    });

    testWidgets('duree par creneau (30/10/2026) : la duree seule change, '
        'les seances a venir la prennent sans etre annulees', (
      WidgetTester tester,
    ) async {
      final _FauxCreneaux creneaux = _FauxCreneaux()
        ..creneaux = <CreneauClasse>[
          (jour: 2, heure: 18, minute: 0, duree: null),
        ];
      await _monter(tester, creneaux);
      await _gesteCreneau(tester, r.modifierCreneau);
      expect(find.text(r.dureeContexte), findsOneWidget);
      await _presser(
        tester,
        find.byKey(const ValueKey<String>('reglages-duree')),
      );
      await _presser(tester, find.text(libelleDureeCreneau(60)).last);
      await tester.enterText(
        find.byKey(const ValueKey<String>('reglages-motif')),
        'Seance plus courte',
      );
      await _presser(tester, find.text(r.envoyerModifier).last);
      expect(creneaux.modifications.single.$2, (
        jour: 2,
        heure: 18,
        minute: 0,
        duree: 60,
      ));
      expect(find.text(r.faitDuree(n: 4)), findsOneWidget);
    });

    test('le libelle d un creneau dit sa duree quand elle n est pas celle '
        'de la classe', () {
      expect(
        _lib((jour: 2, heure: 18, minute: 0, duree: 45)),
        endsWith(libelleDureeCreneau(45)),
      );
      expect(
        _lib((jour: 2, heure: 18, minute: 0, duree: null)),
        isNot(contains(libelleDureeCreneau(45))),
      );
    });

    testWidgets('retirer le dernier creneau : le refus du serveur se dit en '
        'une phrase', (WidgetTester tester) async {
      final _FauxCreneaux creneaux = _FauxCreneaux()
        ..echec = const CreneauRefuse(MotifRefusCreneau.dernier);
      await _monter(tester, creneaux);
      await _gesteCreneau(tester, r.retirerCreneau);
      await tester.enterText(
        find.byKey(const ValueKey<String>('reglages-motif')),
        'Fin du créneau',
      );
      await _presser(tester, find.text(r.envoyerRetirer).last);
      expect(find.text(r.refusDernier), findsOneWidget);
    });

    testWidgets('retirer un creneau : le motif part, le nombre de seances '
        'annulees est dit', (WidgetTester tester) async {
      final _FauxCreneaux creneaux = _FauxCreneaux()..rendu = 3;
      await _monter(tester, creneaux);
      await _gesteCreneau(tester, r.retirerCreneau);
      await tester.enterText(
        find.byKey(const ValueKey<String>('reglages-motif')),
        'Moins de séances',
      );
      await _presser(tester, find.text(r.envoyerRetirer).last);
      expect(creneaux.retraits.single, (
        (jour: 2, heure: 18, minute: 0, duree: null),
        'Moins de séances',
      ));
      expect(find.text(r.faitRetire(n: 3)), findsOneWidget);
    });

    testWidgets('genre : hommes, femmes ou mixte, avec un motif', (
      WidgetTester tester,
    ) async {
      final _FauxCreneaux creneaux = _FauxCreneaux();
      await _monter(tester, creneaux);
      await _presser(
        tester,
        find.byKey(const ValueKey<String>('reglages-modifier-genre')),
      );
      expect(find.text(t.admin.groupes.formulaire.genreMixte), findsOneWidget);
      await _presser(tester, find.text(r.envoyerGenre).last);
      expect(find.text(r.manqueGenre), findsOneWidget);
      await _presser(
        tester,
        find.byKey(const ValueKey<String>('reglages-genre-mixte')),
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('reglages-motif')),
        'Pas assez d enseignantes',
      );
      await _presser(tester, find.text(r.envoyerGenre).last);
      expect(creneaux.genres.single.$1, GenreClasse.mixte);
      expect(find.text(r.faitGenre), findsOneWidget);
    });
  });
}
