// V1-EQUIPE-INVITER-EXISTANT (pilote, 29/11/2026) : la porte vers les nouveaux
// droits. Un enseignant ou un comptable qui porte au moins une capacite
// d'equipe accordee par le serveur (`mes_capacites`, jamais son role) ouvre les
// pages de la direction que ces capacites couvrent, sans changer de role.
//   - sans capacite : refuse, comme avant ;
//   - avec `eleves.voir` : entre sur `/admin/eleves`, est renvoye de
//     `/admin/equipe` vers sa premiere page avec une phrase, et la barre ne
//     montre que ses rubriques ;
//   - un parent n'entre jamais ;
//   - la direction et les associes gardent exactement leur regle d'avant.
//
// CAPTURE_DIR=docs/current/captures/E2E/V1-EQUIPE-INVITER-EXISTANT flutter test \
//   test/router/bureau_equipe_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/porte_bureau.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart'
    show PiedComptePanneau;

import '../capture/outil_capture.dart';
import '../support/gestion_eleves/faux_capacites.dart';
import '../support/harnais.dart';
import 'support_routeur.dart';

SessionState _session(AppRole role) => SessionState(
  resolue: true,
  profileId: 'p-${role.valeurSql}',
  householdId: role == AppRole.guardian ? 'h1' : null,
  role: role,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

CapacitesDirection _caps(List<CapaciteDirection> cs) => CapacitesDirection(
  codes: <String>{for (final CapaciteDirection c in cs) c.code},
);

String? _va(
  AppRole role,
  String chemin, {
  CapacitesDirection? caps,
  bool enLecture = false,
}) => deciderRedirection(
  session: _session(role),
  cheminDemande: chemin,
  maintenant: DateTime.utc(2026, 11, 29, 10),
  capacitesBureau: caps,
  capacitesBureauEnLecture: enLecture,
);

String chemin(GoRouter r) => r.routeInformationProvider.value.uri.toString();

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('redirection', () {
    final CapacitesDirection eleves = _caps(<CapaciteDirection>[
      CapaciteDirection.elevesVoir,
    ]);
    const String restreint = '?$parametreBureauRestreint=1';

    test('un enseignant sans capacite est refuse sur /admin/eleves, comme '
        'avant', () {
      final String racine = Routes.racinePour(AppRole.teacher);
      expect(_va(AppRole.teacher, RoutesGestionEleves.eleves), racine);
      expect(
        _va(
          AppRole.teacher,
          RoutesGestionEleves.eleves,
          caps: CapacitesDirection.aucune,
        ),
        racine,
      );
      expect(_va(AppRole.teacher, Routes.admin), racine);
    });

    test('avec eleves.voir : /admin/eleves et les familles s\'ouvrent, '
        'l\'equipe est renvoyee vers la premiere page permise', () {
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.eleves, caps: eleves),
        isNull,
      );
      expect(
        _va(
          AppRole.teacher,
          RoutesGestionEleves.elevePour('e-1'),
          caps: eleves,
        ),
        isNull,
      );
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.familles, caps: eleves),
        isNull,
      );
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.equipe, caps: eleves),
        '${RoutesGestionEleves.eleves}$restreint',
      );
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.inscriptions, caps: eleves),
        '${RoutesGestionEleves.eleves}$restreint',
      );
      for (final String chemin in <String>[
        Routes.adminFinance,
        Routes.adminConfiguration,
        Routes.adminOperations,
        Routes.adminPersonnesCandidatures,
        Routes.adminNotifications,
      ]) {
        expect(
          _va(AppRole.teacher, chemin, caps: eleves),
          '${RoutesGestionEleves.eleves}$restreint',
          reason: chemin,
        );
      }
    });

    test('/admin seul, la porte, mene a la premiere page sans phrase', () {
      expect(
        _va(AppRole.teacher, Routes.admin, caps: eleves),
        RoutesGestionEleves.eleves,
      );
    });

    test('la rubrique Equipe de la barre (ancienne adresse) mene a la page '
        'Equipe pour qui a equipe.voir', () {
      final CapacitesDirection avecEquipe = _caps(<CapaciteDirection>[
        CapaciteDirection.elevesVoir,
        CapaciteDirection.equipeVoir,
      ]);
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.equipe, caps: avecEquipe),
        isNull,
      );
      expect(
        _va(AppRole.teacher, Routes.adminPersonnes, caps: avecEquipe),
        RoutesGestionEleves.equipe,
      );
    });

    test('les signalements de contact demandent leur propre capacite', () {
      final CapacitesDirection sans = _caps(<CapaciteDirection>[
        CapaciteDirection.equipeVoir,
      ]);
      final CapacitesDirection avec = _caps(<CapaciteDirection>[
        CapaciteDirection.equipeVoir,
        CapaciteDirection.messagesSignalementsContact,
      ]);
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.contactsMasques, caps: sans),
        '${RoutesGestionEleves.equipe}$restreint',
      );
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.contactsMasques, caps: avec),
        isNull,
      );
    });

    test('un comptable est traite comme un enseignant : par ses capacites', () {
      expect(
        _va(AppRole.accountant, RoutesGestionEleves.eleves, caps: eleves),
        isNull,
      );
      expect(
        _va(AppRole.accountant, RoutesGestionEleves.equipe, caps: eleves),
        '${RoutesGestionEleves.eleves}$restreint',
      );
      expect(
        _va(AppRole.accountant, RoutesGestionEleves.eleves),
        Routes.racinePour(AppRole.accountant),
      );
    });

    test('des capacites qu\'aucune page ne couvre ouvrent la racine du role, '
        'pas une page vide', () {
      final CapacitesDirection inviter = _caps(<CapaciteDirection>[
        CapaciteDirection.equipeInviter,
      ]);
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.eleves, caps: inviter),
        Routes.racinePour(AppRole.teacher),
      );
      expect(entreeBureauDeLaDirection(inviter), isNull);
      expect(entreeBureauDeLaDirection(eleves), isNotNull);
      expect(entreeBureauDeLaDirection(CapacitesDirection.aucune), isNull);
      expect(entreeBureauDeLaDirection(null), isNull);
    });

    test('tant que les capacites se lisent, rien n\'est decide', () {
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.eleves, enLecture: true),
        isNull,
      );
    });

    test(
      'un parent n\'entre jamais, meme avec des capacites sous les yeux',
      () {
        expect(
          _va(AppRole.guardian, RoutesGestionEleves.eleves, caps: eleves),
          Routes.accesRefuse,
        );
        expect(
          _va(AppRole.guardian, RoutesGestionEleves.eleves, enLecture: true),
          Routes.accesRefuse,
        );
        expect(
          _va(AppRole.student, RoutesGestionEleves.eleves, caps: eleves),
          Routes.racinePour(AppRole.student),
        );
      },
    );

    test('la direction et les associes gardent exactement leur regle', () {
      expect(_va(AppRole.admin, RoutesGestionEleves.eleves), isNull);
      expect(_va(AppRole.admin, RoutesGestionEleves.equipe), isNull);
      expect(_va(AppRole.associe, RoutesGestionEleves.eleves), isNull);
      expect(
        _va(AppRole.associe, Routes.adminFinance),
        Routes.adminPersonnesCandidatures,
      );
      expect(
        _va(AppRole.associe, Routes.admin),
        Routes.adminPersonnesCandidatures,
      );
    });
  });

  group('navigation', () {
    Future<GoRouter> monter(
      WidgetTester tester,
      String depart, {
      required List<CapaciteDirection> caps,
      AppRole role = AppRole.teacher,
      Size taille = const Size(1440, 900),
    }) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        depart,
        source: FausseSourceSession(_session(role)),
        taille: taille,
        surcharges: <Override>[
          portCapacitesDirectionProvider.overrideWithValue(
            FauxCapacites.liste(caps),
          ),
        ],
      );
      await tester.pumpAndSettle();
      return routeur;
    }

    testWidgets('un enseignant sans capacite : /admin/eleves le ramene a sa '
        'journee', (WidgetTester tester) async {
      final GoRouter r = await monter(
        tester,
        RoutesGestionEleves.eleves,
        caps: const <CapaciteDirection>[],
      );
      expect(chemin(r), startsWith(Routes.enseignantJournee));
      expect(find.text(t.compte.espaceBureau), findsNothing);
    });

    testWidgets('avec eleves.voir : il entre, la barre ne montre que sa '
        'rubrique, /admin/equipe le renvoie avec une phrase', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(
        tester,
        RoutesGestionEleves.eleves,
        caps: const <CapaciteDirection>[CapaciteDirection.elevesVoir],
      );
      expect(chemin(r), startsWith(RoutesGestionEleves.eleves));
      expect(find.text(t.nav.admin.elevesFamilles), findsWidgets);
      for (final String libelle in <String>[
        t.nav.admin.inscriptions,
        t.nav.admin.classes,
        t.nav.admin.equipe,
        t.nav.admin.finance,
        t.nav.admin.configuration,
        t.nav.admin.securite,
        t.nav.admin.operations,
        t.nav.admin.pedagogie,
      ]) {
        expect(find.text(libelle), findsNothing, reason: libelle);
      }
      expect(
        find.byKey(const ValueKey<String>('bureau-restreint')),
        findsNothing,
      );

      r.go(RoutesGestionEleves.equipe);
      await tester.pumpAndSettle();
      expect(chemin(r), startsWith(RoutesGestionEleves.eleves));
      expect(
        find.byKey(const ValueKey<String>('bureau-restreint')),
        findsOneWidget,
      );
      expect(find.text(t.compte.bureauRestreintTitre), findsOneWidget);
    });

    testWidgets('/admin seul ouvre sa premiere page ; deux rubriques '
        'permises, deux entrees dans la barre', (WidgetTester tester) async {
      final GoRouter r = await monter(
        tester,
        Routes.admin,
        caps: const <CapaciteDirection>[
          CapaciteDirection.inscriptionsVoir,
          CapaciteDirection.equipeVoir,
        ],
      );
      expect(chemin(r), startsWith(RoutesGestionEleves.inscriptions));
      expect(find.text(t.nav.admin.inscriptions), findsWidgets);
      expect(find.text(t.nav.admin.equipe), findsWidgets);
      expect(find.text(t.nav.admin.elevesFamilles), findsNothing);
    });

    testWidgets('un comptable avec eleves.voir entre aussi', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(
        tester,
        RoutesGestionEleves.eleves,
        role: AppRole.accountant,
        caps: const <CapaciteDirection>[CapaciteDirection.elevesVoir],
      );
      expect(chemin(r), startsWith(RoutesGestionEleves.eleves));
    });

    Future<void> ouvrirMenuCompte(WidgetTester tester) async {
      await tester.tap(find.byType(PiedComptePanneau).first);
      await tester.pumpAndSettle();
    }

    testWidgets('« Bureau de la direction » apparait dans le menu du compte '
        'de l\'enseignant qui porte une capacite, jamais sans', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        Routes.enseignantJournee,
        caps: const <CapaciteDirection>[CapaciteDirection.elevesVoir],
      );
      await ouvrirMenuCompte(tester);
      expect(find.text(t.compte.espaceBureau), findsOneWidget);
    });

    testWidgets('sans capacite, le menu du compte n\'a pas d\'entree vers la '
        'direction', (WidgetTester tester) async {
      await monter(
        tester,
        Routes.enseignantJournee,
        caps: const <CapaciteDirection>[],
      );
      await ouvrirMenuCompte(tester);
      expect(find.text(t.compte.espaceBureau), findsNothing);
    });

    testWidgets('des capacites que aucune page ne couvre : pas d\'entree '
        'qui mene nulle part', (WidgetTester tester) async {
      await monter(
        tester,
        Routes.enseignantJournee,
        caps: const <CapaciteDirection>[CapaciteDirection.equipeInviter],
      );
      await ouvrirMenuCompte(tester);
      expect(find.text(t.compte.espaceBureau), findsNothing);
    });

    testWidgets('dans le bureau, « Mon espace enseignant » ramene a la '
        'journee', (WidgetTester tester) async {
      final GoRouter r = await monter(
        tester,
        RoutesGestionEleves.eleves,
        caps: const <CapaciteDirection>[CapaciteDirection.elevesVoir],
      );
      await ouvrirMenuCompte(tester);
      expect(find.text(t.compte.monEspaceEnseignant), findsOneWidget);
      await tester.tap(find.text(t.compte.monEspaceEnseignant));
      await tester.pumpAndSettle();
      expect(chemin(r), startsWith(Routes.enseignantJournee));
    });

    testWidgets('un parent n\'entre jamais sur /admin/eleves', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(
        tester,
        RoutesGestionEleves.eleves,
        role: AppRole.guardian,
        caps: const <CapaciteDirection>[CapaciteDirection.elevesVoir],
      );
      expect(chemin(r), isNot(startsWith(RoutesGestionEleves.eleves)));
    });
  });

  group('captures V1-EQUIPE-INVITER-EXISTANT bureau', () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String, Size) v in <(String, Size)>[
      ('1280', const Size(1280, 800)),
      ('390', const Size(390, 844)),
    ]) {
      testWidgets('menu-enseignant-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await monterRouteur(
          tester,
          Routes.enseignantJournee,
          source: FausseSourceSession(_session(AppRole.teacher)),
          taille: v.$2,
          surcharges: <Override>[
            portCapacitesDirectionProvider.overrideWithValue(
              FauxCapacites.liste(const <CapaciteDirection>[
                CapaciteDirection.elevesVoir,
                CapaciteDirection.inscriptionsVoir,
              ]),
            ),
          ],
        );
        await tester.pumpAndSettle();
        if (v.$2.width >= 600) {
          await tester.tap(find.byType(PiedComptePanneau).first);
          await tester.pumpAndSettle();
        }
        await capturerVue(tester, 'bureau-enseignant-entree-${v.$1}');
      });
      testWidgets('bureau-enseignant-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        final GoRouter r = await monterRouteur(
          tester,
          RoutesGestionEleves.equipe,
          source: FausseSourceSession(_session(AppRole.teacher)),
          taille: v.$2,
          surcharges: <Override>[
            portCapacitesDirectionProvider.overrideWithValue(
              FauxCapacites.liste(const <CapaciteDirection>[
                CapaciteDirection.elevesVoir,
                CapaciteDirection.inscriptionsVoir,
              ]),
            ),
          ],
        );
        await tester.pumpAndSettle();
        expect(chemin(r), startsWith(RoutesGestionEleves.inscriptions));
        await capturerVue(tester, 'bureau-enseignant-barre-limitee-${v.$1}');
      });
    }
  }, skip: sautSansCapture);
}
