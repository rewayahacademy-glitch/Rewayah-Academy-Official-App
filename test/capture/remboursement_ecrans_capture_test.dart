// REMBOURSEMENT (directeur, 24/12/2026) : demander, suivre et decider un
// remboursement, sur les vrais ecrans, a 390, 1280 et 1440, en francais et en
// arabe.
//
// Donnees : de vraies reponses de la base, pour des foyers inventes ; le serveur
// est en memoire, l'adaptateur est celui de l'application.
//
// Saute sans CAPTURE_DIR.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/a_valider_page.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/decision_remboursement.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/formulaire_remboursement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/remboursement_direction.dart';
import 'package:rewayah_academy/features/foyer/demande_remboursement.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart'
    show RechargeFoyerPage;
import 'package:rewayah_academy/features/foyer/remboursement_paiement.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import '../features/admin_finance/a_valider/support_remboursement_direction.dart';
import '../features/compte/support_compte.dart' show surchargesCompte;
import '../features/foyer/support_remboursement.dart';
import '../features/foyer/support_serveur_paiement.dart'
    show ProfilServeur, ServeurPaiement, surchargesPaiement;
import '../features/notifications/support_cloche.dart';
import '../fixtures/tuteur/faux_capacites.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/demo/mode_demonstration.dart';
import '../support/documents_attestes.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

const Size _tel = Size(390, 844);
const Size _bureau = Size(1280, 800);
const Size _large = Size(1440, 900);
const EdgeInsets _zone = EdgeInsets.only(top: 47, bottom: 34);

/// L'eleve dont une part du mois est deja versee.
const String _nour = 'p-nour';

/// La hauteur d'un clavier de telephone.
const double _clavier = 300;

PaiementFoyer _paiement(String id, DateTime date, {bool recu = false}) =>
    PaiementFoyer(
      id: id,
      montantMineur: 5500,
      devise: 'USD',
      statutServeur: 'confirme',
      date: date,
      justificatifDisponible: recu,
    );

/// Un paiement par mois : un par etape d'une demande, le premier sans demande.
final List<PaiementFoyer> _paiements = <PaiementFoyer>[
  for (int i = 0; i < 8; i++)
    _paiement('${200 + i}', DateTime.utc(2026, 12 - i, 3, 9)),
];

/// Une demande a chaque etape, une par paiement.
List<Object?> _toutesLesEtapes(AppLocale langue) {
  final bool ar = langue == AppLocale.ar;
  final List<Map<String, dynamic>> demandes = <Map<String, dynamic>>[
    demandeA('demandee', si: (Map<String, dynamic> d) => d['montant'] != null),
    demandeA('acceptee', si: (Map<String, dynamic> d) => d['finLe'] != null),
    demandeA('envoyee'),
    demandeA('remboursee'),
    demandeA(
      'remboursee',
      si: (Map<String, dynamic> d) => d['moyen'] == 'autrement',
    ),
    demandeA('refusee')
      ..['motif'] = ar
          ? 'بدأ الشهر، وقد حضر الطالب جميع حصصه حتى اليوم، والعقد لا ينص على '
                'رد رسوم شهر بدأ. يمكنكم إيقاف الدروس في نهاية الشهر.'
          : 'Le mois a commencé et l’élève a suivi toutes ses séances ; le '
                'contrat ne prévoit pas de rendre un mois commencé. Vous '
                'pouvez arrêter les cours à la fin du mois.',
    demandeA('echec'),
  ];
  return <Object?>[
    for (final (int i, Map<String, dynamic> d) in demandes.indexed)
      <String, Object?>{...d, 'paiementId': '${201 + i}'},
  ];
}

/// Monte la famille devant [serveur], ouvre [depart], joue [gestes], capture.
Future<void> _famille(
  WidgetTester tester,
  String nom, {
  required Size taille,
  required ServeurRemboursement serveur,
  List<PaiementFoyer>? paiements,
  bool recu = false,
  bool horsLigne = false,
  Future<void> Function()? gestes,
}) => _application(
  tester,
  nom,
  taille: taille,
  depart: Routes.compteTuteurSousPage('paiements'),
  gestes: gestes,
  surcharges: <Override>[
    ...surchargesRouteur(
      FausseSourceSession(sessionActive(AppRole.guardian)),
      appairage: FauxServiceAppairage(),
    ),
    ...surchargesCompte(),
    portPaiementsFoyerProvider.overrideWithValue(
      FauxPaiementsFoyer(
        paiements:
            paiements ??
            <PaiementFoyer>[
              // Le paiement que le serveur prevoit de rendre.
              _paiement(
                '200',
                DateTime.parse(serveur.prevision['payeLe'] as String),
                recu: recu,
              ),
              ..._paiements.skip(1),
            ],
      ),
    ),
    portDocumentsAttestesProvider.overrideWithValue(
      FauxPortAttestes(const DocumentsPersonne()),
    ),
    ...surchargesRemboursement(serveur, horsLigne: horsLigne),
  ],
);

