// H19-G (famille S3-01, 19/12/2026) : le bouton du recapitulatif du parcours
// ramene d'ou l'on vient et le dit. Avant ce lot, il disait toujours
// « Retour au Foyer » et menait au Foyer, d'ou que l'on vienne (l'Accueil,
// le profil d'un eleve, les demandes).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';

import '../support/harnais.dart';
import '../support/monter_recrutement.dart';
import '../support/tarifs_faux.dart';
import 'faux_service_offres.dart';

const String _profil = '${Routes.tuteurFoyer}/e1/profil';

/// Les pages d'ou l'on peut ouvrir le parcours (des temoins).
const List<String> _origines = <String>[
  Routes.tuteurAccueil,
  Routes.tuteurFoyer,
  _profil,
  Routes.tuteurDemandes,
];

FauxServiceOffres _offres() => FauxServiceOffres(
  parcoursRendu: <ParcoursApprenant>[
    apprenantDeTest(
      cohorte: 'enfant_6_12',
      langue: 'francais',
      onboardingFaitLe: DateTime(2026, 9, 20, 10),
      fuseauFoyer: 'Europe/Paris',
      intention: EtatIntention.enregistree,
      offreId: 'ancienne',
    ),
  ],
);

List<Override> _surcharges() => <Override>[
  serviceOffresProvider.overrideWithValue(_offres()),
  elevesDuFoyerProvider.overrideWith(
    (Ref _) async => const <EleveDuFoyer>[],
  ),
  sansPersonneConnectee(),
  surchargeTarifs(),
];

/// Ouvre le recapitulatif du parcours de « Amina » depuis [origine] (par
/// empilement, comme les liens de l'application) ; [origine] nul : par son
/// adresse (lien direct, rechargement).
Future<void> _ouvrir(WidgetTester tester, String? origine) async {
  await monterRecrutement(
    tester,
    chemin: Routes.parcoursPour('e1'),
    ecran: (_) => const ParcoursOffresPage(eleveId: 'e1'),
    autres: _origines,
    surcharges: _surcharges(),
    depart: origine,
    hauteur: 1600,
  );
  if (origine != null) {
    final GoRouter routeur = GoRouter.of(
      tester.element(find.text('temoin:$origine')),
    );
    unawaited(routeur.push<void>(Routes.parcoursPour('e1')));
    await laisser(tester);
    await tester.pumpAndSettle();
  }
  expect(find.byKey(ParcoursOffresPage.recapitulatifKey), findsOneWidget);
}

Future<void> _toucher(WidgetTester tester, String libelle) async {
  final Finder cible = find.text(libelle);
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (String origine, String Function() libelle) cas
      in <(String, String Function())>[
        (Routes.tuteurFoyer, () => t.parcours.retourFoyer),
        (Routes.tuteurAccueil, () => t.parcours.retourAccueil),
        (
          _profil,
          () => t.parcours.retourProfil(dePrenom: deDevant('Amina')),
        ),
        (Routes.tuteurDemandes, () => t.suiviFamille.retour),
      ]) {
    testWidgets('ouvert depuis ${cas.$1} : le bouton le nomme et y ramene', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, cas.$1);
      if (cas.$1 != Routes.tuteurFoyer) {
        expect(find.text(t.parcours.retourFoyer), findsNothing);
      }
      await _toucher(tester, cas.$2());
      expect(find.text('temoin:${cas.$1}'), findsOneWidget);
      expect(find.byKey(ParcoursOffresPage.recapitulatifKey), findsNothing);
    });
  }

  testWidgets('sans page d avant (lien direct) : « Retour a l accueil », '
      'vers l accueil de la famille', (WidgetTester tester) async {
    await _ouvrir(tester, null);
    await _toucher(tester, t.parcours.retourAccueil);
    expect(find.text('temoin:${Routes.tuteurAccueil}'), findsOneWidget);
  });

  test('le libelle du profil en francais elide « de » devant une voyelle', () {
    expect(
      t.parcours.retourProfil(dePrenom: deDevant('Amina')),
      "Retour au profil d'Amina",
    );
  });
}
