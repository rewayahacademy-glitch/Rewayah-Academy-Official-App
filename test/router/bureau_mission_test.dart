// EQUIPE-UNE-ENTREE (30/11/2026) : un enseignant ou un comptable qui porte une
// mission active (le seul droit sur les candidatures des enseignants) ouvre les
// Candidatures, la liste et le dossier, et rien de plus. Le serveur le dit a
// part (`missionCandidatures` de `mes_capacites`), jamais par une fausse
// capacite ; chaque lecture des candidatures garde sa barriere serveur.
//   - une mission seule : la liste et un dossier s'ouvrent ; les creneaux
//     d'entretien, le travail de Praxis, l'equipe et le reste renvoient aux
//     Candidatures ; la rubrique Equipe y mene sans phrase de refus ;
//   - sans mission ni capacite : refuse, comme avant ;
//   - « Bureau de la direction » apparait dans le menu du compte.
//
// CAPTURE_DIR=docs/current/captures/E2E/EQUIPE-UNE-ENTREE flutter test \
//   test/router/bureau_mission_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/piece_candidature.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/porte_bureau.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/core/widgets/nav_shell.dart'
    show NavShell, PiedComptePanneau;
import 'package:rewayah_academy/features/compte/espaces_compte.dart';

import '../capture/outil_capture.dart';
import '../fixtures/candidature/faux_candidatures_direction.dart';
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

const CapacitesDirection _mission = CapacitesDirection(
  missionCandidatures: true,
);

String? _va(AppRole role, String chemin, {CapacitesDirection? caps}) =>
    deciderRedirection(
      session: _session(role),
      cheminDemande: chemin,
      maintenant: DateTime.utc(2026, 11, 30, 10),
      capacitesBureau: caps,
    );

String chemin(GoRouter r) => r.routeInformationProvider.value.uri.toString();

