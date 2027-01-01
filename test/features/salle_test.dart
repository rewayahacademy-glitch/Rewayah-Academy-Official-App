import 'dart:async';
import 'dart:io' show File, Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/accessibilite/age_eleve.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart'
    show groupesEnseignantProvider, seancesEnseignantProvider;
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart'
    show EchecLivre, MotifEchecLivre;
import 'package:rewayah_academy/core/mouvement/passage_salle.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart'
    show ProfilEnseignant, profilEnseignantParIdProvider;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart'
    show routeurProvider;
import 'package:rewayah_academy/core/router/billet_salle.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_classe/port_rappel_discret.dart';
import 'package:rewayah_academy/core/tc_classe/rappel_discret.dart';
import 'package:rewayah_academy/core/tc_classe/roster_enseignant.dart';
import 'package:rewayah_academy/core/tc_classe/teacher_student_projection.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart'
    show AnnotationLayer, PointNormalise, TraitVectoriel;
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart'
    show etatOutilsProvider;
import 'package:rewayah_academy/core/tc_outils/port_annotations.dart';
import 'package:rewayah_academy/core/tc_outils/port_dock_hote.dart'
    show OutilDock;
import 'package:rewayah_academy/core/tc_realtime/codec_message_pedagogique.dart';
import 'package:rewayah_academy/core/tc_realtime/port_realtime_pedagogique.dart'
    show MessagePedagogique;
import 'package:rewayah_academy/core/tc_realtime/types_message.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/video/garde_fermeture.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';
import 'package:rewayah_academy/core/widgets/bouton_couleur.dart';
import 'package:rewayah_academy/core/widgets/ligne_presence.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/core/widgets/permanent_notice.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider, horlogeAppareilProvider;
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/scene_classe.dart';
import 'package:rewayah_academy/features/salle/synchro_salle.dart'
    show typeParoleSalle;
import 'package:rewayah_academy/features/salle_enseignant/page_coran_salle.dart';
import 'package:rewayah_academy/features/salle_seance/barre_outils_salle.dart';
import 'package:rewayah_academy/features/salle_seance/bornes_salle.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;
import 'package:rewayah_academy/features/salle_seance/commandes_pedagogiques.dart'
    show DeclencheurCommandes;
import 'package:rewayah_academy/features/salle_seance/depuis_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/ecriture_seance.dart'
    show diffusionEcritureProvider;
import 'package:rewayah_academy/features/salle_seance/media_salle.dart';
import 'package:rewayah_academy/features/salle_seance/palette_tableau.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_bibliotheque_salle.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/salle_ordinateur.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart'
    show CapsuleVideoTelephone, FeuilleElevesTelephone;
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart'
    show cleLigneMadina15;
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';
import 'package:rewayah_academy/features/tc_observation_ui/indicateur_observation.dart';

import '../capture/outil_capture.dart';
import '../support/aucun_mot_coupe.dart';
import '../support/faux_essai.dart';
import '../support/garde_interface.dart' show verifierUnSeulBoutonPlein;
import '../support/harnais.dart';
import '../support/hors_ligne_une_fois.dart';
import '../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../teaching_core/e/faux/faux_classe.dart';
import '../teaching_core/fixtures/fixtures_groupes.dart' show groupe;
import '../theme/support/contraste.dart';

const String _seance = 's1';

/// L'acces tel que `create-room-token` le rend pour chacun des quatre roles.
AccesSalle _acces(String role, {bool camera = false, bool? voix}) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: voix ?? (role == 'teacher' || role == 'student'),
    peutPublierVideo: role == 'teacher' || (role == 'student' && camera),
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: role == 'masked_controller',
    peutModerer: role == 'teacher',
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

/// Un eleve mineur connu : la salle le tutoie.
class _AgeMineur implements PortAgeEleve {
  @override
  AgeEleve ageDeLEleve() => AgeEleve.mineur;
}

/// Salle en groupe : les gestes de l'enseignant, sans reseau.
class FauxGestesSalle implements PortGestesSalle {
  /// Les gestes demandes, dans l'ordre : (eleve, geste).
  final List<(String, GesteSalle)> gestes = <(String, GesteSalle)>[];

  /// Les readmissions demandees.
  final List<String> readmissions = <String>[];

  /// Les eleves sortis que la base rendrait.
  List<EleveSorti> sortisRendus = const <EleveSorti>[];

  /// Le serveur ne repond pas encore (le geste attend) ou refuse.
  Completer<void>? appliquerEnAttente;
  Exception? appliquerEchec;

  @override
  Future<bool> appliquer(
    String seanceId,
    String eleveId,
    GesteSalle geste,
  ) async {
    gestes.add((eleveId, geste));
    await appliquerEnAttente?.future;
    final Exception? echec = appliquerEchec;
    if (echec != null) throw echec;
    return applique;
  }

  /// Ce que le serveur repond a un geste ; faux : rien a faire.
  bool applique = true;

  /// Les recitations demandees au serveur, dans l'ordre (`null` : « Terminer la
  /// recitation »).
  final List<String?> recitations = <String?>[];

  /// Ce que le serveur repond a « Faire reciter ».
  IssueRecitation issueRecitation = IssueRecitation.ouverte;

  /// Le serveur ne repond pas a la recitation (ouverture ou fin).
  bool recitationEnPanne = false;

  @override
  Future<IssueRecitation> faireReciter(String seanceId, String eleveId) async {
    if (recitationEnPanne) throw StateError('serveur video indisponible');
    if (issueRecitation == IssueRecitation.ouverte) recitations.add(eleveId);
    return issueRecitation;
  }

  @override
  Future<void> terminerRecitation(String seanceId, {String? eleveId}) async {
    if (recitationEnPanne) throw StateError('serveur video indisponible');
    // Sans eleve : le menage a l'entree de l'enseignant, rien a terminer.
    if (eleveId != null) recitations.add(null);
  }

  @override
  Future<void> readmettre(String seanceId, String eleveId) async =>
      readmissions.add(eleveId);

  @override
  Future<List<EleveSorti>> sortis(String seanceId) async => sortisRendus;
}

ParticipantSalle _personne({
  required String identite,
  required String role,
  String? nom,
  bool local = false,
  bool micro = false,
  bool camera = false,
}) => ParticipantSalle(
  identite: identite,
  nom: nom ?? identite,
  role: role,
  estLocal: local,
  micro: micro,
  camera: camera,
  parle: false,
  qualite: QualiteLien.bonne,
);

