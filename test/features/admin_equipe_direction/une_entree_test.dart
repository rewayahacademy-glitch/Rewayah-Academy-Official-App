// EQUIPE-UNE-ENTREE (30/11/2026) : une seule porte pour donner des droits a une
// personne de l'equipe. Directeur, 30/11/2026 : « Inviter un collaborateur est
// un parcours de combattant [...] je pense qu'il y a un doublon quelque part ».
//   - la feuille « Inviter une personne » porte aussi la mission (super
//     administrateur seul), « Aucune capacite » s'ouvre avec une mission ;
//   - la recherche est prete a ecrire et dit « deja dans l'equipe » ;
//   - la liste des collaborateurs dit le nom des missions ; une invitation dit
//     sa mission prevue ;
//   - la page d'un collaborateur donne, change et retire sa mission ;
//   - la personne invitee lit la mission avant d'accepter.
// Puis les captures R3 (390 portrait et 1440).
//
// CAPTURE_DIR=docs/current/captures/E2E/EQUIPE-UNE-ENTREE flutter test \
//   test/features/admin_equipe_direction/une_entree_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart'
    show EtapeCandidature;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/equipe/modeles_equipe.dart';
import 'package:rewayah_academy/core/equipe/port_equipe.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart'
    show GesteRefuse;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/bandeau_attention.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart' show TonEtat;
import 'package:rewayah_academy/features/admin_equipe/bloc_mission.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/bandeau_invitation_equipe.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/collaborateur_page.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/equipe_direction_page.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/libelles_equipe_direction.dart'
    show phraseMissionNonDonnee, raisonMissionNonDonnee;

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_equipe_direction.dart';
import '../../support/harnais.dart' show FausseSourceSession, hote;
import '../admin_equipe/faux_equipe.dart';

const PersonneInvitable _bilal = PersonneInvitable(
  id: 'p-bilal',
  prenom: 'Bilal',
  nom: 'Essai',
  role: 'teacher',
  matricule: 'RA-26-7001',
  invitable: true,
);

const PersonneInvitable _omar = PersonneInvitable(
  id: 'p-omar',
  prenom: 'Omar',
  nom: 'Essai',
  role: 'teacher',
  matricule: 'RA-26-7002',
  invitable: false,
  raison: 'deja_equipe',
);

const Mission _missionHommes = Mission(
  id: 'm-hommes',
  nom: 'Candidatures des hommes',
  gestes: <String>['lire', 'admettre_verifications'],
  porteurs: 1,
  archivee: false,
);

/// Un enseignant qui porte une mission, sans capacite : dans LA liste.
final Collaborateur _porteur = Collaborateur(
  ligne: LigneCollaborateur(
    id: 'p-salim',
    prenom: 'Salim',
    nom: 'Essai',
    role: 'teacher',
    genre: 'male',
    compte: 'active',
    capacites: 0,
    dossiers: 0,
    missions: 1,
    missionsNoms: const <String>['Candidatures des hommes'],
    depuisLe: DateTime.utc(2026, 11, 30),
  ),
  capacites: <CapaciteEffective>[
    for (final RubriqueCapacites r in catalogueDeTest)
      for (final CapaciteCatalogue c in r.capacites)
        CapaciteEffective(
          code: c.code,
          effective: false,
          source: SourceCapacite.defaut,
        ),
  ],
);

/// Relecture du 30/11 (R4) : un enseignant au compte ouvert a titre
/// provisoire a accepte une capacite et une mission ; la mission n'a pas ete
/// donnee.
final Collaborateur _sansMission = Collaborateur(
  ligne: LigneCollaborateur(
    id: 'p-yanis',
    prenom: 'Yanis',
    nom: 'Essai',
    role: 'teacher',
    genre: 'male',
    compte: 'provisional_active',
    capacites: 1,
    dossiers: 0,
    missions: 0,
    missionNonDonnee: const MissionNonDonnee(
      nom: 'Candidatures des hommes',
      raison: 'compte_pas_actif',
    ),
    depuisLe: DateTime.utc(2026, 11, 30),
  ),
  capacites: _porteur.capacites,
);

final Attribution _attributionSalim = Attribution(
  id: 'a-salim',
  missionId: 'm-hommes',
  mission: 'Candidatures des hommes',
  profil: 'p-salim',
  nom: 'Salim Essai',
  role: 'teacher',
  perimetre: const PerimetreMission(
    cote: 'male',
    etapes: <EtapeCandidature>[EtapeCandidature.verifications],
  ),
  debut: DateTime.utc(2026, 11, 30),
  fin: null,
  active: true,
  retiree: false,
);

