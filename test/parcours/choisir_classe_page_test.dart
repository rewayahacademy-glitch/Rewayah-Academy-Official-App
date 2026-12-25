// Le parcours « Choisir un creneau ». La liste blanche des cles lues (la carte
// `sorte: 'cellule'` comprise), le genre demande sur place, les jours en trois
// temps, l'heure en un seul champ, Retour qui garde les reponses, Quitter puis
// Reprendre, la photo demandee sur place avant l'envoi, les places les plus
// proches, la recherche trop longue, les textes interdits absents des trois
// langues, 390 et 1440, l'arabe.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/page_etape.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_choisir_classe.dart';
import 'package:rewayah_academy/features/attente_classe/suivi_attente_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/ligne_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/port_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/routes_nos_enseignants.dart';
import 'package:rewayah_academy/features/parcours_offres/brouillon_vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/vitrine_recherche.dart';

import '../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        dossierCapture,
        masquerRubanDebug,
        sautSansCapture;
import '../support/attente_donnees.dart';
import '../support/garde_interface.dart';
import '../support/harnais.dart';
import '../support/tarifs_faux.dart';
import 'faux_service_offres.dart';

/// Une table qui note chaque cle lue : un champ du serveur que le client lirait
/// sans l'avoir declare dans [ClesVitrine] fait echouer le test.
class _Espion extends MapBase<String, dynamic> {
  _Espion(this._m, this.lues);

  final Map<String, dynamic> _m;
  final Set<String> lues;

  @override
  dynamic operator [](Object? cle) {
    if (cle is String) lues.add(cle);
    return _m[cle];
  }

  @override
  void operator []=(String cle, dynamic v) => _m[cle] = v;

  @override
  void clear() => _m.clear();

  @override
  Iterable<String> get keys => _m.keys;

  @override
  dynamic remove(Object? cle) => _m.remove(cle);
}

/// Enveloppe chaque table du JSON dans un espion.
Object? _espionner(Object? v, Set<String> lues) {
  if (v is Map) {
    return _Espion(<String, dynamic>{
      for (final MapEntry<dynamic, dynamic> e in v.entries)
        e.key as String: _espionner(e.value, lues),
    }, lues);
  }
  if (v is List) {
    return <Object?>[for (final Object? x in v) _espionner(x, lues)];
  }
  return v;
}

/// Une cellule de la vitrine, aux jours [jours] et a l'heure [heure].
CarteVitrine _cellule(
  String id,
  List<int> jours,
  int heure, {
  int n = 12,
  SorteCarteVitrine sorte = SorteCarteVitrine.cellule,
  CoteVitrine? cote = CoteVitrine.filles,
  String langue = 'francais',
}) => CarteVitrine(
  jeton: id,
  sorte: sorte,
  etat: EtatCarteVitrine.place,
  langue: langue,
  cote: cote,
  nbEnseignants: n,
  creneaux: <CreneauVitrine>[
    for (final int j in jours) CreneauVitrine(jour: j, heure: heure, duree: 60),
  ],
);

/// Des enseignantes de demonstration pour la capture (aucune photo).
class _PortProfs implements PortNosEnseignants {
  final List<EnseignantVitrine> _l = <EnseignantVitrine>[
    for (final (String, String, String, String) p
        in <(String, String, String, String)>[
          ('Aminata', 'D', 'Africa/Dakar', 'francais'),
          ('Dalila', 'K', 'Africa/Algiers', 'ar'),
          ('Khadija', 'M', 'Europe/Brussels', 'francais'),
          ('Salma', 'B', 'Africa/Casablanca', 'ar'),
          ('Yasmine', 'T', 'Europe/Paris', 'francais'),
        ])
      EnseignantVitrine(
        id: 'demo-${p.$1}',
        prenom: p.$1,
        initiale: p.$2,
        genre: 'female',
        langues: <String>[p.$4],
        fuseau: p.$3,
      ),
  ];

  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async => PageCurseur<EnseignantVitrine>(
    lignes: genre == 'male' ? const <EnseignantVitrine>[] : _l,
    total: 577,
    suivant: null,
    taille: taille,
  );

  @override
  Future<ValeursFiltresVitrine> filtres() async => const ValeursFiltresVitrine(
    total: 577,
    genres: <String>['female', 'male'],
    langues: <String>['francais', 'ar'],
    fuseaux: <String>['Africa/Dakar', 'Europe/Paris'],
  );

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async => null;
}

/// Un port de test : des places fixees, les appels notes.
class _Port implements PortVitrine {
  _Port({
    List<CarteVitrine>? cartes,
    this.genreInconnu = false,
    this.photoManquante = false,
    this.typePublic = 'enfant',
  }) : cartes =
           cartes ??
           <CarteVitrine>[
             _cellule('k-a', <int>[2, 4, 6], 17),
             _cellule('k-b', <int>[2, 4, 6], 18, n: 9),
           ];

  List<CarteVitrine> cartes;
  final String typePublic;
  bool genreInconnu;
  bool photoManquante;
  String? curseur;
  RefusChoixVitrine? refus;
  Completer<void>? attenteLecture;
  void Function()? apresChoix;
  final List<String> choix = <String>[];
  final List<String> genres = <String>[];
  final List<VoeuVitrine?> voeux = <VoeuVitrine?>[];

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    voeux.add(voeu);
    final Completer<void>? a = attenteLecture;
    if (a != null && voeu != null) await a.future;
    return PageVitrine(
      sujet: SujetVitrine(
        prenom: 'Mariam',
        typePublic: typePublic,
        fuseau: fuseau ?? 'Europe/Paris',
        modeVoeu: ModeVoeuVitrine.inconnu,
        voeu: const <CreneauVoeu>[],
        prerequis: <PrerequisVitrine>[
          if (genreInconnu) PrerequisVitrine.ficheACompleter,
          if (photoManquante) PrerequisVitrine.photoManquante,
        ],
      ),
      cartes: curseur == null
          ? cartes
          : <CarteVitrine>[
              _cellule('k-suite', <int>[1, 3, 5], 17, n: 4),
            ],
      suite: SuiteVitrine.autres,
      curseurSuivant: curseur == null ? this.curseur : null,
    );
  }

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
  }) async {
    choix.add(carte);
    apresChoix?.call();
    final RefusChoixVitrine? r = refus;
    return r == null ? const ChoixVitrine.reussi() : ChoixVitrine.refuse(r);
  }

  @override
  Future<void> renseignerGenre({
    required String eleveId,
    required String genre,
    required String cle,
  }) async {
    genres.add(genre);
    genreInconnu = false;
  }
}

