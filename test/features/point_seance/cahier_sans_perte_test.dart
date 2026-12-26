// Les pertes et les melanges prouves par la relecture de #1186 (pilote,
// 25/12/2026) : deux onglets, stockage plein, coffre muet, compte change pendant
// un depart, cahier modifie pendant que l'ancien part, serveur sans la fonction,
// deconnexion pendant un envoi, cahier garde tres longtemps.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart'
    show avisEphemereProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/brouillon_point.dart';
import 'package:rewayah_academy/core/point_seance/coffre_cahiers.dart';
import 'package:rewayah_academy/core/point_seance/envois_cahier.dart';
import 'package:rewayah_academy/core/point_seance/point_seance_supabase.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import 'faux_point_seance.dart';

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

/// Un coffre qui peut refuser d'ecrire, ou ne jamais repondre.
class _Coffre extends CoffreCahiersMemoire {
  bool plein = false;
  bool muet = false;

  /// La prochaine ecriture attend, puis s'ecrit.
  Completer<void>? lenteur;

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) => muet
      ? Completer<Map<String, String>>().future
      : super.lire(profilId, rayon);

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? texte,
  ) {
    if (muet) return Completer<void>().future;
    if (plein && texte != null) throw StateError('quota');
    if (lenteur case final Completer<void> attente) {
      lenteur = null;
      return attente.future.then(
        (_) => super.ecrire(profilId, rayon, seanceId, texte),
      );
    }
    return super.ecrire(profilId, rayon, seanceId, texte);
  }
}

typedef _Recu = ({
  String seance,
  String? envoi,
  bool correction,
  Map<String, ReponsePoint> reponses,
});

/// Un serveur qui tient ses comptes comme le vrai : un identifiant ne s'ecrit
/// qu'une fois, un cahier neuf ne recouvre pas un cahier deja la.
class _Serveur extends FauxPointSeance {
  _Serveur() : super(point: pointAFaireBrut());

  bool coupe = false;

  /// Le prochain envoi attend [porte] avant d'etre traite.
  Completer<void>? porte;

  /// Le prochain envoi est recu, sa reponse se perd.
  bool perdre = false;
  RefusPoint? refuser;

  /// Un autre appareil a envoye ces seances.
  final Set<String> ailleurs = <String>{};
  final List<_Recu> ecrits = <_Recu>[];
  final List<String> demandes = <String>[];

  @override
  Future<PointSeance?> lire(String seanceId) async {
    if (coupe) throw const EchecPointSeance(RefusPoint.reseau);
    return PointSeance.depuisLecture(point);
  }

  @override
  Future<PointSeance?> envoyer(
    String seanceId,
    Map<String, ReponsePoint> reponses, {
    String? note,
    int? pageArret,
    String? envoiId,
    bool correction = false,
  }) async {
    demandes.add(seanceId);
    final Completer<void>? attente = porte;
    porte = null;
    await attente?.future;
    if (coupe) throw const EchecPointSeance(RefusPoint.reseau);
    if (ecrits.any((_Recu r) => r.envoi == envoiId)) {
      return PointSeance.depuisLecture(point);
    }
    if (refuser case final RefusPoint r) throw EchecPointSeance(r);
    final bool dejaLa =
        ailleurs.contains(seanceId) ||
        ecrits.any((_Recu r) => r.seance == seanceId);
    if (dejaLa && !correction) {
      throw const EchecPointSeance(RefusPoint.dejaEnvoye);
    }
    ecrits.add((
      seance: seanceId,
      envoi: envoiId,
      correction: correction,
      reponses: Map<String, ReponsePoint>.of(reponses),
    ));
    final Map<String, Object?> brut = pointAFaireBrut(envoye: true);
    point = <String, Object?>{
      ...brut,
      'note': note,
      'page_arret': pageArret,
      'eleves': <Object?>[
        for (final Object? e in brut['eleves']! as List<Object?>)
          <String, Object?>{
            ...e! as Map<String, Object?>,
            'reponse':
                reponses[(e as Map<String, Object?>)['student_id']]?.code,
          },
      ],
    };
    if (perdre) {
      perdre = false;
      throw const EchecPointSeance(RefusPoint.reseau);
    }
    return PointSeance.depuisLecture(point);
  }
}

