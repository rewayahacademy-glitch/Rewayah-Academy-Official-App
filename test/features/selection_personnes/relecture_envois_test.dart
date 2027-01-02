// La relecture de « Choisir plusieurs » (pilote, 02/01/2027) : on ne quitte pas
// un envoi au milieu, personne ne recoit deux fois le meme message, « Exporter »
// ne sort que les personnes cochees, et on relit les noms avant de supprimer.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/core/widgets/pied_de_liste.dart';
import 'package:rewayah_academy/features/admin_candidature/references_dossiers.dart';
import 'package:rewayah_academy/features/admin_candidatures/candidatures_page.dart';
import 'package:rewayah_academy/features/admin_candidatures/lot_candidatures.dart';
import 'package:rewayah_academy/features/admin_comptes/comptes_page.dart';
import 'package:rewayah_academy/features/admin_comptes/gestes_compte.dart';
import 'package:rewayah_academy/features/admin_familles/feuille_ecrire_famille.dart';
import 'package:rewayah_academy/features/listes_imprimees/feuille_liste.dart';
import 'package:rewayah_academy/features/selection_personnes/actions_groupees.dart';
import 'package:rewayah_academy/features/selection_personnes/barre_choix.dart';
import 'package:rewayah_academy/features/selection_personnes/feuille_ecrire_familles.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../support/barre_choix.dart';
import '../../support/monter_recrutement.dart';
import 'listes_a_cocher.dart';

ListeACocher _liste(String nom) =>
    listesACocher.firstWhere((ListeACocher l) => l.nom == nom);

Future<void> _cocher(WidgetTester tester, List<int> qui) async {
  for (final int i in qui) {
    final Finder f = find.byWidgetPredicate(
      (Widget w) => w is CaseACocher && w.libelle.contains(personne(i)),
    );
    await tester.ensureVisible(f.first);
    await laisser(tester, fois: 2);
    await tester.tap(f.first);
    await laisser(tester);
  }
}

Future<void> _ecrire(WidgetTester tester) async {
  await toucherActionDeLaBarre(tester, null, t.choisir.actions.ecrire);
  final Finder champs = find.descendant(
    of: find.byType(FeuilleEcrireFamilles),
    matching: find.byType(EditableText),
  );
  await tester.enterText(champs.first, 'Rentree');
  await tester.enterText(champs.last, 'Bonjour.');
  final Finder envoyer = find.byKey(
    FeuilleEcrireFamille.cleEnvoyer,
    skipOffstage: false,
  );
  await tester.ensureVisible(envoyer);
  await laisser(tester, fois: 2);
  await tester.tap(find.byKey(FeuilleEcrireFamille.cleEnvoyer));
  await laisser(tester, fois: 3);
}

Future<void> _echap(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await laisser(tester);
}

Future<void> _retour(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await laisser(tester);
}

class _References implements PortReferencesDossiers {
  const _References();

