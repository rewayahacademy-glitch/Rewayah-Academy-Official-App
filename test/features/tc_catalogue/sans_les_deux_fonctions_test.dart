// L'application se met en ligne avant que ses deux migrations s'installent
// (pilote, 25/12/2026) : entre les deux, la base ne connait ni `ma_lecture` ni
// `coran_lu_avec_un_parent`. Aucun ecran ne montre d'erreur, et la place gardee
// sur l'appareil ne se perd pas ; elle part au compte le jour ou elles sont la.
//
// La vraie connexion a la base, qui repond ce qu'elle repond aujourd'hui (404,
// PGRST202) ; et les ecrans, compares mot a mot a ce qu'ils montrent une fois les
// fonctions installees.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show PositionLecture;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart'
    show EtatPresence;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart'
    show VersetCorpus;
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/preparation_seance.dart';
import 'package:rewayah_academy/features/fiche_groupe/projection_eleves_supabase.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/tc_catalogue/carte_reprendre.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../capture/outil_capture.dart' show fixerVueCapture, hoteCapture;
import '../../router/support_routeur.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/harnais.dart';
import '../../support/livres_du_site.dart';
import '../../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;
import '../../teaching_core/b/faux/faux_ports_b.dart' hide FauxServiceReseau;
import '../../teaching_core/c/faux/faux_corpus_coran.dart';
import '../../teaching_core/c/goldens/corpus_reference.dart';

final CorpusReference _corpus = CorpusReference.charger();

/// La base, vue par la vraie connexion.
class _Base {
  _Base({this.installees = false, this.profil = 'moi', FauxMaLecture? compte})
    : compte = compte ?? FauxMaLecture();

  /// Faux : la base d'aujourd'hui, sans les deux fonctions.
  bool installees;

  /// La personne connectee.
  final String profil;

  /// Ce que le compte garde.
  final FauxMaLecture compte;

  /// Les fonctions demandees, dans l'ordre.
  final List<String> appels = <String>[];

  late final SupabaseClient client = SupabaseClient(
    'https://faux-projet.supabase.co',
    'cle-factice',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient(_repondre),
  );

  Future<http.Response> _repondre(http.Request r) async {
    http.Response rendre(Object? corps, [int statut = 200]) => http.Response(
      jsonEncode(corps),
      statut,
      request: r,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );
    final String fonction = r.url.pathSegments.last;
    appels.add(fonction);
    if (fonction == 'groupe_roster_enseignant') {
      return rendre(<Object?>[
        <String, Object?>{'student_id': 'e1', 'resume_page': 24},
      ]);
    }
    if (!installees) {
      return rendre(<String, Object?>{
        'code': 'PGRST202',
        'message':
            'Could not find the function public.$fonction in the schema cache',
        'details': null,
        'hint': null,
      }, 404);
    }
    if (fonction == 'coran_lu_avec_un_parent') return rendre(<String>[]);
    final Map<String, Object?> demande =
        jsonDecode(r.body) as Map<String, Object?>;
    final ReponseLecture? rendu = await compte.echanger(
      places: LectureDe.enPlaces(demande['p_places']).values.toList(),
      mode: demande['p_mode'] as String?,
      bibliotheque: demande['p_bibliotheque'] as String?,
      lecteur: demande['p_lecteur'] as String?,
    );
    return rendre(<String, Object?>{
      ..._enJson(rendu!.lecture),
      'bibliotheque': rendu.bibliotheque,
      'enfants': rendu.enfants?.map(_enJson).toList(),
    });
  }

  Map<String, Object?> _enJson(LectureDe l) => <String, Object?>{
    'lecteur': l.id ?? profil,
    'prenom': l.prenom,
    'places': <Object?>[
      for (final PlaceLecture p in l.places.values) p.enGarde(),
    ],
    'mode': l.mode,
    'age': l.age,
    'femme': l.femme,
  };
}

/// Tous les mots a l'ecran.
List<String> _mots(WidgetTester tester) => <String>[
  for (final RichText x in tester.widgetList<RichText>(find.byType(RichText)))
    x.text.toPlainText(),
];

/// Aucune erreur, ni a l'ecran ni derriere.
void _sansErreur(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  expect(find.byType(EtatSysteme), findsNothing);
  for (final String mot in <String>[
    t.tc.bibliotheque.indisponible.message,
    t.tc.bibliotheque.indisponible.action,
    t.tc.bibliotheque.introuvable.message,
    t.compte.nonDisponible,
  ]) {
    expect(find.textContaining(mot), findsNothing, reason: mot);
  }
}