/// Monte la direction devant [serveur], dans la vraie application, ouvre
/// [depart], joue [gestes], capture.
Future<void> _direction(
  WidgetTester tester,
  String nom, {
  required Size taille,
  required ServeurDirection serveur,
  String depart = Routes.adminFinanceAValider,
  bool horsLigne = false,
  List<NotificationTuteur>? avis,
  Future<void> Function()? gestes,
}) => _application(
  tester,
  nom,
  taille: taille,
  depart: depart,
  gestes: gestes,
  surcharges: <Override>[
    ...surchargesDemoAdmin(environnement: 'staging'),
    if (avis != null) ...<Override>[
      portNotificationsProvider.overrideWithValue(FauxNotifsCloche(avis)),
      sourceAnnoncesClocheProvider.overrideWithValue(
        FausseSourceAnnonces(<AnnonceCloche>[]),
      ),
      horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
    ],
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    ...(serveur..presente = _presentee).surcharges(
      paiementsSaisis: ElevesSansPaiement(
        prenom: _prenom(LocaleSettings.currentLocale),
        nom: _enArabe ? 'بن علي' : 'Benali',
        matricule: 'RA-00-0002',
      ),
    ),
  ],
);

bool get _enArabe => LocaleSettings.currentLocale == AppLocale.ar;

/// L'avis [evenement], recu [depuis] un moment, lu comme l'application le lit.
NotificationTuteur _avis(
  String evenement,
  Map<String, dynamic> params, {
  required String destination,
  required Duration depuis,
  bool lu = false,
  bool geste = false,
}) => notificationDepuis(<String, dynamic>{
  'id': '$evenement-${depuis.inMinutes}',
  'evenement': evenement,
  'params': params,
  'destination': destination,
  'cree_le': instantCloche.subtract(depuis).toIso8601String(),
  'lu_le': lu ? instantCloche.toIso8601String() : null,
  'geste_requis': geste,
}, titrePour: contenuNotificationPour);

/// Ce que lit celui qui a paye : accorde, refuse, puis un mois rembourse.
List<NotificationTuteur> _avisFamille() {
  final String paiements = Routes.compteTuteurSousPage('paiements');
  return <NotificationTuteur>[
    _avis(
      'remboursement_demande',
      const <String, dynamic>{
        'portee': 'foyer',
        'etat': 'acceptee',
        'montant_mineur': 4231,
        'devise': 'USD',
      },
      destination: paiements,
      depuis: const Duration(minutes: 8),
    ),
    _avis(
      'remboursement_demande',
      <String, dynamic>{
        'portee': 'foyer',
        'etat': 'refusee',
        'motif': _enArabe
            ? 'بدأ الشهر، وحضر الطالب جميع حصصه حتى اليوم.'
            : 'Le mois a commencé et l’élève a suivi toutes ses séances.',
      },
      destination: paiements,
      depuis: const Duration(hours: 3),
    ),
    _avis(
      'acces_suspendu_paiement',
      const <String, dynamic>{'portee': 'foyer', 'cause': 'remboursement'},
      destination: Routes.tuteurFoyerRecharge,
      depuis: const Duration(days: 1),
      geste: true,
    ),
    _avis(
      'remboursement_effectue',
      const <String, dynamic>{'portee': 'foyer'},
      destination: paiements,
      depuis: const Duration(days: 2),
      lu: true,
    ),
  ];
}

/// Ce que lit la direction : une demande, puis un envoi refuse par la banque.
List<NotificationTuteur> _avisDirection() => <NotificationTuteur>[
  _avis(
    'remboursement_demande',
    const <String, dynamic>{
      'demande_id': '0b7c4a7e-1f2a-4c3d-9e8f-123456789abc',
    },
    destination: Routes.adminFinancePaiements,
    depuis: const Duration(minutes: 8),
  ),
  _avis(
    'remboursement_echec',
    const <String, dynamic>{'cause': 'expired_or_canceled_card'},
    destination: Routes.adminFinancePaiements,
    depuis: const Duration(hours: 3),
    geste: true,
  ),
];