/// La session, qui peut passer a un autre compte.
class _Session implements SourceSession {
  _Session(String profil) : _etat = _de(profil);

  static SessionState _de(String profil) =>
      sessionActive(AppRole.teacher).copyWith(profileId: profil);

  SessionState _etat;
  final StreamController<SessionState> _suite =
      StreamController<SessionState>.broadcast();

  void passerA(String profil) => _suite.add(_etat = _de(profil));

  @override
  Stream<SessionState> etats() async* {
    yield _etat;
    yield* _suite.stream;
  }

  @override
  Future<void> rafraichir() async {}
}

/// Un onglet : sa propre memoire, le coffre de l'appareil.
Future<ProviderContainer> _onglet(
  WidgetTester tester,
  _Serveur serveur,
  _Coffre coffre, {
  _Session? session,
}) async {
  final ProviderContainer c = ProviderContainer(
    overrides: <Override>[
      sourceSessionProvider.overrideWithValue(session ?? _Session('a')),
      portPointSeanceProvider.overrideWithValue(serveur),
      coffreCahiersProvider.overrideWithValue(coffre),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    ],
  );
  addTearDown(c.dispose);
  c
    ..listen(sessionProvider, (_, _) {})
    ..listen(envoisCahierProvider, (_, _) {})
    ..listen(brouillonsPointProvider, (_, _) {})
    ..listen(pasGardesProvider, (_, _) {});
  await tester.pump();
  await tester.pump();
  return c;
}

const Map<String, ReponsePoint> _acquis = <String, ReponsePoint>{
  'e1': ReponsePoint.acquis,
};
const Map<String, ReponsePoint> _aRenforcer = <String, ReponsePoint>{
  'e1': ReponsePoint.aRenforcer,
};

extension on ProviderContainer {
  EnvoisCahier get envois => read(envoisCahierProvider.notifier);
  BrouillonsPoint get brouillons => read(brouillonsPointProvider.notifier);
  Future<SortEnvoi> confirmer(
    String seance, [
    Map<String, ReponsePoint> reponses = _acquis,
  ]) => envois.confirmer(seance, reponses: reponses, correction: false);
}

Future<T> _fini<T>(WidgetTester tester, Future<T> f) async {
  bool fait = false;
  unawaited(f.then((_) => fait = true, onError: (_) => fait = true));
  for (int i = 0; i < 100 && !fait; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return f;
}

/// Ouvre la page de s1 dans l'application, avec la veille des envois.
Future<GoRouter> _ouvrir(
  WidgetTester tester,
  _Serveur serveur,
  _Coffre coffre, {
  String? chemin,
}) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    chemin ?? Routes.pointSeancePour('s1'),
    source: FausseSourceSession(
      sessionActive(AppRole.teacher).copyWith(profileId: 'a'),
    ),
    taille: const Size(390, 2400),
    surcharges: <Override>[
      portPointSeanceProvider.overrideWithValue(serveur),
      coffreCahiersProvider.overrideWithValue(coffre),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    ],
  );
  _boite(tester).listen<void>(veilleEnvoisCahierProvider, (_, _) {});
  await stabiliser(tester);
  return routeur;
}

