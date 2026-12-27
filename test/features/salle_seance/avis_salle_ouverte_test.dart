// « La salle est ouverte », sur toutes les pages (pilote, 25/12/2026).
//
// CAPTURE_DIR=... : l'avis de chaque role, a 360, 390 et 1280 de large.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/eleves_a_savoir.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/cours_du_moment.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/billet_salle.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_horloge/horloge_vivante.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart'
    show classeDeLEleveProvider;
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show maintenantJourneeProvider;
import 'package:rewayah_academy/features/journee/ses_eleves.dart'
    show prenomsEnPhrase;
import 'package:rewayah_academy/features/notifications/halo_salle.dart';
import 'package:rewayah_academy/features/salle_seance/avis_salle_ouverte.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../fixtures/tuteur/faux_classes_foyer.dart';
import '../../fixtures/tuteur/faux_seances_famille.dart';
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';

final DateTime _debut = DateTime.utc(2026, 11, 11, 18);
const String _moi = 'p-student';

ProfilEleveFoyer _enfant(String id, String prenom) => ProfilEleveFoyer(
  eleveId: id,
  prenom: prenom,
  nature: NatureProfilEleve.membreDuFoyer,
  mode: InterfaceMode.standard,
  camera: CameraPolicy.allowed,
);

Seance _seance({StatutSeance statut = StatutSeance.planifiee}) => Seance(
  id: 's1',
  debut: _debut,
  fin: _debut.add(const Duration(hours: 1)),
  statut: statut,
  eleveId: _moi,
  elevePrenom: 'Adam',
  eleveIdentifiant: 'RA-DEMO-001',
  enseignantId: 't1',
  enseignantPrenom: 'Idris',
  enseignantIdentifiant: 'RA-DEMO-002',
  groupeId: 'g1',
);

class _MoiEnSalle implements LectureElevesASavoir {
  bool enSalle = false;

  @override
  Future<bool> jeSuisEnSalle(String seanceId) async => enSalle;

  @override
  Future<ElevesASavoir> lire(String seanceId) => throw UnimplementedError();
}

/// L'application reduite a une page de lecture, un paiement et la salle.
class _Banc {
  _Banc(this.avant);

  /// Le temps qui reste avant le debut.
  Duration avant;
  final FauxServicePresence presence = FauxServicePresence(
    lignes: <PresenceParticipant>[],
  );
  final _MoiEnSalle moi = _MoiEnSalle();
  Object? panne;
  AccesBeneficiaire? acces;

  /// De combien le telephone avance sur le serveur.
  Duration ecart = Duration.zero;

  /// Un lecteur d'ecran est ouvert.
  bool lecteur = false;

  /// Les seances de l'eleve.
  List<Seance> seances = <Seance>[_seance()];

  /// La prochaine seance connue est annulee ; la Classe en ouvre une autre.
  DateTime? annulee;
  List<ProfilEleveFoyer> enfants = <ProfilEleveFoyer>[_enfant('e1', 'Adam')];
  BilletSalle? billet;
  late GoRouter routeur;
  late ProviderContainer conteneur;

  DateTime get heure => _debut.subtract(avant).add(ecart);

