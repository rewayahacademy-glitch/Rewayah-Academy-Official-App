// MIX-S1 (R3, directeur, 01/11/2026 : pas de capture, pas de fusion) : la feuille
// « Creneaux et genre » d'une Classe de la direction, rendue par le VRAI routeur
// de l'application, avec des fixtures :
//
//   - mix_s1_genre : l'ecran du genre, avec sa phrase de contexte
//     (`genreContexte`) et la carte « Mixte » (`genreMixteDetailEnfants`) ;
//   - mix_s1_genre_refus : « Mixte » choisi pour une Classe qui compte un eleve
//     de 14 ans ou plus, le serveur refuse (`MixiteTrancheHorsLimite`) et la
//     feuille dit la phrase `refusMixteTranche`.
//
// 390 et 1440 de large, francais et arabe, theme clair. Saute sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/MIX-S1 \
//     flutter test test/capture/mix_s1_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/creneaux_classe.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/port_creation_classe.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/apercu_creneau.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';

import '../features/support_form_l2.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/harnais.dart';
import 'outil_capture.dart';

const Map<String, Object?> _paris = <String, Object?>{
  'fuseau': 'Europe/Paris',
  'decalage_secondes': 3600,
  'prochain_changement': '2027-03-28T01:00:00Z',
  'decalage_apres': 7200,
  'changement_suivant': '2027-10-31T01:00:00Z',
};
const Map<String, Object?> _riyad = <String, Object?>{
  'fuseau': 'Asia/Riyadh',
  'decalage_secondes': 10800,
  'prochain_changement': null,
};

// Jeudi 12/11/2026, 22:00 UTC (l'hiver) : une classe du mercredi 21 h a La
// Mecque est a 19 h a Paris.
final DateTime _maintenant = DateTime.utc(2026, 11, 12, 22);

final MonHorloge _lecture = MonHorloge.lire(<String, Object?>{
  'maintenant': '2026-11-12T22:00:00Z',
  'moi': _paris,
  'academie': _riyad,
});

class _PortFuseaux implements PortFuseauVu {
  const _PortFuseaux();

  @override
  Future<FuseauVu?> lire(String fuseau) async => FuseauVu.lire(
    <String, Map<String, Object?>>{
      'Asia/Riyadh': _riyad,
      'Europe/Paris': _paris,
    }[fuseau],
  );
}

class _PortApercu implements PortApercuCreneau {
  @override
  Future<ApercuCreneau?> lire({
    required String fuseau,
    required int jour,
    required int heure,
    String? fuseauCreneau,
    int minute = 0,
  }) async {
    // L'equivalent a La Mecque d'un mercredi 19:00 a Paris : 21:00.
    if (fuseau == 'Asia/Riyadh') {
      return ApercuCreneau.lire(<String, Object?>{
        'jour_maintenant': 3,
        'maintenant': '21:00',
        'meme': true,
      });
    }
    return ApercuCreneau.lire(<String, Object?>{
      'jour_maintenant': 3,
      'maintenant': '19:00',
      'meme': false,
      'date_changement': '2027-03-28',
      'jour_apres': 3,
      'heure_apres': '20:00',
    });
  }
}

class _FauxCreneaux implements ServiceCreneauxClasse {
  _FauxCreneaux({this.refus});

  /// Le refus que `reglerGenre` leve quand il est pose.
  final CreneauRefuse? refus;

  @override
  Future<int> ajouter({
    required String groupeId,
    required int jour,
    required int heure,
    int minute = 0,
    String? fuseau,
    String? fuseauClasse,
  }) async => 2;

  @override
  Future<List<CreneauClasse>> lister(String groupeId) async => <CreneauClasse>[
    (jour: 3, heure: 21, minute: 0, duree: null),
  ];

  @override
  Future<int> modifier({
    required String groupeId,
    required CreneauClasse ancien,
    required CreneauClasse nouveau,
    required String motif,
    String? fuseau,
    String? fuseauClasse,
  }) async {
    return 0;
  }

  @override
  Future<int> retirer({
    required String groupeId,
    required CreneauClasse creneau,
    required String motif,
  }) async => 0;

  @override
  Future<void> reglerGenre({
    required String groupeId,
    required GenreClasse genre,
    required String motif,
  }) async {
    if (refus case final CreneauRefuse r) throw r;
  }
}

class _GroupesAdmin extends FauxGroupesFormL2 {
  @override
  Future<List<GroupeAdmin>> groupes() async => const <GroupeAdmin>[
    GroupeAdmin(
      id: 'g1',
      libelle: 'An-Nour',
      type: TypePublicGroupe.enfant,
      seuilMax: 5,
      teacherId: 't-amina',
      teacherIdentifiant: 'ENS-AD-001',
      teacherPrenom: 'Amina',
      teacherNom: 'Diallo',
      creneau: Creneau(jour: 3, heure: 21, fuseau: 'Asia/Riyadh'),
      nombreMembres: 2,
      actif: true,
    ),
  ];
}

