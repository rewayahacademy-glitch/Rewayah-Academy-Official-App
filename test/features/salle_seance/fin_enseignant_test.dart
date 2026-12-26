// Fin de seance enseignant et adaptateur `/salle`.
//
// Textes exacts, recapitulatif derive de la MEME liste que le compteur (I-6),
// aucune mention d'enregistrement, jamais « absent » ; jamais rendu pour
// l'eleve ni la guidee. `DepuisSalle` : role sans salle de seance = null
// (controleur invisible), annonce d'observation a l'enseignant.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/vue_salle.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/depuis_salle.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/demo_salle_page.dart';
import '../../support/demo/seance_demo.dart';
import '../../support/garde_interface.dart';

void _rien() {}
void _aller(String _) {}

const ActionsSeance _actions = ActionsSeance(
  onRetour: _rien,
  onNotifications: _rien,
  onReglages: _rien,
  onCompte: _rien,
  onNaviguer: _aller,
);

const Map<String, Size> _tailles = <String, Size>{
  'mobile': Size(390, 844),
  'web etroit': Size(640, 1000),
  'desktop': Size(1440, 900),
};

const Key _recap = ValueKey<String>('fin-recapitulatif');

Future<void> _monterFin(
  WidgetTester tester,
  Size taille, {
  VueSeance? vue,
  bool indisponible = false,
  ThemeMode mode = ThemeMode.light,
  VoidCallback? onRetournerSalle,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      FinSeanceEnseignant(
        vue:
            vue ??
            DonneesSeanceDemo.vue(RoleSeance.enseignant, EtatDemoSalle.fin),
        actions: _actions,
        onOuvrirCahier: _rien,
        onRevenirJournee: _rien,
        onRetournerSalle: onRetournerSalle,
        cahierIndisponible: indisponible,
      ),
      themeMode: mode,
    ),
  );
  await tester.pumpAndSettle();
}

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: role == 'teacher' || role == 'student',
    peutPublierVideo: role == 'teacher',
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: role == 'masked_controller',
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

VueSalle _salle(
  String role, {
  List<ParticipantSalle> participants = const <ParticipantSalle>[],
}) => VueSalle.depuis(
  materielPret: true,
  acces: _acces(role),
  etatMoteur: EtatSalle.connecte,
  participants: participants,
  qualite: QualiteLien.bonne,
);

PresenceParticipant _ligne(
  String prenom,
  String role,
  EtatPresence etat, {
  DateTime? entre,
}) => PresenceParticipant(
  profilId: 'p-$prenom',
  role: role,
  prenom: prenom,
  identifiantImmuable: 'i-$prenom',
  etat: etat,
  consolide: false,
  entreLe: entre,
);

