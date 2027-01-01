// Un eleve ne lit que ses classes (01/01/2027). La vue du serveur rend celles du
// foyer : dans « Mes classes », un eleve voyait celle de sa soeur, avec « Aucune
// séance planifiée » pendant qu'elle avait cours. Son tuteur garde les deux.
//
// Et un candidat enseignant ne demande plus le cours du moment, que le serveur
// lui refuse (403).

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/groupes_supabase.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';

/// Deux enfants d'un foyer, une classe chacun ; [lus] : ce qui est demande.
SupabaseClient _foyer(List<String> lus) {
  const Map<String, String> membres = <String, String>{
    'frere': 'ar-rahma',
    'soeur': 'an-nour',
  };
  http.Response rendre(http.Request r, Object corps) => http.Response(
    jsonEncode(corps),
    200,
    request: r,
    headers: const <String, String>{'content-type': 'application/json'},
  );
  return SupabaseClient(
    'https://exemple.supabase.co',
    'cle-anonyme',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((http.Request r) async {
      lus.add(r.url.pathSegments.last);
      final Map<String, String> q = r.url.queryParameters;
      bool permis(String id) {
        final String? filtre = q['groupe_id'];
        return filtre == null || filtre.contains(id);
      }

      if (r.url.path.endsWith('/groupe_membres')) {
        expect(q['left_at'], 'is.null');
        return rendre(r, <Object>[
          for (final MapEntry<String, String> m in membres.entries)
            if (q['student_id'] == 'eq.${m.key}' && permis(m.value))
              <String, Object>{'groupe_id': m.value},
        ]);
      }
      if (r.url.path.endsWith('/$vueMesGroupesFamille')) {
        // La vue rend le foyer entier, a l'eleve comme au tuteur.
        final List<Object> lignes = <Object>[
          for (final String id in const <String>['an-nour', 'ar-rahma'])
            if (permis(id))
              <String, Object>{
                'groupe_id': id,
                'libelle': id,
                'seuil_max': 5,
                'nb_membres': 1,
              },
        ];
        return rendre(
          r,
          (r.headers['Accept'] ?? r.headers['accept'] ?? '').contains('object')
              ? lignes.first
              : lignes,
        );
      }
      return rendre(r, const <Object>[]);
    }),
  );
}

List<String> _noms(List<GroupSummaryVM> classes) => <String>[
  for (final GroupSummaryVM g in classes) g.groupeId,
];

Future<ProviderContainer> _session(
  AppRole role, {
  AccountStatus statut = AccountStatus.active,
}) async {
  final ProviderContainer c = ProviderContainer(
    overrides: [
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(
          sessionActive(role).copyWith(accountStatus: statut),
        ),
      ),
    ],
  );
  addTearDown(c.dispose);
  c.listen<SessionState>(sessionProvider, (_, _) {});
  await Future<void>.delayed(Duration.zero);
  expect(c.read(sessionProvider).role, role);
  return c;
}

void main() {
  test(
    'deux enfants, deux classes : chacun la sienne, le tuteur les deux',
    () async {
      final SupabaseClient foyer = _foyer(<String>[]);
      Future<List<String>> lit(String? eleve) async =>
          _noms(await GroupesSupabase(foyer, eleveId: eleve).mesGroupes());
      expect(await lit('frere'), <String>['ar-rahma']);
      expect(await lit('soeur'), <String>['an-nour']);
      expect(await lit('sans-classe'), isEmpty);
      expect(await lit(null), <String>['an-nour', 'ar-rahma']);
    },
  );

  test('l adresse de la classe de sa soeur ne l ouvre pas', () async {
    final SupabaseClient foyer = _foyer(<String>[]);
    final GroupesSupabase frere = GroupesSupabase(foyer, eleveId: 'frere');
    expect(await frere.groupe('an-nour'), isNull);
    expect((await frere.groupe('ar-rahma'))?.groupeId, 'ar-rahma');
    expect(
      (await GroupesSupabase(foyer).groupe('an-nour'))?.groupeId,
      'an-nour',
    );
  });

  test('la session decide : l eleve se lit lui-meme, les autres non', () async {
    final ProviderContainer eleve = await _session(AppRole.student);
    expect(
      eleve.read(eleveConnecteProvider),
      eleve.read(sessionProvider).profileId,
    );
    expect(eleve.read(eleveConnecteProvider), isNotNull);
    for (final AppRole role in <AppRole>[AppRole.guardian, AppRole.teacher]) {
      expect(
        (await _session(role)).read(eleveConnecteProvider),
        isNull,
        reason: role.name,
      );
    }
  });

  test('un candidat enseignant ne demande pas le cours du moment', () async {
    const String rpc = 'cours_du_moment_mes_classes';
    final List<String> lus = <String>[];
    await ServiceEnseignantSupabase(_foyer(lus), candidat: true).seances();
    expect(lus, isNot(contains(rpc)));
    await ServiceEnseignantSupabase(_foyer(lus)).seances();
    expect(lus, contains(rpc));

    for (final AccountStatus statut in AccountStatus.values) {
      expect(
        (await _session(
          AppRole.teacher,
          statut: statut,
        )).read(enseignantCandidatProvider),
        statut == AccountStatus.pendingKyc,
        reason: statut.name,
      );
    }
  });
}
