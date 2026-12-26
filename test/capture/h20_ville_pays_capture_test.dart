// Captures de H20 « La ville choisie et le pays declare disent la meme chose »
// (directeur, 18/12/2026 : « [un candidat] que je pense Gambien mais le
// systeme lit son pays "Costa-Rica" »). Quatre ecrans, donnees inventees :
//
//   - la page de la ville : la personne a declare vivre au Liberia, cherche
//     « Liberia » et touche la ville du Costa Rica ; la question se pose dans
//     la liste, avant tout enregistrement (390, 1280, 1440 ; fr et ar) ;
//   - l'accueil du candidat (onglet Dossier) : la ligne et ses deux gestes
//     (390 et 1440 ; fr et ar) ;
//   - « Aujourd'hui » de l'enseignant : la meme ligne (390 et 1440 ; fr et ar) ;
//   - le dossier cote direction : la phrase sous la ligne du pays, sans
//     bouton (390 et 1440 ; fr et ar).
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
//   CAPTURE_DIR=docs/current/captures/E2E/h20-ville-pays \
//     flutter test --no-pub test/capture/h20_ville_pays_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/entretien_candidat.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature_detail.dart';
import 'package:rewayah_academy/core/candidature/modeles_entretien_direction.dart';
import 'package:rewayah_academy/core/candidature/port_entretiens_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart'
    show cahiersEnFileProvider;
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/choix_ville.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/lieu/ville_pays.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart'
    show pausePrevueProvider;
import 'package:rewayah_academy/core/regles/service_regles.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';

import '../features/admin_candidature/hote_candidature.dart'
    show monterCandidature;
import '../features/candidature/hote_candidature.dart';
import '../fixtures/candidature/faux_candidatures_direction.dart';
import '../fixtures/candidature/faux_ma_candidature.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/harnais.dart';
import 'outil_capture.dart';

const Ville _liberiaCr = Ville(
  id: 3623076,
  nom: 'Liberia',
  paysCode: 'CR',
  region: 'Guanacaste',
  fuseau: 'America/Costa_Rica',
  milliers: 55,
);

/// L'ecart lu par le serveur : pays declare Liberia, ville au Costa Rica.
const EcartVillePays _ecart = EcartVillePays(
  paysDeclare: 'LR',
  paysVille: 'CR',
  parLaVille: true,
  ecart: true,
  aCorriger: true,
  villeId: 3623076,
  ville: 'Liberia',
  villeAr: 'ليبيريا',
);

class _Lieu extends LieuAbsent {
  @override
  Future<List<Ville>> proposees(int decalageMinutes) async => const <Ville>[
    Ville(
      id: 2274895,
      nom: 'Monrovia',
      paysCode: 'LR',
      region: 'Montserrado',
      fuseau: 'Africa/Monrovia',
    ),
    Ville(
      id: 2253354,
      nom: 'Dakar',
      paysCode: 'SN',
      region: 'Dakar',
      fuseau: 'Africa/Dakar',
    ),
  ];

  @override
  Future<List<Ville>> rechercher(String texte) async => <Ville>[_liberiaCr];

  @override
  Future<EtatLieu> aFournir() async =>
      const EtatLieu(requis: false, reportsRestants: 0, reportsMax: 3);

  @override
  Future<LieuChoisi?> monLieu() async => const LieuChoisi(
    ville: 'Liberia',
    paysCode: 'CR',
    fuseau: 'America/Costa_Rica',
    verifie: false,
  );
}

class _VillePays extends VillePaysAbsent {
  const _VillePays();

  @override
  Future<EcartVillePays?> monEcart() async => _ecart;

  @override
  Future<EcartVillePays?> ecartDuDossier(String candidatureId) async => _ecart;
}

