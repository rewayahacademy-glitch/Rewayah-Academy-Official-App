// Le serveur du remboursement vu par la direction, en memoire et au niveau de
// ses appels : les adaptateurs de l'application sont les vrais, les ecrans
// aussi. Ses reponses partent de vraies reponses de la base
// (`test/fixtures/remboursement/serveur.json`), pour des foyers inventes.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/demandes_remboursement_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_remboursements_direction.dart';
import 'package:rewayah_academy/core/capacites/port_tarifs_particuliers.dart';
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/remboursements_direction_supabase.dart';
import 'package:rewayah_academy/core/capacites/tarifs_particuliers_supabase.dart';
import 'package:rewayah_academy/core/capacites/validations_finance_supabase.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/decision_remboursement.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, PostgrestException;

import '../../foyer/support_remboursement.dart'
    show
        AppelRecu,
        copie,
        objet,
        objets,
        prevoir,
        refusBase,
        reponsesServeur,
        simple;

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

/// Une vraie demande [cas] de `a_valider_cas` : `incertain` (le prestataire n'a
/// pas repondu), `depart_loin` (un arret dont le depart s'enregistre a la main),
/// `credit` (l'eleve a un credit de parrainage), `academie_arrete` (acceptee, la
/// direction a ecrit la somme).
Map<String, dynamic> demandeCas(String cas) =>
    copie(objet(reponsesServeur()['a_valider_cas'])[cas]);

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
  bool aSaisir = false,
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
    'aSaisir': aSaisir,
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

/// Ce que le contrat prevoit pour un paiement, vu par la direction : la vraie
/// reponse [cas] de la base, changee par [champs] (premier niveau) et [raisons]
/// (raison par raison, par son code).
Map<String, dynamic> previsionDirection(
  String cas, {
  Map<String, dynamic> champs = const <String, dynamic>{},
  Map<String, Map<String, dynamic>> raisons =
      const <String, Map<String, dynamic>>{},
}) => <String, dynamic>{
  ...copie(prevoir(cas)),
  ...champs,
  'raisons': <Map<String, dynamic>>[
    for (final Map<String, dynamic> r in objets(prevoir(cas)['raisons']))
      <String, dynamic>{...r, ...?raisons[r['code']]},
  ],
};

/// Un vrai paiement de la liste, change par [champs] (premier niveau) et
/// [detail]. [parCarte] : faux pour un paiement note a la main.
Map<String, dynamic> paiementListe({
  bool parCarte = true,
  Map<String, dynamic> champs = const <String, dynamic>{},
  Map<String, dynamic> detail = const <String, dynamic>{},
}) {
  final Map<String, dynamic> p = copie(
    objets(reponsesServeur()['paiements'])[parCarte ? 0 : 1],
  );
  return <String, dynamic>{
    ...p,
    ...champs,
    'detail': <String, dynamic>{...objet(p['detail']), ...detail},
  };
}

/// Le paiement de `prevoir('direction')` : par carte, dans le delai, deux
/// seances suivies.
Map<String, dynamic> paiementDansLeDelai() => paiementListe(
  champs: <String, dynamic>{
    'paye_le': prevoir('direction')['payeLe'],
    'montant_propose_mineur': 4654,
  },
  detail: <String, dynamic>{
    'paiement_id': '166',
    'regle': 'delai',
    'montant_mineur': 4654,
    'seances_suivies': 2,
    'prix_seance_mineur': 423,
    'seances_deduites_mineur': 846,
    'jours_depuis_paiement': 0,
  },
);

/// Un paiement tel que la base d'avant le rend, dans le delai : elle ne le nomme
/// pas, et [rendu] y compte ensemble l'argent rendu et celui que la banque
/// retient. Sans aucune seance suivie, elle donne un prix de seance nul.
Map<String, dynamic> paiementDAvant({
  int seances = 2,
  int rendu = 0,
  int? propose,
  String regle = 'delai',
  String commande = 'c1',
  String payeLe = '2026-12-20T09:00:00+00:00',
}) {
  final int deduit = 423 * seances;
  final int reste = 5500 - deduit - rendu;
  final int montant = propose ?? (reste > 0 ? reste : 0);
  return <String, dynamic>{
    'commande_id': commande,
    'reference': 'RWY-ES000001',
    'paye_le': payeLe,
    'devise': 'USD',
    'paye_mineur': 5500,
    'montant_propose_mineur': montant,
    'detail': <String, dynamic>{
      'regle': regle,
      'delai_jours': 14,
      'politique': 'v2.2.0',
      'devise': 'USD',
      'paye_mineur': 5500,
      'montant_mineur': montant,
      'deja_rendu_mineur': rendu,
      'en_cours_mineur': 0,
      'mois_commences': 0,
      'prix_mensuel_mineur': 5500,
      'prix_seance_mineur': seances == 0 ? 0 : 423,
      'seances_suivies': seances,
      'seances_deduites_mineur': deduit,
      'jours_depuis_paiement': 0,
    },
  };
}

