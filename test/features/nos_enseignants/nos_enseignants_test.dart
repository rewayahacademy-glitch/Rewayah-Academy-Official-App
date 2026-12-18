// NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, directeur, 03/12/2026) : la
// page des enseignants de l'academie et des candidats en cours.
//
// 1. Le contrat : lecture des lignes, de la fiche, des valeurs des filtres, et
//    du curseur (un objet du serveur, rendu opaque puis renvoye tel quel).
// 2. La liste : les cinq etats (chargement, contenu, vide, erreur, hors
//    ligne), les filtres (le pays envoie ses fuseaux), le pied « Precedents /
//    Suivants » par curseur, « Tout effacer », la page reservee ; le drapeau
//    du pays sur la ligne de legende (12/12/2026) ; la vraie photo.
// 3. La fiche : le pays du fuseau avec son drapeau (detail de profil), aucun
//    pays pour un fuseau generique, la bio, le parcours declare, la personne
//    absente, l'erreur ; jamais un nom de famille complet. La fiche ecrite a
//    la premiere personne (H21) a ses propres tests :
//    `fiche_humaine_h21_test.dart`.
// 4. L'entree du Compte et les routes.
// 5. Les captures (R3) : 390, 1280 et 1440, francais clair et arabe sombre.
//
// Donnees fictives.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/core/widgets/pays_enseignant.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/nos_enseignants/fiche_enseignant_vitrine_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/libelles_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/ligne_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/nos_enseignants_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/nos_enseignants_supabase.dart';
import 'package:rewayah_academy/features/nos_enseignants/port_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/routes_nos_enseignants.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../../support/rangee_plus.dart';

// ---------------------------------------------------------------------------
// Donnees fictives.

const EnseignantVitrine _aminata = EnseignantVitrine(
  id: 'ens-aminata',
  prenom: 'Aminata',
  initiale: 'D',
  genre: 'female',
  langues: <String>['francais', 'poular'],
  aPhoto: true,
  photoCle: 'ens-aminata/photo.jpg',
  fuseau: 'Europe/Paris',
);

const EnseignantVitrine _ibrahima = EnseignantVitrine(
  id: 'cand-ibrahima',
  prenom: 'Ibrahima',
  initiale: 'S',
  genre: 'male',
  langues: <String>['francais'],
  aPhoto: true,
  photoCle: 'cand-ibrahima/photo.jpg',
  fuseau: 'Africa/Dakar',
);

const EnseignantVitrine _youssouf = EnseignantVitrine(
  id: 'ens-youssouf',
  prenom: 'Youssouf',
  initiale: 'K',
  genre: 'male',
  langues: <String>['english'],
  fuseau: 'UTC',
);

/// Le fuseau de chaque personne (lu dans la fiche, et pour le filtre).
const Map<String, String> _fuseaux = <String, String>{
  'ens-aminata': 'Europe/Paris',
  'cand-ibrahima': 'Africa/Dakar',
  'ens-youssouf': 'UTC',
};

const ValeursFiltresVitrine _valeurs = ValeursFiltresVitrine(
  total: 3,
  genres: <String>['female', 'male'],
  langues: <String>['english', 'francais', 'poular'],
  fuseaux: <String>['Africa/Dakar', 'Europe/Paris', 'UTC'],
);

/// Une demande faite au port.
typedef _Demande = ({
  String? recherche,
  String? genre,
  String? langue,
  List<String>? fuseaux,
  String? curseur,
});

/// Un port en memoire : filtre et pagine par un curseur (un rang en texte).
class _FauxPort implements PortNosEnseignants {
  _FauxPort({
    this.personnes = const <EnseignantVitrine>[_aminata, _ibrahima, _youssouf],
    this.taille = taillePageVitrine,
    this.valeurs = _valeurs,
  });

  final List<EnseignantVitrine> personnes;
  final int taille;
  final ValeursFiltresVitrine valeurs;
  final List<_Demande> demandes = <_Demande>[];
  Error? erreurPremiere;
  Error? erreurSuite;
  Error? erreurFiche;
  Completer<void>? attente;

  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async {
    demandes.add((
      recherche: recherche,
      genre: genre,
      langue: langue,
      fuseaux: fuseaux,
      curseur: curseur,
    ));
    final Completer<void>? a = attente;
    if (a != null) await a.future;
    final Error? e = curseur == null ? erreurPremiere : erreurSuite;
    if (e != null) throw e;
    final List<EnseignantVitrine> retenues = <EnseignantVitrine>[
      for (final EnseignantVitrine p in personnes)
        if ((recherche == null ||
                p.prenom.toLowerCase().contains(recherche.toLowerCase())) &&
            (genre == null || p.genre == genre) &&
            (langue == null || p.langues.contains(langue)) &&
            (fuseaux == null || fuseaux.contains(_fuseaux[p.id])))
          p,
    ];
    final int debut = curseur == null ? 0 : int.parse(curseur);
    final int fin = (debut + this.taille).clamp(0, retenues.length);
    return PageCurseur<EnseignantVitrine>(
      lignes: retenues.sublist(debut, fin),
      total: retenues.length,
      suivant: fin < retenues.length ? '$fin' : null,
      taille: this.taille,
    );
  }