SessionState _session(AppRole role) => SessionState(
  resolue: true,
  role: role,
  profileId: 'p1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

List<Override> _surcharges({
  required FauxServiceVideo video,
  required FauxMoteurSalle moteur,
  required FauxServicePreVol preVol,
  AppRole role = AppRole.student,
  FauxServicePresence? presence,
  bool monTuteurObserve = false,
  List<AnnonceObservation> annonces = const <AnnonceObservation>[],
  List<GroupeEnseignant> groupesEnseignant = const <GroupeEnseignant>[],
  List<SeanceEnseignant> seancesEnseignant = const <SeanceEnseignant>[],
  FauxGestesSalle? gestes,
  SignalRappel? signalRappel,
  EssaiMateriel? essai,
}) => <Override>[
  portGestesSalleProvider.overrideWithValue(gestes ?? FauxGestesSalle()),
  signalRappelProvider.overrideWithValue(signalRappel ?? () {}),
  sourceSessionProvider.overrideWithValue(FausseSourceSession(_session(role))),
  servicePreVolProvider.overrideWithValue(preVol),
  // L'attente ouvre l'essai des l'arrivee ; sans geste du test, il rend ses
  // pistes tout de suite (les tests qui le surveillent posent le leur apres).
  essaiMaterielProvider.overrideWithValue(essai ?? FauxEssaiMateriel()),
  serviceVideoProvider.overrideWithValue(video),
  moteurSalleProvider.overrideWithValue(moteur),
  // **Indisponible par defaut, et c'est le bon defaut** : un test qui ne parle
  // pas de presence doit exercer le repli de l'invariant J3, pas un tableau
  // rempli par commodite.
  servicePresenceProvider.overrideWithValue(presence ?? FauxServicePresence()),
  // **Personne n'observe par defaut**, et surtout : sans cette surcharge, les
  // quinze cas de ce fichier qui montent la salle en role eleve iraient
  // chercher le VRAI port, c'est-a-dire `Supabase.instance.client`.
  portAnnonceObservationEnfantProvider.overrideWithValue(
    FauxAnnonceObservationEnfant(observe: monTuteurObserve),
  ),
  // Meme raison : sans surcharge, un enseignant monte ici irait chercher le
  // vrai port, donc Supabase.
  portAnnonceObservationProvider.overrideWithValue(
    FauxAnnonceObservation(lignes: annonces),
  ),
  // Les Classes de l'enseignant (`mes_groupes_v`) : sans surcharge, le vrai
  // service, donc Supabase.
  groupesEnseignantProvider.overrideWith((Ref _) async => groupesEnseignant),
  // Les seances de l'enseignant (`mes_seances_enseignant_v`) : le repli du nom
  // de la Classe quand `mes_groupes_v` ne la donne pas.
  seancesEnseignantProvider.overrideWith((Ref _) async => seancesEnseignant),
];

/// Une ligne de presence telle que `presence_seance_v` la rend.
PresenceParticipant _presence(
  EtatPresence etat, {
  required String profilId,
  required String prenom,
  String role = 'student',
  bool consolide = false,
  DateTime? entreLe,
}) => PresenceParticipant(
  profilId: profilId,
  role: role,
  prenom: prenom,
  identifiantImmuable: 'ID-$profilId',
  etat: etat,
  consolide: consolide,
  entreLe: entreLe,
  debutSeance: DateTime.now().subtract(const Duration(minutes: 15)),
);

/// Le pointeur qu'un enseignant pousse a sa classe : l'ayat al-Kursi.
ContenuPresente _contenu() => ContenuPresente(
  page: 42,
  sourate: 2,
  verset: 255,
  presentePar: 'p1',
  emisLe: DateTime.now(),
);

/// Une commande de la salle, retrouvee par le libelle de son ACTE.
///
/// Par une expression et non par une egalite : le libelle parle du bouton
/// (« Ouvrir le micro ») se fond dans le noeud semantique avec le mot court
/// affiche dessous (« Micro »), et une comparaison exacte ne trouverait donc
/// rien. C'est bien l'acte que l'on cherche, et c'est lui qu'un lecteur d'ecran
/// annoncera.
Finder _commande(String acte) => find.bySemanticsLabel(RegExp(acte));

/// Monte la salle dans un routeur minimal, pour que la sortie ait une
/// destination reelle.
Future<void> _monterSalle(
  WidgetTester tester, {
  required List<Override> surcharges,
  InterfaceMode mode = InterfaceMode.standard,
  ThemeMode themeMode = ThemeMode.light,
  TextDirection? direction,
  double echelle = 1,
  // Une visite annoncee fait battre le point de la mention sans fin
  // (`PointEnregistrement`) : on ne peut pas attendre le repos.
  bool auRepos = true,
  String? groupeId,
  bool tutoiement = false,
  String? retour,
  // Les captures de l'arche prennent la main des la premiere image (0 : aucune
  // image de plus apres le montage).
  int images = 10,
  String? eleveId,
}) async {
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.salle,
      surcharges: surcharges,
      mode: mode,
      themeMode: themeMode,
      direction: direction,
      echelle: echelle,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.salle,
          builder: (BuildContext _, GoRouterState _) => SallePage(
            seanceId: _seance,
            groupeId: groupeId,
            eleveId: eleveId,
            tutoiement: tutoiement,
            retour: retour,
          ),
        ),
        // Un ecran d'origine quelconque.
        GoRoute(
          path: '/origine-test/:nom',
          builder: (BuildContext _, GoRouterState etat) =>
              Text('origine ${etat.pathParameters['nom']}'),
        ),
        GoRoute(
          path: Routes.eleve,
          builder: (BuildContext _, GoRouterState _) =>
              const Text('accueil eleve'),
        ),
        GoRoute(
          path: Routes.tcGroupes,
          builder: (BuildContext _, GoRouterState _) =>
              const Text('classes eleve'),
        ),
        // H19-F (S1-04) : Ma classe de l'eleve adulte, dans son espace.
        GoRoute(
          path: Routes.eleveAdulteClasse,
          builder: (BuildContext _, GoRouterState _) =>
              const Text('ma classe adulte'),
        ),
        GoRoute(
          path: Routes.enseignantJournee,
          builder: (BuildContext _, GoRouterState _) =>
              const Text('journee enseignant'),
        ),
        GoRoute(
          path: Routes.controleur,
          builder: (BuildContext _, GoRouterState _) =>
              const Text('planning controleur'),
        ),
        // L'ecran de sortie de seance de l'enseignant, pose comme un talon
        // nomme et non avec la vraie `CahierPage` : ce qui se mesure ici est
        // **ou mene la sortie**, pas ce que le cahier montre --
        // `test/features/cahier_test.dart` s'en charge, et le brancher pour de
        // vrai obligerait ce fichier a surcharger les lectures du cahier. La
        // sortie mene au point de fin de seance, qui remplace le cahier ; meme
        // talon nomme.
        GoRoute(
          path: '${Routes.enseignantSeance}/:seanceId/point',
          builder: (BuildContext _, GoRouterState etat) => Column(
            children: <Widget>[
              Text('cahier de ${etat.pathParameters['seanceId']}'),
              Text(
                'retour ${etat.uri.queryParameters['retour']}',
                key: const ValueKey<String>('talon-retour'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  if (auRepos) {
    await tester.pumpAndSettle();
    return;
  }
  for (int i = 0; i < images; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Dans la salle de seance, la liste de presence de l'enseignant s'ouvre par le
/// lien « Presence » sous l'en-tete (feuille).
Future<void> _ouvrirPresence(WidgetTester tester) async {
  // S0.2 : la presence (J3) et le roster vivent dans le panneau Eleves de la
  // salle de seance : colonne deja ouverte, ou bouton « Eleves » a toucher.
  if (find.byType(LignePresence).evaluate().isNotEmpty) return;
  // Dans `/salle`, a toutes les largeurs, le bouton rond « Eleves » de la ligne
  // d'etat ; ailleurs, celui de l'en-tete. Fiche 1 : l'enseignant au telephone
  // ouvre ses eleves par « Eleves » de la pilule, qui se montre au toucher.
  final Finder pilule = find.byKey(TelephonePleinEcran.cleEleves);
  if (pilule.evaluate().isNotEmpty) {
    if (pilule.hitTestable().evaluate().isEmpty) {
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }
    await tester.tap(pilule);
    await tester.pumpAndSettle();
    return;
  }
  final Finder rond = find.byKey(const ValueKey<String>('salle-eleves'));
  await tester.tap(
    rond.evaluate().isNotEmpty
        ? rond.first
        : find.byKey(const ValueKey<String>('bouton-eleves')).first,
  );
  await tester.pumpAndSettle();
}

/// Fiche 1 : dans la feuille des eleves du telephone, la presence (J3, qui
/// ouvre la fiche) est en tete, les cartes dessous ; la ligne de presence de
/// [prenom] est la premiere. Ailleurs, la derniere.
Finder _ligneDePresence(String prenom) {
  final Finder dansFeuille = find.descendant(
    of: find.byKey(FeuilleElevesTelephone.cle),
    matching: find.text(prenom),
  );
  return dansFeuille.evaluate().isNotEmpty
      ? dansFeuille.first
      : find.text(prenom).last;
}

/// Fiche 1 : chez l'enseignant au telephone, la ligne d'etat (mention, notice
/// d'observation) se lit dans le profil deplie depuis la capsule ; ailleurs,
/// rien a faire.
Future<void> _deplierProfilSiCapsule(WidgetTester tester) async {
  final Finder capsule = find.byKey(CapsuleVideoTelephone.cleDeplier);
  if (capsule.evaluate().isEmpty) return;
  await tester.tap(capsule);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// « Quitter la seance » de la question de sortie, quand l'appel tenu propose
/// aussi de reduire la salle.
final Finder _sortieQuitter = find.byKey(
  const ValueKey<String>('sortie-quitter'),
);
void main() {
  testWidgets(
    'RETOUR-EN-SALLE : des la premiere entree, le moteur sait demander un jeton neuf',
    (WidgetTester tester) async {
      final _MoteurReprise moteur = _MoteurReprise();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      expect(moteur.sourceALEntree, isTrue);
    },
  );

  group('SALF-03 : quitter la salle ramene a l ecran d origine', () {
    Future<void> quitterEleve(WidgetTester tester, String? retour) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
        retour: retour,
      );
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(_sortieQuitter);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.fin.retourAccueil));
      await tester.pumpAndSettle();
    }

    for (final (String, String) cas in <(String, String)>[
      ('a Aujourd hui', 'aujourdhui'),
      ('b fiche de classe', 'classe-g1'),
      ('c cahier', 'cahier'),
      ('d accueil famille', 'accueil-famille'),
    ]) {
      testWidgets('SALF-03${cas.$1[0]} : depuis ${cas.$1.substring(2)}', (
        WidgetTester tester,
      ) async {
        await quitterEleve(tester, '/origine-test/${cas.$2}');
        expect(find.text('origine ${cas.$2}'), findsOneWidget);
        expect(find.text('accueil eleve'), findsNothing);
      });
    }

    testWidgets('SALF-03e : sans retour, la racine du role', (
      WidgetTester tester,
    ) async {
      await quitterEleve(tester, null);
      expect(find.text('accueil eleve'), findsOneWidget);
    });

    for (final String invalide in <String>[
      'https://evil.example/x',
      '//evil.example',
      Routes.salle,
    ]) {
      testWidgets('SALF-03f : retour invalide « $invalide » ignore', (
        WidgetTester tester,
      ) async {
        await quitterEleve(tester, invalide);
        expect(find.text('accueil eleve'), findsOneWidget);
      });
    }

    testWidgets('SALF-03g : l enseignant va au point de fin, qui garde '
        'l origine', (WidgetTester tester) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
        retour: '/origine-test/classe-g1',
      );
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.seance.sortir).last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text(t.salle.fin.enseignant.ouvrirCahier),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.fin.enseignant.ouvrirCahier));
      await tester.pumpAndSettle();
      expect(find.text('cahier de $_seance'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('talon-retour')))
            .data,
        'retour /origine-test/classe-g1',
      );
    });

    // H19-F (S1-04) : l'adulte, tuteur de sa famille et eleve de sa propre
    // classe, entre depuis son espace d'eleve. La seance finie, « Retour a la
    // Classe » le menait a `/tc/groupes`, que le routeur change en accueil de
    // la famille : il sortait de son espace sans l'avoir demande.
    for (final String origine in <String>[
      Routes.eleveAdulte,
      Routes.eleveFinances,
    ]) {
      testWidgets('S1-04 : seance finie, « Retour a la Classe » reste dans '
          'l espace eleve ($origine)', (WidgetTester tester) async {
        final _MoteurFermeture moteur = _MoteurFermeture();
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.guardian,
          ),
          retour: origine,
        );
        moteur.poser(EtatSalle.connecte);
        await tester.pumpAndSettle();
        moteur.salleFermee = true;
        moteur.poser(EtatSalle.echec);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.salle.fin.retourClasse));
        await tester.pumpAndSettle();
        expect(find.text('ma classe adulte'), findsOneWidget);
        expect(find.text('classes eleve'), findsNothing);
      });
    }

    testWidgets('S1-04 : hors de l espace adulte, « Retour a la Classe » '
        'garde les Classes', (WidgetTester tester) async {
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
        retour: Routes.tcGroupes,
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.salleFermee = true;
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.fin.retourClasse));
      await tester.pumpAndSettle();
      expect(find.text('classes eleve'), findsOneWidget);
    });

    testWidgets('26/12/2026 : le parent ouvre la salle pour son enfant, la '
        'presence lue est celle de l enfant', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        eleveId: 'e1',
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.guardian,
          presence: FauxServicePresence(
            lignes: <PresenceParticipant>[
              _presence(
                EtatPresence.presente,
                profilId: 'e1',
                prenom: 'Yasmine',
                entreLe: DateTime.now(),
              ),
            ],
          ),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      expect(find.text(t.presence.inconnu), findsNothing);
    });

    test('SALF-03h : les huit entrees en salle passent `retour`', () {
      const List<String> appelants = <String>[
        'lib/features/journee/journee_page.dart',
        'lib/features/accueil_eleve/accueil_eleve_page.dart',
        'lib/features/accueil_eleve/accueil_eleve_selon_presentation.dart',
        'lib/features/point_seance/point_seance_page.dart',
        'lib/features/fiche_groupe/fiche_groupe_page.dart',
        'lib/features/classe_tuteur/rejoindre_avec_eleve.dart',
        'lib/features/salle_seance/barre_seance_en_direct.dart',
        'lib/features/controleur/controle_page.dart',
      ];
      for (final String f in appelants) {
        final String source = File(f).readAsStringSync();
        expect(
          RegExp(
            r'extra: BilletSalle\([\s\S]{0,500}?retour: (cheminCourant|cheminRetourValide)',
          ).hasMatch(source),
          isTrue,
          reason: f,
        );
      }
    });
  });
  group('L entree en salle, dans ses trois temps', () {
    testWidgets('le pre-vol precede la demande de jeton', (
      WidgetTester tester,
    ) async {
      // Une salle qui echoue APRES etre entree laisse deux personnes dedans
      // dont l'une est muette sans savoir pourquoi. L'ordre est donc une
      // exigence, pas un detail d'implementation.
      final FauxServicePreVol preVol = FauxServicePreVol(
        microDisponible: false,
      );
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );

      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: FauxMoteurSalle(),
          preVol: preVol,
        ),
      );

      expect(preVol.verifications, 1);
      expect(video.demandes, isEmpty);
      expect(find.text(t.salle.refusMateriel), findsOneWidget);
    });

    // Le micro n'est exige que de qui parle.
    testWidgets('un controleur sans micro entre, et lit sa zone de controle', (
      WidgetTester tester,
    ) async {
      final FauxServicePreVol preVol = FauxServicePreVol(
        microDisponible: false,
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('masked_controller')),
          moteur: moteur,
          preVol: preVol,
          role: AppRole.controller,
        ),
      );

      expect(find.text(t.salle.refusMateriel), findsNothing);
      expect(moteur.entrees.length, 1);
      // Aucune demande de permission injustifiee : il n'ouvrira aucun micro.
      expect(preVol.verifications, 0);
      expect(find.text(t.salle.bandeauControle), findsOneWidget);
      expect(find.text(t.salle.quitter), findsOneWidget);
    });

    testWidgets(
      'tuteur temoin et administration en observation entrent muets',
      (WidgetTester tester) async {
        for (final (AppRole compte, String jeton) in <(AppRole, String)>[
          (AppRole.guardian, 'guardian_observer'),
          (AppRole.admin, 'admin_masked'),
        ]) {
          final FauxMoteurSalle moteur = FauxMoteurSalle();
          await _monterSalle(
            tester,
            surcharges: _surcharges(
              video: FauxServiceVideo(acces0: _acces(jeton)),
              moteur: moteur,
              preVol: FauxServicePreVol(microDisponible: false),
              role: compte,
            ),
          );
          expect(find.text(t.salle.refusMateriel), findsNothing, reason: jeton);
          expect(moteur.entrees.length, 1, reason: jeton);
        }
      },
    );

    testWidgets(
      'enseignant, eleve et administration qui parle restent bloques',
      (WidgetTester tester) async {
        for (final (AppRole compte, AccesSalle acces)
            in <(AppRole, AccesSalle)>[
              (AppRole.teacher, _acces('teacher')),
              (AppRole.student, _acces('student')),
              (AppRole.admin, _acces('admin_visible', voix: true)),
            ]) {
          final FauxMoteurSalle moteur = FauxMoteurSalle();
          await _monterSalle(
            tester,
            surcharges: _surcharges(
              video: FauxServiceVideo(acces0: acces),
              moteur: moteur,
              preVol: FauxServicePreVol(microDisponible: false),
              role: compte,
            ),
          );
          expect(
            find.text(t.salle.refusMateriel),
            findsOneWidget,
            reason: acces.role,
          );
          expect(moteur.entrees, isEmpty, reason: acces.role);
        }
      },
    );

    testWidgets('rien ne publie a l entree, pour aucun role', (
      WidgetTester tester,
    ) async {
      // Vrai pour tous les roles. » Le moteur ne doit donc recevoir aucun
      // reglage tant que personne n'a touche l'ecran.
      for (final String role in <String>[
        'teacher',
        'student',
        'guardian_observer',
        'masked_controller',
      ]) {
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces(role, camera: true)),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
        );

        expect(moteur.entrees.length, 1, reason: role);
        expect(moteur.microDemande, isEmpty, reason: role);
        expect(moteur.cameraDemandee, isEmpty, reason: role);
      }
    });

    testWidgets(
      'le bandeau permanent est la pour les trois roles participants',
      (WidgetTester tester) async {
        // La meme ligne, inchangee, quel que soit le role et que la visite de
        // controle ait lieu ou non. Elle s'adresse aux participants ; le
        // controleur, qui EST la visite, ne la voit pas (teste dans le groupe
        // de l'invisibilite du controleur).
        for (final String role in <String>[
          'teacher',
          'student',
          'guardian_observer',
        ]) {
          await _monterSalle(
            tester,
            surcharges: _surcharges(
              video: FauxServiceVideo(acces0: _acces(role)),
              moteur: FauxMoteurSalle(),
              preVol: FauxServicePreVol(),
            ),
          );
          await _deplierProfilSiCapsule(tester);
          expect(
            find.text(t.salle.bandeauPermanent),
            findsOneWidget,
            reason: role,
          );
        }
      },
    );
  });

  group('Les commandes suivent le jeton, jamais le mode d interface', () {
    testWidgets('un eleve dont la camera est interdite n a pas le bouton', (
      WidgetTester tester,
    ) async {
      // Il n'est pas grise : il n'existe pas. Un bouton visible mais inactif
      // invite a appuyer dessus, son absence ne pose pas la question.
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
        mode: InterfaceMode.enfant,
      );

      expect(_commande(t.salle.ouvrirMicro), findsOneWidget);
      expect(_commande(t.salle.ouvrirCamera), findsNothing);
      // Le dock de la salle de seance (« Sortir de la seance »).
      expect(_commande(t.salle.seance.sortir), findsOneWidget);
    });

    testWidgets('un eleve autorise a sa camera, meme en mode enfant', (
      WidgetTester tester,
    ) async {
      // Le nombre de commandes decoule du JETON.
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student', camera: true)),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
        mode: InterfaceMode.enfant,
      );

      // L'enfant en Interface guidee n'a que le micro et quitter, meme avec la
      // camera autorisee.
      expect(_commande(t.salle.ouvrirCamera), findsNothing);
    });

    testWidgets(
      'D14 : un refus de camera dit sa cause, sans la phrase du navigateur',
      (WidgetTester tester) async {
        // Le directeur a touche « Camera » cinquante fois sans que rien ne se
        // passe : l'echec ne doit plus etre silencieux (K-59).
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreurCamera = StateError(
            'NotReadableError: Could not start video source',
          );
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student', camera: true)),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
        );

        await tester.tap(_commande(t.salle.ouvrirCamera));
        await tester.pumpAndSettle();

        expect(moteur.cameraDemandee, <bool>[true]);
        expect(find.text(t.salle.cameraEchec), findsOneWidget);
        expect(find.text(t.salle.cameraEchecOccupee), findsOneWidget);
        // La phrase technique du navigateur ne s'affiche plus a l'eleve (elle
        // part a la supervision) ; la cause probable et quoi faire restent.
        expect(find.textContaining('NotReadableError'), findsNothing);
        expect(find.textContaining('Could not start'), findsNothing);

        // Un essai qui aboutit efface le message.
        moteur.erreurCamera = null;
        await tester.tap(_commande(t.salle.ouvrirCamera));
        await tester.pumpAndSettle();
        expect(find.text(t.salle.cameraEchec), findsNothing);
      },
    );

    testWidgets('Lot salle 3 : le message de la camera se ferme, et revient '
        'si un nouvel essai echoue', (WidgetTester tester) async {
      // Une croix « Fermer », cible de 48, le ferme.
      final FauxMoteurSalle moteur = FauxMoteurSalle()
        ..erreurCamera = StateError(
          'NotFoundError: Requested device not found',
        );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student', camera: true)),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      await tester.tap(_commande(t.salle.ouvrirCamera));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.cameraEchecAbsente), findsOneWidget);

      const Key croix = ValueKey<String>('salle-erreur-camera-fermer');
      final SemanticsHandle semantique = tester.ensureSemantics();
      expect(find.bySemanticsLabel(t.commun.fermer), findsOneWidget);
      semantique.dispose();
      final Size cible = tester.getSize(find.byKey(croix));
      expect(cible.width, greaterThanOrEqualTo(48));
      expect(cible.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byKey(croix));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.cameraEchec), findsNothing);

      // Un nouvel essai qui echoue encore : le message revient.
      await tester.tap(_commande(t.salle.ouvrirCamera));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.cameraEchec), findsOneWidget);
    });

    testWidgets('Lot salle 3 : sans camera, l appui dit la phrase existante '
        'sans rien demander au navigateur', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student', camera: true)),
          moteur: moteur,
          preVol: FauxServicePreVol(cameraDisponible: false),
        ),
      );
      // A l'entree, rien n'est tente.
      expect(moteur.cameraDemandee, isEmpty);
      expect(find.text(t.salle.cameraEchec), findsNothing);

      await tester.tap(_commande(t.salle.ouvrirCamera));
      await tester.pumpAndSettle();
      expect(moteur.cameraDemandee, isEmpty);
      expect(find.text(t.salle.cameraEchecAbsente), findsOneWidget);
      expect(find.textContaining('Message du navigateur'), findsNothing);
    });

    // Revue de la PR 59 : le drapeau « aucune camera » ne survit pas a une
    // nouvelle entree ; une camera branchee entre-temps s'allume.
    testWidgets('camera absente, sortie, camera branchee, retour : la camera '
        's allume, la phrase ne revient pas', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServicePreVol preVol = FauxServicePreVol(
        cameraDisponible: false,
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student', camera: true)),
          moteur: moteur,
          preVol: preVol,
        ),
      );
      await tester.tap(_commande(t.salle.ouvrirCamera));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.cameraEchecAbsente), findsOneWidget);

      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(_sortieQuitter);
      await tester.pumpAndSettle();
      preVol.cameraDisponible = true;
      await tester.tap(find.byKey(ResultatSeance.revenirKey));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.cameraEchecAbsente), findsNothing);

      await tester.tap(_commande(t.salle.ouvrirCamera));
      await tester.pumpAndSettle();
      expect(moteur.cameraDemandee, <bool>[true]);
      expect(find.text(t.salle.cameraEchecAbsente), findsNothing);
    });

    testWidgets('Lot salle 3 (reseau) : salle ouverte puis deconnexion : '
        '« connexion perdue », et Reessayer redemande un jeton', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      expect(video.demandes, hasLength(1));
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      // Deconnexion definitive (reseau, serveur) : le moteur passe en echec.
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.perdue), findsOneWidget);
      expect(find.text(t.salle.secours.echec), findsOneWidget);
      // Jamais « La salle n'a pas pu s'ouvrir » : elle etait ouverte.
      expect(find.text(t.salle.refusReseau), findsNothing);
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();
      expect(video.demandes, hasLength(2), reason: 'un nouveau jeton');
      expect(find.text(t.salle.perdue), findsNothing);
    });

    testWidgets('FN-024 : connexion perdue apres la fin prevue ; le serveur '
        'dit la seance terminee : « Seance terminee » et son heure', (
      WidgetTester tester,
    ) async {
      final DateTime fin = DateTime.now().toUtc().subtract(
        const Duration(minutes: 20),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          bornesSalleProvider.overrideWith(
            (Ref _, CleBornesSalle _) => BornesChrono(
              debutUtc: fin.subtract(const Duration(hours: 1)),
              finPrevueUtc: fin,
            ),
          ),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      // La salle a ferme : le serveur refuse le jeton, avec son motif.
      video
        ..motifARefuser = MotifRefusSalle.acces
        ..detailARefuser = DetailRefusSalle(
          motif: MotifServeurSalle.terminee,
          finUtc: fin,
          graceMinutes: 15,
        );
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(video.demandes, hasLength(2), reason: 'le jeton redemande');
      expect(find.byType(ResultatSeance), findsOneWidget);
      expect(find.text(t.salle.fin.titre), findsOneWidget);
      // Sans fuseau de profil lu (ce test), l'heure est celle de l'appareil, et
      // la phrase le dit.
      expect(
        find.text(
          t.salle.fin.phraseHeure(heure: heureDeLAppareil(fin.toLocal())),
        ),
        findsOneWidget,
      );
      expect(find.text(t.tuteur.accueil.heureAppareil), findsOneWidget);
      expect(find.text(t.salle.perdue), findsNothing);
    });

    testWidgets('revue adverse finale (4) : appareil en retard de 10 min, '
        'connexion perdue apres la fin prevue (heure du serveur) : le serveur '
        'est interroge, « Seance terminee »', (WidgetTester tester) async {
      // L'appareil croit la fin dans cinq minutes ; l'heure du serveur (le
      // chrono ancre) la dit passee depuis cinq minutes.
      final DateTime appareil = DateTime.now().toUtc();
      final DateTime fin = appareil.add(const Duration(minutes: 5));
      final DateTime serveur = appareil.add(const Duration(minutes: 10));
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          horlogeChronoProvider.overrideWithValue(() => serveur),
          bornesSalleProvider.overrideWith(
            (Ref _, CleBornesSalle _) => BornesChrono(
              debutUtc: fin.subtract(const Duration(hours: 1)),
              finPrevueUtc: fin,
            ),
          ),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      video
        ..motifARefuser = MotifRefusSalle.acces
        ..detailARefuser = DetailRefusSalle(
          motif: MotifServeurSalle.terminee,
          finUtc: fin,
          graceMinutes: 0,
        );
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(video.demandes, hasLength(2), reason: 'le jeton redemande');
      expect(find.byType(ResultatSeance), findsOneWidget);
      expect(find.text(t.salle.fin.titre), findsOneWidget);
      expect(find.text(t.salle.perdue), findsNothing);
    });

    testWidgets('HEURE-PROFIL : le fuseau du profil arrive APRES l ecran de '
        'fin ; l heure passe a celle du profil, la mention disparait', (
      WidgetTester tester,
    ) async {
      addTearDown(() => poserMonHorlogePourTest(null));
      final Completer<MonHorloge?> arrivee = Completer<MonHorloge?>();
      final DateTime fin = DateTime.now().toUtc().subtract(
        const Duration(minutes: 20),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          // Comme en production : le fournisseur pose la lecture, puis la
          // rend ; ici elle arrive tard.
          monHorlogeProvider.overrideWith((Ref _) async {
            final MonHorloge? lu = await arrivee.future;
            poserMonHorlogePourTest(lu);
            return lu;
          }),
          bornesSalleProvider.overrideWith(
            (Ref _, CleBornesSalle _) => BornesChrono(
              debutUtc: fin.subtract(const Duration(hours: 1)),
              finPrevueUtc: fin,
            ),
          ),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      video
        ..motifARefuser = MotifRefusSalle.acces
        ..detailARefuser = DetailRefusSalle(
          motif: MotifServeurSalle.terminee,
          finUtc: fin,
          graceMinutes: 15,
        );
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.byType(ResultatSeance), findsOneWidget);
      // Avant la lecture : l'heure de l'appareil, dite comme telle.
      expect(find.text(t.tuteur.accueil.heureAppareil), findsOneWidget);
      // Le profil est en Arabie saoudite (UTC+3) ; l'appareil ailleurs.
      arrivee.complete(
        MonHorloge.lire(<String, Object?>{
          'maintenant': DateTime.now().toUtc().toIso8601String(),
          'moi': <String, Object?>{
            'fuseau': 'Asia/Riyadh',
            'decalage_secondes': 10800,
          },
        }),
      );
      await tester.pumpAndSettle();
      final DateTime aRiyad = fin.add(const Duration(hours: 3));
      String deux(int n) => n.toString().padLeft(2, '0');
      expect(
        find.text(
          t.salle.fin.phraseHeure(
            heure: '${deux(aRiyad.hour)}:${deux(aRiyad.minute)}',
          ),
        ),
        findsOneWidget,
        reason: 'l heure de fin passe a celle du profil, sans mention',
      );
      expect(find.text(t.tuteur.accueil.heureAppareil), findsNothing);
    });

    testWidgets('FN-024 : connexion perdue avant la fin prevue : rien '
        'n est redemande, « connexion perdue » reste', (
      WidgetTester tester,
    ) async {
      final DateTime fin = DateTime.now().toUtc().add(
        const Duration(minutes: 20),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          bornesSalleProvider.overrideWith(
            (Ref _, CleBornesSalle _) => BornesChrono(
              debutUtc: fin.subtract(const Duration(hours: 1)),
              finPrevueUtc: fin,
            ),
          ),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(video.demandes, hasLength(1));
      expect(find.text(t.salle.perdue), findsOneWidget);
    });

    testWidgets(
      'Lot salle 3 (reseau), SALLE-UX-1216 : un echec du lien, jeton obtenu, dit '
      '« La connexion audio et video n a pas abouti »',
      (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreurEntree = StateError('lien coupe');
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
        );
        expect(find.text(t.salle.refusLienMedia), findsOneWidget);
        expect(find.text(t.salle.perdue), findsNothing);
      },
    );

    testWidgets('D14 : un allumage d entree refuse se dit sans geste', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle()
        ..erreurEntreeCamera = 'NotAllowedError: Permission denied';
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student', camera: true)),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      expect(moteur.cameraDemandee, isEmpty);
      expect(find.text(t.salle.cameraEchec), findsOneWidget);
      expect(find.text(t.salle.cameraEchecRefus), findsOneWidget);
    });

    test('D14 : la cause probable se lit dans la phrase du navigateur', () {
      expect(
        causeEchecCamera('NotAllowedError: Permission denied'),
        t.salle.cameraEchecRefus,
      );
      expect(
        causeEchecCamera('NotFoundError: Requested device not found'),
        t.salle.cameraEchecAbsente,
      );
      expect(
        causeEchecCamera('OverconstrainedError: width'),
        t.salle.cameraEchecAutre,
      );
    });

    testWidgets('observateur et controleur : ni micro ni camera', (
      WidgetTester tester,
    ) async {
      for (final String role in <String>[
        'guardian_observer',
        'masked_controller',
      ]) {
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces(role)),
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
          ),
        );
        expect(_commande(t.salle.ouvrirMicro), findsNothing, reason: role);
        expect(_commande(t.salle.ouvrirCamera), findsNothing, reason: role);
        // Le controleur sort par « Quitter » de sa zone haute.
        expect(
          role == 'masked_controller'
              ? find.text(t.salle.quitter)
              : _commande(t.salle.quitterLeCours),
          findsOneWidget,
          reason: role,
        );
      }
    });

    testWidgets('un tap sur le micro demande son ouverture au moteur', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      moteur.publier(<ParticipantSalle>[
        _personne(identite: 'p1', role: 'student', local: true),
      ]);
      await tester.pumpAndSettle();

      await tester.tap(_commande(t.salle.ouvrirMicro));
      await tester.pumpAndSettle();

      expect(moteur.microDemande, <bool>[true]);
    });
  });

  group('L invisibilite du controleur se voit a l ecran', () {
    testWidgets('son rappel est present, et ce n est pas le bandeau', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('masked_controller')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          role: AppRole.controller,
        ),
      );

      // CTRL-SALLE-1 : le rappel d'invisibilite, qui ne vit que sur cet
      // ecran-la ; la mention de l'ADR-011 s'adresse aux participants, jamais
      // au controleur lui-meme.
      expect(find.text(t.salle.bandeauControle), findsOneWidget);
      expect(find.text(t.salle.bandeauPermanent), findsNothing);
      expect(find.byType(PermanentNotice), findsNothing);
    });

    testWidgets('il lit deux personnes, et ne s y trouve pas', (
      WidgetTester tester,
    ) async {
      // Le test visuel de la fonction. La fenetre par defaut de flutter_test
      // fait 800 points de large, donc un gabarit tablette : la colonne des
      // participants y est rendue.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('masked_controller')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.controller,
        ),
      );

      moteur.publier(<ParticipantSalle>[
        _personne(
          identite: 'c1',
          role: 'masked_controller',
          nom: 'Le controleur',
          local: true,
        ),
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', camera: true),
        _personne(identite: 'e1', role: 'student', nom: 'Khadija'),
      ]);
      await tester.pumpAndSettle();

      expect(find.text(t.presence.titre), findsOneWidget);
      expect(find.text('Omar'), findsWidgets);
      expect(find.text('Khadija'), findsWidgets);
      expect(find.text('Le controleur'), findsNothing);
      expect(find.text(t.salle.vousMeme), findsNothing);
    });

    testWidgets('l enseignant, lui, figure dans sa propre liste', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Khadija'),
      ]);
      await tester.pumpAndSettle();
      await _ouvrirPresence(tester);

      expect(find.text(t.salle.vousMeme), findsWidgets);
      expect(find.text('Khadija'), findsWidgets);
    });
  });

  group('Ce que la salle dit quand on y est seul', () {
    testWidgets('l eleve attend son professeur, nomme comme tel', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );

      expect(find.text(t.salle.seulEnseignant), findsOneWidget);
      expect(find.text(t.salle.seulEleve), findsNothing);
    });

    testWidgets('l enseignant attend son eleve', (WidgetTester tester) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      expect(find.text(t.salle.seulEleve), findsOneWidget);
    });

    // Un depart ne se dit que quand la base l'a lu (31/12/2026) : avant, une
    // simple coupure s'affichait « a quitté la salle », puis changeait.
    for (final (String nom, EtatPresence etat) in <(String, EtatPresence)>[
      ('la base dit la sortie : parti', EtatPresence.sortie),
      ('la base n\'en dit rien : connexion perdue', EtatPresence.enAttente),
    ]) {
      testWidgets('l eleve n est plus dans la salle ($nom), jamais « personne '
          'n est encore arrive »', (WidgetTester tester) async {
        final bool parti = etat == EtatPresence.sortie;
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        final FauxServicePresence presence = FauxServicePresence();
        PresenceParticipant ligne(EtatPresence e) => PresenceParticipant(
          profilId: 'e1',
          role: 'student',
          prenom: 'Khadija',
          identifiantImmuable: 'RA-26-0001',
          etat: e,
          consolide: false,
        );
        presence.lignes = <PresenceParticipant>[ligne(EtatPresence.enAttente)];
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
            presence: presence,
          ),
        );
        moteur.publier(<ParticipantSalle>[
          _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
          _personne(identite: 'e1', role: 'student', nom: 'Khadija'),
        ]);
        await tester.pump(const Duration(seconds: 1));
        presence.lignes = <PresenceParticipant>[ligne(etat)];
        final int lectures = presence.demandes.length;
        moteur.publier(<ParticipantSalle>[
          _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        ]);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        // La presence se relit au depart, sans attendre les 20 secondes.
        expect(presence.demandes.length, greaterThan(lectures));
        expect(
          find.text(t.salle.seulEleveInterrompu),
          parti ? findsNothing : findsWidgets,
        );
        expect(find.text(t.salle.seulEleve), findsNothing);
        expect(find.text(t.salle.pancarte.elevesPasEncore), findsNothing);
        expect(
          find.text(t.salle.dynamique.departPrenom(prenom: 'Khadija')),
          parti ? findsWidgets : findsNothing,
        );
      });
    }

    testWidgets('un lien degrade se dit en mots, jamais en couleur seule', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      moteur.publierQualite(QualiteLien.mediocre);
      await tester.pumpAndSettle();

      // Une seule fois, dans l'ile ; la camera locale coupee par le repli
      // audio, c'est la phrase de l'image coupee qui le dit (la plus precise),
      // sans bandeau.
      expect(find.text(t.salle.videoSuspendue), findsOneWidget);
      expect(find.text(t.salle.secours.reseauFaible), findsNothing);
    });

    testWidgets('une reconnexion n est pas une absence', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      moteur.poser(EtatSalle.reconnexion);
      await tester.pumpAndSettle();

      // La salle reste montee, le bandeau reste la, et l'ecran le dit, une
      // seule fois, dans l'ile.
      expect(find.text(t.salle.secours.reconnexion), findsOneWidget);
      expect(find.text(t.salle.bandeauPermanent), findsOneWidget);
      expect(find.text(t.salle.refusReseau), findsNothing);
    });

    testWidgets('un lien instable porte son mot, et garde les commandes', (
      WidgetTester tester,
    ) async {
      // Le quatrieme des cinq etats du protocole. **Un etat ne se dit jamais
      // par la couleur seule** (invariant J7) : la pastille porte un libelle, et
      // la seance continue -- le micro reste utilisable.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      moteur
        ..publier(<ParticipantSalle>[
          _personne(identite: 'p1', role: 'student', local: true),
        ])
        ..poser(EtatSalle.instable);
      await tester.pumpAndSettle();

      expect(find.text(t.salle.secours.reseauFaible), findsOneWidget);
      await tester.tap(_commande(t.salle.ouvrirMicro));
      await tester.pumpAndSettle();
      expect(moteur.microDemande, <bool>[true]);
    });

    testWidgets('un retablissement se dit, plutot que de se taire', (
      WidgetTester tester,
    ) async {
      // Le cinquieme etat. Quelqu'un qui a vu « Reconnexion » a besoin de lire
      // qu'elle a abouti : sans mot de fin, il reste a se demander si le cours
      // l'entend.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      moteur.poser(EtatSalle.reconnexion);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.secours.reconnexion), findsOneWidget);

      moteur.poser(EtatSalle.retabli);
      await tester.pumpAndSettle();

      expect(find.text(t.salle.secours.retablie), findsOneWidget);
      expect(find.text(t.salle.secours.reconnexion), findsNothing);
      expect(find.text(t.salle.bandeauPermanent), findsOneWidget);
    });
  });

  group('La scene tient un groupe, pas seulement un duo', () {
    testWidgets('six participants tiennent sur un telephone, sans rognage', (
      WidgetTester tester,
    ) async {
      // **Le pivot du 19 septembre 2026 mesure a l'ecran.** La version
      // precedente posait les vignettes dans une `Row` non defilante de 96
      // points chacune : six participants demandaient 624 points contre 390 de
      // large. Le debordement etait certain, et il n'etait pas theorique -- il
      // faisait deja echouer un test a deux personnes.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      moteur.publier(<ParticipantSalle>[
        _personne(
          identite: 't1',
          role: 'teacher',
          nom: 'Omar',
          local: true,
          camera: true,
        ),
        for (int i = 1; i <= 5; i++)
          _personne(identite: 'e$i', role: 'student', nom: 'Élève $i'),
      ]);
      await tester.pumpAndSettle();

      // Aucune exception de rendu : `pumpAndSettle` les leve, un debordement
      // compris. Et les cinq eleves sont tous a l'ecran, aucun rogne.
      for (int i = 1; i <= 5; i++) {
        expect(find.text('Élève $i'), findsWidgets, reason: 'Élève $i');
      }
      final Size ecran = tester.view.physicalSize;
      for (final Element cadre in find.byType(AvatarTile).evaluate()) {
        final RenderBox boite = cadre.renderObject! as RenderBox;
        final Offset coin = boite.localToGlobal(Offset.zero);
        expect(coin.dx, greaterThanOrEqualTo(0));
        expect(coin.dx + boite.size.width, lessThanOrEqualTo(ecran.width));
      }
    });

    testWidgets('a deux, l autre occupe toujours le cadre entier', (
      WidgetTester tester,
    ) async {
      // La raison pedagogique de l'ADR-001 tient toujours a deux : les makharij
      // se lisent sur une bouche, pas sur une mosaique. La galerie ne s'ouvre
      // qu'a partir de deux distants.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Khadija'),
      ]);
      await tester.pumpAndSettle();

      expect(find.byType(GridView), findsNothing);
      expect(find.text('Khadija'), findsWidgets);
    });
  });

  group('Le contenu presente : un pointeur, jamais du contenu', () {
    testWidgets('l enseignant publie, et son propre ecran le recoit', (
      WidgetTester tester,
    ) async {
      // Le presentateur lit son contenu par le MEME flux que la classe : un seul
      // chemin de rendu, donc aucune divergence entre ce qu'il croit montrer et
      // ce qui est montre.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      await moteur.presenterContenu(_contenu());
      await tester.pumpAndSettle();

      expect(moteur.contenusPresentesDemandes.length, 1);
      // Le flux rejoue le dernier contenu a tout abonne : c'est donc bien par
      // lui que le presentateur lit ce qu'il vient de publier.
      final ContenuPresente vu = await moteur.contenusPresentes.first;
      expect(vu.reference, '2:255');
      expect(vu.page, 42);
    });

    testWidgets('un eleve qui tenterait de presenter est refuse en silence', (
      WidgetTester tester,
    ) async {
      // La barriere reelle est le jeton : `can_publish_data` vaut faux pour un
      // eleve, et le serveur LiveKit rejetterait le paquet. Le client refuse
      // d'abord, sans lever -- une exception n'apprendrait rien de plus que ses
      // capacites.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      await moteur.presenterContenu(_contenu());
      await tester.pumpAndSettle();

      // L'appel a bien eu lieu, et rien n'est parti : les deux faits se
      // mesurent separement, sinon un refus se confondrait avec un ecran muet.
      expect(moteur.contenusPresentesDemandes.length, 1);
      expect(moteur.dernierContenuPresente, isNull);
    });

    testWidgets('D9 : l eleve voit la page du Coran que l enseignant '
        'presente, et rien sans presentation', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          // Aucune source reelle du mushaf : la page dit qu'elle ne peut pas
          // s'afficher, et c'est le composant qui compte ici.
          policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
          pageMushafProvider.overrideWith(
            (Ref _, int _) async => throw StateError('aucune source'),
          ),
        ],
      );
      expect(find.byKey(SallePage.pageEleveKey), findsNothing);

      // Une RECEPTION, comme si l'enseignant avait tourne la page.
      moteur.publierContenu(_contenu());
      await tester.pumpAndSettle();

      final Finder page = find.byKey(SallePage.pageEleveKey);
      expect(page, findsOneWidget);
      expect(tester.widget<PageCoranSalle>(page).numero, 42);
    });

    // Revue de rework (04/12, point 6) : le point de decision. Si `SallePage`
    // cesse de passer `pourEleve: true` / `tutoie` a `PageCoranSalle` sur le
    // chemin de l'eleve, l'eleve relirait « prevenez la direction ». Deux
    // tailles : la page du telephone et celle de l'ordinateur.
    for (final (String nom, Size taille, bool mineur, String attendu)
        in <(String, Size, bool, String)>[
          (
            'telephone, vouvoiement',
            const Size(390, 844),
            false,
            'dites-le à votre enseignant',
          ),
          (
            'telephone, Interface guidee',
            const Size(390, 844),
            true,
            'dis-le à ton enseignant',
          ),
          (
            'ordinateur, vouvoiement',
            const Size(1280, 800),
            false,
            'dites-le à votre enseignant',
          ),
          (
            'ordinateur, Interface guidee',
            const Size(1280, 800),
            true,
            'dis-le à ton enseignant',
          ),
        ]) {
      testWidgets('CHARGEMENT-CODE-1 : l eleve (jamais la direction) lit une '
          'page refusee par le serveur, $nom', (WidgetTester tester) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces('student')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
            ),
            // Un mineur connu : la salle tutoie (Interface guidee).
            if (mineur) portAgeEleveProvider.overrideWithValue(_AgeMineur()),
            policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
            pageMushafProvider.overrideWith(
              (Ref _, int _) async =>
                  throw const EchecLivre(MotifEchecLivre.serveur, 'p42 : 403'),
            ),
          ],
        );
        moteur.publierContenu(_contenu());
        await tester.pumpAndSettle();

        expect(find.byKey(SallePage.pageEleveKey), findsOneWidget);
        expect(find.textContaining(attendu), findsOneWidget);
        expect(find.textContaining('direction'), findsNothing);
      });
    }

    testWidgets('S0 : sans page, la scene en grand ; la page la remplace, '
        'la vignette la rappelle', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
          pageMushafProvider.overrideWith(
            (Ref _, int _) async => throw StateError('aucune source'),
          ),
        ],
      );
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 'p1', role: 'student', local: true),
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', camera: true),
      ]);
      await tester.pumpAndSettle();

      // Rien de presente : les visages en grand, et rien a « revenir ».
      final Finder scene = find.byKey(
        const ValueKey<String>('scene-premier-plan'),
      );
      expect(scene, findsOneWidget);
      // « Revenir a la page » vit sous la grille, avec « Ouvrir le Coran » (le
      // bouton de la scene), jamais sur un visage.
      expect(find.text(t.salle.revenirALaPage), findsNothing);

      moteur.publierContenu(_contenu());
      await tester.pumpAndSettle();
      expect(scene, findsNothing);
      expect(find.byKey(SallePage.pageEleveKey), findsOneWidget);

      // Toucher la vignette remet la video en grand ; « Revenir a la page ».
      await tester.tap(find.byKey(const ValueKey<String>('vignette-en-grand')));
      await tester.pumpAndSettle();
      expect(scene, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(ActionSousLaScene.cleBouton),
          matching: find.text(t.salle.revenirALaPage),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(t.salle.revenirALaPage));
      await tester.pumpAndSettle();
      expect(find.byKey(SallePage.pageEleveKey), findsOneWidget);
    });

    testWidgets('S0 : un seul affichage, et le zoom par paliers', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
          pageMushafProvider.overrideWith(
            (Ref _, int _) async => throw StateError('aucune source'),
          ),
        ],
      );
      moteur.publierContenu(_contenu());
      await tester.pumpAndSettle();

      // B' : aucun bouton d'affichage (Support, Tableau) n'est propose.
      expect(
        find.text(t.salle.seance.commandes.affichageTableau),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('surface-feuille')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('surface-page')),
        findsOneWidget,
      );
    });

    for (final Size taille in <Size>[
      const Size(1366, 768),
      // A 1200 x 760, les fleches tiennent a cote de la page.
      const Size(1200, 760),
    ]) {
      testWidgets('S0.2 : les grandes fleches tournent la page pour la classe '
          '(${taille.width.toInt()} x ${taille.height.toInt()})', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces('teacher')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: AppRole.teacher,
            ),
            ...surchargesMadina15(page: 43),
            pageCoranProvider.overrideWith(
              (Ref _, int n) async => PageCoran(
                numero: n,
                versets: <VersetCoran>[
                  VersetCoran(
                    sourateNumero: 2,
                    numero: 1,
                    texte: 'verset',
                    pageNumero: n,
                  ),
                ],
              ),
            ),
          ],
        );
        await moteur.presenterContenu(_contenu());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('fleches-page-salle')),
          findsOneWidget,
        );
        final Rect fleches = tester.getRect(
          find.byKey(const ValueKey<String>('fleches-page-salle')),
        );
        expect(fleches.left, greaterThanOrEqualTo(0));
        expect(fleches.right, lessThanOrEqualTo(taille.width));
        await tester.tap(
          find.bySemanticsLabel(RegExp(t.salle.seance.pageSuivante)).first,
        );
        await tester.pumpAndSettle();
        expect(moteur.contenusPresentesDemandes.last.page, 43);
      });
    }

    // Directeur, 26/12/2026, sur son iPad : « le toucher pour changer de page
    // [...] marche parfois et parfois ca ne marche pas ». Debout, la page de la
    // classe se tournait au doigt ; couchee, avec ses fleches, jamais.
    Future<FauxMoteurSalle> salleIPad(WidgetTester tester, Size taille) async {
      tester.view.physicalSize = taille;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
          ...surchargesMadina15(page: 43),
          pageCoranProvider.overrideWith(
            (Ref _, int n) async => PageCoran(
              numero: n,
              versets: <VersetCoran>[
                VersetCoran(
                  sourateNumero: 2,
                  numero: 1,
                  texte: 'verset',
                  pageNumero: n,
                ),
              ],
            ),
          ),
        ],
      );
      await moteur.presenterContenu(_contenu());
      await tester.pumpAndSettle();
      return moteur;
    }

    for (final (Size taille, bool fleches) in const <(Size, bool)>[
      (Size(820, 1180), false),
      (Size(1180, 820), true),
      (Size(1024, 1366), true),
      (Size(1366, 1024), true),
    ]) {
      final String nom =
          'iPad (${taille.width.toInt()} x '
          '${taille.height.toInt()})';
      final Finder zone = find.byKey(
        fleches
            ? const ValueKey<String>('fleches-page-salle')
            : TelephonePleinEcran.clePage,
      );
      testWidgets('$nom : l enseignant tourne la page de la classe au doigt, '
          'd une fleche a l autre, un pouce pose ou non', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await salleIPad(tester, taille);
        final int depart = moteur.contenusPresentesDemandes.last.page;
        final Rect z = tester.getRect(zone);
        final double y = z.top + z.height * 0.4;
        Future<int> glisser(double x, double dx, {int ms = 200}) async {
          await tester.timedDragFrom(
            Offset(x, y),
            Offset(dx, 0),
            Duration(milliseconds: ms),
          );
          await tester.pumpAndSettle();
          return moteur.contenusPresentesDemandes.last.page;
        }

        expect(await glisser(z.center.dx - 80, 160), depart + 1);
        // Du bord : la colonne de la fleche, quand il y en a une.
        expect(await glisser(z.left + 12, 160), depart + 2);
        expect(await glisser(z.right - 12, -160), depart + 1);
        // Lent, deux centimetres.
        expect(await glisser(z.center.dx - 80, 160, ms: 1200), depart + 2);
        // Un pouce tient la tablette.
        final TestGesture pouce = await tester.startGesture(
          Offset(z.right - 14, z.top + z.height * 0.8),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(await glisser(z.center.dx - 80, 160), depart + 3);
        await pouce.up();
        await tester.pumpAndSettle();
        expect(moteur.contenusPresentesDemandes.last.page, depart + 3);
        if (fleches) {
          await tester.tap(
            find.bySemanticsLabel(RegExp(t.salle.seance.pagePrecedente)).first,
          );
          await tester.pumpAndSettle();
          expect(moteur.contenusPresentesDemandes.last.page, depart + 2);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('$nom : deux gestes coup sur coup tournent deux pages de la '
          'classe, meme quand le premier envoi dure', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await salleIPad(tester, taille);
        moteur.voirAvantEnvoi = true;
        final Rect z = tester.getRect(zone);
        final double y = z.top + z.height * 0.4;
        Future<void> vif(double dx, int ecart) async {
          await tester.timedDragFrom(
            Offset(z.center.dx - dx / 2, y),
            Offset(dx, 0),
            const Duration(milliseconds: 90),
          );
          await tester.pump(Duration(milliseconds: ecart));
        }

        int vues = moteur.contenusPresentesDemandes.length;
        List<int> parties() {
          final List<int> p = <int>[
            for (final ContenuPresente c
                in moteur.contenusPresentesDemandes.skip(vues))
              c.page,
          ];
          vues = moteur.contenusPresentesDemandes.length;
          return p;
        }

        int page = moteur.contenusPresentesDemandes.last.page;
        for (final int ecart in <int>[16, 60, 120, 200, 300]) {
          for (final double chemin in <double>[60, 240]) {
            await vif(chemin, ecart);
            await vif(chemin, ecart);
            await tester.pumpAndSettle();
            expect(parties(), <int>[
              page + 1,
              page + 2,
            ], reason: '$chemin, $ecart ms');
            await vif(chemin, ecart);
            await vif(-chemin, ecart);
            await tester.pumpAndSettle();
            page += 2;
            expect(parties(), <int>[
              page + 1,
              page,
            ], reason: 'aller et retour, $chemin, $ecart ms');
          }
        }

        final Completer<void> envoi = moteur.presentationEnAttente =
            Completer<void>();
        await vif(160, 60);
        await vif(160, 60);
        await vif(160, 400);
        expect(parties(), <int>[page + 1], reason: 'un seul envoi a la fois');
        moteur.presentationEnAttente = null;
        envoi.complete();
        await tester.pumpAndSettle();
        expect(parties(), <int>[page + 3], reason: 'le dernier part ensuite');
        expect(tester.takeException(), isNull);
      });

      testWidgets('$nom : ecrire, agrandir la page ou descendre du doigt ne '
          'tourne pas la page de la classe', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await salleIPad(tester, taille);
        final int depart = moteur.contenusPresentesDemandes.last.page;
        // La page change de place quand la palette du stylet s'ouvre.
        Rect page() => tester.getRect(find.byKey(PageCoranSalle.cle));
        Future<void> glisser(Offset chemin) async {
          await tester.timedDragFrom(
            page().center - chemin / 2,
            chemin,
            const Duration(milliseconds: 200),
          );
          await tester.pumpAndSettle();
        }

        for (final Offset chemin in const <Offset>[
          Offset(0, 300),
          Offset(40, 300),
          Offset(-40, -300),
          Offset(90, 300),
        ]) {
          await glisser(chemin);
          expect(
            moteur.contenusPresentesDemandes.last.page,
            depart,
            reason: '$chemin',
          );
        }

        // Le stylet en main, le doigt ecrit.
        final ProviderContainer salle = ProviderScope.containerOf(
          tester.element(find.byType(SalleSeance)),
        );
        salle.read(etatOutilsProvider.notifier).choisirOutil(OutilDock.stylet);
        await tester.pumpAndSettle();
        await glisser(const Offset(200, 0));
        expect(moteur.contenusPresentesDemandes.last.page, depart);
        expect(<TraitVectoriel>[
          for (final AnnotationLayer c in (salle.read(
            portAnnotationsProvider,
          ) as AnnotationsMemoire).couches)
            ...c.traits,
        ], hasLength(1));
        salle.read(etatOutilsProvider.notifier).relacherOutil();
        await tester.pumpAndSettle();

        // Deux doigts qui s'ecartent agrandissent la page ; ensuite, le doigt
        // la deplace.
        final Rect avant = page();
        final TestGesture a = await tester.startGesture(avant.center);
        final TestGesture b = await tester.startGesture(
          avant.center + const Offset(40, 0),
        );
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          await a.moveBy(const Offset(-8, 0));
          await b.moveBy(const Offset(8, 0));
        }
        await a.up();
        await b.up();
        await tester.pumpAndSettle();
        final Rect agrandie = page();
        expect(agrandie.height, greaterThan(avant.height * 1.5));
        expect(moteur.contenusPresentesDemandes.last.page, depart);
        await glisser(const Offset(-160, 0));
        expect(page().left, lessThan(agrandie.left - 50));
        expect(moteur.contenusPresentesDemandes.last.page, depart);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (String role, AppRole appRole, bool diffuse)
        in <(String, AppRole, bool)>[
          ('teacher', AppRole.teacher, true),
          ('student', AppRole.student, false),
        ]) {
      testWidgets('S1 : /salle branche la synchronisation de l ecriture '
          '($role)', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces(role)),
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: appRole,
            ),
            policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
            pageMushafProvider.overrideWith(
              (Ref _, int _) async => throw StateError('aucune source'),
            ),
          ],
        );
        moteur.publierContenu(_contenu());
        await tester.pumpAndSettle();

        final ProviderContainer salle = ProviderScope.containerOf(
          tester.element(find.byType(SalleSeance)),
        );
        // Le depot de la seance est en memoire ; l'enseignant diffuse, pas
        // l'eleve (jeton sans `can_publish_data`).
        expect(salle.read(portAnnotationsProvider), isA<AnnotationsMemoire>());
        expect(
          salle.read(diffusionEcritureProvider) != null,
          diffuse,
          reason: role,
        );
      });
    }

    testWidgets('S0.3 : le bouton Tableau ouvre la feuille pour la classe, '
        'puis rend la page', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
          policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
          pageMushafProvider.overrideWith(
            (Ref _, int _) async => throw StateError('aucune source'),
          ),
        ],
      );
      await moteur.presenterContenu(_contenu());
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('surface-page')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('surface-feuille')),
        findsOneWidget,
      );
      // L'infobulle dit l'etat, puis la touche (« Tableau ouvert (touche T) »).
      expect(
        find.byTooltip(
          RegExp('^${RegExp.escape(t.salle.seance.tableauOuvert)}'),
        ),
        findsOneWidget,
      );
      // L'ouverture part a la classe, sur le canal fiable.
      expect(moteur.donneesPubliees.last.fiable, isTrue);

      await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('surface-page')),
        findsOneWidget,
      );
    });

    test('S0 : les paliers du zoom, 100 a 200 %', () {
      expect(palierSuivant(1), 1.25);
      expect(palierSuivant(1.5), 2);
      expect(palierSuivant(2), isNull);
      expect(palierPrecedent(1), isNull);
      expect(palierPrecedent(1.25), 1);
      expect(zoomBorne(3), 2);
      expect(zoomBorne(0.5), 1);
    });

    testWidgets('un abonne tardif retrouve la page ouverte', (
      WidgetTester tester,
    ) async {
      // **L'exigence de reconnexion sans perte d'etat pedagogique.** Un ecran
      // remonte au milieu d'une seance -- rotation, retour de veille -- doit
      // retrouver la page, et pas attendre que l'enseignant la tourne a nouveau.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      moteur.publierContenu(_contenu());
      // Le passage de la classe a la page dure plus que le delai du squelette,
      // et la page de ce test ne se charge jamais (son squelette boucle) : on
      // laisse passer le passage, sans attendre le repos.
      await tester.pump();
      await tester.pump(AppMouvement.deplacementEntree);

      // L'abonnement arrive APRES la publication, et il recoit quand meme.
      final ContenuPresente vu = await moteur.contenusPresentes.first;

      expect(vu.reference, '2:255');
      expect(vu.page, 42);
    });
  });

  group('Les impasses, une par cause', () {
    testWidgets('la video non branchee ne se reessaye pas', (
      WidgetTester tester,
    ) async {
      // C'est l'etat de la production tant qu'aucun trousseau LiveKit n'est
      // pose : `create-room-token` repond 503, et l'ecran doit le dire sans
      // envoyer l'usager chercher la faute sur son appareil.
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(
            motifARefuser: MotifRefusSalle.videoNonConfiguree,
          ),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );

      expect(find.text(t.salle.refusConfiguration), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsNothing);
      expect(find.text(t.salle.retourAccueil), findsOneWidget);
      // Une impasse n'est pas une salle : rien n'y est enregistre, donc le
      // bandeau n'a rien a y annoncer.
      expect(find.text(t.salle.bandeauPermanent), findsNothing);
    });

    testWidgets('un refus d acces ne dit pas pourquoi, et c est voulu', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(motifARefuser: MotifRefusSalle.acces),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );

      expect(find.text(t.salle.refusAcces), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsNothing);
    });

    // A qui avait droit a la salle, le serveur dit pourquoi elle est fermee,
    // avec ses heures.
    final DateTime finServeur = DateTime.utc(2026, 11, 1, 18);
    for (final (DetailRefusSalle detail, String titre, String phrase) cas
        in <(DetailRefusSalle, String, String)>[
          (
            DetailRefusSalle(
              motif: MotifServeurSalle.terminee,
              finUtc: finServeur,
              graceMinutes: 15,
            ),
            t.salle.fin.titre,
            t.salle.refusTerminee(heure: DepuisSalle.heure(finServeur)),
          ),
          (
            const DetailRefusSalle(motif: MotifServeurSalle.annulee),
            t.salle.refusAcces,
            t.salle.refusAnnulee,
          ),
          // Le titulaire ecarte lit la vraie raison, jamais « la salle s'ouvre
          // peu avant l'heure du cours ».
          (
            DetailRefusSalle(
              motif: MotifServeurSalle.accesPerdu,
              finUtc: finServeur,
            ),
            t.salle.refusAccesPerduTitre,
            t.salle.refusAccesPerdu,
          ),
          // Le refus dit qui est entre le premier.
          (
            DetailRefusSalle(
              motif: MotifServeurSalle.titulaireEntre,
              finUtc: finServeur,
            ),
            t.a3bis.salle.titulaireEntreTitre,
            t.a3bis.salle.titulaireEntre,
          ),
          (
            DetailRefusSalle(
              motif: MotifServeurSalle.remplacantEntre,
              finUtc: finServeur,
            ),
            t.a3bis.salle.remplacantEntreTitre,
            t.a3bis.salle.remplacantEntre,
          ),
          // Le remplacant parti qui revient lit que la seance a ete confiee a
          // un autre enseignant pendant son absence.
          (
            DetailRefusSalle(
              motif: MotifServeurSalle.confieeAutre,
              finUtc: finServeur,
            ),
            t.a3bis.salle.confieeAutreTitre,
            t.a3bis.salle.confieeAutre,
          ),
          // SNT : la seance n'a pas ete tenue, elle est reportee.
          (
            DetailRefusSalle(
              motif: MotifServeurSalle.seanceReportee,
              finUtc: finServeur,
            ),
            t.snt.salle.reporteeTitre,
            t.snt.salle.reportee,
          ),
        ]) {
      testWidgets('FN-025 : refus ${cas.$1.motif.name} : le motif et '
          'l heure du serveur', (WidgetTester tester) async {
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(
              motifARefuser: MotifRefusSalle.acces,
              detailARefuser: cas.$1,
            ),
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
          ),
        );
        expect(find.text(cas.$2), findsOneWidget);
        expect(find.text(cas.$3), findsOneWidget);
        expect(find.text(t.salle.refusAccesDetail), findsNothing);
        // Un refus ne se reessaye pas : l'heure n'aura pas change.
        expect(find.text(t.commun.reessayer), findsNothing);
      });
    }

    for (final bool mineur in const <bool>[true, false]) {
      testWidgets(
        'entree fermee, ${mineur ? 'un enfant lit la phrase de son '
                  'accueil' : 'un adulte garde la sienne'}',
        (WidgetTester tester) async {
          await _monterSalle(
            tester,
            surcharges: <Override>[
              ..._surcharges(
                video: FauxServiceVideo(
                  motifARefuser: MotifRefusSalle.acces,
                  detailARefuser: const DetailRefusSalle(
                    motif: MotifServeurSalle.accesSuspendu,
                  ),
                ),
                moteur: FauxMoteurSalle(),
                preVol: FauxServicePreVol(),
              ),
              if (mineur) portAgeEleveProvider.overrideWithValue(_AgeMineur()),
            ],
          );
          expect(
            find.text(t.argent.acces.enfantMessage),
            mineur ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(t.salle.situations.accesSuspendu),
            mineur ? findsNothing : findsOneWidget,
          );
        },
      );
    }

    // « pas encore ouverte » n'est plus une impasse. De T-20 a T-5, la salle
    // montre l'avant-salle (heure d'ouverture, essai de la camera et du micro),
    // sans aucune connexion.
    testWidgets('C1-FENETRE : pas encore ouverte ouvre l avant-salle, '
        'sans connexion', (WidgetTester tester) async {
      final DateTime ouverture = DateTime.now().toUtc().add(
        const Duration(minutes: 10),
      );
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: ouverture,
        ),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      expect(find.text(t.avantSalle.titre), findsOneWidget);
      expect(find.byKey(const Key('avant-salle-heure')), findsOneWidget);
      // Avant l'heure, aucun bouton pour entrer ; aucune impasse non plus.
      expect(find.byKey(const Key('avant-salle-rejoindre')), findsNothing);
      expect(find.text(t.salle.refusAcces), findsNothing);
      expect(find.text(t.commun.reessayer), findsNothing);
      // Une seule demande au serveur, aucune connexion a la salle.
      expect(video.demandes, hasLength(1));
      expect(moteur.etatCourant, isNot(EtatSalle.connecte));
    });

    // Revue du pilote (04/12/2026, point 6) : l'essai de la camera et du
    // micro est offert a toute personne qui arrive dans l'avant-salle (local,
    // sans risque, aucun eleve exige) : tuteur seul et direction compris.
    for (final AppRole role in <AppRole>[AppRole.guardian, AppRole.admin]) {
      testWidgets('C1-FENETRE : ${role.name} dans l avant-salle, l essai de '
          'la camera et du micro est offert', (WidgetTester tester) async {
        final FauxServiceVideo video = FauxServiceVideo(
          motifARefuser: MotifRefusSalle.acces,
          detailARefuser: DetailRefusSalle(
            motif: MotifServeurSalle.pasEncoreOuverte,
            ouvertureUtc: DateTime.now().toUtc().add(
              const Duration(minutes: 10),
            ),
          ),
        );
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: video,
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
            role: role,
          ),
        );
        expect(find.text(t.avantSalle.titre), findsOneWidget);
        // L'essai s'ouvre a l'arrivee ; sa carte est la, aucune phrase « sans
        // essai ».
        expect(find.text(t.avantSalle.essaiTitre), findsOneWidget);
        expect(find.text(t.avantSalle.introSansEssai), findsNothing);
      });
    }

    testWidgets('C1-FENETRE : billet tutoye, avant-salle tutoyee', (
      WidgetTester tester,
    ) async {
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: DateTime.now().toUtc().add(const Duration(minutes: 10)),
        ),
      );
      await _monterSalle(
        tester,
        tutoiement: true,
        surcharges: _surcharges(
          video: video,
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );
      expect(find.text(t.avantSalle.tu.intro), findsOneWidget);
      expect(find.text(t.avantSalle.intro), findsNothing);
    });

    // Relecture du pilote (03/12/2026, point 9), de bout en bout : refus
    // `pas_encore_ouverte`, avant-salle, l'heure passe, « Rejoindre la
    // salle », second jeton accorde, connecte. Le service video est un faux.
    testWidgets('C1-FENETRE : de l avant-salle a la salle, second jeton, '
        'connecte', (WidgetTester tester) async {
      final DateTime maintenant = DateTime.utc(2026, 12, 4, 15, 50);
      final DateTime zero = tester.binding.clock.now();
      DateTime horloge() =>
          maintenant.add(tester.binding.clock.now().difference(zero));
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: maintenant.add(const Duration(seconds: 40)),
        ),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          horlogeAppareilProvider.overrideWithValue(horloge),
          // L'heure du serveur se lit (sans elle : « Demander a entrer »).
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: maintenant, appareil: maintenant),
          ),
        ],
      );
      expect(find.text(t.avantSalle.titre), findsOneWidget);
      expect(find.byKey(const Key('avant-salle-rejoindre')), findsNothing);
      expect(video.demandes, hasLength(1));

      // A l'heure, le serveur accorde le jeton.
      video
        ..motifARefuser = null
        ..detailARefuser = null
        ..acces0 = _acces('student');
      await tester.pump(const Duration(seconds: 41));
      final Finder rejoindre = find.byKey(const Key('avant-salle-rejoindre'));
      expect(rejoindre, findsOneWidget);
      await tester.ensureVisible(rejoindre);
      await tester.pump();
      await tester.tap(rejoindre);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));

      expect(video.demandes, hasLength(2));
      expect(find.text(t.avantSalle.titre), findsNothing);
      expect(moteur.etatCourant, EtatSalle.connecte);
    });

    // Revue adverse : l'avant-salle compte a l'heure du SERVEUR (ancre
    // serveur), jamais a celle de l'appareil.
    Future<FauxServiceVideo> monterDecale(
      WidgetTester tester, {
      required Duration ecartAppareil,
      required Duration ouvertureDansServeur,
    }) async {
      final DateTime appareil = DateTime.now().toUtc();
      final DateTime serveur = appareil.subtract(ecartAppareil);
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: serveur.add(ouvertureDansServeur),
        ),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
          ),
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: serveur, appareil: appareil),
          ),
        ],
      );
      await tester.pump();
      return video;
    }

    testWidgets('C1-FENETRE : appareil en avance de 3 min, la salle '
        'ouvre dans 2 min au serveur : aucun « Rejoindre »', (
      WidgetTester tester,
    ) async {
      await monterDecale(
        tester,
        ecartAppareil: const Duration(minutes: 3),
        ouvertureDansServeur: const Duration(minutes: 2),
      );
      // L'appareil croit l'ouverture passee d'une minute ; le serveur non.
      expect(find.text(t.avantSalle.titre), findsOneWidget);
      expect(find.byKey(const Key('avant-salle-rejoindre')), findsNothing);
      expect(find.text(t.avantSalle.dansMinutes(n: 2)), findsOneWidget);
    });

    testWidgets('C1-FENETRE : appareil en retard de 8 min, la salle est '
        'ouverte au serveur : « Rejoindre » tout de suite', (
      WidgetTester tester,
    ) async {
      await monterDecale(
        tester,
        ecartAppareil: const Duration(minutes: -8),
        ouvertureDansServeur: const Duration(minutes: -3),
      );
      // L'appareil croit qu'il reste 5 minutes ; le serveur a ouvert.
      expect(find.byKey(const Key('avant-salle-rejoindre')), findsOneWidget);
    });

    testWidgets('C1-FENETRE : un refus apres « Rejoindre » remesure l ecart, '
        'sans reproposer le bouton entre-temps', (WidgetTester tester) async {
      // Fusion #816 + #813 : l'entree dans la salle relit deja l'heure du
      // serveur (#816), donc les mesures se comptent seulement a partir du
      // refus (le tap sur « Rejoindre »).
      bool apresRefus = false;
      int mesures = 0;
      final Completer<AncreServeur?> seconde = Completer<AncreServeur?>();
      final DateTime serveur = DateTime.now().toUtc();
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: serveur.subtract(const Duration(seconds: 1)),
        ),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
          ),
          ancreServeurMesureeProvider.overrideWith((Ref _) {
            if (!apresRefus) {
              return Future<AncreServeur?>.value(
                AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
              );
            }
            mesures++;
            return seconde.future;
          }),
        ],
      );
      await tester.pump();
      final Finder rejoindre = find.byKey(const Key('avant-salle-rejoindre'));
      expect(rejoindre, findsOneWidget);
      // Le serveur refuse encore : l'ecart etait faux.
      await tester.ensureVisible(rejoindre);
      await tester.pump();
      apresRefus = true;
      await tester.tap(rejoindre);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(video.demandes, hasLength(2));
      expect(mesures, greaterThanOrEqualTo(1));
      // Tant que la nouvelle mesure n'est pas arrivee : aucun bouton.
      expect(find.text(t.avantSalle.titre), findsOneWidget);
      expect(rejoindre, findsNothing);
      seconde.complete(
        AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
      );
      await tester.pump();
      await tester.pump();
      expect(rejoindre, findsOneWidget);
    });

    // Revue adverse finale : plusieurs appuis sur « Rejoindre la salle » ne
    // font partir qu'une entree, et seulement une fois l'essai ferme (camera et
    // micro rendus).
    Future<
      ({
        FauxServiceVideo video,
        FauxMoteurSalle moteur,
        _EssaiAttendu essai,
        _PreVolApresEssai preVol,
      })
    >
    monterSalleOuverte(WidgetTester tester) async {
      final DateTime serveur = DateTime.now().toUtc();
      final _PistesLentes pistes = _PistesLentes();
      final _EssaiAttendu essai = _EssaiAttendu(pistes);
      final _PreVolApresEssai preVol = _PreVolApresEssai(pistes);
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: serveur.subtract(const Duration(seconds: 1)),
        ),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: preVol,
            essai: essai,
          ),
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
          ),
        ],
      );
      await tester.pump();
      // Le premier refus a ouvert l'avant-salle ; le second jeton sera donne.
      expect(video.demandes, hasLength(1));
      preVol.verifications = 0;
      preVol.essaiFermeAuPreVol.clear();
      video
        ..motifARefuser = null
        ..detailARefuser = null
        ..acces0 = _acces('student');
      // L'essai s'est ouvert a l'arrivee, sans geste.
      expect(essai.ouvertures, 1);
      return (video: video, moteur: moteur, essai: essai, preVol: preVol);
    }

    Future<void> appuyerPlusieursFois(WidgetTester tester, int fois) async {
      final Finder rejoindre = find.byKey(const Key('avant-salle-rejoindre'));
      expect(rejoindre, findsOneWidget);
      await tester.ensureVisible(rejoindre);
      await tester.pump();
      for (int i = 0; i < fois; i++) {
        if (rejoindre.evaluate().isEmpty) break;
        await tester.tap(rejoindre, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets('C1-FENETRE : deux appuis rapproches, essai ouvert : une '
        'seule entree, apres la fermeture de l essai', (
      WidgetTester tester,
    ) async {
      final r = await monterSalleOuverte(tester);
      r.essai.accord.complete();
      await tester.pump();
      await tester.pump();
      await appuyerPlusieursFois(tester, 2);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      // Une seule entree est partie (verification, jeton, moteur), et l'image
      // et le micro sont rendus quand la salle s'ouvre.
      expect(r.preVol.verifications, 1);
      expect(r.video.demandes, hasLength(2));
      expect(r.moteur.entrees, hasLength(1));
      expect(r.moteur.etatCourant, EtatSalle.connecte);
      expect(r.essai.pistes.fermetures, 1);
    });

    testWidgets('C1-FENETRE : permission encore demandee et plusieurs '
        'appuis : une seule entree ; des pistes qui arrivent apres sont '
        'fermees aussitot', (WidgetTester tester) async {
      final r = await monterSalleOuverte(tester);
      // Le navigateur demande encore l'accord ; trois appuis.
      await appuyerPlusieursFois(tester, 3);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      // Une seule entree, et le moteur ne reste pas bloque sur un accord que la
      // personne n'a pas donne.
      expect(r.video.demandes, hasLength(2));
      expect(r.preVol.verifications, 1);
      expect(r.moteur.entrees, hasLength(1));
      expect(r.essai.pistes.fermetures, 0);
      // L'accord arrive apres l'entree : les pistes sont fermees tout de
      // suite, la camera ne reste jamais allumee.
      r.essai.accord.complete();
      await tester.pump();
      await tester.pump();
      expect(r.essai.ouvertures, 1);
      expect(r.essai.pistes.fermetures, 1);
      expect(r.moteur.entrees, hasLength(1));
    });

    // Revue adverse finale : avant T-20 (ouverture a plus de 15 minutes, heure
    // de l'ancre), l'etat « pas encore ouverte » avec l'heure, comme avant ce
    // lot, et non l'avant-salle.
    Future<FauxServiceVideo> monterOuvertureDans(
      WidgetTester tester,
      Duration dans,
    ) async {
      final DateTime serveur = DateTime.now().toUtc();
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: serveur.add(dans),
        ),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
          ),
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
          ),
        ],
      );
      await tester.pump();
      return video;
    }

    testWidgets('C1-FENETRE : ouverture dans 30 min, « pas encore ouverte » '
        'avec l heure, pas d avant-salle', (WidgetTester tester) async {
      await monterOuvertureDans(tester, const Duration(minutes: 30));
      expect(find.text(t.avantSalle.titre), findsNothing);
      expect(find.text(t.salle.refusAcces), findsOneWidget);
      expect(find.byKey(const Key('avant-salle-essayer')), findsNothing);
    });

    testWidgets('C1-FENETRE : ouverture dans 14 min, l avant-salle', (
      WidgetTester tester,
    ) async {
      await monterOuvertureDans(tester, const Duration(minutes: 14));
      expect(find.text(t.avantSalle.titre), findsOneWidget);
      expect(find.text(t.salle.refusAcces), findsNothing);
    });

    // Point 3 : aucune permission du micro avant T-20. L'enseignant, dont la
    // seance est servie (debut dans 40 min), n'est pas mesure avant le jeton.
    testWidgets('C1-FENETRE : avant T-20, aucun pre-vol (aucune permission '
        'du micro demandee)', (WidgetTester tester) async {
      final DateTime serveur = DateTime.now().toUtc();
      final DateTime debut = serveur.add(const Duration(minutes: 40));
      final FauxServicePreVol preVol = FauxServicePreVol();
      final FauxServiceVideo video = FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle(
          motif: MotifServeurSalle.pasEncoreOuverte,
          ouvertureUtc: debut.subtract(const Duration(minutes: 5)),
        ),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: FauxMoteurSalle(),
            preVol: preVol,
            role: AppRole.teacher,
            seancesEnseignant: <SeanceEnseignant>[
              SeanceEnseignant(
                id: _seance,
                debut: debut,
                fin: debut.add(const Duration(hours: 1)),
                statut: StatutSeance.planifiee,
                nbParticipants: 3,
                cahierDepose: false,
              ),
            ],
          ),
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
          ),
        ],
      );
      await tester.pump();
      expect(video.demandes, hasLength(1));
      expect(preVol.verifications, 0);
      expect(find.text(t.salle.refusAcces), findsOneWidget);
    });

    // La salle est une page immersive, sans bandeau hors ligne ; l'avant-salle
    // dit elle-meme qu'elle n'ouvrira pas sans reseau.
    testWidgets('C1-FENETRE : hors ligne, la phrase de l avant-salle, '
        'aucun bandeau', (WidgetTester tester) async {
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(
              motifARefuser: MotifRefusSalle.acces,
              detailARefuser: DetailRefusSalle(
                motif: MotifServeurSalle.pasEncoreOuverte,
                ouvertureUtc: DateTime.now().toUtc().add(
                  const Duration(minutes: 10),
                ),
              ),
            ),
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
          ),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
        ],
      );
      await tester.pump();
      expect(find.byKey(const Key('avant-salle-hors-ligne')), findsOneWidget);
      expect(find.byType(OfflineBanner), findsNothing);
    });

    testWidgets('FN-025 : sans motif du serveur, le refus reste generique', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(motifARefuser: MotifRefusSalle.acces),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );
      expect(find.text(t.salle.refusAcces), findsOneWidget);
      expect(find.text(t.salle.refusAccesDetail), findsOneWidget);
    });

    testWidgets('un echec de connexion se reessaye, et relance le pre-vol', (
      WidgetTester tester,
    ) async {
      final FauxServicePreVol preVol = FauxServicePreVol();
      final FauxMoteurSalle moteur = FauxMoteurSalle()
        ..erreurEntree = StateError('lien coupe');

      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: preVol,
        ),
      );

      expect(find.text(t.salle.refusLienMedia), findsOneWidget);
      expect(preVol.verifications, 1);
      // Le jeton est obtenu, la demande est donc parvenue ; l'ecran ne dit plus
      // « la demande n'est peut-etre pas parvenue ».
      expect(causesAffirmees(), findsNothing);
      expect(find.textContaining(formulationCauseProbable), findsNothing);

      moteur.erreurEntree = null;
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();

      // Reessayer reprend depuis le debut : le materiel a pu changer entre
      // temps, et un casque branche apres coup ne servirait a rien sinon.
      expect(preVol.verifications, 2);
      expect(find.text(t.salle.refusLienMedia), findsNothing);
      expect(find.text(t.salle.bandeauPermanent), findsOneWidget);
    });

    testWidgets(
      'deux jetons refuses par la salle : ce n\'est pas la connexion',
      (WidgetTester tester) async {
        for (final int statut in <int>[401, 403]) {
          final FauxMoteurSalle moteur = FauxMoteurSalle()
            ..erreurEntree = lk.ConnectException(
              'refuse',
              reason: lk.ConnectionErrorReason.NotAllowed,
              statusCode: statut,
            );
          await _monterSalle(
            tester,
            surcharges: _surcharges(
              video: FauxServiceVideo(acces0: _acces('student')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
            ),
          );
          expect(find.text(t.salle.refusEntreeDetail), findsOneWidget);
          expect(find.text(t.salle.refusReseauDetail), findsNothing);
          expect(find.text(t.commun.reessayer), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );

    // Le moteur reessaie seul la premiere connexion (immediat, 2 s, 4 s), sans
    // ecran d'echec entre deux essais ; un refus n'est jamais reessaye.
    group('ENTREE-ROBUSTE', () {
      List<Override> surcharges(FauxMoteurSalle moteur) => _surcharges(
        video: FauxServiceVideo(acces0: _acces('student')),
        moteur: moteur,
        preVol: FauxServicePreVol(),
      );

      testWidgets('(a) un essai manque puis la connexion : l eleve entre '
          'sans toucher « Reessayer »', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreursDesEssais.add(StateError('coupure'));
        await _monterSalle(
          tester,
          surcharges: surcharges(moteur),
          auRepos: false,
          images: 1,
        );
        expect(moteur.essaisFaits, 1);
        // Entre deux essais : aucun ecran d'echec.
        expect(find.text(t.salle.refusReseau), findsNothing);
        expect(find.text(t.commun.reessayer), findsNothing);

        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        expect(moteur.essaisFaits, 2);
        expect(moteur.entrees, hasLength(1));
        expect(find.text(t.salle.refusReseau), findsNothing);
        expect(find.text(t.commun.reessayer), findsNothing);
        expect(find.text(t.salle.bandeauPermanent), findsOneWidget);
        expect(
          moteur.echecsSignales,
          <({int essai, NatureEchecEntree nature, bool definitif})>[
            (essai: 1, nature: NatureEchecEntree.transport, definitif: false),
          ],
        );
      });

      testWidgets('(b) trois coupures : l ecran d echec arrive, avec '
          '« Reessayer »', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreursDesEssais.addAll(<Object>[
            StateError('premiere'),
            StateError('deuxieme'),
            StateError('troisieme'),
          ]);
        await _monterSalle(
          tester,
          surcharges: surcharges(moteur),
          auRepos: false,
          images: 1,
        );
        await tester.pump(const Duration(seconds: 2));
        expect(moteur.essaisFaits, 2);
        expect(find.text(t.commun.reessayer), findsNothing);

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        expect(moteur.essaisFaits, 3);
        expect(moteur.entrees, isEmpty);
        expect(find.text(t.salle.refusLienMedia), findsOneWidget);
        expect(find.text(t.commun.reessayer), findsOneWidget);
        expect(
          moteur.echecsSignales.map(
            (({int essai, NatureEchecEntree nature, bool definitif}) e) =>
                e.definitif,
          ),
          <bool>[false, false, true],
        );
      });

      testWidgets('(c) un refus du serveur : aucun essai de plus', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreursDesEssais.add(const EchecSalle(MotifRefusSalle.acces));
        await _monterSalle(
          tester,
          surcharges: surcharges(moteur),
          auRepos: false,
          images: 1,
        );
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();

        expect(moteur.essaisFaits, 1);
        expect(
          moteur.echecsSignales,
          <({int essai, NatureEchecEntree nature, bool definitif})>[
            (essai: 1, nature: NatureEchecEntree.refus, definitif: true),
          ],
        );
        expect(find.text(t.commun.reessayer), findsOneWidget);
      });

      testWidgets('(d) la salle quittee pendant l attente : aucun essai '
          'apres, aucune connexion fantome', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreursDesEssais.add(StateError('coupure'));
        await _monterSalle(
          tester,
          surcharges: surcharges(moteur),
          auRepos: false,
          images: 1,
        );
        expect(moteur.essaisFaits, 1);
        final int departsAvant = moteur.departs;

        // L'ecran se ferme pendant l'attente du deuxieme essai.
        await tester.pumpWidget(const SizedBox.shrink());
        expect(moteur.departs, greaterThan(departsAvant));
        await tester.pump(const Duration(seconds: 10));

        expect(moteur.essaisFaits, 1);
        expect(moteur.entrees, isEmpty);
        expect(moteur.echecsSignales, hasLength(1));
      });

      testWidgets('(e) SALLE-1B T01 : le son bloque ne montre plus aucune '
          'carte ; le premier toucher le relance en silence', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(tester, surcharges: surcharges(moteur));
        expect(find.byKey(SallePage.sonBloqueKey), findsNothing);

        // Le navigateur dit « bloque » (canPlaybackAudio faux sur Safari) :
        // ni carte, ni texte « Le son est coupe par le navigateur ».
        moteur.bloquerSon(bloque: true);
        await tester.pumpAndSettle();
        expect(find.byKey(SallePage.sonBloqueKey), findsNothing);
        expect(find.text(t.salle.sonBloque), findsNothing);

        // Un toucher n'importe ou : le son est relance, sans rien montrer.
        await tester.tapAt(const Offset(200, 300));
        await tester.pumpAndSettle();
        expect(moteur.activationsSon, 1);
        expect(find.byKey(SallePage.sonBloqueKey), findsNothing);
        expect(find.byKey(SallePage.activerSonKey), findsNothing);
      });

      testWidgets('(e2) SALLE-1B T01 : le son reellement muet apres le '
          'toucher : une pastille d\'icone seule, hors du texte ; elle part '
          'quand le son passe', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..activerSonDebloque = false;
        await _monterSalle(tester, surcharges: surcharges(moteur));
        moteur.bloquerSon(bloque: true);
        await tester.pumpAndSettle();
        expect(find.byKey(SallePage.sonBloqueKey), findsNothing);

        await tester.tapAt(const Offset(200, 300));
        await tester.pumpAndSettle();
        // Toujours muet apres le geste : l'avis se montre, petit.
        expect(find.byKey(SallePage.sonBloqueKey), findsOneWidget);
        expect(find.text(t.salle.sonBloque), findsNothing);
        final Size taille = tester.getSize(find.byKey(SallePage.activerSonKey));
        expect(taille.width, lessThanOrEqualTo(64));
        expect(taille.height, lessThanOrEqualTo(64));

        // Le son passe enfin : l'avis disparait.
        moteur.activerSonDebloque = true;
        await tester.tap(find.byKey(SallePage.activerSonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(SallePage.sonBloqueKey), findsNothing);
      });

      // Jamais un essai seul apres lui (deux appareils se chasseraient sans
      // fin) ; la salle dit « ouverte ailleurs », et seul « Reessayer » entre
      // ici.
      testWidgets('(f) le meme compte deja dans la salle ailleurs : zero '
          'nouvel essai, « ouverte ailleurs » et non « reseau »', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle()
          ..erreursDesEssais.add(const EntreeOuverteAilleurs());
        await _monterSalle(
          tester,
          surcharges: surcharges(moteur),
          auRepos: false,
          images: 1,
        );
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();

        expect(moteur.essaisFaits, 1);
        expect(
          moteur.echecsSignales,
          <({int essai, NatureEchecEntree nature, bool definitif})>[
            (
              essai: 1,
              nature: NatureEchecEntree.ouverteAilleurs,
              definitif: true,
            ),
          ],
        );
        expect(find.text(t.salle.ouverteAilleurs), findsOneWidget);
        expect(find.text(t.salle.ouverteAilleursDetail), findsOneWidget);
        expect(find.text(t.salle.refusReseau), findsNothing);

        // Seul le geste de la personne reprend la salle ici.
        await tester.tap(find.text(t.commun.reessayer));
        await tester.pumpAndSettle();
        expect(moteur.essaisFaits, 2);
        expect(moteur.entrees, hasLength(1));
      });
    });

    testWidgets('rentrer mene a la racine de son role', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(motifARefuser: MotifRefusSalle.acces),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );

      await tester.tap(find.text(t.salle.retourAccueil));
      await tester.pumpAndSettle();

      expect(find.text('accueil eleve'), findsOneWidget);
    });
  });

  group('Salle en groupe (30/10/2026)', () {
    testWidgets('l enseignant a les gestes sur un eleve de la grille ; '
        'faire sortir se confirme puis part au serveur', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxGestesSalle gestes = FauxGestesSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          gestes: gestes,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf', micro: true),
      ]);
      await tester.pumpAndSettle();

      // Un menu sur l'eleve, aucun sur l'enseignant lui-meme.
      expect(find.byKey(const ValueKey<String>('gestes-e1')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('gestes-t1')), findsNothing);

      await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
      await tester.pumpAndSettle();
      // Le micro ouvert se coupe ; la camera eteinte ne se propose pas.
      expect(
        find.text(t.salle.gestes.couperMicro(dePrenom: 'de Yusuf')),
        findsOneWidget,
      );
      expect(
        find.text(t.salle.gestes.couperCamera(dePrenom: 'de Yusuf')),
        findsNothing,
      );
      await tester.tap(find.text(t.salle.gestes.faireSortir(prenom: 'Yusuf')));
      await tester.pumpAndSettle();
      expect(
        find.text(t.salle.gestes.consequenceSortie(prenom: 'Yusuf')),
        findsOneWidget,
      );
      await tester.tap(
        find.text(t.salle.gestes.faireSortir(prenom: 'Yusuf')).last,
      );
      await tester.pumpAndSettle();
      expect(gestes.gestes, <(String, GesteSalle)>[
        ('e1', GesteSalle.faireSortir),
      ]);
    });

    testWidgets('GESTES-POINTEUR : « Faire reciter Yusuf » passe par le '
        'serveur AVANT d etre annonce a la classe, puis « Terminer la '
        'recitation » rend les micros', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxGestesSalle gestes = FauxGestesSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          gestes: gestes,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf', micro: true),
      ]);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.gestes.faireReciter(prenom: 'Yusuf')));
      await tester.pump();
      await tester.pump();
      // Le serveur a ferme les micros des camarades ; l'enseignant le lit. Dans
      // la Dynamique chrono, montre a tous.
      expect(gestes.recitations, <String?>['e1']);
      expect(
        find.descendant(
          of: find.byKey(DynamiqueChrono.cleAlerte),
          matching: find.text(
            t.salle.gestes.recitationOuverte(prenom: 'Yusuf'),
          ),
        ),
        findsOneWidget,
      );
      // Puis seulement la classe l'apprend, sur le canal fiable.
      final MessagePedagogique annonce = messageDepuisOctets(
        moteur.donneesPubliees.last.charge,
      )!;
      expect(annonce.type, typeParoleSalle);
      expect(annonce.charge['profil'], 'e1');
      expect(moteur.donneesPubliees.last.fiable, isTrue);

      await tester.pump(AppMouvement.alerteChrono);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
      await tester.pumpAndSettle();
      expect(
        find.text(t.salle.gestes.faireReciter(prenom: 'Yusuf')),
        findsNothing,
      );
      await tester.tap(find.text(t.salle.gestes.terminerRecitation));
      await tester.pump();
      await tester.pump();
      expect(gestes.recitations, <String?>['e1', null]);
      expect(find.text(t.salle.gestes.recitationTerminee), findsOneWidget);
      final MessagePedagogique fin = messageDepuisOctets(
        moteur.donneesPubliees.last.charge,
      )!;
      expect(fin.type, typeParoleSalle);
      expect(fin.charge['profil'], isNull);
      await tester.pump(AppMouvement.alerteChrono);
      await tester.pumpAndSettle();
    });

    testWidgets('GESTES-POINTEUR : le serveur ne repond pas, rien n est '
        'annonce a la classe et l enseignant lit pourquoi', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxGestesSalle gestes = FauxGestesSalle()
        ..recitationEnPanne = true;
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          gestes: gestes,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf', micro: true),
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.gestes.faireReciter(prenom: 'Yusuf')));
      await tester.pump();
      await tester.pump();
      expect(find.text(t.salle.gestes.recitationEchecTitre), findsOneWidget);
      expect(find.text(t.salle.gestes.recitationEchec), findsOneWidget);
      // Aucune recitation n'a ete dite a la classe.
      expect(
        moteur.donneesPubliees.where(
          (PaquetDonnees p) =>
              messageDepuisOctets(p.charge)?.type == typeParoleSalle,
        ),
        isEmpty,
      );
      await tester.pump(AppMouvement.annonceGesteMaintien);
      await tester.pumpAndSettle();
    });

    testWidgets('GESTES-POINTEUR : l eleve choisi n est pas dans la salle, '
        'le serveur refuse et rien ne change', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxGestesSalle gestes = FauxGestesSalle()
        ..issueRecitation = IssueRecitation.recitantAbsent;
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          gestes: gestes,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf'),
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.gestes.faireReciter(prenom: 'Yusuf')));
      await tester.pump();
      await tester.pump();
      expect(
        find.text(t.salle.gestes.recitationAbsent(prenom: 'Yusuf')),
        findsOneWidget,
      );
      expect(gestes.recitations, isEmpty);
      await tester.pump(AppMouvement.annonceGesteMaintien);
      await tester.pumpAndSettle();
    });

    testWidgets('GESTES-POINTEUR : le recitant quitte la salle, la '
        'recitation se termine d elle-meme (jamais une classe muette)', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxGestesSalle gestes = FauxGestesSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          gestes: gestes,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      final ParticipantSalle enseignant = _personne(
        identite: 't1',
        role: 'teacher',
        nom: 'Omar',
        local: true,
      );
      moteur.publier(<ParticipantSalle>[
        enseignant,
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf'),
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.gestes.faireReciter(prenom: 'Yusuf')));
      await tester.pump();
      await tester.pump();
      expect(gestes.recitations, <String?>['e1']);

      // Yusuf sort de la salle.
      moteur.publier(<ParticipantSalle>[enseignant]);
      await tester.pump();
      await tester.pump();
      expect(gestes.recitations, <String?>['e1', null]);
      expect(
        find.text(t.salle.gestes.recitationFinieSeule(prenom: 'Yusuf')),
        findsOneWidget,
      );
      final MessagePedagogique fin = messageDepuisOctets(
        moteur.donneesPubliees.last.charge,
      )!;
      expect(fin.type, typeParoleSalle);
      expect(fin.charge['profil'], isNull);
      await tester.pump(AppMouvement.annonceGesteMaintien);
      await tester.pumpAndSettle();
    });

    testWidgets('GESTES-POINTEUR : chez l eleve, « Aicha recite » dit que '
        'son micro est ferme et pourquoi ; a la fin, qu il peut le rouvrir', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      int signaux = 0;
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          signalRappel: () => signaux++,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();

      void recevoirParole(String? profil, String prenom, int ms) {
        moteur.recevoirDonnees(
          PaquetDonnees(
            sujet: sujetProtocolePedagogique,
            charge: messageVersOctets(
              MessagePedagogique(
                type: typeParoleSalle,
                sessionId: _seance,
                emetteurProfilId: 't1',
                charge: profil == null
                    ? const <String, dynamic>{}
                    : <String, dynamic>{'profil': profil, 'prenom': prenom},
                emisLeUtc: DateTime.utc(2026, 11, 11, 10, 0, 0, ms),
              ),
            ),
            fiable: true,
            emetteurIdentite: 't1',
          ),
        );
      }

      recevoirParole('e2', 'Aicha', 1);
      await tester.pump();
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(DynamiqueChrono.cleAlerte),
          matching: find.text(t.salle.gestes.autreReciteTitre(prenom: 'Aicha')),
        ),
        findsOneWidget,
      );
      expect(find.text(t.salle.gestes.autreRecite), findsOneWidget);
      expect(signaux, 0, reason: 'un camarade recite : aucun son');

      recevoirParole(null, '', 2);
      await tester.pump();
      await tester.pump();
      // La fin remplace l'alerte de la recitation, sans attendre.
      expect(
        find.descendant(
          of: find.byKey(DynamiqueChrono.cleAlerte),
          matching: find.text(t.salle.gestes.finRecitationTitre),
        ),
        findsOneWidget,
      );
      expect(find.text(t.salle.gestes.finRecitation), findsOneWidget);

      // C'est a lui : il lit « ouvrez votre micro », et son appareil sonne.
      recevoirParole('p1', 'Moi', 3);
      await tester.pump();
      await tester.pump();
      expect(find.text(t.salle.gestes.aVousTitre), findsOneWidget);
      expect(find.text(t.salle.gestes.aVous), findsOneWidget);
      expect(signaux, 1);
      await tester.pump(AppMouvement.alerteChrono);
      await tester.pumpAndSettle();
    });

    testWidgets('GESTES-POINTEUR : une personne, un cadre. L enseignant, '
        'camera allumee, ne se voit pas une seconde fois dans la scene', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      moteur.publier(<ParticipantSalle>[
        _personne(
          identite: 't1',
          role: 'teacher',
          nom: 'Omar',
          local: true,
          camera: true,
        ),
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf'),
      ]);
      await tester.pumpAndSettle();
      // Son image est sa vignette ; la scene ne porte que l'eleve.
      expect(
        find.byKey(const ValueKey<String>('vignette-video')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('t1')), findsNothing);
    });

    testWidgets('l eleve n a aucun geste sur ses camarades', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 'e1', role: 'student', nom: 'Yusuf', local: true),
        _personne(identite: 't1', role: 'teacher', nom: 'Omar'),
        _personne(identite: 'e2', role: 'student', nom: 'Aicha'),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('gestes-e2')), findsNothing);
      expect(find.byKey(const ValueKey<String>('gestes-t1')), findsNothing);
    });

    testWidgets('l eleve sorti par l enseignant lit pourquoi, et Reessayer '
        'redemande un jeton', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.poser(EtatSalle.retire);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.retire), findsOneWidget);
      expect(find.text(t.salle.retireDetail), findsOneWidget);
      expect(find.text(t.salle.perdue), findsNothing);
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();
      expect(video.demandes, hasLength(2));
    });

    // Le meme compte ouvre la salle ailleurs ; le premier onglet dit ce qui
    // s'est passe et quoi faire, jamais « La connexion au cours est perdue ».
    testWidgets('UX-038 : salle ouverte ailleurs, la phrase juste, et '
        'Reessayer la reprend ici', (WidgetTester tester) async {
      final _MoteurOuvertAilleurs moteur = _MoteurOuvertAilleurs();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('teacher'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.ouverteAilleurs = true;
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.ouverteAilleurs), findsOneWidget);
      expect(find.text(t.salle.ouverteAilleursDetail), findsOneWidget);
      expect(find.text(t.salle.perdue), findsNothing);
      expect(find.text(t.etat.enDirect), findsNothing);
      moteur.ouverteAilleurs = false;
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();
      expect(video.demandes, hasLength(2));
    });

    // Le serveur ferme la salle quand la seance est finie. Ni « La connexion au
    // cours est perdue », ni « Votre enseignant vous a fait sortir du cours ».
    testWidgets('FERMETURE-SALLE : salle fermee par le serveur, l eleve '
        'arrive sur « Seance terminee », sans « Reessayer »', (
      WidgetTester tester,
    ) async {
      final _MoteurFermeture moteur = _MoteurFermeture();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.salleFermee = true;
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.byType(ResultatSeance), findsOneWidget);
      expect(find.text(t.salle.fin.titre), findsOneWidget);
      expect(find.text(t.salle.retire), findsNothing);
      expect(find.text(t.salle.perdue), findsNothing);
      expect(find.text(t.commun.reessayer), findsNothing);
      // Aucun jeton n'est redemande : le serveur a deja tout dit.
      expect(video.demandes, hasLength(1));
    });

    // A l'heure de la coupure, le serveur ferme la salle meme avec l'enseignant
    // ; il arrive sur son ecran de fin et le cahier, jamais sur « Retourner
    // dans la salle ».
    // Directeur, 25/12/2026 : le cahier « apparait quand c'est necessaire ».
    // Depuis le 26/12/2026 il l'est aussi quand personne n'est venu : c'est le
    // point qui clot la seance.
    for (final bool venu in <bool>[true, false]) {
      testWidgets('FERMETURE-15 : salle coupee par le serveur, '
          '${venu ? 'un eleve est venu' : 'personne n est venu'} : le point '
          's ouvre tout seul, sans retour dans la salle', (
        WidgetTester tester,
      ) async {
        final _MoteurFermeture moteur = _MoteurFermeture();
        final FauxServiceVideo video = FauxServiceVideo(
          acces0: _acces('teacher'),
        );
        await _monterSalle(
          tester,
          retour: Routes.enseignantClasses,
          surcharges: _surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
            presence: FauxServicePresence(
              lignes: <PresenceParticipant>[
                _presence(
                  venu ? EtatPresence.presente : EtatPresence.absente,
                  profilId: 'e1',
                  prenom: 'Yasmine',
                  entreLe: venu ? DateTime.now() : null,
                ),
              ],
            ),
          ),
        );
        moteur.poser(EtatSalle.connecte);
        await tester.pumpAndSettle();
        moteur.salleFermee = true;
        moteur.poser(EtatSalle.echec);
        await tester.pumpAndSettle();
        expect(find.text('cahier de s1'), findsOneWidget);
        expect(find.byType(FinSeanceEnseignant), findsNothing);
        // Il revient la ou la salle avait ete ouverte.
        expect(find.text('retour ${Routes.enseignantClasses}'), findsOneWidget);
        expect(find.text(t.salle.retourner), findsNothing);
        expect(find.text(t.salle.perdue), findsNothing);
        expect(find.text(t.commun.reessayer), findsNothing);
        expect(video.demandes, hasLength(1));
      });
    }

    // La seance finie ouvre le cahier ; un remplacant entre, un acces perdu, une
    // seance annulee ou reportee ne l'ouvre pas.
    for (final MotifServeurSalle motif in <MotifServeurSalle>[
      MotifServeurSalle.terminee,
      MotifServeurSalle.remplacantEntre,
      MotifServeurSalle.accesPerdu,
      MotifServeurSalle.annulee,
      MotifServeurSalle.seanceReportee,
    ]) {
      testWidgets('CAHIER-FIABLE : connexion perdue apres l heure, refus '
          '${motif.name}', (WidgetTester tester) async {
        final DateTime fin = DateTime.now().toUtc().subtract(
          const Duration(minutes: 20),
        );
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        final FauxServiceVideo video = FauxServiceVideo(
          acces0: _acces('teacher'),
        );
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: video,
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: AppRole.teacher,
              presence: FauxServicePresence(
                lignes: <PresenceParticipant>[
                  _presence(
                    EtatPresence.presente,
                    profilId: 'e1',
                    prenom: 'Yasmine',
                    entreLe: DateTime.now(),
                  ),
                ],
              ),
            ),
            bornesSalleProvider.overrideWith(
              (Ref _, CleBornesSalle _) => BornesChrono(
                debutUtc: fin.subtract(const Duration(hours: 1)),
                finPrevueUtc: fin,
              ),
            ),
          ],
        );
        moteur.poser(EtatSalle.connecte);
        await tester.pumpAndSettle();
        video
          ..motifARefuser = MotifRefusSalle.acces
          ..detailARefuser = DetailRefusSalle(motif: motif, finUtc: fin);
        moteur.poser(EtatSalle.echec);
        await tester.pumpAndSettle();
        expect(video.demandes, hasLength(2));
        expect(
          find.text('cahier de s1'),
          motif == MotifServeurSalle.terminee ? findsOneWidget : findsNothing,
        );
      });
    }

    AccesSalle accesAvecCoupure({
      required DateTime finPrevue,
      required DateTime coupure,
      bool peutModerer = true,
    }) => AccesSalle(
      urlServeur: 'wss://exemple.invalid',
      jeton: 'jeton.signe',
      nomSalle: 'r_0123456789abcdef0123456789abcdef',
      fournisseur: FournisseurVideo.cloud,
      role: 'teacher',
      capacites: CapacitesSalle(
        peutPublier: true,
        peutPublierVideo: true,
        peutPublierDonnees: true,
        peutRecevoir: true,
        invisible: false,
        peutModerer: peutModerer,
      ),
      expireLe: coupure,
      finPrevueUtc: finPrevue,
      coupureUtc: coupure,
    );

    testWidgets('revue adverse (H) : sans liste de seances lue, la veille de '
        'coupure est armee sur coupure_a servie a l entree', (
      WidgetTester tester,
    ) async {
      final DateTime maintenant = DateTime.utc(2026, 12, 3, 17, 30);
      final DateTime fin = DateTime.utc(2026, 12, 3, 18);
      final DateTime coupure = fin.add(const Duration(minutes: 10));
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(
              acces0: accesAvecCoupure(finPrevue: fin, coupure: coupure),
            ),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
          horlogeChronoProvider.overrideWithValue(() => maintenant),
          heureServeurConnueProvider.overrideWithValue(true),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      final DateTime? porte = moteur.finPorteUtc;
      expect(porte, isNotNull, reason: 'veille armee sans bornes de liste');
      // L'heure de la coupure dite sur l'horloge de l'appareil : 40 minutes
      // apres l'instant de l'appareil (a la seconde pres).
      final Duration reste = porte!.difference(DateTime.now().toUtc());
      expect(
        (reste - const Duration(minutes: 40)).abs() <
            const Duration(seconds: 5),
        isTrue,
        reason: 'reste $reste',
      );
      await tester.pumpWidget(const SizedBox());
    });

    AccesSalle accesFinSeule(String role, DateTime finPrevue) {
      final AccesSalle a = _acces(role);
      return AccesSalle(
        urlServeur: a.urlServeur,
        jeton: a.jeton,
        nomSalle: a.nomSalle,
        fournisseur: a.fournisseur,
        role: a.role,
        capacites: a.capacites,
        expireLe: a.expireLe,
        finPrevueUtc: finPrevue,
      );
    }

    List<Override> surchargesCloche(
      _ClocheSalle cloche,
      DateTime Function() horloge,
    ) => <Override>[
      horlogeChronoProvider.overrideWithValue(horloge),
      heureServeurConnueProvider.overrideWithValue(true),
      joueurClocheProvider.overrideWithValue(cloche),
      memoireClochesProvider.overrideWithValue(
        MemoireClochesAppareil(
          lire: (String _) => null,
          ecrire: (String _, String _) {},
        ),
      ),
    ];

    for (final (AppRole compte, String jeton) in <(AppRole, String)>[
      (AppRole.guardian, 'guardian_observer'),
      (AppRole.admin, 'admin_masked'),
      // Le controleur voit aussi la fin, dans sa zone haute.
      (AppRole.controller, 'masked_controller'),
    ]) {
      testWidgets('K : $jeton, fin servie seulement par fin_prevue_a : la '
          'cloche sonne une fois a la fin prevue', (WidgetTester tester) async {
        final DateTime fin = DateTime.utc(2026, 12, 3, 18);
        DateTime maintenant = fin.subtract(const Duration(seconds: 2));
        final _ClocheSalle cloche = _ClocheSalle();
        final _MoteurFermeture moteur = _MoteurFermeture();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: accesFinSeule(jeton, fin)),
              moteur: moteur,
              preVol: FauxServicePreVol(microDisponible: false),
              role: compte,
            ),
            ...surchargesCloche(cloche, () => maintenant),
          ],
        );
        moteur.poser(EtatSalle.connecte);
        await tester.pumpAndSettle();
        expect(cloche.sonneries, 0);
        maintenant = fin;
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(cloche.sonneries, 1);
        expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
        maintenant = fin.add(const Duration(seconds: 30));
        await tester.pump(const Duration(seconds: 28));
        expect(cloche.sonneries, 1);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('K : reconnexion sans demontage (PhaseSalle.reconnexion) '
        'juste apres la fin : pas de seconde cloche', (
      WidgetTester tester,
    ) async {
      final DateTime fin = DateTime.utc(2026, 12, 3, 18);
      DateTime maintenant = fin.subtract(const Duration(seconds: 1));
      final _ClocheSalle cloche = _ClocheSalle();
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: accesFinSeule('student', fin)),
            moteur: moteur,
            preVol: FauxServicePreVol(),
          ),
          ...surchargesCloche(cloche, () => maintenant),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      maintenant = fin;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(cloche.sonneries, 1);
      // Le reseau tombe puis revient, la salle n'est pas demontee.
      moteur.poser(EtatSalle.reconnexion);
      maintenant = fin.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(SallePage), findsOneWidget);
      moteur.poser(EtatSalle.connecte);
      maintenant = fin.add(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('FERMETURE-15 : reseau coupe a coupure - 30 s, la salle de '
        'l enseignant se quitte d elle-meme et le cahier s affiche, sans '
        'Classe lue (depassement de 10 min servi par le serveur)', (
      WidgetTester tester,
    ) async {
      DateTime maintenant = DateTime.utc(2026, 12, 3, 18, 9, 30);
      final DateTime fin = DateTime.utc(2026, 12, 3, 18);
      final _MoteurFermeture moteur = _MoteurFermeture();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: accesAvecCoupure(
          finPrevue: fin,
          coupure: fin.add(const Duration(minutes: 10)),
        ),
      );
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: video,
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
          horlogeChronoProvider.overrideWithValue(() => maintenant),
          heureServeurConnueProvider.overrideWithValue(true),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      // Coupure - 30 s : le grand compte a rebours de celui qui anime.
      expect(find.byKey(CoucheFinSeance.cleCompteFort), findsOneWidget);
      // Le reseau tombe : le moteur se reconnecte, sans fin.
      moteur.poser(EtatSalle.reconnexion);
      await tester.pump();
      maintenant = maintenant.add(
        const Duration(seconds: 30) + margeCoupureLocale,
      );
      await tester.pump(const Duration(seconds: 30) + margeCoupureLocale);
      await tester.pumpAndSettle();
      expect(moteur.fermeturesLocales, 1);
      expect(find.text('cahier de s1'), findsOneWidget);
      expect(find.byType(FinSeanceEnseignant), findsNothing);
      expect(find.byKey(CoucheFinSeance.cleCoupure), findsNothing);
      expect(find.text(t.salle.retourner), findsNothing);
      // Plus rien ensuite.
      maintenant = maintenant.add(const Duration(minutes: 5));
      await tester.pump(const Duration(minutes: 5));
      expect(moteur.fermeturesLocales, 1);
    });

    testWidgets('FERMETURE-15 : role enseignant sans capacite d animer, ni '
        'avertissement ni grand compte a rebours (capacite, jamais le role)', (
      WidgetTester tester,
    ) async {
      final DateTime fin = DateTime.utc(2026, 12, 3, 18);
      final DateTime maintenant = fin.add(
        const Duration(minutes: 9, seconds: 30),
      );
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(
              acces0: accesAvecCoupure(
                finPrevue: fin,
                coupure: fin.add(const Duration(minutes: 10)),
                peutModerer: false,
              ),
            ),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
          horlogeChronoProvider.overrideWithValue(() => maintenant),
          heureServeurConnueProvider.overrideWithValue(true),
        ],
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      expect(find.byKey(CoucheFinSeance.cleCompteFort), findsNothing);
      expect(find.byKey(CoucheFinSeance.cleCompte), findsOneWidget);
    });

    testWidgets('FERMETURE-SALLE : en Interface guidee, l eleve lit « La '
        'seance est terminee. »', (WidgetTester tester) async {
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        mode: InterfaceMode.enfant,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.salleFermee = true;
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.fin.titreGuidee), findsOneWidget);
      expect(find.text(t.salle.retire), findsNothing);
    });

    testWidgets('FERMETURE-SALLE : le tuteur qui observe lit « La seance est '
        'terminee. », pas « Votre enseignant vous a fait sortir »', (
      WidgetTester tester,
    ) async {
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('guardian_observer')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.guardian,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.salleFermee = true;
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.fermeture.seanceTerminee), findsOneWidget);
      expect(find.text(t.salle.fermeture.seanceTermineeDetail), findsOneWidget);
      expect(find.text(t.salle.retire), findsNothing);
      expect(find.text(t.salle.perdue), findsNothing);
      expect(find.text(t.commun.reessayer), findsNothing);
    });

    testWidgets('FERMETURE-SALLE : sans la fermeture du serveur, une '
        'connexion perdue reste une connexion perdue', (
      WidgetTester tester,
    ) async {
      final _MoteurFermeture moteur = _MoteurFermeture();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      moteur.poser(EtatSalle.echec);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.perdue), findsOneWidget);
      expect(find.text(t.salle.fin.titre), findsNothing);
    });

    testWidgets('FERMETURE-SALLE : le serveur ferme le micro de l eleve apres '
        'le depart de l enseignant ; il le lit en tete de la salle', (
      WidgetTester tester,
    ) async {
      final _MoteurFermeture moteur = _MoteurFermeture();
      final AccesSalle acces = _acces('student');
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: acces),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur
        ..poser(EtatSalle.connecte)
        ..publier(<ParticipantSalle>[
          _participantFermeture('p1', 'student', local: true),
          _participantFermeture('prof', 'teacher'),
        ]);
      await tester.pumpAndSettle();
      // Pendant une recitation, le serveur ferme aussi ce droit, mais
      // l'enseignant est la : ce n'est pas cette phrase.
      final AccesSalle ferme = acces.avecPublication(
        peutPublier: false,
        peutPublierVideo: false,
      );
      moteur.accorder(ferme);
      await tester.pump();
      await tester.pump();
      expect(find.text(t.salle.fermeture.sansEnseignantTitre), findsNothing);
      moteur.accorder(acces);
      await tester.pump();

      // La scene, au centre, dit aussi que l'enseignant n'est plus la : ici,
      // l'annonce de tete seule.
      Finder enTete(String texte) => find.byElementPredicate(
        (Element e) =>
            e.widget is Text &&
            (e.widget as Text).data == texte &&
            e.findAncestorWidgetOfExactType<SceneClasse>() == null,
      );
      // L'enseignant sort : l'eleve le sait tout de suite, sans rien sur son
      // micro, que le serveur n'a pas encore ferme.
      moteur.publier(<ParticipantSalle>[
        _participantFermeture('p1', 'student', local: true),
      ]);
      await tester.pump();
      await tester.pump();
      expect(enTete(t.salle.situations.enseignantPartiTitre), findsOneWidget);
      expect(enTete(t.salle.situations.enseignantParti), findsOneWidget);
      expect(enTete(t.salle.fermeture.microFerme), findsNothing);
      // Apres le delai, le serveur ferme le droit : la meme place le dit,
      // une seule annonce a la fois.
      moteur.accorder(ferme);
      await tester.pump();
      await tester.pump();
      expect(enTete(t.salle.fermeture.sansEnseignantTitre), findsOneWidget);
      expect(enTete(t.salle.fermeture.microFerme), findsOneWidget);
      expect(enTete(t.salle.situations.enseignantParti), findsNothing);
      // L'annonce s'efface seule.
      await tester.pump(AppMouvement.annonceGesteMaintien);
      await tester.pumpAndSettle();
      expect(enTete(t.salle.fermeture.sansEnseignantTitre), findsNothing);
    });

    testWidgets('rappel discret recu : l eleve lit « L enseignant vous '
        'appelle », son appareil est sollicite, puis le message s efface', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      int signaux = 0;
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          signalRappel: () => signaux++,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.gestes.appelRecuTitre), findsNothing);

      moteur.recevoirDonnees(
        PaquetDonnees(
          sujet: sujetProtocolePedagogique,
          charge: messageVersOctets(
            messageRappelDiscret(
              sessionId: _seance,
              emetteurProfilId: 't1',
              academyId: 'ID-p1',
              maintenantUtc: DateTime.now(),
            ),
          ),
          fiable: true,
          emetteurIdentite: 't1',
        ),
      );
      await tester.pump();
      await tester.pump();
      // L'appel se dit dans la Dynamique chrono, en plus du son et de la
      // vibration.
      expect(
        find.descendant(
          of: find.byKey(DynamiqueChrono.cleAlerte),
          matching: find.text(t.salle.gestes.appelRecuTitre),
        ),
        findsOneWidget,
      );
      expect(find.text(t.salle.gestes.appelRecu), findsOneWidget);
      expect(signaux, 1);
      // Point 6 : la sonnerie se repete (trois fois, espacee).
      await tester.pump(AppMouvement.sonnerieAppelEspace);
      expect(signaux, 2);
      await tester.pump(AppMouvement.sonnerieAppelEspace);
      expect(signaux, 3);

      // L'alerte se replie seule ; sa marque reste jusqu'au toucher de la
      // barre.
      await tester.pump(AppMouvement.alerteChrono);
      await tester.pumpAndSettle();
      expect(find.byKey(DynamiqueChrono.cleAlerte), findsNothing);
      expect(find.text(t.salle.gestes.appelRecu), findsNothing);
      await tester.tap(find.byKey(DynamiqueChrono.cleDeplier).first);
      await tester.pumpAndSettle();
      await tester.pump(AppMouvement.dynamiqueChronoDepliee);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.gestes.appelRecuTitre), findsNothing);
      expect(signaux, 3);
    });

    testWidgets('31/10/2026 : le retour du telephone ou du navigateur quitte '
        'l ecran sans question, l appel continue, et la salle se rouvre '
        'sur le meme appel', (WidgetTester tester) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      final int departs = moteur.departs;
      final int entrees = video.demandes.length;

      // Trois retours de suite (navigateur), trois retours dans la salle.
      for (int i = 0; i < 3; i++) {
        await tester.binding.handlePushRoute(Routes.eleve);
        await tester.pumpAndSettle();
        expect(find.text(t.salle.confirmerSortie), findsNothing);
        expect(find.byType(SallePage), findsNothing);
        expect(moteur.departs, departs, reason: 'l appel continue');
        expect(video.sorties, isEmpty);

        await tester.binding.handlePushRoute(Routes.salle);
        await tester.pumpAndSettle();
        expect(find.byType(SallePage), findsOneWidget);
        expect(
          video.demandes.length,
          entrees,
          reason: 'aucun nouveau jeton : le meme appel, sans reconnexion',
        );
      }

      // La sortie volontaire, elle, annonce puis deconnecte.
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(_sortieQuitter);
      await tester.pumpAndSettle();
      expect(video.sorties, <String>[_seance]);
      expect(moteur.departs, greaterThan(departs));
    });

    testWidgets('SORTIE-SALLE : le retour du telephone, salle seule dans la '
        'pile, reduit la salle au lieu de fermer l application ; l appel '
        'continue', (WidgetTester tester) async {
      addTearDown(GardeFermeture.remettre);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      final int departs = moteur.departs;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SallePage), findsNothing);
      expect(find.text(t.salle.confirmerSortie), findsNothing);
      expect(moteur.departs, departs, reason: 'l appel continue');
      expect(video.sorties, isEmpty);
    });

    testWidgets('SORTIE-SALLE : la question de Quitter propose de reduire la '
        'salle ; « Reduire la salle » garde l appel, la garde de fermeture '
        'reste armee jusqu a la vraie sortie', (WidgetTester tester) async {
      addTearDown(GardeFermeture.remettre);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      expect(GardeFermeture.armee, isTrue, reason: 'appel tenu : onglet garde');
      final int departs = moteur.departs;

      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.sortie.eleveReduire), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await tester.tap(find.byKey(const ValueKey<String>('sortie-reduire')));
      await tester.pumpAndSettle();
      expect(find.byType(SallePage), findsNothing);
      expect(moteur.departs, departs, reason: 'reduire ne coupe pas');
      expect(video.sorties, isEmpty);
      expect(GardeFermeture.armee, isTrue);

      // Retour dans la salle, puis la vraie sortie : la garde tombe.
      await tester.binding.handlePushRoute(Routes.salle);
      await tester.pumpAndSettle();
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(_sortieQuitter);
      await tester.pumpAndSettle();
      expect(video.sorties, <String>[_seance]);
      expect(GardeFermeture.armee, isFalse);
    });
  });

  group('HORS-SALLE-1 : l eleve hors de l application', () {
    Future<(FauxMoteurSalle, FauxServiceVideo)> entrer(
      WidgetTester tester, {
      String role = 'student',
    }) async {
      addTearDown(GardeFermeture.remettre);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final FauxServiceVideo video = FauxServiceVideo(acces0: _acces(role));
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: role == 'teacher' ? AppRole.teacher : AppRole.student,
        ),
      );
      moteur.poser(EtatSalle.connecte);
      await tester.pumpAndSettle();
      return (moteur, video);
    }

    void cacher(WidgetTester tester) {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    }

    Future<void> montrer(WidgetTester tester) async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    testWidgets('revenu avant 30 s : rien n est coupe, rien ne s affiche', (
      WidgetTester tester,
    ) async {
      final (FauxMoteurSalle moteur, FauxServiceVideo video) = await entrer(
        tester,
      );
      final int departs = moteur.departs;
      cacher(tester);
      await tester.pump(const Duration(seconds: 29));
      await montrer(tester);
      expect(video.sorties, isEmpty);
      expect(moteur.departs, departs);
      expect(
        find.byKey(const ValueKey<String>('resultat-seance')),
        findsNothing,
      );
    });

    testWidgets('plus de 30 s : sorti par le chemin de « Quitter », l ecran '
        'du retour le dit, et « Retourner dans la salle » y ramene', (
      WidgetTester tester,
    ) async {
      final (FauxMoteurSalle moteur, FauxServiceVideo video) = await entrer(
        tester,
      );
      final int departs = moteur.departs;
      cacher(tester);
      await tester.pump(const Duration(seconds: 31));
      await montrer(tester);
      expect(video.sorties, <String>[_seance], reason: 'annonce de sortie');
      expect(moteur.departs, departs + 1, reason: 'puis deconnexion');
      expect(find.text(t.salle.fin.horsApplication.titre), findsOneWidget);
      expect(
        find.text(
          LibellesGroupe.insecable(t.salle.fin.horsApplication.phrase(n: 30)),
        ),
        findsOneWidget,
      );
      verifierUnSeulBoutonPlein(tester);

      final int entrees = video.demandes.length;
      await tester.tap(find.byKey(ResultatSeance.revenirKey));
      await tester.pumpAndSettle();
      expect(video.demandes.length, entrees + 1, reason: 'le chemin d entree');
      expect(find.text(t.salle.fin.horsApplication.titre), findsNothing);
    });

    // GUIDE-PRIME (11/12/2026, guide de l'enseignant, partie 10) : « si vous
    // quittez la salle plus de 30 secondes pendant votre cours, l'application
    // vous en sort et previent la direction » (remplace HORS-SALLE-1, ou
    // l'enseignant n'etait jamais coupe).
    testWidgets('l enseignant d un cours : cache 10 min, sorti de la salle '
        'comme l eleve', (WidgetTester tester) async {
      final (FauxMoteurSalle moteur, FauxServiceVideo video) = await entrer(
        tester,
        role: 'teacher',
      );
      final int departs = moteur.departs;
      cacher(tester);
      await tester.pump(const Duration(minutes: 10));
      await montrer(tester);
      expect(video.sorties, <String>[_seance]);
      expect(moteur.departs, departs + 1);
      expect(find.text(t.salle.fin.horsApplication.titre), findsOneWidget);
    });
  });

  group('La sortie volontaire', () {
    for (final String? enfant in <String?>['e1', null]) {
      testWidgets(
        'elle porte l enfant pour qui le parent est entre : $enfant',
        (WidgetTester tester) async {
          final FauxServiceVideo video = FauxServiceVideo(
            acces0: _acces('student'),
          );
          await _monterSalle(
            tester,
            eleveId: enfant,
            surcharges: _surcharges(
              video: video,
              moteur: FauxMoteurSalle(),
              preVol: FauxServicePreVol(),
            ),
          );
          await tester.tap(_commande(t.salle.seance.sortir));
          await tester.pumpAndSettle();
          await tester.tap(_sortieQuitter);
          await tester.pumpAndSettle();
          expect(video.sorties, <String>[_seance]);
          expect(video.sortiesPour, <String?>[enfant]);
        },
      );
    }

    testWidgets('elle se confirme, et s annonce AVANT de se deconnecter', (
      WidgetTester tester,
    ) async {
      // LiveKit envoie le meme evenement `left` dans les deux cas : seule cette
      // ecriture distingue une sortie volontaire d'une perte de reseau. Annoncer
      // apres la deconnexion laisserait le webhook arriver le premier.
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();

      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );

      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();

      // Trois temps : la question, la consequence en langage humain, et deux
      // actions asymetriques (S0 : la question du dock de la salle de seance,
      // posee une seule fois).
      expect(find.text(t.salle.seance.quitterQuestion), findsWidgets);
      expect(find.text(t.salle.sortie.eleveReduire), findsOneWidget);

      await tester.tap(_sortieQuitter);
      await tester.pumpAndSettle();

      expect(video.sorties, <String>[_seance]);
      expect(moteur.departs, greaterThanOrEqualTo(1));
      expect(find.text(t.salle.fin.quitteTitre), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('fin-recapitulatif')),
        findsNothing,
      );
      expect(find.text(t.salle.bandeauPermanent), findsNothing);
      // Lot salle 2 : « Retourner dans la salle » d'abord, puis « Retour a
      // l'accueil » ; libelle et destination concordent.
      expect(find.byKey(ResultatSeance.revenirKey), findsOneWidget);
      await tester.tap(find.text(t.salle.fin.retourAccueil));
      await tester.pumpAndSettle();
      expect(find.text('accueil eleve'), findsOneWidget);
    });

    testWidgets('Lot salle 2 : apres Quitter, un toucher ramene dans la '
        'salle, sans passer par la carte', (WidgetTester tester) async {
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
      );
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(_sortieQuitter);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.fin.quitteTitre), findsOneWidget);
      final int demandes = video.demandes.length;

      await tester.tap(find.byKey(ResultatSeance.revenirKey));
      await tester.pumpAndSettle();
      // Le meme chemin que l'entree : un nouveau jeton, la salle de seance.
      expect(video.demandes.length, demandes + 1);
      expect(find.text(t.salle.fin.quitteTitre), findsNothing);
      expect(find.byType(SalleSeance), findsOneWidget);
      expect(find.text('accueil eleve'), findsNothing);
    });

    testWidgets('renoncer laisse dans la salle', (WidgetTester tester) async {
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('student'),
      );

      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );

      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.seance.rester));
      await tester.pumpAndSettle();

      expect(video.sorties, isEmpty);
      expect(find.text(t.salle.bandeauPermanent), findsOneWidget);
    });

    testWidgets('l enseignant qui a fait cours sort vers SON cahier', (
      WidgetTester tester,
    ) async {
      // **L'invariant du catalogue, enfin tenu.** La sortie de `ENS-03` mene a
      // `ENS-04` et a rien d'autre : le cahier de transmission est un ecran de
      // SORTIE de seance, pas un onglet, et c'est ce qui fait qu'un compte rendu
      // ne s'oublie pas. L'ecart inscrit ici depuis le lot N3 -- « `ENS-04` n'a
      // pas de route, on renvoie donc chez soi » -- est leve.
      //
      // Le cahier recoit l'identifiant de LA seance qu'on vient de quitter, et
      // non un cahier generique : c'est la cle d'idempotence qui en depend.
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('teacher'),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();

      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.seance.sortir).last);
      await tester.pumpAndSettle();

      expect(video.sorties, <String>[_seance]);
      // CLV-10 d'abord : « Seance terminee », le recapitulatif, aucune mention
      // d'enregistrement ; puis « Ouvrir le cahier » mene a SON cahier.
      expect(find.text(t.salle.fin.enseignant.phrase), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('fin-recapitulatif')),
        findsOneWidget,
      );
      expect(find.text(t.salle.bandeauPermanent), findsNothing);
      expect(find.text('cahier de $_seance'), findsNothing);
      await tester.ensureVisible(
        find.text(t.salle.fin.enseignant.ouvrirCahier),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.fin.enseignant.ouvrirCahier));
      await tester.pumpAndSettle();
      expect(find.text('cahier de $_seance'), findsOneWidget);
      expect(find.text('journee enseignant'), findsNothing);
    });

    testWidgets('celui qui n est jamais entre rentre chez lui, sans cahier', (
      WidgetTester tester,
    ) async {
      // Un cours qui n'a pas eu lieu n'a pas de compte rendu. Demander son
      // cahier a un enseignant qui a abandonne pendant la connexion serait lui
      // demander le recit d'un cours qui n'existe pas -- et le deposer
      // consommerait la cle d'idempotence de la vraie seance.
      final FauxServiceVideo video = FauxServiceVideo(
        acces0: _acces('teacher'),
      );
      final FauxMoteurSalle moteur = FauxMoteurSalle();

      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: video,
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      // Le moteur retombe en `connexion` : la phase n'est plus `enSalle`, donc
      // `dansLaSalle` est faux, mais on n'est pas en impasse. L'attente de
      // l'entree est l'ecran « Rejoindre la classe », et son « Retour » est la
      // sortie. C'est exactement l'etat d'un enseignant qui renonce pendant que
      // la salle s'ouvre.
      moteur.poser(EtatSalle.connexion);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('avant-salle-retour')),
      );
      await tester.pumpAndSettle();

      expect(find.text('journee enseignant'), findsOneWidget);
      expect(find.text('cahier de $_seance'), findsNothing);
    });
  });

  group('La presence, telle que la salle la montre', () {
    testWidgets('l eleve lit SON etat, et aucun autre', (
      WidgetTester tester,
    ) async {
      // Section 6.6 : « son propre etat ; aucun detail administratif, pas les
      // etats des autres ». La vue en base ne lui rend qu'une ligne ; l'ecran
      // ne doit donc pas aller en chercher une seconde ailleurs.
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          presence: FauxServicePresence(
            lignes: <PresenceParticipant>[
              _presence(
                EtatPresence.enRetard,
                profilId: 'p1',
                prenom: 'Maryam',
                entreLe: DateTime.now().subtract(const Duration(minutes: 3)),
              ),
            ],
          ),
        ),
      );

      // S0.2, DYNAMIQUE-CHRONO-1 (12/11/2026) : son etat est une marque de
      // la Dynamique chrono (la pastille posee a cote, sur la page, n'existe
      // plus) : lue « En retard » ; ecrite en clair (ici, sans chrono, la
      // barre ne porte que ses marques, en mots).
      expect(
        find.bySemanticsLabel(RegExp(t.presence.enRetard)),
        findsOneWidget,
      );
      expect(find.text(t.presence.enRetard), findsOneWidget);
      // Aucune liste : l'eleve n'y a pas droit, et le bouton qui l'ouvrirait
      // n'existe pas non plus.
      expect(find.text(t.presence.titre), findsNothing);
    });

    testWidgets('l enseignant lit les inscrits, celui qui manque compris', (
      WidgetTester tester,
    ) async {
      // **Le coeur du lot.** Celui qui n'est jamais arrive n'a aucune piste
      // LiveKit, donc aucune ligne cote moteur. Une liste batie sur les
      // connectes ne montrerait que ceux dont il n'y a rien a dire.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          presence: FauxServicePresence(
            lignes: <PresenceParticipant>[
              _presence(
                EtatPresence.presente,
                profilId: 'p1',
                prenom: 'Omar',
                role: 'teacher',
                entreLe: DateTime.now().subtract(const Duration(minutes: 14)),
              ),
              _presence(
                EtatPresence.enAttente,
                profilId: 'e1',
                prenom: 'Khadija',
              ),
            ],
          ),
        ),
      );

      // Seul l'enseignant est connecte : Khadija n'existe que par sa ligne.
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 'p1', role: 'teacher', nom: 'Omar', local: true),
      ]);
      await tester.pumpAndSettle();
      await _ouvrirPresence(tester);

      // S0.2 : dans la feuille, et dans la colonne Eleves de la salle.
      expect(find.text('Khadija'), findsWidgets);
      // Un seul mot par etat, le meme dans la feuille et dans la colonne des
      // eleves : « Pas encore arrive », « En ligne ».
      expect(find.text(t.presence.enAttente), findsWidgets);
      expect(find.text(t.presence.presente), findsWidgets);
      // Lui-meme se nomme « Vous », pas par son prenom : c'est deja la regle
      // de la liste de N3.
      expect(find.text(t.salle.vousMeme), findsWidgets);
    });

    testWidgets('une presence illisible se dit inconnue, jamais absente', (
      WidgetTester tester,
    ) async {
      // **Invariant J3, mesure a l'ecran et pas seulement dans la fonction
      // pure.** Le faux rend `null` : reseau coupe, lecture refusee, ou simple
      // premiere seconde avant la reponse. Les trois se disent pareil.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
        ),
      );

      moteur.publier(<ParticipantSalle>[
        _personne(identite: 'p1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Khadija'),
      ]);
      await tester.pumpAndSettle();
      await _ouvrirPresence(tester);

      expect(find.text(t.presence.inconnu), findsWidgets);
      expect(find.text(t.presence.absente), findsNothing);
      // La salle ne perd pas sa liste parce qu'une requete a echoue : elle
      // retombe sur ce que le moteur sait, et dit qu'elle ne sait pas le reste.
      expect(find.text('Khadija'), findsWidgets);
    });

    testWidgets('le controleur voit la meme liste que l enseignant', (
      WidgetTester tester,
    ) async {
      // ADR-011 jusque dans la presence : la vue en base ne lui rend aucune
      // ligne de `masked_controller`, pas meme la sienne. Son ecran affiche
      // donc exactement les memes personnes que celui de l'enseignant.
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('masked_controller')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
          role: AppRole.controller,
          presence: FauxServicePresence(
            lignes: <PresenceParticipant>[
              _presence(
                EtatPresence.presente,
                profilId: 't1',
                prenom: 'Omar',
                role: 'teacher',
              ),
              _presence(
                EtatPresence.presente,
                profilId: 'e1',
                prenom: 'Khadija',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Omar'), findsWidgets);
      expect(find.text('Khadija'), findsWidgets);
      expect(find.text(t.salle.vousMeme), findsNothing);
      // Et il ne lit pas son propre etat non plus : il assiste, il n'est pas
      // note.
      expect(find.text(t.presence.mienne), findsNothing);
    });

    testWidgets('un etat consolide se distingue d un etat calcule', (
      WidgetTester tester,
    ) async {
      // Section 6.6 : l'enseignant distingue le provisoire du finalise. Le
      // motif, lui, ne traverse pas la vue -- il vit au journal d'audit.
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('teacher')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          role: AppRole.teacher,
          presence: FauxServicePresence(
            lignes: <PresenceParticipant>[
              _presence(
                EtatPresence.excusee,
                profilId: 'e1',
                prenom: 'Khadija',
                consolide: true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _ouvrirPresence(tester);

      expect(find.text(t.presence.excusee), findsOneWidget);
      expect(find.textContaining(t.presence.consolide), findsOneWidget);
    });
  });

  group('L enfant apprend que son tuteur regarde', () {
    testWidgets('l eleve observe lit la mention discrete, sans action', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          monTuteurObserve: true,
        ),
        auRepos: false,
      );

      // La notice de la salle de seance (« Votre parent observe le cours »,
      // mots-rewayah), a l'enfant concerne seulement.
      expect(find.text(t.salle.seance.votreParentObserve), findsOneWidget);
      // Sans bouton : un enfant de sept ans n'a rien a decider ici.
      expect(find.byType(ActionPrincipale), findsNothing);
    });

    testWidgets('l eleve non observe ne lit rien du tout', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
        ),
      );

      // C'est le cas des quatre autres enfants du groupe : le serveur leur
      // rend `observe: false`, et ils n'apprennent rien d'un autre foyer.
      expect(
        find.text(t.tc.observation.annonce.enfantIndicateur),
        findsNothing,
      );
      expect(find.text(t.salle.seance.votreParentObserve), findsNothing);
    });

    testWidgets('le controleur masque ne lit jamais la mention de l enfant', (
      WidgetTester tester,
    ) async {
      // Le jeton dit `masked_controller` : la mention appartient a l'eleve, et
      // elle parle de SON foyer. Meme surcharge « observe » que le premier cas,
      // pour que le test mesure la condition de role et pas la donnee.
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('masked_controller')),
          moteur: FauxMoteurSalle(),
          preVol: FauxServicePreVol(),
          role: AppRole.controller,
          monTuteurObserve: true,
        ),
      );

      expect(
        find.text(t.tc.observation.annonce.enfantIndicateur),
        findsNothing,
      );
    });

    testWidgets(
      'l enseignant lance son cours ICI et apprend qu un parent regarde',
      (WidgetTester tester) async {
        // **Le chemin reel de l'enseignant.** Le bouton « Lancer » de sa
        // journee mene a cette salle, pas a `/tc/classe`. L'annonce n'etait
        // montee que sur l'autre : il enseignait deux minutes devant un parent
        // sans le savoir.
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
            annonces: <AnnonceObservation>[
              AnnonceObservation(
                libelle: t.tc.observation.annonce.tuteurObserve(
                  dePrenomEnfant: deDevant('Amina'),
                ),
                prenomEnfant: 'Amina',
                enfantConcerneId: 'enfant-1',
              ),
            ],
          ),
          auRepos: false,
        );

        // La notice de la salle de seance, sans prenom.
        await _deplierProfilSiCapsule(tester);
        expect(
          find.text(t.salle.seance.parentsObservent(n: 1)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'l eleve de cette meme salle ne lit pas l annonce enseignante',
      (WidgetTester tester) async {
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: FauxMoteurSalle(),
            preVol: FauxServicePreVol(),
            annonces: <AnnonceObservation>[
              AnnonceObservation(
                libelle: t.tc.observation.annonce.tuteurObserve(
                  dePrenomEnfant: deDevant('Amina'),
                ),
                prenomEnfant: 'Amina',
                enfantConcerneId: 'enfant-1',
              ),
            ],
          ),
        );

        // Elle porte le prenom d'un enfant qui n'est pas forcement le sien.
        expect(find.byType(IndicateurObservation), findsNothing);
        expect(find.text(t.salle.seance.parentsObservent(n: 1)), findsNothing);
        expect(find.text("Tuteur d'Amina observe"), findsNothing);
      },
    );
  });

  for (final ThemeMode theme in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets('l impasse ecrit avec l encre du fond de la salle, $theme', (
      WidgetTester tester,
    ) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle()..erreurEntree = StateError('lien coupe'),
          preVol: FauxServicePreVol(),
        ),
        themeMode: theme,
      );
      for (final String texte in <String>[
        t.salle.refusLienMedia,
        t.salle.refusLienMediaDetail,
      ]) {
        final Finder f = find.text(texte);
        expect(f, findsOneWidget);
        final Color? encreFond = DefaultTextStyle.of(tester.element(f))
            .style
            .color;
        expect(encreFond, isNotNull);
        expect(tester.widget<Text>(f).style?.color, encreFond, reason: texte);
      }
    });
  }

  for (final ThemeMode theme in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets('votre presence ecrit avec l encre du fond de la salle, '
        '$theme', (WidgetTester tester) async {
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: FauxMoteurSalle()..erreurEntree = StateError('lien coupe'),
          preVol: FauxServicePreVol(),
        ),
        themeMode: theme,
      );
      final Finder f = find.text(t.presence.mienne);
      expect(f, findsOneWidget);
      // La ligne ccr pose « Votre presence » sur la surface des vignettes
      // (`surfaceSunken`) pour tous les roles, au lieu de l'ecrire sur le fond
      // de la salle. Ce qui compte reste le defaut de 1f : jamais sombre sur
      // sombre ni clair sur clair. Le texte se lit sur la surface qui le porte.
      final Color? encre = tester.widget<Text>(f).style?.color;
      expect(encre, isNotNull);
      final BoxDecoration surface =
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(of: f, matching: find.byType(DecoratedBox))
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final double l1 = encre!.computeLuminance();
      final double l2 = surface.color!.computeLuminance();
      final double contraste =
          (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
      expect(contraste, greaterThanOrEqualTo(4.5));
    });
  }

  // Sautees sans CAPTURE_DIR.
  group('Capture EA-HL-DOUBLE-1f', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String, Size, ThemeMode, double, TextDirection) cas
        in <(String, Size, ThemeMode, double, TextDirection)>[
          (
            '390_clair',
            const Size(390, 844),
            ThemeMode.light,
            1,
            TextDirection.ltr,
          ),
          (
            '390_sombre',
            const Size(390, 844),
            ThemeMode.dark,
            1,
            TextDirection.ltr,
          ),
          (
            '320x2_clair',
            const Size(320, 1000),
            ThemeMode.light,
            2,
            TextDirection.ltr,
          ),
          (
            '320x2_rtl_clair',
            const Size(320, 1000),
            ThemeMode.light,
            2,
            TextDirection.rtl,
          ),
          (
            '320x2_rtl_sombre',
            const Size(320, 1000),
            ThemeMode.dark,
            2,
            TextDirection.rtl,
          ),
          (
            '1440_clair',
            const Size(1440, 900),
            ThemeMode.light,
            1,
            TextDirection.ltr,
          ),
        ]) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$2, 1);
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: FauxMoteurSalle()..erreurEntree = StateError('lien coupe'),
            preVol: FauxServicePreVol(),
          ),
          themeMode: cas.$3,
          direction: cas.$5,
          echelle: cas.$4,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(t.salle.refusLienMedia), findsOneWidget);
        expect(causesAffirmees(), findsNothing);
        verifierAucunMotCoupe(tester, find.byType(MaterialApp));
        debugPrint(
          'PNG ${await capturerVue(tester, 'ea_hl_double1f_salle_refus_reseau_${cas.$1}')}',
        );
      });
    }
  });

  group('La fiche de seance de l enseignant', () {
    Future<FauxRappelDiscret> monter(
      WidgetTester tester, {
      AppRole role = AppRole.teacher,
      String acces = 'teacher',
      EchecRappel? echec,
    }) async {
      final FauxRappelDiscret rappel = FauxRappelDiscret(echec: echec);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces(acces)),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: role,
            presence: FauxServicePresence(
              lignes: <PresenceParticipant>[
                _presence(
                  EtatPresence.presente,
                  profilId: 'e1',
                  prenom: 'Amina',
                ),
                _presence(
                  EtatPresence.enAttente,
                  profilId: 'e2',
                  prenom: 'Ilyas',
                ),
                _presence(
                  EtatPresence.presente,
                  profilId: 'p1',
                  prenom: 'Omar',
                  role: 'teacher',
                ),
              ],
            ),
          ),
          portRosterEnseignantProvider.overrideWithValue(
            FauxRosterEnseignant(
              fiches: const <TeacherStudentProjection>[
                TeacherStudentProjection(
                  firstName: 'Amina',
                  academyId: 'ID-e1',
                  level: 'Decodage consolide',
                  liveStatus: EtatPresenceProjete.inconnu,
                  interfaceGuidee: false,
                ),
              ],
            ),
          ),
          portRappelDiscretProvider.overrideWithValue(rappel),
        ],
      );
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 'p1', role: 'teacher', nom: 'Omar', local: true),
        _personne(identite: 'e1', role: 'student', nom: 'Amina'),
      ]);
      await tester.pumpAndSettle();
      return rappel;
    }

    testWidgets('le compteur des eleves ouvre la liste, puis la fiche ; '
        'un rappel qui part ne dit rien', (WidgetTester tester) async {
      final FauxRappelDiscret rappel = await monter(tester);
      // S0.2 : le roster reel vit dans le panneau Eleves de la salle de
      // seance (colonne ouverte, ou bouton « Eleves »).
      await _ouvrirPresence(tester);

      await tester.tap(_ligneDePresence('Amina'));
      await tester.pumpAndSettle();
      // La fiche ouverte, au-dessus de la feuille des eleves (qui porte
      // aussi le niveau dans la presence, dessous).
      expect(find.text('Decodage consolide').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text(t.tc.classe.action.rappel));
      await tester.tap(find.text(t.tc.classe.action.rappel));
      await tester.pump();
      await tester.pump();
      expect(rappel.appels, <(String, String)>[(_seance, 'ID-e1')]);
      expect(find.text(t.tc.classe.rappel.echec), findsNothing);
    });

    testWidgets('un rappel qui echoue est le seul a dire quelque chose', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        echec: const EchecRappel(MotifEchecRappel.transport),
      );
      await _ouvrirPresence(tester);
      await tester.tap(_ligneDePresence('Amina'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(t.tc.classe.action.rappel));
      await tester.tap(find.text(t.tc.classe.action.rappel));
      await tester.pump();
      await tester.pump();
      expect(find.text(t.tc.classe.rappel.echec), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('l eleve n a ni compteur ni fiche de ses camarades', (
      WidgetTester tester,
    ) async {
      await monter(tester, role: AppRole.student, acces: 'student');
      expect(find.byKey(const ValueKey<String>('salle-eleves')), findsNothing);
    });
  });

  // Captures de la page du Coran en salle, enseignant et eleve, avec les VRAIES
  // polices (UthmanicHafs comprise) et les vraies lignes de l'edition de
  // Medine. Sautees sans CAPTURE_DIR.
  group('D9 : captures de la page du Coran en salle', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });

    const Map<String, Size> tailles = <String, Size>{
      '390-portrait': Size(390, 844),
      '390-paysage': Size(844, 390),
      '1366': Size(1366, 768),
    };
    for (final MapEntry<String, Size> taille in tailles.entries) {
      for (final String role in <String>['enseignant', 'eleve']) {
        testWidgets('page du Coran, $role, ${taille.key}', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          tester.view.physicalSize = taille.value;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final bool enseignant = role == 'enseignant';
          final FauxMoteurSalle moteur = FauxMoteurSalle();
          await _monterSalle(
            tester,
            surcharges: <Override>[
              ..._surcharges(
                video: FauxServiceVideo(
                  acces0: _acces(enseignant ? 'teacher' : 'student'),
                ),
                moteur: moteur,
                preVol: FauxServicePreVol(),
                role: enseignant ? AppRole.teacher : AppRole.student,
              ),
              ...surchargesMadina15(page: 293),
              // Le panneau de l'enseignant lit d'abord la page par le service
              // du Coran (etats de lecture) : une page 293 en memoire.
              pageCoranProvider.overrideWith(
                (Ref _, int n) async => PageCoran(
                  numero: n,
                  versets: <VersetCoran>[
                    VersetCoran(
                      sourateNumero: 18,
                      numero: 1,
                      texte: 'verset',
                      pageNumero: n,
                    ),
                  ],
                ),
              ),
              souratesProvider.overrideWith(
                (Ref _) async => const <Sourate>[
                  Sourate(
                    numero: 18,
                    nomArabe: 'الكهف',
                    nomTranslittere: 'Al-Kahf',
                    lieuRevelation: 'mecque',
                    nombreVersets: 110,
                  ),
                ],
              ),
            ],
          );
          // La page 293 (Al-Kahf) : celle des captures de Madina-15.
          final ContenuPresente contenu = ContenuPresente(
            page: 293,
            sourate: 18,
            verset: 1,
            presentePar: 'p1',
            emisLe: DateTime.now(),
          );
          if (enseignant) {
            await moteur.presenterContenu(contenu);
          } else {
            moteur.publierContenu(contenu);
          }
          await tester.pumpAndSettle();
          expect(find.byType(PageCoranSalle), findsOneWidget);
          expect(find.byKey(PageCoranSalle.cle), findsOneWidget);
          await capturerVue(tester, 'd9-coran-salle-$role-${taille.key}');
        });
      }
    }
  }, skip: sautSansCapture);

  // Captures R3 d'une commande en direct refusee. La page est tournee ; la
  // salle ne confirme pas ; la phrase vraie est en haut de l'ecran. Vraies
  // polices. Sautees sans CAPTURE_DIR.
  group('H11-TER : captures d une commande de la salle refusee', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    tearDown(() async {
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    for (final (String nom, Size taille, AppLocale langue) cas
        in <(String, Size, AppLocale)>[
          ('390-fr', const Size(390, 844), AppLocale.fr),
          ('1440-fr', const Size(1440, 900), AppLocale.fr),
          ('1440-ar', const Size(1440, 900), AppLocale.ar),
        ]) {
      testWidgets('page tournee puis refusee, ${cas.$1}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$3));
        tester.view.physicalSize = cas.$2;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          direction: cas.$3 == AppLocale.ar ? TextDirection.rtl : null,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces('teacher')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: AppRole.teacher,
            ),
            ...surchargesMadina15(page: 293),
            pageCoranProvider.overrideWith(
              (Ref _, int n) async => PageCoran(
                numero: n,
                versets: <VersetCoran>[
                  VersetCoran(
                    sourateNumero: 18,
                    numero: 1,
                    texte: 'verset',
                    pageNumero: n,
                  ),
                ],
              ),
            ),
          ],
        );
        await moteur.presenterContenu(
          ContenuPresente(
            page: 293,
            sourate: 18,
            verset: 1,
            presentePar: 'p1',
            emisLe: DateTime.now(),
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(tester, 'salle-${cas.$1}-1-repos');
        moteur.presentationEchec = Exception('salle indisponible');
        final int avant = moteur.contenusPresentesDemandes.length;
        if (cas.$2.width < 600) {
          // Au telephone la page se tourne au doigt (constat S-1).
          for (final double sens in <double>[300, -300]) {
            if (moteur.contenusPresentesDemandes.length > avant) break;
            await tester.fling(
              find.byKey(const ValueKey<String>('glisser-page-salle')),
              Offset(sens, 0),
              1500,
            );
            await tester.pump(const Duration(milliseconds: 600));
          }
        } else {
          await tester.tap(
            find.bySemanticsLabel(RegExp(t.salle.seance.pageSuivante)).first,
          );
          await tester.pump();
        }
        expect(moteur.contenusPresentesDemandes.length, greaterThan(avant));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text(t.salle.gestes.pageEchecTitre), findsOneWidget);
        await capturerVue(tester, 'salle-${cas.$1}-2-refusee-annulee');
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();
      });
    }
  }, skip: sautSansCapture);

  // La salle de seance montee dans `/salle`, aux trois largeurs, des deux
  // cotes, en clair et en sombre.
  group('S0 : captures de la salle de seance', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });

    const Map<String, Size> tailles = <String, Size>{
      '390-portrait': Size(390, 844),
      '390-paysage': Size(844, 390),
      '1366': Size(1366, 768),
    };
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final MapEntry<String, Size> taille in tailles.entries) {
        for (final String role in <String>['enseignant', 'eleve']) {
          final String nom =
              's0-2d-salle-$role-${taille.key}-${theme == ThemeMode.light ? 'clair' : 'sombre'}';
          testWidgets(nom, (WidgetTester tester) async {
            masquerRubanDebug();
            tester.view.physicalSize = taille.value;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final bool enseignant = role == 'enseignant';
            final FauxMoteurSalle moteur = FauxMoteurSalle();
            await _monterSalle(
              tester,
              themeMode: theme,
              surcharges: <Override>[
                ..._surcharges(
                  video: FauxServiceVideo(
                    acces0: _acces(
                      enseignant ? 'teacher' : 'student',
                      camera: true,
                    ),
                  ),
                  moteur: moteur,
                  preVol: FauxServicePreVol(),
                  role: enseignant ? AppRole.teacher : AppRole.student,
                  presence: FauxServicePresence(
                    lignes: <PresenceParticipant>[
                      _presence(
                        EtatPresence.presente,
                        profilId: enseignant ? 'p1' : 't1',
                        prenom: 'Omar',
                        role: 'teacher',
                      ),
                      _presence(
                        EtatPresence.presente,
                        profilId: enseignant ? 'e1' : 'p1',
                        prenom: 'Hakim',
                      ),
                    ],
                  ),
                ),
                ...surchargesMadina15(page: 293),
                pageCoranProvider.overrideWith(
                  (Ref _, int n) async => PageCoran(
                    numero: n,
                    versets: <VersetCoran>[
                      VersetCoran(
                        sourateNumero: 18,
                        numero: 1,
                        texte: 'verset',
                        pageNumero: n,
                      ),
                    ],
                  ),
                ),
              ],
            );
            moteur.publier(<ParticipantSalle>[
              _personne(
                identite: enseignant ? 'p1' : 't1',
                role: 'teacher',
                nom: 'Omar',
                local: enseignant,
                micro: true,
                camera: true,
              ),
              _personne(
                identite: enseignant ? 'e1' : 'p1',
                role: 'student',
                nom: 'Hakim',
                local: !enseignant,
                micro: true,
              ),
            ]);
            final ContenuPresente contenu = ContenuPresente(
              page: 293,
              sourate: 18,
              verset: 1,
              presentePar: 'p1',
              emisLe: DateTime.now(),
            );
            if (enseignant) {
              await moteur.presenterContenu(contenu);
            } else {
              moteur.publierContenu(contenu);
            }
            await tester.pumpAndSettle();
            expect(find.byKey(PageCoranSalle.cle), findsOneWidget);
            await capturerVue(tester, nom);
          });
        }
      }
    }
  }, skip: sautSansCapture);

  // S0.3 : le tableau blanc ouvert par l'enseignant, a 1366 et au telephone.
  group('S0.3 : captures du tableau', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });
    for (final MapEntry<String, Size> taille in <String, Size>{
      '390-portrait': const Size(390, 844),
      '1366': const Size(1366, 768),
    }.entries) {
      testWidgets('s0-3-tableau-enseignant-${taille.key}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        tester.view.physicalSize = taille.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
        );
        await moteur.presenterContenu(_contenu());
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('surface-feuille')),
          findsOneWidget,
        );
        await capturerVue(tester, 's0-3-tableau-enseignant-${taille.key}');
      });
    }
  }, skip: sautSansCapture);

  // Standard des commandes d'appel : Google Meet (Material 3). Captures std-* :
  // 390 portrait (eleve, enseignant, tableau ouvert) et 1366 (enseignant,
  // tableau ouvert), clair et sombre. Verifie sur le rendu : aucun texte sous
  // un bouton de la pilule, une seule rangee.
  group('Standard des commandes d appel : captures std', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final (String cas, Size taille, bool enseignant, bool tableau)
          in <(String, Size, bool, bool)>[
            ('eleve-390', const Size(390, 844), false, false),
            ('enseignant-390', const Size(390, 844), true, false),
            ('enseignant-tableau-390', const Size(390, 844), true, true),
            ('enseignant-1366', const Size(1366, 768), true, false),
            ('enseignant-tableau-1366', const Size(1366, 768), true, true),
          ]) {
        final String nom =
            'std-$cas-${theme == ThemeMode.light ? 'clair' : 'sombre'}';
        testWidgets(nom, (WidgetTester tester) async {
          masquerRubanDebug();
          tester.view.physicalSize = taille;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final FauxMoteurSalle moteur = FauxMoteurSalle();
          await _monterSalle(
            tester,
            themeMode: theme,
            surcharges: <Override>[
              ..._surcharges(
                video: FauxServiceVideo(
                  acces0: _acces(
                    enseignant ? 'teacher' : 'student',
                    camera: true,
                  ),
                ),
                moteur: moteur,
                preVol: FauxServicePreVol(),
                role: enseignant ? AppRole.teacher : AppRole.student,
                presence: FauxServicePresence(
                  lignes: <PresenceParticipant>[
                    _presence(
                      EtatPresence.presente,
                      profilId: enseignant ? 'p1' : 't1',
                      prenom: 'Omar',
                      role: 'teacher',
                    ),
                    _presence(
                      EtatPresence.presente,
                      profilId: enseignant ? 'e1' : 'p1',
                      prenom: 'Hakim',
                    ),
                  ],
                ),
              ),
              ...surchargesMadina15(page: 293),
              pageCoranProvider.overrideWith(
                (Ref _, int n) async => PageCoran(
                  numero: n,
                  versets: <VersetCoran>[
                    VersetCoran(
                      sourateNumero: 18,
                      numero: 1,
                      texte: 'verset',
                      pageNumero: n,
                    ),
                  ],
                ),
              ),
            ],
          );
          moteur.publier(<ParticipantSalle>[
            _personne(
              identite: enseignant ? 'p1' : 't1',
              role: 'teacher',
              nom: 'Omar',
              local: enseignant,
              micro: true,
              camera: true,
            ),
            _personne(
              identite: enseignant ? 'e1' : 'p1',
              role: 'student',
              nom: 'Hakim',
              local: !enseignant,
              micro: true,
            ),
          ]);
          final ContenuPresente contenu = ContenuPresente(
            page: 293,
            sourate: 18,
            verset: 1,
            presentePar: 'p1',
            emisLe: DateTime.now(),
          );
          if (enseignant) {
            await moteur.presenterContenu(contenu);
          } else {
            moteur.publierContenu(contenu);
          }
          await tester.pumpAndSettle();
          if (tableau) {
            await tester.tap(
              find.byKey(const ValueKey<String>('bouton-tableau')),
            );
            await tester.pumpAndSettle();
            expect(find.byKey(PaletteTableau.cle), findsOneWidget);
            expect(
              find.text(t.salle.seance.surface.aucunSupport),
              findsNothing,
            );
          }
          // Aucun texte sous un bouton : la pilule ne porte que des icones.
          final Finder pilule = find.byKey(
            const ValueKey<String>('dock-seance'),
          );
          expect(pilule, findsOneWidget);
          expect(
            find.descendant(of: pilule, matching: find.byType(Text)),
            findsNothing,
          );
          // Une seule rangee : tous les boutons ont le meme centre vertical.
          final List<double> centres = <double>[
            for (final Element e
                in find
                    .descendant(
                      of: pilule,
                      matching: find.byKey(
                        const ValueKey<String>('disque-appel'),
                      ),
                    )
                    .evaluate())
              tester
                  .getCenter(find.byElementPredicate((Element x) => x == e))
                  .dy,
          ];
          expect(centres, isNotEmpty);
          expect(centres.toSet().length, 1);
          // Aucun declencheur hors de la pilule.
          expect(find.byKey(DeclencheurCommandes.cle), findsNothing);
          await capturerVue(tester, nom);
          if (tableau && taille.width >= 1200) {
            // Point 7 : la palette du tableau disparait a 3 s avec la barre
            // de l'appel, et revient au toucher.
            double opacite() => tester
                .widget<AnimatedOpacity>(
                  find
                      .ancestor(
                        of: find.byKey(PaletteTableau.cle),
                        matching: find.byType(AnimatedOpacity),
                      )
                      .first,
                )
                .opacity;
            expect(opacite(), 1);
            await tester.pump(const Duration(seconds: 4));
            await tester.pumpAndSettle();
            expect(opacite(), 0);
            await tester.tapAt(const Offset(800, 400));
            await tester.pumpAndSettle();
            expect(opacite(), 1);
          }
        });
      }
    }
  }, skip: sautSansCapture);

  // « full screen, full body, no bezels ; tout ce qui reste est superpose
  // au-dessus et disparait ». Sur ordinateur, la page du Coran occupe toute la
  // hauteur de la fenetre, aucun widget opaque ne reduit sa boite, les
  // Commandes sont repliees ; le tableau occupe la fenetre (feuille 16:9
  // ajustee).
  group('K4 : plein ecran sur ordinateur', () {
    // Les vraies polices seulement pour les captures : apres les autres
    // groupes du fichier, leur chargement par `rootBundle` restait en attente
    // jusqu'au delai de la suite (la geometrie testee n'en depend pas : la
    // page se compose sur la hauteur donnee).
    setUpAll(() async {
      if (dossierCapture == null) return;
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });

    Future<FauxMoteurSalle> monterAvecPage(
      WidgetTester tester,
      Size taille,
    ) async {
      masquerRubanDebug();
      tester.view.physicalSize = taille;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
          ),
          ...surchargesMadina15(page: 293),
          pageCoranProvider.overrideWith(
            (Ref _, int n) async => PageCoran(
              numero: n,
              versets: <VersetCoran>[
                VersetCoran(
                  sourateNumero: 18,
                  numero: 1,
                  texte: 'verset',
                  pageNumero: n,
                ),
              ],
            ),
          ),
        ],
      );
      await moteur.presenterContenu(
        ContenuPresente(
          page: 293,
          sourate: 18,
          verset: 1,
          presentePar: 'p1',
          emisLe: DateTime.now(),
        ),
      );
      await tester.pumpAndSettle();
      return moteur;
    }

    for (final Size taille in <Size>[
      const Size(1366, 768),
      const Size(1920, 1080),
    ]) {
      final String nom = '${taille.width.toInt()}x${taille.height.toInt()}';
      testWidgets('enseignant, $nom : la page prend toute la hauteur du '
          'centre, rien ne reduit sa boite, Commandes repliees', (
        WidgetTester tester,
      ) async {
        await monterAvecPage(tester, taille);
        expect(tester.takeException(), isNull);
        final Rect boite = tester.getRect(
          find.byKey(TelephonePleinEcran.clePage),
        );
        final Rect centre = tester.getRect(
          find.byKey(SalleOrdinateur.cleCentre),
        );
        // Toute la hauteur que la largeur permet (fleches comprises), centree
        // dans le centre.
        expect(boite.center.dy, closeTo(centre.center.dy, 0.5));
        expect(boite.top, greaterThanOrEqualTo(centre.top - 0.5));
        expect(boite.bottom, lessThanOrEqualTo(centre.bottom + 0.5));
        expect(boite.center.dx, closeTo(centre.center.dx, 0.5));
        expect(boite.left, greaterThanOrEqualTo(centre.left - 0.5));
        expect(boite.right, lessThanOrEqualTo(centre.right + 0.5));
        for (final Key cote in <Key>[
          SalleOrdinateur.cleGauche,
          SalleOrdinateur.cleDroite,
          SalleOrdinateur.cleBas,
        ]) {
          expect(
            boite.overlaps(tester.getRect(find.byKey(cote))),
            isFalse,
            reason: '$cote recouvre la page',
          );
        }
        // Sa largeur suit la composition du mushaf, plafonnee a 1,4 fois.
        final Size attendue = boitePageAvecFleches(
          Size(centre.width, boite.height),
          telephone: false,
          avecFleches: true,
        );
        expect(boite.width, closeTo(attendue.width, 0.5));
        // La page composee remplit la hauteur de sa boite, moins la reserve du
        // haut et du bas.
        final Rect page = tester.getRect(find.byKey(PageCoranSalle.cle));
        expect(
          page.height,
          closeTo(boite.height - margesPageSalle(boite.size).vertical, 0.5),
        );
        expect(page.left - boite.left, greaterThanOrEqualTo(AppSpacing.lg));
        expect(boite.right - page.right, greaterThanOrEqualTo(AppSpacing.lg));
        // Les quinze lignes se partagent la hauteur de la boite.
        final double ligne = tester
            .getRect(find.byKey(cleLigneMadina15(3)))
            .height;
        expect(ligne, greaterThan(boite.height / 15 * 0.85));
        if (dossierCapture != null) {
          await capturerVue(tester, 'k4-page-enseignant-$nom');
        }
        // Commandes repliees par defaut ; aucune carte opaque a cote.
        expect(
          find.byKey(const ValueKey<String>('telephone-commandes')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('panneau-seance-colonne')),
          findsNothing,
        );
      });
    }

    for (final Size taille in <Size>[
      // Sous 600, le tableau ne s'ouvre plus au telephone de l'enseignant ;
      // l'iPad en portrait garde le tiroir a onglets.
      const Size(834, 1194),
      const Size(1366, 768),
    ]) {
      final String nom = '${taille.width.toInt()}x${taille.height.toInt()}';
      testWidgets('tableau, $nom : le canevas est la fenetre, la feuille '
          '16:9 ajustee sans etirement', (WidgetTester tester) async {
        await monterAvecPage(tester, taille);
        // Plan §4 (PR B) : au telephone, le tableau vit dans l'onglet Outils
        // du tiroir des Commandes ; la pilule ne garde que micro, camera et
        // quitter. Sur ordinateur, la barre du bas le porte.
        if (taille.width < 840) {
          // Les commandes se masquent au delai : un toucher de la page les
          // ramene (SALLE-UN-SEUL-CORPS : le haut porte la ligne de la
          // mention, qui s'ouvre au toucher).
          if (find
              .byKey(TelephonePleinEcran.cleCommandesToucher)
              .hitTestable()
              .evaluate()
              .isEmpty) {
            await tester.tapAt(
              tester.getCenter(find.byKey(TelephonePleinEcran.clePage).first),
            );
            await tester.pumpAndSettle();
          }
          // Le Tableau est dans la barre (directeur, 01/01/2027).
        }
        await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final Rect canevas = tester.getRect(
          find.byKey(TelephonePleinEcran.clePage),
        );
        // Telephone : la fenetre. Ordinateur : tout le centre, sous la ligne du
        // titre.
        if (taille.width < 840) {
          // La fenetre sous la rangee reservee de la Dynamique chrono. Seule la
          // ligne de la mention garde sa place en haut.
          final double haut = tester
              .getRect(find.byKey(cleLigneMentionSalle))
              .bottom;
          // La feuille se pose entre la capsule et la barre ; elle ne couvre
          // plus rien, ni n'est couverte.
          expect(canevas.left, 0);
          expect(canevas.right, taille.width);
          expect(canevas.top, greaterThanOrEqualTo(haut));
          expect(canevas.bottom, lessThanOrEqualTo(taille.height));
        } else {
          final Rect centre = tester.getRect(
            find.byKey(SalleOrdinateur.cleCentre),
          );
          // Ranger et focus dans une marge de fin, a cote du tableau.
          expect(canevas.left, closeTo(centre.left, 0.5));
          expect(canevas.right, lessThan(centre.right));
          expect(canevas.right, greaterThan(centre.right - 80));
          expect(canevas.bottom, closeTo(centre.bottom, 0.5));
        }
        final Rect feuille = tester.getRect(
          find.byKey(const ValueKey<String>('surface-feuille')),
        );
        // La forme de la classe, 16:9, ajustee a echelle uniforme, centree,
        // dans le canevas (bandes vides ailleurs).
        expect(feuille.width / feuille.height, closeTo(16 / 9, 0.01));
        expect(feuille.width, lessThanOrEqualTo(canevas.width + 0.5));
        expect(feuille.height, lessThanOrEqualTo(canevas.height + 0.5));
        expect(feuille.center.dx, closeTo(canevas.center.dx, 0.5));
        expect(feuille.center.dy, closeTo(canevas.center.dy, 0.5));
        expect(
          math.max(
            feuille.width / canevas.width,
            feuille.height / canevas.height,
          ),
          closeTo(1, 0.01),
        );
        if (dossierCapture != null) {
          await capturerVue(tester, 'k4-tableau-enseignant-$nom');
        }

        // La boite ne bouge plus au masquage, et meme si la fenetre change, un
        // trait garde son rapport x / y.
        PointNormalise a = const PointNormalise(0.1, 0.2);
        PointNormalise b = const PointNormalise(0.6, 0.5);
        double rapport(Rect f) =>
            ((b.x - a.x) * f.width) / ((b.y - a.y) * f.height);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        final Rect masquee = tester.getRect(
          find.byKey(const ValueKey<String>('surface-feuille')),
        );
        expect(masquee, feuille);
        tester.view.physicalSize = Size(taille.width * 0.8, taille.height);
        await tester.pumpAndSettle();
        final Rect autre = tester.getRect(
          find.byKey(const ValueKey<String>('surface-feuille')),
        );
        expect(rapport(autre), closeTo(rapport(feuille), 0.02));
        a = const PointNormalise(0, 0);
        b = const PointNormalise(1, 1);
        expect(rapport(autre), closeTo(16 / 9, 0.02));
      });
    }

    for (final Size taille in <Size>[
      const Size(1366, 768),
      const Size(390, 844),
    ]) {
      final String nom = '${taille.width.toInt()}x${taille.height.toInt()}';
      testWidgets('zoom, $nom : + et - visibles, la page passe de 100 a '
          '200 %', (WidgetTester tester) async {
        await monterAvecPage(tester, taille);
        final Finder plus = find.byKey(
          const ValueKey<String>('salle-zoom-plus'),
        );
        // Directeur, 11/11/2026 : au telephone, aucun bouton de zoom sur la
        // page ; le pincement et le double toucher restent.
        if (taille.shortestSide < 600) {
          expect(plus, findsNothing);
          expect(
            find.byKey(const ValueKey<String>('salle-zoom-moins')),
            findsNothing,
          );
          return;
        }
        expect(plus, findsOneWidget);
        // Au premier palier, « moins » n'est pas rendu (jamais grise).
        expect(
          find.byKey(const ValueKey<String>('salle-zoom-moins')),
          findsNothing,
        );
        final double avant = tester
            .getRect(find.byKey(PageCoranSalle.cle))
            .height;
        while (plus.evaluate().isNotEmpty) {
          await tester.tap(plus);
          await tester.pumpAndSettle();
        }
        final double apres = tester
            .getRect(find.byKey(PageCoranSalle.cle))
            .height;
        expect(apres / avant, closeTo(2, 0.01));
        expect(
          find.byKey(const ValueKey<String>('salle-zoom-moins')),
          findsOneWidget,
        );
      });
    }

    // EN-KB : la bascule K4 avait perdu M, V, R, B avec `_FocusPanneaux` ; ils
    // reviennent a l'enseignant sur ordinateur, une touche par test.
    Future<FauxMoteurSalle> monterAvecMoi(
      WidgetTester tester, {
      Size taille = const Size(1366, 768),
      bool camera = false,
    }) async {
      final FauxMoteurSalle moteur = await monterAvecPage(tester, taille);
      moteur.publier(<ParticipantSalle>[
        _personne(identite: 't1', role: 'teacher', local: true, camera: camera),
      ]);
      await tester.pumpAndSettle();
      return moteur;
    }

    Future<void> touche(WidgetTester tester, LogicalKeyboardKey cle) async {
      await tester.sendKeyEvent(cle);
      await tester.pumpAndSettle();
    }

    testWidgets('EN-KB, ordinateur : M ouvre le micro', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterAvecMoi(tester);
      await touche(tester, LogicalKeyboardKey.keyM);
      expect(moteur.microDemande, <bool>[true]);
    });

    testWidgets('EN-KB, ordinateur : V coupe la camera, ne l allume jamais', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle allumee = await monterAvecMoi(tester, camera: true);
      await touche(tester, LogicalKeyboardKey.keyV);
      expect(allumee.cameraDemandee, <bool>[false]);
    });

    testWidgets('EN-KB, ordinateur : V n allume pas une camera eteinte', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle eteinte = await monterAvecMoi(tester);
      await touche(tester, LogicalKeyboardKey.keyV);
      expect(eteinte.cameraDemandee, isEmpty);
    });

    const Key panneauEleves = ValueKey<String>('salle-ordinateur-eleves');

    testWidgets('EN-KB, ordinateur : R ferme puis rouvre les Eleves', (
      WidgetTester tester,
    ) async {
      await monterAvecMoi(tester);
      expect(find.byKey(panneauEleves), findsOneWidget);
      await touche(tester, LogicalKeyboardKey.keyR);
      expect(find.byKey(panneauEleves), findsNothing);
      await touche(tester, LogicalKeyboardKey.keyR);
      expect(find.byKey(panneauEleves), findsOneWidget);
    });

    testWidgets('EN-KB, ordinateur : B ouvre la Bibliotheque', (
      WidgetTester tester,
    ) async {
      // 1366 : la Bibliotheque est ouverte d'office ; B la ferme et la
      // rouvre.
      await monterAvecMoi(tester);
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsOneWidget);
      await touche(tester, LogicalKeyboardKey.keyB);
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsNothing);
      await touche(tester, LogicalKeyboardKey.keyB);
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsOneWidget);
    });

    testWidgets('barre d outils : Ecrire ou tableau ouvert, dix couleurs, '
        'tout visible au-dessus des commandes', (WidgetTester tester) async {
      await monterAvecMoi(tester);
      expect(find.byKey(BarreOutilsSalle.cle), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey<String>('salle-outil-ecrire')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(BarreOutilsSalle.cle), findsOneWidget);
      expect(find.byType(BoutonCouleur), findsNWidgets(10));
      // Rien a annuler ni a retablir : les deux fleches ne sont pas rendues.
      expect(
        find.byKey(const ValueKey<String>('barre-outils-retablir')),
        findsNothing,
      );
      final Rect barre = tester.getRect(find.byKey(BarreOutilsSalle.cle));
      // La colonne des commandes est sur le bord de debut ; la palette ne la
      // recouvre pas.
      expect(
        barre.overlaps(tester.getRect(find.byKey(SalleOrdinateur.cleBas))),
        isFalse,
      );
      // Une couleur franche : retenue (anneau et coche, jamais la couleur
      // seule) ; la couleur d'intention ne l'est plus.
      Finder coche(String c) => find.descendant(
        of: find.byKey(ValueKey<String>('barre-couleur-$c')),
        matching: find.byType(Icon),
      );
      expect(coche('review'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('barre-couleur-bleu')),
      );
      await tester.pumpAndSettle();
      expect(coche('bleu'), findsOneWidget);
      expect(coche('review'), findsNothing);
      // Ecrire relache : la barre part. Le tableau ouvert la ramene.
      await tester.tap(
        find.byKey(const ValueKey<String>('salle-outil-ecrire')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(BarreOutilsSalle.cle), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
      await tester.pumpAndSettle();
      expect(find.byKey(BarreOutilsSalle.cle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('F : focus, puis retour des panneaux', (
      WidgetTester tester,
    ) async {
      await monterAvecMoi(tester);
      expect(find.byKey(SalleOrdinateur.cleGauche), findsOneWidget);
      await touche(tester, LogicalKeyboardKey.keyF);
      expect(find.byKey(SalleOrdinateur.cleGauche), findsNothing);
      // Directeur, 11/11/2026 : en focus, le haut ne garde que le support et
      // ses outils (la sortie du focus y reste) ; la Classe et la pilule
      // partent.
      expect(find.byKey(SalleOrdinateur.cleClasse), findsNothing);
      expect(find.byKey(SalleOrdinateur.cleSupport), findsOneWidget);
      expect(find.byKey(SalleOrdinateur.cleDroite), findsNothing);
      expect(find.byKey(SalleOrdinateur.cleBas), findsOneWidget);
      await touche(tester, LogicalKeyboardKey.keyF);
      expect(find.byKey(SalleOrdinateur.cleGauche), findsOneWidget);
      expect(find.byKey(SalleOrdinateur.cleDroite), findsOneWidget);
    });

    testWidgets('EN-KB, telephone : aucune lettre n agit', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterAvecMoi(
        tester,
        taille: const Size(390, 844),
      );
      await touche(tester, LogicalKeyboardKey.keyM);
      await touche(tester, LogicalKeyboardKey.keyB);
      expect(moteur.microDemande, isEmpty);
      expect(find.text(t.tc.bibliotheque.titre), findsNothing);
    });
  });

  // Lot salle 2 : l'attente etait un texte blanc sur gris clair. Surface
  // teintee (jamais du blanc pur), ornement, titre qui nomme l'enseignant
  // attendu, une phrase ; contraste >= 4,5:1, en clair et en sombre.
  group('Lot salle 2 : l attente de l eleve se lit', () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      testWidgets('390 x 844, ${theme.name}', (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          themeMode: theme,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            presence: FauxServicePresence(
              lignes: <PresenceParticipant>[
                _presence(
                  EtatPresence.enAttente,
                  profilId: 't1',
                  prenom: 'Omar',
                  role: 'teacher',
                ),
                _presence(EtatPresence.presente, profilId: 'p1', prenom: 'Aya'),
              ],
            ),
          ),
        );
        moteur.publier(<ParticipantSalle>[
          _personne(identite: 'p1', role: 'student', nom: 'Aya', local: true),
        ]);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final Finder attente = find.byKey(
          const ValueKey<String>('salle-attente'),
        );
        expect(attente, findsOneWidget);
        final Color fond =
            (tester.widget<DecoratedBox>(attente).decoration as BoxDecoration)
                .color!;
        expect(fond, isNot(const Color(0xFFFFFFFF)));
        for (final String texte in <String>[
          t.salle.attenteDe(deNom: "d'Omar"),
          t.salle.seulEnseignantDetail,
        ]) {
          final Finder f = find.descendant(
            of: attente,
            matching: find.text(texte),
          );
          expect(f, findsOneWidget, reason: texte);
          final Color encre = tester
              .widget<RichText>(
                find.descendant(of: f, matching: find.byType(RichText)),
              )
              .text
              .style!
              .color!;
          expect(
            contraste(encre, fond),
            greaterThanOrEqualTo(4.5),
            reason: texte,
          );
        }
      });
    }
  });

  // Lot salle 2 : la vignette se deplace au doigt et a la souris, aimantee
  // aux quatre coins (standard Meet, FaceTime).
  group('Lot salle 2 : vignette deplacable', () {
    for (final Size taille in <Size>[
      const Size(1366, 768),
      const Size(390, 844),
    ]) {
      testWidgets('${taille.width.toInt()} px : portrait, la vignette garde sa '
          'place dans la rangee du haut (SALLE-1B)', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces('student')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
            ),
            ...surchargesMadina15(page: 293),
          ],
        );
        moteur
          ..publier(<ParticipantSalle>[
            _personne(
              identite: 't1',
              role: 'teacher',
              nom: 'Omar',
              camera: true,
            ),
            _personne(identite: 'p1', role: 'student', nom: 'Aya', local: true),
          ])
          ..publierContenu(
            ContenuPresente(
              page: 293,
              sourate: 18,
              verset: 1,
              presentePar: 't1',
              emisLe: DateTime.now(),
            ),
          );
        await tester.pumpAndSettle();
        final Finder vignette = find.byKey(VignetteAimantee.cle);
        expect(vignette, findsOneWidget);
        final Rect avant = tester.getRect(vignette);
        // Par defaut, a droite ; en portrait, en bas (SALLE-ELEVE : jamais
        // sur l en-tete de la sourate) ; sur les cotes, en haut de la bande.
        expect(avant.center.dx, greaterThan(taille.width / 2));
        if (taille.width > taille.height) {
          expect(avant.center.dy, lessThan(taille.height / 2));
        } else {
          expect(avant.center.dy, greaterThan(taille.height / 2));
        }
        await tester.drag(
          vignette,
          Offset(-taille.width * 0.7, taille.height * 0.7),
        );
        await tester.pumpAndSettle();
        final Rect apres = tester.getRect(vignette);
        if (taille.width > taille.height) {
          // Sur les cotes (paysage), les deux coins libres des bandes restent.
          expect(apres.center.dx, lessThan(taille.width / 2));
          expect(apres.center.dy, greaterThan(taille.height / 2));
          expect(apres.left, closeTo(16, 0.5));
        } else {
          // SALLE-1B (T02) : en portrait la page se pose entre ses rangees ; les
          // coins du bas et de gauche tomberaient sur le texte ou la barre :
          // la vignette reste a la fin (a droite) ; SALLE-ELEVE : lachee en
          // bas, elle reste en bas (depart), jamais sur le texte a gauche.
          expect(apres.center.dx, greaterThan(taille.width / 2));
          expect(apres.center.dy, greaterThan(taille.height / 2));
        }
      });
    }
  });

  // Lot salle 2 : la Bibliotheque montre le choix des supports ; la salle
  // reprend a la derniere page presentee dans la classe.
  group('Lot salle 2 : choix du support et reprise de la page', () {
    List<Override> surcharges(FauxMoteurSalle moteur) => <Override>[
      ..._surcharges(
        video: FauxServiceVideo(acces0: _acces('teacher')),
        moteur: moteur,
        preVol: FauxServicePreVol(),
        role: AppRole.teacher,
      ),
      ...surchargesMadina15(page: 604),
      pageCoranProvider.overrideWith(
        (Ref _, int n) async => PageCoran(
          numero: n,
          versets: <VersetCoran>[
            VersetCoran(
              sourateNumero: 114,
              numero: 1,
              texte: 'verset',
              pageNumero: n,
            ),
          ],
        ),
      ),
    ];

    testWidgets('la Bibliotheque montre le Coran, sans promesse, et reprend '
        'la page de la classe', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: surcharges(moteur),
        groupeId: 'g1',
      );
      await moteur.presenterContenu(
        ContenuPresente(
          page: 604,
          sourate: 114,
          verset: 1,
          presentePar: 'p1',
          emisLe: DateTime.now(),
        ),
      );
      await tester.pumpAndSettle();
      // Plan de composition du 26/10/2026 : sur ordinateur, la
      // Bibliotheque est le panneau de droite ; le Coran y est seul.
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('bibliotheque-support-coran')),
        findsOneWidget,
      );
      // Le Coran est en tete, une seule fois.
      await tester.tap(
        find.byKey(const ValueKey<String>('bibliotheque-ouvrir-coran')),
      );
      await tester.pumpAndSettle();
      final int avant = moteur.contenusPresentesDemandes.length;
      // SALLE 1A : la classe voit deja la page 604 ; la Bibliotheque ne propose
      // pas de « Reprendre » la page qu'elle voit (un seul bouton plein). La
      // reprise apres Quitter est verifiee par le test suivant.
      expect(
        find.byKey(const ValueKey<String>('bibliotheque-reprendre-coran')),
        findsNothing,
      );
      expect(moteur.contenusPresentesDemandes.length, avant);
    });

    // Lot salle 3 : la page ne se rouvre plus seule a l'entree ; la
    // Bibliotheque la propose, au choix de l'enseignant.
    testWidgets('page 604, Quitter, retourner : rien ne se rouvre seul, la '
        'Bibliotheque reprend a la page 604', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: surcharges(moteur),
        groupeId: 'g1',
      );
      await moteur.presenterContenu(
        ContenuPresente(
          page: 604,
          sourate: 114,
          verset: 1,
          presentePar: 'p1',
          emisLe: DateTime.now(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.seance.sortir).last);
      await tester.pumpAndSettle();
      final int avant = moteur.contenusPresentesDemandes.length;
      await tester.tap(find.byKey(FinSeanceEnseignant.retourSalleKey));
      await tester.pumpAndSettle();
      expect(moteur.contenusPresentesDemandes.length, avant);
      expect(find.byKey(_croixRanger), findsNothing);

      // Le Coran en tete de la Bibliotheque s'ouvre a la page 604 et se
      // partage, une seule action.
      await tester.tap(
        find.byKey(const ValueKey<String>('bibliotheque-ouvrir-coran')),
      );
      await tester.pumpAndSettle();
      expect(moteur.contenusPresentesDemandes.length, avant + 1);
      expect(moteur.contenusPresentesDemandes.last.page, 604);
    });

    testWidgets('Lot salle 3 : entrer, aucun support ; ouvrir, fermer, '
        'sortir, revenir : toujours ferme', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await _monterSalle(
        tester,
        surcharges: surcharges(moteur),
        groupeId: 'g1',
      );
      // A l'entree : rien de presente, aucune croix.
      expect(moteur.contenusPresentesDemandes, isEmpty);
      expect(find.byKey(_croixRanger), findsNothing);

      // Ouvrir : la croix « Ranger dans la bibliotheque » apparait.
      await moteur.presenterContenu(
        ContenuPresente(
          page: 604,
          sourate: 114,
          verset: 1,
          presentePar: 'p1',
          emisLe: DateTime.now(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_croixRanger), findsOneWidget);
      // Plus de croix muette ; la ligne a son nom.
      expect(
        find.descendant(
          of: find.byKey(_croixRanger),
          matching: find.text(t.salle.etagere.rangerDocument),
        ),
        findsOneWidget,
      );

      // Fermer : la classe voit le document, la fermeture se confirme (L16) ;
      // un contenu retire part a la classe, la croix disparait.
      await tester.tap(find.byKey(_croixRanger));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.partage.fermerConfirmer).last);
      await tester.pumpAndSettle();
      expect(moteur.contenusPresentesDemandes.last.estRetire, isTrue);
      expect(find.byKey(_croixRanger), findsNothing);

      // Sortir puis revenir : toujours ferme, rien ne repart seul.
      await tester.tap(_commande(t.salle.seance.sortir));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.seance.sortir).last);
      await tester.pumpAndSettle();
      final int avant = moteur.contenusPresentesDemandes.length;
      await tester.tap(find.byKey(FinSeanceEnseignant.retourSalleKey));
      await tester.pumpAndSettle();
      expect(moteur.contenusPresentesDemandes.length, avant);
      expect(find.byKey(_croixRanger), findsNothing);
    });
  });

  // H11-TER (directeur, 18/12/2026, regle 9 : « tout geste courant se voit
  // tout de suite » ; un seul envoi a la fois ; une phrase vraie quand le
  // serveur ou la salle ne confirme pas) : les commandes en direct de la salle.
  group(
    'H11-TER : commandes en direct, un envoi a la fois, la phrase en haut',
    () {
      Future<(FauxMoteurSalle, FauxGestesSalle)> monterEleve(
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        final FauxGestesSalle gestes = FauxGestesSalle();
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
            gestes: gestes,
          ),
        );
        moteur.poser(EtatSalle.connecte);
        moteur.publier(<ParticipantSalle>[
          _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
          _personne(identite: 'e1', role: 'student', nom: 'Yusuf', micro: true),
        ]);
        await tester.pumpAndSettle();
        return (moteur, gestes);
      }

      testWidgets('couper le micro d un eleve : un second appui pendant '
          'l envoi ne part pas, puis le refus revient avec sa phrase', (
        WidgetTester tester,
      ) async {
        final (FauxMoteurSalle _, FauxGestesSalle gestes) = await monterEleve(
          tester,
        );
        gestes.appliquerEnAttente = Completer<void>();
        gestes.appliquerEchec = Exception('serveur video indisponible');
        final String couper = t.salle.gestes.couperMicro(dePrenom: 'de Yusuf');

        await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(couper));
        await tester.pump();
        expect(gestes.gestes, hasLength(1));

        // Le serveur n'a pas repondu : un second appui ne part pas.
        await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(couper));
        await tester.pump();
        expect(gestes.gestes, hasLength(1));
        expect(
          find.text(t.salle.gestes.gesteEchecTitre(prenom: 'Yusuf')),
          findsNothing,
        );

        // Le serveur refuse : la phrase vraie, en haut de l'ecran.
        gestes.appliquerEnAttente!.complete();
        await tester.pump();
        await tester.pump();
        expect(
          find.text(t.salle.gestes.gesteEchecTitre(prenom: 'Yusuf')),
          findsOneWidget,
        );
        expect(find.text(t.salle.gestes.echec), findsOneWidget);
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();

        // Libere : un nouvel essai part (rien n'est reste bloque).
        gestes.appliquerEnAttente = null;
        gestes.appliquerEchec = null;
        await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(couper));
        await tester.pump();
        expect(gestes.gestes, hasLength(2));
        await tester.pumpAndSettle();
      });

      testWidgets('couper un micro deja ferme : le serveur le dit, '
          'l enseignant le lit', (WidgetTester tester) async {
        final (FauxMoteurSalle _, FauxGestesSalle gestes) = await monterEleve(
          tester,
        );
        gestes.applique = false;
        await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(t.salle.gestes.couperMicro(dePrenom: 'de Yusuf')),
        );
        await tester.pump();
        await tester.pump();
        expect(
          find.text(t.salle.gestes.microDejaFermeTitre(dePrenom: 'de Yusuf')),
          findsOneWidget,
        );
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();
      });

      testWidgets('faire reciter, un micro resiste : la recitation commence, '
          'et rien ne pretend que tous les micros sont fermes', (
        WidgetTester tester,
      ) async {
        final (FauxMoteurSalle moteur, FauxGestesSalle gestes) =
            await monterEleve(tester);
        gestes.issueRecitation = IssueRecitation.ouverteEnPartie;
        await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(t.salle.gestes.faireReciter(prenom: 'Yusuf')),
        );
        await tester.pump();
        await tester.pump();
        expect(
          find.text(t.salle.gestes.recitationPartielleTitre),
          findsOneWidget,
        );
        expect(
          find.text(t.salle.gestes.recitationPartielle(prenom: 'Yusuf')),
          findsOneWidget,
        );
        expect(
          find.text(t.salle.gestes.recitationOuverte(prenom: 'Yusuf')),
          findsNothing,
        );
        expect(
          moteur.donneesPubliees.where(
            (PaquetDonnees p) =>
                messageDepuisOctets(p.charge)?.type == typeParoleSalle,
          ),
          isNotEmpty,
          reason: 'la classe sait qui recite',
        );
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();
      });

      testWidgets('ranger le document : un second appui pendant l envoi ne '
          'part pas ; refus : le document reste, la phrase est en haut', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = const Size(1366, 768);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces('teacher')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: AppRole.teacher,
            ),
            ...surchargesMadina15(page: 604),
          ],
          groupeId: 'g1',
        );
        await moteur.presenterContenu(
          ContenuPresente(
            page: 604,
            sourate: 114,
            verset: 1,
            presentePar: 'p1',
            emisLe: DateTime.now(),
          ),
        );
        await tester.pumpAndSettle();
        final int avant = moteur.contenusPresentesDemandes.length;
        moteur.presentationEnAttente = Completer<void>();
        moteur.presentationEchec = Exception('salle indisponible');

        Future<void> ranger() async {
          await tester.tap(find.byKey(_croixRanger));
          await tester.pumpAndSettle();
          await tester.tap(find.text(t.salle.partage.fermerConfirmer).last);
          await tester.pump();
        }

        await ranger();
        expect(moteur.contenusPresentesDemandes.length, avant + 1);
        // Le serveur n'a pas repondu : un second geste ne part pas.
        if (find.byKey(_croixRanger).evaluate().isNotEmpty) {
          await ranger();
        }
        expect(moteur.contenusPresentesDemandes.length, avant + 1);

        // Refus : le document reste ouvert, la phrase vraie est en haut.
        moteur.presentationEnAttente!.complete();
        await tester.pump();
        await tester.pump();
        expect(find.byKey(_croixRanger), findsOneWidget);
        expect(find.text(t.salle.gestes.fermerEchecTitre), findsOneWidget);
        expect(find.text(t.salle.gestes.fermerEchec), findsOneWidget);
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();
      });

      testWidgets('tourner la page de la classe : un second appui pendant '
          'l envoi ne part pas ; refus : la phrase est en haut', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = const Size(1366, 768);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        await _monterSalle(
          tester,
          surcharges: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces('teacher')),
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: AppRole.teacher,
            ),
            ...surchargesMadina15(page: 43),
            pageCoranProvider.overrideWith(
              (Ref _, int n) async => PageCoran(
                numero: n,
                versets: <VersetCoran>[
                  VersetCoran(
                    sourateNumero: 2,
                    numero: 1,
                    texte: 'verset',
                    pageNumero: n,
                  ),
                ],
              ),
            ),
          ],
        );
        await moteur.presenterContenu(_contenu());
        await tester.pumpAndSettle();
        final int avant = moteur.contenusPresentesDemandes.length;
        moteur.presentationEnAttente = Completer<void>();
        moteur.presentationEchec = Exception('salle indisponible');
        final Finder suivante = find
            .bySemanticsLabel(RegExp(t.salle.seance.pageSuivante))
            .first;

        await tester.tap(suivante);
        await tester.pump();
        await tester.tap(suivante);
        await tester.pump();
        expect(moteur.contenusPresentesDemandes.length, avant + 1);

        moteur.presentationEnAttente!.complete();
        await tester.pump();
        await tester.pump();
        expect(find.text(t.salle.gestes.pageEchecTitre), findsOneWidget);
        expect(find.text(t.salle.gestes.pageEchec), findsOneWidget);
        await tester.pump(AppMouvement.annonceGesteMaintien);
        await tester.pumpAndSettle();

        // Libere : la fleche repart (rien n'est reste bloque).
        moteur.presentationEchec = null;
        moteur.presentationEnAttente = null;
        await tester.tap(suivante);
        await tester.pumpAndSettle();
        expect(moteur.contenusPresentesDemandes.length, avant + 2);
      });

      testWidgets('faire reciter : un second appui pendant l envoi ne part '
          'pas deux fois', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = FauxMoteurSalle();
        final _GestesLents gestes = _GestesLents();
        await _monterSalle(
          tester,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('teacher')),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: AppRole.teacher,
            gestes: gestes,
          ),
        );
        moteur.poser(EtatSalle.connecte);
        moteur.publier(<ParticipantSalle>[
          _personne(identite: 't1', role: 'teacher', nom: 'Omar', local: true),
          _personne(identite: 'e1', role: 'student', nom: 'Yusuf', micro: true),
        ]);
        await tester.pumpAndSettle();
        final String reciter = t.salle.gestes.faireReciter(prenom: 'Yusuf');
        for (int i = 0; i < 2; i++) {
          await tester.tap(find.byKey(const ValueKey<String>('gestes-e1')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(reciter));
          await tester.pump();
        }
        expect(gestes.appels, 1);
        gestes.accord.complete(IssueRecitation.ouverte);
        await tester.pump();
        await tester.pump();
        expect(gestes.appels, 1);
        await tester.pump(AppMouvement.alerteChrono);
        await tester.pumpAndSettle();
      });
    },
  );

  // Directeur, test en production du 26/10/2026 (09:15) : le jeton LiveKit ne
  // porte aucun nom. La salle nomme chacun par l'annuaire de la seance
  // (« Sayyida Amina », « Yasmine »), montre la photo quand elle est connue,
  // et ne rend jamais l'identite technique.
  group('Annuaire de seance : des noms, jamais une identite', () {
    const String idProf = '7c1e9a40-1b2d-4c55-9e1a-0000000000aa';
    const String idEleve = '7c1e9a40-1b2d-4c55-9e1a-0000000000bb';
    const String idInconnu = '7c1e9a40-1b2d-4c55-9e1a-0000000000cc';
    const String url = 'https://exemple.invalid/amina.webp';

    GroupSummaryVM classe(String? photo, {String? seance}) => groupe(
      groupeId: 'g1',
      libelle: 'Classe du soir',
      nombreMembres: 3,
      seuilMax: 6,
      enseignant: EnseignantVM(
        enseignantId: idProf,
        titre: TitreEnseignant.sayyida,
        nomAffichage: 'Amina',
        photoUrlOuCle: photo,
      ),
      prochaineSeance: seance == null
          ? null
          : OccurrenceSeance(
              sessionId: seance,
              debutUtc: DateTime.utc(2026, 10, 26, 18),
              duree: const Duration(hours: 1),
              fuseauReferenceGroupe: 'Europe/Paris',
            ),
    );

    /// [entree] : `billet` (la Classe dans le billet), `accueil` (l'eleve
    /// arrive par son accueil, sans Classe dans le billet), `aucune`.
    Future<void> monter(
      WidgetTester tester, {
      required String? photo,
      String entree = 'billet',
      String role = 'student',
      ProfilEnseignant? profil,
      List<GroupeEnseignant> groupesEnseignant = const <GroupeEnseignant>[],
      List<SeanceEnseignant> seancesEnseignant = const <SeanceEnseignant>[],
    }) async {
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final bool prof = role == 'teacher';
      await _monterSalle(
        tester,
        groupeId: entree == 'billet' ? 'g1' : null,
        surcharges: <Override>[
          ..._surcharges(
            video: FauxServiceVideo(acces0: _acces(role)),
            moteur: moteur,
            preVol: FauxServicePreVol(),
            role: prof ? AppRole.teacher : AppRole.student,
            groupesEnseignant: groupesEnseignant,
            seancesEnseignant: seancesEnseignant,
            presence: FauxServicePresence(
              lignes: <PresenceParticipant>[
                _presence(
                  EtatPresence.presente,
                  profilId: idProf,
                  prenom: 'Amina',
                  role: 'teacher',
                ),
                _presence(
                  EtatPresence.presente,
                  profilId: idEleve,
                  prenom: 'Yasmine',
                ),
              ],
            ),
          ),
          groupeProvider.overrideWith(
            (Ref _, String _) async =>
                entree == 'billet' ? classe(photo) : null,
          ),
          mesGroupesProvider.overrideWith(
            (Ref _) async => entree == 'accueil'
                ? <GroupSummaryVM>[classe(photo, seance: _seance)]
                : const <GroupSummaryVM>[],
          ),
          profilEnseignantParIdProvider.overrideWith(
            (Ref _, String id) async => id == idProf ? profil : null,
          ),
          // La photo vient de la source unique, par l'id de la personne ; plus
          // de cle copiee de l'annuaire.
          photoPersonneProvider.overrideWith(
            (Ref _, String id) async =>
                id == idProf && photo != null ? url : null,
          ),
        ],
      );
      // Le jeton ne porte que l'identite : aucun nom.
      moteur.publier(<ParticipantSalle>[
        _personne(identite: idEleve, role: 'student', nom: '', local: !prof),
        _personne(identite: idProf, role: 'teacher', nom: '', local: prof),
        _personne(identite: idInconnu, role: 'student', nom: ''),
      ]);
      await tester.pumpAndSettle();
    }

    void aucuneIdentite(WidgetTester tester) {
      for (final Element e in find.byType(RichText).evaluate()) {
        final String texte = (e.widget as RichText).text.toPlainText();
        for (final String id in <String>[idProf, idEleve, idInconnu]) {
          expect(
            texte,
            isNot(contains(id)),
            reason: 'identite rendue : $texte',
          );
        }
      }
    }

    testWidgets('eleve : Sayyida Amina avec sa photo, l inconnu sans nom', (
      WidgetTester tester,
    ) async {
      await monter(tester, photo: '$idProf/amina.webp');
      expect(find.textContaining('Sayyida Amina'), findsWidgets);
      // PHOTOS-2b (pilote, 04/11/2026) : chez l'eleve, un camarade
      // inconnu n'a aucun nom, jamais « Participant ».
      expect(find.text(t.salle.participant), findsNothing);
      aucuneIdentite(tester);
      // La photo rendue quand le profil en a une.
      expect(
        tester
            .widgetList<AvatarTile>(find.byType(AvatarTile))
            .where((AvatarTile a) => a.urlSignee == url),
        isNotEmpty,
      );
    });

    testWidgets('sans photo : le cercle des initiales, sans URL', (
      WidgetTester tester,
    ) async {
      await monter(tester, photo: null);
      aucuneIdentite(tester);
      expect(
        tester
            .widgetList<AvatarTile>(find.byType(AvatarTile))
            .where((AvatarTile a) => a.urlSignee != null),
        isEmpty,
      );
    });

    testWidgets('sans Classe connue : le prenom seul, jamais l identite', (
      WidgetTester tester,
    ) async {
      await monter(tester, photo: null, entree: 'aucune');
      expect(find.textContaining('Amina'), findsWidgets);
      expect(find.textContaining('Sayyida'), findsNothing);
      aucuneIdentite(tester);
    });

    // Revue de la PR 60 (26/10/2026) : l'enseignant ne lit pas la vue des
    // familles ; sa propre fiche (`teacher_profiles`) le nomme et le montre.
    testWidgets('enseignant dans sa salle : Sayyida Amina et sa photo, '
        'sans Classe lisible', (WidgetTester tester) async {
      await monter(
        tester,
        photo: null,
        entree: 'aucune',
        role: 'teacher',
        profil: const ProfilEnseignant(
          prenom: 'Amina',
          identifiant: 'RA-26-1001',
          titre: 'sayyida',
          clePhoto: '$idProf/amina.webp',
        ),
      );
      // La salle recoit le nom titre (haut de la salle, vignette) et la
      // photo de sa vignette ; ici, sans camera, aucune image ne la couvre.
      expect(
        tester.widget<SalleSeance>(find.byType(SalleSeance)).vue.nomEnseignant,
        'Sayyida Amina',
      );
      // La vignette porte l'id de la personne montree ; sa photo se lit a la
      // source unique, plus jamais par une URL copiee.
      final PorteeMediaSalle portee = tester.widget<PorteeMediaSalle>(
        find.byType(PorteeMediaSalle),
      );
      expect(portee.identiteVignette, idProf);
      expect(portee.photoVignette, isNull);
      aucuneIdentite(tester);
    });

    // Le nom de la Classe en haut de la salle : l'enseignant ne lit pas la
    // vue des familles (`mes_groupes_famille_v`) ; ses Classes viennent de
    // `mes_groupes_v`.
    testWidgets('enseignant : le nom de sa Classe, lu par ses Classes', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        photo: null,
        role: 'teacher',
        groupesEnseignant: <GroupeEnseignant>[
          GroupeEnseignant(
            id: 'g1',
            libelle: 'Classe An-Nour',
            type: TypePublicGroupe.enfant,
            seuilMax: 6,
            creneau: const Creneau(jour: 1, heure: 18, fuseau: 'Europe/Paris'),
            nbMembres: 3,
            creeLe: DateTime.utc(2026, 9, 1),
          ),
        ],
      );
      expect(
        tester.widget<SalleSeance>(find.byType(SalleSeance)).vue.nomClasse,
        'Classe An-Nour',
      );
      // La vue des familles, surchargee avec une autre Classe, n'est pas lue.
      expect(find.textContaining('Classe du soir'), findsNothing);
    });

    // Dette (d) : la carte de fin de seance de l'enseignant n'affichait aucun
    // nom de Classe tant que `mes_groupes_v` n'etait pas charge. La seance de
    // l'enseignant porte deja le nom de sa Classe.
    testWidgets(
      'enseignant : Classes pas chargees, le nom vient de sa seance',
      (WidgetTester tester) async {
        await monter(
          tester,
          photo: null,
          role: 'teacher',
          seancesEnseignant: <SeanceEnseignant>[
            SeanceEnseignant(
              id: _seance,
              debut: DateTime.utc(2026, 10, 26, 18),
              fin: DateTime.utc(2026, 10, 26, 19),
              statut: StatutSeance.terminee,
              nbParticipants: 3,
              cahierDepose: false,
              groupeId: 'g1',
              groupeLibelle: 'Classe An-Nour',
            ),
          ],
        );
        expect(
          tester.widget<SalleSeance>(find.byType(SalleSeance)).vue.nomClasse,
          'Classe An-Nour',
        );
      },
    );

    testWidgets('enseignant hors de ses Classes : aucun nom de Classe', (
      WidgetTester tester,
    ) async {
      await monter(tester, photo: null, role: 'teacher');
      expect(
        tester.widget<SalleSeance>(find.byType(SalleSeance)).vue.nomClasse,
        isEmpty,
      );
    });

    // Revue de la PR 60 : l'eleve qui entre par son accueil n'a pas de
    // Classe dans son billet ; la Classe de cette seance la donne.
    testWidgets('eleve arrive par son accueil : l enseignant titre', (
      WidgetTester tester,
    ) async {
      await monter(tester, photo: null, entree: 'accueil');
      expect(find.textContaining('Sayyida Amina'), findsWidgets);
      aucuneIdentite(tester);
    });
  });

  // L'attente REELLE de l'entree est l'avant-salle elle-meme : l'image et le
  // micro y sont, une phrase dit ce qu'on attend, et la salle prete arrive a la
  // meme image qu'avant, sans voile.
  group('SALLE-1C : l attente de l entree, sans arche', () {
    setUp(RepriseSalle.oublier);

    /// Monte la salle d'un eleve sur un moteur lent ; [rechargement] : la
    /// reprise de l'onglet porte deja cette seance.
    Future<_MoteurLent> monterLente(
      WidgetTester tester, {
      bool rechargement = false,
    }) async {
      RepriseSalle.oublier();
      if (rechargement) {
        RepriseSalle.retenir(
          BilletSalle(sessionId: _seance, emisA: DateTime.now()),
        );
      }
      final _MoteurLent moteur = _MoteurLent();
      await _monterSalle(
        tester,
        surcharges: _surcharges(
          video: FauxServiceVideo(acces0: _acces('student')),
          moteur: moteur,
          preVol: FauxServicePreVol(),
        ),
        auRepos: false,
      );
      return moteur;
    }

    /// Le nombre d'images, depuis la fin de la connexion, avant que la
    /// salle soit la et recoive les gestes.
    Future<int> imagesJusquALaSalle(
      WidgetTester tester,
      _MoteurLent moteur,
    ) async {
      moteur.porte.complete();
      int images = 0;
      while (find.byType(SalleSeance).evaluate().isEmpty && images < 20) {
        await tester.pump();
        images++;
      }
      return images;
    }

    testWidgets('pendant la connexion l attente dit ce qu on attend, sans '
        'arche ; la salle prete est utilisable a la meme image qu avant, sans '
        'voile', (WidgetTester tester) async {
      final _MoteurLent sans = await monterLente(tester, rechargement: true);
      final int reference = await imagesJusquALaSalle(tester, sans);

      await tester.pumpWidget(const SizedBox.shrink());
      final _MoteurLent avec = await monterLente(tester);
      // L'attente reelle : l'avant-salle, sa phrase, jamais une arche.
      expect(find.byType(AvantSalle), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('avant-salle-statut')),
        findsOneWidget,
      );
      expect(find.byType(SalleSeance), findsNothing);
      final int images = await imagesJusquALaSalle(tester, avec);
      expect(images, reference);
      expect(find.byType(AvantSalle), findsNothing);
      expect(find.byType(SalleSeance).hitTestable(), findsOneWidget);
      expect(find.byKey(PassageSalle.cleVoile), findsNothing);
      RepriseSalle.oublier();
    });
  });

  // C7-BUGS 1 (directeur, 01/12/2026 : « j'ai change le theme de l'appareil
  // en plein cours et l'app a plante ») : la salle suit le theme du systeme ;
  // le passage clair vers sombre, puis retour, ne jette rien.
  // C7-BUGS 4 (directeur, 01/12/2026 : « j'ai interdit ces elements mobiles
  // qui s'etirent sur web ») : l'impasse de la salle (« Vous continuez sur
  // l'autre appareil », lien coupe...) garde ses boutons a la largeur d'un
  // ecran resultat, jamais celle de la fenetre.
  for (final Size taille in <Size>[
    const Size(390, 844),
    const Size(1280, 800),
    const Size(1440, 900),
  ]) {
    for (final bool sombre in <bool>[false, true]) {
      testWidgets('C7-BUGS 4 : l impasse ne s etire pas a '
          '${taille.width.toInt()}${sombre ? ' sombre' : ''}', (
        WidgetTester tester,
      ) async {
        if (dossierCapture != null) {
          await tester.runAsync(chargerPolicesDuDepot);
          masquerRubanDebug();
        }
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _monterSalle(
          tester,
          themeMode: sombre ? ThemeMode.dark : ThemeMode.light,
          surcharges: _surcharges(
            video: FauxServiceVideo(acces0: _acces('student')),
            moteur: FauxMoteurSalle()..erreurEntree = StateError('lien coupe'),
            preVol: FauxServicePreVol(),
          ),
        );
        if (dossierCapture != null) {
          await capturerVue(
            tester,
            'c7_${Platform.environment['C7_PHASE'] ?? 'apres'}_impasse_'
            '${taille.width.toInt()}_${sombre ? 'sombre' : 'clair'}',
          );
        }
        final Finder boutons = find.byType(ActionPrincipale);
        expect(boutons, findsWidgets);
        for (final Element e in boutons.evaluate()) {
          expect(
            tester.getSize(find.byWidget(e.widget)).width,
            lessThanOrEqualTo(AppPage.largeurEtatVide),
          );
        }
      });
    }
  }

  group('C7-BUGS 1 : changer le theme de l appareil en pleine seance', () {
    for (final String role in <String>['teacher', 'student']) {
      for (final Size taille in <Size>[
        const Size(1280, 800),
        const Size(412, 915),
      ]) {
        for (final bool page in <bool>[false, true]) {
          testWidgets('$role, ${taille.width.toInt()}, page $page : clair, '
              'sombre, clair', (WidgetTester tester) async {
            tester.view.physicalSize = taille;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.light;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
            final FauxMoteurSalle moteur = FauxMoteurSalle();
            await _monterSalle(
              tester,
              themeMode: ThemeMode.system,
              surcharges: <Override>[
                ..._surcharges(
                  video: FauxServiceVideo(acces0: _acces(role)),
                  moteur: moteur,
                  preVol: FauxServicePreVol(),
                  role: role == 'teacher' ? AppRole.teacher : AppRole.student,
                ),
                ...surchargesMadina15(page: 43),
                pageCoranProvider.overrideWith(
                  (Ref _, int n) async => PageCoran(
                    numero: n,
                    versets: <VersetCoran>[
                      VersetCoran(
                        sourateNumero: 2,
                        numero: 1,
                        texte: 'verset',
                        pageNumero: n,
                      ),
                    ],
                  ),
                ),
              ],
            );
            if (page) await moteur.presenterContenu(_contenu());
            moteur.publier(<ParticipantSalle>[
              _personne(
                identite: 't1',
                role: 'teacher',
                nom: 'Omar',
                local: role == 'teacher',
              ),
              _personne(
                identite: 'e1',
                role: 'student',
                nom: 'Khadija',
                local: role == 'student',
              ),
            ]);
            await tester.pumpAndSettle();
            expect(find.byType(SalleSeance), findsOneWidget);
            for (final Brightness b in <Brightness>[
              Brightness.dark,
              Brightness.light,
              Brightness.dark,
            ]) {
              tester.platformDispatcher.platformBrightnessTestValue = b;
              for (int i = 0; i < 12; i++) {
                await tester.pump(const Duration(milliseconds: 25));
                expect(tester.takeException(), isNull, reason: '$b image $i');
              }
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byType(SalleSeance), findsOneWidget);
            }
          });
        }
      }
    }
  });

  // Ici : la VRAIE racine, le VRAI routeur, une sonde a la place de l'image
  // video, et le theme change par deux entrees reelles : le controleur des
  // preferences (celui qu'ecrivent la bascule soleil / lune et la page
  // Apparence), puis le theme de l'appareil sous « Systeme ». La salle ne doit
  // ni se remonter, ni liberer son moteur, ni remonter la video. Constat : dans
  // la vraie `/salle` a 1280, ni l'enseignant (colonne) ni l'eleve (en-tete
  // plein cadre) n'affichent de `BasculeTheme` ; la bascule se teste donc par
  // le controleur qu'elle appelle.
  for (final (String role, bool parAppareil) cas in <(String, bool)>[
    ('teacher', false),
    ('student', false),
    ('teacher', true),
    ('student', true),
  ]) {
    final String role = cas.$1;
    final bool parAppareil = cas.$2;
    testWidgets('C7-BUGS 1 : chaine reelle, $role, theme change par '
        '${parAppareil ? 'l appareil' : 'les preferences'}', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      SondeVideo.remettreAZero();
      final _MoteurSonde moteur = _MoteurSonde();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ..._surcharges(
              video: FauxServiceVideo(acces0: _acces(role)),
              moteur: moteur,
              preVol: FauxServicePreVol(),
              role: role == 'teacher' ? AppRole.teacher : AppRole.student,
            ),
            ...surchargesMadina15(page: 43),
          ],
          child: TranslationProvider(child: const RewayahApp()),
        ),
      );
      await tester.pump();
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byType(RewayahApp)),
      );
      conteneur
          .read(routeurProvider)
          .go(
            Routes.salle,
            extra: BilletSalle(sessionId: _seance, emisA: DateTime.now()),
          );
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // La route /salle montre l'avant-salle ; on n'entre qu'au toucher de «
      // Rejoindre la salle ».
      final Finder rejoindre = find.byKey(
        const ValueKey<String>('avant-salle-rejoindre'),
      );
      expect(rejoindre, findsOneWidget);
      await tester.tap(rejoindre);
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      moteur.publier(<ParticipantSalle>[
        _personne(
          identite: 't1',
          role: 'teacher',
          nom: 'Omar',
          local: role == 'teacher',
          camera: true,
        ),
        _personne(
          identite: 'e1',
          role: 'student',
          nom: 'Khadija',
          local: role == 'student',
          camera: true,
        ),
      ]);
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(SalleSeance), findsOneWidget);
      expect(SondeVideo.montages, greaterThan(0), reason: 'video rendue');
      final State<SallePage> salle = tester.state<State<SallePage>>(
        find.byType(SallePage),
      );
      final int montages = SondeVideo.montages;
      final int demontages = SondeVideo.demontages;
      final int constructions = SondeVideo.constructions;

      for (final PreferenceTheme theme in <PreferenceTheme>[
        PreferenceTheme.sombre,
        PreferenceTheme.clair,
      ]) {
        if (parAppareil) {
          // Preference « Systeme » (le defaut) : le theme suit l'appareil.
          tester.platformDispatcher.platformBrightnessTestValue =
              theme == PreferenceTheme.sombre
              ? Brightness.dark
              : Brightness.light;
        } else {
          // Ce que fait chaque segment de la `BasculeTheme`.
          conteneur.read(preferencesLocalesProvider.notifier).theme(theme);
        }
        for (int i = 0; i < 16; i++) {
          await tester.pump(const Duration(milliseconds: 25));
          expect(tester.takeException(), isNull, reason: '$theme image $i');
        }
        expect(
          Theme.of(tester.element(find.byType(SalleSeance))).brightness,
          theme == PreferenceTheme.sombre ? Brightness.dark : Brightness.light,
        );
        expect(
          tester.state<State<SallePage>>(find.byType(SallePage)),
          same(salle),
          reason: 'la salle ne se remonte pas ($theme)',
        );
      }
      expect(moteur.liberations, 0, reason: 'le moteur n est pas libere');
      expect(SondeVideo.montages, montages, reason: 'video non remontee');
      expect(SondeVideo.demontages, demontages, reason: 'video non demontee');
      expect(
        SondeVideo.constructions,
        greaterThanOrEqualTo(constructions),
        reason: 'la video se redessine sur place',
      );
    });
  }
}

