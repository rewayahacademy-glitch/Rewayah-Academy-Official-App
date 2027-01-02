// Ce que la barre fait des personnes cochees : chaque action porte sur elles
// seules, et dit avec leurs noms pour qui elle ne se fera pas.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';
import 'package:rewayah_academy/features/admin_familles/feuille_ecrire_famille.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/panneaux_groupes.dart';
import 'package:rewayah_academy/features/exporter/exporter.dart';
import 'package:rewayah_academy/features/listes_imprimees/feuille_liste.dart';
import 'package:rewayah_academy/features/selection_personnes/actions_groupees.dart';
import 'package:rewayah_academy/features/selection_personnes/barre_choix.dart';
import 'package:rewayah_academy/features/selection_personnes/feuille_ecrire_familles.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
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
    await tester.ensureVisible(f);
    await laisser(tester, fois: 2);
    await tester.tap(f);
    await laisser(tester);
  }
}

/// Les noms que la feuille exclut, avec la raison.
String _exclues(WidgetTester tester) => <String>[
  for (final Text x in tester.widgetList<Text>(
    find.descendant(
      of: find.byKey(ListeExclues.cle),
      matching: find.byType(Text),
    ),
  ))
    x.data ?? '',
].join('\n');

const List<Size> _tailles = <Size>[Size(390, 844), Size(1440, 900)];