final InvitationCollaborateur _invitationMission = InvitationCollaborateur(
  id: 'im-1',
  nom: 'Bilal Essai',
  courriel: '',
  expireLe: DateTime.utc(2026, 12, 14),
  profil: 'p-bilal',
  role: 'teacher',
  mission: const MissionProposee(
    mission: 'm-hommes',
    nom: 'Candidatures des hommes',
    gestes: <String>['lire'],
    etapes: <String>['verifications'],
  ),
);

Future<void> _pomper(WidgetTester tester, [int n = 10]) async {
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  FauxEquipeDirection port,
  String chemin, {
  FauxCapacites? capacites,
  PortEquipe? equipe,
  Size taille = const Size(1440, 900),
  bool arabe = false,
}) async {
  await monterRouteur(
    tester,
    chemin,
    source: FausseSourceSession(sessionActive(AppRole.admin)),
    taille: taille,
    direction: arabe ? TextDirection.rtl : null,
    surcharges: <Override>[
      portEquipeDirectionProvider.overrideWithValue(port),
      portEquipeProvider.overrideWithValue(
        equipe ?? FauxEquipe(missionsRendues: const <Mission>[_missionHommes]),
      ),
      portCapacitesDirectionProvider.overrideWithValue(
        capacites ?? FauxCapacites.toutes(),
      ),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    ],
  );
  await _pomper(tester, 14);
}

Future<void> _toucher(WidgetTester tester, Key cle) async {
  final Finder f = find.byKey(cle);
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f);
  await _pomper(tester, 5);
}

