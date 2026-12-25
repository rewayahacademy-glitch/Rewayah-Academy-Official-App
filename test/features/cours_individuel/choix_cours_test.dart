// « En classe » ou « Cours individuel » : le choix a l'inscription, puis sur
// « Choisir un creneau ». Aucun nombre n'est ecrit sans avoir ete lu ; la
// demande individuelle part avec les jours et l'heure, sans aucune place.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart'
    show serviceAuthProvider;
import 'package:rewayah_academy/core/calendrier/libelles_calendrier.dart'
    show moisEnMots;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/tarifs_publics.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart'
    show PhaseEleve;
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/format_cours.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart'
    show sourceSessionProvider;
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/page_parcours.dart';
import 'package:rewayah_academy/features/admin_eleves/libelles_eleves.dart'
    show choixAMontrer;
import 'package:rewayah_academy/features/attente_classe/libelles_attente.dart';
import 'package:rewayah_academy/features/cours_individuel/cartes_choix_cours.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/onboarding_donnees.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_page.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../parcours/faux_service_offres.dart';
import '../../support/attente_donnees.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

/// `tarifs_publics()`, avec l'offre individuelle quand [offre] est vrai.
class _Tarifs implements PortTarifsPublics {
  const _Tarifs({
    this.offre = true,
    this.ouvert = true,
    this.prix,
    this.attente,
  });

  /// Ce que la lecture attend avant de repondre ; nul : rien.
  final Future<void>? attente;

  final bool offre;

  /// Faux : le serveur montre l'offre mais ne recoit pas encore la demande.
  final bool ouvert;

  /// Le prix enfant et les seances lus a chaque fois ; nul : 79 \$ et 3.
  final (int, int) Function()? prix;

  @override
  Future<bool> coursIndividuelOuvert() async {
    await attente;
    return ouvert;
  }

  @override
  Future<Object?> lire() async => <String, Object?>{
    'courante': <String, Object?>{
      'devise': 'USD',
      'tarifEnfantMineur': 5500,
      'tarifAdulteMineur': 6500,
      'classes': <String, Object?>{'tailleEnfant': 5, 'tailleAdulte': 6},
    },
    if (offre)
      'individuel': <String, Object?>{
        'prixEnfantMineur': prix?.call().$1 ?? 7900,
        'prixAdulteMineur': 8500,
        'dureeMinutes': 45,
        'seancesParSemaine': prix?.call().$2 ?? 3,
      },
  };
}

class _Vitrine implements PortVitrine {
  int recherches = 0;

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    if (voeu != null) recherches++;
    return PageVitrine(
      sujet: SujetVitrine(
        prenom: 'Bilal',
        typePublic: 'enfant',
        fuseau: fuseau ?? 'Europe/Paris',
        modeVoeu: ModeVoeuVitrine.inconnu,
        voeu: const <CreneauVoeu>[],
        prerequis: const <PrerequisVitrine>[],
      ),
      cartes: const <CarteVitrine>[],
      suite: SuiteVitrine.autres,
    );
  }

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
  }) async => throw StateError('aucune place dans ce parcours');

  @override
  Future<void> renseignerGenre({
    required String eleveId,
    required String genre,
    required String cle,
  }) async {}
}

class _Formats implements PortFormatCours {
  _Formats([this.format = FormatCours.classe]);

  FormatCours format;
  final List<FormatCours> choisis = <FormatCours>[];
  final List<VoeuVitrine> demandes = <VoeuVitrine>[];
  final List<String> cles = <String>[];
  final List<OffreLue> lues = <OffreLue>[];
  RefusChoixVitrine? refus;
  Object? echec;
  DemandeIndividuelle? demande;
  PrixAccorde? accorde;
  Set<String> fermees = <String>{};
  bool aChoisi = true;
  String eleve = 'e1';

  /// Ce que la lecture attend avant de repondre ; nul : rien.
  Future<void> Function()? attente;

  @override
  Future<Map<String, FormatEleve>> lire() async {
    await attente?.call();
    return _lus();
  }

  Map<String, FormatEleve> _lus() => <String, FormatEleve>{
    eleve: (
      format: format,
      demande: demande,
      accorde: accorde,
      fermees: fermees,
      aChoisi: aChoisi,
    ),
  };

  @override
  Future<void> choisir({
    required String eleveId,
    required FormatCours format,
  }) async {
    choisis.add(format);
    this.format = format;
    aChoisi = true;
  }

