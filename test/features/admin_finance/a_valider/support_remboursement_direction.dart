// Le serveur du remboursement vu par la direction, en memoire et au niveau de
// ses appels : les adaptateurs de l'application sont les vrais, les ecrans
// aussi. Ses reponses partent de vraies reponses de la base
// (`test/fixtures/remboursement/serveur.json`), pour des foyers inventes.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/capacites/demandes_remboursement_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_remboursements_direction.dart';
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/remboursements_direction_supabase.dart';
import 'package:rewayah_academy/core/capacites/validations_finance_supabase.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../foyer/support_remboursement.dart'
    show AppelRecu, copie, objet, objets, prevoir, reponsesServeur;

/// Les vraies demandes lues par la direction, dans l'ordre de la base.
List<Map<String, dynamic>> demandesDirection({String prenom = 'Nour'}) =>
    objets(reponsesServeur(prenom: prenom)['a_valider']);

/// Une demande « autre », hors delai, par carte, sans somme prevue.
const int autreSansSomme = 0;

/// Une demande « autre », dans le delai, payee autrement, avec un mois a venir.
const int autreALaMain = 1;

/// Une annulation dans le delai : la somme ne se choisit pas.
const int annulation = 2;

/// Une demande refusee.
const int refusee = 3;

/// Un arret accepte, pas encore envoye.
const int arretAEnvoyer = 4;

/// « L'academie arrete », refuse par la banque.
const int echecBanque = 5;

/// Un depart rembourse.
const int departRembourse = 7;

/// La demande [i], changee par [champs] (premier niveau) et [remboursement].
Map<String, dynamic> demandeDirection(
  int i, {
  Map<String, dynamic> champs = const <String, dynamic>{},
  Map<String, dynamic> remboursement = const <String, dynamic>{},
}) {
  final Map<String, dynamic> d = copie(demandesDirection()[i]);
  return <String, dynamic>{
    ...d,
    ...champs,
    'remboursement': <String, dynamic>{
      ...objet(d['remboursement']),
      ...remboursement,
    },
  };
}

/// Un montant tel que la base l'ecrit.
Map<String, dynamic> somme(int mineur) => <String, dynamic>{
  'mineur': mineur,
  'devise': 'USD',
};

/// Une demande ouverte de la raison [raison], par carte : la direction accepte
/// ou refuse. [effet] : ce que devient la classe.
Map<String, dynamic> demandeOuverte(
  String raison,
  String effet, {
  int conseille = 4654,
  int? plancher,
  int reste = 5500,
  bool dansDelai = false,
  bool refusPossible = true,
  bool enClasse = true,
  String? finLe,
  String? mot,
  Map<String, dynamic>? issues,
  int seances = 0,
}) => demandeDirection(
  annulation,
  champs: <String, dynamic>{
    'raison': raison,
    'montant': somme(conseille),
    'actions': <String>['accepter', if (refusPossible) 'refuser'],
  },
  remboursement: <String, dynamic>{
    'classe': effet,
    'conseille': somme(conseille),
    'plancher': somme(plancher ?? 0),
    'reste': somme(reste),
    'dansDelai': dansDelai,
    'refusPossible': refusPossible,
    'enClasse': enClasse,
    'finLe': finLe,
    'mot': mot,
    'seancesSuivies': seances,
    'issues': ?issues,
  },
);

/// Les deux issues d'une decision libre.
Map<String, dynamic> issues(int conseille, {int? geste, int? aVenir}) =>
    <String, dynamic>{
      'sort': <String, dynamic>{'montant': somme(conseille)},
      'reste': <String, dynamic>{
        'montant': somme(conseille),
        'geste': geste == null ? null : somme(geste),
        'aVenir': aVenir == null ? null : somme(aVenir),
      },
    };

/// Ce que repond la fonction d'envoi, et ce que la demande devient.
enum EnvoiServeur {
  /// Parti ; le prestataire confirmera.
  envoye,

  /// Deja rendu.
  rembourse,

  /// La banque a refuse, et la demande le dit.
  refuse,

  /// L'argent est peut-etre parti : la fonction ne le sait pas, la demande reste
  /// a envoyer.
  incertain,

  /// Aucune reponse, rien n'a bouge.
  coupure,
}

/// Le serveur vu par la direction.
class ServeurDirection {
  /// Cree le serveur avec [demandes] ; les vraies par defaut.
  ServeurDirection({List<Map<String, dynamic>>? demandes})
    : demandes = demandes ?? demandesDirection();

  /// Les demandes, dans l'ordre de la base.
  List<Map<String, dynamic>> demandes;

  /// Ce que rend `remboursement_prevoir`.
  Map<String, dynamic> prevision = prevoir('direction');