/// Le rayon tel que la base le rend : le Coran, puis les cinq livres.
final List<LibraryResource> _rayon = <LibraryResource>[
  ressource(id: ressourceCoran, titre: 'Coran', type: TypeRessource.quran),
  for (final LivreClasse l in LivreClasse.values)
    ressource(id: l.ressourceId, titre: l.name),
];

/// L'endroit de la page [page] de « La priere », tel que l'appareil le garde.
String _endroit(int page) {
  final VoletLivre volet = const ReglageLivre()
      .plan(LivreClasse.priere)
      .voletDe(page);
  return PlaceLivre(
    partie: volet.partie,
    pages: PlaceLivre.pagesDe(LivreClasse.priere, volet),
    page: page,
    lieu: const LieuLivre(1),
  ).garde;
}

final String _priere = LivreClasse.priere.ressourceId;

int? _gardee(FauxMaLecture compte, String ressource) =>
    switch (compte.moi.places[ressource]) {
      null => null,
      final PlaceLecture p => p.page ?? PlaceLivre.depuis(p.endroit)?.page,
    };

int _pageDuLivre(WidgetTester tester) => tester
    .widgetList<PageLivreClasse>(find.byType(PageLivreClasse).hitTestable())
    .map((PageLivreClasse p) => p.numero)
    .reduce((int a, int b) => a < b ? a : b);

