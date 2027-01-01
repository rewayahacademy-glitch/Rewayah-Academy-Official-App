// L'appareil d'un eleve par l'appareil photo (directeur, 31/12/2026) : le QR du
// tuteur ouvre la page du code, sur un appareil sans session comme sur un
// appareil ou un compte est deja ouvert. Sur le VRAI routeur, par des gestes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/adresse_appareil.dart';
import 'package:rewayah_academy/core/appairage/lecteur_qr.dart';
import 'package:rewayah_academy/core/appairage/profils_locaux.dart';
import 'package:rewayah_academy/core/appairage/service_enfant.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/deconnexion.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/connexion/ordre_entree.dart';
import 'package:rewayah_academy/features/eleve_connexion/saisie_code_page.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import 'faux_lecteur_qr.dart';

const String _reference = '0f6b1c9e-3a51-4b7e-9c55-1d2e3f4a5b6c';
final String _page = AdresseAppareil.chemin(_reference);

String _lieu(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await stabiliser(tester);
}

void main() {
  late FauxServiceEnfantPilote service;
  late FauxStockageSecurise coffre;
  late SourcePilotee source;
  late int sorties;

  setUp(() {
    service = FauxServiceEnfantPilote();
    coffre = FauxStockageSecurise();
    sorties = 0;
  });
  tearDown(() => effacerMemoireAppareil(clefAppareilEleve));

  Future<GoRouter> monter(
    WidgetTester tester, {
    SessionState session = const SessionState.deconnecte(),
    FauxProfilsLocaux? profils,
    Size taille = const Size(390, 844),
  }) async {
    source = SourcePilotee(session);
    addTearDown(source.fermer);
    return monterRouteur(
      tester,
      _page,
      source: source,
      taille: taille,
      surcharges: <Override>[
        serviceEnfantProvider.overrideWithValue(service),
        stockageSecuriseProvider.overrideWithValue(coffre),
        profilsLocauxProvider.overrideWithValue(profils ?? FauxProfilsLocaux()),
        lecteurQrDisponibleProvider.overrideWithValue(true),
        deconnexionProvider.overrideWithValue(
          Deconnexion(
            auth: FauxServiceAuth(),
            rapportsRestants: () async => 0,
            viderAppareil: () async => sorties++,
            remiseAZero: () => source.emettre(const SessionState.deconnecte()),
          ),
        ),
      ],
    );
  }

  Future<void> entrer(WidgetTester tester, String code) async {
    await tester.enterText(find.byKey(SaisieCodePage.champKey), code);
    await stabiliser(tester);
    await _taper(tester, find.text(t.eleveConnexion.saisie.valider));
  }

  String? erreur(WidgetTester tester) => tester
      .widget<TextField>(find.byKey(SaisieCodePage.champKey))
      .decoration!
      .errorText;

  group('L adresse du QR', () {
    test('une vraie adresse https, la reference, jamais le code', () {
      final Uri lien = Uri.parse(
        AdresseAppareil.lien('https://app.rewayahacademy.com', _reference),
      );
      expect(lien.scheme, 'https');
      expect(lien.host, 'app.rewayahacademy.com');
      expect(AdresseAppareil.reference(Uri.parse(lien.fragment)), _reference);
      expect(AdresseAppareil.cheminDuQr('$lien'), _page);
    });

    test('tout autre contenu est refuse, jamais ouvert', () {
      for (final String brut in <String>[
        'AB23CD',
        '',
        'https://exemple.test/',
        'https://exemple.test/#/compte',
        'javascript:alert(1)#/connexion/eleve/code',
      ]) {
        expect(AdresseAppareil.cheminDuQr(brut), isNull, reason: brut);
      }
      // Une reference abimee ouvre la saisie simple.
      expect(
        AdresseAppareil.cheminDuQr(
          'https://a.test/#/connexion/eleve/code?appareil=../compte',
        ),
        Routes.connexionEleveCode,
      );
    });
  });

  group('Le routeur', () {
    final Map<String, SessionState> sessions = <String, SessionState>{
      'sans compte': const SessionState.deconnecte(),
      'au demarrage': const SessionState.chargement(),
      for (final AppRole role in AppRole.values) role.name: sessionActive(role),
      'en attente': sessionActive(AppRole.teacher)
          .copyWith(accountStatus: AccountStatus.pendingKyc),
    };
    for (final MapEntry<String, SessionState> s in sessions.entries) {
      test('le QR ouvre la page du code (${s.key})', () {
        expect(
          deciderRedirection(
            session: s.value,
            cheminDemande: Routes.connexionEleveCode,
            cheminComplet: _page,
            maintenant: DateTime(2026, 12, 31),
            villeAFournir: true,
          ),
          isNull,
        );
      });
    }

    test('sans reference, un compte actif garde son accueil', () {
      expect(
        deciderRedirection(
          session: sessionActive(AppRole.guardian),
          cheminDemande: Routes.connexionEleveCode,
          cheminComplet: '${Routes.connexionEleveCode}?appareil=x',
          maintenant: DateTime(2026, 12, 31),
        ),
        Routes.racinePour(AppRole.guardian),
      );
    });
  });

  group('Sur un appareil neuf', () {
    for (final Size taille in const <Size>[
      Size(320, 568),
      Size(390, 844),
      Size(820, 1180),
      Size(1180, 820),
    ]) {
      testWidgets('la page dit pour qui ; le code, puis le code personnel '
          '(${taille.width.toInt()})', (WidgetTester tester) async {
        final GoRouter r = await monter(tester, taille: taille);
        expect(
          find.text(t.eleveConnexion.saisie.phraseQr(dePrenom: "d'Amina")),
          findsOneWidget,
        );
        expect(service.codesRecus, isEmpty);
        await entrer(tester, 'ab23cd');
        expect(service.codesRecus, <String>['AB23CD']);
        expect(service.references, <String?>[_reference, _reference]);
        expect(_lieu(r), Routes.connexionEleve);
        expect(find.text(t.eleveConnexion.pin.creer), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('mauvais code : dit sous le champ, puis le dernier essai', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      service.refus = MotifRefusAppairage.faux;
      await entrer(tester, 'ZZZZZZ');
      expect(erreur(tester), t.eleveConnexion.refus.faux);
      // Vide et pret a recevoir le bon : personne n'efface six caracteres.
      final TextField champ = tester.widget<TextField>(
        find.byKey(SaisieCodePage.champKey),
      );
      expect(champ.controller!.text, isEmpty);
      expect(champ.focusNode!.hasFocus, isTrue);
      service.dernierEssai = true;
      await entrer(tester, 'YYYYYY');
      expect(erreur(tester), t.eleveConnexion.refus.fauxDernier);
      // Le cinquieme : la demande est fermee, le champ laisse place a la phrase.
      service.refus = MotifRefusAppairage.bloque;
      await entrer(tester, 'XXXXXX');
      expect(find.byKey(SaisieCodePage.champKey), findsNothing);
      expect(find.text(t.eleveConnexion.refus.bloque), findsOneWidget);
    });

    for (final MotifRefusAppairage motif in const <MotifRefusAppairage>[
      MotifRefusAppairage.expire,
      MotifRefusAppairage.dejaUtilise,
      MotifRefusAppairage.remplace,
      MotifRefusAppairage.bloque,
      MotifRefusAppairage.inconnu,
    ]) {
      testWidgets('QR ${motif.name} : une phrase, et la sortie', (
        WidgetTester tester,
      ) async {
        service.etat = DemandeAppareil(refus: motif);
        final GoRouter r = await monter(tester);
        expect(find.text(libellesRefusAppairage(motif).phrase), findsOneWidget);
        expect(find.byKey(SaisieCodePage.champKey), findsNothing);
        await _taper(tester, find.text(t.eleveConnexion.profils.videAction));
        expect(_lieu(r), Routes.connexionEleveCode);
        expect(find.text(t.eleveConnexion.saisie.phrase), findsOneWidget);
      });
    }

    testWidgets('trop d essais a la main : viser le QR, qui marche toujours', (
      WidgetTester tester,
    ) async {
      service.refus = MotifRefusAppairage.tropDEssais;
      final GoRouter r = await monter(tester);
      r.go(Routes.connexionEleveCode);
      await stabiliser(tester);
      await entrer(tester, 'AB23CD');
      expect(erreur(tester), t.eleveConnexion.refus.tropDEssais);
      expect(erreur(tester), contains('QR'));
      expect(erreur(tester), isNot(contains('Patientez')));
    });

    testWidgets('serveur muet : le champ s ouvre quand meme', (
      WidgetTester tester,
    ) async {
      service.etat = null;
      await monter(tester);
      expect(find.text(t.eleveConnexion.saisie.phrase), findsOneWidget);
      expect(find.byKey(SaisieCodePage.champKey), findsOneWidget);
    });
  });

  group('Le meme QR, filme encore sur l appareil qu il a connecte', () {
    final FauxProfilsLocaux amina = FauxProfilsLocaux()
      ..profils = const <ProfilLocal>[
        ProfilLocal(id: 'p-student', prenom: 'Amina', identifiantImmuable: ''),
      ];
    setUp(() {
      service.etat = const DemandeAppareil(
        refus: MotifRefusAppairage.dejaUtilise,
      );
      retenirQrIci(_reference, 'p-student');
    });
    tearDown(() => effacerMemoireAppareil('rewayah.entree.qr.$_reference'));

    testWidgets('son compte est ouvert : on y entre', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(
        tester,
        session: sessionActive(AppRole.student),
        profils: amina,
      );
      expect(find.text(t.eleveConnexion.refus.dejaUtilise), findsNothing);
      expect(
        find.text(t.eleveConnexion.refus.dejaIci(dePrenom: "d'Amina")),
        findsOneWidget,
      );
      await _taper(tester, find.text(t.commun.continuer));
      expect(_lieu(r), Routes.eleve);
      expect(sorties, 0);
    });

    testWidgets('son compte est ferme : « Qui apprend aujourd hui ? », jamais '
        'un nouveau code personnel', (WidgetTester tester) async {
      coffre.empreintes['p-student'] = 'empreinte';
      final GoRouter r = await monter(tester, profils: amina);
      await _taper(tester, find.text(t.commun.continuer));
      expect(_lieu(r), Routes.connexionEleve);
      expect(find.text(t.eleveConnexion.choisirProfil), findsOneWidget);
      await _taper(tester, find.text('Amina'));
      expect(find.text(t.eleveConnexion.pin.creer), findsNothing);
    });

    testWidgets('le compte d un autre est ouvert : le QR est utilise', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        session: sessionActive(AppRole.guardian),
        profils: amina,
      );
      expect(find.text(t.eleveConnexion.refus.dejaUtilise), findsOneWidget);
    });

    testWidgets('profil retire de cet appareil : le QR est utilise', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      expect(find.text(t.eleveConnexion.refus.dejaUtilise), findsOneWidget);
    });

    testWidgets('le bon code retient le QR', (WidgetTester tester) async {
      effacerMemoireAppareil('rewayah.entree.qr.$_reference');
      service.etat = const DemandeAppareil(prenom: 'Amina');
      await monter(tester);
      await entrer(tester, 'AB23CD');
      expect(eleveDuQrIci(_reference), 'e1');
    });
  });

  group('Un compte est deja ouvert ici', () {
    testWidgets('il est nomme ; le garder ne touche a rien', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await monter(
        tester,
        session: sessionActive(AppRole.student),
        profils: FauxProfilsLocaux()
          ..profils = const <ProfilLocal>[
            ProfilLocal(
              id: 'p-student',
              prenom: 'Yusuf',
              identifiantImmuable: '',
            ),
          ],
      );
      expect(
        find.text(
          t.eleveConnexion.ouvert.phrase(compte: 'Yusuf', dePrenom: "d'Amina"),
        ),
        findsOneWidget,
      );
      expect(find.byKey(SaisieCodePage.champKey), findsNothing);
      await _taper(tester, find.text(t.eleveConnexion.ouvert.garder));
      expect(_lieu(r), Routes.eleve);
      expect(service.codesRecus, isEmpty);
      expect(sorties, 0);
    });

    testWidgets('un mauvais code ne ferme rien ; le bon ferme le compte, puis '
        'l eleve choisit son code', (WidgetTester tester) async {
      final GoRouter r = await monter(
        tester,
        session: sessionActive(AppRole.guardian),
      );
      await _taper(
        tester,
        find.text(t.eleveConnexion.ouvert.continuer(dePrenom: "d'Amina")),
      );
      service.refus = MotifRefusAppairage.faux;
      await entrer(tester, 'ZZZZZZ');
      expect(sorties, 0);
      expect(erreur(tester), t.eleveConnexion.refus.faux);
      service.refus = null;
      await entrer(tester, 'AB23CD');
      expect(sorties, 1);
      expect(coffre.jetons['e1'], 'jeton-test');
      expect(_lieu(r), Routes.connexionEleve);
      expect(find.text(t.eleveConnexion.pin.creer), findsOneWidget);
    });
  });
}
