// V0-DIAG-EQUIPE (28/11/2026) : l'accueil d'un invite `associe` dit son role et
// mene a `/inscription/associe` avec le code retrouve par le serveur. (La feuille
// d'invitation de l'ancienne page Equipe est remplacee par celle de la page
// Equipe de la direction, testee dans `admin_equipe_direction/`.)

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/connexion/accueil_invite.dart';

import '../support/monter_recrutement.dart';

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

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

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
}