int _pageDuCoran(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
        .read(lectureCoranProvider)
        .page;

/// Le temps de lire une page, puis qu'elle parte.
const Duration _lire = Duration(seconds: 12);

Future<void> _laisser(WidgetTester tester, [Duration? temps]) async {
  await tester.pump();
  await tester.pump(temps ?? const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tourner(WidgetTester tester) async {
  await tester.tap(
    find.bySemanticsLabel(t.eleve.coran.pageSuivante).hitTestable().first,
  );
  await _laisser(tester, _lire);
}

void main() {
  servirLeTexteDuCoran();
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  // Chacun arrive avec ce que l'application en ligne aujourd'hui lui a garde sur
  // l'appareil : la page 9 de « La priere ».
  for (final AppRole role in <AppRole>[
    AppRole.student,
    AppRole.guardian,
    AppRole.teacher,
  ]) {
    testWidgets('la Bibliotheque et le livre, ${role.name} : la place de '
        'l appareil est la, rien d autre ne change', (
      WidgetTester tester,
    ) async {
      final String profil = 'p-${role.valeurSql}';
      final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
      await appareil.ecrire('livresClasse.place.priere.$profil', _endroit(9));
      await appareil.ecrire(
        'livresClasse.reglage.$profil',
        const ReglageLivre().garde,
      );
      final _Base base = _Base(profil: profil);

      Future<void> lancer() async {
        await tester.pumpWidget(const SizedBox.shrink());
        final ArtefactsLocaux artefacts = ArtefactsLocaux();
        await monterRouteur(
          tester,
          role == AppRole.student
              ? Routes.eleveApprendre
              : Routes.tcBibliotheque,
          source: FausseSourceSession(sessionActive(role)),
          taille: const Size(1200, 2600),
          surcharges: <Override>[
            portCatalogueProvider.overrideWithValue(
              CatalogueLocal(ressources: _rayon),
            ),
            portVersionsRessourceProvider.overrideWithValue(
              VersionsLocales(
                parRessource: <String, List<ResourceVersion>>{
                  for (final LibraryResource x in _rayon)
                    x.id: <ResourceVersion>[
                      version(id: 'v-${x.id}', resourceId: x.id),
                    ],
                },
              ),
            ),
            portTelechargementProvider.overrideWithValue(artefacts),
            lecteurArtefactProvider.overrideWithValue(artefacts),
            depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
            horsLigneProvider.overrideWith(
              (Ref _) => Stream<bool>.value(false),
            ),
            portCapaciteEleveProvider.overrideWithValue(
              const PortCapaciteEleveFactice(autonomes: <String>{}),
            ),
            stockageMushafProvider.overrideWithValue(appareil),
            portMaLectureProvider.overrideWithValue(
              MaLectureSupabase(base.client),
            ),
          ],
        );
        await stabiliser(tester);
        await _laisser(tester);
      }

      final Finder carte = find.byKey(BlocReprendre.carteKey);
      String page(int numero) => t.commun.formats.pageSur(
        page: numero,
        total: const ReglageLivre().plan(LivreClasse.priere).dernier,
      );
      Finder dit(int numero) => find.descendant(
        of: carte,
        matching: find.textContaining(page(numero), findRichText: true),
      );

      await lancer();
      expect(base.appels, contains('ma_lecture'));
      expect(dit(9), findsWidgets);
      _sansErreur(tester);
      final List<String> sans = _mots(tester);

      // Le livre s'ouvre la ; une page tournee, et l'on revient.
      await tester.tap(carte);
      await stabiliser(tester);
      await _laisser(tester);
      expect(_pageDuLivre(tester), 9);
      _sansErreur(tester);
      await _tourner(tester);
      final int tournee = _pageDuLivre(tester);
      expect(tournee, greaterThan(9));
      _sansErreur(tester);

      // L'application se ferme, puis se relance : la page tournee est la.
      await lancer();
      expect(dit(tournee), findsWidgets);
      _sansErreur(tester);

      // Les deux fonctions sont la : la page part au compte, et y reste.
      base.installees = true;
      await lancer();
      expect(_gardee(base.compte, _priere), tournee);
      expect(dit(tournee), findsWidgets);
      _sansErreur(tester);

      // Avec elles, le premier ecran aurait eu les memes mots.
      base.compte.moi = LectureDe(
        mode: const ReglageLivre().garde,
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: _priere,
            le: DateTime.now().toUtc().add(const Duration(minutes: 1)),
            endroit: _endroit(9),
          ),
        ]),
      );
      await lancer();
      final List<String> avec = _mots(tester);
      expect(avec.length, sans.length);
      expect(
        <String>[
          for (final String m in sans)
            if (!avec.contains(m)) m,
        ],
        // « 24 decembre » : d'une place d'avant les dates, on ne dit pas quand.
        hasLength(lessThanOrEqualTo(1)),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final (
        String nom,
        String document,
        Widget ecran,
        int Function(WidgetTester) montree,
      )
      in <(String, String, Widget, int Function(WidgetTester))>[
        (
          'un livre',
          _priere,
          LecteurLivrePage(livre: LivreClasse.priere, onRetour: () {}),
          _pageDuLivre,
        ),
        ('le Coran', ressourceCoran, const MushafPage(), _pageDuCoran),
      ]) {
    Future<void> ouvrir(
      WidgetTester tester,
      _Base base,
      StockagePreferencesMemoire appareil,
    ) async {
      fixerVueCapture(tester, const Size(390, 844), 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(
        hoteCapture(
          ecran,
          surcharges: <Override>[
            ...lecteurConnecte(appareil: appareil),
            portMaLectureProvider.overrideWithValue(
              MaLectureSupabase(base.client),
            ),
            feuilleEnseignantPermiseProvider.overrideWithValue(false),
            accesLivreClasseProvider.overrideWith(
              (Ref _, LivreClasse _) async => true,
            ),
            portCorpusCoranProvider.overrideWithValue(FauxCorpusCoran(_corpus)),
            portLayoutMushafProvider.overrideWithValue(
              const LayoutLignesIndisponible(),
            ),
          ],
        ),
      );
      await _laisser(tester);
    }

    testWidgets(
      '$nom : on lit, on ferme, on relance ; la page est toujours la, '
      'puis elle part au compte',
      (WidgetTester tester) async {
        final _Base base = _Base();
        final StockagePreferencesMemoire appareil =
            StockagePreferencesMemoire();
        await ouvrir(tester, base, appareil);
        expect(montree(tester), 1);
        _sansErreur(tester);
        await _tourner(tester);
        await _tourner(tester);
        expect(montree(tester), 3);
        _sansErreur(tester);
        for (int fois = 0; fois < 2; fois++) {
          await ouvrir(tester, base, appareil);
          expect(montree(tester), 3);
          _sansErreur(tester);
        }
        base.installees = true;
        await ouvrir(tester, base, appareil);
        expect(montree(tester), 3);
        expect(_gardee(base.compte, document), 3);
        _sansErreur(tester);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    // Trois eleves ont deja une page du Coran sur leur compte (lu en production
    // le 25/12/2026).
    for (final bool tournee in <bool>[false, true]) {
      testWidgets('$nom : une place du compte, que l application ne peut pas '
          'encore lire, n est ni effacee ni oubliee, '
          '${tournee ? 'meme une page tournee ici' : 'par qui regarde'}', (
        WidgetTester tester,
      ) async {
        final VersetCorpus la = _corpus.page(5).versets.first;
        final _Base base = _Base(
          compte: FauxMaLecture(
            moi: LectureDe(
              places: placesDe(<PlaceLecture>[
                PlaceLecture(
                  ressource: document,
                  le: DateTime.now().toUtc().subtract(const Duration(days: 3)),
                  endroit: document == _priere ? _endroit(5) : null,
                  sourate: document == _priere ? null : la.sourate,
                  verset: document == _priere ? null : la.numero,
                  page: document == _priere ? null : 5,
                ),
              ]),
            ),
          ),
        );
        final StockagePreferencesMemoire appareil =
            StockagePreferencesMemoire();
        await ouvrir(tester, base, appareil);
        await _laisser(tester, _lire);
        expect(montree(tester), 1);
        if (tournee) await _tourner(tester);
        _sansErreur(tester);
        base.installees = true;
        await ouvrir(tester, base, appareil);
        expect(montree(tester), tournee ? 2 : 5);
        expect(
          find.text(t.salle.coranEleve.revenirPage(page: 5)).hitTestable(),
          tournee ? findsOneWidget : findsNothing,
        );
        await _laisser(tester, _lire);
        expect(_gardee(base.compte, document), 5);
        _sansErreur(tester);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  // Les deux ecrans de l'enseignant qui disent la page de l'eleve.
  for (final (
        String nom,
        Widget ecran,
        FauxServiceEnseignant service,
        Finder eleve,
        String page,
      )
      in <(String, Widget, FauxServiceEnseignant, Finder, String)>[
        (
          'la fiche de l eleve',
          FicheGroupePage(groupeId: 'g1', onOuvrirEleve: (String _) {}),
          FauxServiceEnseignant()
            ..groupesRendus = <GroupeEnseignant>[
              GroupeEnseignant(
                id: 'g1',
                libelle: 'Perles du Coran',
                type: TypePublicGroupe.enfant,
                seuilMax: 5,
                creneau: const Creneau(
                  jour: 3,
                  heure: 17,
                  fuseau: 'Europe/Paris',
                ),
                nbMembres: 1,
                creeLe: DateTime(2026, 12),
              ),
            ]
            ..membresRendus = <String, List<MembreSeance>>{
              'g1': <MembreSeance>[membreDeTest(niveau: 'Debutant')],
            },
          find.text('RA-0001'),
          t.enseignant.eleve.travailReprise(
            page: t.tc.classe.fiche.page(page: 24).toLowerCase(),
          ),
        ),
        (
          'le point de fin de seance',
          const CahierPage(seanceId: 's1'),
          FauxServiceEnseignant()
            ..brouillonRendu = BrouillonCahier(
              seanceId: 's1',
              groupeId: 'g1',
              debut: DateTime(2026, 12, 20, 17),
              fin: DateTime(2026, 12, 20, 17, 45),
              statut: StatutSeance.terminee,
              dureeMinutes: 45,
              minutesInterruption: 0,
              dejaDepose: false,
              participants: <ParticipantBrouillon>[
                ParticipantBrouillon(
                  membre: membreDeTest(),
                  presence: EtatPresence.presente,
                  suspensionPermise: true,
                  entreLe: DateTime(2026, 12, 20, 17),
                  derniereTraceLe: DateTime(2026, 12, 20, 17, 40),
                  position: const PositionLecture(
                    page: 24,
                    sourate: 2,
                    verset: 155,
                  ),
                ),
              ],
              evenements: const <EvenementSeance>[],
            ),
          find.text('Khadija'),
          t.enseignant.cahier.position(sourate: '2', verset: '155'),
        ),
      ]) {
    testWidgets('$nom : la page s affiche comme avant, mot pour mot', (
      WidgetTester tester,
    ) async {
      final List<List<String>> ecrans = <List<String>>[];
      for (final bool installees in <bool>[false, true]) {
        final _Base base = _Base(installees: installees);
        fixerVueCapture(tester, const Size(1200, 2400), 1);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          hote(
            ecran,
            surcharges: <Override>[
              serviceEnseignantProvider.overrideWithValue(service),
              depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
              serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
              groupeProvider('g1').overrideWith((Ref _) async => null),
              portHorlogeSeanceProvider.overrideWithValue(
                const PortHorlogeMuet(),
              ),
              portProjectionsElevesProvider.overrideWithValue(
                ProjectionsElevesSupabase(base.client),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        _sansErreur(tester);
        await tester.ensureVisible(eleve.first);
        await tester.tap(eleve.first);
        await tester.pumpAndSettle();
        expect(base.appels, contains('coran_lu_avec_un_parent'));
        expect(find.textContaining(page), findsWidgets);
        expect(find.textContaining(t.reprendre.avecUnParent), findsNothing);
        _sansErreur(tester);
        ecrans.add(_mots(tester));
      }
      expect(ecrans.first, ecrans.last);
    });
  }
}