/// C7-BUGS 1 : la sonde posee a la place de l'image video. Elle compte ses
/// montages, demontages et constructions.
class SondeVideo extends StatefulWidget {
  /// Cree la sonde de [identite].
  const SondeVideo({required this.identite, super.key});

  /// La personne filmee.
  final String identite;

  /// Nombre d'`initState`.
  static int montages = 0;

  /// Nombre de `dispose`.
  static int demontages = 0;

  /// Nombre de `build`.
  static int constructions = 0;

  /// Remet les compteurs a zero.
  static void remettreAZero() {
    montages = 0;
    demontages = 0;
    constructions = 0;
  }

  @override
  State<SondeVideo> createState() => _EtatSondeVideo();
}

class _EtatSondeVideo extends State<SondeVideo> {
  @override
  void initState() {
    super.initState();
    SondeVideo.montages++;
  }

  @override
  void dispose() {
    SondeVideo.demontages++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SondeVideo.constructions++;
    return const SizedBox.expand();
  }
}

/// C7-BUGS 1 : le faux moteur dont l'image video est une [SondeVideo], et qui
/// compte ses liberations.
class _MoteurSonde extends FauxMoteurSalle {
  int liberations = 0;

  @override
  Widget? renduVideo(String identite) =>
      SondeVideo(key: ValueKey<String>('sonde-$identite'), identite: identite);

