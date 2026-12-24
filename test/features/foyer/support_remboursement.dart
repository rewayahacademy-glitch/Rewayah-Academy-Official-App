// Un serveur du remboursement en memoire, au niveau de ses appels : l'adaptateur
// de l'application est le vrai, les ecrans aussi. Ses reponses sont de vraies
// reponses de la base (`test/fixtures/remboursement/serveur.json`), pour des
// foyers inventes.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/demandes_remboursement_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Les vraies reponses de la base. [prenom] remplace les noms de leurs eleves.
Map<String, dynamic> reponsesServeur({String prenom = 'Nour'}) => objet(
  jsonDecode(
    File('test/fixtures/remboursement/serveur.json')
        .readAsStringSync()
        .replaceAll(RegExp(r'Eleve\d+_\d+'), prenom),
  ),
);

/// [json] lu comme un objet.
Map<String, dynamic> objet(Object? json) => json! as Map<String, dynamic>;

/// [json] lu comme une liste d'objets.
List<Map<String, dynamic>> objets(Object? json) =>
    (json! as List<dynamic>).cast<Map<String, dynamic>>();

/// Ce que `remboursement_prevoir` rend pour [cas].
Map<String, dynamic> prevoir(String cas, {String prenom = 'Nour'}) =>
    objet(objet(reponsesServeur(prenom: prenom)['prevoir'])[cas]);

/// La raison [code] de [prevision].
Map<String, dynamic> raisonDe(Map<String, dynamic> prevision, String code) =>
    objets(prevision['raisons'])
        .firstWhere((Map<String, dynamic> r) => r['code'] == code);

/// La premiere vraie demande a l'etape [etat] qui remplit [si].
Map<String, dynamic> demandeA(
  String etat, {
  bool Function(Map<String, dynamic> d)? si,
}) => objets(reponsesServeur()['demandes']).firstWhere(
  (Map<String, dynamic> d) => d['etat'] == etat && (si?.call(d) ?? true),
);

/// Une copie que l'essai peut changer.
Map<String, dynamic> copie(Object? json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

/// Le refus [code] de la base, avec son [detail].
PostgrestException refusBase(String code, [Object? detail]) =>
    PostgrestException(message: 'refus', code: code, details: detail);

/// Un appel recu.
typedef AppelRecu = ({String fonction, Map<String, dynamic> params});

/// Le serveur : ce qu'il prevoit pour un paiement, les demandes de la personne,
/// et ce qu'il a recu.
class ServeurRemboursement {
  /// Cree le serveur ; [prevision] est ce que rend `remboursement_prevoir`.
  ServeurRemboursement({
    Map<String, dynamic>? prevision,
    List<Object?>? demandes,
  }) : prevision = prevision ?? prevoir('dans_delai'),
       demandes = demandes ?? <Object?>[];

  /// Ce que le contrat prevoit.
  Map<String, dynamic> prevision;

  /// Les demandes de la personne, la plus recente d'abord.
  List<Object?> demandes;

  /// Ce que lance `remboursement_prevoir`, ou `null`.
  Exception? echecPrevision;

  /// Ce que lance `mes_demandes_remboursement`, ou `null`.
  Exception? echecDemandes;

  /// Ce que lance `remboursement_demander`, ou `null`.
  Exception? echecDemande;

  /// Ce qu'attend `remboursement_demander` avant de repondre.
  Completer<void>? attente;

  /// Tout ce qui a ete appele.
  final List<AppelRecu> appels = <AppelRecu>[];

  /// Les appels a [fonction].
  List<Map<String, dynamic>> recus(String fonction) => <Map<String, dynamic>>[
    for (final AppelRecu a in appels)
      if (a.fonction == fonction) a.params,
  ];

  /// La base d'avant : aucune de ces fonctions.
  bool fonctionsAbsentes = false;

  /// L'adaptateur de l'application, branche sur ce serveur.
  late final PortDemandesRemboursement port =
      DemandesRemboursementSupabase.avecAppel(_appeler);

  Future<Object?> _appeler(
    String fonction, [
    Map<String, dynamic>? params,
  ]) async {
    appels.add((fonction: fonction, params: params ?? <String, dynamic>{}));
    if (fonctionsAbsentes) {
      throw const PostgrestException(message: 'absente', code: 'PGRST202');
    }
    switch (fonction) {
      case 'remboursement_prevoir':
        if (echecPrevision case final Exception e) throw e;
        return copie(<String, Object?>{
          ...prevision,
          'paiementId': '${params!['p_paiement']}',
        });
      case 'mes_demandes_remboursement':
        if (echecDemandes case final Exception e) throw e;
        return jsonDecode(jsonEncode(demandes));
      case 'remboursement_demander':
        await attente?.future;
        if (echecDemande case final Exception e) throw e;
        final Map<String, dynamic> demande = _enregistrer(params!);
        return copie(demande);
    }
    throw UnimplementedError(fonction);
  }

  Map<String, dynamic> _enregistrer(Map<String, dynamic> params) {
    final String code = params['p_raison'] as String;
    final Map<String, dynamic> raison = raisonDe(prevision, code);
    final Map<String, dynamic> demande = <String, dynamic>{
      ...demandeA('demandee'),
      'id': 'd0000000-0000-4000-8000-000000000001',
      'paiementId': '${params['p_paiement']}',
      'eleveId': prevision['eleveId'],
      'prenom': prevision['prenom'],
      'raison': code,
      'mot': params['p_mot'],
      'classe': raison['classe'],
      'montant': raison['montant'],
    };
    demandes = <Object?>[demande, ...demandes];
    prevision = <String, dynamic>{...prevision, 'demande': demande};
    return demande;
  }
}

/// L'horloge de la personne : Paris, le 24 decembre 2026.
final MonHorloge horlogeParis = MonHorloge.lire(const <String, Object?>{
  'maintenant': '2026-12-24T12:00:00Z',
  'moi': <String, Object?>{'fuseau': 'Europe/Paris', 'decalage_secondes': 3600},
});

/// Le serveur, en ligne ou non, et l'horloge de la personne.
List<Override> surchargesRemboursement(
  ServeurRemboursement serveur, {
  bool horsLigne = false,
}) => <Override>[
  portDemandesRemboursementProvider.overrideWithValue(serveur.port),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
  monHorlogeProvider.overrideWith((Ref _) async {
    poserMonHorlogePourTest(horlogeParis);
    return horlogeParis;
  }),
];

/// L'avis dit en haut de l'ecran, ou `null`.
String? avisDit(WidgetTester tester, Finder ancre) =>
    ProviderScope.containerOf(tester.element(ancre)).read(avisEphemereProvider);

/// Le texte de la phrase [cle].
String texteDe(WidgetTester tester, Key cle) =>
    tester.widget<Text>(find.byKey(cle)).data!;

/// [texte] sans ses espaces insecables ni ses marques de sens.
String simple(String texte) => texte
    .replaceAll(RegExp('[\\u00a0\\u202f]'), ' ')
    .replaceAll(RegExp('[\\u200e\\u200f\\u2066-\\u2069]'), '');
