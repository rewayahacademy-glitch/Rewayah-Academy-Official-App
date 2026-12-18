// H12 PROFILS ET REGLAGES (directeur, 18/12/2026) : « Il faut revoir toutes
// les pages de profil et de parametres. Ils ne sont pas complets. S'il y a des
// fonctionnalites doubles dans ces pages, tu les supprimes. […] Il faut
// permettre aux gens de modifier leurs infos en toute securite. »
//
// Ce que ce fichier prouve, chaque fois avec sa contre-preuve :
// - changer d'adresse de connexion passe par la confirmation du service : la
//   feuille attend sa reponse (bouton en attente, aucun second envoi), un refus
//   se lit dans la feuille, la demande acceptee s'ecrit sous l'adresse ; rien
//   n'est propose a un compte Google, a un mineur, hors ligne, ni sans
//   adaptateur ;
// - « Deconnecter mes autres appareils » : confirmation, attente, phrase vraie ;
// - le Compte commun (direction, comptable, controleur, associe) porte enfin
//   « Informations personnelles » et « Methode de connexion » ;
// - les doublons sont retires et leurs adresses redirigees
//   (`/compte/reglages`, `/tuteur/compte/aide`, la langue en lecture seule des
//   Informations).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/identite_titulaire_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/capacites/port_securite_compte.dart';
import 'package:rewayah_academy/core/capacites/securite_compte_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/confirm_destructive.dart';
import 'package:rewayah_academy/features/compte/compte_page.dart';
import 'package:rewayah_academy/features/compte/compte_tuteur_page.dart';
import 'package:rewayah_academy/features/compte/informations_page.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';
import 'package:rewayah_academy/features/compte/securite_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../router/support_routeur.dart';
import 'support_compte.dart';

const String _actuelle = 'titulaire.a@exemple.test';
const String _nouvelle = 'nouvelle.a@exemple.test';

/// Une identite dont la methode et la demande en attente se reglent.
class _Identite implements PortIdentiteTitulaire {
  _Identite({
    this.methode = MethodeConnexion.lienCourriel,
    this.enAttente,
  });

  final MethodeConnexion methode;
  String? enAttente;
  int lectures = 0;

  @override
  Future<IdentiteTitulaire> lire() async {
    lectures++;
    return IdentiteTitulaire(
      prenom: 'Titulaire',
      nom: 'Foyer A',
      courriel: _actuelle,
      methodeConnexion: methode,
      statut: AccountStatus.active,
      courrielEnAttente: enAttente,
    );
  }

  @override
  Future<void> modifier({String? prenom, String? nom}) async {}
}

/// Le service d'authentification, dont le test decide l'issue.
class _Securite implements PortSecuriteCompte {
  final List<String> demandes = <String>[];
  Completer<DemandeCourriel>? issue;
  int fermetures = 0;
  Completer<void>? issueFermeture;

  @override
  Future<DemandeCourriel> demanderChangementCourriel(String nouvelle) {
    demandes.add(nouvelle);
    final Completer<DemandeCourriel> attente = Completer<DemandeCourriel>();
    issue = attente;
    return attente.future;
  }

  @override
  Future<void> fermerAutresSessions() {
    fermetures++;
    final Completer<void> attente = Completer<void>();
    issueFermeture = attente;
    return attente.future;
  }
}

List<Override> _surcharges({
  bool adulte = true,
  bool horsLigne = false,
  PortSecuriteCompte? securite,
}) => <Override>[
  peutPoserMaPhotoProvider.overrideWith((Ref _) async => adulte),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
  ?switch (securite) {
    final PortSecuriteCompte port => portSecuriteCompteProvider
        .overrideWithValue(port),
    null => null,
  },
];

Finder _texteContenant(String morceau) => find.textContaining(morceau);

