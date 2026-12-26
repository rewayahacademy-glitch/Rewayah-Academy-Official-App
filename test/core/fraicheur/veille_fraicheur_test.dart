// Fiche « Fraicheur et notifications » (27/10/2026), lignes 1, 2, 4, 5, 6,
// 8, 9 : la veille de fraicheur suit la personne connectee, et chaque signal
// du serveur fait relire la famille concernee, sans geste. Au retour du
// reseau, elle se reabonne et relit tout.
//
// Le port est un faux canal pilote par le test : aucun Supabase. Les lectures
// observees sont deux ports reels de l'application, remplaces par des faux
// qui comptent leurs appels.

import 'dart:async';
import 'dart:math' as math;

// Livre avec flutter_test, comme dans les autres essais.
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/communications/visibilite_onglet.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/fraicheur/port_veille.dart';
import 'package:rewayah_academy/core/fraicheur/veille_fraicheur.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/observabilite/supervision.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart'
    show historiqueSeancesProvider;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart'
    show maProgressionProvider;
import 'package:rewayah_academy/core/suivi/port_messages_academie.dart';
import 'package:rewayah_academy/core/tc_parcours/student_concern.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart'
    show classesMembreProvider;

import '../../features/com_annonces/faux_annonces.dart';
import '../../support/harnais.dart' show FauxServiceEnseignant;

class _SourcePilotee implements SourceSession {
  _SourcePilotee(this.flux);

  final StreamController<SessionState> flux;

  @override
  Stream<SessionState> etats() => flux.stream;

  @override
  Future<void> rafraichir() async {}
}

class _VeillePilotee implements PortVeille {
  /// Ce que le serveur repond au repli, et combien de fois il est interroge.
  bool repond = true;
  int sondes = 0;

  @override
  Future<bool> serveurRepond() async {
    sondes++;
    return repond;
  }

  final List<StreamController<SignalVeille>> ecoutes =
      <StreamController<SignalVeille>>[];

  /// Le nombre d'ecoutes fermees par l'application.
  int fermees = 0;

  @override
  Stream<SignalVeille> ecouter() {
    // Ferme par l'application a l'annulation (compte dans [fermees]).
    // ignore: close_sinks
    final StreamController<SignalVeille> c = StreamController<SignalVeille>();
    c.onCancel = () {
      fermees++;
    };
    ecoutes.add(c);
    return c.stream;
  }

  /// Emet un signal sur la derniere ecoute ouverte.
  void signaler(SignalVeille signal) => ecoutes.last.add(signal);
}

class _ReseauPilote implements ServiceReseau {
  // Ferme dans `tearDown`.
  // ignore: close_sinks
  final StreamController<bool> flux = StreamController<bool>.broadcast();

  @override
  Stream<bool> horsLigne() => flux.stream;
}

/// Un hasard toujours nul.
class _SansHasard implements math.Random {
  const _SansHasard();

  @override
  int nextInt(int max) => 0;

  @override
  double nextDouble() => 0;

  @override
  bool nextBool() => false;
}

/// Une visibilite pilotee (vue par defaut).
class _VisibilitePilotee implements PortVisibilite {
  // Ferme dans `tearDown`.
  // ignore: close_sinks
  final StreamController<bool> flux = StreamController<bool>.broadcast();
  bool vue = true;

  @override
  bool get visible => vue;

  @override
  Stream<bool> changements() => flux.stream;

  Future<void> changer(bool v) async {
    vue = v;
    flux.add(v);
    await pumpEventQueue();
  }
}

/// Compte les lectures des classes.
class _ClassesComptees implements PortClassesFoyer {
  int lectures = 0;

  @override
  Future<List<ClasseFoyer>> classesDe(String eleveId) async {
    lectures++;
    return const <ClasseFoyer>[];
  }

  @override
  Future<ClasseFoyer?> classe({
    required String groupeId,
    required String eleveId,
  }) async => null;
}