  @override
  Future<void> liberer() async {
    liberations++;
    await super.liberer();
  }
}

/// Un moteur qui retient s'il savait, au moment d'entrer, ou demander un jeton
/// neuf.
class _MoteurReprise extends FauxMoteurSalle implements RepriseAutomatique {
  Future<AccesSalle> Function()? _source;
  bool? sourceALEntree;

  @override
  set sourceJeton(Future<AccesSalle> Function()? source) => _source = source;

  @override
  void premierPlan({required bool visible}) {}

  @override
  Future<void> rejoindre(AccesSalle acces, {ChoixCamera? camera}) {
    sourceALEntree ??= _source != null;
    return super.rejoindre(acces, camera: camera);
  }
}

/// Un moteur dont l'entree attend qu'on lui ouvre la porte (la connexion reelle
/// prend du temps).
class _MoteurLent extends FauxMoteurSalle {
  final Completer<void> porte = Completer<void>();

  @override
  Future<void> rejoindre(AccesSalle acces, {ChoixCamera? camera}) async {
    await porte.future;
    return super.rejoindre(acces);
  }
}

/// La croix « Ranger dans la bibliotheque » de la salle plein ecran.
const Key _croixRanger = ValueKey<String>('salle-ranger-support');

/// Un moteur qui sait dire que la salle a ete ouverte ailleurs.
class _MoteurOuvertAilleurs extends FauxMoteurSalle implements MotifEchecSalle {
  @override
  bool ouverteAilleurs = false;
}