void main() {
  group('CLV-10 : retours de relecture T7', () {
    test('0 et 1 au singulier, puis pluriel', () {
      expect(libelleConnectes(0), '0 élève présent');
      expect(libelleConnectes(1), '1 élève présent');
      expect(libelleConnectes(2), '2 élèves présents');
      expect(libelleInscrits(0), 'sur 0 inscrit');
      expect(libelleInscrits(3), 'sur 3 inscrits');
    });

    test('le cahier ne s ouvre que vers une route existante', () {
      final GoRouter sansCahier = GoRouter(
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
        ],
      );
      final GoRouter avecCahier = GoRouter(
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
          GoRoute(
            path: '${Routes.enseignantSeance}/:seanceId/point',
            builder: (_, _) => const SizedBox(),
          ),
        ],
      );
      expect(cheminPointOuvrable(sansCahier.configuration, 's1'), isNull);
      expect(cheminPointOuvrable(avecCahier.configuration, ''), isNull);
      expect(
        cheminPointOuvrable(avecCahier.configuration, 's1'),
        Routes.pointSeancePour('s1'),
      );
    });
  });

  group('CLV-10 : fin de seance enseignant', () {
    // Apres « Quitter », la seance continue ; l'ecran ne dit ni « Seance
    // terminee » ni « Terminee », et propose d'y retourner.
    for (final MapEntry<String, Size> taille in _tailles.entries) {
      testWidgets('UX-040 : seance quittee, jamais « terminee » '
          '(${taille.key})', (WidgetTester tester) async {
        final VueSeance base = DonneesSeanceDemo.vue(
          RoleSeance.enseignant,
          EtatDemoSalle.fin,
        );
        await _monterFin(
          tester,
          taille.value,
          vue: base.copyWith(
            fin: FinSeance(
              finA: base.fin!.finA,
              cahierACompleter: true,
              close: false,
            ),
          ),
          onRetournerSalle: _rien,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(t.salle.fin.titre), findsNothing);
        expect(find.text(t.salle.fin.enseignant.terminee), findsNothing);
        expect(find.text(t.salle.fin.quitteTitre), findsWidgets);
        expect(find.byKey(FinSeanceEnseignant.retourSalleKey), findsOneWidget);
      });

      // 26/12/2026 : le serveur n'accepte le point qu'une fois le cours fini.
      testWidgets('sorti avant la fin : le point ne s ecrit pas encore, aucun '
          'bouton n y mene (${taille.key})', (WidgetTester tester) async {
        final VueSeance base = DonneesSeanceDemo.vue(
          RoleSeance.enseignant,
          EtatDemoSalle.fin,
        );
        await _monterFin(
          tester,
          taille.value,
          vue: base.copyWith(
            fin: FinSeance(
              finA: base.fin!.finA,
              cahierACompleter: true,
              close: false,
              coursFini: false,
            ),
          ),
          onRetournerSalle: _rien,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(t.salle.fin.enseignant.ouvrirCahier), findsNothing);
        expect(find.text(t.salle.fin.enseignant.phrase), findsNothing);
        expect(find.text(t.salle.fin.enseignant.sortie), findsOneWidget);
        expect(find.text(t.salle.fin.enseignant.fin), findsNothing);
        expect(
          find.text(t.salle.fin.enseignant.phraseAvantLaFin),
          findsOneWidget,
        );
        expect(
          find.text(t.salle.fin.enseignant.cahierApresLeCours),
          findsOneWidget,
        );
        expect(find.byKey(FinSeanceEnseignant.retourSalleKey), findsOneWidget);
      });
    }

    for (final MapEntry<String, Size> taille in _tailles.entries) {
      testWidgets('textes exacts, sans mention ni absent (${taille.key})', (
        WidgetTester tester,
      ) async {
        await _monterFin(tester, taille.value);
        expect(tester.takeException(), isNull);
        for (final String texte in <String>[
          'Séance terminée',
          "Le point de fin de séance vous attend. Tant qu'il manque, la paie du mois attend.",
          'Sayyid Ibrahim',
          'Fin',
          // Sans fuseau de profil lu (ce test), l'heure est celle de
          // l'appareil, et l'ecran le dit.
          '18:45 · Heure de cet appareil',
          '2 élèves présents',
          'sur 3 inscrits',
          'Point de fin de séance',
          'À écrire',
          'Écrire le point de fin de séance',
          'Revenir à ma journée',
        ]) {
          expect(find.text(texte), findsWidgets, reason: texte);
        }
        expect(find.text('Classe An-Nour'), findsWidgets);
        expect(find.byKey(_recap), findsOneWidget);
        // Aucune mention d'enregistrement, aucune presence au sens J3.
        expect(find.text(t.salle.bandeauPermanent), findsNothing);
        expect(find.textContaining('bsent'), findsNothing);
        // Apres la fin, « Present » dit l'etat (les chiffres viennent de la
        // liste du serveur) ; « absent » reste exclu ici.
        expect(find.textContaining('Foyer'), findsNothing);
        final bool desktop = taille.key == 'desktop';
        // En-tete « Terminee » et rail : desktop seulement (images).
        expect(find.text('Terminée'), desktop ? findsOneWidget : findsNothing);
        // La barre de l'enseignant (NavShell), jamais un rail a part ; aucune
        // barre basse au telephone.
        expect(find.byKey(const ValueKey<String>('rail-seance')), findsNothing);
        expect(find.byType(NavShell), desktop ? findsOneWidget : findsNothing);
      });
    }

    // Lot salle 3 : sur ordinateur, la fin tient dans 1440 x 768 sans
    // defilement ; carte et actions cote a cote ; « Retourner dans la salle »
    // seule action pleine.
    for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets('ordinateur 1440 x 768 : tout tient, sans defilement '
          '(${mode.name})', (WidgetTester tester) async {
        await _monterFin(
          tester,
          const Size(1440, 768),
          mode: mode,
          onRetournerSalle: _rien,
        );
        expect(tester.takeException(), isNull);
        final ScrollableState defile = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(FinSeanceEnseignant),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(defile.position.maxScrollExtent, 0);
        verifierUnSeulBoutonPlein(tester);
        final Finder retour = find.byKey(FinSeanceEnseignant.retourSalleKey);
        expect(tester.widget(retour), isA<ActionPrincipale>());
        expect(
          tester.widget<ActionPrincipale>(retour).niveau,
          NiveauAction.principale,
        );
        // La carte au debut, les actions a la fin, sur la meme hauteur.
        final Rect carte = tester.getRect(find.byKey(_recap));
        final Rect bouton = tester.getRect(retour);
        expect(bouton.left, greaterThan(carte.right));
        expect(bouton.top, lessThan(carte.bottom));
        expect(
          find.widgetWithText(LienFleche, 'Écrire le point de fin de séance'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(LienFleche, 'Revenir à ma journée'),
          findsOneWidget,
        );
      });
    }

    testWidgets('sombre, sans debordement', (WidgetTester tester) async {
      await _monterFin(tester, const Size(390, 844), mode: ThemeMode.dark);
      expect(tester.takeException(), isNull);
    });

    // « Reessayer » refaisait la meme recherche de route, sans effet ; il
    // disparait, la phrase dit ou remplir le cahier.
    for (final Size taille in const <Size>[Size(1440, 900), Size(390, 844)]) {
      testWidgets('etat d erreur : la phrase, aucun Reessayer fictif '
          '(${taille.width.toInt()})', (WidgetTester tester) async {
        await _monterFin(tester, taille, indisponible: true);
        expect(
          find.text(t.salle.fin.enseignant.recharge1.erreurCahier),
          findsOneWidget,
        );
        expect(find.text(t.commun.reessayer), findsNothing);
        expect(find.text('Écrire le point de fin de séance'), findsNothing);
        expect(
          find.text(t.salle.fin.enseignant.revenirJournee),
          findsOneWidget,
        );
      });
    }

    testWidgets('le recapitulatif lit la liste du compteur (I-6)', (
      WidgetTester tester,
    ) async {
      final VueSeance base = DonneesSeanceDemo.vue(
        RoleSeance.enseignant,
        EtatDemoSalle.fin,
      );
      final VueSeance vue = base.copyWith(
        eleves: const <EleveSeance>[
          EleveSeance(prenom: 'A', statut: StatutEleveSeance.connecte),
          EleveSeance(prenom: 'B', statut: StatutEleveSeance.pasEncoreConnecte),
          EleveSeance(prenom: 'C', statut: StatutEleveSeance.pasEncoreConnecte),
          EleveSeance(prenom: 'D', statut: StatutEleveSeance.pasEncoreConnecte),
        ],
      );
      await _monterFin(tester, const Size(1440, 900), vue: vue);
      expect(find.text('1 élève présent'), findsOneWidget);
      expect(find.text('sur 4 inscrits'), findsOneWidget);
      expect(vue.connectesAuMoinsUneFois, 1);
      expect(vue.inscrits, vue.eleves.length);
    });

    testWidgets('jamais rendu pour l eleve ni la guidee', (
      WidgetTester tester,
    ) async {
      for (final RoleSeance role in <RoleSeance>[
        RoleSeance.eleve,
        RoleSeance.guidee,
      ]) {
        final VueSeance vue = DonneesSeanceDemo.vue(role, EtatDemoSalle.fin);
        expect(vue.voitRecapitulatifFin, isFalse);
        await _monterFin(tester, const Size(1440, 900), vue: vue);
        expect(find.byKey(_recap), findsNothing);
        expect(find.text('Écrire le point de fin de séance'), findsNothing);
      }
      fixerVueCapture(tester, const Size(1440, 900), 1);
      await tester.pumpWidget(
        hoteCapture(
          const SalleDemo(
            role: RoleSeance.eleve,
            etat: EtatDemoSalle.fin,
            onSortir: _rien,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ResultatSeance), findsOneWidget);
      expect(find.byKey(_recap), findsNothing);
      expect(find.textContaining('présent'), findsNothing);
    });
  });

  group('DepuisSalle : /salle -> VueSeance', () {
    test(
      'controleur, observateur, administration : pas de salle de seance',
      () {
        for (final String role in <String>[
          'masked_controller',
          'guardian_observer',
          'admin_masked',
          'admin_visible',
        ]) {
          expect(
            DepuisSalle.vue(salle: _salle(role), mode: InterfaceMode.standard),
            isNull,
            reason: role,
          );
        }
      },
    );

    test('eleve en mode enfant : guidee', () {
      final VueSeance? vue = DepuisSalle.vue(
        salle: _salle('student'),
        mode: InterfaceMode.enfant,
      );
      expect(vue?.role, RoleSeance.guidee);
    });

    test('l enseignant apprend qu un parent regarde', () {
      final VueSeance? vue = DepuisSalle.vue(
        salle: _salle('teacher'),
        mode: InterfaceMode.standard,
        annonces: const <AnnonceObservation>[
          AnnonceObservation(libelle: 'x', prenomEnfant: 'Mariam'),
        ],
      );
      expect(vue?.texteNotice, t.salle.seance.parentsObservent(n: 1));
      expect(vue?.texteNotice, 'Un parent observe cette séance');
    });

    // Fiche 0 de la salle, ligne 16 : a plusieurs visites en meme temps, le
    // nombre, sans prenoms.
    test('deux parents regardent : « 2 parents observent cette seance », '
        'sans prenoms', () {
      final VueSeance? vue = DepuisSalle.vue(
        salle: _salle('teacher'),
        mode: InterfaceMode.standard,
        annonces: const <AnnonceObservation>[
          AnnonceObservation(libelle: 'x', prenomEnfant: 'Mariam'),
          AnnonceObservation(libelle: 'y', prenomEnfant: 'Yusuf'),
        ],
      );
      expect(vue?.visite?.nombre, 2);
      expect(vue?.texteNotice, t.salle.seance.parentsObservent(n: 2));
      expect(vue?.texteNotice, '2 parents observent cette séance');
      expect(vue?.texteNotice, isNot(contains('Mariam')));
      expect(vue?.texteNotice, isNot(contains('Yusuf')));
    });

    test('en arabe : un, deux (duel), trois parents', () async {
      // L'arabe est une langue chargee a la demande : on l'attend.
      await LocaleSettings.setLocale(AppLocale.ar);
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      final String un = t.salle.seance.parentsObservent(n: 1);
      final String deux = t.salle.seance.parentsObservent(n: 2);
      final String trois = t.salle.seance.parentsObservent(n: 3);
      expect(<String>{un, deux, trois}, hasLength(3));
      expect(un, isNot(contains('1')));
      expect(
        deux,
        isNot(contains('2')),
        reason: 'le duel ne dit pas le chiffre',
      );
      expect(trois, contains('3'));
    });

    test('l eleve non observe ne lit rien', () {
      final VueSeance? vue = DepuisSalle.vue(
        salle: _salle('student'),
        mode: InterfaceMode.standard,
      );
      expect(vue?.visite, isNull);
      expect(vue?.texteNotice, isNull);
    });

    test('presence : jamais absent, et le compteur suit la liste', () {
      final VueSeance? vue = DepuisSalle.vue(
        // Le direct LiveKit prime ; Mariam y est, Aicha n'y est plus.
        salle: _salle(
          'teacher',
          participants: const <ParticipantSalle>[
            ParticipantSalle(
              identite: 'p-Mariam',
              nom: 'Mariam',
              role: 'student',
              estLocal: false,
              micro: false,
              camera: false,
              parle: false,
              qualite: QualiteLien.bonne,
            ),
          ],
        ),
        mode: InterfaceMode.standard,
        presence: <PresenceParticipant>[
          _ligne('Amina', 'teacher', EtatPresence.presente),
          _ligne('Mariam', 'student', EtatPresence.presente),
          _ligne('Yusuf', 'student', EtatPresence.absente),
          _ligne(
            'Aicha',
            'student',
            EtatPresence.deconnectee,
            entre: DateTime.utc(2026, 9, 26, 14),
          ),
        ],
      );
      expect(vue, isNotNull);
      expect(vue!.nomEnseignant, 'Amina');
      expect(
        vue.eleves.map((EleveSeance e) => e.statut).toList(),
        <StatutEleveSeance>[
          StatutEleveSeance.connecte,
          StatutEleveSeance.pasEncoreConnecte,
          StatutEleveSeance.connexionInterrompue,
        ],
      );
      expect(
        vue.compteurEleves,
        t.salle.seance.compteurEleves(connectes: 1, inscrits: 3),
      );
      expect(vue.connectesAuMoinsUneFois, 2);
      // Rien d'autre que ce que BR-1 cablera : pas de support partage.
      expect(vue.support, isNull);
    });

    test('heure de fin au format 15:16', () {
      expect(DepuisSalle.heure(DateTime(2026, 9, 26, 15, 16)), '15:16');
    });
  });
}
