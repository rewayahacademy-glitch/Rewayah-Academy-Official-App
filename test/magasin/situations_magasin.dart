// Une famille dont l'acces est coupe parce que le mois manque : la situation ou
// l'argent se voyait partout.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';

import '../fixtures/tuteur/foyers.dart';

AccesBeneficiaire _coupe(String id, String prenom, {bool soi = false}) =>
    AccesBeneficiaire(
      eleveId: id,
      prenom: prenom,
      etatAffiche: EtatAccesAffiche.sansEcheance,
      seancesPayantesOuvertes: false,
      place: EtatPlace.suspenduPaiement,
      datePlace: DateTime(2026, 12, 4),
      gereSonAcces: soi,
    );

/// L'acces de chaque eleve du foyer, coupe.
class AccesFoyerCoupe implements PortAccesFoyer {
  /// Cree le port.
  const AccesFoyerCoupe();

  @override
  Future<List<AccesBeneficiaire>> acces() async => <AccesBeneficiaire>[
    for (final e in FoyersFictifs.foyerA) _coupe(e.id, e.prenom),
  ];
}

/// L'acces de la personne connectee, coupe.
class MonAccesCoupe implements PortMonAcces {
  /// Cree le port.
  const MonAccesCoupe();

  @override
  Future<AccesBeneficiaire?> monAcces() async =>
      _coupe('p-guardian', 'Yasmine', soi: true);
}

/// Les surcharges de la famille en retard.
List<Override> surchargesFamilleEnRetard() => <Override>[
  elevesDuFoyerProvider.overrideWith((Ref _) async => FoyersFictifs.foyerA),
  portAccesFoyerProvider.overrideWithValue(const AccesFoyerCoupe()),
  portMonAccesProvider.overrideWithValue(const MonAccesCoupe()),
];
