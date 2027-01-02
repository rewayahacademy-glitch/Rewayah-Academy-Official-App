import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/apprendre/corps_documents.dart'
    show ClesDocuments;
import 'package:rewayah_academy/core/apprendre/document_planche.dart';
import 'package:rewayah_academy/core/apprendre/documents_apprendre.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/priere/horaires_priere.dart';
import 'package:rewayah_academy/core/priere/pause_prevue.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/audio_label.dart';
import 'package:rewayah_academy/core/widgets/bento_tile.dart';
import 'package:rewayah_academy/core/widgets/couverture_support.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/accueil_eleve/accueil_eleve_page.dart';
import 'package:rewayah_academy/features/creneaux/plages.dart'
    show jourCapitalise;

import '../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../support/annonces.dart';
import '../support/aucun_mot_coupe.dart';
import '../support/demo/classe_demo.dart';
import '../support/fausse_presence_enseignant.dart';
import '../support/harnais.dart';
import '../support/hors_ligne_une_fois.dart';
import '../support/ordre_des_mots.dart';
import '../teaching_core/b/faux/faux_ports_b.dart' show ressource;

const String _enseignantId = 't1';

/// L'instant de reference de tous ces tests.
///
/// Un mardi a dix-sept heures. Le dernier quart d'heure avant minuit suffirait
/// a faire basculer « cours dans 25 minutes » en « aucun cours aujourd'hui ».
final DateTime _maintenant = DateTime(2026, 9, 8, 17);

/// Une seance de l'eleve observe.
Seance _cours({
  required DateTime debut,
  required DateTime fin,
  String id = 's1',
  StatutSeance statut = StatutSeance.planifiee,
  MotifAnnulation? motif,
}) => Seance(
  id: id,
  debut: debut,
  fin: fin,
  statut: statut,
  eleveId: 'e1',
  elevePrenom: 'Khadija',
  eleveIdentifiant: 'STUD-KB-000003',
  enseignantId: _enseignantId,
  enseignantPrenom: 'Aminata',
  enseignantIdentifiant: 'TEACH-AD-000001',
  motifAnnulation: motif,
);

/// Le planning qui compte ses lectures.
class _PlanningCompte extends FauxServicePlanning {
  int lectures = 0;

  @override
  Future<List<Seance>> seances({String? eleveId}) {
    lectures++;
    return super.seances(eleveId: eleveId);
  }
}

List<Override> _surcharges({
  required FauxServicePlanning planning,
  FauxServicePriere? priere,
  bool horsLigne = false,
  List<LibraryResource> livres = const <LibraryResource>[],
  Future<List<DocumentPlanche>> Function()? documents,
}) => <Override>[
  servicePlanningProvider.overrideWithValue(planning),
  servicePriereProvider.overrideWithValue(priere ?? FauxServicePriere()),
  documentsApprendreProvider.overrideWith(
    (Ref _) async =>
        documents?.call() ?? documentsDepuisCatalogue(livres, avecCoran: true),
  ),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: horsLigne),
  ),
];

Override _connecte(String? soi) => sourceSessionProvider.overrideWithValue(
  FausseSourceSession(
    SessionState(
      resolue: true,
      role: AppRole.student,
      profileId: soi,
      accountStatus: AccountStatus.active,
      lectureProfil: LectureProfil.presente,
    ),
  ),
);

/// L'ecran, a l'instant de reference.
Widget _ecran() => AccueilElevePage(horloge: () => _maintenant);

/// La premiere interruption de priere qui suit l'instant de reference, et la
/// seance qui la contient.
///
/// Construire la seance **autour** d'une priere reelle plutot que d'esperer
/// qu'une priere tombe pendant une seance choisie au hasard : les cinq horaires
/// bougent chaque jour, et un test qui suppose « il y a forcement une priere
/// entre 17 h et 18 h » finit par etre faux un mois plus tard.
({Seance seance, InterruptionPriere interruption}) _seanceAvecPriere() {
  final DateTime debut = _maintenant.add(const Duration(minutes: 90));
  final InterruptionPriere interruption = InterruptionPriere(
    priere: Priere.maghrib,
    debut: debut.add(const Duration(minutes: 25)),
    duree: const Duration(minutes: 10),
    preavis: Duration.zero,
  );
  return (
    seance: _cours(debut: debut, fin: debut.add(const Duration(minutes: 60))),
    interruption: interruption,
  );
}

/// La pause que le serveur a placee dans la seance du cas.
PausePrevue _pauseDuCas(
  ({Seance seance, InterruptionPriere interruption}) cas,
) => PausePrevue(
  seanceId: cas.seance.id,
  debut: cas.interruption.debut,
  duree: cas.interruption.duree,
  priere: cas.interruption.priere,
);

/// L'heure locale d'un instant, comme l'ecran l'ecrit.
String _hhmm(DateTime quand) =>
    '${quand.hour.toString().padLeft(2, '0')}:'
    '${quand.minute.toString().padLeft(2, '0')}';