/// Compte les lectures des seances.
class _SeancesComptees implements PortSeancesFamille {
  int lectures = 0;

  @override
  Future<SeanceFamille?> prochaine(String eleveId) async {
    lectures++;
    return null;
  }

  @override
  Future<SeanceFamille?> derniere(String eleveId) async => null;

  @override
  Future<List<SeanceFamille>> historique({
    String? eleveId,
    DateTimeRange? periode,
  }) async => const <SeanceFamille>[];

  @override
  Future<SeanceFamille?> seance(String seanceId, {String? eleveId}) async =>
      null;

  @override
  Future<List<SeanceFamille>> planning({
    required String groupeId,
    required String eleveId,
    required DateTimeRange periode,
  }) async => const <SeanceFamille>[];

  @override
  Future<DateTime> maintenantServeurUtc() async => DateTime.utc(2026, 10, 27);

  @override
  Stream<SeanceFamille> suivre(String seanceId, {String? eleveId}) =>
      const Stream<SeanceFamille>.empty();
}

/// Compte les lectures des annonces d'une classe et des messages de
/// l'academie.
class _AnnoncesEtMessages extends FauxAnnonces implements PortMessagesAcademie {
  int annonces = 0;
  int messages = 0;

  @override
  Future<AnnoncesDeLaClasse> annoncesDeClasse(
    String classeId, {
    String? curseur,
  }) {
    annonces++;
    return super.annoncesDeClasse(classeId, curseur: curseur);
  }

  @override
  Future<PageCurseur<ResumeFamilleSignalement>> page({
    String? eleveId,
    String? curseur,
  }) async {
    messages++;
    return const PageCurseur<ResumeFamilleSignalement>.vide();
  }
}

/// Les pages de « A terminer » demandees, dans l'ordre.
class _EnseignantCompte extends FauxServiceEnseignant {
  final List<String?> pages = <String?>[];

  @override
  Future<PageATerminer> aTerminer({String? curseur}) {
    pages.add(curseur);
    return super.aTerminer(curseur: curseur);
  }
}

/// L'accueil de l'eleve en Interface guidee, qui compte ses lectures.
class _AccueilCompte implements PortAccueilAccessibilite {
  int lectures = 0;

  @override
  Future<DonneesAccueilAccessibilite> lire() async {
    lectures++;
    return const DonneesAccueilAccessibilite(
      prenom: 'Fixture',
      tutoiement: true,
      espace: null,
    );
  }
}

