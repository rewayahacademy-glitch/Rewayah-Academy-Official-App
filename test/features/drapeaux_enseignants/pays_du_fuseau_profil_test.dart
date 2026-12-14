// DRAPEAUX-ENSEIGNANTS (directeur, 03/12/2026, vers 21 h 40 UTC) : « se
// limiter a un seul pays (celui du fuseau horaire du user) », le drapeau
// « dans les details des profils », jamais sur les avatars.
//
// 1. La table embarquee fuseau -> pays (`zone.tab`, puis les anciens noms dont
//    la cible ne sert qu'un pays) : Europe/Paris donne la France, UTC rien.
// 2. Chaque pays de la table a son nom (fr, ar) et son drapeau embarque.
// 3. La page « Informations personnelles » (profil de chacun pour lui-meme)
//    ecrit le pays du fuseau, drapeau a cote du nom ; aucun pays sans fuseau,
//    pour un fuseau generique, pendant la lecture ou apres un echec.
// 4. Garde de source : `PaysEnseignant.duFuseau` n'est pose que dans un ecran
//    de detail de profil, jamais dans l'avatar commun.
//
// Donnees fictives.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/fuseaux_iana_pays.dart';
import 'package:rewayah_academy/core/i18n/pays_du_fuseau.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/widgets/pays_enseignant.dart';
import 'package:rewayah_academy/features/compte/donnees_compte.dart';
import 'package:rewayah_academy/features/compte/informations_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

/// L'identite du titulaire, fictive.
class _Identite implements PortIdentiteTitulaire {
  @override
  Future<IdentiteTitulaire> lire() async => const IdentiteTitulaire(
    prenom: 'Mariam',
    nom: 'Exemple',
    courriel: 'titulaire@test.invalid',
    methodeConnexion: MethodeConnexion.lienCourriel,
    statut: AccountStatus.active,
  );

  @override
  Future<void> modifier({String? prenom, String? nom}) async {}
}

MonHorloge _horloge(String? fuseau) => MonHorloge(
  maintenantServeur: DateTime.utc(2026, 12, 3, 9),
  moi: fuseau == null
      ? null
      : FuseauVu(fuseau: fuseau, decalage: const Duration(hours: 1)),
);

List<Override> _surcharges(FutureOr<MonHorloge?> Function() horloge) =>
    <Override>[
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(
          const SessionState(
            resolue: true,
            role: AppRole.guardian,
            profileId: 'tuteur-1',
            accountStatus: AccountStatus.active,
            lectureProfil: LectureProfil.presente,
          ),
        ),
      ),
      serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      portIdentiteTitulaireProvider.overrideWithValue(_Identite()),
      peutModifierMonIdentiteProvider.overrideWith((Ref _) async => false),
      monHorlogeProvider.overrideWith((Ref _) async => await horloge()),
    ];

