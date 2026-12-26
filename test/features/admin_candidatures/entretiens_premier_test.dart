// OF-E0 : la vue « Entretiens a faire en premier » de l'ecran des candidatures
// de la direction, sur `entretiens_a_faire` (OF-S1).
//
// Prouve : le decodage d'un exemple de reponse, les cinq etats (chargement,
// contenu, vide par raison, erreur, hors ligne), le garde `peutPlanifier`, la
// pagination (« Voir plus », curseur perime), le chemin d'acces (menu « File »
// et adresse `vue=entretiens`), « Voir les N », « Planifier l'entretien » qui
// ouvre la planification qui existe, et le rendu a 390 et 1440, texte x1 et x2,
// clair et sombre (un seul bouton plein, aucune carte collee).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/attentes_recrutement.dart';
import 'package:rewayah_academy/core/candidature/entretiens_a_faire.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/features/admin_candidature/bloc_entretien.dart';
import 'package:rewayah_academy/features/admin_candidatures/candidatures_page.dart';
import 'package:rewayah_academy/features/admin_candidatures/entretiens_premier.dart';

import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../support/garde_interface.dart';
import '../../support/monter_recrutement.dart';

/// Un exemple de segment, tel que le serveur le rend.
Map<String, dynamic> _segment({
  String cote = 'filles',
  String tranche = 'enfant_6_9',
  String langue = 'francais',
  int attente = 4,
  int latente = 1,
  String couverture = 'non_donnees',
}) => <String, dynamic>{
  'segment': '$cote:$tranche:$langue',
  'cote': cote,
  'tranche': tranche,
  'langue': langue,
  'enAttente': attente,
  'demandeLatente': latente,
  'recrutes': 0,
  'couvertureHeures': couverture,
};

/// Une ligne de `lignes`, avec des prenoms clairement fictifs.
Map<String, dynamic> _ligne(
  int rang, {
  String? id,
  String nom = 'Candidate Exemple',
  String genre = 'female',
  bool peutPlanifier = true,
  List<String> langues = const <String>['francais', 'english'],
  int anciennete = 12,
  int nbSegments = 3,
}) {
  final String ident = id ?? 'c$rang';
  return <String, dynamic>{
    'rang': rang,
    'candidat': <String, dynamic>{
      'id': ident,
      'reference': 'CAND-${rang.toString().padLeft(6, '0')}',
      'genre': genre,
      'nomComplet': nom,
      'nomLatin': null,
    },
    'langues': langues,
    'principal': _segment(),
    'debloque': <Map<String, dynamic>>[
      _segment(),
      _segment(cote: 'femmes', tranche: 'adulte_18_plus', langue: 'english'),
    ],
    'nbSegments': nbSegments,
    'personnesDebloquees': 5,
    'ancienneteJours': anciennete,
    'planification': <String, dynamic>{
      'candidatureId': ident,
      'version': 3,
      'cote': genre,
      'langues': langues,
      'creneauxOuverts': false,
      'peutPlanifier': peutPlanifier,
      'gestes': <String>['planifier_entretien', 'ouvrir_creneau_entretien'],
    },
  };
}

Map<String, dynamic> _reponse({
  List<Map<String, dynamic>>? lignes,
  String? suivant,
  int prets = 369,
  int femmes = 63,
  int utiles = 20,
  int planifies = 0,
  int creneaux = 0,
  bool vide = false,
  String? raisonVide,
  String? erreur,
}) => <String, dynamic>{
  'totaux': <String, dynamic>{
    'prets': prets,
    'femmes': femmes,
    'hommes': prets - femmes,
    'candidatsUtiles': utiles,
    'entretiensPlanifies': planifies,
    'entretiensDejaPlanifies': 0,
    'creneauxLibres': creneaux,
    'elevesEnAttente': 11,
    'elevesPlacesDansLeurSecondeLangue': 0,
    'horsLangueDeCours': 0,
    'sansSegment': 0,
    'recrutes': 4,
    'recrutesAuPlafond': 0,
  },
  'lignes': lignes ?? <Map<String, dynamic>>[],
  'suivant': suivant,
  'limite': 10,
  'vide': vide,
  'raisonVide': raisonVide,
  'erreur': erreur,
};