Future<void> _pomper(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<GoRouter> _informations(
  WidgetTester tester, {
  _Identite? identite,
  _Securite? securite,
  bool adulte = true,
  bool horsLigne = false,
}) => monterCompte(
  tester,
  depart: Routes.compteTuteurSousPage('informations'),
  identite: identite ?? _Identite(),
  surcharges: _surcharges(
    adulte: adulte,
    horsLigne: horsLigne,
    securite: securite ?? _Securite(),
  ),
);

Future<void> _ouvrirEtSaisir(WidgetTester tester, String adresse) async {
  await tester.tap(find.byKey(InformationsComptePage.changerCourrielKey));
  await _pomper(tester);
  await tester.enterText(
    find.byKey(InformationsComptePage.champCourrielKey),
    adresse,
  );
  await tester.tap(find.byKey(InformationsComptePage.envoyerLienKey));
  await tester.pump();
}

void main() {
  group('Regles pures', () {
    test('une adresse saisie : vide, forme, identique, ou bonne', () {
      expect(defautCourriel(''), DefautCourriel.vide);
      expect(defautCourriel('   '), DefautCourriel.vide);
      expect(defautCourriel('sans-arobase.test'), DefautCourriel.forme);
      expect(defautCourriel('a@b'), DefautCourriel.forme);
      expect(defautCourriel('a b@c.test'), DefautCourriel.forme);
      expect(
        defautCourriel(' Titulaire.A@Exemple.test ', actuelle: _actuelle),
        DefautCourriel.identique,
      );
      expect(defautCourriel(_nouvelle, actuelle: _actuelle), isNull);
    });

    test('un refus du service : une cause par code, jamais inventee', () {
      expect(
        refusDepuis(
          const AuthException('x', statusCode: '422', code: 'email_exists'),
        ),
        RefusCourriel.dejaUtilisee,
      );
      expect(
        refusDepuis(
          const AuthException(
            'x',
            statusCode: '429',
            code: 'over_email_send_rate_limit',
          ),
        ),
        RefusCourriel.tropDeDemandes,
      );
      // Contre-preuve : un 422 sans code n'est jamais dit « deja utilisee ».
      expect(
        refusDepuis(const AuthException('x', statusCode: '422')),
        RefusCourriel.invalide,
      );
      expect(
        refusDepuis(const AuthException('x', statusCode: '429')),
        RefusCourriel.tropDeDemandes,
      );
      expect(refusDepuis(const AuthException('x')), RefusCourriel.autre);
      expect(
        refusDepuis(const AuthException('x', statusCode: '500')),
        RefusCourriel.autre,
      );
    });

    test('la demande en attente se lit dans la session, pas la fausse', () {
      final IdentiteTitulaire attente = identiteDepuis(
        const <String, dynamic>{'first_name': 'A', 'last_name': 'B'},
        courriel: _actuelle,
        appMetadata: const <String, dynamic>{'provider': 'email'},
        courrielEnAttente: _nouvelle,
        courrielDemandeLe: '2026-12-18T09:30:00Z',
      );
      expect(attente.courrielEnAttente, _nouvelle);
      expect(attente.courrielDemandeLe, DateTime.utc(2026, 12, 18, 9, 30));
      // Contre-preuves : une demande vers l'adresse deja en place, ou vide,
      // n'en est pas une.
      final IdentiteTitulaire meme = identiteDepuis(
        const <String, dynamic>{},
        courriel: _actuelle,
        appMetadata: const <String, dynamic>{},
        courrielEnAttente: ' TITULAIRE.a@exemple.test ',
        courrielDemandeLe: '2026-12-18T09:30:00Z',
      );
      expect(meme.courrielEnAttente, isNull);
      expect(meme.courrielDemandeLe, isNull);
      expect(
        identiteDepuis(
          const <String, dynamic>{},
          courriel: _actuelle,
          appMetadata: const <String, dynamic>{},
          courrielEnAttente: '',
        ).courrielEnAttente,
        isNull,
      );
    });

    test('la phrase d\'attente nomme les deux adresses', () {
      final String phrase = phraseAttenteCourriel(
        nouvelle: _nouvelle,
        actuelle: _actuelle,
      );
      expect(phrase, contains(_nouvelle));
      expect(phrase, contains(_actuelle));
      expect(
        phraseAttenteCourriel(nouvelle: _nouvelle, actuelle: null),
        isNot(contains(_actuelle)),
      );
    });
  });

  group('Changer d\'adresse de connexion', () {
    testWidgets('propose au compte adulte qui entre par lien ; la phrase '
        '« avec l\'academie » disparait', (WidgetTester tester) async {
      await _informations(tester);
      expect(
        find.byKey(InformationsComptePage.changerCourrielKey),
        findsOneWidget,
      );
      expect(
        find.text(t.compte.tuteur.pageInformations.noteModifiable),
        findsNothing,
      );
    });

    testWidgets('contre-preuve : un compte Google garde « avec l\'academie »', (
      WidgetTester tester,
    ) async {
      await _informations(
        tester,
        identite: _Identite(methode: MethodeConnexion.google),
      );
      expect(
        find.byKey(InformationsComptePage.changerCourrielKey),
        findsNothing,
      );
      expect(
        find.text(t.compte.tuteur.pageInformations.noteModifiable),
        findsOneWidget,
      );
    });

    testWidgets('contre-preuve : un mineur n\'a pas le geste', (
      WidgetTester tester,
    ) async {
      await _informations(tester, adulte: false);
      expect(
        find.byKey(InformationsComptePage.changerCourrielKey),
        findsNothing,
      );
      expect(find.text(t.compte.tuteur.pageInformations.note), findsOneWidget);
    });

    testWidgets('contre-preuve : hors ligne, pas de geste', (
      WidgetTester tester,
    ) async {
      await _informations(tester, horsLigne: true);
      expect(find.byType(InformationsComptePage), findsOneWidget);
      expect(
        find.byKey(InformationsComptePage.changerCourrielKey),
        findsNothing,
      );
    });

    testWidgets('contre-preuve : sans adaptateur branche, pas de geste', (
      WidgetTester tester,
    ) async {
      await monterCompte(
        tester,
        depart: Routes.compteTuteurSousPage('informations'),
        identite: _Identite(),
        surcharges: _surcharges(),
      );
      expect(find.byType(InformationsComptePage), findsOneWidget);
      expect(
        find.byKey(InformationsComptePage.changerCourrielKey),
        findsNothing,
      );
    });

    testWidgets('une saisie fausse ne part pas ; la phrase le dit', (
      WidgetTester tester,
    ) async {
      final _Securite securite = _Securite();
      await _informations(tester, securite: securite);
      await _ouvrirEtSaisir(tester, 'pas-une-adresse');
      await _pomper(tester);
      expect(
        find.text(t.compte.tuteur.pageInformations.courrielForme),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(InformationsComptePage.champCourrielKey),
        _actuelle,
      );
      await tester.tap(find.byKey(InformationsComptePage.envoyerLienKey));
      await _pomper(tester);
      expect(
        find.text(t.compte.tuteur.pageInformations.courrielIdentique),
        findsOneWidget,
      );
      expect(securite.demandes, isEmpty);
    });

    testWidgets('l\'envoi attend la reponse, une seule fois, puis la demande '
        's\'ecrit sous l\'adresse', (WidgetTester tester) async {
      final _Securite securite = _Securite();
      final _Identite identite = _Identite();
      await _informations(tester, securite: securite, identite: identite);
      await _ouvrirEtSaisir(tester, ' $_nouvelle ');
      await tester.pump(const Duration(milliseconds: 100));

      // L'attente se voit, et un second appui ne renvoie rien.
      expect(
        tester
            .widget<ActionPrincipale>(
              find.byKey(InformationsComptePage.envoyerLienKey),
            )
            .enCours,
        isTrue,
      );
      await tester.tap(
        find.byKey(InformationsComptePage.envoyerLienKey),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(securite.demandes, <String>[_nouvelle]);
      // Rien n'est encore ecrit sur la page.
      expect(find.byKey(InformationsComptePage.attenteKey), findsNothing);

      final int lecturesAvant = identite.lectures;
      securite.issue!.complete(const DemandeCourriel(nouvelle: _nouvelle));
      await _pomper(tester);

      expect(find.byKey(InformationsComptePage.envoyerLienKey), findsNothing);
      final Finder attente = find.byKey(InformationsComptePage.attenteKey);
      expect(attente, findsOneWidget);
      final String phrase = tester.widget<Text>(attente).data!;
      expect(phrase, contains(_nouvelle));
      expect(phrase, contains(_actuelle));
      // L'identite est relue, et le geste devient « Renvoyer le lien ».
      expect(identite.lectures, greaterThan(lecturesAvant));
      expect(find.byKey(InformationsComptePage.renvoyerKey), findsOneWidget);
      expect(
        find.byKey(InformationsComptePage.changerCourrielKey),
        findsNothing,
      );
    });

    testWidgets('un refus se lit dans la feuille ; rien n\'est en attente', (
      WidgetTester tester,
    ) async {
      final _Securite securite = _Securite();
      await _informations(tester, securite: securite);
      await _ouvrirEtSaisir(tester, _nouvelle);
      securite.issue!.completeError(
        const ChangementCourrielRefuse(RefusCourriel.dejaUtilisee),
      );
      await _pomper(tester);
      expect(
        find.byKey(InformationsComptePage.refusCourrielKey),
        findsOneWidget,
      );
      expect(
        find.text(t.compte.tuteur.pageInformations.refusDejaUtilisee),
        findsOneWidget,
      );
      // La feuille reste ouverte, le bouton n'attend plus.
      expect(
        tester
            .widget<ActionPrincipale>(
              find.byKey(InformationsComptePage.envoyerLienKey),
            )
            .enCours,
        isFalse,
      );
      expect(find.byKey(InformationsComptePage.attenteKey), findsNothing);

      // Une panne sans reponse : la phrase « sans reponse ».
      await tester.tap(find.byKey(InformationsComptePage.envoyerLienKey));
      await tester.pump();
      securite.issue!.completeError(TimeoutException('lent'));
      await _pomper(tester);
      expect(
        find.text(t.compte.tuteur.pageInformations.refusAutre),
        findsOneWidget,
      );
      expect(securite.demandes, hasLength(2));
    });

    testWidgets('une demande deja en attente se lit sur l\'objet, avec '
        '« Renvoyer le lien », preremplie', (WidgetTester tester) async {
      await _informations(tester, identite: _Identite(enAttente: _nouvelle));
      expect(find.byKey(InformationsComptePage.attenteKey), findsOneWidget);
      expect(_texteContenant(_nouvelle), findsWidgets);
      await tester.tap(find.byKey(InformationsComptePage.renvoyerKey));
      await _pomper(tester);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(InformationsComptePage.champCourrielKey),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        _nouvelle,
      );
    });

    testWidgets('la langue n\'est plus repetee en lecture seule ; elle reste '
        'au Compte, ou elle se choisit', (WidgetTester tester) async {
      await _informations(tester);
      expect(find.byType(InformationsComptePage), findsOneWidget);
      expect(
        find.text(t.compte.tuteur.pageInformations.prenom),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(InformationsComptePage),
          matching: find.text(t.commun.langue.francais),
        ),
        findsNothing,
      );
    });

    testWidgets('contre-preuve : le Compte du tuteur porte la ligne qui '
        'choisit la langue', (WidgetTester tester) async {
      await monterCompte(
        tester,
        identite: _Identite(),
        surcharges: _surcharges(),
      );
      expect(find.byType(CompteTuteurPage), findsOneWidget);
      expect(find.text(t.compte.langue), findsOneWidget);
    });
  });

  group('Deconnecter mes autres appareils', () {
    Future<_Securite> monter(
      WidgetTester tester, {
      bool horsLigne = false,
    }) async {
      final _Securite securite = _Securite();
      await monterCompte(
        tester,
        depart: Routes.compteTuteurSousPage('securite'),
        identite: _Identite(),
        surcharges: _surcharges(horsLigne: horsLigne, securite: securite),
      );
      return securite;
    }

    testWidgets('confirmation, attente, puis la phrase vraie', (
      WidgetTester tester,
    ) async {
      final _Securite securite = await monter(tester);
      await tester.tap(find.byKey(SecuriteComptePage.fermerAutresKey));
      await _pomper(tester);
      expect(find.byType(ConfirmDestructive), findsOneWidget);
      await tester.tap(
        find.text(t.compte.tuteur.pageSecurite.fermerConfirmer).last,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(securite.fermetures, 1);
      expect(
        tester
            .widget<ActionPrincipale>(
              find.byKey(SecuriteComptePage.fermerAutresKey),
            )
            .enCours,
        isTrue,
      );
      await tester.tap(
        find.byKey(SecuriteComptePage.fermerAutresKey),
        warnIfMissed: false,
      );
      await _pomper(tester);
      expect(securite.fermetures, 1);
      securite.issueFermeture!.complete();
      await _pomper(tester);
      expect(
        find.text(t.compte.tuteur.pageSecurite.fermerFait),
        findsOneWidget,
      );
    });

    testWidgets('contre-preuves : renoncer n\'envoie rien ; un echec se dit', (
      WidgetTester tester,
    ) async {
      final _Securite securite = await monter(tester);
      await tester.tap(find.byKey(SecuriteComptePage.fermerAutresKey));
      await _pomper(tester);
      await tester.tap(find.text(t.commun.annuler).last);
      await _pomper(tester);
      expect(securite.fermetures, 0);
      expect(find.byKey(SecuriteComptePage.resultatKey), findsNothing);

      await tester.tap(find.byKey(SecuriteComptePage.fermerAutresKey));
      await _pomper(tester);
      await tester.tap(
        find.text(t.compte.tuteur.pageSecurite.fermerConfirmer).last,
      );
      await tester.pump();
      securite.issueFermeture!.completeError(Exception('panne'));
      await _pomper(tester);
      expect(
        find.text(t.compte.tuteur.pageSecurite.fermerEchec),
        findsOneWidget,
      );
      expect(
        find.text(t.compte.tuteur.pageSecurite.fermerFait),
        findsNothing,
      );
    });

    testWidgets('hors ligne : le geste n\'est pas propose', (
      WidgetTester tester,
    ) async {
      await monter(tester, horsLigne: true);
      expect(find.byType(SecuriteComptePage), findsOneWidget);
      expect(find.byKey(SecuriteComptePage.fermerAutresKey), findsNothing);
    });
  });

  group('Le Compte commun porte les informations du titulaire', () {
    for (final AppRole role in <AppRole>[
      AppRole.admin,
      AppRole.accountant,
      AppRole.controller,
      AppRole.associe,
    ]) {
      testWidgets('${role.valeurSql} : Informations et Connexion, aller et '
          'retour', (WidgetTester tester) async {
        final GoRouter routeur = await monterCompte(
          tester,
          depart: Routes.compte,
          session: sessionActive(role),
          identite: _Identite(),
          surcharges: _surcharges(securite: _Securite()),
        );
        expect(find.byType(ComptePage), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(cleLigneInformationsCompte),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(cleLigneInformationsCompte));
        await _pomper(tester);
        expect(lieu(routeur), Routes.compteInformations);
        expect(find.byType(InformationsComptePage), findsOneWidget);
        routeur.go(Routes.compte);
        await _pomper(tester);
        await tester.scrollUntilVisible(
          find.byKey(cleLigneConnexionCompte),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(cleLigneConnexionCompte));
        await _pomper(tester);
        expect(lieu(routeur), Routes.compteConnexion);
        expect(find.byType(SecuriteComptePage), findsOneWidget);
      });
    }

    testWidgets('contre-preuve : sans la capacite adulte, aucune ligne', (
      WidgetTester tester,
    ) async {
      await monterCompte(
        tester,
        depart: Routes.compte,
        session: sessionActive(AppRole.admin),
        identite: _Identite(),
        surcharges: _surcharges(adulte: false),
      );
      expect(find.byType(ComptePage), findsOneWidget);
      expect(find.byKey(cleLigneInformationsCompte), findsNothing);
      expect(find.byKey(cleLigneConnexionCompte), findsNothing);
    });
  });

  group('Doublons retires, adresses redirigees', () {
    testWidgets('/compte/reglages revient au Compte (direction)', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monterCompte(
        tester,
        depart: Routes.compteReglages,
        session: sessionActive(AppRole.admin),
        identite: _Identite(),
        surcharges: _surcharges(),
      );
      expect(lieu(routeur), Routes.compte);
      expect(find.byType(ComptePage), findsOneWidget);
      expect(find.byType(ReglagesComptePage), findsNothing);
    });

    testWidgets('/tuteur/compte/aide revient au Compte du tuteur', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monterCompte(
        tester,
        depart: Routes.compteTuteurSousPage('aide'),
        identite: _Identite(),
        surcharges: _surcharges(),
      );
      expect(lieu(routeur), Routes.tuteurCompte);
      expect(find.byType(CompteTuteurPage), findsOneWidget);
    });

    testWidgets('le tuteur : /compte/connexion mene a sa page de connexion', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monterCompte(
        tester,
        depart: Routes.compteConnexion,
        identite: _Identite(),
        surcharges: _surcharges(),
      );
      expect(lieu(routeur), Routes.compteTuteurSousPage('securite'));
      expect(find.byType(SecuriteComptePage), findsOneWidget);
    });

    testWidgets('le tuteur : /compte/informations mene a ses informations', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monterCompte(
        tester,
        depart: Routes.compteInformations,
        identite: _Identite(),
        surcharges: _surcharges(),
      );
      expect(lieu(routeur), Routes.compteTuteurSousPage('informations'));
      expect(find.byType(InformationsComptePage), findsOneWidget);
    });
  });
}