  @override
  Future<ValeursFiltresVitrine> filtres() async => valeurs;

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async {
    final Error? e = erreurFiche;
    if (e != null) throw e;
    final EnseignantVitrine? p = personnes
        .where((EnseignantVitrine x) => x.id == id)
        .firstOrNull;
    if (p == null) return null;
    return FicheEnseignantVitrine(
      personne: p,
      fuseau: _fuseaux[id],
      mot: id == 'ens-aminata'
          ? 'Je transmets le Coran avec patience, une lettre après '
                "l'autre."
          : null,
      bioEcrite: id == 'ens-aminata',
      parcours: id == 'ens-aminata'
          ? const ParcoursDeclare(
              memorisation: 'coran_entier',
              lecture: 'tajwid_enseigne',
              riwayat: <String>['hafs', 'warsh'],
              ijaza: 'oui',
            )
          : id == 'cand-ibrahima'
          ? const ParcoursDeclare(memorisation: 'juz_12', ijaza: 'non')
          : const ParcoursDeclare(),
    );
  }
}

SessionState _session(AppRole role, {Observation? observation}) => SessionState(
  resolue: true,
  role: role,
  profileId: 'moi-1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
  observation: observation,
);

List<Override> _surcharges(
  _FauxPort port, {
  AppRole role = AppRole.guardian,
  Observation? observation,
  bool horsLigne = false,
}) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(_session(role, observation: observation)),
  ),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: horsLigne),
  ),
  portNosEnseignantsProvider.overrideWithValue(port),
];

final List<String> _fiches = <String>[];

Widget _liste() => NosEnseignantsPage(
  ouvrirFiche: (BuildContext _, String id) => _fiches.add(id),
  onRetour: () {},
);

Future<void> _monterListe(
  WidgetTester tester,
  _FauxPort port, {
  Size taille = const Size(1440, 900),
  AppRole role = AppRole.guardian,
  Observation? observation,
  bool horsLigne = false,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hote(
      _liste(),
      surcharges: _surcharges(
        port,
        role: role,
        observation: observation,
        horsLigne: horsLigne,
      ),
    ),
  );
  await stabiliser(tester);
}

Future<void> _monterFiche(
  WidgetTester tester,
  _FauxPort port,
  String id, {
  Size taille = const Size(390, 1200),
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hote(
      FicheEnseignantVitrinePage(id: id, onRetour: () {}),
      surcharges: _surcharges(port),
    ),
  );
  await stabiliser(tester);
}

