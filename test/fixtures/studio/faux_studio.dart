// Un Studio en memoire : la file, les reponses et ce que la direction a dit
// changent comme sur le serveur. Aucun nom de personne reelle.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/studio/modeles_studio.dart';
import 'package:rewayah_academy/core/studio/port_studio.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/vus/vus_compte.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';

import '../../capture/outil_capture.dart' show cadreCapture;
import '../../features/notifications/support_cloche.dart'
    show FausseSourceAnnonces, FauxNotifsCloche;
import '../../router/support_routeur.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/harnais.dart';
import '../candidature/faux_candidatures_direction.dart';

/// Les candidats de la file, le plus ancien d'abord.
const List<(String, String)> candidatsStudio = <(String, String)>[
  ('s1', 'Ousmane Diop'),
  ('s2', 'Ibrahim Traoré'),
  ('s3', 'Hassan Aït Lahcen'),
  ('s4', 'Amadou Baldé'),
  ('s5', 'Youssef Haddad'),
  ('s6', 'Moussa Keïta'),
];

String _reference(String id) => 'CAND-${id.toUpperCase().padLeft(6, '0')}';

/// La reference du candidat [i].
String referenceStudio(int i) => _reference(candidatsStudio[i].$1);

/// Les dossiers que la file montre.
List<DetailCandidature> dossiersStudio() => <DetailCandidature>[
  for (final (String id, String nom) in candidatsStudio)
    detailTest(
      id: id,
      nom: nom,
      genre: 'male',
      paiement: EtatVersement.compatible,
    ),
];

/// La file de depart, attendue depuis de plus en plus peu de jours.
List<TacheStudio> tachesStudio({int nombre = 6, bool reprendre = false}) =>
    <TacheStudio>[
      for (final (int i, (String, String) c) in candidatsStudio.indexed)
        if (i < nombre)
          TacheStudio(
            nature: reprendre && i == 0
                ? NatureTache.reprendre
                : NatureTache.etudier,
            candidatureId: c.$1,
            reference: _reference(c.$1),
            nom: c.$2,
            depuis: DateTime.now().subtract(Duration(days: 24 - i * 4)),
            raison: reprendre && i == 0
                ? 'La récitation envoyée est coupée. Demandez-la de nouveau.'
                : null,
          ),
    ];

/// Le Studio en memoire.
class FauxStudio implements PortStudio {
  /// Cree le double.
  FauxStudio({
    List<TacheStudio>? taches,
    this.prenom = 'Karim',
    this.femmes = false,
    this.travaux = const <TravailStudio>[TravailStudio.etudier],
    this.objectif = const ObjectifStudio(jour: 5, semaine: 20),
    this.jour = 0,
    this.semaine = 0,
    Map<ReponseStudio, int>? reponses,
    this.retour,
    this.aides = const <RessourceStudio>[],
    this.suivi = const SuiviStudio(),
    this.equipe = const <({String id, String nom})>[
      (id: 'p-1', nom: 'Karim Benali'),
      (id: 'p-2', nom: 'Salif Camara'),
    ],
  }) : taches = <TacheStudio>[...taches ?? tachesStudio()],
       reponses = <ReponseStudio, int>{...?reponses};

  /// Le prenom servi.
  final String? prenom;

  /// Le cote.
  final bool? femmes;

  /// Les travaux confies.
  final List<TravailStudio> travaux;

  /// L'objectif.
  final ObjectifStudio? objectif;

  /// La file.
  final List<TacheStudio> taches;

  /// Fait aujourd'hui, cette semaine, par reponse.
  int jour;

  /// Fait cette semaine.
  int semaine;

  /// Par reponse.
  final Map<ReponseStudio, int> reponses;

  /// Le dernier retour.
  RetourStudio? retour;

  /// Les aides de la direction.
  List<RessourceStudio> aides;

  /// Ce que la direction voit.
  SuiviStudio suivi;

  /// A qui confier.
  final List<({String id, String nom})> equipe;

  /// Ce qui est parti, dans l'ordre.
  final List<String> appels = <String>[];

  /// Ce que la prochaine ecriture jette.
  Object? erreur;

  void _ecrire(String appel) {
    appels.add(appel);
    if (erreur case final Object e) {
      erreur = null;
      // ignore: only_throw_errors
      throw e;
    }
  }

  /// Le serveur compte la decision et retire le dossier de la file.
  void repondu(String candidatureId, ReponseStudio r) {
    taches.removeWhere((TacheStudio t) => t.candidatureId == candidatureId);
    jour++;
    semaine++;
    reponses[r] = (reponses[r] ?? 0) + 1;
  }

  @override
  Future<MonStudio> lire() async => MonStudio(
    prenom: prenom,
    femmes: femmes,
    travaux: travaux,
    objectif: objectif,
    fait: FaitStudio(
      jour: jour,
      semaine: semaine,
      reponses: <ReponseStudio, int>{...reponses},
    ),
    taches: <TacheStudio>[...taches],
    total: taches.length,
    retour: retour,
  );

  @override
  Future<void> laisser(
    String candidatureId, {
    required String cle,
    String? remarque,
  }) async {
    _ecrire('laisser $candidatureId ${remarque ?? '-'}');
    repondu(candidatureId, ReponseStudio.laisser);
  }