  /// Les paiements d'un eleve, `p_tout` compris.
  List<Object?> paiements = reponsesServeur()['paiements'] as List<Object?>;

  /// Les eleves dont il reste une somme a rendre.
  List<String> eleves = <String>['e2'];

  /// La base d'avant : ni demandes, ni `p_tout`.
  bool baseDAvant = false;

  /// Ce que lance la prochaine lecture des demandes, ou `null`.
  Exception? echecListe;

  /// Ce que lance la prochaine decision, ou `null`.
  Exception? echecDecision;

  /// Ce qu'attend une decision avant de repondre.
  Completer<void>? attente;

  /// Ce qu'attend un envoi avant de repondre.
  Completer<void>? attenteEnvoi;

  /// Ce que font les envois, l'un apres l'autre ; le dernier se repete.
  List<EnvoiServeur> suites = <EnvoiServeur>[EnvoiServeur.envoye];

  /// Ce qui a ete envoye, dans l'ordre.
  final List<String> envois = <String>[];

  /// Tout ce qui a ete appele.
  final List<AppelRecu> appels = <AppelRecu>[];

  int _remboursements = 0;

  /// Les appels a [fonction].
  List<Map<String, dynamic>> recus(String fonction) => <Map<String, dynamic>>[
    for (final AppelRecu a in appels)
      if (a.fonction == fonction) a.params,
  ];

  /// Les decisions recues.
  List<Map<String, dynamic>> get decisions =>
      recus('remboursement_demande_decider');

  /// Les sources de l'application, branchees sur ce serveur.
  List<Override> surcharges({
    PortPaiementsSaisis paiementsSaisis = const ElevesSansPaiement(),
  }) => <Override>[
    portValidationsFinanceProvider.overrideWithValue(
      ValidationsFinanceSupabase.avecAppel(appeler),
    ),
    portRemboursementsDirectionProvider.overrideWithValue(
      RemboursementsDirectionSupabase.avecAppels(appeler, envoyer),
    ),
    portDemandesRemboursementProvider.overrideWithValue(
      DemandesRemboursementSupabase.avecAppel(appeler),
    ),
    portPaiementsSaisisProvider.overrideWithValue(paiementsSaisis),
  ];

  /// Un appel de l'application.
  Future<Object?> appeler(
    String fonction, [
    Map<String, dynamic>? params,
  ]) async {
    final Map<String, dynamic> p = params ?? <String, dynamic>{};
    appels.add((fonction: fonction, params: p));
    const PostgrestException absente = PostgrestException(
      message: 'absente',
      code: 'PGRST202',
    );
    switch (fonction) {
      case 'finance_validations_lister':
        if (echecListe case final Exception e) throw e;
        return jsonDecode(
          jsonEncode(<Object?>[
            if (!baseDAvant)
              for (final Map<String, dynamic> d in demandes)
                if ((p['p_nature'] == null || p['p_nature'] == d['nature']) &&
                    (p['p_objet'] == null || p['p_objet'] == d['objetId']))
                  d,
          ]),
        );
      case 'remboursement_eleves_remboursables':
        if (baseDAvant && p.containsKey('p_tout')) throw absente;
        return eleves;
      case 'remboursement_paiements_eleve':
        if (baseDAvant && p.containsKey('p_tout')) throw absente;
        return jsonDecode(
          jsonEncode(
            baseDAvant ? reponsesServeur()['paiements_avant'] : paiements,
          ),
        );
      case 'remboursement_confirmer':
        return 'r-avant';
    }
    if (baseDAvant) throw absente;
    switch (fonction) {
      case 'remboursement_prevoir':
        return copie(<String, Object?>{
          ...prevision,
          'paiementId': '${p['p_paiement']}',
        });
      case 'remboursement_demande_decider':
        await attente?.future;
        if (echecDecision case final Exception e) throw e;
        return copie(
          _decider(
            demandes.firstWhere(
              (Map<String, dynamic> d) => d['id'] == p['p_demande'],
            ),
            p,
          ),
        );
      case 'remboursement_rendre':
        await attente?.future;
        if (echecDecision case final Exception e) throw e;
        return copie(_rendre(p));
    }
    throw UnimplementedError(fonction);
  }

