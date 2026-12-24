// « Ecrire a la classe » : une phrase courte de l'enseignant a toute la classe,
// dans un seul sens. Le serveur garde tout et decide qui ecrit et qui lit
// (`20261226370600_ecrire_a_la_classe.sql`) ; le canal de la salle ne porte
// qu'un signal « a relire », jamais le texte : ce que la classe voit est
// toujours ce qui est garde.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../reseau/sondage_regulier.dart';
import '../video/livekit_session_provider.dart' show moteurSalleProvider;
import '../video/video_session_provider.dart';

/// Le sujet du signal « la phrase a change ». Sa charge est vide.
const String sujetPhraseClasse = 'tc.salle.phrase';

/// Sans signal (un appareil coupe, un observateur), la phrase est relue a cette
/// cadence.
const Duration cadencePhraseClasse = Duration(seconds: 15);

/// La phrase a l'ecran.
@immutable
class PhraseClasse {
  /// Cree la phrase.
  const PhraseClasse({
    required this.id,
    required this.texte,
    required this.envoyeeLe,
  });

  /// Son identifiant.
  final String id;

  /// Ce que l'enseignant a ecrit.
  final String texte;

  /// Quand, a l'heure du serveur.
  final DateTime envoyeeLe;

  @override
  bool operator ==(Object other) => other is PhraseClasse && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Ce que le serveur dit a la personne connectee.
@immutable
class EtatPhraseClasse {
  /// Cree l'etat.
  const EtatPhraseClasse({
    this.phrase,
    this.peutEcrire = false,
    this.maxCaracteres = 200,
  });

  /// Lit la reponse du serveur.
  factory EtatPhraseClasse.depuisJson(Map<String, dynamic> json) {
    final Object? p = json['phrase'];
    final DateTime? le = p is Map
        ? DateTime.tryParse('${p['envoyee_le']}')
        : null;
    return EtatPhraseClasse(
      peutEcrire: json['peut_ecrire'] == true,
      maxCaracteres: (json['max_caracteres'] as num?)?.toInt() ?? 200,
      phrase: p is Map && le != null
          ? PhraseClasse(
              id: '${p['id']}',
              texte: '${p['texte']}',
              envoyeeLe: le,
            )
          : null,
    );
  }

  /// La phrase a l'ecran, ou `null`.
  final PhraseClasse? phrase;

  /// Vrai pour l'enseignant de la seance, pendant qu'elle est ouverte.
  final bool peutEcrire;

  /// Le reglage de la direction.
  final int maxCaracteres;
}

/// Le nombre de phrases de la seance est atteint (reglage de la direction).
class TropDePhrases implements Exception {
  /// Cree le refus.
  const TropDePhrases();
}

/// La seance n'est plus ouverte : plus rien ne part.
class SeanceFermee implements Exception {
  /// Cree le refus.
  const SeanceFermee();
}

/// La phrase a la classe, cote serveur.
abstract interface class PortPhraseClasse {
  /// L'etat de [seanceId] pour la personne connectee.
  Future<EtatPhraseClasse> lire(String seanceId);

  /// Ecrit [texte] ; la meme [cle] n'ecrit qu'une phrase.
  Future<EtatPhraseClasse> envoyer(
    String seanceId, {
    required String texte,
    required String cle,
  });

  /// Retire [phraseId] de l'ecran ; elle reste dans l'historique.
  Future<EtatPhraseClasse> retirer(String seanceId, String phraseId);
}

/// L'adaptateur sur les trois fonctions du serveur.
class PhraseClasseSupabase implements PortPhraseClasse {
  /// Cree l'adaptateur.
  const PhraseClasseSupabase(this._client);

  final SupabaseClient _client;

  Future<EtatPhraseClasse> _appeler(
    String fonction,
    Map<String, dynamic> parametres,
  ) async => EtatPhraseClasse.depuisJson(
    await _client.rpc<Map<String, dynamic>>(fonction, params: parametres),
  );

  @override
  Future<EtatPhraseClasse> lire(String seanceId) => _appeler(
    'phrase_classe_etat',
    <String, dynamic>{'p_session_id': seanceId},
  );

  @override
  Future<EtatPhraseClasse> envoyer(
    String seanceId, {
    required String texte,
    required String cle,
  }) async {
    try {
      return await _appeler('phrase_classe_envoyer', <String, dynamic>{
        'p_session_id': seanceId,
        'p_texte': texte,
        'p_cle': cle,
      });
    } on PostgrestException catch (e) {
      if (e.message.contains('trop de phrases')) throw const TropDePhrases();
      if (e.message.contains('seance non ouverte')) throw const SeanceFermee();
      rethrow;
    }
  }

  @override
  Future<EtatPhraseClasse> retirer(String seanceId, String phraseId) =>
      _appeler('phrase_classe_retirer', <String, dynamic>{
        'p_session_id': seanceId,
        'p_phrase_id': phraseId,
      });
}

/// Le port : absent hors production (demonstration, tests), la salle ne montre
/// alors ni bande ni bouton.
final Provider<PortPhraseClasse?> portPhraseClasseProvider =
    Provider<PortPhraseClasse?>((Ref _) => null);

/// L'etat de la phrase d'une seance : lu a l'entree, a chaque signal de la
/// salle, et toutes les [cadencePhraseClasse]. Un echec garde ce qui etait
/// affiche : la phrase ne clignote pas pendant une coupure.
final StreamProviderFamily<EtatPhraseClasse?, String> phraseClasseProvider =
    StreamProvider.autoDispose.family<EtatPhraseClasse?, String>((
      Ref ref,
      String seanceId,
    ) {
      final PortPhraseClasse? port = ref.watch(portPhraseClasseProvider);
      if (port == null) return Stream<EtatPhraseClasse?>.value(null);
      final StreamController<EtatPhraseClasse?> sortie =
          StreamController<EtatPhraseClasse?>();
      // La derniere lecture partie gagne : une reponse lente ne remet jamais
      // une phrase deja remplacee.
      int rang = 0;
      Future<bool> lire() async {
        final int mien = ++rang;
        try {
          final EtatPhraseClasse etat = await port.lire(seanceId);
          if (!sortie.isClosed && mien == rang) sortie.add(etat);
          return true;
        } on Object {
          return false;
        }
      }

      final SondageRegulier sondage = SondageRegulier(
        cadence: cadencePhraseClasse,
        lire: lire,
      )..demarrer();
      final StreamSubscription<PaquetDonnees> signaux = ref
          .watch(moteurSalleProvider)
          .donneesRecues
          .where((PaquetDonnees p) => p.sujet == sujetPhraseClasse)
          .listen((PaquetDonnees _) => unawaited(lire()));
      ref.onDispose(() {
        sondage.arreter();
        unawaited(signaux.cancel());
        unawaited(sortie.close());
      });
      return sortie.stream;
    });

/// Dit a la classe de relire. Un echec n'est pas grave : chacun relit seul.
Future<void> signalerPhraseClasse(VideoSessionProvider moteur) async {
  try {
    await moteur.publierDonnees(
      sujet: sujetPhraseClasse,
      charge: const <int>[],
      fiable: true,
    );
  } on Object {
    return;
  }
}