/// Un moteur qui sait dire que le serveur a ferme la salle, et qui annonce les
/// droits que le serveur change.
class _ClocheSalle implements JoueurCloche {
  int sonneries = 0;

  @override
  Future<bool> sonner() async {
    sonneries++;
    return true;
  }
}

class _MoteurFermeture extends FauxMoteurSalle
    implements FermetureParLeServeur, DroitsPublicationVivants {
  @override
  bool salleFermee = false;

  @override
  DateTime? finPorteUtc;

  /// Point 4 : les coupures locales demandees.
  int fermeturesLocales = 0;

  @override
  Future<void> fermerLocalement() async {
    fermeturesLocales++;
    salleFermee = true;
    poser(EtatSalle.echec);
  }

  final StreamController<AccesSalle> _accesChanges =
      StreamController<AccesSalle>.broadcast();

  @override
  Stream<AccesSalle> get accesMisAJour => _accesChanges.stream;

  /// Le serveur change les droits du participant local.
  void accorder(AccesSalle acces) => _accesChanges.add(acces);
}

ParticipantSalle _participantFermeture(
  String identite,
  String role, {
  bool local = false,
}) => ParticipantSalle(
  identite: identite,
  nom: '',
  role: role,
  estLocal: local,
  micro: false,
  camera: false,
  parle: false,
  qualite: QualiteLien.bonne,
);

