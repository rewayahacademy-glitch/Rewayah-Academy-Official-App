// L'adaptateur reel de la creation d'une classe traduit le
// refus du serveur, sur le chemin de production.
//
// Le VRAI client Supabase parle a un serveur HTTP local (aucun service reel,
// aucune dependance ajoutee), comme `raccordement_1016_test.dart` et
// `classes_foyer_supabase_tri_test.dart` : le faux serveur rend, pour
// `POST /rest/v1/rpc/creer_classe_creneaux_admin`, le corps d'erreur que PostgREST rend pour
// un RAISE EXCEPTION (400, P0001) ou un droit EXECUTE retire (403, 42501). La
// feuille Classes cree par cet adaptateur (`CreationClasseSupabase`).
//
// Sans `traduireRefusCreationClasse` dans `CreationClasseSupabase.creer`, la
// PostgrestException brute remonterait jusqu'a la feuille, qui afficherait
// `creerErreur(message: ...)` avec le texte SQL et le SQLSTATE : ce test echoue
// alors.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:rewayah_academy/core/admin/creation_classe_refusee.dart';
import 'package:rewayah_academy/core/admin/creneaux_classe.dart'
    show CreneauRefuse, MotifRefusCreneau;
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/creation_classe_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_creation_classe.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart'
    show GenreClasse;
import 'package:rewayah_academy/core/offres/affectation_refusee.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;
import 'package:rewayah_academy/features/admin_groupes/refus_serveur_libelles.dart'
    show phraseEchecServeurClasse;
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, PostgrestException, SupabaseClient;

/// Une requete recue par le faux serveur.
typedef _Requete = ({String methode, String chemin, Object? corps});

/// Un faux PostgREST : rend [statut] et [corps] a chaque requete.
class _FauxPostgrest {
  final List<_Requete> requetes = <_Requete>[];
  int statut = HttpStatus.ok;
  Object? corps;

  /// Reponses a rendre d'abord, une par requete, avant [statut] et [corps].
  final List<({int statut, Object? corps})> sequence =
      <({int statut, Object? corps})>[];
  HttpServer? _http;
  late SupabaseClient client;

  Future<void> demarrer() async {
    final HttpServer http = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    _http = http;
    http.listen((HttpRequest r) async {
      final String brut = await utf8.decoder.bind(r).join();
      requetes.add((
        methode: r.method,
        chemin: r.uri.path.replaceFirst('/rest/v1/', ''),
        corps: brut.isEmpty ? null : jsonDecode(brut),
      ));
      final ({int statut, Object? corps}) reponse = sequence.isEmpty
          ? (statut: statut, corps: corps)
          : sequence.removeAt(0);
      r.response
        ..statusCode = reponse.statut
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(reponse.corps));
      await r.response.close();
    });
    client = SupabaseClient(
      'http://${http.address.address}:${http.port}',
      'cle-fictive',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
  }

  /// Ferme le port : l'appel suivant echoue avant toute reponse.
  Future<void> couper() async {
    await _http?.close(force: true);
    _http = null;
  }

  Future<void> arreter() async {
    await client.dispose();
    await couper();
  }

  /// Le corps d'erreur de PostgREST pour un refus de la base.
  void refuser({
    required int statut,
    required String code,
    required String message,
  }) {
    this.statut = statut;
    corps = <String, Object?>{
      'code': code,
      'details': null,
      'hint': null,
      'message': message,
    };
  }
}

/// Un refus du serveur, et le motif que l'ecran doit en tirer.
typedef _Refus = ({
  int statut,
  String code,
  String message,
  MotifRefusCreationClasse motif,
});

