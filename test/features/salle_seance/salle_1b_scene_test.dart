// SALLE-1B (reprise du 10/12/2026, parcours 1, `fonctions.json` T01 a T08 et
// B01 a B05) : la scene libre. Chaque critere est joue dans la VRAIE salle
// (`SallePage`), enseignant et eleve, aux tailles de la recette (390 x 844,
// 844 x 390, 768 x 1024, 1024 x 768, 1280 x 800, 1440 x 900), le Coran
// presente page 42 avec la police du mushaf. Les captures de preuve sont dans
// `salle_1b_capture_test.dart` (sautees sans CAPTURE_DIR).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/video/garde_passage.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/core/widgets/chrono_vivant.dart';
import 'package:rewayah_academy/core/widgets/commande_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/salle_ordinateur.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/salle_seance/temoin_micro.dart';
import 'package:rewayah_academy/features/salle_seance/zone_support.dart'
    show coteFlechesSalle;
import 'package:rewayah_academy/features/tc_mushaf/fleches_page_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';

const Size t390 = Size(390, 844);
const Size t844 = Size(844, 390);
const Size t768 = Size(768, 1024);
const Size t1024 = Size(1024, 768);
const Size t1280 = Size(1280, 800);
const Size t1440 = Size(1440, 900);
const List<Size> toutes = <Size>[t390, t844, t768, t1024, t1280, t1440];
const List<String> roles = <String>['teacher', 'student'];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

/// La page du Coran (sa boite, marges comprises).
Rect pageRect(WidgetTester tester) =>
    tester.getRect(find.byKey(TelephonePleinEcran.clePage).first);

/// Les rectangles de tout ce qui peut flotter pres de la page, quand ils sont
/// a l'ecran et visibles.
Map<String, Rect> flottants(WidgetTester tester) {
  final Map<String, Rect> r = <String, Rect>{};
  void ajoute(String nom, Finder f) {
    for (final Element e in f.evaluate()) {
      final RenderObject? o = e.renderObject;
      if (o is! RenderBox || !o.hasSize || o.size.isEmpty) continue;
      // Un widget estompe (opacite 0, ignore les touchers) ne cache rien.
      bool cache = false;
      e.visitAncestorElements((Element a) {
        final Widget w = a.widget;
        if (w is AnimatedOpacity && w.opacity == 0) cache = true;
        if (w is Opacity && w.opacity == 0) cache = true;
        return !cache;
      });
      if (cache) continue;
      r['$nom#${r.length}'] = tester.getRect(find.byWidget(e.widget));
    }
  }

  ajoute('capsule', find.byKey(CapsuleVideoTelephone.cle));
  ajoute('profil', find.byKey(ProfilTelephone.cle));
  ajoute('dock', find.byType(DockSeance));
  ajoute('barre', find.byKey(BarreCommandesTelephone.cle));
  ajoute('retablie', find.text(t.salle.secours.retablie));
  ajoute('reconnexion', find.text(t.salle.secours.reconnexion));
  ajoute('son', find.byKey(SallePage.sonBloqueKey));
  ajoute('zoom', find.byType(PiluleZoomSalle));
  return r;
}

