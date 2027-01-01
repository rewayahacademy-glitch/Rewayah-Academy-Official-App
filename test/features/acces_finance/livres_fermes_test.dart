// Des livres fermes pour un mois non paye (passage d'humain, 31/12/2026) :
// l'eleve voyait deux livres au lieu de six, sans un mot. L'enfant le lit sans
// un mot d'argent ; l'adulte et le parent lisent la raison et paient d'ici.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/foyer/ligne_membre.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../../teaching_core/b/faux/faux_ports_b.dart';

class _Acces implements PortMonAcces, PortAccesFoyer {
  _Acces(this.lignes);

  List<AccesBeneficiaire> lignes;
  int foyersLus = 0;

  @override
  Future<AccesBeneficiaire?> monAcces() async => lignes.firstOrNull;

  @override
  Future<List<AccesBeneficiaire>> acces() async {
    foyersLus++;
    return lignes;
  }
}

AccesBeneficiaire _ligne({
  String id = 'e1',
  String prenom = 'Yusuf',
  bool ferme = true,
  bool gere = false,
  bool cause = true,
}) => AccesBeneficiaire(
  eleveId: id,
  prenom: prenom,
  etatAffiche: EtatAccesAffiche.sansEcheance,
  seancesPayantesOuvertes: ferme ? false : null,
  place: ferme && cause ? EtatPlace.suspenduPaiement : null,
  gereSonAcces: gere,
);

Future<GoRouter> _monter(
  WidgetTester tester,
  AppRole role,
  String adresse,
  _Acces acces, {
  Size taille = const Size(390, 844),
}) => monterRouteur(
  tester,
  adresse,
  source: FausseSourceSession(sessionActive(role)),
  taille: taille,
  surcharges: <Override>[
    portMonAccesProvider.overrideWithValue(acces),
    portAccesFoyerProvider.overrideWithValue(acces),
    portCatalogueProvider.overrideWithValue(
      CatalogueLocal(
        ressources: <LibraryResource>[
          ressource(id: 'amma', titre: "Juz 'Amma en grands mots"),
        ],
      ),
    ),
    portCapaciteEleveProvider.overrideWithValue(
      const PortCapaciteEleveFactice(autonomes: <String>{}),
    ),
  ],
);

final RegExp _argent = RegExp(
  r'pay|manque|usd|\$|€|solde|régularis|financ|suspen',
  caseSensitive: false,
);

void main() {
  final l = t.argent.acces.livresFermes;

  for (final Size taille in const <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(820, 1180),
    Size(1280, 800),
  ]) {
    testWidgets('l enfant le lit, sans un mot d argent ($taille)', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        AppRole.student,
        Routes.eleveApprendre,
        _Acces(<AccesBeneficiaire>[_ligne(cause: false)]),
        taille: taille,
      );
      expect(find.byKey(LivresFermesEleve.enfantKey), findsOneWidget);
      expect(find.text(l.enfantTitre), findsOneWidget);
      expect(find.text(l.enfantMessage), findsOneWidget);
      expect(find.byKey(BandeauPlace.payerKey), findsNothing);
      for (final Text x in tester.widgetList<Text>(find.byType(Text))) {
        expect(_argent.hasMatch(x.data ?? ''), isFalse, reason: x.data);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('acces ouvert : rien de plus', (WidgetTester tester) async {
    await _monter(
      tester,
      AppRole.student,
      Routes.eleveApprendre,
      _Acces(<AccesBeneficiaire>[_ligne(ferme: false)]),
    );
    expect(find.text(l.enfantTitre), findsNothing);
  });

  testWidgets('l adulte lit la raison, et paie d ici', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      AppRole.student,
      Routes.eleveApprendre,
      _Acces(<AccesBeneficiaire>[_ligne(gere: true)]),
    );
    expect(find.text(l.adulteTitre), findsOneWidget);
    expect(find.text(l.message), findsOneWidget);
    expect(find.text(l.enfantMessage), findsNothing);
    expect(find.byKey(BandeauPlace.payerKey), findsOneWidget);
  });

  testWidgets('le parent lit pour qui et pourquoi ; « Payer » coche l enfant', (
    WidgetTester tester,
  ) async {
    final GoRouter r = await _monter(
      tester,
      AppRole.guardian,
      Routes.tcBibliotheque,
      _Acces(<AccesBeneficiaire>[
        _ligne(id: 'e0', prenom: 'Amina', ferme: false),
        _ligne(),
      ]),
    );
    expect(find.text(l.tuteurTitre(prenom: 'Yusuf')), findsOneWidget);
    expect(find.text(l.tuteurTitre(prenom: 'Amina')), findsNothing);
    expect(find.text(l.message), findsOneWidget);
    await tester.tap(find.byKey(BandeauPlace.payerKey));
    await stabiliser(tester);
    final Uri ici = r.routerDelegate.currentConfiguration.last.matchedLocation
        .let(Uri.parse);
    expect(ici.path, Routes.tuteurFoyerRecharge);
  });

  testWidgets('un enseignant ne demande aucun foyer', (
    WidgetTester tester,
  ) async {
    final _Acces acces = _Acces(<AccesBeneficiaire>[_ligne()]);
    await _monter(tester, AppRole.teacher, Routes.tcBibliotheque, acces);
    expect(acces.foyersLus, 0);
    expect(find.byKey(BandeauPlace.suspenduKey), findsNothing);
  });

  // Le Foyer et le Compte disaient « Accès sans échéance » et « Accès actif » a
  // cote d'un acces suspendu.
  testWidgets('le Foyer et le Compte disent la meme chose que l Accueil', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      AppRole.guardian,
      Routes.tuteurCompte,
      _Acces(<AccesBeneficiaire>[_ligne(ferme: false), _ligne(id: 'e2')]),
      taille: const Size(390, 2400),
    );
    expect(find.text(t.argent.acces.suspenduTitre), findsOneWidget);
    expect(find.text(t.compte.tuteur.acces.pastilleActif), findsNothing);
  });

  test('un acces suspendu passe avant l echeance', () {
    const ProfilEleveFoyer profil = ProfilEleveFoyer(
      eleveId: 'e1',
      prenom: 'Yusuf',
      nature: NatureProfilEleve.membreDuFoyer,
      mode: InterfaceMode.standard,
      camera: CameraPolicy.allowed,
    );
    final DateTime ici = DateTime(2026, 12, 31);
    expect(
      statutAcces(profil, ici, suspendu: true),
      t.argent.acces.suspenduTitre,
    );
    expect(statutAcces(profil, ici), t.foyer.membre.accesSansEcheance);
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