class _SansMoment implements PortEntretienCandidat {
  const _SansMoment();
  @override
  Future<List<CreneauOuvert>> creneaux() async => const <CreneauOuvert>[];
  @override
  Future<MonEntretien?> monEntretien() async => null;
  @override
  Future<IssueReservation> reserver({
    required String creneau,
    required int version,
    required String cle,
  }) async => (entretien: null, refus: null);
}

class _EntretiensVide implements PortEntretiensDirection {
  @override
  Future<List<EntretienCandidature>> entretiens(String candidatureId) async =>
      const <EntretienCandidature>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Le dossier fictif d'une personne qui a declare vivre au Liberia et dont la
/// ville retenue est Liberia, au Costa Rica.
DetailCandidature _dossierLiberia() => detailTest(
  paysResidence: 'LR',
  documents: <DocumentReponses>[
    DocumentReponses(
      questionnaireVersion: 'salle-examen-1',
      reponses: <String, Object?>{
        ...reponsesTest(),
        'fuseauIana': 'America/Costa_Rica',
        'paysResidence': 'LR',
        'paysVersement': 'LR',
      },
      importe: false,
      soumisLe: DateTime.utc(2026, 12, 10, 14),
    ),
  ],
);

MonHorloge _horloge() => MonHorloge.lire(<String, Object?>{
  'maintenant': '2026-12-18T15:00:00Z',
  'moi': <String, Object?>{
    'fuseau': 'America/Costa_Rica',
    'decalage_secondes': -21600,
    'prochain_changement': null,
  },
  'academie': <String, Object?>{
    'fuseau': 'Asia/Riyadh',
    'decalage_secondes': 10800,
    'prochain_changement': null,
  },
});

/// La page de la ville sur le vrai routeur, en enseignant.
Future<void> _monterVille(WidgetTester tester) async {
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.teacher)),
        ),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        portLieuProvider.overrideWithValue(_Lieu()),
        portVillePaysProvider.overrideWithValue(const _VillePays()),
        monHorlogeProvider.overrideWith(
          (Ref _) async => MonHorloge(
            maintenantServeur: DateTime.utc(2026, 12, 18, 15),
            moi: const FuseauVu(
              fuseau: 'America/Costa_Rica',
              decalage: Duration(hours: -6),
            ),
          ),
        ),
      ],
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
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.ville);
  await stabiliser(tester);
  // La personne cherche « Liberia » et touche la ville du Costa Rica.
  await tester.enterText(find.byType(EditableText).first, 'Liberia');
  await tester.pump(const Duration(seconds: 1));
  await stabiliser(tester);
  final Finder ville = find.textContaining('Liberia').last;
  await tester.ensureVisible(ville);
  await tester.tap(ville, warnIfMissed: false);
  await stabiliser(tester);
  expect(find.byKey(ChoixVille.cleConfirmation), findsOneWidget);
}

final List<Override> _journee = <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(sessionActive(AppRole.teacher)),
  ),
  monHorlogeProvider.overrideWith((Ref _) async => _horloge()),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  serviceEnseignantProvider.overrideWithValue(FauxServiceEnseignant()),
  cahiersEnFileProvider.overrideWith((Ref _) async => const <String>{}),
  maintenantJourneeProvider.overrideWithValue(
    () => DateTime.utc(2026, 12, 18, 15),
  ),
  seancesEnseignantProvider.overrideWith(
    (Ref _) async => <SeanceEnseignant>[
      SeanceEnseignant(
        id: 's1',
        debut: DateTime.utc(2026, 12, 19, 1),
        fin: DateTime.utc(2026, 12, 19, 2, 15),
        statut: StatutSeance.planifiee,
        nbParticipants: 4,
        cahierDepose: false,
        groupeId: 'g1',
        groupeLibelle: 'Coran du soir',
      ),
    ],
  ),
  aTerminerProvider.overrideWith(
    (Ref _, String? curseur) async =>
        PageATerminer.enMemoire(const <LigneATerminer>[], curseur: curseur),
  ),
  pausePrevueProvider.overrideWith((Ref _, String _) async => null),
  valeurRegleProvider((profilId: 'p-teacher', cle: CleRegle.pauseEntreCours))
      .overrideWith((Ref _) async => 10),
  monEcartVillePaysProvider.overrideWith((Ref _) async => _ecart),
];

