import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/candidature/port_inscription_candidat.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/dossier/service_dossier.dart';
import 'package:rewayah_academy/core/equipe/port_inscription_associe.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/identite/question_nom.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show languesCoursProvider;
import 'package:rewayah_academy/core/recrutement/port_invitations_comptable.dart';
import 'package:rewayah_academy/core/recrutement/port_invitations_enseignant.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/inscription/code_comptable_retenu.dart';
import 'package:rewayah_academy/features/inscription/etapes/champ_whatsapp.dart';
import 'package:rewayah_academy/features/inscription/etapes/genre_etape.dart';
import 'package:rewayah_academy/features/inscription/etapes/identite_etape.dart';
import 'package:rewayah_academy/features/inscription/etapes/nom_lien_enfant.dart';
import 'package:rewayah_academy/features/inscription/etapes/recapitulatif_etape.dart';
import 'package:rewayah_academy/features/inscription/etapes/telephone_etape.dart';
import 'package:rewayah_academy/features/inscription/etapes/usage_etape.dart';
import 'package:rewayah_academy/features/inscription/inscription_page.dart';
import 'package:rewayah_academy/features/inscription/invitation_en_cours.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/onboarding_donnees.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_page.dart';

import '../capture/outil_capture.dart';
import '../fixtures/candidature/faux_inscription_candidat.dart';
import '../support/demo/recrutement_demo.dart';
import '../support/harnais.dart';
import 'inscription/portes_aide.dart';

/// Admission, lot B : le questionnaire deja repondu avant le compte.
class _QuestionnaireRepondu extends QuestionnaireControleur {
  _QuestionnaireRepondu(this._q);
  final QuestionnaireInscription _q;
  @override
  QuestionnaireInscription build() => _q;
}

/// « Pour moi », toutes les questions repondues.
const QuestionnaireInscription _qMoi = QuestionnaireInscription(
  commence: true,
  apprendre: true,
  pourQui: PourQui.moi,
  apprenants: <ApprenantQuestionnaire>[
    ApprenantQuestionnaire(
      prenom: 'Amina',
      genre: Genre.femme,
      niveau: NiveauDeclare.lectureLente,
      objectif: ObjectifOnboarding.memoriser,
      titulaire: true,
    ),
  ],
  langue: 'francais',
  fuseau: 'Europe/Paris',
);

/// « Pour mon enfant », un enfant, et le parent qui suit ou non des cours.
QuestionnaireInscription _qFamille({required bool parent}) =>
    QuestionnaireInscription(
      commence: true,
      apprendre: true,
      pourQui: PourQui.unEnfant,
      apprenants: <ApprenantQuestionnaire>[
        const ApprenantQuestionnaire(
          prenom: 'Yasmine',
          age: 9,
          genre: Genre.femme,
          niveau: NiveauDeclare.debutLettres,
          objectif: ObjectifOnboarding.priere,
        ),
        if (parent)
          const ApprenantQuestionnaire(
            prenom: 'Fatou',
            genre: Genre.femme,
            niveau: NiveauDeclare.memorisationPartielle,
            lecture: LectureCoran.warsh,
            quantite: QuantiteMemorisee.quelquesSourates,
            objectif: ObjectifOnboarding.memoriser,
            titulaire: true,
          ),
      ],
      langue: 'francais',
      fuseau: 'Europe/Paris',
      langueSecours: 'poular',
      source: SourceConnaissance.mosquee,
    );

/// Une source dont le rafraichissement echoue tant qu'on le demande.
class _SourceCapricieuse extends FausseSourceSession {
  bool echoue = true;

  @override
  Future<void> rafraichir() async {
    rafraichissements++;
    if (echoue) {
      throw StateError('jeton');
    }
  }
}

/// INSCRIPTION-3 : une source dont le rafraichissement reste en attente
/// jusqu'a ce qu'on le libere ; on voit l'ecran entre la creation du profil et
/// le depart vers `/attente`.
class _SourceRetenue extends FausseSourceSession {
  final Completer<void> _porte = Completer<void>();

  void libere() => _porte.complete();

  @override
  Future<void> rafraichir() async {
    rafraichissements++;
    await _porte.future;
  }
}

/// Un dossier dont la creation reste en attente jusqu'a ce qu'on la libere,
/// pour surprendre un second appui pendant que le premier est encore en vol.
class _DossierLent extends FauxServiceDossier {
  final Completer<void> _porte = Completer<void>();

  void libere() => _porte.complete();

  @override
  Future<void> creerProfil({
    required AppRole role,
    required String prenom,
    required String nom,
    Genre? genre,
    String? codeInvitation,
    UsageTitulaire? usage,
    bool suitDesCours = false,
    List<Map<String, Object?>>? apprenants,
    String? source,
    String? fuseau,
    String? whatsapp,
  }) async {
    await _porte.future;
    await super.creerProfil(
      role: role,
      prenom: prenom,
      nom: nom,
      genre: genre,
      codeInvitation: codeInvitation,
      usage: usage,
      suitDesCours: suitDesCours,
      apprenants: apprenants,
      source: source,
      fuseau: fuseau,
    );
  }
}

