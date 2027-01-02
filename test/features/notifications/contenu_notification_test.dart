// Fiche « Fraicheur et notifications », ligne 13 : chaque evenement a sa
// phrase, en francais et en arabe ; la portee (soi, foyer, classe) et l'heure
// locale changent la phrase ; un evenement inconnu a un titre de repli lisible
// et ne fait rien planter.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

const List<String> _nouveaux = <String>[
  'classe_creee',
  'enseignant_change',
  'eleve_inscrit',
  'eleve_retire',
  'creneau_change',
  'seance_annulee',
  'seance_deplacee',
  'enseignante_absente',
  'classe_supprimee',
];

Map<String, dynamic> _ligne(
  String evenement, {
  Map<String, dynamic> params = const <String, dynamic>{},
  String destination = '/eleve',
}) => <String, dynamic>{
  'id': 'n-$evenement',
  'evenement': evenement,
  'params': params,
  'destination': destination,
  'cree_le': '2026-10-27T10:00:00Z',
  'lu_le': null,
};

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('contenuNotificationPour', () {
    test('chaque evenement connu a une phrase FR et AR, jamais le repli', () {
      for (final AppLocale locale in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        LocaleSettings.setLocale(locale);
        final String repli = t.notifications.evenements.inconnu;
        for (final String evenement in evenementsNotificationConnus) {
          final String titre = contenuNotificationPour(
            evenement,
            const <String, dynamic>{},
          ).titre;
          expect(titre.trim(), isNotEmpty, reason: '$locale $evenement');
          expect(titre, isNot(repli), reason: '$locale $evenement');
          // Jamais de tiret long ni d'identifiant.
          expect(titre.contains('—'), isFalse, reason: evenement);
        }
      }
    });

    test('les nouveaux evenements sont rendus et menent a leur ecran', () {
      for (final String evenement in _nouveaux) {
        final NotificationTuteur n = notificationDepuis(
          _ligne(evenement),
          titrePour: contenuNotificationPour,
        );
        expect(n.titre, isNotEmpty, reason: evenement);
        expect(n.destination, '/eleve', reason: evenement);
        expect(n.type, isNot(TypeNotification.autre), reason: evenement);
        expect(n.lue, isFalse);
      }
    });

    test('la portee choisit la phrase : l eleve, le tuteur, l enseignante', () {
      final e = t.notifications.evenements;
      String pour(String evenement, String portee) => contenuNotificationPour(
        evenement,
        <String, dynamic>{'portee': portee},
      ).titre;
      expect(pour('classe_creee', 'soi'), e.classeCreeeSoi);
      expect(pour('classe_creee', 'foyer'), e.classeCreeeFoyer);
      expect(pour('classe_creee', 'classe'), e.classeCreeeClasse);
      expect(pour('classe_creee', 'autre'), e.classeCreee);
      expect(pour('eleve_inscrit', 'soi'), e.eleveInscritSoi);
      expect(pour('eleve_inscrit', 'foyer'), e.eleveInscritFoyer);
      expect(pour('eleve_inscrit', 'classe'), e.eleveInscritClasse);
      expect(pour('eleve_retire', 'foyer'), e.eleveRetireFoyer);
      expect(pour('classe_supprimee', 'soi'), e.classeSupprimeeSoi);
      expect(pour('classe_supprimee', 'classe'), e.classeSupprimeeClasse);
      expect(pour('enseignant_affecte', 'classe'), e.enseignantAffecteClasse);
      // La ligne de c11bis, sans portee, garde sa phrase d'avant.
      expect(pour('enseignant_affecte', ''), e.enseignantAffecte);
      expect(
        contenuNotificationPour(
          'enseignant_affecte',
          const <String, dynamic>{},
        ).titre,
        e.enseignantAffecte,
      );
    });

    test(
      'l heure locale de la seance entre dans la phrase quand elle est la',
      () {
        final String avec = contenuNotificationPour(
          'seance_annulee',
          <String, dynamic>{'debut_local': '2026-11-06T18:00:00'},
        ).titre;
        expect(avec, contains('18:00'));
        expect(avec, isNot(t.notifications.evenements.seanceAnnulee));
        expect(
          contenuNotificationPour(
            'seance_annulee',
            const <String, dynamic>{},
          ).titre,
          t.notifications.evenements.seanceAnnulee,
        );
        // Une heure illisible : la phrase sans heure, jamais une erreur.
        expect(
          contenuNotificationPour('seance_deplacee', <String, dynamic>{
            'debut_local': 'pas une date',
          }).titre,
          t.notifications.evenements.seanceDeplacee,
        );
        expect(quandDepuis(const <String, dynamic>{}), isNull);
      },
    );

    test('un evenement inconnu est dit par le repli, jamais perdu', () {
      final NotificationContenu contenu = contenuNotificationPour(
        'evenement_de_demain',
        const <String, dynamic>{},
      );
      expect(contenu.titre, t.notifications.evenements.inconnu);
      final List<NotificationTuteur> liste = notificationsDepuis(<dynamic>[
        _ligne('evenement_de_demain'),
        _ligne('classe_creee'),
      ], titrePour: contenuNotificationPour);
      expect(liste, hasLength(2));
      expect(liste.first.type, TypeNotification.autre);
      expect(liste.first.titre, t.notifications.evenements.inconnu);
    });

    test(
      'la classe d un eleve du foyer est une destination, pas une autre',
      () {
        const String classe =
            '/tuteur/classes/f27b0000-0000-0000-0000-000000000201';
        expect(destinationNotificationAutorisee(classe), isTrue);
        expect(destinationNotificationAutorisee('$classe/planning'), isTrue);
        expect(destinationNotificationAutorisee('$classe/travail'), isFalse);
        expect(
          destinationNotificationAutorisee('/tuteur/classes/pas-un-uuid'),
          isFalse,
        );
        expect(destinationNotificationAutorisee('/eleve'), isTrue);
        expect(destinationNotificationAutorisee('/enseignant/journee'), isTrue);
        expect(
          destinationNotificationAutorisee('https://exemple.org'),
          isFalse,
        );
        expect(destinationNotificationAutorisee(null), isFalse);
      },
    );
  });

  group('seance_terminee', () {
    const Map<String, dynamic> base = <String, dynamic>{
      'classe': 'Classe Al-Fajr',
      'debut_local': '2026-11-01T18:00:00',
    };
    String titre(Map<String, dynamic> params) => contenuNotificationPour(
      'seance_terminee',
      <String, dynamic>{...base, ...params},
    ).titre.replaceAll('\u00a0', ' ');

    test(
      'enseignant : presents au pluriel slang, 0, 1 et 2, FR et AR',
      () async {
        final Map<AppLocale, List<String>> attendus = <AppLocale, List<String>>{
          AppLocale.fr: <String>[
            '0 élève présent sur 3.',
            '1 élève présent sur 3.',
            '2 élèves présents sur 3.',
          ],
          AppLocale.ar: <String>[
            'الطلاب الحاضرون: \u20680\u2069 من أصل \u20683\u2069.',
            'الطلاب الحاضرون: \u20681\u2069 من أصل \u20683\u2069.',
            'الطلاب الحاضرون: \u20682\u2069 من أصل \u20683\u2069.',
          ],
        };
        for (final MapEntry<AppLocale, List<String>> e in attendus.entries) {
          await LocaleSettings.setLocale(e.key);
          for (int n = 0; n <= 2; n++) {
            final String texte = titre(<String, dynamic>{
              'portee': 'classe',
              'presents': n,
              'inscrits': 3,
              'cahier_depose': false,
            });
            expect(texte, contains(e.value[n]), reason: '${e.key} $n');
            // Personne n'est venu : aucun point n'est attendu.
            expect(
              texte.contains(
                t.notifications.evenements.seanceTermineeCahierAttend,
              ),
              n > 0,
            );
          }
        }
      },
    );

    test('enseignant, personne n est venu : aucun point n est reclame', () {
      final String texte = texteSeanceTerminee(
        <String, dynamic>{'presents': 0, 'inscrits': 3, 'cahier_depose': false},
        'classe',
        null,
      );
      expect(texte, contains('0 élève présent sur 3.'));
      expect(
        texte,
        isNot(contains(t.notifications.evenements.seanceTermineeCahierAttend)),
      );
    });

    test('enseignant, un eleve passe trop peu de temps : le serveur n attend '
        'aucun point, l avis non plus', () {
      final String texte = texteSeanceTerminee(
        <String, dynamic>{
          'presents': 1,
          'inscrits': 3,
          'cahier_depose': false,
          'sans_point': true,
        },
        'classe',
        null,
      );
      expect(texte, contains('1 élève présent sur 3.'));
      expect(
        texte,
        isNot(contains(t.notifications.evenements.seanceTermineeCahierAttend)),
      );
    });

    test('enseignant : cahier deja depose', () {
      final String texte = titre(<String, dynamic>{
        'portee': 'classe',
        'presents': 2,
        'inscrits': 2,
        'cahier_depose': true,
      });
      expect(
        texte,
        'La séance de Classe Al-Fajr du ${quandDepuis(base)!.replaceAll('\u00a0', ' ')} '
        'est terminée. 2 élèves présents sur 2. Votre point de fin de séance est envoyé.',
      );
    });

    test('eleve et tuteur : le Travail a preparer selon le partage', () {
      for (final String portee in <String>['soi', 'foyer']) {
        final String partage = titre(<String, dynamic>{
          'portee': portee,
          'travail_etat': 'partage',
          'travail': 'Réviser la page 5',
        });
        expect(partage, endsWith('Travail à préparer : Réviser la page 5'));
        final String aucun = titre(<String, dynamic>{
          'portee': portee,
          'travail_etat': 'aucun',
        });
        expect(aucun, endsWith('Aucun travail à préparer.'));
        // Partage ferme : rien n'est dit du travail, jamais « aucun ».
        final String ferme = titre(<String, dynamic>{
          'portee': portee,
          'travail_etat': 'non_partage',
        });
        expect(ferme, endsWith('est terminée.'));
        expect(ferme, isNot(contains('travail')));
        expect(ferme, isNot(contains('Travail')));
      }
    });

    test('la ligne du serveur passe le filtre : nom de la Classe, comptes, '
        'cahier, travail ; jamais un identifiant', () {
      final NotificationTuteur enseignant = notificationDepuis(
        _ligne(
          'seance_terminee',
          destination: '/enseignant/journee',
          params: <String, dynamic>{
            'groupe_id': '00000000-0000-0000-0000-000000000001',
            'session_id': '00000000-0000-0000-0000-000000000002',
            'portee': 'classe',
            'classe': 'Classe Al-Fajr',
            'debut_local': '2026-11-01T18:00:00',
            'presents': 1,
            'inscrits': 1,
            'cahier_depose': true,
          },
        ),
        titrePour: contenuNotificationPour,
      );
      final String titreEnseignant = enseignant.titre.replaceAll('\u00a0', ' ');
      expect(titreEnseignant, contains('Classe Al-Fajr'));
      expect(titreEnseignant, contains('1 élève présent sur 1.'));
      expect(
        titreEnseignant,
        endsWith('Votre point de fin de séance est envoyé.'),
      );
      expect(titreEnseignant, isNot(contains('0000')));

      final NotificationTuteur eleve = notificationDepuis(
        _ligne(
          'seance_terminee',
          params: <String, dynamic>{
            'session_id': '00000000-0000-0000-0000-000000000002',
            'portee': 'soi',
            'classe': 'Classe Al-Fajr',
            'debut_local': '2026-11-01T18:00:00',
            'travail_etat': 'partage',
            'travail': 'Réviser la page 5',
          },
        ),
        titrePour: contenuNotificationPour,
      );
      expect(
        eleve.titre.replaceAll('\u00a0', ' '),
        endsWith('Travail à préparer : Réviser la page 5'),
      );
    });

    test('elision devant un nom de Classe qui commence par une voyelle', () {
      final String texte = contenuNotificationPour(
        'seance_terminee',
        const <String, dynamic>{
          'portee': 'soi',
          'classe': 'Al-Fajr',
          'debut_local': '2026-11-01T18:00:00',
        },
      ).titre;
      expect(texte, startsWith("La séance d'Al-Fajr du "));
    });

    test('sans classe ni heure : la phrase generale, jamais un code', () {
      final String texte = contenuNotificationPour(
        'seance_terminee',
        const <String, dynamic>{'portee': 'soi'},
      ).titre;
      expect(texte, t.notifications.evenements.seanceTerminee);
      expect(texte, isNot(contains('seance_terminee')));
    });
  });

  group('FN-115b : remboursement et contestation', () {
    test('la famille et la direction ne lisent pas la meme phrase', () {
      final e = t.notifications.evenements;
      expect(
        contenuNotificationPour(
          'remboursement_effectue',
          const <String, dynamic>{'portee': 'foyer'},
        ).titre,
        e.remboursementEffectue,
      );
      expect(
        contenuNotificationPour(
          'remboursement_effectue',
          const <String, dynamic>{'portee': 'direction'},
        ).titre,
        e.remboursementEffectueDirection,
      );
      expect(
        contenuNotificationPour('litige_ouvert', const <String, dynamic>{
          'portee': 'foyer',
        }).titre,
        e.litigeOuvert,
      );
      expect(
        contenuNotificationPour('litige_ouvert', const <String, dynamic>{
          'portee': 'direction',
        }).titre,
        e.litigeOuvertDirection,
      );
    });

    test('la cloture dit l issue a la famille', () {
      final e = t.notifications.evenements;
      expect(
        contenuNotificationPour('litige_clos', const <String, dynamic>{
          'portee': 'foyer',
          'issue': 'gagne',
        }).titre,
        e.litigeClosGagne,
      );
      expect(
        contenuNotificationPour('litige_clos', const <String, dynamic>{
          'portee': 'foyer',
          'issue': 'perdu',
        }).titre,
        e.litigeClosPerdu,
      );
      expect(
        contenuNotificationPour('litige_clos', const <String, dynamic>{
          'portee': 'direction',
          'issue': 'perdu',
        }).titre,
        e.litigeClosDirection,
      );
    });

    test('H1-TER : un remboursement refuse par Stripe dit sa cause a la '
        'direction, la phrase generale sinon', () {
      final p = t.push1.evenements;
      String titre(Map<String, dynamic> params) => contenuNotificationPour(
        'remboursement_echec',
        <String, dynamic>{'portee': 'direction', ...params},
      ).titre;
      expect(
        titre(const <String, dynamic>{'cause': 'expired_or_canceled_card'}),
        p.remboursementEchecCause.carteExpiree,
      );
      expect(
        titre(const <String, dynamic>{'cause': 'lost_or_stolen_card'}),
        p.remboursementEchecCause.cartePerdue,
      );
      expect(
        titre(const <String, dynamic>{
          'cause': 'charge_for_pending_refund_disputed',
        }),
        p.remboursementEchecCause.contestation,
      );
      expect(
        titre(const <String, dynamic>{'cause': 'insufficient_funds'}),
        p.remboursementEchecCause.soldeInsuffisant,
      );
      expect(
        titre(const <String, dynamic>{'cause': 'declined'}),
        p.remboursementEchecCause.refuse,
      );
      expect(
        titre(const <String, dynamic>{'cause': 'merchant_request'}),
        p.remboursementEchecCause.annule,
      );
      expect(
        titre(const <String, dynamic>{'cause': 'canceled'}),
        p.remboursementEchecCause.annule,
      );
      // Sans cause (refus a l'envoi) ou cause inconnue : la phrase generale,
      // jamais le code de Stripe.
      expect(titre(const <String, dynamic>{}), p.remboursementEchec);
      expect(
        titre(const <String, dynamic>{'cause': 'unknown'}),
        p.remboursementEchec,
      );
      expect(
        titre(const <String, dynamic>{'cause': 'nouvelle_cause'}),
        isNot(contains('nouvelle_cause')),
      );
    });

    test(
      'une suspension dit sa cause : remboursement, contestation ou impaye',
      () {
        final e = t.notifications.evenements;
        expect(
          contenuNotificationPour(
            'acces_suspendu_paiement',
            const <String, dynamic>{'cause': 'remboursement'},
          ).titre,
          e.accesSuspenduRemboursement,
        );
        expect(
          contenuNotificationPour(
            'acces_suspendu_paiement',
            const <String, dynamic>{'cause': 'litige'},
          ).titre,
          e.accesSuspenduLitige,
        );
        expect(
          contenuNotificationPour(
            'acces_suspendu_paiement',
            const <String, dynamic>{},
          ).titre,
          e.accesSuspenduPaiement,
        );
      },
    );
  });

  test('SALLE-2 : l\'entretien, candidat et direction, veille ou 15 minutes, '
      'heure locale ; la destination est permise', () {
    final n = t.recrutement.entretien.notifications;
    const Map<String, dynamic> soi = <String, dynamic>{
      'portee': 'soi',
      'debut_local': '2026-11-12T10:00',
    };
    final String quand = quandDepuis(soi)!;
    expect(
      contenuNotificationPour('entretien_reserve', soi).titre,
      n.reserveQuand(quand: quand),
    );
    expect(
      contenuNotificationPour('entretien_rappel', <String, dynamic>{
        ...soi,
        'sorte': 'veille',
      }).titre,
      n.veilleQuand(quand: quand),
    );
    expect(
      contenuNotificationPour('entretien_rappel', <String, dynamic>{
        ...soi,
        'sorte': 'quinze',
      }).titre,
      n.quinze,
    );
    expect(contenuNotificationPour('entretien_tenu', soi).titre, n.tenu);
    expect(
      contenuNotificationPour('entretien_a_replanifier', soi).titre,
      n.aReplanifier,
    );
    expect(
      contenuNotificationPour('entretien_reserve', const <String, dynamic>{
        'portee': 'direction',
      }).titre,
      n.reserveDirection,
    );
    expect(
      contenuNotificationPour('entretien_rappel', const <String, dynamic>{
        'portee': 'direction',
        'sorte': 'quinze',
      }).titre,
      n.rappelDirection,
    );
    expect(destinationNotificationAutorisee('/attente/entretien'), isTrue);
    expect(
      destinationNotificationAutorisee('/admin/personnes/candidatures'),
      isTrue,
    );
    // La cause seule, a ceux qui menaient l'entretien.
    for (final (String cause, String texte) in <(String, String)>[
      ('refus', n.annuleRefus),
      ('retrait', n.annuleRetrait),
      ('pause', n.annulePause),
      ('autre', n.annule),
    ]) {
      expect(
        contenuNotificationPour('entretien_annule', <String, dynamic>{
          'portee': 'direction',
          'cause': cause,
        }).titre,
        texte,
      );
    }
    for (final String e in <String>[
      'entretien_reserve',
      'entretien_rappel',
      'entretien_tenu',
      'entretien_a_replanifier',
      'entretien_annule',
    ]) {
      expect(evenementsNotificationConnus, contains(e));
    }
  });

  group('HORLOGE-ET-LIEU : l annonce du changement d heure', () {
    const Map<String, dynamic> un = <String, dynamic>{
      'portee': 'soi',
      'motif': 'changement_heure',
      'palier': 'j14',
      'date_changement': '2027-03-28',
      'changements': <Map<String, dynamic>>[
        <String, dynamic>{
          'jour_avant': 3,
          'avant': '19:00',
          'jour_apres': 3,
          'apres': '20:00',
        },
      ],
    };

    test('un cours : l heure exacte avant et apres, le jour du changement', () {
      expect(
        contenuNotificationPour('creneau_change', un).titre,
        'À partir du dimanche 28 mars 2027, votre cours du mercredi passe '
        'de 19:00 à 20:00.',
      );
    });

    test('un tuteur lit le cours de la classe, sans nom d eleve', () {
      final String titre = contenuNotificationPour(
        'creneau_change',
        <String, dynamic>{...un, 'portee': 'foyer'},
      ).titre;
      expect(titre, contains('le cours de la classe du mercredi'));
      expect(titre, isNot(contains('votre cours')));
    });

    test('plusieurs cours : chaque jour avec ses deux heures', () {
      final String titre = contenuNotificationPour(
        'creneau_change',
        <String, dynamic>{
          ...un,
          'portee': 'classe',
          'changements': <Map<String, dynamic>>[
            <String, dynamic>{
              'jour_avant': 3,
              'avant': '19:00',
              'jour_apres': 3,
              'apres': '20:00',
            },
            <String, dynamic>{
              'jour_avant': 4,
              'avant': '18:00',
              'jour_apres': 4,
              'apres': '19:00',
            },
          ],
        },
      ).titre;
      expect(
        titre,
        'À partir du dimanche 28 mars 2027, l\'heure de vos cours change\u00a0: '
        'le mercredi de 19:00 à 20:00 ; le jeudi de 18:00 à 19:00.',
      );
    });

    test('en arabe, la meme annonce', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      final String titre = contenuNotificationPour('creneau_change', un).titre;
      expect(titre, contains('19:00'));
      expect(titre, contains('20:00'));
      expect(titre, isNot(contains('{')));
    });

    test('un changement de creneau ordinaire garde la phrase generale', () {
      expect(
        contenuNotificationPour('creneau_change', const <String, dynamic>{
          'portee': 'soi',
        }).titre,
        t.notifications.evenements.creneauChange,
      );
      // Une annonce illisible ne plante pas : la phrase generale.
      expect(
        contenuNotificationPour('creneau_change', const <String, dynamic>{
          'portee': 'soi',
          'motif': 'changement_heure',
          'changements': 'x',
        }).titre,
        t.notifications.evenements.creneauChange,
      );
    });

    // Le jour d'arrivee est dit quand le jour change.
    Map<String, dynamic> avecJours(
      int avant,
      String h1,
      int apres,
      String h2,
    ) => <String, dynamic>{
      ...un,
      'changements': <Map<String, dynamic>>[
        <String, dynamic>{
          'jour_avant': avant,
          'avant': h1,
          'jour_apres': apres,
          'apres': h2,
        },
      ],
    };

    test('le jour inchange : « du mercredi passe de 19:00 a 20:00 »', () {
      expect(
        contenuNotificationPour('creneau_change', un).titre,
        contains('du mercredi passe de 19:00 à 20:00'),
      );
    });

    test('le jour avance : « du dimanche 23:00 au lundi 00:00 »', () {
      expect(
        contenuNotificationPour(
          'creneau_change',
          avecJours(7, '23:00', 1, '00:00'),
        ).titre,
        contains('passe du dimanche 23:00 au lundi 00:00'),
      );
    });

    test('le jour recule : « du lundi 00:00 au dimanche 23:00 »', () {
      expect(
        contenuNotificationPour(
          'creneau_change',
          avecJours(1, '00:00', 7, '23:00'),
        ).titre,
        contains('passe du lundi 00:00 au dimanche 23:00'),
      );
    });

    test('plusieurs creneaux dont un change de jour', () {
      final String titre = contenuNotificationPour(
        'creneau_change',
        <String, dynamic>{
          ...un,
          'changements': <Map<String, dynamic>>[
            <String, dynamic>{
              'jour_avant': 3,
              'avant': '19:00',
              'jour_apres': 3,
              'apres': '20:00',
            },
            <String, dynamic>{
              'jour_avant': 7,
              'avant': '23:00',
              'jour_apres': 1,
              'apres': '00:00',
            },
          ],
        },
      ).titre;
      expect(titre, contains('le mercredi de 19:00 à 20:00'));
      expect(titre, contains('du dimanche 23:00 au lundi 00:00'));
    });

    test('une ancienne annonce, sans jour d arrivee : le jour d avant', () {
      expect(
        contenuNotificationPour('creneau_change', <String, dynamic>{
          ...un,
          'changements': <Map<String, dynamic>>[
            <String, dynamic>{
              'jour_avant': 3,
              'avant': '19:00',
              'apres': '20:00',
            },
          ],
        }).titre,
        contains('du mercredi passe de 19:00 à 20:00'),
      );
    });

    // « le cours reste a la meme heure a La Mecque » seulement si la classe y
    // est.
    test('classe a La Mecque : la phrase sur La Mecque', () {
      expect(
        contenuNotificationPour('creneau_change', <String, dynamic>{
          ...un,
          'academie': true,
        }).titre,
        endsWith(t.notifications.evenements.changementHeureMecque),
      );
    });

    test('classe pas a La Mecque : aucune phrase sur La Mecque', () {
      for (final bool academie in <bool>[false]) {
        expect(
          contenuNotificationPour('creneau_change', <String, dynamic>{
            ...un,
            'academie': academie,
          }).titre,
          isNot(contains('La Mecque')),
        );
      }
      expect(
        contenuNotificationPour('creneau_change', un).titre,
        isNot(contains('La Mecque')),
      );
    });

    // Une classe que la tache de nuit refuse de convertir previent la
    // direction.
    test('conversion refusee : la classe et la cause, en mots simples', () {
      final String titre = contenuNotificationPour(
        'creneau_change',
        <String, dynamic>{
          'motif': 'conversion_refusee',
          'classe': 'Classe des lionceaux',
          'cause': 'proche',
        },
      ).titre;
      expect(titre, contains('Classe des lionceaux'));
      expect(titre, contains('La Mecque'));
      expect(titre, contains('moins de 28 jours'));
      expect(titre, isNot(contains('HORLOGE')));
      // Les deux autres causes, et une cause inconnue : jamais de texte brut.
      for (final String cause in <String>['demi_heure', 'autre', 'x']) {
        final String t2 = contenuNotificationPour(
          'creneau_change',
          <String, dynamic>{
            'motif': 'conversion_refusee',
            'classe': 'Classe des lionceaux',
            'cause': cause,
          },
        ).titre;
        expect(t2, contains('Classe des lionceaux'), reason: cause);
        expect(t2, isNot(contains('HORLOGE')), reason: cause);
      }
    });
  });

  // La proposition de remplacement dit le jour et l'heure de la seance chez
  // l'enseignant (debut_local, migration 20261220300000) ; sans date, la phrase
  // d'avant.
  test('H23 : la proposition de remplacement dit le jour et l heure', () {
    final String avec = contenuNotificationPour(
      'remplacement_propose',
      <String, dynamic>{
        'session_id': 'b2300000-0000-0000-0000-000000000201',
        'debut_local': '2026-12-19T19:00:00',
      },
    ).titre;
    expect(avec, contains('19:00'));
    expect(avec, contains('19'));
    expect(avec, contains('décembre'));
    expect(avec, isNot(t.notifications.evenements.remplacementPropose));
    expect(
      contenuNotificationPour('remplacement_propose', const <String, dynamic>{
        'session_id': 'x',
      }).titre,
      t.notifications.evenements.remplacementPropose,
    );
    LocaleSettings.setLocale(AppLocale.ar);
    final String arabe = contenuNotificationPour(
      'remplacement_propose',
      <String, dynamic>{'debut_local': '2026-12-19T19:00:00'},
    ).titre;
    expect(arabe, contains('19:00'));
    expect(arabe, isNot(contains('{quand}')));
  });

  // Le remplacant retenu lit que la seance lui est confiee, avec le jour et
  // l'heure ; « maintenant » sans date ; l'equipe garde sa phrase ; « a La
  // Mecque » faute de fuseau.
  group('H25 : le remplacant retenu', () {
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    final evenements = t.notifications.evenements;
    test('seance a venir : confiee, avec le jour et l heure', () {
      final String titre = contenuNotificationPour(
        'remplacement_pris',
        <String, dynamic>{
          'session_id': 's',
          'portee': 'remplacant',
          'debut_local': '2026-12-19T19:00:00',
        },
      ).titre;
      expect(titre, contains('vous est confiée'));
      expect(titre, contains('19 décembre'));
      expect(titre, contains('19:00'));
      expect(titre, isNot(contains('La Mecque')));
      expect(
        contenuNotificationPour('remplacement_pris', <String, dynamic>{
          'portee': 'remplacant',
        }).titre,
        evenements.remplacementConfie,
      );
    });
    test('seance commencee : maintenant, sans date', () {
      expect(
        contenuNotificationPour('remplacement_pris', <String, dynamic>{
          'portee': 'remplacant_maintenant',
          'debut_local': '2026-12-19T19:00:00',
        }).titre,
        evenements.remplacementConfieMaintenant,
      );
    });
    test('celui qui tenait le cours lit qui le tient', () {
      expect(
        contenuNotificationPour('remplacement_pris', <String, dynamic>{
          'portee': 'remplace',
          'titulaire': true,
          'nom': 'Samir',
        }).titre,
        '${t.coursDirect.avis.confieA(nom: 'Samir')} '
        '${t.coursDirect.salle.resteLaVotre}',
      );
      expect(
        contenuNotificationPour('remplacement_pris', <String, dynamic>{
          'portee': 'remplace',
          'titulaire': false,
          'tenu_par': 'direction',
        }).titre,
        t.coursDirect.avis.confieDirection,
      );
      expect(
        contenuNotificationPour('remplacant_arrive', <String, dynamic>{
          'portee': 'foyer',
          'tenu_par': 'direction',
        }).titre,
        t.coursDirect.avis.arriveDirection,
      );
    });
    test('l equipe garde sa phrase', () {
      expect(
        contenuNotificationPour('remplacement_pris', <String, dynamic>{
          'debut_local': '2026-12-19T19:00:00',
        }).titre,
        contains('sera assurée par un enseignant remplaçant'),
      );
      expect(
        contenuNotificationPour(
          'remplacement_pris',
          const <String, dynamic>{},
        ).titre,
        evenements.remplacementPris,
      );
    });
    test(
      'heure de La Mecque faute de fuseau, en francais et en arabe',
      () async {
        final Map<String, dynamic> params = <String, dynamic>{
          'portee': 'remplacant',
          'debut_local': '2026-12-19T19:00:00',
          'heure_mecque': true,
        };
        expect(
          contenuNotificationPour('remplacement_pris', params).titre,
          contains('19:00 à La Mecque'),
        );
        expect(
          contenuNotificationPour('remplacement_propose', <String, dynamic>{
            'debut_local': '2026-12-19T19:00:00',
            'heure_mecque': true,
          }).titre,
          contains('19:00 à La Mecque'),
        );
        await LocaleSettings.setLocale(AppLocale.ar);
        final String arabe = contenuNotificationPour(
          'remplacement_pris',
          params,
        ).titre;
        expect(arabe, contains('مكة المكرمة'));
        expect(arabe, isNot(contains('{quand}')));
        await LocaleSettings.setLocale(AppLocale.en);
        expect(
          contenuNotificationPour('remplacement_pris', params).titre,
          contains('Makkah time'),
        );
      },
    );
  });
}