void main() {
  group('Capture : H20 la ville et le pays', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    // 1. La page de la ville : la question dans la liste.
    for (final (AppLocale langue, Size taille, double densite)
        in <(AppLocale, Size, double)>[
          (AppLocale.fr, const Size(390, 844), 3),
          (AppLocale.ar, const Size(390, 844), 3),
          (AppLocale.fr, const Size(1280, 800), 1),
          (AppLocale.fr, const Size(1440, 900), 1),
          (AppLocale.ar, const Size(1440, 900), 1),
        ]) {
      final String format =
          '${taille.width.toInt()}x${taille.height.toInt()}@${densite.toInt()}';
      testWidgets('ville $format ${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(
          tester,
          taille,
          densite,
          zoneSure: densite == 3
              ? const EdgeInsets.only(top: 47, bottom: 34)
              : EdgeInsets.zero,
        );
        await _monterVille(tester);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'h20_ville_${format}_${langue.languageCode}')}',
        );
      });
    }

    for (final (AppLocale langue, Size taille) in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(390, 1200)),
      (AppLocale.ar, const Size(390, 1200)),
      (AppLocale.fr, const Size(1440, 900)),
      (AppLocale.ar, const Size(1440, 900)),
    ]) {
      final String suffixe = '${taille.width.toInt()}_${langue.languageCode}';
      final TextDirection sens = langue == AppLocale.ar
          ? TextDirection.rtl
          : TextDirection.ltr;

      // 2. L'accueil du candidat.
      testWidgets('accueil candidat $suffixe', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        masquerRubanDebug();
        await monterQuestionnaire(
          tester,
          port: FauxMaCandidature(),
          depart: Routes.attente,
          taille: taille,
          direction: sens,
          dossier: FauxServiceDossier()
            ..etatRendu = etatCandidat(
              candidature: const CandidatureDossier(
                existe: true,
                etape: EtapeCandidature.prequalification,
                etat: EtatCandidature.enExamen,
                version: 5,
              ),
              accordsFaits: true,
              pieceDeposee: true,
            ),
          surchargesEnPlus: <Override>[
            portEntretienCandidatProvider.overrideWithValue(
              const _SansMoment(),
            ),
            monEcartVillePaysProvider.overrideWith((Ref _) async => _ecart),
          ],
        );
        await stabiliser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h20_accueil_candidat_$suffixe')}',
        );
      });

      // 3. « Aujourd'hui » de l'enseignant.
      testWidgets('journee enseignant $suffixe', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(tester, taille, 1);
        poserMonHorlogePourTest(_horloge());
        await tester.pumpWidget(
          hoteCapture(const JourneePage(), surcharges: _journee),
        );
        await stabiliser(tester);
        debugPrint('PNG ${await capturerVue(tester, 'h20_journee_$suffixe')}');
      });

      // 4. Le dossier, cote direction.
      testWidgets('dossier direction $suffixe', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        masquerRubanDebug();
        await monterCandidature(
          tester,
          port: FauxCandidaturesDirection(
            capacitesRendues: capacitesGestes,
            details: <DetailCandidature>[_dossierLiberia()],
          ),
          largeur: taille.width,
          hauteur: taille.height,
          direction: sens,
          surcharges: <Override>[
            portEntretiensDirectionProvider.overrideWithValue(
              _EntretiensVide(),
            ),
            portVillePaysProvider.overrideWithValue(const _VillePays()),
          ],
          ouvrirRubriques: false,
        );
        await stabiliser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h20_dossier_direction_$suffixe')}',
        );
      });
    }
  });
}
