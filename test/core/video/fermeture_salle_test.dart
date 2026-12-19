// FERMETURE-SALLE (directeur, 11/11/2026, seconde moitie de SEC-1, journal
// D-018) : apres le depart de l'enseignant et un delai de grace, le serveur
// ferme le micro des eleves ; a la fin de la seance, il ferme la salle.
// L'application ne decide rien : elle demande au serveur de relire la regle
// aux deux moments utiles, et lit ce que LiveKit lui dit ensuite.

// fake_async est la dependance de flutter_test qui porte son horloge simulee
// (version fixee par le SDK) ; pubspec.yaml n'est pas modifie par ce lot.
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/fermeture_salle.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/vue_salle.dart';

AccesSalle _acces(String role, {bool publier = true, String jeton = 'jeton'}) =>
    AccesSalle.depuisJson(<String, dynamic>{
      'ws_url': 'wss://exemple',
      'token': jeton,
      'room_name': 'salle',
      'provider': 'cloud',
      'role': role,
      'expire_le': '2026-11-11T18:05:00Z',
      'capabilities': <String, dynamic>{
        'can_publish': true,
        'can_publish_video': false,
        'can_publish_data': role == 'teacher',
        'can_subscribe': true,
        'can_moderate': role == 'teacher',
        'hidden': false,
      },
      'publication_differee': !publier,
    }).pourLaDemande(seanceId: 'seance-1');