/// Monte le parcours sur un routeur minimal portant les cinq routes du lot
/// et une page d'arrivee `/attente`. Mesure sur 390 x 844.
Future<(FauxServiceDossier, FausseSourceSession)> _monter(
  WidgetTester tester, {
  FausseSourceSession? source,
  FauxServiceDossier? dossierFourni,
  FauxServiceAuth? auth,
  String? codeRetenu,
  PortVerificationInvitation? verificationComptable,
  PortInscriptionComptable? inscriptionComptable,
  String? codeComptable,
  QuestionnaireInscription questionnaire = const QuestionnaireInscription(),
  bool languesChargees = true,
  PortInscriptionCandidat? inscriptionCandidat,
  PortInscriptionAssocie? inscriptionAssocie,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final FauxServiceDossier dossier = dossierFourni ?? FauxServiceDossier();
  final FausseSourceSession session = source ?? FausseSourceSession();

  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.inscription,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.inscription,
          builder: (BuildContext _, GoRouterState _) => const InscriptionPage(),
        ),
        GoRoute(
          path: Routes.inscriptionUsage,
          builder: (BuildContext _, GoRouterState _) => const UsageEtape(),
        ),
        GoRoute(
          path: Routes.commencer,
          builder: (BuildContext _, GoRouterState etat) =>
              QuestionnairePage(code: etat.uri.queryParameters['etape']),
        ),
        GoRoute(
          path: Routes.inscriptionIdentite,
          builder: (BuildContext _, GoRouterState _) => const IdentiteEtape(),
        ),
        GoRoute(
          path: Routes.inscriptionGenre,
          builder: (BuildContext _, GoRouterState _) => const GenreEtape(),
        ),
        GoRoute(
          path: Routes.inscriptionTelephone,
          builder: (BuildContext _, GoRouterState _) => const TelephoneEtape(),
        ),
        GoRoute(
          path: Routes.inscriptionRecapitulatif,
          builder: (BuildContext _, GoRouterState _) =>
              const RecapitulatifEtape(),
        ),
        GoRoute(
          path: Routes.inscriptionInvitation,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('CODE-INVITATION')),
        ),
        GoRoute(
          path: Routes.attente,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('ATTENTE')),
        ),
        GoRoute(
          path: Routes.inscriptionInvitationComptable,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('CODE-COMPTABLE')),
        ),
        GoRoute(
          path: Routes.comptable,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('ESPACE-COMPTABLE')),
        ),
        GoRoute(
          path: Routes.inscriptionAssocie,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('CODE-ASSOCIE')),
        ),
      ],
      surcharges: <Override>[
        serviceDossierProvider.overrideWithValue(dossier),
        sourceSessionProvider.overrideWithValue(session),
        serviceAuthProvider.overrideWithValue(auth ?? FauxServiceAuth()),
        baseLocaleEnMemoire(),
        questionnaireInscriptionProvider.overrideWith(
          () => _QuestionnaireRepondu(questionnaire),
        ),
        languesCoursProvider.overrideWith(
          (_) => languesChargees
              ? Future<List<LangueCours>>.value(const <LangueCours>[
                  LangueCours(code: 'francais', nom: 'Français'),
                ])
              // Le referentiel ne repond jamais (application rouverte sur le
              // recapitulatif, reseau lent).
              : Completer<List<LangueCours>>().future,
        ),
        if (codeRetenu != null)
          codeInvitationRetenuProvider.overrideWith(
            () => _CodeDejaRetenu(codeRetenu),
          ),
        portVerificationInvitationComptableProvider.overrideWithValue(
          verificationComptable,
        ),
        portInscriptionComptableProvider.overrideWithValue(
          inscriptionComptable,
        ),
        portInscriptionCandidatProvider.overrideWithValue(inscriptionCandidat),
        portInscriptionAssocieProvider.overrideWithValue(inscriptionAssocie),
        if (codeComptable != null)
          codeComptableRetenuProvider.overrideWith(
            () => _CodeDejaRetenu(codeComptable),
          ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return (dossier, session);
}

/// Un port d'associe qui ne sert qu'a etre present (le lien se teste, pas le
/// serveur).
class _PortAssocieNeutre implements PortInscriptionAssocie {
  @override
  Future<ResultatCodeAssocie> verifier(String code) async =>
      const CodeAssocieInconnu();

  @override
  Future<ResultatInscriptionAssocie> inscrire({
    required String code,
    required String prenom,
    required String nom,
    required String genre,
  }) async => ResultatInscriptionAssocie.inconnue;
}

/// Un code d'invitation deja verifie et retenu (RECRUT-ECRANS, C-14).
class _CodeDejaRetenu extends CodeInvitationRetenu {
  _CodeDejaRetenu(this._code);
  final String _code;
  @override
  String? build() => _code;
}

/// Une inscription de comptable qui note ses appels (lot F2).
class _InscriptionComptable implements PortInscriptionComptable {
  _InscriptionComptable([
    this.resultat = ResultatInscriptionComptable.consommee,
  ]);
  final ResultatInscriptionComptable resultat;
  final List<Map<String, String?>> appels = <Map<String, String?>>[];

  @override
  Future<ResultatInscriptionComptable> inscrire({
    required String code,
    required String prenom,
    required String nom,
    String? genre,
  }) async {
    appels.add(<String, String?>{
      'code': code,
      'prenom': prenom,
      'nom': nom,
      'genre': genre,
    });
    return resultat;
  }
}

/// WHATSAPP-FAMILLE : le titulaire donne son numero WhatsApp. Le pays est
/// propose d'apres la langue de l'appareil (les Etats-Unis sous test).
Future<void> _donnerWhatsapp(WidgetTester tester) async {
  await tester.enterText(find.byKey(ChampWhatsapp.numeroKey), '2025550123');
  await tester.pump();
}

/// Le parcours comptable jusqu'a la creation.
Future<void> _comptableJusquALaCreation(WidgetTester tester) async {
  await _taper(tester, find.byKey(const Key('inscription-lien-comptable')));
  await tester.enterText(find.byKey(const Key('inscription-prenom')), 'Sara');
  await tester.enterText(find.byKey(const Key('inscription-nom')), 'Kane');
  await _continuer(tester);
  await _taper(tester, find.text(t.inscription.genreFemme));
  await _continuer(tester);
  expect(find.text(t.inscription.recap.comptable), findsOneWidget);
  await _taper(tester, find.text(t.inscription.creer));
}

/// Le parcours enseignant (candidat) jusqu'au recapitulatif : l'identite, le
/// genre, puis le telephone (CAND-04), dont l'indicatif se choisit.
Future<void> _enseignantJusquAuRecap(WidgetTester tester) async {
  await _taper(tester, find.byKey(const Key('inscription-lien-enseignant')));
  await tester.enterText(find.byKey(const Key('inscription-prenom')), 'Ali');
  await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
  await _continuer(tester);
  await _taper(tester, find.text(t.inscription.genreHomme));
  await _continuer(tester);
  await _taper(tester, find.byKey(TelephoneEtape.paysChoisiKey));
  await _taper(tester, find.byKey(TelephoneEtape.paysKey('FR')));
  await tester.enterText(
    find.byKey(TelephoneEtape.numeroKey),
    '06 12 34 56 78',
  );
  await _continuer(tester);
}

/// Le parcours enseignant jusqu'a la creation : la case de confidentialite
/// cochee, puis « Creer mon compte ».
Future<void> _enseignantJusquALaCreation(WidgetTester tester) async {
  await _enseignantJusquAuRecap(tester);
  await _taper(tester, find.byKey(const Key('inscription-confidentialite')));
  await _taper(tester, find.text(t.inscription.candidat.envoyer));
}

/// Le CTA en pilule de la page courante.
ActionPrincipale _cta(WidgetTester tester) => tester
    .widgetList<ActionPrincipale>(find.byType(ActionPrincipale))
    .firstWhere((ActionPrincipale a) => a.pilule);

Future<void> _taper(WidgetTester tester, Finder cible) async {
  // Un champ qui garde le focus ramene la page sur lui a chaque image : la page
  // est plus longue depuis les questions de chaque enfant (V1-NOMS-DOUBLES).
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

/// V1-NOMS-DOUBLES : la famille repond pour l'enfant de [rang] : son nom de
/// famille (le meme que le titulaire, ou un autre) et le lien.
Future<void> _repondreEnfant(
  WidgetTester tester,
  int rang, {
  String? autreNom,
  String lien = 'Parent',
}) async {
  if (autreNom == null) {
    await _taper(
      tester,
      find.descendant(
        of: find.byKey(NomLienEnfant.cleNom(rang)),
        matching: find.textContaining('Le même nom que vous'),
      ),
    );
  } else {
    await _taper(
      tester,
      find.descendant(
        of: find.byKey(NomLienEnfant.cleNom(rang)),
        matching: find.text(t.nomsDoubles.autreNom),
      ),
    );
    await tester.enterText(
      find.byKey(NomLienEnfant.cleChampNom(rang)),
      autreNom,
    );
    await tester.pumpAndSettle();
  }
  await _taper(
    tester,
    find.descendant(
      of: find.byKey(NomLienEnfant.cleLien(rang)),
      matching: find.text(lien),
    ),
  );
}

Future<void> _continuer(WidgetTester tester) =>
    _taper(tester, find.text(t.commun.continuer));

void main() {
  // L'appareil de test est en en-US : depuis LANGUES-1, « Systeme » y ouvre
  // l'anglais, et la remise a zero de la langue a la deconnexion y renverrait
  // les tests suivants. Ces ecrans sont verifies en francais : l'appareil
  // du test est donc francais (comme `localesTestValue = es` ailleurs).
  setUp(() {
    final TestWidgetsFlutterBinding liaison =
        TestWidgetsFlutterBinding.ensureInitialized();
    liaison.platformDispatcher.localesTestValue = const <Locale>[
      Locale('fr', 'FR'),
    ];
    addTearDown(liaison.platformDispatcher.clearLocalesTestValue);
  });
  tearDownAll(() => LocaleSettings.setLocale(AppLocale.fr));

  // I1 (02/11/2026, UX-013, UX-017) : l'invitation d'enseignant en cours.
  group('I1 : invitation en cours', () {
    tearDown(oublierInvitationEnCours);

    testWidgets('au retour du lien, l\'inscription reprend sur le code', (
      WidgetTester tester,
    ) async {
      retenirInvitationEnCours(code: 'ABCD-EFGH-JKMN');
      await _monter(tester);
      expect(find.text('CODE-INVITATION'), findsOneWidget);
      expect(find.text(t.inscription.usage.question), findsNothing);
    });

    // CAND-04 (06/11/2026) : le lien direct du candidat pose la marque, et
    // l'inscription reprend sur l'ecran du code en mode candidature.
    test('le lien direct du candidat pose la marque candidature', () {
      retenirInvitationDepuisAdresse(
        Uri.parse('https://app.exemple/connexion?mode=creer&candidature=1'),
      );
      final InvitationEnCours? m = lireInvitationEnCours();
      expect(m?.candidature, isTrue);
      expect(m?.code, isNull);
      expect(m?.route, '${Routes.inscriptionInvitation}?candidature=1');
      // Un code connu ensuite l'emporte dans l'adresse ; la marque reste.
      retenirInvitationEnCours(code: 'ABCD-EFGH-JKMN');
      expect(lireInvitationEnCours()?.candidature, isTrue);
      expect(
        lireInvitationEnCours()?.route,
        '${Routes.inscriptionInvitation}?code=ABCD-EFGH-JKMN',
      );
    });

    test('le lien direct du courriel, route dans le fragment', () {
      retenirInvitationDepuisAdresse(
        Uri.parse('https://app.exemple/#/connexion?mode=creer&candidature=1'),
      );
      expect(lireInvitationEnCours()?.candidature, isTrue);
    });

    // INVITATION-COMPTE (07/11/2026) : le lien du candidat porte un code qui
    // ne sert qu'a creer son compte ; l'ecran du code ne le recoit jamais.
    test('le lien du candidat avec son code : la marque candidature, sans '
        'le code', () {
      retenirInvitationDepuisAdresse(
        Uri.parse(
          'https://app.exemple/#/connexion?mode=creer&candidature=1&code=ABCD-EFGH-JKMN',
        ),
      );
      final InvitationEnCours? m = lireInvitationEnCours();
      expect(m?.candidature, isTrue);
      expect(m?.code, isNull);
      expect(m?.route, '${Routes.inscriptionInvitation}?candidature=1');
    });

    test('un lien sans invitation ni candidature ne pose rien', () {
      retenirInvitationDepuisAdresse(
        Uri.parse('https://app.exemple/connexion?mode=creer'),
      );
      expect(lireInvitationEnCours(), isNull);
    });

    testWidgets('sans invitation en cours, « Pour qui » comme avant', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      // PE-A3 : d'abord les deux portes, puis « Pour qui ».
      expect(find.text(t.inscription.porte.question), findsOneWidget);
      await passerApprendre(tester);
      expect(find.text(t.inscription.usage.question), findsOneWidget);
    });

    testWidgets('la creation du profil enseignant efface l\'invitation', (
      WidgetTester tester,
    ) async {
      // CAND-04 : l'enseignant invite est un candidat ; son inscription
      // (`inscrire_candidat`, avec le code) efface l'invitation en cours.
      final FauxInscriptionCandidat candidat = FauxInscriptionCandidat(
        cleOuverte: false,
        codesValides: <String>{'ABCD-EFGH-JKMN'},
      );
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        codeRetenu: 'ABCD-EFGH-JKMN',
        inscriptionCandidat: candidat,
      );
      retenirInvitationEnCours(code: 'ABCD-EFGH-JKMN');
      await _enseignantJusquALaCreation(tester);
      expect(dossier.profilsCrees, isEmpty);
      expect(candidat.appels.single.code, 'ABCD-EFGH-JKMN');
      expect(lireInvitationEnCours(), isNull);
    });

    testWidgets('« Se deconnecter » efface l\'invitation en cours', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      retenirInvitationEnCours(code: 'ABCD-EFGH-JKMN');
      await _taper(tester, find.byKey(const Key('inscription-deconnexion')));
      // La deconnexion vide la base locale (vraie asynchronie) : on lui laisse
      // le temps reel de finir, borne, avant de verifier (T1 : aucun hasard).
      for (int i = 0; i < 40 && lireInvitationEnCours() != null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(lireInvitationEnCours(), isNull);
    });
  });

  group('LA-2 : inscription par etapes', () {
    testWidgets('usage : deux cartes aux textes du mandat, sans « Autre », '
        'sans preselection', (WidgetTester tester) async {
      await _monter(tester);
      await passerApprendre(tester);

      expect(find.text(t.inscription.usage.question), findsOneWidget);
      // Admission, lot B (directeur, 29/10/2026) : les deux choix du mandat.
      expect(find.text('Je m\'inscris pour moi'), findsOneWidget);
      expect(
        find.text(
          'Vous suivez les cours vous-même. Votre profil élève est créé avec '
          'votre compte.',
        ),
        findsOneWidget,
      );
      expect(find.text('J\'inscris mon enfant'), findsOneWidget);
      // Le texte est pose sans coupure de mots (espaces insecables) : on le
      // cherche par sa clef.
      expect(
        find.textContaining(
          t.inscription.usage.familleDescription.substring(0, 40),
        ),
        findsOneWidget,
      );
      // La disposition (deux choix egaux) : inscription_choix_egaux_test.dart.
      // PE-A3 : l'enseignant a sa porte avant ce choix ; ici, seulement les
      // deux cartes de l'eleve.
      expect(find.text('J\'ai un code d\'invitation'), findsNothing);
      expect(find.text('Je suis enseignant'), findsNothing);
      expect(find.text('Autre'), findsNothing);
      expect(find.text('1 sur 4'), findsOneWidget);
      expect(_cta(tester).onPress, isNull);
      expect(find.byKey(const Key('inscription-deconnexion')), findsOneWidget);
    });

    testWidgets('WHATSAPP-FAMILLE : sans numero lisible, rien ne part et la '
        'phrase dit quoi faire', (WidgetTester tester) async {
      final (FauxServiceDossier dossier, FausseSourceSession _) = await _monter(
        tester,
        questionnaire: _qMoi,
      );
      await tester.enterText(
        find.byKey(const Key('inscription-nom')),
        'Diallo',
      );
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.profilsCrees, isEmpty);
      expect(find.text(t.inscription.telephone.numeroManquant), findsOneWidget);
      expect(find.text(t.whatsapp.pourquoi), findsOneWidget);
      await tester.enterText(find.byKey(ChampWhatsapp.numeroKey), 'abc');
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.profilsCrees, isEmpty);
      expect(find.text(t.inscription.telephone.numeroInvalide), findsOneWidget);
    });

    testWidgets('ONBOARDING-PRAXIS : « Pour moi » : le nom de famille seul, '
        'puis la fin, puis /attente', (WidgetTester tester) async {
      final (FauxServiceDossier dossier, FausseSourceSession source) =
          await _monter(tester, questionnaire: _qMoi);
      expect(find.byKey(RecapitulatifEtape.cleVous), findsOneWidget);
      expect(find.text(t.onboarding.vous.titreMoi), findsWidgets);
      // Le prenom et le genre sont deja dits : jamais redemandes.
      expect(find.byKey(const Key('inscription-prenom')), findsNothing);
      expect(find.byKey(const Key('inscription-genre')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('inscription-nom')),
        'Diallo',
      );
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));

      expect(dossier.profilsCrees, hasLength(1));
      expect(dossier.profilsCrees.single.role, AppRole.guardian);
      expect(dossier.profilsCrees.single.genre, Genre.femme);
      // Le numero part au format international, avec l'indicatif du pays.
      expect(dossier.whatsappsEnvoyes.single, '+12025550123');
      expect(dossier.usages.single.usage, UsageTitulaire.moi);
      expect(dossier.usages.single.suitDesCours, isTrue);
      expect(dossier.apprenantsEnvoyes.single, <Map<String, Object?>>[
        <String, Object?>{
          'est_titulaire': true,
          'niveau': 'lecture_lente',
          'objectif': 'memoriser',
          'moments': <String>[],
          'langue': 'francais',
        },
      ]);
      expect(dossier.sourcesEnvoyees.single, isNull);
      // Le fuseau de la personne part avec la demande (jamais Paris par
      // defaut : ici, celui du questionnaire).
      expect(dossier.fuseauxEnvoyes.single, 'Europe/Paris');
      // La fin, avant le depart : rien n'est redemande.
      expect(find.byKey(RecapitulatifEtape.cleFin), findsOneWidget);
      expect(find.text(t.onboarding.fin.trois), findsOneWidget);
      expect(source.rafraichissements, 0);
      await _taper(tester, find.byKey(const Key('inscription-suivre')));
      expect(source.rafraichissements, 1);
      expect(find.text('ATTENTE'), findsOneWidget);
    });

    testWidgets('le lien enseignant sans code ouvre le champ du code', (
      WidgetTester tester,
    ) async {
      final (FauxServiceDossier dossier, _) = await _monter(tester);
      await _taper(
        tester,
        find.byKey(const Key('inscription-lien-enseignant')),
      );
      expect(find.text('CODE-INVITATION'), findsOneWidget);
      expect(dossier.profilsCrees, isEmpty);
    });

    test('libelles de la fiche L1-11 en arabe', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      expect(
        t.inscription.usage.enseignantInvite,
        'هل أنت معلّم؟ تدعوك الأكاديمية عبر البريد الإلكتروني.',
      );
      expect(t.inscription.usage.enseignant, 'لدي رمز دعوة');
    });

    // CAND-04 : l'enseignant est un candidat, avec ou sans code. Le code verifie
    // part avec `inscrire_candidat`, qui cree le compte et la candidature d'un
    // coup ; le service de profil du tuteur n'est plus appele.
    testWidgets(
      'le code d invitation retenu part avec l inscription du candidat',
      (WidgetTester tester) async {
        final FauxInscriptionCandidat candidat = FauxInscriptionCandidat(
          cleOuverte: false,
          codesValides: <String>{'ABCD-EFGH-JKMN'},
        );
        final (
          FauxServiceDossier dossier,
          FausseSourceSession source,
        ) = await _monter(
          tester,
          codeRetenu: 'ABCD-EFGH-JKMN',
          inscriptionCandidat: candidat,
        );
        await _enseignantJusquALaCreation(tester);
        expect(dossier.profilsCrees, isEmpty);
        expect(candidat.appels.single.code, 'ABCD-EFGH-JKMN');
        expect(candidat.appels.single.prenom, 'Ali');
        expect(candidat.appels.single.nom, 'Bah');
        expect(candidat.appels.single.genre, 'male');
        expect(candidat.appels.single.telephone, '+33612345678');
        expect(candidat.appels.single.langue, 'fr');
        expect(candidat.appels.single.versionConfidentialite, '2026-11-v2');
        expect(candidat.creations, hasLength(1));
        expect(source.rafraichissements, 1);
        expect(find.text('ATTENTE'), findsOneWidget);
      },
    );

    testWidgets('profil enseignant sans code : aucun appel, retour au code', (
      WidgetTester tester,
    ) async {
      final FauxInscriptionCandidat candidat = FauxInscriptionCandidat(
        cleOuverte: false,
      );
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        codeRetenu: 'ABCD-EFGH-JKMN',
        inscriptionCandidat: candidat,
      );
      await _enseignantJusquAuRecap(tester);
      // Le code est perdu entre-temps : le recapitulatif ne tente rien.
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byType(RecapitulatifEtape)),
      );
      conteneur.read(codeInvitationRetenuProvider.notifier).oublier();
      await _taper(tester, find.text(t.inscription.candidat.envoyer));
      expect(dossier.profilsCrees, isEmpty);
      expect(candidat.appels, isEmpty);
      expect(find.text('CODE-INVITATION'), findsOneWidget);
    });

    testWidgets('code refuse par le serveur : message K-59, aucune avance', (
      WidgetTester tester,
    ) async {
      final FauxInscriptionCandidat candidat = FauxInscriptionCandidat(
        cleOuverte: false,
        codesExpires: <String>{'ABCD-EFGH-JKMN'},
      );
      await _monter(
        tester,
        codeRetenu: 'ABCD-EFGH-JKMN',
        inscriptionCandidat: candidat,
      );
      await _enseignantJusquALaCreation(tester);
      expect(find.text(t.inscription.erreurInvitation), findsOneWidget);
      expect(find.text('ATTENTE'), findsNothing);
      expect(find.text('5 sur 5'), findsOneWidget);
      expect(candidat.creations, isEmpty);
    });

    // Lot F2 : le comptable invite, par son propre code et sa propre RPC.
    testWidgets('sans verification servie, aucun lien comptable', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      expect(find.byKey(const Key('inscription-lien-comptable')), findsNothing);
    });

    // Suite de BE-2a-2 : l'associe invite, par son propre code.
    testWidgets('sans port d\'associe, aucun lien associe', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      expect(find.byKey(const Key('inscription-lien-associe')), findsNothing);
    });

    testWidgets('avec le port d\'associe, le lien mene au code de l\'associe', (
      WidgetTester tester,
    ) async {
      await _monter(tester, inscriptionAssocie: _PortAssocieNeutre());
      expect(find.byKey(const Key('inscription-lien-associe')), findsOneWidget);
      await _taper(tester, find.byKey(const Key('inscription-lien-associe')));
      expect(find.text('CODE-ASSOCIE'), findsOneWidget);
    });

    testWidgets('le lien comptable sans code ouvre le champ du code', (
      WidgetTester tester,
    ) async {
      await _monter(tester, verificationComptable: InvitationsDemo());
      await _taper(tester, find.byKey(const Key('inscription-lien-comptable')));
      expect(find.text('CODE-COMPTABLE'), findsOneWidget);
    });

    testWidgets(
      'le code comptable retenu inscrit le comptable, puis /comptable',
      (WidgetTester tester) async {
        final _InscriptionComptable port = _InscriptionComptable();
        final (
          FauxServiceDossier dossier,
          FausseSourceSession source,
        ) = await _monter(
          tester,
          verificationComptable: InvitationsDemo(),
          inscriptionComptable: port,
          codeComptable: 'CPTA-0001',
        );
        await _comptableJusquALaCreation(tester);
        expect(dossier.profilsCrees, isEmpty);
        expect(port.appels.single, <String, String?>{
          'code': 'CPTA-0001',
          'prenom': 'Sara',
          'nom': 'Kane',
          'genre': 'female',
        });
        expect(source.rafraichissements, 1);
        expect(find.text('ESPACE-COMPTABLE'), findsOneWidget);
      },
    );

    testWidgets('code comptable refuse : message K-59, aucune avance', (
      WidgetTester tester,
    ) async {
      final _InscriptionComptable port = _InscriptionComptable(
        ResultatInscriptionComptable.expiree,
      );
      await _monter(
        tester,
        verificationComptable: InvitationsDemo(),
        inscriptionComptable: port,
        codeComptable: 'CPTA-0001',
      );
      await _comptableJusquALaCreation(tester);
      expect(find.text(t.inscription.erreurInvitation), findsOneWidget);
      expect(find.text('ESPACE-COMPTABLE'), findsNothing);
      expect(find.text('4 sur 4'), findsOneWidget);
    });

    test('libelles du comptable en arabe', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      expect(t.inscription.usage.comptable, 'لدي رمز محاسب');
      expect(t.inscription.recap.comptable, 'محاسب');
      expect(t.ficheEleve.mouvements.nature.remboursement, 'استرداد');
    });

    testWidgets('« J\'inscris mon enfant » apres la connexion, sans '
        'questionnaire : les questions s ouvrent sur « Pour qui »', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await passerApprendre(tester);
      await _taper(tester, find.text(t.inscription.usage.familleTitre));
      await _continuer(tester);
      expect(find.byType(QuestionnairePage), findsOneWidget);
      expect(find.text(t.onboarding.pourQui.titre), findsOneWidget);
    });

    // ONBOARDING-PRAXIS : le parent qui ne suit pas de cours dit son prenom,
    // son nom et son genre (« Vous, le tuteur du compte ») ; le parent qui
    // suit des cours a deja dit son prenom et son genre : seulement le nom.
    for (final bool suit in <bool>[true, false]) {
      testWidgets('ONBOARDING-PRAXIS : « Famille », cours $suit : rien n est '
          'redemande, et tout part avec la demande', (
        WidgetTester tester,
      ) async {
        final (FauxServiceDossier dossier, _) = await _monter(
          tester,
          questionnaire: _qFamille(parent: suit),
        );
        expect(find.byKey(RecapitulatifEtape.cleVous), findsOneWidget);
        expect(
          find.text(
            suit ? t.onboarding.vous.titreMoi : t.onboarding.vous.titre,
          ),
          findsWidgets,
        );
        expect(
          find.byKey(const Key('inscription-prenom')),
          suit ? findsNothing : findsOneWidget,
        );
        if (!suit) {
          await tester.enterText(
            find.byKey(const Key('inscription-prenom')),
            'Karim',
          );
          await _taper(
            tester,
            find.byKey(const Key('inscription-genre-homme')),
          );
        }
        await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
        await _repondreEnfant(tester, 0);
        await _donnerWhatsapp(tester);
        await _taper(tester, find.byKey(const Key('inscription-envoyer')));
        expect(dossier.usages.single.usage, UsageTitulaire.famille);
        expect(dossier.usages.single.suitDesCours, suit);
        expect(
          dossier.profilsCrees.single.genre,
          suit ? Genre.femme : Genre.homme,
        );
        final List<Map<String, Object?>> apprenants =
            dossier.apprenantsEnvoyes.single!;
        expect(apprenants, hasLength(suit ? 2 : 1));
        expect(apprenants.first, <String, Object?>{
          'prenom': 'Yasmine',
          'age': 9,
          'genre': 'female',
          'nom': 'Bah',
          'lien_titulaire': 'parent',
          'niveau': 'debut_lettres',
          'objectif': 'priere_invocations',
          'moments': <String>[],
          'langue': 'francais',
          'langue_secours': 'poular',
        });
        if (suit) {
          expect(apprenants.last['est_titulaire'], isTrue);
          expect(apprenants.last['riwaya'], 'warsh');
        }
        expect(dossier.sourcesEnvoyees.single, 'mosquee');
        // La fin : jamais de question deja posee ; la fratrie n'est dite
        // qu'avec plusieurs enfants.
        expect(find.byKey(RecapitulatifEtape.cleFin), findsOneWidget);
        expect(find.byKey(const Key('inscription-fin-fratrie')), findsNothing);
      });
    }

    testWidgets('ONBOARDING-PRAXIS : la fin dit que les freres et soeurs ont '
        'chacun leur classe, avec plusieurs enfants', (
      WidgetTester tester,
    ) async {
      final QuestionnaireInscription base = _qFamille(parent: false);
      await _monter(
        tester,
        questionnaire: base.copier(
          apprenants: <ApprenantQuestionnaire>[
            base.apprenants.single,
            base.apprenants.single.copier(prenom: 'Bilal', age: 12),
          ],
        ),
      );
      await tester.enterText(
        find.byKey(const Key('inscription-prenom')),
        'Karim',
      );
      await _taper(tester, find.byKey(const Key('inscription-genre-homme')));
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _repondreEnfant(tester, 0);
      await _repondreEnfant(tester, 1);
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(find.byKey(const Key('inscription-fin-fratrie')), findsOneWidget);
      expect(find.text(t.onboarding.fin.deuxPlusieurs), findsOneWidget);
    });

    testWidgets('V1-NOMS-DOUBLES : le nom de chaque enfant et le lien sont '
        'demandes ; rien ne part sans reponse', (WidgetTester tester) async {
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        questionnaire: _qFamille(parent: false),
      );
      // Toute la page tient a l'ecran : aucun defilement a suivre.
      tester.view.physicalSize = const Size(390, 2800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.enterText(
        find.byKey(const Key('inscription-prenom')),
        'Karim',
      );
      await _taper(tester, find.byKey(const Key('inscription-genre-homme')));
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _donnerWhatsapp(tester);
      // Aucune carte choisie d'avance : l'envoi ne part pas.
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.usages, isEmpty);
      expect(
        find.textContaining('Choisissez le nom de famille'),
        findsOneWidget,
      );
      // Le nom seul ne suffit pas : le lien aussi.
      await _taper(
        tester,
        find.descendant(
          of: find.byKey(NomLienEnfant.cleNom(0)),
          matching: find.textContaining('Le même nom que vous'),
        ),
      );
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.usages, isEmpty);
      expect(find.textContaining('Choisissez votre lien'), findsOneWidget);
    });

    testWidgets('V1-NOMS-DOUBLES : une niece a un autre nom que le titulaire '
        'et son lien part avec la demande', (WidgetTester tester) async {
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        questionnaire: _qFamille(parent: false),
      );
      await tester.enterText(
        find.byKey(const Key('inscription-prenom')),
        'Karim',
      );
      await _taper(tester, find.byKey(const Key('inscription-genre-homme')));
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _repondreEnfant(
        tester,
        0,
        autreNom: 'Diop',
        lien: t.nomsDoubles.lienOncleTante,
      );
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      final Map<String, Object?> enfant =
          dossier.apprenantsEnvoyes.single!.first;
      expect(enfant['nom'], 'Diop');
      expect(enfant['lien_titulaire'], 'oncle_tante');
      expect(dossier.profilsCrees.single.nom, 'Bah');
    });

    testWidgets('V1-NOMS-DOUBLES : « bah bah » est signale avant l\'envoi ; '
        'rien ne change sans reponse, puis le nom est corrige', (
      WidgetTester tester,
    ) async {
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        questionnaire: _qFamille(parent: false),
      );
      await tester.enterText(
        find.byKey(const Key('inscription-prenom')),
        'Karim',
      );
      await _taper(tester, find.byKey(const Key('inscription-genre-homme')));
      await tester.enterText(
        find.byKey(const Key('inscription-nom')),
        'Bah Bah',
      );
      await _repondreEnfant(tester, 0);
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      // La question est posee ; rien n'est parti ; le nom n'est pas corrige seul.
      expect(find.byKey(QuestionNom.cleQuestion), findsOneWidget);
      expect(dossier.usages, isEmpty);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('inscription-nom')))
            .controller!
            .text,
        'Bah Bah',
      );
      // Sans reponse, le bouton redemande.
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.usages, isEmpty);
      expect(find.byKey(QuestionNom.cleManquante), findsOneWidget);
      // « Corriger en Bah » : le nom est corrige, puis la demande part.
      await _taper(tester, find.textContaining('Corriger en'));
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.profilsCrees.single.nom, 'Bah');
      expect(dossier.apprenantsEnvoyes.single!.first['nom'], 'Bah');
    });

    testWidgets('V1-NOMS-DOUBLES : « oui, c\'est mon nom » garde un nom '
        'repete tel qu\'ecrit', (WidgetTester tester) async {
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        questionnaire: _qFamille(parent: false),
      );
      await tester.enterText(
        find.byKey(const Key('inscription-prenom')),
        'Karim',
      );
      await _taper(tester, find.byKey(const Key('inscription-genre-homme')));
      await tester.enterText(
        find.byKey(const Key('inscription-nom')),
        'Salah Salah',
      );
      await _repondreEnfant(tester, 0);
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      await _taper(tester, find.text('Oui, c\'est mon nom'));
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(dossier.profilsCrees.single.nom, 'Salah Salah');
    });

    testWidgets('INSCRIPTION-3 : entre « Suivre ma demande » et le depart, la '
        'fin reste telle quelle', (WidgetTester tester) async {
      final _SourceRetenue source = _SourceRetenue();
      await _monter(tester, source: source, questionnaire: _qMoi);
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(find.byKey(RecapitulatifEtape.cleFin), findsOneWidget);
      expect(source.rafraichissements, 0);

      final Finder suivre = find.byKey(const Key('inscription-suivre'));
      await tester.ensureVisible(suivre);
      await tester.pumpAndSettle();
      await tester.tap(suivre);
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(source.rafraichissements, 1);
      expect(find.text(t.inscription.erreurActualisation), findsNothing);
      expect(find.byKey(RecapitulatifEtape.cleFin), findsOneWidget);

      source.libere();
      await tester.pumpAndSettle();
      expect(find.text('ATTENTE'), findsOneWidget);
      expect(
        ProviderScope.containerOf(tester.element(find.text('ATTENTE')))
            .read(departDemandeProvider),
        isTrue,
      );
    });

    testWidgets('identite : l adulte n a que son nom a dire, l erreur se dit '
        'sous le champ', (WidgetTester tester) async {
      await _monter(tester, questionnaire: _qMoi);
      expect(find.byKey(const Key('inscription-prenom')), findsNothing);
      expect(
        find.text(t.onboarding.vous.ditMoi(prenom: 'Amina')),
        findsOneWidget,
      );
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(find.text(t.inscription.champRequis), findsOneWidget);
    });

    // NOM-PROPRE (INCIDENT-CANDIDATS, 14/11/2026) : un chiffre ne passe pas ;
    // la phrase dit d'ecrire en lettres, et rien ne part.
    testWidgets('identite : un nom en chiffres est refuse, en mots', (
      WidgetTester tester,
    ) async {
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        questionnaire: _qMoi,
      );
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah2');
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(find.text(t.inscription.nomEnLettresNom), findsOneWidget);
      expect(dossier.profilsCrees, isEmpty);
    });

    testWidgets('actualisation en echec : aucune impasse, aucun doublon', (
      WidgetTester tester,
    ) async {
      final _SourceCapricieuse source = _SourceCapricieuse();
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        source: source,
        questionnaire: _qMoi,
      );
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      await _taper(tester, find.byKey(const Key('inscription-suivre')));

      expect(find.text(t.inscription.erreurActualisation), findsOneWidget);
      expect(find.byKey(const Key('inscription-deconnexion')), findsNothing);

      source.echoue = false;
      await _taper(tester, find.byKey(const Key('inscription-suivre')));
      expect(dossier.profilsCrees, hasLength(1));
      expect(source.rafraichissements, 2);
      expect(find.text('ATTENTE'), findsOneWidget);
    });

    testWidgets('un echec de creation se dit, et ne fait pas avancer', (
      WidgetTester tester,
    ) async {
      final (FauxServiceDossier dossier, _) = await _monter(
        tester,
        questionnaire: _qMoi,
      );
      dossier.erreurAJeter = StateError('reseau');
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _donnerWhatsapp(tester);
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      expect(find.text(t.inscription.erreur), findsOneWidget);
      expect(find.byKey(RecapitulatifEtape.cleVous), findsOneWidget);
    });

    testWidgets('double soumission bloquee : un second appui pendant '
        'l-envoi ne cree pas de second profil', (WidgetTester tester) async {
      final _DossierLent dossier = _DossierLent();
      await _monter(tester, dossierFourni: dossier, questionnaire: _qMoi);
      await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
      await _donnerWhatsapp(tester);

      final Finder cta = find.byKey(const Key('inscription-envoyer'));
      await tester.ensureVisible(cta);
      await tester.pumpAndSettle();
      await tester.tap(cta);
      await tester.pump();
      expect(tester.widget<ActionPrincipale>(cta).onPress, isNull);
      await tester.tap(cta, warnIfMissed: false);
      await tester.pump();

      dossier.libere();
      await tester.pumpAndSettle();

      expect(dossier.profilsCrees, hasLength(1));
      expect(find.byKey(RecapitulatifEtape.cleFin), findsOneWidget);
    });

    testWidgets('« Se deconnecter » reste possible sur l ecran de la demande', (
      WidgetTester tester,
    ) async {
      final FauxServiceAuth auth = FauxServiceAuth();
      await _monter(tester, auth: auth, questionnaire: _qMoi);
      await _taper(tester, find.byKey(const Key('inscription-deconnexion')));
      expect(auth.deconnexions, 1);
    });

    testWidgets('la premiere etape n a pas de disque retour, la rangee reste '
        '(A-5.1)', (WidgetTester tester) async {
      await _monter(tester);
      expect(find.byType(DisqueRetour), findsNothing);
      expect(find.text('1 sur 4'), findsOneWidget);
      expect(find.byKey(const Key('inscription-deconnexion')), findsOneWidget);
    });
  });

  // WHATSAPP-FAMILLE (23/11/2026), captures R3 : l'ecran du titulaire avec
  // « Votre numero WhatsApp ». Jamais sans `CAPTURE_DIR`.
  group('Capture : WHATSAPP-FAMILLE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (String nom, AppLocale locale, double largeur, double hauteur)
        in <(String, AppLocale, double, double)>[
          ('onboarding_whatsapp_fr_390', AppLocale.fr, 390, 1100),
          ('onboarding_whatsapp_fr_1440', AppLocale.fr, 1440, 900),
          ('onboarding_whatsapp_ar_390', AppLocale.ar, 390, 1100),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        await _monter(tester, questionnaire: _qMoi);
        tester.view.physicalSize = Size(largeur, hauteur);
        await tester.pumpAndSettle();
        debugPrint('PNG ${await capturerVue(tester, nom)}');
        // Rempli : le pays propose d'apres l'appareil, le numero saisi.
        await tester.enterText(
          find.byKey(ChampWhatsapp.numeroKey),
          '612345678',
        );
        await tester.pumpAndSettle();
        debugPrint('PNG ${await capturerVue(tester, '${nom}_rempli')}');
      });
    }

    testWidgets('onboarding_whatsapp_erreur_fr_390', (
      WidgetTester tester,
    ) async {
      await _monter(tester, questionnaire: _qMoi);
      tester.view.physicalSize = const Size(390, 1100);
      await tester.enterText(
        find.byKey(const Key('inscription-nom')),
        'Diallo',
      );
      await _taper(tester, find.byKey(const Key('inscription-envoyer')));
      await tester.pumpAndSettle();
      debugPrint(
        'PNG ${await capturerVue(tester, 'onboarding_whatsapp_erreur_fr_390')}',
      );
    });
  });

  // V1-NOMS-DOUBLES (29/11/2026), captures R3 : le nom et le lien demandes pour
  // chaque enfant, puis la question posee quand un nom est ecrit deux fois.
  // Jamais sans `CAPTURE_DIR`.
  group('Capture : V1-NOMS-DOUBLES', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (String suffixe, double largeur, double hauteur)
        in <(String, double, double)>[
          ('390', 390, 2900),
          ('1280', 1280, 1500),
        ]) {
      testWidgets('noms_enfant_$suffixe', (WidgetTester tester) async {
        await _monter(tester, questionnaire: _qFamille(parent: false));
        tester.view.physicalSize = Size(largeur, hauteur);
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('inscription-prenom')),
          'Karim',
        );
        await tester.enterText(find.byKey(const Key('inscription-nom')), 'Bah');
        await tester.pumpAndSettle();
        // Aucune carte choisie d'avance.
        debugPrint(
          'PNG ${await capturerVue(tester, 'nom_lien_enfant_fr_$suffixe')}',
        );
        await _repondreEnfant(
          tester,
          0,
          autreNom: 'Diop',
          lien: t.nomsDoubles.lienOncleTante,
        );
        debugPrint(
          'PNG ${await capturerVue(tester, 'nom_lien_enfant_autre_nom_fr_$suffixe')}',
        );
      });

      testWidgets('question_nom_double_$suffixe', (WidgetTester tester) async {
        await _monter(tester, questionnaire: _qFamille(parent: false));
        tester.view.physicalSize = Size(largeur, hauteur);
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('inscription-prenom')),
          'Karim',
        );
        await _taper(tester, find.byKey(const Key('inscription-genre-homme')));
        await tester.enterText(
          find.byKey(const Key('inscription-nom')),
          'Bah Bah',
        );
        await _repondreEnfant(tester, 0);
        await _donnerWhatsapp(tester);
        await _taper(tester, find.byKey(const Key('inscription-envoyer')));
        debugPrint(
          'PNG ${await capturerVue(tester, 'question_nom_double_fr_$suffixe')}',
        );
      });
    }
  });
}
