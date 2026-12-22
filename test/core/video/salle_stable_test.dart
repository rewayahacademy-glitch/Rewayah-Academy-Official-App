import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/observabilite/supervision.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

import '../../support/fausse_salle_livekit.dart';

/// Le vrai moteur de la salle, sur une fausse salle LiveKit : ce qui se passe
/// quand le reseau, le casque ou une sortie lente s'en melent.
void main() {
  late BancMoteur banc;

  setUp(() => banc = BancMoteur());

  /// Ferme tout : sans cela, les minuteries du moteur survivraient au test.
  Future<void> finir(WidgetTester tester) async {
    unawaited(banc.moteur.liberer());
    await laisserFaire(tester);
    for (final FausseSalle salle in banc.salles) {
      unawaited(salle.dispose());
    }
    await laisserFaire(tester);
  }

  Future<void> entrer(WidgetTester tester) async {
    unawaited(banc.moteur.rejoindre(accesBanc()));
    await tester.pump();
    await tester.pump();
    expect(banc.moteur.etatCourant, EtatSalle.connecte);
  }

  group('la reprise insiste environ six minutes', () {
    test('les attentes : montee rapide, puis toutes les 30 secondes', () {
      final Duration total = delaisRepriseSansGeste.fold(
        Duration.zero,
        (Duration a, Duration b) => a + b,
      );
      expect(total, greaterThanOrEqualTo(const Duration(minutes: 5)));
      expect(total, lessThanOrEqualTo(const Duration(minutes: 7)));
      expect(
        delaisRepriseSansGeste.every(
          (Duration d) => d <= const Duration(seconds: 30),
        ),
        isTrue,
      );
    });

    testWidgets('cinq minutes sans reseau : jamais « perdue », et l appel '
        'revient seul', (WidgetTester tester) async {
      await entrer(tester);
      banc.connexionImpossible = true;
      banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
      await laisserFaire(tester);
      for (int s = 0; s < 300; s += 5) {
        await tester.pump(const Duration(seconds: 5));
        expect(
          banc.moteur.etatCourant,
          EtatSalle.reconnexion,
          reason: 'apres $s secondes',
        );
      }
      banc.connexionImpossible = false;
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(banc.moteur.etatCourant, EtatSalle.retabli);
      await finir(tester);
    });

    testWidgets('au-dela, la salle le dit (« Reessayer »)', (
      WidgetTester tester,
    ) async {
      await entrer(tester);
      banc.connexionImpossible = true;
      banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
      await laisserFaire(tester);
      for (int s = 0; s < 420; s += 10) {
        await tester.pump(const Duration(seconds: 10));
      }
      expect(banc.moteur.etatCourant, EtatSalle.echec);
      await finir(tester);
    });

    testWidgets('quitter pendant l attente arrete tout', (
      WidgetTester tester,
    ) async {
      await entrer(tester);
      banc.connexionImpossible = true;
      banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
      await laisserFaire(tester);
      await tester.pump(const Duration(seconds: 40));
      final int avant = banc.salles.length;
      unawaited(banc.moteur.quitter());
      await laisserFaire(tester);
      expect(banc.moteur.etatCourant, EtatSalle.absent);
      await tester.pump(const Duration(minutes: 2));
      expect(banc.salles, hasLength(avant));
      expect(banc.moteur.etatCourant, EtatSalle.absent);
      await finir(tester);
    });

    testWidgets('la premiere minute garde le jeton ; ensuite le serveur '
        'redit le droit, et son refus arrete tout', (
      WidgetTester tester,
    ) async {
      await entrer(tester);
      int demandes = 0;
      banc.moteur.sourceJeton = () async {
        demandes++;
        throw const EchecSalle(MotifRefusSalle.acces);
      };
      banc.connexionImpossible = true;
      banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
      await laisserFaire(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(seconds: 16));
      await tester.pump();
      expect(demandes, 0);
      expect(banc.moteur.etatCourant, EtatSalle.reconnexion);
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(demandes, 1);
      expect(banc.moteur.etatCourant, EtatSalle.echec);
      await finir(tester);
    });

    testWidgets('un serveur injoignable n est pas un refus : on insiste avec '
        'un jeton neuf', (WidgetTester tester) async {
      await entrer(tester);
      int demandes = 0;
      banc.moteur.sourceJeton = () async {
        demandes++;
        if (demandes < 3) throw const EchecSalle(MotifRefusSalle.reseau);
        return accesBanc(jeton: 'jeton.neuf');
      };
      banc.connexionImpossible = true;
      banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
      await laisserFaire(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(seconds: 16));
      banc.connexionImpossible = false;
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 30));
        await tester.pump();
      }
      expect(demandes, 3);
      expect(banc.jetons.last, 'jeton.neuf');
      expect(banc.moteur.etatCourant, EtatSalle.retabli);
      await finir(tester);
    });
  });

  group('une coupure courte', () {
    testWidgets('finie en une seconde : rien ne se dit', (
      WidgetTester tester,
    ) async {
      await entrer(tester);
      final List<EtatSalle> etats = <EtatSalle>[];
      final StreamSubscription<EtatSalle> s = banc.moteur.etats.listen(
        etats.add,
      );
      banc.salle.emettre(const lk.RoomResumingEvent());
      await tester.pump(const Duration(seconds: 1));
      banc.salle.emettre(const lk.RoomReconnectedEvent());
      await tester.pump(const Duration(seconds: 5));
      expect(etats, isNot(contains(EtatSalle.reconnexion)));
      unawaited(s.cancel());
      await finir(tester);
    });

    testWidgets('qui dure : dite apres deux secondes, puis « retabli »', (
      WidgetTester tester,
    ) async {
      await entrer(tester);
      banc.salle.emettre(const lk.RoomResumingEvent());
      await tester.pump(const Duration(milliseconds: 1900));
      expect(banc.moteur.etatCourant, EtatSalle.connecte);
      // Le SDK relance sa reprise : la minuterie ne repart pas de zero.
      banc.salle.emettre(const lk.RoomResumingEvent());
      await tester.pump(const Duration(milliseconds: 200));
      expect(banc.moteur.etatCourant, EtatSalle.reconnexion);
      banc.salle.emettre(const lk.RoomReconnectedEvent());
      await tester.pump();
      await tester.pump();
      expect(banc.moteur.etatCourant, EtatSalle.retabli);
      await finir(tester);
    });

    testWidgets('quitter avant les deux secondes : la salle quittee ne se dit '
        'jamais « en reconnexion »', (WidgetTester tester) async {
      await entrer(tester);
      banc.salle.emettre(const lk.RoomResumingEvent());
      await tester.pump(const Duration(seconds: 1));
      unawaited(banc.moteur.quitter());
      await laisserFaire(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(banc.moteur.etatCourant, EtatSalle.absent);
      await finir(tester);
    });
  });

  group('un micro qui s arrete tout seul', () {
    SuiteMicroPerdu suite({
      bool microVoulu = true,
      bool peutPublier = true,
      bool microOuvert = false,
      bool lienOuvert = true,
      bool auPremierPlan = true,
      bool dejaRouvert = false,
    }) => suiteMicroPerdu(
      microVoulu: microVoulu,
      peutPublier: peutPublier,
      microOuvert: microOuvert,
      lienOuvert: lienOuvert,
      auPremierPlan: auPremierPlan,
      dejaRouvert: dejaRouvert,
    );

    test('la decision : une fois, avec le droit, a l ecran, lien ouvert', () {
      expect(suite(), SuiteMicroPerdu.rouvrir);
      expect(suite(dejaRouvert: true), SuiteMicroPerdu.dire);
      expect(suite(microVoulu: false), SuiteMicroPerdu.rien);
      expect(suite(peutPublier: false), SuiteMicroPerdu.rien);
      expect(suite(microOuvert: true), SuiteMicroPerdu.rien);
      expect(suite(lienOuvert: false), SuiteMicroPerdu.rien);
      expect(suite(auPremierPlan: false), SuiteMicroPerdu.rien);
      expect(
        suite(dejaRouvert: true, peutPublier: false),
        SuiteMicroPerdu.rien,
      );
    });

    Future<List<void>> ouvrir(WidgetTester tester) async {
      await entrer(tester);
      final List<void> dits = <void>[];
      final StreamSubscription<void> s = banc.moteur.microPerdu.listen(
        dits.add,
      );
      addTearDown(() => unawaited(s.cancel()));
      await banc.moteur.reglerMicro(actif: true);
      await tester.pump();
      expect(banc.salle.moi.ouvert, isTrue);
      return dits;
    }

    testWidgets('casque debranche : rouvert une fois ; perdu encore : dit, '
        'sans insister ; un geste rend le droit a un essai', (
      WidgetTester tester,
    ) async {
      final List<void> dits = await ouvrir(tester);
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(banc.salle.moi.ouvert, isTrue);
      expect(dits, isEmpty);

      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(seconds: 5));
      expect(banc.salle.moi.ouvert, isFalse);
      expect(dits, hasLength(1));

      await banc.moteur.reglerMicro(actif: true);
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(banc.salle.moi.ouvert, isTrue);
      expect(dits, hasLength(1));
      await finir(tester);
    });

    testWidgets('la piste d une reouverture est suivie aussi (le SDK ne suit '
        'que la premiere)', (WidgetTester tester) async {
      await ouvrir(tester);
      await banc.moteur.reglerMicro(actif: false);
      await banc.moteur.reglerMicro(actif: true);
      final int ouvertures = banc.salle.moi.ouvertures;
      banc.salle.moi.pisteNavigateur!.onEnded!();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(banc.salle.moi.ouvertures, ouvertures + 1);
      expect(banc.salle.moi.ouvert, isTrue);
      await finir(tester);
    });

    testWidgets('le micro ne se rouvre pas : une phrase', (
      WidgetTester tester,
    ) async {
      final List<void> dits = await ouvrir(tester);
      banc.salle.moi.erreurMicro = 'NotFoundError: Requested device not found';
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(dits, hasLength(1));
      await tester.pump(const Duration(minutes: 1));
      expect(dits, hasLength(1));
      await finir(tester);
    });

    testWidgets('droit retire par le serveur (pause, recitation, enseignant '
        'sorti) : ni rouvert, ni dit', (WidgetTester tester) async {
      final List<void> dits = await ouvrir(tester);
      final int ouvertures = banc.salle.moi.ouvertures;
      // La piste part d'abord, le droit ensuite.
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(milliseconds: 500));
      banc.salle.poserDroitDePublier(false);
      await tester.pump(const Duration(seconds: 5));
      expect(banc.salle.moi.ouvertures, ouvertures);
      expect(dits, isEmpty);
      await finir(tester);
    });

    testWidgets('ferme par la personne : jamais rouvert', (
      WidgetTester tester,
    ) async {
      final List<void> dits = await ouvrir(tester);
      await banc.moteur.reglerMicro(actif: false);
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(seconds: 5));
      expect(banc.salle.moi.ouvert, isFalse);
      expect(dits, isEmpty);
      await finir(tester);
    });

    testWidgets('une pause commence dans la seconde : il ne revient pas', (
      WidgetTester tester,
    ) async {
      final List<void> dits = await ouvrir(tester);
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(milliseconds: 500));
      banc.moteur.oublierMicroPerdu();
      await tester.pump(const Duration(seconds: 5));
      expect(banc.salle.moi.ouvert, isFalse);
      expect(dits, isEmpty);
      await finir(tester);
    });

    testWidgets('page cachee : rien ; le retour a l ecran le rend', (
      WidgetTester tester,
    ) async {
      final List<void> dits = await ouvrir(tester);
      banc.moteur.premierPlan(visible: false);
      banc.salle.perdreLeMicro();
      await tester.pump(const Duration(seconds: 5));
      expect(banc.salle.moi.ouvert, isFalse);
      banc.moteur.premierPlan(visible: true);
      await tester.pump();
      await tester.pump();
      expect(banc.salle.moi.ouvert, isTrue);
      expect(dits, isEmpty);
      await finir(tester);
    });
  });

  group('le micro choisi avant d entrer', () {
    testWidgets('est celui de la salle : a l ouverture, a la reouverture et '
        'apres une reprise', (WidgetTester tester) async {
      banc.moteur.microChoisi = 'casque';
      await entrer(tester);
      await banc.moteur.reglerMicro(actif: true);
      await banc.moteur.reglerMicro(actif: false);
      await banc.moteur.reglerMicro(actif: true);
      expect(banc.salle.moi.microsDemandes, <String?>['casque', 'casque']);
      banc.salle.tomber(lk.DisconnectReason.signalClose);
      await laisserFaire(tester);
      expect(banc.moteur.etatCourant, EtatSalle.retabli);
      expect(banc.salle.moi.microsDemandes, <String?>['casque']);
      await finir(tester);
    });

    testWidgets('sans choix : celui du navigateur, comme avant', (
      WidgetTester tester,
    ) async {
      await entrer(tester);
      await banc.moteur.reglerMicro(actif: true);
      expect(banc.salle.moi.microsDemandes, <String?>[null]);
      await finir(tester);
    });

    testWidgets('disparu avant l ouverture : celui du navigateur s ouvre', (
      WidgetTester tester,
    ) async {
      banc.moteur.microChoisi = 'casque';
      await entrer(tester);
      banc.salle.moi.microAbsent = 'casque';
      await banc.moteur.reglerMicro(actif: true);
      expect(banc.salle.moi.microsDemandes, <String?>['casque', null]);
      expect(banc.salle.moi.ouvert, isTrue);
      await finir(tester);
    });

    testWidgets('debranche micro ferme : la reouverture prend celui du '
        'navigateur', (WidgetTester tester) async {
      banc.moteur.microChoisi = 'casque';
      await entrer(tester);
      await banc.moteur.reglerMicro(actif: true);
      await banc.moteur.reglerMicro(actif: false);
      banc.salle.moi.microAbsent = 'casque';
      await banc.moteur.reglerMicro(actif: true);
      expect(banc.salle.moi.ouvert, isTrue);
      expect(banc.salle.moi.microsDemandes.last, isNull);
      await finir(tester);
    });

    testWidgets('un refus ne se contourne pas avec un autre micro', (
      WidgetTester tester,
    ) async {
      banc.moteur.microChoisi = 'casque';
      await entrer(tester);
      banc.salle.moi.erreurMicro = 'NotAllowedError: Permission denied';
      await expectLater(
        banc.moteur.reglerMicro(actif: true),
        throwsA(contains('NotAllowedError')),
      );
      expect(banc.salle.moi.microsDemandes, <String?>['casque']);
      await finir(tester);
    });
  });

  group('sortir puis revenir', () {
    testWidgets('une fermeture lente (liaison morte au reveil du telephone) '
        'n efface pas la nouvelle entree', (WidgetTester tester) async {
      await entrer(tester);
      final Completer<void> fermeture = Completer<void>();
      final FausseSalle ancienne = banc.salle..fermeture = fermeture;
      unawaited(banc.moteur.quitter());
      await laisserFaire(tester);

      await entrer(tester);
      expect(banc.salle, isNot(same(ancienne)));
      fermeture.complete();
      await laisserFaire(tester);
      expect(ancienne.fermee, isTrue);
      expect(banc.salle.fermee, isFalse);
      expect(banc.moteur.etatCourant, EtatSalle.connecte);
      expect(banc.moteur.accesCourant, isNotNull);
      await banc.moteur.reglerMicro(actif: true);
      expect(banc.salle.moi.ouvert, isTrue);
      await finir(tester);
    });

    testWidgets('un essai de reprise encore en vol est ferme par la sortie : '
        'il chasserait la nouvelle entree', (WidgetTester tester) async {
      await entrer(tester);
      final Completer<void> enVol = Completer<void>();
      banc.connexionEnAttente = enVol;
      banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
      await laisserFaire(tester);
      final FausseSalle reprise = banc.salle;
      expect(reprise.connexions, 1);

      banc.connexionEnAttente = null;
      unawaited(banc.moteur.quitter());
      await laisserFaire(tester);
      expect(reprise.fermee, isTrue);
      await entrer(tester);

      // Une coupure de la nouvelle salle se reprend, meme si l'ancien essai
      // n'a pas encore repondu.
      final FausseSalle nouvelle = banc.salle;
      nouvelle.tomber(lk.DisconnectReason.signalClose);
      await laisserFaire(tester);
      expect(banc.moteur.etatCourant, EtatSalle.retabli);
      enVol.complete();
      await laisserFaire(tester);
      expect(banc.moteur.etatCourant, EtatSalle.retabli);
      await finir(tester);
    });
  });

  group('la supervision d une entree manquee', () {
    test('l etape se lit dans tous les cas', () {
      expect(etapeEchecEntree(lk.MediaConnectException()), 'liaison_media');
      expect(
        etapeEchecEntree(
          lk.ConnectException('x', reason: lk.ConnectionErrorReason.Timeout),
        ),
        'reponse_salle',
      );
      expect(etapeEchecEntree(TimeoutException('x')), 'signalisation');
      expect(
        etapeEchecEntree(const EchecSalle(MotifRefusSalle.reseau)),
        'jeton',
      );
      expect(etapeEchecEntree(const EntreeOuverteAilleurs()), 'autre_appareil');
      expect(etapeEchecEntree(StateError('x')), 'tombee_apres_connexion');
    });

    testWidgets('le premier essai manque part tout de suite, avec l etape et '
        'le temps depuis la sortie, sans rien de personnel', (
      WidgetTester tester,
    ) async {
      final List<Map<String, Object?>> envoyes = <Map<String, Object?>>[];
      Supervision.temoin =
          (String genre, String _, String message, Map<String, Object?> d) {
            if (genre == 'avertissement' && message == 'entree_impossible') {
              envoyes.add(d);
            }
          };
      addTearDown(() => Supervision.temoin = null);
      await entrer(tester);
      unawaited(banc.moteur.quitter());
      await laisserFaire(tester);

      banc.erreurConnexion = lk.MediaConnectException();
      banc.connexionImpossible = true;
      unawaited(banc.moteur.rejoindre(accesBanc()).catchError((Object _) {}));
      await laisserFaire(tester);
      expect(envoyes, hasLength(1));
      expect(envoyes.single['etape'], 'liaison_media');
      expect(envoyes.single['essai'], 1);
      expect(envoyes.single['secondes_depuis_sortie'], 0);
      expect(envoyes.single['premier_plan'], isTrue);
      expect(envoyes.single.toString(), isNot(contains('jeton')));
      await tester.pump(const Duration(seconds: 2));
      await laisserFaire(tester);
      await tester.pump(const Duration(seconds: 4));
      await laisserFaire(tester);
      expect(envoyes, hasLength(2), reason: 'puis l echec definitif');
      expect(envoyes.last['definitif'], isTrue);
      await finir(tester);
    });
  });
}
