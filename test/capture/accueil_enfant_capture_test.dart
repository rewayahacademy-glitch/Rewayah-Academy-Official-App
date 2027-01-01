// L'accueil de l'enfant (directeur, 01/01/2027 : « son accueil utilise
// toujours l'ancien style »). Par le VRAI routeur ; l'enfant est invente.
// Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/accueil_enfant_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart'
    show SlotAction;
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/groupes_supabase.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/widgets/avatar_compte.dart'
    show prenomDuCompteProvider;

import '../router/support_routeur.dart' hide stabiliser;
import '../support/captures_livres.dart';
import '../support/harnais.dart';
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
      for (final (int n, String nom, String ar) in const <(int, String, String)>[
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

void main() {
  const String nomLot = String.fromEnvironment('QUAND', defaultValue: 'apres');
  group('Capture : accueil de l enfant', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      vraiesCouverturesPourCapturer();
    });
    setUp(masquerRubanDebug);
    for (final (AppLocale langue, ThemeMode theme, Size taille, String cas)
        in const <(AppLocale, ThemeMode, Size, String)>[
          (AppLocale.fr, ThemeMode.light, Size(390, 1180), 'heure'),
          (AppLocale.fr, ThemeMode.dark, Size(390, 1180), 'heure'),
          (AppLocale.ar, ThemeMode.light, Size(390, 1180), 'heure'),
          (AppLocale.fr, ThemeMode.light, Size(390, 1180), 'demain'),
          (AppLocale.fr, ThemeMode.light, Size(820, 1180), 'heure'),
        ]) {
      final String nom =
          '$nomLot-$cas-${taille.width.toInt()}-${langue.languageCode}-'
          '${theme.name}';
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        final SessionState session = sessionActive(AppRole.student);
        final DateTime maintenant = DateTime.now();
        final DateTime debut = cas == 'heure'
            ? maintenant.add(const Duration(minutes: 4, seconds: 30))
            : DateTime(maintenant.year, maintenant.month, maintenant.day + 2, 18);
        await monterRouteur(
          tester,
          Routes.eleve,
          source: FausseSourceSession(session),
          taille: taille,
          themeMode: theme,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          planFil: planFilPour(session),
          surcharges: <Override>[
            seancesProvider.overrideWith(
              (Ref _) => <Seance>[
              Seance(
                id: 's1',
                debut: debut,
                fin: debut.add(const Duration(minutes: 45)),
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
              (Ref _, String _) async => _progression(),
            ),
            historiqueSeancesProvider.overrideWith(
              (Ref _, String _) async => HistoriqueSeances(
                seances: <SeancePassee>[
                  SeancePassee(
                    seanceId: 's0',
                    debut: maintenant.subtract(const Duration(days: 3)),
                    presence: PresencePoint.presente,
                    reponse: ReponsePoint.aRenforcer,
                  ),
                ],
              ),
            ),
            travailAVenirProvider.overrideWith(
              (Ref _, ContexteTravailAVenir _) async => const <SlotAction>[
                SlotAction(
                  id: 'w1',
                  libelle: "À revoir : Al-Ma'un, versets 1 à 7",
                  intention: IntentionPedagogique.aRevoir,
                ),
              ],
            ),
            horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
          ],
        );
        await stabiliser(tester);
        await capturerLivre(tester, nom);
      });
    }
  });
}