/// Les textes lus sous [parent], colles.
String luSous(WidgetTester tester, Finder parent) => simple(
  tester
      .widgetList<RichText>(
        find.descendant(of: parent, matching: find.byType(RichText)),
      )
      .map((RichText r) => r.text.toPlainText())
      .join('\n'),
);

/// De combien la feuille qui porte [corps] est descendue : 0 quand son titre se
/// lit.
double descenteDe(WidgetTester tester, Finder corps) => tester
    .state<ScrollableState>(
      find.ancestor(of: corps, matching: find.byType(Scrollable)).first,
    )
    .position
    .pixels;

/// La phrase au-dessus des boutons d'une feuille de remboursement.
String phraseDuPied(WidgetTester tester) => simple(
  tester.widget<Text>(find.byKey(ClesDecisionRemboursement.phrase)).data!,
);

/// Le libelle de son bouton plein.
String libelleDuPied(WidgetTester tester) => simple(
  tester
      .widget<ActionPrincipale>(find.byKey(ClesDecisionRemboursement.agir))
      .libelle,
);

/// L'eleve dont la direction rend un paiement.
const String eleveRembourse = 'e0000001-0000-4000-8000-000000000001';

/// La demande que le serveur ecrit quand la direction rend d'elle-meme.
const String demandeDeLaDirection = 'd0000000-0000-4000-8000-000000000009';

/// L'eleve des demandes de [demandeCas].
String objetDe(Map<String, dynamic> demande) => demande['objetId'] as String;

/// Ce que repond la fonction d'envoi, et ce que la demande devient.
enum EnvoiServeur {
  /// Parti ; le prestataire confirmera.
  envoye,

  /// Deja rendu.
  rembourse,

  /// La banque a refuse, et la demande le dit.
  refuse,

  /// Le prestataire n'a pas repondu : l'argent est peut-etre parti, la demande
  /// reste a envoyer et le dit.
  incertain,

  /// L'argent est parti, mais la base ne l'a pas note : la demande reste a
  /// envoyer, sans rien en dire.
  pasNote,

  /// La fonction n'a rien pu faire.
  indisponible,

  /// Aucune reponse, rien n'a bouge.
  coupure,
}

/// Le refus de la fonction d'envoi, tel qu'elle l'ecrit.
Map<String, dynamic> refusEnvoi(
  int statut,
  String erreur, [
  Map<String, dynamic> suite = const <String, dynamic>{},
]) => lireEchecEnvoi(
  FunctionException(
    status: statut,
    details: <String, dynamic>{'error': erreur, ...suite},
  ),
);

/// Le serveur vu par la direction.
class ServeurDirection {
  /// Cree le serveur avec [demandes] ; les vraies par defaut.
  ServeurDirection({List<Map<String, dynamic>>? demandes})
    : demandes = demandes ?? demandesDirection();

  /// Les demandes, dans l'ordre de la base.
  List<Map<String, dynamic>> demandes;

  /// Ce que rend `remboursement_prevoir`.
  Map<String, dynamic> prevision = prevoir('direction');

  /// Ce qu'il rend pour un paiement precis, par son identifiant.
  Map<String, Map<String, dynamic>> previsions =
      <String, Map<String, dynamic>>{};

  /// Les paiements d'un eleve, `p_tout` compris.
  List<Object?> paiements = reponsesServeur()['paiements'] as List<Object?>;

  /// Les eleves dont il reste une somme a rendre.
  List<String> eleves = <String>[eleveRembourse];

  /// La base d'avant : ni demandes, ni `p_tout`.
  bool baseDAvant = false;

  /// La base d'avant, remise apres coup : ce qu'elle ne sert plus est ferme, et
  /// non absent.
  bool remise = false;

  /// Les paiements que rend cette base d'avant.
  List<Object?> paiementsDAvant =
      reponsesServeur()['paiements_avant'] as List<Object?>;

