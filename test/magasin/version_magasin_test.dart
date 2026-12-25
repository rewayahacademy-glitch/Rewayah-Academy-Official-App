// Ce que la version des magasins ferme, piece par piece. Le parcours de toutes
// les pages : `parcours_version_magasin_test.dart`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart'
    show NotificationContenu;
import 'package:rewayah_academy/core/contrats/contrats.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/plateforme_livres_autre.dart';
import 'package:rewayah_academy/core/magasin/portes_magasin.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart'
    show demoAuthActiveProvider;
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/attente_classe/frise_inscription.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/contrats/ligne_contrat.dart';
import 'package:rewayah_academy/features/dossier/apprenants_demande.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';

import '../router/support_routeur.dart' show sessionActive;
import '../support/harnais.dart';
import 'mots_de_paiement.dart';

/// Les ports qui portent l'argent des familles : la version des magasins n'en
/// branche aucun.
const List<String> portsArgent = <String>[
  'portGarantieDemandeProvider',
  'portMesFinancesProvider',
  'portDetteFamilleProvider',
  'portPaiementsFoyerProvider',
  'portPolitiquesCommercialesProvider',
  'portPolitiqueFamilleProvider',
  'portRechargeFoyerProvider',
  'portPaiementsSaisisProvider',
  'portTarifsParticuliersProvider',
  'portRemboursementsDirectionProvider',
  'portDemandesRemboursementProvider',
  'portValidationsFinanceProvider',
  'portSeriesTresorerieProvider',
];

