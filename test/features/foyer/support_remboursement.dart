// Un serveur du remboursement en memoire, au niveau de ses appels : l'adaptateur
// de l'application est le vrai, les ecrans aussi. Ses reponses sont de vraies
// reponses de la base (`test/fixtures/remboursement/serveur.json`), pour des
// foyers inventes.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/demandes_remboursement_supabase.dart';
import 'package:rewayah_academy/core/capacites/mes_finances_supabase.dart';
import 'package:rewayah_academy/core/capacites/paiements_foyer_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/rpc_finance_supabase.dart'
    show AppelRpc;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart' show cadreCapture, fixerVueCapture;
import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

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

  /// Le journal du compte de l'eleve, le plus recent d'abord.
  List<Object?> mouvements = <Object?>[];

  /// Un compte de la base ([cle] de `comptes`) : son journal et ses demandes.
  static ServeurRemboursement compte(String cle) {
    final Map<String, dynamic> lu = objet(
      objet(reponsesServeur()['comptes'])[cle],
    );
    return ServeurRemboursement(demandes: lu['demandes'] as List<Object?>)
      ..mouvements = lu['mouvements'] as List<Object?>;
  }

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

  /// Le code de cette absence : celui de l'API, ou celui de Postgres.
  String codeAbsence = 'PGRST202';

  /// L'adaptateur de l'application, branche sur ce serveur.
  late final PortDemandesRemboursement port =
      DemandesRemboursementSupabase.avecAppel(_appeler);

  /// Le journal lu par le titulaire, par l'adaptateur de l'application.
  late final PortPaiementsFoyer foyer = _PaiementsDuServeur(_appeler);

  /// Le journal lu par l'eleve adulte, par l'adaptateur de l'application.
  late final PortMesFinances adulte = MesFinancesSupabase.avecAppel(_appeler);

  Future<Object?> _appeler(
    String fonction, [
    Map<String, dynamic>? params,
  ]) async {
    appels.add((fonction: fonction, params: params ?? <String, dynamic>{}));
    // Le journal existait deja dans la base d'avant.
    switch (fonction) {
      case 'mouvements_profil_foyer_page' || 'mes_mouvements_eleve_page':
        final PageCurseur<Object?> page = PageCurseur<Object?>.enMemoire(
          mouvements,
          curseur: params!['p_curseur'] as String?,
        );
        return copie(<String, Object?>{
          'lignes': page.lignes,
          'total': page.total,
          'suivant': page.suivant,
          'taille': page.taille,
        });
      case 'derniers_mouvements_foyer':
        return <Object?>[
          for (final Object? m in mouvements.take(params!['p_limite'] as int))
            <String, Object?>{
              'profilId': 'eleve-1',
              'prenom': 'Nour',
              'mouvement': copie(m),
            },
        ];
    }
    if (fonctionsAbsentes) {
      throw PostgrestException(message: 'absente', code: codeAbsence);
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

/// Le journal vient du serveur ; les soldes, de la demonstration.
class _PaiementsDuServeur extends PaiementsFoyerFinanceDemo {
  _PaiementsDuServeur(AppelRpc appel)
    : _vrai = PaiementsFoyerSupabase.avecAppel(appel),
      super(JeuFoyerFinance.unProfil);

  final PortPaiementsFoyer _vrai;

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) => _vrai.mouvements(profilId, curseur: curseur);

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) =>
      _vrai.derniersMouvements(limite: limite);
}

/// L'horloge de la personne : Paris, le 24 decembre 2026.
final MonHorloge horlogeParis = MonHorloge.lire(const <String, Object?>{
  'maintenant': '2026-12-24T12:00:00Z',
  'moi': <String, Object?>{'fuseau': 'Europe/Paris', 'decalage_secondes': 3600},
});

/// Le serveur, en ligne ou non, et l'horloge de la personne. [reseau] : le
/// reseau qui se coupe ou revient pendant l'essai, a la place de [horsLigne].
List<Override> surchargesRemboursement(
  ServeurRemboursement serveur, {
  bool horsLigne = false,
  Stream<bool>? reseau,
}) => <Override>[
  portDemandesRemboursementProvider.overrideWithValue(serveur.port),
  horsLigneProvider.overrideWith(
    (Ref _) => reseau ?? Stream<bool>.value(horsLigne),
  ),
  monHorlogeProvider.overrideWith((Ref _) async {
    poserMonHorlogePourTest(horlogeParis);
    return horlogeParis;
  }),
];

/// L'eleve des comptes de ce fichier, dans son foyer.
const String eleveDuCompte = DonneesFinanceDemo.mariamId;

/// Ouvre [route] sur le vrai routeur : chez le titulaire du foyer, ou chez
/// l'eleve [adulte] qui paie pour lui-meme.
Future<void> ouvrirCompte(
  WidgetTester tester,
  ServeurRemboursement serveur,
  String route, {
  bool adulte = false,
  bool horsLigne = false,
  Size taille = const Size(390, 2400),
  double densite = 1,
  EdgeInsets zoneSure = EdgeInsets.zero,
}) async {
  fixerVueCapture(tester, taille, densite, zoneSure: zoneSure);
  final SessionState session = sessionActive(AppRole.guardian);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(session),
          appairage: FauxServiceAppairage()
            ..elevesRendus = const <EleveDuFoyer>[
              EleveDuFoyer(
                id: eleveDuCompte,
                prenom: 'Mariam',
                identifiantImmuable: 'STUD-RMB-000001',
                mode: InterfaceMode.standard,
                camera: CameraPolicy.allowed,
              ),
            ],
        ),
        portCapaciteEleveProvider.overrideWithValue(
          PortCapaciteEleveFactice(
            autonomes: <String>{if (adulte) session.profileId!},
          ),
        ),
        portClassesFoyerProvider.overrideWithValue(
          const ClassesFoyerIndisponible(),
        ),
        portPaiementsFoyerProvider.overrideWithValue(serveur.foyer),
        portMesFinancesProvider.overrideWithValue(serveur.adulte),
        ...surchargesRemboursement(serveur, horsLigne: horsLigne),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext contexte, WidgetRef ref, Widget? _) {
              routeur = ref.watch(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(contexte).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(route);
  await stabiliser(tester);
  await tester.pumpAndSettle();
}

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
