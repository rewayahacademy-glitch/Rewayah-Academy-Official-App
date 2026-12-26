import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/video/video_sobre.dart';

import '../../support/fausse_salle_livekit.dart';

/// Le vrai moteur, dans la visite d'un parent : le son de tous, les images de
/// l'enseignant et de son enfant seulement, a l'entree, a chaque arrivee et
/// apres une reconnexion. Aucun abonnement automatique : la camera d'un autre
/// eleve n'arrive jamais, meme un instant.
void main() {
  late BancMoteur banc;

  /// Une personne, micro et camera ouverts.
  FauxDistant personne(String id, String role) {
    final FauxDistant p = FauxDistant(id, role);
    for (final FausseDistante piste in <FausseDistante>[
      FausseDistante.micro('$id-son'),
      FausseDistante.camera('$id-image'),
    ]) {
      p.pistes[piste.sid] = piste;
    }
    return p;
  }

  setUp(() {
    banc = BancMoteur()
      ..dejaLa = () => <String, FauxDistant>{
        't1': personne('t1', 'teacher'),
        'e1': personne('e1', 'student'),
        'e2': personne('e2', 'student'),
      };
  });

  Future<void> finir(WidgetTester tester) async {
    unawaited(banc.moteur.liberer());
    await laisserFaire(tester);
    for (final FausseSalle salle in banc.salles) {
      unawaited(salle.dispose());
    }
    await laisserFaire(tester);
  }

  /// Entre avec [role] ; un parent dit ensuite son enfant, comme la page.
  Future<void> entrer(
    WidgetTester tester, {
    String role = roleParentObservateur,
  }) async {
    unawaited(banc.moteur.rejoindre(accesBanc(role: role)));
    await laisserFaire(tester);
    expect(banc.moteur.etatCourant, EtatSalle.connecte);
    if (role == roleParentObservateur) {
      banc.moteur.reglerSceneVideo(const SceneVideo(enfantObserve: 'e1'));
      await laisserFaire(tester);
    }
  }

  Iterable<FausseDistante> pistes() =>
      banc.salle.distants.values.expand((FauxDistant p) => p.pistes.values);

  Set<String> recues() => <String>{
    for (final FausseDistante p in pistes())
      if (p.subscribed) p.sid,
  };

  Set<String> jamaisRecues() => <String>{
    for (final FausseDistante p in pistes())
      if (!p.dejaRecue) p.sid,
  };

  testWidgets('a l entree : le son de tous, l enseignant et son enfant', (
    WidgetTester tester,
  ) async {
    await entrer(tester);
    expect(recues(), <String>{
      't1-son',
      't1-image',
      'e1-son',
      'e1-image',
      'e2-son',
    });
    expect(jamaisRecues(), <String>{'e2-image'});
    await finir(tester);
  });

  testWidgets('quelqu un arrive ou ouvre son micro apres : son demande tout '
      'de suite, sa camera jamais', (WidgetTester tester) async {
    await entrer(tester);
    final FauxDistant e3 = FauxDistant('e3', 'student');
    final FausseDistante son = FausseDistante.micro('e3-son');
    banc.salle.publier(e3, son);
    // Le temps d'un evenement : aucune file, aucune minuterie.
    await tester.pump();
    expect(son.subscribed, isTrue);
    banc.salle.publier(e3, FausseDistante.camera('e3-image'));
    await laisserFaire(tester);
    expect(jamaisRecues(), <String>{'e2-image', 'e3-image'});
    // L'enseignant ouvre un partage video : jamais manque.
    banc.salle.publier(
      banc.salle.distants['t1']!,
      FausseDistante.camera('t1-support'),
    );
    await laisserFaire(tester);
    expect(recues(), contains('t1-support'));
    await finir(tester);
  });

  testWidgets('une demande de son perdue est refaite au battement', (
    WidgetTester tester,
  ) async {
    await entrer(tester);
    final FausseDistante son = FausseDistante.micro('e3-son')
      ..demandesPerdues = 1;
    banc.salle.publier(FauxDistant('e3', 'student'), son);
    await tester.pump();
    expect(son.subscribed, isFalse);
    await tester.pump(const Duration(seconds: 5));
    expect(son.subscribed, isTrue);
    // Recue, elle n'est plus jamais redemandee.
    final int demandes = son.demandes;
    await tester.pump(const Duration(seconds: 30));
    expect(son.demandes, demandes);
    await finir(tester);
  });

  testWidgets(
    'une demande d image perdue, enseignant ou enfant, est refaite au '
    'battement ; celle d un camarade n est jamais faite',
    (WidgetTester tester) async {
      final Map<String, FauxDistant> gens = banc.dejaLa();
      final FausseDistante prof = gens['t1']!.pistes['t1-image']!;
      final FausseDistante enfant = gens['e1']!.pistes['e1-image']!;
      final FausseDistante camarade = gens['e2']!.pistes['e2-image']!;
      // Toutes les demandes de l'entree se perdent.
      prof.demandesPerdues = 100;
      enfant.demandesPerdues = 100;
      banc.dejaLa = () => gens;
      await entrer(tester);
      expect(prof.subscribed || enfant.subscribed, isFalse);
      prof.demandesPerdues = 0;
      enfant.demandesPerdues = 0;
      await tester.pump(const Duration(seconds: 5));
      await laisserFaire(tester);
      expect(prof.subscribed && enfant.subscribed, isTrue);
      final (int p, int e) = (prof.demandes, enfant.demandes);
      await tester.pump(const Duration(seconds: 30));
      await laisserFaire(tester);
      expect((prof.demandes, enfant.demandes), (p, e));
      expect(camarade.demandes, 0);
      await finir(tester);
    },
  );

  testWidgets('la reprise du SDK garde la regle', (WidgetTester tester) async {
    await entrer(tester);
    // Le SDK repart avec des pistes neuves, que rien n'abonne.
    banc.salle.distants
      ..clear()
      ..addAll(banc.dejaLa());
    banc.salle.emettre(const lk.RoomReconnectedEvent());
    await tester.pump();
    expect(recues(), containsAll(<String>['t1-son', 'e1-son', 'e2-son']));
    await laisserFaire(tester);
    expect(recues(), containsAll(<String>['t1-image', 'e1-image']));
    expect(jamaisRecues(), <String>{'e2-image'});
    await finir(tester);
  });

  testWidgets('une salle neuve apres une coupure garde la regle', (
    WidgetTester tester,
  ) async {
    await entrer(tester);
    banc.salle.tomber(lk.DisconnectReason.reconnectAttemptsExceeded);
    await laisserFaire(tester);
    await tester.pump(const Duration(seconds: 30));
    await laisserFaire(tester);
    expect(banc.salles, hasLength(2));
    expect(banc.moteur.etatCourant, EtatSalle.retabli);
    expect(banc.salle.reglages?.autoSubscribe, isFalse);
    expect(recues(), <String>{
      't1-son',
      't1-image',
      'e1-son',
      'e1-image',
      'e2-son',
    });
    expect(jamaisRecues(), <String>{'e2-image'});
    await finir(tester);
  });

  for (final String role in <String>[
    'teacher',
    'student',
    'masked_controller',
    'admin_masked',
    'admin_visible',
    'candidat',
    'intervieweur',
  ]) {
    testWidgets('$role : la connexion d avant, aucun son demande', (
      WidgetTester tester,
    ) async {
      expect(optionsConnexion(role), isNull);
      await entrer(tester, role: role);
      expect(banc.salle.reglages, isNull);
      final FausseDistante son = FausseDistante.micro('e3-son');
      banc.salle.publier(FauxDistant('e3', 'student'), son);
      await tester.pump(const Duration(seconds: 6));
      expect(son.demandes, 0);
      await finir(tester);
    });
  }
}
