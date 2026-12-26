// Decodage et appels des adaptateurs Supabase des Messages metier et des
// annonces, sur un faux appel RPC (aucun reseau).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/communications/communications_supabase.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart'
    show EnvoiRefuse;
import 'package:rewayah_academy/features/com_annonces/annonces_supabase.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';
import 'package:rewayah_academy/features/com_messages/messages_metier_supabase.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Libelles implements LibellesCommunication {
  const _Libelles();
  @override
  String classe(String libelle) => 'Classe $libelle';
  @override
  String administration() => 'Administration';
  @override
  String famille() => 'Famille';
  @override
  String enseignant({required String prenom, String? nom, String? titre}) =>
      titre == 'sayyida' ? 'Sayyida $prenom' : prenom;
  @override
  String objet(TypeObjetLie type) => type.name;
  @override
  String publicAnnonce(String code) => 'public:$code';
}

const String _fil = '11111111-1111-4111-8111-111111111111';
const String _classe = '22222222-2222-4222-8222-222222222222';
const String _foyer = '33333333-3333-4333-8333-333333333333';
const String _ens = '44444444-4444-4444-8444-444444444444';

final Map<String, dynamic> _filJson = <String, dynamic>{
  'id': _fil,
  'objet': <String, dynamic>{
    'type': 'classe',
    'id': _classe,
    'classe': 'An-Nour',
  },
  'accessible': true,
  'peut_ecrire': true,
  'dernier_message_le': '2026-10-16T08:00:00+00:00',
  'non_lus': 2,
  'parties': <Object>[
    <String, dynamic>{
      'id': _foyer,
      'nature': 'foyer',
      'fonction': 'famille',
      'eleves': <String>['Yasmine'],
      'est_soi': true,
    },
    <String, dynamic>{
      'id': _ens,
      'nature': 'profil',
      'fonction': 'enseignant',
      'prenom': 'Maryam',
      'titre': 'sayyida',
      'est_soi': false,
    },
  ],
  'messages': <Object>[
    <String, dynamic>{
      'id': '55555555-5555-4555-8555-555555555555',
      'texte': 'Salam',
      'envoye_le': '2026-10-16T10:00:00+02:00',
      'auteur': <String, dynamic>{
        'id': 'administration',
        'nature': 'equipe',
        'fonction': 'administration',
        'est_soi': false,
      },
    },
  ],
};

class _Faux {
  final List<(String, Map<String, dynamic>)> appels =
      <(String, Map<String, dynamic>)>[];
  Object? reponse;
  Exception? erreur;

  Future<Object?> call(String f, Map<String, dynamic> p) async {
    appels.add((f, p));
    if (erreur case final Exception e) throw e;
    return reponse;
  }
}