/// Les mots des foyers d'essai, ecrits comme une personne les ecrirait.
Map<String, String> get _mots => _enArabe
    ? const <String, String>{
        'Encore': 'سننتقل إلى مدينة أخرى، ولم تعد مواعيد الحصص تناسبنا.',
        'Un mot privé.': 'بدأت المدرسة، ولم يعد لدينا وقت كافٍ.',
        'Un empêchement.': 'طرأ علينا ظرف عائلي.',
        'Classe fermee.': 'عدد الطلاب في هذا الفصل قليل.',
        'Le mois est commencé.': 'بدأ الشهر، وحضر الطالب حصصه.',
        'essai': 'VIR-0412',
      }
    : const <String, String>{
        'Encore': 'Nous déménageons, et les horaires ne nous conviennent plus.',
        'Un mot privé.': 'L’école a repris, et nous n’avons plus le temps.',
        'Un empêchement.': 'Nous avons eu un empêchement familial.',
        'Classe fermee.': 'Trop peu d’élèves dans cette classe.',
        'Le mois est commencé.':
            'Le mois a commencé et l’élève a suivi ses séances.',
        'essai': 'VIR-0412',
      };

/// La demande [d], avec des personnes inventees et des mots lisibles.
Map<String, dynamic> _presentee(Map<String, dynamic> d) {
  final Map<String, dynamic> r = objet(d['remboursement']);
  Object? dit(Object? mot) => _mots[mot] ?? mot;
  String? qui(Object? nom) => switch (nom) {
    null => null,
    'Direction ES' => _enArabe ? 'سلمى حداد' : 'Salma Haddad',
    _ => _enArabe ? 'كريم بن علي' : 'Karim Benali',
  };
  final String matricule = '${d['objet']}'.split('ES-ELV-').last;
  return <String, dynamic>{
    ...d,
    'objet':
        '${_prenom(LocaleSettings.currentLocale)} '
        '${_enArabe ? 'بن علي' : 'Benali'} (RA-00-$matricule',
    'demandeur': qui(d['demandeur']),
    'decideur': qui(d['decideur']),
    'motif': dit(d['motif']),
    'remboursement': <String, dynamic>{
      ...r,
      'mot': dit(r['mot']),
      'paiementReference': dit(r['paiementReference']),
    },
  };
}

