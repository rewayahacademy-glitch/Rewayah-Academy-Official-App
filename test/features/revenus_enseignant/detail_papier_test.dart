// « Télécharger le détail du mois » : une ligne par séance de la page, l'estimation
// du serveur telle quelle, et un fichier qui sort au toucher.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/documents/sortie_papier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/features/compte/donnees_compte.dart';
import 'package:rewayah_academy/features/revenus_enseignant/detail_papier.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../support/carte_membre.dart' show FauxEnregistrement;
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

const IdentiteTitulaire _moi = IdentiteTitulaire(
  prenom: 'Idriss',
  nom: 'Sarr',
  methodeConnexion: MethodeConnexion.lienCourriel,
);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  test('le papier porte le mois et le nom', () {
    final RevenusEnseignant r = DonneesFinanceDemo.revenus();
    final PapierASortir p = papierDuMois(
      r,
      nom: 'Idriss Sarr',
      jour: DateTime(2026, 12, 22),
    );
    expect(r.seances, isNotEmpty);
    expect(p.pages, greaterThanOrEqualTo(1));
    expect(p.titre, contains('Idriss Sarr'));
  });

  testWidgets('au toucher, le fichier du mois sort', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await tester.pumpWidget(
      hote(
        const RevenusEnseignantPage(),
        surcharges: <Override>[
          sansPersonneConnectee(),
          revenusEnseignantProvider.overrideWith(
            (_) async => DonneesFinanceDemo.revenus(),
          ),
          identiteTitulaireProvider.overrideWith((_) async => _moi),
          portEnregistrementFichierProvider.overrideWithValue(fichiers),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(
      find.byKey(RevenusEnseignantPage.telechargerKey),
    );
    await tester.tap(find.byKey(RevenusEnseignantPage.telechargerKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('exporter-telecharger')),
    );
    for (int i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(fichiers.fichiers, hasLength(1));
    expect(fichiers.fichiers.single.nom, startsWith('rewayah-seances-'));
  });

  testWidgets('un mois sans séance ne propose rien à télécharger', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hote(
        const RevenusEnseignantPage(),
        surcharges: <Override>[
          sansPersonneConnectee(),
          revenusEnseignantProvider.overrideWith(
            (_) async => DonneesFinanceDemo.revenus(vide: true),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(RevenusEnseignantPage.telechargerKey), findsNothing);
  });
}
