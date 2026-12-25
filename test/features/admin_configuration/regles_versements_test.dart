// Configuration > Regles, la section « Versements aux enseignants » : tout est
// eteint et sans plafond tant que la direction ne l'a pas change ; un
// interrupteur montre son attente ; un plafond se saisit dans la devise de
// reference et s'ecrit en unite mineure, dans les bornes du serveur. Absente
// d'un serveur d'avant le lot et de la version des magasins.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Request, Response;
import 'package:http/testing.dart' show MockClient;
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/capacites/port_versement_ordres.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/widgets/setting_row.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_page.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_versements.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

import '../../support/harnais.dart';

/// `app_config` en memoire.
class _Config implements ServiceConfiguration {
  _Config(this.valeurs);

  final Map<String, Object?> valeurs;
  final List<(String, Object)> ecritures = <(String, Object)>[];
  Object? refus;
  Completer<void>? attente;

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles) ValeurConfig(cle: c, valeur: valeurs[c]),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async {
    ecritures.add((cle, valeur));
    await attente?.future;
    final Object? r = refus;
    if (r != null) Error.throwWithStackTrace(r, StackTrace.current);
    valeurs[cle] = valeur;
  }
}

/// Ce que rend un serveur a jour, rien d'allume, aucun plafond.
Map<String, Object?> _eteint() => <String, Object?>{
  cleDeviseReference: 'USD',
  for (final String c in clesVersementsActifs) c: false,
};

const Key _section = ValueKey<String>('regles-versements');
const Key _unitaire = ValueKey<String>(
  'regles-versement.plafond_unitaire_mineur',
);