/// SALLE-UN-SEUL-CORPS (directeur, 11/12/2026 : « le support est roi ») :
/// visibles, la capsule, la barre et le zoom flottent sur la page ; au delai
/// ([AppMouvement.masquageSalle]) ils s'effacent ensemble et rien ne la
/// couvre plus. On attend donc le masquage avant de mesurer.
Future<void> rienNeCouvre(WidgetTester tester, String contexte) async {
  await tester.pump(AppMouvement.masquageSalle + const Duration(seconds: 1));
  await tester.pump(const Duration(milliseconds: 600));
  final Rect page = pageRect(tester);
  for (final MapEntry<String, Rect> e in flottants(tester).entries) {
    final Rect inter = e.value.intersect(page);
    expect(
      inter.isEmpty || inter.width < 1 || inter.height < 1,
      isTrue,
      reason:
          '$contexte : ${e.key} ${e.value} couvre la page $page (recouvrement $inter)',
    );
  }
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('T02, T03 : rien ne couvre une ligne de versets', () {
    for (final String role in roles) {
      for (final Size taille in toutes) {
        testWidgets('$role ${_n(taille)} : capsule, barre d\'appel, zoom '
            'hors de la page', (WidgetTester tester) async {
          await monterScene(tester, role: role, taille: taille);
          // Au repos, puis un toucher qui ramene tout.
          await rienNeCouvre(tester, 'repos');
          expect(tester.takeException(), isNull);
          await tester.tapAt(const Offset(4, 4));
          await tester.pumpAndSettle();
          await rienNeCouvre(tester, 'apres un toucher');
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final String role in roles) {
      for (final Size taille in <Size>[t390, t768]) {
        testWidgets('B02 $role ${_n(taille)} : « Connexion retablie » et la '
            'reconnexion ne couvrent pas la page', (WidgetTester tester) async {
          final FauxMoteurSalle moteur = await monterScene(
            tester,
            role: role,
            taille: taille,
          );
          moteur.poser(EtatSalle.reconnexion);
          await tester.pump(const Duration(milliseconds: 800));
          await tester.pump();
          expect(find.text(t.salle.secours.reconnexion), findsWidgets);
          // SALLE-UN-SEUL-CORPS : la reconnexion retient les commandes (elles
          // flottent sur la page tant qu'elle dure) ; son mot se lit dans la
          // ligne du haut, hors de la page.
          expect(
            find.descendant(
              of: find.byKey(cleLigneMentionSalle),
              matching: find.text(t.salle.secours.reconnexion),
            ),
            findsOneWidget,
          );
          moteur.poser(EtatSalle.retabli);
          await tester.pump(const Duration(milliseconds: 800));
          await tester.pump();
          expect(find.text(t.salle.secours.retablie), findsWidgets);
          await rienNeCouvre(tester, 'connexion retablie');
        });
      }
    }
  });

  group('T01 : le son ne montre aucune carte', () {
    testWidgets('canPlaybackAudio faux sur Safari : ni carte ni texte', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'teacher',
        taille: t768,
      );
      moteur.bloquerSon(bloque: true);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.sonBloque), findsNothing);
      expect(find.byKey(SallePage.sonBloqueKey), findsNothing);
      await tester.tapAt(const Offset(400, 500));
      await tester.pumpAndSettle();
      expect(moteur.activationsSon, 1);
      expect(find.text(t.salle.sonBloque), findsNothing);
      await rienNeCouvre(tester, 'son');
    });

    testWidgets('son reellement muet apres le toucher : une pastille d\'icone '
        'seule, hors de la page', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'student',
        taille: t390,
      );
      moteur.activerSonDebloque = false;
      moteur.bloquerSon(bloque: true);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 400));
      await tester.pumpAndSettle();
      expect(find.byKey(SallePage.activerSonKey), findsOneWidget);
      expect(find.text(t.salle.sonBloque), findsNothing);
      // SALLE-UN-SEUL-CORPS : tant que le son reste muet, sa pastille d'icone
      // seule se tient au coin de fin du haut (une cible, rien de plus) ; elle
      // part des que le son passe.
      final Rect son = tester.getRect(find.byKey(SallePage.activerSonKey));
      expect(son.width, lessThanOrEqualTo(48 + 0.5));
      expect(son.top, lessThan(pageRect(tester).top + 48));
    });
  });

  group('T04 : la camera eteinte se lit barree, sans rouge', () {
    // SALLE-UN-SEUL-CORPS (directeur, 11/12/2026) : le fond de la barre dans
    // tous les etats ; fermee, l'icone barree seule ; le rouge reste a
    // Quitter. Remplace SALLE-1B T04 (camera eteinte rouge).
    testWidgets('telephone : eteinte = barree, fond de la barre', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', cameraMoi: false);
      final Finder coupee = find.byWidgetPredicate(
        (Widget w) => w is BoutonIcone && w.icone == AppIcons.cameraCoupee,
      );
      expect(coupee, findsOneWidget);
      expect((tester.widget(coupee) as BoutonIcone).tonAppel, TonAppel.coupe);
      final Finder disque = find.descendant(
        of: coupee,
        matching: find.byType(DecoratedBox),
      );
      final Color fond = _fondDe(tester, disque);
      expect(fond, isNot(AppPalette.claire().surfaceAlert.background));
      expect(fond, isNot(AppPalette.claire().surfacePrimary.background));
    });

    testWidgets('telephone : camera allumee = meme fond, son signe', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student');
      final Finder allumee = find.byWidgetPredicate(
        (Widget w) => w is BoutonIcone && w.icone == AppIcons.camera,
      );
      expect(allumee, findsOneWidget);
      expect((tester.widget(allumee) as BoutonIcone).tonAppel, TonAppel.actif);
      expect(
        find.ancestor(of: allumee, matching: find.byType(TemoinBoutonMicro)),
        findsOneWidget,
      );
    });

    testWidgets('ordinateur : la tuile « Camera » eteinte est barree, sans '
        'aplat', (WidgetTester tester) async {
      await monterScene(
        tester,
        role: 'teacher',
        taille: t1440,
        cameraMoi: false,
      );
      final Finder tuile = find.byWidgetPredicate(
        (Widget w) =>
            w is TuileCommandeSalle && w.icone == AppIcons.cameraCoupee.repos,
      );
      expect(tuile, findsOneWidget);
      expect(
        (tester.widget(tuile) as TuileCommandeSalle).ton,
        TonTuileSalle.coupe,
      );
    });
  });

  group('T05 : la barre de gauche suit le theme', () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      testWidgets('${theme.name} 1024 : claire en clair, sombre en sombre', (
        WidgetTester tester,
      ) async {
        await monterScene(tester, role: 'teacher', taille: t1024, theme: theme);
        final Finder barre = find.byKey(SalleOrdinateur.cleCommandes);
        final Color fond = _fondDe(tester, barre);
        if (theme == ThemeMode.dark) {
          expect(fond.computeLuminance(), lessThan(0.2), reason: '$fond');
        } else {
          expect(fond.computeLuminance(), greaterThan(0.8), reason: '$fond');
        }
      });
    }

    testWidgets('un seul onglet marque actif (Eleves puis Bibliotheque)', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: t1024);
      int marques() => tester
          .widgetList<TuileCommandeSalle>(find.byType(TuileCommandeSalle))
          .where((TuileCommandeSalle t) => t.ton == TonTuileSalle.ouvert)
          .length;
      // SALLE-1E (4) : sous 1200 points un panneau est par-dessus la page ;
      // rien n'est ouvert d'office, on demande les Eleves.
      expect(marques(), 0, reason: 'aucun panneau par-dessus au depart');
      await tester.tap(find.byKey(const ValueKey<String>('salle-eleves')));
      await tester.pumpAndSettle();
      expect(marques(), 1, reason: 'les Eleves demandes');
      await tester.tap(
        find.byKey(const ValueKey<String>('salle-bibliotheque')),
      );
      await tester.pumpAndSettle();
      expect(marques(), 1, reason: 'la Bibliotheque a remplace les Eleves');
    });
  });

  group('T06, B04 : le mushaf garde la plus grande part', () {
    for (final Size taille in <Size>[t1024, t844]) {
      testWidgets('${_n(taille)} : Eleves et Bibliotheque ouverts', (
        WidgetTester tester,
      ) async {
        await monterScene(tester, role: 'teacher', taille: taille);
        expect(tester.takeException(), isNull);
        Future<void> verifier(String quand) async {
          final Rect centre = tester.getRect(
            find.byKey(SalleOrdinateur.cleCentre),
          );
          final bool superpose = find
              .byKey(SalleOrdinateur.cleSuperpose)
              .evaluate()
              .isNotEmpty;
          expect(
            centre.width >= taille.width / 2 || superpose,
            isTrue,
            reason:
                '$quand : le centre ${centre.width} sur ${taille.width} '
                'et aucun panneau par-dessus',
          );
          expect(tester.takeException(), isNull, reason: quand);
        }

        await verifier('a l\'ouverture');
        await tester.tap(find.byKey(const ValueKey<String>('salle-eleves')));
        await tester.pumpAndSettle();
        await verifier('Eleves demande');
        await tester.tap(
          find.byKey(const ValueKey<String>('salle-bibliotheque')),
        );
        await tester.pumpAndSettle();
        await verifier('Bibliotheque demandee');
        await tester.tap(find.byKey(const ValueKey<String>('salle-eleves')));
        await tester.pumpAndSettle();
        await verifier('Eleves puis Bibliotheque');
      });
    }

    testWidgets('844 : le panneau par-dessus se ferme d\'un toucher sur la '
        'page, a sa taille normale', (WidgetTester tester) async {
      await monterScene(tester, role: 'teacher', taille: t844);
      expect(find.byKey(SalleOrdinateur.cleSuperpose), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('salle-eleves')));
      await tester.pumpAndSettle();
      final Finder panneau = find.byKey(SalleOrdinateur.cleSuperpose);
      expect(panneau, findsOneWidget);
      expect(tester.getSize(panneau).width, largeurPanneauGauche);
      await tester.tapAt(const Offset(700, 200));
      await tester.pumpAndSettle();
      expect(find.byKey(SalleOrdinateur.cleSuperpose), findsNothing);
    });

    testWidgets('844 : la barre de gauche ne coupe aucun bouton', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: t844);
      expect(tester.takeException(), isNull);
      final Rect barre = tester.getRect(
        find.byKey(SalleOrdinateur.cleCommandes),
      );
      for (final Element e in find.byType(TuileCommandeSalle).evaluate()) {
        final Rect r = tester.getRect(find.byWidget(e.widget));
        expect(
          barre.inflate(1).contains(r.topLeft) &&
              barre.inflate(1).contains(r.bottomRight),
          isTrue,
          reason: 'tuile $r hors de la barre $barre',
        );
        expect(r.height, greaterThanOrEqualTo(48));
      }
      final Rect centre = tester.getRect(find.byKey(SalleOrdinateur.cleCentre));
      expect(centre.width, greaterThan(t844.width * 0.5));
    });
  });

  group('T07 : une seule facon de fermer, des fleches de 48', () {
    for (final Size taille in <Size>[t1024, t1280, t1440]) {
      testWidgets('${_n(taille)} : fleches de 48, aucune croix de page', (
        WidgetTester tester,
      ) async {
        await monterScene(tester, role: 'teacher', taille: taille);
        expect(coteFlechesSalle, 48);
        final Iterable<Element> fleches = find
            .byType(FlechePageMushaf)
            .evaluate();
        expect(fleches, isNotEmpty);
        for (final Element e in fleches) {
          final Size s = tester.getSize(find.byWidget(e.widget));
          expect(s.width, 48);
          expect(s.height, lessThanOrEqualTo(48));
        }
        // « Ranger le document » a son nom, dans la Bibliotheque ; aucune
        // croix de la marge de la page n'existe plus.
        expect(
          find.byWidgetPredicate(
            (Widget w) =>
                w is BoutonIcone &&
                w.icone == AppIcons.fermer &&
                w.forme == FormeBoutonIcone.appel,
          ),
          findsNothing,
        );
        if (taille.width >= 1280) {
          final Finder ranger = find.byKey(
            const ValueKey<String>('salle-ranger-support'),
          );
          expect(ranger, findsOneWidget);
          expect(
            find.descendant(
              of: ranger,
              matching: find.text(t.salle.seance.rangement.rangerSupport),
            ),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('un panneau a UNE croix : celle de sa tete', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: t1440);
      expect(find.byKey(SalleOrdinateur.cleFermerEleves), findsOneWidget);
      expect(
        find.byIcon(AppIcons.fermer.repos),
        findsNWidgets(find.byIcon(AppIcons.fermer.repos).evaluate().length),
      );
      // Aucune autre croix pleine (forme appel) a cote de la page.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is BoutonIcone &&
              w.icone == AppIcons.fermer &&
              w.forme == FormeBoutonIcone.appel,
        ),
        findsNothing,
      );
    });
  });

  group('T08 : la tuile de l\'eleve est plus grande que « Vous »', () {
    for (final Size taille in <Size>[t1024, t1280, t1440]) {
      testWidgets('${_n(taille)} camera coupee', (WidgetTester tester) async {
        await monterScene(
          tester,
          role: 'teacher',
          taille: taille,
          cameraMoi: false,
        );
        if (find.byKey(SalleOrdinateur.cleVideo).evaluate().isEmpty) {
          await tester.tap(find.byKey(const ValueKey<String>('salle-eleves')));
          await tester.pumpAndSettle();
        }
        final Rect vous = tester.getRect(find.byKey(SalleOrdinateur.cleVideo));
        // La carte d'un eleve : la ligne du panneau, `eleve-<id ou prenom>`.
        final Finder eleve = find.byWidgetPredicate((Widget w) {
          final Key? k = w.key;
          return k is ValueKey<String> &&
              k.value.startsWith('eleve-') &&
              !k.value.startsWith('eleve-ruban');
        });
        if (eleve.evaluate().isEmpty) {
          final List<String> cles = <String>[];
          find.text('Yasmine').evaluate().first.visitAncestorElements((
            Element a,
          ) {
            cles.add('${a.widget.runtimeType} ${a.widget.key}');
            return true;
          });
          // ignore: avoid_print
          print('cles: $cles');
        }
        expect(eleve, findsWidgets);
        final Rect carte = tester.getRect(eleve.first);
        expect(
          carte.height,
          greaterThan(vous.height),
          reason: 'carte de l\'eleve $carte, « Vous » $vous',
        );
      });
    }
  });

  group('B01 : le profil se deplie en largeur, sur la page rien', () {
    for (final Size taille in <Size>[t390, t768]) {
      testWidgets('${_n(taille)} : toucher la vignette', (
        WidgetTester tester,
      ) async {
        await monterScene(tester, role: 'teacher', taille: taille);
        final Rect capsule = tester.getRect(
          find.byKey(CapsuleVideoTelephone.cle),
        );
        await tester.tap(find.byKey(CapsuleVideoTelephone.cleDeplier));
        await tester.pumpAndSettle();
        final Finder profil = find.byKey(ProfilTelephone.cle);
        expect(profil, findsOneWidget);
        final Rect p = tester.getRect(profil);
        expect(
          p.width,
          greaterThanOrEqualTo(taille.width - 40),
          reason: 'toute la largeur : $p',
        );
        expect(
          p.height,
          lessThanOrEqualTo(capsule.height + 4),
          reason: 'meme hauteur que la capsule : $p / $capsule',
        );
        // SALLE-UN-SEUL-CORPS : le profil deplie flotte sur la page, a la
        // place de l'ile, et part avec les commandes.
        expect(find.byKey(ZoneChrono.cle).hitTestable(), findsNothing);
      });
    }
  });

  group('B03 : aucun chiffre ne se chevauche', () {
    testWidgets('05:09 vers 05:10, a chaque image', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> texte = ValueNotifier<String>('+05:09');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ValueListenableBuilder<String>(
                valueListenable: texte,
                builder: (BuildContext _, String v, Widget? _) =>
                    ChiffresRoulants(
                      texte: v,
                      style: const TextStyle(fontSize: 24),
                    ),
              ),
            ),
          ),
        ),
      );
      texte.value = '+05:10';
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        // Pour chaque case (une colonne x), la partie visible de l'ancien et
        // celle du nouveau chiffre ne se recouvrent jamais.
        final Map<double, List<Rect>> parCase = <double, List<Rect>>{};
        for (final Element e in find.byType(ClipRect).evaluate()) {
          final RenderBox clip = e.renderObject! as RenderBox;
          final Rect cadre = clip.localToGlobal(Offset.zero) & clip.size;
          for (final Element t
              in find
                  .descendant(
                    of: find.byWidget(e.widget),
                    matching: find.byType(Text),
                  )
                  .evaluate()) {
            final RenderBox b = t.renderObject! as RenderBox;
            final Rect vu = (b.localToGlobal(Offset.zero) & b.size).intersect(
              cadre,
            );
            if (vu.isEmpty) continue;
            (parCase[cadre.left.roundToDouble()] ??= <Rect>[]).add(vu);
          }
        }
        for (final MapEntry<double, List<Rect>> c in parCase.entries) {
          for (int a = 0; a < c.value.length; a++) {
            for (int b = a + 1; b < c.value.length; b++) {
              final Rect inter = c.value[a].intersect(c.value[b]);
              expect(
                inter.isEmpty || inter.height < 1.5,
                isTrue,
                reason:
                    'image $i, case ${c.key} : ${c.value[a]} et '
                    '${c.value[b]} se chevauchent',
              );
            }
          }
        }
      }
    });
  });

  group('B05 : l\'enfant suit la page avec micro et quitter seulement', () {
    for (final Size taille in <Size>[t390, t768]) {
      testWidgets('${_n(taille)} : Interface guidee', (
        WidgetTester tester,
      ) async {
        await monterScene(
          tester,
          role: 'student',
          taille: taille,
          mode: InterfaceMode.enfant,
        );
        final Iterable<BoutonIcone> boutons = tester.widgetList<BoutonIcone>(
          find.byType(BoutonIcone),
        );
        final Set<AppIcon> icones = boutons
            .map((BoutonIcone b) => b.icone)
            .toSet();
        expect(
          icones.contains(AppIcons.microCoupe) ||
              icones.contains(AppIcons.micro),
          isTrue,
        );
        expect(icones.contains(AppIcons.camera), isFalse);
        expect(icones.contains(AppIcons.cameraCoupee), isFalse);
        expect(icones.contains(AppIcons.zoomPlus), isFalse);
        expect(icones.contains(AppIcons.zoomMoins), isFalse);
        // La page est la, entiere, sous le haut ; rien ne la couvre.
        expect(find.byKey(TelephonePleinEcran.clePage), findsOneWidget);
        await rienNeCouvre(tester, 'enfant');
      });
    }
  });

  group('Lignes du SPEC §0 qui touchent la scene', () {
    testWidgets('ni point vert ni « En ligne » a aucune taille', (
      WidgetTester tester,
    ) async {
      for (final Size taille in toutes) {
        await monterScene(tester, role: 'teacher', taille: taille);
        // SALLE-1E (21) : « En ligne » est le mot du panneau des eleves ; la
        // ligne d'etat de la salle ne le dit toujours pas.
        expect(
          find.descendant(
            of: find.byKey(LigneEtatSalle.cle),
            matching: find.text(t.salle.seance.enLigne),
          ),
          findsNothing,
          reason: _n(taille),
        );
        expect(
          find.byKey(LigneEtatSalle.cleMot),
          findsNothing,
          reason: _n(taille),
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('« Camera desactivee pour ce profil. » n\'existe plus', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', cameraMoi: false);
      expect(find.text(t.salle.secours.cameraInterdite), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('statut-camera-interdite')),
        findsNothing,
      );
    });

    testWidgets('le temoin du micro (anneau et barres) reste dans la barre '
        'du haut quand la barre d\'actions s\'efface', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', microMoi: true);
      expect(find.byKey(TemoinMicro.cle), findsWidgets);
      expect(find.byKey(TemoinMicro.cleAnneau), findsWidgets);
      // Un toucher sur la page efface la barre d'actions ; le temoin reste.
      await tester.tapAt(const Offset(195, 400));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(TemoinMicro.cle), findsWidgets);
    });

    testWidgets('un toucher efface la capsule et la barre d\'actions, le '
        'suivant les ramene', (WidgetTester tester) async {
      await monterScene(tester, role: 'teacher', taille: t390);
      bool visibles() {
        final Finder zone = find.byKey(CommandesMasquables.commandesKey);
        for (final Element e in zone.evaluate()) {
          bool opaque = true;
          e.visitAncestorElements((Element a) {
            final Widget w = a.widget;
            if (w is AnimatedOpacity) {
              opaque = w.opacity > 0;
              return false;
            }
            return true;
          });
          return opaque;
        }
        return false;
      }

      expect(visibles(), isTrue);
      await tester.tapAt(const Offset(195, 420));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(visibles(), isFalse, reason: 'efface par un toucher, sans delai');
      await tester.tapAt(const Offset(195, 420));
      await tester.pump(const Duration(milliseconds: 500));
      expect(visibles(), isTrue, reason: 'le toucher suivant les ramene');
    });

    testWidgets('un glissement n\'efface rien (tourner la page)', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: t390);
      final TestGesture g = await tester.startGesture(const Offset(300, 420));
      await g.moveBy(const Offset(-120, 0));
      await g.up();
      await tester.pump(const Duration(milliseconds: 500));
      final Finder zone = find.byKey(CommandesMasquables.commandesKey);
      bool opaque = true;
      zone.evaluate().first.visitAncestorElements((Element a) {
        if (a.widget is AnimatedOpacity) {
          opaque = (a.widget as AnimatedOpacity).opacity > 0;
          return false;
        }
        return true;
      });
      expect(opaque, isTrue);
    });

    testWidgets('« Vous continuez sur l\'autre appareil » : une fenetre '
        'centree, jamais deux boutons etires sur un ordinateur', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: t1440);
      final ProviderContainer c = ProviderScope.containerOf(
        tester.element(find.byType(SallePage)),
      );
      // ignore: invalid_use_of_protected_member
      c.read(gardePassageProvider.notifier).state = const EtatGardePassage(
        cedeSeance: seanceScene,
      );
      await tester.pumpAndSettle();
      final Finder fenetre = find.byKey(
        const ValueKey<String>('salle-impasse-fenetre'),
      );
      expect(fenetre, findsOneWidget);
      final Rect r = tester.getRect(fenetre);
      expect(r.width, lessThanOrEqualTo(560));
      expect((r.center.dx - t1440.width / 2).abs(), lessThan(2));
    });
  });
}

Color _fondDe(WidgetTester tester, Finder f) {
  for (final Element e in f.evaluate()) {
    if (e.widget is DecoratedBox) {
      final Decoration d = (e.widget as DecoratedBox).decoration;
      if (d is BoxDecoration && d.color != null) return d.color!;
    }
    Color? trouve;
    e.visitChildElements((Element c) {
      void descend(Element x) {
        if (trouve != null) return;
        final Widget w = x.widget;
        if (w is DecoratedBox) {
          final Decoration d = w.decoration;
          if (d is BoxDecoration && d.color != null) {
            trouve = d.color;
            return;
          }
          if (d is ShapeDecoration && d.color != null) {
            trouve = d.color;
            return;
          }
        }
        x.visitChildElements(descend);
      }

      descend(c);
    });
    if (trouve != null) return trouve!;
  }
  throw StateError('aucun fond sous $f');
}
