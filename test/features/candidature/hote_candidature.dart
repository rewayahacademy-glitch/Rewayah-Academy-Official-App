// Le harnais de CAND-01 : la page du questionnaire (`/attente/candidature`) ou
// le portail (`/attente`) montes sur un routeur de test, avec le double du
// port du candidat et un service de dossier en memoire.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/port_accord_publication.dart';
import 'package:rewayah_academy/core/candidature/port_ma_candidature.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/dossier/service_dossier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/features/candidature/candidature_page.dart';
import 'package:rewayah_academy/features/candidature/fuseau_etape.dart';
import 'package:rewayah_academy/features/candidature/modele_questions.dart';
import 'package:rewayah_academy/features/dossier/attente_page.dart';
import 'package:rewayah_academy/features/profil_enseignant/photo_publique.dart'
    show PhotoPubliqueControleur, photoPubliqueProvider;

import '../../fixtures/candidature/faux_ma_candidature.dart';
import '../../support/destination_nav.dart';
import '../../support/harnais.dart';

/// L'etat d'un compte candidat (enseignant en attente) avec sa candidature.
EtatDossier etatCandidat({
  CandidatureDossier candidature = const CandidatureDossier(
    existe: true,
    etape: EtapeCandidature.prequalification,
    etat: EtatCandidature.aCompleter,
    version: 3,
    aCompleter: <String>['questionnaire'],
  ),
  AccountStatus statut = AccountStatus.pendingKyc,
  AppRole role = AppRole.teacher,
  // SALLE-1-TOUT-ICI : par defaut, accords et piece faits, pour que les tests
  // d'avant gardent leur prochaine action (le questionnaire).
  bool accordsFaits = true,
  bool pieceDeposee = true,
  // HARMONISATION-E : nul par defaut (serveur d'avant la migration de H).
  bool? photoPosee,
  bool? accordPublicationSigne,
  // AUDIT-PORTAIL-CANDIDAT : l'etat de la piece deposee (nul par defaut).
  StatutPiece? statutPiece,
  // COMPLEMENT-ET-FORMATS : la date du dernier depot de la piece.
  DateTime? deposeLe,
}) => EtatDossier(
  profilExiste: true,
  role: role,
  statutCompte: statut,
  candidature: candidature,
  contratSigne: accordsFaits,
  accuseSigne: accordsFaits,
  codeConduiteSigne: accordsFaits,
  pieceDeposee: pieceDeposee,
  statutPiece: statutPiece,
  deposeLe: deposeLe,
  photoPosee: photoPosee,
  accordPublicationSigne: accordPublicationSigne,
);

/// Une candidature en Salle d'examen, a completer, cadre publie ou non.
CandidatureDossier candidatureAFaire({
  bool cadrePublie = true,
  bool cadreAccepte = true,
  List<String> complement = const <String>[],
  DateTime? complementLe,
  bool enPause = false,
  bool peutEnvoyer = true,
  MajoriteCandidature majorite = MajoriteCandidature.nonServie,
}) => CandidatureDossier(
  existe: true,
  etape: EtapeCandidature.prequalification,
  etat: EtatCandidature.aCompleter,
  enPause: enPause,
  version: 3,
  cadre: EtatCadre(
    versionRequise: cadrePublie ? 'cadre-1' : null,
    accepte: cadreAccepte,
  ),
  conditionsDisponibles: true,
  versionConditions: 'v2.0.0',
  aCompleter: <String>[
    'questionnaire',
    if (cadrePublie && !cadreAccepte) 'cadre_religieux',
  ],
  complementDemande: complement,
  complementDemandeLe: complementLe,
  peutEnvoyer: peutEnvoyer,
  majorite: majorite,
);

/// Les routes de test : le portail, la page des accords (une pastille) et le
/// questionnaire.
List<RouteBase> routesCandidature() => <RouteBase>[
  GoRoute(
    path: Routes.attente,
    builder: (BuildContext _, GoRouterState _) => const AttentePage(),
  ),
  GoRoute(
    path: Routes.attenteAccords,
    builder: (BuildContext _, GoRouterState _) =>
        const Scaffold(body: Text('PAGE DES ACCORDS')),
  ),
  GoRoute(
    path: Routes.attenteCandidature,
    builder: (BuildContext _, GoRouterState _) => const CandidaturePage(),
  ),
  // CADRE-ECRAN : la page du cadre (une pastille), ou menent le portail et
  // la carte du recapitulatif tant que le cadre publie n'est pas accepte.
  GoRoute(
    path: Routes.attenteCadre,
    builder: (BuildContext _, GoRouterState _) =>
        const Scaffold(body: Text('PAGE DU CADRE')),
  ),
];

