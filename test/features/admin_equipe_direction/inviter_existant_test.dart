// V1-EQUIPE-INVITER-EXISTANT : inviter dans l'equipe une personne DEJA inscrite.
// La feuille a deux chemins (une personne deja inscrite, une nouvelle
// personne), la liste montre l'invitation « en attente de sa reponse » et la
// revoque, les entrees du tableau de bord et de la liste des enseignants ouvrent
// la meme feuille, et la personne invitee voit sa ligne « Accepter » / « Refuser ».
// Puis les captures R3.
//
// CAPTURE_DIR=docs/current/captures/E2E/V1-EQUIPE-INVITER-EXISTANT flutter test \
//   test/features/admin_equipe_direction/inviter_existant_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/bandeau_invitation_equipe.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/equipe_direction_page.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_equipe_direction.dart';
import '../../support/harnais.dart' show FausseSourceSession, hote;

const PersonneInvitable _yasmine = PersonneInvitable(
  id: 'p-yasmine',
  prenom: 'Yasmine',
  nom: 'Benali',
  role: 'teacher',
  matricule: 'RA-26-4817',
  invitable: true,
);

const PersonneInvitable _karim = PersonneInvitable(
  id: 'p-karim',
  prenom: 'Karim',
  nom: 'Benali',
  role: 'accountant',
  matricule: 'RA-26-5120',
  invitable: true,
);

const PersonneInvitable _nadia = PersonneInvitable(
  id: 'p-nadia',
  prenom: 'Nadia',
  nom: 'Benali',
  role: 'teacher',
  matricule: 'RA-26-6001',
  invitable: false,
  raison: 'candidat_pas_admis',
);

final InvitationCollaborateur _attente = InvitationCollaborateur(
  id: 'ic-1',
  nom: 'Yasmine Benali',
  courriel: '',
  expireLe: DateTime.utc(2026, 12, 13),
  capacitesPrevues: const <String>['inscriptions.voir', 'eleves.voir'],
  profil: 'p-yasmine',
  role: 'teacher',
);

final InvitationCollaborateur _refusee = InvitationCollaborateur(
  id: 'ic-2',
  nom: 'Omar Haddad',
  courriel: '',
  expireLe: DateTime.utc(2026, 12, 13),
  capacitesPrevues: const <String>['inscriptions.voir'],
  profil: 'p-omar',
  role: 'teacher',
  etat: 'refusee',
  resolueLe: DateTime.utc(2026, 11, 28),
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
      portCapacitesDirectionProvider.overrideWithValue(
        capacites ?? FauxCapacites.toutes(),
      ),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    ],
  );
  await _pomper(tester, 14);
}

Future<void> _ouvrirFeuille(WidgetTester tester) async {
  await tester.tap(find.byKey(EquipeDirectionPage.cleInviter));
  await _pomper(tester);
}

