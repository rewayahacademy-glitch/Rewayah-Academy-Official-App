// LOT 3 · BIBLIOTHEQUE-UNE : ce que l'eleve voit d'un catalogue unique, par le
// VRAI routeur de l'application (jamais une page montee seule).
//
// Ce que le test prouve : le catalogue montre les types neufs (audio, video,
// lien externe) avec leur description ; le mot « support » ne s'affiche nulle
// part (fr, puis ar) ; les cinq etats existent (chargement, contenu, vide,
// erreur, hors ligne) ; la fiche d'un lien externe ouvre une adresse https et
// seulement elle, sans bouton qui ferait semblant hors navigateur ; la fiche
// d'un audio ouvre par le lien de lecture signe ; la fiche du Coran ouvre le
// lecteur du Coran ; un document sans version dit qu'il n'y a rien a ouvrir.
// Puis, sans ecran : le manifeste du serveur, les filtres, les rayons, les
// URL de vignette et de lecture (https seulement).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_supabase.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ouvreur_onglet.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ouvrir_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/port_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/recherche_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/vignettes_supabase.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_telechargement.dart';
import 'package:rewayah_academy/core/tc_telechargement/telechargement_supabase.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart' hide FauxServiceReseau;
import '../../teaching_core/b/faux/faux_ports_b.dart';

final Uri _lecture = Uri.parse('https://stockage.exemple/lecture?sig=60S');

/// Un depot qui rend un lien de lecture et compte les demandes.
class _Liens extends ArtefactsLocaux {
  int demandes = 0;

  @override
  bool get lienLectureServi => true;

  @override
  Future<Uri> lienLecture(String resourceVersionId) {
    demandes++;
    return Future<Uri>.value(_lecture);
  }
}

/// Un onglet ouvert d'avance, dont les gestes se lisent.
class _Onglet implements OngletEnAttente {
  final List<String> gestes = <String>[];

  @override
  void mener(Uri lien) => gestes.add('$lien');

  @override
  void fermer() => gestes.add('ferme');
}

/// Un serveur qui refuse la lecture.
class _Refus extends _Liens {
  @override
  Future<Uri> lienLecture(String resourceVersionId) =>
      Future<Uri>.error(const EchecArtefact('lecture refusee'));
}

class _Panne extends _Liens {
  @override
  Future<Uri> lienLecture(String resourceVersionId) =>
      Future<Uri>.error(Exception('reseau'));
}

final List<LibraryResource> _catalogue = <LibraryResource>[
  ressource(
    id: 'coran',
    titre: 'Le Coran',
    type: TypeRessource.quran,
    langue: 'ar',
    description: 'Le Coran en entier, page par page.',
  ),
  ressource(
    id: 'audio',
    titre: 'Les lettres, a l\'oreille',
    type: TypeRessource.audio,
    description: 'La voix de la direction, lettre par lettre.',
    ordre: 1,
    etapes: <String>['E_LETTRES'],
  ),
  ressource(
    id: 'pdf',
    titre: 'Le livre de lecture',
    type: TypeRessource.pdf,
    description: 'Les pages du livre.',
    ordre: 2,
  ),
  ressource(
    id: 'lien',
    titre: 'Un site de reference',
    type: TypeRessource.lienExterne,
    description: 'Un site pour aller plus loin.',
    lienExterne: 'https://exemple.org/page',
    rayon: codeRayonPlusLoin,
  ),
  ressource(
    id: 'video',
    titre: 'Une video du cours',
    type: TypeRessource.video,
    description: 'La video du cours, par lien.',
    lienExterne: 'https://video.exemple.org/v/1',
    rayon: codeRayonPlusLoin,
  ),
];