void main() {
  testWidgets('la premiere lecture montre un squelette', (
    WidgetTester tester,
  ) async {
    final Completer<List<Seance>> reponse = Completer<List<Seance>>();
    final FauxServicePlanning planning = FauxServicePlanning();

    await tester.pumpWidget(
      hote(
        _ecran(),
        surcharges: <Override>[
          ..._surcharges(planning: planning),
          seancesProvider.overrideWith((_) => reponse.future),
        ],
      ),
    );
    await tester.pump();

    expect(find.byType(Skeleton), findsOneWidget);
    expect(find.text(t.commun.chargement), findsNothing);

    reponse.complete(const <Seance>[]);
    await tester.pumpAndSettle();
  });

  group('ELV-02 : les six etats du bloc principal', () {
    for (final String prenom in <String>['إدريس', 'Idris']) {
      testWidgets(
        'en arabe, « avec le titre et $prenom » se lit dans l ordre',
        (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final DateTime debut = _maintenant.add(const Duration(minutes: 25));
          await tester.pumpWidget(
            hote(
              Directionality(textDirection: TextDirection.rtl, child: _ecran()),
              surcharges: _surcharges(
                planning: FauxServicePlanning()
                  ..seancesRendues = <Seance>[
                    Seance(
                      id: 's1',
                      debut: debut,
                      fin: debut.add(const Duration(minutes: 60)),
                      statut: StatutSeance.planifiee,
                      eleveId: 'e1',
                      elevePrenom: 'Yasmine',
                      eleveIdentifiant: '',
                      enseignantId: _enseignantId,
                      enseignantPrenom: prenom,
                      enseignantIdentifiant: '',
                      enseignantTitre: TitreEnseignant.sayyid,
                    ),
                  ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (dossierCapture != null) {
            masquerRubanDebug();
            await tester.runAsync(chargerPolicesDuDepot);
            await tester.pumpAndSettle();
            await capturerVue(
              tester,
              prenom == 'Idris' ? 'prenom-latin' : 'prenom-arabe',
            );
          }
          final String phrase = tester
              .widget<Text>(find.textContaining(prenom))
              .data!;
          final List<String> mots = <String>[
            'مع',
            t.tc.groupe.enseignant.sayyid,
            prenom,
          ];
          expect(motsDeDroiteAGauche(phrase, mots), mots);
        },
      );
    }

    testWidgets('un cours plus tard annonce le temps qui reste, et le prenom', (
      WidgetTester tester,
    ) async {
      final DateTime debut = _maintenant.add(const Duration(minutes: 25));
      final FauxServicePlanning planning = FauxServicePlanning()
        ..seancesRendues = <Seance>[
          _cours(debut: debut, fin: debut.add(const Duration(minutes: 60))),
        ];

      await tester.pumpWidget(
        hote(_ecran(), surcharges: _surcharges(planning: planning)),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.eleve.accueil.prochainCours), findsOneWidget);
      expect(
        find.textContaining(t.cartesEleve.dansMinutes(n: 25)),
        findsOneWidget,
      );
      // Le prenom de l'enseignante, jamais son nom de famille.
      expect(
        find.textContaining(t.eleve.accueil.avec(prenom: 'Aminata')),
        findsOneWidget,
      );
    });

    testWidgets('« Avec Sayyid Aminata » : le titre vient de la classe', (
      WidgetTester tester,
    ) async {
      final DateTime debut = _maintenant.add(const Duration(minutes: 25));
      final GroupSummaryVM modele = DonneesClasseDemo.groupe(
        EtatDemoClasse.fenetreOuverte,
      );
      await tester.pumpWidget(
        hote(
          _ecran(),
          surcharges: <Override>[
            ..._surcharges(
              planning: FauxServicePlanning()
                ..seancesRendues = <Seance>[
                  // Une ligne de `mes_seances_v`, comme le serveur la rend.
                  Seance.depuisJson(<String, dynamic>{
                    'session_id': 's1',
                    'started_at': debut.toUtc().toIso8601String(),
                    'ended_at': debut
                        .add(const Duration(minutes: 60))
                        .toUtc()
                        .toIso8601String(),
                    'status': 'planned',
                    'student_id': 'e1',
                    'student_first_name': 'Yasmine',
                    'teacher_id': _enseignantId,
                    'teacher_first_name': 'Aminata',
                    'groupe_id': 'g1',
                  }),
                ],
            ),
            groupeProvider('g1').overrideWith(
              (_) async => GroupSummaryVM(
                groupeId: 'g1',
                libelle: modele.libelle,
                couleurJeton: modele.couleurJeton,
                enseignant: const EnseignantVM(
                  enseignantId: _enseignantId,
                  titre: TitreEnseignant.sayyid,
                  nomAffichage: 'Aminata',
                ),
                nomCours: modele.nomCours,
                niveauHumain: modele.niveauHumain,
                nombreMembres: modele.nombreMembres,
                seuilMax: modele.seuilMax,
                typePublic: modele.typePublic,
                actif: true,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(t.eleve.accueil.avec(prenom: 'Sayyid Aminata')),
        findsOneWidget,
      );
    });

    testWidgets('un remplaçant donne le cours : « Avec Sayyida Salma »', (
      WidgetTester tester,
    ) async {
      final DateTime debut = _maintenant.add(const Duration(minutes: 25));
      final GroupSummaryVM modele = DonneesClasseDemo.groupe(
        EtatDemoClasse.fenetreOuverte,
      );
      await tester.pumpWidget(
        hote(
          _ecran(),
          surcharges: <Override>[
            ..._surcharges(
              planning: FauxServicePlanning()
                ..seancesRendues = <Seance>[
                  // Une ligne de `mes_seances_v`, comme le serveur la rend.
                  Seance.depuisJson(<String, dynamic>{
                    'session_id': 's1',
                    'started_at': debut.toUtc().toIso8601String(),
                    'ended_at': debut
                        .add(const Duration(minutes: 60))
                        .toUtc()
                        .toIso8601String(),
                    'status': 'planned',
                    'student_id': 'e1',
                    'student_first_name': 'Yasmine',
                    'teacher_id': _enseignantId,
                    'teacher_first_name': 'Aminata',
                    'groupe_id': 'g1',
                    'remplacant_id': 'p2',
                    'remplacant_first_name': 'Salma',
                    'remplacant_titre': 'sayyida',
                  }),
                ],
            ),
            groupeProvider('g1').overrideWith(
              (_) async => GroupSummaryVM(
                groupeId: 'g1',
                libelle: modele.libelle,
                couleurJeton: modele.couleurJeton,
                enseignant: const EnseignantVM(
                  enseignantId: _enseignantId,
                  titre: TitreEnseignant.sayyid,
                  nomAffichage: 'Aminata',
                ),
                nomCours: modele.nomCours,
                niveauHumain: modele.niveauHumain,
                nombreMembres: modele.nombreMembres,
                seuilMax: modele.seuilMax,
                typePublic: modele.typePublic,
                actif: true,
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(t.eleve.accueil.avec(prenom: 'Sayyida Salma')),
        findsOneWidget,
      );
    });

    // « Rejoindre » n'existe que salle ouverte ; il est plein quand la classe
    // s'ouvre, jamais pale a l'heure du cours (01/01/2027).
    for (final (int minutes, bool? plein) in const <(int, bool?)>[
      (40, null),
      (4, true),
      (-10, true),
    ]) {
      testWidgets('a $minutes min du cours, Rejoindre plein : $plein', (
        WidgetTester tester,
      ) async {
        final DateTime debut = _maintenant.add(Duration(minutes: minutes));
        await tester.pumpWidget(
          hote(
            _ecran(),
            surcharges: _surcharges(
              planning: FauxServicePlanning()
                ..seancesRendues = <Seance>[
                  _cours(
                    debut: debut,
                    fin: debut.add(const Duration(minutes: 60)),
                  ),
                ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(_hhmm(debut)), findsOneWidget);
        expect(
          tester
              .widgetList<ActionPrincipale>(find.byType(ActionPrincipale))
              .map((ActionPrincipale b) => b.affirmee),
          plein == null ? isEmpty : <bool>[plein],
        );
      });
    }

    for (final bool present in <bool>[true, false]) {
      testWidgets('l enfant lit, a « tu », si son enseignant est en classe : '
          '$present', (WidgetTester tester) async {
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(
              debut: _maintenant.subtract(const Duration(minutes: 10)),
              fin: _maintenant.add(const Duration(minutes: 50)),
            ),
          ];
        await tester.pumpWidget(
          hote(
            _ecran(),
            surcharges: <Override>[
              ..._surcharges(planning: planning),
              portSalleAttenteProvider.overrideWithValue(
                FaussePresenceEnseignant(present: present),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        final p = t.classe.enseignantEnClasse;
        expect(
          find.text(present ? p.presentTutoie : p.pasEncoreTutoie),
          findsOneWidget,
        );
        expect(
          find.text(present ? t.etat.enDirect : t.etat.cestLHeure),
          findsOneWidget,
        );
      });
    }

    testWidgets('un cours commence porte Rejoindre et la pastille verte', (
      WidgetTester tester,
    ) async {
      final FauxServicePlanning planning = FauxServicePlanning()
        ..seancesRendues = <Seance>[
          _cours(
            debut: _maintenant.subtract(const Duration(minutes: 10)),
            fin: _maintenant.add(const Duration(minutes: 50)),
            statut: StatutSeance.enCours,
          ),
        ];

      await tester.pumpWidget(
        hote(_ecran(), surcharges: _surcharges(planning: planning)),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.eleve.accueil.coursEnDirect), findsOneWidget);
      expect(
        find.textContaining(t.eleve.accueil.avec(prenom: 'Aminata')),
        findsOneWidget,
      );
      final ActionPrincipale bouton = tester.widget<ActionPrincipale>(
        find.byType(ActionPrincipale),
      );
      expect(bouton.libelle, t.eleve.accueil.rejoindre);
      expect(bouton.onPress, isNotNull);
    });

    testWidgets(
      'le cours vient de finir : jamais « pas de cours aujourd hui »',
      (WidgetTester tester) async {
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(
              debut: _maintenant.subtract(const Duration(minutes: 90)),
              fin: _maintenant.subtract(const Duration(seconds: 1)),
              statut: StatutSeance.terminee,
            ),
          ];
        await tester.pumpWidget(
          hote(_ecran(), surcharges: _surcharges(planning: planning)),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.eleve.accueil.aucunCours), findsNothing);
        expect(find.text(t.salle.fin.titreGuidee), findsOneWidget);
      },
    );

    testWidgets(
      'la seance reportee d un frere ne se lit pas chez l enfant ; la '
      'sienne, si',
      (WidgetTester tester) async {
        ReportFamille report(String id, String eleve) => ReportFamille(
          id: id,
          classe: id,
          debut: _maintenant.toUtc(),
          eleves: <String>[eleve],
        );
        for (final String? soi in <String?>['e1', null]) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            hote(
              _ecran(),
              surcharges: <Override>[
                ..._surcharges(planning: FauxServicePlanning()),
                _connecte(soi),
                seancesReporteesFamilleProvider.overrideWith(
                  (Ref _) async => <ReportFamille>[
                    report('sien', 'e1'),
                    report('frere', 'e2'),
                  ],
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('famille-seance-reportee-sien')),
            soi == null ? findsNothing : findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('famille-seance-reportee-frere')),
            findsNothing,
          );
        }
      },
    );

    testWidgets(
      'sans cours aujourd hui, le prochain dit son jour et son heure',
      (WidgetTester tester) async {
        final DateTime debut = _maintenant.add(const Duration(days: 3));
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(debut: debut, fin: debut.add(const Duration(minutes: 60))),
          ];

        await tester.pumpWidget(
          hote(_ecran(), surcharges: _surcharges(planning: planning)),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.eleve.accueil.aucunCours), findsNothing);
        expect(
          find.text(
            LibellesGroupe.insecable(
              t.cartesEleve.jourA(
                jour: jourCapitalise(debut.weekday),
                heure: _hhmm(debut),
              ),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(t.cartesEleve.dansJours(n: 3)),
          findsOneWidget,
        );
      },
    );

    testWidgets('une seance annulee ne dit ni statut ni motif', (
      WidgetTester tester,
    ) async {
      final DateTime debut = _maintenant.subtract(const Duration(minutes: 10));
      final DateTime demain = _maintenant.add(const Duration(days: 1));
      final FauxServicePlanning planning = FauxServicePlanning()
        ..seancesRendues = <Seance>[
          _cours(
            debut: debut,
            fin: debut.add(const Duration(minutes: 60)),
            statut: StatutSeance.annulee,
          ),
          _cours(
            id: 's2',
            debut: demain,
            fin: demain.add(const Duration(minutes: 60)),
          ),
        ];

      await tester.pumpWidget(
        hote(_ecran(), surcharges: _surcharges(planning: planning)),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.eleve.accueil.annulee), findsOneWidget);
      expect(
        find.text(
          LibellesGroupe.insecable(t.cartesEleve.demainA(heure: _hhmm(demain))),
        ),
        findsOneWidget,
      );
      // Aucune explication technique : le statut de la base ne remonte pas a
      // l'ecran, sous aucune forme.
      expect(find.textContaining(StatutSeance.annulee.valeurSql), findsNothing);
      // Et le cours annule ne se propose pas a rejoindre.
      expect(find.byType(ActionPrincipale), findsNothing);
    });

    // Relecture de #1214, point 2 : l'enseignant n'est pas venu, le cours est
    // reporte. L'enfant lisait un cours en direct, avec « Rejoindre ».
    testWidgets(
      'un cours que personne n a donne, reporte : ni « en direct » ni '
      '« Rejoindre », et le report se lit',
      (WidgetTester tester) async {
        final DateTime debut = _maintenant.subtract(
          const Duration(minutes: 40),
        );
        final DateTime nouvelle = _maintenant.add(const Duration(days: 2));
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(
              debut: debut,
              fin: debut.add(const Duration(minutes: 60)),
              statut: StatutSeance.enseignantAbsent,
            ),
            _cours(
              id: 's2',
              debut: nouvelle,
              fin: nouvelle.add(const Duration(minutes: 60)),
            ),
          ];
        await tester.pumpWidget(
          hote(
            _ecran(),
            surcharges: <Override>[
              ..._surcharges(planning: planning),
              _connecte('e1'),
              seancesReporteesFamilleProvider.overrideWith(
                (Ref _) async => <ReportFamille>[
                  ReportFamille(
                    id: 'r1',
                    classe: 'An-Nour',
                    debut: debut.toUtc(),
                    eleves: const <String>['e1'],
                    nouvelleDebut: nouvelle.toUtc(),
                    fixeeLe: _maintenant.toUtc(),
                    fixeePar: AuteurNouvelleDate.enseignant,
                  ),
                ],
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ActionPrincipale), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('famille-seance-reportee-r1')),
          findsOneWidget,
        );
        expect(find.text(t.h18.famille.titreFixee), findsOneWidget);
      },
    );

    // La seance annulee dit pourquoi, quand le serveur l'ecrit sur elle ;
    // l'enfant est tutoye, jamais un mot d'argent.
    for (final (InterfaceMode mode, String attendu) cas
        in <(InterfaceMode, String)>[
          (InterfaceMode.standard, t.etat.motifs.accesSuspenduFamille),
          (InterfaceMode.enfant, t.etat.motifs.accesSuspenduEnfant),
        ]) {
      testWidgets('ELV-2-BIS : le motif de l annulation (${cas.$1.name})', (
        WidgetTester tester,
      ) async {
        final DateTime debut = _maintenant.subtract(
          const Duration(minutes: 10),
        );
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(
              debut: debut,
              fin: debut.add(const Duration(minutes: 60)),
              statut: StatutSeance.annulee,
              motif: const MotifAnnulation(
                code: CodeMotifAnnulation.accesSuspendu,
              ),
            ),
          ];
        await tester.pumpWidget(
          hote(
            _ecran(),
            mode: cas.$1,
            surcharges: _surcharges(planning: planning),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.eleve.accueil.annulee), findsOneWidget);
        final Finder motif = find.byKey(
          const ValueKey<String>('accueil-eleve-motif'),
        );
        expect(motif, findsOneWidget);
        expect(
          find.descendant(of: motif, matching: find.text(cas.$2)),
          findsOneWidget,
        );
      });
    }

    testWidgets('hors ligne, le bloc Rejoindre reste present, jamais grise', (
      WidgetTester tester,
    ) async {
      final FauxServicePlanning planning = FauxServicePlanning()
        ..seancesRendues = <Seance>[
          _cours(
            debut: _maintenant.subtract(const Duration(minutes: 10)),
            fin: _maintenant.add(const Duration(minutes: 50)),
            statut: StatutSeance.enCours,
          ),
        ];

      await tester.pumpWidget(
        hote(
          _ecran(),
          surcharges: _surcharges(planning: planning, horsLigne: true),
        ),
      );
      await tester.pumpAndSettle();

      // L'ecran reste identique : le cours est toujours annonce.
      expect(find.text(t.eleve.accueil.coursEnDirect), findsOneWidget);
      // Seul le bloc Rejoindre change, et il ne disparait pas : une panne de
      // reseau n'est pas une limite de droit, et un bouton absent ferait croire
      // que le cours n'existe plus. Present, jamais grise ; l'appui n'entre
      // pas, il annonce l'attente au lecteur d'ecran.
      final List<String> annonces = ecouterAnnonces(tester);
      final ActionPrincipale bouton = tester.widget<ActionPrincipale>(
        find.byType(ActionPrincipale),
      );
      expect(bouton.onPress, isNotNull);
      await tester.tap(find.byType(ActionPrincipale));
      await tester.pumpAndSettle();
      expect(annonces, <String>[t.eleve.accueil.horsLigneDetail]);
      expect(find.text(t.eleve.accueil.coursEnDirect), findsOneWidget);
      expect(find.text(t.eleve.accueil.horsLigne), findsOneWidget);
      expect(find.text(t.eleve.accueil.horsLigneDetail), findsOneWidget);
      // Le bandeau seul dit « hors ligne », en mots et en icone ; la ligne
      // d'attente ne repose pas le wifi barre.
      expectHorsLigneUneFois();
    });
  });

  // L'appareil d'un eleve, 27/10/2026 : l'accueil s'ouvre a 16:15, la seance de
  // 16:00 n'est creee qu'a 16:19. Lue une seule fois, la liste ne la montrait
  // jamais : ni la carte de la classe, ni « Rejoindre ». Decision du directeur
  // du 29/10 : le temps reel d'abord, puis le retour dans l'application et une
  // relecture programmee par seance connue, jamais de minuterie fixe.
  group('ELV-02 : relectures de l accueil, sans minuterie fixe', () {
    testWidgets('seance creee apres l ouverture : elle apparait avec Rejoindre '
        'au retour dans l application', (WidgetTester tester) async {
      final _PlanningCompte planning = _PlanningCompte()
        ..seancesRendues = <Seance>[
          _cours(
            id: 's-semaine-prochaine',
            debut: _maintenant.add(const Duration(days: 7)),
            fin: _maintenant.add(const Duration(days: 7, hours: 1)),
          ),
        ];
      await tester.pumpWidget(
        hote(_ecran(), surcharges: _surcharges(planning: planning)),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.eleve.accueil.coursEnDirect), findsNothing);

      // La direction cree la seance du jour, deja commencee.
      planning.seancesRendues = <Seance>[
        _cours(
          id: 's-du-jour',
          debut: _maintenant.subtract(const Duration(minutes: 10)),
          fin: _maintenant.add(const Duration(minutes: 50)),
          statut: StatutSeance.enCours,
        ),
        ...planning.seancesRendues,
      ];
      // Sans signal ni retour, rien ne relit : aucune minuterie fixe.
      final int lues = planning.lectures;
      await tester.pump(const Duration(minutes: 30));
      expect(planning.lectures, lues);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text(t.eleve.accueil.coursEnDirect), findsOneWidget);
      final ActionPrincipale bouton = tester.widget<ActionPrincipale>(
        find.byType(ActionPrincipale),
      );
      expect(bouton.libelle, t.eleve.accueil.rejoindre);
      expect(bouton.onPress, isNotNull);
    });

    testWidgets('seance connue : une relecture a l ouverture de la salle '
        '(T-20), une a son debut, une a sa fin, pas d autre', (
      WidgetTester tester,
    ) async {
      DateTime maintenant = _maintenant;
      Future<void> avancer(Duration d) async {
        maintenant = maintenant.add(d);
        await tester.pump(d);
        await tester.pump();
      }

      final _PlanningCompte planning = _PlanningCompte()
        ..seancesRendues = <Seance>[
          _cours(
            debut: _maintenant.add(const Duration(minutes: 30)),
            fin: _maintenant.add(const Duration(minutes: 90)),
          ),
        ];
      await tester.pumpWidget(
        hote(
          AccueilElevePage(horloge: () => maintenant),
          surcharges: _surcharges(planning: planning),
        ),
      );
      await tester.pumpAndSettle();
      final int lues = planning.lectures;

      // La salle ouvre dans 10 minutes (T-20), plus un alea de 30 s au plus.
      await avancer(const Duration(minutes: 10) - const Duration(seconds: 1));
      expect(planning.lectures, lues);
      await avancer(AppDelais.aleaRelecture + const Duration(seconds: 2));
      expect(planning.lectures, lues + 1);

      // L'heure de debut, plus l'alea.
      await avancer(const Duration(minutes: 20));
      expect(planning.lectures, lues + 2);

      // La fin prevue, une heure plus tard, plus l'alea.
      await avancer(const Duration(minutes: 60));
      expect(planning.lectures, lues + 3);

      // Puis plus rien.
      await avancer(const Duration(hours: 2));
      expect(planning.lectures, lues + 3);
    });
  });

  group('ELV-02 : deux blocs, rien d autre', () {
    testWidgets('quel que soit l etat, l ecran ne rend que deux blocs', (
      WidgetTester tester,
    ) async {
      for (final FauxServicePlanning planning in <FauxServicePlanning>[
        FauxServicePlanning(),
        FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(
              debut: _maintenant.subtract(const Duration(minutes: 10)),
              fin: _maintenant.add(const Duration(minutes: 50)),
              statut: StatutSeance.enCours,
            ),
          ],
        FauxServicePlanning()
          ..seancesRendues = <Seance>[
            _cours(
              debut: _maintenant.add(const Duration(days: 2)),
              fin: _maintenant.add(const Duration(days: 2, minutes: 60)),
            ),
          ],
      ]) {
        await tester.pumpWidget(
          hote(_ecran(), surcharges: _surcharges(planning: planning)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BentoTile), findsNWidgets(2));
      }
    });

    testWidgets('le second bloc : toucher le Coran l ouvre', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.eleve,
          routes: <RouteBase>[
            GoRoute(
              path: Routes.eleve,
              builder: (BuildContext _, GoRouterState _) => _ecran(),
            ),
            GoRoute(
              path: Routes.eleveCoran,
              builder: (BuildContext _, GoRouterState _) =>
                  const Text('ELV-04'),
            ),
          ],
          surcharges: _surcharges(planning: FauxServicePlanning()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.eleve.accueil.coran), findsOneWidget);
      await tester.tap(find.text(t.eleve.accueil.coran));
      await tester.pumpAndSettle();

      expect(find.text('ELV-04'), findsOneWidget);
    });
  });

  group(
    'ELV-02 : les interruptions de priere sont annoncees avant le cours',
    () {
      testWidgets('en mode standard, chaque interruption se lit en clair', (
        WidgetTester tester,
      ) async {
        final ({Seance seance, InterruptionPriere interruption}) cas =
            _seanceAvecPriere();
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[cas.seance];
        final FauxServicePriere priere = FauxServicePriere()
          ..pauses[cas.seance.id] = _pauseDuCas(cas);

        await tester.pumpWidget(
          hote(
            _ecran(),
            surcharges: _surcharges(planning: planning, priere: priere),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.eleve.accueil.pausePriere), findsOneWidget);
        expect(
          find.text(
            t.eleve.accueil.pausePriereDetail(
              heure: _hhmm(cas.interruption.debut),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets('en mode enfant, le libelle parle remplace le detail', (
        WidgetTester tester,
      ) async {
        final ({Seance seance, InterruptionPriere interruption}) cas =
            _seanceAvecPriere();
        final FauxServicePlanning planning = FauxServicePlanning()
          ..seancesRendues = <Seance>[cas.seance];
        final FauxServicePriere priere = FauxServicePriere()
          ..pauses[cas.seance.id] = _pauseDuCas(cas);

        await tester.pumpWidget(
          hote(
            _ecran(),
            surcharges: _surcharges(planning: planning, priere: priere),
            mode: InterfaceMode.enfant,
          ),
        );
        await tester.pumpAndSettle();

        // Le pictogramme et le libelle parle restent, l'heure et le nom de la
        // priere disparaissent : a six ans, on ne lit ni l'un ni l'autre.
        expect(find.text(t.eleve.accueil.pausePriere), findsOneWidget);
        expect(
          find.text(
            t.eleve.accueil.pausePriereDetail(
              heure: _hhmm(cas.interruption.debut),
            ),
          ),
          findsNothing,
        );
      });

      testWidgets(
        'sans pause placee par le serveur, aucune interruption n est annoncee',
        (WidgetTester tester) async {
          final ({Seance seance, InterruptionPriere interruption}) cas =
              _seanceAvecPriere();
          final FauxServicePlanning planning = FauxServicePlanning()
            ..seancesRendues = <Seance>[cas.seance];

          await tester.pumpWidget(
            // Le meme cours, sans pause placee par le serveur : mieux vaut
            // n'annoncer aucune interruption qu'une fausse.
            hote(_ecran(), surcharges: _surcharges(planning: planning)),
          );
          await tester.pumpAndSettle();

          expect(find.text(t.eleve.accueil.pausePriere), findsNothing);
        },
      );
    },
  );

  group('ELV-02 : l etat se decide sans monter d ecran', () {
    final Seance enCours = _cours(
      debut: _maintenant.subtract(const Duration(minutes: 10)),
      fin: _maintenant.add(const Duration(minutes: 50)),
      statut: StatutSeance.enCours,
    );

    test('le hors ligne ne change que le cours en direct', () {
      expect(
        etatAccueilEleve(
          prochain: enCours,
          annulee: null,
          maintenant: _maintenant,
          horsLigne: false,
        ),
        EtatAccueilEleve.coursEnDirect,
      );
      expect(
        etatAccueilEleve(
          prochain: enCours,
          annulee: null,
          maintenant: _maintenant,
          horsLigne: true,
        ),
        EtatAccueilEleve.horsLigne,
      );
    });

    test('le seuil d imminence est de cinq minutes, bornes comprises', () {
      Seance dans(Duration attente) {
        final DateTime debut = _maintenant.add(attente);
        return _cours(debut: debut, fin: debut.add(const Duration(hours: 1)));
      }

      expect(
        etatAccueilEleve(
          prochain: dans(seuilImminence),
          annulee: null,
          maintenant: _maintenant,
          horsLigne: false,
        ),
        EtatAccueilEleve.coursImminent,
      );
      expect(
        etatAccueilEleve(
          prochain: dans(seuilImminence + const Duration(minutes: 1)),
          annulee: null,
          maintenant: _maintenant,
          horsLigne: false,
        ),
        EtatAccueilEleve.coursPlusTard,
      );
    });

    test('une annulation ne passe devant que si elle vient avant', () {
      final Seance annuleeTot = _cours(
        id: 's0',
        debut: _maintenant.subtract(const Duration(minutes: 5)),
        fin: _maintenant.add(const Duration(minutes: 55)),
        statut: StatutSeance.annulee,
      );
      final Seance plusTard = _cours(
        id: 's2',
        debut: _maintenant.add(const Duration(hours: 3)),
        fin: _maintenant.add(const Duration(hours: 4)),
      );

      expect(
        etatAccueilEleve(
          prochain: plusTard,
          annulee: annuleeTot,
          maintenant: _maintenant,
          horsLigne: false,
        ),
        EtatAccueilEleve.seanceAnnulee,
      );
      // L'inverse : un cours qui vient avant l'annulation garde le bloc.
      expect(
        etatAccueilEleve(
          prochain: _cours(
            id: 's3',
            debut: _maintenant.add(const Duration(minutes: 30)),
            fin: _maintenant.add(const Duration(minutes: 90)),
          ),
          annulee: _cours(
            id: 's4',
            debut: _maintenant.add(const Duration(hours: 5)),
            fin: _maintenant.add(const Duration(hours: 6)),
            statut: StatutSeance.annulee,
          ),
          maintenant: _maintenant,
          horsLigne: false,
        ),
        EtatAccueilEleve.coursPlusTard,
      );
    });

    test('le compte de jours ne depend pas du fuseau de la machine', () {
      // Les deux nuits de changement d'heure europeen de 2026. Un `inDays` pose
      // sur deux minuits **locaux** rendrait zero pour la nuit de mars, qui ne
      // dure que vingt-trois heures, et « demain » designerait apres-demain.
      //
      // Ce test ne le demontrerait pas a lui seul : ce poste est a UTC+3 sans
      // heure d'ete, et la CI tourne en UTC, donc les deux nuits y durent
      // vingt-quatre heures. C'est justement pourquoi la fonction repose ses
      // dates en UTC : le resultat cesse de dependre de la machine qui mesure,
      // et ce test vaut alors partout au lieu de valoir ici.
      expect(
        LibellesGroupe.joursCivils(
          DateTime(2026, 3, 28, 23),
          DateTime(2026, 3, 29, 1),
        ),
        1,
      );
      expect(
        LibellesGroupe.joursCivils(
          DateTime(2026, 10, 24, 23),
          DateTime(2026, 10, 25, 1),
        ),
        1,
      );
      expect(
        LibellesGroupe.joursCivils(
          _maintenant,
          _maintenant.add(const Duration(days: 3)),
        ),
        3,
      );
      // Le meme jour, a n'importe quelle heure, ne compte aucun jour.
      expect(
        LibellesGroupe.joursCivils(
          DateTime(2026, 9, 8, 1),
          DateTime(2026, 9, 8, 23),
        ),
        0,
      );
    });
  });

  group('DASH-ELV-ERR : une lecture en echec n est pas « aucun cours »', () {
    testWidgets('l echec le dit, propose de relire, et garde le Coran', (
      WidgetTester tester,
    ) async {
      int lectures = 0;
      await tester.pumpWidget(
        hote(
          _ecran(),
          surcharges: <Override>[
            ..._surcharges(planning: FauxServicePlanning()),
            seancesProvider.overrideWith((_) async {
              lectures++;
              if (lectures == 1) {
                throw StateError('reseau');
              }
              return const <Seance>[];
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Jamais « Pas de cours aujourd'hui » sur une lecture ratee.
      expect(find.text(t.eleve.accueil.aucunCours), findsNothing);
      expect(find.text(t.eleve.accueil.erreurCours), findsOneWidget);
      expect(find.text(t.eleve.accueil.coran), findsOneWidget);

      // Relire : la seconde lecture aboutit, le vrai etat revient.
      await tester.tap(
        find.text(EtatSysteme.libelleActionPar(NatureEtat.echecServeur)),
      );
      await tester.pumpAndSettle();

      expect(lectures, 2);
      expect(find.text(t.eleve.accueil.erreurCours), findsNothing);
      expect(find.text(t.eleve.accueil.aucunCours), findsOneWidget);
    });

    // L'erreur doit se dire tout de suite, une seule lecture, et rester
    // affichee pendant la relecture.
    testWidgets(
      'une panne reseau (Exception) se dit sans attente, et la relecture '
      'garde le message et le Coran',
      (WidgetTester tester) async {
        int lectures = 0;
        final Completer<List<Seance>> seconde = Completer<List<Seance>>();
        await tester.pumpWidget(
          hote(
            _ecran(),
            surcharges: <Override>[
              ..._surcharges(planning: FauxServicePlanning()),
              seancesProvider.overrideWith((_) {
                lectures++;
                if (lectures == 1) {
                  return Future<List<Seance>>.error(Exception('reseau'));
                }
                return seconde.future;
              }),
            ],
          ),
        );
        // Quelques images, jamais `pumpAndSettle` : il avancerait l'horloge
        // jusqu'au bout des retentatives et masquerait l'attente.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(lectures, 1);
        expect(find.byType(Skeleton), findsNothing);
        expect(find.text(t.eleve.accueil.erreurCours), findsOneWidget);
        expect(find.text(t.eleve.accueil.coran), findsOneWidget);
        expect(find.text(t.eleve.accueil.aucunCours), findsNothing);
        expect(
          tester
              .widget<EtatSysteme>(
                find.byKey(const ValueKey<String>('accueil-eleve-erreur')),
              )
              .nature,
          NatureEtat.echecServeur,
        );

        // Aucune retentative cachee derriere le bouton.
        await tester.pump(const Duration(seconds: 60));
        expect(lectures, 1);

        await tester.tap(
          find.text(EtatSysteme.libelleActionPar(NatureEtat.echecServeur)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Pendant la relecture : ni squelette, ni « aucun cours » ; le
        // message, le Coran et le bouton qui travaille restent.
        expect(lectures, 2);
        expect(find.byType(Skeleton), findsNothing);
        expect(find.text(t.eleve.accueil.erreurCours), findsOneWidget);
        expect(find.text(t.eleve.accueil.coran), findsOneWidget);
        expect(
          tester
              .widget<EtatSysteme>(
                find.byKey(const ValueKey<String>('accueil-eleve-erreur')),
              )
              .actionEnCours,
          isTrue,
        );

        seconde.complete(const <Seance>[]);
        await tester.pumpAndSettle();
        expect(find.text(t.eleve.accueil.erreurCours), findsNothing);
        expect(find.text(t.eleve.accueil.aucunCours), findsOneWidget);
      },
    );

    testWidgets('hors ligne, l echec porte la nature hors ligne', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hote(
          _ecran(),
          surcharges: <Override>[
            ..._surcharges(planning: FauxServicePlanning(), horsLigne: true),
            seancesProvider.overrideWith(
              (_) => Future<List<Seance>>.error(Exception('reseau')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final EtatSysteme bloc = tester.widget<EtatSysteme>(
        find.byKey(const ValueKey<String>('accueil-eleve-erreur')),
      );
      expect(bloc.nature, NatureEtat.horsLigne);
      expect(find.text(t.eleve.accueil.erreurCours), findsOneWidget);
      // Au tutoiement, comme tout l'accueil eleve : jamais le titre commun
      // « Vous etes hors ligne ».
      expect(
        find.text(t.eleve.accueil.erreurCoursHorsLigneTitre),
        findsOneWidget,
      );
      expect(
        find.text(EtatSysteme.textesPar(NatureEtat.horsLigne).titre),
        findsNothing,
      );
      expect(find.text(t.eleve.accueil.coran), findsOneWidget);
      // EA-HL-DOUBLE-1d : le bandeau seul porte le « wifi barre » ; le bloc
      // d'echec, pose dessous, prend le sablier.
      expectHorsLigneUneFois();
      expect(bloc.icone, AppIcons.attente);
    });

    // Le choix fige ici : l'eleve voit encore son etat precedent, jamais un
    // message qui le remplacerait.
    testWidgets('un echec apres une premiere lecture garde l etat deja lu', (
      WidgetTester tester,
    ) async {
      int lectures = 0;
      await tester.pumpWidget(
        hote(
          _ecran(),
          surcharges: <Override>[
            ..._surcharges(planning: FauxServicePlanning()),
            seancesProvider.overrideWith((_) async {
              lectures++;
              if (lectures == 1) {
                return const <Seance>[];
              }
              throw Exception('reseau');
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.eleve.accueil.aucunCours), findsOneWidget);

      ProviderScope.containerOf(tester.element(find.byType(AccueilElevePage)))
          .invalidate(seancesProvider);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(lectures, 2);
      expect(find.text(t.eleve.accueil.erreurCours), findsNothing);
      expect(find.text(t.eleve.accueil.aucunCours), findsOneWidget);
      expect(find.text(t.eleve.accueil.coran), findsOneWidget);
    });
  });
  // Le second bloc est la Bibliotheque (directeur, 02/01/2027) : le Coran
  // d'abord, puis les documents de l'eleve, autant qu'il en tient sur une
  // rangee, et « Voir tout ». Le Coran n'attend pas la lecture du catalogue.
  //
  // Ce groupe charge les vraies polices : il reste le DERNIER du fichier, pour
  // ne pas changer les mesures des groupes qui le precedent.
  group('ELV-02 : la Bibliotheque de l accueil', () {
    setUpAll(chargerPolicesDuDepot);

    final List<LibraryResource> livres = <LibraryResource>[
      ressource(id: 'site', titre: 'Un site', type: TypeRessource.lienExterne),
      for (final (int i, String titre) in const <String>[
        "Juz 'Amma en grands mots",
        'Apprendre à lire',
        'Les ablutions',
        'La prière',
        'Les invocations quotidiennes',
      ].indexed)
        ressource(
          id: 'c1a55e00-0000-4000-8000-00000000000${i + 1}',
          titre: titre,
          ordre: i + 1,
        ),
    ];

    Future<void> monter(
      WidgetTester tester, {
      double largeur = 390,
      double echelle = 1,
      TextDirection sens = TextDirection.ltr,
      InterfaceMode mode = InterfaceMode.standard,
      List<Override> surchargesEnPlus = const <Override>[],
      Future<List<DocumentPlanche>> Function()? documents,
    }) async {
      tester.view.physicalSize = Size(largeur, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget adresse(BuildContext _, GoRouterState s) => Text('${s.uri}');
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.eleve,
          mode: mode,
          routes: <RouteBase>[
            GoRoute(
              path: Routes.eleve,
              builder: (BuildContext contexte, GoRouterState _) => MediaQuery(
                data: MediaQuery.of(contexte)
                    .copyWith(textScaler: TextScaler.linear(echelle)),
                child: Directionality(textDirection: sens, child: _ecran()),
              ),
            ),
            GoRoute(path: Routes.eleveCoran, builder: adresse),
            GoRoute(path: Routes.eleveApprendre, builder: adresse),
            GoRoute(path: '${Routes.tcBibliotheque}/:id', builder: adresse),
          ],
          surcharges: <Override>[
            ..._surcharges(
              planning: FauxServicePlanning(),
              livres: livres,
              documents: documents,
            ),
            ...surchargesEnPlus,
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Finder carte() => find.ancestor(
      of: find.text(t.tc.bibliotheque.titre),
      matching: find.byType(BentoTile),
    );
    Finder dans(Finder f) => find.descendant(of: carte(), matching: f);
    Finder document(String id) => dans(find.byKey(ClesDocuments.document(id)));
    String idLivre(int n) => 'c1a55e00-0000-4000-8000-00000000000$n';
    Finder audio() => dans(
      find.descendant(
        of: find.byType(AudioLabel),
        matching: find.byType(Pressable),
      ),
    );

    for (final (InterfaceMode mode, double largeur, int attendues)
        in const <(InterfaceMode, double, int)>[
          (InterfaceMode.standard, 320, 2),
          (InterfaceMode.standard, 390, 3),
          (InterfaceMode.enfant, 390, 2),
          (InterfaceMode.standard, 1440, 5),
        ]) {
      testWidgets('${mode.name}, ${largeur.toInt()} : $attendues couvertures '
          'sur une rangee, le Coran en premier', (WidgetTester tester) async {
        await monter(tester, mode: mode, largeur: largeur);
        final List<Rect> places = <Rect>[
          tester.getRect(document(idDocumentCoran)),
          for (int n = 1; n < attendues; n++)
            tester.getRect(document(idLivre(n))),
        ];
        expect(document(idLivre(attendues)), findsNothing);
        for (int i = 1; i < places.length; i++) {
          expect(places[i].left, greaterThan(places[i - 1].right));
          expect(places[i].top, places.first.top);
        }
        // Un lien quitte l'application : il reste dans la Bibliotheque.
        expect(document('site'), findsNothing);
        // La couverture du 23/12, pour tous, le Coran compris.
        expect(dans(find.byType(ImageLivre)), findsNWidgets(attendues));
      });
    }

    for (final (String quoi, Finder Function() ou, String adresse)
        in <(String, Finder Function(), String)>[
          ('le Coran', () => document(idDocumentCoran), Routes.eleveCoran),
          (
            'un livre, et son retour ramene a l accueil',
            () => document(idLivre(2)),
            cheminFicheDocument(idLivre(2), retour: Routes.eleve),
          ),
          (
            '« Voir tout »',
            () => dans(find.text(LibellesGroupe.bibliothequeVoirTout)),
            Routes.eleveApprendre,
          ),
        ]) {
      testWidgets('toucher $quoi', (WidgetTester tester) async {
        await monter(tester);
        await tester.tapAt(tester.getTopLeft(ou()) + const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text(adresse), findsOneWidget);
      });
    }

    testWidgets('le catalogue se lit encore : le Coran est deja la', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        documents: () => Completer<List<DocumentPlanche>>().future,
      );
      expect(document(idDocumentCoran), findsOneWidget);
      expect(dans(find.byType(Skeleton)), findsNWidgets(2));
      // La forme d'une couverture, pas une colonne.
      final Size forme = tester.getSize(dans(find.byType(Skeleton)).first);
      expect(
        forme.width / forme.height,
        moreOrLessEquals(CouvertureSupport.rapport, epsilon: 0.01),
      );
    });

    testWidgets('le catalogue ne vient pas : le Coran reste, la phrase le dit, '
        'et se relit', (WidgetTester tester) async {
      int lectures = 0;
      await monter(
        tester,
        documents: () async {
          lectures++;
          if (lectures == 1) throw Exception('reseau');
          return documentsDepuisCatalogue(livres, avecCoran: true);
        },
      );
      expect(document(idDocumentCoran), findsOneWidget);
      final Finder phrase = find.text(t.tc.bibliotheque.indisponible.message);
      expect(phrase, findsOneWidget);
      await tester.tap(dans(find.text(t.commun.reessayer)));
      await tester.pumpAndSettle();
      expect(phrase, findsNothing);
      expect(document(idLivre(1)), findsOneWidget);
    });

    for (final (InterfaceMode mode, double cible)
        in const <(InterfaceMode, double)>[
          (InterfaceMode.standard, 48),
          (InterfaceMode.enfant, 72),
        ]) {
      testWidgets('${mode.name} : le haut-parleur du Coran, a part de la '
          'couverture', (WidgetTester tester) async {
        final SemanticsHandle poignee = tester.ensureSemantics();
        await monter(tester, mode: mode);
        final Size a = tester.getSize(audio());
        expect(a.width, greaterThanOrEqualTo(cible));
        expect(a.height, greaterThanOrEqualTo(cible));
        expect(
          find.ancestor(of: audio(), matching: find.byType(Pressable)),
          findsNothing,
          reason: 'un bouton dans un bouton',
        );
        expect(
          tester.getSemantics(audio()).label,
          t.eleve.accueil.coranEcouter,
        );
        await tester.tap(audio());
        await tester.pump();
        expect(carte(), findsOneWidget, reason: 'on reste sur l accueil');
        poignee.dispose();
      });
    }

    for (final (InterfaceMode, double, double, TextDirection) cas
        in <(InterfaceMode, double, double, TextDirection)>[
          (InterfaceMode.standard, 320, 2, TextDirection.ltr),
          (InterfaceMode.standard, 320, 2, TextDirection.rtl),
          (InterfaceMode.standard, 1440, 1, TextDirection.ltr),
          (InterfaceMode.standard, 1440, 1, TextDirection.rtl),
          (InterfaceMode.enfant, 320, 2, TextDirection.ltr),
          (InterfaceMode.enfant, 320, 2, TextDirection.rtl),
          (InterfaceMode.enfant, 1440, 1, TextDirection.ltr),
          (InterfaceMode.enfant, 1440, 1, TextDirection.rtl),
        ]) {
      testWidgets(
        '${cas.$1.name}, ${cas.$2.toInt()} px, texte x${cas.$3.toInt()}, '
        '${cas.$4.name} : aucun debordement, aucun mot coupe sur la page',
        (WidgetTester tester) async {
          await monter(
            tester,
            mode: cas.$1,
            largeur: cas.$2,
            echelle: cas.$3,
            sens: cas.$4,
          );
          expect(tester.takeException(), isNull);
          expect(find.text(t.eleve.accueil.aucunCours), findsOneWidget);
          verifierEcranSansMotCoupe(tester);
          verifierAucunMotCoupe(tester, carte());
        },
      );
    }

    // A 320 px et texte x2, dans les deux sens, aucun mot ne se coupe.
    for (final TextDirection sens in TextDirection.values) {
      testWidgets(
        'echec de lecture, 320 px, texte x2, ${sens.name} : aucun mot coupe',
        (WidgetTester tester) async {
          await monter(
            tester,
            largeur: 320,
            echelle: 2,
            sens: sens,
            surchargesEnPlus: <Override>[
              seancesProvider.overrideWith(
                (_) => Future<List<Seance>>.error(Exception('reseau')),
              ),
            ],
          );
          expect(tester.takeException(), isNull);
          expect(find.text(t.eleve.accueil.erreurCours), findsOneWidget);
          verifierEcranSansMotCoupe(tester);
        },
      );
    }
  });

  group('Mes classes 30/10 : Rejoindre a T-20 pile, sans recharger', () {
    test('salleOuverteAvantDebut : de T-20 inclus jusqu au debut exclu, '
        'meme la veille d un cours de 00:10', () {
      final Seance s = _cours(
        debut: DateTime(2026, 9, 9, 0, 10),
        fin: DateTime(2026, 9, 9, 1),
      );
      expect(salleOuverteAvantDebut(s, DateTime(2026, 9, 8, 23, 49)), isFalse);
      expect(salleOuverteAvantDebut(s, DateTime(2026, 9, 8, 23, 50)), isTrue);
      expect(salleOuverteAvantDebut(s, DateTime(2026, 9, 9, 0, 10)), isFalse);
      expect(
        etatAccueilEleve(
          prochain: s,
          annulee: null,
          maintenant: DateTime(2026, 9, 8, 23, 55),
          horsLigne: false,
        ),
        isNot(EtatAccueilEleve.aucunCoursAujourdhui),
      );
    });

    testWidgets('pas de bouton a T-21, le bouton a T-20 pile (40 s apres '
        'l affichage), « En direct » a T0', (WidgetTester tester) async {
      // Monte a T-20 moins 40 s : un battement d'une minute pose a
      // l'affichage ne verrait T-20 que 20 s trop tard.
      final DateTime debut = _maintenant.add(const Duration(minutes: 21));
      DateTime maintenant = _maintenant.add(const Duration(seconds: 20));
      Future<void> avancer(Duration d) async {
        maintenant = maintenant.add(d);
        await tester.pump(d);
        await tester.pump();
      }

      final FauxServicePlanning planning = FauxServicePlanning()
        ..seancesRendues = <Seance>[
          _cours(debut: debut, fin: debut.add(const Duration(minutes: 45))),
        ];
      await tester.pumpWidget(
        hote(
          AccueilElevePage(horloge: () => maintenant),
          surcharges: _surcharges(planning: planning),
        ),
      );
      await tester.pump();
      await tester.pump();
      final Finder rejoindre = find.text(t.eleve.accueil.rejoindre);
      expect(rejoindre, findsNothing, reason: 'T-20 moins 40 s');

      await avancer(const Duration(seconds: 39));
      expect(rejoindre, findsNothing, reason: 'T-20 moins 1 s');

      await avancer(const Duration(seconds: 1));
      expect(rejoindre, findsOneWidget, reason: 'T-20 pile');
      expect(find.text(t.eleve.accueil.coursEnDirect), findsNothing);

      await avancer(const Duration(minutes: 20));
      expect(rejoindre, findsOneWidget, reason: 'T0');
      expect(find.text(t.eleve.accueil.coursEnDirect), findsOneWidget);
    });
  });
}