const List<AppLocale> _langues = <AppLocale>[
  AppLocale.fr,
  AppLocale.en,
  AppLocale.ar,
];

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(() => VersionMagasin.poserPourEssai(active: true));
  tearDown(() {
    VersionMagasin.poserPourEssai();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('le reglage', () {
    test('est eteint par defaut hors des telephones', () {
      VersionMagasin.poserPourEssai();
      expect(VersionMagasin.active, isFalse);
      expect(VersionMagasin.connexionGoogle, isTrue);
      expect(VersionMagasin.notificationsAppareil, isTrue);
    });

    test('se lit a un seul endroit du code', () {
      final List<String> lecteurs = <String>[
        for (final FileSystemEntity f in Directory(
          'lib',
        ).listSync(recursive: true))
          if (f is File && f.path.endsWith('.dart'))
            if (f.readAsStringSync().contains("fromEnvironment('MAGASIN')"))
              f.path,
      ];
      expect(lecteurs, <String>['lib/core/magasin/version_magasin.dart']);
    });
  });

  test("main.dart ne branche les ports de l'argent que hors des magasins", () {
    final String main = File('lib/main.dart').readAsStringSync();
    final int debut = main.indexOf('_surchargesArgentDesFamilles() =>');
    final int fin = main.indexOf('\n];', debut);
    expect(debut, greaterThan(0));
    final String argent = main.substring(debut, fin);
    final String reste = main.substring(0, debut) + main.substring(fin);
    for (final String port in portsArgent) {
      expect(argent, contains('$port.override'), reason: port);
      expect(reste, isNot(contains('$port.override')), reason: port);
    }
    expect(
      reste,
      contains('if (!VersionMagasin.active) ..._surchargesArgentDesFamilles()'),
    );
    expect('_surchargesArgentDesFamilles()'.allMatches(reste), hasLength(1));
  });

  group('les adresses fermees', () {
    const Map<String, String?> attendues = <String, String?>{
      '/tuteur/foyer/recharge': '/tuteur/foyer',
      '/tuteur/foyer/recharge/result': '/tuteur/foyer',
      '/tuteur/foyer/prix': '/tuteur/foyer',
      '/tuteur/foyer/e1/finances': '/tuteur/foyer/e1',
      '/tuteur/foyer/e1/mouvements': '/tuteur/foyer/e1',
      '/tuteur/compte/paiements': '/tuteur/compte',
      '/eleve/finances': '/eleve',
      '/eleve/finances/recharge/result': '/eleve',
      '/eleve/finances/prix': '/eleve',
      '/admin/finance': '/admin',
      '/admin/finance/paiements': '/admin',
      '/comptable/paiements': '/comptable',
      '/comptable/tresorerie/encaissements': '/comptable',
      '/installer': '/',
      // Ouvertes.
      '/comptable': null,
      '/tuteur/foyer': null,
      '/tuteur/foyer/e1': null,
      '/tuteur/foyer/e1/acces': null,
      '/tuteur/compte/acces': null,
      '/juridique/annulation-remboursement': null,
      '/juridique/conditions': null,
      '/enseignant/revenus': null,
    };
    for (final MapEntry<String, String?> e in attendues.entries) {
      test('${e.key} : ${e.value ?? 'ouverte'}', () {
        expect(redirectionMagasin(e.key), e.value);
      });
    }

    test('les livres du Coran viennent du site, sans reglage', () {
      expect(
        '${adresseFichierWeb('livres/x.json')}',
        '${VersionMagasin.origine}/livres/x.json',
      );
      VersionMagasin.poserPourEssai(active: false);
      expect(adresseFichierWeb('livres/x.json'), isNull);
    });

    test('un lien du telephone rend son chemin', () {
      String? chemin(String a) => cheminDuLienMagasin(Uri.parse(a));
      const String o = VersionMagasin.origine;
      expect(
        chemin('$o/#/connexion?mode=creer&invitation=1&code=AB-12'),
        '/connexion?mode=creer&invitation=1&code=AB-12',
      );
      expect(chemin('$o/?code=retour-de-connexion'), isNull);
      expect(chemin('$o/#access_token=x'), isNull);
      expect(chemin('$o/#//exemple.test/'), isNull);
      expect(chemin('/tuteur'), isNull);
      VersionMagasin.poserPourEssai(active: false);
      expect(chemin('$o/#/tuteur'), isNull);
    });

    test('le routeur les applique, et seulement dans cette version', () {
      String? renvoi() => deciderRedirection(
        session: sessionActive(AppRole.guardian),
        cheminDemande: Routes.tuteurFoyerRecharge,
        maintenant: DateTime.utc(2026, 12, 23),
      );
      expect(renvoi(), Routes.tuteurFoyer);
      VersionMagasin.poserPourEssai(active: false);
      expect(renvoi(), isNull);
    });
  });

  group('les textes', () {
    const Map<String, List<Map<String, dynamic>>> evenements =
        <String, List<Map<String, dynamic>>>{
          'paiement_relance': <Map<String, dynamic>>[
            <String, dynamic>{},
            <String, dynamic>{'premier': true},
          ],
          'acces_suspendu_paiement': <Map<String, dynamic>>[
            <String, dynamic>{},
            <String, dynamic>{'cause': 'remboursement'},
            <String, dynamic>{'cause': 'litige'},
          ],
          'acces_retabli_paiement': <Map<String, dynamic>>[<String, dynamic>{}],
          'paiement_recu': <Map<String, dynamic>>[<String, dynamic>{}],
          'paiement_echoue': <Map<String, dynamic>>[<String, dynamic>{}],
          'remboursement_effectue': <Map<String, dynamic>>[<String, dynamic>{}],
          'remboursement_demande': <Map<String, dynamic>>[
            <String, dynamic>{},
            <String, dynamic>{
              'etat': 'acceptee',
              'montant_mineur': 5500,
              'devise': 'USD',
            },
            <String, dynamic>{'etat': 'refusee', 'motif': 'Ce mois est payé.'},
          ],
          'remboursement_echec': <Map<String, dynamic>>[
            <String, dynamic>{'cause': 'insufficient_funds'},
          ],
          'litige_ouvert': <Map<String, dynamic>>[<String, dynamic>{}],
          'litige_clos': <Map<String, dynamic>>[
            <String, dynamic>{'issue': 'gagne'},
            <String, dynamic>{'issue': 'perdu'},
          ],
        };
    for (final AppLocale langue in _langues) {
      test('aucune notification ne parle de payer (${langue.name})', () {
        LocaleSettings.setLocaleSync(langue);
        for (final MapEntry<String, List<Map<String, dynamic>>> e
            in evenements.entries) {
          for (final Map<String, dynamic> params in e.value) {
            for (final String portee in <String>['foyer', 'soi', 'direction']) {
              final NotificationContenu c = contenuNotificationPour(
                e.key,
                <String, dynamic>{...params, 'portee': portee},
              );
              expect(
                motsDePaiement.hasMatch('${c.titre} ${c.texte ?? ''}'),
                isFalse,
                reason: '${e.key} $portee : ${c.titre}',
              );
            }
          }
        }
      });

      test('les mots de cette version non plus (${langue.name})', () {
        final Map<String, dynamic> tout = jsonDecode(
          File('assets/i18n/${langue.languageCode}.i18n.json')
              .readAsStringSync(),
        ) as Map<String, dynamic>;
        int lus = 0;
        void lire(Object? x) {
          if (x is Map) x.values.forEach(lire);
          if (x is String) {
            lus++;
            expect(motsDePaiement.hasMatch(x), isFalse, reason: x);
          }
        }

        lire(tout['magasin']);
        expect(lus, greaterThan(15));
      });
    }

    test('le temoin : la vraie notification, elle, en parle', () {
      VersionMagasin.poserPourEssai(active: false);
      expect(
        motsDePaiement.hasMatch(
          contenuNotificationPour('paiement_relance', const <String, dynamic>{
            'portee': 'foyer',
          }).titre,
        ),
        isTrue,
      );
    });

    test('une demande refusee pour un mois du dit la pause', () {
      expect(phraseDemandeEnPause(), t.magasin.acces.demande);
    });
  });

  test("la frise de l'inscription n'a pas d'etape de paiement", () {
    final List<EtapeInscription> e = etapesInscription(
      issue: IssueDemandeFamille.enCours,
    );
    expect(e, hasLength(nombreEtapesInscription));
    expect(
      e.map((EtapeInscription x) => x.cle),
      isNot(contains(CleEtapeInscription.paiement)),
    );
  });

  test('ni la Finance de la direction, ni la tresorerie dans les barres', () {
    expect(
      domainesAdmin(voitDirection: true),
      isNot(contains(AdminDomaine.finance)),
    );
    expect(
      destinationsPour(
        role: AppRole.accountant,
        mode: InterfaceMode.standard,
      ).map((Destination d) => d.chemin),
      <String>[Routes.comptable, Routes.compte],
    );
  });

  test("le contrat d'une famille porte ses prix : lui seul est ferme", () {
    expect(contratFermeEnMagasin(SorteContratComplet.famille), isTrue);
    expect(contratFermeEnMagasin(SorteContratComplet.enseignant), isFalse);
    VersionMagasin.poserPourEssai(active: false);
    expect(contratFermeEnMagasin(SorteContratComplet.famille), isFalse);
  });

  group('la connexion', () {
    Future<void> monter(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1200);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          const ConnexionPage(),
          surcharges: <Override>[
            serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
            demoAuthActiveProvider.overrideWithValue(false),
            environnementConnexionProvider.overrideWithValue('production'),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sur Android, le lien et Google', (WidgetTester tester) async {
      VersionMagasin.poserPourEssai(active: true, iphone: false);
      await monter(tester);
      expect(find.text(t.connexion.envoyerLien), findsOneWidget);
      expect(find.text(t.connexion.avecGoogle), findsOneWidget);
    });

    testWidgets('sur iPhone, le lien seul, et l entree de l eleve', (
      WidgetTester tester,
    ) async {
      VersionMagasin.poserPourEssai(active: true, iphone: true);
      await monter(tester);
      expect(find.text(t.connexion.envoyerLien), findsOneWidget);
      expect(find.text(t.connexion.avecGoogle), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('connexion-courriel')),
        findsOneWidget,
      );
    });
  });
}
