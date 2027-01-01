// Un impaye ferme l'entree en cours, jamais les livres (directeur, 01/01/2027 :
// « il est bloqué, mais sans rien dire […] Les livres ne sont pas là »). La
// Bibliotheque ne parle plus de livres fermes ; « Ma classe » dit a l'enfant ce
// qui est ferme, qui peut le rouvrir et ce qui reste ouvert, sans un mot
// d'argent.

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
  final List<AccesBeneficiaire> enfant = <AccesBeneficiaire>[
    _ligne(cause: false),
  ];

  for (final (String qui, AppRole role, String ou, AccesBeneficiaire ligne)
      in <(String, AppRole, String, AccesBeneficiaire)>[
        (
          'l enfant',
          AppRole.student,
          Routes.eleveApprendre,
          _ligne(cause: false),
        ),
        (
          'l adulte',
          AppRole.student,
          Routes.eleveApprendre,
          _ligne(gere: true),
        ),
        ('le parent', AppRole.guardian, Routes.tcBibliotheque, _ligne()),
      ]) {
    testWidgets('$qui : entree fermee, sa Bibliotheque ne change pas', (
      WidgetTester tester,
    ) async {
      await _monter(tester, role, ou, _Acces(<AccesBeneficiaire>[ligne]));
      expect(find.text("Juz 'Amma en grands mots"), findsWidgets);
      expect(find.byType(BandeauPlace), findsNothing);
      expect(find.byKey(BandeauAccesEnfant.cle), findsNothing);
      expect(find.textContaining('fermé'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final Size taille in const <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(820, 1180),
    Size(1280, 800),
  ]) {
    testWidgets('« Ma classe » dit a l enfant ce qui est ferme ($taille)', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        AppRole.student,
        Routes.eleveSuivi,
        _Acces(enfant),
        taille: taille,
      );
      expect(find.text(t.argent.acces.enfantTitre), findsOneWidget);
      expect(find.text(t.argent.acces.enfantMessage), findsOneWidget);
      expect(find.byKey(BandeauPlace.payerKey), findsNothing);
      for (final Text x in tester.widgetList<Text>(find.byType(Text))) {
        expect(_argent.hasMatch(x.data ?? ''), isFalse, reason: x.data);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('l accueil le dit aussi, meme sans cours prevu', (
    WidgetTester tester,
  ) async {
    await _monter(tester, AppRole.student, Routes.eleve, _Acces(enfant));
    expect(find.text(t.argent.acces.enfantTitre), findsOneWidget);
    expect(find.text(t.argent.acces.enfantMessage), findsOneWidget);
  });

  testWidgets('entree ouverte : « Ma classe » n en dit rien', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      AppRole.student,
      Routes.eleveSuivi,
      _Acces(<AccesBeneficiaire>[_ligne(ferme: false)]),
    );
    expect(find.byKey(BandeauAccesEnfant.cle), findsNothing);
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
