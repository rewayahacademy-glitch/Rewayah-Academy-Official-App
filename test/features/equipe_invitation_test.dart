// V0-DIAG-EQUIPE (28/11/2026) : l'invitation d'un collaborateur de la direction.
//
// Ce que le test prouve : la feuille « Inviter une personne » envoie l'adresse et
// dit « un e-mail part » seulement quand le serveur confirme `courriel_en_file`
// (sinon la direction doit transmettre le code) ; la lecture de la reponse
// serveur ; l'accueil d'un invite `associe` dit son role et mene a
// `/inscription/associe` avec le code retrouve par le serveur. Captures R3 :
// jamais sans `CAPTURE_DIR`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/agent/propositions_praxis.dart';
import 'package:rewayah_academy/core/agent/travail_praxis.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/equipe/modeles_equipe.dart';
import 'package:rewayah_academy/core/equipe/port_equipe.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/admin_equipe/equipe_page.dart';
import 'package:rewayah_academy/features/connexion/accueil_invite.dart';

import '../capture/outil_capture.dart';
import '../support/harnais.dart';
import '../support/monter_recrutement.dart';
import '../support/propositions_praxis_vides.dart';
import '../support/travail_praxis_vide.dart';
import 'admin_equipe/faux_equipe.dart';

class _PortAssocie implements PortAccueilInvite {
  _PortAssocie(this.invitation);

  final InvitationAccueil invitation;

  @override
  Future<InvitationAccueil?> lire() async => invitation;

  @override
  Future<IssueReponseInvite> accepter({
    required String prenom,
    required String nom,
    required Genre genre,
    required String cle,
  }) async => IssueReponseInvite.acceptee;

  @override
  Future<IssueReponseInvite> refuser({required String cle}) async =>
      IssueReponseInvite.refusee;
}

class _EquipeInvitation extends FauxEquipe {
  _EquipeInvitation({required this.courrielEnFile});

  final bool courrielEnFile;
  final List<String> invites = <String>[];

  @override
  Future<ResultatInvitation> inviter({
    required String courriel,
    required String? nom,
    required String cle,
  }) async {
    invites.add(courriel);
    return ResultatInvitation(
      statut: StatutInvitation.creee,
      courrielEnFile: courrielEnFile,
      invitation: InvitationAssocie(
        id: 'i1',
        code: 'K5T2-C8AW-9PQR',
        courriel: courriel,
        etat: EtatInvitationAssocie.active,
        expireLe: DateTime.utc(2026, 12, 12),
      ),
    );
  }
}

List<Override> _surcharges(PortEquipe port) => <Override>[
  portEquipeProvider.overrideWithValue(port),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
  servicePropositionsPraxisProvider.overrideWithValue(
    const PropositionsPraxisVides(),
  ),
  serviceTravailPraxisProvider.overrideWithValue(const TravailPraxisVide()),
];

Future<void> _ouvrirFeuille(WidgetTester tester) async {
  await tester.tap(find.byKey(EquipePage.cleMenuCommandes));
  await laisser(tester);
  await tester.tap(find.text(t.admin.equipe.inviter));
  await laisser(tester);
  await tester.enterText(
    find.byKey(const ValueKey<String>('equipe-courriel')),
    'collaborateur@example.org',
  );
  await laisser(tester);
}