  Future<void> monter(
    WidgetTester tester,
    AppRole role, {
    Size taille = const Size(390, 844),
    TextDirection sens = TextDirection.ltr,
  }) async {
    tester.view.physicalSize = taille;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget page(String nom) => Scaffold(
      appBar: AppBar(title: Text(nom)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(padding: EdgeInsets.all(16), child: Text('page')),
          // Le rond du Compte, tel que la coquille le recoit.
          if (sautSansCapture != false)
            HaloVivant(
              source: switch (role) {
                AppRole.student => SourceSalle.eleve,
                AppRole.teacher => SourceSalle.journee,
                AppRole.guardian => SourceSalle.foyer,
                _ => null,
              },
              notifications: null,
              construire: (BuildContext c, EtatHaloCompte? halo) => TextButton(
                key: _rond,
                onPressed: halo?.agir == null ? null : () => halo!.agir!(c),
                child: Text(halo == null ? 'rond' : 'rond : ${halo.titre}'),
              ),
            ),
        ],
      ),
    );
    routeur = GoRouter(
      initialLocation: '/lecture',
      routes: <RouteBase>[
        for (final String c in <String>[
          '/lecture',
          Routes.tuteurFoyerRecharge,
          Routes.tuteurAccueil,
        ])
          GoRoute(path: c, builder: (BuildContext _, _) => page(c)),
        GoRoute(
          path: Routes.salle,
          builder: (BuildContext _, GoRouterState e) {
            billet = e.extra as BilletSalle?;
            return page('salle');
          },
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(sessionActive(role)),
          ),
          serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
          serviceEnseignantProvider.overrideWithValue(FauxServiceEnseignant()),
          serviceVideoProvider.overrideWithValue(FauxServiceVideo()),
          moteurSalleProvider.overrideWithValue(FauxMoteurSalle()),
          horlogeAppareilProvider.overrideWithValue(() => heure),
          maintenantJourneeProvider.overrideWithValue(() => heure),
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: _debut, appareil: _debut.add(ecart)),
          ),
          servicePresenceProvider.overrideWithValue(presence),
          lectureElevesASavoirProvider.overrideWithValue(moi),
          accesAppelantProvider.overrideWith(
            (Ref _) => AsyncData<AccesBeneficiaire?>(acces),
          ),
          seancesProvider.overrideWith((Ref _) async {
            final Object? e = panne;
            // ignore: only_throw_errors
            if (e != null) throw e;
            return seances;
          }),
          coursDuMomentProvider.overrideWith(
            (Ref _) async => const <Map<String, dynamic>>[],
          ),
          seancesEnseignantProvider.overrideWith(
            (Ref _) async => <SeanceEnseignant>[
              seanceDeTest(debut: _debut, groupeId: 'g1'),
            ],
          ),
          depassementClasseProvider.overrideWith(
            (Ref _, _) => const Duration(minutes: 10),
          ),
          profilsElevesFoyerProvider.overrideWith((Ref _) async => enfants),
          horlogeClasseVivanteProvider.overrideWith(
            (Ref _, _) => Stream<SessionClockVM?>.value(
              SessionClockVM.depuisFenetre(
                fenetre: FenetreSeance(
                  debutUtc: _debut,
                  finPrevueUtc: _debut.add(const Duration(minutes: 45)),
                  fenetreAcces: const Duration(minutes: 20),
                  graceApresFin: const Duration(minutes: 15),
                ),
                maintenantServeurUtc: heure.subtract(ecart),
                horlogeUtilisateur: const HorlogeAffichee(
                  fuseauIana: 'UTC',
                  libelleVille: 'UTC',
                  heureLocaleRendue: '18:00',
                  dateLocaleRendue: 'Mercredi 11 novembre',
                ),
              ),
            ),
          ),
          for (final String e in <String>['e1', 'e2', 'p-guardian']) ...[
            prochaineSeanceProvider(e).overrideWith(
              (Ref _) async => seanceFictive(
                seanceId: 's-$e',
                eleveId: e,
                debutUtc: annulee ?? _debut,
                statut: annulee == null ? null : StatutSeance.annulee,
              ),
            ),
            classeDeLEleveProvider(e).overrideWith(
              (Ref _) async => annulee == null
                  ? null
                  : ClasseFoyer(eleveId: e, classe: classeFictive()),
            ),
            accesEleveProvider(e)
                .overrideWith((Ref _) => AsyncData<AccesBeneficiaire?>(acces)),
          ],
        ],
        child: TranslationProvider(
          child: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              conteneur = ProviderScope.containerOf(ref.context);
              ref.watch(sessionProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                routerConfig: routeur,
                builder: (BuildContext _, Widget? app) => Directionality(
                  textDirection: sens,
                  child: Overlay.wrap(
                    child: Builder(
                      builder: (BuildContext c) => ColoredBox(
                        color: Theme.of(c).scaffoldBackgroundColor,
                        child: MediaQuery(
                          data: MediaQuery.of(c)
                              .copyWith(accessibleNavigation: lecteur),
                          child: CoucheAvis(
                            avis: <Widget>[AvisSalleOuverte(routeur: routeur)],
                            child: app!,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await poser(tester);
  }

  Future<void> poser(WidgetTester tester) async {
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// L'heure avance, et la minute pleine passe.
  Future<void> avancer(WidgetTester tester, Duration nouveau) async {
    avant = nouveau;
    await tester.pump(const Duration(minutes: 1));
    await poser(tester);
  }
}

const Key _rond = ValueKey<String>('rond-du-compte');
final Finder _avis = find.byKey(AvisSalleOuverte.cle);
final Finder _bouton = find.byKey(AvisSalleOuverte.cleRejoindre);
const Duration _m4 = Duration(minutes: 4);

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('l eleve : rien pendant l essai, la salle ouverte a cinq '
      'minutes, puis une fois au debut ; « Rejoindre » entre', (
    WidgetTester tester,
  ) async {
    final _Banc b = _Banc(const Duration(minutes: 10));
    await b.monter(tester, AppRole.student);
    expect(_avis, findsNothing, reason: 'l essai seulement');
    final Rect page = tester.getRect(find.text('page'));

    await b.avancer(tester, _m4);
    expect(find.text('La salle est ouverte'), findsOneWidget);
    expect(tester.getRect(find.text('page')), page, reason: 'rien ne bouge');

    await tester.tap(find.byKey(AvisFlottant.cleFermer));
    await b.poser(tester);
    expect(_avis, findsNothing);
    await b.avancer(tester, const Duration(minutes: 2));
    expect(_avis, findsNothing, reason: 'fermee, elle ne revient pas');

    await b.avancer(tester, Duration.zero);
    expect(find.text('Le cours a commencé'), findsOneWidget);
    await tester.tap(_bouton);
    await b.poser(tester);
    expect(b.billet?.sessionId, 's1');
    expect(_avis, findsNothing, reason: 'rien dans la salle');

    b.routeur.go('/lecture');
    await b.poser(tester);
    await tester.tap(find.byKey(AvisFlottant.cleFermer));
    await b.poser(tester);
    await b.avancer(tester, const Duration(minutes: -5));
    expect(_avis, findsNothing, reason: 'une seule fois au debut');
  });

  testWidgets('la fin du cours, l entree sur un autre appareil, un acces '
      'ferme : plus d avis', (WidgetTester tester) async {
    final _Banc b = _Banc(_m4);
    await b.monter(tester, AppRole.student);
    expect(_avis, findsOneWidget);
    b.presence.lignes = <PresenceParticipant>[
      PresenceParticipant(
        profilId: _moi,
        role: 'student',
        prenom: 'Adam',
        identifiantImmuable: 'RA-DEMO-001',
        etat: EtatPresence.presente,
        consolide: false,
        entreLe: _debut,
      ),
    ];
    await tester.pump(cadencePresence);
    await b.poser(tester);
    expect(_avis, findsNothing, reason: 'entre ailleurs');
    // Une fois entre, plus rien n'est relu.
    final int lues = b.presence.demandes.length;
    await tester.pump(cadencePresence * 3);
    expect(b.presence.demandes.length, lues);

    await tester.pumpWidget(const SizedBox());
    final _Banc fin = _Banc(_m4);
    await fin.monter(tester, AppRole.student);
    expect(_avis, findsOneWidget);
    await fin.avancer(tester, const Duration(minutes: -61));
    expect(_avis, findsNothing, reason: 'cours fini');

    await tester.pumpWidget(const SizedBox());
    final _Banc ferme = _Banc(_m4)
      ..acces = const AccesBeneficiaire(
        eleveId: _moi,
        prenom: 'Adam',
        etatAffiche: EtatAccesAffiche.sansEcheance,
        seancesPayantesOuvertes: false,
        essaisUtilises: 2,
        essaisMax: 2,
      );
    await ferme.monter(tester, AppRole.student);
    expect(_avis, findsNothing, reason: 'acces ferme');
  });

  testWidgets('une relecture en panne garde l avis, un refus le retire', (
    WidgetTester tester,
  ) async {
    final _Banc b = _Banc(_m4);
    await b.monter(tester, AppRole.student);
    b.panne = TimeoutException('reseau');
    b.conteneur.invalidate(seancesProvider);
    await b.poser(tester);
    expect(_avis, findsOneWidget);
    b.panne = StateError('refus');
    b.conteneur.invalidate(seancesProvider);
    await b.poser(tester);
    expect(_avis, findsNothing);
  });

  testWidgets('la famille : le prenom d abord ; deux enfants, un seul avis et '
      'le choix ; rien pendant un paiement', (WidgetTester tester) async {
    final _Banc b = _Banc(_m4);
    await b.monter(tester, AppRole.guardian);
    expect(
      find.text(
        t.avisSalle.ouvertePour(prenoms: prenomsEnPhrase(<String>['Adam'])),
      ),
      findsOneWidget,
    );
    b.routeur.go(Routes.tuteurFoyerRecharge);
    await b.poser(tester);
    expect(_avis, findsNothing);

    await tester.pumpWidget(const SizedBox());
    final _Banc deux = _Banc(_m4)
      ..enfants = <ProfilEleveFoyer>[
        _enfant('e1', 'Adam'),
        _enfant('e2', 'Lina'),
      ];
    await deux.monter(tester, AppRole.guardian);
    expect(_avis, findsOneWidget);
    expect(
      find.text(
        t.avisSalle.ouvertePour(
          prenoms: prenomsEnPhrase(<String>['Adam', 'Lina']),
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(_bouton);
    await deux.poser(tester);
    await tester.tap(find.text(t.classe.seance.rejoindreAvec(prenom: 'Lina')));
    await deux.poser(tester);
    expect(deux.billet?.sessionId, 's-e2');
    expect(deux.billet?.eleveId, 'e2');
  });

  testWidgets(
    'une seance annulee avant une autre : l avis dit l heure du cours '
    'ouvert, pas « a commence »',
    (WidgetTester tester) async {
      final _Banc b = _Banc(_m4)
        ..annulee = _debut.subtract(const Duration(minutes: 10));
      await b.monter(tester, AppRole.guardian);
      final String adam = prenomsEnPhrase(<String>['Adam']);
      expect(find.text(t.avisSalle.ouvertePour(prenoms: adam)), findsOneWidget);
      await b.avancer(tester, Duration.zero);
      expect(
        find.text(t.avisSalle.commencePour(prenoms: adam)),
        findsOneWidget,
      );
    },
  );

  testWidgets('le titulaire qui suit ses cours n est pas nomme', (
    WidgetTester tester,
  ) async {
    final _Banc b = _Banc(_m4)
      ..enfants = <ProfilEleveFoyer>[_enfant('p-guardian', 'Salma')];
    await b.monter(tester, AppRole.guardian);
    expect(find.text('La salle est ouverte'), findsOneWidget);
  });

  testWidgets('l enseignant (et le remplacant) : des vingt minutes ; deja en '
      'salle ailleurs, rien', (WidgetTester tester) async {
    final _Banc b = _Banc(const Duration(minutes: 25));
    await b.monter(tester, AppRole.teacher);
    expect(_avis, findsNothing);
    await b.avancer(tester, const Duration(minutes: 19));
    expect(find.text('La salle est ouverte'), findsOneWidget);
    await tester.tap(_bouton);
    await b.poser(tester);
    expect(b.billet?.sessionId, 's1');

    await tester.pumpWidget(const SizedBox());
    final _Banc ailleurs = _Banc(Duration.zero)..moi.enSalle = true;
    await ailleurs.monter(tester, AppRole.teacher);
    expect(_avis, findsNothing);
  });

  // Relecture de #1214, point 1 : l'avis suivait l'heure du telephone.
  for (final int minutes in <int>[45, -45]) {
    testWidgets('l enseignant, telephone decale de $minutes min : l avis suit '
        'l heure du serveur', (WidgetTester tester) async {
      final _Banc b = _Banc(const Duration(minutes: 60))
        ..ecart = Duration(minutes: minutes);
      await b.monter(tester, AppRole.teacher);
      expect(_avis, findsNothing, reason: 'une heure avant');
      await b.avancer(tester, const Duration(minutes: 19));
      expect(find.text('La salle est ouverte'), findsOneWidget);
      await b.avancer(tester, Duration.zero);
      expect(find.text('Le cours a commencé'), findsOneWidget);
    });
  }

  // Point 2 : une seance que personne n'a donnee garde son horaire en base.
  for (final StatutSeance statut in StatutSeance.values) {
    testWidgets('l eleve, seance « ${statut.valeurSql} » a son heure : '
        '${statut.seRejoint ? 'l avis' : 'aucun avis'}', (
      WidgetTester tester,
    ) async {
      final _Banc b = _Banc(const Duration(minutes: -10))
        ..seances = <Seance>[_seance(statut: statut)];
      await b.monter(tester, AppRole.student);
      expect(_avis, statut.seRejoint ? findsOneWidget : findsNothing);
    });
  }

  // Point 5 : la meme fin pour tous, a l'instant de la fin prevue.
  for (final AppRole role in <AppRole>[
    AppRole.student,
    AppRole.teacher,
    AppRole.guardian,
  ]) {
    testWidgets('${role.name} : l avis s en va a la fin prevue, a la seconde', (
      WidgetTester tester,
    ) async {
      // Avec un lecteur d'ecran, l'avis reste jusqu'a la fin.
      final _Banc b = _Banc(const Duration(minutes: -10))..lecteur = true;
      await b.monter(tester, role);
      expect(_avis, findsOneWidget);
      final DateTime fin = switch (role) {
        AppRole.student => _seance().fin,
        AppRole.teacher => seanceDeTest(debut: _debut, groupeId: 'g1').fin,
        _ => seanceFictive(debutUtc: _debut).finPrevueUtc,
      };
      final Duration duree = fin.toUtc().difference(_debut);
      // Quinze secondes avant la fin, sur une seconde qui n'est pas pleine.
      await b.avancer(tester, -duree + const Duration(seconds: 15));
      expect(_avis, findsOneWidget);
      b.avant = -duree;
      await tester.pump(const Duration(seconds: 15));
      await b.poser(tester);
      expect(_avis, findsNothing);
    });
  }

  // Point 3 : l'avis couvrait l'en-tete jusqu'a la fin du cours. Il se montre
  // quelques secondes, puis se replie dans le rond du Compte ; rien ne pousse la
  // page (contrat de navigation, §1).
  for (final AppRole role in <AppRole>[
    AppRole.student,
    AppRole.teacher,
    AppRole.guardian,
  ]) {
    testWidgets(
      '${role.name} : l avis se replie dans le rond, qui dit la salle '
      'ouverte et y fait entrer ; la page ne bouge jamais',
      (WidgetTester tester) async {
        final _Banc b = _Banc(_m4);
        await b.monter(tester, role);
        expect(_avis, findsOneWidget);
        final Rect page = tester.getRect(find.text('page'));
        await tester.pump(AppMouvement.avisMaintien);
        await b.poser(tester);
        expect(_avis, findsNothing);
        expect(tester.getRect(find.text('page')), page);
        final Finder rond = find.byKey(_rond);
        expect(
          find.descendant(
            of: rond,
            matching: find.text(
              'rond : ${t.classe.entree.annonce.fenetreOuverte}',
            ),
          ),
          findsOneWidget,
        );
        // Il revient une fois, au debut, et se replie encore.
        await b.avancer(tester, Duration.zero);
        expect(_avis, findsOneWidget);
        await tester.pump(AppMouvement.avisMaintien);
        await b.poser(tester);
        expect(_avis, findsNothing);
        await tester.tap(rond);
        await b.poser(tester);
        expect(b.billet, isNotNull);
      },
    );
  }

  testWidgets('un lecteur d ecran : l avis reste, et s atteint', (
    WidgetTester tester,
  ) async {
    final _Banc b = _Banc(_m4)..lecteur = true;
    await b.monter(tester, AppRole.student);
    await tester.pump(AppMouvement.avisMaintien * 3);
    await b.poser(tester);
    expect(_avis, findsOneWidget);
    await tester.tap(_bouton);
    await b.poser(tester);
    expect(b.billet?.sessionId, 's1');
  });

  testWidgets('au telephone, le retour et la cloche restent libres', (
    WidgetTester tester,
  ) async {
    for (final double largeur in <double>[360, 390]) {
      final _Banc b = _Banc(_m4)
        ..enfants = <ProfilEleveFoyer>[
          _enfant('e1', 'Abderrahmane'),
          _enfant('e2', 'Lina'),
        ];
      await b.monter(tester, AppRole.guardian, taille: Size(largeur, 844));
      final Rect avis = tester.getRect(_avis);
      expect(avis.left, greaterThanOrEqualTo(64));
      expect(avis.right, lessThanOrEqualTo(largeur - 64));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('la direction ne recoit rien', (WidgetTester tester) async {
    final _Banc b = _Banc(_m4);
    await b.monter(tester, AppRole.admin);
    expect(_avis, findsNothing);
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    final Map<String, (AppRole, List<ProfilEleveFoyer>, Duration)> cas =
        <String, (AppRole, List<ProfilEleveFoyer>, Duration)>{
          'eleve': (AppRole.student, <ProfilEleveFoyer>[], _m4),
          'eleve-debut': (AppRole.student, <ProfilEleveFoyer>[], Duration.zero),
          'famille': (
            AppRole.guardian,
            <ProfilEleveFoyer>[_enfant('e1', 'Adam')],
            _m4,
          ),
          'famille-deux': (
            AppRole.guardian,
            <ProfilEleveFoyer>[_enfant('e1', 'Adam'), _enfant('e2', 'Lina')],
            _m4,
          ),
          'enseignant': (AppRole.teacher, <ProfilEleveFoyer>[], _m4),
        };
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(360, 640),
        Size(390, 844),
        Size(1280, 800),
      ]) {
        for (final MapEntry<String, (AppRole, List<ProfilEleveFoyer>, Duration)>
            c
            in cas.entries) {
          final String nom =
              '${c.key}-${taille.width.toInt()}-${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            final _Banc b = _Banc(c.value.$3)..enfants = c.value.$2;
            await b.monter(
              tester,
              c.value.$1,
              taille: taille,
              sens: langue == AppLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            );
            expect(_avis, findsOneWidget);
            await capturerVue(tester, nom);
            if (c.key == 'famille-deux') {
              await tester.tap(_bouton);
              await b.poser(tester);
              await capturerVue(tester, 'choix-$nom');
            }
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });
}
