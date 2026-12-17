// H5-H6 (17/12/2026, STU-1) : un collaborateur (enseignant ou comptable qui
// porte une mission) n'appelle pas les lectures reservees a la direction.
// Le journal du 14/12/2026 en montrait onze refusees, relancees dix fois
// chacune : attentes du recrutement, photo du dossier, travail de Praxis.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/agent/propositions_praxis.dart';
import 'package:rewayah_academy/core/agent/travail_praxis.dart';
import 'package:rewayah_academy/core/candidature/attentes_recrutement.dart';
import 'package:rewayah_academy/core/candidature/photo_dossier_candidat.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/porte_bureau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';

import '../router/support_routeur.dart' show sessionActive;
import '../support/harnais.dart' show FausseSourceSession;

class _Compteur {
  int appels = 0;
}

class _AttentesComptees implements PortAttentesRecrutement {
  _AttentesComptees(this.compteur);
  final _Compteur compteur;
  @override
  Future<AttentesRecrutement> lire() async {
    compteur.appels += 1;
    throw StateError('lecture de la direction');
  }
}

class _PhotoComptee implements PortPhotoDossier {
  _PhotoComptee(this.compteur);
  final _Compteur compteur;
  @override
  Future<PhotoDossier> lire(String candidatureId) async {
    compteur.appels += 1;
    throw StateError('lecture de la direction');
  }
}

class _PropositionsComptees implements ServicePropositionsPraxis {
  _PropositionsComptees(this.compteur);
  final _Compteur compteur;
  @override
  Future<List<PropositionPraxis>> ouvertes() async {
    compteur.appels += 1;
    throw StateError('lecture de la direction');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ProviderContainer> _conteneur(AppRole role, _Compteur c) async {
  // Aucune relance : chaque appel compte une fois, quelle que soit la
  // relance de la portee de l'application.
  final ProviderContainer conteneur = ProviderContainer(
    retry: (int _, Object _) => null,
    overrides: <Override>[
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(sessionActive(role)),
      ),
      portAttentesRecrutementProvider.overrideWithValue(_AttentesComptees(c)),
      portPhotoDossierProvider.overrideWithValue(_PhotoComptee(c)),
      servicePropositionsPraxisProvider.overrideWithValue(
        _PropositionsComptees(c),
      ),
    ],
  );
  addTearDown(conteneur.dispose);
  conteneur.listen(sessionProvider, (_, _) {});
  await Future<void>.delayed(Duration.zero);
  return conteneur;
}

void main() {
  test(
    'la direction lit ; un enseignant, un comptable, un associe non',
    () async {
      for (final (AppRole, bool) cas in <(AppRole, bool)>[
        (AppRole.admin, true),
        (AppRole.teacher, false),
        (AppRole.accountant, false),
        (AppRole.associe, false),
      ]) {
        final ProviderContainer c = await _conteneur(cas.$1, _Compteur());
        expect(c.read(lecturesDirectionProvider), cas.$2, reason: '${cas.$1}');
      }
    },
  );

  test('un collaborateur : aucune lecture de la direction ne part', () async {
    final _Compteur compteur = _Compteur();
    final ProviderContainer c = await _conteneur(AppRole.teacher, compteur);
    c.listen(attentesRecrutementProvider, (_, _) {});
    c.listen(photoDossierProvider('CAND-1'), (_, _) {});
    c.listen(propositionsPraxisProvider, (_, _) {});
    c.listen(rangementsPraxisProvider, (_, _) {});
    c.listen(impressionsPraxisProvider, (_, _) {});

    await expectLater(
      c.read(attentesRecrutementProvider.future),
      throwsA(isA<CapaciteIndisponible>()),
    );
    await expectLater(
      c.read(photoDossierProvider('CAND-1').future),
      throwsA(isA<CapaciteIndisponible>()),
    );
    expect(await c.read(propositionsPraxisProvider.future), isEmpty);
    await expectLater(
      c.read(rangementsPraxisProvider.future),
      throwsA(isA<CapaciteIndisponible>()),
    );
    await expectLater(
      c.read(impressionsPraxisProvider.future),
      throwsA(isA<CapaciteIndisponible>()),
    );
    expect(compteur.appels, 0);
  });

  test('la direction : les lectures partent comme avant', () async {
    final _Compteur compteur = _Compteur();
    final ProviderContainer c = await _conteneur(AppRole.admin, compteur);
    c.listen(attentesRecrutementProvider, (_, _) {});
    await expectLater(
      c.read(attentesRecrutementProvider.future),
      throwsA(isA<StateError>()),
    );
    expect(compteur.appels, greaterThan(0));
  });
}