Future<void> _valider(WidgetTester tester) async {
  final Finder f = find.byKey(
    const ValueKey<String>('equipe-direction-valider'),
  );
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(f);
  await _pomper(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('feuille Inviter une personne', () {
    testWidgets('deux chemins ; la recherche trouve, on choisit, le geste part '
        'sans rien poser avant l\'acceptation', (WidgetTester tester) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitables: const <PersonneInvitable>[_yasmine, _karim, _nadia],
      );
      await _monter(tester, port, RoutesGestionEleves.equipe);
      await _ouvrirFeuille(tester);
      expect(
        find.byKey(
          const ValueKey<String>('equipe-direction-chemin-inscrite'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey<String>('equipe-direction-chemin-nouvelle'),
        ),
        findsOneWidget,
      );
      // Le premier chemin est « une personne deja inscrite » : la recherche.
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-recherche')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-courriel')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-recherche')),
        'Benali',
      );
      await _pomper(tester);
      expect(
        find.byKey(
          const ValueKey<String>('equipe-direction-resultat-p-yasmine'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-resultat-p-karim')),
        findsOneWidget,
      );
      // La candidate n'a pas de carte a choisir : sa raison est dite.
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-resultat-p-nadia')),
        findsNothing,
      );
      expect(
        find.byKey(
          const ValueKey<String>('equipe-direction-non-invitable-p-nadia'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('son compte n\'est pas encore ouvert'),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(
          const ValueKey<String>('equipe-direction-resultat-p-yasmine'),
        ),
      );
      await _pomper(tester, 5);
      await _valider(tester);
      expect(
        port.gestes.where((GesteRecu g) => g.nom == 'inviterInscrit'),
        hasLength(1),
      );
      final GesteRecu g = port.gestes.singleWhere(
        (GesteRecu g) => g.nom == 'inviterInscrit',
      );
      expect(g.valeurs['profil'], 'p-yasmine');
      expect(g.valeurs['capacites'], isNull);
      expect(g.valeurs['cle'], isA<String>());
      // Aucune capacite n'est donnee par ce geste (le serveur attend la reponse
      // de la personne) : seul le geste d'invitation est parti.
      expect(
        port.gestes.where((GesteRecu g) => g.nom == 'donner'),
        isEmpty,
      );
      expect(
        find.textContaining('Invitation envoyée à Yasmine Benali'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans personne choisie, rien ne part et la phrase le dit', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitables: const <PersonneInvitable>[_yasmine],
      );
      await _monter(tester, port, RoutesGestionEleves.equipe);
      await _ouvrirFeuille(tester);
      await _valider(tester);
      expect(
        port.gestes.where((GesteRecu g) => g.nom == 'inviterInscrit'),
        isEmpty,
      );
      expect(
        find.byKey(
          const ValueKey<String>('equipe-direction-personne-manquante'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('une recherche sans resultat dit quoi faire', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxEquipeDirection(), RoutesGestionEleves.equipe);
      await _ouvrirFeuille(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-recherche')),
        'Personne',
      );
      await _pomper(tester);
      expect(
        find.byKey(const ValueKey<String>('equipe-direction-recherche-vide')),
        findsOneWidget,
      );
      expect(find.textContaining('Une nouvelle personne'), findsWidgets);
    });

    testWidgets('une nouvelle personne dont l\'adresse est un compte : la '
        'phrase dit que l\'invitation est dans son application', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        donneesInviter: const <String, Object?>{'basculee': true},
      );
      await _monter(tester, port, RoutesGestionEleves.equipe);
      await _ouvrirFeuille(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('equipe-direction-chemin-nouvelle')),
      );
      await _pomper(tester, 5);
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-courriel')),
        'yasmine@example.test',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-nom')),
        'Yasmine',
      );
      await _valider(tester);
      expect(port.gestes.single.nom, 'inviter');
      expect(
        find.textContaining('a déjà un compte'),
        findsOneWidget,
      );
    });

    testWidgets('arrivee depuis la liste des enseignants : la feuille s\'ouvre '
        'avec le nom deja cherche', (WidgetTester tester) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitables: const <PersonneInvitable>[_yasmine],
      );
      await _monter(
        tester,
        port,
        RoutesGestionEleves.equipeInviter(recherche: 'Yasmine Benali'),
      );
      expect(
        find.byKey(const ValueKey<String>('feuille-inviter-collaborateur')),
        findsOneWidget,
      );
      expect(find.text('Yasmine Benali'), findsWidgets);
      expect(
        find.byKey(
          const ValueKey<String>('equipe-direction-resultat-p-yasmine'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('arrivee depuis le tableau de bord sans le droit d\'inviter : '
        'rien ne s\'ouvre', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxEquipeDirection(),
        RoutesGestionEleves.equipeInviter(),
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.equipeVoir,
        ]),
      );
      expect(
        find.byKey(const ValueKey<String>('feuille-inviter-collaborateur')),
        findsNothing,
      );
    });
  });

  group('liste des invitations', () {
    testWidgets('une personne deja inscrite : en attente, ou a refuse ; '
        'la direction retire l\'invitation en attente', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitations: <InvitationCollaborateur>[_attente, _refusee],
      );
      await _monter(tester, port, RoutesGestionEleves.equipe);
      expect(find.text('Yasmine Benali'), findsOneWidget);
      expect(find.textContaining('Attend sa réponse'), findsOneWidget);
      expect(find.textContaining('A refusé le 28/11/2026'), findsOneWidget);
      // Aucune adresse : la ligne d'un compte existant n'en porte pas.
      expect(find.textContaining('@'), findsNothing);
      // Une refusee n'a pas de menu : seule l'invitation en attente se retire.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('equipe-invitation-ic-2')),
          matching: find.byIcon(Icons.more_vert),
        ),
        findsNothing,
      );
    });
  });

  group('retirer une invitation', () {
    testWidgets('le menu de la ligne ouvre la feuille a motif, le geste part', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        invitations: <InvitationCollaborateur>[_attente],
      );
      await _monter(tester, port, RoutesGestionEleves.equipe);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('equipe-invitation-ic-1')),
          matching: find.byType(MenuActions),
        ),
      );
      await _pomper(tester, 5);
      await tester.tap(find.text('Révoquer l\'invitation').last);
      await _pomper(tester);
      expect(
        find.byKey(
          const ValueKey<String>('feuille-revoquer-invitation-compte'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('ne pourra plus accepter'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey<String>('equipe-direction-motif')),
        'Changement de plan',
      );
      await _valider(tester);
      final GesteRecu g = port.gestes.single;
      expect(g.nom, 'revoquerInvitationCompte');
      expect(g.valeurs['invitation'], 'ic-1');
      expect(find.textContaining('Invitation retirée pour Yasmine Benali'),
          findsOneWidget);
    });
  });

  group('la personne invitee', () {
    Future<void> monterBandeau(
      WidgetTester tester,
      FauxEquipeDirection port,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          const Scaffold(body: BandeauInvitationEquipe()),
          surcharges: <Override>[
            portEquipeDirectionProvider.overrideWithValue(port),
          ],
        ),
      );
      await _pomper(tester, 5);
    }

    const MonInvitationEquipe invitation = MonInvitationEquipe(
      id: 'ic-1',
      expireLe: null,
      capacites: <String>['inscriptions.voir', 'eleves.voir'],
      invitePar: 'Direction D.',
    );

    testWidgets('sans invitation, rien n\'est rendu', (
      WidgetTester tester,
    ) async {
      await monterBandeau(tester, FauxEquipeDirection());
      expect(find.byKey(BandeauInvitationEquipe.cleLigne), findsNothing);
    });

    testWidgets('accepter : le geste part, la phrase dit le resultat', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: invitation,
      );
      await monterBandeau(tester, port);
      expect(
        find.text('Vous êtes invité à rejoindre l\'équipe de la direction'),
        findsOneWidget,
      );
      expect(find.textContaining('Direction D.'), findsOneWidget);
      expect(find.textContaining('Voir les demandes'), findsOneWidget);
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
      await _pomper(tester);
      final GesteRecu g = port.gestes.single;
      expect(g.nom, 'repondreInvitation');
      expect(g.valeurs['invitation'], 'ic-1');
      expect(g.valeurs['accepter'], true);
      expect(find.byKey(BandeauInvitationEquipe.cleRetour), findsOneWidget);
      expect(find.textContaining('Vous avez accepté'), findsOneWidget);
    });

    testWidgets('refuser : le geste part avec accepter faux', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: invitation,
      );
      await monterBandeau(tester, port);
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleRefuser));
      await _pomper(tester);
      expect(port.gestes.single.valeurs['accepter'], false);
      expect(find.textContaining('Rien n\'a changé pour vous'), findsOneWidget);
    });

    testWidgets('un echec nomme garde la ligne et dit quoi faire', (
      WidgetTester tester,
    ) async {
      final FauxEquipeDirection port = FauxEquipeDirection(
        monInvitationDeTest: invitation,
        erreurGeste: const GesteRefuse('invitation_close'),
      );
      await monterBandeau(tester, port);
      await tester.tap(find.byKey(BandeauInvitationEquipe.cleAccepter));
      await _pomper(tester);
      expect(find.byKey(BandeauInvitationEquipe.cleLigne), findsOneWidget);
      expect(find.textContaining('n\'est plus en attente'), findsOneWidget);
    });
  });

  group('captures V1-EQUIPE-INVITER-EXISTANT', () {
    setUpAll(chargerPolicesDuDepot);
    final List<(String, Size)> vues = <(String, Size)>[
      ('1280', const Size(1280, 800)),
      ('390', const Size(390, 844)),
    ];
    for (final (String, Size) v in vues) {
      testWidgets('feuille-inscrite-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(
            invitations: <InvitationCollaborateur>[_attente, _refusee],
            invitables: const <PersonneInvitable>[_yasmine, _karim, _nadia],
          ),
          RoutesGestionEleves.equipeInviter(recherche: 'Benali'),
          taille: v.$2,
        );
        await capturerVue(tester, 'feuille-inscrite-${v.$1}');
      });
      testWidgets('feuille-nouvelle-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(),
          RoutesGestionEleves.equipeInviter(),
          taille: v.$2,
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>('equipe-direction-chemin-nouvelle'),
          ),
        );
        await _pomper(tester, 5);
        await capturerVue(tester, 'feuille-nouvelle-${v.$1}');
      });
      testWidgets('liste-invitations-${v.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monter(
          tester,
          FauxEquipeDirection(
            invitations: <InvitationCollaborateur>[_attente, _refusee],
          ),
          RoutesGestionEleves.equipe,
          taille: v.$2,
        );
        await capturerVue(tester, 'liste-invitations-${v.$1}');
      });
      testWidgets('ligne-invitee-${v.$1}', (WidgetTester tester) async {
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
                  child: SizedBox(
                    width: 560,
                    child: BandeauInvitationEquipe(),
                  ),
                ),
              ),
            ),
            surcharges: <Override>[
              portEquipeDirectionProvider.overrideWithValue(
                FauxEquipeDirection(
                  monInvitationDeTest: const MonInvitationEquipe(
                    id: 'ic-1',
                    expireLe: null,
                    capacites: <String>[
                      'inscriptions.voir',
                      'inscriptions.decider',
                      'eleves.voir',
                      'classes.voir',
                    ],
                    invitePar: 'Direction D.',
                  ),
                ),
              ),
            ],
          ),
        );
        await _pomper(tester, 5);
        await capturerVue(tester, 'ligne-invitee-${v.$1}');
      });
    }
  }, skip: sautSansCapture);
}