  @override
  Future<ChoixVitrine> demander({
    required String eleveId,
    required String fuseau,
    required String cle,
    required VoeuVitrine voeu,
    required OffreLue lue,
  }) async {
    lues.add(lue);
    demandes.add(voeu);
    cles.add(cle);
    if (echec case final Object e) {
      // ignore: only_throw_errors, l'essai choisit l'echec.
      throw e;
    }
    if (refus case final RefusChoixVitrine r) return ChoixVitrine.refuse(r);
    return const ChoixVitrine.reussi();
  }
}

const QuestionnaireInscription _famille = QuestionnaireInscription(
  commence: true,
  apprendre: true,
  pourQui: PourQui.unEnfant,
  apprenants: <ApprenantQuestionnaire>[
    ApprenantQuestionnaire(
      prenom: 'Bilal',
      age: 8,
      genre: Genre.homme,
      niveau: NiveauDeclare.debutLettres,
      objectif: ObjectifOnboarding.lire,
    ),
  ],
);

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void _vue(WidgetTester tester, Size taille) {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<GoRouter> _questionnaire(
  WidgetTester tester, {
  String etape = 'format-0',
  QuestionnaireInscription reponses = _famille,
  Size taille = const Size(390, 1300),
  bool offre = true,
  TextDirection? direction,
  double echelle = 1,
}) async {
  _vue(tester, taille);
  ecrireMemoireAppareil(clefQuestionnaire, reponses.versTexte());
  late GoRouter routeur;
  await tester.pumpWidget(
    hoteRoutant(
      depart: '${Routes.commencer}?etape=$etape',
      direction: direction,
      echelle: echelle,
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(FausseSourceSession()),
        serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
        portTarifsPublicsProvider.overrideWithValue(_Tarifs(offre: offre)),
      ],
      routes: <RouteBase>[
        GoRoute(
          path: Routes.commencer,
          builder: (BuildContext c, GoRouterState e) {
            routeur = GoRouter.of(c);
            return QuestionnairePage(code: e.uri.queryParameters['etape']);
          },
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

String? _etape(GoRouter r) => r.state.uri.queryParameters['etape'];

Future<void> _creneaux(
  WidgetTester tester,
  _Formats formats, {
  _Vitrine? vitrine,
  Size taille = const Size(390, 1100),
  bool offre = true,
  _Tarifs? tarifs,
  bool attendre = true,
}) async {
  _vue(tester, taille);
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/c',
      surcharges: <Override>[
        portVitrineProvider.overrideWithValue(vitrine ?? _Vitrine()),
        portFormatCoursProvider.overrideWithValue(formats),
        portTarifsPublicsProvider.overrideWithValue(
          tarifs ?? _Tarifs(offre: offre),
        ),
        reglesAcademieProvider.overrideWith(
          (Ref _) => FauxServiceOffres().regles(),
        ),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        elevesDuFoyerProvider.overrideWith(
          (Ref _) async => const <EleveDuFoyer>[],
        ),
        photoPersonneProvider.overrideWith((Ref _, String _) async => null),
        sansPersonneConnectee(),
      ],
      routes: <RouteBase>[
        GoRoute(
          path: '/c',
          builder: (BuildContext c, GoRouterState _) => ChoisirClassePage(
            eleveId: 'e1',
            fuseau: 'Europe/Paris',
            prenom: 'Bilal',
            langue: 'francais',
            onQuitter: () => GoRouter.of(c).go('/accueil'),
          ),
        ),
        GoRoute(
          path: '/accueil',
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('accueil')),
        ),
      ],
    ),
  );
  if (attendre) await tester.pumpAndSettle();
}

Future<void> _joursEtHeure(WidgetTester tester) async {
  for (final int j in <int>[1, 3, 5]) {
    await _toucher(tester, find.byKey(ValueKey<String>('vitrine-jour-$j')));
  }
  await _toucher(tester, find.text(t.commun.continuer));
  await tester.enterText(
    find.descendant(
      of: find.byKey(ChampHeure.champKey),
      matching: find.byType(TextField),
    ),
    '18',
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    effacerMemoireAppareil(clefQuestionnaire);
    if (dossierCapture != null) masquerRubanDebug();
  });

  group('pas encore choisi (directeur, 24/12/2026)', () {
    final Finder classe = find.byKey(CarteEnClasse.cleCarte);
    final Finder individuel = find.byKey(CarteSurDemande.cleCarte);
    PageParcours page(WidgetTester tester) =>
        tester.widget<PageParcours>(find.byType(PageParcours));
    bool retenue(WidgetTester tester, Finder carte) =>
        tester.widget<AppCard>(carte).selectionnee;

    for (final double largeur in <double>[390, 1280]) {
      testWidgets('${largeur.toInt()} : les deux cours, la classe en premier, '
          'rien de retenu ; on choisit avant de continuer', (
        WidgetTester tester,
      ) async {
        final _Formats f = _Formats()..aChoisi = false;
        await _creneaux(tester, f, taille: Size(largeur, 1100));
        expect(tester.takeException(), isNull);
        expect(classe, findsOneWidget);
        expect(individuel, findsOneWidget);
        expect(retenue(tester, classe), isFalse);
        expect(retenue(tester, individuel), isFalse);
        expect(page(tester).onAction, isNull);
        final Offset a = tester.getTopLeft(classe);
        final Offset b = tester.getTopLeft(individuel);
        expect(largeur < 600 ? a.dy < b.dy : a.dx < b.dx, isTrue);
        if (dossierCapture != null) {
          await capturerVue(tester, 'pas-encore-choisi-${largeur.toInt()}');
        }

        await _toucher(tester, classe);
        expect(retenue(tester, classe), isTrue);
        // Toucher n'ecrit rien : « Continuer » le fait.
        expect(f.choisis, isEmpty);
        await _toucher(tester, find.text(t.commun.continuer));
        expect(f.choisis, <FormatCours>[FormatCours.classe]);
        expect(
          find.byKey(const ValueKey<String>('vitrine-jour-1')),
          findsOneWidget,
        );
      });
    }

    testWidgets('l offre lue en dernier : la page attend, la question vient '
        'avant les jours', (WidgetTester tester) async {
      final Completer<void> lue = Completer<void>();
      await _creneaux(
        tester,
        _Formats()..aChoisi = false,
        tarifs: _Tarifs(attente: lue.future),
        attendre: false,
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Ni les jours ni la question : aucun appui a perdre.
      expect(
        find.byKey(const ValueKey<String>('vitrine-jour-1')),
        findsNothing,
      );
      expect(classe, findsNothing);
      lue.complete();
      await tester.pumpAndSettle();
      expect(classe, findsOneWidget);
      expect(individuel, findsOneWidget);
    });

    testWidgets('le cours individuel : ce qu il faut savoir, puis la demande', (
      WidgetTester tester,
    ) async {
      final _Formats f = _Formats()..aChoisi = false;
      await _creneaux(tester, f);
      await _toucher(tester, individuel);
      await _toucher(tester, find.text(t.commun.continuer));
      expect(find.byType(FaitsCoursIndividuel), findsOneWidget);
      expect(f.choisis, isEmpty);
      await _toucher(tester, find.text(t.choixCours.demander));
      expect(f.choisis, <FormatCours>[FormatCours.individuel]);
      expect(
        find.byKey(const ValueKey<String>('vitrine-jour-1')),
        findsOneWidget,
      );
    });

    testWidgets('deja choisi, ou cours individuel pas ouvert : les jours tout '
        'de suite', (WidgetTester tester) async {
      await _creneaux(tester, _Formats());
      expect(individuel, findsNothing);
      expect(
        find.byKey(const ValueKey<String>('vitrine-jour-1')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await _creneaux(tester, _Formats()..aChoisi = false, offre: false);
      expect(individuel, findsNothing);
      expect(
        find.byKey(const ValueKey<String>('vitrine-jour-1')),
        findsOneWidget,
      );
    });

    test('un serveur qui ne le dit pas : rien ne change', () {
      bool lu(Map<String, Object?> l) => formatsDepuisJson(<Object?>[
        <String, Object?>{'eleve_id': 'e1', ...l},
      ])['e1']!.aChoisi;
      expect(lu(<String, Object?>{}), isTrue);
      expect(lu(<String, Object?>{'a_choisi': false}), isFalse);
      expect(ChoixCours.depuisSql('place'), isNull);
      expect(ChoixCours.depuisSql(null), isNull);
    });

    test('l inscription envoie « classe » quand elle est choisie, rien quand '
        'la question n a pas ete posee', () {
      Map<String, Object?> envoi(ApprenantQuestionnaire a) => a.versServeur(
        langue: 'francais',
        langueSecours: null,
        langueAutre: '',
      );
      final ApprenantQuestionnaire a = _famille.apprenants.single;
      expect(envoi(a).containsKey('format'), isFalse);
      expect(envoi(a.copier(formatChoisi: true))['format'], 'classe');
      expect(
        envoi(a.copier(format: FormatCours.individuel))['format'],
        'individuel',
      );
    });

    test('la phrase de la direction : tue en classe et apres un depart', () {
      expect(
        choixAMontrer(ChoixCours.aucun, PhaseEleve.accepteSansClasse),
        t.choixCours.direction.aucun,
      );
      expect(choixAMontrer(ChoixCours.classe, PhaseEleve.enClasse), isNull);
      expect(choixAMontrer(ChoixCours.classe, PhaseEleve.parti), isNull);
      expect(choixAMontrer(null, PhaseEleve.accepteSansClasse), isNull);
    });
  });

  group('ce que le serveur rend', () {
    test('l offre individuelle : lue en entier, ou pas du tout', () async {
      final Object? lu = await const _Tarifs().lire();
      final OffreIndividuelle o = offreIndividuelleDepuisTarifs(lu)!;
      expect(o.prix.enfant.mineur, 7900);
      expect(o.prix.adulte.mineur, 8500);
      expect((o.dureeMinutes, o.seancesParSemaine), (45, 3));
      expect(taillesDepuisTarifs(lu), (enfant: 5, adulte: 6));
      expect(
        offreIndividuelleDepuisTarifs(await const _Tarifs(offre: false).lire()),
        isNull,
      );
      expect(offreIndividuelleDepuisTarifs('autre chose'), isNull);
      expect(taillesDepuisTarifs(const <String, Object?>{}), isNull);
    });

    test('le choix de chaque eleve ; une valeur inconnue est la classe', () {
      final Map<String, FormatEleve> f = formatsDepuisJson(<Object?>[
        <String, Object?>{
          'eleve_id': 'e1',
          'format': 'individuel',
          'demande': <String, Object?>{
            'id': 'd1',
            'duree_minutes': 45,
            'seances_semaine': 3,
            'prix_mineur': 7900,
          },
          'demandes_fermees': <Object?>['d0', 3],
        },
        <String, Object?>{'eleve_id': 'e2', 'format': 'autre', 'demande': null},
        'illisible',
      ]);
      expect(f['e1']!.format, FormatCours.individuel);
      expect(f['e1']!.demande!.prixMineur, 7900);
      expect(f['e1']!.fermees, <String>{'d0'});
      expect(f['e2']!.format, FormatCours.classe);
      expect(f['e2']!.demande, isNull);
      expect(f['e2']!.accorde, isNull);
      expect(f['e2']!.fermees, isEmpty);
      expect(f, hasLength(2));
    });
  });

  group('a l inscription', () {
    test('une etape par eleve, en tete de « Vos cours » ; la classe est deja '
        'retenue', () {
      final List<String> codes = <String>[
        for (final EtapeQuestionnaire e in _famille.etapes) e.code,
      ];
      expect(codes.indexOf('format-0'), codes.indexOf('depart') + 1);
      expect(codes.indexOf('langue'), codes.indexOf('format-0') + 1);
      expect(
        _famille.repondue(const EtapeQuestionnaire(SorteEtape.format)),
        isTrue,
      );
      expect(
        _famille.apprenantsPourServeur().single.containsKey('format'),
        isFalse,
      );
    });

    testWidgets('« Continuer » suffit pour la classe', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _questionnaire(tester);
      expect(find.byKey(CarteEnClasse.cleCarte), findsOneWidget);
      expect(find.text(t.vitrine.elevesAuPlus(n: 5)), findsOneWidget);
      expect(find.text(t.choixCours.individuel), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      if (dossierCapture != null) {
        await capturerVue(tester, 'choix-01-telephone');
      }
      await _toucher(tester, find.byKey(const Key('questionnaire-continuer')));
      expect(_etape(r), 'langue');
    });

    testWidgets('demander un cours individuel : sa page, puis la reponse part '
        'avec l eleve ; « Rester en classe » la retire', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _questionnaire(tester);
      await _toucher(tester, find.byKey(CarteSurDemande.cleLien));
      expect(find.byKey(FaitsCoursIndividuel.cleCarte), findsOneWidget);
      expect(
        find.text(t.choixCours.seances(n: 3, minutes: 45)),
        findsOneWidget,
      );
      expect(find.text(t.choixCours.chercheDetail), findsOneWidget);
      if (dossierCapture != null) {
        await capturerVue(tester, 'choix-02-individuel');
      }
      await _toucher(tester, find.byKey(const Key('questionnaire-continuer')));
      expect(_etape(r), 'langue');
      QuestionnaireInscription lu() => QuestionnaireInscription.depuisTexte(
        lireMemoireAppareil(clefQuestionnaire),
      );
      expect(lu().apprenants.single.format, FormatCours.individuel);
      expect(lu().apprenantsPourServeur().single['format'], 'individuel');
      // Revenir montre la reponse donnee.
      r.go('${Routes.commencer}?etape=format-0');
      await tester.pumpAndSettle();
      expect(find.byKey(FaitsCoursIndividuel.cleCarte), findsOneWidget);
      await _toucher(
        tester,
        find.byKey(const Key('questionnaire-rester-en-classe')),
      );
      expect(find.byKey(CarteEnClasse.cleCarte), findsOneWidget);
      expect(lu().apprenants.single.format, FormatCours.classe);
    });

    testWidgets('deux eleves : le cours individuel demande pour le premier ne '
        'se choisit jamais pour le second', (WidgetTester tester) async {
      ApprenantQuestionnaire eleve(String prenom, Genre genre) =>
          ApprenantQuestionnaire(
            prenom: prenom,
            age: 8,
            genre: genre,
            niveau: NiveauDeclare.debutLettres,
            objectif: ObjectifOnboarding.lire,
          );
      final QuestionnaireInscription deux = QuestionnaireInscription(
        commence: true,
        apprendre: true,
        pourQui: PourQui.plusieurs,
        apprenants: <ApprenantQuestionnaire>[
          eleve('Bilal', Genre.homme),
          eleve('Aya', Genre.femme),
        ],
      );
      final GoRouter r = await _questionnaire(tester, reponses: deux);
      expect(_etape(r), 'format-0');
      await _toucher(tester, find.byKey(CarteSurDemande.cleLien));
      expect(find.byKey(FaitsCoursIndividuel.cleCarte), findsOneWidget);
      await _toucher(tester, find.byKey(const Key('questionnaire-continuer')));
      expect(_etape(r), 'format-1');
      // Le second commence par « En classe », et « Continuer » la garde.
      expect(find.byKey(CarteEnClasse.cleCarte), findsOneWidget);
      expect(find.byKey(FaitsCoursIndividuel.cleCarte), findsNothing);
      await _toucher(tester, find.byKey(const Key('questionnaire-continuer')));
      expect(
        QuestionnaireInscription.depuisTexte(
          lireMemoireAppareil(clefQuestionnaire),
        ).apprenants.map((ApprenantQuestionnaire x) => x.format),
        <FormatCours>[FormatCours.individuel, FormatCours.classe],
      );
    });

    testWidgets('l offre pas lue : la classe seule, aucun nombre invente', (
      WidgetTester tester,
    ) async {
      await _questionnaire(tester, offre: false);
      expect(find.byKey(CarteEnClasse.cleCarte), findsOneWidget);
      expect(find.byKey(CarteSurDemande.cleLien), findsNothing);
      expect(find.text(t.choixCours.individuel), findsNothing);
    });

    // « Où en est Bilal » se demandait « ou se trouve Bilal » en anglais et en
    // arabe (pilote, 24/12/2026).
    for (final (AppLocale langue, String question)
        in const <(AppLocale, String)>[
          (AppLocale.fr, 'aujourd'),
          (AppLocale.en, 'What level is'),
          (AppLocale.ar, 'ما مستوى'),
        ]) {
      testWidgets('la question du niveau, ${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _questionnaire(
          tester,
          etape: 'niveau-0',
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
        );
        expect(tester.takeException(), isNull);
        expect(find.textContaining(question), findsOneWidget);
        if (dossierCapture != null) {
          await capturerVue(tester, 'niveau-${langue.languageCode}-390');
        }
      });
    }

    for (final (String nom, AppLocale langue, Size taille, double echelle)
        in <(String, AppLocale, Size, double)>[
          ('1440', AppLocale.fr, const Size(1440, 1000), 1),
          ('320-x2', AppLocale.fr, const Size(320, 2600), 2),
          ('arabe', AppLocale.ar, const Size(390, 1300), 1),
          ('anglais', AppLocale.en, const Size(390, 1300), 1),
        ]) {
      testWidgets('les deux pages, $nom : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _questionnaire(
          tester,
          taille: taille,
          echelle: echelle,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
        );
        expect(tester.takeException(), isNull);
        if (dossierCapture != null) await capturerVue(tester, 'choix-$nom');
        await _toucher(tester, find.byKey(CarteSurDemande.cleLien));
        expect(tester.takeException(), isNull);
        if (dossierCapture != null) {
          await capturerVue(tester, 'choix-$nom-individuel');
        }
      });
    }
  });

  group('sur « Choisir un creneau »', () {
    testWidgets(
      'la classe par defaut ; « Demander un cours individuel » change '
      'le parcours, sans aucune recherche de place',
      (WidgetTester tester) async {
        final _Formats f = _Formats();
        final _Vitrine v = _Vitrine();
        await _creneaux(tester, f, vitrine: v);
        expect(find.text(t.choixCours.enClasse), findsOneWidget);
        expect(find.text(t.vitrine.jours1), findsOneWidget);
        if (dossierCapture != null) await capturerVue(tester, 'creneaux-01');
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('vitrine-format-changer')),
        );
        expect(find.byKey(FaitsCoursIndividuel.cleCarte), findsOneWidget);
        await _toucher(tester, find.text(t.choixCours.demander));
        expect(f.choisis, <FormatCours>[FormatCours.individuel]);
        expect(find.text(t.choixCours.vosJoursQuestion(n: 3)), findsOneWidget);
        if (dossierCapture != null) await capturerVue(tester, 'creneaux-02');
        await _joursEtHeure(tester);
        expect(find.text(t.vitrine.chercher), findsNothing);
        await _toucher(tester, find.text(t.commun.continuer));
        expect(find.text(t.vitrine.verifierQuestion), findsOneWidget);
        expect(find.text(t.choixCours.recapIndividuel), findsOneWidget);
        expect(find.text(t.choixCours.chercheDetail), findsOneWidget);
        if (dossierCapture != null) await capturerVue(tester, 'creneaux-03');
        await _toucher(tester, find.text(t.vitrine.envoyer));
        expect(v.recherches, 0);
        expect(f.demandes.single.creneaux, hasLength(3));
        expect(f.demandes.single.creneaux.first.heure, 18);
        expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
        expect(find.text(t.choixCours.suiteCree), findsOneWidget);
        expect(find.text(t.vitrine.suite.confirmee), findsNothing);
        if (dossierCapture != null) await capturerVue(tester, 'creneaux-04');
      },
    );

    // Pilote, 24/12/2026 : une famille qui a un prix special lit le sien.
    testWidgets(
      'un prix special : la famille lit le prix qu elle paiera, '
      'jusqu a quand, puis le prix public ; sur le choix et avant d envoyer',
      (WidgetTester tester) async {
        final _Formats f = _Formats()
          ..accorde = PrixAccorde.depuisJson(const <String, Object?>{
            'classe_mineur': 500,
            'individuel_mineur': 500,
            'devise': 'USD',
            'offert': false,
            'dernier_mois': '2027-02-01',
          });
        await _creneaux(tester, f);
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('vitrine-format-changer')),
        );
        final String sien = t.choixCours.prixMois(
          prix: formaterMontant(const Montant(500, 'USD')),
        );
        final String plein = formaterMontant(const Montant(7900, 'USD'));
        final String ensuite = t.choixCours.prixAccordePuis(
          mois: 'février 2027',
          prix: plein,
        );
        expect(find.text(sien), findsOneWidget);
        expect(find.text(ensuite), findsOneWidget);
        expect(find.text(t.choixCours.prixMois(prix: plein)), findsNothing);
        if (dossierCapture != null) await capturerVue(tester, 'prix-special');
        await _toucher(tester, find.text(t.choixCours.demander));
        await _joursEtHeure(tester);
        await _toucher(tester, find.text(t.commun.continuer));
        expect(find.textContaining(sien), findsOneWidget);
        expect(find.textContaining(ensuite), findsOneWidget);
      },
    );

    test('acces offert, prix egal au prix public, reponse illisible', () {
      const Montant plein = Montant(7900, 'USD');
      PrixAccorde lu(int individuel, {bool offert = false}) =>
          PrixAccorde.depuisJson(<String, Object?>{
            'classe_mineur': 0,
            'individuel_mineur': individuel,
            'devise': 'USD',
            'offert': offert,
            'dernier_mois': '2027-02-01',
          })!;
      expect(
        phrasesPrix(
          plein,
          accorde: lu(0, offert: true),
          format: FormatCours.individuel,
        ).ensuite,
        t.choixCours.prixOffertPuis(
          mois: 'février 2027',
          prix: formaterMontant(plein),
        ),
      );
      expect(
        phrasesPrix(
          plein,
          accorde: lu(7900),
          format: FormatCours.individuel,
        ).ensuite,
        isNull,
      );
      expect(PrixAccorde.depuisJson(null), isNull);
      expect(
        PrixAccorde.depuisJson(const <String, Object?>{'classe_mineur': '5'}),
        isNull,
      );
    });

    testWidgets('le choix de l inscription ouvre le parcours individuel ; '
        '« Rester en classe » rend les places', (WidgetTester tester) async {
      final _Formats f = _Formats(FormatCours.individuel);
      await _creneaux(tester, f);
      expect(find.text(t.choixCours.vosJoursQuestion(n: 3)), findsOneWidget);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('vitrine-format-changer')),
      );
      expect(find.byKey(CarteEnClasse.cleCarte), findsOneWidget);
      await _toucher(tester, find.text(t.choixCours.rester));
      expect(f.choisis, <FormatCours>[FormatCours.classe]);
      expect(find.text(t.vitrine.jours1), findsOneWidget);
      await _joursEtHeure(tester);
      expect(find.text(t.vitrine.chercher), findsOneWidget);
    });

    testWidgets(
      'l envoi echoue : la phrase, et le second essai a la meme cle',
      (WidgetTester tester) async {
        final _Formats f = _Formats(FormatCours.individuel)
          ..echec = StateError('coupure');
        await _creneaux(tester, f);
        await _joursEtHeure(tester);
        await _toucher(tester, find.text(t.commun.continuer));
        await _toucher(tester, find.text(t.vitrine.envoyer));
        expect(find.text(t.vitrine.erreurEnvoi), findsOneWidget);
        f.echec = null;
        await _toucher(tester, find.text(t.vitrine.envoyer));
        expect(f.cles, hasLength(2));
        expect(f.cles.first, f.cles.last);
        expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
      },
    );

    testWidgets('le serveur ne recoit pas encore la demande : la classe seule, '
        'meme si l offre est deja publiee', (WidgetTester tester) async {
      await _creneaux(
        tester,
        _Formats(FormatCours.individuel),
        tarifs: const _Tarifs(ouvert: false),
      );
      expect(find.text(t.vitrine.jours1), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('vitrine-format')),
        findsNothing,
      );
    });

    testWidgets('le prix change entre la lecture et l envoi : le nouveau se '
        'lit, la famille confirme', (WidgetTester tester) async {
      int prix = 7900;
      final _Formats f = _Formats(FormatCours.individuel)
        ..refus = RefusChoixVitrine.offreChangee;
      await _creneaux(tester, f, tarifs: _Tarifs(prix: () => (prix, 3)));
      await _joursEtHeure(tester);
      await _toucher(tester, find.text(t.commun.continuer));
      prix = 8900;
      await _toucher(tester, find.text(t.vitrine.envoyer));
      expect(f.lues.single.prixMineur, 7900);
      expect(f.lues.single.dureeMinutes, 45);
      // Aucun prix accorde : lu, et dit au serveur.
      expect(f.lues.single.accorde, (mineur: null, fin: null));
      expect(
        find.text(
          t.choixCours.prixChange(
            prix: formaterMontant(const Montant(8900, 'USD')),
          ),
        ),
        findsOneWidget,
      );
      // Toujours sur « Verifier » : rien n'est parti.
      expect(find.text(t.vitrine.verifierQuestion), findsOneWidget);
      f.refus = null;
      await _toucher(tester, find.text(t.vitrine.envoyer));
      expect(f.lues.last.prixMineur, 8900);
      expect(f.cles.first, isNot(f.cles.last));
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
    });

    PrixAccorde accord(int individuel, {int fin = 3}) => PrixAccorde(
      classe: const Montant(4000, 'USD'),
      individuel: Montant(individuel, 'USD'),
      offert: false,
      dernierMois: DateTime(2027, fin),
    );
    testWidgets(
      'un prix accorde raccourci au meme prix : la date de fin se dit',
      (WidgetTester tester) async {
        final _Formats f = _Formats(FormatCours.individuel)
          ..accorde = accord(6000)
          ..refus = RefusChoixVitrine.offreChangee;
        await _creneaux(tester, f);
        await _joursEtHeure(tester);
        await _toucher(tester, find.text(t.commun.continuer));
        f.accorde = accord(6000, fin: 1);
        await _toucher(tester, find.text(t.vitrine.envoyer));
        expect(
          find.text(
            t.choixCours.accordRaccourci(mois: moisEnMots(DateTime(2027))),
          ),
          findsOneWidget,
        );
        expect(find.text(t.choixCours.offreChangee), findsNothing);
        if (dossierCapture != null) {
          await capturerVue(tester, 'accord-raccourci-390');
        }
        f.refus = null;
        await _toucher(tester, find.text(t.vitrine.envoyer));
        expect(f.lues.last.accorde, (mineur: 6000, fin: DateTime(2027)));
      },
    );

    for (final (String cas, PrixAccorde? avant, PrixAccorde? apres)
        in <(String, PrixAccorde?, PrixAccorde?)>[
          ('apparait', null, accord(6000)),
          ('change', accord(6000), accord(7000)),
          ('prend fin', accord(6000), null),
        ]) {
      testWidgets('un prix accorde $cas : relisez, jamais « le prix a change » '
          'sur le prix public', (WidgetTester tester) async {
        final _Formats f = _Formats(FormatCours.individuel)
          ..accorde = avant
          ..refus = RefusChoixVitrine.offreChangee;
        await _creneaux(tester, f);
        await _joursEtHeure(tester);
        await _toucher(tester, find.text(t.commun.continuer));
        // L'accord revient apres l'offre : l'ecran l'attend.
        f
          ..accorde = apres
          ..attente = () =>
              Future<void>.delayed(const Duration(milliseconds: 300));
        await _toucher(tester, find.text(t.vitrine.envoyer));
        if (dossierCapture != null && apres != null && avant != null) {
          await capturerVue(tester, 'accord-relire-390');
        }
        expect(f.lues.single.accorde, (
          mineur: avant?.individuel.mineur,
          fin: avant?.dernierMois,
        ));
        expect(find.text(t.choixCours.offreChangee), findsOneWidget);
        expect(
          find.text(
            t.choixCours.prixChange(
              prix: formaterMontant(const Montant(7900, 'USD')),
            ),
          ),
          findsNothing,
        );
        f
          ..attente = null
          ..refus = null;
        await _toucher(tester, find.text(t.vitrine.envoyer));
        expect(f.lues.last.accorde, (
          mineur: apres?.individuel.mineur,
          fin: apres?.dernierMois,
        ));
      });
    }

    testWidgets('le nombre de seances change : retour aux jours, avec la '
        'phrase', (WidgetTester tester) async {
      int seances = 3;
      final _Formats f = _Formats(FormatCours.individuel)
        ..refus = RefusChoixVitrine.offreChangee;
      await _creneaux(tester, f, tarifs: _Tarifs(prix: () => (7900, seances)));
      await _joursEtHeure(tester);
      await _toucher(tester, find.text(t.commun.continuer));
      seances = 2;
      await _toucher(tester, find.text(t.vitrine.envoyer));
      expect(find.text(t.choixCours.vosJoursQuestion(n: 2)), findsOneWidget);
      expect(find.text(t.choixCours.offreChangee), findsOneWidget);
    });

    testWidgets('l offre pas lue : le parcours de toujours, sans rappel', (
      WidgetTester tester,
    ) async {
      await _creneaux(tester, _Formats(FormatCours.individuel), offre: false);
      expect(find.text(t.vitrine.jours1), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('vitrine-format')),
        findsNothing,
      );
    });
  });

  group('le suivi de la demande', () {
    test('un cours individuel cherche un enseignant : jamais une classe qui se '
        'forme, jamais un delai', () {
      final SuiviAttente classe = suiviDeTest();
      final SuiviAttente s = classe.enIndividuel();
      expect(classe.individuel, isFalse);
      expect(s.demandeId, classe.demandeId);
      final String dit = <String?>[
        for (final EtapeAttente e in s.etapes) ...<String?>[
          nomEtape(e.numero, individuel: s.individuel),
          phraseEtape(s, e),
        ],
        ...phrasesDelai(s),
      ].join(' ');
      expect(dit, contains(t.choixCours.suivi.recherche));
      expect(dit.toLowerCase(), isNot(contains('classe')));
      // Le meme suivi, dans l'espace de l'enfant, reste individuel.
      expect(s.pourEspace(espaceEnfant: true).individuel, isTrue);
    });

    test('seule la demande individuelle change de mots', () async {
      final SuiviAttente un = suiviDeTest();
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portSuiviAttenteProvider.overrideWithValue(
            PortSuiviAttenteFaux(<SuiviAttente>[un]),
          ),
          portFormatCoursProvider.overrideWithValue(
            _Formats(FormatCours.individuel)
              ..demande = DemandeIndividuelle(
                id: un.demandeId,
                dureeMinutes: 45,
                seancesSemaine: 3,
                prixMineur: 7900,
              )
              ..eleve = un.eleveId,
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(suivisAttenteProvider, (_, _) {});
      expect(
        (await c.read(suivisAttenteProvider.future)).single.individuel,
        isTrue,
      );
    });

    test(
      'fermee avant qu un enseignant soit trouve : elle garde ses mots',
      () async {
        final SuiviAttente un = suiviDeTest();
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            portSuiviAttenteProvider.overrideWithValue(
              PortSuiviAttenteFaux(<SuiviAttente>[un]),
            ),
            portFormatCoursProvider.overrideWithValue(
              _Formats()
                ..fermees = <String>{un.demandeId}
                ..eleve = un.eleveId,
            ),
          ],
        );
        addTearDown(c.dispose);
        c.listen(suivisAttenteProvider, (_, _) {});
        expect(
          (await c.read(suivisAttenteProvider.future)).single.individuel,
          isTrue,
        );
      },
    );
  });

  test('un prenom arabe reste a sa place dans une phrase francaise', () {
    expect(
      t.choixCours.seul(prenom: isolerSens('بلال')),
      contains('\u2068بلال\u2069'),
    );
  });
}