/// Les surcharges communes.
List<Override> surchargesCandidature({
  required FauxMaCandidature port,
  required EtatDossier etat,
  FauxServiceDossier? dossier,
  bool horsLigne = false,
  String? fuseauAppareil = 'Europe/Paris',
  bool photoPosee = true,
  PortAccordPublication? accords,
}) => <Override>[
  // CAND-PHOTO : par defaut, la photo est posee et l'accord de publication
  // donne ; les tests de l'etape les retirent.
  if (photoPosee) photoPubliqueProvider.overrideWith(_PhotoDejaPosee.new),
  portAccordPublicationProvider.overrideWithValue(
    accords ?? FauxAccordPublication(enCours: true),
  ),
  serviceDossierProvider.overrideWithValue(
    dossier ?? (FauxServiceDossier()..etatRendu = etat),
  ),
  portMaCandidatureProvider.overrideWithValue(port),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: horsLigne),
  ),
  sourceSessionProvider.overrideWithValue(FausseSourceSession()),
  fuseauAppareilCandidatureProvider.overrideWithValue(fuseauAppareil),
  horlogeCandidatureProvider.overrideWithValue(
    () => DateTime(2026, 10, 22, 14, 5),
  ),
];

/// Monte la page du questionnaire.
Future<void> monterQuestionnaire(
  WidgetTester tester, {
  required FauxMaCandidature port,
  EtatDossier? etat,
  Size taille = const Size(390, 844),
  double echelle = 1,
  bool horsLigne = false,
  String? fuseauAppareil = 'Europe/Paris',
  String depart = Routes.attenteCandidature,
  bool attendre = true,
  TextDirection? direction,
  ThemeMode themeMode = ThemeMode.light,
  FauxServiceDossier? dossier,
  bool photoPosee = true,
  PortAccordPublication? accords,
  // REPRISE-CAND-2 : des surcharges de plus (par exemple le port du nom latin).
  List<Override> surchargesEnPlus = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart,
      routes: routesCandidature(),
      echelle: echelle,
      direction: direction,
      themeMode: themeMode,
      surcharges: <Override>[
        ...surchargesCandidature(
          port: port,
          etat: etat ?? etatCandidat(candidature: candidatureAFaire()),
          dossier: dossier,
          horsLigne: horsLigne,
          fuseauAppareil: fuseauAppareil,
          photoPosee: photoPosee,
          accords: accords,
        ),
        ...surchargesEnPlus,
      ],
    ),
  );
  if (attendre) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

/// PE-B4 : ouvre l'onglet [libelle] de l'accueil du candidat (par son nom lu,
/// le meme dans la capsule du telephone et dans la colonne).
Future<void> versOnglet(WidgetTester tester, String libelle) async {
  await tester.tap(destinationNav(libelle));
  await tester.pumpAndSettle();
}

/// PE-A6 : le retrait a quitte le pied de l'accueil. Ouvre l'onglet Academie,
/// puis deplie « Reglages », ou vit « Retirer ma candidature ».
Future<void> versLeRetrait(WidgetTester tester) async {
  await versOnglet(tester, t.recrutement.accueil.onglets.academie);
  await toucherCle(tester, 'academie-reglages');
}

/// Touche le widget de cle [cle], apres l'avoir rendu visible.
Future<void> toucherCle(WidgetTester tester, String cle) async {
  final Finder f = find.byKey(ValueKey<String>(cle));
  expect(f, findsOneWidget, reason: 'cle absente : $cle');
  await tester.ensureVisible(f);
  await tester.pump();
  // Le coin de debut de la carte, pas son centre : une carte decrite (texte,
  // consequence, exemple) peut depasser la zone visible a 320 de large et
  // texte x2, et son centre passe alors sous la barre du bas. Toute la carte se
  // touche (K-58) ; une personne touche ce qu'elle voit.
  final Rect zone = tester.getRect(f);
  await tester.tapAt(
    zone.topLeft +
        Offset(
          zone.width < 48 ? zone.width / 2 : 24,
          zone.height < 48 ? zone.height / 2 : 24,
        ),
  );
  await tester.pumpAndSettle();
}

/// Appuie sur « Continuer ».
Future<void> continuer(WidgetTester tester) async {
  await toucherCle(tester, 'parcours-action');
}

/// Les cles des cartes de reponse d'un champ.
String optionCle(String champ, String code) => 'option-$champ-$code';