List<Override> _horloges() {
  poserMonHorlogePourTest(_lecture);
  poserHorlogeCreneauxPourTest(() => _maintenant);
  return <Override>[
    // Hors Supabase, la vraie lecture rendrait null et viderait la lecture posee.
    monHorlogeProvider.overrideWith((Ref ref) async => _lecture),
    portFuseauVuProvider.overrideWithValue(const _PortFuseaux()),
    portApercuCreneauProvider.overrideWithValue(_PortApercu()),
  ];
}

/// Tout ce qu'un montage a besoin de savoir pour une capture.
typedef _Montage = ({ThemeMode theme, TextDirection direction, Size taille});

Future<void> _presser(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

/// L'ecran Classes de la direction, la Classe « An-Nour » a La Mecque.
Future<void> _monterClasses(
  WidgetTester tester,
  _Montage m, {
  CreneauRefuse? refus,
}) async {
  await monterRouteur(
    tester,
    Routes.adminOperationsGroupes,
    source: FausseSourceSession(sessionActive(AppRole.admin)),
    taille: m.taille,
    themeMode: m.theme,
    direction: m.direction,
    surcharges: <Override>[
      ...surchargesFormL2(
        comptes: FauxComptesFormL2(comptesFormL2),
        groupes: _GroupesAdmin(),
      ),
      portEnseignantsClasseProvider.overrideWithValue(
        FauxEnseignantsClasse(const []),
      ),
      portCreationClasseProvider.overrideWithValue(FauxCreationClasse()),
      serviceCreneauxClasseProvider.overrideWithValue(
        _FauxCreneaux(refus: refus),
      ),
      ..._horloges(),
    ],
  );
  await tester.pumpAndSettle();
}

Future<void> _ouvrirReglages(WidgetTester tester) async {
  await _presser(
    tester,
    find.byWidgetPredicate(
      (Widget w) => w is MenuActions && (w.objet ?? '').contains('An-Nour'),
    ),
  );
  await _presser(tester, find.text(t.admin.groupes.reglagesClasse.action).last);
}

Future<void> _ouvrirGenre(WidgetTester tester) async {
  await _ouvrirReglages(tester);
  await _presser(
    tester,
    find.byKey(const ValueKey<String>('reglages-modifier-genre')),
  );
}

Future<void> _genre(WidgetTester tester, _Montage m) async {
  await _monterClasses(tester, m);
  await _ouvrirGenre(tester);
}

Future<void> _genreRefus(WidgetTester tester, _Montage m) async {
  await _monterClasses(
    tester,
    m,
    refus: const CreneauRefuse(MotifRefusCreneau.mixteTranche),
  );
  await _ouvrirGenre(tester);
  final r = t.admin.groupes.reglagesClasse;
  await _presser(
    tester,
    find.byKey(const ValueKey<String>('reglages-genre-mixte')),
  );
  await tester.enterText(
    find.byKey(const ValueKey<String>('reglages-motif')),
    m.direction == TextDirection.rtl ? 'تجربة' : 'Essai de mixité',
  );
  await tester.pumpAndSettle();
  await _presser(tester, find.text(r.envoyerGenre).last);
}

void main() {
  group(
    'Capture : MIX-S1, genre et mixite d\'une Classe',
    skip: sautSansCapture,
    () {
      setUpAll(() async {
        await chargerPolicesDuDepot();
        await LocaleSettings.setLocale(AppLocale.ar);
        await LocaleSettings.setLocale(AppLocale.en);
        await LocaleSettings.setLocale(AppLocale.fr);
      });
      tearDown(() {
        poserMonHorlogePourTest(null);
        poserHorlogeCreneauxPourTest(null);
        viderFuseauxLusPourTest();
      });

      final List<
        (String, double, double, Future<void> Function(WidgetTester, _Montage))
      >
      ecrans =
          <
            (
              String,
              double,
              double,
              Future<void> Function(WidgetTester, _Montage),
            )
          >[
            ('genre', 1500, 1100, _genre),
            ('genre_refus', 1700, 1200, _genreRefus),
          ];

      for (final (
            String nom,
            double h390,
            double h1440,
            Future<void> Function(WidgetTester, _Montage) monter,
          )
          in ecrans) {
        for (final double largeur in <double>[390, 1440]) {
          for (final bool arabe in <bool>[false, true]) {
            final String fichier =
                'mix_s1_${nom}_${largeur.toInt()}_${arabe ? 'ar' : 'fr'}';
            testWidgets(fichier, (WidgetTester tester) async {
              LocaleSettings.setLocaleSync(arabe ? AppLocale.ar : AppLocale.fr);
              addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
              masquerRubanDebug();
              await monter(tester, (
                theme: ThemeMode.light,
                direction: arabe ? TextDirection.rtl : TextDirection.ltr,
                taille: Size(largeur, largeur > 600 ? h1440 : h390),
              ));
              await stabiliser(tester);
              debugPrint('PNG ${await capturerVue(tester, fichier)}');
            });
          }
        }
      }
    },
  );
}
