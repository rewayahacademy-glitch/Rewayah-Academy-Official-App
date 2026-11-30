// G3 bis (29/11/2026), puis EQUIPE-UNE-ENTREE (30/11/2026) : la section
// « Missions de recrutement » de l'Equipe de la direction ne garde que les
// missions elles-memes (« Nouvelle mission », « Archiver »), repliee. Plus de
// « Accorder une mission » ni de liste de tous les comptes, plus de liste de
// porteurs (ils sont dans la liste des collaborateurs). Etats : vide, erreur,
// hors ligne, repliee puis depliee, feuilles qui s'ouvrent, lecture des
// reponses du serveur.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/equipe/modeles_equipe.dart';
import 'package:rewayah_academy/core/equipe/port_equipe.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/section_missions.dart';

import '../../support/monter_recrutement.dart';
import '../admin_equipe/faux_equipe.dart';

Future<void> _monter(
  WidgetTester tester, {
  required PortEquipe port,
  bool horsLigne = false,
  double largeur = 360,
  double hauteur = 800,
}) => monterRecrutement(
  tester,
  chemin: Routes.adminPersonnesEquipe,
  ecran: (_) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SectionMissionsRecrutement(horsLigne: horsLigne),
    ),
  ),
  surcharges: <Override>[portEquipeProvider.overrideWithValue(port)],
  largeur: largeur,
  hauteur: hauteur,
);

Future<void> _deplier(WidgetTester tester) async {
  await tester.ensureVisible(find.text(t.admin.equipe.deplierMissions));
  await tester.tap(find.text(t.admin.equipe.deplierMissions));
  await laisser(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('repliee : le titre, le nombre, la phrase ; ni porteur ni '
      '« Accorder une mission »', (WidgetTester tester) async {
    await _monter(
      tester,
      port: FauxEquipe(
        attributionsRendues: <Attribution>[attributionKarim],
        missionsRendues: const <Mission>[missionLecture],
      ),
    );
    expect(find.text(t.ge.equipe.liens.missions), findsOneWidget);
    expect(find.text(t.ge.equipe.uneEntree.section.phrase), findsOneWidget);
    expect(find.text('Karim'), findsNothing);
    expect(find.text(t.admin.equipe.accorder), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('equipe-mission-m1')),
      findsNothing,
    );
    expect(find.byKey(SectionMissionsRecrutement.cleNouvelle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('depliee : « Nouvelle mission » et les missions', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(missionsRendues: const <Mission>[missionLecture]),
    );
    await _deplier(tester);
    expect(
      find.byKey(const ValueKey<String>('equipe-mission-m1')),
      findsOneWidget,
    );
    expect(find.byKey(SectionMissionsRecrutement.cleNouvelle), findsOneWidget);
    expect(find.textContaining('Lecture des candidatures'), findsWidgets);
  });

  testWidgets('vide : la phrase qui dit quoi faire', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: FauxEquipe());
    await _deplier(tester);
    expect(find.text(t.admin.equipe.aucuneMission), findsOneWidget);
  });

  testWidgets('erreur : un etat d\'erreur, jamais un vide', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: FauxEquipe(erreur: Exception('x')));
    await _deplier(tester);
    expect(find.text(t.admin.equipe.aucuneMission), findsNothing);
    expect(find.byType(SectionMissionsRecrutement), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hors ligne : aucune commande', (WidgetTester tester) async {
    await _monter(
      tester,
      port: FauxEquipe(missionsRendues: const <Mission>[missionLecture]),
      horsLigne: true,
    );
    await _deplier(tester);
    expect(
      find.byKey(const ValueKey<String>('equipe-mission-m1')),
      findsOneWidget,
    );
    // Un geste qui ne peut pas aboutir n'est pas rendu, il n'est pas grise.
    expect(find.byKey(SectionMissionsRecrutement.cleNouvelle), findsNothing);
    expect(find.byType(MenuActions), findsNothing);
  });

  testWidgets('« Nouvelle mission » ouvre sa feuille', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: FauxEquipe());
    await _deplier(tester);
    await tester.tap(find.byKey(SectionMissionsRecrutement.cleNouvelle));
    await laisser(tester);
    expect(find.text(t.admin.equipe.feuille.mission.titre), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('archiver : le menu d\'une mission ouvre la feuille a motif', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(missionsRendues: const <Mission>[missionLecture]),
    );
    await _deplier(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('equipe-mission-m1')),
    );
    await laisser(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('equipe-mission-m1')),
        matching: find.byType(MenuActions),
      ),
    );
    await laisser(tester);
    await tester.tap(find.text(t.admin.equipe.menu.archiver).last);
    await laisser(tester);
    expect(find.text(t.admin.equipe.feuille.archiver.titre), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  group('lecture des reponses du serveur', () {
    test('une attribution illisible est ecartee, pas devinee', () {
      expect(Attribution.depuisJson(<String, Object?>{'id': 'a'}), isNull);
      expect(Mission.depuisJson('x'), isNull);
      expect(InvitationAssocie.depuisJson(<String, Object?>{}), isNull);
    });

    test('un statut d\'invitation inconnu donne null', () {
      expect(
        ResultatInvitation.depuisJson(<String, Object?>{'statut': 'zzz'}),
        isNull,
      );
      expect(
        ResultatInvitation.depuisJson(<String, Object?>{
          'statut': 'deja_invite',
        })?.statut,
        StatutInvitation.dejaInvite,
      );
    });
  });
}
