// Les pages qui portent « Exporter » (dossier eleve, dossier enseignant, carte
// et documents) et la feuille ouverte, a 390 et 1280. Donnees fictives. Saute
// sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/admin_personnes/fiche_eleve_direction_page.dart';
import 'package:rewayah_academy/features/carte_membre/carte_membre_page.dart';
import 'package:rewayah_academy/features/exporter/exporter.dart';

import '../features/admin_candidature/hote_candidature.dart';
import '../fixtures/candidature/faux_candidatures_direction.dart';
import '../support/carte_membre.dart';
import '../support/harnais.dart' show FauxServiceReseau, hote;
import 'outil_capture.dart';

class _Port implements PortFicheEleveDirection {
  _Port(this._fiche);

  final FicheEleveDirection _fiche;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async => _fiche;

  @override
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId) async =>
      ResultatDemandePaiement.demandee;

  @override
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  }) => throw UnimplementedError();
}

final FicheEleveDirection _enfant = FicheEleveDirection.depuisJson(
  <String, dynamic>{
    'identite': <String, dynamic>{
      'id': 'e1',
      'matricule': 'RA-26-4817',
      'prenom': 'Yasmine',
      'nom': 'Benali',
      'genre': 'female',
      'tranche': 'enfant',
      'langue_cours': 'francais',
      'langue_communication': 'fr',
      'etat_compte': 'active',
      'inscrit_le': '2026-11-10T09:00:00Z',
      'foyer_id': 'f1',
    },
    'tuteur': <String, dynamic>{
      'id': 't1',
      'matricule': 'RA-26-4001',
      'prenom': 'Amina',
      'nom': 'Benali',
      'courriel': 'amina@example.test',
      'telephone': '+33 6 00 00 00 00',
    },
    'admission': <String, dynamic>{
      'age': 9,
      'niveau': 'lecture_lente',
      'objectif': 'devenir_fluide',
      'langue': 'fr',
      'moments': <String>['soir'],
      'source': 'mosquee',
    },
    'classes': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'c1',
        'libelle': 'Classe des lettres',
        'fuseau': 'Asia/Riyadh',
        'depuis': '2026-11-12T09:00:00Z',
        'enseignant': <String, dynamic>{
          'id': 'p1',
          'prenom': 'Salma',
          'nom': 'Idrissi',
        },
        'creneaux': <Map<String, dynamic>>[
          <String, dynamic>{'jour': 3, 'heure': 20, 'duree': 45},
        ],
      },
    ],
    'presences': <String, dynamic>{
      'total': 3,
      'presents': 2,
      'retards': 1,
      'absents': 0,
      'excuses': 0,
      'dernieres': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 's1',
          'debut': '2026-11-18T17:00:00Z',
          'etat': 'presente',
        },
        <String, dynamic>{
          'id': 's2',
          'debut': '2026-11-11T17:00:00Z',
          'etat': 'en_retard',
        },
      ],
    },
    'progression': <String, dynamic>{
      'etape': 'Les bases',
      'ordre': 1,
      'depuis': '2026-11-12T09:00:00Z',
      'rythme': 'dans_les_temps',
    },
  },
)!;

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void _vue(WidgetTester tester, double largeur) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(largeur, largeur < 600 ? 844 : 800);
  addTearDown(tester.view.reset);
}

/// La page, puis la feuille « Exporter » ouverte.
Future<void> _deux(WidgetTester tester, String nom) async {
  await _laisser(tester);
  await capturerVue(tester, '$nom-page', finesse: 1);
  await tester.ensureVisible(find.byKey(BoutonExporter.cle));
  await tester.tap(find.byKey(BoutonExporter.cle));
  await _laisser(tester);
  await capturerVue(tester, '$nom-feuille', finesse: 1);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));

  group('PAPIERS boutons', skip: sautSansCapture, () {
    for (final double l in <double>[390, 1280]) {
      testWidgets('dossier eleve $l', (WidgetTester tester) async {
        _vue(tester, l);
        await tester.pumpWidget(
          hote(
            const FicheEleveDirectionPage(eleveId: 'e1'),
            surcharges: <Override>[
              portFicheEleveDirectionProvider.overrideWithValue(_Port(_enfant)),
              serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
            ],
          ),
        );
        await _deux(tester, 'dossier-eleve-${l.round()}');
      });

      testWidgets('dossier enseignant $l', (WidgetTester tester) async {
        await monterCandidature(
          tester,
          port: FauxCandidaturesDirection(
            details: <DetailCandidature>[
              detailTest(etape: EtapeCandidature.confirmee, etat: null),
            ],
          ),
          largeur: l,
          hauteur: l < 600 ? 844 : 800,
          ouvrirRubriques: false,
        );
        await _deux(tester, 'dossier-enseignant-${l.round()}');
      });

      testWidgets('carte et documents $l', (WidgetTester tester) async {
        _vue(tester, l);
        await tester.pumpWidget(
          hote(
            CarteMembrePage(onRetour: () {}),
            surcharges: surchargesCarteMembre(
              FauxPortCarteMembre(
                dossierExemple(
                  espaces: const <EspaceCarte>[EspaceCarte.tuteur],
                ),
              ),
            ),
          ),
        );
        await _deux(tester, 'documents-${l.round()}');
      });
    }
  });
}
