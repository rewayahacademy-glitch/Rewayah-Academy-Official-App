// Captures du lot LEVRE (03/12/2026) : les trois elements qui portaient une
// barre ou une bordure de couleur sur un seul cote.
//
// CAPTURE_DIR=docs/current/captures/E2E/LEVRE/apres flutter test \
//   test/capture/capture_levre_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_horloge/demonstration_horloge.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/ligne_conversation.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/espace_groupe_page.dart';
import 'package:rewayah_academy/features/tc_mes_groupes/carte_groupe.dart';

import '../teaching_core/a/support/hote_tc_a.dart' show surchargesDemonstration;
import 'outil_capture.dart';

Widget _cadre(Widget enfant) => Scaffold(
  body: Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: SizedBox(width: 420, child: enfant),
  ),
);

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(masquerRubanDebug);

  group('LEVRE', skip: sautSansCapture, () {
    testWidgets('ligne de conversation ouverte', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(480, 260), 1);
      await tester.pumpWidget(
        hoteCapture(
          _cadre(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                LigneConversation(
                  meneur: const CircleAvatar(radius: 24, child: Text('AB')),
                  titre: 'Conversation ouverte',
                  apercu: 'Le fil affiché à droite',
                  heure: '10:42',
                  selectionnee: true,
                  onPress: () {},
                ),
                LigneConversation(
                  meneur: const CircleAvatar(radius: 24, child: Text('CD')),
                  titre: 'Autre conversation',
                  apercu: 'Un autre message',
                  heure: '09:10',
                  selectionnee: false,
                  onPress: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await capturer(tester, 'conversation');
    });

    testWidgets('ligne de groupe de reglages choisie', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(480, 260), 1);
      await tester.pumpWidget(
        hoteCapture(
          _cadre(
            GroupeReglages(
              lignes: <LigneRubrique>[
                LigneRubrique(
                  libelle: 'Option choisie',
                  selectionnee: true,
                  cochee: true,
                  onPress: () {},
                ),
                LigneRubrique(
                  libelle: 'Autre option',
                  selectionnee: false,
                  cochee: false,
                  onPress: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await capturer(tester, 'reglages');
    });

    testWidgets('carte de groupe cote eleve', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(480, 420), 1);
      await tester.pumpWidget(
        hoteCapture(
          _cadre(
            CarteGroupe(
              groupe: const GroupSummaryVM(
                groupeId: 'g-1',
                libelle: 'Classe Al-Fatiha',
                couleurJeton: JetonCouleurGroupe(index: 0, codeStable: 'g04'),
                enseignant: EnseignantVM(
                  enseignantId: 'e-1',
                  titre: TitreEnseignant.sayyid,
                  nomAffichage: 'Youssouf',
                ),
                nomCours: 'Lecture du Coran',
                niveauHumain: 'Niveau 2',
                nombreMembres: 4,
                seuilMax: 5,
                typePublic: TypePublicGroupeVM.enfant,
                actif: true,
              ),
              onOuvrir: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await capturer(tester, 'carte-groupe');
    });

    testWidgets('Espace Groupe, titre', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(390, 700), 1);
      await tester.pumpWidget(
        hoteCapture(
          const EspaceGroupePage(
            groupeId: GroupesDemonstration.alFatiha,
            role: RoleEspaceGroupe.eleve,
          ),
          surcharges: surchargesDemonstration(),
        ),
      );
      await tester.pump();
      await tester.pump();
      await capturer(tester, 'espace-groupe');
    });
  });
}