  /// Un compte du comptable : le serveur lui ferme tout ce qui rend de l'argent,
  /// et sa liste de demandes est vide.
  bool comptable = false;

  /// Ce que lance `remboursement_confirmer`, ou `null`.
  Exception? echecConfirmation;

  /// Ce que lance la prochaine lecture des demandes, ou `null`.
  Exception? echecListe;

  /// Ce que lance la lecture des paiements d'un eleve, ou `null`.
  Exception? echecPaiements;

  /// Ce que lance `remboursement_prevoir`, ou `null`.
  Exception? echecPrevision;

  /// Ce que lance la prochaine decision, ou `null`.
  Exception? echecDecision;

  /// La prochaine decision est enregistree, mais sa reponse se perd.
  bool reponsePerdue = false;

  /// Ce qu'attendent les lectures d'un paiement avant de repondre.
  Completer<void>? attenteLecture;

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

  /// Ce que devient une demande juste avant de partir vers l'application : les
  /// captures y mettent des noms et des mots inventes, dans leur langue.
  Map<String, dynamic> Function(Map<String, dynamic> d) presente = (
    Map<String, dynamic> d,
  ) => d;

  /// Ce qu'une autre personne de la direction vient d'accorder.
  Map<String, dynamic>? _accorde;

  int _remboursements = 0;

