// Un mois en pause ne se paie pas : ce que la famille lit (Foyer, Finances,
// acces, notification) et ce que la direction lit avant son geste. Les finances
// passent par le vrai lecteur de la reponse du serveur, avec et sans la cle
// « pause » (l'application doit marcher contre la base d'avant).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/calendrier/libelles_calendrier.dart';
import 'package:rewayah_academy/core/calendrier/port_calendrier.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/pause_finances.dart';
import 'package:rewayah_academy/core/finance/periode_a_financer.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;
import 'package:rewayah_academy/features/admin_pedagogie_calendrier/feuille_exception_pause.dart'
    show cleArgentExceptionPause;
import 'package:rewayah_academy/features/foyer/fiche/acces_page.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/finances_foyer.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../support/calendrier_pauses_faux.dart';
import '../../support/monter_admin_demo.dart';
import '../../support/pause_facture.dart';

const String _rien =
    'En pause du 1er janvier 2027 au 31 janvier 2027. '
    'Rien à payer pour ce mois, la place est gardée.';

FinancesProfil _de(String id, {bool baseDAvant = false}) =>
    financesPause(baseDAvant: baseDAvant)
        .firstWhere((FinancesProfil p) => p.profilId == id);

/// La phrase lue par la famille, par la vraie lecture d'une ligne : un parametre
/// que la lecture ecarte ne se verrait pas autrement.
String _avis(Map<String, dynamic> params) =>
    notificationDepuis(<String, dynamic>{
      'id': 'n1',
      'evenement': 'pause_repondue',
      'params': <String, dynamic>{
        'decision': 'acceptee',
        'mois': '2027-01',
        ...params,
      },
      'cree_le': '2027-01-12T10:00:00Z',
      'lu_le': null,
      'destination': '/tuteur',
    }, titrePour: contenuNotificationPour).titre;

