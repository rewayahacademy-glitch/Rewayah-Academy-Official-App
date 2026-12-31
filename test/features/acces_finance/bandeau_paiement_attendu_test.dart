// CLASSE-ET-PAIEMENT B (directeur, 31/12/2026) : « 55 $ a payer pour Maryam »,
// la meme phrase et le meme bouton partout ; rien pour qui ne paie pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/paiements_attendus.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/acces_finance/bandeau_paiement_attendu.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/harnais.dart';

Map<String, Object?> _ligne({String? limite, bool ferme = false}) =>
    <String, Object?>{
      'eleveId': 'e1',
      'prenom': 'Maryam',
      'montant': <String, Object?>{'mineur': 5500, 'devise': 'USD'},
      'mois': <String>['2026-12-01'],
      'limite': limite,
      'ferme': ferme,
    };

void main() {
  Future<void> monter(
    WidgetTester tester,
    Future<Object?> Function() rpc, {
    String? prenom = 'Maryam',
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sansPersonneConnectee(),
          portPaiementsAttendusProvider.overrideWithValue(
            PaiementsAttendusSupabase((String _, Map<String, dynamic>? _) {
              return rpc();
            }),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: Scaffold(
            body: BandeauPaiementAttendu(eleveId: 'e1', prenom: prenom),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String lu(WidgetTester tester) => tester
      .widgetList<RichText>(find.byType(RichText))
      .map((RichText r) => r.text.toPlainText())
      .join(' | ')
      .replaceAll('\u00a0', ' ');

  testWidgets('combien, pour qui, quel mois, et le bouton', (
    WidgetTester tester,
  ) async {
    await monter(tester, () async => <Object?>[_ligne()]);
    expect(lu(tester), contains(r'55 $ à payer pour Maryam'));
    expect(lu(tester), contains('décembre'));
    expect(lu(tester), contains(r'Payer 55 $'));
    expect(lu(tester), isNot(contains('avant le')));
  });

  testWidgets('avec une date limite, puis l entree fermee', (
    WidgetTester tester,
  ) async {
    await monter(
      tester,
      () async => <Object?>[_ligne(limite: '2027-01-03T12:00:00Z')],
    );
    expect(lu(tester), contains('avant le 3 janvier 2027'));
    await tester.pumpWidget(const SizedBox());
    await monter(tester, () async => <Object?>[_ligne(ferme: true)]);
    expect(lu(tester), contains(t.argent.attendu.ferme));
  });

  testWidgets('un enfant ou le second adulte : le serveur refuse, rien ne se '
      'montre', (WidgetTester tester) async {
    await monter(
      tester,
      () => Future<Object?>.error(
        const PostgrestException(message: 'reserve', code: '42501'),
      ),
    );
    expect(find.byKey(BandeauPaiementAttendu.cle), findsNothing);
  });
}
