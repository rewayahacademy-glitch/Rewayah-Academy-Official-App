// « la raison d'une annulation se lit partout ».
// - l'historique de la famille (la liste, plus seulement le detail) ;
// - « Ma classe » de l'eleve (la colonne d'etat) ;
// - la page Classe de l'enseignant (les seances annulees avant la prochaine) ;
// - la salle refusee a l'enseignant d'une seance annulee. La meme phrase
// partout (regle 4), a la mesure du lecteur ; un texte long se replie (regle
// 7).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_remplacements.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/widgets/pastille_etat_seance.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/seances_annulees_classe.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/suivi_eleve/suivi_eleve_page.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/carte_session.dart';

import '../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture;
import '../router/support_routeur.dart' show sessionActive;
import '../support/harnais.dart';
import '../support/mois_de_cours.dart';
import '../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;
import '../teaching_core/e/faux/faux_classe.dart';
import 'historique/support_historique.dart';

const String _long =
    'La direction a déplacé ce cours : la salle habituelle est en travaux '
    'toute la semaine, et la classe reprendra le jeudi suivant à la même '
    'heure, avec le même enseignant et les mêmes élèves, sans rien changer '
    'au programme de la classe ni à ce qui reste à apprendre ce mois-ci.';

/// La seance de l'enseignant, pour la Classe `g1`.
SeanceEnseignant _seanceEns({
  required String id,
  required DateTime debut,
  StatutSeance statut = StatutSeance.planifiee,
  String groupeId = 'g1',
  MotifAnnulation? motif,
}) => SeanceEnseignant(
  id: id,
  debut: debut,
  fin: debut.add(const Duration(minutes: 45)),
  statut: statut,
  nbParticipants: 3,
  cahierDepose: false,
  groupeId: groupeId,
  groupeLibelle: 'Perles du Coran',
  motifAnnulation: motif,
);

/// Un port de l'attente qui compte ses lectures (l'enseignant n'en fait
/// aucune : le serveur la lui refuse).
class _AttenteComptee implements PortSalleAttente {
  int lectures = 0;

  @override
  Future<EtatAttenteSalle> lire(String seanceId) {
    lectures++;
    return Future<EtatAttenteSalle>.value(
      const EtatAttenteSalle(situation: SituationAttente.attenteTitulaire),
    );
  }
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('La raison, dite a l enseignant : une seule regle', () {
    test('le motif ecrit sur la seance passe en premier', () {
      final ({String raison, String? suite}) r = raisonAnnulationEnseignant(
        const MotifAnnulation(code: CodeMotifAnnulation.accesSuspendu),
        apresAbsenceSansRemplacant: true,
      );
      expect(r.raison, t.etat.motifs.accesSuspenduEnseignant);
      expect(r.suite, isNull);
    });

    test('sans motif, apres son absence sans remplacant : la phrase '
        'd Aujourd hui', () {
      final ({String raison, String? suite}) r = raisonAnnulationEnseignant(
        null,
        apresAbsenceSansRemplacant: true,
      );
      expect(r.raison, t.etat.aucunRemplacantTrouve);
      expect(r.suite, t.etat.seanceNonFacturee);
      expect(
        phraseRaisonEtSuite(r),
        t.etat.raisonEtSuite(
          raison: t.etat.aucunRemplacantTrouve,
          suite: t.etat.seanceNonFacturee,
        ),
      );
    });

    test('sans rien : « Motif non communiqué », jamais un motif invente', () {
      final ({String raison, String? suite}) r = raisonAnnulationEnseignant(
        null,
        apresAbsenceSansRemplacant: false,
      );
      expect(r.raison, t.etat.motifNonCommunique);
      expect(phraseRaisonEtSuite(r), t.etat.motifNonCommunique);
    });
  });

