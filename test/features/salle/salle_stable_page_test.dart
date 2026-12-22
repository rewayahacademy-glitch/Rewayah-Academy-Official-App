import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/observabilite/supervision.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../support/scene_salle.dart';
import '../salle_seance/hors_salle_test.dart'
    show BancHorsSalle, cacherPage, monterHorsSalle, montrerPage;

class _MoteurMicro extends FauxMoteurSalle implements MicroChoisiDeLaSalle {
  String? _micro;

  /// Le micro connu du moteur a chaque entree.
  final List<String?> microsALEntree = <String?>[];

  @override
  set microChoisi(String? id) => _micro = id;

  @override
  Future<void> rejoindre(AccesSalle acces, {ChoixCamera? camera}) {
    microsALEntree.add(_micro);
    return super.rejoindre(acces, camera: camera);
  }
}

/// Ce que lit et touche une personne quand l'appareil, le casque ou le reseau
/// tarde : la vraie page de la salle, sur le faux moteur.
void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  const Key cleMicro = ValueKey<String>('bouton-micro');
  Finder attente(Finder dans) =>
      find.descendant(of: dans, matching: find.byType(AttenteVivante));

  group('les boutons Micro et Camera montrent leur attente', () {
    for (final (String role, Size taille) in <(String, Size)>[
      ('student', const Size(390, 844)),
      ('teacher', const Size(390, 844)),
      ('teacher', const Size(1440, 900)),
    ]) {
      testWidgets('$role ${taille.width.toInt()} : micro lent, l anneau a la '
          'place de l icone, meme taille, second appui ignore', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await monterScene(
          tester,
          role: role,
          taille: taille,
        );
        if (taille.width < 600 && !commandesVisibles(tester)) {
          await tester.tapAt(const Offset(195, 450));
          await tester.pump(const Duration(milliseconds: 300));
        }
        final Finder micro = find.byKey(cleMicro);
        final Rect avant = tester.getRect(micro);
        moteur.microEnAttente = Completer<void>();
        await tester.tap(micro);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(attente(micro), findsOneWidget);
        expect(tester.getRect(micro), avant);
        if (taille.width < 600) {
          expect(
            commandesVisibles(tester),
            isTrue,
            reason: 'la barre reste : elle porte la reponse',
          );
        }

        await tester.tap(micro);
        await tester.pump(const Duration(milliseconds: 100));
        expect(moteur.microDemande, <bool>[true]);

        moteur.microEnAttente!.complete();
        moteur.microEnAttente = null;
        await tester.pump();
        await tester.pump();
        expect(attente(micro), findsNothing);
        await tester.tap(micro);
        await tester.pump();
        expect(moteur.microDemande, hasLength(2));
        await tester.pump(const Duration(seconds: 1));
      });
    }

    testWidgets('camera lente : meme attente, le micro reste libre', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'teacher',
        document: false,
        cameraMoi: false,
      );
      moteur.cameraEnAttente = Completer<void>();
      await tester.tap(find.byTooltip(t.salle.cameraCoupee).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(AttenteVivante), findsOneWidget);
      expect(attente(find.byKey(cleMicro)), findsNothing);
      await tester.tap(find.byKey(cleMicro));
      await tester.pump();
      expect(moteur.microDemande, <bool>[true]);
      expect(moteur.cameraDemandee, <bool>[true]);
      moteur.cameraEnAttente!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byType(AttenteVivante), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('reponse immediate : le bouton ne clignote pas', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', document: false);
      await tester.tap(find.byKey(cleMicro));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byType(AttenteVivante), findsNothing);
      }
    });
  });

  group('la coupure', () {
    testWidgets('finie avant d avoir ete dite : ni « Reconnexion », ni '
        '« retablie »', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'student',
        document: false,
      );
      moteur.poser(EtatSalle.retabli);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text(t.salle.secours.retablie), findsNothing);
      moteur.poser(EtatSalle.reconnexion);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text(t.salle.secours.reconnexion), findsWidgets);
      moteur.poser(EtatSalle.retabli);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text(t.salle.secours.retablie), findsWidgets);
      await tester.pumpAndSettle();
    });

    testWidgets('pendant la reconnexion, « Quitter » repond toujours', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'student',
        document: false,
      );
      moteur.poser(EtatSalle.reconnexion);
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      final int departs = moteur.departs;
      await tester.tap(find.byTooltip(t.salle.quitter).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text(t.salle.seance.sortir).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(moteur.departs, departs + 1);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('un micro perdu se dit, avec le geste qui le rouvre', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle moteur = await monterScene(
      tester,
      role: 'teacher',
      document: false,
    );
    moteur.perdreLeMicro();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(t.salle.situations.microPerduTitre), findsOneWidget);
    expect(find.text(t.salle.situations.microPerdu), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(t.salle.situations.microPerduTitre), findsNothing);
  });

  testWidgets('le micro choisi pendant l essai est donne au moteur avant '
      'l entree', (WidgetTester tester) async {
    fixerVueCapture(tester, const Size(1280, 900), 1);
    final _MoteurMicro moteur = _MoteurMicro();
    await tester.pumpWidget(
      hoteCapture(
        const SallePage(seanceId: seanceScene, verifierAvantEntree: true),
        surcharges: surchargesScene(
          'student',
          moteur,
          essai: FauxEssaiMateriel(
            premiersParDefaut: true,
            liste: const <AppareilEssai>[
              AppareilEssai(id: 'integre', libelle: 'Integre', camera: false),
              AppareilEssai(id: 'casque', libelle: 'Casque', camera: false),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Finder menu = find.byKey(
      const ValueKey<String>('avant-salle-changer-micro'),
    );
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Casque').last);
    await tester.pumpAndSettle();
    const Key rejoindre = ValueKey<String>('avant-salle-rejoindre');
    await tester.ensureVisible(find.byKey(rejoindre));
    await tester.tap(find.byKey(rejoindre));
    await tester.pumpAndSettle();
    expect(moteur.microsALEntree, <String?>['casque']);
  });

  group('sortir puis revenir', () {
    testWidgets('l annonce de la sortie traine (telephone qui se reveille) : '
        'le retour l attend, et elle ne coupe pas l appel rouvert', (
      WidgetTester tester,
    ) async {
      final BancHorsSalle b = await monterHorsSalle(
        tester,
        delai: const Duration(seconds: 5),
      );
      b.video.annonceEnAttente = Completer<void>();
      cacherPage(tester);
      await tester.pump(const Duration(seconds: 6));
      await montrerPage(tester);
      expect(find.text(t.salle.fin.horsApplication.titre), findsOneWidget);
      final int demandes = b.video.demandes.length;

      await tester.tap(find.byKey(ResultatSeance.revenirKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        b.video.demandes,
        hasLength(demandes),
        reason: 'la presence : partie d abord, revenue ensuite',
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(b.video.demandes, hasLength(demandes + 1));
      expect(b.moteur.etatCourant, EtatSalle.connecte);
      final int departs = b.moteur.departs;

      b.video.annonceEnAttente!.complete();
      await tester.pumpAndSettle();
      expect(b.moteur.departs, departs);
      expect(b.moteur.etatCourant, EtatSalle.connecte);
    });

    testWidgets('iPhone : un essai qui ne se rend jamais ne retient pas '
        '« Rejoindre », et la supervision le sait', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final List<String> avertis = <String>[];
      Supervision.temoin =
          (String genre, String _, String message, Map<String, Object?> _) {
            if (genre == 'avertissement') avertis.add(message);
          };
      try {
        fixerVueCapture(tester, const Size(390, 844), 1);
        final FauxEssaiMateriel essai = FauxEssaiMateriel()
          ..fermetureSansReponse = true;
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await tester.pumpWidget(
          hoteCapture(
            const SallePage(seanceId: seanceScene, verifierAvantEntree: true),
            surcharges: surchargesScene('student', moteur, essai: essai),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 300));
        const Key rejoindre = ValueKey<String>('avant-salle-rejoindre');
        await tester.ensureVisible(find.byKey(rejoindre));
        await tester.tap(find.byKey(rejoindre));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(moteur.entrees, isEmpty);
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));
        expect(moteur.entrees, hasLength(1));
        expect(avertis, contains('essai_non_rendu'));
        await tester.pumpWidget(const SizedBox());
      } finally {
        Supervision.temoin = null;
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
