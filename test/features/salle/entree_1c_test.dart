// SALLE-1C (reprise du 10/12/2026, `fonctions.json` E01 a E05) : entrer dans la
// salle en un toucher. Chaque critere est joue dans la VRAIE salle (`SallePage`)
// avec l'enseignant, l'adulte et l'enfant, aux six tailles de la recette
// (390 x 844, 844 x 390, 768 x 1024, 1024 x 768, 1280 x 800, 1440 x 900).
//
// Les tests ECHOUENT sur la salle d'avant : l'entree y passait par l'arche
// claire, puis par un ecran « Verification de votre micro », sans image ni
// niveau de micro, et l'essai de la camera demandait un toucher de plus.
//
// Les captures de preuve : voir `entree_1c_capture_test.dart` (sautees sans
// `CAPTURE_DIR`).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart'
    show AccesSalle, ChoixCamera;
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/noms_appareils.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../support/scene_salle.dart';

const Size t390 = Size(390, 844);
const Size t844 = Size(844, 390);
const Size t768 = Size(768, 1024);
const Size t1024 = Size(1024, 768);
const Size t1280 = Size(1280, 800);
const Size t1440 = Size(1440, 900);
const List<Size> toutes = <Size>[t390, t844, t768, t1024, t1280, t1440];

/// Une personne qui entre : le role du serveur et l'Interface.
typedef Personne = ({String nom, String role, InterfaceMode mode});

const Personne enseignant = (
  nom: 'enseignant',
  role: 'teacher',
  mode: InterfaceMode.standard,
);
const Personne adulte = (
  nom: 'adulte',
  role: 'student',
  mode: InterfaceMode.standard,
);
const Personne enfant = (
  nom: 'enfant',
  role: 'student',
  mode: InterfaceMode.enfant,
);
const List<Personne> personnes = <Personne>[enseignant, adulte, enfant];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

/// Un moteur dont l'entree attend [porte] (la connexion reelle prend du temps).
class MoteurLentEntree extends FauxMoteurSalle {
  MoteurLentEntree(this.essai);

  final FauxEssaiMateriel essai;
  final Completer<void> porte = Completer<void>();

  @override
  Future<void> rejoindre(AccesSalle acces, {ChoixCamera? camera}) async {
    await porte.future;
    return super.rejoindre(acces, camera: camera);
  }
}

/// Un pre-vol qui attend [porte].
class PreVolLent extends FauxServicePreVol {
  final Completer<void> porte = Completer<void>();

  @override
  Future<ResultatPreVol> verifier() async {
    await porte.future;
    return super.verifier();
  }
}

/// Un serveur dont le jeton attend [porte].
class VideoLente extends FauxServiceVideo {
  VideoLente(AccesSalle acces) : super(acces0: acces);

  final Completer<void> porte = Completer<void>();

  @override
  Future<AccesSalle> acces(String seanceId, {String? eleveId}) async {
    await porte.future;
    return super.acces(seanceId, eleveId: eleveId);
  }
}

