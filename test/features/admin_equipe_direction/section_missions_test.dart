// G3 bis (29/11/2026) : les cas de l'ancien `equipe_page_test.dart` (BE-2b) qui
// survivent dans la section « Missions de recrutement » de l'Equipe de la
// direction, avec le meme port factice (`FauxEquipe`) et les memes attentes :
// contenu, position du premier nom (< 300 points a 360 x 800), vide, erreur,
// hors ligne, missions repliees puis depliees, feuilles qui s'ouvrent, lecture
// des reponses du serveur. Ajouts : « Retirer » et « Archiver » ouvrent leur
// feuille a motif, « Voir le detail » ouvre le detail.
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

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('contenu : la personne, sa mission, son menu', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(
        attributionsRendues: <Attribution>[attributionKarim],
        missionsRendues: const <Mission>[missionLecture],
      ),
    );
    expect(find.text('Karim'), findsOneWidget);
    expect(find.textContaining('Lecture des candidatures'), findsWidgets);
    expect(find.byKey(SectionMissionsRecrutement.cleAccorder), findsOneWidget);
    expect(
      find.byKey(SectionMissionsRecrutement.cleMenuCommandes),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'le premier nom de la liste est a moins de 300 points (360 x 800)',
    (WidgetTester tester) async {
      await _monter(
        tester,
        port: FauxEquipe(attributionsRendues: <Attribution>[attributionKarim]),
      );
      final double haut = tester.getTopLeft(find.text('Karim')).dy;
      expect(haut, lessThan(300));
    },
  );

  testWidgets('vide : la phrase qui dit quoi faire', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: FauxEquipe());
    expect(find.text(t.admin.equipe.videTitre), findsOneWidget);
    expect(find.text(t.admin.equipe.videPhrase), findsOneWidget);
  });

  testWidgets('erreur : un etat d\'erreur, jamais un vide', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: FauxEquipe(erreur: Exception('x')));
    expect(find.text(t.admin.equipe.videTitre), findsNothing);
    expect(find.byType(SectionMissionsRecrutement), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hors ligne : les gestes ne sont pas proposes', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(attributionsRendues: <Attribution>[attributionKarim]),
      horsLigne: true,
    );
    expect(find.text('Karim'), findsOneWidget);
    // Un geste qui ne peut pas aboutir n'est pas rendu, il n'est pas grise.
    expect(find.byKey(SectionMissionsRecrutement.cleAccorder), findsNothing);
    expect(
      find.byKey(SectionMissionsRecrutement.cleMenuCommandes),
      findsNothing,
    );
  });

  testWidgets('les missions sont repliees, puis se deplient', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(missionsRendues: const <Mission>[missionLecture]),
    );
    expect(
      find.byKey(const ValueKey<String>('equipe-mission-m1')),
      findsNothing,
    );
    await tester.ensureVisible(find.text(t.admin.equipe.deplierMissions));
    await tester.tap(find.text(t.admin.equipe.deplierMissions));
    await laisser(tester);
    expect(
      find.byKey(const ValueKey<String>('equipe-mission-m1')),
      findsOneWidget,
    );
  });

  testWidgets('les feuilles s\'ouvrent : nouvelle mission, accorder', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(attributionsRendues: <Attribution>[attributionKarim]),
    );
    await tester.tap(find.byKey(SectionMissionsRecrutement.cleMenuCommandes));
    await laisser(tester);
    await tester.tap(find.text(t.admin.equipe.nouvelleMission).last);
    await laisser(tester);
    expect(find.text(t.admin.equipe.feuille.mission.titre), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(5, 5));
    await laisser(tester);
    await tester.tap(find.byKey(SectionMissionsRecrutement.cleAccorder));
    await laisser(tester);
    expect(find.text(t.admin.equipe.feuille.accorder.titre), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('retirer et detail : le menu de la personne ouvre sa feuille', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(attributionsRendues: <Attribution>[attributionKarim]),
    );
    Future<void> menu(String action) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(
            ValueKey<String>('equipe-attribution-${attributionKarim.id}'),
          ),
          matching: find.byType(MenuActions),
        ),
      );
      await laisser(tester);
      await tester.tap(find.text(action).last);
      await laisser(tester);
    }

    await menu(t.admin.equipe.menu.detail);
    expect(find.text(t.admin.equipe.detail.titre), findsWidgets);
    await tester.tapAt(const Offset(5, 5));
    await laisser(tester);
    await menu(t.admin.equipe.menu.retirer);
    expect(find.text(t.admin.equipe.feuille.retirer.titre), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('archiver : le menu d\'une mission ouvre la feuille a motif', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxEquipe(missionsRendues: const <Mission>[missionLecture]),
    );
    await tester.ensureVisible(find.text(t.admin.equipe.deplierMissions));
    await tester.tap(find.text(t.admin.equipe.deplierMissions));
    await laisser(tester);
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
