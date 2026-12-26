// Les listes lues page par page, sur le vrai routeur (directeur, 25/12/2026 :
// « elle ne se finit jamais […] parce que tu n'ajoutes pas la pagination »).
// Donnees inventees.
//
//   CAPTURE_DIR=... flutter test --no-pub \
//     test/capture/listes_par_pages_capture_test.dart
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/admin/service_evaluations.dart';
import 'package:rewayah_academy/core/admin/service_qualite.dart';
import 'package:rewayah_academy/core/capacites/port_avis.dart';
import 'package:rewayah_academy/core/capacites/port_courriels.dart';
import 'package:rewayah_academy/core/capacites/port_langues_communication.dart';
import 'package:rewayah_academy/core/capacites/port_mes_donnees.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_retraits_comptes.dart';
import 'package:rewayah_academy/core/capacites/port_suppressions_admin.dart';
import 'package:rewayah_academy/core/communications/modeles_communication.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/suivi/port_messages_academie.dart';
import 'package:rewayah_academy/core/tc_observation/port_historique_observations.dart';
import 'package:rewayah_academy/core/tc_parcours/student_concern.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/admin_avis/avis_page.dart';
import 'package:rewayah_academy/features/admin_courriels/courriels_page.dart';
import 'package:rewayah_academy/features/admin_suppressions/retraits_section.dart';
import 'package:rewayah_academy/features/admin_suppressions/suppressions_page.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';
import 'package:rewayah_academy/features/compte/donnees_compte.dart';
import 'package:rewayah_academy/features/compte/mes_donnees_page.dart';
import 'package:rewayah_academy/features/controleur/compte_rendu_controle.dart';
import 'package:rewayah_academy/features/controleur/echanges_controleur.dart';
import 'package:rewayah_academy/features/controleur/historique_controleur.dart';
import 'package:rewayah_academy/features/demo/capacites/courriels_demonstration.dart';
import 'package:rewayah_academy/features/demo/capacites/langues_communication_demonstration.dart';
import 'package:rewayah_academy/features/foyer/fiche/mouvements_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/donnees_historique.dart';

import '../features/com_annonces/faux_annonces.dart';
import '../fixtures/tuteur/faux_observation.dart';
import '../router/support_routeur.dart' show sessionActive, surchargesRouteur;
import '../support/demo/mode_demonstration.dart';
import '../support/harnais.dart'
    show FausseSourceSession, FauxServiceEnseignant, coucheAvisDeTest;
import '../support/listes_par_pages.dart';
import '../support/selecteur_section.dart';
import 'outil_capture.dart';

Future<void> _direction(
  WidgetTester tester, {
  required String route,
  required Size taille,
  AppLocale langue = AppLocale.fr,
  List<Override> plus = const <Override>[],
}) => _monter(
  tester,
  surchargesDemoAdmin(environnement: 'staging'),
  route: route,
  taille: taille,
  langue: langue,
  plus: plus,
);

Future<void> _monter(
  WidgetTester tester,
  List<Override> role, {
  required String route,
  required Size taille,
  AppLocale langue = AppLocale.fr,
  List<Override> plus = const <Override>[],
  bool avis = false,
}) async {
  masquerRubanDebug();
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  fixerVueCapture(tester, taille, 2);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[...role, ...plus],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                // Les resultats d'un geste, en haut de l'ecran.
                builder: avis ? coucheAvisDeTest : null,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(route);
  await stabiliser(tester);
  await tester.pump(const Duration(milliseconds: 600));
  expect(tester.takeException(), isNull);
}

Future<void> _png(WidgetTester tester, String nom) async =>
    debugPrint('PNG ${await capturer(tester, nom)}');

const List<String> _enseignants = <String>[
  'Idriss', 'Amina', 'Youssef', 'Khadija', 'Bilal', 'Salma', 'Omar', //
];
const List<String> _enseignantsArabes = <String>[
  'إدريس', 'أمينة', 'يوسف', 'خديجة', 'بلال', 'سلمى', 'عمر', //
];

/// Une demande de suppression enregistree par l'academie, dont la reponse
/// n'arrive jamais jusqu'a l'appareil.
class _DemandeSansReponse implements PortMesDonnees {
  bool reponses = true;
  DemandeSuppression? _demande;

  @override
  Future<SituationSuppression> situation() async {
    if (!reponses) throw Exception('coupure');
    return SituationSuppression(
      delaiJours: 14,
      montantsDus: const <Montant>[],
      seancesAVenir: 0,
      demande: _demande,
    );
  }