Future<void> _versLaListe(WidgetTester tester, String nom) async {
  if (!nom.startsWith('eleves') && nom != 'enseignants') return;
  expect(find.byType(FeuilleExporter), findsOneWidget);
  expect(
    tester.widget<FeuilleExporter>(find.byType(FeuilleExporter)).ids,
    hasLength(2),
  );
  await tester.tap(find.byKey(const ValueKey<String>('exporter-liste')));
  await laisser(tester);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final Size taille in _tailles) {
    final String ou = '${taille.width.toInt()}';

    for (final String nom in <String>[
      'eleves',
      'eleves par famille',
      'familles',
      'enseignants',
      'candidatures',
      'equipe',
      'comptes de la direction',
    ]) {
      testWidgets('$nom, $ou : « Exporter » ouvre la feuille pour les deux '
          'cochees, et elles seules', (WidgetTester tester) async {
        await _liste(nom).monter(tester, taille);
        await _cocher(tester, <int>[0, 2]);
        await tester.tap(find.byKey(BarreChoix.cleExporter));
        await laisser(tester);
        if (nom == 'comptes de la direction') {
          // Ces comptes ne sont pas dans l'equipe de ce banc : on le dit.
          expect(_exclues(tester), contains(personne(2)));
          expect(find.byKey(cleFermerAnnonce), findsOneWidget);
          return;
        }
        // Eleves et enseignants : la feuille « Exporter » propose d'abord une
        // fiche par personne cochee, et la liste dessous.
        await _versLaListe(tester, nom);
        final FeuilleListe f = tester.widget<FeuilleListe>(
          find.byType(FeuilleListe),
        );
        expect(f.source.choisis.map((LigneListe l) => l.nom).toSet(), <String>{
          personne(0),
          personne(2),
        });
      });
    }

    testWidgets('eleves, $ou : sans case cochee, « Exporter » prend toute la '
        'liste filtree', (WidgetTester tester) async {
      await _liste('eleves').monter(tester, taille);
      await tester.tap(find.byKey(ClesListeImprimee.lien));
      await laisser(tester);
      final FeuilleListe f = tester.widget<FeuilleListe>(
        find.byType(FeuilleListe),
      );
      expect(f.source.choisis, isEmpty);
      expect(f.source.total, combien);
    });

    testWidgets('classes, $ou : « Exporter » porte la liste filtree', (
      WidgetTester tester,
    ) async {
      await classesAExporter.monter(tester, taille);
      await tester.tap(find.byKey(ClesListeImprimee.lien));
      await laisser(tester);
      final SourceListe s = tester
          .widget<FeuilleListe>(find.byType(FeuilleListe))
          .source;
      expect(s.type, TypeListe.classes);
      expect(s.total, combien);
      expect(s.apercu.first.valeurs['horaire'], contains('18'));
    });

    testWidgets('eleves, $ou : « Ecrire » part une fois par famille, nomme '
        'l eleve sans famille, et dit le bilan', (WidgetTester tester) async {
      final Releve r = await _liste('eleves').monter(tester, taille);
      // La troisieme n'a pas de famille.
      await _cocher(tester, <int>[0, 1, 2]);
      await toucherActionDeLaBarre(tester, null, t.choisir.actions.ecrire);
      expect(find.byType(FeuilleEcrireFamilles), findsOneWidget);
      expect(_exclues(tester), contains(personne(2)));
      expect(_exclues(tester), contains(t.choisir.raisons.sansFamille));
      await tester.enterText(
        find.byKey(FeuilleEcrireFamille.cleSujet),
        'Rentree',
      );
      await tester.enterText(
        find
            .descendant(
              of: find.byType(FeuilleEcrireFamilles),
              matching: find.byType(EditableText),
            )
            .last,
        'Bonjour.',
      );
      await tester.ensureVisible(
        find.byKey(FeuilleEcrireFamille.cleEnvoyer, skipOffstage: false),
      );
      await laisser(tester, fois: 2);
      await tester.tap(find.byKey(FeuilleEcrireFamille.cleEnvoyer));
      await laisser(tester);
      expect(r.courriels.envois.map((e) => e.foyer).toList(), <String>[
        'f0',
        'f1',
      ]);
      expect(find.text(t.choisir.ecrire.partis(n: 2)), findsOneWidget);
      await tester.tap(find.byKey(FeuilleEcrireFamilles.cleFermer));
      await laisser(tester);
      // Celle qui n'a rien recu reste seule cochee.
      expect(find.text(t.ge.eleves.choisis(n: 1)), findsOneWidget);
    });

    testWidgets('eleves, $ou : « Ajouter a une classe » nomme ceux qui en ont '
        'deja une, et place les autres', (WidgetTester tester) async {
      final Releve r = await _liste('eleves').monter(tester, taille);
      await _cocher(tester, <int>[0, 1, 2]);
      await toucherActionDeLaBarre(tester, null, t.choisir.actions.classe);
      expect(_exclues(tester), contains(personne(1)));
      expect(_exclues(tester), isNot(contains(personne(0))));
      await tester.tap(find.byKey(cleContinuer));
      await laisser(tester);
      expect(find.byType(PanneauPlacerGroupe), findsOneWidget);
      await tester.ensureVisible(find.byKey(PanneauPlacerGroupe.clePlacer));
      await laisser(tester, fois: 2);
      await tester.tap(find.byKey(PanneauPlacerGroupe.clePlacer));
      await laisser(tester);
      expect(r.placements.gestes, isNotEmpty);
    });
  }

  testWidgets('familles : « Supprimer » nomme la famille sans titulaire et '
      'supprime l autre', (WidgetTester tester) async {
    final Releve r = await _liste('familles')
        .monter(tester, const Size(1440, 900));
    await _cocher(tester, <int>[6, 7]);
    await toucherActionDeLaBarre(
      tester,
      FamillesPage.cleSupprimerSelection,
      t.choisir.actions.supprimer,
    );
    expect(_exclues(tester), contains(personne(7)));
    await tester.tap(find.byKey(cleContinuer));
    await laisser(tester);
    expect(r.retraits, isEmpty, reason: 'la confirmation vient encore');
    await tester.tap(find.text(t.admin.comptes.retrait.confirmerUn).last);
    await laisser(tester);
    expect(r.retraits.single, <String>['tit6']);
  });

  testWidgets('comptes de la direction : « Supprimer » n est jamais offert', (
    WidgetTester tester,
  ) async {
    await _liste('comptes de la direction')
        .monter(tester, const Size(1440, 900));
    await _cocher(tester, <int>[0]);
    expect(find.byKey(BarreChoix.cleExporter), findsOneWidget);
    expect(find.byKey(BarreChoix.cleAutres), findsNothing);
    expect(find.text(t.choisir.actions.supprimer), findsNothing);
  });

  testWidgets('390 : « Tout cocher » coche les trente, le compte est exact', (
    WidgetTester tester,
  ) async {
    await _liste('eleves').monter(tester, const Size(390, 844));
    await _cocher(tester, <int>[3]);
    expect(find.text(t.ge.eleves.choisis(n: 1)), findsOneWidget);
    await tester.tap(find.byKey(BarreChoix.cleToutCocher));
    await laisser(tester);
    expect(find.text(t.ge.eleves.choisis(n: combien)), findsOneWidget);
    expect(find.byKey(BarreChoix.cleToutCocher), findsNothing);
  });

  testWidgets('paiements : « Exporter » porte tous les eleves de la page, avec '
      'ce que la ligne dit', (WidgetTester tester) async {
    await monterRecrutement(
      tester,
      chemin: '/paiements',
      ecran: (_) =>
          const Scaffold(body: SingleChildScrollView(child: PaiementsBloc())),
      largeur: 1280,
      hauteur: 2400,
      surcharges: <Override>[
        portListeImprimeeProvider.overrideWithValue(_Papiers()),
        elevesPourPaiementProvider.overrideWith(
          (Ref _) async => const <ElevePourPaiement>[
            ElevePourPaiement(
              profilId: 'e1',
              prenom: 'Amine',
              nom: 'Exemple',
              resteAPayer: Montant(5500, 'USD'),
            ),
            ElevePourPaiement(
              profilId: 'e2',
              prenom: 'Salma',
              nom: 'Exemple',
              resteAPayer: Montant(0, 'USD'),
            ),
          ],
        ),
      ],
    );
    await tester.tap(find.byKey(ClesListeImprimee.lien));
    await laisser(tester);
    final SourceListe s = tester
        .widget<FeuilleListe>(find.byType(FeuilleListe))
        .source;
    expect(s.type, TypeListe.paiements);
    expect(
      s.apercu.map((LigneListe l) => '${l.nom} ${l.valeurs['reste']}'),
      <Matcher>[contains('55'), contains(t.admin.finance.pai.aJourValeur)],
    );
  });
}

class _Papiers implements PortListeImprimee {
  @override
  Future<Map<String, Map<String, String>>> preparer({
    required TypeListe type,
    required List<String> ids,
    required List<String> donnees,
    required FormeListe forme,
  }) async => const <String, Map<String, String>>{};
}
