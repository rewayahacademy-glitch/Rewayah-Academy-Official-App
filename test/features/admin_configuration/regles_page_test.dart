// Configuration > Regles, avec la ligne « Classes au plus par enseignant ». Les
// etats de la page : chargement, contenu, erreur ; la ligne propre a un serveur
// a jour ; l'ecriture.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/widgets/choix_nombre.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/harnais.dart';

/// Un service de configuration en memoire : ce que `app_config` rendrait.
class _Config implements ServiceConfiguration {
  _Config(this.valeurs);

  final Map<String, Object?> valeurs;
  final List<(String, Object)> ecritures = <(String, Object)>[];
  Object? erreurLecture;
  Object? erreurEcriture;
  Completer<void>? attente;

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async {
    await attente?.future;
    final Object? e = erreurLecture;
    if (e != null) {
      // ignore: only_throw_errors
      throw e;
    }
    return <ValeurConfig>[
      for (final String c in cles) ValeurConfig(cle: c, valeur: valeurs[c]),
    ];
  }

  @override
  Future<void> ecrire(String cle, Object valeur) async {
    final Object? e = erreurEcriture;
    if (e != null) {
      // ignore: only_throw_errors
      throw e;
    }
    ecritures.add((cle, valeur));
    valeurs[cle] = valeur;
  }
}

Map<String, Object?> _toutesLesCles({
  int? classesMax = 3,
  Map<String, Object?>? remplacement = _a3,
}) => <String, Object?>{
  'absence_threshold_minutes': 5,
  'session_duration_minutes': 60,
  'session_paid_minimum_minutes': 45,
  'break_minutes_between_sessions': 30,
  'max_students_per_teacher': 5,
  'matching_horizon_weeks': 4,
  'camera_auto_allow_min_age': 11,
  'child_ui_mode_max_age': 8,
  'max_devices_per_student': 2,
  'max_concurrent_sessions_per_profile': 1,
  'enseignant.classes_max': ?classesMax,
  ...?remplacement,
};

const Map<String, Object?> _a3 = <String, Object?>{
  'remplacement.avertissement_minutes': 3,
  'remplacement.perte_acces_minutes': 8,
  'remplacement.debut_remplacant_minutes': 11,
};

