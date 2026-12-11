// INSCRIPTION-MESURE : la section « Ou s'arretent les inscriptions ».

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_chiffres_academie.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/mesure/entonnoir_lecture.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/admin_chiffres/chiffres_academie_page.dart';
import 'package:rewayah_academy/features/admin_chiffres/section_entonnoir.dart';

import '../../capture/outil_capture.dart'
    show
        capturer,
        chargerPolicesDuDepot,
        hoteCapture,
        masquerRubanDebug,
        sautSansCapture,
        stabiliser;
import '../../support/harnais.dart';

EtapeLue _e(
  String etape,
  GroupeEntonnoir g,
  int v7,
  int v30, {
  int integre = 0,
  int comptes = 0,
}) => EtapeLue(
  etape: etape,
  groupe: g,
  visites7j: v7,
  visites30j: v30,
  integre30j: integre,
  comptes30j: comptes,
);

class _Port implements PortEntonnoirInscription {
  _Port(this.reponse);

  final Object reponse;
  int lectures = 0;

  @override
  Future<EntonnoirInscription> lire() async {
    lectures++;
    if (reponse is EntonnoirInscription) return reponse as EntonnoirInscription;
    // ignore: only_throw_errors, le test rejoue l'echec tel quel.
    throw reponse;
  }
}

