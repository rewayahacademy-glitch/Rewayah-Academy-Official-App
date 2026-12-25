// La source rend, pour chaque demande, ce que la personne connectee peut en
// faire (`actions`, `blocages`) : l'ecran ne lit jamais un role. Les refus de
// decision ont leurs codes propres (RV001 demandeur, RV002 motif, RV003 deja
// decidee) et deviennent [RefusDecision] : rien n'a change. Toute autre erreur
// remonte telle quelle : l'issue est inconnue.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../communications/communications_supabase.dart' show estUuid;
import '../comptable/modeles_comptable.dart';
import '../comptable/statuts_comptable.dart';
import '../i18n/strings.g.dart';
import 'demandes_remboursement_supabase.dart' show remboursementAValiderJson;
import 'paiements_saisis_supabase.dart' show motifAVerifier;
import 'port_demandes_remboursement.dart' show RemboursementAValider;
import 'port_paiements_saisis.dart' show MotifRefusPaiement, RefusPaiement;
import 'port_validations_finance.dart';
import 'port_versement_ordres.dart' show RefusVersement;
import 'rpc_finance_supabase.dart';
import 'versement_ordres_supabase.dart';

const String _dependance = 'CPT-BR-09';

/// Les validations servies par Supabase.
class ValidationsFinanceSupabase implements PortValidationsFinance {
  /// Cree l'adaptateur sur le client de l'application.
  ValidationsFinanceSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  ValidationsFinanceSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  @override
  Future<List<DemandeValidation>> demandes(
    FiltreDemandesValidation filtre,
  ) async {
    // `p_objet` est un uuid cote serveur. Une ligne de paie a un identifiant
    // compose (`<enseignant>_<mois>`) : aucune demande ne peut la viser, et
    // l'envoyer ferait echouer la lecture (22P02), donc le bandeau d'erreur sur
    // le detail du paiement.
    final String? objet = filtre.objetId;
    if (objet != null && !estUuid(objet)) return const <DemandeValidation>[];
    return _demandes(filtre);
  }

  Future<List<DemandeValidation>> _demandes(
    FiltreDemandesValidation filtre,
  ) async => <DemandeValidation>[
    for (final Object? d in listeJson(
      await appelerFinance(
        _appel,
        'finance_validations_lister',
        _dependance,
        <String, dynamic>{
          'p_etat': switch (filtre.etat) {
            null => null,
            final EtatDemandeValidation e => etatValidationSql(e),
          },
          'p_nature': switch (filtre.nature) {
            null => null,
            final NatureDemandeValidation n => natureValidationSql(n),
          },
          'p_objet': filtre.objetId,
        },
      ),
      'demandes',
    ))
      // Une nature que cette version de l'application ne connait pas encore
      // reste a la source : elle se decide depuis une version a jour. Une
      // demande annulee par ses auteurs n'attend plus personne.
      if (objetJson(d, 'demande')
          case <String, dynamic>{
            'nature': final Object? n,
            'etat': != 'annulee',
          }
          when natureValidationJson(n) != null)
        demandeValidationJson(d),
  ];

  @override
  Future<DemandeValidation> decider({
    required String demandeId,
    required DecisionValidation decision,
    required String cleIdempotence,
    String? motif,
  }) async {
    final Object? brut;
    try {
      brut = await appelerFinance(
        _appel,
        'finance_validation_decider',
        _dependance,
        <String, dynamic>{
          'p_demande': demandeId,
          'p_decision': switch (decision) {
            DecisionValidation.valider => 'valider',
            DecisionValidation.refuser => 'refuser',
          },
          'p_motif': motif,
          'p_cle': cleIdempotence,
        },
      );
    } on PostgrestException catch (e) {
      throw switch (e.code) {
        'RV001' => const RefusDecision(
          MotifRefusDecision.demandeurNePeutPasValider,
        ),
        'RV002' => const RefusDecision(MotifRefusDecision.motifObligatoire),
        'RV003' => const RefusDecision(MotifRefusDecision.dejaDecidee),
        // Valider une saisie compte son argent, valider un versement engage un
        // mois : le refus dit sa vraie cause.
        '22023' => switch (motifAVerifier(e.message)) {
          final MotifRefusPaiement m => RefusPaiement(m),
          null => _refusDuVersement(e) ?? e,
        },
        _ => _refusDuVersement(e) ?? e,
      };
    }
    return demandeValidationJson(brut);
  }

  @override
  Future<List<EntreeJournal>> journal(String demandeId) async =>
      <EntreeJournal>[
        for (final Object? e in listeJson(
          await appelerFinance(
            _appel,
            'finance_validation_journal',
            _dependance,
            <String, dynamic>{'p_demande': demandeId},
          ),
          'journal',
        ))
          entreeJournalValidationJson(e),
      ];
}

/// Le refus propre a un versement ; nul pour tout autre refus.
RefusVersement? _refusDuVersement(PostgrestException e) {
  final RefusVersement? refus = refusVersementDe(e);
  return e.message.startsWith('versement_') ||
          refus?.cle == RefusVersement.doubleVerification
      ? refus
      : null;
}

/// L'etat tel que la base l'ecrit.
String etatValidationSql(EtatDemandeValidation e) => switch (e) {
  EtatDemandeValidation.enAttente => 'en_attente',
  EtatDemandeValidation.validee => 'validee',
  EtatDemandeValidation.refusee => 'refusee',
};

/// La nature telle que la base l'ecrit ; `null` pour une nature que la base
/// ne porte pas encore.
String? natureValidationSql(NatureDemandeValidation n) => switch (n) {
  NatureDemandeValidation.remboursement => 'remboursement',
  NatureDemandeValidation.paiementRecu => 'paiement_recu',
  NatureDemandeValidation.versement => 'versement',
  _ => null,
};

