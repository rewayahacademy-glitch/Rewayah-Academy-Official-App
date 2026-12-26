import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/widgets/calendrier_mois.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/point_seance/historique_seances.dart';
import 'package:rewayah_academy/features/suivi_eleve/suivi_eleve_page.dart';

import '../router/support_routeur.dart' show sessionActive;
import '../support/harnais.dart';
import '../support/mois_de_cours.dart';
import '../support/relecture_ratee.dart';
import 'point_seance/faux_point_seance.dart';

final DateTime _maintenant = DateTime(2026, 9, 13, 10, 30);

/// Le compte de l'eleve connecte ([sessionActive]).
const String _moi = 'p-student';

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
    eleveId: _moi,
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
  profilId: _moi,
  role: 'student',
  prenom: 'Sofia',
  identifiantImmuable: 'STUD-000001',
  etat: etat,
  consolide: consolide,
  presenceTemps: temps,
  corrigePar: par,
);

FauxServiceSuivi _suivi({
  List<Seance> seances = const <Seance>[],
  List<PresenceParticipant> presences = const <PresenceParticipant>[],
}) => FauxServiceSuivi(
  seancesRendues: seances,
  presencesRendues: presences,
  maintenant: () => _maintenant,
);

Future<void> _monter(
  WidgetTester tester,
  FauxServiceSuivi suivi, {
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
  Map<String, Object?>? points,
  bool avis = false,
}) async {
  await tester.pumpWidget(
    hote(
      Builder(
        builder: (BuildContext c) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(textScaler: TextScaler.linear(echelle)),
          child: Directionality(
            textDirection: sens,
            child: SuiviElevePage(horloge: () => _maintenant),
          ),
        ),
      ),
      surcharges: <Override>[
        serviceSuiviProvider.overrideWithValue(suivi),
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(sessionActive(AppRole.student)),
        ),
        if (points != null)
          portPointSeanceProvider.overrideWithValue(
            FauxPointSeance(historiqueRendu: points),
          ),
      ],
      avis: avis,
    ),
  );
  await tester.pump();
}

