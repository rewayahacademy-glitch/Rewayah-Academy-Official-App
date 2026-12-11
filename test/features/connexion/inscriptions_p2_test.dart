// INSCRIPTIONS-P2 (R-03, R-04 ; ordre du directeur du 11/12/2026) :
// - `/connexion` et la recuperation d'acces gardent l'etat « envoye » une heure
//   (onglet recharge dans le navigateur d'une application) ;
// - la recuperation d'acces propose le champ du code a 6 chiffres, et dans le
//   navigateur d'une application ne parle plus que du code ;
// - la carte « Choisir un creneau » reste bornee sur ordinateur, et un adulte
//   qui s'inscrit lui-meme n'y lit pas son prenom a la troisieme personne.
//
//   CAPTURE_DIR=docs/current/captures/E2E/INSCRIPTIONS-P2 \
//     flutter test --no-pub test/features/connexion/inscriptions_p2_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/auth/navigateur_integre.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart'
    show demoAuthActiveProvider;
import 'package:rewayah_academy/features/accueil_famille/carte_choisir_classe.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/recuperation_page.dart';
import 'package:rewayah_academy/features/connexion/saisie_code_courriel.dart';
import 'package:rewayah_academy/features/inscription/brouillon_persistant.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/envoi_garde.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';

import '../../capture/outil_capture.dart'
    show
        capturer,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        sautSansCapture,
        stabiliser;
import '../../support/harnais.dart';

const String _adresse = 'personne@exemple.test';

List<Override> _surcharges({
  required bool integre,
  required bool persistance,
  FauxServiceAuth? auth,
}) => <Override>[
  serviceAuthProvider.overrideWithValue(auth ?? FauxServiceAuth()),
  demoAuthActiveProvider.overrideWithValue(false),
  environnementConnexionProvider.overrideWithValue('production'),
  navigateurIntegreProvider.overrideWithValue(integre),
  persistanceBrouillonProvider.overrideWithValue(persistance),
];

Future<void> _monter(
  WidgetTester tester,
  Widget page, {
  required bool integre,
  required bool persistance,
  Size taille = const Size(412, 915),
  FauxServiceAuth? auth,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(oublierTousLesEnvois);
  await tester.pumpWidget(
    hote(
      page,
      surcharges: _surcharges(
        integre: integre,
        persistance: persistance,
        auth: auth,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Future<void> _envoyerConnexion(
  WidgetTester tester, {
  bool integre = false,
}) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('connexion-courriel')),
    _adresse,
  );
  await tester.pump();
  await _taper(
    tester,
    find.text(
      integre ? t.connexion.integre.recevoirCode : t.connexion.envoyerLien,
    ),
  );
}

Future<void> _envoyerRecuperation(WidgetTester tester, String libelle) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('recuperation-courriel')),
    _adresse,
  );
  await tester.pump();
  await _taper(tester, find.text(libelle));
}

ParcoursApprenant _parcours() => const ParcoursApprenant(
  eleveId: 'eleve-1',
  prenom: 'Mamadou',
  diagnostic: StatutDiagnostic.aPlanifier,
  cohorteCode: 'adulte_18_plus',
  langueCode: 'poular',
  fuseauFoyer: 'Europe/Paris',
);

Widget _carte({required bool soi}) =>
    CarteChoisirClasse(apprenant: _parcours(), soi: soi);

List<Override> _surchargesCarte() => <Override>[
  suivisAttenteProvider.overrideWith(
    (Ref _) => Stream<List<SuiviAttente>>.value(const <SuiviAttente>[]),
  ),
];