Future<void> _monter(WidgetTester tester, PortEntonnoirInscription? port) async {
  tester.view.physicalSize = const Size(1440, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const SingleChildScrollView(child: SectionEntonnoir()),
      surcharges: [portEntonnoirInscriptionProvider.overrideWithValue(port)],
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('sans port : rien n\'est rendu', (WidgetTester tester) async {
    await _monter(tester, null);
    expect(find.byKey(const ValueKey<String>('chiffres-entonnoir')), findsNothing);
  });

  testWidgets('rien note : l\'etat vide, sans chiffre invente', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(
        EntonnoirInscription(<EtapeLue>[
          _e('accueil_vue', GroupeEntonnoir.entree, 0, 0),
        ]),
      ),
    );
    expect(find.byKey(const ValueKey<String>('entonnoir-vide')), findsOneWidget);
    expect(find.text(t.admin.chiffres.entonnoirVide), findsOneWidget);
  });

  testWidgets('les etapes, leurs nombres, la perte sur l\'etape d\'avant', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _Port(
        EntonnoirInscription(<EtapeLue>[
          _e('accueil_vue', GroupeEntonnoir.entree, 30, 100, integre: 40),
          _e('mode_courriel', GroupeEntonnoir.entree, 20, 60),
          _e('connexion_reussie', GroupeEntonnoir.entree, 10, 30, comptes: 30),
          _e('profil_cree', GroupeEntonnoir.suite, 5, 20, comptes: 20),
          _e('i_usage', GroupeEntonnoir.inscription, 9, 50),
          _e('i_identite', GroupeEntonnoir.inscription, 7, 35),
        ]),
      ),
    );
    expect(find.text(t.admin.chiffres.sectionEntonnoir), findsOneWidget);
    expect(find.text(t.admin.chiffres.entonnoirEtapes.accueilVue), findsOneWidget);
    expect(find.text(t.admin.chiffres.entonnoirEtapes.profilCree), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
    // Le groupe d'entree n'est pas une file : aucune perte comparee.
    expect(find.text(t.admin.chiffres.entonnoirPerdus(n: 40)), findsNothing);
    expect(find.text(t.admin.chiffres.entonnoirPerdus(n: 15)), findsOneWidget);
    expect(find.text(t.admin.chiffres.entonnoirIntegre(n: 40)), findsOneWidget);
    // Le groupe « suite » n'a qu'une etape : aucune perte affichee.
    expect(
      find.byKey(const ValueKey<String>('entonnoir-groupe-suite')),
      findsOneWidget,
    );
    // Un groupe sans etape n'est pas rendu.
    expect(
      find.byKey(const ValueKey<String>('entonnoir-groupe-questionnaire')),
      findsNothing,
    );
  });

  testWidgets('un echec de lecture se dit et propose de reessayer', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Port(StateError('serveur')));
    expect(find.text(t.admin.chiffres.entonnoirErreur), findsOneWidget);
  });

  test('chaque etape de la liste blanche a un libelle', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    for (final String e in <String>[
      'accueil_vue',
      'mode_courriel',
      'mode_google',
      'courriel_envoye',
      'code_saisi',
      'code_refuse',
      'connexion_reussie',
      'q_accueil',
      'q_recap',
      'i_usage',
      'i_recapitulatif',
      'profil_cree',
      'creneau_choisi',
    ]) {
      expect(libelleEtapeEntonnoir(e), isNot(e), reason: e);
    }
  });

  // Captures R3 (CAPTURE_DIR=docs/current/captures/E2E/INSCRIPTION-MESURE) :
  // la VRAIE page des chiffres avec sa section, sur des nombres d'exemple
  // (rien n'est lu en production). Sautees sans CAPTURE_DIR.
  group('captures R3', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    final EntonnoirInscription exemple = EntonnoirInscription(<EtapeLue>[
      _e('accueil_vue', GroupeEntonnoir.entree, 61, 214, integre: 96),
      _e('mode_courriel', GroupeEntonnoir.entree, 38, 131, integre: 70),
      _e('mode_google', GroupeEntonnoir.entree, 12, 44, integre: 9),
      _e('courriel_envoye', GroupeEntonnoir.entree, 36, 124, integre: 66),
      _e('code_saisi', GroupeEntonnoir.entree, 19, 71, integre: 12),
      _e('code_refuse', GroupeEntonnoir.entree, 4, 15, integre: 6),
      _e('connexion_reussie', GroupeEntonnoir.entree, 21, 83,
          integre: 14, comptes: 83),
      _e('q_accueil', GroupeEntonnoir.questionnaire, 44, 160, integre: 70),
      _e('q_garde', GroupeEntonnoir.questionnaire, 40, 148, integre: 65),
      _e('q_pour_qui', GroupeEntonnoir.questionnaire, 33, 121, integre: 52),
      _e('q_prenom', GroupeEntonnoir.questionnaire, 30, 109, integre: 47),
      _e('q_niveau', GroupeEntonnoir.questionnaire, 24, 90, integre: 33),
      _e('q_recap', GroupeEntonnoir.questionnaire, 18, 66, integre: 22),
      _e('i_usage', GroupeEntonnoir.inscription, 17, 61, comptes: 61),
      _e('i_identite', GroupeEntonnoir.inscription, 13, 48, comptes: 48),
      _e('i_telephone', GroupeEntonnoir.inscription, 12, 44, comptes: 44),
      _e('i_recapitulatif', GroupeEntonnoir.inscription, 11, 40, comptes: 40),
      _e('profil_cree', GroupeEntonnoir.suite, 9, 33, comptes: 33),
      _e('creneau_choisi', GroupeEntonnoir.suite, 5, 17, comptes: 17),
    ]);
    final ChiffresAcademie chiffres = ChiffresAcademie(
      genereLe: DateTime(2026, 12, 11, 15, 30),
      memoriseLe: DateTime(2026, 12, 11, 15, 24),
      candidatsRecus: 608,
      candidatsAujourdhui: 8,
      candidatsSeptJours: 125,
      candidatsSeptPleins: 125,
      candidatsSeptPleinsAvant: 483,
      candidatsParJour: const <int>[239, 191, 57, 19, 21, 8, 8],
      pays: 35,
      hommes: 493,
      femmes: 115,
      repondants: 512,
      coranEntier: 376,
      juzMin: 11959,
      ijaza: 253,
      riwayat: 20,
      langues: 18,
      enseignants: 4,
      eleves: 28,
      elevesEnClasse: 5,
      familles: 24,
      classes: 4,
      languesCours: 6,
      seancesTenues: 21,
      seancesMinutes: 1590,
      seancesSeptJours: 3,
      seancesSeptPleins: 3,
      seancesSeptPleinsAvant: 2,
    );

    for (final (String langue, AppLocale locale) in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      for (final (String nom, Size taille) in const <(String, Size)>[
        ('1440', Size(1440, 2600)),
        ('1280', Size(1280, 2600)),
        ('390', Size(390, 4200)),
      ]) {
        testWidgets('entonnoir $langue $nom', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          tester.view.physicalSize = taille;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            hoteCapture(
              const ChiffresAcademiePage(),
              surcharges: [
                portChiffresAcademieProvider.overrideWithValue(_PortChiffres(chiffres)),
                portEntonnoirInscriptionProvider.overrideWithValue(_Port(exemple)),
                horsLigneProvider.overrideWith((ref) => Stream<bool>.value(false)),
              ],
            ),
          );
          await stabiliser(tester);
          await capturer(tester, 'entonnoir_${langue}_$nom');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}

class _PortChiffres implements PortChiffresAcademie {
  _PortChiffres(this.chiffres);

  final ChiffresAcademie chiffres;

  @override
  Future<ChiffresAcademie> lire() async => chiffres;
}
