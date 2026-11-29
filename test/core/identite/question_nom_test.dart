// V1-NOMS-DOUBLES (directeur, 29/11/2026) : la question posee avant l'envoi et
// les deux questions de chaque enfant (nom, lien), sans carte choisie d'avance.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/identite/lien_titulaire.dart';
import 'package:rewayah_academy/core/identite/nom_a_verifier.dart';
import 'package:rewayah_academy/core/identite/question_nom.dart';
import 'package:rewayah_academy/features/inscription/etapes/nom_lien_enfant.dart';

import '../../support/harnais.dart';

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('un nom ecrit deux fois : la phrase, deux choix, « Autre »', (
    WidgetTester tester,
  ) async {
    ReponseNom? reponse;
    await tester.pumpWidget(
      hote(
        Scaffold(
          body: SingleChildScrollView(
            child: QuestionNom(
              constat: premierConstat('Mariama', 'Bah Bah')!,
              sujet: SujetNom.soi,
              onReponse: (ReponseNom? r) => reponse = r,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Bah Bah'), findsWidgets);
    expect(find.text('Oui, c\'est mon nom'), findsOneWidget);
    expect(find.textContaining('Corriger en'), findsOneWidget);
    expect(find.text(t.choix.autre), findsOneWidget);
    // Aucune reponse tant que la personne n'a pas touche une carte.
    expect(reponse, isNull);
    await tester.tap(find.text('Oui, c\'est mon nom'));
    await tester.pumpAndSettle();
    expect(reponse?.choix, ChoixNom.voulu);
    await tester.tap(find.textContaining('Corriger en'));
    await tester.pumpAndSettle();
    expect(reponse?.choix, ChoixNom.propose);
  });

  testWidgets(
    'le nom deja dans le prenom : « prenom seul » ou « prenom complet »',
    (WidgetTester tester) async {
      ReponseNom? reponse;
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: SingleChildScrollView(
              child: QuestionNom(
                constat: premierConstat('Amina Bah', 'Bah')!,
                sujet: SujetNom.enfant,
                onReponse: (ReponseNom? r) => reponse = r,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('déjà dans le prénom'), findsOneWidget);
      expect(find.text('Oui, prénom seul'), findsOneWidget);
      expect(find.text('Non, c\'est son prénom complet'), findsOneWidget);
      await tester.tap(find.text('Non, c\'est son prénom complet'));
      await tester.pumpAndSettle();
      expect(reponse?.choix, ChoixNom.voulu);
    },
  );

  testWidgets(
    'chaque enfant : le nom et le lien sont demandes, jamais supposes',
    (WidgetTester tester) async {
      ChoixNomEnfant? choix;
      LienTitulaire? lien;
      String precision = '';
      final TextEditingController champ = TextEditingController();
      addTearDown(champ.dispose);
      late StateSetter majEcran;
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: StatefulBuilder(
              builder: (BuildContext _, StateSetter set) {
                majEcran = set;
                return SingleChildScrollView(
                  child: NomLienEnfant(
                    rang: 1,
                    prenom: 'Binta',
                    nomTitulaire: 'Sow',
                    choixNom: choix,
                    onChoixNom: (ChoixNomEnfant c) => set(() => choix = c),
                    controleurNom: champ,
                    onNomChange: (String _) {},
                    lien: lien,
                    precision: precision,
                    onLien: (LienTitulaire? l, String p) => set(() {
                      lien = l;
                      precision = p;
                    }),
                    nomManquant: false,
                    lienManquant: false,
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Aucune carte n'est choisie d'avance et le champ de l'autre nom est cache.
      expect(choix, isNull);
      expect(lien, isNull);
      expect(find.byKey(NomLienEnfant.cleChampNom(1)), findsNothing);
      expect(find.textContaining('Le même nom que vous'), findsOneWidget);
      expect(find.textContaining('Sow'), findsWidgets);
      expect(find.text('Un autre nom'), findsOneWidget);
      expect(find.text('Parent'), findsOneWidget);
      expect(find.text('Grand-parent'), findsOneWidget);
      expect(find.text('Oncle ou tante'), findsOneWidget);
      expect(find.text('Frère ou sœur'), findsOneWidget);
      await tester.tap(find.text('Un autre nom'));
      await tester.pumpAndSettle();
      expect(choix, ChoixNomEnfant.autre);
      expect(find.byKey(NomLienEnfant.cleChampNom(1)), findsOneWidget);
      await tester.ensureVisible(find.text('Oncle ou tante'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oncle ou tante'));
      await tester.pumpAndSettle();
      expect(lien, LienTitulaire.oncleTante);
      majEcran(() {});
      expect(tester.takeException(), isNull);
    },
  );
}
