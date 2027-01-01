// CLASSE-ET-PAIEMENT B (directeur, 31/12/2026) : « 55 $ a payer pour Maryam »,
// la meme phrase et le meme bouton partout ; rien pour qui ne paie pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/paiements_attendus.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/port_veille.dart';
import 'package:rewayah_academy/core/fraicheur/veille_fraicheur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/acces_finance/bandeau_paiement_attendu.dart';
import 'package:rewayah_academy/features/admin_groupes/paiements_classe.dart';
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

Map<String, Object?> _eleve(
  String id,
  String etat,
  int mineur, {
  required bool eteint,
}) => <String, Object?>{
  'eleveId': id,
  'prenom': 'Maryam',
  'etat': etat,
  'eteint': eteint,
  'montant': <String, Object?>{'mineur': mineur, 'devise': 'USD'},
};

void main() {
  Future<String> classe(WidgetTester tester, List<Object?> lignes) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sansPersonneConnectee(),
          portPaiementsAttendusProvider.overrideWithValue(
            PaiementsAttendusSupabase(
              (String _, Map<String, dynamic>? _) async => lignes,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: const Scaffold(body: PaiementsClasse(classeId: 'c1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester
        .widgetList<RichText>(find.byType(RichText))
        .map((RichText r) => r.text.toPlainText())
        .join(' | ')
        .replaceAll('\u00a0', ' ');
  }

  testWidgets('la direction : paiement eteint, la dette reste au dossier', (
    WidgetTester tester,
  ) async {
    final String lu = await classe(tester, <Object?>[
      _eleve('e1', 'exonere', 3300, eteint: true),
      _eleve('e2', 'exonere', 0, eteint: true),
    ]);
    expect(lu, contains('Paiement éteint pour cette classe.'));
    expect(lu, contains(r'33 $ restent dus au dossier'));
    expect(lu, contains('Rien à payer'));
    expect(lu, isNot(contains('à jour')));
  });

  // PAYER-DES-LE-PLACEMENT (directeur, 01/01/2027) : a l'affectation, une
  // information ; l'enseignant s'affecte sans attendre le paiement.
  testWidgets('a l affectation : ce qui n est pas encore paye, en une phrase', (
    WidgetTester tester,
  ) async {
    Future<Finder> phrase(List<Object?> lignes) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sansPersonneConnectee(),
            portPaiementsAttendusProvider.overrideWithValue(
              PaiementsAttendusSupabase(
                (String _, Map<String, dynamic>? _) async => lignes,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            home: const Scaffold(body: PaiementsPasEncoreRecus(classeId: 'c1')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return find.byKey(const ValueKey<String>('affecter-pas-encore-payes'));
    }

    final Finder du = await phrase(<Object?>[
      _eleve('e1', 'a_payer', 4000, eteint: false),
      _eleve('e2', 'paye', 0, eteint: false),
      _eleve('e3', 'a_payer', 5500, eteint: false),
    ]);
    expect(
      tester.widget<Text>(du).data!.replaceAll('\u00a0', ' '),
      startsWith(r'95 $ pas encore payés'),
    );
    expect(
      await phrase(<Object?>[_eleve('e1', 'paye', 0, eteint: false)]),
      findsNothing,
    );
  });

  testWidgets('la direction : classe sans enseignant, jamais « À jour »', (
    WidgetTester tester,
  ) async {
    final String lu = await classe(tester, <Object?>[
      _eleve('e1', 'pas_encore', 0, eteint: false),
      _eleve('e2', 'exonere', 0, eteint: false),
    ]);
    expect(lu, contains('Pas encore demandé'));
    expect(lu.toLowerCase(), isNot(contains('à jour')));
  });

  test('la veille relit ce qui reste a payer', () async {
    int lectures = 0;
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        sansPersonneConnectee(),
        portPaiementsAttendusProvider.overrideWithValue(
          PaiementsAttendusSupabase((String _, Map<String, dynamic>? _) async {
            lectures++;
            return <Object?>[];
          }),
        ),
      ],
    );
    addTearDown(c.dispose);
    final Map<FamilleLecture, List<void Function(Ref)>> veillees =
        lecturesVeillees;
    for (final FamilleLecture famille in <FamilleLecture>[
      FamilleLecture.classes,
      FamilleLecture.notifications,
    ]) {
      await c.read(paiementsAttendusProvider.future);
      final int avant = lectures;
      c.listen(paiementsAttendusProvider, (_, _) {});
      final Ref ref = c.read(Provider<Ref>((Ref ref) => ref));
      for (final void Function(Ref) relire in veillees[famille]!) {
        relire(ref);
      }
      await c.read(paiementsAttendusProvider.future);
      expect(lectures, greaterThan(avant), reason: famille.name);
    }
  });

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
