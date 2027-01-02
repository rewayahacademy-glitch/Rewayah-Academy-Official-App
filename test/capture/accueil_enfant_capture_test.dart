// L'accueil de l'enfant (directeur, 01/01/2027 : « son accueil utilise
// toujours l'ancien style »). Par le VRAI routeur ; l'enfant est invente.
// Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/accueil_enfant_capture_test.dart

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncValue, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/apprendre/document_planche.dart';
import 'package:rewayah_academy/core/apprendre/documents_apprendre.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_position.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_range.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couvertures_livres.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart'
    show SlotAction;
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/groupes_supabase.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/core/tc_outils/learning_assignment.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/widgets/avatar_compte.dart'
    show prenomDuCompteProvider;
import 'package:rewayah_academy/core/widgets/image_livre.dart' show ImageDuSite;
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart'
    show accesAppelantProvider;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart'
    show accesLivreClasseProvider;

import '../router/support_routeur.dart' hide stabiliser;
import '../support/captures_livres.dart';
import '../support/harnais.dart';
import '../support/progression_factice.dart';
import '../teaching_core/b/faux/faux_ports_b.dart' show ressource;
import 'outil_capture.dart';

final GroupSummaryVM _classe = groupeDepuisLigne(const <String, dynamic>{
  'groupe_id': 'g1',
  'libelle': 'Classe du jasmin',
  'couleur_jeton': 3,
  'teacher_id': 't1',
  'teacher_prenom': 'Salma',
  'teacher_titre': 'sayyida',
  'nom_cours': 'Le Coran',
  'genre': 'femmes',
  'nb_membres': 3,
  'seuil_max': 5,
  'type_public': 'enfant',
});

MaProgression? _progression() => MaProgression.depuisJson(<String, Object?>{
  'niveau': 'Les bases',
  'etape': <String, Object?>{
    'code': 'sourates',
    'nom': 'Les sourates des bases',
    'ordre': 4,
    'page_reprise': 602,
  },
  'etapes_du_cycle': <Object?>[
    for (final (int i, String n) in const <String>[
      'Les lettres',
      'Lire avec les voyelles',
      'Lire dans le Coran',
      'Les sourates des bases',
    ].indexed)
      <String, Object?>{
        'ordre': i + 1,
        'nom': n,
        'statut': i < 3 ? 'franchie' : 'en_cours',
      },
  ],
  'sourates': <String, Object?>{
    'sourates_validees': 5,
    'sourates_total': 17,
    'sourates': <Object?>[
      for (final (int n, String nom, String ar)
          in const <(int, String, String)>[
            (1, 'Al-Fatiha', 'الفاتحة'),
            (114, 'An-Nas', 'الناس'),
            (113, 'Al-Falaq', 'الفلق'),
            (112, 'Al-Ikhlas', 'الإخلاص'),
            (111, 'Al-Masad', 'المسد'),
            (110, 'An-Nasr', 'النصر'),
            (109, 'Al-Kafirun', 'الكافرون'),
            (108, 'Al-Kawthar', 'الكوثر'),
            (107, "Al-Ma'un", 'الماعون'),
            (106, 'Quraysh', 'قريش'),
            (105, 'Al-Fil', 'الفيل'),
            (104, 'Al-Humazah', 'الهمزة'),
            (103, "Al-'Asr", 'العصر'),
            (102, 'At-Takathur', 'التكاثر'),
            (101, "Al-Qari'ah", 'القارعة'),
            (100, "Al-'Adiyat", 'العاديات'),
            (99, 'Az-Zalzalah', 'الزلزلة'),
          ])
        <String, Object?>{
          'numero': n,
          'nom': nom,
          'nom_arabe': ar,
          'validee': n == 1 || n > 110,
        },
    ],
  },
});

final LearningAssignment _travail = LearningAssignment(
  id: 'w1',
  groupId: 'g1',
  resourceId: 'coran',
  purpose: IntentionPedagogique.aRevoir,
  startsAtUtc: DateTime.utc(2027),
  createdBy: 't1',
  status: StatutAssignation.values.first,
  contentRange: ContentRange(
    resourceId: 'coran',
    debut: const ContentPosition.ayah(
      resourceId: 'coran',
      sourate: 107,
      ayah: 1,
    ),
    fin: const ContentPosition.ayah(resourceId: 'coran', sourate: 107, ayah: 7),
  ),
);