/// La liste des dix premieres lignes, `suivant` pointant la derniere.
Map<String, dynamic> _premierePage() => _reponse(
  lignes: <Map<String, dynamic>>[
    for (int i = 1; i <= 10; i++)
      _ligne(i, nom: 'Candidate Numero$i', peutPlanifier: i != 2),
  ],
  suivant: 'c10',
);

class _FauxEntretiens implements PortEntretiensAFaire {
  _FauxEntretiens(this._rendre);

  final Future<Map<String, dynamic>> Function(String? curseur) _rendre;

  /// Les curseurs demandes, dans l'ordre.
  final List<String?> curseurs = <String?>[];

  @override
  Future<PageEntretiensAFaire> lire({
    int limite = limiteEntretiensAFaire,
    String? curseur,
  }) async {
    curseurs.add(curseur);
    return PageEntretiensAFaire.depuisJson(await _rendre(curseur));
  }
}

class _Attentes implements PortAttentesRecrutement {
  Exception? erreur;

  @override
  Future<AttentesRecrutement> lire() async {
    final Exception? e = erreur;
    if (e != null) throw e;
    return const AttentesRecrutement(
      parEtat: <EtatCandidature, Attente>{
        EtatCandidature.entretienAPlanifier: Attente(nombre: 369),
      },
    );
  }
}

Finder _cle(String k) => find.byKey(ValueKey<String>(k));

const String _adresseVue = '/admin/personnes/candidatures?vue=entretiens';

Future<_FauxEntretiens> _monter(
  WidgetTester tester, {
  Future<Map<String, dynamic>> Function(String? curseur)? rendre,
  FauxCandidaturesDirection? port,
  double largeur = 1440,
  double hauteur = 3000,
  double echelle = 1,
  ThemeMode theme = ThemeMode.light,
  bool horsLigne = false,
  PortEntretiensAFaire? portPerso,
  String? depart,
  bool sansPort = false,
  _Attentes? attentes,
}) async {
  final _FauxEntretiens faux = _FauxEntretiens(
    rendre ?? (String? _) async => _premierePage(),
  );
  await monterRecrutement(
    tester,
    chemin: '/admin/personnes/candidatures',
    depart: depart ?? _adresseVue,
    ecran: (GoRouterState etat) => CandidaturesPage(
      requete: etat.uri.queryParameters,
      ouvrirCandidature: (LigneCandidature _) {},
    ),
    autres: <String>[],
    largeur: largeur,
    hauteur: hauteur,
    echelle: echelle,
    themeMode: theme,
    horsLigne: horsLigne,
    surcharges: <Override>[
      portCandidaturesDirectionProvider.overrideWithValue(
        port ??
            FauxCandidaturesDirection(
              lignes: <LigneCandidature>[ligneTest(id: 'x1')],
            ),
      ),
      if (!sansPort)
        portEntretiensAFaireProvider.overrideWithValue(portPerso ?? faux),
      portAttentesRecrutementProvider.overrideWithValue(
        attentes ?? _Attentes(),
      ),
    ],
  );
  return faux;
}