  /// La fonction d'envoi existante.
  Future<Object?> envoyer(Map<String, dynamic> corps) async {
    final String id = corps['demandeId']! as String;
    final EnvoiServeur suite = envois.length < suites.length
        ? suites[envois.length]
        : suites.last;
    envois.add(id);
    await attenteEnvoi?.future;
    void devient(String etape) {
      for (final Map<String, dynamic> d in demandes) {
        final Map<String, dynamic> r = objet(d['remboursement']);
        if (r['remboursementId'] != id) continue;
        r['etape'] = etape;
        r['aEnvoyer'] = false;
        // L'argent n'est pas arrive : il se rend de nouveau.
        if (etape == 'echec') r['reste'] = r['paye'];
      }
    }

    switch (suite) {
      case EnvoiServeur.envoye:
        devient('envoyee');
        return <String, dynamic>{'demandeId': id, 'etat': 'envoyee'};
      case EnvoiServeur.rembourse:
        devient('remboursee');
        return <String, dynamic>{'demandeId': id, 'etat': 'remboursee'};
      case EnvoiServeur.refuse:
        devient('echec');
        return <String, dynamic>{'etat': 'echec'};
      case EnvoiServeur.incertain:
        return <String, dynamic>{'etat': 'echec'};
      case EnvoiServeur.coupure:
        throw TimeoutException('sans reponse');
    }
  }

  Map<String, dynamic> _decider(
    Map<String, dynamic> d,
    Map<String, dynamic> p,
  ) {
    final Map<String, dynamic> r = objet(d['remboursement']);
    // Un envoi refuse par la banque repart : meme decision, meme somme.
    final bool relance = r['etape'] == 'echec';
    d['actions'] = <String>[];
    d['decideur'] = 'Direction ES';
    d['dateDecision'] = '2026-12-24T12:00:00+00:00';
    if (p['p_decision'] == 'refuser') {
      d['etat'] = 'refusee';
      d['motif'] = p['p_motif'];
      r['etape'] = 'refusee';
      return d;
    }
    final bool carte = r['moyen'] == 'carte';
    d['etat'] = 'validee';
    r['etape'] = carte ? 'acceptee' : 'remboursee';
    r['aEnvoyer'] = carte;
    r['remboursementId'] = carte ? 'envoi-${++_remboursements}' : null;
    if (relance) return d;
    final Object? choix = p['p_reste_en_classe'];
    final Object? deux = r.remove('issues');
    final int montant =
        (p['p_montant'] as int?) ?? objet(r['conseille'])['mineur'] as int;
    d['montant'] = somme(montant);
    d['motif'] = p['p_motif'];
    d['reference'] = p['p_reference'];
    r['resteEnClasse'] = choix;
    if (r['classe'] == 'sort' || choix == false) {
      r['sortiLe'] = '2026-12-24T12:00:00+00:00';
      r['enClasse'] = false;
    }
    if (choix == true) {
      final Object? aVenir = deux == null
          ? null
          : objet(objet(deux)['reste'])['aVenir'];
      final int mois = aVenir == null ? 0 : objet(aVenir)['mineur'] as int;
      r['geste'] = montant > mois ? somme(montant - mois) : null;
    }
    return d;
  }

  Map<String, dynamic> _rendre(Map<String, dynamic> p) {
    final Map<String, dynamic> raison = objets(prevision['raisons'])
        .firstWhere((Map<String, dynamic> r) => r['code'] == p['p_raison']);
    final Map<String, dynamic> d = demandeDirection(
      annulation,
      champs: <String, dynamic>{
        'id': 'd0000000-0000-4000-8000-000000000009',
        'demandeur': 'Direction ES',
        'raison': p['p_raison'],
        'montant': somme(p['p_montant'] as int),
      },
      remboursement: <String, dynamic>{
        'paiementId': '${p['p_paiement']}',
        'origine': 'direction',
        'mot': p['p_mot'],
        'moyen': prevision['moyen'],
        'classe': raison['classe'],
        'finLe': raison['finLe'],
        'issues': raison['issues'],
        'plancher': somme(0),
      },
    );
    demandes = <Map<String, dynamic>>[d, ...demandes];
    return _decider(d, <String, dynamic>{...p, 'p_motif': p['p_mot']});
  }
}

/// Un eleve qui n'a rien a payer.
class ElevesSansPaiement implements PortPaiementsSaisis {
  /// Cree la source.
  const ElevesSansPaiement();

  @override
  Future<List<ElevePourPaiement>> eleves() async => const <ElevePourPaiement>[
    ElevePourPaiement(
      profilId: 'e2',
      prenom: 'Nour',
      nom: 'ES',
      matricule: 'ES-ELV-0002',
      resteAPayer: Montant(0, 'USD'),
    ),
  ];

  @override
  Future<PaiementEnregistre> enregistrer({
    required String profilId,
    required Montant montant,
    required String cle,
    String? reference,
  }) => throw UnimplementedError();

  @override
  Future<FacturesEmises> emettreFactures(DateTime mois) =>
      throw UnimplementedError();
}

/// La place du clavier d'un telephone.
const double clavierTelephone = 336;

/// Une fenetre de telephone, clavier ouvert.
const Size telephone = Size(390, 844);

/// La demande [json], lue comme l'application la lit.
RemboursementAValider remboursementLu(Map<String, dynamic> json) =>
    remboursementAValiderJson(json);
