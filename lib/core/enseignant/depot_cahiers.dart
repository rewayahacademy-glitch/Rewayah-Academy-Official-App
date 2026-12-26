import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appairage/profils_locaux.dart' show baseLocaleProvider;
import '../cache/db/app_database.dart';
import '../cache/sync/file_rapports.dart';
import 'service_enseignant.dart';

/// Ou vivent les cahiers en attente : la table drift `RapportsEnAttente`.
///
/// `DepotRapports` et `FileRapports` existaient depuis l'etape 2, avec leurs
/// tests, mais **aucune implementation de production** : la file n'etait branchee
/// sur rien. C'est ce que ce fichier repare, sans toucher a l'interface ni a la
/// table, qui suffisaient toutes les deux.
class DepotRapportsDrift implements DepotRapports {
  /// Cree le depot sur la base locale.
  const DepotRapportsDrift(this._base);

  final AppDatabase _base;

  @override
  Future<List<RapportEnAttente>> enAttente() async {
    final List<RapportsEnAttenteData> lignes =
        await (_base.select(_base.rapportsEnAttente)
              ..orderBy(<OrderClauseGenerator<$RapportsEnAttenteTable>>[
                ($RapportsEnAttenteTable r) =>
                    OrderingTerm(expression: r.redigeA),
              ]))
            .get();

    return lignes
        .map(
          (RapportsEnAttenteData l) => RapportEnAttente(
            cleIdempotence: l.cleIdempotence,
            sessionId: l.sessionId,
            contenuJson: l.contenuJson,
            redigeA: l.redigeA,
            tentatives: l.tentatives,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> deposer(RapportEnAttente rapport) async {
    // `insertOrIgnore` et non `insertOnConflictUpdate` : un cahier deja en file
    // sous cette cle ne doit pas etre reecrit. La cle est l'identite du cahier,
    // pas une version.
    await _base
        .into(_base.rapportsEnAttente)
        .insert(
          RapportsEnAttenteCompanion.insert(
            cleIdempotence: rapport.cleIdempotence,
            sessionId: rapport.sessionId,
            contenuJson: rapport.contenuJson,
            redigeA: rapport.redigeA,
            tentatives: Value<int>(rapport.tentatives),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  @override
  Future<void> retirer(String cleIdempotence) async {
    await (_base.delete(_base.rapportsEnAttente)..where(
          ($RapportsEnAttenteTable r) =>
              r.cleIdempotence.equals(cleIdempotence),
        ))
        .go();
  }

  @override
  Future<void> majApresEchec(RapportEnAttente rapport) async {
    await (_base.update(_base.rapportsEnAttente)..where(
          ($RapportsEnAttenteTable r) =>
              r.cleIdempotence.equals(rapport.cleIdempotence),
        ))
        .write(
          RapportsEnAttenteCompanion(
            tentatives: Value<int>(rapport.tentatives),
          ),
        );
  }
}

/// Le depart des anciens cahiers gardes sur l'appareil.
///
/// La page du cahier n'existe plus (une seule page de fin de seance, directeur,
/// 26/12/2026) ; un cahier valide sans reseau avant la mise a jour part quand
/// meme : la paie de la seance en depend. Sa cle d'idempotence ne change jamais,
/// la contrainte d'unicite C9 refuse donc un doublon en base.
class SoumissionCahier {
  /// Cree le soumetteur : la file, puis le service qui envoie.
  ///
  /// Positionnel comme `FileRapports(depot)` et `ServiceEnseignantSupabase(client)`
  /// : c'est le patron du depot pour une dependance injectee.
  const SoumissionCahier(this._file, this._service);

  final FileRapports _file;
  final ServiceEnseignant _service;

  /// Rejoue la file sans rien ecrire de nouveau. Rend le nombre de cahiers
  /// effectivement partis.
  Future<int> rejouer() => _file.vider(_envoyer);

  Future<void> _envoyer(RapportEnAttente rapport) => _service.deposerCahier(
    cleIdempotence: rapport.cleIdempotence,
    contenu: jsonDecode(rapport.contenuJson) as Map<String, dynamic>,
    seanceId: rapport.sessionId,
  );
}

/// Le depot local des cahiers en attente.
final Provider<DepotRapports> depotRapportsProvider = Provider<DepotRapports>(
  (Ref ref) => DepotRapportsDrift(ref.watch(baseLocaleProvider)),
);

/// Les seances dont le cahier valide attend encore le serveur. Une lecture
/// locale en echec vaut « aucune » : jamais bloquant (K-45).
final FutureProvider<Set<String>> cahiersEnFileProvider =
    FutureProvider<Set<String>>((Ref ref) async {
      try {
        final List<RapportEnAttente> file = await ref
            .watch(depotRapportsProvider)
            .enAttente();
        return <String>{for (final RapportEnAttente r in file) r.sessionId};
      } on Object {
        return const <String>{};
      }
    });

/// La file de synchronisation des cahiers.
final Provider<FileRapports> fileRapportsProvider = Provider<FileRapports>(
  (Ref ref) => FileRapports(ref.watch(depotRapportsProvider)),
);

/// Le depart des cahiers gardes.
final Provider<SoumissionCahier> soumissionCahierProvider =
    Provider<SoumissionCahier>(
      (Ref ref) => SoumissionCahier(
        ref.watch(fileRapportsProvider),
        ref.watch(serviceEnseignantProvider),
      ),
    );
