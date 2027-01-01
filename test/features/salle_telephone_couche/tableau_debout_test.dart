// Telephone debout, l'enseignant ouvre le tableau et ecrit (directeur,
// 25/12/2026 : « Quand le telephone est en vertical, il n'y a pas d'action pour
// activer le tableau. On doit le mettre en horizontal pour voir l'action. »).
// La vraie salle, un faux moteur, des prenoms inventes.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart'
    show PauseSeance, StatutPause;
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart';
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart';
import 'package:rewayah_academy/core/tc_outils/operations_personnelles.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart'
    show EtatSalle, QualiteLien;
import 'package:rewayah_academy/core/widgets/grille_visages.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/salle_seance/bande_ecriture.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/ecriture_seance.dart';
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/notes_deposees.dart';
import 'package:rewayah_academy/features/salle_seance/palette_tableau.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import 'harnais_couche.dart';

final Finder _barre = find.byKey(BarreCommandesTelephone.cle);
final Finder _outils = find.byKey(BandeEcriture.cle);
final Finder _page = find.byKey(TelephonePleinEcran.clePage);
final Finder _menu = find.byKey(TiroirCommandesTelephone.cle);
final Finder _carte = find.byKey(CarteTrait.cle);
final Finder _eleves = find.byKey(cleElevesDebout);
const Key _tableau = ValueKey<String>('bouton-tableau');

const List<String> _ordre = <String>[
  'stylet', 'surligneur', 'gomme', 'annuler', 'effacer', //
];

Finder _outil(String nom) =>
    find.byKey(ValueKey<String>('palette-tableau-$nom'));

ProviderContainer _boite(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SalleSeance)));

EtatOutils _etat(WidgetTester tester) =>
    _boite(tester).read(etatOutilsProvider);

List<TraitVectoriel> _traits(WidgetTester tester) {
  final Set<String> retires = _boite(tester)
      .read(historiquePersonnelProvider)
      .retires;
  return _boite(tester)
      .read(
        notesDeposeesProvider(
          salleMontee(tester).vue.ancrageSurface!.resourceId,
        ),
      )
      .where((TraitVectoriel t) => !retires.contains(t.id))
      .toList();
}

Future<void> _tracer(WidgetTester tester) async {
  final TestGesture doigt = await tester.startGesture(tester.getCenter(_page));
  for (int i = 0; i < 8; i++) {
    await doigt.moveBy(const Offset(6, 3));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await doigt.up();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _choisir(WidgetTester tester, Key ligne) async {
  await toucherCouche(tester, 'plus');
  await tester.ensureVisible(find.byKey(ligne));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ligne));
  await tester.pumpAndSettle();
}