/// La liste du foyer, que la photo lit : mutable, relue par invalidation.
List<EleveDuFoyer> _eleves = <EleveDuFoyer>[];

EleveDuFoyer _eleve({String? cleAvatar}) => EleveDuFoyer(
  id: 'e1',
  prenom: 'Mariam',
  identifiantImmuable: 'RA-26-0001',
  mode: InterfaceMode.standard,
  camera: CameraPolicy.allowed,
  cleAvatar: cleAvatar,
);

Widget _ecran({
  required _Port port,
  PortSuiviAttenteFaux? suivis,
  double echelle = 1,
  TextDirection? direction,
  ThemeMode themeMode = ThemeMode.light,
  bool vraieListe = false,
  bool famille = false,
  String cohorte = 'enfant_6_9',
}) => hoteRoutant(
  depart: '/c',
  echelle: echelle,
  direction: direction,
  themeMode: themeMode,
  surcharges: <Override>[
    portVitrineProvider.overrideWithValue(port),
    // Le nombre d'eleves au plus vient du reglage.
    reglesAcademieProvider.overrideWith(
      (Ref _) => FauxServiceOffres().regles(),
    ),
    if (suivis != null) portSuiviAttenteProvider.overrideWithValue(suivis),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    elevesDuFoyerProvider.overrideWith((Ref _) async => _eleves),
    photoPersonneProvider.overrideWith((Ref _, String _) async => null),
    // Sans personne connectee, aucun lien ; une famille connectee, qui peut
    // lire la liste, le voit.
    if (!famille && !vraieListe) sansPersonneConnectee(),
    if (famille && !vraieListe)
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(
          const SessionState(
            resolue: true,
            role: AppRole.guardian,
            profileId: 'moi',
            accountStatus: AccountStatus.active,
            lectureProfil: LectureProfil.presente,
          ),
        ),
      ),
    if (vraieListe) ...<Override>[
      portNosEnseignantsProvider.overrideWithValue(_PortProfs()),
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(
          const SessionState(
            resolue: true,
            role: AppRole.guardian,
            profileId: 'moi',
            accountStatus: AccountStatus.active,
            lectureProfil: LectureProfil.presente,
          ),
        ),
      ),
      serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    ],
    surchargeTarifs(),
  ],
  routes: <RouteBase>[
    // La page « Nos enseignants », remplacee par un repere qui dit le genre
    // recu (le vrai ecran a ses propres tests).
    if (vraieListe)
      ...routesNosEnseignants(
        chemin: RoutesNosEnseignants.liste,
        cheminAbsolu: RoutesNosEnseignants.liste,
        retour: Routes.tuteurAccueil,
      )
    else
      GoRoute(
        path: RoutesNosEnseignants.liste,
        builder: (BuildContext context, GoRouterState e) => Scaffold(
          body: Column(
            children: <Widget>[
              Text('nos-enseignants|${e.uri.queryParameters['genre']}'),
              TextButton(
                onPressed: () => GoRouter.of(context).pop(),
                child: const Text('retour-liste'),
              ),
            ],
          ),
        ),
      ),
    GoRoute(
      path: '${Routes.tuteurAttente}/:demandeId',
      builder: (BuildContext context, GoRouterState e) => SuiviAttentePage(
        demandeId: e.pathParameters['demandeId']!,
        chemins: CheminsAttente.tuteur,
      ),
    ),
    GoRoute(
      path: '/c',
      builder: (BuildContext context, GoRouterState _) => ChoisirClassePage(
        eleveId: 'e1',
        fuseau: 'Europe/Paris',
        prenom: 'Mariam',
        langue: 'francais',
        tranche: libelleTranche(cohorte),
        onQuitter: () => GoRouter.of(context).go(Routes.tuteurAccueil),
      ),
    ),
    GoRoute(
      path: Routes.tuteurAccueil,
      builder: (BuildContext context, GoRouterState _) => Scaffold(
        body: Column(
          children: <Widget>[
            const Text('accueil'),
            CarteChoisirClasse(
              apprenant: apprenantDeTest(
                cohorte: 'enfant_6_9',
                langue: 'francais',
                onboardingFaitLe: DateTime(2026, 9, 20),
              ),
            ),
          ],
        ),
      ),
    ),
    GoRoute(
      path: Routes.parcoursPour('e1'),
      builder: (BuildContext context, GoRouterState _) => ChoisirClassePage(
        eleveId: 'e1',
        fuseau: 'Europe/Paris',
        prenom: 'Mariam',
        langue: 'francais',
        tranche: libelleTranche(cohorte),
        onQuitter: () => GoRouter.of(context).go(Routes.tuteurAccueil),
      ),
    ),
  ],
);

void _vue(WidgetTester tester, double largeur, [double hauteur = 900]) {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Future<void> _jour(WidgetTester tester, int j) =>
    _toucher(tester, find.byKey(ValueKey<String>('vitrine-jour-$j')));

Finder get _champ => find.descendant(
  of: find.byKey(ChampHeure.champKey),
  matching: find.byType(TextField),
);

Future<void> _heure(WidgetTester tester, String texte) async {
  await tester.enterText(_champ, texte);
  await tester.pumpAndSettle();
}

/// « Chercher les places », puis la recherche jusqu'aux places.
Future<void> _chercher(WidgetTester tester) async {
  await tester.ensureVisible(find.text(t.vitrine.chercher));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.vitrine.chercher));
  await tester.pump();
  await tester.pump(AppMouvement.vitrineRechercheMin);
  await tester.pump();
  await tester.pumpAndSettle();
}

/// Mardi, jeudi, samedi, puis « Continuer » : la page n'avance jamais seule.
Future<void> _troisJours(WidgetTester tester) async {
  for (final int j in <int>[2, 4, 6]) {
    await _jour(tester, j);
  }
  await _toucher(tester, find.text(t.commun.continuer));
}