Future<void> _monter(
  WidgetTester tester,
  _Config config, {
  Size taille = const Size(390, 1200),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const ReglesPage(),
      surcharges: <Override>[
        serviceConfigurationProvider.overrideWithValue(config),
        peutReglerPolitiqueKycProvider.overrideWithValue(false),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  testWidgets('chargement : un squelette, aucune ligne', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config(_toutesLesCles())
      ..attente = Completer<void>();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      hote(
        const ReglesPage(),
        surcharges: <Override>[
          serviceConfigurationProvider.overrideWithValue(config),
          peutReglerPolitiqueKycProvider.overrideWithValue(false),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Skeleton), findsWidgets);
    expect(find.text(t.admin.regles.classesParEnseignant), findsNothing);
    config.attente!.complete();
    await tester.pumpAndSettle();
    expect(find.text(t.admin.regles.classesParEnseignant), findsOneWidget);
  });

  testWidgets('la ligne « Classes au plus par enseignant » dit son nombre', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Config(_toutesLesCles()));
    final Finder titre = find.text(t.admin.regles.classesParEnseignant);
    await tester.ensureVisible(titre);
    await tester.pump();
    expect(titre, findsOneWidget);
    // Le detail dit ce que le reglage change et ce qu'il ne change pas.
    expect(
      find.text(t.admin.regles.classesParEnseignantDetail),
      findsOneWidget,
    );
    expect(t.admin.regles.classesParEnseignantDetail, contains('baisse'));
    expect(
      t.admin.regles.classesParEnseignantDetail,
      contains('ne retire aucune classe'),
    );
    // Les autres reglages sont toujours la.
    expect(find.text(t.admin.regles.dureeSeance), findsOneWidget);
    expect(find.text(t.admin.regles.seancesSimultanees), findsOneWidget);
  });

  testWidgets(
    'un serveur sans le reglage : la ligne n est pas montree, les autres oui',
    (WidgetTester tester) async {
      await _monter(tester, _Config(_toutesLesCles(classesMax: null)));
      expect(find.text(t.admin.regles.classesParEnseignant), findsNothing);
      expect(find.text(t.admin.regles.dureeSeance), findsOneWidget);
    },
  );

  testWidgets('modifier le nombre l ecrit sous sa cle, puis relit', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config(_toutesLesCles());
    await _monter(tester, config);
    final Finder titre = find.text(t.admin.regles.classesParEnseignant);
    await tester.ensureVisible(titre);
    await tester.pump();
    await tester.tap(titre);
    await tester.pumpAndSettle();
    // Des valeurs proposees, dont 3 (le defaut) et 5.
    expect(find.text('5'), findsWidgets);
    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.admin.regles.envoyer));
    await tester.pumpAndSettle();
    expect(config.ecritures, <(String, Object)>[(cleClassesParEnseignant, 5)]);
    expect(cleClassesParEnseignant, 'enseignant.classes_max');
  });

  testWidgets('un refus du serveur se dit, rien ne change', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config(_toutesLesCles())
      ..erreurEcriture = Exception('entier de 1 a 80');
    await _monter(tester, config);
    final Finder titre = find.text(t.admin.regles.classesParEnseignant);
    await tester.ensureVisible(titre);
    await tester.pump();
    await tester.tap(titre);
    await tester.pumpAndSettle();
    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.admin.regles.envoyer));
    await tester.pumpAndSettle();
    expect(find.textContaining('entier de 1 a 80'), findsOneWidget);
    expect(config.ecritures, isEmpty);
  });

  testWidgets('erreur de lecture : la phrase et « Reessayer »', (
    WidgetTester tester,
  ) async {
    final _Config config = _Config(_toutesLesCles())
      ..erreurLecture = Exception('boum');
    await _monter(tester, config);
    expect(find.text(t.admin.regles.erreur), findsOneWidget);
    config.erreurLecture = null;
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(find.text(t.admin.regles.classesParEnseignant), findsOneWidget);
  });

  testWidgets('en arabe, la ligne a ses textes, sans « أجر »', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    await _monter(tester, _Config(_toutesLesCles()));
    final Finder titre = find.text(t.admin.regles.classesParEnseignant);
    expect(t.admin.regles.classesParEnseignant, isNot(contains('أجر')));
    await tester.ensureVisible(titre);
    await tester.pump();
    expect(titre, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('A3 : quand l enseignant n a pas rejoint la salle', () {
    Future<void> ouvrir(WidgetTester tester, String titre) async {
      final Finder f = find.text(titre);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('la section montre les trois delais, en minutes', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Config(_toutesLesCles()));
      final Finder section = find.text(t.admin.regles.remplacementSection);
      await tester.ensureVisible(section);
      await tester.pump();
      expect(section, findsOneWidget);
      expect(find.text(t.admin.regles.remplacementIntro), findsOneWidget);
      expect(
        find.text(t.admin.regles.remplacementAvertissement),
        findsOneWidget,
      );
      expect(find.text(t.admin.regles.remplacementPerte), findsOneWidget);
      expect(find.text(t.admin.regles.remplacementObjectif), findsOneWidget);
      expect(find.textContaining('8'), findsWidgets);
      expect(clesRemplacement, <String>[
        'remplacement.avertissement_minutes',
        'remplacement.perte_acces_minutes',
        'remplacement.debut_remplacant_minutes',
      ]);
    });

    testWidgets('un serveur sans A3 : la section n est pas montree', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Config(_toutesLesCles(remplacement: null)));
      expect(find.text(t.admin.regles.remplacementSection), findsNothing);
      expect(find.text(t.admin.regles.classesParEnseignant), findsOneWidget);
    });

    testWidgets(
      'la perte de la seance ne se choisit qu entre les deux autres delais',
      (WidgetTester tester) async {
        final _Config config = _Config(_toutesLesCles());
        await _monter(tester, config);
        await ouvrir(tester, t.admin.regles.remplacementPerte);
        // La feuille dit les bornes et comment aller au-dela, sans detour :
        // relever d'abord l'objectif (11), baisser d'abord l'avertissement (3).
        expect(
          find.textContaining('relevez d\'abord l\'objectif'),
          findsOneWidget,
        );
        expect(
          find.textContaining('baissez d\'abord l\'avertissement'),
          findsOneWidget,
        );
        // Monter jusqu'a la borne : le « + » disparait a 10, jamais 11.
        for (int i = 0; i < 2; i++) {
          await tester.tap(find.byKey(ChoixNombre.clePlus));
          await tester.pump();
        }
        expect(find.byKey(ChoixNombre.clePlus), findsNothing);
        // Descendre jusqu'a la borne basse : le « - » disparait a 4.
        for (int i = 0; i < 6; i++) {
          await tester.tap(find.byKey(ChoixNombre.cleMoins));
          await tester.pump();
        }
        expect(find.byKey(ChoixNombre.cleMoins), findsNothing);
        await tester.tap(find.byKey(ChoixNombre.clePlus));
        await tester.pump();
        await tester.tap(find.text(t.admin.regles.envoyer));
        await tester.pumpAndSettle();
        expect(config.ecritures, <(String, Object)>[
          ('remplacement.perte_acces_minutes', 5),
        ]);
      },
    );

    testWidgets('un refus du serveur sur l ordre se dit, rien ne change', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(_toutesLesCles())
        ..erreurEcriture = Exception(
          'delais de remplacement : la perte de la seance doit venir avant '
          'le remplacant dans la salle (perte 12 min, objectif 11 min)',
        );
      await _monter(tester, config);
      await ouvrir(tester, t.admin.regles.remplacementObjectif);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pump();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      // Le refus d'ordre se dit en mots simples, jamais le message brut.
      expect(find.text(t.admin.regles.remplacementOrdreRefuse), findsOneWidget);
      expect(find.textContaining('doit venir avant'), findsNothing);
      expect(config.ecritures, isEmpty);
    });
  });

  // L'alerte a la direction et la seance creee tard.
  group('A3-bis : alerte de la direction et seance creee tard', () {
    const Map<String, Object?> a3bis = <String, Object?>{
      ..._a3,
      'remplacement.alerte_direction_minutes': 3,
      'remplacement.seance_tardive_minutes': 15,
    };

    testWidgets('les deux lignes se montrent avec leur valeur', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(_toutesLesCles(remplacement: a3bis)),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.a3bis.regles.alerteDirection), findsOneWidget);
      expect(find.text(t.a3bis.regles.alerteDirectionDetail), findsOneWidget);
      expect(find.text(t.a3bis.regles.seanceTardive), findsOneWidget);
      expect(find.text(t.a3bis.regles.seanceTardiveDetail), findsOneWidget);
      expect(clesRemplacementA3bis, <String>[
        'remplacement.alerte_direction_minutes',
        'remplacement.seance_tardive_minutes',
      ]);
      expect(clesRegles, containsAll(clesRemplacementA3bis));
    });

    testWidgets('la perte de la seance dit la regle A3-bis, plus l ancienne', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(_toutesLesCles(remplacement: a3bis)),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.a3bis.regles.perteDetail), findsOneWidget);
      expect(find.text(t.admin.regles.remplacementPerteDetail), findsNothing);
    });

    testWidgets(
      'un serveur d avant A3-bis : les deux lignes ne se montrent pas',
      (WidgetTester tester) async {
        await _monter(
          tester,
          _Config(_toutesLesCles()),
          taille: const Size(1440, 2400),
        );
        expect(find.text(t.admin.regles.remplacementSection), findsOneWidget);
        expect(find.text(t.a3bis.regles.alerteDirection), findsNothing);
        expect(find.text(t.a3bis.regles.seanceTardive), findsNothing);
      },
    );

    testWidgets('modifier l alerte l ecrit sous sa cle', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(_toutesLesCles(remplacement: a3bis));
      await _monter(tester, config, taille: const Size(1440, 2400));
      final Finder f = find.text(t.a3bis.regles.alerteDirection);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pump();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('remplacement.alerte_direction_minutes', 4),
      ]);
    });
  });

  // SNT : la seance non tenue, reportee.
  group('SNT : seance non tenue', () {
    const Map<String, Object?> snt = <String, Object?>{
      ..._a3,
      'remplacement.alerte_direction_minutes': 3,
      'remplacement.seance_tardive_minutes': 15,
      'remplacement.seance_non_tenue_minutes': 30,
    };

    testWidgets('la ligne se montre avec sa valeur et ses bornes', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(_toutesLesCles(remplacement: snt)),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.snt.regles.nonTenue), findsOneWidget);
      expect(find.text(t.snt.regles.nonTenueDetail), findsOneWidget);
      expect(clesRegles, contains(cleRemplacementSeanceNonTenue));
      expect(
        cleRemplacementSeanceNonTenue,
        'remplacement.seance_non_tenue_minutes',
      );
    });

    testWidgets('un serveur d avant SNT : la ligne ne se montre pas', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(_toutesLesCles()),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.remplacementSection), findsOneWidget);
      expect(find.text(t.snt.regles.nonTenue), findsNothing);
    });

    testWidgets('modifier la seance non tenue l ecrit sous sa cle', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(_toutesLesCles(remplacement: snt));
      await _monter(tester, config, taille: const Size(1440, 2400));
      final Finder f = find.text(t.snt.regles.nonTenue);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pump();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('remplacement.seance_non_tenue_minutes', 31),
      ]);
    });
  });

  group('V2-a : la regle des fondateurs d un entretien', () {
    const Map<String, Object?> entretiens = <String, Object?>{
      'entretiens.regle_fondateurs_active': true,
      'entretiens.fondateurs_minimum': 2,
    };

    testWidgets('la section montre la regle et le minimum', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(<String, Object?>{..._toutesLesCles(), ...entretiens}),
        taille: const Size(1440, 2600),
      );
      expect(find.text(t.admin.regles.entretiensSection), findsOneWidget);
      expect(find.text(t.admin.regles.regleFondateurs), findsOneWidget);
      expect(find.text(t.admin.regles.fondateursMinimum), findsOneWidget);
      expect(clesRegles, contains(cleEntretiensRegleFondateurs));
      expect(clesRegles, contains(cleEntretiensFondateursMinimum));
    });

    testWidgets('un serveur d avant V1-a : la section ne se montre pas', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(_toutesLesCles()),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.entretiensSection), findsNothing);
    });

    testWidgets('sans A3, la section des entretiens se montre quand meme', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(<String, Object?>{
          ..._toutesLesCles(remplacement: null),
          ...entretiens,
        }),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.remplacementSection), findsNothing);
      expect(find.text(t.admin.regles.entretiensSection), findsOneWidget);
    });

    testWidgets('desactiver la regle l ecrit sous sa cle', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(<String, Object?>{
        ..._toutesLesCles(),
        ...entretiens,
      });
      await _monter(tester, config, taille: const Size(1440, 2600));
      final Finder interrupteur = find.descendant(
        of: find
            .ancestor(
              of: find.text(t.admin.regles.regleFondateurs),
              matching: find.byType(Row),
            )
            .first,
        matching: find.byType(Switch),
      );
      await tester.ensureVisible(interrupteur);
      await tester.pump();
      await tester.tap(interrupteur);
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('entretiens.regle_fondateurs_active', false),
      ]);
    });

    testWidgets('modifier le minimum l ecrit sous sa cle', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(<String, Object?>{
        ..._toutesLesCles(),
        ...entretiens,
      });
      await _monter(tester, config, taille: const Size(1440, 2600));
      final Finder f = find.text(t.admin.regles.fondateursMinimum);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pump();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('entretiens.fondateurs_minimum', 3),
      ]);
    });
  });

  group('REVENUS-VERITE : le jour de paie, reglage de la direction', () {
    Map<String, Object?> avecPaie() => <String, Object?>{
      ..._toutesLesCles(),
      clePaieFenetreVersement: <String, Object?>{'jourDebut': 1, 'jourFin': 10},
    };

    Future<void> ouvrir(WidgetTester tester, String titre) async {
      final Finder f = find.text(titre);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('la section montre du 1er au 10', (WidgetTester tester) async {
      await _monter(tester, _Config(avecPaie()), taille: const Size(390, 3000));
      expect(find.text(t.admin.regles.paie.section), findsOneWidget);
      expect(find.text(t.admin.regles.paie.debut), findsOneWidget);
      expect(find.text(t.admin.regles.paie.fin), findsOneWidget);
      expect(find.textContaining(t.admin.regles.paie.premier), findsWidgets);
      expect(find.textContaining('le 10'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un serveur d avant le lot : la section ne se montre pas', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Config(_toutesLesCles()));
      expect(find.text(t.admin.regles.paie.section), findsNothing);
    });

    testWidgets('reculer le dernier jour ecrit l objet entier', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecPaie());
      await _monter(tester, config, taille: const Size(390, 3000));
      await ouvrir(tester, t.admin.regles.paie.fin);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, hasLength(1));
      expect(config.ecritures.single.$1, clePaieFenetreVersement);
      expect(config.ecritures.single.$2, <String, int>{
        'jourDebut': 1,
        'jourFin': 11,
      });
    });

    testWidgets('le premier jour ne descend pas sous le 1er', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Config(avecPaie()), taille: const Size(390, 3000));
      await ouvrir(tester, t.admin.regles.paie.debut);
      // A la borne basse, la fleche « moins » disparait.
      expect(find.byKey(ChoixNombre.cleMoins), findsNothing);
    });

    testWidgets('un refus du declencheur serveur se dit en mots simples', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecPaie())
        ..erreurEcriture = Exception(
          'jour de paie : deux jours entiers, 1 <= debut <= fin <= 28',
        );
      await _monter(tester, config, taille: const Size(390, 3000));
      await ouvrir(tester, t.admin.regles.paie.debut);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(find.text(t.admin.regles.paie.refus), findsOneWidget);
      expect(find.textContaining('<='), findsNothing);
      expect(config.ecritures, isEmpty);
    });

    // Le plafond d'un montant fixe pour une seance est un reglage de la
    // direction (`paie.seance_montant_max_mineur`), jamais une constante ; il
    // se lit et s'ecrit dans la devise de reference.
    Map<String, Object?> avecPlafond() => <String, Object?>{
      ...avecPaie(),
      clePaieSeanceMontantMax: 10000,
      cleDeviseReference: 'USD',
    };

    testWidgets('le plafond d une seance se lit en dollars, 100 dollars', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(avecPlafond()),
        taille: const Size(390, 3000),
      );
      final Finder ligne = find.byKey(
        const ValueKey<String>('regles-paie-plafond'),
      );
      expect(ligne, findsOneWidget);
      expect(
        find.descendant(
          of: ligne,
          matching: find.text(t.admin.regles.paie.plafond),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ligne, matching: find.textContaining('100')),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('relever le plafond ecrit l unite mineure', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecPlafond());
      await _monter(tester, config, taille: const Size(390, 3000));
      await ouvrir(tester, t.admin.regles.paie.plafond);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, hasLength(1));
      expect(config.ecritures.single.$1, clePaieSeanceMontantMax);
      expect(config.ecritures.single.$2, 10100);
    });

    testWidgets('sans le plafond (serveur d avant le lot), pas de ligne', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Config(avecPaie()), taille: const Size(390, 3000));
      expect(
        find.byKey(const ValueKey<String>('regles-paie-plafond')),
        findsNothing,
      );
    });

    testWidgets('un refus du declencheur du plafond se dit en mots simples', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecPlafond())
        ..erreurEcriture = Exception(
          "plafond d'une seance : un entier de 100 a 100000 (de 1 a 1000 "
          'dans la devise)',
        );
      await _monter(tester, config, taille: const Size(390, 3000));
      await ouvrir(tester, t.admin.regles.paie.plafond);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(find.textContaining("n'a pas été accepté"), findsOneWidget);
      expect(find.textContaining('100000'), findsNothing);
      expect(config.ecritures, isEmpty);
    });

    // Les quatre reglages que la paie lit quand elle compte une seance.
    Map<String, Object?> avecDurees() => <String, Object?>{
      ...avecPaie(),
      clePaieDureeAdultes: 70,
      clePaiePresenceEleve: 10,
      clePaieClasseVide: 15,
    };

    testWidgets('H13 : les quatre reglages de la paie d une seance, dans la '
        'section de la paie, et plus dans les regles generales', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(avecDurees()),
        taille: const Size(390, 4000),
      );
      final p = t.admin.regles.paie;
      for (final (String nom, String titre) l in <(String, String)>[
        ('duree-enfants', p.dureeEnfants),
        ('duree-adultes', p.dureeAdultes),
        ('presence-eleve', p.presenceEleve),
        ('classe-vide', p.classeVide),
      ]) {
        final Finder ligne = find.byKey(
          ValueKey<String>('regles-paie-${l.$1}'),
        );
        expect(ligne, findsOneWidget);
        expect(
          find.descendant(of: ligne, matching: find.text(l.$2)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('regles-paie-duree-enfants')),
          matching: find.textContaining('45'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('regles-paie-duree-adultes')),
          matching: find.textContaining('70'),
        ),
        findsWidgets,
      );
      expect(find.text(p.introDurees), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('H13 : un serveur d avant le lot : aucune ligne de duree', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Config(avecPaie()), taille: const Size(390, 3000));
      expect(
        find.byKey(const ValueKey<String>('regles-paie-duree-enfants')),
        findsNothing,
      );
      expect(find.text(t.admin.regles.paie.introDurees), findsNothing);
    });

    testWidgets('H13 : changer la duree des enfants l ecrit sous sa cle', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecDurees());
      await _monter(tester, config, taille: const Size(390, 4000));
      await ouvrir(tester, t.admin.regles.paie.dureeEnfants);
      // Les valeurs proposees de la cle existante (30, 45, 60).
      await tester.tap(find.text(uniteMinutesRegle(60)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[(clePaieDureeEnfants, 60)]);
    });

    testWidgets('H13 : le delai pour contester, dans la section de la paie, '
        's ecrit sous sa cle ; un refus se dit avec ses bornes', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(<String, Object?>{
        ...avecDurees(),
        clePaieContestationJours: 30,
      });
      await _monter(tester, config, taille: const Size(390, 4400));
      final p = t.admin.regles.paie;
      final Finder ligne = find.byKey(
        const ValueKey<String>('regles-paie-contestation'),
      );
      expect(ligne, findsOneWidget);
      expect(
        find.descendant(of: ligne, matching: find.text(p.contestation)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ligne, matching: find.textContaining('30')),
        findsWidgets,
      );
      await ouvrir(tester, p.contestation);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        (clePaieContestationJours, 31),
      ]);
    });

    testWidgets(
      '« Ecrire a la classe » : deux reglages, ecrits sous leur cle ; '
      'absents d un serveur d avant',
      (WidgetTester tester) async {
        const Key section = ValueKey<String>('regles-phrase-classe');
        final _Config config = _Config(<String, Object?>{
          ...avecDurees(),
          clePhraseClasseLongueur: 200,
          clePhraseClasseNombre: 30,
        });
        await _monter(tester, config, taille: const Size(390, 4800));
        expect(find.byKey(section), findsOneWidget);
        await ouvrir(tester, t.salle.phraseClasse.reglages.nombre);
        await tester.tap(find.byKey(ChoixNombre.clePlus));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.admin.regles.envoyer));
        await tester.pumpAndSettle();
        expect(config.ecritures, <(String, Object)>[
          (clePhraseClasseNombre, 31),
        ]);
      },
    );

    testWidgets('H13 : un serveur d avant la contestation : aucune ligne de '
        'delai', (WidgetTester tester) async {
      await _monter(
        tester,
        _Config(avecDurees()),
        taille: const Size(390, 4000),
      );
      expect(
        find.byKey(const ValueKey<String>('regles-paie-contestation')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('regles-phrase-classe')),
        findsNothing,
      );
    });

    testWidgets('H13 : un refus du declencheur se dit avec ses bornes', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecDurees())
        ..erreurEcriture = Exception(
          'reglage_paie_hors_bornes : paie.duree_due_adulte_minutes attend '
          'un nombre entier de 1 a 240',
        );
      await _monter(tester, config, taille: const Size(390, 4000));
      await ouvrir(tester, t.admin.regles.paie.dureeAdultes);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(
        find.text(
          LibellesGroupe.insecable(
            t.admin.regles.paie.refusMinutes(min: '1', max: '240'),
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('reglage_paie'), findsNothing);
      expect(config.ecritures, isEmpty);
    });

    testWidgets('H13 : en arabe, les lignes ont leurs textes, sans « أجر »', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        _Config(avecDurees()),
        taille: const Size(390, 4000),
      );
      final p = t.admin.regles.paie;
      for (final String x in <String>[
        p.introDurees,
        p.dureeEnfants,
        p.dureeAdultes,
        p.dureeDetail,
        p.presenceEleve,
        p.presenceEleveDetail,
        p.classeVide,
        p.classeVideDetail,
        p.refusMinutes(min: '1', max: '240'),
        t.enseignant.revenus.dureeEntier(mesurees: 52, fenetre: 60, due: 45),
        t.enseignant.revenus.dureePartageRemplacant(
          mesurees: 40,
          autres: 20,
          payees: 40,
        ),
      ]) {
        expect(x, isNot(contains('أجر')));
      }
      expect(find.text(p.dureeEnfants), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('la forme de la valeur', () {
      expect(
        fenetreVersementDe(<String, Object?>{'jourDebut': 3, 'jourFin': 12}),
        (debut: 3, fin: 12),
      );
      expect(fenetreVersementDe(10), isNull);
      expect(fenetreVersementDe(null), isNull);
    });
  });

  // La pause est un reglage ; le rappel apres un Non est reglable par la
  // direction, 5 min par defaut.
  group('PAUSE-SERVEUR : pause pendant la seance', () {
    const Map<String, Object?> pause = <String, Object?>{
      'seance.pause_minutes_adulte': 10,
      'seance.pause_minutes_enfant': 5,
      'seance.pause_rappel_minutes': 5,
      'seance.pause_reste_minimum_minutes': 15,
    };

    testWidgets('la section montre les quatre reglages, en minutes', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(<String, Object?>{..._toutesLesCles(), ...pause}),
        taille: const Size(1440, 2400),
      );
      final p = t.admin.regles.pause;
      expect(
        find.byKey(const ValueKey<String>('regles-pause')),
        findsOneWidget,
      );
      for (final String texte in <String>[
        p.section,
        p.intro,
        p.adultes,
        p.adultesDetail,
        p.enfants,
        p.enfantsDetail,
        p.rappel,
        p.rappelDetail,
        p.reste,
        p.resteDetail,
      ]) {
        expect(find.text(texte), findsOneWidget, reason: texte);
      }
      expect(clesPause, <String>[
        'seance.pause_minutes_adulte',
        'seance.pause_minutes_enfant',
        'seance.pause_rappel_minutes',
        'seance.pause_reste_minimum_minutes',
      ]);
      expect(clesRegles, containsAll(clesPause));
    });

    testWidgets('un serveur d avant le lot : la section n est pas montree', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(<String, Object?>{
          ..._toutesLesCles(),
          'seance.pause_minutes_adulte': 0,
          'seance.pause_minutes_enfant': 5,
        }),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.pause.section), findsNothing);
      expect(find.text(t.admin.regles.dureeSeance), findsOneWidget);
    });

    testWidgets('modifier le rappel l ecrit sous sa cle, dans ses bornes', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(<String, Object?>{
        ..._toutesLesCles(),
        ...pause,
      });
      await _monter(tester, config, taille: const Size(1440, 2400));
      final Finder f = find.text(t.admin.regles.pause.rappel);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
      expect(find.text(t.admin.regles.pause.bornesRappel), findsOneWidget);
      await tester.tap(find.byKey(ChoixNombre.clePlus));
      await tester.pump();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('seance.pause_rappel_minutes', 6),
      ]);
    });

    testWidgets('en arabe, la section a ses textes', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        _Config(<String, Object?>{..._toutesLesCles(), ...pause}),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.pause.rappel), findsOneWidget);
      expect(t.admin.regles.pause.rappel, isNot(contains('Rappel')));
      expect(tester.takeException(), isNull);
    });
  });

  // Le minimum pour ouvrir une classe et ses trois maximums, quatre reglages
  // qui existaient deja.
  group('REGLAGES-CLASSES : minimum et maximums d une classe', () {
    const Map<String, Object?> classes = <String, Object?>{
      'groupe.minimum_lancement': 4,
      'groupe.capacite_enfant': 5,
      'groupe.capacite_adulte': 6,
      'groupe.capacite_debutant': 4,
    };
    Map<String, Object?> avecClasses() => <String, Object?>{
      ..._toutesLesCles(),
      ...classes,
    };

    Future<void> ouvrir(WidgetTester tester, String titre) async {
      final Finder f = find.text(titre);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('les quatre lignes se montrent, en eleves', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(avecClasses()),
        taille: const Size(1440, 2400),
      );
      final c = t.admin.regles.classes;
      expect(
        find.byKey(const ValueKey<String>('regles-classes')),
        findsOneWidget,
      );
      for (final String texte in <String>[
        c.section,
        c.intro,
        c.minimum,
        c.minimumDetail,
        c.maxEnfants,
        c.maxEnfantsDetail,
        c.maxAdultes,
        c.maxAdultesDetail,
        c.maxDebutants,
        c.maxDebutantsDetail,
      ]) {
        expect(find.text(texte), findsOneWidget, reason: texte);
      }
      for (final String cle in clesClasses) {
        expect(
          find.byKey(ValueKey<String>('regles-classes-$cle')),
          findsOneWidget,
          reason: cle,
        );
      }
      // « 4 eleves » deux fois (minimum, debutants), 5 et 6 une fois.
      expect(find.text(uniteEleves(4)), findsNWidgets(2));
      expect(find.text(uniteEleves(5)), findsOneWidget);
      expect(find.text(uniteEleves(6)), findsOneWidget);
      expect(sansAncre(uniteEleves(4)), '4\u00a0élèves');
      expect(sansAncre(uniteEleves(1)), '1\u00a0élève');
      // Les cles existantes, aucune nouvelle.
      expect(clesClasses, <String>[
        'groupe.minimum_lancement',
        'groupe.capacite_enfant',
        'groupe.capacite_adulte',
        'groupe.capacite_debutant',
      ]);
      expect(clesRegles, containsAll(clesClasses));
    });

    testWidgets(
      'un serveur sans l une des cles : la section n est pas montree',
      (WidgetTester tester) async {
        await _monter(
          tester,
          _Config(<String, Object?>{
            ...avecClasses(),
            'groupe.capacite_debutant': null,
          }),
          taille: const Size(1440, 2400),
        );
        expect(find.text(t.admin.regles.classes.section), findsNothing);
        expect(find.text(t.admin.regles.dureeSeance), findsOneWidget);
      },
    );

    testWidgets('modifier le minimum l ecrit sous groupe.minimum_lancement', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecClasses());
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester, t.admin.regles.classes.minimum);
      // Les bornes : de 1 au plus petit des maximums (4, les debutants).
      expect(
        find.text(
          t.admin.regles.classes.bornesMinimum(max: sansAncre(uniteEleves(4))),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(uniteEleves(3)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('groupe.minimum_lancement', 3),
      ]);
    });

    testWidgets('modifier le maximum des adultes l ecrit sous sa cle', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecClasses());
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester, t.admin.regles.classes.maxAdultes);
      await tester.tap(find.text(uniteEleves(5)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[
        ('groupe.capacite_adulte', 5),
      ]);
    });

    testWidgets('le refus du declencheur serveur se dit en une phrase', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecClasses())
        ..erreurEcriture = Exception(
          'bornes des classes : le minimum pour ouvrir une classe (4) '
          'depasse le maximum groupe.capacite_enfant (3)',
        );
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester, t.admin.regles.classes.minimum);
      await tester.tap(find.text(uniteEleves(3)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(find.text(t.admin.regles.classes.refus), findsOneWidget);
      expect(find.textContaining('groupe.capacite_enfant'), findsNothing);
      expect(config.ecritures, isEmpty);
    });

    testWidgets('le refus de valeur du serveur (22023) se dit en une phrase', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecClasses())
        ..erreurEcriture = Exception(
          'bornes des classes : groupe.capacite_adulte attend un nombre '
          'entier de 1 a 1000',
        );
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester, t.admin.regles.classes.maxAdultes);
      await tester.tap(find.text(uniteEleves(5)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(
        find.text(
          t.admin.regles.classes.refusValeur(max: sansAncre(uniteEleves(1000))),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('groupe.capacite_adulte'), findsNothing);
      expect(config.ecritures, isEmpty);
    });

    testWidgets('un maximum ne depasse pas 1000 (plafond du serveur)', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecClasses());
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester, t.admin.regles.classes.maxEnfants);
      expect(
        find.text(
          t.admin.regles.classes.bornesMaximum(
            min: sansAncre(uniteEleves(4)),
            max: sansAncre(uniteEleves(1000)),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('en arabe, la section a ses textes', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        _Config(avecClasses()),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.classes.minimum), findsOneWidget);
      expect(t.admin.regles.classes.unite(n: 4), contains('\u2068'));
      expect(tester.takeException(), isNull);
    });
  });
  // H22 (directeur, 18/12/2026 : « Pour chaque personne, par defaut, il ne
  // peut payer qu'un seul mois [...] Ca doit etre activable pour plusieurs
  // mois dans les reglages de l'admin ») : une ligne, en fin de page.
  group('H22 : mois payables en une fois', () {
    Map<String, Object?> avecMois(Object? n) => <String, Object?>{
      ..._toutesLesCles(),
      'paiement.mois_max': n,
    };

    Future<void> ouvrir(WidgetTester tester) async {
      final Finder f = find.text(t.admin.regles.paiementFamilles.moisMax);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    String mois(int n) =>
        LibellesGroupe.insecable(t.admin.regles.paiementFamilles.unite(n: n));

    testWidgets('la section dit le reglage, 1 mois par defaut', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(avecMois(1)),
        taille: const Size(1440, 2400),
      );
      final p = t.admin.regles.paiementFamilles;
      expect(
        find.byKey(const ValueKey<String>('regles-paiement-familles')),
        findsOneWidget,
      );
      for (final String texte in <String>[
        p.section,
        p.intro,
        p.moisMax,
        p.moisMaxDetail,
      ]) {
        expect(find.text(texte), findsOneWidget, reason: texte);
      }
      expect(find.text(mois(1)), findsOneWidget);
      expect(sansAncre(mois(1)), '1\u00a0mois');
      expect(clesRegles, contains(clePaiementMoisMax));
      expect(clePaiementMoisMax, 'paiement.mois_max');
      expect(tester.takeException(), isNull);
    });

    testWidgets('un serveur d avant H22 : la section n est pas montree', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Config(avecMois(null)),
        taille: const Size(1440, 2400),
      );
      expect(find.text(t.admin.regles.paiementFamilles.section), findsNothing);
      expect(find.text(t.admin.regles.dureeSeance), findsOneWidget);
    });

    testWidgets('ouvrir 3 mois l ecrit sous paiement.mois_max', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecMois(1));
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester);
      // Les valeurs proposees : 1, 3, 6 et 12 ; les bornes du serveur.
      for (final int n in <int>[1, 3, 6, 12]) {
        expect(find.text(mois(n)), findsWidgets, reason: '$n');
      }
      expect(
        find.text(
          LibellesGroupe.insecable(
            t.admin.regles.paiementFamilles.bornes(min: '1', max: '12'),
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(mois(3)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(config.ecritures, <(String, Object)>[('paiement.mois_max', 3)]);
      expect(find.text(mois(3)), findsOneWidget);
    });

    testWidgets('le refus du serveur se dit en une phrase, avec ses bornes', (
      WidgetTester tester,
    ) async {
      final _Config config = _Config(avecMois(1))
        ..erreurEcriture = Exception(
          'reglage_paie_hors_bornes : paiement.mois_max attend un nombre '
          'entier de 1 a 12',
        );
      await _monter(tester, config, taille: const Size(1440, 2400));
      await ouvrir(tester);
      await tester.tap(find.text(mois(6)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.regles.envoyer));
      await tester.pumpAndSettle();
      expect(
        find.text(
          LibellesGroupe.insecable(
            t.admin.regles.paiementFamilles.refus(min: '1', max: '12'),
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('paiement.mois_max'), findsNothing);
      expect(config.ecritures, isEmpty);
    });

    testWidgets('en arabe et au telephone, la section se lit', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(tester, _Config(avecMois(12)));
      expect(
        find.text(t.admin.regles.paiementFamilles.moisMax),
        findsOneWidget,
      );
      expect(t.admin.regles.paiementFamilles.unite(n: 12), contains('\u2068'));
      expect(tester.takeException(), isNull);
    });

    // Preuve R3 : la ligne du reglage et sa feuille, vraies polices.
    group('captures R3', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);

      Future<void> jusquALaSection(WidgetTester tester, Size taille) async {
        masquerRubanDebug();
        await _monter(tester, _Config(avecMois(1)), taille: taille);
        final Finder titre = find.byKey(
          const ValueKey<String>('regles-paiement-familles'),
        );
        await tester.scrollUntilVisible(
          titre,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('h22_reglage_mois_payables_fr_1280', (
        WidgetTester tester,
      ) async {
        await jusquALaSection(tester, const Size(1280, 900));
        debugPrint(
          'PNG ${await capturerVue(tester, 'h22_reglage_mois_payables_fr_1280')}',
        );
      });

      testWidgets('h22_reglage_mois_payables_fr_412', (
        WidgetTester tester,
      ) async {
        await jusquALaSection(tester, const Size(412, 900));
        debugPrint(
          'PNG ${await capturerVue(tester, 'h22_reglage_mois_payables_fr_412')}',
        );
      });

      testWidgets('h22_reglage_feuille_ouverte_fr_412', (
        WidgetTester tester,
      ) async {
        await jusquALaSection(tester, const Size(412, 900));
        await ouvrir(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h22_reglage_feuille_ouverte_fr_412')}',
        );
      });
    });
  });
}