/// La nature rendue, ou `null` si cette version ne la connait pas.
NatureDemandeValidation? natureValidationJson(Object? v) => switch (v) {
  'remboursement' => NatureDemandeValidation.remboursement,
  'paiement_recu' => NatureDemandeValidation.paiementRecu,
  'versement' => NatureDemandeValidation.versement,
  _ => null,
};

EtatDemandeValidation _etatJson(Object? v) => switch (v) {
  'en_attente' => EtatDemandeValidation.enAttente,
  'validee' => EtatDemandeValidation.validee,
  'refusee' => EtatDemandeValidation.refusee,
  _ => throw FormatException('etat de validation inconnu: $v'),
};

RaisonBlocage _raisonJson(Object? v) => switch (v) {
  'paiement_hors_application' => RaisonBlocage.paiementHorsApplication,
  'auto_paiement' => RaisonBlocage.autoPaiement,
  'validation_requise' => RaisonBlocage.validationRequise,
  _ => throw FormatException('raison inconnue: $v'),
};

/// Une demande rendue par `finance_validations_lister` ou
/// `finance_validation_decider`.
DemandeValidation demandeValidationJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'demande');
  final NatureDemandeValidation? nature = natureValidationJson(j['nature']);
  if (nature == null) {
    throw FormatException('nature de validation inconnue: ${j['nature']}');
  }
  if (nature == NatureDemandeValidation.remboursement) {
    return _remboursementJson(j);
  }
  final Object? dateDecision = j['dateDecision'];
  final Set<ActionFinance> actions = <ActionFinance>{
    for (final Object? a in listeJson(j['actions'], 'actions'))
      if (a == 'approuver') ActionFinance.approuver,
  };
  final Object? versement = j['versement'];
  final Map<String, dynamic> blocages = objetJson(j['blocages'], 'blocages');
  final Object? blocage = blocages['approuver'];
  return DemandeValidation(
    id: texteJson(j, 'id'),
    nature: nature,
    date: instantJson(j['date'], 'date'),
    demandeur: texteJson(j, 'demandeur'),
    objet: texteJson(j, 'objet'),
    objetId: texteNullableJson(j, 'objetId'),
    montant: montantJson(j['montant'], 'montant'),
    raison: _raisonJson(j['raison']),
    // L'ordre dit deja le mois et la voie.
    precision: switch (texteNullableJson(j, 'reference')) {
      final String r when versement == null => t.comptable.validation.reference(
        reference: r,
      ),
      _ => null,
    },
    etat: _etatJson(j['etat']),
    decideur: texteNullableJson(j, 'decideur'),
    motifDecision: texteNullableJson(j, 'motif'),
    dateDecision: dateDecision == null
        ? null
        : instantJson(dateDecision, 'dateDecision'),
    permissions: PermissionsFinance(
      actions: actions,
      blocages: <ActionFinance, RaisonBlocage>{
        if (blocage != null) ActionFinance.approuver: _raisonJson(blocage),
      },
    ),
    versement: versement == null ? null : ordreVersementJson(versement),
  );
}

/// Une demande de remboursement : la meme liste, ses propres codes. Sa raison,
/// sa reference et ses gestes se lisent dans [DemandeValidation.remboursement].
DemandeValidation _remboursementJson(Map<String, dynamic> j) {
  final RemboursementAValider r = remboursementAValiderJson(j);
  final Object? dateDecision = j['dateDecision'];
  final Object? blocage = objetJson(j['blocages'], 'blocages')['accepter'];
  return DemandeValidation(
    id: texteJson(j, 'id'),
    nature: NatureDemandeValidation.remboursement,
    date: instantJson(j['date'], 'date'),
    // Un compte sans nom ne cache pas toute la liste.
    demandeur: texteNullableJson(j, 'demandeur') ?? '',
    objet: texteNullableJson(j, 'objet') ?? '',
    objetId: texteNullableJson(j, 'objetId'),
    // Sans somme arretee, la somme conseillee : zero quand il n'y en a pas.
    montant: montantNullableJson(j['montant'], 'montant') ?? r.conseille,
    raison: RaisonBlocage.validationRequise,
    etat: _etatJson(j['etat']),
    decideur: texteNullableJson(j, 'decideur'),
    motifDecision: texteNullableJson(j, 'motif'),
    dateDecision: dateDecision == null
        ? null
        : instantJson(dateDecision, 'dateDecision'),
    remboursement: r,
    permissions: PermissionsFinance(
      actions: <ActionFinance>{if (r.peutAccepter) ActionFinance.approuver},
      blocages: <ActionFinance, RaisonBlocage>{
        if (blocage != null) ActionFinance.approuver: _raisonJson(blocage),
      },
    ),
  );
}

/// Une entree de `finance_validation_journal` : l'action devient une phrase.
EntreeJournal entreeJournalValidationJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'entree');
  final v = t.comptable.validation.journal;
  final Object? action = j['action'];
  return EntreeJournal(
    id: texteJson(j, 'id'),
    date: instantJson(j['date'], 'date'),
    initiateur: texteJson(j, 'initiateur'),
    objet: switch (action) {
      'demandee' => v.demandee,
      'validee' => v.validee,
      'refusee' => v.refusee,
      _ => throw FormatException('action de journal inconnue: $action'),
    },
    montant: montantNullableJson(j['montant'], 'montant'),
    reference: texteNullableJson(j, 'reference'),
  );
}
