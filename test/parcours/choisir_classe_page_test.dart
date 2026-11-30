// VT-F : l'ecran « Choisir la classe ». Cinq etats, la liste blanche des cles
// lues, le choix sans photo (aucun appel), le creneau personnalise, l'ordre du
// serveur, 320 / 390 / 1280 / 1440, texte x2, arabe de droite a gauche.
import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';

import '../support/garde_interface.dart';
import '../support/harnais.dart';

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

/// Un port de test : des pages fixees, un echec possible, les appels notes.
class _Port implements PortVitrine {
  _Port({
    this.cartes = const <CarteVitrine>[],
    this.prerequis = const <PrerequisVitrine>[],
    this.mode = ModeVoeuVitrine.demande,
    this.suite = SuiteVitrine.voeuPersonnalisePossible,
  });

  List<CarteVitrine> cartes;
  List<PrerequisVitrine> prerequis;
  ModeVoeuVitrine mode;
  SuiteVitrine suite;
  String? curseur;
  RefusChoixVitrine? refus;

  Object? erreurLecture;
  Object? erreurChoix;
  Completer<void>? attenteLecture;
  int lectures = 0;
  final List<String> choix = <String>[];
  final List<VoeuVitrine?> voeux = <VoeuVitrine?>[];
  final List<String> cles = <String>[];

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    lectures++;
    final Completer<void>? a = attenteLecture;
    if (a != null) await a.future;
    final Object? e = erreurLecture;
    // ignore: only_throw_errors
    if (e != null) throw e;
    return PageVitrine(
      sujet: SujetVitrine(
        prenom: 'Amina',
        typePublic: 'enfant',
        fuseau: fuseau ?? 'Europe/Paris',
        modeVoeu: mode,
        voeu: mode == ModeVoeuVitrine.inconnu
            ? const <CreneauVoeu>[]
            : const <CreneauVoeu>[CreneauVoeu(jour: 1, heure: 18)],
        prerequis: prerequis,
      ),
      cartes: cartes,
      suite: suite,
      curseurSuivant: curseur == null ? this.curseur : null,
    );
  }

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
    VoeuVitrine? voeu,
  }) async {
    final Object? e = erreurChoix;
    // ignore: only_throw_errors
    if (e != null) throw e;
    choix.add(carte);
    voeux.add(voeu);
    cles.add(cle);
    final RefusChoixVitrine? r = refus;
    return r == null ? const ChoixVitrine.reussi() : ChoixVitrine.refuse(r);
  }
}

const CarteVitrine _a = CarteVitrine(
  jeton: 'k-a',
  etat: EtatCarteVitrine.place,
  conseillee: true,
  langue: 'francais',
  cote: CoteVitrine.filles,
  titrePublic: 'sayyida',
  creneaux: <CreneauVitrine>[
    CreneauVitrine(jour: 1, heure: 18, duree: 60),
    CreneauVitrine(jour: 3, heure: 18, duree: 60),
  ],
  raisons: <RaisonVitrine>[RaisonVitrine(code: 'HORAIRE_IDENTIQUE')],
);
const CarteVitrine _b = CarteVitrine(
  jeton: 'k-b',
  etat: EtatCarteVitrine.ouvreBientot,
  langue: 'francais',
  creneaux: <CreneauVitrine>[
    CreneauVitrine(jour: 2, heure: 17, duree: 60, varieSelonSaison: true),
  ],
);
const CarteVitrine _c = CarteVitrine(
  jeton: 'k-c',
  etat: EtatCarteVitrine.enFormation,
  langue: 'francais',
  creneaux: <CreneauVitrine>[CreneauVitrine(jour: 6, heure: 10, duree: 60)],
);