  @override
  Future<DemandeSuppression> demander({String? motif}) async {
    final DateTime le = DateTime(2026, 12, 26, 10);
    _demande = DemandeSuppression(
      id: 'd1',
      delaiJours: 14,
      demandeeLe: le,
      echeanceLe: le.add(const Duration(days: 14)),
    );
    throw Exception('coupure');
  }

  @override
  Future<void> annuler() => throw UnimplementedError();

  @override
  Future<CopieDonnees> exporter() => throw UnimplementedError();
}

/// 44 seances sans point, un blocage, une evaluation en retard.
List<AnomalieQualite> _anomalies({bool arabe = false}) => <AnomalieQualite>[
  for (int i = 0; i < 44; i++)
    AnomalieQualite(
      type: TypeAnomalieQualite.rapportManquant,
      refId: 'r$i',
      studentId: null,
      studentPrenom: null,
      studentNom: null,
      teacherId: 't${i % 7}',
      teacherPrenom: (arabe ? _enseignantsArabes : _enseignants)[i % 7],
      teacherNom: null,
      depuis: DateTime.now().subtract(Duration(days: 1 + i ~/ 3, hours: 2)),
      controleStatut: StatutControleQualite.ouvert,
      controleNote: null,
    ),
  for (final (TypeAnomalieQualite type, String id, String fr, String ar, int j)
      in <(TypeAnomalieQualite, String, String, String, int)>[
        (TypeAnomalieQualite.blocageSansSuivi, 'b', 'Yasmine', 'ياسمين', 9),
        (TypeAnomalieQualite.evaluationEnRetard, 'e', 'Ilyes', 'إلياس', 4),
      ])
    AnomalieQualite(
      type: type,
      refId: id,
      studentId: 's-$id',
      studentPrenom: arabe ? ar : fr,
      studentNom: null,
      teacherId: null,
      teacherPrenom: null,
      teacherNom: null,
      depuis: DateTime.now().subtract(Duration(days: j, hours: 2)),
      controleStatut: StatutControleQualite.ouvert,
      controleNote: null,
    ),
];

Override _qualite({bool arabe = false}) => pageQualiteProvider.overrideWith(
  (Ref _, ({VueQualite vue, String? curseur}) cle) =>
      FauxServiceQualite(_anomalies(arabe: arabe))
          .page(cle.vue, curseur: cle.curseur),
);

/// 47 seances observees par le parent, une tous les trois jours ; les plus
/// anciennes dans une classe fermee.
FauxHistoriqueObservations _observations({bool arabe = false}) =>
    FauxHistoriqueObservations(
      lignes: <Map<String, dynamic>>[
        for (int i = 0; i < 47; i++)
          for (int rang = 1; rang <= (i % 3 == 1 ? 2 : 1); rang++)
            if (DateTime.now().subtract(
                  Duration(days: 1 + i * 3, minutes: 90 - rang * 20),
                )
                case final DateTime entree)
              ligneVisite(
                id: 'o$i-$rang',
                seanceId: 'o$i',
                groupeId: i < 16
                    ? DonneesDemo.classes[DonneesDemo.aichaId]!.groupeId
                    : 'fermee',
                enfantId: DonneesDemo.aichaId,
                entree: entree.toUtc().toIso8601String(),
                sortie: i == 3
                    ? null
                    : entree
                          .add(Duration(seconds: 70 + i))
                          .toUtc()
                          .toIso8601String(),
                duree: i == 3 ? null : 70 + i,
                rang: rang,
              ),
      ],
    )..classes = <String, String>{'fermee': arabe ? 'الفجر' : 'Al-Fajr'};