/// Monte la VRAIE salle d'une [personne], l'entree en cours.
Future<void> monterEntree(
  WidgetTester tester, {
  required Personne personne,
  required FauxMoteurSalle moteur,
  required FauxEssaiMateriel essai,
  Size taille = t390,
  ThemeMode theme = ThemeMode.light,
  ServicePreVol? preVol,
  ServiceVideo? video,
  List<Override> autres = const <Override>[],
}) async {
  fixerVueCapture(tester, taille, 1);
  final bool guidee = personne.mode == InterfaceMode.enfant;
  await tester.pumpWidget(
    hoteCapture(
      SallePage(
        seanceId: seanceScene,
        interfaceGuidee: guidee,
        tutoiement: guidee,
      ),
      surcharges: <Override>[
        ...surchargesScene(
          personne.role,
          moteur,
          mode: personne.mode,
          essai: essai,
          preVol: preVol,
          video: video,
        ),
        ...autres,
      ],
      themeMode: theme,
      interfaceMode: personne.mode,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Monte l'avant-salle de T-20 a T-5 : le serveur refuse le jeton et donne
/// l'ouverture dans 10 minutes.
Future<void> monterAvantSalle(
  WidgetTester tester, {
  required Personne personne,
  required FauxEssaiMateriel essai,
  Size taille = t390,
  ThemeMode theme = ThemeMode.light,
}) async {
  final DateTime serveur = DateTime.now().toUtc();
  await monterEntree(
    tester,
    personne: personne,
    moteur: FauxMoteurSalle(),
    essai: essai,
    taille: taille,
    theme: theme,
    video: FauxServiceVideo(
      motifARefuser: MotifRefusSalle.acces,
      detailARefuser: DetailRefusSalle(
        motif: MotifServeurSalle.pasEncoreOuverte,
        ouvertureUtc: serveur.add(const Duration(minutes: 10)),
      ),
    ),
    autres: <Override>[
      ancreServeurMesureeProvider.overrideWith(
        (Ref _) async =>
            AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
      ),
    ],
  );
  await tester.pump();
  await tester.pump();
}

/// Le niveau du micro est a l'ecran : une barre portant le titre du niveau.
Finder niveauDuMicro(Personne personne) {
  final String titre = personne.mode == InterfaceMode.enfant
      ? t.avantSalle.tu.microTitre
      : t.avantSalle.microTitre;
  return find.byWidgetPredicate(
    (Widget w) => w is Semantics && w.properties.label == titre,
  );
}

/// La cle de l'ancienne arche claire : elle n'existe plus a l'ecran.
const Key cleArche = ValueKey<String>('entree-arche');
const Key cleStatut = ValueKey<String>('avant-salle-statut');
const Key cleApercu = ValueKey<String>('faux-apercu');

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('E01 : toucher « Rejoindre » une fois, voir l attente avec son image '
      'et le niveau de son micro', () {
    for (final Personne p in personnes) {
      for (final Size taille in toutes) {
        testWidgets('${p.nom} ${_n(taille)} : l attente est UN ecran, avec '
            'l image et le micro ; la salle suit sans un toucher de plus', (
          WidgetTester tester,
        ) async {
          final FauxEssaiMateriel essai = FauxEssaiMateriel();
          final MoteurLentEntree moteur = MoteurLentEntree(essai);
          await monterEntree(
            tester,
            personne: p,
            moteur: moteur,
            essai: essai,
            taille: taille,
          );
          // Un seul ecran avant la salle : l'attente.
          expect(find.byType(AvantSalle), findsOneWidget);
          expect(find.byType(SalleSeance), findsNothing);
          // Son image et le niveau de son micro, sans geste.
          expect(find.byKey(cleApercu), findsOneWidget);
          expect(niveauDuMicro(p), findsOneWidget);
          // Plus d'arche claire, plus d'ecran « Verification de votre micro »,
          // plus de bouton qui demande un toucher de plus.
          expect(find.byKey(cleArche), findsNothing);
          expect(find.text('Vérification de votre micro'), findsNothing);
          expect(
            find.byKey(const ValueKey<String>('avant-salle-essayer')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
            findsNothing,
          );
          expect(find.byKey(cleStatut), findsOneWidget);
          expect(tester.takeException(), isNull);

          // La connexion aboutit : la salle arrive SANS aucun toucher.
          moteur.porte.complete();
          for (int i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          expect(find.byType(SalleSeance), findsOneWidget);
          expect(find.byType(AvantSalle), findsNothing);
          expect(moteur.entrees, hasLength(1));
          // L'image de l'attente est restee devant la personne pendant toute
          // l'entree, puis rendue quand la salle est la.
          expect(essai.ouvertes, hasLength(1));
          expect(essai.ouvertes.single.fermee, isTrue);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('E02 : « Essayer la camera et le micro » mene a la meme attente', () {
    for (final Personne p in personnes) {
      for (final Size taille in toutes) {
        testWidgets('${p.nom} ${_n(taille)} : l image et le micro arrivent '
            'seuls, sans arche ni ecran de verification', (
          WidgetTester tester,
        ) async {
          final FauxEssaiMateriel essai = FauxEssaiMateriel();
          await monterAvantSalle(
            tester,
            personne: p,
            essai: essai,
            taille: taille,
          );
          expect(find.byType(AvantSalle), findsOneWidget);
          expect(find.text(t.avantSalle.titre), findsOneWidget);
          // L'essai s'est ouvert tout seul : aucun toucher de plus.
          expect(essai.ouvertes, hasLength(1));
          expect(find.byKey(cleApercu), findsOneWidget);
          expect(niveauDuMicro(p), findsOneWidget);
          expect(
            find.byKey(const ValueKey<String>('avant-salle-essayer')),
            findsNothing,
          );
          expect(find.byKey(cleArche), findsNothing);
          expect(find.text('Vérification de votre micro'), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final Personne p in personnes) {
      testWidgets('${p.nom} : en theme sombre, aucun ecran clair', (
        WidgetTester tester,
      ) async {
        await monterAvantSalle(
          tester,
          personne: p,
          essai: FauxEssaiMateriel(),
          theme: ThemeMode.dark,
        );
        final Material fond = tester.widget<Material>(
          find
              .ancestor(
                of: find.byType(AvantSalle),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          (fond.color ?? Colors.white).computeLuminance(),
          lessThan(0.3),
          reason: 'le fond de l attente est sombre en theme sombre',
        );
      });
    }

    testWidgets('« Arreter l essai » rend l image ; « Essayer » la rouvre', (
      WidgetTester tester,
    ) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel();
      await monterAvantSalle(tester, personne: adulte, essai: essai);
      final Finder arreter = find.byKey(
        const ValueKey<String>('avant-salle-arreter'),
      );
      await tester.ensureVisible(arreter);
      await tester.pump();
      await tester.tap(arreter);
      await tester.pump();
      await tester.pump();
      expect(essai.ouvertes.single.fermee, isTrue);
      final Finder essayer = find.byKey(
        const ValueKey<String>('avant-salle-essayer'),
      );
      expect(essayer, findsOneWidget);
      await tester.ensureVisible(essayer);
      await tester.pump();
      await tester.tap(essayer);
      await tester.pump();
      await tester.pump();
      expect(essai.ouvertes, hasLength(2));
      expect(find.byKey(cleApercu), findsOneWidget);
    });
  });

  group('E03 : des noms d appareils que l on lit', () {
    AppareilEssai cam(String libelle) =>
        AppareilEssai(id: libelle, libelle: libelle, camera: true);
    AppareilEssai mic(String libelle) =>
        AppareilEssai(id: libelle, libelle: libelle, camera: false);

    test('cameras : avant, arriere, jamais « facing front »', () {
      final List<String> noms = nomsAppareils(<AppareilEssai>[
        cam('camera2 1, facing front'),
        cam('camera2 0, facing back'),
      ], camera: true);
      expect(noms, <String>['Caméra avant', 'Caméra arrière']);
      for (final String nom in noms) {
        expect(nom, isNot(contains('facing')));
        expect(nom, isNot(contains('camera2')));
      }
    });

    test('micros : haut-parleur, ecouteur, casque', () {
      expect(
        nomsAppareils(<AppareilEssai>[
          mic('Speakerphone'),
          mic('Earpiece'),
          mic('Headset earpiece'),
        ], camera: false),
        <String>['Haut-parleur', 'Écouteur', 'Casque'],
      );
    });

    test('un nom net est garde, sans prefixe ni identifiant materiel', () {
      expect(
        nomsAppareils(<AppareilEssai>[
          mic('Default - Microphone integre (0bda:0129)'),
          cam('Logitech C920 (046d:082d)'),
        ], camera: false).first,
        'Microphone integre',
      );
      expect(
        nomsAppareils(<AppareilEssai>[
          cam('Logitech C920 (046d:082d)'),
        ], camera: true).single,
        'Logitech C920',
      );
    });

    test('un libelle vide devient « Camera N » ; deux noms egaux se '
        'distinguent', () {
      expect(
        nomsAppareils(<AppareilEssai>[cam(''), cam('')], camera: true),
        <String>['Caméra 1', 'Caméra 2'],
      );
      expect(
        nomsAppareils(<AppareilEssai>[
          cam('Front Camera'),
          cam('camera 3, facing front'),
        ], camera: true),
        <String>['Caméra avant', 'Caméra avant 2'],
      );
    });

    for (final Size taille in <Size>[t390, t1280]) {
      testWidgets('${_n(taille)} : le choix d appareil dit « Camera avant », '
          '« Haut-parleur »', (WidgetTester tester) async {
        final FauxEssaiMateriel essai = FauxEssaiMateriel(
          liste: <AppareilEssai>[
            cam('camera2 1, facing front'),
            cam('camera2 0, facing back'),
            mic('Speakerphone'),
            mic('Earpiece'),
            mic('Headset'),
            mic('Microphone intégré'),
          ],
        );
        await monterAvantSalle(
          tester,
          personne: adulte,
          essai: essai,
          taille: taille,
        );
        await tester.ensureVisible(find.text(t.avantSalle.changerCamera));
        await tester.pump();
        await tester.tap(find.text(t.avantSalle.changerCamera));
        await tester.pumpAndSettle();
        expect(find.text('Caméra avant'), findsOneWidget);
        expect(find.text('Caméra arrière'), findsOneWidget);
        expect(find.textContaining('facing'), findsNothing);
        expect(find.textContaining('camera2'), findsNothing);
        // Un toucher ailleurs ferme le menu.
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(t.avantSalle.changerMicro));
        await tester.pump();
        await tester.tap(find.text(t.avantSalle.changerMicro));
        await tester.pumpAndSettle();
        // SALLE-1E (8) : un haut-parleur et un ecouteur sont des sorties, pas
        // des micros : « Changer de micro » ne les propose plus.
        expect(find.text('Haut-parleur'), findsNothing);
        expect(find.text('Écouteur'), findsNothing);
        expect(find.text('Casque'), findsOneWidget);
        expect(find.text('Microphone intégré'), findsOneWidget);
        expect(find.textContaining('Speakerphone'), findsNothing);
      });
    }
  });

  group('E04 : l attente dit en une phrase ce qu on attend, jamais muette', () {
    for (final Personne p in personnes) {
      testWidgets('${p.nom} : une phrase par etape, et une phrase de plus '
          'quand l attente se prolonge', (WidgetTester tester) async {
        final FauxEssaiMateriel essai = FauxEssaiMateriel();
        final MoteurLentEntree moteur = MoteurLentEntree(essai);
        final PreVolLent preVol = PreVolLent();
        final VideoLente video = VideoLente(accesScene(p.role));
        await monterEntree(
          tester,
          personne: p,
          moteur: moteur,
          essai: essai,
          preVol: preVol,
          video: video,
        );
        final bool tu = p.mode == InterfaceMode.enfant;
        String statut() =>
            tester.widget<Text>(find.byKey(cleStatut)).data ?? '';

        // Le materiel se verifie.
        expect(
          statut(),
          tu ? t.avantSalle.entree.tu.materiel : t.avantSalle.entree.materiel,
        );
        // Jamais un ecran muet plus de 2 s : a chaque pas, une phrase.
        for (int i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          expect(statut(), isNotEmpty);
        }
        preVol.porte.complete();
        await tester.pump();
        await tester.pump();
        // Le serveur ouvre la salle.
        expect(
          statut(),
          tu ? t.avantSalle.entree.tu.ouverture : t.avantSalle.entree.ouverture,
        );
        expect(
          find.byKey(const ValueKey<String>('avant-salle-lente')),
          findsNothing,
        );
        // L'attente se prolonge : elle le dit, une fois.
        await tester.pump(AvantSalle.attenteLongue);
        expect(
          find.byKey(const ValueKey<String>('avant-salle-lente')),
          findsOneWidget,
        );
        expect(statut(), isNotEmpty);
        video.porte.complete();
        await tester.pump();
        await tester.pump();
        // La connexion se fait.
        expect(
          statut(),
          tu ? t.avantSalle.entree.tu.connexion : t.avantSalle.entree.connexion,
        );
        moteur.porte.complete();
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.byType(SalleSeance), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('E05 : au plus un conseil de Praxis, qui ne pousse pas l apercu', () {
    for (final Size taille in toutes) {
      testWidgets('${_n(taille)} : un seul conseil, et son changement ne '
          'bouge ni l apercu ni le bouton « Conseil suivant »', (
        WidgetTester tester,
      ) async {
        await monterAvantSalle(
          tester,
          personne: adulte,
          essai: FauxEssaiMateriel(),
          taille: taille,
        );
        final Finder conseil = find.byKey(
          const ValueKey<String>('avant-salle-conseil'),
        );
        expect(conseil, findsOneWidget);
        final List<String> tous = conseilsAvantSalle();
        int visibles() =>
            tous.where((String c) => find.text(c).evaluate().isNotEmpty).length;
        expect(visibles(), lessThanOrEqualTo(1));

        final Rect apercu = tester.getRect(find.byKey(cleApercu));
        final Finder suivant = find.byKey(
          const ValueKey<String>('avant-salle-conseil-suivant'),
        );
        final Rect boutonSuivant = tester.getRect(suivant);
        final String premier = tester.widget<Text>(conseil).data ?? '';

        // Dix tours : le conseil change, l'apercu et le bouton ne bougent pas.
        for (int i = 0; i < 10; i++) {
          await tester.pump(AvantSalle.rythmeConseils);
          expect(visibles(), lessThanOrEqualTo(1));
          expect(tester.getRect(find.byKey(cleApercu)), apercu);
          expect(tester.getRect(suivant), boutonSuivant);
          expect(conseil, findsOneWidget);
        }
        expect(tester.widget<Text>(conseil).data, isNot(premier));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('en entree, aucun conseil : l apercu garde toute la place', (
      WidgetTester tester,
    ) async {
      final FauxEssaiMateriel essai = FauxEssaiMateriel();
      await monterEntree(
        tester,
        personne: adulte,
        moteur: MoteurLentEntree(essai),
        essai: essai,
      );
      expect(
        find.byKey(const ValueKey<String>('avant-salle-conseil')),
        findsNothing,
      );
    });
  });
}