/// Les reponses d'un parcours complet, dans l'ordre ou le parcours pose les
/// questions : chacune est une suite de touches (cles) puis « Continuer ».
/// Le public est pose avant les disponibilites (la duree d'un cours en depend),
/// le fuseau juste avant elles ; elles tiennent en quatre ecrans quand les
/// heures sont les memes tous les jours (jours, heures, « memes heures ? »,
/// semaine).
const List<(String, List<String>)> parcoursComplet = <(String, List<String>)>[
  ('langueMaternelle', <String>['option-langueMaternelle-poular']),
  (
    'languesExplication',
    <String>[
      'option-languesExplication-poular',
      'option-languesExplication-francais',
    ],
  ),
  (
    'niveauMemorisationDeclare',
    <String>['option-niveauMemorisationDeclare-de_10_a_29_juz'],
  ),
  (
    'niveauLectureTajwid',
    <String>['option-niveauLectureTajwid-tajwid_applique'],
  ),
  // PE-B1 : la riwaya se choisit apres le mode (« une seule », puis Hafs).
  ('riwayat', <String>['option-riwayat-une', 'option-riwayat-hafs']),
  ('ijazaPresentable', <String>['option-ijazaPresentable-non']),
  ('experienceDebutants', <String>['option-experienceDebutants-oui']),
  ('publics', <String>['option-publics-6_9']),
  // H20 (18/12/2026) : le pays ou l'on vit juste avant la ville.
  ('paysResidence', <String>['option-paysResidence-GN']),
  ('fuseauIana', <String>['fuseau-oui']),
  ('jours', <String>['option-jour-1', 'option-jour-3', 'option-jour-5']),
  ('heures', <String>['heure-1-18', 'heure-1-19']),
  ('memes', <String>['option-memes-oui']),
  ('semaine', <String>[]),
  ('classesSouhaitees', <String>['option-classesSouhaitees-1']),
  ('debutPossible', <String>['option-debutPossible-mois_prochain']),
  // VERSEMENT-QUESTIONS (16/11/2026) : le compte bancaire d'abord, puis le pays.
  ('compteBancaire', <String>['option-compteBancaire-non']),
  ('paysVersement', <String>[]),
  ('operateurs', <String>['option-operateurs-orange_money']),
  ('moyensAccessibles', <String>['option-moyensAccessibles-wave']),
];

/// Passe la presentation (trois ecrans).
Future<void> passerLaPresentation(WidgetTester tester) async {
  for (int i = 0; i < 3; i++) {
    await continuer(tester);
  }
}

/// Repond aux [n] premieres questions de [parcoursComplet], presentation
/// comprise.
Future<void> repondreJusqua(WidgetTester tester, int n) async {
  await passerLaPresentation(tester);
  for (final (String _, List<String> touches) in parcoursComplet.take(n)) {
    for (final String cle in touches) {
      await toucherCle(tester, cle);
    }
    await continuer(tester);
  }
}

/// Passe la presentation, puis repond aux questions de [parcoursComplet] qui
/// precedent celle nommee [champ] (un des noms du tableau) : l'ecran suivant est
/// celui de [champ].
Future<void> repondreAvant(WidgetTester tester, String champ) async {
  await passerLaPresentation(tester);
  for (final (String nom, List<String> touches) in parcoursComplet) {
    if (nom == champ) {
      return;
    }
    for (final String cle in touches) {
      await toucherCle(tester, cle);
    }
    await continuer(tester);
  }
  fail('aucune question nommee $champ dans parcoursComplet');
}

/// CAND-PHOTO : une photo deja posee.
class _PhotoDejaPosee extends PhotoPubliqueControleur {
  @override
  String? build() => 'c1/photo.jpg';
}

/// CAND-PHOTO : l'accord de publication en memoire.
class FauxAccordPublication implements PortAccordPublication {
  /// Cree le double.
  FauxAccordPublication({this.enCours = false, this.panne = false});

  /// Un accord en cours.
  bool enCours;

  /// L'accord echoue.
  bool panne;

  /// Les versions acceptees.
  final List<String> acceptees = <String>[];

  AccordPublication get _etat => AccordPublication(
    versionCourante: 'publication-2026-11-v1',
    enCours: enCours,
    nomCompte: 'Ibrahima Keita',
    version: enCours ? 'publication-2026-11-v1' : null,
    nomSigne: enCours ? 'Ibrahima Keita' : null,
  );

  @override
  Future<AccordPublication> lire() async => _etat;

  @override
  Future<AccordPublication> accepter(String version) async {
    if (panne) throw const AccordPublicationRefuse('version_perimee');
    acceptees.add(version);
    enCours = true;
    return _etat;
  }

  @override
  Future<AccordPublication> retirer() async {
    enCours = false;
    return _etat;
  }
}

/// Le questionnaire du double, avec juz_1 a juz_29 proposes (migration
/// 20261130920000), et au besoin des reponses deja enregistrees.
Map<String, dynamic> questionnaireAvecJuz({
  Map<String, Object?>? dernieresReponses,
}) {
  final Map<String, dynamic> q = questionnaireJsonDeTest(
    dernieresReponses: dernieresReponses,
  );
  for (final Map<String, dynamic> c
      in (q['champs'] as List<Object?>).cast<Map<String, dynamic>>()) {
    if (c['code'] == champMemorisation) {
      c['options'] = <String>[
        'aucune',
        'moins_10_juz',
        'de_10_a_29_juz',
        'coran_entier',
        for (int n = 1; n <= juzMaximum; n++) codeJuz(n),
      ];
    }
  }
  return q;
}