/// Huit annonces de la classe, la plus recente d'abord ; les deux premieres
/// pas encore lues.
FauxAnnonces _annonces({required bool arabe}) {
  final String classe = DonneesDemo.classes[DonneesDemo.aichaId]!.groupeId;
  final List<(String, String)> textes = arabe
      ? const <(String, String)>[
          ('حصة يوم السبت', 'تبدأ حصة يوم السبت في الساعة 10:00 بدل 11:00.'),
          ('مراجعة سورة الملك', 'نراجع هذا الأسبوع سورة الملك من أولها.'),
          ('المصحف المستعمل', 'أحضروا المصحف نفسه في كل حصة.'),
          ('واجب الأسبوع', 'اقرأوا الصفحة 12 بصوت مسموع كل يوم.'),
        ]
      : const <(String, String)>[
          (
            'La séance de samedi',
            'La séance de samedi commence à 10 h au lieu de 11 h.',
          ),
          (
            'Révision de la sourate Al-Mulk',
            'Cette semaine, nous révisons la sourate Al-Mulk depuis son début.',
          ),
          ('Le même Coran à chaque séance', 'Gardez le même Coran en main.'),
          (
            'À préparer cette semaine',
            'Lisez la page 12 à voix haute, chaque jour.',
          ),
        ];
  return FauxAnnonces(
    parClasse: <String, List<AnnonceClasse>>{
      classe: <AnnonceClasse>[
        for (int i = 0; i < 8; i++)
          AnnonceClasse(
            id: 'an$i',
            titre: textes[i % 4].$1,
            texte: textes[i % 4].$2,
            publieeLe: DateTime.now()
                .subtract(Duration(days: 1 + i * 6, hours: 3))
                .toUtc(),
            classe: ObjetLie(
              type: TypeObjetLie.classe,
              id: classe,
              libelle: arabe ? 'فصل النور' : 'Classe An-Nour',
              destination: Routes.tuteurClasses,
            ),
            auteur: Participant(
              id: 'p',
              nomAffiche: arabe ? 'السيدة مريم' : 'Sayyida Maryam',
              fonction: arabe ? 'معلمة الفصل' : 'Enseignante de la classe',
            ),
            niveau: NiveauAttention.aLire,
            lue: i > 1,
          ),
      ],
    },
  );
}

/// Sept messages transmis par la direction sur l'enfant montre.
class _Messages implements PortMessagesAcademie {
  const _Messages({required this.arabe});

  final bool arabe;

  @override
  Future<PageCurseur<ResumeFamilleSignalement>> page({
    String? eleveId,
    String? curseur,
  }) async {
    final List<(CategorieSignalement, String)> textes = arabe
        ? const <(CategorieSignalement, String)>[
            (
              CategorieSignalement.pedagogique,
              'تقرأ عائشة بثقة أكبر. راجعوا معها الصفحة 14 قبل الحصة القادمة.',
            ),
            (
              CategorieSignalement.presence,
              'وصلت عائشة متأخرة في آخر حصتين. الدخول إلى الفصل يفتح قبل '
                  'الموعد بعشر دقائق.',
            ),
          ]
        : const <(CategorieSignalement, String)>[
            (
              CategorieSignalement.pedagogique,
              'Aïcha lit avec plus d\'assurance. Relisez avec elle la page 14 '
                  'avant la prochaine séance.',
            ),
            (
              CategorieSignalement.presence,
              'Aïcha est arrivée en retard aux deux dernières séances. La '
                  'salle ouvre dix minutes avant l\'heure.',
            ),
          ];
    return PageCurseur<ResumeFamilleSignalement>.enMemoire(
      <ResumeFamilleSignalement>[
        for (int i = 0; i < 7; i++)
          ResumeFamilleSignalement(
            concernId: 'm$i',
            categorie: textes[i % 2].$1,
            message: textes[i % 2].$2,
            transmisA: CibleTransmission.tuteurDuMineur,
            transmisLeUtc: DateTime.now()
                .subtract(Duration(days: 2 + i * 9))
                .toUtc(),
          ),
      ],
      curseur: curseur,
      taille: 3,
    );
  }
}

/// 156 e-mails ; un rappel non envoye, un message ecrit a la main.
List<CourrielSortant> _courriels() => <CourrielSortant>[
  for (int i = 0; i < 156; i++)
    CourrielSortant(
      id: 'c$i',
      categorie: i == 1 ? 'direction' : 'facturation',
      modele: i == 1 ? 'message_libre' : 'paiement_relance',
      sujet: i == 1 ? 'Votre classe commence lundi' : null,
      destinataire: '${_enseignants[i % 7].toLowerCase()}@exemple.com',
      origine: i == 1 ? OrigineCourriel.manuel : OrigineCourriel.auto,
      statut: i == 2 ? StatutCourriel.echec : StatutCourriel.envoye,
      tentatives: i == 2 ? 5 : 1,
      derniereErreur: i == 2 ? 'mailbox full' : null,
      creeLe: DateTime(2026, 12, 25 - i ~/ 9, 18 - i % 9, 12),
      envoyeLe: i == 2 ? null : DateTime(2026, 12, 25 - i ~/ 9, 18 - i % 9, 13),
      langue: i % 4 == 3 ? 'ar' : 'fr',
    ),
];

