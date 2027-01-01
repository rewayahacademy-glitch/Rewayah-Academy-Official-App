// Ce que la famille (ou l'adulte pour lui-meme) doit encore, dit des
// l'affectation a une classe (directeur, 31/12/2026 : « c'est peut-etre impose,
// mais l'interface ne le dit pas »). Une seule lecture, `paiements_attendus`
// (migration 20261226401200), pour l'accueil, la page de la classe et l'entree
// de la salle ; et `paiements_classe_direction` pour la direction.
//
// Le serveur ne la rend qu'au payeur : un enfant et le second adulte sont
// refuses, et leur ecran ne dit rien.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../finance/montant.dart';
import '../session/session_controleur.dart';
import 'rpc_finance_supabase.dart';

/// Ce qui reste a payer pour un eleve en classe.
@immutable
class PaiementAttendu {
  /// Cree le paiement attendu.
  const PaiementAttendu({
    required this.eleveId,
    required this.montant,
    required this.mois,
    required this.ferme,
    this.limite,
  });

  /// Lit une ligne du serveur.
  factory PaiementAttendu.depuisJson(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'paiement');
    return PaiementAttendu(
      eleveId: texteJson(j, 'eleveId'),
      montant: montantJson(j['montant'], 'montant'),
      mois: <DateTime>[
        for (final Object? m in listeJson(j['mois'], 'mois'))
          dateJson(m, 'mois'),
      ],
      limite: j['limite'] == null ? null : instantJson(j['limite'], 'limite'),
      ferme: booleenJson(j, 'ferme'),
    );
  }

  /// L'eleve.
  final String eleveId;

  /// La somme, arretee par le serveur.
  final Montant montant;

  /// Les mois dus (le 1er de chacun).
  final List<DateTime> mois;

  /// L'instant ou l'entree en classe se ferme ; `null` quand rien ne la ferme.
  final DateTime? limite;

  /// L'entree en classe est deja fermee.
  final bool ferme;
}

/// Ou en est le paiement d'un eleve d'une classe, pour la direction.
enum EtatPaiementEleve {
  /// Il reste a payer.
  aPayer('a_payer'),

  /// Il reste a payer et l'entree est fermee.
  enRetard('en_retard'),

  /// A jour.
  paye('paye'),

  /// Rien n'est demande (acces offert, bourse entiere, classe sans paiement).
  exonere('exonere'),

  /// Aucune facture encore (la classe attend son enseignant).
  pasEncore('pas_encore'),

  /// Un paiement attend sa confirmation.
  enConfirmation('en_confirmation');

  const EtatPaiementEleve(this.code);

  /// Le code du serveur.
  final String code;

  /// Vrai quand la famille doit encore payer.
  bool get du => this == aPayer || this == enRetard;
}

/// Le paiement d'un eleve d'une classe.
@immutable
class PaiementEleveClasse {
  /// Cree la ligne.
  const PaiementEleveClasse({
    required this.eleveId,
    required this.prenom,
    required this.etat,
    required this.montant,
    this.eteint = false,
  });

  /// Lit une ligne du serveur ; un etat inconnu leve, jamais devine.
  factory PaiementEleveClasse.depuisJson(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'eleve');
    final String code = texteJson(j, 'etat');
    return PaiementEleveClasse(
      eleveId: texteJson(j, 'eleveId'),
      prenom: j['prenom'] as String? ?? '',
      etat: EtatPaiementEleve.values.firstWhere(
        (EtatPaiementEleve e) => e.code == code,
        orElse: () => throw FormatException('etat de paiement inconnu: $code'),
      ),
      montant: montantJson(j['montant'], 'montant'),
      eteint: j['eteint'] == true,
    );
  }

  /// L'eleve.
  final String eleveId;

  /// Son prenom.
  final String prenom;

  /// Son etat.
  final EtatPaiementEleve etat;

  /// Ce qui reste a payer ; [eteint] : une dette d'avant, gardee au dossier.
  final Montant montant;

  /// Le paiement est eteint pour la classe de l'eleve : rien n'est demande.
  final bool eteint;

  /// Ce qui reste du au dossier d'un eleve a qui rien n'est demande.
  bool get resteAuDossier =>
      eteint && etat == EtatPaiementEleve.exonere && montant.mineur > 0;
}

/// La lecture du serveur.
abstract interface class PortPaiementsAttendus {
  /// Ce que doit la personne connectee, par eleve.
  Future<List<PaiementAttendu>> attendus();

  /// Le paiement de chaque eleve de [classeId] (direction).
  Future<List<PaiementEleveClasse>> deLaClasse(String classeId);
}

/// L'adaptateur du serveur.
class PaiementsAttendusSupabase implements PortPaiementsAttendus {
  /// Cree l'adaptateur sur un appel.
  const PaiementsAttendusSupabase(this._rpc);

  final AppelRpc _rpc;

  Future<List<Object?>> _liste(String nom, [Map<String, dynamic>? p]) async {
    try {
      return listeJson(await _rpc(nom, p), nom);
    } on PostgrestException catch (e) {
      // Pas encore installee, ou pas pour cette personne : rien a dire.
      if (e.code == 'PGRST202' || e.code == '42883' || e.code == '42501') {
        return const <Object?>[];
      }
      rethrow;
    }
  }

  @override
  Future<List<PaiementAttendu>> attendus() async => <PaiementAttendu>[
    for (final Object? l in await _liste('paiements_attendus'))
      PaiementAttendu.depuisJson(l),
  ];

  @override
  Future<List<PaiementEleveClasse>> deLaClasse(String classeId) async =>
      <PaiementEleveClasse>[
        for (final Object? l in await _liste(
          'paiements_classe_direction',
          <String, dynamic>{'p_classe': classeId},
        ))
          PaiementEleveClasse.depuisJson(l),
      ];
}

/// Aucune source (demonstration, essais).
class PaiementsAttendusAbsents implements PortPaiementsAttendus {
  /// Cree le port vide.
  const PaiementsAttendusAbsents();

  @override
  Future<List<PaiementAttendu>> attendus() async => const <PaiementAttendu>[];

  @override
  Future<List<PaiementEleveClasse>> deLaClasse(String classeId) async =>
      const <PaiementEleveClasse>[];
}

/// Le port de l'application.
final Provider<PortPaiementsAttendus> portPaiementsAttendusProvider =
    Provider<PortPaiementsAttendus>((Ref _) {
      if (Env.playgroundActif) return const PaiementsAttendusAbsents();
      try {
        return PaiementsAttendusSupabase(
          appelRpcSupabase(Supabase.instance.client),
        );
      } on Object {
        return const PaiementsAttendusAbsents();
      }
    });

/// Ce que doit la personne connectee, par eleve.
final FutureProvider<Map<String, PaiementAttendu>> paiementsAttendusProvider =
    FutureProvider.autoDispose<Map<String, PaiementAttendu>>((Ref ref) async {
      surveillerPersonneConnectee(ref);
      return <String, PaiementAttendu>{
        for (final PaiementAttendu p
            in await ref.watch(portPaiementsAttendusProvider).attendus())
          p.eleveId: p,
      };
    });

/// Le paiement des eleves d'une classe (direction).
final FutureProviderFamily<List<PaiementEleveClasse>, String>
paiementsClasseProvider = FutureProvider.autoDispose
    .family<List<PaiementEleveClasse>, String>((Ref ref, String classeId) {
      surveillerPersonneConnectee(ref);
      return ref.watch(portPaiementsAttendusProvider).deLaClasse(classeId);
    });