void main() {
  group('Suivi élève : contenu visible', () {
    testWidgets('affiche le cours, l enseignant et sa présence, jamais son '
        'propre prénom ni un matricule', (WidgetTester tester) async {
      _fenetre(tester);
      final FauxServiceSuivi suivi = _suivi(
        seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
        presences: <PresenceParticipant>[
          _presence(seanceId: 's1', etat: EtatPresence.finalisee),
        ],
      );
      await _monter(tester, suivi);
      await tester.pumpAndSettle();

      expect(find.text(t.historique.mois.mesCours), findsOneWidget);
      expect(dansLeJour('dimanche 13 septembre'), findsOneWidget);
      expect(dansLeJour('09:00 - 10:00 · Rachid'), findsOneWidget);
      expect(
        find.widgetWithText(StatusPill, t.historique.etat.presence),
        findsOneWidget,
      );
      expect(texteNu('Sofia'), findsNothing);
      expect(texteNu('STUD-000001'), findsNothing);
      expect(texteNu('TEACH-000001'), findsNothing);
      // Ses cours, un mois : jamais ceux d'un autre, jamais toute la liste.
      expect(suivi.moisLus, <CleMoisDeCours>[
        (eleveId: _moi, annee: 2026, mois: 9),
      ]);
    });

    testWidgets('dit qui a corrigé sa présence, comme à son parent', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(
          seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
          presences: <PresenceParticipant>[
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
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(StatusPill, t.presence.excusee),
        findsOneWidget,
      );
      expect(find.text(t.presence.corrigeParDirection), findsOneWidget);
    });

    testWidgets('inconnu ne devient jamais absence', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)]),
      );
      await tester.pumpAndSettle();

      // Fini depuis 30 minutes, sans mesure : en cours de verification.
      expect(dansLeJour(t.historique.etat.verification), findsOneWidget);
      expect(find.text(t.presence.absente), findsNothing);
    });

    testWidgets('un cours annule ne rend pas une presence', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(
          seances: <Seance>[
            _seance(id: 's1', ilYAMinutes: 90, statut: StatutSeance.annulee),
          ],
          presences: <PresenceParticipant>[_presence(seanceId: 's1')],
        ),
      );
      await tester.pumpAndSettle();

      expect(dansLeJour(t.historique.etat.annule), findsOneWidget);
      expect(find.text(t.presence.absente), findsNothing);
    });

    testWidgets('un cours à venir n est pas dans son historique', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(
          seances: <Seance>[
            _seance(id: 's1', ilYAMinutes: 90),
            _seance(id: 's2', ilYAMinutes: -60 * 24 * 2),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(CalendrierMois.cleJour(13)), findsOneWidget);
      expect(find.byKey(CalendrierMois.cleJour(15)), findsNothing);
    });
  });

  group('Suivi élève : états de données', () {
    testWidgets('chargement : la grille du mois et un squelette', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(tester, _suivi()..delai = const Duration(milliseconds: 50));
      expect(find.byType(CalendrierMois), findsOneWidget);
      expect(find.byType(Skeleton), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('avant son premier cours : une phrase, rien a toucher', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(tester, _suivi());
      await tester.pumpAndSettle();
      expect(find.text(t.historique.mois.avantLePremier), findsOneWidget);
      expect(find.text(t.commun.etats.actions.reessayer), findsNothing);
    });

    testWidgets('avant son premier cours : une seule phrase, meme quand le '
        'serveur rend un historique vide', (WidgetTester tester) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(),
        points: <String, Object?>{
          'eleve_id': _moi,
          'lecteur': 'famille',
          'synthese': <String, Object?>{'points': 0},
          'seances': <Object?>[],
        },
      );
      await tester.pumpAndSettle();
      expect(find.text(t.historique.mois.avantLePremier), findsOneWidget);
      expect(find.text(t.historiqueSeances.vide), findsNothing);
    });

    testWidgets('des cours, aucun point encore : aucun cadre vide au-dessus du '
        'mois', (WidgetTester tester) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)]),
        points: <String, Object?>{
          'eleve_id': _moi,
          'lecteur': 'famille',
          'synthese': <String, Object?>{'points': 0},
          'seances': <Object?>[
            <String, Object?>{
              'session_id': 's1',
              'debut': '2026-09-13T07:00:00Z',
              'presence': 'presente',
              'point': false,
            },
          ],
        },
      );
      await tester.pumpAndSettle();
      expect(coursOuvert('s1'), findsOneWidget);
      expect(find.byKey(BlocHistoriqueSeances.contenuKey), findsNothing);
    });

    testWidgets('une erreur se dit et se relit', (WidgetTester tester) async {
      _fenetre(tester);
      final FauxServiceSuivi suivi = _suivi(
        seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
      )..erreurAJeter = StateError('reseau');
      await _monter(tester, suivi);
      await tester.pumpAndSettle();
      expect(find.text(t.historique.mois.echec), findsOneWidget);

      suivi.erreurAJeter = null;
      await tester.tap(find.text(t.commun.etats.actions.reessayer));
      await tester.pumpAndSettle();
      expect(coursOuvert('s1'), findsOneWidget);
    });

    testWidgets('une relecture en panne garde le mois, un refus le '
        'remplace', (WidgetTester tester) async {
      _fenetre(tester);
      final FauxServiceSuivi suivi = _suivi(
        seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
      );
      await _monter(tester, suivi, avis: true);
      await tester.pumpAndSettle();
      await panneGardeRefusRemplace(
        tester,
        page: find.byType(SuiviElevePage),
        contenu: coursOuvert('s1'),
        erreur: find.text(t.historique.mois.echec),
        casser: (Object? e) => suivi.erreurAJeter = e,
        relire: (ProviderContainer c) => c.invalidate(moisDeCoursProvider),
      );
    });
  });

  testWidgets('reste lisible en RTL avec un texte à 200 pour cent', (
    WidgetTester tester,
  ) async {
    _fenetre(tester, largeur: 390);
    await _monter(
      tester,
      _suivi(
        seances: <Seance>[_seance(id: 's1', ilYAMinutes: 90)],
        presences: <PresenceParticipant>[
          _presence(seanceId: 's1', etat: EtatPresence.enRetard),
        ],
      ),
      echelle: 2,
      sens: TextDirection.rtl,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(dansLeJour('Rachid'), findsOneWidget);
    expect(dansLeJour(t.historique.etat.retardSansDuree), findsOneWidget);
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
          _suivi(
            seances: <Seance>[
              _seance(id: 's1', ilYAMinutes: 90),
              _seance(id: 's2', ilYAMinutes: 60 * 24 * 3),
            ],
            presences: <PresenceParticipant>[
              _presence(seanceId: 's1', etat: etat),
              _presence(seanceId: 's2', etat: etat),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // Les premieres heures : verification ; ensuite : pas encore connue.
        expect(dansLeJour(t.historique.etat.verification), findsOneWidget);
        await toucherLeJour(tester, 10);
        expect(dansLeJour(t.presence.inconnu), findsOneWidget);
        for (final String direct in <String>[
          t.presence.deconnectee,
          t.presence.enReconnexion,
          t.presence.sortie,
        ]) {
          expect(find.text(direct), findsNothing);
        }
      });
    }

    testWidgets('la présence mesurée par le serveur prime', (
      WidgetTester tester,
    ) async {
      _fenetre(tester);
      await _monter(
        tester,
        _suivi(
          seances: <Seance>[_seance(id: 's1', ilYAMinutes: 600)],
          presences: <PresenceParticipant>[
            _presence(
              seanceId: 's1',
              etat: EtatPresence.deconnectee,
              temps: PresenceTemps.presente,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.presence.deconnectee), findsNothing);
      expect(
        find.widgetWithText(StatusPill, t.historique.etat.presence),
        findsOneWidget,
      );
    });
  });
}