Future<void> _monter(
  WidgetTester tester,
  FutureOr<MonHorloge?> Function() horloge,
) async {
  fixerVueCapture(tester, const Size(390, 1200), 1);
  await tester.pumpWidget(
    hote(const InformationsComptePage(), surcharges: _surcharges(horloge)),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    poserMonHorlogePourTest(null);
  });

  group('La table fuseau -> pays', () {
    test('un fuseau, son pays (zone.tab)', () {
      expect(paysDuFuseau('Europe/Paris'), 'FR');
      expect(paysDuFuseau('Europe/Monaco'), 'MC');
      expect(paysDuFuseau('Africa/Dakar'), 'SN');
      expect(paysDuFuseau('Africa/Conakry'), 'GN');
      expect(paysDuFuseau('Africa/Abidjan'), 'CI');
      expect(paysDuFuseau('Asia/Riyadh'), 'SA');
      expect(paysDuFuseau('Europe/London'), 'GB');
      expect(paysDuFuseau('America/Toronto'), 'CA');
      expect(paysDuFuseau('  Europe/Brussels '), 'BE');
    });

    test('un ancien nom dont la cible ne sert qu un pays', () {
      expect(paysDuFuseau('Asia/Calcutta'), 'IN');
      expect(paysDuFuseau('Europe/Kiev'), 'UA');
      expect(paysDuFuseau('US/Eastern'), 'US');
    });

    test('aucun pays : absent, generique, partage ou inconnu', () {
      for (final String? fuseau in <String?>[
        null,
        '',
        '   ',
        'UTC',
        'Etc/UTC',
        'Etc/GMT',
        'Etc/GMT+1',
        'GMT',
        // Ancien nom d'un fuseau qui sert le Canada et les Bahamas.
        'America/Montreal',
        // Ancien nom d'un fuseau qui sert le Royaume-Uni et trois iles.
        'Europe/Belfast',
        'Atlantic/Jan_Mayen',
        'Lune/Base',
      ]) {
        expect(paysDuFuseau(fuseau), isNull, reason: '$fuseau');
      }
    });

    test('chaque pays de la table a son nom et son drapeau embarque', () {
      for (final MapEntry<String, String> e in paysDesFuseaux.entries) {
        expect(paysDuCode(e.value), isNotNull, reason: e.key);
        expect(PaysEnseignant.aUnDrapeau(e.value), isTrue, reason: e.key);
      }
    });

    test('l indicatif WhatsApp garde sa liste courte', () {
      expect(
        paysPourIndicatif(locale: const Locale('fr'), fuseau: 'Pacific/Fiji'),
        isNull,
      );
      expect(
        paysPourIndicatif(locale: const Locale('fr'), fuseau: 'Europe/Paris'),
        'FR',
      );
    });
  });

  group('Informations personnelles : le pays du fuseau', () {
    testWidgets('Europe/Paris : « Pays », le drapeau a cote de « France »', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await _monter(tester, () => _horloge('Europe/Paris'));
      await tester.pumpAndSettle();
      expect(find.byKey(InformationsComptePage.paysKey), findsOneWidget);
      expect(find.text(t.compte.tuteur.pageInformations.pays), findsOneWidget);
      expect(find.text(nomDuPays('FR')), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(
            RegExp.escape(t.enseignant.pays.semantique(pays: nomDuPays('FR'))),
          ),
        ),
        findsOneWidget,
      );
      h.dispose();
    });

    testWidgets('en arabe, le nom du pays en arabe', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      await _monter(tester, () => _horloge('Africa/Dakar'));
      expect(find.text(nomDuPays('SN')), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
    });

    for (final (String cas, FutureOr<MonHorloge?> Function() horloge)
        in <(String, FutureOr<MonHorloge?> Function())>[
          ('sans fuseau', () => _horloge(null)),
          ('fuseau generique (UTC)', () => _horloge('UTC')),
          (
            'fuseau partage (America/Montreal)',
            () => _horloge('America/Montreal'),
          ),
          ('lecture en echec', () => throw StateError('hors ligne')),
        ]) {
      testWidgets('$cas : aucune ligne de pays, aucun drapeau', (
        WidgetTester tester,
      ) async {
        await _monter(tester, horloge);
        expect(find.byKey(InformationsComptePage.paysKey), findsNothing);
        expect(find.byKey(PaysEnseignant.drapeauKey), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('lecture en cours : aucune ligne de pays', (
      WidgetTester tester,
    ) async {
      final Completer<MonHorloge?> jamais = Completer<MonHorloge?>();
      await _monter(tester, () => jamais.future);
      expect(find.byKey(InformationsComptePage.paysKey), findsNothing);
    });
  });

  group('Garde : le pays du fuseau seulement dans un detail de profil', () {
    // Les ecrans de detail de profil autorises. Tout nouvel usage s'ajoute ici
    // avec son motif ; jamais l'avatar commun, une liste ou une carte.
    const Set<String> autorises = <String>{
      // Le composant lui-meme.
      'lib/core/widgets/pays_enseignant.dart',
      'lib/features/compte/informations_page.dart',
      // NOS-ENSEIGNANTS : la fiche d'une personne (detail de profil).
      'lib/features/nos_enseignants/fiche_enseignant_vitrine_page.dart',
      // NOS-ENSEIGNANTS (directeur, 12/12/2026, amendement du 03/12) : la ligne
      // de legende de la liste, avant les langues ; jamais sur l'avatar.
      'lib/features/nos_enseignants/nos_enseignants_page.dart',
      // GESTION-ELEVES LOT 3B (ligne 12) : la tete du dossier d'un eleve
      // (detail), seulement quand le fuseau de la famille est confirme.
      'lib/features/admin_personnes/dossier/tete_dossier.dart',
      // La galerie de developpement (derriere GALERIE, jamais en production).
      'lib/features/_dev/galerie/catalogue_galerie.dart',
    };

    // Tout le composant du pays (ses trois constructeurs) : seulement dans un
    // detail de profil. Decision du 03/12/2026 (21 h 40) : plus jamais sous
    // un avatar ni dans une liste ; les lignes ENS-PAYS-1 sous les noms sont
    // retirees. Tout nouvel usage s'ajoute ici avec son motif.
    const Set<String> detailsAutorises = <String>{
      ...autorises,
      // Le dossier d'un candidat (direction) : son pays de residence.
      'lib/features/admin_candidature/dossier_trois_etages.dart',
      // La carte de l'enseignant d'un suivi (famille, etape 4) : un seul
      // pays, la residence ; plus le pays d'origine.
      'lib/features/attente_classe/carte_enseignant_attente.dart',
    };

    test('PaysEnseignant n est monte que dans un detail de profil', () {
      final RegExp monte = RegExp(r'PaysEnseignant(\.(duFuseau|parCode))?\(');
      final List<String> usages = <String>[
        for (final FileSystemEntity f in Directory(
          'lib',
        ).listSync(recursive: true))
          if (f is File &&
              f.path.endsWith('.dart') &&
              monte.hasMatch(f.readAsStringSync()))
            f.path.replaceAll(r'\', '/'),
      ]..sort();
      expect(usages.toSet().difference(detailsAutorises), isEmpty);
    });

    test('PaysEnseignant.duFuseau n est pose que dans un detail', () {
      final List<String> usages = <String>[
        for (final FileSystemEntity f in Directory(
          'lib',
        ).listSync(recursive: true))
          if (f is File &&
              f.path.endsWith('.dart') &&
              f.readAsStringSync().contains('PaysEnseignant.duFuseau('))
            f.path.replaceAll(r'\', '/'),
      ]..sort();
      expect(usages.toSet().difference(autorises), isEmpty);
    });

    test('l avatar commun ne lit aucun fuseau ni drapeau', () {
      final String avatar = File('lib/core/widgets/avatar_nom.dart')
          .readAsStringSync();
      expect(avatar.contains('duFuseau'), isFalse);
      expect(avatar.contains('paysDuFuseau'), isFalse);
      // Ni le composant du pays, ni un argument de pays (ENS-PAYS-1 retire).
      expect(avatar.contains('pays_enseignant.dart'), isFalse);
      expect(avatar.contains('PaysEnseignant('), isFalse);
      expect(avatar.contains('String? pays'), isFalse);
    });
  });

  // R3 : la page du profil avec sa ligne Pays, 390 et 1440, francais clair et
  // arabe sombre. Jamais sans CAPTURE_DIR.
  group('Capture : DRAPEAUX-ENSEIGNANTS', skip: sautSansCapture, () {
    for (final (String nom, AppLocale langue, ThemeMode theme, double l)
        in <(String, AppLocale, ThemeMode, double)>[
          ('informations_390_fr_clair', AppLocale.fr, ThemeMode.light, 390),
          ('informations_1440_fr_clair', AppLocale.fr, ThemeMode.light, 1440),
          ('informations_390_ar_sombre', AppLocale.ar, ThemeMode.dark, 390),
          ('informations_1440_ar_sombre', AppLocale.ar, ThemeMode.dark, 1440),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        fixerVueCapture(tester, Size(l, 900), 1);
        await tester.pumpWidget(
          hoteCapture(
            const InformationsComptePage(),
            surcharges: _surcharges(() => _horloge('Europe/Paris')),
            themeMode: theme,
          ),
        );
        await stabiliser(tester);
        // Le drapeau est une image embarquee : decodee avant la capture.
        await tester.runAsync(() async {
          for (final Element e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
        debugPrint(
          'PNG ${await capturerVue(tester, 'DRAPEAUX-ENSEIGNANTS/$nom')}',
        );
      });
    }
  });
}