Future<void> _choisirBilalEtMission(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('equipe-direction-recherche')),
    'Essai',
  );
  await _pomper(tester);
  await _toucher(
    tester,
    const ValueKey<String>('equipe-direction-resultat-p-bilal'),
  );
  await _toucher(tester, const ValueKey<String>('bloc-mission-m-hommes'));
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('la feuille Inviter une personne porte la mission', () {
    testWidgets(
      'mission seule : la mission, ses limites, « Aucune capacite » ; '
      'le geste part avec une liste vide et la mission',
      (WidgetTester tester) async {
        final FauxEquipeDirection port = FauxEquipeDirection(
          invitables: const <PersonneInvitable>[_bilal, _omar],
        );
        await _monter(tester, port, RoutesGestionEleves.equipeInviter());
        expect(find.byKey(BlocMission.cle), findsOneWidget);
        // Sans mission, « Aucune capacite » n'est pas proposee.
        expect(
          find.byKey(const ValueKey<String>('equipe-direction-mode-aucune')),
          findsNothing,
        );
        await _choisirBilalEtMission(tester);
        expect(
          find.byKey(const ValueKey<String>('bloc-mission-cote')),
          findsOneWidget,
        );
        await _toucher(
          tester,
          const ValueKey<String>('bloc-mission-etape-verifications'),
        );
        await _toucher(
          tester,
          const ValueKey<String>('equipe-direction-mode-aucune'),
        );
        await _toucher(
          tester,
          const ValueKey<String>('equipe-direction-valider'),
        );
        final GesteRecu g = port.gestes.singleWhere(
          (GesteRecu g) => g.nom == 'inviterInscrit',
        );
        expect(g.valeurs['profil'], 'p-bilal');
        expect(g.valeurs['capacites'], isEmpty);
        expect(g.valeurs['mission'], <String, Object?>{
          'mission': 'm-hommes',
          'etapes': <String>['verifications'],
        });
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('capacites ET mission : les valeurs par defaut restent, la '
        'mission part avec', (WidgetTester tester) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitables: const <PersonneInvitable>[_bilal],
      );
      await _monter(tester, port, RoutesGestionEleves.equipeInviter());
      await _choisirBilalEtMission(tester);
      await _toucher(
        tester,
        const ValueKey<String>('equipe-direction-valider'),
      );
      final GesteRecu g = port.gestes.singleWhere(
        (GesteRecu g) => g.nom == 'inviterInscrit',
      );
      expect(g.valeurs['capacites'], isNull);
      expect(
        (g.valeurs['mission']! as Map<String, Object?>)['mission'],
        'm-hommes',
      );
    });

    testWidgets('sans mission, rien ne change : le geste part sans mission', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitables: const <PersonneInvitable>[_bilal],
      );
      await _monter(tester, port, RoutesGestionEleves.equipeInviter());
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-recherche')),
        'Bilal',
      );
      await _pomper(tester);
      await _toucher(
        tester,
        const ValueKey<String>('equipe-direction-resultat-p-bilal'),
      );
      await _toucher(
        tester,
        const ValueKey<String>('equipe-direction-valider'),
      );
      expect(
        port.gestes
            .singleWhere((GesteRecu g) => g.nom == 'inviterInscrit')
            .valeurs['mission'],
        isNull,
      );
    });

    testWidgets('une collaboratrice qui n\'est pas super administratrice ne '
        'voit pas la mission (le serveur la refuse aussi)', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipeInviter(),
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.equipeVoir,
          CapaciteDirection.equipeInviter,
        ]),
      );
      expect(
        find.byKey(const ValueKey<String>('feuille-inviter-collaborateur')),
        findsOneWidget,
      );
      expect(find.byKey(BlocMission.cle), findsNothing);
    });

    testWidgets(
      'la recherche est prete a ecrire, sa phrase d\'aide est claire, '
      'et une personne deja dans l\'equipe le dit sur sa ligne',
      (WidgetTester tester) async {
        await _monter(
          tester,
          FauxEquipeDirection(invitables: const <PersonneInvitable>[_omar]),
          RoutesGestionEleves.equipeInviter(),
        );
        final EditableText champ = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(
              const ValueKey<String>('equipe-direction-recherche'),
            ),
            matching: find.byType(EditableText),
          ),
        );
        expect(champ.focusNode.hasFocus, isTrue);
        expect(find.text(t.ge.equipe.uneEntree.rechercheAide), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey<String>('equipe-direction-recherche')),
          'Omar',
        );
        await _pomper(tester);
        expect(
          find.byKey(
            const ValueKey<String>('equipe-direction-resultat-p-omar'),
          ),
          findsNothing,
        );
        expect(
          find.textContaining(t.ge.equipe.invitation.raisons.deja_equipe),
          findsOneWidget,
        );
      },
    );
  });

  group('la liste dit les missions', () {
    testWidgets('un porteur de mission est dans LA liste, avec sa mission ; '
        'une invitation dit sa mission prevue', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxEquipeDirection(
          collaborateurs: <Collaborateur>[sara, _porteur],
          invitations: <InvitationCollaborateur>[_invitationMission],
        ),
        RoutesGestionEleves.equipe,
      );
      expect(find.text('Salim Essai'), findsOneWidget);
      expect(
        find.textContaining('Mission : Candidatures des hommes'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Mission prévue : Candidatures des hommes'),
        findsOneWidget,
      );
      // Une seule porte : pas de « Accorder une mission ».
      expect(find.text(t.admin.equipe.accorder), findsNothing);
      expect(find.byKey(EquipeDirectionPage.cleInviter), findsOneWidget);
    });
  });

  group('la page d\'un collaborateur donne, change et retire sa mission', () {
    testWidgets('sa mission est lue ; « Changer » envoie le nouveau perimetre '
        'avec un motif', (WidgetTester tester) async {
      final FauxEquipe equipe = FauxEquipe(
        missionsRendues: const <Mission>[_missionHommes],
        attributionsRendues: <Attribution>[_attributionSalim],
      );
      await _monter(
        tester,
        FauxEquipeDirection(collaborateurs: <Collaborateur>[_porteur]),
        RoutesGestionEleves.collaborateurPour('p-salim'),
        equipe: equipe,
      );
      expect(find.byKey(CollaborateurPage.cleMissions), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('collaborateur-mission-a-salim')),
        findsOneWidget,
      );
      expect(find.textContaining('Côté : hommes'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('collaborateur-mission-a-salim'),
          ),
          matching: find.byType(MenuActions),
        ),
      );
      await _pomper(tester, 5);
      await tester.tap(find.text(t.ge.equipe.uneEntree.section.changer).last);
      await _pomper(tester);
      expect(
        find.byKey(const ValueKey<String>('feuille-mission-personne')),
        findsOneWidget,
      );
      await _toucher(
        tester,
        const ValueKey<String>('bloc-mission-etape-prequalification'),
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-mission-motif')),
        'Plus large',
      );
      await _toucher(tester, const ValueKey<String>('equipe-valider'));
      expect(equipe.changements, hasLength(1));
      expect(equipe.changements.single['attribution'], 'a-salim');
      expect(equipe.changements.single['etapes'], <String>[
        'prequalification',
        'verifications',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Donner une mission » : une personne fixee, jamais une '
        'liste de comptes', (WidgetTester tester) async {
      final FauxEquipe equipe = FauxEquipe(
        missionsRendues: const <Mission>[_missionHommes],
      );
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.collaborateurPour('p-sara'),
        equipe: equipe,
      );
      expect(find.text(t.ge.equipe.uneEntree.section.aucune), findsOneWidget);
      await _toucher(tester, CollaborateurPage.cleDonnerMission);
      expect(
        find.byKey(const ValueKey<String>('feuille-mission-personne')),
        findsOneWidget,
      );
      // Sans mission choisie, rien ne part et la phrase le dit.
      await _toucher(tester, const ValueKey<String>('equipe-valider'));
      expect(equipe.accords, isEmpty);
      expect(
        find.byKey(const ValueKey<String>('bloc-mission-manquante')),
        findsOneWidget,
      );
      await _toucher(tester, const ValueKey<String>('bloc-mission-m-hommes'));
      await _toucher(tester, const ValueKey<String>('equipe-valider'));
      expect(equipe.accords.single['profil'], 'p-sara');
      expect(equipe.accords.single['mission'], 'm-hommes');
    });

    testWidgets('sans etre super administrateur, pas de section mission', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxEquipeDirection(collaborateurs: <Collaborateur>[_porteur]),
        RoutesGestionEleves.collaborateurPour('p-salim'),
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.equipeVoir,
          CapaciteDirection.equipeCapacites,
        ]),
        equipe: FauxEquipe(
          attributionsRendues: <Attribution>[_attributionSalim],
        ),
      );
      expect(find.byType(CollaborateurPage), findsOneWidget);
      expect(find.byKey(CollaborateurPage.cleMissions), findsNothing);
    });
  });

  group('la personne invitee lit la mission avant d\'accepter', () {
    Future<void> monterBandeau(
      WidgetTester tester,
      FauxEquipeDirection port,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          // Dans l'application, le bandeau est pose dans une page qui defile.
          const Scaffold(
            body: SingleChildScrollView(child: BandeauInvitationEquipe()),
          ),
          surcharges: <Override>[
            portEquipeDirectionProvider.overrideWithValue(port),
          ],
        ),
      );
      await _pomper(tester, 5);
    }

    const MonInvitationEquipe missionSeule = MonInvitationEquipe(
      id: 'im-1',
      expireLe: null,
      capacites: <String>[],
      invitePar: 'Direction D.',
      mission: MissionProposee(
        mission: 'm-hommes',
        nom: 'Candidatures des hommes',
        gestes: <String>['lire'],
        etapes: <String>['verifications'],
      ),
    );

    testWidgets('mission seule : la mission est dite, aucune ligne de '
        'capacites ; accepter dit ou trouver les candidatures', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: missionSeule,
      );
      await monterBandeau(tester, port);
      expect(
        find.byKey(const ValueKey<String>('invitation-equipe-mission')),
        findsOneWidget,
      );
      expect(find.textContaining('Candidatures des hommes'), findsOneWidget);
      expect(find.textContaining('lire les candidatures'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('invitation-equipe-capacites')),
        findsNothing,
      );
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
      await _pomper(tester);
      expect(port.gestes.single.valeurs['invitation'], 'im-1');
      expect(
        find.text(t.ge.equipe.uneEntree.monInvitation.accepteMission),
        findsOneWidget,
      );
    });

    // Relecture du 30/11 (R4) : capacites posees, mission non donnee.
    testWidgets('capacites et mission : la mission non donnee est nommee, '
        'avec sa raison, jamais « vous avez accepte » seul', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: const MonInvitationEquipe(
          id: 'ic-1',
          expireLe: null,
          capacites: <String>['inscriptions.voir'],
          invitePar: 'Direction D.',
          mission: MissionProposee(
            mission: 'm-hommes',
            nom: 'Candidatures des hommes',
            gestes: <String>['lire'],
          ),
        ),
        donneesRepondre: const <String, Object?>{
          'accordees': 1,
          'mission': <String, Object?>{
            'accordee': false,
            'raison': 'compte_pas_actif',
          },
        },
      );
      await monterBandeau(tester, port);
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
      await _pomper(tester);
      final String attendu = t.ge.equipe.uneEntree.nonDonnee.accepte(
        nom: 'Candidatures des hommes',
        raison: t.ge.equipe.uneEntree.nonDonnee.pourVous.compte_pas_actif,
      );
      expect(find.text(attendu), findsOneWidget);
      expect(attendu, contains("votre compte n'est pas encore"));
      // Un geste incomplet ne prend jamais le ton d'un succes.
      expect(
        tester
            .widget<BandeauAttention>(
              find.byKey(BandeauInvitationEquipe.cleRetour),
            )
            .ton,
        TonEtat.avertissement,
      );
      expect(
        find.text(t.ge.equipe.uneEntree.monInvitation.accepteMission),
        findsNothing,
      );
    });

    // Relecture du 30/11 (R7) : mission seule, invitant sans droit.
    testWidgets('mission seule non donnee : la phrase dit pourquoi et quoi '
        'faire, jamais le code du serveur', (WidgetTester tester) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: missionSeule,
        erreurGeste: const GesteRefuse('mission_non_donnee', <String, Object?>{
          'raison': 'invitant_indisponible',
        }),
      );
      await monterBandeau(tester, port);
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
      await _pomper(tester);
      final String attendu = t.ge.equipe.uneEntree.nonDonnee.refus(
        raison: t.ge.equipe.uneEntree.nonDonnee.pourVous.invitant_indisponible,
      );
      expect(find.textContaining(attendu), findsOneWidget);
      expect(find.textContaining('invitant_indisponible'), findsNothing);
      expect(find.textContaining('mission_non_donnee'), findsNothing);
    });

    // Relecture du 30/11 (voisin de R7) : capacites seules, invitant sans
    // droit : rien n'est pose, l'invitation reste en attente.
    testWidgets('invitation bloquee : la personne lit pourquoi rien ne lui a '
        'ete donne, et l\'invitation reste devant elle', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: const MonInvitationEquipe(
          id: 'ic-2',
          expireLe: null,
          capacites: <String>['inscriptions.voir'],
          invitePar: 'Direction D.',
        ),
        erreurGeste: const GesteRefuse('invitation_bloquee', <String, Object?>{
          'raison': 'invitant_indisponible',
        }),
      );
      await monterBandeau(tester, port);
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
      await _pomper(tester);
      final String attendu = t.ge.equipe.uneEntree.nonDonnee.invitationBloquee(
        raison: t.ge.equipe.uneEntree.nonDonnee.pourVous.invitant_indisponible,
      );
      expect(find.textContaining(attendu), findsOneWidget);
      expect(find.textContaining('invitation_bloquee'), findsNothing);
      // L'invitation reste : la personne peut encore la refuser.
      expect(find.byKey(BandeauInvitationEquipe.cleRefuser), findsOneWidget);
    });
  });

  group('relecture du 30/11 (R4) : la page de l\'equipe dit la mission non '
      'donnee', () {
    testWidgets('la ligne de la personne nomme la mission et dit pourquoi', (
      WidgetTester tester,
    ) async {
      final Collaborateur sansMission = _sansMission;
      await _monter(
        tester,
        FauxEquipeDirection(collaborateurs: <Collaborateur>[sara, sansMission]),
        RoutesGestionEleves.equipe,
      );
      expect(
        find.textContaining(
          phraseMissionNonDonnee(sansMission.ligne.missionNonDonnee!),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Mission «\u00a0Candidatures des hommes\u00a0» non donnée',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('compte_pas_actif'), findsNothing);
    });

    test('la mission non donnee se lit ; une raison inconnue devient une '
        'phrase, jamais le code', () {
      final LigneCollaborateur? l = LigneCollaborateur.depuisJson(
        <String, Object?>{
          'id': 'p-1',
          'missionNonDonnee': <String, Object?>{
            'nom': 'Candidatures',
            'raison': 'genre_inconnu',
            'le': '2026-11-30T04:00:00Z',
          },
        },
      );
      expect(l?.missionNonDonnee?.nom, 'Candidatures');
      expect(l?.missionNonDonnee?.raison, 'genre_inconnu');
      expect(
        LigneCollaborateur.depuisJson(<String, Object?>{
          'id': 'p-1',
          'missionNonDonnee': null,
        })?.missionNonDonnee,
        isNull,
      );
      expect(
        MissionNonDonnee.depuisJson(<String, Object?>{'raison': 'x'}),
        isNull,
      );
      expect(
        raisonMissionNonDonnee('code_futur', pourLaPersonne: false),
        t.ge.equipe.uneEntree.nonDonnee.pourEquipe.autre,
      );
      expect(
        raisonMissionNonDonnee(null, pourLaPersonne: true),
        t.ge.equipe.uneEntree.nonDonnee.pourVous.autre,
      );
      expect(
        raisonMissionNonDonnee('genre_inconnu', pourLaPersonne: false),
        t.ge.equipe.uneEntree.nonDonnee.pourEquipe.genre_inconnu,
      );
    });
  });

  group('lecture des reponses du serveur', () {
    test('mes_capacites : la mission se lit a part, jamais comme une '
        'capacite', () {
      final CapacitesDirection c = CapacitesDirection.depuisJson(
        const <String, Object?>{
          'superAdministrateur': false,
          'role': 'teacher',
          'capacites': <String>[],
          'missionCandidatures': true,
        },
      );
      expect(c.missionCandidatures, isTrue);
      expect(c.vide, isTrue);
      expect(c.ouvreLeBureau, isTrue);
      expect(CapacitesDirection.depuisJson('x').ouvreLeBureau, isFalse);
      expect(
        CapacitesDirection.depuisJson(const <String, Object?>{
          'capacites': <String>[],
        }).missionCandidatures,
        isFalse,
      );
    });

    test('la mission d\'une invitation et le nom des missions d\'un '
        'collaborateur se lisent ; illisibles, ils sont ecartes', () {
      final InvitationCollaborateur? i =
          InvitationCollaborateur.depuisJsonCompte(<String, Object?>{
            'id': 'im-1',
            'profil': 'p-1',
            'prenom': 'Bilal',
            'nom': 'Essai',
            'capacitesPrevues': <String>[],
            'mission': <String, Object?>{
              'id': 'x',
              'mission': 'm-1',
              'nom': 'Candidatures',
              'gestes': <String>['lire'],
              'langues': <String>['francais'],
              'etapes': <String>[],
            },
          });
      expect(i?.mission?.nom, 'Candidatures');
      expect(i?.mission?.langues, <String>['francais']);
      expect(MissionProposee.depuisJson(<String, Object?>{'nom': 'x'}), isNull);
      expect(
        LigneCollaborateur.depuisJson(<String, Object?>{
          'id': 'p-1',
          'missionsNoms': <Object?>['Candidatures', 3],
        })?.missionsNoms,
        <String>['Candidatures'],
      );
      expect(
        const MissionDemandee(mission: 'm-1').versJson(),
        <String, Object?>{'mission': 'm-1'},
      );
    });
  });

  group('captures EQUIPE-UNE-ENTREE', () {
    setUpAll(chargerPolicesDuDepot);
    final List<(String, Size)> vues = <(String, Size)>[
      ('1440', const Size(1440, 900)),
      ('390', const Size(390, 844)),
    ];
    for (final (String, Size) v in vues) {
      testWidgets('feuille-inviter-mission-${v.$1}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(
            invitables: const <PersonneInvitable>[_bilal, _omar],
          ),
          RoutesGestionEleves.equipeInviter(),
          taille: v.$2,
        );
        await _choisirBilalEtMission(tester);
        await _toucher(
          tester,
          const ValueKey<String>('bloc-mission-etape-verifications'),
        );
        await _toucher(
          tester,
          const ValueKey<String>('equipe-direction-mode-aucune'),
        );
        await tester.ensureVisible(find.byKey(BlocMission.cle));
        await _pomper(tester, 3);
        expect(find.text(t.ge.equipe.uneEntree.mission.titre), findsWidgets);
        await capturerVue(tester, 'feuille-inviter-mission-${v.$1}');
      });
      testWidgets('feuille-recherche-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(
            invitables: const <PersonneInvitable>[_bilal, _omar],
          ),
          RoutesGestionEleves.equipeInviter(recherche: 'Essai'),
          taille: v.$2,
        );
        expect(
          find.textContaining(t.ge.equipe.invitation.raisons.deja_equipe),
          findsOneWidget,
        );
        await tester.ensureVisible(
          find.byKey(
            const ValueKey<String>('equipe-direction-non-invitable-p-omar'),
          ),
        );
        await _pomper(tester, 3);
        await capturerVue(tester, 'feuille-recherche-${v.$1}');
      });
      testWidgets('equipe-liste-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(
            collaborateurs: <Collaborateur>[sara, _porteur],
            invitations: <InvitationCollaborateur>[_invitationMission],
          ),
          RoutesGestionEleves.equipe,
          taille: v.$2,
        );
        expect(
          find.textContaining('Mission : Candidatures des hommes'),
          findsOneWidget,
        );
        await capturerVue(tester, 'equipe-liste-${v.$1}');
      });
      testWidgets('collaborateur-mission-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(collaborateurs: <Collaborateur>[_porteur]),
          RoutesGestionEleves.collaborateurPour('p-salim'),
          equipe: FauxEquipe(
            missionsRendues: const <Mission>[_missionHommes],
            attributionsRendues: <Attribution>[_attributionSalim],
          ),
          taille: v.$2,
        );
        await tester.ensureVisible(find.byKey(CollaborateurPage.cleMissions));
        await _pomper(tester, 3);
        expect(find.text(t.ge.equipe.uneEntree.section.titre), findsOneWidget);
        await capturerVue(tester, 'collaborateur-mission-${v.$1}');
      });
      testWidgets('ligne-invitee-mission-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        tester.view.physicalSize = v.$2;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hote(
            const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: SizedBox(width: 560, child: BandeauInvitationEquipe()),
                ),
              ),
            ),
            surcharges: <Override>[
              portEquipeDirectionProvider.overrideWithValue(
                FauxEquipeDirection(
                  monInvitationDeTest: const MonInvitationEquipe(
                    id: 'im-1',
                    expireLe: null,
                    capacites: <String>[],
                    invitePar: 'Direction D.',
                    mission: MissionProposee(
                      mission: 'm-hommes',
                      nom: 'Candidatures des hommes',
                      gestes: <String>['lire', 'admettre_verifications'],
                      etapes: <String>['verifications'],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        await _pomper(tester, 5);
        expect(
          find.byKey(const ValueKey<String>('invitation-equipe-mission')),
          findsOneWidget,
        );
        await capturerVue(tester, 'ligne-invitee-mission-${v.$1}');
      });
      // Relecture du 30/11 (R4) : la page de l'equipe et la personne lisent
      // que la mission n'a pas ete donnee, et pourquoi.
      testWidgets('mission-non-donnee-liste-${v.$1}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(
            collaborateurs: <Collaborateur>[sara, _porteur, _sansMission],
          ),
          RoutesGestionEleves.equipe,
          taille: v.$2,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('equipe-collaborateur-p-yanis')),
        );
        await _pomper(tester, 3);
        expect(
          find.textContaining(
            phraseMissionNonDonnee(_sansMission.ligne.missionNonDonnee!),
          ),
          findsOneWidget,
        );
        await capturerVue(tester, 'mission-non-donnee-liste-${v.$1}');
      });
      testWidgets('mission-non-donnee-reponse-${v.$1}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        tester.view.physicalSize = v.$2;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hote(
            const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: SizedBox(width: 560, child: BandeauInvitationEquipe()),
                ),
              ),
            ),
            surcharges: <Override>[
              portEquipeDirectionProvider.overrideWithValue(
                FauxEquipeDirection(
                  monInvitationDeTest: const MonInvitationEquipe(
                    id: 'ic-1',
                    expireLe: null,
                    capacites: <String>['inscriptions.voir'],
                    invitePar: 'Direction D.',
                    mission: MissionProposee(
                      mission: 'm-hommes',
                      nom: 'Candidatures des hommes',
                      gestes: <String>['lire'],
                    ),
                  ),
                  donneesRepondre: const <String, Object?>{
                    'accordees': 1,
                    'mission': <String, Object?>{
                      'accordee': false,
                      'raison': 'compte_pas_actif',
                    },
                  },
                ),
              ),
            ],
          ),
        );
        await _pomper(tester, 5);
        await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
        await _pomper(tester);
        expect(find.byKey(BandeauInvitationEquipe.cleRetour), findsOneWidget);
        await capturerVue(tester, 'mission-non-donnee-reponse-${v.$1}');
      });
    }
  }, skip: sautSansCapture);
}
