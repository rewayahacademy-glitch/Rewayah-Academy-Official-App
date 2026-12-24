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
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/demande_remboursement.dart';
import 'package:rewayah_academy/features/foyer/remboursement_paiement.dart';

import '../features/compte/support_compte.dart' show surchargesCompte;
import '../features/foyer/support_remboursement.dart';
import '../fixtures/tuteur/faux_capacites.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/documents_attestes.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

const Size _tel = Size(390, 844);
const Size _bureau = Size(1280, 800);
const Size _large = Size(1440, 900);
const EdgeInsets _zone = EdgeInsets.only(top: 47, bottom: 34);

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
          ? 'بدأ الشهر، وقد حضر الطالب جميع حصصه حتى اليوم، والعقد لا ينصّ على '
                'ردّ شهرٍ بدأ. يمكنكم إيقاف الدروس في نهاية الشهر.'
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
      overrides: <Override>[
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
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.compteTuteurSousPage('paiements'));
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
}