Future<void> _tourner(WidgetTester tester, Size taille) async {
  tester.view.physicalSize = taille;
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (Size taille, EdgeInsets zone) in taillesDebout) {
    for (final Surface surface in <Surface>[Surface.tableau, Surface.coran]) {
      for (final (double echelle, AppLocale langue) in <(double, AppLocale)>[
        (1, AppLocale.fr),
        (1, AppLocale.ar),
        (2, AppLocale.fr),
        (2, AppLocale.ar),
      ]) {
        testWidgets('${surface.name} ${taille.width.toInt()} x$echelle '
            '${langue.languageCode} : la page, ses outils, puis l appel ; rien '
            'ne se couvre', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: surface,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull);
          final Rect page = tester.getRect(_page);
          final Rect outils = tester.getRect(_outils);
          final Rect barre = tester.getRect(_barre);
          final Rect temps = tester.getRect(find.byKey(ZoneChrono.cle));
          expect(temps.bottom, lessThanOrEqualTo(page.top + 0.5));
          expect(page.bottom, lessThanOrEqualTo(outils.top + 0.5));
          expect(outils.bottom, lessThanOrEqualTo(barre.top + 0.5));
          expect(barre.bottom, lessThanOrEqualTo(taille.height - zone.bottom));
          if (surface == Surface.tableau) {
            expect(page.width, taille.width);
            expect(page.width / page.height, closeTo(16 / 9, 0.02));
            final Rect eleves = tester.getRect(_eleves);
            expect(eleves.top, greaterThanOrEqualTo(outils.bottom - 0.5));
            expect(eleves.bottom, lessThanOrEqualTo(barre.top + 0.5));
          } else {
            expect(_eleves, findsNothing);
          }
          // Une seule rangee, le meme ordre que couche, chaque outil une fois.
          expect(find.byType(PaletteTableau), findsNothing);
          double x = langue == AppLocale.ar ? double.infinity : -1;
          for (final String o in _ordre) {
            expect(_outil(o).hitTestable(), findsOneWidget);
            final Rect r = tester.getRect(_outil(o));
            expect(r.width, greaterThan(48 - 1e-6));
            expect(r.height, greaterThan(48 - 1e-6));
            expect(r.left, greaterThanOrEqualTo(0));
            expect(r.right, lessThanOrEqualTo(taille.width));
            expect(langue == AppLocale.ar ? r.left < x : r.left > x, isTrue);
            x = r.left;
          }
          await toucherCouche(tester, 'trait');
          expect(tester.takeException(), isNull);
          final Rect carte = tester.getRect(_carte);
          expect(carte.bottom, lessThanOrEqualTo(taille.height));
          if (surface == Surface.tableau) {
            expect(carte.overlaps(page), isFalse);
          }
          expect(
            find
                .text(libelleEpaisseur(EpaisseurTrait.values.first))
                .hitTestable(),
            findsOneWidget,
          );
          expect(tester.getRect(_page), page);
        });
      }
    }
  }

  // Directeur, 01/01/2027 : « tu as juste cache le bouton qui mene a lui en mode
  // vertical. Alors tu ramenes ce lien pour que les gens puissent y acceder
  // vertical et horizontal ».
  for (final Surface depart in <Surface>[Surface.classe, Surface.coran]) {
    for (final bool debout in <bool>[true, false]) {
      for (int i = 1; i < 4; i++) {
        final (Size taille, EdgeInsets zone) = debout
            ? taillesDebout[i]
            : taillesCouchees[i];
        testWidgets('${depart.name} ${taille.width.toInt()}x'
            '${taille.height.toInt()} : le Tableau a sa case sous le doigt ; '
            'tourner garde le dessin, l outil et le bouton', (
          WidgetTester tester,
        ) async {
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: depart,
            ecrire: false,
          );
          Future<void> toucher() async {
            final Finder f = find.byKey(_tableau);
            expect(_menu, findsNothing);
            expect(f.hitTestable(), findsOneWidget);
            final Size cible = tester.getSize(
              find.descendant(of: f, matching: find.byType(Pressable)),
            );
            expect(
              cible.width,
              greaterThanOrEqualTo(BarreCommandesTelephone.caseMin),
            );
            expect(cible.height, greaterThanOrEqualTo(47.5));
            await tester.tap(f);
            await tester.pumpAndSettle();
          }

          await toucher();
          expect(salleMontee(tester).vue.tableauOuvert, isTrue);
          expect(_etat(tester).styletArme, isTrue);
          await _tracer(tester);
          expect(_traits(tester), hasLength(1));
          for (final Size t in <Size>[taille.flipped, taille]) {
            await _tourner(tester, t);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(salleMontee(tester).vue.tableauOuvert, isTrue);
            expect(_etat(tester).styletArme, isTrue);
            expect(_traits(tester), hasLength(1));
            expect(find.byKey(_tableau).hitTestable(), findsOneWidget);
          }
          await toucher();
          expect(salleMontee(tester).vue.tableauOuvert, isFalse);
          expect(_etat(tester).styletArme, isFalse);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('de la classe au tableau, debout : la barre ne bouge pas', (
    WidgetTester tester,
  ) async {
    for (final (Size taille, EdgeInsets zone) in taillesDebout) {
      await ouvrirCouchee(
        tester,
        taille: taille,
        zone: zone,
        surface: Surface.classe,
      );
      final Rect avant = tester.getRect(_barre);
      final Rect bouton = tester.getRect(find.byKey(_tableau));
      await tester.tap(find.byKey(_tableau));
      await tester.pumpAndSettle();
      expect(tester.getRect(_barre), avant);
      expect(tester.getRect(find.byKey(_tableau)), bouton);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets(
    '« Plus », « Tableau » : il s ouvre debout, le stylo en main ; on '
    'ecrit ; « Fermer le tableau » rend la page',
    (WidgetTester tester) async {
      for (final Surface depart in <Surface>[Surface.coran, Surface.classe]) {
        final (Size taille, EdgeInsets zone) = taillesDebout[2];
        await ouvrirCouchee(
          tester,
          taille: taille,
          zone: zone,
          surface: depart,
          ecrire: false,
        );
        await _choisir(tester, _tableau);
        expect(salleMontee(tester).vue.tableauOuvert, isTrue);
        expect(_menu, findsNothing);
        expect(_etat(tester).styletArme, isTrue);
        await _tracer(tester);
        expect(_traits(tester), hasLength(1));
        await _choisir(tester, _tableau);
        expect(salleMontee(tester).vue.tableauOuvert, isFalse);
        expect(_etat(tester).styletArme, isFalse);
        expect(_outils, findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );

  testWidgets('« Ecrire sur la page » : le doigt trace ; la meme ligne, ou '
      'l outil touche de nouveau, revient a la lecture', (
    WidgetTester tester,
  ) async {
    final (Size taille, EdgeInsets zone) = taillesDebout[2];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.coran,
      ecrire: false,
    );
    final Rect lue = tester.getRect(_page);
    await _choisir(tester, TiroirCommandesTelephone.cleEcrire);
    expect(_outils, findsOneWidget);
    await _tracer(tester);
    expect(_traits(tester), hasLength(1));
    await _choisir(tester, TiroirCommandesTelephone.cleEcrire);
    expect(_outils, findsNothing);
    expect(tester.getRect(_page), lue);
    expect(_traits(tester), hasLength(1));
    await ramenerSiBesoin(tester, taille);
    await _choisir(tester, TiroirCommandesTelephone.cleEcrire);
    await tester.tap(_outil('stylet'));
    await tester.pumpAndSettle();
    expect(_outils, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tourner le telephone, dans les deux sens : le trait, la couleur, '
    'l outil et le menu restent',
    (WidgetTester tester) async {
      final (Size debout, EdgeInsets _) = taillesDebout[2];
      for (final Surface surface in <Surface>[Surface.tableau, Surface.coran]) {
        await ouvrirCouchee(tester, taille: debout, surface: surface);
        // Un trait commence debout, finit couche : entier.
        final TestGesture doigt = await tester.startGesture(
          tester.getCenter(_page),
        );
        for (int i = 0; i < 6; i++) {
          await doigt.moveBy(const Offset(6, 4));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await _tourner(tester, debout.flipped);
        expect(_outils, findsOneWidget);
        for (int i = 0; i < 6; i++) {
          await doigt.moveBy(const Offset(6, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await doigt.up();
        await tester.pumpAndSettle();
        expect(_traits(tester), hasLength(1));
        // Les deux moities du geste : le coude est la.
        expect(_traits(tester).single.points.length, greaterThan(2));
        await tester.tap(_outil('surligneur'));
        await tester.pumpAndSettle();
        await _tourner(tester, debout);
        await tester.pumpAndSettle();
        expect(_etat(tester).outilTrait, OutilTrait.surligneur);
        expect(_traits(tester), hasLength(1));
        await _tracer(tester);
        expect(_traits(tester), hasLength(2));
        await toucherCouche(tester, 'plus');
        await _tourner(tester, debout.flipped);
        await tester.pumpAndSettle();
        expect(_menu, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );

  testWidgets('un trait commence couche finit debout, entier', (
    WidgetTester tester,
  ) async {
    final Size couche = taillesCouchees[2].$1;
    for (final Surface surface in <Surface>[Surface.tableau, Surface.coran]) {
      await ouvrirCouchee(tester, taille: couche, surface: surface);
      final TestGesture doigt = await tester.startGesture(
        tester.getCenter(_page),
      );
      for (int i = 0; i < 6; i++) {
        await doigt.moveBy(const Offset(-6, 4));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _tourner(tester, couche.flipped);
      for (int i = 0; i < 6; i++) {
        await doigt.moveBy(const Offset(-6, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await doigt.up();
      await tester.pumpAndSettle();
      expect(_traits(tester).single.points.length, greaterThan(2));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets(
    'un message de la camera se dit hors du tableau, a chaque essai',
    (WidgetTester tester) async {
      for (final (Size taille, EdgeInsets zone) in taillesDebout) {
        final FauxMoteurSalle moteur = await ouvrirCouchee(
          tester,
          taille: taille,
          zone: zone,
          surface: Surface.tableau,
          camera: false,
        );
        moteur.erreurCamera = StateError('NotAllowedError');
        Finder message() =>
            find.byWidget(PorteeMediaSalle.de(tester.element(_page))!.alerte!);
        for (int essai = 0; essai < 2; essai++) {
          salleMontee(tester).actions.onCamera!();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(message(), findsOneWidget);
          expect(
            tester.getRect(message()).overlaps(tester.getRect(_page)),
            isFalse,
          );
          await tester.pump(AppMouvement.alerteChrono);
          await tester.pump(const Duration(milliseconds: 300));
          expect(message(), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );

  testWidgets('reseau coupe, faible, revenu : ni la page ni ses outils ne '
      'bougent ; deux mots restent, la phrase se lit puis part', (
    WidgetTester tester,
  ) async {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      for (final (Size taille, EdgeInsets zone) in taillesDebout) {
        for (final double echelle in <double>[1, 2]) {
          for (final Surface surface in <Surface>[
            Surface.tableau,
            Surface.coran,
          ]) {
            final FauxMoteurSalle moteur = await ouvrirCouchee(
              tester,
              taille: taille,
              zone: zone,
              surface: surface,
              echelle: echelle,
            );
            final Rect page = tester.getRect(_page);
            final Rect outils = tester.getRect(_outils);
            void immobile() {
              expect(tester.getRect(_page), page);
              expect(tester.getRect(_outils), outils);
            }

            Future<void> attendre(Duration duree) async {
              for (int i = 0; i < duree.inMilliseconds; i += 100) {
                await tester.pump(const Duration(milliseconds: 100));
                immobile();
              }
            }

            final Finder mot = find.byKey(LigneEtatSalle.cleMot);
            final Finder phrase = find.byKey(clePhraseReseau);
            // Les deux mots, a leur taille ; la phrase se lit sous les outils
            // du tableau, jamais sur une page du Coran.
            Future<void> dit(String court, String entier) async {
              await attendre(const Duration(seconds: 1));
              expect(
                find.descendant(of: mot, matching: find.text(court)),
                findsOneWidget,
              );
              final RenderBox boite = tester.renderObject<RenderBox>(mot);
              expect(boite.getTransformTo(null).getMaxScaleOnAxis(), 1);
              final RenderParagraph texte = tester
                  .renderObject<RenderParagraph>(
                    find.descendant(
                      of: find.descendant(of: mot, matching: find.text(court)),
                      matching: find.byType(RichText),
                    ),
                  );
              expect(
                texte.textScaler.scale(texte.text.style!.fontSize!),
                Theme.of(tester.element(mot)).textTheme.labelMedium!.fontSize! *
                    echelle,
              );
              expect(
                tester.getRect(mot).bottom,
                lessThanOrEqualTo(page.top + 0.5),
              );
              // Suivie de la mention, quand les deux mots la remplacent.
              expect(
                find.bySemanticsLabel(RegExp('^${RegExp.escape(entier)}')),
                findsOneWidget,
              );
              if (surface == Surface.coran) {
                expect(phrase, findsNothing);
              } else {
                expect(phrase, findsOneWidget);
                expect(tester.getRect(phrase).overlaps(page), isFalse);
              }
              await attendre(AppMouvement.alerteChrono);
              expect(phrase, findsNothing);
              expect(mot, findsOneWidget);
            }

            moteur.poser(EtatSalle.reconnexion);
            await dit(t.salle.seance.reconnexion, t.salle.secours.reconnexion);
            moteur
              ..poser(EtatSalle.retabli)
              ..poser(EtatSalle.connecte);
            await attendre(const Duration(seconds: 6));
            expect(mot, findsNothing);
            moteur.poser(EtatSalle.instable);
            await dit(t.salle.reseau.faible, t.salle.secours.reseauFaible);
            // La camera se coupe d'elle-meme : c'est l'image qui est dite.
            moteur.publierQualite(QualiteLien.mediocre);
            await dit(t.salle.reseau.imageCoupee, t.salle.videoSuspendue);
            moteur.poser(EtatSalle.connecte);
            for (int i = 0; i < 8; i++) {
              moteur.publierQualite(QualiteLien.bonne);
              await attendre(const Duration(seconds: 1));
            }
            expect(mot, findsNothing);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 1));
          }
        }
      }
    }
  });

  testWidgets('320, chaque langue : la rangee des eleves reste, reseau bon ou '
      'coupe ; la mention se lit toujours', (WidgetTester tester) async {
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      for (final double echelle in <double>[1, 2]) {
        final FauxMoteurSalle moteur = await ouvrirCouchee(
          tester,
          taille: const Size(320, 568),
          surface: Surface.tableau,
          echelle: echelle,
        );
        final Rect page = tester.getRect(_page);
        final Rect eleves = tester.getRect(find.byKey(cleElevesDebout));
        expect(eleves.height, greaterThanOrEqualTo(2 * 48), reason: '$langue');
        final Finder mention = find.bySemanticsLabel(
          RegExp(RegExp.escape(t.salle.bandeauPermanent)),
        );
        if (find.text(t.salle.bandeauPermanent).evaluate().isEmpty) {
          fail('$langue x$echelle : la mention manque');
        }
        moteur.poser(EtatSalle.reconnexion);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(mention, findsWidgets, reason: '$langue x$echelle');
        expect(tester.getRect(_page), page);
        expect(tester.getRect(find.byKey(cleElevesDebout)), eleves);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    }
  });

  testWidgets('une visite en cours : ecrite en entier dans sa place, reseau '
      'bon ou faible, pause comprise', (WidgetTester tester) async {
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      for (final double largeur in <double>[288, 328, 358, 398]) {
        for (final int n in <int>[1, 2, 3, 11]) {
          for (final bool pause in <bool>[false, true]) {
            final VueSeance vue = VueSeance(
              role: RoleSeance.enseignant,
              nomClasse: 'Classe',
              nomEnseignant: 'Sayyida Amina',
              initialesEnseignant: 'SA',
              connexion: pause
                  ? ConnexionSeance.enLigne
                  : ConnexionSeance.reseauFaible,
              reseauDansIle: true,
              enregistrementConfirme: true,
              visite: VisiteSeance(
                prenomEnfant: '',
                concerneMoi: false,
                nombre: n,
              ),
              pause: pause
                  ? const PauseSeance(
                      statut: StatutPause.enCours,
                      dureePrevueMinutes: 5,
                    )
                  : null,
            );
            expect(LigneEtatSalle.aDire(vue), isTrue);
            late double place;
            await tester.pumpWidget(
              hoteCapture(
                MediaQuery(
                  data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                  child: Scaffold(
                    body: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: Builder(
                        builder: (BuildContext context) {
                          place = LigneEtatSalle.hauteurReservee(
                            context,
                            vue,
                            largeur,
                          );
                          return SizedBox(
                            width: largeur,
                            height: place,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: LigneEtatSalle(
                                vue: vue,
                                largeurReservee: largeur,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump(const Duration(seconds: 1));
            final RenderParagraph notice = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.text(vue.texteNotice!),
                matching: find.byType(RichText),
              ),
            );
            expect(
              notice.getMinIntrinsicHeight(notice.size.width),
              lessThanOrEqualTo(place),
              reason: '$langue $largeur, $n visites, pause $pause',
            );
            expect(tester.takeException(), isNull);
          }
        }
      }
    }
  });

  testWidgets('aucun eleve, huit eleves : rien ne deborde', (
    WidgetTester tester,
  ) async {
    for (final (Size taille, EdgeInsets zone) in taillesDebout) {
      for (final int n in <int>[0, 1, 8]) {
        for (final double echelle in <double>[1, 2]) {
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: Surface.tableau,
            eleves: n,
            echelle: echelle,
          );
          expect(tester.takeException(), isNull, reason: '$taille $n $echelle');
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        }
      }
    }
  });

  testWidgets('trop d eleves pour la place : une seule rangee, on la fait '
      'glisser jusqu au dernier', (WidgetTester tester) async {
    for (final (Size taille, double echelle, AppLocale langue)
        in const <(Size, double, AppLocale)>[
          (Size(320, 568), 1, AppLocale.fr),
          (Size(320, 568), 2, AppLocale.ar),
        ]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      await ouvrirCouchee(
        tester,
        taille: taille,
        surface: Surface.tableau,
        eleves: 8,
        echelle: echelle,
      );
      final Finder file = find.byKey(GrilleVisages.cleFile);
      expect(file, findsOneWidget);
      expect(find.byKey(GrilleVisages.clePages), findsNothing);
      final Finder dernier = find.descendant(
        of: file,
        matching: find.byKey(const ValueKey<String>('e8')),
      );
      expect(dernier.hitTestable(), findsNothing);
      await tester.fling(
        file,
        Offset(langue == AppLocale.ar ? 600 : -600, 0),
        2000,
      );
      await tester.pumpAndSettle();
      expect(dernier.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('de la classe au tableau, les visages rapetissent sans sauter, '
      'et la barre ne bouge pas', (WidgetTester tester) async {
    final (Size taille, EdgeInsets zone) = taillesDebout[2];
    await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: Surface.classe,
    );
    final Rect barre = tester.getRect(_barre);
    final Finder grille = find.byKey(GrilleVisages.cle);
    final double avant = tester.getSize(grille).height;
    salleMontee(tester).actions.onTableau!();
    await tester.pump();
    double precedent = double.infinity;
    final List<double> hauteurs = <double>[];
    for (int i = 0; i < 12; i++) {
      final double h = tester.getSize(grille.last).height;
      expect(h, lessThanOrEqualTo(precedent + 0.5));
      precedent = h;
      hauteurs.add(h);
      expect(tester.getRect(_barre), barre);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    final double apres = tester.getSize(grille).height;
    expect(apres, lessThan(avant));
    expect(hauteurs.first, greaterThan(apres + 100));
    expect(hauteurs.toSet().length, greaterThan(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la tablette debout garde sa palette', (
    WidgetTester tester,
  ) async {
    await ouvrirCouchee(
      tester,
      taille: const Size(834, 1112),
      surface: Surface.tableau,
    );
    expect(_outils, findsNothing);
    expect(find.byType(PaletteTableau), findsOneWidget);
  });
}