List<Override> _surcharges({
  List<LibraryResource>? ressources,
  _Liens? depot,
  bool horsLigne = false,
  PortCatalogue? catalogue,
  OuvreurOnglet? ouvreur,
}) {
  final List<LibraryResource> r = ressources ?? _catalogue;
  final ArtefactsLocaux artefacts = depot ?? ArtefactsLocaux();
  return <Override>[
    portCatalogueProvider.overrideWithValue(
      catalogue ?? CatalogueLocal(ressources: r),
    ),
    portVersionsRessourceProvider.overrideWithValue(
      VersionsLocales(
        parRessource: <String, List<ResourceVersion>>{
          for (final LibraryResource x in r)
            if (x.publiee)
              x.id: <ResourceVersion>[
                version(id: 'v-${x.id}', resourceId: x.id),
              ],
        },
      ),
    ),
    portTelechargementProvider.overrideWithValue(artefacts),
    lecteurArtefactProvider.overrideWithValue(artefacts),
    depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    ouvreurOngletProvider.overrideWithValue(ouvreur),
    portCapaciteEleveProvider.overrideWithValue(
      const PortCapaciteEleveFactice(autonomes: <String>{}),
    ),
  ];
}

Future<GoRouter> _monter(
  WidgetTester tester,
  String adresse,
  List<Override> surcharges, {
  Size taille = const Size(1200, 2600),
  double echelle = 1,
  TextDirection? direction,
}) => monterRouteur(
  tester,
  adresse,
  // L'eleve n'a plus l'ancienne liste (il a celle d'Apprendre) ; la LISTE se
  // lit ici en tuteur, la fiche d'un document reste celle de l'eleve.
  source: FausseSourceSession(
    sessionActive(
      Uri.parse(adresse).path == Routes.tcBibliotheque
          ? AppRole.guardian
          : AppRole.student,
    ),
  ),
  taille: taille,
  surcharges: surcharges,
  echelle: echelle,
  direction: direction,
);

Finder _cle(String k) => find.byKey(ValueKey<String>(k));

/// Tous les textes visibles de l'ecran.
List<String> _textes(WidgetTester tester) => <String>[
  for (final Text w in tester.widgetList<Text>(find.byType(Text)))
    if (w.data != null) w.data!,
];

