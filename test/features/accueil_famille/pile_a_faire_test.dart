// L2 (maquettes famille, accueil.html) : la pile « A faire » de l'Accueil de la
// famille. Ce que le test prouve : rien n'attend la famille, la pile
// disparait entiere (jamais un titre sans ligne) ; une alerte, un numero
// WhatsApp a donner, l'accord des visites a signer : la pile s'ouvre et son
// compteur ne compte que ce qui s'affiche ; aucune carte n'est perdue.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/consentements_supabase.dart'
    show accordsTitulaireProvider;
import 'package:rewayah_academy/core/dossier/whatsapp_famille.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/profil/service_acceptations.dart'
    show Acceptation;
import 'package:rewayah_academy/features/accueil_famille/ligne_whatsapp_famille.dart';
import 'package:rewayah_academy/features/accueil_famille/pile_a_faire.dart';

import '../../support/hote_theme.dart';

class _PortFamille implements PortWhatsappFamille {
  @override
  Future<EtatWhatsapp> lire() async =>
      (possible: true, numero: null, demandeLe: null);

  @override
  Future<void> definir(String numero) async {}
}

/// Les accords illisibles : l'invite d'accord ne dit rien qu'elle n'a pas lu.
Override _accordsIllisibles() => accordsTitulaireProvider.overrideWith(
  (Ref ref) => Future<List<Acceptation>>.error(StateError('illisible')),
);

void main() {
  const Key cleAlerte = ValueKey<String>('alerte-test');

  Future<void> monter(
    WidgetTester tester, {
    Widget? alerte,
    List<Override> surcharges = const <Override>[],
    Size vue = vueBureau,
    double echelle = 1,
  }) async {
    fixerVue(tester, vue);
    await tester.pumpWidget(
      hoteTheme(
        SingleChildScrollView(child: PileAFaire(alerte: alerte)),
        echelleTexte: echelle,
        surcharges: <Override>[_accordsIllisibles(), ...surcharges],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('rien a faire : la pile disparait entiere', (tester) async {
    await monter(tester);
    expect(find.byKey(PileAFaire.pileKey), findsNothing);
    expect(find.text(t.tuteur.accueil.aFaireTitre), findsNothing);
  });

  testWidgets('une alerte : titre, compteur a 1, alerte en tete', (
    tester,
  ) async {
    await monter(tester, alerte: const SizedBox(key: cleAlerte, height: 40));
    expect(find.byKey(PileAFaire.pileKey), findsOneWidget);
    expect(find.text(t.tuteur.accueil.aFaireTitre), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byKey(cleAlerte), findsOneWidget);
  });

  for (final (Size, double) cas in <(Size, double)>[
    (const Size(320, 700), 2),
    (vueBureau, 1),
  ]) {
    testWidgets('alerte et numero WhatsApp a donner : compteur a 2, les '
        'deux gestes presents (${cas.$1.width.toInt()} px, '
        'x${cas.$2.toInt()})', (tester) async {
      await monter(
        tester,
        alerte: const SizedBox(key: cleAlerte, height: 40),
        vue: cas.$1,
        echelle: cas.$2,
        surcharges: <Override>[
          portWhatsappFamilleProvider.overrideWithValue(_PortFamille()),
        ],
      );
      expect(find.text('2'), findsOneWidget);
      expect(find.byKey(cleAlerte), findsOneWidget);
      expect(find.byKey(LigneWhatsappFamille.cleLigne), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('le numero WhatsApp seul ouvre la pile, sans alerte', (
    tester,
  ) async {
    await monter(
      tester,
      surcharges: <Override>[
        portWhatsappFamilleProvider.overrideWithValue(_PortFamille()),
      ],
    );
    expect(find.byKey(PileAFaire.pileKey), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });
}