void main() {
  group('le micro ferme parce que l\'enseignant n\'est plus la', () {
    final AccesSalle ouvert = _acces('student');
    final AccesSalle ferme = ouvert.avecPublication(
      peutPublier: false,
      peutPublierVideo: false,
    );

    test('droit ouvert puis ferme, sans enseignant dans la salle : c\'est ce '
        'cas', () {
      expect(
        microFermeSansEnseignant(
          avant: ouvert,
          apres: ferme,
          enseignantPresent: false,
        ),
        isTrue,
      );
    });

    test('l\'enseignant est la (recitation d\'un camarade) : ce n\'est pas ce '
        'cas', () {
      expect(
        microFermeSansEnseignant(
          avant: ouvert,
          apres: ferme,
          enseignantPresent: true,
        ),
        isFalse,
      );
    });

    test('le droit etait deja ferme (attente avant le cours), ou il s\'ouvre : '
        'rien a dire', () {
      expect(
        microFermeSansEnseignant(
          avant: ferme,
          apres: ferme,
          enseignantPresent: false,
        ),
        isFalse,
      );
      expect(
        microFermeSansEnseignant(
          avant: ferme,
          apres: ouvert,
          enseignantPresent: false,
        ),
        isFalse,
      );
      expect(
        microFermeSansEnseignant(
          avant: null,
          apres: ferme,
          enseignantPresent: false,
        ),
        isFalse,
      );
    });
  });

  group('la salle fermee par le serveur ne se confond avec rien d\'autre', () {
    test('seule la salle supprimee compte ; ni l\'exclusion, ni la panne', () {
      expect(salleFermeeParLeServeur(lk.DisconnectReason.roomDeleted), isTrue);
      for (final lk.DisconnectReason? raison in <lk.DisconnectReason?>[
        null,
        lk.DisconnectReason.participantRemoved,
        lk.DisconnectReason.duplicateIdentity,
        lk.DisconnectReason.clientInitiated,
        lk.DisconnectReason.signalClose,
        lk.DisconnectReason.serverShutdown,
        lk.DisconnectReason.unknown,
      ]) {
        expect(salleFermeeParLeServeur(raison), isFalse, reason: '$raison');
      }
    });

    test('la salle supprimee reste un echec pour les ecrans, sans reprise '
        'automatique, et le moteur ne la dit fermee qu\'apres coup', () {
      expect(
        LiveKitSessionProvider.issueDeconnexion(
          lk.DisconnectReason.roomDeleted,
        ),
        (etat: EtatSalle.echec, ailleurs: false),
      );
      // Rentrer seul dans une salle que le serveur vient de fermer, ce serait
      // rentrer contre sa decision.
      expect(repriseSansGestePermise(lk.DisconnectReason.roomDeleted), isFalse);
      expect(LiveKitSessionProvider().salleFermee, isFalse);
    });

    test('la cause « seance terminee » ne se reessaie pas, a la difference de '
        '« votre enseignant vous a fait sortir »', () {
      expect(CauseImpasse.seanceTerminee.seReessaye, isFalse);
      expect(CauseImpasse.retire.seReessaye, isTrue);
    });
  });

  group('les phrases', () {
    setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    test('en francais : celles du directeur', () {
      expect(
        t.salle.fermeture.sansEnseignantTitre,
        'Votre enseignant n\'est plus dans la salle',
      );
      expect(
        t.salle.fermeture.microFerme,
        'Votre micro est fermé jusqu\'à son retour.',
      );
      expect(
        t.salle.fermeture.sansEnseignantTitreTutoie,
        'Ton enseignant n\'est plus dans la salle',
      );
      expect(
        t.salle.fermeture.microFermeTutoie,
        'Ton micro est fermé jusqu\'à son retour.',
      );
      expect(t.salle.fermeture.seanceTerminee, 'La séance est terminée.');
      // Distincte de la phrase d'une exclusion par l'enseignant.
      expect(t.salle.fermeture.seanceTerminee, isNot(t.salle.retire));
    });

    test('en arabe : traduites, jamais le francais recopie', () async {
      final List<String> fr = <String>[
        t.salle.fermeture.sansEnseignantTitre,
        t.salle.fermeture.microFerme,
        t.salle.fermeture.seanceTerminee,
        t.salle.fermeture.seanceTermineeDetail,
      ];
      await LocaleSettings.setLocale(AppLocale.ar);
      final List<String> ar = <String>[
        t.salle.fermeture.sansEnseignantTitre,
        t.salle.fermeture.microFerme,
        t.salle.fermeture.seanceTerminee,
        t.salle.fermeture.seanceTermineeDetail,
      ];
      for (int i = 0; i < fr.length; i++) {
        expect(ar[i], isNot(fr[i]));
        expect(RegExp('[A-Za-z]').hasMatch(ar[i]), isFalse, reason: ar[i]);
      }
    });
  });

  group('la reponse du serveur a la verification', () {
    test('le temps restant se lit ; toute autre forme ne donne rien', () {
      expect(resteAvantEcheance(<String, dynamic>{'reste_s': 117}), 117);
      expect(resteAvantEcheance(<String, dynamic>{'reste_s': 0}), 0);
      expect(resteAvantEcheance(<String, dynamic>{'reste_s': null}), isNull);
      expect(resteAvantEcheance(<String, dynamic>{'reste_s': -3}), isNull);
      expect(resteAvantEcheance(<String, dynamic>{'reste_s': '12'}), isNull);
      expect(resteAvantEcheance(<String, dynamic>{}), isNull);
      expect(resteAvantEcheance(null), isNull);
      expect(resteAvantEcheance('texte'), isNull);
    });
  });

  group('la veille : l\'enseignant n\'est plus dans la salle', () {
    test('elle demande la verification apres cinq secondes, puis a '
        'l\'echeance que le serveur annonce', () {
      fakeAsync((FakeAsync temps) {
        final List<AccesSalle> demandes = <AccesSalle>[];
        final List<int?> reponses = <int?>[117, null];
        final VeilleFermeture veille = VeilleFermeture((AccesSalle a) async {
          demandes.add(a);
          return reponses[demandes.length - 1];
        });
        final AccesSalle acces = _acces('student');
        veille.observer(acces: acces, enseignantPresent: true);
        temps.elapse(const Duration(minutes: 5));
        expect(demandes, isEmpty, reason: 'enseignant present : rien');

        veille.observer(acces: acces, enseignantPresent: false);
        temps.elapse(const Duration(seconds: 4));
        expect(demandes, isEmpty);
        temps.elapse(const Duration(seconds: 1));
        expect(demandes, hasLength(1));
        // Le serveur a dit : encore 117 secondes.
        temps.elapse(const Duration(seconds: 118));
        expect(demandes, hasLength(1));
        temps.elapse(const Duration(seconds: 1));
        expect(demandes, hasLength(2));
        veille.arreter();
      });
    });

    test('l\'enseignant revient avant l\'echeance : plus aucune demande', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          return 117;
        });
        final AccesSalle acces = _acces('student');
        veille.observer(acces: acces, enseignantPresent: false);
        temps.elapse(const Duration(seconds: 5));
        expect(demandes, 1);
        veille.observer(acces: acces, enseignantPresent: true);
        temps.elapse(const Duration(minutes: 10));
        expect(demandes, 1);
        veille.arreter();
      });
    });

    test('le serveur a ferme le micro (le droit arrive ferme) : la veille se '
        'tait', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          return 0;
        });
        final AccesSalle acces = _acces('student');
        veille.observer(acces: acces, enseignantPresent: false);
        temps.elapse(const Duration(seconds: 5));
        expect(demandes, 1);
        veille.observer(
          acces: acces.avecPublication(
            peutPublier: false,
            peutPublierVideo: false,
          ),
          enseignantPresent: false,
        );
        temps.elapse(const Duration(minutes: 10));
        expect(demandes, 1);
        veille.arreter();
      });
    });

    test('un eleve qui attend avant le cours (droit ferme), un enseignant, un '
        'tuteur : rien n\'est demande', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          return null;
        });
        for (final AccesSalle acces in <AccesSalle>[
          _acces('student', publier: false),
          _acces('teacher'),
          _acces('guardian_observer'),
        ]) {
          veille.observer(acces: acces, enseignantPresent: false);
          temps.elapse(const Duration(minutes: 5));
        }
        expect(demandes, 0);
        veille.arreter();
      });
    });

    test('une panne du serveur n\'arrete rien : la demande est refaite', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          throw StateError('serveur muet');
        });
        veille.observer(acces: _acces('student'), enseignantPresent: false);
        temps.elapse(const Duration(seconds: 5));
        expect(demandes, 1);
        temps.elapse(VeilleFermeture.ecartSansReponse);
        expect(demandes, 2);
        veille.arreter();
        temps.elapse(const Duration(minutes: 10));
        expect(demandes, 2, reason: 'sortie de la salle : plus rien');
      });
    });
  });

  group('la veille : la fin du depassement autorise', () {
    test('rien avant ; une demande juste apres ; puis une par minute tant que '
        'la salle reste ouverte', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final DateTime debut = DateTime.utc(2026, 11, 11, 12);
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          return null;
        }, maintenant: () => debut.add(temps.elapsed));
        // L'enseignant aussi demande : la regle vaut pour toute la salle.
        veille.observer(acces: _acces('teacher'), enseignantPresent: false);
        veille.finPorteUtc = debut.add(const Duration(minutes: 10));
        temps.elapse(const Duration(minutes: 10));
        expect(demandes, 0);
        temps.elapse(VeilleFermeture.margeFin);
        expect(demandes, 1);
        temps.elapse(VeilleFermeture.ecartApresLaFin);
        expect(demandes, 2);
        // Salle fermee : le moteur sort.
        veille.arreter();
        temps.elapse(const Duration(minutes: 10));
        expect(demandes, 2);
      });
    });

    test('FERMETURE-15 : demandee trop tot (horloge en avance), la '
        'verification revient a l\'heure que le serveur annonce', () {
      fakeAsync((FakeAsync temps) {
        final List<Duration> instants = <Duration>[];
        final DateTime debut = DateTime.utc(2026, 11, 11, 12);
        int appels = 0;
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          instants.add(temps.elapsed);
          appels++;
          // Premier appel : le serveur dit qu'il reste 3 s avant la coupure.
          return appels == 1 ? 3 : null;
        }, maintenant: () => debut.add(temps.elapsed));
        veille.observer(acces: _acces('student'), enseignantPresent: true);
        veille.finPorteUtc = debut.add(const Duration(minutes: 1));
        temps.elapse(const Duration(minutes: 1) + VeilleFermeture.margeFin);
        expect(instants, <Duration>[
          const Duration(minutes: 1) + VeilleFermeture.margeFin,
        ]);
        temps.elapse(const Duration(seconds: 3) + VeilleFermeture.margeFin);
        expect(instants.length, 2, reason: 'redemandee a l\'heure annoncee');
        veille.arreter();
      });
    });

    test('FERMETURE-15 (revue du 04/12) : apres la coupure, des dizaines de '
        'reconstructions qui reposent la meme heure a quelques microsecondes '
        'pres ne declenchent qu\'une demande par periode', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final DateTime debut = DateTime.utc(2026, 11, 11, 12);
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          return null;
        }, maintenant: () => debut.add(temps.elapsed));
        veille.observer(acces: _acces('teacher'), enseignantPresent: true);
        final DateTime fin = debut.add(const Duration(minutes: 1));
        veille.finPorteUtc = fin;
        temps.elapse(const Duration(minutes: 1) + VeilleFermeture.margeFin);
        expect(demandes, 1);
        // Trente secondes de reconstructions, une par seconde, chacune avec
        // l'heure convertie a nouveau (ecart de quelques microsecondes).
        for (int i = 1; i <= 30; i++) {
          veille.finPorteUtc = fin.add(Duration(microseconds: i * 37));
          temps.elapse(const Duration(seconds: 1));
        }
        expect(demandes, 1, reason: 'aucune demande de plus dans la periode');
        temps.elapse(VeilleFermeture.ecartApresLaFin);
        expect(demandes, 2, reason: 'une demande par minute');
        veille.arreter();
      });
    });

    test('sans fin connue, ou hors salle : aucune demande', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final DateTime debut = DateTime.utc(2026, 11, 11, 12);
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          return null;
        }, maintenant: () => debut.add(temps.elapsed));
        veille.observer(acces: _acces('teacher'), enseignantPresent: false);
        temps.elapse(const Duration(hours: 2));
        expect(demandes, 0, reason: 'fin inconnue');
        veille.observer(acces: null, enseignantPresent: false);
        veille.finPorteUtc = debut;
        temps.elapse(const Duration(hours: 1));
        expect(demandes, 0, reason: 'hors salle');
      });
    });
  });

  group('FERMETURE-15, point 10 : un refus definitif arrete tout', () {
    test('le 403 de verifier_salle : definitif seulement sur un motif de la '
        'liste blanche ; sans motif, motif inconnu, acces suspendu, compte '
        'invalide, reseau, 5xx, 409 et 401 sont passagers', () {
      expect(
        refusDefinitifDeVerification(403, <String, dynamic>{
          'error': 'acces a la salle refuse',
          'motif': 'terminee',
          'salle': 'ouverte',
        }),
        isTrue,
      );
      for (final String motif in motifsDefinitifs) {
        expect(
          refusDefinitifDeVerification(403, <String, dynamic>{'motif': motif}),
          isTrue,
          reason: motif,
        );
      }
      expect(
        motifsDefinitifs,
        containsAll(<String>[
          'terminee',
          'annulee',
          'seance_reportee',
          'non_inscrit',
          'sorti',
          'observation_terminee',
          'acces_perdu',
          'titulaire_entre',
          'remplacant_entre',
          // H28 (19/12/2026) : la seance confiee a un autre enseignant ne
          // revient pas au remplacant parti.
          'confiee_autre',
        ]),
      );
      expect(refusDefinitifDeVerification(403, null), isFalse);
      expect(
        refusDefinitifDeVerification(403, '<html>403 Forbidden</html>'),
        isFalse,
        reason: 'corps d\'une passerelle',
      );
      for (final String motif in <String>[
        motifPasEncoreOuverte,
        'acces_suspendu',
        'compte_invalide',
        'motif_inconnu',
      ]) {
        expect(
          refusDefinitifDeVerification(403, <String, dynamic>{'motif': motif}),
          isFalse,
          reason: motif,
        );
      }
      for (final int statut in <int>[401, 409, 500, 502, 503]) {
        expect(
          refusDefinitifDeVerification(statut, <String, dynamic>{
            'motif': 'terminee',
          }),
          isFalse,
        );
      }
    });

    test('un 403 sans motif : personne ne sort, la demande est refaite avec '
        'recul', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        int fins = 0;
        final DateTime debut = DateTime.utc(2026, 12, 3, 16);
        // Le service rend `null` sur un 403 qui n'est pas definitif.
        final VeilleFermeture veille = VeilleFermeture(
          (AccesSalle _) async {
            demandes++;
            return null;
          },
          maintenant: () => debut.add(temps.elapsed),
        )..surFinDefinitive = () => fins++;
        veille.observer(acces: _acces('teacher'), enseignantPresent: true);
        veille.finPorteUtc = debut;
        temps.elapse(VeilleFermeture.margeFin);
        expect(demandes, 1);
        temps.elapse(VeilleFermeture.ecartApresLaFin);
        expect(demandes, 2);
        temps.elapse(VeilleFermeture.ecartApresLaFin);
        expect(demandes, 2, reason: 'recul : deux minutes cette fois');
        temps.elapse(VeilleFermeture.ecartApresLaFin);
        expect(demandes, 3);
        expect(fins, 0, reason: 'personne ne sort');
        veille.arreter();
      });
    });

    test('un 403 « seance close » a la coupure : zero nouvelle demande, '
        'jamais, et le moteur est prevenu une fois', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        int fins = 0;
        final DateTime debut = DateTime.utc(2026, 12, 3, 16);
        final VeilleFermeture veille = VeilleFermeture(
          (AccesSalle _) async {
            demandes++;
            throw const FinDefinitiveSalle('terminee');
          },
          maintenant: () => debut.add(temps.elapsed),
        )..surFinDefinitive = () => fins++;
        final AccesSalle acces = _acces('teacher');
        veille.observer(acces: acces, enseignantPresent: true);
        veille.finPorteUtc = debut.add(const Duration(minutes: 1));
        temps.elapse(const Duration(minutes: 1) + VeilleFermeture.margeFin);
        expect(demandes, 1);
        expect(fins, 1);
        // Trois heures et demie, comme la seance 05deefe6 du 03/12.
        temps.elapse(const Duration(hours: 3, minutes: 30));
        expect(demandes, 1, reason: 'zero nouvelle demande');
        // Meme une sortie puis une nouvelle entree dans la meme seance ne
        // redemande rien.
        veille.arreter();
        veille.observer(acces: acces, enseignantPresent: false);
        veille.finPorteUtc = debut;
        temps.elapse(const Duration(hours: 1));
        expect(demandes, 1);
        expect(fins, 1);
        veille.arreter();
      });
    });

    test('revue adverse (I) : sorti, puis readmis avec un nouveau jeton : '
        'la veille reprend pour cette seance', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        bool refuser = true;
        final DateTime debut = DateTime.utc(2026, 12, 3, 16);
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          if (refuser) throw const FinDefinitiveSalle('sorti');
          return null;
        }, maintenant: () => debut.add(temps.elapsed));
        veille.observer(acces: _acces('student'), enseignantPresent: false);
        temps.elapse(const Duration(seconds: 6));
        expect(demandes, 1);
        // Le meme jeton : toujours rien.
        veille.observer(acces: _acces('student'), enseignantPresent: true);
        veille.observer(acces: _acces('student'), enseignantPresent: false);
        temps.elapse(const Duration(minutes: 2));
        expect(demandes, 1);
        // Readmis : un nouveau jeton pour la meme seance.
        refuser = false;
        veille.observer(acces: null, enseignantPresent: false);
        veille.observer(
          acces: _acces('student', jeton: 'jeton-readmis'),
          enseignantPresent: false,
        );
        temps.elapse(const Duration(seconds: 6));
        expect(demandes, 2, reason: 'la veille reprend apres la readmission');
        veille.arreter();
      });
    });

    test('l\'eleve sans enseignant recoit le meme refus : zero nouvelle '
        'demande', () {
      fakeAsync((FakeAsync temps) {
        int demandes = 0;
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          demandes++;
          throw const FinDefinitiveSalle();
        });
        veille.observer(acces: _acces('student'), enseignantPresent: false);
        temps.elapse(const Duration(hours: 2));
        expect(demandes, 1);
        veille.arreter();
      });
    });

    test('revue adverse (C) : apres un echec, un evenement de LiveKit ne '
        'relance pas la demande avant le recul', () {
      fakeAsync((FakeAsync temps) {
        final List<Duration> instants = <Duration>[];
        final DateTime debut = DateTime.utc(2026, 12, 3, 16);
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          instants.add(temps.elapsed);
          throw StateError('503');
        }, maintenant: () => debut.add(temps.elapsed));
        veille.observer(acces: _acces('teacher'), enseignantPresent: true);
        veille.finPorteUtc = debut;
        temps.elapse(const Duration(seconds: 2));
        expect(instants, hasLength(1));
        // Une rafale d'evenements pendant les 59 secondes du recul.
        for (int i = 0; i < 50; i++) {
          veille.observer(acces: _acces('teacher'), enseignantPresent: true);
          temps.elapse(const Duration(seconds: 1));
        }
        expect(instants, hasLength(1));
        temps.elapse(const Duration(seconds: 10));
        expect(instants, hasLength(2));
        veille.arreter();
      });
    });

    test('une panne passagere : recul progressif, plafond, puis silence', () {
      fakeAsync((FakeAsync temps) {
        final List<Duration> instants = <Duration>[];
        final DateTime debut = DateTime.utc(2026, 12, 3, 16);
        final VeilleFermeture veille = VeilleFermeture((AccesSalle _) async {
          instants.add(temps.elapsed);
          throw StateError('503');
        }, maintenant: () => debut.add(temps.elapsed));
        veille.observer(acces: _acces('teacher'), enseignantPresent: true);
        veille.finPorteUtc = debut;
        temps.elapse(const Duration(hours: 4));
        final List<Duration> ecarts = <Duration>[
          for (int i = 1; i < instants.length; i++)
            instants[i] - instants[i - 1],
        ];
        expect(instants, hasLength(VeilleFermeture.demandesSansReponseMax));
        // Revue adverse du 04/12 (C) : 8 echecs, puis 100 evenements de
        // participants (chacun repasse par observer) : 0 nouvelle demande.
        for (int i = 0; i < 100; i++) {
          veille.observer(
            acces: _acces('teacher'),
            enseignantPresent: i.isEven,
          );
          temps.elapse(const Duration(seconds: 1));
        }
        temps.elapse(const Duration(hours: 1));
        expect(instants, hasLength(VeilleFermeture.demandesSansReponseMax));
        expect(ecarts.first, VeilleFermeture.ecartApresLaFin);
        expect(ecarts[1], VeilleFermeture.ecartApresLaFin * 2);
        expect(ecarts.last, VeilleFermeture.plafondRecul);
        for (int i = 1; i < ecarts.length; i++) {
          expect(ecarts[i] >= ecarts[i - 1], isTrue);
          expect(ecarts[i] <= VeilleFermeture.plafondRecul, isTrue);
        }
        veille.arreter();
      });
    });
  });
}