void main() {
  const _Libelles libelles = _Libelles();

  group('Messages metier', () {
    test('fil decode : parties, objet, capacite, instants UTC', () async {
      final _Faux faux = _Faux()..reponse = _filJson;
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      );
      final FilMetier? fil = await port.fil(_fil);
      expect(fil, isNotNull);
      expect(fil!.objet.libelle, 'Classe An-Nour');
      expect(fil.peut(CapaciteFil.ecrire), isTrue);
      expect(fil.interlocuteurs.single.nomAffiche, 'Sayyida Maryam');
      expect(fil.participants.first.fonction, 'Yasmine');
      expect(fil.messages.single.auteur.nomAffiche, 'Administration');
      expect(fil.messages.single.envoyeLe, DateTime.utc(2026, 10, 16, 8));
      expect(fil.attention.nonLus, 2);
      // PE-D1 : le fil se lit par sa page la plus recente.
      expect(faux.appels.single.$1, 'com_lire_fil_page');
    });

    test('fil refuse ou identifiant non uuid : null', () async {
      final _Faux faux = _Faux()
        ..erreur = const PostgrestException(message: 'x', code: '42501');
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      );
      expect(await port.fil(_fil), isNull);
      expect(await port.fil('pas-un-uuid'), isNull);
      expect(faux.appels, hasLength(1));
    });

    test('liste refusee (mineur) : capacite indisponible', () async {
      final _Faux faux = _Faux()
        ..erreur = const PostgrestException(message: 'x', code: '42501');
      expect(
        MessagesMetierSupabase(faux.call, libelles: libelles).fils(),
        throwsA(isA<CapaciteIndisponible>()),
      );
    });

    test('liste : resume avec apercu et interlocuteur', () async {
      final _Faux faux = _Faux()..reponse = <Object>[_filJson];
      final List<ResumeFil> fils = await MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      ).fils();
      expect(fils.single.apercu, 'Salam');
      expect(fils.single.interlocuteurs.single.id, _ens);
    });

    test('liste : les relectures du meme instant ne font qu\'un appel '
        '(15/11/2026, com_lister_fils couteux)', () async {
      final _Faux faux = _Faux()..reponse = <Object>[_filJson];
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      );
      final List<List<ResumeFil>> lues = await Future.wait(
        <Future<List<ResumeFil>>>[port.fils(), port.fils(), port.fils()],
      );
      expect(
        faux.appels.where(((String, Map<String, dynamic>) a) {
          return a.$1.startsWith('com_lister_fils');
        }),
        hasLength(1),
      );
      for (final List<ResumeFil> l in lues) {
        expect(l.single.apercu, 'Salam');
      }
    });

    test(
      'liste : apres une ecriture, la liste est relue, jamais rejointe',
      () async {
        final _Faux faux = _Faux()..reponse = <Object>[_filJson];
        final MessagesMetierSupabase port = MessagesMetierSupabase(
          faux.call,
          libelles: libelles,
        );
        await port.fils();
        await port.marquerLu(_fil);
        await port.fils();
        faux.reponse = <String, dynamic>{'id': _fil};
        await port.envoyer(
          _fil,
          'Salam',
          '66666666-6666-4666-8666-666666666666',
        );
        faux.reponse = <Object>[_filJson];
        await port.fils();
        expect(
          faux.appels.where(((String, Map<String, dynamic>) a) {
            return a.$1.startsWith('com_lister_fils');
          }),
          hasLength(3),
        );
      },
    );

    test('liste : une lecture ancienne n\'est pas rejointe', () async {
      final _Faux faux = _Faux()..reponse = <Object>[_filJson];
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      );
      await port.fils();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await port.fils();
      expect(
        faux.appels.where(((String, Map<String, dynamic>) a) {
          return a.$1.startsWith('com_lister_fils');
        }),
        hasLength(2),
      );
    });

    // La liste se lit par pages de 50, chaque fil avec son seul dernier
    // message.
    test(
      'PERF-C : la liste lit com_lister_fils_resume (50), meme resume',
      () async {
        final _Faux faux = _Faux()..reponse = <Object>[_filJson];
        final MessagesMetierSupabase port = MessagesMetierSupabase(
          faux.call,
          libelles: libelles,
        );
        final PageFils page = await port.pageFils();
        expect(faux.appels.single.$1, 'com_lister_fils_resume');
        expect(faux.appels.single.$2, <String, dynamic>{'p_limite': 50});
        expect(page.fils.single.apercu, 'Salam');
        expect(page.fils.single.attention.nonLus, 2);
        // Moins de 50 fils : c'est la derniere page.
        expect(page.suivante, isNull);
      },
    );

    test('PERF-C : une page pleine donne le curseur du dernier fil, lu tel '
        'que le serveur l\'ecrit ; la page suivante le renvoie', () async {
      final List<Map<String, dynamic>> cinquante = <Map<String, dynamic>>[
        for (int i = 0; i < 50; i++)
          <String, dynamic>{
            ..._filJson,
            'id': '77777777-7777-4777-8777-${i.toString().padLeft(12, '0')}',
            'dernier_message_le':
                '2026-10-16T08:00:00.${i.toString().padLeft(6, '0')}+00:00',
          },
      ];
      final _Faux faux = _Faux()..reponse = cinquante;
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      );
      final PageFils premiere = await port.pageFils();
      expect(premiere.fils, hasLength(50));
      expect(
        premiere.suivante,
        const CurseurFils(
          activite: '2026-10-16T08:00:00.000049+00:00',
          id: '77777777-7777-4777-8777-000000000049',
        ),
      );
      faux.reponse = <Object>[_filJson];
      final PageFils deuxieme = await port.pageFils(apres: premiere.suivante);
      expect(faux.appels.last.$1, 'com_lister_fils_resume');
      expect(faux.appels.last.$2, <String, dynamic>{
        'p_limite': 50,
        'p_avant_activite': '2026-10-16T08:00:00.000049+00:00',
        'p_avant_id': '77777777-7777-4777-8777-000000000049',
      });
      expect(deuxieme.fils.single.id, _fil);
      expect(deuxieme.suivante, isNull);
    });

    test('PERF-C : serveur sans com_lister_fils_resume : repli sur '
        'com_lister_fils, meme resultat, sans la redemander', () async {
      final List<String> appels = <String>[];
      Future<Object?> appel(String f, Map<String, dynamic> p) async {
        appels.add(f);
        if (f == 'com_lister_fils_resume') {
          throw const PostgrestException(message: 'absente', code: 'PGRST202');
        }
        return <Object>[_filJson];
      }

      final MessagesMetierSupabase port = MessagesMetierSupabase(
        appel,
        libelles: libelles,
      );
      final List<ResumeFil> fils = await port.fils();
      expect(fils.single.apercu, 'Salam');
      expect(appels, <String>['com_lister_fils_resume', 'com_lister_fils']);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final PageFils page = await port.pageFils();
      expect(page.suivante, isNull);
      expect(appels.last, 'com_lister_fils');
      expect(
        appels.where((String f) => f == 'com_lister_fils_resume'),
        hasLength(1),
      );
    });

    test('type sans contrat serveur : aucun appel', () async {
      final _Faux faux = _Faux();
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      );
      expect(
        await port.conversationsPourObjet(TypeObjetLie.mission, _fil),
        isEmpty,
      );
      expect(await port.filPourObjet(TypeObjetLie.annonce, _fil), isNull);
      expect(faux.appels, isEmpty);
    });

    test('conversations : nature, fil existant et attention', () async {
      final _Faux faux = _Faux()
        ..reponse = <Object>[
          <String, dynamic>{
            'interlocuteur': <String, dynamic>{
              'id': 'administration',
              'nature': 'equipe',
              'fonction': 'administration',
            },
            'nature': 'administration',
            'objet': <String, dynamic>{
              'type': 'classe',
              'id': _classe,
              'classe': 'An-Nour',
            },
            'fil_id': _fil,
            'non_lus': 1,
          },
        ];
      final List<ConversationPossible> c = await MessagesMetierSupabase(
        faux.call,
        libelles: libelles,
      ).conversationsPourObjet(TypeObjetLie.classe, _classe);
      expect(c.single.nature, NatureInterlocuteur.administration);
      expect(c.single.filId, _fil);
      expect(c.single.attention.nonLus, 1);
      expect(faux.appels.single.$2, <String, dynamic>{
        'p_type': 'classe',
        'p_objet_id': _classe,
      });
    });

    test(
      'envoi : cle serveur stable d un essai a l autre, refus propage',
      () async {
        final _Faux faux = _Faux()
          ..reponse = <String, dynamic>{
            'id': _fil,
            'envoye_le': '2026-10-16T08:00:00Z',
          };
        final MessagesMetierSupabase port = MessagesMetierSupabase(
          faux.call,
          libelles: libelles,
        );
        await port.envoyer(_fil, '  Salam  ', 'cle-ecran-1');
        await port.envoyer(_fil, 'Salam', 'cle-ecran-1');
        final Object? k1 = faux.appels[0].$2['p_cle_idempotence'];
        expect(k1, faux.appels[1].$2['p_cle_idempotence']);
        expect(estUuid(k1! as String), isTrue);
        expect(faux.appels[0].$2['p_texte'], 'Salam');
        faux.erreur = const PostgrestException(message: 'x', code: '42501');
        // PE-D1 : le refus est propage par sa vraie phrase (EnvoiRefuse),
        // jamais reessaye.
        expect(
          port.envoyer(_fil, 'Salam', 'cle-ecran-2'),
          throwsA(isA<EnvoiRefuse>()),
        );
      },
    );
  });

  group('Annonces', () {
    final Map<String, dynamic> annonce = <String, dynamic>{
      'id': _fil,
      'titre': 'Seance',
      'texte': 'Revisez.',
      'publiee_le': '2026-10-16T08:00:00Z',
      'classe': <String, dynamic>{'id': _classe, 'libelle': 'An-Nour'},
      'auteur': <String, dynamic>{
        'id': _ens,
        'nature': 'profil',
        'fonction': 'enseignant',
        'prenom': 'Maryam',
        'titre': 'sayyida',
      },
      'lue': true,
    };

    test('annonces de Classe et capacite publier', () async {
      final _Faux faux = _Faux()
        ..reponse = <String, dynamic>{
          'lignes': <Object>[annonce],
          'total': 8,
          'suivant': 'la-suite',
          'taille': 3,
          'peut_publier': true,
        };
      final AnnoncesSupabase port = AnnoncesSupabase(
        faux.call,
        libelles: libelles,
      );
      final AnnoncesDeLaClasse v = await port.annoncesDeClasse(_classe);
      expect(v.peut(CapaciteAnnonces.publier), isTrue);
      expect(v.lignes.single.classe.libelle, 'Classe An-Nour');
      expect(v.lignes.single.auteur!.nomAffiche, 'Sayyida Maryam');
      expect(v.lignes.single.lue, isTrue);
      expect(v.lignes.single.niveau, NiveauAttention.aLire);
      // Une page, pas toutes : le total et la suite viennent du serveur, et le
      // curseur lui revient tel quel.
      expect((v.total, v.suivant, v.taille), (8, 'la-suite', 3));
      await port.annoncesDeClasse(_classe, curseur: v.suivant);
      expect(
        <String>{for (final (String f, _) in faux.appels) f},
        <String>{'com_annonces_classe_page'},
      );
      expect(
        <Object?>[for (final (_, Map<String, dynamic> p) in faux.appels) p],
        <Object?>[
          <String, Object?>{'p_groupe_id': _classe, 'p_curseur': null},
          <String, Object?>{'p_groupe_id': _classe, 'p_curseur': 'la-suite'},
        ],
      );
    });

    test(
      'lecture refusee : capacite indisponible ; annonce absente : null',
      () async {
        final _Faux faux = _Faux()
          ..erreur = const PostgrestException(message: 'x', code: '42501');
        final AnnoncesSupabase port = AnnoncesSupabase(
          faux.call,
          libelles: libelles,
        );
        expect(
          port.annoncesDeClasse(_classe),
          throwsA(isA<CapaciteIndisponible>()),
        );
        expect(await port.annonce(_fil), isNull);
      },
    );

    test('cibles : classe et public rediges', () async {
      final _Faux faux = _Faux()
        ..reponse = <Object>[
          <String, dynamic>{
            'id': 'toutes',
            'nature': 'toutes',
            'libelle': 'toutes',
          },
          <String, dynamic>{
            'id': 'classe:$_classe',
            'nature': 'classe',
            'classe_id': _classe,
            'libelle': 'An-Nour',
          },
        ];
      final List<CibleAnnonce> c = await AnnoncesSupabase(
        faux.call,
        libelles: libelles,
      ).ciblesPublication();
      expect(c.first.libelle, 'public:toutes');
      expect(c.last.classeId, _classe);
      expect(c.last.libelle, 'Classe An-Nour');
    });

    test('publier : accuse du serveur, date en UTC, cle stable', () async {
      final _Faux faux = _Faux()
        ..reponse = <String, dynamic>{
          'id': _fil,
          'etat': 'planifiee',
          'le': '2026-10-17T07:00:00Z',
        };
      final AnnonceConfirmee a =
          await AnnoncesSupabase(faux.call, libelles: libelles).publier(
            brouillon: BrouillonAnnonce(
              titre: ' Vacances ',
              texte: 'Pas de seance.',
              cible: const CibleAnnonce(
                id: 'toutes',
                libelle: 'x',
                nature: NatureCible.toutes,
              ),
              programmeeLe: DateTime.utc(2026, 10, 17, 7),
            ),
            cleIdempotence: 'cle-1',
          );
      expect(a.etat, EtatAnnonce.planifiee);
      expect(faux.appels.single.$2['p_titre'], 'Vacances');
      expect(
        faux.appels.single.$2['p_programmee_le'],
        '2026-10-17T07:00:00.000Z',
      );
      expect(faux.appels.single.$2['p_cle_idempotence'], cleServeur('cle-1'));
    });
  });
}