  @override
  Future<List<RessourceStudio>> ressources() async => aides;

  @override
  Future<SuiviStudio> suivre() async => suivi;

  @override
  Future<List<({String id, String nom})>> personnes() async => equipe;

  @override
  Future<void> confier(
    String profilId, {
    required TravailStudio travail,
    required ObjectifStudio objectif,
    required String cle,
  }) async => _ecrire(
    'confier $profilId ${travail.name} ${objectif.jour} ${objectif.semaine}',
  );

  @override
  Future<void> repondre(
    int evenementId, {
    required bool bien,
    String? raison,
  }) async {
    _ecrire('repondre $evenementId ${bien ? 'bien' : 'reprendre'} $raison');
    suivi = SuiviStudio(
      personnes: suivi.personnes,
      laisses: suivi.laisses,
      aRelire: <DecisionARelire>[
        for (final DecisionARelire d in suivi.aRelire)
          if (d.evenementId != evenementId) d,
      ],
    );
  }

  @override
  Future<void> ajouterRessource({
    required NatureRessource nature,
    required String titre,
    required String adresse,
    required String cle,
    TravailStudio? travail,
    String? utilite,
    int? minutes,
  }) async {
    _ecrire('ajouter ${nature.name} $titre $adresse');
    aides = <RessourceStudio>[
      ...aides,
      RessourceStudio(
        id: 'r${aides.length + 1}',
        nature: nature,
        titre: titre,
        adresse: adresse,
        travail: travail,
        utilite: utilite,
        minutes: minutes,
      ),
    ];
  }

  @override
  Future<void> retirerRessource(String id) async {
    _ecrire('retirer $id');
    aides = <RessourceStudio>[
      for (final RessourceStudio r in aides)
        if (r.id != id) r,
    ];
  }
}

/// Ce que la personne a deja vu, en memoire.
class FauxVusStudio implements PortVus {
  /// Cree le double, avec les cles deja vues.
  FauxVusStudio([Set<String> depart = const <String>{}]) : cles = {...depart};

  /// Les cles vues.
  final Set<String> cles;

  @override
  Future<Set<String>> lire() async => <String>{...cles};

  @override
  Future<void> marquer(String cle) async => cles.add(cle);
}

/// La personne invitee : un enseignant qui porte une mission.
const SessionState sessionInvite = SessionState(
  resolue: true,
  profileId: 'p-teacher',
  role: AppRole.teacher,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

/// La direction.
const SessionState sessionDirection = SessionState(
  resolue: true,
  profileId: 'p-admin',
  role: AppRole.admin,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

/// Un adulte qui suit ses propres cours et gere sa famille.
const SessionState sessionAdulte = SessionState(
  resolue: true,
  role: AppRole.guardian,
  profileId: 'p-guardian',
  householdId: 'h1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
  eleveAutonome: true,
);

/// Ce que le serveur dit de [sessionAdulte].
List<Override> surchargesAdulte() => <Override>[
  portCapaciteEleveProvider.overrideWithValue(
    const PortCapaciteEleveFactice(autonomes: <String>{'p-guardian'}),
  ),
  usageTitulaireProvider.overrideWith(
    (Ref _, String _) async => UsageTitulaire.moi,
  ),
];

/// Monte l'application sur son vrai routeur, au Studio.
Future<GoRouter> monterStudio(
  WidgetTester tester,
  String depart, {
  required FauxStudio studio,
  FauxVusStudio? vus,
  FauxCandidaturesDirection? candidatures,
  bool direction = false,
  SessionState? session,
  CapacitesDirection capacites = const CapacitesDirection(
    missionCandidatures: true,
  ),
  Size taille = const Size(390, 844),
  Brightness clarte = Brightness.light,
  AppLocale langue = AppLocale.fr,
  List<Override> autres = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(
            session ?? (direction ? sessionDirection : sessionInvite),
          ),
        ),
        portClassesFoyerProvider.overrideWithValue(
          const ClassesFoyerIndisponible(),
        ),
        portCapacitesDirectionProvider.overrideWithValue(
          FauxCapacites.valeur(
            direction
                ? const CapacitesDirection(superAdministrateur: true)
                : capacites,
          ),
        ),
        portCandidaturesDirectionProvider.overrideWithValue(
          candidatures ??
              FauxCandidaturesDirection(
                details: dossiersStudio(),
                capacitesRendues: capacitesGestes,
              ),
        ),
        portStudioProvider.overrideWithValue(studio),
        portVusProvider.overrideWithValue(
          vus ?? FauxVusStudio(const <String>{'studio.bienvenue'}),
        ),
        portNotificationsProvider.overrideWithValue(
          FauxNotifsCloche(<NotificationTuteur>[]),
        ),
        sourceAnnoncesClocheProvider.overrideWithValue(
          FausseSourceAnnonces(const []),
        ),
        ...autres,
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              routeur = ref.watch(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                darkTheme: AppTheme.pour(
                  InterfaceMode.standard,
                  Brightness.dark,
                ),
                themeMode: clarte == Brightness.dark
                    ? ThemeMode.dark
                    : ThemeMode.light,
                locale: langue.flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: coucheAvisDeTest,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await tester.pumpAndSettle();
  return routeur;
}
