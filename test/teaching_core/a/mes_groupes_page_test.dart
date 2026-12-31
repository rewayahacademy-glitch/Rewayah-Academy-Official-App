import 'dart:io' show SocketException;

import 'package:flutter/widgets.dart'
    show Directionality, Size, SizedBox, TextDirection, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope, Ref;
// `Override` n'est pas exporte par l'entree principale de Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_groupe/demonstration_groupes.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/groupes_supabase.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/demonstration_horloge.dart';
import 'package:rewayah_academy/core/tc_horloge/horloge_vivante.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/tc_mes_groupes/carte_groupe.dart';
import 'package:rewayah_academy/features/tc_mes_groupes/mes_groupes_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/annonces.dart';
import '../../support/port_horloge_simule.dart';
import '../../support/relecture_ratee.dart';
import 'faux/faux_groupes.dart';
import 'faux/faux_reseau.dart';
import 'support/hote_tc_a.dart';

Future<void> _poser(
  WidgetTester tester, {
  List<Override> surcharges = const <Override>[],
  bool avis = false,
}) async {
  await tester.pumpWidget(
    hoteTcA(const MesGroupesPage(), surcharges: surcharges, avis: avis),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  test('K-59 : les phrases dites a l appui d un Rejoindre en attente ne '
      'redisent jamais « hors ligne » (seul le bandeau le dit)', () async {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      final Traductions tr = await langue.build();
      for (final String phrase in <String>[
        tr.eleve.accueil.horsLigneDetail,
        tr.eleve.accueil.entreeSePrepare,
        tr.tc.groupe.carte.entreeAttendReseau,
        tr.tc.groupe.carte.entreeSePrepare,
      ]) {
        expect(phrase.toLowerCase(), isNot(contains('hors ligne')));
        expect(phrase.toLowerCase(), isNot(contains('hors-ligne')));
        expect(phrase.toLowerCase(), isNot(contains('offline')));
        expect(phrase, isNot(contains('غير متصل')), reason: phrase);
      }
    }
  });

  // Le repli de fraicheur relit la page toutes les minutes : sur un reseau
  // faible, une relecture ratee ne doit pas effacer ce qui est deja juste.
  testWidgets('une relecture ratee garde la liste ; une premiere lecture '
      'ratee dit l erreur', (WidgetTester tester) async {
    bool panne = false;
    final Override lecture = mesGroupesProvider.overrideWith((Ref ref) async {
      if (panne) throw const SocketException('reseau');
      return GroupesDemonstrationLocale().mesGroupes();
    });
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(
        tester,
        surcharges: <Override>[...surchargesDemonstration(), lecture],
      );
      expect(find.text('Classe Al-Fatiha'), findsOneWidget);
      panne = true;
      ProviderScope.containerOf(tester.element(find.byType(MesGroupesPage)))
          .invalidate(mesGroupesProvider);
      await tester.pump();
      await tester.pump();
      expect(find.text('Classe Al-Fatiha'), findsOneWidget);
      expect(find.text(LibellesGroupe.erreur), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _poser(
        tester,
        surcharges: <Override>[...surchargesDemonstration(), lecture],
      );
      expect(find.text(LibellesGroupe.erreur), findsOneWidget);
    });
  });

  testWidgets('une relecture en panne garde la liste, un refus la remplace', (
    WidgetTester tester,
  ) async {
    Object? panne;
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(
        tester,
        avis: true,
        surcharges: <Override>[
          ...surchargesDemonstration(),
          mesGroupesProvider.overrideWith((Ref _) async {
            final Object? erreur = panne;
            // ignore: only_throw_errors
            if (erreur != null) throw erreur;
            return GroupesDemonstrationLocale().mesGroupes();
          }),
        ],
      );
      await panneGardeRefusRemplace(
        tester,
        page: find.byType(MesGroupesPage),
        contenu: find.text('Classe Al-Fatiha'),
        erreur: find.text(LibellesGroupe.erreur),
        casser: (Object? e) => panne = e,
        relire: (ProviderContainer c) => c.invalidate(mesGroupesProvider),
      );
    });
  });

  // CAPTURE_DIR=... : la panne qui dure, « Lu à 14:05 » et « Réessayer ».
  group('captures, relecture ratee', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      testWidgets('lu a, ${langue.languageCode}', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        bool panne = false;
        await tester.pumpWidget(
          Directionality(
            textDirection: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: hoteTcA(
              Directionality(
                textDirection: langue == AppLocale.ar
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: const CoucheAvis(
                  avis: <Widget>[],
                  child: MesGroupesPage(),
                ),
              ),
              surcharges: <Override>[
                ...surchargesDemonstration(),
                mesGroupesProvider.overrideWith((Ref _) async {
                  if (panne) throw const SocketException('reseau');
                  return GroupesDemonstrationLocale().mesGroupes();
                }),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        panne = true;
        ProviderScope.containerOf(tester.element(find.byType(MesGroupesPage)))
            .invalidate(mesGroupesProvider);
        await tester.pump();
        await tester.pump();
        await tester.pump(AppDelais.lectureAncienne);
        await tester.pump();
        await tester.pump();
        await tester.pump(AppMouvement.avisEntree);
        await tester.pump(AppMouvement.avisEntree);
        expect(find.byKey(LectureAncienne.cle), findsOneWidget);
        await capturerVue(tester, 'lu-a-390-${langue.languageCode}');
      });
    }
  });

  testWidgets('la liste montre les groupes du jeu de demonstration', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(tester, surcharges: surchargesDemonstration());

      expect(find.text(LibellesGroupe.mesGroupesTitre), findsOneWidget);
      expect(find.byType(CarteGroupe), findsNWidgets(7));
      expect(find.text('Classe Al-Fatiha'), findsOneWidget);
      // La capacite de chaque groupe vient de sa donnee : deux seuils
      // differents cohabitent dans la meme liste.
      expect(find.text('4 / 5'), findsOneWidget);
      expect(find.text('3 / 4'), findsOneWidget);
    });
  });

  testWidgets('aucun groupe donne un etat subi, sans bouton', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(
        tester,
        surcharges: <Override>[
          portGroupesProvider.overrideWithValue(const FauxPortGroupes()),
          serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
        ],
      );

      expect(find.text(LibellesGroupe.aucunGroupe), findsOneWidget);
      expect(find.byType(CarteGroupe), findsNothing);
      final EmptyState vide = tester.widget<EmptyState>(
        find.byType(EmptyState),
      );
      expect(vide.registre, RegistreVide.subi);
      expect(vide.onAction, isNull);
    });
  });

  testWidgets('un echec de lecture propose de reessayer', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(
        tester,
        surcharges: <Override>[
          portGroupesProvider.overrideWithValue(
            const FauxPortGroupes(echoue: true),
          ),
          serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
        ],
      );

      expect(find.text(LibellesGroupe.erreur), findsOneWidget);
      expect(find.text(LibellesGroupe.reessayer), findsOneWidget);
    });
  });

  testWidgets('le chargement prend la forme de ce qui arrive', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await tester.pumpWidget(
        hoteTcA(
          const MesGroupesPage(),
          surcharges: <Override>[
            portGroupesProvider.overrideWithValue(
              const FauxPortGroupes(jamaisPret: true),
            ),
            serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
          ],
        ),
      );
      // Le squelette ne s'affiche qu'apres 200 ms : un squelette qui clignote
      // coute plus cher qu'il ne rassure.
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.byType(CarteGroupe), findsNothing);
    });
  });

  testWidgets('hors ligne, les cartes restent lisibles et Rejoindre, jamais '
      'grise, dit quand entrer sans entrer (BOUTONS-GRISES-1)', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      final List<String> annonces = ecouterAnnonces(tester);
      int appels = 0;
      await tester.pumpWidget(
        hoteTcA(
          MesGroupesPage(onRejoindre: (_) => appels++),
          surcharges: surchargesDemonstration(horsLigne: true),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Une seule source d'etat reseau, celle du bandeau partage.
      expect(find.byType(OfflineBanner), findsOneWidget);
      expect(find.byType(CarteGroupe), findsNWidgets(7));
      final Finder rejoindre = find.widgetWithText(
        ActionPrincipale,
        t.avantSalle.essayerBouton,
      );
      final Iterable<ActionPrincipale> boutons = tester
          .widgetList<ActionPrincipale>(rejoindre);
      expect(boutons, isNotEmpty);
      for (final ActionPrincipale bouton in boutons) {
        expect(bouton.onPress, isNotNull);
      }
      expect(find.text(t.tc.groupe.carte.entreeAttendReseau), findsNothing);

      await tester.ensureVisible(rejoindre.first);
      await tester.tap(rejoindre.first);
      await tester.pump();
      expect(appels, 0);
      expect(find.text(t.tc.groupe.carte.entreeAttendReseau), findsOneWidget);
      expect(annonces, <String>[t.tc.groupe.carte.entreeAttendReseau]);
      // La phrase ne redit pas « hors ligne » : seul le bandeau le dit.
      expect(
        t.tc.groupe.carte.entreeAttendReseau.toLowerCase(),
        isNot(contains('hors ligne')),
      );
    });
  });

  testWidgets('sans rappel branche, aucun Rejoindre (jamais grise)', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(tester, surcharges: surchargesDemonstration());
      expect(find.byType(CarteGroupe), findsNWidgets(7));
      expect(
        find.widgetWithText(ActionPrincipale, t.avantSalle.essayerBouton),
        findsNothing,
      );
    });
  });

  testWidgets('en ligne, Rejoindre appelle le rappel de l hote', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      String? ouvert;
      await tester.pumpWidget(
        hoteTcA(
          MesGroupesPage(onRejoindre: (_) => ouvert = 'appele'),
          surcharges: surchargesDemonstration(),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Avant T-5, le bouton dit « Essayer la camera et le micro » ; la carte
      // qui le porte peut etre plus bas dans la liste.
      final Finder bouton = find
          .widgetWithText(ActionPrincipale, t.avantSalle.essayerBouton)
          .first;
      await tester.ensureVisible(bouton);
      await tester.pump();
      await tester.tap(bouton);
      await tester.pump();
      expect(ouvert, 'appele');
    });
  });

  testWidgets('un groupe sans occurrence figure quand meme dans la liste', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(tester, surcharges: surchargesDemonstration());
      // Le Groupe est permanent : il existe avant d'avoir une seance.
      expect(find.text('Classe Sabil'), findsOneWidget);
      expect(find.text(LibellesGroupe.aucuneSeance), findsOneWidget);
    });
  });

  testWidgets('le jeu de demonstration couvre les six etats du temps', (
    WidgetTester tester,
  ) async {
    await avecLargeur(tester, largeurMobile, () async {
      await _poser(
        tester,
        surcharges: surchargesDemonstration(maintenant: ancreDemonstration),
      );

      expect(
        find.textContaining('Cours dans 3\u00A0h\u00A028'),
        findsOneWidget,
      );
      // An-Nour commence dans 13 minutes ; de T-20 a T-5 seul l'essai de la
      // camera et du micro est ouvert, la carte le dit.
      expect(find.textContaining(t.avantSalle.phaseCourt), findsWidgets);
      expect(
        find.textContaining(LibellesGroupe.attenteAvantDebut),
        findsOneWidget,
      );
      expect(find.textContaining('Reste 28\u00A0min'), findsOneWidget);
      expect(find.textContaining(LibellesGroupe.prolongee), findsOneWidget);
      expect(find.textContaining(LibellesGroupe.terminee), findsOneWidget);
      expect(find.text(LibellesGroupe.aucuneSeance), findsOneWidget);
    });
  });

  group('Mes classes 30/10 : liste B a l heure du serveur', () {
    // Deux Classes telles que la vue de production les rend : sans horloge.
    GroupSummaryVM classe(String id, String libelle) =>
        groupeDepuisLigne(<String, dynamic>{
          'groupe_id': id,
          'libelle': libelle,
          'seuil_max': 5,
          'nb_membres': 3,
          'teacher_id': 't1',
          'teacher_prenom': 'Aminata',
        });

    testWidgets('horloge relue : une panne garde le bouton, un refus le '
        'retire', (WidgetTester tester) async {
      final DateTime debut = DateTime.utc(2026, 10, 30, 17);
      final PortHorlogeSimule port = PortHorlogeSimule(
        debutUtc: debut,
        maintenant: () => debut.subtract(const Duration(minutes: 3)),
      );
      Object? erreur;
      await tester.pumpWidget(
        hoteTcA(
          MesGroupesPage(onRejoindre: (_) {}),
          surcharges: <Override>[
            portGroupesProvider.overrideWithValue(
              FauxPortGroupes(
                groupes: <GroupSummaryVM>[classe('g', 'Classe Proche')],
              ),
            ),
            horlogeClasseVivanteProvider.overrideWith((Ref _, String g) async* {
              final Object? e = erreur;
              // ignore: only_throw_errors
              if (e != null) throw e;
              yield await port.horlogeDe(groupeId: g);
            }),
            serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      final ProviderContainer c = ProviderScope.containerOf(
        tester.element(find.byType(MesGroupesPage)),
      );
      await horlogeRelue(
        tester,
        rejoindre: find.text(t.classe.entree.rejoindre),
        relire: (Object e) {
          erreur = e;
          c.invalidate(horlogeClasseVivanteProvider);
        },
      );
      // L'horaire n'est pas lu : jamais « aucune seance », et de quoi relire.
      expect(find.text(LibellesGroupe.aucuneSeance), findsNothing);
      expect(find.text(t.classe.entree.indisponibleCourt), findsOneWidget);
      erreur = null;
      await tester.tap(find.text(LibellesGroupe.reessayer));
      await tester.pump();
      await tester.pump();
      expect(find.text(t.classe.entree.rejoindre), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('la plus proche en tete et seule mise en avant ; pas de '
        'Rejoindre a T-21, Rejoindre a T-20 pile, une lecture par carte a '
        'l affichage puis une a la bascule', (WidgetTester tester) async {
      final DateTime debut = DateTime.utc(2026, 10, 30, 17);
      // T-20 moins 40 s : un battement a la minute arriverait 20 s trop tard.
      final DateTime depart = debut.subtract(
        const Duration(minutes: 20, seconds: 40),
      );
      Duration ecoule = Duration.zero;
      final PortHorlogeSimule port = PortHorlogeSimule(
        debutUtc: debut,
        maintenant: () => depart.add(ecoule),
        debutsParClasse: <String, DateTime>{
          'g-loin': debut.add(const Duration(hours: 3)),
        },
      );
      Future<void> avancer(Duration d) async {
        ecoule += d;
        await tester.pump(d);
        await tester.pump();
      }

      await tester.pumpWidget(
        hoteTcA(
          MesGroupesPage(onRejoindre: (_) {}),
          surcharges: <Override>[
            portGroupesProvider.overrideWithValue(
              FauxPortGroupes(
                groupes: <GroupSummaryVM>[
                  classe('g-loin', 'Classe Loin'),
                  classe('g-proche', 'Classe Proche'),
                ],
              ),
            ),
            portHorlogeSeanceProvider.overrideWithValue(port),
            serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(port.lectures, 2, reason: 'une lecture par carte a l affichage');
      expect(
        <String>[
          for (final CarteGroupe c in tester.widgetList<CarteGroupe>(
            find.byType(CarteGroupe),
          ))
            c.groupe.libelle,
        ],
        <String>['Classe Proche', 'Classe Loin'],
        reason: 'la plus proche en tete, dans l ordre de lecture',
      );
      AppCard carteDe(String libelle) => tester.widget<AppCard>(
        find.ancestor(of: find.text(libelle), matching: find.byType(AppCard)),
      );
      expect(carteDe('Classe Proche').dominante, isTrue);
      expect(carteDe('Classe Loin').dominante, isFalse);

      final Finder rejoindre = find.text(t.avantSalle.essayerBouton);
      expect(rejoindre, findsNothing, reason: 'T-20 moins 40 s');
      await avancer(const Duration(seconds: 39));
      expect(rejoindre, findsNothing, reason: 'T-20 moins 1 s');
      await avancer(const Duration(seconds: 1));
      expect(rejoindre, findsOneWidget, reason: 'T-20 pile');
      expect(port.lectures, 2, reason: 'rien relu avant la bascule');
      await avancer(margeBascule);
      expect(port.lectures, 3, reason: 'relue a la bascule de sa carte');
      expect(rejoindre, findsOneWidget);

      // Aucune relecture toutes les 30 s : rien jusqu'a T0.
      await avancer(const Duration(minutes: 19));
      expect(port.lectures, 3);
      await avancer(const Duration(minutes: 1));
      expect(port.lectures, 4, reason: 'relue a T0');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Captures creneaux 30/10 : /tc/groupes', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    testWidgets('(3) jeudi 10:00 Paris : la carte suit le jeudi, une fois', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final PortHorlogeSimule port = PortHorlogeSimule(
        debutUtc: DateTime.utc(2026, 10, 29, 17),
        maintenant: () => DateTime.utc(2026, 10, 29, 9),
        creneaux: <(DateTime, String)>[
          (DateTime.utc(2026, 11, 2, 17), 'Lundi 2 novembre'),
          (DateTime.utc(2026, 10, 29, 17), 'Jeudi 29 octobre'),
        ],
      );
      await tester.pumpWidget(
        hoteTcA(
          MesGroupesPage(onRejoindre: (_) {}),
          surcharges: <Override>[
            portGroupesProvider.overrideWithValue(
              FauxPortGroupes(
                groupes: <GroupSummaryVM>[
                  groupeDepuisLigne(<String, dynamic>{
                    'groupe_id': 'g-creneaux',
                    'libelle': 'Al-Fatiha',
                    'seuil_max': 5,
                    'nb_membres': 4,
                    'teacher_id': 't1',
                    'teacher_prenom': 'Aminata',
                  }),
                ],
              ),
            ),
            portHorlogeSeanceProvider.overrideWithValue(port),
            serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(CarteGroupe), findsOneWidget, reason: 'une fois');
      expect(find.textContaining('Jeudi 29 octobre'), findsWidgets);
      expect(find.textContaining('Lundi'), findsNothing);
      expect(
        find.textContaining(RegExp(r'8\sh\s00'), findRichText: true),
        findsOneWidget,
      );
      await capturerVue(tester, '3-tc-groupes');
    });
  });
}