/// Trois classes : 38 seances sans point, 8 sans eleve (leur cahier).
List<LigneATerminer> _aTerminer({bool arabe = false}) {
  const List<String> latin = <String>['An-Nour', 'Al-Fajr', 'Al-Ikhlas'];
  const List<String> arabes = <String>['النور', 'الفجر', 'الإخلاص'];
  return <LigneATerminer>[
    for (int i = 0; i < 46; i++)
      LigneATerminer(
        seanceId: 's$i',
        debut: DateTime(2026, 9, 7 + (i ~/ 3) * 2, 16 + i % 3),
        point: i % 6 != 5,
        groupeId: 'g${i % 3}',
        classe: (arabe ? arabes : latin)[i % 3],
      ),
  ];
}

const List<String> _classes = <String>['An-Nour', 'Al-Fajr', 'Al-Ikhlas'];
const List<String> _classesArabes = <String>['النور', 'الفجر', 'الإخلاص'];

/// 45 controles, un tous les trois jours ; le premier reste a terminer.
List<RapportControle> _controles({required bool arabe}) => <RapportControle>[
  for (int i = 0; i < 45; i++)
    RapportControle(
      id: 'r$i',
      missionId: 'm$i',
      classe: (arabe ? _classesArabes : _classes)[i % 3],
      enseignant: (arabe ? _enseignantsArabes : _enseignants)[i % 7],
      debut: DateTime.now().subtract(Duration(days: 1 + i * 3, hours: i % 4)),
      dureeObservee: Duration(minutes: 12 + i % 9),
      statut: switch (i) {
        0 => StatutRapport.aTerminer,
        4 || 11 => StatutRapport.complementAjoute,
        _ => StatutRapport.envoye,
      },
      seanceId: 's$i',
      choix: ChoixCompteRendu.rienASignaler,
    ),
];

List<ResumeFilEchange> _fils({required bool arabe}) => <ResumeFilEchange>[
  for (int i = 0; i < 45; i++)
    ResumeFilEchange(
      id: 'f$i',
      missionId: 'm$i',
      classe: (arabe ? _classesArabes : _classes)[i % 3],
      debutMission: DateTime.now().subtract(Duration(days: 1 + i * 3)),
      etat: i < 2 ? EtatFilEchange.reponseRecue : EtatFilEchange.enAttente,
      dernierMessage: DateTime.now().subtract(Duration(days: i * 3, hours: 2)),
    ),
];

/// Treize mois : une recharge, la mensualite, une remise, chaque mois.
List<MouvementProfil> _mouvements() => <MouvementProfil>[
  for (int i = 0; i < 39; i++)
    MouvementProfil(
      id: 'm$i',
      date: DateTime(
        2026,
        12 - i ~/ 3,
        i % 3 == 0 ? 3 : 1,
        i % 3 == 0 ? 18 : 0,
      ),
      nature: switch (i % 3) {
        0 => NatureMouvement.recharge,
        1 => NatureMouvement.remise,
        _ => NatureMouvement.debitPeriode,
      },
      montant: Montant(switch (i % 3) {
        0 => 5225,
        1 => 275,
        _ => -5500,
      }, 'USD'),
      periode: i % 3 == 0 ? null : DateTime(2026, 12 - i ~/ 3),
    ),
];

List<PaiementFoyer> _paiements() => <PaiementFoyer>[
  for (int i = 0; i < 47; i++)
    PaiementFoyer(
      id: 'p$i',
      montantMineur: i.isEven ? 10450 : 5225,
      devise: 'USD',
      statutServeur: 'confirme',
      date: DateTime(2026, 12 - i, 3, 18, 5 + i % 50),
      justificatifDisponible: true,
    ),
];

List<SeanceReportee> _reportees({required bool arabe}) => <SeanceReportee>[
  for (int i = 0; i < 7; i++)
    SeanceReportee(
      id: 'r$i',
      seanceId: 's$i',
      classe: (arabe ? _classesArabes : _classes)[i % 3],
      debut: DateTime(2026, 12, 20 + i, 17).toUtc(),
      fin: DateTime(2026, 12, 20 + i, 18).toUtc(),
      fuseau: 'Europe/Paris',
      enseignant: (arabe ? _enseignantsArabes : _enseignants)[i],
      proposee: DateTime(2026, 12, 30, 17 + i % 3).toUtc(),
      echeance: DateTime(2026, 12, 27 + i % 2, 17).toUtc(),
    ),
];