  /// Ce que la direction a rendu d'elle-meme, par cle : une cle rejouee rend la
  /// meme demande.
  final Map<String, Map<String, dynamic>> _rendus =
      <String, Map<String, dynamic>>{};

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
    // Aucun prix particulier : sa section reste vide derriere les feuilles.
    portTarifsParticuliersProvider.overrideWithValue(
      TarifsParticuliersSupabase.avecAppel(
        (String _, Map<String, dynamic>? _) async => const <Object?>[],
      ),
    ),
  ];

  /// Un appel de l'application.
  Future<Object?> appeler(
    String fonction, [
    Map<String, dynamic>? params,
  ]) async {
    final Map<String, dynamic> p = params ?? <String, dynamic>{};
    appels.add((fonction: fonction, params: p));
    final PostgrestException absente = remise
        ? refusBase('42501')
        : const PostgrestException(message: 'absente', code: 'PGRST202');
    if (comptable && fonction != 'finance_validations_lister') {
      throw baseDAvant && p.containsKey('p_tout')
          ? absente
          : refusBase('42501');
    }
    switch (fonction) {
      case 'finance_validations_lister':
        if (echecListe case final Exception e) throw e;
        return jsonDecode(
          jsonEncode(<Object?>[
            if (!baseDAvant && !comptable)
              for (final Map<String, dynamic> d in demandes)
                if ((p['p_nature'] == null || p['p_nature'] == d['nature']) &&
                    (p['p_objet'] == null || p['p_objet'] == d['objetId']))
                  presente(copie(d)),
          ]),
        );
      case 'remboursement_eleves_remboursables':
        if (baseDAvant && p.containsKey('p_tout')) throw absente;
        return eleves;
      case 'remboursement_paiements_eleve':
        if (baseDAvant && p.containsKey('p_tout')) throw absente;
        await attenteLecture?.future;
        if (echecPaiements case final Exception e) throw e;
        return jsonDecode(jsonEncode(baseDAvant ? paiementsDAvant : paiements));
      case 'remboursement_confirmer':
        if (echecConfirmation case final Exception e) throw e;
        return 'r-avant';
    }
    if (baseDAvant) throw absente;
    switch (fonction) {
      case 'remboursement_prevoir':
        await attenteLecture?.future;
        if (echecPrevision case final Exception e) throw e;
        final String id = '${p['p_paiement']}';
        return copie(<String, Object?>{..._prevue(id), 'paiementId': id});
      case 'remboursement_demande_decider':
        await attente?.future;
        if (echecDecision case final Exception e) throw e;
        return presente(
          copie(
            _decider(
              demandes.firstWhere(
                (Map<String, dynamic> d) => d['id'] == p['p_demande'],
              ),
              p,
            ),
          ),
        );
      case 'remboursement_rendre':
        await attente?.future;
        if (echecDecision case final Exception e) throw e;
        if (_accorde case final Map<String, dynamic> a) {
          // La meme decision est celle deja prise ; une autre est refusee.
          final bool meme =
              a['raison'] == p['p_raison'] &&
              objet(a['montant'])['mineur'] == p['p_montant'] &&
              objet(a['remboursement'])['resteEnClasse'] ==
                  p['p_reste_en_classe'];
          if (!meme) throw refusBase('RB013', a['id']);
          return presente(copie(a));
        }
        final Map<String, dynamic> rendu = _rendus[p['p_cle'] as String] ??=
            _rendre(p);
        if (reponsePerdue) {
          reponsePerdue = false;
          throw TimeoutException('sans reponse');
        }
        return presente(copie(rendu));
    }
    throw UnimplementedError(fonction);
  }

  /// Une autre personne de la direction vient de rendre [montant] sur le
  /// paiement [paiement]. [parti] : l'argent est deja envoye.
  void accorder(
    RaisonRemboursement raison,
    int montant, {
    bool? reste,
    bool parti = true,
    String paiement = '166',
  }) {
    final Map<String, dynamic> d = _rendre(<String, dynamic>{
      'p_paiement': paiement,
      'p_raison': raison.code,
      'p_montant': montant,
      'p_reste_en_classe': reste,
    });
    if (parti) {
      objet(d['remboursement'])
        ..['etape'] = 'envoyee'
        ..['aEnvoyer'] = false;
    }
    _accorde = d;
  }

  Map<String, dynamic> _prevue(String paiement) =>
      previsions[paiement] ?? prevision;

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
        if (etape == 'incertain') {
          r['incertainLe'] = '2026-12-24T12:00:00+00:00';
          continue;
        }
        r['etape'] = etape;
        r['aEnvoyer'] = false;
        r['incertainLe'] = null;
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
        return refusEnvoi(502, 'remboursement refuse par le prestataire');
      case EnvoiServeur.incertain:
        devient('incertain');
        return refusEnvoi(504, 'remboursement a verifier', <String, dynamic>{
          'demandeId': id,
          'etat': 'incertain',
        });
      case EnvoiServeur.pasNote:
        return refusEnvoi(502, 'remboursement a verifier');
      case EnvoiServeur.indisponible:
        return refusEnvoi(503, 'remboursement indisponible');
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
    final Map<String, dynamic> prevision = _prevue('${p['p_paiement']}');
    final Map<String, dynamic> raison = objets(prevision['raisons'])
        .firstWhere((Map<String, dynamic> r) => r['code'] == p['p_raison']);
    int mineur(String cle) => objet(prevision[cle])['mineur'] as int;
    final int? ecrit = p['p_montant'] as int?;
    final Object? conseille = raison['montant'];
    if (ecrit == null && conseille == null) {
      throw refusBase('RB014', '${mineur('reste')}');
    }
    final int montant = ecrit ?? objet(conseille)['mineur'] as int;
    final Map<String, dynamic> d = demandeDirection(
      annulation,
      champs: <String, dynamic>{
        'id': demandeDeLaDirection,
        'demandeur': 'Direction ES',
        'objetId': eleves.first,
        'objet': 'Nour ES (ES-ELV-0002)',
        'raison': p['p_raison'],
        'montant': somme(montant),
      },
      remboursement: <String, dynamic>{
        'paiementId': '${p['p_paiement']}',
        'origine': 'direction',
        'mot': p['p_mot'],
        'moyen': prevision['moyen'],
        'classe': raison['classe'],
        'finLe': raison['finLe'],
        'issues': raison['issues'],
        'enClasse': prevision['enClasse'],
        'paye': prevision['paye'],
        'dejaRendu': prevision['dejaRendu'],
        'reste': somme(mineur('reste') - montant),
        'conseille': conseille ?? somme(0),
        'plancher': somme(0),
        'aSaisir': raison['aSaisir'] ?? false,
        'creditParrainage': raison['creditParrainage'],
      },
    );
    demandes = <Map<String, dynamic>>[d, ...demandes];
    return _decider(d, <String, dynamic>{...p, 'p_motif': p['p_mot']});
  }
}

/// Un eleve qui n'a rien a payer.
class ElevesSansPaiement implements PortPaiementsSaisis {
  /// Cree la source.
  const ElevesSansPaiement({
    this.prenom = 'Nour',
    this.nom = 'ES',
    this.matricule = 'ES-ELV-0002',
  });

  /// Qui est l'eleve.
  final String prenom;

  /// Son nom.
  final String nom;

  /// Son matricule.
  final String matricule;

  @override
  Future<List<ElevePourPaiement>> eleves() async => <ElevePourPaiement>[
    ElevePourPaiement(
      profilId: eleveRembourse,
      prenom: prenom,
      nom: nom,
      matricule: matricule,
      resteAPayer: const Montant(0, 'USD'),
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