/// Les trois jours (mardi, jeudi, samedi), 17 h, la recherche : les places.
Future<void> _versPlaces(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await _troisJours(tester);
  await _heure(tester, '17');
  await _chercher(tester);
}

void main() {
  setUp(() => _eleves = <EleveDuFoyer>[_eleve(cleAvatar: 'photo-1')]);

  group('classe mixte : la famille le sait avant d envoyer', () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    CarteVitrine place(CoteVitrine? cote, {String langue = 'francais'}) =>
        _cellule('x', <int>[2], 17, cote: cote, langue: langue);

    test('la phrase du haut ne dit que ce qui est vrai de tous', () {
      final CarteVitrine mixte = place(CoteVitrine.mixte);
      final CarteVitrine femmes = place(CoteVitrine.femmes);
      final CarteVitrine tue = place(null);
      expect(coteCommun(<CarteVitrine>[mixte, femmes, femmes]), isNull);
      expect(coteCommun(<CarteVitrine>[femmes, femmes, mixte]), isNull);
      expect(coteCommun(<CarteVitrine>[mixte, tue]), isNull);
      expect(coteCommun(<CarteVitrine>[tue, mixte]), isNull);
      expect(coteCommun(<CarteVitrine>[mixte, mixte]), CoteVitrine.mixte);
      expect(coteCommun(const <CarteVitrine>[]), isNull);
      expect(
        langueCommune(<CarteVitrine>[
          femmes,
          place(null, langue: 'english'),
        ], 'francais'),
        isNull,
      );
      expect(langueCommune(<CarteVitrine>[femmes], 'francais'), 'francais');
    });

    for (final (String, CoteVitrine?, CoteVitrine?) cas
        in const <(String, CoteVitrine?, CoteVitrine?)>[
          ('la premiere mixte, l autre non', CoteVitrine.mixte, null),
          ('l inverse', null, CoteVitrine.mixte),
        ]) {
      testWidgets('page des places, ${cas.$1} : une seule mention, sur sa '
          'carte', (WidgetTester tester) async {
        _vue(tester, 390, 844);
        await tester.pumpWidget(
          _ecran(
            cohorte: 'adulte_18_plus',
            port: _Port(
              typePublic: 'adulte',
              cartes: <CarteVitrine>[
                _cellule('k-a', <int>[2, 4, 6], 17, cote: cas.$2),
                _cellule('k-b', <int>[2, 4, 6], 18, cote: cas.$3),
              ],
            ),
          ),
        );
        await _versPlaces(tester);
        expect(
          find.textContaining(t.vitrine.heuresDe(deVille: 'de Paris')),
          findsOneWidget,
        );
        final Iterable<String> hauts = tester
            .widgetList<Text>(
              find.textContaining(t.vitrine.heuresDe(deVille: 'de Paris')),
            )
            .map((Text x) => x.data ?? '');
        for (final String h in hauts) {
          expect(h, isNot(contains(t.vitrine.publicMixte)));
        }
      });
    }

    Future<void> versVerifier(
      WidgetTester tester, {
      required String typePublic,
      required SorteCarteVitrine sorte,
      required CoteVitrine? cote,
      double echelle = 1,
    }) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(
        _ecran(
          echelle: echelle,
          direction: LocaleSettings.currentLocale == AppLocale.ar
              ? TextDirection.rtl
              : null,
          cohorte: typePublic == 'adulte' ? 'adulte_18_plus' : 'enfant_6_9',
          port: _Port(
            typePublic: typePublic,
            cartes: <CarteVitrine>[
              _cellule('k-a', <int>[2, 4, 6], 17, sorte: sorte, cote: cote),
            ],
          ),
        ),
      );
      await _versPlaces(tester);
      await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
      await _toucher(tester, find.text(t.vitrine.choisir));
      expect(find.byKey(const ValueKey<String>('vitrine-recap')), findsOne);
    }

    for (final (String, SorteCarteVitrine, CoteVitrine?, bool) cas
        in const <(String, SorteCarteVitrine, CoteVitrine?, bool)>[
          ('adulte', SorteCarteVitrine.offre, null, true),
          ('adulte', SorteCarteVitrine.classe, null, false),
          ('adulte', SorteCarteVitrine.cellule, CoteVitrine.femmes, false),
          ('enfant', SorteCarteVitrine.offre, null, false),
        ]) {
      testWidgets('verification, ${cas.$1}, ${cas.$2.name}, '
          '${cas.$3?.name} : ${cas.$4}', (WidgetTester tester) async {
        await versVerifier(
          tester,
          typePublic: cas.$1,
          sorte: cas.$2,
          cote: cas.$3,
        );
        expect(
          find.textContaining(t.vitrine.peutEtreMixte),
          cas.$4 ? findsOneWidget : findsNothing,
        );
      });
    }

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      testWidgets('verification a 390, texte a 200 %, ${langue.name}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await versVerifier(
          tester,
          typePublic: 'adulte',
          sorte: SorteCarteVitrine.offre,
          cote: null,
          echelle: 2,
        );
        final Finder phrase = find.textContaining(t.vitrine.peutEtreMixte);
        await tester.ensureVisible(phrase);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final Rect r = tester.getRect(phrase);
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(390));
        if (dossierCapture != null) {
          await capturerVue(tester, 'peut-etre-mixte-390-x2-${langue.name}');
        }
      });
    }
  });

  group('la liste blanche : seules les cles declarees sont lues', () {
    test('une cellule pleine de cles piegees : aucune lecture hors liste', () {
      final Set<String> lues = <String>{};
      final Map<String, dynamic> json = <String, dynamic>{
        'version': 1,
        'classe_id': 'piege',
        'sujet': <String, dynamic>{
          'prenom': 'Mariam',
          'type_public': 'enfant',
          'fuseau': 'Europe/Paris',
          'foyer_id': 'piege',
          'voeu': <String, dynamic>{
            'mode': 'simule',
            'creneaux': <Object>[
              <String, dynamic>{'jour': 2, 'heure': 17},
            ],
          },
          'prerequis': <Object>[
            <String, dynamic>{'code': 'GENRE_INCONNU', 'rang': 3},
          ],
        },
        'cartes': <Object>[
          <String, dynamic>{
            'carte': 'k1',
            'sorte': 'cellule',
            'etat': 'place',
            'conseillee': false,
            'classe_id': 'piege',
            'score': 0.8,
            'creneaux': <Object>[
              for (final int j in <int>[2, 4, 6])
                <String, dynamic>{
                  'jour': j,
                  'heure': 17,
                  'minute': 0,
                  'duree': 60,
                  'varie_selon_saison': false,
                  'instant_utc': 'piege',
                },
            ],
            'langue': 'francais',
            'cote': 'filles',
            'nb_enseignants': 12,
            'nb_langues': 1,
            'langues': <Object>['francais'],
            'enseignants_ids': <Object>['piege'],
          },
        ],
        'suite': <String, dynamic>{'code': 'AUTRES'},
        'page': <String, dynamic>{
          'taille': 12,
          'fin': false,
          'curseur_suivant': 'c2',
          'total': 40,
        },
      };
      final PageVitrine page = PageVitrine.depuisJson(
        _espionner(json, lues)! as Map<String, dynamic>,
      );
      final CarteVitrine c = page.cartes.single;
      expect(c.sorte, SorteCarteVitrine.cellule);
      expect(c.etat, EtatCarteVitrine.place);
      expect(c.creneaux.length, 3);
      expect(c.nbEnseignants, 12);
      expect(page.curseurSuivant, 'c2');
      expect(page.sujet.prerequis, <PrerequisVitrine>[
        PrerequisVitrine.ficheACompleter,
      ]);
      expect(
        lues.difference(ClesVitrine.toutes),
        isEmpty,
        reason: 'cles lues hors de la liste blanche',
      );
      for (final String piege in <String>[
        'classe_id',
        'score',
        'foyer_id',
        'rang',
        'total',
        'instant_utc',
        'enseignants_ids',
      ]) {
        expect(lues.contains(piege), isFalse, reason: 'lu : $piege');
      }
    });
  });

  group('le parcours, dans l ordre', () {
    testWidgets('genre manquant : demande sur place, puis les jours', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      final _Port port = _Port(genreInconnu: true);
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();

      expect(
        find.text(t.vitrine.genreQuestion(prenom: 'Mariam')),
        findsOneWidget,
      );
      // Aucun bouton grise : une phrase dit quoi faire.
      expect(find.text(t.vitrine.genreAttente), findsOneWidget);
      expect(find.text(t.commun.continuer), findsNothing);
      // Jamais une autre page : on reste sur le parcours.
      expect(find.text('accueil'), findsNothing);

      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('vitrine-genre-female')),
      );
      await _toucher(tester, find.text(t.commun.continuer));

      expect(port.genres, <String>['female']);
      expect(find.text(t.vitrine.jours1), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
    });

    // DEM-02 et DEM-03 : toucher un jour ne change pas d'etape ; « Continuer »
    // n'existe qu'avec les trois jours, sinon une phrase dit combien en manque.
    testWidgets('les jours : aucun passage automatique, phrase vraie, choix '
        'modifiables', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port()));
      await tester.pumpAndSettle();

      expect(find.text(t.vitrine.jours1), findsOneWidget);
      expect(find.text(t.vitrine.joursAttente(n: 3)), findsOneWidget);
      await _jour(tester, 2);
      await _jour(tester, 4);
      expect(find.text(t.vitrine.jours1), findsOneWidget);
      expect(find.text(t.vitrine.heureQuestion), findsNothing);
      expect(find.text(t.vitrine.joursAttente(n: 1)), findsOneWidget);
      expect(find.text(t.commun.continuer), findsNothing);
      expect(
        find.text(<String>[rangJour(0, 2), rangJour(1, 4)].join(' · ')),
        findsOneWidget,
        reason: 'les choix restent visibles',
      );

      // Un jour se retouche pour se retirer.
      await _jour(tester, 4);
      expect(find.text(t.vitrine.joursAttente(n: 2)), findsOneWidget);
      await _jour(tester, 4);
      await _jour(tester, 6);
      // Trois jours : toujours sur la page, « Continuer » est la.
      expect(find.text(t.vitrine.jours1), findsOneWidget);
      expect(find.text(t.vitrine.heureQuestion), findsNothing);
      await _toucher(tester, find.text(t.commun.continuer));
      expect(find.text(t.vitrine.heureQuestion), findsOneWidget);
    });

    // Le bouton principal reste visible sans defiler, avec 100 creneaux ; la
    // derniere ligne du contenu n'est pas cachee dessous.
    testWidgets('100 places : « Choisir » reste en bas, hors du defilement', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      final _Port port = _Port(
        cartes: <CarteVitrine>[
          for (int i = 0; i < 100; i++)
            _cellule('k-$i', <int>[2, 4, 6], 8 + i % 14, n: 3 + i % 5),
        ],
      );
      await tester.pumpWidget(_ecran(port: port));
      await _versPlaces(tester);
      final Finder choisie = find.byKey(const ValueKey<String>('k-0'));
      expect(
        find.text(t.vitrine.placesTitre(prenom: 'Mariam')),
        findsOneWidget,
      );
      // Aucune carte choisie : la phrase est dans la barre fixe.
      final Finder barre = find.byKey(PageEtape.zoneActionFixeKey);
      expect(barre, findsOneWidget);
      final Rect r = tester.getRect(barre);
      expect(r.bottom, lessThanOrEqualTo(844));
      expect(r.bottom, greaterThan(844 - 200), reason: 'collee en bas');
      expect(choisie, findsNothing);
      // La page defile : la barre ne bouge pas.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(barre), r);
    });

    // Retour depuis l'heure garde les trois jours.
    testWidgets('Retour garde les jours choisis', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port()));
      await tester.pumpAndSettle();
      await _jour(tester, 2);
      await _jour(tester, 4);
      await _toucher(tester, find.byType(DisqueRetour).first);
      expect(find.text('accueil'), findsOneWidget);
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.text('accueil')),
      );
      expect(conteneur.read(brouillonsVitrineProvider)['e1']!.jours, <int>[
        2,
        4,
      ]);
    });

    testWidgets('l heure : un seul champ deroulant, aucune liste d heures sur '
        'la page ; « 17 » s ecrit', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port()));
      await tester.pumpAndSettle();
      await _troisJours(tester);

      expect(find.byType(DropdownMenu<int>), findsOneWidget);
      expect(find.byKey(ChampHeure.champKey), findsOneWidget);
      // Aucune heure posee sur la page tant que le menu est ferme.
      for (final String h in <String>['06:00', '12:00', '18:00', '22:00']) {
        expect(find.text(h), findsNothing, reason: '$h affiche sur la page');
      }
      expect(find.text(t.vitrine.heureAttente), findsOneWidget);
      expect(find.text(t.vitrine.chercher), findsNothing);

      await _heure(tester, '25');
      expect(find.text(t.horairesMinutes.invalide), findsOneWidget);
      await _heure(tester, '17');
      expect(find.text(t.vitrine.chercher), findsOneWidget);
      expect(ChampHeure.lire('١٧'), 17);
      expect(ChampHeure.lire('9 h'), 9);
      expect(ChampHeure.lire('17:00'), 17);
    });

    // Le voeu part au serveur avec sa minute ; sans place a 17:30, la phrase
    // des places proches dit 17:30, jamais 17:00.
    testWidgets('« 17:30 » : le voeu porte la minute', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      final _Port port = _Port();
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      await _heure(tester, '17:20');
      expect(find.text(t.horairesMinutes.invalide), findsOneWidget);
      expect(find.text(t.vitrine.chercher), findsNothing);
      await _heure(tester, '17:30');
      await _chercher(tester);

      final VoeuVitrine voeu = port.voeux.whereType<VoeuVitrine>().last;
      expect(voeu.creneaux.map((CreneauVoeu c) => c.minute).toSet(), <int>{30});
      expect(voeu.creneaux.map((CreneauVoeu c) => c.heure).toSet(), <int>{17});
      expect(voeu.creneaux.first.versJson()['minute'], 30);
      expect(
        find.text(t.vitrine.placesProches(heure: '17:30')),
        findsOneWidget,
      );
    });

    testWidgets('Retour depuis l heure : les jours, gardes', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port()));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      await _heure(tester, '17');
      await _toucher(tester, find.byType(DisqueRetour).first);

      expect(find.text(t.vitrine.jours1), findsOneWidget);
      expect(
        find.text(
          <String>[rangJour(0, 2), rangJour(1, 4), rangJour(2, 6)].join(' · '),
        ),
        findsOneWidget,
      );
      // Continuer rouvre l'heure, toujours remplie.
      await _toucher(tester, find.text(t.commun.continuer));
      expect(find.text(t.vitrine.heureQuestion), findsOneWidget);
      expect(find.text('17:00'), findsOneWidget);
    });

    testWidgets('Quitter puis Reprendre : la meme etape, reponses gardees', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port()));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      await _heure(tester, '18');
      await _toucher(tester, find.byKey(RangeeEtape.quitterKey));

      expect(find.text('accueil'), findsOneWidget);
      expect(
        find.text(t.vitrine.carteReprise(etape: t.vitrine.etapes.heure)),
        findsOneWidget,
      );
      await _toucher(tester, find.byKey(CarteChoisirClasse.boutonKey));

      expect(find.text(t.vitrine.heureQuestion), findsOneWidget);
      expect(find.text('18:00'), findsOneWidget);
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byType(ChoisirClassePage)),
      );
      expect(conteneur.read(brouillonsVitrineProvider)['e1']!.jours, <int>[
        2,
        4,
        6,
      ]);
    });

    testWidgets('choisir une place, la photo manque : demandee sur place, '
        'puis verifier et envoyer', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      _eleves = <EleveDuFoyer>[_eleve()];
      final _Port port = _Port(photoManquante: true);
      await tester.pumpWidget(_ecran(port: port));
      await _versPlaces(tester);

      expect(
        find.text(t.vitrine.placesTitre(prenom: 'Mariam')),
        findsOneWidget,
      );
      expect(find.text(t.vitrine.placeDisponible), findsWidgets);
      // Aucune carte choisie : une phrase, pas de bouton grise.
      expect(find.text(t.vitrine.placesAttente), findsOneWidget);
      await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
      // La carte choisie s'ouvre sur place : les enseignants disponibles.
      expect(find.byKey(const ValueKey<String>('carte-choisie')), findsOne);
      expect(find.text(t.vitrine.nbEnseignantes(n: 12)), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await _toucher(tester, find.text(t.vitrine.choisir));

      expect(
        find.text(t.vitrine.photoQuestion(dePrenom: 'de Mariam')),
        findsOneWidget,
      );
      expect(find.text(t.vitrine.photoAttente), findsOneWidget);
      expect(find.text('accueil'), findsNothing);
      // La photo est posee (l'editeur relit le foyer) : Continuer paraît.
      _eleves = <EleveDuFoyer>[_eleve(cleAvatar: 'photo-1')];
      ProviderScope.containerOf(tester.element(find.byType(ChoisirClassePage)))
          .invalidate(elevesDuFoyerProvider);
      await tester.pumpAndSettle();
      await _toucher(tester, find.text(t.commun.continuer));

      expect(find.text(t.vitrine.verifierQuestion), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('vitrine-recap')), findsOne);
      await _toucher(tester, find.text(t.vitrine.envoyer));

      expect(port.choix, <String>['k-a']);
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
      for (final String etape in <String>[
        t.vitrine.suite.recue,
        t.vitrine.suite.confirmee,
        t.vitrine.suite.enseignant,
        t.vitrine.suite.mois,
        t.vitrine.suite.pret,
      ]) {
        expect(find.text(etape), findsOneWidget);
      }
    });

    // Apres l'envoi, le suivi des etapes remplace le formulaire.
    testWidgets('apres l envoi : le suivi s ouvre tout de suite, le retour '
        'ne ramene pas au formulaire', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      final PortSuiviAttenteFaux suivis = PortSuiviAttenteFaux();
      final _Port port = _Port()
        ..apresChoix = () => suivis.pousser(<SuiviAttente>[
          suiviDeTest(id: 'd9', eleveId: 'e1'),
        ]);
      await tester.pumpWidget(_ecran(port: port, suivis: suivis));
      await _versPlaces(tester);
      await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
      await _toucher(tester, find.text(t.vitrine.choisir));
      await _toucher(tester, find.text(t.vitrine.envoyer));

      // La page du suivi, pas son titre : a 390 de large, la police de test
      // (plus large que les vraies) abrege le titre dans l'en-tete.
      expect(find.byType(SuiviAttentePage), findsOneWidget);
      expect(find.text(t.suiviAttente.etapes.recue), findsOneWidget);
      expect(find.text(t.vitrine.envoyeeTitre), findsNothing);
      final GoRouter routeur = GoRouter.of(
        tester.element(find.byType(SuiviAttentePage)),
      );
      expect(routeur.canPop(), isFalse, reason: 'le formulaire a ete remplace');
    });

    testWidgets('aucune place a l heure choisie : les plus proches, jamais un '
        'formulaire', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      final _Port port = _Port(
        cartes: <CarteVitrine>[
          _cellule('k-p', <int>[2, 4, 6], 6),
        ],
      );
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      await _heure(tester, '03');
      await _chercher(tester);

      expect(
        find.text(t.vitrine.placesProches(heure: '03:00')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('carte-k-p')), findsOneWidget);
      expect(find.byType(DropdownMenu<int>), findsNothing);
    });

    testWidgets('Voir d autres places : les places reelles suivantes', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      final _Port port = _Port()..curseur = 'c2';
      await tester.pumpWidget(_ecran(port: port));
      await _versPlaces(tester);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('vitrine-voir-autres')),
      );

      expect(
        find.text(t.vitrine.autresTitre(prenom: 'Mariam')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('carte-k-suite')),
        findsOneWidget,
      );
      // Retour : les premieres places.
      await _toucher(tester, find.byType(DisqueRetour).first);
      expect(find.byKey(const ValueKey<String>('carte-k-a')), findsOneWidget);
    });

    testWidgets('la recherche trop longue : la phrase vraie et Reessayer', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      final _Port port = _Port()..attenteLecture = Completer<void>();
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      await _heure(tester, '17');
      await tester.tap(find.text(t.vitrine.chercher));
      await tester.pump();
      expect(find.byType(RechercheVitrine), findsOneWidget);
      await tester.pump(AppMouvement.vitrineRechercheTrop);
      await tester.pump();
      expect(find.byKey(RechercheVitrine.longueKey), findsOneWidget);
      expect(find.text(t.vitrine.rechercheLongue), findsOneWidget);
      port.attenteLecture!.complete();
      port.attenteLecture = null;
      await tester.pump();
      await tester.pump(AppMouvement.vitrineRechercheMin);
      await tester.pumpAndSettle();
      expect(
        find.text(t.vitrine.placesTitre(prenom: 'Mariam')),
        findsOneWidget,
      );
    });
  });

  group('VT-CARTES-E : un jour pris, des cartes identiques', () {
    testWidgets('chaque carte donne langue, public, enseignants, duree et '
        'prix, choisie ou non', (WidgetTester tester) async {
      _vue(tester, 1440);
      await tester.pumpWidget(_ecran(port: _Port()));
      await _versPlaces(tester);
      void tout() {
        for (final String k in <String>['k-a', 'k-b']) {
          for (final String quoi in <String>[
            'langue',
            'public',
            'enseignants',
            'duree',
            'prix',
          ]) {
            expect(
              find.byKey(ValueKey<String>('carte-$quoi-$k')),
              findsOneWidget,
              reason: '$k : $quoi',
            );
          }
        }
        expect(find.text('55\u00a0\$ par mois'), findsNWidgets(2));
      }

      tout();
      await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
      expect(find.text(t.vitrine.placeChoisie), findsOneWidget);
      tout();
    });

    testWidgets('une vraie classe dit « Classe ouverte », le reste « Place '
        'disponible »', (WidgetTester tester) async {
      _vue(tester, 1440);
      final CarteVitrine classe = CarteVitrine(
        jeton: 'k-c',
        sorte: SorteCarteVitrine.classe,
        etat: EtatCarteVitrine.place,
        langue: 'francais',
        cote: CoteVitrine.filles,
        creneaux: <CreneauVitrine>[
          for (final int j in <int>[2, 4, 6])
            CreneauVitrine(jour: j, heure: 17, duree: 60),
        ],
      );
      await tester.pumpWidget(
        _ecran(
          port: _Port(
            cartes: <CarteVitrine>[
              classe,
              _cellule('k-a', <int>[2, 4, 6], 18),
            ],
          ),
        ),
      );
      await _versPlaces(tester);
      expect(find.text(t.vitrine.classeOuverteF), findsOneWidget);
      expect(find.text(t.vitrine.placeDisponible), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('carte-prix-k-c')),
        findsOneWidget,
      );
    });
  });

  group(
    'LIEN-NOS-ENSEIGNANTS : la ligne des enseignants de la carte choisie',
    () {
      testWidgets('lien sur la carte choisie seulement, ouvre la liste filtree '
          'par-dessus, le retour rend la carte et le brouillon', (
        WidgetTester tester,
      ) async {
        _vue(tester, 390, 844);
        await tester.pumpWidget(_ecran(port: _Port()));
        await _versPlaces(tester);
        const Key lienA = ValueKey<String>('carte-lien-enseignants-k-a');
        // Aucune carte choisie : un texte, pas de lien.
        expect(find.byKey(lienA), findsNothing);
        await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
        expect(find.byKey(lienA), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('carte-lien-enseignants-k-b')),
          findsNothing,
        );
        verifierUnSeulBoutonPlein(tester);

        await _toucher(tester, find.byKey(lienA));
        expect(find.text('nos-enseignants|female'), findsOneWidget);

        await _toucher(tester, find.text('retour-liste'));
        expect(find.text('nos-enseignants|female'), findsNothing);
        expect(find.text(t.vitrine.placeChoisie), findsOneWidget);
        expect(find.byKey(lienA), findsOneWidget);
        // Le brouillon est intact : la carte reste choisie, l'action est la.
        expect(find.text(t.vitrine.choisir), findsOneWidget);
        verifierUnSeulBoutonPlein(tester);
      });

      testWidgets('carte sans cote : la liste s ouvre sans filtre', (
        WidgetTester tester,
      ) async {
        _vue(tester, 390, 844);
        await tester.pumpWidget(
          _ecran(
            port: _Port(
              cartes: <CarteVitrine>[
                CarteVitrine(
                  jeton: 'k-m',
                  sorte: SorteCarteVitrine.cellule,
                  etat: EtatCarteVitrine.place,
                  langue: 'francais',
                  nbEnseignants: 5,
                  creneaux: <CreneauVitrine>[
                    for (final int j in <int>[2, 4, 6])
                      CreneauVitrine(jour: j, heure: 17, duree: 60),
                  ],
                ),
              ],
            ),
          ),
        );
        await _versPlaces(tester);
        await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-m')));
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('carte-lien-enseignants-k-m')),
        );
        expect(find.text('nos-enseignants|null'), findsOneWidget);
      });
    },
  );

  group('NOS-ENSEIGNANTS-VISIBLE : le lien des etapes de la demande', () {
    testWidgets('au choix de l heure : le lien ouvre la liste par-dessus, '
        'le retour rend l etape', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port(), famille: true));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      expect(find.text(t.vitrine.heureQuestion), findsOneWidget);
      expect(find.byKey(cleLienNosEnseignants), findsOneWidget);
      expect(find.text(t.nosEnseignants.ligne), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);

      await _toucher(tester, find.byKey(cleLienNosEnseignants));
      expect(find.text('nos-enseignants|null'), findsOneWidget);

      await _toucher(tester, find.text('retour-liste'));
      expect(find.text('nos-enseignants|null'), findsNothing);
      expect(find.text(t.vitrine.heureQuestion), findsOneWidget);
    });

    testWidgets('aux places : en haut, visible sans defiler ; une carte '
        'choisie, son lien seul, filtre au genre', (WidgetTester tester) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port(), famille: true));
      await _versPlaces(tester);
      expect(find.byKey(cleLienNosEnseignants), findsOneWidget);
      // Visible a l'arrivee, sans defiler, sur un telephone de 390 x 844.
      expect(
        tester.getRect(find.byKey(cleLienNosEnseignants)).bottom,
        lessThan(844),
      );
      await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
      // Jamais deux liens vers la meme liste : celui de la carte choisie seul.
      expect(find.byKey(cleLienNosEnseignants), findsNothing);
      final Finder lienCarte = find.byKey(
        const ValueKey<String>('carte-lien-enseignants-k-a'),
      );
      expect(lienCarte, findsOneWidget);
      await _toucher(tester, lienCarte);
      expect(find.text('nos-enseignants|female'), findsOneWidget);
      await _toucher(tester, find.text('retour-liste'));
      expect(find.text(t.vitrine.placeChoisie), findsOneWidget);
    });

    testWidgets('demande envoyee : le lien reste dans le suivi', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port(), famille: true));
      await _versPlaces(tester);
      await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
      await _toucher(tester, find.text(t.vitrine.choisir));
      await _toucher(tester, find.text(t.vitrine.envoyer));
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
      expect(find.byKey(cleLienNosEnseignants), findsOneWidget);
      await _toucher(tester, find.byKey(cleLienNosEnseignants));
      expect(find.text('nos-enseignants|female'), findsOneWidget);
      await _toucher(tester, find.text('retour-liste'));
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
    });

    testWidgets('qui ne peut pas lire la liste : aucun lien', (
      WidgetTester tester,
    ) async {
      _vue(tester, 390, 844);
      await tester.pumpWidget(_ecran(port: _Port()));
      await tester.pumpAndSettle();
      await _troisJours(tester);
      expect(find.text(t.vitrine.heureQuestion), findsOneWidget);
      expect(find.byKey(cleLienNosEnseignants), findsNothing);
    });
  });

  group('Capture : NOS-ENSEIGNANTS-VISIBLE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final (double, double, bool) v in <(double, double, bool)>[
      (390, 844, false),
      (1280, 800, false),
      (390, 844, true),
      (1280, 800, true),
    ]) {
      final String nom = '${v.$3 ? 'ar' : 'fr'}_${v.$1.toInt()}';
      testWidgets('lien visible, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        if (v.$3) {
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        }
        _vue(tester, v.$1, v.$2);
        await tester.pumpWidget(
          _ecran(
            port: _Port(),
            famille: true,
            direction: v.$3 ? TextDirection.rtl : null,
          ),
        );
        await tester.pumpAndSettle();
        await _troisJours(tester);
        await _heure(tester, '17');
        debugPrint(
          'PNG ${await capturerVue(tester, 'NOS-ENSEIGNANTS-VISIBLE/heure_$nom')}',
        );
        await _chercher(tester);
        await tester.ensureVisible(find.byKey(cleLienNosEnseignants));
        await tester.pumpAndSettle();
        debugPrint(
          'PNG ${await capturerVue(tester, 'NOS-ENSEIGNANTS-VISIBLE/places_$nom')}',
        );
        await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
        await _toucher(tester, find.text(t.vitrine.choisir));
        await _toucher(tester, find.text(t.vitrine.envoyer));
        await tester.ensureVisible(find.byKey(cleLienNosEnseignants));
        await tester.pumpAndSettle();
        debugPrint(
          'PNG ${await capturerVue(tester, 'NOS-ENSEIGNANTS-VISIBLE/envoyee_$nom')}',
        );
      });
    }
  });

  group('Capture : LIEN-NOS-ENSEIGNANTS', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (double, double) v in <(double, double)>[
      (390, 844),
      (1280, 800),
    ]) {
      final String n = '${v.$1.toInt()}x${v.$2.toInt()}';
      testWidgets('lien $n', (WidgetTester tester) async {
        masquerRubanDebug();
        _vue(tester, v.$1, v.$2);
        await tester.pumpWidget(_ecran(port: _Port(), vraieListe: true));
        await _versPlaces(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'LIEN-NOS-ENSEIGNANTS/avant_carte_non_choisie_$n')}',
        );
        await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
        debugPrint(
          'PNG ${await capturerVue(tester, 'LIEN-NOS-ENSEIGNANTS/apres_carte_choisie_$n')}',
        );
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('carte-lien-enseignants-k-a')),
        );
        debugPrint(
          'PNG ${await capturerVue(tester, 'LIEN-NOS-ENSEIGNANTS/liste_ouverte_filtree_$n')}',
        );
      });
    }
  });

  group('Capture : PARCOURS-DEMANDE-CRENEAU', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final double l in <double>[390, 1280]) {
      final String n = l.toInt().toString();
      testWidgets('parcours $n', (WidgetTester tester) async {
        masquerRubanDebug();
        _vue(tester, l, 844);
        final PortSuiviAttenteFaux suivis = PortSuiviAttenteFaux();
        final _Port port =
            _Port(
                cartes: <CarteVitrine>[
                  for (int i = 0; i < 100; i++)
                    _cellule('k-$i', <int>[2, 4, 6], 8 + i % 14, n: 3 + i % 5),
                ],
              )
              ..apresChoix = () => suivis.pousser(<SuiviAttente>[
                suiviDeTest(id: 'd9', eleveId: 'e1', delai: delaiDeTest()),
              ]);
        await tester.pumpWidget(_ecran(port: port, suivis: suivis));
        await tester.pumpAndSettle();
        await _jour(tester, 2);
        await _jour(tester, 4);
        debugPrint('PNG ${await capturerVue(tester, 'jours_2_choisis_$n')}');
        await _jour(tester, 6);
        debugPrint('PNG ${await capturerVue(tester, 'jours_3_choisis_$n')}');
        await _toucher(tester, find.text(t.commun.continuer));
        await _heure(tester, '17');
        await _chercher(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'places_100_barre_fixe_$n')}',
        );
        await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-0')));
        await _toucher(tester, find.text(t.vitrine.choisir));
        debugPrint('PNG ${await capturerVue(tester, 'verifier_$n')}');
        await _toucher(tester, find.text(t.vitrine.envoyer));
        debugPrint('PNG ${await capturerVue(tester, 'suivi_apres_envoi_$n')}');
      });
    }
  });

  group('Capture : VT-CARTES-E', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final (double, double, bool) v in <(double, double, bool)>[
      (390, 1500, false),
      (1440, 1100, false),
      (390, 1500, true),
      (1440, 1100, true),
    ]) {
      final String nom = '${v.$3 ? 'ar_sombre' : 'fr_clair'}_${v.$1.toInt()}';
      testWidgets('jours et places, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        if (v.$3) {
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        }
        _vue(tester, v.$1, v.$2);
        await tester.pumpWidget(
          _ecran(
            port: _Port(),
            direction: v.$3 ? TextDirection.rtl : null,
            themeMode: v.$3 ? ThemeMode.dark : ThemeMode.light,
          ),
        );
        await tester.pumpAndSettle();
        await _jour(tester, 2);
        await _jour(tester, 4);
        await tester.pumpAndSettle();
        debugPrint('PNG ${await capturerVue(tester, 'jours_$nom')}');
        await _jour(tester, 6);
        await _toucher(tester, find.text(t.commun.continuer));
        await _heure(tester, '17');
        await _chercher(tester);
        await _toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
        debugPrint('PNG ${await capturerVue(tester, 'places_$nom')}');
      });
    }
  });

  group('les places a 390 et 1440, en clair et en sombre', () {
    for (final (double, ThemeMode) v in <(double, ThemeMode)>[
      (390, ThemeMode.light),
      (1440, ThemeMode.dark),
    ]) {
      testWidgets('${v.$1.toInt()} ${v.$2.name}', (WidgetTester tester) async {
        _vue(tester, v.$1);
        await tester.pumpWidget(_ecran(port: _Port(), themeMode: v.$2));
        await _versPlaces(tester);
        final double largeur = tester
            .getSize(find.byKey(const ValueKey<String>('carte-k-a')))
            .width;
        if (v.$1 >= 1280) {
          // Jamais une colonne de telephone etiree.
          expect(largeur, lessThan(480));
          expect(
            tester
                .getTopLeft(find.byKey(const ValueKey<String>('carte-k-a')))
                .dy,
            tester
                .getTopLeft(find.byKey(const ValueKey<String>('carte-k-b')))
                .dy,
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('l arabe', () {
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    testWidgets('droite a gauche, la virgule arabe, la tranche traduite', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      _vue(tester, 390, 844);
      await tester.pumpWidget(
        _ecran(port: _Port(), direction: TextDirection.rtl),
      );
      await _versPlaces(tester);
      expect(tester.takeException(), isNull);
      final String jours = joursDeCarte(
        _cellule('x', <int>[2, 4, 6], 17).creneaux,
      );
      expect(jours, contains('، '));
      expect(jours, isNot(contains(', ')));
      final String tranche = libelleTranche('enfant_6_9')!;
      expect(tranche, isNot(contains('ans')));
      expect(tranche, contains('6'));
      expect(find.textContaining(jours), findsWidgets);
    });
  });

  group('les textes interdits ont quitte les trois langues', () {
    test('aucune phrase de recherche ou de formulaire de creneau', () {
      const List<String> clesRetirees = <String>[
        'aucuneTitre',
        'aucuneDetail',
        'aucunNeConvient',
        'etatFormation',
        'surFormation',
        'pasFormation',
        'persoTitre',
        'persoContexte',
        'persoEnvoyer',
        'voeuQuestion',
        'videTitre_ancien',
      ];
      final List<RegExp> interdits = <RegExp>[
        RegExp('Nous cherchons', caseSensitive: false),
        RegExp('En formation', caseSensitive: false),
        RegExp("attend d'autres familles", caseSensitive: false),
        RegExp('Dites-nous vos heures', caseSensitive: false),
        RegExp("Aucun créneau n'est encore possible", caseSensitive: false),
        RegExp('Aucun de ces créneaux', caseSensitive: false),
        RegExp('We are looking', caseSensitive: false),
        RegExp('in formation', caseSensitive: false),
        RegExp('other families', caseSensitive: false),
        RegExp('نبحث'),
        RegExp('قيد التكوين'),
      ];
      for (final String langue in <String>['fr', 'en', 'ar']) {
        final Map<String, dynamic> vitrine =
            (jsonDecode(
                  File('assets/i18n/$langue.i18n.json').readAsStringSync(),
                ) as Map<String, dynamic>)['vitrine']
                as Map<String, dynamic>;
        for (final String cle in clesRetirees) {
          expect(vitrine.containsKey(cle), isFalse, reason: '$langue : $cle');
        }
        final String texte = jsonEncode(vitrine);
        for (final RegExp r in interdits) {
          expect(
            r.hasMatch(texte),
            isFalse,
            reason: '$langue : « ${r.pattern} » reste dans vitrine',
          );
        }
      }
    });
  });
}