Widget _ecran({
  required _Port? port,
  bool horsLigne = false,
  List<RouteBase> routes = const <RouteBase>[],
  double echelle = 1,
  TextDirection? direction,
}) => hoteRoutant(
  depart: '/c',
  echelle: echelle,
  direction: direction,
  surcharges: <Override>[
    portVitrineProvider.overrideWithValue(port),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
  ],
  routes: <RouteBase>[
    GoRoute(
      path: '/c',
      builder: (BuildContext _, GoRouterState _) => ChoisirClassePage(
        eleveId: 'e1',
        fuseau: 'Europe/Paris',
        prenom: 'Amina',
        langue: 'poular',
        tranche: '8 à 10 ans',
        onRetour: () {},
      ),
    ),
    GoRoute(
      path: Routes.tuteurAccueil,
      builder: (BuildContext _, GoRouterState _) =>
          const Scaffold(body: Text('accueil')),
    ),
    GoRoute(
      path: Routes.ficheEleveSousPage('e1', 'informations'),
      builder: (BuildContext _, GoRouterState _) =>
          const Scaffold(body: Text('informations')),
    ),
    ...routes,
  ],
);

void _vue(WidgetTester tester, double largeur, [double hauteur = 900]) {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// L'accueil, « Trouver les meilleurs creneaux », puis la recherche jusqu'au
/// bout : les cartes.
Future<void> _cartes(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(t.vitrine.accueilAction));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.vitrine.accueilAction));
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, String texte) async {
  await tester.ensureVisible(find.text(texte).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(texte).first);
  await tester.pumpAndSettle();
}