Future<void> _attendre(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _direction(
  WidgetTester tester,
  FausPauses port,
  DateTime jour,
) async {
  await monterAdminDemo(
    tester,
    route: Routes.adminPedagogieCalendrier,
    taille: const Size(1280, 1600),
    plus: <Override>[
      portCalendrierDirectionProvider.overrideWithValue(
        FauxCalendrierDirection(),
      ),
      portPausesProvider.overrideWithValue(port),
      horlogeFormulairesProvider.overrideWithValue(() => jour),
    ],
  );
  await tester.tap(find.text(t.calendrier.sections.pauses));
  await _attendre(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() {
    VersionMagasin.poserPourEssai();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('la reponse du serveur', () {
    test(
      'en pause : rien a payer pour ce mois, le mois suivant se propose',
      () {
        final FinancesProfil f = _de(enPause);
        expect(messagePauseFinances(f), _rien);
        expect(aRecharger(f), isFalse);
        expect(resteAPayer(f), isTrue);
        expect(moisSuivantAPayer(f), 'février');
      },
    );

    test('la dette d avant se dit a cote et reste a payer', () {
      final FinancesProfil f = _de(enPauseAvecDette);
      expect(messagePauseFinances(f), startsWith('$_rien Il reste à payer '));
      expect(
        messagePauseFinances(f),
        endsWith("pour un mois d'avant la pause."),
      );
      expect(aRecharger(f), isTrue);
      expect(resteAPayer(f), isTrue);
    });

    test('mois deja paye : la phrase dit ou il passe', () {
      expect(
        messagePauseFinances(_de(pauseAVenir)),
        endsWith('La somme déjà payée sert pour mars 2027.'),
      );
    });

    test('sans pause, ou base d avant : aucune phrase, rien ne change', () {
      expect(messagePauseFinances(_de(sansPause)), isNull);
      for (final FinancesProfil f in financesPause(baseDAvant: true)) {
        expect(f.pause, isNull);
        expect(messagePauseFinances(f), isNull);
      }
      expect(aRecharger(_de(enPause, baseDAvant: true)), isTrue);
    });

    test('version des magasins : jamais un mot d argent', () {
      VersionMagasin.poserPourEssai(active: true);
      expect(
        messagePauseFinances(_de(enPauseAvecDette)),
        'En pause du 1er janvier 2027 au 31 janvier 2027. La place est gardée.',
      );
      expect(
        _avis(<String, dynamic>{'mois_du': true, 'reporte': '2027-02'}),
        endsWith('Votre place est gardée.'),
      );
    });

    for (final AppLocale langue in <AppLocale>[AppLocale.en, AppLocale.ar]) {
      test('chaque phrase existe en ${langue.languageCode}', () async {
        final String fr = messagePauseFinances(_de(enPauseAvecDette))!;
        await LocaleSettings.setLocale(langue);
        final String dit = messagePauseFinances(_de(enPauseAvecDette))!;
        expect(dit, isNot(fr));
        expect(dit, contains('55'));
        expect(dit, isNot(contains('{')));
      });
    }
  });

  group('la famille', () {
    testWidgets('Foyer : la phrase par enfant, et payer seulement la dette', (
      WidgetTester tester,
    ) async {
      await monterFoyerPause(
        tester,
        Routes.tuteurFoyer,
        taille: const Size(390, 3200),
      );
      expect(find.byKey(BlocFinanceMembre.pauseKey), findsNWidgets(3));
      expect(find.text(_rien), findsOneWidget);
      expect(
        find.textContaining("pour un mois d'avant la pause"),
        findsOneWidget,
      );
      expect(find.byKey(FoyerPage.rechargerPourKey(enPause)), findsNothing);
      expect(
        find.byKey(FoyerPage.rechargerPourKey(enPauseAvecDette)),
        findsOneWidget,
      );
    });

    testWidgets('Finances : le bandeau, puis le mois payable suivant', (
      WidgetTester tester,
    ) async {
      await monterFoyerPause(
        tester,
        Routes.ficheEleveSousPage(enPause, 'finances'),
        taille: const Size(390, 2400),
      );
      expect(find.byKey(FinancesElevePage.bandeauKey), findsOneWidget);
      expect(find.text(_rien), findsOneWidget);
      expect(find.byKey(FinancesElevePage.periodeKey), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(FinancesElevePage.rechargerKey),
          matching: find.textContaining('février'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Accès : la pause se dit sur la fiche et dans le Compte', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monterFoyerPause(
        tester,
        Routes.ficheEleveSousPage(enPause, 'acces'),
        taille: const Size(390, 2400),
      );
      expect(find.byKey(AccesElevePage.bandeauPauseKey), findsOneWidget);
      expect(find.text(_rien), findsOneWidget);
      routeur.go(Routes.compteTuteurSousPage('acces'));
      for (int i = 0; i < 4; i++) {
        await _attendre(tester);
      }
      expect(find.text(_rien), findsOneWidget);
      expect(find.text(t.argent.etat.pause), findsNWidgets(2));
    });

    testWidgets('base d avant : le Foyer s ouvre comme aujourd hui', (
      WidgetTester tester,
    ) async {
      await monterFoyerPause(
        tester,
        Routes.tuteurFoyer,
        taille: const Size(390, 3200),
        baseDAvant: true,
      );
      expect(find.byKey(BlocFinanceMembre.pauseKey), findsNothing);
      expect(find.byKey(FoyerPage.rechargerPourKey(enPause)), findsOneWidget);
    });
  });

  group('la notification', () {
    test('mois a venir : il ne se paie pas', () {
      expect(
        _avis(<String, dynamic>{'mois_du': false, 'prenom': 'Mariam'}),
        endsWith('Sa place est gardée. Vous ne payez pas un mois de pause.'),
      );
    });

    test('mois deja paye : ou il passe', () {
      expect(
        _avis(<String, dynamic>{'mois_du': false, 'reporte': '2027-02'}),
        endsWith('La somme déjà payée sert pour février 2027.'),
      );
    });

    test('exception accordee le mois commence : ses dates, le mois du', () {
      expect(
        _avis(<String, dynamic>{
          'mois_du': true,
          'type': 'exception',
          'debut': '2027-01-12',
          'fin': '2027-02-28',
          'prenom': 'Mariam',
        }),
        'Une pause de Mariam est accordée, du 12 janvier 2027 au '
        '28 février 2027. Sa place est gardée. '
        'Le mois de janvier 2027 est commencé\u00a0: il reste dû.',
      );
    });

    test('base d avant : aucune phrase d argent', () {
      expect(
        _avis(<String, dynamic>{'prenom': 'Mariam'}),
        endsWith('Sa place est gardée.'),
      );
    });
  });

  group('la direction, avant son geste', () {
    test('les refus du serveur se disent en clair', () {
      expect(
        messageRefusDecisionPause(
          motifRefusPause(code: '22023', message: 'pause_fin_de_mois'),
        ),
        t.calendrier.pauses.refus.finDeMois,
      );
      expect(
        messageRefusDecisionPause(
          motifRefusPause(
            code: '22023',
            message: 'pause_avance_plusieurs_mois',
          ),
        ),
        t.calendrier.pauses.refus.avancePlusieursMois,
      );
    });

    for (final bool regle in <bool>[true, false]) {
      testWidgets('pause d exception, regle en service : $regle', (
        WidgetTester tester,
      ) async {
        await _direction(
          tester,
          FausPauses(file: filePauseServeur(regle: regle)),
          DateTime(2027, 1, 12),
        );
        await tester.tap(find.byKey(const ValueKey<String>('pause-exception')));
        await _attendre(tester);
        final String phrase = tester
            .widget<Text>(find.byKey(cleArgentExceptionPause))
            .data!;
        expect(phrase, startsWith(t.calendrier.pauses.moisDu));
        expect(
          phrase.contains(t.calendrier.pauses.moisSuivantsNonPayes),
          regle,
        );
      });
    }

    // Le jour de l'academie vient du serveur ; celui de l'appareil ne sert que
    // si le serveur ne le dit pas.
    final p = t.calendrier.pauses;
    for (final (
          String nom,
          DateTime jour,
          bool regle,
          Map<String, Object?> demande,
          String? phrase,
          bool accepter,
        )
        in <(String, DateTime, bool, Map<String, Object?>, String?, bool)>[
          (
            'mois a venir',
            DateTime(2027, 1, 12),
            true,
            <String, Object?>{'mois_commence': false},
            p.moisDemandeNonPaye,
            true,
          ),
          (
            'mois a venir, deja paye',
            DateTime(2027, 1, 12),
            true,
            <String, Object?>{'mois_commence': false, 'mois_paye': true},
            p.moisDemandeDejaPaye,
            true,
          ),
          (
            'mois a venir, un mois d avant impaye',
            DateTime(2027, 1, 12),
            true,
            <String, Object?>{'mois_commence': false, 'dette_avant': true},
            '${p.moisDemandeNonPaye} ${p.detteAvant}',
            true,
          ),
          (
            'mois a venir, serveur d avant',
            DateTime(2027, 1, 12),
            false,
            <String, Object?>{},
            null,
            true,
          ),
          (
            'le 1er a l academie, la veille sur l appareil',
            DateTime(2027, 1, 31),
            true,
            <String, Object?>{'mois_commence': true, 'mois_paye': true},
            p.refus.debutPasse,
            false,
          ),
          (
            'le 1er sur l appareil, la veille a l academie',
            DateTime(2027, 2),
            true,
            <String, Object?>{'mois_commence': false},
            p.moisDemandeNonPaye,
            true,
          ),
          (
            'le 1er, serveur d avant',
            DateTime(2027, 2),
            false,
            <String, Object?>{},
            p.refus.debutPasse,
            false,
          ),
        ]) {
      testWidgets('demande : $nom', (WidgetTester tester) async {
        await _direction(
          tester,
          FausPauses(
            file: filePauseServeur(regle: regle, demande: demande),
          ),
          jour,
        );
        await tester.tap(find.text('Mariam Benali').first);
        await _attendre(tester);
        final Finder argent = find.byKey(
          const ValueKey<String>('pause-decision-argent'),
        );
        if (phrase == null) {
          expect(argent, findsNothing);
        } else {
          expect(tester.widget<Text>(argent).data, phrase);
        }
        expect(
          find.byKey(const ValueKey<String>('pause-accepter')),
          accepter ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('pause-refuser')),
          findsOneWidget,
        );
      });
    }
  });
}
