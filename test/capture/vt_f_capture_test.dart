// VT-F (R3) : « Choisir la classe », a comparer a la maquette `classes.html`
// (6. Vitrine, v2 du 29/11). Un PNG par cas de la maquette (accueil, recherche,
// resultats, choix, envoyes, place, disparu, j7, j14, aucune, photo, fille), a
// 1440 et 390, en francais et en arabe. Les cas « sorti » et « deux enfants »
// n'ont pas d'ecran : le serveur ne rend ni la classe fermee, et le choix de
// l'enfant vit a l'Accueil (voir la liste des ecarts de la PR).
//
// Donnees de test seulement (VitrineDemo : nombres d'enseignants et de langues
// de demonstration, non rendus par le serveur). Sans CAPTURE_DIR ces tests sont
// sautes (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/VT-F/app \
//     flutter test test/capture/vt_f_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';

import '../support/attente_donnees.dart';
import 'outil_capture.dart';

/// La demonstration, avec un prerequis.
class _PortPhoto extends VitrineDemo {
  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    final PageVitrine p = await super.lire(
      eleveId: eleveId,
      fuseau: fuseau,
      voeu: voeu,
      curseur: curseur,
    );
    return PageVitrine(
      sujet: SujetVitrine(
        prenom: p.sujet.prenom,
        typePublic: p.sujet.typePublic,
        fuseau: p.sujet.fuseau,
        modeVoeu: p.sujet.modeVoeu,
        voeu: p.sujet.voeu,
        prerequis: const <PrerequisVitrine>[PrerequisVitrine.photoManquante],
      ),
      cartes: p.cartes,
      suite: p.suite,
    );
  }
}

SuiviAttente _suivi({
  List<EtapeAttente>? etapes,
  String? classe,
  DateTime? premierCours,
  DelaiFormation? delai,
  DateTime? creneauChange,
}) => SuiviAttente(
  demandeId: 'd1',
  eleveId: 'e1',
  prenom: 'Bocar',
  fuseauIana: 'Europe/Paris',
  cas: CasAttente.chemin,
  etapes: etapes ?? etapesJusqua(0),
  creneau: CreneauDemande(
    occurrences: const <OccurrenceCreneau>[
      OccurrenceCreneau(jourIso: 2, heure: 17),
      OccurrenceCreneau(jourIso: 4, heure: 17),
      OccurrenceCreneau(jourIso: 6, heure: 17),
    ],
  ),
  classe: classe,
  premierCours: premierCours,
  delai: delai,
  creneauChangeLe: creneauChange,
);

/// Un cas de la maquette : le port, le suivi, et ce que l'on fait ensuite.
class _Cas {
  _Cas(this.nom, this.port, {this.suivi, this.etape = 'resultats'});

  final String nom;
  final PortVitrine port;
  final SuiviAttente? suivi;

  /// accueil, recherche, resultats, choix, ou rien (le suivi conduit l'ecran).
  final String etape;
}

List<_Cas> _cas() => <_Cas>[
  _Cas('accueil', VitrineDemo(), etape: 'accueil'),
  _Cas('recherche', VitrineDemo(), etape: 'recherche'),
  _Cas('resultats', VitrineDemo()),
  _Cas('choix', VitrineDemo(), etape: 'choix'),
  _Cas('envoyes', VitrineDemo(), suivi: _suivi(), etape: 'suivi'),
  _Cas(
    'place',
    VitrineDemo(),
    suivi: _suivi(
      etapes: etapesJusqua(4, tout: true),
      classe: 'Classe Al-Fajr',
      premierCours: DateTime(2026, 12, 2, 17),
    ),
    etape: 'suivi',
  ),
  _Cas(
    'disparu',
    VitrineDemo(),
    suivi: _suivi(creneauChange: DateTime(2026, 11, 29, 9)),
    etape: 'suivi',
  ),
  _Cas(
    'j7',
    VitrineDemo(),
    suivi: _suivi(delai: delaiDeTest(pointPasse: true)),
    etape: 'suivi',
  ),
  _Cas(
    'j14',
    VitrineDemo(),
    suivi: _suivi(delai: delaiDeTest(depasse: true)),
    etape: 'suivi',
  ),
  _Cas('aucune', VitrineDemo(sansCarte: true), etape: 'suivi'),
  _Cas('photo', _PortPhoto()),
  _Cas('fille', VitrineDemo(fille: true)),
];

void main() {
  group('Capture : VT-F, Choisir la classe', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.en);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final bool arabe in <bool>[false, true]) {
      for (final (int, double) v in <(int, double)>[
        (1440, 1500),
        (390, 2200),
      ]) {
        for (final _Cas cas in _cas()) {
          final String nom = '${cas.nom}_${v.$1}_${arabe ? 'ar' : 'fr'}';
          testWidgets(nom, (WidgetTester tester) async {
            if (arabe) LocaleSettings.setLocaleSync(AppLocale.ar);
            fixerVueCapture(tester, Size(v.$1.toDouble(), v.$2), 1);
            await tester.pumpWidget(
              hoteCapture(
                ChoisirClassePage(
                  eleveId: 'e1',
                  fuseau: 'Europe/Paris',
                  prenom: 'Bocar',
                  langue: 'poular',
                  tranche: '10 à 13 ans',
                  onRetour: () {},
                ),
                surcharges: <Override>[
                  portVitrineProvider.overrideWithValue(cas.port),
                  horsLigneProvider.overrideWith(
                    (Ref _) => Stream<bool>.value(false),
                  ),
                  suivisAttenteProvider.overrideWith(
                    (Ref _) => Stream<List<SuiviAttente>>.value(
                      cas.suivi == null
                          ? const <SuiviAttente>[]
                          : <SuiviAttente>[cas.suivi!],
                    ),
                  ),
                ],
              ),
            );
            await tester.pumpAndSettle();
            if (cas.etape == 'recherche' ||
                cas.etape == 'resultats' ||
                cas.etape == 'choix') {
              await tester.tap(find.text(t.vitrine.accueilAction));
            }
            if (cas.etape == 'recherche') {
              for (int i = 0; i < 18; i++) {
                await tester.pump(const Duration(milliseconds: 100));
              }
            } else if (cas.etape == 'resultats' || cas.etape == 'choix') {
              await tester.pumpAndSettle();
              if (cas.etape == 'choix') {
                await tester.tap(find.text(t.vitrine.choisirCourt).first);
                await tester.pumpAndSettle();
              }
            }
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      }
    }
  });
}
