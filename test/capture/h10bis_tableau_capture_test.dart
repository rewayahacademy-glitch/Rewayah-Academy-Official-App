// Captures de H10-BIS (tableau de bord sans doublon, cote serveur et barre
// laterale ; directeur, 18/12/2026 : « Pour mon tableau de bord tu le
// simplifies car il affiche des doublons »).
//
// 1. Le tableau tel qu'il sera en production : aucun dossier hors du parcours
//    des candidats, donc pas de case « Dossiers à valider » ; au telephone
//    (390, rapport 2,625 comme celui du directeur) et a l'ordinateur (1440).
// 2. Le meme tableau a 1440 quand une piece attend hors du parcours (un
//    compte enseignant sans candidature) : la case revient, avec un seul nom.
// 3. L'application entiere a 1440, sur le vrai routeur : la barre laterale
//    montre pour « Élèves et familles » le nombre de la case « Élèves à
//    placer » (4), et pour « Demandes de créneaux » celui de la case des
//    demandes (5).
//
// Personnes fictives seulement. Saute sans CAPTURE_DIR : la CI ne l'execute
// jamais et n'ecrit rien. Voir LISEZ-MOI.md.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart';
import 'package:rewayah_academy/core/candidature/attentes_recrutement.dart';
import 'package:rewayah_academy/core/candidature/creneaux_direction.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_prevenir_candidats.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/service_validation.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/journal/service_journal.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_tableau/adresses_vivant.dart';
import 'package:rewayah_academy/features/admin_tableau/dernier_non_lu.dart';
import 'package:rewayah_academy/features/admin_tableau/tableau_de_bord_page.dart';
import 'package:rewayah_academy/features/com_messages/non_lus_messages.dart';

import '../router/support_routeur.dart' show sessionActive, surchargesRouteur;
import '../support/harnais.dart';
import 'outil_capture.dart';

final DateTime _maintenant = DateTime(2026, 12, 18, 9);

Widget _tableau() => TableauDeBordPage(horloge: () => _maintenant);

/// Une page de candidatures fictives.
PageCandidatures _page(List<(String, String, int)> personnes) =>
    PageCandidatures.depuisJson(<String, Object?>{
      'total': personnes.length,
      'page': 1,
      'taillePage': 50,
      'lignes': <Object?>[
        for (final (String ref, String nom, int jours) in personnes)
          <String, Object?>{
            'id': 'id-$ref',
            'reference': ref,
            'nomComplet': nom,
            'issue': 'en_cours',
            'paysResidence': 'GN',
            'derniereActivite': _maintenant
                .subtract(Duration(days: jours))
                .toUtc()
                .toIso8601String(),
          },
      ],
    });