void main() {
  const String nomLot = String.fromEnvironment('QUAND', defaultValue: 'apres');
  group('Capture : accueil de l enfant', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      vraiesCouverturesPourCapturer();
    });
    setUp(masquerRubanDebug);
    for (final (AppLocale langue, ThemeMode theme, double largeur, String cas)
        in const <(AppLocale, ThemeMode, double, String)>[
          (AppLocale.fr, ThemeMode.light, 390, 'heure'),
          (AppLocale.fr, ThemeMode.dark, 390, 'heure'),
          (AppLocale.ar, ThemeMode.light, 390, 'heure'),
          (AppLocale.fr, ThemeMode.light, 390, 'demain'),
          (AppLocale.fr, ThemeMode.light, 390, 'guidee'),
          (AppLocale.fr, ThemeMode.light, 390, 'attente'),
          (AppLocale.fr, ThemeMode.light, 390, 'panne'),
          (AppLocale.fr, ThemeMode.light, 390, 'un-livre'),
          (AppLocale.fr, ThemeMode.light, 390, 'image-absente'),
          (AppLocale.fr, ThemeMode.light, 1280, 'heure'),
          (AppLocale.fr, ThemeMode.light, 1440, 'heure'),
          (AppLocale.fr, ThemeMode.light, 390, 'nouveau'),
          (AppLocale.fr, ThemeMode.dark, 390, 'nouveau'),
          (AppLocale.ar, ThemeMode.light, 390, 'nouveau'),
          (AppLocale.fr, ThemeMode.light, 1280, 'nouveau'),
          (AppLocale.fr, ThemeMode.light, 1440, 'nouveau'),
          (AppLocale.fr, ThemeMode.light, 390, 'ferme'),
          (AppLocale.fr, ThemeMode.dark, 390, 'ferme'),
          (AppLocale.ar, ThemeMode.light, 390, 'ferme'),
          (AppLocale.fr, ThemeMode.light, 1280, 'ferme'),
          (AppLocale.fr, ThemeMode.light, 390, '7-premier'),
          (AppLocale.fr, ThemeMode.light, 390, '7-habitue'),
          (AppLocale.fr, ThemeMode.light, 390, '11-habitue'),
          (AppLocale.fr, ThemeMode.light, 390, '15-premier'),
          (AppLocale.fr, ThemeMode.light, 390, 'hors-ligne'),
          (AppLocale.ar, ThemeMode.light, 390, 'hors-ligne'),
          (AppLocale.fr, ThemeMode.light, 390, 'ferme-heure'),
        ]) {
      final Size taille = Size(
        largeur,
        largeur > 600
            ? 900
            : cas == 'guidee'
            ? 1900
            : 1400,
      );
      // Aucun cours encore donne ; et, « ferme », l'entree attend la famille.
      final bool ferme = cas.startsWith('ferme');
      final bool debute = cas == 'nouveau' || ferme || cas.endsWith('premier');
      // De 6 a 9 ans, le serveur refuse l'historique et laisse lire le mois.
      final bool petit = cas.startsWith('7-');
      final String nom =
          '$nomLot-$cas-${taille.width.toInt()}-${langue.languageCode}-'
          '${theme.name}';
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        final SessionState session = sessionActive(AppRole.student);
        final DateTime maintenant = DateTime.now();
        final DateTime debut = cas == 'ferme-heure'
            ? maintenant.subtract(const Duration(minutes: 3))
            : cas != 'demain' && cas != 'nouveau'
            ? maintenant.add(const Duration(minutes: 4, seconds: 30))
            : DateTime(
                maintenant.year,
                maintenant.month,
                maintenant.day + 2,
                18,
              );
        if (cas == 'image-absente') {
          final ImageProvider Function(String)? avant =
              ImageDuSite.imageDesTests;
          ImageDuSite.imageDesTests = null;
          addTearDown(() => ImageDuSite.imageDesTests = avant);
        }
        // Les vraies couvertures, decodees avant l'ecran : le disque ne se lit
        // pas dans le temps simule.
        await tester.runAsync(() async {
          for (final CouvertureLivre livre in CouvertureLivre.values) {
            final Completer<void> prete = Completer<void>();
            ResizeImage(
                  FileImage(File('web/livres/${livre.image}')),
                  width: 512,
                )
                .resolve(ImageConfiguration.empty)
                .addListener(
                  ImageStreamListener((ImageInfo _, bool _) {
                    if (!prete.isCompleted) prete.complete();
                  }),
                );
            await prete.future;
          }
        });
        await monterRouteur(
          tester,
          Routes.eleve,
          source: FausseSourceSession(session),
          taille: taille,
          themeMode: theme,
          interface: cas == 'guidee'
              ? InterfaceMode.enfant
              : InterfaceMode.standard,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          planFil: planFilPour(session),
          surcharges: <Override>[
            seancesProvider.overrideWith(
              (Ref _) => <Seance>[
                for (final int jours
                    in debute ? const <int>[0, 2, 4] : const <int>[0])
                  Seance(
                    id: 's1-$jours',
                    debut: debut.add(Duration(days: jours)),
                    fin: debut.add(Duration(days: jours, minutes: 45)),
                    statut: StatutSeance.planifiee,
                    eleveId: 'p-student',
                    elevePrenom: 'Amina',
                    eleveIdentifiant: 'RA-26-0001',
                    enseignantId: 't1',
                    enseignantPrenom: 'Salma',
                    enseignantIdentifiant: 'RA-26-0002',
                    groupeId: 'g1',
                    classeNom: 'Classe du jasmin',
                  ),
              ],
            ),
            groupeProvider.overrideWith((Ref _, String _) async => _classe),
            prenomDuCompteProvider.overrideWith((Ref _) async => 'Amina'),
            maProgressionProvider.overrideWith(
              (Ref _, String _) async => debute
                  ? progressionFactice(
                      validees: 0,
                      rang: 0,
                      page: null,
                      cohorte: cas.startsWith('15-')
                          ? 'ado_14_17'
                          : 'enfant_6_9',
                    )
                  : _progression(),
            ),
            historiqueSeancesProvider.overrideWith(
              (Ref _, String _) async => petit
                  ? null
                  : HistoriqueSeances(
                      seances: debute
                          ? const <SeancePassee>[]
                          : <SeancePassee>[
                              SeancePassee(
                                seanceId: 's0',
                                debut: maintenant.subtract(
                                  const Duration(days: 3),
                                ),
                                presence: PresencePoint.presente,
                                reponse: ReponsePoint.aRenforcer,
                              ),
                            ],
                    ),
            ),
            moisDeCoursProvider.overrideWith(
              (Ref _, CleMoisDeCours _) async => MoisDeCours(
                cours: const <CoursFini>[],
                premier: debute ? null : DateTime(2026, 9),
              ),
            ),
            travailAVenirProvider.overrideWith(
              (Ref _, ContexteTravailAVenir _) async => <SlotAction>[
                // Le libelle que l'application compose, dans la langue.
                if (!debute)
                  SlotAction(
                    id: 'w1',
                    libelle: libelleTravail(_travail),
                    intention: IntentionPedagogique.aRevoir,
                  ),
              ],
            ),
            documentsApprendreProvider.overrideWith(
              (Ref _) => switch (cas) {
                'attente' => Completer<List<DocumentPlanche>>().future,
                'panne' => Future<List<DocumentPlanche>>.error('panne'),
                _ => Future<List<DocumentPlanche>>.value(
                  documentsDepuisCatalogue(<LibraryResource>[
                    if (cas != 'un-livre')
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
                          ordre: i,
                        ),
                  ], avecCoran: true),
                ),
              },
            ),
            accesLivreClasseProvider.overrideWith(
              (Ref _, LivreClasse _) async => true,
            ),
            accesAppelantProvider.overrideWithValue(
              AsyncValue<AccesBeneficiaire?>.data(
                AccesBeneficiaire(
                  eleveId: 'p-student',
                  prenom: 'Amina',
                  etatAffiche: EtatAccesAffiche.sansEcheance,
                  seancesPayantesOuvertes: !ferme,
                ),
              ),
            ),
            horsLigneProvider.overrideWith(
              (Ref _) => Stream<bool>.value(cas == 'hors-ligne'),
            ),
          ],
        );
        await stabiliser(tester);
        if (cas == 'attente') {
          await tester.pump(const Duration(milliseconds: 400));
        }
        await capturerVue(tester, nom, finesse: 2);
      });
    }
  });
}
