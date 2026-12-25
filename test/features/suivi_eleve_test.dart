import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/ligne_presence.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/suivi_eleve/suivi_eleve_page.dart';

import '../router/support_routeur.dart' show sessionActive;
import '../support/harnais.dart';
import '../support/relecture_ratee.dart';

final DateTime _maintenant = DateTime(2026, 9, 13, 10, 30);

void _fenetre(WidgetTester tester, {double largeur = 1400}) {
  tester.view.physicalSize = Size(largeur, 3600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Seance _seance({
  required String id,
  required int ilYAMinutes,
  StatutSeance? statut = StatutSeance.terminee,
}) {
  final DateTime debut = _maintenant.subtract(Duration(minutes: ilYAMinutes));
  return Seance(
    id: id,
    debut: debut,
    fin: debut.add(const Duration(minutes: 60)),
    statut: statut,
    eleveId: 'eleve-1',
    elevePrenom: 'Sofia',
    eleveIdentifiant: 'STUD-000001',
    enseignantId: 'ens-1',
    enseignantPrenom: 'Rachid',
    enseignantIdentifiant: 'TEACH-000001',
  );
}

PresenceParticipant _presence({
  required String seanceId,
  EtatPresence etat = EtatPresence.absente,
  bool consolide = false,
  PresenceTemps temps = PresenceTemps.inconnue,
  CorrigePar? par,
}) => PresenceParticipant(
  seanceId: seanceId,
  profilId: 'eleve-1',
  role: 'student',
  prenom: 'Sofia',
  identifiantImmuable: 'STUD-000001',
  etat: etat,
  consolide: consolide,
  presenceTemps: temps,
  corrigePar: par,
);

Future<void> _monter(
  WidgetTester tester,
  FauxServiceSuivi suivi, {
  bool avis = false,
}) async {
  await tester.pumpWidget(
    hote(
      SuiviElevePage(horloge: () => _maintenant),
      surcharges: <Override>[
        serviceSuiviProvider.overrideWithValue(suivi),
        sansPersonneConnectee(),
      ],
      avis: avis,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Suivi élève : contenu visible', () {
    testWidgets('affiche le cours, la date, l enseignant et sa présence', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        FauxServiceSuivi(
          seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
          presencesRendues: <PresenceParticipant>[
            _presence(seanceId: 's1', etat: EtatPresence.finalisee),
          ],
        ),
      );

      expect(find.text(t.eleve.suivi.cours), findsOneWidget);
      expect(
        find.text(t.eleve.suivi.aujourdhui(heure: '09:00')),
        findsOneWidget,
      );
      expect(find.text('Rachid · TEACH-000001'), findsOneWidget);
      expect(
        find.widgetWithText(StatusPill, t.historique.etat.presence),
        findsOneWidget,
      );
      expect(find.text('Sofia'), findsNothing);
      expect(find.text('STUD-000001'), findsNothing);
    });

    testWidgets('dit qui a corrigé sa présence, comme à son parent', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        FauxServiceSuivi(
          seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
          presencesRendues: <PresenceParticipant>[
            _presence(
              seanceId: 's1',
              etat: EtatPresence.excusee,
              consolide: true,
              temps: PresenceTemps.excusee,
              par: CorrigePar.direction,
            ),
          ],
        ),
      );
      expect(
        find.widgetWithText(StatusPill, t.presence.excusee),
        findsOneWidget,
      );
      expect(find.text(t.presence.corrigeParDirection), findsOneWidget);
    });

    testWidgets('ne montre pas la décision de correction', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        FauxServiceSuivi(
          seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
          presencesRendues: <PresenceParticipant>[
            _presence(
              seanceId: 's1',
              etat: EtatPresence.presente,
              consolide: true,
            ),
          ],
        ),
      );

      expect(
        find.widgetWithText(StatusPill, t.historique.etat.presence),
        findsOneWidget,
      );
      expect(find.text(t.presence.consolide), findsNothing);
    });

    testWidgets('inconnu ne devient jamais absence', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        FauxServiceSuivi(
          seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
          presencesRendues: null,
        ),
      );

      // Fini depuis 30 minutes, sans mesure : en cours de verification.
      expect(find.text(t.historique.etat.verification), findsOneWidget);
      expect(find.text(t.presence.absente), findsNothing);
    });

    testWidgets('un cours annule ne rend pas une presence', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        FauxServiceSuivi(
          seancesRendues: <Seance>[
            _seance(id: 's1', ilYAMinutes: 90, statut: StatutSeance.annulee),
          ],
        ),
      );

      expect(find.text(t.eleve.suivi.annule), findsOneWidget);
      expect(find.text(t.eleve.suivi.moi), findsNothing);
    });
  });

  group('Suivi élève : états de données', () {
    testWidgets('affiche un squelette pendant la lecture initiale', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      final FauxServiceSuivi suivi = FauxServiceSuivi()
        ..delai = const Duration(milliseconds: 50);
      await tester.pumpWidget(
        hote(
          SuiviElevePage(horloge: () => _maintenant),
          surcharges: <Override>[
            serviceSuiviProvider.overrideWithValue(suivi),
            sansPersonneConnectee(),
          ],
        ),
      );
      await tester.pump();

      expect(find.byType(Skeleton), findsOneWidget);
      expect(find.byType(EmptyState), findsNothing);

      await tester.pumpAndSettle();
    });

    testWidgets('affiche un état vide sans action backend', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(tester, FauxServiceSuivi());

      expect(find.text(t.eleve.suivi.vide), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsNothing);
    });

    testWidgets('affiche une erreur et permet de relire', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      final FauxServiceSuivi suivi = FauxServiceSuivi()
        ..erreurAJeter = StateError('reseau');
      await _monter(tester, suivi);

      expect(find.text(t.eleve.suivi.erreur), findsOneWidget);

      suivi
        ..erreurAJeter = null
        ..seancesRendues = <Seance>[_seance(id: 's1', ilYAMinutes: 90)];
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();

      expect(find.text('Rachid · TEACH-000001'), findsOneWidget);
    });

    testWidgets('une relecture en panne garde la liste, un refus la '
        'remplace', (WidgetTester tester) async {
      _fenetre(tester);
      final FauxServiceSuivi suivi = FauxServiceSuivi()
        ..seancesRendues = <Seance>[_seance(id: 's1', ilYAMinutes: 90)];
      await _monter(tester, suivi, avis: true);
      await panneGardeRefusRemplace(
        tester,
        page: find.byType(SuiviElevePage),
        contenu: find.text('Rachid · TEACH-000001'),
        erreur: find.text(t.eleve.suivi.erreur),
        casser: (Object? e) => suivi.erreurAJeter = e,
        relire: (ProviderContainer c) =>
            c.invalidate(seancesDeMonSuiviProvider),
      );
    });
  });

  testWidgets('reste lisible en RTL avec un texte à 200 pour cent', (
    WidgetTester tester,
  ) async {
    _fenetre(tester, largeur: 390);
    await tester.pumpWidget(
      hote(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SuiviElevePage(horloge: () => _maintenant),
          ),
        ),
        surcharges: <Override>[
          // Toute la page est mesuree (titre et Bibliotheque compris) : une
          // session eleve, comme en production.
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(sessionActive(AppRole.student)),
          ),
          serviceSuiviProvider.overrideWithValue(
            FauxServiceSuivi(
              seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
              presencesRendues: <PresenceParticipant>[
                _presence(seanceId: 's1', etat: EtatPresence.enRetard),
              ],
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Rachid'), findsOneWidget);
    expect(find.text(t.historique.etat.retardSansDuree), findsOneWidget);
  });

  // L'etat en direct d'une salle fermee ne s'affiche plus jamais dans le Suivi
  // (« Lien coupé »).
  group('Suivi élève : jamais l etat en direct d une séance finie', () {
    for (final EtatPresence etat in <EtatPresence>[
      EtatPresence.deconnectee,
      EtatPresence.enReconnexion,
      EtatPresence.sortie,
    ]) {
      testWidgets('dernier événement ${etat.name} : pas de « Lien coupé »', (
        WidgetTester tester,
      ) async {
        _fenetre(tester);
        await _monter(
          tester,
          FauxServiceSuivi(
            seancesRendues: <Seance>[
              _seance(id: 's1', ilYAMinutes: 90),
              _seance(id: 's2', ilYAMinutes: 60 * 24 * 3),
            ],
            presencesRendues: <PresenceParticipant>[
              _presence(seanceId: 's1', etat: etat),
              _presence(seanceId: 's2', etat: etat),
            ],
          ),
        );

        expect(find.text(t.presence.deconnectee), findsNothing);
        expect(find.text(t.presence.enReconnexion), findsNothing);
        expect(find.text(t.presence.sortie), findsNothing);
        // Les premieres heures : verification ; ensuite : pas encore connue.
        expect(find.text(t.historique.etat.verification), findsOneWidget);
        expect(
          find.text(LignePresence.libelle(EtatPresence.inconnu)),
          findsOneWidget,
        );
      });
    }

    testWidgets(
      'un cours à venir garde son état en direct, jamais « Absence »',
      (WidgetTester tester) async {
        _fenetre(tester);
        await _monter(
          tester,
          FauxServiceSuivi(
            seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: -60 * 24)],
            presencesRendues: <PresenceParticipant>[
              const PresenceParticipant(
                seanceId: 's1',
                profilId: 'eleve-1',
                role: 'student',
                prenom: 'Sofia',
                identifiantImmuable: 'STUD-000001',
                etat: EtatPresence.planifiee,
                consolide: false,
                presenceTemps: PresenceTemps.absente,
              ),
            ],
          ),
        );

        expect(find.text(t.presence.planifiee), findsOneWidget);
        expect(find.text(t.presence.absente), findsNothing);
      },
    );

    testWidgets('la présence mesurée par le serveur prime', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        FauxServiceSuivi(
          seancesRendues: <Seance>[_seance(id: 's1', ilYAMinutes: 600)],
          presencesRendues: <PresenceParticipant>[
            const PresenceParticipant(
              seanceId: 's1',
              profilId: 'eleve-1',
              role: 'student',
              prenom: 'Sofia',
              identifiantImmuable: 'STUD-000001',
              etat: EtatPresence.deconnectee,
              consolide: false,
              presenceTemps: PresenceTemps.presente,
            ),
          ],
        ),
      );

      expect(find.text(t.presence.deconnectee), findsNothing);
      expect(
        find.widgetWithText(StatusPill, t.historique.etat.presence),
        findsOneWidget,
      );
    });
  });
}
