// OF-E0 (29/11/2026), captures R3 : « Entretiens a faire en premier », a 390 et
// a 1280, un PNG par etat (chargement, contenu, vide par raison, erreur, hors
// ligne). Donnees de test seulement, prenoms clairement fictifs. Jamais sans
// `CAPTURE_DIR` (voir test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/OF-E0 \
//     flutter test test/features/admin_candidatures/captures_entretiens_premier_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/attentes_recrutement.dart';
import 'package:rewayah_academy/core/candidature/entretiens_a_faire.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_candidatures/candidatures_page.dart';

import '../../capture/outil_capture.dart';
import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../support/monter_recrutement.dart';

class _Attentes implements PortAttentesRecrutement {
  @override
  Future<AttentesRecrutement> lire() async => const AttentesRecrutement(
    parEtat: <EtatCandidature, Attente>{
      EtatCandidature.entretienAPlanifier: Attente(nombre: 369),
    },
  );
}

class _Faux implements PortEntretiensAFaire {
  _Faux(this._rendre);

  final Future<Map<String, dynamic>> Function() _rendre;

  @override
  Future<PageEntretiensAFaire> lire({
    int limite = limiteEntretiensAFaire,
    String? curseur,
  }) async => PageEntretiensAFaire.depuisJson(await _rendre());
}

const List<String> _noms = <String>[
  'Candidate Aya',
  'Candidate Lina',
  'Candidate Sara',
  'Candidate Maya',
  'Candidate Nora',
  'Candidat Omar',
  'Candidat Karim',
  'Candidat Samir',
  'Candidat Idris',
  'Candidat Walid',
];

Map<String, dynamic> _segment(
  String cote,
  String tranche,
  String langue,
  int attente,
  String couverture,
) => <String, dynamic>{
  'segment': '$cote:$tranche:$langue',
  'cote': cote,
  'tranche': tranche,
  'langue': langue,
  'enAttente': attente,
  'demandeLatente': 0,
  'recrutes': 0,
  'couvertureHeures': couverture,
};

Map<String, dynamic> _ligne(int rang) {
  final bool femme = rang <= 5;
  final Map<String, dynamic> principal = femme
      ? _segment('filles', 'enfant_6_9', 'francais', 6 - rang, 'non_donnees')
      : _segment(
          'garcons',
          'enfant_10_13',
          rang.isEven ? 'francais' : 'english',
          3,
          rang == 6 ? 'une_partie' : 'non_donnees',
        );
  return <String, dynamic>{
    'rang': rang,
    'candidat': <String, dynamic>{
      'id': 'c$rang',
      'reference': 'CAND-${rang.toString().padLeft(6, '0')}',
      'genre': femme ? 'female' : 'male',
      'nomComplet': _noms[rang - 1],
      'nomLatin': null,
    },
    'langues': rang.isEven
        ? <String>['francais']
        : <String>['francais', 'english'],
    'principal': principal,
    'debloque': <Map<String, dynamic>>[
      principal,
      if (femme)
        _segment('femmes', 'adulte_18_plus', 'francais', 2, 'non_donnees'),
    ],
    'nbSegments': femme ? 2 : 1,
    'personnesDebloquees': femme ? 8 - rang : 3,
    'ancienneteJours': 30 - rang,
    'planification': <String, dynamic>{
      'candidatureId': 'c$rang',
      'version': 3,
      'cote': femme ? 'female' : 'male',
      'langues': <String>['francais'],
      'creneauxOuverts': false,
      'peutPlanifier': true,
      'gestes': <String>['planifier_entretien', 'ouvrir_creneau_entretien'],
    },
  };
}