  group('Page Classe de l enseignant : les seances annulees avant la '
      'prochaine', () {
    final DateTime maintenant = DateTime.utc(2026, 12, 18, 12);

    test('retenues : annulees de la Classe, a venir, avant la prochaine '
        'vivante', () {
      final List<SeanceEnseignant> lues = <SeanceEnseignant>[
        // Passee : jamais.
        _seanceEns(
          id: 'passee',
          debut: maintenant.subtract(const Duration(days: 2)),
          statut: StatutSeance.annulee,
        ),
        _seanceEns(
          id: 'a1',
          debut: maintenant.add(const Duration(days: 1)),
          statut: StatutSeance.annulee,
        ),
        _seanceEns(
          id: 'a2',
          debut: maintenant.add(const Duration(days: 2)),
          statut: StatutSeance.annuleeTard,
        ),
        // Une autre Classe : jamais.
        _seanceEns(
          id: 'autre',
          groupeId: 'g2',
          debut: maintenant.add(const Duration(days: 1)),
          statut: StatutSeance.annulee,
        ),
        _seanceEns(
          id: 'vivante',
          debut: maintenant.add(const Duration(days: 3)),
        ),
        // Apres la prochaine vivante : la carte de seance la dira plus tard.
        _seanceEns(
          id: 'apres',
          debut: maintenant.add(const Duration(days: 4)),
          statut: StatutSeance.annulee,
        ),
      ];
      expect(
        <String>[
          for (final SeanceEnseignant s in seancesAnnuleesAvantProchaine(
            lues,
            'g1',
            maintenant,
          ))
            s.id,
        ],
        <String>['a1', 'a2'],
      );
    });

    test('sans seance vivante a venir (Classe fermee) : la plus proche '
        'seulement', () {
      final List<SeanceEnseignant> lues = <SeanceEnseignant>[
        for (int j = 1; j <= 4; j++)
          _seanceEns(
            id: 'f$j',
            debut: maintenant.add(Duration(days: j)),
            statut: StatutSeance.annulee,
            motif: const MotifAnnulation(
              code: CodeMotifAnnulation.classeFermee,
            ),
          ),
      ];
      expect(
        seancesAnnuleesAvantProchaine(lues, 'g1', maintenant).single.id,
        'f1',
      );
      expect(seancesAnnuleesAvantProchaine(null, 'g1', maintenant), isEmpty);
    });

    List<Override> surcharges(FauxServiceEnseignant enseignant) => <Override>[
      serviceEnseignantProvider.overrideWithValue(enseignant),
      serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      groupeProvider('g1').overrideWith((Ref _) async => null),
      portHorlogeSeanceProvider.overrideWithValue(const PortHorlogeMuet()),
      offresCommunesProvider.overrideWith(
        (Ref _) => Stream<List<OffreCommune>>.value(const <OffreCommune>[]),
      ),
    ];

    FauxServiceEnseignant service(List<SeanceEnseignant> seances) =>
        FauxServiceEnseignant()
          ..groupesRendus = <GroupeEnseignant>[
            GroupeEnseignant(
              id: 'g1',
              libelle: 'Perles du Coran',
              type: TypePublicGroupe.enfant,
              seuilMax: 5,
              creneau: const Creneau(
                jour: 3,
                heure: 17,
                fuseau: 'Europe/Paris',
              ),
              nbMembres: 3,
              creeLe: DateTime.now(),
            ),
          ]
          ..membresRendus = <String, List<MembreSeance>>{
            'g1': const <MembreSeance>[],
          }
          ..seancesRendues = seances;

    for (final Size taille in const <Size>[Size(390, 2400), Size(1440, 2400)]) {
      testWidgets('a ${taille.width.toInt()} : la seance annulee, barree, '
          'dit pourquoi, au-dessus de la carte de seance', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final DateTime demain = DateTime.now().add(const Duration(days: 1));
        await tester.pumpWidget(
          hote(
            const FicheGroupePage(groupeId: 'g1'),
            surcharges: surcharges(
              service(<SeanceEnseignant>[
                _seanceEns(
                  id: 'annulee',
                  debut: demain,
                  statut: StatutSeance.annulee,
                  motif: const MotifAnnulation(
                    code: CodeMotifAnnulation.accesSuspendu,
                  ),
                ),
                _seanceEns(
                  id: 'vivante',
                  debut: demain.add(const Duration(days: 7)),
                ),
              ]),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder bloc = find.byKey(SeancesAnnuleesClasse.cle);
        expect(bloc, findsOneWidget);
        expect(
          find.descendant(of: bloc, matching: find.byType(PastilleEtatSeance)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(SeancesAnnuleesClasse.cleRaison('annulee')),
            matching: find.text(
              t.etat.motifs.accesSuspenduEnseignant,
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
        // L'heure et la date barrees, une seule annonce.
        expect(
          tester
              .widgetList<TexteHeureSeance>(
                find.descendant(
                  of: bloc,
                  matching: find.byType(TexteHeureSeance),
                ),
              )
              .every((TexteHeureSeance h) => h.annulee),
          isTrue,
        );
        // Au-dessus de la carte de la prochaine seance, detache d'elle (16
        // au moins, K-55).
        final Rect rect = tester.getRect(bloc);
        final Rect carte = tester.getRect(find.byType(CarteSession));
        expect(carte.top - rect.bottom, greaterThanOrEqualTo(16));
        // Jamais une carte etiree sur un ordinateur : le bloc garde la
        // largeur de la colonne de la Classe, celle de la carte de seance.
        expect(rect.width, closeTo(carte.width, 0.5));
        expect(rect.width, lessThan(taille.width));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('sans seance annulee : rien, ni bloc ni ecart', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: 'g1'),
          surcharges: surcharges(
            service(<SeanceEnseignant>[
              _seanceEns(
                id: 'vivante',
                debut: DateTime.now().add(const Duration(days: 1)),
              ),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(SeancesAnnuleesClasse.cle), findsNothing);
    });

    testWidgets('sans motif : « Motif non communiqué », dit tel quel', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: 'g1'),
          surcharges: surcharges(
            service(<SeanceEnseignant>[
              _seanceEns(
                id: 'muette',
                debut: DateTime.now().add(const Duration(days: 1)),
                statut: StatutSeance.annuleeTard,
              ),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(SeancesAnnuleesClasse.cleRaison('muette')),
          matching: find.text(t.etat.motifNonCommunique, findRichText: true),
        ),
        findsOneWidget,
      );
    });
  });

  /// La raison, sous l'etat du cours ouvert.
  Finder raisonDe(String id) => find.descendant(
    of: coursOuvert(id),
    matching: find.byType(LigneRaisonSeance),
  );

  group('Historique de la famille : le jour touche dit pourquoi', () {
    Seance annulee(MotifAnnulation? motif) {
      final Seance s = seanceFictive(id: 's-annulee', ilYAJours: 9);
      return Seance(
        id: s.id,
        debut: s.debut,
        fin: s.fin,
        statut: StatutSeance.annulee,
        eleveId: s.eleveId,
        elevePrenom: s.elevePrenom,
        eleveIdentifiant: s.eleveIdentifiant,
        enseignantId: s.enseignantId,
        enseignantPrenom: s.enseignantPrenom,
        enseignantIdentifiant: s.enseignantIdentifiant,
        motifAnnulation: motif,
      );
    }

    Future<void> ouvrir(
      WidgetTester tester,
      MotifAnnulation? motif, {
      Size taille = const Size(390, 2000),
    }) async {
      final Seance seance = annulee(motif);
      await monterHistorique(
        tester,
        taille: taille,
        seances: <Seance>[seance, seancesFoyerA.first],
      );
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await ouvrirCours(tester, seance);
    }

    for (final Size taille in const <Size>[Size(390, 2000), Size(1440, 1400)]) {
      testWidgets('a ${taille.width.toInt()} : sous « Annulée », la phrase de '
          'la famille, et le lecteur d ecran l entend', (
        WidgetTester tester,
      ) async {
        await ouvrir(
          tester,
          const MotifAnnulation(code: CodeMotifAnnulation.accesSuspendu),
          taille: taille,
        );
        expect(raisonDe('s-annulee'), findsOneWidget);
        expect(dansLeJour(t.etat.motifs.accesSuspenduFamille), findsOneWidget);
        // La famille ne lit jamais la phrase de l'enseignant.
        expect(find.text(t.etat.motifs.accesSuspenduEnseignant), findsNothing);
        final SemanticsHandle poignee = tester.ensureSemantics();
        expect(
          find.bySemanticsLabel(
            RegExp(RegExp.escape(t.etat.motifs.accesSuspenduFamille)),
          ),
          findsWidgets,
        );
        poignee.dispose();
        expect(tester.takeException(), isNull);
        // Une seance tenue n'a pas de raison.
        await ouvrirCours(tester, seancesFoyerA.first);
        expect(coursOuvert('s-presente'), findsOneWidget);
        expect(raisonDe('s-presente'), findsNothing);
      });
    }

    testWidgets('sans motif : rien de plus que « Annulée », comme le detail', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, null);
      expect(coursOuvert('s-annulee'), findsOneWidget);
      expect(raisonDe('s-annulee'), findsNothing);
    });
  });

  group('« Ma classe » de l eleve : le jour touche dit pourquoi', () {
    final DateTime maintenant = DateTime(2026, 9, 13, 10, 30);
    Future<void> monter(
      WidgetTester tester,
      MotifAnnulation? motif, {
      Size taille = const Size(1440, 1600),
      InterfaceMode mode = InterfaceMode.standard,
    }) async {
      tester.view.physicalSize = taille;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          SuiviElevePage(horloge: () => maintenant),
          mode: mode,
          surcharges: <Override>[
            serviceSuiviProvider.overrideWithValue(
              FauxServiceSuivi(
                seancesRendues: <Seance>[
                  Seance(
                    id: 's1',
                    debut: maintenant.subtract(const Duration(days: 2)),
                    fin: maintenant.subtract(
                      const Duration(days: 2, minutes: -60),
                    ),
                    statut: StatutSeance.annulee,
                    eleveId: 'p-student',
                    elevePrenom: 'Sofia',
                    eleveIdentifiant: 'STUD-000001',
                    enseignantId: 'ens-1',
                    enseignantPrenom: 'Rachid',
                    enseignantIdentifiant: 'TEACH-000001',
                    motifAnnulation: motif,
                  ),
                ],
                maintenant: () => maintenant,
              ),
            ),
            sourceSessionProvider.overrideWithValue(
              FausseSourceSession(sessionActive(AppRole.student)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final Size taille in const <Size>[Size(390, 2000), Size(1440, 1600)]) {
      testWidgets('a ${taille.width.toInt()} : sous la pastille « Annulée », '
          'la phrase vouvoyee', (WidgetTester tester) async {
        await monter(
          tester,
          const MotifAnnulation(code: CodeMotifAnnulation.aucunEleve),
          taille: taille,
        );
        expect(dansLeJour(t.etat.motifs.aucunEleve), findsOneWidget);
        expect(
          tester.getTopLeft(raisonDe('s1')).dy,
          greaterThan(tester.getTopLeft(find.byType(PastilleEtatSeance)).dy),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('a ${taille.width.toInt()} : un texte long de la direction '
          'se replie, puis « Lire la suite » (regle 7)', (
        WidgetTester tester,
      ) async {
        await monter(
          tester,
          const MotifAnnulation(texte: _long),
          taille: taille,
        );
        final Text replie = tester.widget<Text>(
          find
              .descendant(of: raisonDe('s1'), matching: find.byType(Text))
              .first,
        );
        expect(replie.maxLines, 3);
        await tester.tap(find.byKey(TexteToutLire.cleLien));
        await tester.pumpAndSettle();
        expect(find.text(t.commun.texteLong.reduire), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('l enfant de l Interface guidee est tutoye, sans mot '
        'd argent', (WidgetTester tester) async {
      await monter(
        tester,
        const MotifAnnulation(code: CodeMotifAnnulation.accesSuspendu),
        mode: InterfaceMode.enfant,
      );
      expect(dansLeJour(t.etat.motifs.accesSuspenduEnfant), findsOneWidget);
      expect(dansLeJour(t.etat.motifs.accesSuspenduFamille), findsNothing);
    });

    testWidgets('sans motif : la pastille seule', (WidgetTester tester) async {
      await monter(tester, null);
      expect(find.byType(PastilleEtatSeance), findsOneWidget);
      expect(raisonDe('s1'), findsNothing);
    });
  });

  group('La salle d une seance annulee, ouverte par l enseignant', () {
    setUpAll(chargerPolicesDuDepot);

    Future<_AttenteComptee> monter(
      WidgetTester tester, {
      MotifAnnulation? motif,
      bool sienne = true,
    }) async {
      fixerVueCapture(tester, const Size(1280, 800), 1);
      final _AttenteComptee attente = _AttenteComptee();
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      await tester.pumpWidget(
        hoteCapture(
          const SallePage(seanceId: 's1'),
          surcharges: <Override>[
            sourceSessionProvider.overrideWithValue(
              FausseSourceSession(
                const SessionState(
                  resolue: true,
                  role: AppRole.teacher,
                  profileId: 'ens-1',
                  accountStatus: AccountStatus.active,
                  lectureProfil: LectureProfil.presente,
                ),
              ),
            ),
            serviceEnseignantProvider.overrideWithValue(
              FauxServiceEnseignant()
                ..seancesRendues = <SeanceEnseignant>[
                  if (sienne)
                    _seanceEns(
                      id: 's1',
                      debut: DateTime.now(),
                      statut: StatutSeance.annulee,
                      motif: motif,
                    ),
                ],
            ),
            servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
            serviceVideoProvider.overrideWithValue(
              FauxServiceVideo(
                motifARefuser: MotifRefusSalle.acces,
                detailARefuser: const DetailRefusSalle(
                  motif: MotifServeurSalle.annulee,
                ),
              ),
            ),
            moteurSalleProvider.overrideWithValue(moteur),
            servicePresenceProvider.overrideWithValue(FauxServicePresence()),
            portAnnonceObservationEnfantProvider.overrideWithValue(
              FauxAnnonceObservationEnfant(observe: false),
            ),
            portAnnonceObservationProvider.overrideWithValue(
              FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
            ),
            portSalleAttenteProvider.overrideWithValue(attente),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return attente;
    }

    testWidgets('le refus dit « annulée » et pourquoi, dans les mots de '
        'l enseignant', (WidgetTester tester) async {
      final _AttenteComptee attente = await monter(
        tester,
        motif: const MotifAnnulation(code: CodeMotifAnnulation.aucunEleve),
      );
      expect(find.text(t.salle.refusAnnulee), findsOneWidget);
      expect(find.text(t.etat.motifs.aucunEleve), findsOneWidget);
      // Jamais le refus generique « Ce cours ne vous est pas ouvert ».
      expect(find.text(t.salle.refusAcces), findsNothing);
      // L'attente de l'eleve n'est pas lue pour lui (le serveur la refuse).
      expect(attente.lectures, 0);
    });

    testWidgets('sans motif : « Motif non communiqué », jamais un refus '
        'muet', (WidgetTester tester) async {
      await monter(tester);
      expect(find.text(t.salle.refusAnnulee), findsOneWidget);
      expect(find.text(t.etat.motifNonCommunique), findsOneWidget);
    });

    testWidgets('une seance absente de ses seances : la phrase d avant', (
      WidgetTester tester,
    ) async {
      await monter(tester, sienne: false);
      expect(find.text(t.salle.refusAcces), findsOneWidget);
      expect(find.text(t.salle.refusAnnulee), findsOneWidget);
    });
  });
}
