// Temoins de LG-1 et LG-12, avec les vraies polices : le nombre sur l'onglet
// Messages, la ligne de l'eleve adulte, le retrait d'une demande. Saute sans
// CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/offres/port_suivi_demandes.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';
import 'package:rewayah_academy/features/suivi_demandes/retrait_demande.dart';

import '../capture/outil_capture.dart' hide stabiliser;
import '../features/accueil_adulte/support_accueil_adulte_route.dart';
import '../features/com_messages/support_messages.dart';
import '../support/demo/suivi_demandes_demo.dart';
import 'support_routeur.dart';

class _Port extends FauxMessagesMetier implements LectureNonLus {
  @override
  Future<List<NonLusFil>> nonLus() async => const <NonLusFil>[
    NonLusFil(
      filId: 'fil-1',
      type: TypeObjetLie.eleve,
      objetId: 'e1',
      nonLus: 2,
    ),
  ];
}

void main() {
  final List<Override> messages = <Override>[
    portMessagesMetierProvider.overrideWithValue(_Port()),
  ];

  group('captures', () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String taille, Size vue) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('enseignant $taille', (WidgetTester tester) async {
        await monterAccueilAdulteReel(
          tester,
          role: AppRole.teacher,
          autonome: false,
          taille: vue,
          surcharges: messages,
        );
        await capturer(tester, 'messages_enseignant_$taille');
      });
      testWidgets('eleve adulte $taille', (WidgetTester tester) async {
        await monterAccueilAdulteReel(
          tester,
          depart: Routes.eleveAdulte,
          taille: vue,
          surcharges: <Override>[
            ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
            ...messages,
          ],
        );
        await capturer(tester, 'messages_adulte_$taille');
      });
      testWidgets('demande $taille', (WidgetTester tester) async {
        await monterAccueilAdulteReel(
          tester,
          autonome: false,
          depart: Routes.tuteurDemandes,
          taille: vue,
          surcharges: <Override>[
            portSuiviDemandesProvider.overrideWithValue(
              SuiviDemandesDemo.demonstration(),
            ),
            ...messages,
          ],
        );
        final Finder lien = find.byWidgetPredicate(
          (Widget w) => w is RetraitDemande,
        );
        await tester.ensureVisible(lien.first);
        await stabiliser(tester);
        await capturer(tester, 'demande_retirer_$taille');
      });
    }
  }, skip: sautSansCapture);
}