void main() {
  group('R-03 /connexion garde l\'envoi', () {
    testWidgets(
      'onglet recharge : l etat envoye et le champ du code reviennent',
      (WidgetTester tester) async {
        await _monter(
          tester,
          const ConnexionPage(),
          integre: true,
          persistance: true,
        );
        await _envoyerConnexion(tester, integre: true);
        expect(envoiQuestionnaireRetenu(clef: clefEnvoiConnexion), _adresse);
        // Onglet ferme puis rouvert : nouvel arbre, seule la memoire reste.
        await tester.pumpWidget(const SizedBox.shrink());
        await _monter(
          tester,
          const ConnexionPage(),
          integre: true,
          persistance: true,
        );
        expect(find.byKey(SaisieCodeCourriel.cleChamp), findsOneWidget);
        expect(find.text(t.connexion.integre.codeEnvoye), findsOneWidget);
        // « Changer d'adresse » oublie l'envoi.
        await _taper(tester, find.text(t.connexion.changerAdresse));
        expect(envoiQuestionnaireRetenu(clef: clefEnvoiConnexion), isNull);
        expect(find.byKey(SaisieCodeCourriel.cleChamp), findsNothing);
      },
    );

    testWidgets('sans persistance : rien n est garde', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const ConnexionPage(),
        integre: false,
        persistance: false,
      );
      await _envoyerConnexion(tester);
      expect(envoiQuestionnaireRetenu(clef: clefEnvoiConnexion), isNull);
    });

    testWidgets('un envoi de plus d une heure est oublie', (
      WidgetTester tester,
    ) async {
      retenirEnvoiQuestionnaire(
        _adresse,
        clef: clefEnvoiConnexion,
        maintenant: DateTime.now().subtract(const Duration(minutes: 61)),
      );
      await _monter(
        tester,
        const ConnexionPage(),
        integre: true,
        persistance: true,
      );
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsNothing);
      expect(envoiQuestionnaireRetenu(clef: clefEnvoiConnexion), isNull);
    });

    testWidgets('le code accepte oublie l envoi', (WidgetTester tester) async {
      final FauxServiceAuth auth = FauxServiceAuth();
      await _monter(
        tester,
        const ConnexionPage(),
        integre: true,
        persistance: true,
        auth: auth,
      );
      await _envoyerConnexion(tester, integre: true);
      await tester.enterText(find.byKey(SaisieCodeCourriel.cleChamp), '123456');
      await tester.ensureVisible(find.byKey(SaisieCodeCourriel.cleBouton));
      await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
      await tester.pump(const Duration(milliseconds: 200));
      expect(auth.codesVerifies.single.code, '123456');
      expect(envoiQuestionnaireRetenu(clef: clefEnvoiConnexion), isNull);
    });
  });

  group('R-03 recuperation d acces : champ du code', () {
    testWidgets('apres l envoi, le champ du code est la, avec le lien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const RecuperationPage(),
        integre: false,
        persistance: true,
      );
      await _envoyerRecuperation(tester, t.connexion.recuperation.envoyer);
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsOneWidget);
      expect(find.text(t.connexion.code.titre), findsOneWidget);
      expect(
        find.text(t.connexion.recuperation.envoye(courriel: _adresse)),
        findsOneWidget,
      );
    });

    testWidgets('navigateur d une application : il ne parle que du code', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const RecuperationPage(),
        integre: true,
        persistance: true,
      );
      expect(find.text(t.connexion.recuperation.introCode), findsOneWidget);
      expect(find.text(t.connexion.recuperation.intro), findsNothing);
      await _envoyerRecuperation(tester, t.connexion.integre.recevoirCode);
      expect(find.text(t.connexion.integre.codeEnvoye), findsOneWidget);
      expect(
        find.text(t.connexion.integre.envoyeDetail(courriel: _adresse)),
        findsOneWidget,
      );
      expect(find.text(t.connexion.code.titreSeul), findsOneWidget);
    });

    testWidgets('onglet recharge : l envoi revient, sauf lien en echec', (
      WidgetTester tester,
    ) async {
      retenirEnvoiQuestionnaire(_adresse, clef: clefEnvoiConnexion);
      await _monter(
        tester,
        const RecuperationPage(),
        integre: true,
        persistance: true,
      );
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      // Arrivee par un lien expire : la personne doit en demander un autre.
      await _monter(
        tester,
        const RecuperationPage(motif: MotifRecuperation.expire),
        integre: true,
        persistance: true,
      );
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('recuperation-courriel')),
        findsOneWidget,
      );
    });
  });

  group('R-04 carte « Choisir un creneau »', () {
    testWidgets('un adulte pour lui-meme : deuxieme personne, sans prenom', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(Scaffold(body: _carte(soi: true)), surcharges: _surchargesCarte()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mamadou'), findsNothing);
      expect(
        find.text(t.parcours.etatHoraireAChoisirDetailSoi),
        findsOneWidget,
      );
      expect(find.textContaining('Mamadou', findRichText: true), findsNothing);
    });

    testWidgets('un enfant : le prenom reste, a la troisieme personne', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          Scaffold(body: _carte(soi: false)),
          surcharges: _surchargesCarte(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mamadou'), findsOneWidget);
      expect(
        find.text(t.parcours.etatHoraireAChoisirDetail(prenom: 'Mamadou')),
        findsOneWidget,
      );
    });

    for (final Size taille in const <Size>[Size(1280, 800), Size(1440, 900)]) {
      testWidgets('sur ordinateur ${taille.width.toInt()} : carte bornee', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hote(
            Scaffold(body: _carte(soi: false)),
            surcharges: _surchargesCarte(),
          ),
        );
        await tester.pumpAndSettle();
        final double largeur = tester
            .getSize(find.byKey(const ValueKey<String>('carte-choisir-classe')))
            .width;
        expect(largeur, lessThanOrEqualTo(CarteChoisirClasse.largeurMax));
        expect(largeur, greaterThan(300));
      });
    }
  });

  group('R-04 phrases du parcours a la deuxieme personne', () {
    test('un refus parle a la personne quand l eleve, c est elle', () {
      final String soi = phraseRefus(
        RefusChoixVitrine.eleveNonOfficiel,
        'Mamadou',
        soi: true,
      );
      expect(soi, t.vitrine.prerequis.nonAccepteSoi);
      expect(soi, isNot(contains('Mamadou')));
      expect(
        phraseRefus(RefusChoixVitrine.dejaEnClasse, 'Mamadou', soi: true),
        t.vitrine.prerequis.dejaClasseSoi,
      );
      expect(
        phraseRefus(RefusChoixVitrine.photoManquante, 'Mamadou', soi: true),
        t.vitrine.prerequis.photoSoi,
      );
      expect(
        phraseRefus(RefusChoixVitrine.eleveNonOfficiel, 'Mamadou'),
        t.vitrine.prerequis.nonAccepte(prenom: 'Mamadou'),
      );
    });

    test('un prerequis bloquant, de meme', () {
      expect(
        phrasePrerequisBloquant(
          PrerequisVitrine.pasEncoreAccepte,
          'Mamadou',
          soi: true,
        ),
        t.vitrine.prerequis.nonAccepteSoi,
      );
      expect(
        phrasePrerequisBloquant(PrerequisVitrine.dejaEnClasse, 'Mamadou'),
        t.vitrine.prerequis.dejaClasse(prenom: 'Mamadou'),
      );
    });
  });

  // R3 : captures, sautees sans CAPTURE_DIR.
  group('Captures INSCRIPTIONS-P2', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final int l = taille.width.toInt();
      testWidgets('recuperation, lien envoye, champ du code $l', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        retenirEnvoiQuestionnaire(_adresse, clef: clefEnvoiConnexion);
        addTearDown(oublierTousLesEnvois);
        await tester.pumpWidget(
          hoteCapture(
            const RecuperationPage(),
            surcharges: _surcharges(integre: false, persistance: true),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'recuperation_code_${l}_clair');
      });
      testWidgets('recuperation, navigateur d une application $l', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        retenirEnvoiQuestionnaire(_adresse, clef: clefEnvoiConnexion);
        addTearDown(oublierTousLesEnvois);
        await tester.pumpWidget(
          hoteCapture(
            const RecuperationPage(),
            surcharges: _surcharges(integre: true, persistance: true),
          ),
        );
        await stabiliser(tester);
        await capturer(
          tester,
          'recuperation_navigateur_application_${l}_clair',
        );
      });
      testWidgets('connexion rechargee apres l envoi $l', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        retenirEnvoiQuestionnaire(_adresse, clef: clefEnvoiConnexion);
        addTearDown(oublierTousLesEnvois);
        await tester.pumpWidget(
          hoteCapture(
            const ConnexionPage(),
            surcharges: _surcharges(integre: true, persistance: true),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'connexion_rechargee_${l}_clair');
      });
      testWidgets('carte choisir un creneau, adulte, $l', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[_carte(soi: true)],
              ),
            ),
            surcharges: _surchargesCarte(),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'carte_choisir_creneau_adulte_${l}_clair');
      });
      testWidgets('carte choisir un creneau, enfant, $l', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[_carte(soi: false)],
              ),
            ),
            surcharges: _surchargesCarte(),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'carte_choisir_creneau_enfant_${l}_clair');
      });
    }
  });
}