void main() {
  group('la liste blanche : seules les cles declarees sont lues', () {
    test('une reponse pleine de cles piegees : aucune lecture hors liste', () {
      final Set<String> lues = <String>{};
      final Map<String, dynamic> json = <String, dynamic>{
        'version': 1,
        'classe_id': 'piege',
        'effectif': 7,
        'score': 0.9,
        'sujet': <String, dynamic>{
          'prenom': 'Amina',
          'type_public': 'enfant',
          'fuseau': 'Europe/Paris',
          'foyer_id': 'piege',
          'voeu': <String, dynamic>{
            'mode': 'demande',
            'creneaux': <Object>[
              <String, dynamic>{'jour': 1, 'heure': 18},
            ],
          },
          'prerequis': <Object>[
            <String, dynamic>{'code': 'PHOTO_ENFANT_MANQUANTE', 'rang': 3},
          ],
        },
        'cartes': <Object>[
          <String, dynamic>{
            'carte': 'k1',
            'etat': 'place',
            'conseillee': true,
            'classe_id': 'piege',
            'offre_id': 'piege',
            'effectif': 4,
            'places': 1,
            'score': 0.8,
            'rang': 1,
            'creneaux': <Object>[
              <String, dynamic>{
                'jour': 1,
                'heure': 18,
                'minute': 0,
                'duree': 60,
                'varie_selon_saison': false,
                'instant_utc': 'piege',
              },
            ],
            'langue': 'francais',
            'cote': 'filles',
            'nb_enseignants': 21,
            'nb_langues': 2,
            'langues': <Object>['english', 'francais'],
            'enseignant': <String, dynamic>{
              'titre_public': 'sayyida',
              'nom': 'piege',
              'teacher_id': 'piege',
            },
            'raisons': <Object>[
              <String, dynamic>{
                'code': 'HORAIRE_IDENTIQUE',
                'sens': 'plus',
                'ecart_minutes': 30,
              },
            ],
          },
        ],
        'suite': <String, dynamic>{'code': 'VOEU_PERSONNALISE_POSSIBLE'},
        'page': <String, dynamic>{
          'taille': 12,
          'fin': true,
          'curseur_suivant': null,
          'total': 40,
        },
      };
      final PageVitrine page = PageVitrine.depuisJson(
        _espionner(json, lues)! as Map<String, dynamic>,
      );
      expect(page.cartes.single.jeton, 'k1');
      expect(page.cartes.single.titrePublic, 'sayyida');
      expect(page.cartes.single.nbEnseignants, 21);
      expect(page.cartes.single.langues, <String>['english', 'francais']);
      expect(
        lues.difference(ClesVitrine.toutes),
        isEmpty,
        reason: 'cles lues hors de la liste blanche',
      );
      for (final String piege in <String>[
        'classe_id',
        'offre_id',
        'effectif',
        'places',
        'score',
        'rang',
        'foyer_id',
        'nom',
        'teacher_id',
        'ecart_minutes',
        'total',
        'instant_utc',
      ]) {
        expect(lues.contains(piege), isFalse, reason: 'lu : $piege');
      }
    });

    test('la reponse d un choix ne lit que ok, code, donnees', () {
      final Set<String> lues = <String>{};
      ChoixVitrine.depuisJson(
        _espionner(<String, dynamic>{
              'ok': false,
              'code': 'place_prise',
              'donnees': <String, dynamic>{'classe_id': 'piege'},
              'classe_id': 'piege',
            }, lues)!
            as Map<String, dynamic>,
      );
      expect(lues.difference(ClesVitrine.toutes), isEmpty);
    });
  });

  group('les cinq etats', () {
    testWidgets('chargement : un squelette', (WidgetTester tester) async {
      final _Port port = _Port(cartes: <CarteVitrine>[_a])
        ..attenteLecture = Completer<void>();
      await tester.pumpWidget(_ecran(port: port));
      await tester.pump();
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.text(t.vitrine.accueilAction), findsNothing);
      port.attenteLecture!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
    });

    testWidgets('l accueil : un seul bouton plein, « Trouver les meilleurs '
        'creneaux »', (WidgetTester tester) async {
      _vue(tester, 1280);
      await tester.pumpWidget(_ecran(port: _Port(cartes: <CarteVitrine>[_a])));
      await tester.pumpAndSettle();
      expect(
        find.text(t.vitrine.accueilTitre(prenom: 'Amina')),
        findsOneWidget,
      );
      expect(find.text(t.vitrine.accueilAction), findsOneWidget);
      expect(find.text(t.vitrine.choisirCourt), findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('la recherche : des etapes vraies, puis les cartes', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      final _Port port = _Port(cartes: <CarteVitrine>[_a, _b]);
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.vitrine.accueilAction));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(const ValueKey<String>('vitrine-recherche')),
        findsOneWidget,
      );
      expect(find.text(t.vitrine.etapeHeures), findsOneWidget);
      expect(find.text(t.vitrine.etapeClasses), findsOneWidget);
      // Aucun nombre d'enseignants que le serveur ne rend pas.
      expect(find.textContaining(RegExp(r'^\d+ enseignant')), findsNothing);
      expect(find.text(t.vitrine.etapeCreneauxSous(n: 2)), findsOneWidget);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('vitrine-contenu')),
        findsOneWidget,
      );
    });

    testWidgets('« Passer » mene aux cartes tout de suite', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      await tester.pumpWidget(_ecran(port: _Port(cartes: <CarteVitrine>[_a])));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.vitrine.accueilAction));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(t.vitrine.passer));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.choisirCourt), findsOneWidget);
    });

    testWidgets('mouvement reduit : les resultats directs, sans attente', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(_ecran(port: _Port(cartes: <CarteVitrine>[_a])));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.vitrine.accueilAction));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(t.vitrine.choisirCourt), findsOneWidget);
    });

    testWidgets('contenu : les cartes dans l ordre du serveur, sans chiffre '
        'inventé', (WidgetTester tester) async {
      _vue(tester, 1280);
      await tester.pumpWidget(
        _ecran(port: _Port(cartes: <CarteVitrine>[_c, _a, _b])),
      );
      await _cartes(tester);
      final Offset c = tester.getTopLeft(
        find.byKey(const ValueKey<String>('carte-k-c')),
      );
      final Offset a = tester.getTopLeft(
        find.byKey(const ValueKey<String>('carte-k-a')),
      );
      final Offset b = tester.getTopLeft(
        find.byKey(const ValueKey<String>('carte-k-b')),
      );
      // Deux colonnes : de gauche a droite puis de haut en bas, l'ordre du
      // serveur.
      expect(c.dx < a.dx, isTrue);
      expect(c.dy, a.dy);
      expect(b.dy > c.dy, isTrue);
      expect(find.text(t.vitrine.etatPlace), findsOneWidget);
      expect(find.text(t.vitrine.etatOuvre), findsOneWidget);
      expect(find.text(t.vitrine.etatFormation), findsOneWidget);
      expect(find.text(t.vitrine.conseillee), findsOneWidget);
      expect(find.text(t.vitrine.classeOuverte), findsOneWidget);
      expect(find.text(t.vitrine.heureSaison), findsOneWidget);
      expect(find.text(t.vitrine.choisirCourt), findsNWidgets(3));
      // Les nombres que le serveur ne rend pas n'ont pas de ligne.
      expect(find.textContaining('enseignants pour'), findsNothing);
      expect(find.textContaining('langues possibles'), findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('les nombres rendus par le serveur ont leur ligne', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      await tester.pumpWidget(
        _ecran(
          port: _Port(
            cartes: <CarteVitrine>[
              const CarteVitrine(
                jeton: 'k-n',
                etat: EtatCarteVitrine.enFormation,
                langue: 'poular',
                creneaux: <CreneauVitrine>[
                  CreneauVitrine(jour: 2, heure: 17, duree: 60),
                ],
                nbEnseignants: 12,
                nbLangues: 3,
              ),
            ],
          ),
        ),
      );
      await _cartes(tester);
      expect(find.text(t.vitrine.nbEnseignants(n: 12)), findsOneWidget);
      expect(find.text(t.vitrine.nbLangues(n: 3)), findsOneWidget);
      // Jamais un code de langue a l'ecran.
      expect(
        find.text(t.vitrine.enLangue(langue: t.vitrine.langues.poular)),
        findsOneWidget,
      );
      expect(find.textContaining('poular'), findsNothing);
      expect(find.textContaining('francais'), findsNothing);
    });

    testWidgets('enseignants : « Plus de 20 » pour 21, « enseignantes » pour '
        'les filles, rien pour 0 ni pour null', (WidgetTester tester) async {
      _vue(tester, 1280, 1600);
      await tester.pumpWidget(
        _ecran(
          port: _Port(
            cartes: <CarteVitrine>[
              const CarteVitrine(
                jeton: 'k-21',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                cote: CoteVitrine.garcons,
                creneaux: <CreneauVitrine>[CreneauVitrine(jour: 1, heure: 17)],
                nbEnseignants: 21,
              ),
              const CarteVitrine(
                jeton: 'k-f',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                cote: CoteVitrine.filles,
                creneaux: <CreneauVitrine>[CreneauVitrine(jour: 2, heure: 17)],
                nbEnseignants: 21,
              ),
              const CarteVitrine(
                jeton: 'k-0',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                creneaux: <CreneauVitrine>[CreneauVitrine(jour: 3, heure: 17)],
                nbEnseignants: 0,
              ),
              const CarteVitrine(
                jeton: 'k-null',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                creneaux: <CreneauVitrine>[CreneauVitrine(jour: 4, heure: 17)],
              ),
            ],
          ),
        ),
      );
      await _cartes(tester);
      expect(find.text(t.vitrine.plusDe20Enseignants), findsOneWidget);
      expect(find.text(t.vitrine.plusDe20Enseignantes), findsOneWidget);
      // 0 et null : aucune ligne d'enseignants.
      expect(find.textContaining(RegExp(r'^0 enseignant')), findsNothing);
      expect(find.textContaining('enseignant'), findsNWidgets(2));
    });

    testWidgets('le detail nomme les autres langues, jamais les codes', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280, 1600);
      await tester.pumpWidget(
        _ecran(
          port: _Port(
            cartes: <CarteVitrine>[
              const CarteVitrine(
                jeton: 'k-l',
                etat: EtatCarteVitrine.enFormation,
                langue: 'poular',
                creneaux: <CreneauVitrine>[CreneauVitrine(jour: 1, heure: 17)],
                langues: <String>['english', 'francais', 'poular'],
              ),
            ],
          ),
        ),
      );
      await _cartes(tester);
      await _toucher(tester, t.vitrine.plusDetails);
      final String noms = listeLangues(<String>[
        t.vitrine.langues.english,
        t.vitrine.langues.francais,
      ]);
      expect(
        find.text(t.vitrine.detLanguesTexte(langues: noms)),
        findsOneWidget,
      );
      expect(find.textContaining('english'), findsNothing);
      expect(find.textContaining('francais'), findsNothing);
    });

    testWidgets('le detail s ouvre DANS la carte, jamais dans une fenetre', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280, 1600);
      await tester.pumpWidget(_ecran(port: _Port(cartes: <CarteVitrine>[_b])));
      await _cartes(tester);
      expect(
        find.byKey(const ValueKey<String>('vitrine-detail')),
        findsNothing,
      );
      await _toucher(tester, t.vitrine.plusDetails);
      expect(
        find.byKey(const ValueKey<String>('vitrine-detail')),
        findsOneWidget,
      );
      expect(find.text(t.vitrine.surBientot), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('vide : on demande les heures, sans compteur ni liste vide', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280, 1600);
      await tester.pumpWidget(
        _ecran(port: _Port(suite: SuiteVitrine.aucunCreneauPublie)),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.aucuneTitre), findsOneWidget);
    });

    testWidgets('erreur : une phrase qui dit quoi faire, et Reessayer relit', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port(cartes: <CarteVitrine>[_a])
        ..erreurLecture = StateError('serveur');
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.erreur), findsOneWidget);
      port.erreurLecture = null;
      final int avant = port.lectures;
      await tester.tap(find.text(t.vitrine.reessayer));
      await tester.pumpAndSettle();
      expect(port.lectures, greaterThan(avant));
      expect(find.text(t.vitrine.accueilAction), findsOneWidget);
    });

    testWidgets('hors ligne, rien de lu : l etat sans donnees', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port()..erreurLecture = StateError('reseau');
      await tester.pumpWidget(_ecran(port: port, horsLigne: true));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.sansDonnees), findsOneWidget);
      expect(find.text(t.vitrine.erreur), findsNothing);
    });

    testWidgets('hors ligne, cartes lues : le choix n est pas rendu et la '
        'phrase le dit', (WidgetTester tester) async {
      _vue(tester, 1280);
      await tester.pumpWidget(
        _ecran(port: _Port(cartes: <CarteVitrine>[_a, _b]), horsLigne: true),
      );
      await _cartes(tester);
      expect(find.text(t.vitrine.etatPlace), findsOneWidget);
      expect(find.text(t.vitrine.choisirCourt), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('vitrine-attente-reseau')),
        findsOneWidget,
      );
    });

    testWidgets('port absent : « le choix n est pas encore ouvert »', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_ecran(port: null));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.indisponible), findsOneWidget);
    });
  });

  group('le choix', () {
    testWidgets('« Envoyer mes choix » reste en bas et envoie le jeton', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      final _Port port = _Port(cartes: <CarteVitrine>[_a, _b]);
      await tester.pumpWidget(_ecran(port: port));
      await _cartes(tester);
      expect(find.text(t.vitrine.envoyerChoix), findsNothing);
      await _toucher(tester, t.vitrine.choisirCourt);
      expect(find.text(t.vitrine.envoyerChoix), findsOneWidget);
      expect(find.text(t.vitrine.retirerChoix), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      expect(port.choix, isEmpty);
      await tester.tap(find.text(t.vitrine.envoyerChoix));
      await tester.pumpAndSettle();
      expect(port.choix, <String>['k-a']);
      expect(port.cles.single, isNotEmpty);
      // « Vos choix » : aucune promesse de place.
      expect(find.text(t.vitrine.vosChoixTitre), findsOneWidget);
      expect(find.textContaining('place est réservée'), findsNothing);
    });

    testWidgets('retirer le choix referme le resume', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      await tester.pumpWidget(_ecran(port: _Port(cartes: <CarteVitrine>[_a])));
      await _cartes(tester);
      await _toucher(tester, t.vitrine.choisirCourt);
      await _toucher(tester, t.vitrine.retirerChoix);
      expect(find.text(t.vitrine.envoyerChoix), findsNothing);
    });

    testWidgets('un refus « place prise » dit quoi faire et relit les cartes', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      final _Port port = _Port(cartes: <CarteVitrine>[_a])
        ..refus = RefusChoixVitrine.placePrise;
      await tester.pumpWidget(_ecran(port: port));
      await _cartes(tester);
      await _toucher(tester, t.vitrine.choisirCourt);
      final int avant = port.lectures;
      await tester.tap(find.text(t.vitrine.envoyerChoix));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.refus.placePrise), findsOneWidget);
      expect(port.lectures, greaterThan(avant));
      expect(find.text(t.vitrine.vosChoixTitre), findsNothing);
    });

    testWidgets('un echec reseau garde la cle pour le nouvel essai', (
      WidgetTester tester,
    ) async {
      _vue(tester, 1280);
      final _Port port = _Port(cartes: <CarteVitrine>[_a])
        ..erreurChoix = StateError('reseau');
      await tester.pumpWidget(_ecran(port: port));
      await _cartes(tester);
      await _toucher(tester, t.vitrine.choisirCourt);
      await tester.tap(find.text(t.vitrine.envoyerChoix));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.erreurEnvoi), findsOneWidget);
      port.erreurChoix = null;
      await tester.tap(find.text(t.vitrine.envoyerChoix));
      await tester.pumpAndSettle();
      expect(port.choix, <String>['k-a']);
    });
  });

  group('ce qui manque, dit une fois, en tete', () {
    testWidgets('la photo : une phrase, un geste, et AUCUN appel serveur a '
        'l envoi', (WidgetTester tester) async {
      _vue(tester, 1280);
      final _Port port = _Port(
        cartes: <CarteVitrine>[_a, _b],
        prerequis: <PrerequisVitrine>[
          PrerequisVitrine.photoManquante,
          PrerequisVitrine.familleEnDette,
        ],
      );
      await tester.pumpWidget(_ecran(port: port));
      await _cartes(tester);
      expect(
        find.text(t.vitrine.prerequisPhotoCarte(dePrenom: deDevant('Amina'))),
        findsOneWidget,
      );
      // Premier prerequis seulement.
      expect(find.text(t.vitrine.prerequis.dette), findsNothing);
      // On peut choisir, mais l'envoi dit la photo et ne part pas.
      await _toucher(tester, t.vitrine.choisirCourt);
      final int lectures = port.lectures;
      await tester.tap(find.text(t.vitrine.envoyerChoix));
      await tester.pumpAndSettle();
      expect(port.choix, isEmpty);
      expect(port.lectures, lectures);
      expect(
        find.text(t.vitrine.prerequisPhotoCarte(dePrenom: deDevant('Amina'))),
        findsWidgets,
      );
      await _toucher(tester, t.vitrine.prerequis.photoAction);
      expect(find.text('informations'), findsOneWidget);
      expect(port.choix, isEmpty);
    });

    testWidgets('la dette mene aux paiements', (WidgetTester tester) async {
      _vue(tester, 1280);
      await tester.pumpWidget(
        _ecran(
          port: _Port(
            cartes: <CarteVitrine>[_a],
            prerequis: <PrerequisVitrine>[PrerequisVitrine.familleEnDette],
          ),
          routes: <RouteBase>[
            GoRoute(
              path: Routes.ficheEleveSousPage('e1', 'finances'),
              builder: (BuildContext _, GoRouterState _) =>
                  const Scaffold(body: Text('finances')),
            ),
          ],
        ),
      );
      await _cartes(tester);
      await _toucher(tester, t.vitrine.prerequis.detteAction);
      expect(find.text('finances'), findsOneWidget);
    });
  });

  group('jours et heure', () {
    testWidgets('la premiere question quand le serveur ne connait aucun voeu : '
        'rien n est ecrit', (WidgetTester tester) async {
      _vue(tester, 1280, 1600);
      final _Port port = _Port(
        cartes: <CarteVitrine>[_a],
        mode: ModeVoeuVitrine.inconnu,
      );
      await tester.pumpWidget(_ecran(port: port));
      await tester.pumpAndSettle();
      expect(find.text(t.vitrine.voeuQuestion), findsOneWidget);
      // Sans jour ni heure : le message en ligne, aucune lecture de plus.
      await _toucher(tester, t.vitrine.voeuAppliquer);
      expect(find.text(t.vitrine.voeuManque), findsOneWidget);
      await _toucher(tester, 'lundi');
      await _toucher(tester, '18:00');
      await _toucher(tester, t.vitrine.voeuAppliquer);
      expect(find.text(t.vitrine.accueilAction), findsOneWidget);
      // Un voeu simule : aucun choix n'est ecrit.
      expect(port.choix, isEmpty);
    });

    testWidgets('« aucun de ces creneaux » : jour et heure obligatoires, sans '
        'appel tant qu il manque l un des deux', (WidgetTester tester) async {
      _vue(tester, 1280, 1600);
      final _Port port = _Port(cartes: <CarteVitrine>[_a]);
      await tester.pumpWidget(_ecran(port: port));
      await _cartes(tester);
      await _toucher(tester, t.vitrine.aucunNeConvient);
      expect(find.text(t.vitrine.persoTitre), findsOneWidget);
      // Le bouton est actif : il dit ce qui manque, sans appel.
      await _toucher(tester, t.vitrine.persoEnvoyer);
      expect(find.text(t.vitrine.voeuManque), findsOneWidget);
      expect(port.choix, isEmpty);
      // Un jour sans heure : toujours refuse.
      await _toucher(tester, 'mardi');
      await _toucher(tester, t.vitrine.persoEnvoyer);
      expect(port.choix, isEmpty);
      await _toucher(tester, '20:00');
      await _toucher(tester, t.vitrine.persoEnvoyer);
      expect(port.choix, <String>[carteCreneauPersonnalise]);
      expect(port.voeux.single!.creneaux.single.jour, 2);
      expect(port.voeux.single!.creneaux.single.heure, 20);
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
    });
  });

  group('mesures : 320, 390, 1280, 1440, texte x2, arabe', () {
    for (final (double, double, bool) v in <(double, double, bool)>[
      (320, 1, false),
      (320, 2, false),
      (390, 1, false),
      (1280, 1, false),
      (1440, 1, false),
      (390, 1, true),
      (1440, 1, true),
    ]) {
      testWidgets('largeur ${v.$1}, texte x${v.$2}, arabe ${v.$3}', (
        WidgetTester tester,
      ) async {
        _vue(tester, v.$1, 1600);
        await tester.pumpWidget(
          _ecran(
            port: _Port(cartes: <CarteVitrine>[_a, _b, _c]),
            echelle: v.$2,
            direction: v.$3 ? TextDirection.rtl : null,
          ),
        );
        await _cartes(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(t.vitrine.choisirCourt), findsNWidgets(3));
        // Jamais une carte de telephone etiree : deux colonnes au bureau, une
        // seule au telephone.
        final double ya = tester
            .getTopLeft(find.byKey(const ValueKey<String>('carte-k-a')))
            .dy;
        final double yb = tester
            .getTopLeft(find.byKey(const ValueKey<String>('carte-k-b')))
            .dy;
        if (v.$1 >= 1280) {
          expect(
            tester
                .getSize(find.byKey(const ValueKey<String>('carte-k-a')))
                .width,
            lessThan(480),
          );
          expect(ya, yb);
        } else {
          expect(yb > ya, isTrue);
        }
        verifierUnSeulBoutonPlein(tester);
      });
    }
  });
}