Future<void> _choisir(WidgetTester tester, Key menu, String libelle) async {
  await ouvrirMenuFiltre(tester, find.byKey(menu));
  await tester.tap(find.text(libelle).last);
  await stabiliser(tester);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    _fiches.clear();
  });

  group('Le contrat du serveur', () {
    test('une ligne : prenom, initiale, langues, photo', () {
      final EnseignantVitrine e = EnseignantVitrine.depuisJson(
        const <String, Object?>{
          'id': 'p1',
          'prenom': ' Aminata ',
          'initiale': 'D',
          'genre': 'female',
          'langues': <Object?>['francais', '', 3, 'poular'],
          'photo': <String, Object?>{'seau': 's', 'cle': 'c'},
        },
      );
      expect(e.nomAffiche, 'Aminata D.');
      expect(e.feminin, isTrue);
      expect(e.langues, <String>['francais', 'poular']);
      expect(e.aPhoto, isTrue);
      // La cle de la photo est gardee (jamais jetee), avec le fuseau de la liste.
      expect(e.photoCle, 'c');
    });

    test('la ligne porte le fuseau d ou la liste tire le pays', () {
      final EnseignantVitrine e = EnseignantVitrine.depuisJson(
        const <String, Object?>{
          'id': 'p3',
          'prenom': 'Aminata',
          'fuseau': 'Africa/Dakar',
        },
      );
      expect(e.fuseau, 'Africa/Dakar');
      expect(e.photoCle, isNull);
    });

    test('une ligne sans initiale ni photo', () {
      final EnseignantVitrine e = EnseignantVitrine.depuisJson(
        const <String, Object?>{'id': 'p2', 'prenom': 'Ibrahima'},
      );
      expect(e.nomAffiche, 'Ibrahima');
      expect(e.aPhoto, isFalse);
    });

    test('la fiche : fuseau, mot, parcours declare', () {
      final FicheEnseignantVitrine f = FicheEnseignantVitrine.depuisJson(
        const <String, Object?>{
          'id': 'p1',
          'prenom': 'Aminata',
          'fuseau': 'Europe/Paris',
          'mot': '  ',
          'parcours': <String, Object?>{
            'memorisation': 'juz_12',
            'riwayat': <Object?>['hafs'],
            'ijaza': 'oui',
          },
        },
      );
      expect(f.fuseau, 'Europe/Paris');
      expect(f.mot, isNull);
      expect(f.parcours.memorisation, 'juz_12');
      expect(f.parcours.lecture, isNull);
      expect(f.parcours.riwayat, <String>['hafs']);
      expect(f.parcours.vide, isFalse);
      expect(ParcoursDeclare.depuisJson(null).vide, isTrue);
    });

    test(
      'les pays des filtres viennent des fuseaux ; UTC n en donne aucun',
      () {
        expect(_valeurs.pays.toSet(), <String>{'FR', 'SN'});
        expect(_valeurs.fuseauxDuPays('FR'), <String>['Europe/Paris']);
        expect(_valeurs.fuseauxDuPays('CA'), isEmpty);
      },
    );

    test('le curseur du serveur voyage en texte et revient a l identique', () {
      final Map<String, Object?> suivant = <String, Object?>{
        'r': 0,
        'p': 'aminata',
        'id': '00000000-0000-0000-0000-000000000001',
      };
      final PageCurseur<EnseignantVitrine> page = pageVitrineDepuisJson(
        <String, Object?>{
          'lignes': <Object?>[
            <String, Object?>{'id': 'p1', 'prenom': 'Aminata'},
          ],
          'suivant': suivant,
          'total': 41,
          'taille': 20,
        },
      );
      expect(page.lignes, hasLength(1));
      expect(page.total, 41);
      expect(jsonDecode(page.suivant!), suivant);
      expect(
        pageVitrineDepuisJson(<String, Object?>{
          'lignes': <Object?>[],
          'suivant': null,
        }).suivant,
        isNull,
      );
      expect(() => pageVitrineDepuisJson('x'), throwsFormatException);
    });
  });

  group('La liste', () {
    testWidgets('chargement : le squelette, aucune ligne', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..attente = Completer<void>();
      fixerVueCapture(tester, const Size(1440, 900), 1);
      await tester.pumpWidget(hote(_liste(), surcharges: _surcharges(port)));
      await tester.pump();
      expect(find.byType(Skeleton), findsWidgets);
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsNothing,
      );
      port.attente!.complete();
      await stabiliser(tester);
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsOneWidget,
      );
    });

    testWidgets('contenu, au bureau : trois lignes, langues, sans statut, '
        'aucun drapeau', (WidgetTester tester) async {
      await _monterListe(tester, _FauxPort());
      expect(find.byType(DataCollection<EnseignantVitrine>), findsOneWidget);
      for (final EnseignantVitrine e in <EnseignantVitrine>[
        _aminata,
        _ibrahima,
        _youssouf,
      ]) {
        expect(find.byKey(NosEnseignantsPage.cleLigne(e.id)), findsOneWidget);
      }
      expect(find.text(isolerSens('Aminata D.')), findsOneWidget);
      // Directeur, 04/12/2026 : pour les familles, toutes ces personnes sont
      // des enseignants de l'academie ; aucune pastille de statut, aucun
      // « en recrutement », aucune colonne « Statut ».
      expect(find.byType(StatusPill), findsNothing);
      expect(find.textContaining('recrutement'), findsNothing);
      // Directeur, 12/12/2026 (amendement du 03/12) : le pays du fuseau et son
      // drapeau se lisent aussi dans la liste ; UTC (generique) : aucun pays.
      expect(find.byType(PaysEnseignant), findsNWidgets(3));
      expect(find.text(nomDuPays('FR')), findsOneWidget);
      expect(find.text(nomDuPays('SN')), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsNWidgets(2));
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('contenu, au telephone : une ligne dense par personne', (
      WidgetTester tester,
    ) async {
      await _monterListe(tester, _FauxPort(), taille: const Size(390, 900));
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)),
        findsOneWidget,
      );
      // Le drapeau est sur la ligne de legende, avant les langues, jamais sur
      // l'avatar.
      expect(find.byKey(PaysEnseignant.drapeauKey), findsNWidgets(2));
      final Offset pays = tester.getTopLeft(
        find.byKey(
          const ValueKey<String>('nos-enseignants-pays-cand-ibrahima'),
        ),
      );
      expect(
        tester
            .getTopLeft(find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)))
            .dy,
        lessThan(pays.dy),
      );
      // Directeur, 12/12/2026 : la legende (drapeau, pays, langues) commence
      // sous le debut du nom, a droite de l'avatar, jamais sous l'avatar.
      final double debutNom = tester
          .getTopLeft(find.text(isolerSens('Ibrahima S.')))
          .dx;
      final Finder legende = find.byKey(
        const ValueKey<String>('nos-enseignants-pays-cand-ibrahima'),
      );
      expect(tester.getTopLeft(legende).dx, closeTo(debutNom, 1));
      final Rect avatar = tester.getRect(
        find.descendant(
          of: find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)),
          matching: find.byType(AvatarTile),
        ),
      );
      expect(tester.getTopLeft(legende).dx, greaterThan(avatar.right));
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la photo vraie, dans la liste (telephone) et la fiche', (
      WidgetTester tester,
    ) async {
      const String url = 'https://exemple.test/photo-aminata.jpg';
      final List<Override> surcharges = <Override>[
        ..._surcharges(_FauxPort()),
        photoPersonneProvider.overrideWith(
          (Ref ref, String id) async => id == _aminata.id ? url : null,
        ),
      ];
      fixerVueCapture(tester, const Size(390, 900), 1);
      await tester.pumpWidget(hote(_liste(), surcharges: surcharges));
      await stabiliser(tester);
      expect(
        tester
            .widgetList<AvatarTile>(find.byType(AvatarTile))
            .map((AvatarTile a) => a.urlSignee),
        contains(url),
      );
      await tester.pumpWidget(
        hote(
          FicheEnseignantVitrinePage(id: _aminata.id, onRetour: () {}),
          surcharges: surcharges,
        ),
      );
      await stabiliser(tester);
      expect(
        tester
            .widgetList<AvatarTile>(find.byType(AvatarTile))
            .map((AvatarTile a) => a.urlSignee),
        contains(url),
      );
    });

    testWidgets('toucher une ligne ouvre la fiche de la personne', (
      WidgetTester tester,
    ) async {
      await _monterListe(tester, _FauxPort());
      await tester.tap(find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)));
      await tester.pump();
      expect(_fiches, <String>[_ibrahima.id]);
    });

    testWidgets('vide, sans filtre : la phrase, sans « Tout effacer »', (
      WidgetTester tester,
    ) async {
      await _monterListe(
        tester,
        _FauxPort(personnes: const <EnseignantVitrine>[]),
      );
      expect(
        find.byKey(const ValueKey<String>('nos-enseignants-vide')),
        findsOneWidget,
      );
      expect(find.text(t.nosEnseignants.effacer), findsNothing);
    });

    testWidgets('filtres : genre et langue envoyes, puis « Tout effacer »', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      await _monterListe(tester, port);
      await _choisir(
        tester,
        NosEnseignantsPage.cleGenre,
        t.nosEnseignants.filtres.hommes,
      );
      expect(port.demandes.last.genre, 'male');
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsNothing,
      );
      await _choisir(tester, NosEnseignantsPage.cleLangue, 'Anglais');
      expect(port.demandes.last.langue, 'english');
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_youssouf.id)),
        findsOneWidget,
      );
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)),
        findsNothing,
      );
      // Aucune personne : la liste reduite propose de tout effacer.
      await _choisir(
        tester,
        NosEnseignantsPage.cleGenre,
        t.nosEnseignants.filtres.femmes,
      );
      expect(
        find.byKey(const ValueKey<String>('nos-enseignants-vide-recherche')),
        findsOneWidget,
      );
      await tester.tap(find.text(t.nosEnseignants.effacer));
      await stabiliser(tester);
      expect(port.demandes.last.genre, isNull);
      expect(port.demandes.last.langue, isNull);
      expect(find.byType(DataCollection<EnseignantVitrine>), findsOneWidget);
    });

    // H24 (regle 8 du directeur, l'interet evident de la famille) : la langue
    // `autre` (« Une autre langue », sans nom) ne dit rien a une famille ; le
    // serveur n'en connait pas le nom. Elle n'est montree ni sur la ligne ni
    // dans le menu des langues, comme deja sur la fiche (H21).
    test('la langue « autre » n a pas de nom a montrer', () {
      expect(nomLangueVitrine('autre'), isNull);
      expect(languesVitrine(<String>['francais', 'autre']), 'Français');
      expect(languesVitrine(<String>['autre']), isEmpty);
      expect(nomLangueVitrine('poular'), isNotNull);
    });

    testWidgets('la langue « autre » : ni sur la ligne, ni dans le menu', (
      WidgetTester tester,
    ) async {
      const EnseignantVitrine moussa = EnseignantVitrine(
        id: 'ens-moussa',
        prenom: 'Moussa',
        initiale: 'T',
        genre: 'male',
        langues: <String>['francais', 'autre'],
        fuseau: 'UTC',
      );
      final _FauxPort port = _FauxPort(
        personnes: const <EnseignantVitrine>[moussa],
        valeurs: const ValeursFiltresVitrine(
          total: 1,
          genres: <String>['male'],
          langues: <String>['autre', 'francais'],
          fuseaux: <String>['UTC'],
        ),
      );
      final String autre = t.recrutement.parcours.langues.autre;
      for (final Size taille in <Size>[
        const Size(1440, 900),
        const Size(390, 900),
      ]) {
        await _monterListe(tester, port, taille: taille);
        expect(
          find.byKey(NosEnseignantsPage.cleLigne(moussa.id)),
          findsOneWidget,
        );
        expect(find.textContaining('Français'), findsWidgets);
        expect(find.textContaining(autre), findsNothing, reason: '$taille');
      }
      await ouvrirMenuFiltre(tester, find.byKey(NosEnseignantsPage.cleLangue));
      expect(find.text('Français'), findsWidgets);
      expect(find.textContaining(autre), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('le pays choisi envoie ses fuseaux au serveur', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      await _monterListe(tester, port);
      await _choisir(tester, NosEnseignantsPage.clePays, nomDuPays('SN'));
      expect(port.demandes.last.fuseaux, <String>['Africa/Dakar']);
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)),
        findsOneWidget,
      );
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsNothing,
      );
    });

    testWidgets('la recherche attend deux lettres', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      await _monterListe(tester, port);
      await tester.enterText(find.byKey(NosEnseignantsPage.cleRecherche), 'a');
      await stabiliser(tester);
      expect(port.demandes.last.recherche, isNull);
      await tester.enterText(
        find.byKey(NosEnseignantsPage.cleRecherche),
        'ibra',
      );
      await stabiliser(tester);
      expect(port.demandes.last.recherche, 'ibra');
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_ibrahima.id)),
        findsOneWidget,
      );
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsNothing,
      );
    });

    testWidgets(
      'pied : Suivants puis Precedents, sans nouvel appel au retour',
      (WidgetTester tester) async {
        final _FauxPort port = _FauxPort(taille: 2);
        await _monterListe(tester, port);
        expect(find.byKey(NosEnseignantsPage.clePied), findsOneWidget);
        // Premiere page : aucun « Precedents » (rendu absent, pas grise).
        expect(
          find.byKey(const ValueKey<String>('nav-precedent')),
          findsNothing,
        );
        expect(
          find.byKey(NosEnseignantsPage.cleLigne(_youssouf.id)),
          findsNothing,
        );
        await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
        await stabiliser(tester);
        expect(port.demandes.last.curseur, '2');
        // La page 2 remplace la premiere ; 3 sur 3, plus de « Suivants ».
        expect(
          find.byKey(NosEnseignantsPage.cleLigne(_youssouf.id)),
          findsOneWidget,
        );
        expect(
          find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
          findsNothing,
        );
        expect(find.byKey(const ValueKey<String>('nav-suivant')), findsNothing);
        expect(
          find.text(t.commun.listes.tranche(debut: 3, fin: 3, total: 3)),
          findsOneWidget,
        );
        final int appels = port.demandes.length;
        await tester.tap(find.byKey(const ValueKey<String>('nav-precedent')));
        await stabiliser(tester);
        expect(port.demandes.length, appels);
        expect(
          find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
          findsOneWidget,
        );
        expect(
          find.text(t.commun.listes.tranche(debut: 1, fin: 2, total: 3)),
          findsOneWidget,
        );
      },
    );

    testWidgets('changer de page remonte en haut de la liste', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort(taille: 2);
      await _monterListe(tester, port, taille: const Size(390, 420));
      final ScrollableState defile = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      defile.position.jumpTo(defile.position.maxScrollExtent);
      await tester.pump();
      expect(defile.position.pixels, greaterThan(0));
      await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
      await stabiliser(tester);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        0,
      );
    });

    testWidgets('la suite en echec : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort(taille: 2)
        ..erreurSuite = StateError('x');
      await _monterListe(tester, port);
      await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
      await stabiliser(tester);
      expect(find.text(t.nosEnseignants.suiteErreur), findsOneWidget);
      port.erreurSuite = null;
      await tester.tap(find.text(t.commun.reessayer).last);
      await stabiliser(tester);
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_youssouf.id)),
        findsOneWidget,
      );
    });

    testWidgets('erreur : la phrase et « Reessayer », qui relit', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..erreurPremiere = StateError('x');
      await _monterListe(tester, port);
      expect(find.text(t.nosEnseignants.erreur), findsOneWidget);
      port.erreurPremiere = null;
      await tester.tap(find.text(t.commun.reessayer).last);
      await stabiliser(tester);
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsOneWidget,
      );
    });

    testWidgets('hors ligne : le bandeau de la page', (
      WidgetTester tester,
    ) async {
      await _monterListe(tester, _FauxPort(), horsLigne: true);
      expect(find.byType(OfflineBanner), findsOneWidget);
      expect(
        find.text(t.reseau.horsLigne),
        findsNothing,
      ); // FIN-01 : plus de bandeau
      // La liste reste lisible sous le bandeau.
      expect(
        find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)),
        findsOneWidget,
      );
    });

    for (final (String cas, AppRole role, Observation? observation)
        in <(String, AppRole, Observation?)>[
          ('un enseignant', AppRole.teacher, null),
          (
            'une observation',
            AppRole.admin,
            const Observation(identiteMasquee: true),
          ),
        ]) {
      testWidgets('$cas : la page est reservee, aucun appel', (
        WidgetTester tester,
      ) async {
        final _FauxPort port = _FauxPort();
        await _monterListe(tester, port, role: role, observation: observation);
        expect(find.text(t.nosEnseignants.indisponible), findsOneWidget);
        expect(port.demandes, isEmpty);
      });
    }
  });

  group('La fiche : un detail de profil', () {
    testWidgets('le pays du fuseau, nom en entier et drapeau a cote', (
      WidgetTester tester,
    ) async {
      await _monterFiche(tester, _FauxPort(), _aminata.id);
      expect(find.text(isolerSens('Aminata D.')), findsWidgets);
      expect(find.byKey(FicheEnseignantVitrinePage.clePays), findsOneWidget);
      expect(find.text(t.nosEnseignants.fiche.habite), findsOneWidget);
      expect(find.text(nomDuPays('FR')), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
      expect(find.text(t.nosEnseignants.statut.academieF), findsOneWidget);
      expect(find.text('Français, poular (peul, fulfulde)'), findsOneWidget);
      expect(find.byKey(FicheEnseignantVitrinePage.cleBio), findsOneWidget);
      expect(find.byKey(FicheEnseignantVitrinePage.cleCoran), findsOneWidget);
      expect(find.byKey(FicheEnseignantVitrinePage.cleRiwayat), findsOneWidget);
      expect(find.text(t.nosEnseignants.fiche.ijazaOui), findsOneWidget);
      expect(
        find.text(t.nosEnseignants.fiche.tajwidValeurs.tajwid_enseigne),
        findsOneWidget,
      );
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un fuseau generique (UTC) : aucune ligne de pays', (
      WidgetTester tester,
    ) async {
      await _monterFiche(tester, _FauxPort(), _youssouf.id);
      expect(find.byKey(FicheEnseignantVitrinePage.clePays), findsNothing);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsNothing);
      // Sans parcours : ni « Le Coran », ni riwayat, ni « Mes eleves » ; la
      // carte du haut porte le texte de l'academie.
      expect(find.byKey(FicheEnseignantVitrinePage.cleBio), findsOneWidget);
      expect(find.byKey(FicheEnseignantVitrinePage.cleCoran), findsNothing);
      expect(find.byKey(FicheEnseignantVitrinePage.cleRiwayat), findsNothing);
      expect(find.byKey(FicheEnseignantVitrinePage.cleEleves), findsNothing);
    });

    testWidgets('l ijaza n est dite que lorsqu elle est declaree', (
      WidgetTester tester,
    ) async {
      await _monterFiche(tester, _FauxPort(), _ibrahima.id);
      expect(find.text(t.nosEnseignants.fiche.ijaza), findsNothing);
      expect(
        find.text(t.recrutement.parcours.juz.valeur(n: 12)),
        findsOneWidget,
      );
      // Un candidat en cours se presente comme un enseignant de l'academie.
      expect(find.text(t.nosEnseignants.statut.academie), findsOneWidget);
      expect(find.textContaining('recrutement'), findsNothing);
    });

    testWidgets('une personne absente : « n est plus presentee »', (
      WidgetTester tester,
    ) async {
      await _monterFiche(tester, _FauxPort(), 'personne-inconnue');
      expect(
        find.byKey(const ValueKey<String>('nos-enseignants-fiche-absente')),
        findsOneWidget,
      );
      expect(find.text(t.nosEnseignants.fiche.retour), findsOneWidget);
    });

    testWidgets('erreur : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..erreurFiche = StateError('x');
      await _monterFiche(tester, port, _aminata.id);
      expect(find.text(t.nosEnseignants.fiche.erreur), findsOneWidget);
      port.erreurFiche = null;
      await tester.tap(find.text(t.commun.reessayer).last);
      await stabiliser(tester);
      expect(find.byKey(FicheEnseignantVitrinePage.clePays), findsOneWidget);
    });
  });

  group('L entree du Compte', () {
    Future<LigneRubrique?> lire(
      WidgetTester tester,
      AppRole role, {
      Observation? observation,
    }) async {
      LigneRubrique? ligne;
      await tester.pumpWidget(
        hote(
          Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              ligne = ligneNosEnseignants(
                context,
                ref,
                chemin: RoutesNosEnseignants.liste,
              );
              return const SizedBox();
            },
          ),
          surcharges: _surcharges(
            _FauxPort(),
            role: role,
            observation: observation,
          ),
        ),
      );
      await tester.pump();
      return ligne;
    }

    for (final AppRole role in <AppRole>[
      AppRole.guardian,
      AppRole.student,
      AppRole.admin,
    ]) {
      testWidgets('${role.name} : la ligne « Nos enseignants »', (
        WidgetTester tester,
      ) async {
        final LigneRubrique? l = await lire(tester, role);
        expect(l, isNotNull);
        expect(l!.libelle, t.nosEnseignants.ligne);
        expect(l.cle, cleLigneNosEnseignants);
      });
    }

    testWidgets('un enseignant ou une observation : aucune ligne', (
      WidgetTester tester,
    ) async {
      expect(await lire(tester, AppRole.teacher), isNull);
      expect(
        await lire(
          tester,
          AppRole.guardian,
          observation: const Observation(identiteMasquee: false),
        ),
        isNull,
      );
    });
  });

  group('Les routes', () {
    test('les adresses', () {
      expect(RoutesNosEnseignants.liste, '/compte/nos-enseignants');
      expect(
        RoutesNosEnseignants.listeTuteur,
        '/tuteur/compte/nos-enseignants',
      );
      expect(
        RoutesNosEnseignants.fichePour(RoutesNosEnseignants.liste, 'a b'),
        '/compte/nos-enseignants/a%20b',
      );
    });

    testWidgets('de la liste a la fiche, puis retour a la liste', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(1440, 900), 1);
      await tester.pumpWidget(
        hoteRoutant(
          depart: RoutesNosEnseignants.liste,
          surcharges: _surcharges(_FauxPort()),
          routes: <RouteBase>[
            GoRoute(
              path: '/compte',
              builder: (BuildContext _, GoRouterState _) =>
                  const Text('compte'),
            ),
            ...routesNosEnseignants(
              chemin: RoutesNosEnseignants.liste,
              cheminAbsolu: RoutesNosEnseignants.liste,
              retour: '/compte',
            ),
          ],
        ),
      );
      await stabiliser(tester);
      expect(find.byKey(NosEnseignantsPage.clePage), findsOneWidget);
      await tester.tap(find.byKey(NosEnseignantsPage.cleLigne(_aminata.id)));
      await stabiliser(tester);
      expect(find.byKey(FicheEnseignantVitrinePage.clePage), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
      final GoRouter routeur = GoRouter.of(
        tester.element(find.byKey(FicheEnseignantVitrinePage.clePage)),
      );
      routeur.pop();
      await stabiliser(tester);
      expect(find.byKey(NosEnseignantsPage.clePage), findsOneWidget);
    });

    // LIEN-NOS-ENSEIGNANTS : `?genre=female` pose le filtre au depart ; le
    // retour depile quand la page est ouverte par-dessus un parcours.
    testWidgets('?genre=female : filtre pose, retour par depilage', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(1440, 900), 1);
      final _FauxPort port = _FauxPort();
      await tester.pumpWidget(
        hoteRoutant(
          depart: '/parcours',
          surcharges: _surcharges(port),
          routes: <RouteBase>[
            GoRoute(
              path: '/parcours',
              builder: (BuildContext context, GoRouterState _) => TextButton(
                onPressed: () => unawaited(
                  GoRouter.of(context)
                      .push('${RoutesNosEnseignants.liste}?genre=female'),
                ),
                child: const Text('ouvrir'),
              ),
            ),
            GoRoute(
              path: '/compte',
              builder: (BuildContext _, GoRouterState _) =>
                  const Text('compte'),
            ),
            ...routesNosEnseignants(
              chemin: RoutesNosEnseignants.liste,
              cheminAbsolu: RoutesNosEnseignants.liste,
              retour: '/compte',
            ),
          ],
        ),
      );
      await stabiliser(tester);
      await tester.tap(find.text('ouvrir'));
      await stabiliser(tester);
      expect(find.byKey(NosEnseignantsPage.clePage), findsOneWidget);
      expect(port.demandes.last.genre, 'female');
      GoRouter.of(tester.element(find.byKey(NosEnseignantsPage.clePage))).pop();
      await stabiliser(tester);
      expect(find.text('ouvrir'), findsOneWidget);
      expect(find.text('compte'), findsNothing);
    });
  });

  // R3 : la liste et la fiche, 390, 1280 et 1440, francais clair et arabe
  // sombre. Jamais sans CAPTURE_DIR.
  group('Capture : DRAPEAUX-ENSEIGNANTS (Nos enseignants)', skip: sautSansCapture, () {
    for (final (String nom, AppLocale langue, ThemeMode theme, double l)
        in <(String, AppLocale, ThemeMode, double)>[
          ('390_fr_clair', AppLocale.fr, ThemeMode.light, 390),
          ('1280_fr_clair', AppLocale.fr, ThemeMode.light, 1280),
          ('1440_fr_clair', AppLocale.fr, ThemeMode.light, 1440),
          ('390_ar_sombre', AppLocale.ar, ThemeMode.dark, 390),
          ('1280_ar_sombre', AppLocale.ar, ThemeMode.dark, 1280),
          ('1440_ar_sombre', AppLocale.ar, ThemeMode.dark, 1440),
        ]) {
      for (final bool fiche in <bool>[false, true]) {
        final String ecran = fiche ? 'fiche' : 'liste';
        testWidgets('nos_enseignants_${ecran}_$nom', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, Size(l, 900), 1);
          await tester.pumpWidget(
            hoteCapture(
              fiche
                  ? FicheEnseignantVitrinePage(id: _aminata.id, onRetour: () {})
                  : _liste(),
              surcharges: _surcharges(_FauxPort()),
              themeMode: theme,
            ),
          );
          await stabiliser(tester);
          await tester.runAsync(() async {
            for (final Element e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byKey(PaysEnseignant.drapeauKey), findsWidgets);
          debugPrint(
            'PNG ${await capturerVue(tester, 'DRAPEAUX-ENSEIGNANTS/nos_enseignants_${ecran}_$nom')}',
          );
        });
      }
    }
  });

  // Captures H24 : la langue « autre » ne se montre plus, ni sur la ligne ni
  // dans le menu des langues, a 390, 1280 et 1440, en francais et en arabe.
  // Jamais sans CAPTURE_DIR :
  //   CAPTURE_DIR=docs/current/captures/E2E/h24-petits-defauts flutter test \
  //     --no-pub test/features/nos_enseignants/nos_enseignants_test.dart \
  //     --plain-name h24
  group('Capture : h24 (langue autre)', skip: sautSansCapture, () {
    const EnseignantVitrine moussa = EnseignantVitrine(
      id: 'ens-moussa',
      prenom: 'Moussa',
      initiale: 'T',
      genre: 'male',
      langues: <String>['francais', 'autre'],
      fuseau: 'Africa/Dakar',
    );
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double l in <double>[390, 1280, 1440]) {
        for (final bool menu in <bool>[false, true]) {
          final String nom =
              'h24_langue_autre_${menu ? 'menu' : 'liste'}_'
              '${langue.languageCode}_${l.toInt()}';
          testWidgets(nom, (WidgetTester tester) async {
            masquerRubanDebug();
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            fixerVueCapture(tester, Size(l, 900), 1);
            await tester.pumpWidget(
              hoteCapture(
                _liste(),
                surcharges: _surcharges(
                  _FauxPort(
                    personnes: const <EnseignantVitrine>[
                      _aminata,
                      moussa,
                      _youssouf,
                    ],
                    valeurs: const ValeursFiltresVitrine(
                      total: 3,
                      genres: <String>['female', 'male'],
                      langues: <String>[
                        'autre',
                        'english',
                        'francais',
                        'poular',
                      ],
                      fuseaux: <String>['Africa/Dakar', 'Europe/Paris', 'UTC'],
                    ),
                  ),
                ),
                themeMode: langue == AppLocale.ar
                    ? ThemeMode.dark
                    : ThemeMode.light,
              ),
            );
            await stabiliser(tester);
            await tester.runAsync(() async {
              for (final Element e in find.byType(Image).evaluate()) {
                await precacheImage((e.widget as Image).image, e);
              }
            });
            await tester.pump();
            if (menu) {
              await ouvrirMenuFiltre(
                tester,
                find.byKey(NosEnseignantsPage.cleLangue),
              );
            }
            expect(
              find.textContaining(t.recrutement.parcours.langues.autre),
              findsNothing,
            );
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      }
    }
  });
}