/// Le port des candidatures tel que le serveur le servirait a un porteur de
/// mission : seulement le dossier de son perimetre (le serveur filtre).
FauxCandidaturesDirection _candidatures() => FauxCandidaturesDirection(
  lignes: <LigneCandidature>[
    ligneTest(
      id: 'm2',
      nom: 'Candidat Essai',
      etape: EtapeCandidature.verifications,
      etat: EtatCandidature.entretienAPlanifier,
      genre: 'male',
    ),
  ],
);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('redirection', () {
    const String restreint = '?$parametreBureauRestreint=1';
    final String dossier = Routes.adminPersonnesCandidaturePour('CAND-0001');

    test('une mission seule ouvre la liste et un dossier des candidatures', () {
      expect(
        _va(AppRole.teacher, Routes.adminPersonnesCandidatures, caps: _mission),
        isNull,
      );
      expect(_va(AppRole.teacher, dossier, caps: _mission), isNull);
      expect(_va(AppRole.accountant, dossier, caps: _mission), isNull);
    });

    test('et rien de plus : creneaux, Praxis, eleves, finance renvoient aux '
        'Candidatures avec la phrase', () {
      for (final String c in <String>[
        Routes.adminPersonnesCreneauxEntretien,
        Routes.adminPersonnesTravailPraxis,
        RoutesGestionEleves.eleves,
        RoutesGestionEleves.inscriptions,
        Routes.adminFinance,
        Routes.adminPersonnesEnseignants,
      ]) {
        expect(
          _va(AppRole.teacher, c, caps: _mission),
          '${Routes.adminPersonnesCandidatures}$restreint',
          reason: c,
        );
      }
    });

    test('la rubrique Equipe et la porte /admin menent aux Candidatures sans '
        'phrase', () {
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.equipe, caps: _mission),
        Routes.adminPersonnesCandidatures,
      );
      expect(
        _va(AppRole.teacher, Routes.adminPersonnes, caps: _mission),
        Routes.adminPersonnesCandidatures,
      );
      expect(
        _va(AppRole.teacher, Routes.admin, caps: _mission),
        Routes.adminPersonnesCandidatures,
      );
    });

    test('sans mission ni capacite, refuse comme avant ; une capacite seule '
        'n\'ouvre pas les candidatures', () {
      final String racine = Routes.racinePour(AppRole.teacher);
      expect(
        _va(
          AppRole.teacher,
          Routes.adminPersonnesCandidatures,
          caps: CapacitesDirection.aucune,
        ),
        racine,
      );
      final CapacitesDirection eleves = CapacitesDirection(
        codes: <String>{CapaciteDirection.elevesVoir.code},
      );
      expect(
        _va(AppRole.teacher, Routes.adminPersonnesCandidatures, caps: eleves),
        '${RoutesGestionEleves.eleves}$restreint',
      );
    });

    test('une mission et une capacite : les deux pages s\'ouvrent', () {
      final CapacitesDirection deux = CapacitesDirection(
        codes: <String>{CapaciteDirection.elevesVoir.code},
        missionCandidatures: true,
      );
      expect(
        _va(AppRole.teacher, RoutesGestionEleves.eleves, caps: deux),
        isNull,
      );
      expect(_va(AppRole.teacher, dossier, caps: deux), isNull);
      expect(premierePageBureau(deux), RoutesGestionEleves.eleves);
    });

    test('un parent n\'entre jamais, meme avec une mission sous les yeux', () {
      expect(
        _va(
          AppRole.guardian,
          Routes.adminPersonnesCandidatures,
          caps: _mission,
        ),
        Routes.accesRefuse,
      );
    });

    test('l\'entree « Bureau de la direction » et la barre suivent la '
        'mission', () {
      expect(entreeBureauDeLaDirection(_mission), isNotNull);
      expect(premierePageBureau(_mission), Routes.adminPersonnesCandidatures);
      expect(domainesDuBureau(_mission), <AdminDomaine>[AdminDomaine.equipe]);
      expect(
        sousLiensDuBureau(
          _mission,
          sousLiensAdmin(),
        )[AdminDomaine.equipe]!.map((SousLien l) => l.chemin),
        <String>[Routes.adminPersonnesCandidatures],
      );
    });
  });

  group('navigation', () {
    Future<GoRouter> monter(
      WidgetTester tester,
      String depart, {
      CapacitesDirection caps = _mission,
      Size taille = const Size(1440, 900),
    }) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        depart,
        source: FausseSourceSession(_session(AppRole.teacher)),
        taille: taille,
        surcharges: <Override>[
          portCapacitesDirectionProvider.overrideWithValue(
            FauxCapacites.valeur(caps),
          ),
          portCandidaturesDirectionProvider.overrideWithValue(_candidatures()),
        ],
      );
      await tester.pumpAndSettle();
      return routeur;
    }

    testWidgets('un enseignant porteur de mission entre sur les Candidatures ; '
        'la barre ne montre que l\'Equipe', (WidgetTester tester) async {
      final GoRouter r = await monter(tester, Routes.admin);
      expect(chemin(r), startsWith(Routes.adminPersonnesCandidatures));
      expect(find.text('Candidat Essai'), findsWidgets);
      expect(find.text(t.nav.admin.equipe), findsWidgets);
      for (final String libelle in <String>[
        t.nav.admin.inscriptions,
        t.nav.admin.elevesFamilles,
        t.nav.admin.classes,
        t.nav.admin.finance,
      ]) {
        expect(find.text(libelle), findsNothing, reason: libelle);
      }
      r.go(RoutesGestionEleves.equipe);
      await tester.pumpAndSettle();
      expect(chemin(r), startsWith(Routes.adminPersonnesCandidatures));
      expect(
        find.byKey(const ValueKey<String>('bureau-restreint')),
        findsNothing,
      );
    });

    testWidgets('« Bureau de la direction » apparait dans le menu du compte', (
      WidgetTester tester,
    ) async {
      await monter(tester, Routes.enseignantJournee);
      await tester.tap(find.byType(PiedComptePanneau).first);
      await tester.pumpAndSettle();
      expect(find.text(t.compte.espaceBureau), findsOneWidget);
    });
  });

  // H5-H6 (17/12/2026) : STU-3 et FAM-6 pour le collaborateur. Le contexte
  // est ecrit, le retour ne fait jamais quitter le bureau ni y entrer, une
  // page commune ouverte depuis le bureau y reste.
  group('H5-H6 contextes du collaborateur', () {
    Future<GoRouter> monter(
      WidgetTester tester,
      String depart, {
      Size taille = const Size(1440, 900),
    }) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        depart,
        source: FausseSourceSession(_session(AppRole.teacher)),
        taille: taille,
        surcharges: <Override>[
          portCapacitesDirectionProvider.overrideWithValue(
            FauxCapacites.valeur(_mission),
          ),
          portCandidaturesDirectionProvider.overrideWithValue(_candidatures()),
        ],
      );
      await tester.pumpAndSettle();
      return routeur;
    }

    EspaceTravail? actif(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
            .read(espacesCompteProvider)
            .actif;

    testWidgets('STU-3 / FAM-6 : a la racine du bureau, le retour du systeme '
        'reste sur place et aucune fleche de retour n est posee', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(tester, Routes.admin);
      expect(chemin(r), Routes.adminPersonnesCandidatures);
      expect(find.byType(AdminShell), findsOneWidget);
      expect(find.byType(DisqueRetour), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(chemin(r), Routes.adminPersonnesCandidatures);
      expect(find.byType(AdminShell), findsOneWidget);
      expect(find.byType(NavShell), findsNothing);
    }, variant: TargetPlatformVariant.all());

    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      testWidgets('STU-3 (${taille.width.toInt()}) : le contexte est ecrit, '
          'dans le bureau comme dans l espace de l enseignant', (
        WidgetTester tester,
      ) async {
        final GoRouter r = await monter(tester, Routes.admin, taille: taille);
        expect(chemin(r), Routes.adminPersonnesCandidatures);
        expect(find.text(t.compte.espaceBureau), findsWidgets);
        expect(actif(tester), EspaceTravail.bureau);

        r.go(Routes.enseignantJournee);
        await tester.pumpAndSettle();
        expect(find.byType(NavShell), findsOneWidget);
        expect(actif(tester), EspaceTravail.enseignement);
        if (taille.width >= 1280) {
          expect(
            tester.widget<Text>(find.byKey(PiedComptePanneau.cleContexte)).data,
            libelleEspace(EspaceTravail.enseignement),
          );
        }
      });
    }

    testWidgets('STU-2 : une page non confiee, atteinte par son adresse, '
        'mene a la premiere page de la mission avec « pas dans vos '
        'missions », jamais une erreur', (WidgetTester tester) async {
      final GoRouter r = await monter(
        tester,
        Routes.adminPersonnesCreneauxEntretien,
      );
      expect(chemin(r), startsWith(Routes.adminPersonnesCandidatures));
      expect(find.text(t.compte.bureauHorsMissionsTitre), findsOneWidget);
      expect(find.text(t.compte.bureauRestreintTitre), findsNothing);
      expect(find.text('Candidat Essai'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('STU-3 : Mon compte ouvert depuis le bureau reste dans le '
        'bureau ; depuis l espace de l enseignant, dans son espace', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(tester, Routes.admin);
      r.go(Routes.compte);
      await tester.pumpAndSettle();
      expect(chemin(r), Routes.compte);
      expect(find.byType(AdminShell), findsOneWidget);
      expect(find.byType(NavShell), findsNothing);
      expect(actif(tester), EspaceTravail.bureau);

      r.go(Routes.enseignantJournee);
      await tester.pumpAndSettle();
      r.go(Routes.compte);
      await tester.pumpAndSettle();
      expect(find.byType(NavShell), findsOneWidget);
      expect(find.byType(AdminShell), findsNothing);
      expect(actif(tester), EspaceTravail.enseignement);
    });

    testWidgets('FAM-6 (navigateur) : le retour du navigateur ne passe ni du '
        'bureau a l espace de l enseignant, ni par une page commune', (
      WidgetTester tester,
    ) async {
      RetourFermeFeuille.installer();
      RetourFermeFeuille.gardeContextes = true;
      addTearDown(() {
        RetourFermeFeuille.gardeContextes = false;
        RetourFermeFeuille.desinstaller();
      });
      final GoRouter r = await monter(tester, Routes.enseignantJournee);
      // Le selecteur du cercle Compte mene au bureau (un `go`).
      r.go(Routes.adminPersonnesCandidatures);
      await tester.pumpAndSettle();
      expect(
        await tester.binding.handlePushRoute(Routes.enseignantJournee),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(chemin(r), Routes.adminPersonnesCandidatures);
      expect(find.byType(AdminShell), findsOneWidget);

      // Le Compte ouvert depuis le bureau, puis retour vers l'espace de
      // l'enseignant : refuse aussi (le Compte est dans le bureau).
      r.go(Routes.compte);
      await tester.pumpAndSettle();
      await tester.binding.handlePushRoute(Routes.enseignantJournee);
      await tester.pumpAndSettle();
      expect(chemin(r), Routes.compte);
      expect(find.byType(AdminShell), findsOneWidget);

      // Dans le bureau, le retour garde ses six lois.
      await tester.binding.handlePushRoute(Routes.adminPersonnesCandidatures);
      await tester.pumpAndSettle();
      expect(chemin(r), Routes.adminPersonnesCandidatures);
    });
  });

  // CAPTURE_DIR=docs/current/captures/E2E/H5-H6-CONTEXTES flutter test \
  //   test/router/bureau_mission_test.dart --plain-name 'captures H5-H6'
  group('captures H5-H6', () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String, Size) v in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
      ('1440', const Size(1440, 900)),
    ]) {
      Future<GoRouter> monter(WidgetTester tester, String depart) async {
        masquerRubanDebug();
        final GoRouter r = await monterRouteur(
          tester,
          depart,
          source: FausseSourceSession(_session(AppRole.teacher)),
          taille: v.$2,
          surcharges: <Override>[
            portCapacitesDirectionProvider.overrideWithValue(
              FauxCapacites.valeur(_mission),
            ),
            // Comme en production : la piece se lit au serveur (ici, la
            // lecture refuse, comme le serveur refuse une mission).
            lirePieceCandidatureProvider.overrideWithValue(
              (String _) => Future<PieceCandidature?>.error(
                StateError('piece refusee a une mission'),
              ),
            ),
            portCandidaturesDirectionProvider.overrideWithValue(
              FauxCandidaturesDirection(
                lignes: _candidatures().lignes,
                details: <DetailCandidature>[
                  detailTest(
                    id: 'm2',
                    nom: 'Candidat Essai',
                    etape: EtapeCandidature.verifications,
                    etat: EtatCandidature.entretienAPlanifier,
                  ),
                ],
              ),
            ),
          ],
        );
        await tester.pumpAndSettle();
        return r;
      }

      testWidgets('bureau-${v.$1}', (WidgetTester tester) async {
        await monter(tester, Routes.admin);
        await capturerVue(tester, 'h5-bureau-candidatures-${v.$1}');
      });
      testWidgets('compte-bureau-${v.$1}', (WidgetTester tester) async {
        final GoRouter r = await monter(tester, Routes.admin);
        r.go(Routes.compte);
        await tester.pumpAndSettle();
        await capturerVue(tester, 'h5-bureau-compte-${v.$1}');
      });
      testWidgets('espace-enseignant-${v.$1}', (WidgetTester tester) async {
        await monter(tester, Routes.enseignantJournee);
        await capturerVue(tester, 'h5-espace-enseignant-${v.$1}');
        if (v.$2.width >= 600) {
          await tester.tap(find.byType(PiedComptePanneau).first);
          await tester.pumpAndSettle();
          await capturerVue(tester, 'h5-espace-enseignant-menu-${v.$1}');
        }
      });
      testWidgets('dossier-${v.$1}', (WidgetTester tester) async {
        await monter(
          tester,
          Routes.adminPersonnesCandidaturePour('CAND-0000M2'),
        );
        expect(
          find.text(
            t.admin.candidatures.detail.pieceDirection,
            skipOffstage: false,
          ),
          findsOneWidget,
        );
        await capturerVue(tester, 'h5-bureau-dossier-${v.$1}');
      });
    }
  }, skip: sautSansCapture);

  group('captures EQUIPE-UNE-ENTREE bureau', () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String, Size) v in <(String, Size)>[
      ('1440', const Size(1440, 900)),
      ('390', const Size(390, 844)),
    ]) {
      testWidgets('bureau-mission-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        final GoRouter r = await monterRouteur(
          tester,
          Routes.admin,
          source: FausseSourceSession(_session(AppRole.teacher)),
          taille: v.$2,
          surcharges: <Override>[
            portCapacitesDirectionProvider.overrideWithValue(
              FauxCapacites.valeur(_mission),
            ),
            portCandidaturesDirectionProvider.overrideWithValue(
              _candidatures(),
            ),
          ],
        );
        await tester.pumpAndSettle();
        expect(chemin(r), startsWith(Routes.adminPersonnesCandidatures));
        expect(find.text('Candidat Essai'), findsWidgets);
        await capturerVue(tester, 'bureau-enseignant-mission-${v.$1}');
      });
      testWidgets('menu-mission-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await monterRouteur(
          tester,
          Routes.enseignantJournee,
          source: FausseSourceSession(_session(AppRole.teacher)),
          taille: v.$2,
          surcharges: <Override>[
            portCapacitesDirectionProvider.overrideWithValue(
              FauxCapacites.valeur(_mission),
            ),
          ],
        );
        await tester.pumpAndSettle();
        if (v.$2.width >= 600) {
          await tester.tap(find.byType(PiedComptePanneau).first);
          await tester.pumpAndSettle();
        }
        await capturerVue(tester, 'bureau-enseignant-mission-entree-${v.$1}');
      });
    }
  }, skip: sautSansCapture);
}
