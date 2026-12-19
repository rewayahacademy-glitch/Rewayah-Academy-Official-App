// GESTION-ELEVES, V1-E-EQUIPE : la page « Equipe de la direction » et la page
// d'un collaborateur, par le VRAI routeur (coque d'administration comprise),
// avec le faux port. Puis les captures R3.
//
// CAPTURE_DIR=docs/current/captures/E2E/GE-E-EQUIPE flutter test \
//   test/features/admin_equipe_direction/equipe_direction_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/equipe/modeles_equipe.dart';
import 'package:rewayah_academy/core/equipe/port_equipe.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_equipe_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/collaborateur_page.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/equipe_direction_page.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_equipe_direction.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../admin_equipe/faux_equipe.dart';

/// Un collaborateur qui voit l'equipe, sans plus.
FauxCapacites _voirSeulement() =>
    FauxCapacites.liste(<CapaciteDirection>[CapaciteDirection.equipeVoir]);

Future<void> _monter(
  WidgetTester tester,
  FauxEquipeDirection port,
  String chemin, {
  FauxCapacites? capacites,
  PortEquipe? equipe,
  Size taille = const Size(1440, 900),
  bool arabe = false,
  ThemeMode theme = ThemeMode.light,
  bool horsLigne = false,
}) async {
  await monterRouteur(
    tester,
    chemin,
    source: FausseSourceSession(sessionActive(AppRole.admin)),
    taille: taille,
    themeMode: theme,
    direction: arabe ? TextDirection.rtl : null,
    surcharges: <Override>[
      portEquipeDirectionProvider.overrideWithValue(port),
      if (equipe != null) portEquipeProvider.overrideWithValue(equipe),
      portCapacitesDirectionProvider.overrideWithValue(
        capacites ?? FauxCapacites.toutes(),
      ),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    ],
  );
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _valider(WidgetTester tester) async {
  final Finder f = find.byKey(
    const ValueKey<String>('equipe-direction-valider'),
  );
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('page Equipe', () {
    testWidgets('liste les collaborateurs, les invitations et les alertes', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(
          invitations: <InvitationCollaborateur>[invitationDeTest],
        ),
        RoutesGestionEleves.equipe,
      );
      expect(find.byType(EquipeDirectionPage), findsOneWidget);
      expect(find.text('Sara Test'), findsOneWidget);
      expect(find.text('Omar Test'), findsOneWidget);
      expect(find.textContaining('yasmine@example.test'), findsOneWidget);
      expect(find.text('Une demande d\'inscription arrive'), findsOneWidget);
      expect(find.byKey(EquipeDirectionPage.cleInviter), findsOneWidget);
      // « Mes dossiers » : les familles de la personne connectee.
      expect(
        find.byKey(const ValueKey<String>('equipe-mon-dossier-f-1')),
        findsOneWidget,
      );
      // Une alerte que le serveur dit inactive le dit a l'ecran.
      expect(find.textContaining('Sans effet pour l'), findsOneWidget);
      // Le lien vers les contacts masques, pour qui a la capacite.
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-contacts-masques')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('missions de recrutement : l\'ancienne page y est fondue ; '
        'EQUIPE-UNE-ENTREE : repliee, sans « Accorder une mission » ni liste '
        'de porteurs', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipe,
        equipe: FauxEquipe(
          attributionsRendues: <Attribution>[attributionKarim],
          missionsRendues: const <Mission>[missionLecture],
        ),
      );
      expect(
        find.byKey(
          const ValueKey<String>('equipe-section-missions-recrutement'),
        ),
        findsOneWidget,
      );
      // Une seule porte pour donner des droits : « Inviter une personne ».
      expect(
        find.byKey(const ValueKey<String>('equipe-accorder')),
        findsNothing,
      );
      expect(find.text(t.admin.equipe.accorder), findsNothing);
      // Les porteurs sont dans la liste des collaborateurs (serveur), plus
      // dans la section du bas.
      expect(find.text('Karim'), findsNothing);
      expect(find.byKey(EquipeDirectionPage.cleInviter), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans etre super administrateur, pas de section missions', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipe,
        capacites: _voirSeulement(),
        equipe: FauxEquipe(
          attributionsRendues: <Attribution>[attributionKarim],
        ),
      );
      expect(
        find.byKey(
          const ValueKey<String>('equipe-section-missions-recrutement'),
        ),
        findsNothing,
      );
    });

    testWidgets('l\'ancienne adresse redirige vers /admin/equipe', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxEquipeDirection(), Routes.adminPersonnesEquipe);
      expect(find.byType(EquipeDirectionPage), findsOneWidget);
    });

    testWidgets('un clic sur un collaborateur ouvre sa page', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxEquipeDirection(), RoutesGestionEleves.equipe);
      await tester.tap(
        find.byKey(const ValueKey<String>('equipe-collaborateur-p-sara')),
      );
      for (int i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CollaborateurPage), findsOneWidget);
    });

    testWidgets('sans equipe.inviter, pas de bouton Inviter ; sans '
        'equipe.notifications, les alertes ne se reglent pas', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipe,
        capacites: _voirSeulement(),
      );
      expect(find.byKey(EquipeDirectionPage.cleInviter), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('equipe-alerte-admission_recue')),
        findsNothing,
      );
      expect(find.textContaining('Régler les alertes'), findsWidgets);
    });

    testWidgets('sans equipe.voir, la page dit qu\'elle est reservee', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipe,
        capacites: FauxCapacites.aucune(),
      );
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-droits')),
        findsOneWidget,
      );
      expect(find.text('Sara Test'), findsNothing);
    });

    testWidgets('vide : une phrase qui dit quoi faire', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(collaborateurs: <Collaborateur>[]),
        RoutesGestionEleves.equipe,
      );
      expect(find.text('Aucun collaborateur pour l\'instant'), findsOneWidget);
      expect(find.text('Aucune invitation en cours.'), findsOneWidget);
    });

    testWidgets('chargement : un squelette, puis le contenu', (
      WidgetTester tester,
    ) async {
      final Completer<void> retenue = Completer<void>();
      await _monter(
        tester,
        FauxEquipeDirection(retenue: retenue),
        RoutesGestionEleves.equipe,
      );
      expect(find.text('Sara Test'), findsNothing);
      retenue.complete();
      for (int i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('erreur : la page ne montre pas de collaborateur', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(
          erreurLecture: const CapaciteIndisponible('GE-EQUIPE'),
        ),
        RoutesGestionEleves.equipe,
      );
      expect(find.text('Sara Test'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hors ligne : aucune commande', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipe,
        horsLigne: true,
      );
      expect(find.byKey(EquipeDirectionPage.cleInviter), findsNothing);
      expect(find.text('Sara Test'), findsOneWidget);
    });

    testWidgets('inviter : le geste part avec les valeurs par defaut (null)', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection();
      await _monter(tester, port, RoutesGestionEleves.equipe);
      await tester.tap(find.byKey(EquipeDirectionPage.cleInviter));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Le chemin « Une nouvelle personne » : l'adresse, comme avant.
      await tester.tap(
        find.byKey(const ValueKey<String>('equipe-direction-chemin-nouvelle')),
      );
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-courriel')),
        'nouvelle@example.test',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-nom')),
        'Nour',
      );
      await _valider(tester);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(port.gestes, hasLength(1));
      expect(port.gestes.single.nom, 'inviter');
      expect(port.gestes.single.valeurs['courriel'], 'nouvelle@example.test');
      expect(port.gestes.single.valeurs['capacites'], isNull);
      expect(port.gestes.single.valeurs['cle'], isA<String>());
    });
  });

  group('H19-G (direction S2-13) : la fiche d un collaborateur', () {
    testWidgets('s empile sur l equipe ; sa fleche rend la liste', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxEquipeDirection(), RoutesGestionEleves.equipe);
      final Finder sara = find.text('Sara Test');
      await tester.ensureVisible(sara);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(sara);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CollaborateurPage), findsOneWidget);
      // Avant H19-G : la fiche remplacait la liste.
      expect(
        GoRouter.of(tester.element(find.byType(CollaborateurPage))).canPop(),
        isTrue,
      );
      await tester.tap(find.byType(DisqueRetour).last);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CollaborateurPage), findsNothing);
      expect(find.byType(EquipeDirectionPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('page collaborateur', () {
    Future<void> ouvrir(
      WidgetTester tester,
      FauxEquipeDirection port, {
      Size taille = const Size(1440, 2600),
      FauxCapacites? capacites,
    }) => _monter(
      tester,
      port,
      RoutesGestionEleves.collaborateurPour('p-sara'),
      taille: taille,
      capacites: capacites,
    );

    testWidgets('classe les capacites par rubrique, avec valeur par defaut et '
        'decisions', (WidgetTester tester) async {
      await ouvrir(tester, FauxEquipeDirection());
      expect(find.byType(CollaborateurPage), findsOneWidget);
      // Les neuf rubriques du catalogue.
      for (final String r in <String>[
        'Inscriptions',
        'Élèves et familles',
        'Classes',
        'Évaluation',
        'Argent',
        'Messages',
        'Équipe',
        'Comptes',
        'Réglages',
      ]) {
        expect(find.text(r), findsWidgets, reason: r);
      }
      // Une capacite donnee dit qui l'a donnee et sa valeur par defaut.
      expect(
        find.textContaining('Donnée par Direction D., le 20/11/2026'),
        findsNWidgets(2),
      );
      expect(find.textContaining('Par défaut\u00a0: non'), findsWidgets);
      expect(find.textContaining('Par défaut\u00a0: oui'), findsWidgets);
      // Chaque capacite du catalogue a sa ligne.
      for (final RubriqueCapacites r in catalogueDeTest) {
        for (final CapaciteCatalogue c in r.capacites) {
          expect(
            find.byKey(ValueKey<String>('capacite-${c.code}')),
            findsOneWidget,
            reason: c.code,
          );
        }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('une capacite non delegable ou pas encore ouverte n\'a pas de '
        'case', (WidgetTester tester) async {
      await ouvrir(tester, FauxEquipeDirection());
      expect(find.text('Réservée au super administrateur'), findsWidgets);
      expect(find.text('Bientôt'), findsWidgets);
    });

    testWidgets('cocher accumule, enregistrer envoie UN geste avec un motif', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection();
      await ouvrir(tester, port);
      expect(find.byKey(CollaborateurPage.cleEnregistrer), findsNothing);
      // On retire une capacite par defaut : `inscriptions.voir`.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('capacite-inscriptions.voir')),
          matching: find.byType(CaseACocher),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(CollaborateurPage.cleEnregistrer), findsOneWidget);
      expect(
        find.textContaining('Changements non enregistrés\u00a0: 1'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(CollaborateurPage.cleEnregistrer));
      await tester.tap(find.byKey(CollaborateurPage.cleEnregistrer));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Sans motif : rien ne part.
      await _valider(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(port.gestes, isEmpty);
      expect(
        find.text('Écrivez un motif d\'au moins 3 signes.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-motif')),
        'Plus besoin de voir les demandes',
      );
      await _valider(tester);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(port.gestes, hasLength(1));
      final GesteRecu g = port.gestes.single;
      expect(g.nom, 'regler');
      expect(g.valeurs['profil'], 'p-sara');
      expect(g.valeurs['accordees'], isEmpty);
      expect(g.valeurs['retirees'], <String>['inscriptions.voir']);
      expect(g.valeurs['motif'], 'Plus besoin de voir les demandes');
    });

    testWidgets('sans equipe.capacites, la liste se lit sans case', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, FauxEquipeDirection(), capacites: _voirSeulement());
      expect(find.text('Oui'), findsWidgets);
      expect(find.text('Non'), findsWidgets);
      expect(find.byKey(CollaborateurPage.cleEnregistrer), findsNothing);
    });

    testWidgets('collaborateur introuvable : une phrase et un retour', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.collaborateurPour('inconnu'),
      );
      expect(
        find.byKey(const ValueKey<String>('collaborateur-introuvable')),
        findsOneWidget,
      );
    });

    testWidgets('dossiers attribues, alertes recues et ce que la direction '
        'garde', (WidgetTester tester) async {
      await ouvrir(tester, FauxEquipeDirection());
      expect(find.text('Famille Exemple'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('garde-argent.encaisser')),
        findsOneWidget,
      );
      // Sara a `inscriptions.decider` par defaut : elle recoit l'alerte.
      expect(
        find.byKey(const ValueKey<String>('alerte-recue-admission_recue')),
        findsOneWidget,
      );
      // Elle n'a pas `messages.signalements_contact`.
      expect(
        find.byKey(const ValueKey<String>('alerte-recue-fuite_signalee')),
        findsNothing,
      );
    });
  });

  group('captures GE-E-EQUIPE', () {
    setUpAll(chargerPolicesDuDepot);
    final List<(String, Size, AppLocale, ThemeMode)> vues =
        <(String, Size, AppLocale, ThemeMode)>[
          ('fr-1440', const Size(1440, 900), AppLocale.fr, ThemeMode.light),
          ('fr-1280', const Size(1280, 800), AppLocale.fr, ThemeMode.light),
          ('fr-390', const Size(390, 844), AppLocale.fr, ThemeMode.light),
          ('ar-390', const Size(390, 844), AppLocale.ar, ThemeMode.light),
          ('sombre-1440', const Size(1440, 900), AppLocale.fr, ThemeMode.dark),
        ];
    for (final (String, Size, AppLocale, ThemeMode) v in vues) {
      testWidgets('equipe-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(v.$3));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await _monter(
          tester,
          FauxEquipeDirection(
            invitations: <InvitationCollaborateur>[invitationDeTest],
          ),
          RoutesGestionEleves.equipe,
          taille: v.$2,
          arabe: v.$3 == AppLocale.ar,
          theme: v.$4,
        );
        await capturerVue(tester, 'equipe-${v.$1}');
      });
      testWidgets('collaborateur-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(v.$3));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await _monter(
          tester,
          FauxEquipeDirection(),
          RoutesGestionEleves.collaborateurPour('p-sara'),
          taille: v.$2,
          arabe: v.$3 == AppLocale.ar,
          theme: v.$4,
        );
        await capturerVue(tester, 'collaborateur-${v.$1}');
      });
    }
    testWidgets('collaborateur-fr-1440-liste-entiere', (
      WidgetTester tester,
    ) async {
      masquerRubanDebug();
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.collaborateurPour('p-sara'),
        taille: const Size(1440, 3200),
      );
      await capturerVue(tester, 'collaborateur-fr-1440-liste-entiere');
    });
  }, skip: sautSansCapture);
}