Map<String, dynamic> _contenu() => <String, dynamic>{
  'totaux': <String, dynamic>{
    'prets': 369,
    'femmes': 63,
    'hommes': 306,
    'candidatsUtiles': 41,
    'entretiensPlanifies': 0,
    'entretiensDejaPlanifies': 0,
    'creneauxLibres': 0,
    'elevesEnAttente': 11,
    'elevesPlacesDansLeurSecondeLangue': 0,
    'horsLangueDeCours': 0,
    'sansSegment': 0,
    'recrutes': 4,
    'recrutesAuPlafond': 0,
  },
  'lignes': <Map<String, dynamic>>[for (int i = 1; i <= 10; i++) _ligne(i)],
  'suivant': 'c10',
  'limite': 10,
  'vide': false,
  'raisonVide': null,
  'erreur': null,
};

Map<String, dynamic> _vide(String raison) => <String, dynamic>{
  ...(_contenu()),
  'totaux': <String, dynamic>{
    ...(_contenu()['totaux'] as Map<String, dynamic>),
    'candidatsUtiles': 0,
    'prets': raison == 'aucun_candidat_pret' ? 0 : 369,
  },
  'lignes': <Map<String, dynamic>>[],
  'suivant': null,
  'vide': true,
  'raisonVide': raison,
};

void main() {
  group('Capture : OF-E0', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    Future<void> monter(
      WidgetTester tester, {
      required double largeur,
      required double hauteur,
      required Future<Map<String, dynamic>> Function() rendre,
      bool horsLigne = false,
    }) => monterRecrutement(
      tester,
      chemin: '/admin/personnes/candidatures',
      depart: '/admin/personnes/candidatures?vue=entretiens',
      ecran: (GoRouterState etat) =>
          CandidaturesPage(requete: etat.uri.queryParameters),
      largeur: largeur,
      hauteur: hauteur,
      horsLigne: horsLigne,
      surcharges: <Override>[
        portCandidaturesDirectionProvider.overrideWithValue(
          FauxCandidaturesDirection(
            lignes: <LigneCandidature>[ligneTest(id: 'x1')],
          ),
        ),
        portEntretiensAFaireProvider.overrideWithValue(_Faux(rendre)),
        portAttentesRecrutementProvider.overrideWithValue(_Attentes()),
      ],
    );

    for (final (String nom, double largeur, double hauteur)
        in <(String, double, double)>[
          ('390', 390, 2400),
          ('1280', 1280, 1000),
        ]) {
      testWidgets('contenu $nom', (tester) async {
        await monter(
          tester,
          largeur: largeur,
          hauteur: hauteur,
          rendre: () async => _contenu(),
        );
        debugPrint('PNG ${await capturerVue(tester, 'contenu_$nom')}');
      });

      testWidgets('chargement $nom', (tester) async {
        final Completer<Map<String, dynamic>> jamais =
            Completer<Map<String, dynamic>>();
        await monter(
          tester,
          largeur: largeur,
          hauteur: 900,
          rendre: () => jamais.future,
        );
        await tester.pump(const Duration(seconds: 1));
        debugPrint('PNG ${await capturerVue(tester, 'chargement_$nom')}');
      });

      for (final String raison in <String>[
        'aucune_demande',
        'aucun_candidat_pret',
        'aucun_candidat_ne_couvre_la_demande',
      ]) {
        testWidgets('vide $raison $nom', (tester) async {
          await monter(
            tester,
            largeur: largeur,
            hauteur: 900,
            rendre: () async => _vide(raison),
          );
          debugPrint('PNG ${await capturerVue(tester, 'vide_${raison}_$nom')}');
        });
      }

      testWidgets('erreur $nom', (tester) async {
        await monter(
          tester,
          largeur: largeur,
          hauteur: 900,
          rendre: () async => throw StateError('panne'),
        );
        await tester.pump(const Duration(seconds: 6));
        debugPrint('PNG ${await capturerVue(tester, 'erreur_$nom')}');
      });

      testWidgets('hors ligne $nom', (tester) async {
        await monter(
          tester,
          largeur: largeur,
          hauteur: 900,
          horsLigne: true,
          rendre: () async => throw StateError('hors ligne'),
        );
        await tester.pump(const Duration(seconds: 6));
        debugPrint('PNG ${await capturerVue(tester, 'hors_ligne_$nom')}');
      });
    }
  });
}
