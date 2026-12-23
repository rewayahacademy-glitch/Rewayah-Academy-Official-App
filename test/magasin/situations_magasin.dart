// Une famille dont l'acces est coupe parce que le mois manque : la situation ou
// l'argent se voyait partout.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/communications/capacites_communication.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../features/com_messages/support_messages.dart';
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

/// La conversation que le serveur ouvre deja entre une famille et la direction,
/// sur le dossier de la personne connectee.
FauxMessagesMetier messagesAvecLaDirection() => FauxMessagesMetier(
  conversations: <String, List<ConversationPossible>>{
    cleObjet(TypeObjetLie.dossier, 'p-guardian'): <ConversationPossible>[
      ConversationPossible(
        interlocuteur: const Participant(
          id: 'p-direction',
          nomAffiche: 'Direction',
        ),
        nature: NatureInterlocuteur.administration,
        objet: ObjetLie(
          type: TypeObjetLie.dossier,
          id: 'p-guardian',
          libelle: 'Dossier',
        ),
      ),
    ],
  },
);

/// Les surcharges de la famille en retard.
List<Override> surchargesFamilleEnRetard() => <Override>[
  portMessagesMetierProvider.overrideWithValue(messagesAvecLaDirection()),
  portCapacitesCommunicationsProvider.overrideWithValue(
    const CapacitesCommunicationsFixes(<CapaciteCommunication>{
      CapaciteCommunication.ecrireDansFil,
    }),
  ),
  elevesDuFoyerProvider.overrideWith((Ref _) async => FoyersFictifs.foyerA),
  portAccesFoyerProvider.overrideWithValue(const AccesFoyerCoupe()),
  portMonAccesProvider.overrideWithValue(const MonAccesCoupe()),
];