List<DemandeSuppressionAdmin> _suppressions({required bool arabe}) =>
    <DemandeSuppressionAdmin>[
      for (int i = 0; i < 46; i++)
        DemandeSuppressionAdmin(
          id: 'd$i',
          statut: switch (i) {
            < 3 => StatutSuppression.enAttente,
            _ when i % 4 == 0 => StatutSuppression.annulee,
            _ => StatutSuppression.traitee,
          },
          matricule: 'RA-26-${4100 + i * 37}',
          prenom: i > 2 && i % 4 != 0
              ? ''
              : (arabe ? _enseignantsArabes : _enseignants)[i % 7],
          nom: '',
          role: AppRole.guardian,
          motif: i == 0
              ? (arabe ? 'سننتقل إلى مدينة أخرى.' : 'Nous déménageons.')
              : null,
          delaiJours: 14,
          demandeeLe: DateTime(2026, 12, 20 - i),
          echeanceLe: DateTime(2027, 1, 3 - i),
          annuleeLe: i > 2 && i % 4 == 0 ? DateTime(2026, 12, 22 - i) : null,
          traiteeLe: i > 2 && i % 4 != 0 ? DateTime(2026, 12, 24 - i) : null,
          delaiEcoule: i == 0,
          elevesDuFoyer: i < 3 ? 1 + i : 0,
        ),
    ];

const List<String> _textesAvis = <String>[
  'Ma fille attend son cours avec impatience. Au début, elle confondait '
      'plusieurs lettres ; aujourd\'hui, elle lit une page entière sans '
      's\'arrêter, et elle veut me la relire le soir. L\'enseignante est '
      'patiente et nous dit après chaque séance ce qu\'il faut revoir.',
  'Les cours sont réguliers et les enseignants sont patients.',
  'Je travaille tard et la classe du soir me convient. Je lis enfin sans '
      'chercher chaque lettre.',
  'Deux de mes enfants suivent les cours, chacun dans sa classe, à des heures '
      'qui vont à toute la famille.',
  'Le point envoyé après la séance est court et clair.',
];
const List<String> _textesAvisArabes = <String>[
  'تنتظر ابنتي درسها بشوق. كانت تخلط بين بعض الحروف في البداية، وهي اليوم '
      'تقرأ صفحة كاملة دون توقف وتحب أن تعيدها عليّ في المساء. المعلمة صبورة، '
      'وتخبرنا بعد كل حصة بما ينبغي أن نراجعه.',
  'الدروس منتظمة والمعلمون صبورون.',
  'أعمل إلى وقت متأخر، والفصل المسائي يناسبني. صرت أقرأ دون أن أتوقف عند كل '
      'حرف.',
  'اثنان من أبنائي يتابعان الدروس، كل واحد في فصله، في أوقات تناسب الأسرة.',
  'الملخص الذي يصلنا بعد الحصة قصير وواضح.',
];

/// 34 comptes supprimes, le plus recent d'abord, a restaurer pendant le delai.
List<RetraitCompte> _retraits({required bool arabe}) => <RetraitCompte>[
  for (int i = 0; i < 34; i++)
    RetraitCompte(
      retraitId: 'c$i',
      profilId: 'p$i',
      matricule: 'RA-26-${3100 + i * 53}',
      nom: (arabe ? _enseignantsArabes : _enseignants)[i % 7],
      role: i % 3 == 1 ? AppRole.guardian : AppRole.student,
      source: i % 4 == 0 ? SourceRetrait.tuteur : SourceRetrait.direction,
      motif: i == 0 ? null : (arabe ? 'حساب مكرر' : 'Compte en double'),
      retireLe: DateTime(2026, 12, 24 - i ~/ 2),
      anonymiserLe: DateTime(2027, 1, 23 - i ~/ 2),
      restaurable: i != 5,
    ),
];

List<AvisAdmin> _avis({required bool arabe}) => <AvisAdmin>[
  for (int i = 0; i < 47; i++)
    AvisAdmin(
      id: 'a$i',
      lienLibelle: arabe ? 'عائلات أكتوبر' : 'Familles octobre',
      nomAffiche: (arabe ? _enseignantsArabes : _enseignants)[i % 7],
      qualite: QualiteAvis.parent,
      pays: 'FR',
      depuis: DateTime(2026, 9),
      note: 4 + i % 2,
      texte: (arabe ? _textesAvisArabes : _textesAvis)[i % 5],
      accordPublicLe: DateTime(2026, 12, 20),
      statut: StatutAvis.enAttente,
      deposeLe: DateTime(2026, 12, 25 - i),
    ),
];