/// Quelques refus de la creation, accents compris (ils traversent le JSON
/// en UTF-8), et le refus d'EXECUTE. Ce test prouve le branchement, pas la
/// liste : que ces messages soient bien ceux du serveur, et qu'aucun n'y
/// manque, `creation_classe_refusee_test.dart` le verifie en lisant les
/// migrations.
const List<_Refus> _refus = <_Refus>[
  (
    statut: HttpStatus.badRequest,
    code: 'P0001',
    message: "cet enseignant n'existe pas ou son compte n'est pas valide",
    motif: MotifRefusCreationClasse.compteEnseignant,
  ),
  (
    statut: HttpStatus.badRequest,
    code: 'P0001',
    message: 'enseignant indisponible ou genre inconnu',
    motif: MotifRefusCreationClasse.enseignantNonEligible,
  ),
  (
    statut: HttpStatus.badRequest,
    code: 'P0001',
    message: 'plafond horaire enseignant dépassé',
    motif: MotifRefusCreationClasse.plafond,
  ),
  (
    statut: HttpStatus.badRequest,
    code: 'P0001',
    message: 'chevauchement avec une séance existante',
    motif: MotifRefusCreationClasse.chevauchementSeance,
  ),
  (
    statut: HttpStatus.forbidden,
    code: '42501',
    message: 'permission denied for function creer_classe_creneaux_admin',
    motif: MotifRefusCreationClasse.reservee,
  ),
  (
    statut: HttpStatus.badRequest,
    code: 'P0001',
    message: 'fuseau IANA inconnu : Mars/Olympus',
    motif: MotifRefusCreationClasse.inconnu,
  ),
];

const Creneau _mardi17 = Creneau(jour: 2, heure: 17, fuseau: 'Europe/Paris');