final RegExp _motSupport = RegExp(r'\bsupports?\b', caseSensitive: false);

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('le catalogue, par le routeur reel', () {
    testWidgets('contenu : types neufs, descriptions, aucun mot « support »', (
      tester,
    ) async {
      await _monter(tester, Routes.tcBibliotheque, _surcharges());
      for (final String titre in <String>[
        'Le Coran',
        'Les lettres, a l\'oreille',
        'Le livre de lecture',
        'Un site de reference',
        'Une video du cours',
      ]) {
        expect(find.text(titre), findsOneWidget, reason: titre);
      }
      expect(
        find.text('La voix de la direction, lettre par lettre.'),
        findsOne,
      );
      expect(find.text('Un site pour aller plus loin.'), findsOne);
      expect(find.textContaining('Audio'), findsWidgets);
      expect(find.textContaining('Vidéo'), findsWidgets);
      expect(find.textContaining('Lien externe'), findsWidgets);
      // Le Coran est un document comme les autres, dit comme chez l'eleve.
      expect(find.text(t.apprendre.bibliotheque.coran.edition), findsOne);
      expect(find.text('Le Coran en entier, page par page.'), findsNothing);
      final List<String> fautes = _textes(tester)
          .where(_motSupport.hasMatch)
          .toList();
      expect(
        fautes,
        isEmpty,
        reason: 'Le mot « support » s\'affiche : $fautes',
      );
    });

    testWidgets('contenu en arabe : aucun mot « support », libelles arabes', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        Routes.tcBibliotheque,
        _surcharges(),
        direction: TextDirection.rtl,
      );
      // Le serveur n'a que le titre francais ; le Coran se nomme en arabe.
      expect(find.text('Le Coran'), findsNothing);
      expect(find.text(t.apprendre.bibliotheque.coran.titre), findsWidgets);
      expect(find.text(t.tc.bibliotheque.type.audio), findsWidgets);
      expect(t.tc.bibliotheque.type.audio, 'صوت');
      expect(_textes(tester).where(_motSupport.hasMatch), isEmpty);
    });

    testWidgets('vide : une phrase, sans le mot « support »', (tester) async {
      await _monter(
        tester,
        Routes.tcBibliotheque,
        _surcharges(ressources: const <LibraryResource>[]),
      );
      expect(find.text(t.tc.bibliotheque.vide.message), findsOneWidget);
      expect(
        t.tc.bibliotheque.vide.message,
        'Aucun document publié pour le moment',
      );
      expect(_motSupport.hasMatch(t.tc.bibliotheque.vide.invitation), isFalse);
    });

    testWidgets(
      'erreur : la bibliotheque dit qu\'elle n\'a pas pu etre chargee',
      (tester) async {
        await _monter(
          tester,
          Routes.tcBibliotheque,
          _surcharges(catalogue: CatalogueEnEchec()),
        );
        expect(find.text(t.tc.bibliotheque.indisponible.message), findsOne);
        expect(find.text(t.tc.bibliotheque.indisponible.action), findsOne);
      },
    );

    testWidgets('hors ligne : les cartes restent, aucune n\'est retiree', (
      tester,
    ) async {
      await _monter(
        tester,
        Routes.tcBibliotheque,
        _surcharges(horsLigne: true),
      );
      expect(find.text('Le livre de lecture'), findsOneWidget);
      expect(find.text('Un site de reference'), findsOneWidget);
    });
  });

  // MOUSHAF-2312 (directeur, 23/12/2026 : « on clique sur une couverture et
  // c'est ouvert »).
  group('toucher une carte ouvre le document', () {
    String chemin(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

    Future<GoRouter> monterEnseignant(
      WidgetTester tester,
      List<Override> surcharges,
    ) => monterRouteur(
      tester,
      Routes.tcBibliotheque,
      source: FausseSourceSession(sessionActive(AppRole.teacher)),
      taille: const Size(1200, 2600),
      surcharges: surcharges,
    );

    testWidgets('le Coran : le lecteur, sans page intermediaire', (
      tester,
    ) async {
      final GoRouter r = await monterEnseignant(tester, _surcharges());
      await tester.tap(find.text('Le Coran'));
      await stabiliser(tester);
      expect(find.byType(MushafPage), findsOneWidget);
      expect(chemin(r), isNot('${Routes.tcBibliotheque}/coran'));
    });

    testWidgets('un PDF : son lien de lecture, demande une fois', (
      tester,
    ) async {
      final _Liens depot = _Liens();
      final List<Uri> ouverts = <Uri>[];
      final GoRouter r = await monterEnseignant(
        tester,
        _surcharges(
          depot: depot,
          ouvreur: (Uri lien) {
            ouverts.add(lien);
            return true;
          },
        ),
      );
      await tester.tap(find.text('Le livre de lecture'));
      await stabiliser(tester);
      expect(ouverts, <Uri>[_lecture]);
      expect(depot.demandes, 1);
      expect(chemin(r), Routes.tcBibliotheque);
    });

    testWidgets('l onglet s ouvre sous le doigt, puis recoit le lien', (
      tester,
    ) async {
      final _Onglet onglet = _Onglet();
      await monterEnseignant(tester, <Override>[
        ..._surcharges(depot: _Liens(), ouvreur: (Uri _) => false),
        ongletEnAttenteProvider.overrideWithValue(() => onglet),
      ]);
      await tester.tap(find.text('Le livre de lecture'));
      await stabiliser(tester);
      expect(onglet.gestes, <String>['$_lecture']);
    });

    testWidgets('le serveur refuse (droit absent, non achete) : rien ne '
        's ouvre, la page du document le dit', (tester) async {
      final _Onglet onglet = _Onglet();
      final GoRouter r = await monterEnseignant(tester, <Override>[
        ..._surcharges(depot: _Refus(), ouvreur: (Uri _) => fail('ouvert')),
        ongletEnAttenteProvider.overrideWithValue(() => onglet),
      ]);
      await tester.tap(find.text('Le livre de lecture'));
      await stabiliser(tester);
      expect(onglet.gestes, <String>['ferme']);
      expect(chemin(r), '${Routes.tcBibliotheque}/pdf');
      expect(find.text(t.tc.bibliotheque.rendu.lienIndisponible), findsOne);
      expect(
        find.byKey(const ValueKey<String>('rendu-ouvrir')),
        findsNothing,
        reason: 'un refus ne porte pas de bouton qui echouerait',
      );
    });

    for (final (String cas, String Function() phrase, List<Override> sur)
        in <(String, String Function(), List<Override>)>[
          (
            'hors ligne',
            () => t.tc.bibliotheque.rendu.lienHorsLigne,
            _surcharges(
              depot: _Liens(),
              horsLigne: true,
              ouvreur: (Uri _) => fail('ouvert'),
            ),
          ),
          (
            'l onglet est bloque',
            () => t.tc.bibliotheque.rendu.lienBloque,
            _surcharges(depot: _Liens(), ouvreur: (Uri _) => false),
          ),
          (
            'la demande tombe en panne',
            () => t.tc.bibliotheque.rendu.lienEchec,
            _surcharges(depot: _Panne(), ouvreur: (Uri _) => fail('ouvert')),
          ),
        ]) {
      for (final AppRole role in <AppRole>[AppRole.teacher, AppRole.student]) {
        // Hors ligne, la carte de l'enseignant le dit elle-meme (test suivant).
        if (cas == 'hors ligne' && role == AppRole.teacher) continue;
        testWidgets('$cas (${role.name}) : la page du document le dit, et '
            'propose de reessayer', (tester) async {
          await monterRouteur(
            tester,
            role == AppRole.teacher
                ? Routes.tcBibliotheque
                : Routes.eleveApprendre,
            source: FausseSourceSession(sessionActive(role)),
            taille: const Size(1200, 2600),
            surcharges: sur,
          );
          await tester.tap(find.text('Le livre de lecture'));
          await stabiliser(tester);
          expect(find.text(phrase()), findsOne);
          expect(find.text(t.tc.bibliotheque.rendu.reessayer), findsOne);
        });
      }
    }

    testWidgets('hors ligne, la carte de l enseignant dit pourquoi elle ne '
        's ouvre pas', (tester) async {
      final GoRouter r = await monterEnseignant(
        tester,
        _surcharges(
          depot: _Liens(),
          horsLigne: true,
          ouvreur: (Uri _) => fail('ouvert'),
        ),
      );
      expect(
        find.text(t.tc.bibliotheque.message.horsLigneNonTelecharge),
        findsWidgets,
      );
      await tester.tap(find.text('Le livre de lecture'));
      await stabiliser(tester);
      expect(chemin(r), Routes.tcBibliotheque);
    });

    test('la cause ne se lit qu une fois, et pour ce document seulement', () {
      final CauseOuverture causes = CauseOuverture()
        ..poser('v1', EchecOuverture.bloque);
      expect(causes.prendre('v1'), EchecOuverture.bloque);
      expect(causes.prendre('v1'), isNull);
      causes.poser('v1', EchecOuverture.echec);
      expect(causes.prendre('v2'), isNull);
    });

    testWidgets('un lien externe : sa page, qui demande avant de quitter '
        'l application', (tester) async {
      final GoRouter r = await monterEnseignant(
        tester,
        _surcharges(ouvreur: (Uri _) => fail('ouvert sans accord')),
      );
      await tester.tap(find.text('Un site de reference'));
      await stabiliser(tester);
      expect(chemin(r), '${Routes.tcBibliotheque}/lien');
    });

    testWidgets('« A propos » mene a la page du document, sans mot technique', (
      tester,
    ) async {
      final GoRouter r = await monterEnseignant(tester, _surcharges());
      await tester.tap(
        find.bySemanticsLabel(
          t.tc.bibliotheque.action.details(titre: 'Le livre de lecture'),
        ),
      );
      await stabiliser(tester);
      expect(chemin(r), '${Routes.tcBibliotheque}/pdf');
      // Le Coran n'a pas ce second bouton (sa couverture l'ouvre) ; sa page
      // reste a son adresse.
      r.go('${Routes.tcBibliotheque}/coran');
      await stabiliser(tester);
      expect(find.text('Le Coran'), findsWidgets);
      expect(find.text(t.tc.bibliotheque.offline.indisponible), findsNothing);
      final RegExp technique = RegExp('pageable|searchable|madina|hafs-604');
      expect(_textes(tester).where(technique.hasMatch), isEmpty);
      expect(
        find.text(t.tc.bibliotheque.message.aucunTelechargement),
        findsNothing,
      );
    });
  });

  group('arabe de contenu : la police du Coran (directeur, 13/11/2026)', () {
    String? police(WidgetTester tester, String texte) =>
        tester.widget<Text>(find.text(texte).first).style?.fontFamily;

    final List<LibraryResource> arabe = <LibraryResource>[
      ressource(
        id: 'coran',
        titre: 'Le Coran',
        type: TypeRessource.quran,
        langue: 'ar',
        description: 'Le Coran en entier, page par page.',
      ),
      ressource(
        id: 'tajwid',
        titre: 'أحكام التجويد',
        type: TypeRessource.pdf,
        langue: 'ar',
        description: 'شرح مبسط لأحكام النون الساكنة.',
      ),
      ressource(
        id: 'livre',
        titre: 'Le livre de lecture',
        type: TypeRessource.pdf,
        description: 'Les pages du livre.',
      ),
    ];

    testWidgets('la vignette du Coran porte son '
        'titre arabe en police du Coran', (tester) async {
      await _monter(
        tester,
        Routes.tcBibliotheque,
        _surcharges(ressources: arabe),
      );
      // Le texte n'est pas recopie : c'est celui de la couverture partagee
      // (l'etagere de la salle), la meme dans les deux langues.
      final String titre = t.salle.etagere.coranCouverture.titre;
      final Finder dessine = find.text(titre, findRichText: true);
      expect(dessine, findsWidgets);
      expect(
        tester.widget<RichText>(dessine.first).text.style?.fontFamily,
        'UthmanicHafs',
      );
    });

    testWidgets('titre et description arabes d\'un document : police du '
        'Coran ; le texte francais garde la sienne', (tester) async {
      await _monter(
        tester,
        Routes.tcBibliotheque,
        _surcharges(ressources: arabe),
      );
      expect(police(tester, 'أحكام التجويد'), 'UthmanicHafs');
      expect(police(tester, 'شرح مبسط لأحكام النون الساكنة.'), 'UthmanicHafs');
      expect(police(tester, 'Le livre de lecture'), isNot('UthmanicHafs'));
      expect(police(tester, 'Les pages du livre.'), isNot('UthmanicHafs'));
    });

    testWidgets('la fiche du document : titre et description arabes', (
      tester,
    ) async {
      await _monter(
        tester,
        '${Routes.tcBibliotheque}/tajwid',
        _surcharges(ressources: arabe),
      );
      expect(police(tester, 'أحكام التجويد'), 'UthmanicHafs');
      expect(police(tester, 'شرح مبسط لأحكام النون الساكنة.'), 'UthmanicHafs');
    });

    testWidgets('l\'arabe d\'interface garde sa police (interface en arabe)', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        Routes.tcBibliotheque,
        _surcharges(ressources: arabe),
        direction: TextDirection.rtl,
      );
      // Un libelle d'interface (le titre de la page) n'est jamais en police
      // du Coran, alors que le titre arabe d'un document, lui, l'est.
      final String titrePage = t.tc.bibliotheque.titre;
      expect(find.text(titrePage), findsWidgets);
      for (final Text w in tester.widgetList<Text>(find.text(titrePage))) {
        expect(w.style?.fontFamily, isNot('UthmanicHafs'));
      }
      expect(police(tester, 'أحكام التجويد'), 'UthmanicHafs');
    });
  });

  group('la fiche d\'un document, par le routeur reel', () {
    testWidgets(
      'lien externe : l\'adresse https, ouverte seulement sur le web',
      (tester) async {
        final List<Uri> ouverts = <Uri>[];
        await _monter(
          tester,
          '${Routes.tcBibliotheque}/lien',
          _surcharges(
            ouvreur: (Uri u) {
              ouverts.add(u);
              return true;
            },
          ),
        );
        expect(_cle('rendu-lien'), findsOneWidget);
        expect(find.text('https://exemple.org/page'), findsOneWidget);
        expect(
          find.text(t.tc.bibliotheque.rendu.lienAutreSite),
          findsOneWidget,
        );
        expect(find.text('Un site pour aller plus loin.'), findsOneWidget);
        // On demande toujours avant de quitter l'application.
        await tester.tap(_cle('rendu-ouvrir-lien'));
        await tester.pumpAndSettle();
        expect(_cle('rendu-lien-confirmation'), findsOneWidget);
        expect(find.text(t.tc.bibliotheque.rendu.confirmerTitre), findsWidgets);
        expect(ouverts, isEmpty);
        // « Rester » : rien ne s'ouvre.
        await tester.tap(_cle('rendu-lien-confirmer-rester'));
        await tester.pumpAndSettle();
        expect(ouverts, isEmpty);
        expect(_cle('rendu-lien-confirmation'), findsNothing);
        // « Ouvrir le lien » : il s'ouvre, une seule fois.
        await tester.tap(_cle('rendu-ouvrir-lien'));
        await tester.pumpAndSettle();
        await tester.tap(_cle('rendu-lien-confirmer-ouvrir'));
        await tester.pumpAndSettle();
        expect(ouverts, <Uri>[Uri.parse('https://exemple.org/page')]);
        // Et chaque ouverture redemande.
        await tester.tap(_cle('rendu-ouvrir-lien'));
        await tester.pumpAndSettle();
        expect(_cle('rendu-lien-confirmation'), findsOneWidget);
        expect(ouverts, hasLength(1));
      },
    );

    testWidgets('la confirmation d\'un lien se lit aussi en arabe', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      final List<Uri> ouverts = <Uri>[];
      await _monter(
        tester,
        '${Routes.tcBibliotheque}/lien',
        _surcharges(
          ouvreur: (Uri u) {
            ouverts.add(u);
            return true;
          },
        ),
        direction: TextDirection.rtl,
      );
      await tester.tap(_cle('rendu-ouvrir-lien'));
      await tester.pumpAndSettle();
      expect(
        find.text(t.tc.bibliotheque.rendu.confirmerPhrase),
        findsOneWidget,
      );
      expect(_textes(tester).where(_motSupport.hasMatch), isEmpty);
      await tester.tap(_cle('rendu-lien-confirmer-ouvrir'));
      await tester.pumpAndSettle();
      expect(ouverts, hasLength(1));
    });

    testWidgets('D2 : la lecture du Coran et l\'ecole suivie, quand elles '
        'sont renseignees', (tester) async {
      await _monter(
        tester,
        '${Routes.tcBibliotheque}/lien',
        _surcharges(
          ressources: <LibraryResource>[
            ressource(
              id: 'lien',
              titre: 'Les ablutions',
              type: TypeRessource.lienExterne,
              description: 'Les gestes, un par un.',
              lienExterne: 'https://exemple.org/page',
              lectureCoran: 'warsh',
              ecolePriere: 'Ecole malikite',
            ),
          ],
        ),
      );
      expect(_cle('detail-lecture-coran'), findsOneWidget);
      expect(find.text('Warsh'), findsOneWidget);
      expect(_cle('detail-ecole-priere'), findsOneWidget);
      expect(find.text('Ecole malikite'), findsOneWidget);
    });

    testWidgets('D2 : rien n\'est affiche quand rien n\'est renseigne', (
      tester,
    ) async {
      await _monter(tester, '${Routes.tcBibliotheque}/lien', _surcharges());
      expect(_cle('detail-lecture-coran'), findsNothing);
      expect(_cle('detail-ecole-priere'), findsNothing);
    });

    testWidgets('un lien n\'a aucun fichier : pas de bouton hors ligne', (
      tester,
    ) async {
      await _monter(tester, '${Routes.tcBibliotheque}/lien', _surcharges());
      expect(find.text(t.tc.bibliotheque.action.telecharger), findsNothing);
    });

    testWidgets('lien externe hors navigateur : la phrase, aucun bouton', (
      tester,
    ) async {
      await _monter(tester, '${Routes.tcBibliotheque}/lien', _surcharges());
      expect(_cle('rendu-lien'), findsOneWidget);
      expect(_cle('rendu-ouvrir-lien'), findsNothing);
      expect(
        find.text(t.tc.bibliotheque.rendu.lienSansNavigateur),
        findsOneWidget,
      );
    });

    testWidgets('une adresse qui n\'est pas https n\'est jamais ouverte', (
      tester,
    ) async {
      await _monter(
        tester,
        '${Routes.tcBibliotheque}/lien',
        _surcharges(
          ressources: <LibraryResource>[
            ressource(
              id: 'lien',
              titre: 'Un lien',
              type: TypeRessource.lienExterne,
              description: 'd',
              lienExterne: 'http://exemple.org/page',
            ),
          ],
          ouvreur: (Uri _) => true,
        ),
      );
      expect(_cle('rendu-lien-absent'), findsOneWidget);
      expect(_cle('rendu-ouvrir-lien'), findsNothing);
    });

    testWidgets(
      'audio : « Ouvrir » demande le lien de lecture a chaque ouverture',
      (tester) async {
        final _Liens depot = _Liens();
        final List<Uri> ouverts = <Uri>[];
        await _monter(
          tester,
          '${Routes.tcBibliotheque}/audio',
          _surcharges(
            depot: depot,
            ouvreur: (Uri u) {
              ouverts.add(u);
              return true;
            },
          ),
        );
        await tester.tap(_cle('rendu-ouvrir'));
        await tester.pumpAndSettle();
        expect(depot.demandes, 1);
        expect(ouverts, <Uri>[_lecture]);
      },
    );

    testWidgets('audio hors navigateur : l\'etat honnete, aucun bouton', (
      tester,
    ) async {
      await _monter(tester, '${Routes.tcBibliotheque}/audio', _surcharges());
      expect(_cle('rendu-sans-lecteur'), findsOneWidget);
      expect(find.text(t.tc.bibliotheque.rendu.sansLecteur), findsOneWidget);
      expect(_cle('rendu-ouvrir'), findsNothing);
    });

    testWidgets('le Coran : un document qui ouvre le lecteur du Coran', (
      tester,
    ) async {
      final GoRouter r = await monterRouteur(
        tester,
        '${Routes.tcBibliotheque}/coran',
        source: FausseSourceSession(sessionActive(AppRole.student)),
        taille: const Size(1200, 2600),
        surcharges: _surcharges(),
      );
      expect(find.text(t.tc.bibliotheque.detail.renduCoran), findsOneWidget);
      expect(_cle('rendu-ouvrir-mushaf'), findsOneWidget);
      // Le geste « Ouvrir le mushaf » mene a Routes.eleveCoran : prouve avec un
      // lecteur du Coran branche dans rendu_lecture_test.dart ; ici, par le
      // routeur reel, on prouve que le Coran est un document du catalogue qui
      // propose ce geste.
      expect(
        r.routerDelegate.currentConfiguration.uri.path,
        endsWith('/coran'),
      );
    });

    testWidgets('sans version publiee : rien a ouvrir, dit tel quel', (
      tester,
    ) async {
      await _monter(
        tester,
        '${Routes.tcBibliotheque}/pdf',
        _surcharges(
          ressources: <LibraryResource>[
            ressource(
              id: 'pdf',
              titre: 'Le livre',
              type: TypeRessource.pdf,
              versionCourante: null,
            ),
          ],
        ),
      );
      expect(find.text(t.tc.bibliotheque.detail.sansVersion), findsOneWidget);
    });
  });

  group('sans ecran : ce que dit le serveur', () {
    test('le manifeste porte description, rayon, etapes, lien et vignette', () {
      final LibraryResource r = LibraryResource.depuisJson(
        const <String, dynamic>{
          'id': 'r1',
          'title': 'Les lettres',
          'short_title': 'Lettres',
          'resource_type': 'audio',
          'language': 'ar',
          'category': 'lecture',
          'access_policy': 'inscrits',
          'offline_policy': 'jamais',
          'current_version_id': 'v1',
          'description': 'La voix de la direction.',
          'lien_externe': null,
          'ordre': 3,
          'rayon': <String, dynamic>{
            'code': 'plus_loin',
            'titre_fr': 'Pour aller plus loin',
            'titre_ar': 'للتعمّق أكثر',
            'ordre': 2,
          },
          'etapes': <String>['E_LETTRES', 'E_VOYELLES'],
          'vignette': true,
        },
      );
      expect(r.resourceType, TypeRessource.audio);
      expect(r.description, 'La voix de la direction.');
      expect(r.ordre, 3);
      expect(r.rayon, codeRayonPlusLoin);
      expect(r.etapes, <String>['E_LETTRES', 'E_VOYELLES']);
      expect(r.aVignette, isTrue);
      expect(r.lienExterne, isNull);
    });

    test('un ancien manifeste (sans les cles neuves) se lit encore', () {
      final LibraryResource r = LibraryResource.depuisJson(
        const <String, dynamic>{'id': 'r1', 'resource_type': 'pdf'},
      );
      expect(r.rayon, codeRayonCours);
      expect(r.etapes, isEmpty);
      expect(r.aVignette, isFalse);
      expect(r.description, isNull);
    });

    test('les types neufs et la famille « document »', () {
      expect(TypeRessource.depuisSql('audio'), TypeRessource.audio);
      expect(TypeRessource.depuisSql('video'), TypeRessource.video);
      expect(
        TypeRessource.depuisSql('external_link'),
        TypeRessource.lienExterne,
      );
      expect(TypeRessource.pdf.estDocument, isTrue);
      expect(TypeRessource.texteStructure.estDocument, isTrue);
      expect(TypeRessource.audio.estDocument, isFalse);
      expect(TypeRessource.lienExterne.estDocument, isFalse);
    });

    test('les filtres partent au serveur sous leurs cles', () {
      expect(
        CatalogueSupabase.filtreServeur(
          const FiltreCatalogue(
            types: <TypeRessource>{TypeRessource.video, TypeRessource.audio},
            rayon: codeRayonPlusLoin,
            etape: 'E_LETTRES',
          ),
        ),
        <String, dynamic>{
          'types': <String>['audio', 'video'],
          'rayon': 'plus_loin',
          'etape': 'E_LETTRES',
        },
      );
      expect(const FiltreCatalogue(rayon: 'cours').vide, isFalse);
      expect(const FiltreCatalogue().vide, isTrue);
    });

    test('le filtre local par rayon et par etape', () {
      final List<LibraryResource> ressources = <LibraryResource>[
        ressource(id: 'a', rayon: codeRayonCours, etapes: <String>['E1']),
        ressource(id: 'b', rayon: codeRayonPlusLoin),
      ];
      expect(
        RechercheCatalogue.filtrer(
          ressources,
          const FiltreCatalogue(rayon: codeRayonPlusLoin),
        ).map((LibraryResource r) => r.id),
        <String>['b'],
      );
      expect(
        RechercheCatalogue.filtrer(
          ressources,
          const FiltreCatalogue(etape: 'E1'),
        ).map((LibraryResource r) => r.id),
        <String>['a'],
      );
    });

    test('la recherche lit aussi la description', () {
      final List<LibraryResource> ressources = <LibraryResource>[
        ressource(id: 'a', titre: 'Un titre', description: 'La voix du cheikh'),
        ressource(id: 'b', titre: 'Autre'),
      ];
      expect(
        RechercheCatalogue.chercher(
          ressources,
          'voix',
        ).map((LibraryResource r) => r.id),
        <String>['a'],
      );
    });

    test('les rayons : intitule selon la langue, ordre croissant', () {
      const RayonBibliotheque r = RayonBibliotheque(
        code: 'plus_loin',
        titreFr: 'Pour aller plus loin',
        titreAr: 'للتعمّق أكثر',
        ordre: 2,
      );
      expect(r.titrePour('fr'), 'Pour aller plus loin');
      expect(r.titrePour('ar'), 'للتعمّق أكثر');
      expect(r.titrePour('en'), 'Pour aller plus loin');
    });

    test('les URL de vignette et de lecture : https seulement', () {
      expect(
        VignettesSupabase.lireUrls(const <String, dynamic>{
          'urls': <String, dynamic>{
            'a': 'https://stockage.exemple/a.png?sig=1',
            'b': 'http://stockage.exemple/b.png',
            'c': 'javascript:alert(1)',
            'd': 42,
          },
        }).keys,
        <String>['a'],
      );
      expect(VignettesSupabase.lireUrls('rien'), isEmpty);
      expect(
        TelechargementSupabase.lireLien(const <String, dynamic>{
          'url': 'https://stockage.exemple/doc?sig=1',
        }).host,
        'stockage.exemple',
      );
      expect(
        () => TelechargementSupabase.lireLien(const <String, dynamic>{
          'url': 'http://stockage.exemple/doc',
        }),
        throwsA(isA<EchecArtefact>()),
      );
      expect(
        () => TelechargementSupabase.lireLien(null),
        throwsA(isA<EchecArtefact>()),
      );
    });
  });
}