/// Monte la vraie application, ouvre [depart], joue [gestes], capture.
Future<void> _application(
  WidgetTester tester,
  String nom, {
  required Size taille,
  required String depart,
  required List<Override> surcharges,
  Future<void> Function()? gestes,
}) async {
  final bool tel = taille.width < 600;
  fixerVueCapture(
    tester,
    taille,
    tel ? 2 : 1,
    zoneSure: tel ? _zone : EdgeInsets.zero,
  );
  poserMonHorlogePourTest(horlogeParis);
  addTearDown(() => poserMonHorlogePourTest(null));
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: surcharges,
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.watch(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
                // L'avis en haut de l'ecran, pose comme dans l'application.
                builder: (BuildContext _, Widget? page) => Overlay.wrap(
                  child: CoucheAvis(
                    avis: const <Widget>[BandeauAvisEphemere()],
                    child: page!,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await stabiliser(tester);
  await gestes?.call();
  await capturer(tester, nom);
  expect(tester.takeException(), isNull);
}

/// Touche [f], amene a l'ecran.
Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await stabiliser(tester);
  await tester.tap(f);
  await stabiliser(tester);
}

/// Ouvre le paiement [id].
Future<void> _ouvrir(WidgetTester tester, [String id = '200']) =>
    _toucher(tester, find.byKey(ValueKey<String>('paiement-$id')));

/// Ouvre sa demande de remboursement.
Future<void> _demander(WidgetTester tester) async {
  await _ouvrir(tester);
  await _toucher(tester, find.byKey(ClesRemboursement.demander));
}

Future<void> _choisir(WidgetTester tester, RaisonRemboursement r) =>
    _toucher(tester, find.byKey(ClesDemandeRemboursement.raison(r)));

/// Ouvre la demande de la direction [i].
Future<void> _decision(
  WidgetTester tester,
  ServeurDirection serveur, [
  int i = 0,
]) => _toucher(
  tester,
  find.byKey(AValiderBloc.cleDemande(serveur.demandes[i]['id'] as String)),
);

/// Ouvre « Rembourser » depuis la ligne de l'eleve, puis choisit [raison].
Future<void> _rembourser(
  WidgetTester tester, [
  RaisonRemboursement? raison,
]) async {
  await _toucher(
    tester,
    find.byKey(PaiementsBloc.cleMenuEleve(eleveRembourse)),
  );
  await tester.tap(find.text(t.admin.finance.pai.rembourser).last);
  await stabiliser(tester);
  if (raison == null) return;
  await _toucher(tester, find.byKey(FeuilleRemboursement.cleRaison(raison)));
}

/// L'eleve invente, dans la langue de la personne.
String _prenom(AppLocale langue) => langue == AppLocale.ar ? 'نور' : 'Nour';

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    final String l = langue.languageCode;
    final String prenom = _prenom(langue);
    ServeurRemboursement serveur(String cas) =>
        ServeurRemboursement(prevision: prevoir(cas, prenom: prenom));
    group('REMBOURSEMENT famille $l', skip: sautSansCapture, () {
      setUp(() => LocaleSettings.setLocale(langue));
      for (final (String ou, Size taille) in const <(String, Size)>[
        ('390', _tel),
        ('1280', _bureau),
        ('1440', _large),
      ]) {
        testWidgets(
          '01 les paiements et chaque etape, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '01_etapes_${l}_$ou',
            taille: Size(
              taille.width,
              taille.width < 600 ? 1240 : taille.height,
            ),
            serveur: ServeurRemboursement(demandes: _toutesLesEtapes(langue)),
          ),
        );
        testWidgets(
          '02 le detail du paiement, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '02_detail_${l}_$ou',
            taille: taille,
            recu: true,
            serveur: serveur('dans_delai'),
            gestes: () => _ouvrir(tester),
          ),
        );
        testWidgets(
          '03 une demande refusee, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '03_refusee_${l}_$ou',
            taille: taille,
            serveur: serveur('hors_delai')..demandes = _toutesLesEtapes(langue),
            gestes: () => _ouvrir(tester, '206'),
          ),
        );
        testWidgets(
          '04 annuler dans le delai, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '04_annuler_${l}_$ou',
            taille: taille,
            serveur: serveur('dans_delai'),
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.retractation);
            },
          ),
        );
        testWidgets(
          '05 aucun cours, mauvaise somme, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '05_mauvaise_somme_${l}_$ou',
            taille: taille,
            serveur: serveur('mauvaise_somme'),
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.mauvaiseSomme);
            },
          ),
        );
        testWidgets(
          '06 paye deux fois, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '06_deux_fois_${l}_$ou',
            taille: taille,
            serveur: serveur('double'),
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.enDouble);
            },
          ),
        );
        testWidgets(
          '07 arreter, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '07_arret_${l}_$ou',
            taille: taille,
            serveur: serveur('arret'),
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.arret);
            },
          ),
        );
        testWidgets(
          '08 autre raison, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '08_autre_${l}_$ou',
            taille: taille,
            serveur: serveur('hors_delai'),
            gestes: () async {
              await _demander(tester);
              await tester.enterText(
                find.byKey(ClesDemandeRemboursement.mot),
                langue == AppLocale.ar
                    ? 'سننتقل إلى مدينة أخرى ولن يستطيع الحضور في هذا الموعد.'
                    : 'Nous déménageons, l’horaire ne sera plus possible.',
              );
              await stabiliser(tester);
            },
          ),
        );
        testWidgets(
          '09 l envoi attend, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '09_envoi_${l}_$ou',
            taille: taille,
            serveur: serveur('dans_delai')..attente = Completer<void>(),
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.retractation);
              await tester.tap(find.byKey(ClesDemandeRemboursement.envoyer));
              await stabiliser(tester);
            },
          ),
        );
        testWidgets(
          '10 pas de reponse, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '10_inconnu_${l}_$ou',
            taille: taille,
            serveur: serveur('dans_delai')..echecDemande = refusBase('504'),
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.retractation);
              await _toucher(
                tester,
                find.byKey(ClesDemandeRemboursement.envoyer),
              );
            },
          ),
        );
        testWidgets(
          '11 hors ligne, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '11_hors_ligne_${l}_$ou',
            taille: taille,
            serveur: serveur('dans_delai'),
            horsLigne: true,
            gestes: () async {
              await _demander(tester);
              await _choisir(tester, RaisonRemboursement.retractation);
            },
          ),
        );
        testWidgets(
          '12 le detail illisible, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '12_illisible_${l}_$ou',
            taille: taille,
            serveur: serveur('dans_delai')..echecPrevision = refusBase('504'),
            gestes: () => _ouvrir(tester),
          ),
        );
        testWidgets(
          '20 conteste aupres de la banque, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '20_contestee_famille_${l}_$ou',
            taille: taille,
            serveur: serveur('contestee'),
            gestes: () => _ouvrir(tester),
          ),
        );
        testWidgets(
          '13 le suivi illisible, $ou',
          (WidgetTester tester) => _famille(
            tester,
            '13_suivi_illisible_${l}_$ou',
            taille: taille,
            paiements: _paiements.sublist(0, 2),
            serveur: serveur('dans_delai')..echecDemandes = refusBase('504'),
          ),
        );
      }
      for (final (String ou, Size taille) in const <(String, Size)>[
        ('390', Size(390, 980)),
        ('1280', _bureau),
        ('1440', _large),
      ]) {
        final bool tel = taille.width < 600;
        ServeurRemboursement compte(String cle) {
          final ServeurRemboursement s = ServeurRemboursement.compte(cle);
          return s..prevision = prevoir('hors_delai', prenom: prenom);
        }

        testWidgets('15 les mouvements d un eleve, une part offerte, $ou', (
          WidgetTester tester,
        ) async {
          await ouvrirCompte(
            tester,
            compte('geste'),
            Routes.ficheEleveSousPage(eleveDuCompte, 'mouvements'),
            taille: taille,
            densite: tel ? 2 : 1,
            zoneSure: tel ? _zone : EdgeInsets.zero,
          );
          await capturer(tester, '15_mouvements_${l}_$ou');
        });
        testWidgets('16 les mouvements de l eleve adulte, $ou', (
          WidgetTester tester,
        ) async {
          await ouvrirCompte(
            tester,
            compte('geste_refuse'),
            Routes.eleveFinancesMouvements,
            adulte: true,
            taille: tel ? const Size(390, 1240) : taille,
            densite: tel ? 2 : 1,
            zoneSure: tel ? _zone : EdgeInsets.zero,
          );
          await capturer(tester, '16_adulte_${l}_$ou');
        });
        if (tel) continue;
        testWidgets('17 le foyer et ses dernieres transactions, $ou', (
          WidgetTester tester,
        ) async {
          final ServeurRemboursement serveur = compte('sortie');
          await ouvrirCompte(
            tester,
            serveur..mouvements = serveur.mouvements.reversed.toList(),
            Routes.tuteurFoyer,
            taille: Size(taille.width, 1500),
          );
          await capturer(tester, '17_foyer_${l}_$ou');
        });
      }
      for (final (String ou, Size taille) in const <(String, Size)>[
        ('390', _tel),
        ('1280', _bureau),
        ('1440', _large),
      ]) {
        testWidgets('18 les avis de la famille, $ou', (
          WidgetTester tester,
        ) async {
          await monterCloche(
            tester,
            port: FauxNotifsCloche(_avisFamille()),
            source: FausseSourceAnnonces(<AnnonceCloche>[]),
            taille: taille,
            densite: taille.width < 600 ? 2 : 1,
          );
          await ouvrirLaCloche(tester);
          await capturer(tester, '18_avis_${l}_$ou');
          expect(tester.takeException(), isNull);
        });
        testWidgets(
          '19 une part du mois est deja versee, $ou',
          (WidgetTester tester) => _application(
            tester,
            '19_solde_${l}_$ou',
            taille: taille.width < 600 ? const Size(390, 1500) : taille,
            depart: Routes.rechargePour(const <String>[_nour]),
            surcharges: surchargesPaiement(
              ServeurPaiement(<ProfilServeur>[
                ProfilServeur(_nour, prenom, suivant: 5500, verse: 1000),
              ]),
              horsLigne: () => Stream<bool>.value(false),
            ),
            gestes: () => _toucher(
              tester,
              find.byKey(RechargeFoyerPage.detailLienDe(_nour)),
            ),
          ),
        );
      }
      testWidgets(
        '14 telephone, clavier ouvert',
        (WidgetTester tester) => _famille(
          tester,
          '14_clavier_${l}_390',
          taille: _tel,
          serveur: serveur('hors_delai'),
          gestes: () async {
            await _demander(tester);
            await tester.tap(find.byKey(ClesDemandeRemboursement.mot));
            tester.view.viewInsets = FakeViewPadding(
              bottom: _clavier * tester.view.devicePixelRatio,
            );
            await stabiliser(tester);
          },
        ),
      );
    });
  }

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    final String l = langue.languageCode;
    ServeurDirection rembourser() =>
        ServeurDirection(demandes: <Map<String, dynamic>>[])
          ..paiements = <Object?>[
            paiementDansLeDelai(),
            paiementListe(parCarte: false),
          ];
    group('REMBOURSEMENT direction $l', skip: sautSansCapture, () {
      setUp(() => LocaleSettings.setLocale(langue));
      for (final (String ou, Size taille) in const <(String, Size)>[
        ('390', _tel),
        ('1280', _bureau),
        ('1440', _large),
      ]) {
        final bool tel = taille.width < 600;

        /// Une decision, dans « A valider ».
        void decision(
          String nom,
          Map<String, dynamic> demande, {
          Size? fenetre,
          bool horsLigne = false,
          void Function(ServeurDirection s)? avant,
          Future<void> Function(WidgetTester tester)? gestes,
        }) => testWidgets('$nom, $ou', (WidgetTester tester) async {
          final ServeurDirection serveur = ServeurDirection(
            demandes: <Map<String, dynamic>>[demande],
          );
          avant?.call(serveur);
          await _direction(
            tester,
            '${nom}_${l}_$ou',
            taille: fenetre ?? taille,
            serveur: serveur,
            horsLigne: horsLigne,
            gestes: () async {
              await _decision(tester, serveur);
              await gestes?.call(tester);
            },
          );
        });

        /// Une page de la direction, telle qu'elle s'ouvre.
        void page(
          String nom,
          ServeurDirection Function() serveur, {
          Size? fenetre,
          String depart = Routes.adminFinanceAValider,
          bool horsLigne = false,
          Future<void> Function(WidgetTester tester)? gestes,
        }) => testWidgets(
          '$nom, $ou',
          (WidgetTester tester) => _direction(
            tester,
            '${nom}_${l}_$ou',
            taille: fenetre ?? taille,
            depart: depart,
            horsLigne: horsLigne,
            serveur: serveur(),
            gestes: gestes == null ? null : () => gestes(tester),
          ),
        );

        /// « Rembourser », depuis Finances > Paiements.
        void rendre(
          String nom, {
          RaisonRemboursement? raison,
          Size? fenetre,
          bool horsLigne = false,
          void Function(ServeurDirection s)? avant,
          Future<void> Function(WidgetTester tester)? gestes,
        }) => page(
          nom,
          () {
            final ServeurDirection s = rembourser();
            avant?.call(s);
            return s;
          },
          fenetre: fenetre,
          depart: Routes.adminFinancePaiements,
          horsLigne: horsLigne,
          gestes: (WidgetTester tester) async {
            await _rembourser(tester, raison);
            await gestes?.call(tester);
          },
        );

        page(
          '20_a_valider',
          () => ServeurDirection(
            demandes: demandesDirection(prenom: _prenom(langue)),
          ),
          fenetre: Size(taille.width, tel ? 2200 : 2000),
        );
        decision('21_annulation', demandeDirection(annulation));
        decision(
          '22_autre_garde',
          demandeDirection(autreALaMain),
          fenetre: Size(taille.width, tel ? 1240 : 1100),
          gestes: (WidgetTester tester) =>
              _toucher(tester, find.byKey(ClesFormulaireRemboursement.garde)),
        );
        decision(
          '23_autre_sans_somme',
          demandeDirection(autreSansSomme),
          fenetre: Size(taille.width, tel ? 1240 : 1000),
        );
        decision(
          '24_arret',
          demandeOuverte(
            'arret',
            'fin_du_mois',
            conseille: 5500,
            plancher: 5500,
            refusPossible: false,
            finLe: '2026-12-31',
          ),
        );
        decision(
          '25_deux_fois',
          demandeOuverte('double', 'reste', conseille: 5500, plancher: 5500),
        );
        decision(
          '26_mauvaise_somme',
          demandeOuverte(
            'mauvaise_somme',
            'reste',
            conseille: 1650,
            plancher: 1650,
          ),
        );
        decision(
          '27_refuser',
          demandeDirection(autreSansSomme),
          gestes: (WidgetTester tester) async {
            await _toucher(
              tester,
              find.byKey(ClesDecisionRemboursement.refuser),
            );
            await tester.enterText(
              find.byKey(ClesDecisionRemboursement.motifRefus),
              langue == AppLocale.ar
                  ? 'بدأ الشهر وحضر الطالب جميع حصصه.'
                  : 'Le mois a commencé et l’élève a suivi ses séances.',
            );
            await stabiliser(tester);
          },
        );
        decision(
          '28_confirmer',
          demandeDirection(annulation),
          gestes: (WidgetTester tester) =>
              _toucher(tester, find.byKey(ClesDecisionRemboursement.agir)),
        );
        decision('29_a_envoyer', demandeDirection(arretAEnvoyer));
        decision('30_envoi_refuse', demandeDirection(echecBanque));
        // Le prestataire n'a pas repondu : ni refuse, ni « pas parti ».
        decision('35_a_verifier', demandeCas('incertain'));
        decision(
          '36_contestee',
          demandeDirection(
            autreSansSomme,
            remboursement: <String, dynamic>{
              'dejaRendu': somme(5500),
              'reste': somme(0),
            },
          ),
          avant: (ServeurDirection s) =>
              s.prevision = previsionDirection('direction_contestee'),
        );
        decision('37_depart_a_enregistrer', demandeCas('depart_loin'));
        decision('31_rembourse', demandeDirection(departRembourse));
        decision('32_refusee', demandeDirection(refusee));
        decision(
          '33_attente',
          demandeDirection(annulation),
          avant: (ServeurDirection s) => s.attente = Completer<void>(),
          gestes: (WidgetTester tester) async {
            await _toucher(tester, find.byKey(ClesDecisionRemboursement.agir));
            await _toucher(tester, find.text(t.admin.finance.pai.rembOui));
          },
        );
        page(
          '34_a_traiter',
          () => ServeurDirection(
            demandes: <Map<String, dynamic>>[
              demandeDirection(autreSansSomme),
              demandeDirection(arretAEnvoyer),
              demandeDirection(echecBanque),
            ],
          ),
          depart: Routes.adminFinancePaiements,
          fenetre: Size(taille.width, tel ? 2000 : 1500),
        );
        rendre('40_raisons');
        // Les faits, puis la somme que la direction ecrit : aucune conseillee.
        rendre(
          '41_academie_arrete',
          raison: RaisonRemboursement.academieArrete,
          fenetre: Size(taille.width, tel ? 1960 : 1500),
          avant: (ServeurDirection s) =>
              s.paiements = <Object?>[paiementDansLeDelai()],
          gestes: (WidgetTester tester) async {
            await tester.enterText(
              find.byKey(ClesFormulaireRemboursement.somme),
              '30',
            );
            await stabiliser(tester);
            await _toucher(
              tester,
              find.byKey(ClesFormulaireRemboursement.garde),
            );
          },
        );
        rendre(
          '54_academie_arrete_vide',
          raison: RaisonRemboursement.academieArrete,
          avant: (ServeurDirection s) =>
              s.paiements = <Object?>[paiementDansLeDelai()],
          gestes: (WidgetTester tester) =>
              _toucher(tester, find.byKey(ClesDecisionRemboursement.agir)),
        );
        rendre(
          '55_mois_a_venir',
          raison: RaisonRemboursement.academieArrete,
          fenetre: Size(taille.width, tel ? 1960 : 1500),
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[
              paiementListe(
                champs: <String, dynamic>{'paye_mineur': 3500},
                detail: <String, dynamic>{
                  'paiement_id': '388',
                  'reste_mineur': 3500,
                },
              ),
            ]
            ..prevision = previsionDirection('direction_mois_a_venir'),
          gestes: (WidgetTester tester) async {
            await tester.enterText(
              find.byKey(ClesFormulaireRemboursement.somme),
              '35',
            );
            await stabiliser(tester);
            await _toucher(
              tester,
              find.byKey(ClesFormulaireRemboursement.garde),
            );
          },
        );
        // Un collegue vient de rendre la meme somme, et l'eleve reste : ce
        // remboursement prend la place de la decision refusee.
        rendre(
          '56_deja_accorde',
          raison: RaisonRemboursement.academieArrete,
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[paiementDansLeDelai()]
            ..accorder(RaisonRemboursement.academieArrete, 2000, reste: true),
          gestes: (WidgetTester tester) async {
            await tester.enterText(
              find.byKey(ClesFormulaireRemboursement.somme),
              '20',
            );
            await stabiliser(tester);
            await _toucher(
              tester,
              find.byKey(ClesFormulaireRemboursement.quitte),
            );
            await _toucher(tester, find.byKey(ClesDecisionRemboursement.agir));
            await _toucher(tester, find.text(t.admin.finance.pai.rembOui));
          },
        );
        rendre(
          '42_a_la_main',
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[paiementListe(parCarte: false)]
            ..prevision = previsionDirection(
              'direction',
              champs: <String, dynamic>{
                'moyen': 'autrement',
                'paye': somme(11000),
                'dejaRendu': somme(2000),
                'reste': somme(9000),
              },
            ),
          raison: RaisonRemboursement.retractation,
        );
        rendre(
          '43_demande_ouverte',
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[paiementDansLeDelai()]
            ..prevision = previsionDirection(
              'direction',
              champs: <String, dynamic>{
                'demande': demandeDirection(annulation),
              },
            ),
        );
        rendre(
          '44_sans_reponse',
          raison: RaisonRemboursement.retractation,
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[paiementDansLeDelai()]
            ..reponsePerdue = true,
          gestes: (WidgetTester tester) async {
            await _toucher(tester, find.byKey(ClesDecisionRemboursement.agir));
            await _toucher(tester, find.text(t.admin.finance.pai.rembOui));
          },
        );
        rendre(
          '45_envoye',
          raison: RaisonRemboursement.retractation,
          avant: (ServeurDirection s) =>
              s.paiements = <Object?>[paiementDansLeDelai()],
          gestes: (WidgetTester tester) async {
            await _toucher(tester, find.byKey(ClesDecisionRemboursement.agir));
            await _toucher(tester, find.text(t.admin.finance.pai.rembOui));
          },
        );
        rendre(
          '46_chargement',
          avant: (ServeurDirection s) => s.attenteLecture = Completer<void>(),
        );
        rendre(
          '47_illisible',
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[paiementDansLeDelai()]
            ..echecPrevision = Exception('coupe'),
        );
        rendre(
          '48_aucun_paiement',
          avant: (ServeurDirection s) => s.paiements = <Object?>[],
        );
        rendre('49_hors_ligne', horsLigne: true);
        // La base d'avant : la somme que le serveur propose, sans raison.
        void avant(ServeurDirection s, {int rendu = 0}) => s
          ..baseDAvant = true
          ..paiementsDAvant = <Object?>[paiementDAvant(rendu: rendu)];
        rendre('57_avant_rembourser', avant: avant);
        rendre(
          '58_avant_non_confirme',
          avant: (ServeurDirection s) {
            avant(s);
            s.suites = <EnvoiServeur>[EnvoiServeur.refuse];
          },
          gestes: (WidgetTester tester) async {
            await _toucher(
              tester,
              find.byKey(FeuilleRemboursement.cleConfirmer),
            );
            await _toucher(tester, find.text(t.admin.finance.pai.rembOui));
          },
        );
        rendre(
          '59_avant_rien',
          avant: (ServeurDirection s) => avant(s, rendu: 5500),
        );
        // La feuille fermee pendant l'envoi : l'issue se dit en haut.
        for (final (String nom, EnvoiServeur issue)
            in const <(String, EnvoiServeur)>[
              ('61_avant_ferme_parti', EnvoiServeur.envoye),
              ('62_avant_ferme_refuse', EnvoiServeur.refuse),
              ('63_avant_ferme_inconnu', EnvoiServeur.indisponible),
            ]) {
          // Cree dans l'essai : son horloge est la sienne.
          late Completer<void> attente;
          rendre(
            nom,
            avant: (ServeurDirection s) {
              avant(s);
              s
                ..suites = <EnvoiServeur>[issue]
                ..attenteEnvoi = attente = Completer<void>();
            },
            gestes: (WidgetTester tester) async {
              await _toucher(
                tester,
                find.byKey(FeuilleRemboursement.cleConfirmer),
              );
              await _toucher(tester, find.text(t.admin.finance.pai.rembOui));
              Navigator.of(tester.element(find.byType(FeuilleRemboursement)))
                  .pop();
              await stabiliser(tester);
              attente.complete();
              await stabiliser(tester);
            },
          );
        }
        // La banque retient l'argent : rien a rendre avant sa reponse.
        rendre(
          '60_contestee',
          avant: (ServeurDirection s) => s
            ..paiements = <Object?>[
              paiementListe(
                detail: <String, dynamic>{
                  'deja_rendu_mineur': 5500,
                  'reste_mineur': 0,
                },
              ),
            ]
            ..prevision = previsionDirection('direction_contestee'),
        );
        page(
          '50_a_valider_vide',
          () => ServeurDirection(demandes: <Map<String, dynamic>>[]),
        );
        page(
          '51_a_valider_illisible',
          () => ServeurDirection()..echecListe = Exception('coupe'),
        );
        testWidgets(
          '53_avis, $ou',
          (WidgetTester tester) => _direction(
            tester,
            '53_avis_${l}_$ou',
            taille: taille,
            serveur: ServeurDirection(),
            avis: _avisDirection(),
            gestes: () => ouvrirLaCloche(tester),
          ),
        );
      }
      testWidgets('52 telephone, clavier ouvert', (WidgetTester tester) async {
        final ServeurDirection serveur = ServeurDirection(
          demandes: <Map<String, dynamic>>[demandeDirection(autreSansSomme)],
        );
        await _direction(
          tester,
          '52_clavier_${l}_390',
          taille: _tel,
          serveur: serveur,
          gestes: () async {
            await _decision(tester, serveur);
            await _toucher(
              tester,
              find.byKey(ClesFormulaireRemboursement.quitte),
            );
            await _toucher(
              tester,
              find.byKey(ClesFormulaireRemboursement.motif),
            );
            tester.view.viewInsets = FakeViewPadding(
              bottom: _clavier * tester.view.devicePixelRatio,
            );
            await stabiliser(tester);
          },
        );
      });
    });
  }
}