void main() {
  late _FauxPostgrest serveur;
  late ProviderContainer conteneur;

  /// La creation telle que la feuille Classes la lit : l'adaptateur que rend
  /// `portCreationClasseProvider`, sur le faux serveur.
  PortCreationClasse creation() => CreationClasseSupabase(serveur.client);

  Future<String> creer() => creation().creer(
    teacherId: 'enseignante-1',
    type: TypePublicGroupe.adulte,
    genre: GenreClasse.femmes,
    libelle: 'Tajwid du mardi',
    creneau: _mardi17,
    seuilMax: 6,
  );

  setUp(() async {
    serveur = _FauxPostgrest();
    await serveur.demarrer();
    conteneur = ProviderContainer(
      overrides: <Override>[
        serviceGroupesProvider.overrideWithValue(
          ServiceGroupesSupabase(serveur.client),
        ),
      ],
    );
  });

  tearDown(() async {
    conteneur.dispose();
    await serveur.arreter();
  });

  test('creation acceptee : l\'identifiant rendu, et la RPC part avec ses '
      'huit parametres, genre, fuseau et heure compris', () async {
    serveur.corps = 'classe-1';

    expect(await creer(), 'classe-1');

    expect(serveur.requetes, hasLength(1));
    final _Requete r = serveur.requetes.single;
    expect(r.methode, 'POST');
    expect(r.chemin, 'rpc/creer_classe_creneaux_admin');
    expect(r.corps, <String, Object?>{
      'p_teacher_profile_id': 'enseignante-1',
      'p_type_public': 'adulte',
      'p_libelle': 'Tajwid du mardi',
      'p_seuil_max': 6,
      'p_timezone_iana': 'Europe/Paris',
      'p_creneaux': <Object?>[
        <String, Object?>{'jour': 2, 'heure': 17},
      ],
      'p_genre': 'femmes',
      'p_couleur_jeton': null,
    });
  });

  for (final _Refus refus in _refus) {
    test('refus ${refus.code} « ${refus.message} » : CreationClasseRefusee '
        '(${refus.motif.name}), sans texte SQL ni SQLSTATE', () async {
      serveur.refuser(
        statut: refus.statut,
        code: refus.code,
        message: refus.message,
      );

      Object? leve;
      try {
        await creer();
      } on Object catch (e) {
        leve = e;
      }

      expect(leve, isNot(isA<PostgrestException>()));
      expect(leve, isA<CreationClasseRefusee>());
      expect((leve! as CreationClasseRefusee).motif, refus.motif);
      // Ce que `_message` de la feuille aurait lu : rien du serveur.
      final String texte = leve.toString();
      expect(texte, isNot(contains(refus.message)));
      expect(texte, isNot(contains(refus.code)));
      expect(serveur.requetes.single.chemin, 'rpc/creer_classe_creneaux_admin');
    });
  }

  // Deplacer une classe qui a son enseignant repasse le predicat d'affectation
  // ; son refus arrive en AffectationRefusee.
  Future<void> modifier() => conteneur
      .read(serviceGroupesProvider)
      .modifier(
        groupeId: 'classe-1',
        libelle: 'Tajwid du mardi',
        seuilMax: 6,
        creneau: _mardi17,
      );

  test(
    'modification acceptee : la RPC part avec l\'heure et son fuseau',
    () async {
      serveur.corps = null;

      await modifier();

      final _Requete r = serveur.requetes.single;
      expect(r.chemin, 'rpc/modifier_groupe_fuseau');
      expect(r.corps, <String, Object?>{
        'p_groupe_id': 'classe-1',
        'p_libelle': 'Tajwid du mardi',
        'p_seuil_max': 6,
        'p_weekday': 2,
        'p_hour_local': 17,
        'p_fuseau': 'Europe/Paris',
        'p_couleur_jeton': null,
      });
    },
  );

  test('serveur pas encore a jour (PGRST202) : l\'ancienne RPC part avec ses '
      'sept parametres, l\'heure lue dans le fuseau de la classe', () async {
    serveur.sequence
      ..add((
        statut: HttpStatus.notFound,
        corps: <String, Object?>{
          'code': 'PGRST202',
          'details': null,
          'hint': null,
          'message':
              'Could not find the function public.modifier_groupe_fuseau',
        },
      ))
      ..add((statut: HttpStatus.ok, corps: null));

    await modifier();

    expect(serveur.requetes.map((_Requete r) => r.chemin), <String>[
      'rpc/modifier_groupe_fuseau',
      'rpc/modifier_groupe',
    ]);
    expect(serveur.requetes.last.corps, <String, Object?>{
      'p_groupe_id': 'classe-1',
      'p_libelle': 'Tajwid du mardi',
      'p_seuil_max': 6,
      'p_weekday': 2,
      'p_hour_local': 17,
      'p_timezone_iana': null,
      'p_couleur_jeton': null,
    });
  });

  for (final (String message, MotifRefusAffectation motif)
      in <(String, MotifRefusAffectation)>[
        (
          'enseignant non disponible: jour 3, heure 22, fuseau Europe/Paris, semaine 0, instant 2026-10-28 21:00:00+00',
          MotifRefusAffectation.nonDisponible,
        ),
        (
          'chevauchement avec une classe ou affectation active',
          MotifRefusAffectation.chevauchementClasse,
        ),
        (
          'chevauchement avec une séance existante',
          MotifRefusAffectation.chevauchementSeance,
        ),
        ('plafond horaire enseignant dépassé', MotifRefusAffectation.plafond),
        (
          'enseignant incompatible avec le public de la classe',
          MotifRefusAffectation.genreIncompatible,
        ),
        (
          'enseignant indisponible ou genre inconnu',
          MotifRefusAffectation.enseignantIndisponible,
        ),
      ]) {
    test('deplacement refuse « $message » : AffectationRefusee '
        '(${motif.name}), sans texte SQL', () async {
      serveur.refuser(
        statut: HttpStatus.badRequest,
        code: 'P0001',
        message: message,
      );

      Object? leve;
      try {
        await modifier();
      } on Object catch (e) {
        leve = e;
      }

      expect(leve, isA<AffectationRefusee>());
      expect((leve! as AffectationRefusee).motif, motif);
      expect(leve.toString(), isNot(contains(message)));
      expect(serveur.requetes.single.chemin, 'rpc/modifier_groupe_fuseau');
    });
  }

  test('23P01 (la contrainte d\'exclusion des seances d\'un enseignant) : '
      'AffectationRefusee (chevauchementSeance), sans texte technique', () async {
    const String message =
        'conflicting key value violates exclusion constraint "sessions_no_teacher_overlap"';
    serveur.refuser(
      statut: HttpStatus.conflict,
      code: '23P01',
      message: message,
    );

    Object? leve;
    try {
      await modifier();
    } on Object catch (e) {
      leve = e;
    }

    expect(leve, isA<AffectationRefusee>());
    expect(
      (leve! as AffectationRefusee).motif,
      MotifRefusAffectation.chevauchementSeance,
    );
    expect(leve.toString(), isNot(contains(message)));
  });

  for (final (int statut, String code, String message)
      in <(int, String, String)>[
        (
          HttpStatus.badRequest,
          'P0001',
          'ce groupe compte deja 5 membres actifs, seuil demande trop bas (3)',
        ),
        (
          HttpStatus.badRequest,
          'P0001',
          "modification de groupe reservee a l'administration",
        ),
        (HttpStatus.badRequest, 'P0001', 'groupe introuvable ou deja cloture'),
        (HttpStatus.badRequest, 'P0001', 'fuseau IANA inconnu : Mars/Olympus'),
        (
          HttpStatus.forbidden,
          '42501',
          'permission denied for function modifier_groupe',
        ),
      ]) {
    test('autre erreur de modifier_groupe ($code « $message ») : '
        'PostgrestException, pas un refus d\'horaire', () async {
      serveur.refuser(statut: statut, code: code, message: message);

      Object? leve;
      try {
        await modifier();
      } on Object catch (e) {
        leve = e;
      }

      expect(leve, isA<PostgrestException>());
      expect(leve, isNot(isA<AffectationRefusee>()));
    });
  }

  // Une passerelle, un jeton expire, un delai ou un interblocage ne sont pas un
  // verdict : la meme demande peut aboutir en pressant de nouveau.
  for (final (int statut, String code) in const <(int, String)>[
    (502, '502'),
    (503, '503'),
    (504, '504'),
    (401, 'PGRST303'),
    (500, '57014'),
    (500, '40P01'),
    (500, '40001'),
    (500, '55P03'),
  ]) {
    test('sans verdict ($code) : l\'erreur passe telle quelle, pas un refus '
        'd\'horaire', () async {
      serveur.refuser(statut: statut, code: code, message: 'sans verdict');
      await expectLater(
        modifier(),
        throwsA(
          allOf(isA<PostgrestException>(), isNot(isA<AffectationRefusee>())),
        ),
      );
    });
  }

  test(
    '« RechargerPourModifierUnHoraire » (ancienne fonction, serveur migre) : '
    'CreneauRefuse (rechargerApplication), dite en une phrase de la feuille',
    () async {
      serveur.refuser(
        statut: HttpStatus.badRequest,
        code: 'P0001',
        message: 'RechargerPourModifierUnHoraire',
      );

      Object? leve;
      try {
        await modifier();
      } on Object catch (e) {
        leve = e;
      }

      expect(leve, isA<CreneauRefuse>());
      expect(
        (leve! as CreneauRefuse).motif,
        MotifRefusCreneau.rechargerApplication,
      );
      expect(
        phraseEchecServeurClasse(leve),
        "rechargez l'application pour modifier un horaire.",
      );
    },
  );

  test('une erreur qui n\'est pas une reponse de PostgREST (connexion '
      'refusee) passe telle quelle : ce n\'est pas un refus', () async {
    await serveur.couper();

    Object? leve;
    try {
      await creer();
    } on Object catch (e) {
      leve = e;
    }

    expect(leve, isA<ClientException>());
    expect(leve, isNot(isA<CreationClasseRefusee>()));
  });
}