/// Des pistes d'essai dont la fermeture attend [liberation] ; [fermee] ne passe
/// a vrai qu'une fois la camera et le micro rendus.
class _PistesLentes implements PistesEssai {
  final Completer<void> liberation = Completer<void>();
  bool fermee = false;
  int fermetures = 0;
  final ValueNotifier<double> _niveau = ValueNotifier<double>(0);

  @override
  Widget? apercu() => null;

  @override
  ValueListenable<double> get niveau => _niveau;

  @override
  String? get cameraId => null;

  @override
  String? get microId => null;

  @override
  bool get cameraRefusee => false;

  @override
  Future<void> fermer() async {
    fermetures++;
    await liberation.future;
    fermee = true;
  }
}

/// Un essai dont l'accord du navigateur attend [accord].
class _EssaiAttendu implements EssaiMateriel {
  _EssaiAttendu(this.pistes);

  final _PistesLentes pistes;
  final Completer<void> accord = Completer<void>();
  int ouvertures = 0;

  @override
  Future<List<AppareilEssai>> appareils() async => const <AppareilEssai>[];

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    ouvertures++;
    await accord.future;
    return pistes;
  }
}

/// Un pre-vol qui note, a chaque mesure, si l'essai avait deja rendu la
/// camera et le micro.
class _PreVolApresEssai extends FauxServicePreVol {
  _PreVolApresEssai(this.pistes);

  final _PistesLentes pistes;
  final List<bool> essaiFermeAuPreVol = <bool>[];

  @override
  Future<ResultatPreVol> verifier() {
    essaiFermeAuPreVol.add(pistes.fermee);
    return super.verifier();
  }
}

/// « Faire reciter » dont le serveur n'a pas encore repondu.
class _GestesLents extends FauxGestesSalle {
  int appels = 0;
  final Completer<IssueRecitation> accord = Completer<IssueRecitation>();

  @override
  Future<IssueRecitation> faireReciter(String seanceId, String eleveId) {
    appels++;
    return accord.future;
  }
}