/// [horsParcours] : les pieces qui attendent hors du parcours des candidats
/// (la file de `dossiers_a_valider`) ; en production, aucune le 18/12/2026.
List<Override> _surcharges({
  List<(String, String, int)> horsParcours = const [],
}) => <Override>[
  serviceAdminProvider.overrideWithValue(
    FauxServiceAdmin()
      ..indicateursRendus = IndicateursAdmin(
        dossiersAValider: horsParcours.length,
        rapportsManquants: 1,
        incidents24h: 2,
        comptesEchus: 1,
      ),
  ),
  serviceValidationProvider.overrideWithValue(
    FauxServiceValidation()
      ..file = <DossierAValider>[
        for (final (String, String, int) d in horsParcours)
          DossierAValider(
            documentId: d.$1,
            profilId: 'p-${d.$1}',
            type: TypePiece.carteIdentite,
            cleObjet: 'p/${d.$1}.webp',
            deposeLe: _maintenant.subtract(Duration(days: d.$3)),
            prenom: d.$2,
            nom: 'Fictif',
            identifiantImmuable: 'TEACHER-EF-00000${d.$3}',
            role: AppRole.teacher,
          ),
      ],
  ),
  serviceJournalProvider.overrideWithValue(
    FauxServiceJournal()
      ..entreesEnBase = <EntreeJournal>[
        for (final (int, String, String, int) e in <(int, String, String, int)>[
          (3, 'kyc_decision', 'Exemple Fictif', 1),
          (2, 'demande_creee', 'Essai Modele', 3),
        ])
          EntreeJournal(
            id: e.$1,
            survenuLe: _maintenant.subtract(Duration(hours: e.$4)),
            typeEvenement: e.$2,
            tableVisee: 'profiles',
            acteur: 'a${e.$1}',
            nomActeur: e.$3,
            details: const <String, dynamic>{},
          ),
      ],
  ),
  // Le parcours des candidats : les pieces des candidats sont ici (3),
  // jamais dans « Dossiers à valider ».
  attentesRecrutementProvider.overrideWith(
    (_) async => AttentesRecrutement(
      parEtat: <EtatCandidature, Attente>{
        EtatCandidature.aCompleter: Attente(
          nombre: 40,
          plusAncien: DateTime(2026, 12, 2, 9),
        ),
        EtatCandidature.enExamen: Attente(
          nombre: 12,
          plusAncien: DateTime(2026, 12, 15, 9),
        ),
        EtatCandidature.entretienAPlanifier: Attente(
          nombre: 5,
          plusAncien: DateTime(2026, 12, 16, 9),
        ),
      },
      pieceAValider: Attente(nombre: 3, plusAncien: DateTime(2026, 12, 17, 9)),
      creneauxOuverts: 0,
    ),
  ),
  creneauxDirectionProvider.overrideWith((_) async => <CreneauDirection>[]),
  pageCandidaturesProvider(requetePieces).overrideWith(
    (_) async => _page(<(String, String, int)>[
      ('RA-26-6031', 'Essai Modele', 3),
      ('RA-26-5920', 'Exemple Fictif', 1),
      ('RA-26-4817', 'Personne De Test', 0),
    ]),
  ),
  etatFileCourrielsProvider.overrideWith(
    (_) async => const EtatFileCourriels(
      parJour: 900,
      partis24h: 412,
      enAttente: 0,
      joursEstimes: 0,
    ),
  ),
  nonLusMessagesProvider.overrideWith((_) async => 7),
  dernierNonLuProvider.overrideWith(
    (_) async => ('Personne De Test', 'Premiere ligne'),
  ),
  // La page Eleves : 4 a placer, 6 avec une demande (10 sans classe : la
  // barre montrait 10 avant H10-BIS, 4 apres, le nombre de la case).
  compteursGestionProvider.overrideWith(
    (_) async => const CompteursGestion(
      sansClasse: 10,
      situations: SituationsEleves(
        aPlacer: 4,
        demandes: 6,
        bloques: 2,
        enClasse: 30,
        enPause: 1,
        partis: 3,
        tous: 43,
      ),
    ),
  ),
  // La page des demandes de creneaux : 5 a traiter (la barre le dit aussi).
  capacitesDirectionProvider.overrideWith(
    (_) async => const CapacitesDirection(superAdministrateur: true),
  ),
  nombreDemandesCreneauxATraiterProvider.overrideWith((_) async => 5),
];

/// Laisse arriver les lectures et se poser les ressorts.
Future<void> _arret(WidgetTester tester) async {
  for (int i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group(
    'Capture : H10-BIS tableau de bord sans doublon',
    skip: sautSansCapture,
    () {
      setUpAll(chargerPolicesDuDepot);

      for (final (Size, double, String, List<(String, String, int)>) cas
          in <(Size, double, String, List<(String, String, int)>)>[
            (const Size(390, 3900), 2.625, 'h10bis_tableau_390_2625', const []),
            (const Size(1440, 1700), 1, 'h10bis_tableau_1440', const []),
            (
              const Size(1440, 1700),
              1,
              'h10bis_tableau_1440_un_dossier',
              const <(String, String, int)>[('d1', 'Exemple', 2)],
            ),
          ]) {
        testWidgets(cas.$3, (WidgetTester tester) async {
          fixerVueCapture(tester, cas.$1, cas.$2);
          await tester.pumpWidget(
            hoteCapture(
              _tableau(),
              surcharges: _surcharges(horsParcours: cas.$4),
            ),
          );
          await _arret(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, cas.$3)}');
        });
      }

      testWidgets('h10bis_barre_1440', (WidgetTester tester) async {
        fixerVueCapture(tester, const Size(1440, 1100), 1);
        addTearDown(tester.view.reset);
        LocaleSettings.setLocaleSync(AppLocale.fr);
        late GoRouter routeur;
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...surchargesRouteur(
                FausseSourceSession(sessionActive(AppRole.admin)),
              ),
              portClassesFoyerProvider.overrideWithValue(
                const ClassesFoyerIndisponible(),
              ),
              ..._surcharges(),
            ],
            child: TranslationProvider(
              child: RepaintBoundary(
                key: cadreCapture,
                child: Consumer(
                  builder: (BuildContext context, WidgetRef ref, Widget? _) {
                    routeur = ref.read(routeurProvider);
                    return MaterialApp.router(
                      debugShowCheckedModeBanner: false,
                      theme: AppTheme.pour(
                        InterfaceMode.standard,
                        Brightness.light,
                      ),
                      locale: TranslationProvider.of(context).flutterLocale,
                      supportedLocales: AppLocaleUtils.supportedLocales,
                      localizationsDelegates:
                          GlobalMaterialLocalizations.delegates,
                      routerConfig: routeur,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await _arret(tester);
        routeur.go(Routes.admin);
        await _arret(tester);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'h10bis_barre_1440')}');
      });
    },
  );
}