ProviderContainer _boite(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

String? _avis(WidgetTester tester) => _boite(tester).read(avisEphemereProvider);

Future<void> _toucher(
  WidgetTester tester,
  String eleve,
  ReponsePoint reponse,
) async {
  await tester.tap(
    find.descendant(
      of: _cle('point-seance-choix-$eleve'),
      matching: find.text(libelleReponsePoint(reponse)),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('1. deux onglets, deux seances : les deux cahiers partent', (
    WidgetTester tester,
  ) async {
    final _Coffre coffre = _Coffre();
    final _Serveur serveur = _Serveur()..coupe = true;
    final ProviderContainer un = await _onglet(tester, serveur, coffre);
    final ProviderContainer deux = await _onglet(tester, serveur, coffre);
    await _fini(tester, un.confirmer('s1'));
    await _fini(tester, deux.confirmer('s2'));
    unawaited(
      un.brouillons.garder(
        's3',
        const BrouillonPoint(correction: false, note: 'trois'),
      ),
    );
    unawaited(
      deux.brouillons.garder(
        's4',
        const BrouillonPoint(correction: false, note: 'quatre'),
      ),
    );
    await tester.pump();
    un.dispose();
    // L'onglet encore ouvert envoie aussi le cahier de l'onglet ferme.
    serveur.coupe = false;
    await _fini(tester, deux.envois.reessayer());
    expect(serveur.ecrits, hasLength(2));
    expect(serveur.ecrits.map((_Recu r) => r.seance).toSet(), <String>{
      's1',
      's2',
    });
    final ProviderContainer apres = await _onglet(tester, serveur, coffre);
    await _fini(tester, apres.brouillons.pret);
    expect(apres.read(brouillonsPointProvider).keys, <String>{'s3', 's4'});
    expect(apres.read(envoisCahierProvider), isEmpty);
  });

  group('2. stockage plein', () {
    testWidgets('la page reste ouverte, dit de garder l application ouverte, '
        'et le cahier part au retour du reseau', (WidgetTester tester) async {
      final _Coffre coffre = _Coffre()..plein = true;
      final _Serveur serveur = _Serveur();
      await _ouvrir(tester, serveur, coffre);
      await _toucher(tester, 'e1', ReponsePoint.acquis);
      await tester.pump();
      expect(find.text(t.pointSeance.pasGarde), findsOneWidget);
      serveur.coupe = true;
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(_avis(tester), t.pointSeance.pasGardeEnvoi);
      expect(find.byType(PointSeancePage), findsOneWidget);
      expect(find.text(t.pointSeance.pasGardeEnvoi), findsWidgets);
      expect(find.text(t.pointSeance.enRoute), findsNothing);
      serveur.coupe = false;
      await tester.pump(AppDelais.nouvelEssaiCahier);
      await stabiliser(tester);
      expect(serveur.ecrits.single.reponses['e1'], ReponsePoint.acquis);
      expect(_avis(tester), t.pointSeance.partis(n: 1));
      expect(_cle('point-seance-en-route'), findsNothing);
    });

    testWidgets('de la place revient : le cahier est ecrit au prochain essai', (
      WidgetTester tester,
    ) async {
      final _Coffre coffre = _Coffre()..plein = true;
      final _Serveur serveur = _Serveur()..coupe = true;
      final ProviderContainer c = await _onglet(tester, serveur, coffre);
      final SortEnvoi sort = await _fini(tester, c.confirmer('s1'));
      expect((sort as EnvoiGarde).surAppareil, isFalse);
      coffre.plein = false;
      await _fini(tester, c.envois.reessayer());
      expect(coffre.contenu.keys, <String>['a/envois/s1']);
      expect(c.read(pasGardesProvider), isEmpty);
    });
  });

  group('3. coffre muet', () {
    testWidgets('la page s ouvre et le cahier part quand meme', (
      WidgetTester tester,
    ) async {
      final _Serveur serveur = _Serveur();
      await _ouvrir(tester, serveur, _Coffre()..muet = true);
      await tester.pump(AppDelais.coffreAppareil);
      await stabiliser(tester);
      await _toucher(tester, 'e1', ReponsePoint.acquis);
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(serveur.ecrits, hasLength(1));
      expect(find.byType(PointSeancePage), findsNothing);
      await tester.pump(AppDelais.coffreAppareil);
    });

    testWidgets('sans reseau, l appareil n a rien garde : c est dit', (
      WidgetTester tester,
    ) async {
      final _Coffre coffre = _Coffre();
      final _Serveur serveur = _Serveur()..coupe = true;
      final ProviderContainer c = await _onglet(tester, serveur, coffre);
      coffre.muet = true;
      final SortEnvoi sort = await _fini(tester, c.confirmer('s1'));
      expect((sort as EnvoiGarde).surAppareil, isFalse);
    });
  });

  group('4. le compte change pendant un depart', () {
    for (final RefusPoint? refus in <RefusPoint?>[
      null,
      RefusPoint.presentsChanges,
    ]) {
      testWidgets('rien de A ne part ni ne s ecrit sous B (${refus?.name})', (
        WidgetTester tester,
      ) async {
        final _Coffre coffre = _Coffre();
        final _Serveur serveur = _Serveur()..coupe = true;
        final _Session session = _Session('a');
        final ProviderContainer c = await _onglet(
          tester,
          serveur,
          coffre,
          session: session,
        );
        await _fini(tester, c.confirmer('s1'));
        await _fini(tester, c.confirmer('s2'));
        serveur
          ..coupe = false
          ..refuser = refus
          ..demandes.clear();
        final Completer<void> porte = serveur.porte = Completer<void>();
        final Future<Object?> depart = c.envois.reessayer();
        await tester.pump();
        expect(serveur.demandes, <String>['s1']);
        session.passerA('b');
        await tester.pump();
        porte.complete();
        await _fini(tester, depart);
        expect(serveur.demandes, <String>['s1']);
        expect(c.read(brouillonsPointProvider), isEmpty);
        expect(c.read(envoisCahierProvider), isEmpty);
        expect(
          coffre.contenu.keys.where((String k) => k.startsWith('b/')),
          isEmpty,
        );
        expect(coffre.contenu.keys, contains('a/envois/s2'));

        // A revient : ce qui restait part sous son nom.
        serveur.refuser = null;
        session.passerA('a');
        await tester.pump();
        await _fini(tester, c.envois.reessayer());
        expect(serveur.ecrits.map((_Recu r) => r.seance).toSet(), <String>{
          's1',
          's2',
        });
        expect(coffre.contenu, isEmpty);
      });
    }
  });

  group('5. modifie pendant que l ancien envoi part', () {
    /// Un cahier garde, un depart retenu au serveur, la page ouverte.
    Future<(_Serveur, _Coffre, Completer<void>)> enVol(
      WidgetTester tester,
    ) async {
      final _Coffre coffre = _Coffre();
      final _Serveur serveur = _Serveur()..coupe = true;
      final ProviderContainer c = await _onglet(tester, serveur, coffre);
      await _fini(tester, c.confirmer('s1'));
      c.dispose();
      serveur.coupe = false;
      final Completer<void> porte = serveur.porte = Completer<void>();
      await _ouvrir(tester, serveur, coffre);
      expect(serveur.demandes, <String>['s1', 's1']);
      await _toucher(tester, 'e1', ReponsePoint.aRenforcer);
      return (serveur, coffre, porte);
    }

    testWidgets('« Envoyer » pendant le depart : il corrige, sans accuser un '
        'autre appareil', (WidgetTester tester) async {
      final (_Serveur serveur, _Coffre coffre, Completer<void> porte) =
          await enVol(tester);
      await tester.tap(_cle('point-seance-envoyer'));
      await tester.pump();
      porte.complete();
      await stabiliser(tester);
      expect(serveur.ecrits, hasLength(2));
      expect(serveur.ecrits.last.correction, isTrue);
      expect(serveur.ecrits.last.reponses['e1'], ReponsePoint.aRenforcer);
      expect(_avis(tester), isNot(t.pointSeance.refusDejaEnvoye));
      expect(coffre.contenu, isEmpty);
    });

    testWidgets('sans « Envoyer » : les changements restent a l ecran, en '
        'correction', (WidgetTester tester) async {
      final (_Serveur serveur, _Coffre coffre, Completer<void> porte) =
          await enVol(tester);
      porte.complete();
      await stabiliser(tester);
      expect(serveur.ecrits, hasLength(1));
      expect(_cle('point-seance-envoye'), findsOneWidget);
      expect(coffre.contenu.keys, <String>['a/brouillons/s1']);
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(serveur.ecrits.last.correction, isTrue);
      expect(serveur.ecrits.last.reponses['e1'], ReponsePoint.aRenforcer);
      expect(coffre.contenu, isEmpty);
    });
  });

  group('6. deja envoye', () {
    testWidgets('l essai d avant etait arrive, sa reponse perdue : le suivant '
        'le corrige', (WidgetTester tester) async {
      final _Coffre coffre = _Coffre();
      final _Serveur serveur = _Serveur()..perdre = true;
      final ProviderContainer c = await _onglet(tester, serveur, coffre);
      await _fini(tester, c.confirmer('s1'));
      final SortEnvoi sort = await _fini(
        tester,
        c.confirmer('s1', _aRenforcer),
      );
      expect(sort, isA<EnvoiRecu>());
      expect(serveur.ecrits.last.correction, isTrue);
      expect(serveur.ecrits.last.reponses, _aRenforcer);
    });

    testWidgets('l essai d avant n est jamais arrive, un autre appareil a '
        'envoye : rien n est recouvert', (WidgetTester tester) async {
      final _Serveur serveur = _Serveur()..coupe = true;
      final ProviderContainer c = await _onglet(tester, serveur, _Coffre());
      await _fini(tester, c.confirmer('s1'));
      serveur
        ..coupe = false
        ..ailleurs.add('s1');
      final Object? refus = await _fini(
        tester,
        c
            .confirmer('s1', _aRenforcer)
            .then<Object?>((SortEnvoi s) => s, onError: (Object e) => e),
      );
      expect((refus! as EchecPointSeance).refus, RefusPoint.dejaEnvoye);
      expect(serveur.ecrits, isEmpty);
    });

    test('un serveur sans le cahier : garde, jamais l ancien chemin', () async {
      final List<String> appels = <String>[];
      final PointSeanceSupabase port = PointSeanceSupabase(
        SupabaseClient(
          'https://exemple.test',
          'cle',
          httpClient: MockClient((http.Request r) async {
            appels.add(r.url.pathSegments.last);
            return http.Response(
              jsonEncode(<String, String>{'code': 'PGRST202', 'message': 'x'}),
              404,
              request: r,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }),
        ),
      );
      await expectLater(
        port.envoyer('s1', _acquis, envoiId: 'u'),
        throwsA(
          isA<EchecPointSeance>().having(
            (EchecPointSeance e) => e.refus,
            'refus',
            RefusPoint.reseau,
          ),
        ),
      );
      expect(appels, <String>['cahier_envoyer']);
    });
  });

  group('refuse au depart automatique', () {
    testWidgets('le brouillon ne s ecrit pas : l envoi reste sur l appareil', (
      WidgetTester tester,
    ) async {
      final _Coffre coffre = _Coffre();
      final _Serveur serveur = _Serveur()..coupe = true;
      final ProviderContainer c = await _onglet(tester, serveur, coffre);
      await _fini(tester, c.confirmer('s1'));
      serveur
        ..coupe = false
        ..refuser = RefusPoint.presentsChanges;
      coffre.plein = true;
      await _fini(tester, c.envois.reessayer());
      expect(coffre.contenu.keys, <String>['a/envois/s1']);
      expect(c.read(brouillonsPointProvider)['s1']?.reponses, _acquis);
    });

    testWidgets('ce que la personne a repris depuis l emporte', (
      WidgetTester tester,
    ) async {
      final _Coffre coffre = _Coffre();
      final _Serveur serveur = _Serveur()..coupe = true;
      final ProviderContainer c = await _onglet(tester, serveur, coffre);
      await _fini(tester, c.confirmer('s1'));
      unawaited(
        c.brouillons.garder(
          's1',
          const BrouillonPoint(correction: false, reponses: _aRenforcer),
        ),
      );
      serveur
        ..coupe = false
        ..refuser = RefusPoint.presentsChanges;
      await _fini(tester, c.envois.reessayer());
      expect(c.read(brouillonsPointProvider)['s1']?.reponses, _aRenforcer);
      expect(coffre.contenu.keys, <String>['a/brouillons/s1']);
    });
  });

  testWidgets('deconnexion pendant un envoi : rien ne se reecrit apres le '
      'vidage', (WidgetTester tester) async {
    final _Coffre coffre = _Coffre();
    final _Serveur serveur = _Serveur()..coupe = true;
    final ProviderContainer c = await _onglet(tester, serveur, coffre);
    await _fini(tester, c.confirmer('s1'));
    serveur
      ..coupe = false
      ..refuser = RefusPoint.presentsChanges;
    final Completer<void> porte = serveur.porte = Completer<void>();
    final Future<Object?> depart = c.envois.reessayer();
    await tester.pump();
    await _fini(tester, c.envois.fermer());
    await _fini(tester, c.brouillons.fermer());
    await _fini(tester, coffre.vider('a'));
    porte.complete();
    await _fini(tester, depart);
    expect(coffre.contenu, isEmpty);
  });

  testWidgets('une ecriture lente finit apres la deconnexion : rien ne reste', (
    WidgetTester tester,
  ) async {
    final _Coffre coffre = _Coffre();
    final ProviderContainer c = await _onglet(tester, _Serveur(), coffre);
    final Completer<void> lenteur = coffre.lenteur = Completer<void>();
    unawaited(
      c.brouillons.garder(
        's1',
        const BrouillonPoint(correction: false, reponses: _acquis),
      ),
    );
    await tester.pump();
    await _fini(tester, c.brouillons.fermer());
    await _fini(tester, coffre.vider('a'));
    lenteur.complete();
    await tester.pump(const Duration(seconds: 1));
    expect(coffre.contenu, isEmpty);
  });

  testWidgets('un autre onglet a pose plus recent : l ancien parti ne '
      'l efface pas, il part a son tour', (WidgetTester tester) async {
    final _Coffre coffre = _Coffre();
    final _Serveur serveur = _Serveur()..coupe = true;
    final ProviderContainer un = await _onglet(tester, serveur, coffre);
    await _fini(tester, un.confirmer('s2'));
    serveur.coupe = false;
    final Completer<void> porte = serveur.porte = Completer<void>();
    final Future<Object?> depart = un.envois.reessayer();
    await tester.pump();
    // Posee pendant que l'ancienne est en route.
    coffre.contenu['a/envois/s2'] = jsonEncode(
      EnvoiCahier(
        id: 'autre-onglet',
        seanceId: 's2',
        correction: true,
        reponses: _aRenforcer,
        le: DateTime.now().add(const Duration(seconds: 5)),
      ).versJson(),
    );
    porte.complete();
    await _fini(tester, depart);
    await tester.pump();
    await tester.pump();
    expect(coffre.contenu.keys, <String>['a/envois/s2']);
    expect(un.read(envoisCahierProvider)['s2']?.id, 'autre-onglet');
    await _fini(tester, un.envois.reessayer());
    await tester.pump();
    expect(coffre.contenu, isEmpty);
    expect(serveur.ecrits.last.reponses, _aRenforcer);
  });

  testWidgets('session expiree, un autre compte prend l appareil : il ne voit '
      'rien, sa sortie n efface rien, et A retrouve tout', (
    WidgetTester tester,
  ) async {
    final _Coffre coffre = _Coffre();
    final _Serveur serveur = _Serveur()..coupe = true;
    final _Session session = _Session('a');
    final ProviderContainer c = await _onglet(
      tester,
      serveur,
      coffre,
      session: session,
    );
    for (final String s in <String>['s1', 's2', 's3', 's4']) {
      await _fini(tester, c.confirmer(s));
    }
    session.passerA('b');
    await tester.pump();
    await tester.pump();
    expect(c.read(envoisCahierProvider), isEmpty);
    await _fini(tester, c.confirmer('s1', _aRenforcer));
    await _fini(tester, coffre.vider('b'));
    expect(coffre.contenu.keys, hasLength(4));
    session.passerA('a');
    await tester.pump();
    await _fini(tester, c.envois.relire());
    expect(c.read(envoisCahierProvider).keys, <String>{'s1', 's2', 's3', 's4'});
    expect(c.read(envoisCahierProvider)['s1']!.reponses, _acquis);
  });

  testWidgets(
    'garde plus de trois jours : il ne part pas seul, la page demande '
    'de le relire, puis il part',
    (WidgetTester tester) async {
      final _Coffre coffre = _Coffre();
      coffre.contenu['a/envois/s1'] = jsonEncode(
        EnvoiCahier(
          id: 'vieux',
          seanceId: 's1',
          correction: false,
          reponses: _aRenforcer,
          le: DateTime.now().subtract(
            AppDelais.departSeulMax + const Duration(hours: 1),
          ),
        ).versJson(),
      );
      final _Serveur serveur = _Serveur();
      await _ouvrir(tester, serveur, coffre);
      await tester.pump(AppDelais.nouvelEssaiCahier * 2);
      expect(serveur.demandes, isEmpty);
      expect(find.text(t.pointSeance.ancien), findsOneWidget);
      await tester.tap(_cle('point-seance-envoyer'));
      await stabiliser(tester);
      expect(serveur.ecrits.single.reponses['e1'], ReponsePoint.aRenforcer);
      expect(coffre.contenu, isEmpty);
    },
  );
}