void main() {
  late StreamController<SessionState> session;
  late _VeillePilotee veille;
  late _ReseauPilote reseau;
  late _ClassesComptees classes;
  late _SeancesComptees seances;
  late _AccueilCompte accueil;
  late _VisibilitePilotee visibilite;
  late ProviderContainer conteneur;

  Future<void> connecter(String? profil) async {
    session.add(
      profil == null
          ? const SessionState.deconnecte()
          : SessionState(resolue: true, profileId: profil),
    );
    await pumpEventQueue();
  }

  Future<void> signaler(SignalVeille signal) async {
    veille.signaler(signal);
    await pumpEventQueue();
  }

  setUp(() {
    session = StreamController<SessionState>.broadcast();
    veille = _VeillePilotee();
    reseau = _ReseauPilote();
    classes = _ClassesComptees();
    seances = _SeancesComptees();
    accueil = _AccueilCompte();
    visibilite = _VisibilitePilotee();
    conteneur = ProviderContainer(
      overrides: <Override>[
        portVisibiliteProvider.overrideWithValue(visibilite),
        sourceSessionProvider.overrideWithValue(_SourcePilotee(session)),
        portVeilleProvider.overrideWithValue(veille),
        serviceReseauProvider.overrideWithValue(reseau),
        portClassesFoyerProvider.overrideWithValue(classes),
        portSeancesFamilleProvider.overrideWithValue(seances),
        portAccueilAccessibiliteProvider.overrideWithValue(accueil),
      ],
    );
    // Comme dans l'application : la session, la veille et les lectures des
    // ecrans sont gardees vivantes.
    conteneur
      ..listen(sessionProvider, (_, _) {})
      ..listen(veilleFraicheurProvider, (_, _) {})
      ..listen(classesMembreProvider('e1'), (_, _) {})
      ..listen(prochaineSeanceProvider('e1'), (_, _) {})
      ..listen(donneesAccueilAccessibiliteProvider, (_, _) {});
  });

  tearDown(() async {
    conteneur.dispose();
    await session.close();
    await reseau.flux.close();
    await visibilite.flux.close();
  });

  test('aucune veille sans personne connectee', () async {
    await pumpEventQueue();
    expect(veille.ecoutes, isEmpty);
  });

  test(
    'la veille s ouvre a la connexion et se ferme a la deconnexion',
    () async {
      await connecter('p1');
      expect(veille.ecoutes, hasLength(1));
      expect(veille.fermees, 0);

      await connecter(null);
      expect(veille.fermees, 1);
      expect(veille.ecoutes, hasLength(1));
    },
  );

  test('lignes 4, 5, 6, 8 : un changement des classes fait relire les classes seulement', () async {
    await connecter('p1');
    final int classesAvant = classes.lectures;
    final int seancesAvant = seances.lectures;

    for (final String table in <String>[
      'groupes',
      'groupe_membres',
      'groupe_creneaux',
    ]) {
      final int c = classes.lectures;
      await signaler(ChangementTable(table));
      expect(classes.lectures, c + 1, reason: table);
    }
    expect(classes.lectures, classesAvant + 3);
    expect(seances.lectures, seancesAvant);
  });

  test(
    'ligne 9 : un changement des seances fait relire les seances seulement',
    () async {
      await connecter('p1');
      final int classesAvant = classes.lectures;
      final int seancesAvant = seances.lectures;

      await signaler(const ChangementTable('sessions'));

      expect(seances.lectures, seancesAvant + 1);
      expect(classes.lectures, classesAvant);
    },
  );

  // Relecteur de la PR 1116 : « La derniere fois », la page et le chemin
  // restaient figes jusqu'a la relance.
  test(
    '« La derniere fois », la page et le chemin suivent une seance',
    () async {
      int historiques = 0;
      int progressions = 0;
      final ProviderContainer app = ProviderContainer(
        overrides: <Override>[
          portVisibiliteProvider.overrideWithValue(visibilite),
          sourceSessionProvider.overrideWithValue(_SourcePilotee(session)),
          portVeilleProvider.overrideWithValue(veille),
          serviceReseauProvider.overrideWithValue(reseau),
          historiqueSeancesProvider('e1').overrideWith((Ref _) async {
            historiques++;
            return null;
          }),
          maProgressionProvider('e1').overrideWith((Ref _) async {
            progressions++;
            return null;
          }),
        ],
      );
      addTearDown(app.dispose);
      app
        ..listen(sessionProvider, (_, _) {})
        ..listen(veilleFraicheurProvider, (_, _) {})
        ..listen(historiqueSeancesProvider('e1'), (_, _) {})
        ..listen(maProgressionProvider('e1'), (_, _) {});
      await connecter('p1');
      final (int h, int p) = (historiques, progressions);
      for (final StreamController<SignalVeille> ecoute in veille.ecoutes) {
        ecoute.add(const ChangementTable('sessions'));
      }
      await pumpEventQueue();
      expect((historiques, progressions), (h + 1, p + 1));
    },
  );

  // Lues une fois, elles restaient figees : la notification menait a une liste
  // sans ce qu'elle annoncait (25/12/2026).
  test('une notification relit les annonces de la classe et les messages de '
      'l academie', () async {
    final _AnnoncesEtMessages source = _AnnoncesEtMessages();
    final ProviderContainer app = ProviderContainer(
      overrides: <Override>[
        portVisibiliteProvider.overrideWithValue(visibilite),
        sourceSessionProvider.overrideWithValue(_SourcePilotee(session)),
        portVeilleProvider.overrideWithValue(veille),
        serviceReseauProvider.overrideWithValue(reseau),
        portAnnoncesProvider.overrideWithValue(source),
        portMessagesAcademieProvider.overrideWithValue(source),
      ],
    );
    addTearDown(app.dispose);
    app
      ..listen(sessionProvider, (_, _) {})
      ..listen(veilleFraicheurProvider, (_, _) {});
    final messages = messagesAcademieProvider((eleveId: 'e1', curseur: null));
    final annonces = annoncesDeClasseProvider((classeId: 'c1', curseur: null));
    await connecter('p1');
    // Ouvertes, puis quittees.
    app
      ..listen(messages, (_, _) {}).close()
      ..listen(annonces, (_, _) {}).close();
    await pumpEventQueue();
    expect((source.annonces, source.messages), (1, 1));

    // Rouvertes sans rien de neuf : rien a relire.
    app
      ..listen(messages, (_, _) {}).close()
      ..listen(annonces, (_, _) {}).close();
    await pumpEventQueue();
    expect((source.annonces, source.messages), (1, 1));

    for (final StreamController<SignalVeille> ecoute in veille.ecoutes) {
      ecoute.add(const ChangementTable('notifications'));
    }
    await pumpEventQueue();
    app
      ..listen(messages, (_, _) {})
      ..listen(annonces, (_, _) {});
    await pumpEventQueue();
    expect((source.annonces, source.messages), (2, 2));
  });

  // « A terminer » : la premiere page, celle de l'accueil, reste ; une seance
  // qui change (elle vient de finir) la relit (25/12/2026).
  test('une seance qui finit relit « A terminer » de l enseignant', () async {
    final _EnseignantCompte enseignant = _EnseignantCompte();
    final ProviderContainer app = ProviderContainer(
      overrides: <Override>[
        portVisibiliteProvider.overrideWithValue(visibilite),
        sourceSessionProvider.overrideWithValue(_SourcePilotee(session)),
        portVeilleProvider.overrideWithValue(veille),
        serviceReseauProvider.overrideWithValue(reseau),
        serviceEnseignantProvider.overrideWithValue(enseignant),
      ],
    );
    addTearDown(app.dispose);
    app
      ..listen(sessionProvider, (_, _) {})
      ..listen(veilleFraicheurProvider, (_, _) {});
    Future<void> ouvrirPuisQuitter(String? curseur) async {
      app.listen(aTerminerProvider(curseur), (_, _) {}).close();
      await pumpEventQueue();
    }

    await connecter('p1');
    await ouvrirPuisQuitter(null);
    await ouvrirPuisQuitter(null);
    expect(enseignant.pages, <String?>[null], reason: 'gardee');
    await ouvrirPuisQuitter('20');
    await ouvrirPuisQuitter('20');
    expect(enseignant.pages, <String?>[null, '20', '20'], reason: 'oubliee');

    for (final StreamController<SignalVeille> ecoute in veille.ecoutes) {
      ecoute.add(const ChangementTable('sessions'));
    }
    await pumpEventQueue();
    await ouvrirPuisQuitter(null);
    expect(enseignant.pages, <String?>[null, '20', '20', null]);
  });

  // Appareil appaire : l'accueil de l'eleve en Interface guidee suit lui aussi
  // les classes et les seances.
  test(
    'un changement des seances ou des classes relit l accueil guide',
    () async {
      await connecter('p1');
      final int avant = accueil.lectures;
      await signaler(const ChangementTable('sessions'));
      expect(accueil.lectures, avant + 1);
      await signaler(const ChangementTable('groupe_membres'));
      expect(accueil.lectures, avant + 2);
    },
  );

  test('une erreur du canal ne coupe pas la veille', () async {
    await connecter('p1');
    veille.ecoutes.last.addError(const ErreurCanalVeille('channelError'));
    await pumpEventQueue();
    final int seancesAvant = seances.lectures;
    await signaler(const ChangementTable('sessions'));
    expect(seances.lectures, seancesAvant + 1);
  });

  // Alertes du 22/12/2026 : un telephone en veille coupe le canal, qui revient
  // seul ; soixante-dix alertes en un jour cachaient les vraies erreurs.
  test('un canal qui revient ne previent personne ; un canal qui reste coupe '
      'previent une seule fois', () {
    final List<Map<String, Object?>> dits = <Map<String, Object?>>[];
    Supervision.temoin =
        (
          String genre,
          String categorie,
          String message,
          Map<String, Object?> d,
        ) {
          if (categorie == 'veille') dits.add(d);
        };
    addTearDown(() => Supervision.temoin = null);
    fakeAsync((FakeAsync temps) {
      // Un conteneur ne dans le temps simule : ses minuteries le suivent.
      final StreamController<SessionState> qui =
          StreamController<SessionState>.broadcast();
      final _VeillePilotee canal = _VeillePilotee();
      final ProviderContainer app = ProviderContainer(
        overrides: <Override>[
          portVisibiliteProvider.overrideWithValue(_VisibilitePilotee()),
          sourceSessionProvider.overrideWithValue(_SourcePilotee(qui)),
          portVeilleProvider.overrideWithValue(canal),
          serviceReseauProvider.overrideWithValue(_ReseauPilote()),
        ],
      )..listen(veilleFraicheurProvider, (_, _) {});
      qui.add(const SessionState(resolue: true, profileId: 'p1'));
      temps.elapse(const Duration(seconds: 1));

      void erreur() {
        canal.ecoutes.last.addError(const ErreurCanalVeille('channelError'));
        temps.flushMicrotasks();
      }

      canal.ecoutes.last.add(const CanalRejoint());
      temps.flushMicrotasks();
      erreur();
      erreur();
      temps.elapse(const Duration(seconds: 5));
      canal.ecoutes.last.add(const CanalRejoint());
      temps.elapse(const Duration(minutes: 1));
      expect(dits, isEmpty);

      erreur();
      temps.elapse(const Duration(minutes: 1));
      erreur();
      temps.elapse(const Duration(minutes: 1));
      expect(dits.single['statut'], 'channelError');
      app.dispose();
      unawaited(qui.close());
    });
  });

  test('une table inconnue ne fait rien relire', () async {
    await connecter('p1');
    final int classesAvant = classes.lectures;
    final int seancesAvant = seances.lectures;

    await signaler(const ChangementTable('audit_logs'));

    expect(classes.lectures, classesAvant);
    expect(seances.lectures, seancesAvant);
  });

  test('ligne 1 : le canal (re)joint fait tout relire', () async {
    await connecter('p1');
    final int classesAvant = classes.lectures;
    final int seancesAvant = seances.lectures;

    await signaler(const CanalRejoint());

    expect(classes.lectures, classesAvant + 1);
    expect(seances.lectures, seancesAvant + 1);
  });

  test(
    'ligne 2 : au retour du reseau, nouvelle ecoute et tout est relu',
    () async {
      await connecter('p1');
      reseau.flux.add(true);
      await pumpEventQueue();
      final int classesAvant = classes.lectures;
      final int seancesAvant = seances.lectures;
      expect(veille.ecoutes, hasLength(1));

      reseau.flux.add(false);
      await pumpEventQueue();

      expect(veille.ecoutes, hasLength(2));
      expect(veille.fermees, 1);
      expect(classes.lectures, classesAvant + 1);
      expect(seances.lectures, seancesAvant + 1);
    },
  );

  test('le passage en ligne sans coupure ne relit rien', () async {
    await connecter('p1');
    reseau.flux.add(false);
    await pumpEventQueue();
    final int classesAvant = classes.lectures;

    reseau.flux.add(false);
    await pumpEventQueue();

    expect(veille.ecoutes, hasLength(1));
    expect(classes.lectures, classesAvant);
  });

  test('PERF-C : onglet cache, le canal qui se rejoint en boucle ne relit '
      'rien ; le retour relit tout une fois', () async {
    await connecter('p1');
    await visibilite.changer(false);
    final int classesAvant = classes.lectures;
    final int seancesAvant = seances.lectures;

    // AVANT : chaque jointure relisait tout (dix jointures, dix lectures de
    // chaque famille ; en production, un candidat dont l'onglet restait
    // cache relisait ses notifications 15 a 21 fois par heure).
    for (int i = 0; i < 10; i++) {
      await signaler(const CanalRejoint());
    }
    expect(classes.lectures, classesAvant);
    expect(seances.lectures, seancesAvant);

    await visibilite.changer(true);
    expect(classes.lectures, classesAvant + 1);
    expect(seances.lectures, seancesAvant + 1);

    // Revenir encore ne relit rien de plus : rien n'a ete manque.
    await visibilite.changer(false);
    await visibilite.changer(true);
    expect(classes.lectures, classesAvant + 1);
  });

  test('PERF-C : onglet cache, un changement signale par le serveur reste '
      'relu tout de suite', () async {
    await connecter('p1');
    await visibilite.changer(false);
    final int classesAvant = classes.lectures;

    await signaler(const ChangementTable('groupe_membres'));

    expect(classes.lectures, classesAvant + 1);
  });

  // Une heure sans temps reel : la page ouverte doit apprendre une seance
  // annulee, sans jamais relire en plus du canal.
  group('repli quand le canal est absent', () {
    // Aucun hasard par defaut : chaque tic tombe a la minute.
    void enTempsSimule(
      void Function(
        FakeAsync temps,
        _VeillePilotee canal,
        _VisibilitePilotee vue,
        _ReseauPilote net,
        int Function() lectures,
      )
      essai, {
      math.Random hasard = const _SansHasard(),
    }) => fakeAsync((FakeAsync temps) {
      final StreamController<SessionState> qui =
          StreamController<SessionState>.broadcast();
      final _VeillePilotee canal = _VeillePilotee();
      final _VisibilitePilotee vue = _VisibilitePilotee();
      final _ReseauPilote net = _ReseauPilote();
      final _SeancesComptees lues = _SeancesComptees();
      final ProviderContainer app =
          ProviderContainer(
              overrides: <Override>[
                portVisibiliteProvider.overrideWithValue(vue),
                sourceSessionProvider.overrideWithValue(_SourcePilotee(qui)),
                portVeilleProvider.overrideWithValue(canal),
                serviceReseauProvider.overrideWithValue(net),
                portSeancesFamilleProvider.overrideWithValue(lues),
                hasardVeilleProvider.overrideWithValue(hasard),
              ],
            )
            ..listen(veilleFraicheurProvider, (_, _) {})
            ..listen(prochaineSeanceProvider('e1'), (_, _) {});
      qui.add(const SessionState(resolue: true, profileId: 'p1'));
      temps.elapse(const Duration(seconds: 1));
      essai(temps, canal, vue, net, () => lues.lectures);
      app.dispose();
      expect(temps.pendingTimers, isEmpty, reason: 'minuterie oubliee');
      unawaited(qui.close());
      unawaited(vue.flux.close());
      unawaited(net.flux.close());
    });

    test('canal rejoint : aucune relecture de plus, aucune sonde', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        canal.signaler(const CanalRejoint());
        temps.elapse(const Duration(seconds: 1));
        final int avant = lectures();
        temps.elapse(const Duration(hours: 1));
        expect(lectures(), avant);
        expect(canal.sondes, 0);
      });
    });

    test('canal absent : une relecture par minute ; rejoint, plus aucune', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        canal.signaler(const CanalRejoint());
        temps.elapse(const Duration(seconds: 1));
        final int avant = lectures();
        // Le client retente et echoue toutes les dix secondes : le tic prevu
        // n'est ni repousse ni double.
        for (int i = 0; i < 18; i++) {
          canal.ecoutes.last.addError(const ErreurCanalVeille('timedOut'));
          temps.elapse(const Duration(seconds: 10));
        }
        expect(lectures(), avant + 3);

        canal.signaler(const CanalRejoint());
        temps.elapse(const Duration(hours: 1));
        expect(lectures(), avant + 4);
        expect(canal.sondes, 3);
      });
    });

    test('le hasard decale chaque relecture de 0 a 30 s, jamais avant la '
        'minute', () {
      final Set<int> instants = <int>{};
      for (int graine = 0; graine < 5; graine++) {
        enTempsSimule((temps, canal, vue, net, lectures) {
          final int avant = lectures();
          int s = 0;
          while (lectures() == avant && s < 120) {
            temps.elapse(const Duration(seconds: 1));
            s++;
          }
          expect(s, inInclusiveRange(59, 91));
          instants.add(s);
        }, hasard: math.Random(graine));
      }
      expect(instants.length, greaterThan(2), reason: 'jamais tous ensemble');
    });

    test('le temps reel revient pour tous : chacun relit une fois, a son '
        'instant', () {
      final Set<int> instants = <int>{};
      for (int graine = 0; graine < 5; graine++) {
        enTempsSimule((temps, canal, vue, net, lectures) {
          canal.signaler(const CanalRejoint());
          temps.elapse(const Duration(minutes: 1));
          canal.ecoutes.last.addError(const ErreurCanalVeille('timedOut'));
          temps.elapse(const Duration(seconds: 1));
          final int avant = lectures();
          canal.signaler(const CanalRejoint());
          int s = 0;
          while (lectures() == avant && s < 60) {
            temps.elapse(const Duration(seconds: 1));
            s++;
          }
          expect(s, lessThanOrEqualTo(31));
          instants.add(s);
          temps.elapse(const Duration(hours: 1));
          expect(lectures(), avant + 1);
        }, hasard: math.Random(graine));
      }
      expect(instants.length, greaterThan(2), reason: 'jamais tous ensemble');
    });

    // Une erreur seule : le canal peut rester joint sans plus rien livrer, ou
    // etre ferme par le serveur, que le client ne rejoint jamais seul.
    for (final String statut in <String>['channelError', 'closed']) {
      test('$statut sans nouvelle jointure : un autre canal s ouvre, et le '
          'repli s arrete', () {
        enTempsSimule((temps, canal, vue, net, lectures) {
          canal.signaler(const CanalRejoint());
          temps.elapse(const Duration(minutes: 5));
          expect(canal.ecoutes, hasLength(1));
          canal.ecoutes.last.addError(ErreurCanalVeille(statut));
          temps.elapse(const Duration(seconds: 31));
          expect(canal.ecoutes, hasLength(2));
          expect(canal.fermees, 1);
          canal.signaler(const CanalRejoint());
          temps.elapse(const Duration(seconds: 1));
          final int avant = lectures();
          temps.elapse(const Duration(hours: 1));
          expect(lectures(), avant);
          expect(canal.sondes, 0);
          expect(canal.ecoutes, hasLength(2));
        });
      });
    }

    test('le canal reste ferme : relectures a la minute, reouvertures de plus '
        'en plus rares', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        final int avant = lectures();
        for (int m = 0; m < 60; m++) {
          canal.ecoutes.last.addError(const ErreurCanalVeille('closed'));
          temps.elapse(const Duration(minutes: 1));
        }
        expect(lectures() - avant, inInclusiveRange(59, 61));
        expect(canal.ecoutes.length, inInclusiveRange(5, 12));
      });
    });

    test('des retours repetes a l ecran : au plus une relecture par 10 s, la '
        'derniere jamais perdue', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        final int avant = lectures();
        for (int i = 0; i < 10; i++) {
          unawaited(vue.changer(false));
          temps.elapse(const Duration(milliseconds: 200));
          unawaited(vue.changer(true));
          temps.elapse(const Duration(milliseconds: 200));
        }
        expect(lectures(), avant + 1);
        temps.elapse(const Duration(seconds: 10));
        expect(lectures(), avant + 2);
      });
    });

    test('canal jamais rejoint depuis l ouverture : le repli prend', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        final int avant = lectures();
        temps.elapse(const Duration(minutes: 2));
        expect(lectures(), avant + 2);
      });
    });

    test('ecran cache : rien ; au retour, une relecture puis la cadence', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        final int avant = lectures();
        unawaited(vue.changer(false));
        temps.elapse(const Duration(hours: 3));
        expect(lectures(), avant);
        expect(canal.sondes, 0);
        unawaited(vue.changer(true));
        temps.elapse(const Duration(seconds: 1));
        expect(lectures(), avant + 1);
        temps.elapse(const Duration(minutes: 1));
        expect(lectures(), avant + 2);
      });
    });

    test('hors ligne : rien ; le retour du reseau reprend', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        net.flux.add(true);
        temps.flushMicrotasks();
        final int avant = lectures();
        temps.elapse(const Duration(hours: 1));
        expect(lectures(), avant);
        expect(canal.sondes, 0);
        net.flux.add(false);
        temps.elapse(const Duration(seconds: 1));
        expect(lectures(), avant + 1);
        temps.elapse(const Duration(minutes: 1));
        expect(lectures(), avant + 2);
      });
    });

    test('le temps reel revient, puis le reseau se coupe avant la relecture '
        'decalee : rien hors ligne, une seule relecture au retour', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        canal.signaler(const CanalRejoint());
        temps.elapse(const Duration(minutes: 1));
        canal.ecoutes.last.addError(const ErreurCanalVeille('timedOut'));
        temps.elapse(const Duration(seconds: 1));
        final int avant = lectures();
        canal.signaler(const CanalRejoint());
        net.flux.add(true);
        temps.elapse(const Duration(minutes: 1));
        expect(lectures(), avant);
        net.flux.add(false);
        temps.elapse(const Duration(seconds: 1));
        expect(lectures(), avant + 1);
      }, hasard: math.Random(1));
    });

    test('serveur muet : l ecran garde ce qu il montre', () {
      enTempsSimule((temps, canal, vue, net, lectures) {
        final int avant = lectures();
        canal.repond = false;
        temps.elapse(const Duration(minutes: 5));
        expect(lectures(), avant);
        expect(canal.sondes, 5, reason: 'une question par minute, pas plus');
        canal.repond = true;
        temps.elapse(const Duration(minutes: 1));
        expect(lectures(), avant + 1);
      });
    });
  });

  test('famillesPourSignal est pure et complete', () {
    expect(
      famillesPourSignal(const ChangementTable('groupes')),
      <FamilleLecture>{FamilleLecture.classes},
    );
    expect(
      famillesPourSignal(const ChangementTable('sessions')),
      <FamilleLecture>{FamilleLecture.seances},
    );
    expect(famillesPourSignal(const ChangementTable('x')), isEmpty);
    expect(
      famillesPourSignal(const CanalRejoint()),
      FamilleLecture.values.toSet(),
    );
    for (final String table in tablesVeillees) {
      expect(familleDeLaTable(table), isNotNull, reason: table);
    }
    for (final FamilleLecture famille in FamilleLecture.values) {
      expect(lecturesVeillees[famille], isNotEmpty, reason: famille.name);
    }
  });
}