Future<void> _envoyer(WidgetTester tester) async {
  await tester.tap(find.text(t.admin.equipe.feuille.inviter.envoyer));
  await laisser(tester, fois: 15);
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('la feuille « Inviter une personne »', () {
    testWidgets('courriel en file : la phrase le dit, avec le code', (
      WidgetTester tester,
    ) async {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      final _EquipeInvitation port = _EquipeInvitation(courrielEnFile: true);
      await monterRecrutement(
        tester,
        chemin: Routes.adminPersonnesEquipe,
        ecran: (_) => const EquipePage(),
        surcharges: <Override>[portEquipeProvider.overrideWithValue(port)],
        largeur: 390,
        hauteur: 900,
      );
      await _ouvrirFeuille(tester);
      await _envoyer(tester);
      expect(port.invites, <String>['collaborateur@example.org']);
      expect(
        find.text(
          t.admin.equipe.feuille.inviter.creeeCourriel(code: 'K5T2-C8AW-9PQR'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('courriel non mis en file : la direction transmet le code', (
      WidgetTester tester,
    ) async {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      final _EquipeInvitation port = _EquipeInvitation(courrielEnFile: false);
      await monterRecrutement(
        tester,
        chemin: Routes.adminPersonnesEquipe,
        ecran: (_) => const EquipePage(),
        surcharges: <Override>[portEquipeProvider.overrideWithValue(port)],
        largeur: 390,
        hauteur: 900,
      );
      await _ouvrirFeuille(tester);
      await _envoyer(tester);
      expect(
        find.text(t.admin.equipe.feuille.inviter.creee(code: 'K5T2-C8AW-9PQR')),
        findsOneWidget,
      );
    });

    test('la reponse du serveur : courriel_en_file est lu, faux par defaut', () {
      final ResultatInvitation? avec = ResultatInvitation.depuisJson(
        <String, Object?>{'statut': 'creee', 'courriel_en_file': true},
      );
      final ResultatInvitation? sans = ResultatInvitation.depuisJson(
        <String, Object?>{'statut': 'creee'},
      );
      expect(avec?.courrielEnFile, isTrue);
      expect(sans?.courrielEnFile, isFalse);
    });
  });

  group("l'accueil d'un invite associe", () {
    testWidgets('dit le role ; « Continuer » mene a /inscription/associe', (
      WidgetTester tester,
    ) async {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      await monterRecrutement(
        tester,
        chemin: '/inscription',
        ecran: (_) => const PorteAccueilInvite(enfant: Text('questionnaire')),
        autres: <String>[Routes.inscriptionAssocie],
        surcharges: <Override>[
          portAccueilInviteProvider.overrideWithValue(
            _PortAssocie(
              const InvitationAccueil(
                role: RoleInvite.associe,
                code: 'K5T2-C8AW-9PQR',
              ),
            ),
          ),
        ],
        hauteur: 800,
      );
      expect(find.text(t.accueilInvite.roles.associe), findsOneWidget);
      expect(find.text('questionnaire'), findsNothing);
      await tester.tap(find.byKey(AccueilInvitePage.continuerKey));
      await laisser(tester);
      expect(find.text('temoin:${Routes.inscriptionAssocie}'), findsOneWidget);
      expect(find.text('questionnaire'), findsNothing);
    });
  });

  // Captures R3 : jamais sans `CAPTURE_DIR`.
  group('Capture : V0-DIAG-EQUIPE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    Future<void> page(
      WidgetTester tester,
      String nom,
      AppLocale langue,
      Size vue,
      bool avecMessage,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      fixerVueCapture(tester, vue, 1);
      await tester.pumpWidget(
        RepaintBoundary(
          key: cadreCapture,
          child: hoteRoutant(
            depart: Routes.adminPersonnesEquipe,
            direction: langue == AppLocale.ar ? TextDirection.rtl : null,
            routes: <RouteBase>[
              GoRoute(
                path: Routes.adminPersonnesEquipe,
                builder: (BuildContext _, GoRouterState _) =>
                    const EquipePage(),
              ),
            ],
            surcharges: _surcharges(_EquipeInvitation(courrielEnFile: true)),
          ),
        ),
      );
      await laisser(tester);
      await _ouvrirFeuille(tester);
      if (avecMessage) await _envoyer(tester);
      debugPrint('PNG ${await capturer(tester, nom)}');
    }

    testWidgets('feuille_inviter_fr_390', (WidgetTester tester) async {
      await page(
        tester,
        'feuille_inviter_fr_390',
        AppLocale.fr,
        const Size(390, 800),
        false,
      );
    });
    testWidgets('equipe_courriel_en_file_fr_390', (WidgetTester tester) async {
      await page(
        tester,
        'equipe_courriel_en_file_fr_390',
        AppLocale.fr,
        const Size(390, 800),
        true,
      );
    });
    testWidgets('equipe_courriel_en_file_fr_1440', (WidgetTester tester) async {
      await page(
        tester,
        'equipe_courriel_en_file_fr_1440',
        AppLocale.fr,
        const Size(1440, 900),
        true,
      );
    });
    testWidgets('equipe_courriel_en_file_ar_390', (WidgetTester tester) async {
      await page(
        tester,
        'equipe_courriel_en_file_ar_390',
        AppLocale.ar,
        const Size(390, 800),
        true,
      );
    });

    for (final (String, AppLocale) l in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      testWidgets('accueil_associe_${l.$1}_390', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(l.$2));
        fixerVueCapture(tester, const Size(390, 520), 1);
        await tester.pumpWidget(
          hoteCapture(
            AccueilInvitePage(
              invitation: const InvitationAccueil(
                role: RoleInvite.associe,
                code: 'K5T2-C8AW-9PQR',
              ),
              onContinuer: () {},
            ),
          ),
        );
        await stabiliser(tester);
        debugPrint('PNG ${await capturer(tester, 'accueil_associe_${l.$1}_390')}');
      });
    }
  });
}
