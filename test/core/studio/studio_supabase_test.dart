// L'adaptateur du Studio : ce que le serveur rend (migration 20261224100000),
// ce qui part, et ce que devient un refus.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/studio/modeles_studio.dart';
import 'package:rewayah_academy/core/studio/port_studio.dart';
import 'package:rewayah_academy/core/studio/studio_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final List<(String, Map<String, dynamic>)> appels =
      <(String, Map<String, dynamic>)>[];
  setUp(appels.clear);

  StudioSupabase port(Object? Function(String) reponse) =>
      StudioSupabase.avecAppel((String f, Map<String, dynamic>? p) async {
        appels.add((f, p ?? const <String, dynamic>{}));
        final Object? r = reponse(f);
        if (r is Exception) throw r;
        return r;
      });

  Map<String, dynamic> studio() => <String, dynamic>{
    'prenom': 'Karim',
    'cote': 'male',
    'travaux': <String>['etudier', 'travail_neuf'],
    'objectif': <String, dynamic>{'jour': 5, 'semaine': 20},
    'fait': <String, dynamic>{
      'jour': 2,
      'semaine': 9,
      'accepter': 1,
      'precision': 1,
      'planifier': 0,
      'laisser': 0,
    },
    'taches': <Map<String, dynamic>>[
      <String, dynamic>{
        'nature': 'reprendre',
        'id': 'c-1',
        'reference': 'CAND-1',
        'nom': 'Candidat A',
        'depuis': '2026-12-01T08:00:00Z',
        'raison': 'Récitation coupée.',
      },
      <String, dynamic>{
        'nature': 'nature_neuve',
        'id': 'c-2',
        'reference': 'CAND-2',
        'nom': 'Candidat B',
        'depuis': null,
        'raison': null,
      },
    ],
    'total': 2,
    'retour': <String, dynamic>{
      'verdict': 'bien',
      'reference': 'CAND-9',
      'nom': 'Candidat Z',
      'reponse': 'accepter',
      'raison': null,
      'poseLe': '2026-12-20T08:00:00Z',
      'reponduLe': '2026-12-19T08:00:00Z',
    },
  };

  test('mon Studio se lit, avec le fuseau de la personne ; ce que cette '
      'version ne connait pas est laisse de cote', () async {
    final MonStudio s = await port((String _) => studio()).lire();
    expect(appels.single.$1, 'mon_studio');
    expect(appels.single.$2.keys, <String>['p_fuseau']);
    expect(s.femmes, isFalse);
    expect(s.travaux, <TravailStudio>[TravailStudio.etudier]);
    expect((s.objectif!.jour, s.objectif!.semaine), (5, 20));
    expect(s.fait.reponses[ReponseStudio.precision], 1);
    expect(s.taches.single.nature, NatureTache.reprendre);
    expect(s.tacheDe('CAND-1')!.raison, 'Récitation coupée.');
    expect(s.retour!.bien, isTrue);
  });

  test('sans objectif ni retour, rien n est invente', () async {
    final MonStudio s = await port(
      (String _) => studio()
        ..['objectif'] = null
        ..['retour'] = null
        ..['cote'] = null,
    ).lire();
    expect(s.objectif, isNull);
    expect(s.retour, isNull);
    expect(s.femmes, isNull);
  });

  test('ce que la direction envoie', () async {
    final StudioSupabase p = port((String _) => null);
    await p.confier(
      'p-1',
      travail: TravailStudio.planifier,
      objectif: const ObjectifStudio(jour: 3, semaine: 12),
      cle: 'k',
    );
    await p.repondre(40, bien: false, raison: 'À reprendre.');
    await p.laisser('c-1', cle: 'k');
    expect(appels[0].$2, <String, dynamic>{
      'p_profil': 'p-1',
      'p_travail': 'planifier',
      'p_jour': 3,
      'p_semaine': 12,
      'p_cle': 'k',
    });
    expect(appels[1].$2, <String, dynamic>{
      'p_evenement': 40,
      'p_verdict': 'reprendre',
      'p_raison': 'À reprendre.',
    });
    expect(appels[2].$2['p_remarque'], isNull);
  });

  test('un droit perdu, un dossier deja repondu, une base d avant', () {
    for (final (String code, Matcher attendu) in <(String, Matcher)>[
      ('42501', isA<PermissionInsuffisante>()),
      ('22023', isA<RefusStudio>()),
      ('PGRST202', isA<CapaciteIndisponible>()),
    ]) {
      expect(
        port((String _) => PostgrestException(message: 'x', code: code)).lire(),
        throwsA(attendu),
        reason: code,
      );
    }
  });
}