Future<void> _monter(
  WidgetTester tester,
  _Config config, {
  Size taille = const Size(390, 4000),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    hote(
      const ReglesPage(),
      surcharges: <Override>[
        serviceConfigurationProvider.overrideWithValue(config),
        peutReglerPolitiqueKycProvider.overrideWithValue(false),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Finder _dans(Key ligne, Finder f) =>
    find.descendant(of: find.byKey(ligne), matching: f);

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _poser(WidgetTester tester, String montant) async {
  await _toucher(tester, find.byKey(_unitaire));
  await tester.enterText(
    find.byKey(FeuillePlafondVersement.cleMontant),
    montant,
  );
  await tester.pump();
  await _toucher(tester, find.byKey(FeuillePlafondVersement.cleEnvoyer));
}

void main() {
  final r = t.admin.regles.versements;
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  test('les cles sont celles que la migration pose et verifie', () {
    final String sql = File(
      'supabase/migrations/20261226390520_versements_ordres_01.sql',
    ).readAsStringSync();
    final String voies = RegExp(r'SELECT ARRAY\[([^\]]+)\]')
        .firstMatch(sql)!
        .group(1)!;
    expect(clesVersementsActifs, <String>[
      for (final String v in voies.split(', '))
        'versement.${v.replaceAll("'", '')}_actif',
    ]);
    expect(clesVersementsActifs, <String>[
      for (final VoieVersement v in VoieVersement.values)
        'versement.${v.name}_actif',
    ]);
    for (final String c in clesPlafondsVersement) {
      expect(sql, contains("'$c'"));
    }
    expect(
      clesRegles,
      containsAll(<String>[...clesVersementsActifs, ...clesPlafondsVersement]),
    );
  });

  test('vers le serveur : un plafond cree sa ligne s il n en a pas, un '
      'interrupteur change la sienne', () async {
    final List<Request> requetes = <Request>[];
    final SupabaseClient client = SupabaseClient(
      'https://local.invalid',
      'cle',
      httpClient: MockClient((Request r) async {
        requetes.add(r);
        return Response('', HttpStatus.noContent, request: r);
      }),
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    final ServiceConfiguration service = ServiceConfigurationSupabase(client);
    await service.ecrire(clePlafondVersementsJour, 50000);
    await service.ecrire('versement.wise_actif', true);
    final [Request plafond, Request bouton] = requetes;
    expect(plafond.method, 'POST');
    expect(plafond.headers['Prefer'], contains('merge-duplicates'));
    expect(jsonDecode(plafond.body), <String, Object?>{
      'key': 'versement.plafond_jour_mineur',
      'value': 50000,
      'updated_by': null,
    });
    expect(bouton.method, 'PATCH');
    expect(bouton.url.queryParameters['key'], 'eq.versement.wise_actif');
    expect(jsonDecode(bouton.body), <String, Object?>{
      'value': true,
      'updated_by': null,
    });
  });

  testWidgets('au depart : cinq interrupteurs eteints, deux plafonds a poser, '
      'et la phrase qui dit que rien ne se prepare', (tester) async {
    await _monter(tester, _Config(_eteint()));
    expect(find.byKey(_section), findsOneWidget);
    for (final VoieVersement v in VoieVersement.values) {
      final Finder ligne = find.byKey(cleInterrupteurVersement(v));
      expect(ligne, findsOneWidget, reason: v.name);
      expect(
        tester
            .widget<Switch>(
              _dans(cleInterrupteurVersement(v), find.byType(Switch)),
            )
            .value,
        isFalse,
        reason: v.name,
      );
    }
    expect(find.text(r.aPoser), findsNWidgets(2));
    expect(find.text(r.sansPlafond), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un serveur d avant le lot : rien n est montre', (tester) async {
    await _monter(tester, _Config(<String, Object?>{'session_duration': 60}));
    expect(find.byKey(_section), findsNothing);
    expect(find.text(t.admin.regles.dureeSeance), findsOneWidget);
    // Une seule cle absente : le serveur n'est pas complet, rien non plus.
    await _monter(
      tester,
      _Config(_eteint()..remove(clesVersementsActifs.last)),
    );
    expect(find.byKey(_section), findsNothing);
  });

  testWidgets('la version des magasins ne montre aucun reglage d argent', (
    tester,
  ) async {
    VersionMagasin.poserPourEssai(active: true);
    addTearDown(VersionMagasin.poserPourEssai);
    await _monter(tester, _Config(_eteint()));
    expect(find.byKey(_section), findsNothing);
  });

  testWidgets('allumer un prestataire : un booleen sous sa cle, l attente se '
      'voit, un second toucher n ecrit pas', (tester) async {
    final _Config config = _Config(_eteint())..attente = Completer<void>();
    await _monter(tester, config);
    final Key verto = cleInterrupteurVersement(VoieVersement.verto);
    final Finder bouton = _dans(verto, find.byType(Switch));
    await tester.ensureVisible(bouton);
    await tester.pump();
    await tester.tap(bouton);
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      tester.widget<SettingRow>(_dans(verto, find.byType(SettingRow))).enCours,
      isTrue,
    );
    await tester.tap(bouton, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    config.attente!.complete();
    await tester.pumpAndSettle();
    expect(config.ecritures, <(String, Object)>[
      ('versement.verto_actif', true),
    ]);
    expect(tester.widget<Switch>(bouton).value, isTrue);
    expect(
      tester.widget<SettingRow>(_dans(verto, find.byType(SettingRow))).enCours,
      isFalse,
    );
  });

  testWidgets('un interrupteur refuse : la phrase, et il reste eteint', (
    tester,
  ) async {
    final _Config config = _Config(_eteint())..refus = Exception('refus');
    await _monter(tester, config);
    final Key wise = cleInterrupteurVersement(VoieVersement.wise);
    await _toucher(tester, _dans(wise, find.byType(Switch)));
    expect(
      find.text(t.admin.regles.erreurEcriture(message: 'refus')),
      findsOneWidget,
    );
    expect(
      tester.widget<Switch>(_dans(wise, find.byType(Switch))).value,
      isFalse,
    );
  });

  testWidgets('un plafond se saisit dans la devise et s ecrit en centimes', (
    tester,
  ) async {
    final _Config config = _Config(_eteint());
    await _monter(tester, config);
    await _poser(tester, '250,50');
    expect(config.ecritures, <(String, Object)>[(clePlafondVersement, 25050)]);
    expect(find.byKey(FeuillePlafondVersement.cleEnvoyer), findsNothing);
    expect(
      find.text(formaterMontant(const Montant(25050, 'USD'))),
      findsOneWidget,
    );
    // Il en manque encore un : la phrase reste.
    expect(find.text(r.aPoser), findsOneWidget);
    expect(find.text(r.sansPlafond), findsOneWidget);
    // La valeur posee se relit telle qu'on la saisit.
    await _toucher(tester, find.byKey(_unitaire));
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byType(FeuillePlafondVersement),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      '250,50',
    );
  });

  testWidgets('hors des bornes du serveur, vide ou illisible : rien ne part, '
      'la phrase dit les bornes', (tester) async {
    final _Config config = _Config(_eteint());
    await _monter(tester, config);
    final String bornes = t.admin.regles.paie.refusPlafond(
      min: formaterMontant(const Montant(100, 'USD')),
      max: formaterMontant(const Montant(10000000, 'USD')),
    );
    for (final String saisie in <String>[
      '',
      '0,99',
      '100000,01',
      '-5',
      'abc',
    ]) {
      await _poser(tester, saisie);
      expect(find.text(bornes), findsOneWidget, reason: saisie);
      Navigator.of(tester.element(find.byType(FeuillePlafondVersement))).pop();
      await tester.pumpAndSettle();
    }
    expect(config.ecritures, isEmpty);
    // Les bornes elles-memes passent.
    await _poser(tester, '1');
    await _poser(tester, '100000');
    expect(config.ecritures, <(String, Object)>[
      (clePlafondVersement, 100),
      (clePlafondVersement, 10000000),
    ]);
  });

  testWidgets('un plafond refuse : la feuille reste ouverte avec la cause', (
    tester,
  ) async {
    final _Config config = _Config(_eteint())..refus = Exception('refus');
    await _monter(tester, config);
    await _poser(tester, '100');
    expect(
      find.text(t.admin.regles.erreurEcriture(message: 'refus')),
      findsOneWidget,
    );
    expect(find.byKey(FeuillePlafondVersement.cleEnvoyer), findsOneWidget);
    expect(find.text(r.aPoser), findsNWidgets(2));
  });
}
