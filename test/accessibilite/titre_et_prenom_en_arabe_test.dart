// « مع سيد إدريس » se lisait « مع إدريس سيد » : le titre et le prenom, isoles
// l'un de l'autre, ne donnaient plus aucun sens a la phrase qui les reprend.
// L'ordre se mesure a l'ecran, mot par mot.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/features/salle/annuaire_seance.dart';

import '../support/ordre_des_mots.dart';

void main() {
  for (final String prenom in <String>['إدريس', 'Idris']) {
    testWidgets('en arabe, le titre se lit avant « $prenom », seul et dans une '
        'phrase', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      final String titre = t.tc.groupe.enseignant.sayyid;
      final String salle = AnnuaireSeance.nomEnseignant(
        prenom,
        TitreEnseignant.sayyid,
      );
      final String titreAttente = t.suiviAttente.enseignant.sayyid;
      final String attente = t.suiviAttente.enseignant.nomAvecTitre(
        titre: titreAttente,
        prenom: prenom,
      );
      for (final (String phrase, List<String> mots) in <(String, List<String>)>[
        (salle, <String>[titre, prenom]),
        (t.eleve.accueil.avec(prenom: salle), <String>['مع', titre, prenom]),
        (attente, <String>[titreAttente, prenom]),
        (
          t.eleve.accueil.avec(prenom: attente),
          <String>['مع', titreAttente, prenom],
        ),
      ]) {
        expect(motsDeDroiteAGauche(phrase, mots), mots, reason: phrase);
      }
    });
  }

  testWidgets('un nom latin dans une phrase, une tranche d age et un creneau '
      'gardent leur ordre', (WidgetTester tester) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    // Le nom latin se lit de gauche a droite.
    expect(
      motsDeDroiteAGauche(
        t.dossiers.refus.nomType(nom: 'Idris Alaoui', type: 'ملف'),
        <String>['Alaoui', 'Idris', 'ملف'],
      ),
      <String>['Alaoui', 'Idris', 'ملف'],
    );
    final String jour = t.disponibilites.joursLongs.first;
    for (final (String phrase, List<String> mots) in <(String, List<String>)>[
      (
        t.vitrine.publicDe(public: 'بنات', tranche: 'من 6 إلى 9 سنوات'),
        <String>['بنات', 'من', 'سنوات'],
      ),
      (
        t.ge.vitrine.file.jourHeure(jour: jour, heure: '17:50'),
        <String>[jour, '17:50'],
      ),
    ]) {
      expect(motsDeDroiteAGauche(phrase, mots), mots, reason: phrase);
    }
  });
}