  @override
  Future<Map<String, String>> references(List<String> profils) async =>
      <String, String>{
        for (final String p in profils)
          p: ligneTest(id: 'c${p.substring(1)}', nom: p).reference,
      };
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final ({String nom, Future<void> Function(WidgetTester) quitter}) q
      in <({String nom, Future<void> Function(WidgetTester) quitter})>[
        (nom: 'Echap', quitter: _echap),
        (nom: 'retour', quitter: _retour),
      ]) {
    testWidgets('familles : ${q.nom} pendant l envoi, puis nouvel envoi = un '
        'seul courriel par famille', (WidgetTester tester) async {
      final Releve r = await _liste('familles')
          .monter(tester, const Size(1440, 900));
      final Map<String, Completer<void>> attentes = <String, Completer<void>>{
        for (final String f in <String>['f0', 'f1', 'f2']) f: Completer<void>(),
      };
      r.courriels.avant = (String f) async {
        await attentes[f]!.future;
        if (f == 'f2') throw const GesteRefuse('indisponible');
      };
      await _cocher(tester, <int>[0, 1, 2]);
      await _ecrire(tester);
      attentes['f0']!.complete();
      await laisser(tester, fois: 2);
      // Le deuxieme est en route : la feuille reste, et dit ou elle en est.
      await q.quitter(tester);
      expect(find.byType(FeuilleEcrireFamilles), findsOneWidget);
      expect(find.text(t.choisir.ecrire.envoi(i: '2', n: '3')), findsOneWidget);
      attentes['f1']!.complete();
      attentes['f2']!.complete();
      await laisser(tester);
      // Le bilan dit qui l'a recu et qui ne l'a pas recu.
      final Finder bilan = find.byKey(FeuilleEcrireFamilles.cleBilan);
      for (final int i in <int>[0, 1, 2]) {
        expect(
          find.descendant(of: bilan, matching: find.textContaining(nomDe(i))),
          findsWidgets,
        );
      }
      // On ferme sans passer par « Fermer » : la troisieme reste seule cochee.
      await q.quitter(tester);
      expect(find.byType(FeuilleEcrireFamilles), findsNothing);
      r.courriels.avant = null;
      await _ecrire(tester);
      await laisser(tester);
      final List<String> foyers = <String>[
        for (final e in r.courriels.envois) e.foyer,
      ];
      expect(foyers, <String>['f0', 'f1', 'f2', 'f2']);
      // Le second essai de la meme famille, avec le meme texte, garde sa cle :
      // le serveur n'en fait pas un deuxieme courriel.
      expect(r.courriels.envois[3].cle, r.courriels.envois[2].cle);
      expect(r.courriels.envois.map((e) => e.cle).toSet(), hasLength(3));
    });
  }

  testWidgets('familles : le meme texte renvoye expres apres un envoi confirme '
      'part vraiment', (WidgetTester tester) async {
    final Releve r = await _liste('familles')
        .monter(tester, const Size(1440, 900));
    for (int fois = 0; fois < 2; fois++) {
      await _cocher(tester, <int>[0]);
      await _ecrire(tester);
      await laisser(tester);
      await tester.tap(find.byKey(FeuilleEcrireFamilles.cleFermer));
      await laisser(tester);
      expect(find.byType(FeuilleEcrireFamilles), findsNothing);
    }
    expect(r.courriels.envois.map((e) => e.foyer), <String>['f0', 'f0']);
    expect(r.courriels.envois[1].cle, isNot(r.courriels.envois[0].cle));
  });

  for (final bool duHaut in <bool>[true, false]) {
    testWidgets('candidatures : « Tout cocher (70) », une decochee : '
        '« Exporter » ${duHaut ? 'du haut' : 'de la barre'} sort les 69', (
      WidgetTester tester,
    ) async {
      await candidaturesACocher(70).monter(tester, const Size(1440, 6000));
      await _cocher(tester, <int>[1]);
      await tester.tap(find.byKey(BarreChoix.cleToutCocher));
      await laisser(tester);
      await tester.tap(find.byKey(BarreChoix.cleToutCocher));
      await laisser(tester);
      await _cocher(tester, <int>[0]);
      await tester.tap(
        find.byKey(duHaut ? ClesListeImprimee.lien : BarreChoix.cleExporter),
      );
      await laisser(tester);
      final SourceListe s = tester
          .widget<FeuilleListe>(find.byType(FeuilleListe))
          .source;
      expect(s.choisis, hasLength(69));
      expect(
        s.choisis.map((LigneListe l) => l.nom),
        isNot(contains(personne(0))),
      );
    });
  }

  for (final String nom in <String>[
    'eleves',
    'familles',
    'enseignants',
    'candidatures',
    'equipe',
  ]) {
    testWidgets('$nom : « Exporter » du haut ne sort que les cochees', (
      WidgetTester tester,
    ) async {
      await _liste(nom).monter(tester, const Size(1440, 3000));
      await _cocher(tester, <int>[0, 2, 3]);
      await _cocher(tester, <int>[2]);
      await tester.ensureVisible(find.byKey(ClesListeImprimee.lien));
      await laisser(tester);
      await tester.tap(find.byKey(ClesListeImprimee.lien));
      await laisser(tester);
      // Eleves et enseignants : la liste est sous les fiches, dans la feuille.
      final Finder versListe = find.byKey(
        const ValueKey<String>('exporter-liste'),
      );
      if (nom == 'eleves' || nom == 'enseignants') {
        await tester.tap(versListe);
        await laisser(tester);
      }
      expect(
        tester
            .widget<FeuilleListe>(find.byType(FeuilleListe))
            .source
            .choisis
            .map((LigneListe l) => l.nom)
            .toSet(),
        <String>{personne(0), personne(3)},
      );
    });
  }

  testWidgets('candidatures : supprimer un dossier de la page ne relit pas la '
      'liste', (WidgetTester tester) async {
    final Releve r = await _liste('candidatures')
        .monter(tester, const Size(1440, 900));
    await _cocher(tester, <int>[0]);
    await toucherActionDeLaBarre(
      tester,
      CandidaturesPage.cleSupprimerSelection,
      t.choisir.actions.supprimer,
    );
    expect(r.lecturesEnseignants, 0);
  });

  testWidgets('comptes : la suppression nomme les premiers, puis compte les '
      'autres', (WidgetTester tester) async {
    await _liste('comptes').monter(tester, const Size(1440, 1400));
    await _cocher(tester, <int>[0, 1, 2, 3, 4, 5, 6]);
    await toucherActionDeLaBarre(
      tester,
      ComptesPage.supprimerSelectionKey,
      t.choisir.actions.supprimer,
    );
    final String noms = <int>[0, 1, 2, 3, 4].map(personne).join(', ');
    expect(nomsMontresSuppression, 5);
    expect(
      find.textContaining(t.choisir.nomsEtAutres(n: 2, noms: noms)),
      findsOneWidget,
    );
  });

  testWidgets('comptes : « Ecrire » a 201 enseignants s arrete avant, le dit, '
      'et garde les 201 coches', (WidgetTester tester) async {
    await ListeACocher(
      nom: 'comptes',
      chemin: '/admin/comptes',
      nombre: 201,
      ecran: (_) =>
          const ComptesPage(requete: <String, String>{'vue': 'enseignants'}),
      cleLigne: (int i) => ValueKey<String>('p$i'),
      plus: () => <Override>[
        portReferencesDossiersProvider.overrideWithValue(const _References()),
        capacitesCandidaturesProvider.overrideWith(
          (Ref _) async => capacitesGestes,
        ),
      ],
    ).monter(tester, const Size(1440, 9000));
    PiedDeListe pied() => tester.widget<PiedDeListe>(find.byType(PiedDeListe));
    pied().onTaillePage!(100);
    await laisser(tester);
    await _cocher(tester, <int>[0]);
    for (int page = 0; page < 3; page++) {
      if (page > 0) {
        pied().onSuivant!();
        await laisser(tester);
      }
      await tester.tap(find.byKey(BarreChoix.cleToutCocher));
      await laisser(tester);
    }
    final String compte = t.admin.comptes.retrait.retenus(n: 201);
    expect(find.textContaining(compte), findsOneWidget);
    await toucherActionDeLaBarre(tester, null, t.choisir.actions.ecrire);
    await laisser(tester);
    expect(
      find.text(t.choisir.tropDeMessages(max: '200', n: '201')),
      findsOneWidget,
    );
    expect(find.byType(FeuilleLot), findsNothing);
    await tester.tap(find.byKey(cleFermerAnnonce));
    await laisser(tester);
    expect(find.textContaining(compte), findsOneWidget);
  });

  test('tableur : une virgule met la cellule entre guillemets', () {
    final String lu = utf8.decode(
      tableauPourTableur(
        <String>['Nom', 'Note'],
        <List<String>>[
          <String>['Ali,=1+1', 'a\tb'],
        ],
      ),
    );
    expect(lu, contains('"Ali,=1+1";"a\tb"'));
  });
}