void main() {
  group('decodage de la reponse du serveur', () {
    test('un exemple complet', () {
      final PageEntretiensAFaire p = PageEntretiensAFaire.depuisJson(
        _premierePage(),
      );
      expect(p.totaux.prets, 369);
      expect(p.totaux.femmes, 63);
      expect(p.totaux.candidatsUtiles, 20);
      expect(p.totaux.entretiensPlanifies, 0);
      expect(p.totaux.creneauxLibres, 0);
      expect(p.lignes, hasLength(10));
      expect(p.suivant, 'c10');
      expect(p.limite, 10);
      expect(p.vide, isFalse);
      final LigneEntretienAFaire l = p.lignes[1];
      expect(l.rang, 2);
      expect(l.nom, 'Candidate Numero2');
      expect(l.estUneFemme, isTrue);
      expect(l.personnesDebloquees, 5);
      expect(l.nbSegments, 3);
      expect(l.planification.peutPlanifier, isFalse);
      expect(l.principal!.cote, 'filles');
      expect(l.principal!.tranche, 'enfant_6_9');
      expect(l.principal!.langue, 'francais');
      expect(l.principal!.couverture, CouvertureHeures.nonDonnees);
      expect(l.principal!.personnes, 5);
    });

    test('le vide, ses raisons, le curseur perime et le nom latin', () {
      for (final (String, RaisonVideEntretiens) c
          in <(String, RaisonVideEntretiens)>[
            ('aucune_demande', RaisonVideEntretiens.aucuneDemande),
            ('aucun_candidat_pret', RaisonVideEntretiens.aucunCandidatPret),
            (
              'aucun_candidat_ne_couvre_la_demande',
              RaisonVideEntretiens.aucunCandidatNeCouvreLaDemande,
            ),
          ]) {
        final PageEntretiensAFaire p = PageEntretiensAFaire.depuisJson(
          _reponse(utiles: 0, vide: true, raisonVide: c.$1),
        );
        expect(p.vide, isTrue);
        expect(p.raisonVide, c.$2);
        expect(p.lignes, isEmpty);
      }
      expect(
        PageEntretiensAFaire.depuisJson(_reponse(erreur: 'curseur_perime'))
            .curseurPerime,
        isTrue,
      );
      final Map<String, dynamic> j = _ligne(1);
      (j['candidat'] as Map<String, dynamic>)['nomComplet'] = '';
      (j['candidat'] as Map<String, dynamic>)['nomLatin'] = 'Nom Latin';
      expect(LigneEntretienAFaire.depuisJson(j).nom, 'Nom Latin');
    });

    test('une couverture inconnue vaut « donnee absente »', () {
      expect(CouvertureHeures.depuis('toutes'), CouvertureHeures.toutes);
      expect(CouvertureHeures.depuis('une_partie'), CouvertureHeures.unePartie);
      expect(CouvertureHeures.depuis('aucune'), CouvertureHeures.aucune);
      expect(CouvertureHeures.depuis('zzz'), CouvertureHeures.nonDonnees);
    });
  });

  group('les mots', () {
    test('un segment se dit en mots, la langue par son nom', () {
      expect(
        phraseSegment(
          SegmentDebloque.depuisJson(
            _segment(langue: 'francais', tranche: 'enfant_6_9'),
          ),
        ),
        'Filles de 6 à 9 ans, en français',
      );
      expect(
        phraseSegment(
          SegmentDebloque.depuisJson(
            _segment(
              cote: 'femmes',
              tranche: 'adulte_18_plus',
              langue: 'english',
            ),
          ),
        ),
        'Femmes de 18 ans et plus, en anglais',
      );
    });

    test("l'arabe est une langue de cours du candidat (GUIDE-PRIME)", () {
      final LigneEntretienAFaire l = LigneEntretienAFaire.depuisJson(
        _ligne(1, langues: <String>['ar', 'francais']),
      );
      expect(languesDe(l), '${nomLangueEntretien('ar')}, français');
      expect(nomLangueEntretien('ar'), isNotEmpty);
      expect(nomLangueEntretien('ar'), isNot('ar'));
    });
  });

  group('le contenu', () {
    testWidgets('le fait qui bloque, la phrase de tri, dix lignes, un geste', (
      tester,
    ) async {
      await _monter(tester);
      final e = t.admin.candidatures.entretiensPremier;
      expect(find.text(e.bandeauTitre), findsOneWidget);
      expect(find.textContaining(e.rangement.substring(0, 30)), findsOneWidget);
      expect(
        find.text(
          e.resume(
            candidats: e.candidats(n: 369),
            femmes: e.femmes(n: 63),
            planifies: e.planifies(n: 0),
            creneaux: e.creneaux(n: 0),
          ),
        ),
        findsOneWidget,
      );
      for (int i = 1; i <= 10; i++) {
        expect(find.text('Candidate Numero$i'), findsOneWidget);
      }
      // Un seul geste par ligne, et il manque la ou le serveur ne l'ouvre pas.
      expect(
        find.byKey(SectionEntretiensPremier.clePlanifier('c1')),
        findsOneWidget,
      );
      expect(
        find.byKey(SectionEntretiensPremier.clePlanifier('c2')),
        findsNothing,
      );
      expect(find.text(e.nonPlanifiable), findsOneWidget);
      expect(find.text('Filles de 6 à 9 ans, en français'), findsNWidgets(10));
      // Le pied : « 1-10 sur 20 » et « Voir les 369 ».
      expect(
        find.text(t.commun.listes.tranche(debut: 1, fin: 10, total: 20)),
        findsOneWidget,
      );
      expect(
        find.text(e.voirTous(n: 369)),
        findsOneWidget,
        reason: 'le nombre de la liste complete vient des attentes',
      );
      expect(find.byKey(SectionEntretiensPremier.clePlus), findsOneWidget);
      // 369 prets, 20 rangés : les autres sont dits, pas cachés.
      expect(find.text(e.horsListe(n: 349)), findsOneWidget);
    });

    testWidgets('sans bandeau quand un entretien est planifie', (tester) async {
      await _monter(
        tester,
        rendre: (String? _) async => _reponse(
          lignes: <Map<String, dynamic>>[_ligne(1)],
          planifies: 2,
          creneaux: 3,
          prets: 20,
          utiles: 1,
        ),
      );
      expect(
        find.text(t.admin.candidatures.entretiensPremier.bandeauTitre),
        findsNothing,
      );
      expect(find.byKey(SectionEntretiensPremier.clePlus), findsNothing);
    });

    testWidgets(
      'zero candidate : le serveur borne la lecture, l\'ecran le dit',
      (tester) async {
        final e = t.admin.candidatures.entretiensPremier;
        await _monter(
          tester,
          rendre: (String? _) async => _reponse(
            lignes: <Map<String, dynamic>>[_ligne(1, genre: 'male')],
            femmes: 0,
            prets: 20,
            utiles: 1,
          ),
        );
        expect(find.text(e.sansCandidate), findsOneWidget);
        expect(find.text(e.aucuneCandidate), findsNothing);
      },
    );

    testWidgets(
      'zero candidate pour le super-administrateur : le dit autrement',
      (tester) async {
        final e = t.admin.candidatures.entretiensPremier;
        await _monter(
          tester,
          port: FauxCandidaturesDirection(
            lignes: <LigneCandidature>[ligneTest(id: 'x1')],
            capacitesRendues: const CapacitesCandidatures(
              peutLire: true,
              genreLecteurConnu: true,
              peutLireHorsGenre: true,
            ),
          ),
          rendre: (String? _) async => _reponse(
            lignes: <Map<String, dynamic>>[_ligne(1, genre: 'male')],
            femmes: 0,
            prets: 20,
            utiles: 1,
          ),
        );
        expect(find.text(e.aucuneCandidate), findsOneWidget);
        expect(find.text(e.sansCandidate), findsNothing);
      },
    );
  });

  group('les etats', () {
    testWidgets('chargement : le squelette, puis le contenu', (tester) async {
      final Completer<Map<String, dynamic>> attente =
          Completer<Map<String, dynamic>>();
      await _monter(tester, rendre: (String? _) => attente.future);
      expect(find.text('Candidate Numero1'), findsNothing);
      attente.complete(_premierePage());
      await laisser(tester);
      expect(find.text('Candidate Numero1'), findsOneWidget);
    });

    for (final (String, RaisonVideEntretiens, String Function()) c
        in <(String, RaisonVideEntretiens, String Function())>[
          (
            'aucune_demande',
            RaisonVideEntretiens.aucuneDemande,
            () => t.admin.candidatures.entretiensPremier.videAucuneDemande,
          ),
          (
            'aucun_candidat_pret',
            RaisonVideEntretiens.aucunCandidatPret,
            () => t.admin.candidatures.entretiensPremier.videAucunPret,
          ),
          (
            'aucun_candidat_ne_couvre_la_demande',
            RaisonVideEntretiens.aucunCandidatNeCouvreLaDemande,
            () => t.admin.candidatures.entretiensPremier.videNeCouvrePas,
          ),
        ]) {
      testWidgets('vide : une phrase vraie pour ${c.$1}', (tester) async {
        await _monter(
          tester,
          rendre: (String? _) async =>
              _reponse(utiles: 0, vide: true, raisonVide: c.$1, planifies: 1),
        );
        expect(find.text(c.$3()), findsOneWidget);
        expect(_cle('entretiens-premier-vide'), findsOneWidget);
        // La liste complete reste a un geste.
        expect(find.byKey(SectionEntretiensPremier.cleTous), findsOneWidget);
      });
    }

    testWidgets('erreur : ce qui manque, la cause, quoi faire', (tester) async {
      int appels = 0;
      await _monter(
        tester,
        rendre: (String? _) async {
          appels++;
          if (appels <= 3) throw StateError('panne');
          return _premierePage();
        },
      );
      final e = t.admin.candidatures.entretiensPremier;
      expect(find.text(e.erreurTitre), findsOneWidget);
      expect(find.text(e.erreurPhrase), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsWidgets);
    });

    testWidgets('acces refuse : la phrase du serveur, aucun bouton', (
      tester,
    ) async {
      await _monter(
        tester,
        rendre: (String? _) async =>
            throw const PermissionInsuffisante('entretiens_a_faire'),
      );
      expect(find.text(t.admin.candidatures.accesRefuse), findsOneWidget);
    });

    testWidgets(
      'un droit retire apres une premiere lecture remplace la liste ; '
      'une panne la garde',
      (tester) async {
        Object? erreur;
        await _monter(
          tester,
          rendre: (String? _) async {
            final Object? e = erreur;
            // ignore: only_throw_errors
            if (e != null) throw e;
            return _premierePage();
          },
        );
        final ProviderContainer conteneur = ProviderScope.containerOf(
          tester.element(find.byKey(CandidaturesPage.clePage)),
        );
        expect(find.text('Candidate Numero1'), findsWidgets);

        erreur = TimeoutException('reseau');
        conteneur.invalidate(premierePageEntretiensProvider);
        await laisser(tester);
        expect(find.text('Candidate Numero1'), findsWidgets);

        erreur = const GenreLecteurInconnu();
        conteneur.invalidate(premierePageEntretiensProvider);
        await laisser(tester);
        expect(_cle('entretiens-premier-genre-inconnu'), findsOneWidget);
        expect(find.text('Candidate Numero1'), findsNothing);
      },
    );

    testWidgets('les nombres des files refuses apres une premiere lecture : le '
        'lien n\'en dit plus ; une panne le garde', (tester) async {
      final _Attentes attentes = _Attentes();
      await _monter(tester, attentes: attentes);
      final e = t.admin.candidatures.entretiensPremier;
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byKey(CandidaturesPage.clePage)),
      );
      expect(find.text(e.voirTous(n: 369)), findsOneWidget);

      attentes.erreur = TimeoutException('reseau');
      conteneur.invalidate(attentesRecrutementProvider);
      await laisser(tester);
      expect(find.text(e.voirTous(n: 369)), findsOneWidget);

      attentes.erreur = const GenreLecteurInconnu();
      conteneur.invalidate(attentesRecrutementProvider);
      await laisser(tester);
      expect(find.text(e.voirTous(n: 369)), findsNothing);
      expect(find.text(e.voirTousSansNombre), findsOneWidget);
    });

    testWidgets('capacite indisponible : ni echec ni vide', (tester) async {
      await _monter(
        tester,
        rendre: (String? _) async =>
            throw const CapaciteIndisponible(dependanceEntretiensAFaire),
      );
      expect(find.text(t.commun.etats.branchementServeur), findsOneWidget);
    });

    testWidgets('hors ligne : le bloc sans donnees, avec son action', (
      tester,
    ) async {
      await _monter(
        tester,
        horsLigne: true,
        rendre: (String? _) async => throw StateError('hors ligne'),
      );
      expect(
        find.text(t.admin.candidatures.entretiensPremier.sansDonnees),
        findsOneWidget,
      );
    });
  });

  group('la pagination', () {
    testWidgets('« Voir plus » ajoute la suite avec le curseur du serveur', (
      tester,
    ) async {
      final _FauxEntretiens faux = await _monter(
        tester,
        rendre: (String? curseur) async => curseur == null
            ? _premierePage()
            : _reponse(
                lignes: <Map<String, dynamic>>[
                  for (int i = 11; i <= 12; i++)
                    _ligne(i, nom: 'Candidate Numero$i'),
                ],
              ),
      );
      expect(find.text('Candidate Numero11'), findsNothing);
      await tester.ensureVisible(find.byKey(SectionEntretiensPremier.clePlus));
      await tester.tap(find.byKey(SectionEntretiensPremier.clePlus));
      await laisser(tester);
      expect(faux.curseurs, <String?>[null, 'c10']);
      expect(find.text('Candidate Numero10'), findsOneWidget);
      expect(find.text('Candidate Numero11'), findsOneWidget);
      expect(find.text('Candidate Numero12'), findsOneWidget);
      // Plus de suite : plus de « Voir plus ».
      expect(find.byKey(SectionEntretiensPremier.clePlus), findsNothing);
      expect(
        find.text(t.commun.listes.tranche(debut: 1, fin: 12, total: 20)),
        findsOneWidget,
      );
    });

    testWidgets('curseur perime : on reprend au debut, avec une phrase', (
      tester,
    ) async {
      bool perime = true;
      final _FauxEntretiens faux = await _monter(
        tester,
        rendre: (String? curseur) async {
          if (curseur != null && perime) {
            perime = false;
            return _reponse(erreur: 'curseur_perime');
          }
          return _premierePage();
        },
      );
      await tester.ensureVisible(find.byKey(SectionEntretiensPremier.clePlus));
      await tester.tap(find.byKey(SectionEntretiensPremier.clePlus));
      await laisser(tester);
      expect(
        find.text(t.admin.candidatures.entretiensPremier.curseurPerime),
        findsOneWidget,
      );
      expect(faux.curseurs.first, isNull);
      expect(find.text('Candidate Numero1'), findsOneWidget);
    });

    testWidgets('echec de « Voir plus » : la phrase dit quoi faire', (
      tester,
    ) async {
      await _monter(
        tester,
        rendre: (String? curseur) async =>
            curseur == null ? _premierePage() : throw StateError('coupure'),
      );
      await tester.ensureVisible(find.byKey(SectionEntretiensPremier.clePlus));
      await tester.tap(find.byKey(SectionEntretiensPremier.clePlus));
      await laisser(tester);
      expect(
        find.text(t.admin.candidatures.entretiensPremier.plusEchec),
        findsOneWidget,
      );
      // Les dix premieres lignes restent, et « Voir plus » reste possible.
      expect(find.text('Candidate Numero1'), findsOneWidget);
      expect(find.byKey(SectionEntretiensPremier.clePlus), findsOneWidget);
    });
  });

  group('le chemin et les gestes', () {
    testWidgets('le menu « File » ouvre la vue et ecrit vue=entretiens', (
      tester,
    ) async {
      await _monter(tester, depart: '/admin/personnes/candidatures');
      expect(find.byKey(SectionEntretiensPremier.cle), findsNothing);
      await tester.tap(_cle('candidatures-file-menu'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(t.admin.candidatures.entretiensPremier.menu).last,
      );
      await laisser(tester);
      expect(find.byKey(SectionEntretiensPremier.cle), findsOneWidget);
      final Uri adresse = GoRouter.of(
        tester.element(find.byType(CandidaturesPage)),
      ).routerDelegate.currentConfiguration.uri;
      expect(adresse.queryParameters['vue'], 'entretiens');
    });

    testWidgets('« Voir les 369 » ouvre la liste complete, filtree', (
      tester,
    ) async {
      await _monter(tester);
      await tester.ensureVisible(find.byKey(SectionEntretiensPremier.cleTous));
      await tester.tap(find.byKey(SectionEntretiensPremier.cleTous));
      await laisser(tester);
      expect(find.byKey(SectionEntretiensPremier.cle), findsNothing);
      final Uri adresse = GoRouter.of(
        tester.element(find.byType(CandidaturesPage)),
      ).routerDelegate.currentConfiguration.uri;
      expect(adresse.queryParameters.containsKey('vue'), isFalse);
      expect(adresse.queryParameters['etat'], 'entretienAPlanifier');
    });

    testWidgets(
      "« Planifier l'entretien » lit le dossier et ouvre la planification existante",
      (tester) async {
        await _monter(
          tester,
          port: FauxCandidaturesDirection(
            lignes: <LigneCandidature>[ligneTest(id: 'x1')],
            capacitesRendues: const CapacitesCandidatures(
              peutLire: true,
              genreLecteurConnu: true,
              peutDecider: true,
              peutChoisirParticipants: true,
              gestes: <String, bool>{'planifierEntretien': true},
            ),
            details: <DetailCandidature>[
              detailTest(
                id: 'c1',
                reference: 'CAND-000001',
                etape: EtapeCandidature.verifications,
                etat: EtatCandidature.entretienAPlanifier,
              ),
            ],
          ),
        );
        await tester.ensureVisible(
          find.byKey(SectionEntretiensPremier.clePlanifier('c1')),
        );
        await tester.tap(
          find.byKey(SectionEntretiensPremier.clePlanifier('c1')),
        );
        await laisser(tester, fois: 20);
        expect(find.byType(FeuillePlanifierEntretien), findsOneWidget);
      },
    );

    testWidgets(
      "le dossier a change : le geste n'est plus permis, rien ne s'ouvre",
      (tester) async {
        await _monter(
          tester,
          port: FauxCandidaturesDirection(
            lignes: <LigneCandidature>[ligneTest(id: 'x1')],
            capacitesRendues: const CapacitesCandidatures(
              peutLire: true,
              genreLecteurConnu: true,
              peutDecider: true,
              peutChoisirParticipants: true,
              gestes: <String, bool>{'planifierEntretien': true},
            ),
            details: <DetailCandidature>[
              detailTest(
                id: 'c1',
                reference: 'CAND-000001',
                etape: EtapeCandidature.verifications,
                etat: EtatCandidature.entretienPlanifie,
              ),
            ],
          ),
        );
        await tester.ensureVisible(
          find.byKey(SectionEntretiensPremier.clePlanifier('c1')),
        );
        await tester.tap(
          find.byKey(SectionEntretiensPremier.clePlanifier('c1')),
        );
        await laisser(tester, fois: 20);
        expect(find.byType(FeuillePlanifierEntretien), findsNothing);
        expect(
          find.text(t.admin.candidatures.liste.titreGesteNonFait),
          findsOneWidget,
        );
      },
    );
  });

  group('le rendu : 390 et 1440, texte x1 et x2, clair et sombre', () {
    for (final double largeur in <double>[390, 1440]) {
      for (final double echelle in <double>[1, 2]) {
        for (final ThemeMode theme in <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          testWidgets('$largeur px, texte x$echelle, ${theme.name}', (
            tester,
          ) async {
            await _monter(
              tester,
              largeur: largeur,
              hauteur: largeur > 600 ? 2000 : 6000,
              echelle: echelle,
              theme: theme,
            );
            expect(find.text('Candidate Numero1'), findsOneWidget);
            // K-56 : aucun bouton plein, « Planifier l'entretien » est secondaire.
            verifierUnSeulBoutonPlein(tester);
            // K-55 : jamais deux cartes collees.
            verifierAucuneCarteCollee(
              tester,
              estCarte: (Widget w) => w is AppCard,
            );
            expect(tester.takeException(), isNull);
            if (largeur > 600 && echelle == 1) {
              // Au bureau, une table : jamais une carte de telephone etiree.
              expect(find.byType(AppCard), findsNothing);
            }
          });
        }
      }
    }
  });
}