List<EvaluationAdmin> _evaluations({required bool arabe}) => <EvaluationAdmin>[
  for (int i = 0; i < 64; i++)
    EvaluationAdmin(
      id: 'e$i',
      studentId: 's$i',
      identifiant: 'RA-26-${4100 + i}',
      prenom: (arabe ? _enseignantsArabes : _enseignants)[i % 7],
      nom: null,
      niveauId: 'n',
      niveauNomHumain: arabe ? 'القراءة' : 'Lecture',
      type: i % 9 == 4
          ? TypeEvaluation.certification
          : TypeEvaluation.periodique,
      statut: i < 12 ? StatutEvaluation.planifiee : StatutEvaluation.realisee,
      datePrevue: DateTime(2027, 1, 12 - i),
      dateRealisee: i < 12 ? null : DateTime(2027, 1, 12 - i),
      resultat: i < 12 ? null : ResultatEvaluation.reussi,
      notes: null,
    ),
];

void main() {
  group('Listes par pages', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 2560), AppLocale.fr),
          ('390_ar', const Size(390, 2560), AppLocale.ar),
          ('1440_fr', const Size(1440, 1640), AppLocale.fr),
        ]) {
      testWidgets('qualite $nom', (WidgetTester tester) async {
        await _direction(
          tester,
          route: Routes.adminPedagogieQualite,
          taille: taille,
          langue: langue,
          plus: <Override>[_qualite(arabe: langue == AppLocale.ar)],
        );
        await _png(tester, 'qualite_$nom');
      });
    }

    testWidgets('qualite, la derniere page et une vue vide', (
      WidgetTester tester,
    ) async {
      await _direction(
        tester,
        route: Routes.adminPedagogieQualite,
        taille: const Size(1440, 1000),
        plus: <Override>[_qualite()],
      );
      for (int i = 0; i < 2; i++) {
        await tester.ensureVisible(pageSuivante);
        await tester.tap(pageSuivante);
        await stabiliser(tester);
      }
      await _png(tester, 'qualite_derniere_1440_fr');
      await tester.tap(find.text(t.admin.qualite.filtreTraitees).first);
      await stabiliser(tester);
      await _png(tester, 'qualite_traitees_1440_fr');
    });

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 2620), AppLocale.fr),
          ('390_ar', const Size(390, 2620), AppLocale.ar),
          ('1440_fr', const Size(1440, 1860), AppLocale.fr),
        ]) {
      testWidgets('observations $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          surchargesDemoTuteur(environnement: 'staging'),
          route: Routes.tuteurSuiviObservations,
          taille: taille,
          langue: langue,
          plus: <Override>[
            pageObservationsProvider.overrideWith(
              (Ref _, ({DemandeObservations demande, String? curseur}) cle) =>
                  _observations(arabe: langue == AppLocale.ar)
                      .page(cle.demande, curseur: cle.curseur),
            ),
          ],
        );
        await _png(tester, 'observations_$nom');
      });
    }

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 2000), AppLocale.fr),
          ('390_ar', const Size(390, 2000), AppLocale.ar),
          ('1440_fr', const Size(1440, 1500), AppLocale.fr),
        ]) {
      testWidgets('annonces $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          surchargesDemoTuteur(environnement: 'staging'),
          route: Routes.classePour(
            DonneesDemo.classes[DonneesDemo.aichaId]!.groupeId,
            eleveId: DonneesDemo.aichaId,
          ),
          taille: taille,
          langue: langue,
          plus: <Override>[
            portAnnoncesProvider.overrideWithValue(
              _annonces(arabe: langue == AppLocale.ar),
            ),
          ],
        );
        await _png(tester, 'annonces_$nom');
      });

      testWidgets('messages $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          surchargesDemoTuteur(environnement: 'staging'),
          route: Routes.tuteurSuivi,
          taille: taille,
          langue: langue,
          plus: <Override>[
            portMessagesAcademieProvider.overrideWithValue(
              _Messages(arabe: langue == AppLocale.ar),
            ),
          ],
        );
        await _png(tester, 'messages_$nom');
      });
    }

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 1960), AppLocale.fr),
          ('390_ar', const Size(390, 1960), AppLocale.ar),
          ('1440_fr', const Size(1440, 1700), AppLocale.fr),
        ]) {
      testWidgets('courriels $nom', (WidgetTester tester) async {
        await _direction(
          tester,
          route: Routes.adminOperationsCourriels,
          taille: Size(taille.width, 2300),
          langue: langue,
          plus: <Override>[
            portCourrielsProvider.overrideWithValue(
              CourrielsDemonstration(courriels: _courriels()),
            ),
            portLanguesCommunicationProvider.overrideWithValue(
              LanguesCommunicationDemonstration(),
            ),
          ],
        );
        await choisirSection(tester, t.courriels.admin.sections.file);
        await stabiliser(tester);
        await _png(tester, 'courriels_$nom');
        await tester.tap(find.byKey(CourrielsAdminPage.ligneKey('c2')));
        await stabiliser(tester);
        await _png(tester, 'courriel_ouvert_$nom');
      });

      testWidgets('a terminer $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          surchargesRouteur(
            FausseSourceSession(sessionActive(AppRole.teacher)),
            enseignant: FauxServiceEnseignant()
              ..aTerminerRendu = _aTerminer(arabe: langue == AppLocale.ar),
          ),
          route: Routes.enseignantATerminer,
          taille: taille,
          langue: langue,
        );
        await _png(tester, 'a_terminer_$nom');
      });
    }

    for (final (String nom, Size taille, AppLocale langue)
        in <(String, Size, AppLocale)>[
          ('390_fr', const Size(390, 1500), AppLocale.fr),
          ('390_en', const Size(390, 1500), AppLocale.en),
          ('390_ar', const Size(390, 1500), AppLocale.ar),
          ('1440_fr', const Size(1440, 1000), AppLocale.fr),
        ]) {
      testWidgets('tableau de bord $nom', (WidgetTester tester) async {
        await _direction(
          tester,
          route: Routes.admin,
          taille: taille,
          langue: langue,
        );
        await _png(tester, 'tableau_$nom');
      });
    }

    for (final (String nom, double largeur, AppLocale langue)
        in <(String, double, AppLocale)>[
          ('390_fr', 390, AppLocale.fr),
          ('390_ar', 390, AppLocale.ar),
          ('1440_fr', 1440, AppLocale.fr),
        ]) {
      final bool arabe = langue == AppLocale.ar;
      final bool etroit = largeur < 600;

      for (final (String page, String route, double haut)
          in <(String, String, double)>[
            ('historique', Routes.controleurHistorique, etroit ? 2700 : 1900),
            ('echanges', Routes.controleurEchanges, etroit ? 2500 : 1900),
          ]) {
        testWidgets('controleur, $page $nom', (WidgetTester tester) async {
          await _monter(
            tester,
            surchargesRouteur(
              FausseSourceSession(sessionActive(AppRole.controller)),
            ),
            route: route,
            taille: Size(largeur, haut),
            langue: langue,
            plus: <Override>[
              rapportsControleurProvider.overrideWith(
                (Ref _, ({FiltreRapports filtre, String? curseur}) cle) async =>
                    PageRapports.enMemoire(
                      _controles(arabe: arabe),
                      cle.filtre,
                      curseur: cle.curseur,
                    ),
              ),
              filsControleurProvider.overrideWith(
                (Ref _, String? curseur) async =>
                    pageDe(_fils(arabe: arabe), curseur: curseur),
              ),
            ],
          );
          await _png(tester, 'controleur_${page}_$nom');
        });
      }

      for (final (String page, String route, double haut)
          in <(String, String, double)>[
            (
              'mouvements',
              Routes.ficheEleveSousPage(DonneesDemo.aichaId, 'mouvements'),
              etroit ? 2300 : 1700,
            ),
            (
              'paiements',
              Routes.compteTuteurSousPage('paiements'),
              etroit ? 2600 : 2300,
            ),
          ]) {
        testWidgets('famille, $page $nom', (WidgetTester tester) async {
          await _monter(
            tester,
            surchargesDemoTuteur(environnement: 'staging'),
            route: route,
            taille: Size(largeur, haut),
            langue: langue,
            plus: <Override>[
              mouvementsProfilProvider.overrideWith(
                (Ref _, PageDeMouvements page) async =>
                    pageDe(_mouvements(), curseur: page.curseur),
              ),
              paiementsFoyerProvider.overrideWith(
                (Ref _, String? curseur) async =>
                    pageDe(_paiements(), curseur: curseur),
              ),
            ],
          );
          await _png(tester, 'famille_${page}_$nom');
        });
      }

      testWidgets('famille, reponse perdue $nom', (WidgetTester tester) async {
        final _DemandeSansReponse port = _DemandeSansReponse();
        await _monter(
          tester,
          surchargesDemoTuteur(environnement: 'staging'),
          route: Routes.compteTuteurSousPage('mes-donnees'),
          taille: Size(largeur, etroit ? 1250 : 900),
          langue: langue,
          plus: <Override>[portMesDonneesProvider.overrideWithValue(port)],
          avis: true,
        );
        await tester.tap(find.byKey(MesDonneesPage.demanderKey));
        await stabiliser(tester);
        port.reponses = false;
        await tester.tap(
          find.text(t.compte.donnees.suppression.confirmerAction),
        );
        await stabiliser(tester);
        // Les relances automatiques s'epuisent.
        await tester.pump(const Duration(minutes: 1));
        await tester.pump(const Duration(minutes: 1));
        await _png(tester, 'demande_sans_reponse_$nom');
        port.reponses = true;
        await tester.tap(find.byKey(MesDonneesPage.verifierKey));
        await stabiliser(tester);
        await _png(tester, 'demande_verifiee_$nom');
      });

      for (final (String page, String route, double haut)
          in <(String, String, double)>[
            ('seances', Routes.adminOperationsPlanning, etroit ? 1500 : 1300),
            (
              'suppressions',
              Routes.adminPersonnesSuppressions,
              etroit ? 2700 : 2000,
            ),
            ('avis', Routes.adminOperationsAvis, etroit ? 3400 : 2300),
            (
              'evaluations',
              Routes.adminPedagogieEvaluations,
              etroit ? 2900 : 1700,
            ),
          ]) {
        testWidgets('direction, $page $nom', (WidgetTester tester) async {
          await _direction(
            tester,
            route: route,
            taille: Size(largeur, haut),
            langue: langue,
            plus: <Override>[
              seancesReporteesProvider.overrideWith(
                (Ref _, String? curseur) async => pageDe(
                  _reportees(arabe: arabe),
                  curseur: curseur,
                  taille: 3,
                ),
              ),
              suppressionsAdminProvider.overrideWith(
                (Ref _, String? curseur) async => PageAvecAttente(
                  pageDe(_suppressions(arabe: arabe), curseur: curseur),
                  attendent: 3,
                ),
              ),
              retraitsComptesProvider.overrideWith(
                (Ref _, ({EtatRetraits etat, String? curseur}) cle) async =>
                    pageDe(_retraits(arabe: arabe), curseur: cle.curseur),
              ),
              avisAdminProvider.overrideWith(
                (Ref _, ({StatutAvis? statut, String? curseur}) cle) async =>
                    PageAvecAttente(
                      pageDe(_avis(arabe: arabe), curseur: cle.curseur),
                      attendent: 47,
                    ),
              ),
              pageEvaluationsProvider.overrideWith(
                (Ref _, ({VueEvaluations vue, String? curseur}) cle) async =>
                    pageEvaluationsDe(
                      _evaluations(arabe: arabe),
                      cle.vue,
                      curseur: cle.curseur,
                    ),
              ),
            ],
          );
          await _png(tester, 'direction_${page}_$nom');
          if (page == 'avis') {
            await tester.tap(find.byKey(AvisAdminPage.ligneKey('a0')));
            await stabiliser(tester);
            await _png(tester, 'avis_ouvert_$nom');
          }
          if (page == 'suppressions') {
            await tester.tap(find.byKey(SuppressionsPage.ligneKey('d0')));
            await stabiliser(tester);
            await _png(tester, 'suppression_ouverte_$nom');
            await tester.tap(find.byType(DisqueRetour));
            await stabiliser(tester);
            await choisirSection(
              tester,
              t.admin.suppressions.retraits.sectionSupprimes,
            );
            await stabiliser(tester);
            await _png(tester, 'comptes_supprimes_$nom');
            await tester.tap(find.byKey(RetraitsSection.ligneKey('c0')));
            await stabiliser(tester);
            await _png(tester, 'compte_supprime_ouvert_$nom');
          }
        });
      }
    }
  });
}
