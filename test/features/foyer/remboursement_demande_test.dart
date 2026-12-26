// Demander le remboursement d'un paiement, sur les vrais ecrans de la famille
// et l'adaptateur de l'application ; le serveur est en memoire et rend de vraies
// reponses de la base. Directeur, 24/12/2026 : « Ce qui est paye est
// remboursable : demande avec une raison, validee par la direction, visible par
// l'eleve, la famille et la direction. »

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/choice_card_group.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/features/compte/paiements_page.dart';
import 'package:rewayah_academy/features/foyer/demande_remboursement.dart';
import 'package:rewayah_academy/features/foyer/ligne_membre.dart'
    show dateEcheance;
import 'package:rewayah_academy/features/foyer/remboursement_paiement.dart';

import '../../fixtures/tuteur/faux_capacites.dart';
import '../../support/documents_attestes.dart';
import '../compte/support_compte.dart';
import 'support_remboursement.dart';

/// Un paiement confirme, sans recu.
PaiementFoyer _paiement({String statut = 'confirme', bool recu = false}) =>
    PaiementFoyer(
      id: '174',
      montantMineur: 5500,
      devise: 'USD',
      statutServeur: statut,
      date: DateTime.utc(2026, 12, 24, 9),
      justificatifDisponible: recu,
    );

Finder _ligne() => find.byKey(const ValueKey<String>('paiement-174'));

Finder _raison(RaisonRemboursement r) =>
    find.byKey(ClesDemandeRemboursement.raison(r));

Finder _impossible(RaisonRemboursement r) =>
    find.byKey(ClesDemandeRemboursement.impossible(r));

/// Les textes lus sous [parent], colles.
String _lu(WidgetTester tester, Finder parent) => simple(
  tester
      .widgetList<RichText>(
        find.descendant(of: parent, matching: find.byType(RichText)),
      )
      .map((RichText r) => r.text.toPlainText())
      .join('\n'),
);

void main() {
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    poserMonHorlogePourTest(horlogeParis);
  });
  tearDown(() => poserMonHorlogePourTest(null));

  Future<void> ouvrirPaiements(
    WidgetTester tester,
    ServeurRemboursement serveur, {
    PaiementFoyer? paiement,
    Size taille = const Size(390, 2400),
    bool horsLigne = false,
    Stream<bool>? reseau,
  }) => monterCompte(
    tester,
    depart: Routes.compteTuteurSousPage('paiements'),
    taille: taille,
    surcharges: [
      portPaiementsFoyerProvider.overrideWithValue(
        FauxPaiementsFoyer(paiements: [paiement ?? _paiement()]),
      ),
      portDocumentsAttestesProvider.overrideWithValue(
        FauxPortAttestes(const DocumentsPersonne()),
      ),
      ...surchargesRemboursement(serveur, horsLigne: horsLigne, reseau: reseau),
    ],
  );

  Future<void> ouvrirDemande(
    WidgetTester tester,
    ServeurRemboursement serveur, {
    Size taille = const Size(390, 2400),
    Stream<bool>? reseau,
  }) async {
    await ouvrirPaiements(tester, serveur, taille: taille, reseau: reseau);
    await toucher(tester, _ligne());
    await tester.pumpAndSettle();
    await toucher(tester, find.byKey(ClesRemboursement.demander));
    await tester.pumpAndSettle();
    expect(find.byKey(ClesDemandeRemboursement.phrase), findsOneWidget);
  }

  // Un cours individuel ne se dit jamais « classe », et le serveur ne dit pas ici
  // lequel des deux l'eleve suit : la famille lit « les cours ».
  test('la famille ne lit jamais « classe », dans aucune langue', () {
    const Map<String, String> mots = <String, String>{
      'fr': 'classe',
      'ar': 'فصل',
      'en': 'class',
    };
    Iterable<String> textes(Object? noeud) sync* {
      if (noeud is String) yield noeud;
      if (noeud is Map<String, dynamic>) {
        for (final Object? valeur in noeud.values) {
          yield* textes(valeur);
        }
      }
    }

    for (final MapEntry<String, String> langue in mots.entries) {
      final Map<String, dynamic> tout = objet(
        jsonDecode(
          File('assets/i18n/${langue.key}.i18n.json').readAsStringSync(),
        ),
      );
      final Map<String, dynamic> famille = <String, dynamic>{
        ...objet(tout['remboursement']),
      }..remove('direction');
      final List<String> lus = textes(famille).toList();
      expect(lus, isNotEmpty);
      expect(
        lus.where((String x) => x.toLowerCase().contains(langue.value)),
        isEmpty,
        reason: langue.key,
      );
    }
  });

  group('le paiement s ouvre sur son remboursement', () {
    testWidgets('ce qui est paye, pour quel eleve, et de quoi le demander', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement();
      await ouvrirPaiements(tester, serveur);
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      final Finder bloc = find.byKey(ClesRemboursement.bloc);
      expect(bloc, findsOneWidget);
      final String lu = _lu(tester, bloc);
      expect(lu, contains('Payé'));
      expect(lu, contains(r'55 $'));
      expect(lu, contains('Nour'));
      expect(lu, isNot(contains('Déjà rendu')));
      expect(find.byKey(ClesRemboursement.demander), findsOneWidget);
      // Ouvrir n'ecrit rien.
      expect(serveur.recus('remboursement_demander'), isEmpty);
      expect(serveur.recus('remboursement_prevoir').first, <String, Object?>{
        'p_paiement': 174,
      });
    });

    testWidgets('avec un recu : le recu d abord, comme avant, puis le '
        'remboursement dans la meme feuille', (WidgetTester tester) async {
      await ouvrirPaiements(
        tester,
        ServeurRemboursement(),
        paiement: _paiement(recu: true),
      );
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      final Finder recu = find.text(t.documentsAttestes.recu.titre);
      final Finder bloc = find.byKey(ClesRemboursement.bloc);
      expect(recu, findsOneWidget);
      expect(bloc, findsOneWidget);
      expect(tester.getTopLeft(recu).dy, lessThan(tester.getTopLeft(bloc).dy));
      // Le titre dit « recu » : la date du paiement se lit dans le bloc.
      expect(_lu(tester, bloc), contains('24 décembre 2026'));
      await toucher(tester, find.byKey(ClesRemboursement.demander));
      await tester.pumpAndSettle();
      expect(recu, findsNothing);
      expect(find.byKey(ClesDemandeRemboursement.phrase), findsOneWidget);
    });

    testWidgets('avec un recu et la base d avant : le recu seul', (
      WidgetTester tester,
    ) async {
      await ouvrirPaiements(
        tester,
        ServeurRemboursement()..fonctionsAbsentes = true,
        paiement: _paiement(recu: true),
      );
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      expect(find.text(t.documentsAttestes.recu.titre), findsOneWidget);
      expect(find.byKey(ClesRemboursement.bloc), findsNothing);
      expect(find.text(t.remboursement.titre), findsNothing);
    });

    testWidgets('hors ligne, jamais lu : ce qui manque, et relire', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..echecPrevision = refusBase('504');
      await ouvrirPaiements(tester, serveur, horsLigne: true);
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      final String lu = _lu(tester, find.byKey(ClesRemboursement.bloc));
      expect(lu, contains(simple(t.remboursement.sansDonnees)));
      expect(lu, contains(t.commun.etats.actions.reessayer));
    });

    testWidgets('tout est deja rendu : la somme se lit, aucun bouton', (
      WidgetTester tester,
    ) async {
      final Map<String, dynamic> p = prevoir('dans_delai')
        ..['dejaRendu'] = <String, Object?>{'mineur': 5500, 'devise': 'USD'}
        ..['reste'] = <String, Object?>{'mineur': 0, 'devise': 'USD'};
      await ouvrirPaiements(tester, ServeurRemboursement(prevision: p));
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      expect(
        _lu(tester, find.byKey(ClesRemboursement.bloc)),
        contains('Déjà rendu'),
      );
      expect(find.byKey(ClesRemboursement.demander), findsNothing);
    });

    testWidgets('conteste aupres de la banque : dit, jamais « deja rendu », '
        'aucun bouton', (WidgetTester tester) async {
      await ouvrirPaiements(
        tester,
        ServeurRemboursement(prevision: prevoir('contestee')),
      );
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      final String lu = _lu(tester, find.byKey(ClesRemboursement.bloc));
      expect(lu, contains(simple(t.remboursement.demande.causes.contestee)));
      expect(lu, isNot(contains(simple(t.remboursement.dejaRendu))));
      expect(find.byKey(ClesRemboursement.demander), findsNothing);
    });

    testWidgets('un paiement encore en confirmation ne s ouvre pas', (
      WidgetTester tester,
    ) async {
      await ouvrirPaiements(
        tester,
        ServeurRemboursement(),
        paiement: _paiement(statut: 'en_confirmation'),
      );
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      expect(find.byKey(ClesRemboursement.bloc), findsNothing);
    });

    testWidgets('la base d avant : la page reste comme avant, sans erreur', (
      WidgetTester tester,
    ) async {
      await ouvrirPaiements(
        tester,
        ServeurRemboursement()..fonctionsAbsentes = true,
      );
      expect(find.byType(SuiviIllisible), findsNothing);
      expect(
        tester
            .widget<GroupeReglages>(find.byType(GroupeReglages))
            .lignes
            .single
            .onPress,
        isNull,
      );
    });

    testWidgets('un second parent ne peut rien demander, sans erreur', (
      WidgetTester tester,
    ) async {
      await ouvrirPaiements(
        tester,
        ServeurRemboursement()..echecDemandes = refusBase('42501'),
      );
      expect(find.byType(SuiviIllisible), findsNothing);
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      expect(find.byKey(ClesRemboursement.bloc), findsNothing);
    });

    testWidgets(
      'le detail est refuse : qui peut demander, sans « Reessayer »',
      (WidgetTester tester) async {
        await ouvrirPaiements(
          tester,
          ServeurRemboursement()..echecPrevision = refusBase('42501'),
        );
        await toucher(tester, _ligne());
        await tester.pumpAndSettle();
        final String lu = _lu(tester, find.byKey(ClesRemboursement.bloc));
        expect(lu, contains(simple(t.remboursement.pasPayeur)));
        expect(lu, isNot(contains(t.commun.reessayer)));
      },
    );

    testWidgets('le detail n a pas pu etre lu : ce qui manque, et relire', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..echecPrevision = refusBase('504');
      await ouvrirPaiements(tester, serveur);
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      final Finder bloc = find.byKey(ClesRemboursement.bloc);
      expect(_lu(tester, bloc), contains(simple(t.remboursement.erreur)));
      serveur.echecPrevision = null;
      await tester.tap(
        find.descendant(of: bloc, matching: find.text(t.commun.reessayer)),
      );
      await tester.pumpAndSettle();
      expect(_lu(tester, bloc), contains(r'55 $'));
    });

    testWidgets('les demandes n ont pas pu etre lues : c est dit au-dessus des '
        'paiements, avec de quoi relire', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..echecDemandes = refusBase('504');
      await ouvrirPaiements(tester, serveur);
      expect(find.text(t.remboursement.erreurSuivi), findsOneWidget);
      expect(_ligne(), findsOneWidget);
      serveur.echecDemandes = null;
      await toucher(tester, find.byKey(ClesRemboursement.relireSuivi));
      await tester.pumpAndSettle();
      expect(find.text(t.remboursement.erreurSuivi), findsNothing);
    });

    for (final String code in <String>['PGRST202', '42883']) {
      testWidgets('la fonction n existe pas encore ($code) : aucune phrase, '
          'meme quand une relecture est ensuite coupee', (
        WidgetTester tester,
      ) async {
        final ServeurRemboursement serveur = ServeurRemboursement()
          ..fonctionsAbsentes = true
          ..codeAbsence = code;
        await ouvrirPaiements(tester, serveur);
        expect(find.byType(SuiviIllisible), findsNothing);
        expect(_ligne(), findsOneWidget);

        serveur
          ..fonctionsAbsentes = false
          ..echecDemandes = TimeoutException('sans reponse');
        final int avant = serveur.recus('mes_demandes_remboursement').length;
        final ProviderContainer c = ProviderScope.containerOf(
          tester.element(_ligne()),
        )..invalidate(mesDemandesRemboursementProvider);
        await tester.pumpAndSettle();
        expect(
          serveur.recus('mes_demandes_remboursement').length,
          greaterThan(avant),
        );
        expect(find.byType(SuiviIllisible), findsNothing);

        // Installee depuis : lue une fois, sa coupure se dit de nouveau.
        serveur.echecDemandes = null;
        c.invalidate(mesDemandesRemboursementProvider);
        await tester.pumpAndSettle();
        serveur.echecDemandes = TimeoutException('sans reponse');
        c.invalidate(mesDemandesRemboursementProvider);
        await tester.pumpAndSettle();
        expect(find.text(t.remboursement.erreurSuivi), findsOneWidget);
        expect(find.byKey(ClesRemboursement.relireSuivi), findsOneWidget);
      });
    }

    testWidgets('la meme coupure sur la base d avant : « Reessayer » relit, et '
        'la page redevient celle d avant', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..echecDemandes = TimeoutException('sans reponse');
      await ouvrirPaiements(tester, serveur);
      expect(find.text(t.remboursement.erreurSuivi), findsOneWidget);
      serveur.fonctionsAbsentes = true;
      await toucher(tester, find.byKey(ClesRemboursement.relireSuivi));
      await tester.pumpAndSettle();
      expect(find.byType(SuiviIllisible), findsNothing);
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      expect(find.byKey(ClesRemboursement.bloc), findsNothing);
      expect(serveur.recus('remboursement_demander'), isEmpty);
    });
  });

  group('ce que le contrat prevoit se lit avant de demander', () {
    testWidgets('dans le delai : l annulation d abord, sa somme, sa classe, et '
        'le dernier jour entier du delai', (WidgetTester tester) async {
      await ouvrirDemande(tester, ServeurRemboursement());
      // Le serveur rend le minuit du 8 janvier : le dernier jour est le 7.
      expect(
        find.text(t.remboursement.demande.delai(date: '7 janvier 2027')),
        findsOneWidget,
      );
      final ChoiceCardGroup choix = tester.widget<ChoiceCardGroup>(
        find.byType(ChoiceCardGroup),
      );
      expect(
        <String>[for (final OptionChoix o in choix.options) o.valeur],
        <String>['retractation', 'autre'],
      );
      // Rien n'est choisi a la place de la personne.
      expect(choix.valeurInitiale, isNull);
      expect(find.byKey(ClesDemandeRemboursement.envoyer), findsNothing);
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.choisir,
      );
      final String lu = _lu(tester, _raison(RaisonRemboursement.retractation));
      expect(lu, contains(r'46,54 $'));
      expect(lu, contains('2 séances'));
      expect(lu, contains('Les cours de Nour s\'arrêtent'));
    });

    testWidgets('« Autre » : aucune somme, la direction decide', (
      WidgetTester tester,
    ) async {
      await ouvrirDemande(tester, ServeurRemboursement());
      final String lu = _lu(tester, _raison(RaisonRemboursement.autre));
      expect(lu, contains(simple(t.remboursement.demande.prevu.autre)));
      expect(lu, isNot(contains(r'$')));
    });

    testWidgets('une raison impossible dit pourquoi, sans bouton', (
      WidgetTester tester,
    ) async {
      await ouvrirDemande(tester, ServeurRemboursement());
      final c = t.remboursement.demande.causes;
      final Map<RaisonRemboursement, String> attendues =
          <RaisonRemboursement, String>{
            RaisonRemboursement.pasCommence: c.coursCommences,
            RaisonRemboursement.enDouble: c.unSeulPaiement,
            RaisonRemboursement.mauvaiseSomme: c.sommeConforme,
            RaisonRemboursement.arret: c.moisCommence(date: '31 décembre 2026'),
          };
      attendues.forEach((RaisonRemboursement r, String phrase) {
        expect(
          _lu(tester, _impossible(r)),
          contains(simple(phrase)),
          reason: r.name,
        );
        expect(_raison(r), findsNothing, reason: r.name);
      });
      // Et les deux questions du contrat qui ne sont pas des remboursements.
      expect(
        _lu(
          tester,
          find.byKey(
            ClesDemandeRemboursement.jamais(JamaisRembourse.seanceManquee),
          ),
        ),
        contains(simple(t.remboursement.demande.jamais.seanceManqueePhrase)),
      );
      expect(
        _lu(
          tester,
          find.byKey(
            ClesDemandeRemboursement.jamais(JamaisRembourse.seanceAnnulee),
          ),
        ),
        contains(simple(t.remboursement.demande.jamais.seanceAnnuleePhrase)),
      );
      // Aucune de ces lignes ne se touche.
      final GroupeReglages lignes = tester.widget<GroupeReglages>(
        find.ancestor(
          of: _impossible(RaisonRemboursement.arret),
          matching: find.byType(GroupeReglages),
        ),
      );
      expect(
        lignes.lignes.where((LigneRubrique l) => l.onPress != null),
        isEmpty,
      );
    });

    testWidgets('le delai passe : le dernier jour ou l on pouvait annuler', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement(
        prevision: prevoir('arret'),
      );
      await ouvrirDemande(tester, serveur);
      final DateTime fin = DateTime.parse(
        serveur.prevision['finDelai'] as String,
      );
      expect(fin.toUtc().hour, 0);
      final String lu = _lu(
        tester,
        _impossible(RaisonRemboursement.retractation),
      );
      // Le serveur rend le minuit du jour d'apres : le dernier jour est la
      // veille.
      final DateTime dernier = fin.subtract(const Duration(days: 1));
      final String attendu = simple(
        t.remboursement.demande.causes.delaiPasse(date: dateEcheance(dernier)),
      );
      expect(lu, contains(attendu));
      expect(find.textContaining(t.remboursement.demande.question), findsOne);
    });

    testWidgets('l arret : les mois a venir, et le dernier jour des cours', (
      WidgetTester tester,
    ) async {
      final Map<String, dynamic> p = prevoir('arret');
      final Map<String, dynamic> arret = raisonDe(p, 'arret');
      expect(arret['possible'], isTrue, reason: 'le vrai cas du serveur');
      await ouvrirDemande(tester, ServeurRemboursement(prevision: p));
      final String lu = _lu(tester, _raison(RaisonRemboursement.arret));
      expect(lu, contains(r'55 $'));
      final DateTime fin = DateTime.parse(arret['finLe'] as String);
      expect(lu, contains('${fin.day} '));
      await toucher(tester, _raison(RaisonRemboursement.arret));
      await tester.pumpAndSettle();
      // Le bouton dit la date de fin.
      expect(
        tester
            .widget<ActionPrincipale>(
              find.byKey(ClesDemandeRemboursement.envoyer),
            )
            .libelle,
        startsWith('Demander et arrêter le ${fin.day} '),
      );
    });

    for (final (String cas, RaisonRemboursement raison, String somme)
        in <(String, RaisonRemboursement, String)>[
          ('double', RaisonRemboursement.enDouble, r'55 $'),
          ('mauvaise_somme', RaisonRemboursement.mauvaiseSomme, r'16,50 $'),
        ]) {
      testWidgets('${raison.name} : la somme, et la classe ne change pas', (
        WidgetTester tester,
      ) async {
        await ouvrirDemande(
          tester,
          ServeurRemboursement(prevision: prevoir(cas)),
        );
        final String lu = _lu(tester, _raison(raison));
        expect(lu, contains(somme));
        expect(lu, contains(simple(t.remboursement.demande.classe.reste)));
      });
    }

    testWidgets('aucun cours n a commence : le mois en entier', (
      WidgetTester tester,
    ) async {
      await ouvrirDemande(
        tester,
        ServeurRemboursement(prevision: prevoir('mauvaise_somme')),
      );
      expect(
        _lu(tester, _raison(RaisonRemboursement.pasCommence)),
        contains(r'55 $'),
      );
      // Et l'annulation, sans seance suivie, rend tout, sans compter de seance.
      final String annulation = _lu(
        tester,
        _raison(RaisonRemboursement.retractation),
      );
      expect(annulation, contains(r'55 $'));
      expect(annulation, isNot(contains('0 séance')));
    });

    testWidgets('une seule raison vaut : elle se deduit, le message s ecrit '
        'tout de suite', (WidgetTester tester) async {
      await ouvrirDemande(
        tester,
        ServeurRemboursement(prevision: prevoir('hors_delai')),
      );
      expect(find.byType(ChoiceCardGroup), findsNothing);
      expect(find.byKey(ClesDemandeRemboursement.mot), findsOneWidget);
      expect(find.text(t.remboursement.demande.prevu.autre), findsOneWidget);
      expect(find.byKey(ClesDemandeRemboursement.envoyer), findsOneWidget);
    });

    testWidgets('l eleve adulte lit « vous », pas son prenom', (
      WidgetTester tester,
    ) async {
      final Map<String, dynamic> p = prevoir('dans_delai')
        ..['eleveId'] = 'p-guardian';
      await ouvrirDemande(tester, ServeurRemboursement(prevision: p));
      final String lu = _lu(tester, _raison(RaisonRemboursement.retractation));
      expect(lu, contains(simple(t.remboursement.demande.classe.sortMoi)));
      expect(lu, isNot(contains('Nour')));
    });
  });

  group('la demande part', () {
    testWidgets('le bouton dit la consequence ; double appui : une demande ; '
        'l attente se voit, puis la phrase est sur le paiement', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..attente = Completer<void>();
      await ouvrirDemande(tester, serveur);
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.pumpAndSettle();
      final Finder bouton = find.byKey(ClesDemandeRemboursement.envoyer);
      expect(
        tester.widget<ActionPrincipale>(bouton).libelle,
        'Demander et arrêter les cours',
      );
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.attend,
      );
      await tester.tap(bouton);
      await tester.tap(bouton, warnIfMissed: false);
      await tester.pump();
      expect(tester.widget<ActionPrincipale>(bouton).enCours, isTrue);
      // Rien n'est annonce avant la reponse.
      expect(avisDit(tester, find.byType(PaiementsComptePage)), isNull);
      serveur.attente!.complete();
      await tester.pumpAndSettle();
      final List<Map<String, dynamic>> envois = serveur.recus(
        'remboursement_demander',
      );
      expect(envois, hasLength(1));
      expect(envois.single['p_paiement'], 174);
      expect(envois.single['p_raison'], 'retractation');
      expect(envois.single['p_mot'], isNull);
      expect(envois.single['p_cle'], hasLength(36));
      // La feuille se ferme ; la phrase est sur la ligne du paiement.
      expect(find.byKey(ClesDemandeRemboursement.phrase), findsNothing);
      expect(
        avisDit(tester, find.byType(PaiementsComptePage)),
        t.remboursement.demande.envoyee,
      );
      expect(_lu(tester, _ligne()), contains(r'46,54 $'));
      expect(_lu(tester, _ligne()), contains('demandé'));
      // Une demande en cours ne se refait pas.
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      expect(find.byKey(ClesRemboursement.demander), findsNothing);
    });

    testWidgets('« Autre » exige quelques mots, dits sous le champ, puis les '
        'envoie', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement();
      await ouvrirDemande(tester, serveur);
      expect(find.byKey(ClesDemandeRemboursement.mot), findsNothing);
      await toucher(tester, _raison(RaisonRemboursement.autre));
      await tester.pumpAndSettle();
      await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pumpAndSettle();
      expect(find.text(t.remboursement.demande.mot.requis), findsOneWidget);
      expect(serveur.recus('remboursement_demander'), isEmpty);
      await tester.enterText(
        find.byKey(ClesDemandeRemboursement.mot),
        '  Nous déménageons.  ',
      );
      await tester.pump();
      expect(find.text(t.remboursement.demande.mot.requis), findsNothing);
      await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pumpAndSettle();
      final Map<String, dynamic> envoi = serveur
          .recus('remboursement_demander')
          .single;
      expect(envoi['p_raison'], 'autre');
      expect(envoi['p_mot'], 'Nous déménageons.');
    });

    testWidgets('un message trop long se dit avant l envoi', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement(
        prevision: prevoir('hors_delai'),
      );
      await ouvrirDemande(tester, serveur);
      await tester.enterText(
        find.byKey(ClesDemandeRemboursement.mot),
        'a' * (motRemboursementMax + 1),
      );
      await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pumpAndSettle();
      expect(
        find.text(t.remboursement.demande.mot.tropLong(n: motRemboursementMax)),
        findsOneWidget,
      );
      expect(serveur.recus('remboursement_demander'), isEmpty);
    });

    testWidgets('un cours donne entre-temps : la cause se dit, la liste se '
        'relit, le choix repart de zero', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement(
        prevision: prevoir('mauvaise_somme'),
      );
      await ouvrirDemande(tester, serveur);
      await toucher(tester, _raison(RaisonRemboursement.pasCommence));
      await tester.pumpAndSettle();
      serveur
        ..echecDemande = refusBase('RB002', 'cours_commences')
        ..prevision = prevoir('dans_delai');
      await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pumpAndSettle();
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.causes.coursCommences,
      );
      expect(_raison(RaisonRemboursement.pasCommence), findsNothing);
      expect(_impossible(RaisonRemboursement.pasCommence), findsOneWidget);
      expect(find.byKey(ClesDemandeRemboursement.envoyer), findsNothing);
    });

    for (final (String code, String Function() phrase, bool reste)
        in <(String, String Function(), bool)>[
          ('RB001', () => t.remboursement.demande.choisir, true),
          ('RB004', () => t.remboursement.demande.causes.enRoute, false),
          ('42501', () => t.remboursement.pasPayeur, false),
          ('P0002', () => t.remboursement.demande.refus.introuvable, false),
          ('PGRST202', () => t.remboursement.demande.refus.indisponible, false),
          ('XX000', () => t.remboursement.demande.refus.panne, true),
        ]) {
      testWidgets('refus $code : sa phrase, jamais « connexion »', (
        WidgetTester tester,
      ) async {
        final ServeurRemboursement serveur = ServeurRemboursement()
          ..echecDemande = refusBase(code);
        await ouvrirDemande(tester, serveur);
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        await tester.pumpAndSettle();
        await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
        await tester.pumpAndSettle();
        final String dit = texteDe(tester, ClesDemandeRemboursement.phrase);
        expect(dit, phrase());
        expect(dit.toLowerCase(), isNot(contains('connexion')));
        expect(
          find.byKey(ClesDemandeRemboursement.envoyer),
          reste ? findsOneWidget : findsNothing,
        );
      });
    }

    for (final (String code, String Function() phrase)
        in <(String, String Function())>[
          ('RB003', () => t.remboursement.demande.mot.requis),
          (
            '22023',
            () => t.remboursement.demande.mot.tropLong(n: motRemboursementMax),
          ),
        ]) {
      testWidgets('refus $code : dit sous le message', (
        WidgetTester tester,
      ) async {
        final ServeurRemboursement serveur = ServeurRemboursement(
          prevision: prevoir('hors_delai'),
        )..echecDemande = refusBase(code);
        await ouvrirDemande(tester, serveur);
        await tester.enterText(
          find.byKey(ClesDemandeRemboursement.mot),
          'Quelques mots.',
        );
        await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
        await tester.pumpAndSettle();
        expect(find.text(phrase()), findsOneWidget);
      });
    }

    testWidgets('le serveur n a pas repondu : « Verifier », la meme cle, et '
        'rien ne change entre les deux', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..echecDemande = refusBase('504');
      await ouvrirDemande(tester, serveur);
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.pumpAndSettle();
      final Finder bouton = find.byKey(ClesDemandeRemboursement.envoyer);
      await toucher(tester, bouton);
      await tester.pumpAndSettle();
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.refus.inconnu,
      );
      expect(
        tester.widget<ActionPrincipale>(bouton).libelle,
        t.remboursement.demande.boutons.verifier,
      );
      // Le choix ne bouge plus : la cle rejouee porte la meme demande.
      await tester.tap(_raison(RaisonRemboursement.autre), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(ClesDemandeRemboursement.mot), findsNothing);
      serveur.echecDemande = null;
      await toucher(tester, bouton);
      await tester.pumpAndSettle();
      final List<Map<String, dynamic>> envois = serveur.recus(
        'remboursement_demander',
      );
      expect(envois, hasLength(2));
      expect(envois.first['p_cle'], envois.last['p_cle']);
      expect(envois.last['p_raison'], 'retractation');
    });

    testWidgets('sans reponse, feuille fermee : la demande enregistree se lit '
        'quand meme sur le paiement', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..echecDemande = refusBase('504');
      await ouvrirDemande(tester, serveur);
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.pumpAndSettle();
      // La base l'a ecrite, la reponse s'est perdue.
      serveur.demandes = <Object?>[
        <String, Object?>{...demandeA('demandee'), 'paiementId': '174'},
      ];
      await toucher(tester, find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byKey(ClesDemandeRemboursement.phrase)))
          .pop();
      await tester.pumpAndSettle();
      expect(find.byKey(ClesDemandeRemboursement.phrase), findsNothing);
      expect(_lu(tester, _ligne()), contains('demandé'));
    });

    testWidgets('sans reponse, puis sans reseau : « Verifier » reste sous la '
        'phrase qui le nomme', (WidgetTester tester) async {
      final StreamController<bool> reseau = StreamController<bool>()
        ..add(false);
      addTearDown(reseau.close);
      await ouvrirDemande(
        tester,
        ServeurRemboursement()..echecDemande = refusBase('504'),
        reseau: reseau.stream,
      );
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.pumpAndSettle();
      final Finder bouton = find.byKey(ClesDemandeRemboursement.envoyer);
      await toucher(tester, bouton);
      await tester.pumpAndSettle();
      reseau.add(true);
      await tester.pumpAndSettle();
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.refus.inconnu,
      );
      expect(
        tester.widget<ActionPrincipale>(bouton).libelle,
        t.remboursement.demande.boutons.verifier,
      );
    });

    testWidgets('tout vient d etre rendu, feuille ouverte : la cause se dit, '
        'plus rien a choisir', (WidgetTester tester) async {
      final ServeurRemboursement serveur = ServeurRemboursement();
      await ouvrirDemande(tester, serveur);
      final Map<String, dynamic> p = prevoir('dans_delai');
      serveur.prevision = <String, dynamic>{
        ...p,
        'reste': <String, dynamic>{...objet(p['reste']), 'mineur': 0},
        'raisons': <Map<String, dynamic>>[
          for (final Object? r in p['raisons'] as List<Object?>)
            <String, dynamic>{
              ...objet(r),
              'possible': false,
              'cause': 'deja_rendu',
            },
        ],
      };
      ProviderScope.containerOf(
        tester.element(find.byKey(ClesDemandeRemboursement.phrase)),
      ).invalidate(previsionRemboursementProvider('174'));
      await tester.pumpAndSettle();
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.causes.dejaRendu,
      );
      expect(find.byKey(ClesDemandeRemboursement.envoyer), findsNothing);
      expect(find.byType(ChoiceCardGroup), findsNothing);
    });

    testWidgets('conteste aupres de la banque, feuille ouverte : la cause se '
        'dit, l argent retenu ne se lit pas comme rendu', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement();
      await ouvrirDemande(tester, serveur);
      serveur.prevision = prevoir('contestee');
      ProviderScope.containerOf(
        tester.element(find.byKey(ClesDemandeRemboursement.phrase)),
      ).invalidate(previsionRemboursementProvider('174'));
      await tester.pumpAndSettle();
      expect(
        simple(texteDe(tester, ClesDemandeRemboursement.phrase)),
        simple(t.remboursement.demande.causes.contestee),
      );
      expect(find.text(t.remboursement.dejaRendu), findsNothing);
      expect(find.byKey(ClesDemandeRemboursement.envoyer), findsNothing);
      expect(find.byType(ChoiceCardGroup), findsNothing);
    });

    testWidgets('la feuille fermee pendant l envoi : le resultat se dit en '
        'haut, et la phrase arrive sur le paiement', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement()
        ..attente = Completer<void>();
      await ouvrirDemande(tester, serveur);
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pump();
      Navigator.of(tester.element(find.byKey(ClesDemandeRemboursement.phrase)))
          .pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.byKey(ClesDemandeRemboursement.phrase), findsNothing);
      serveur.attente!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        avisDit(tester, find.byType(PaiementsComptePage)),
        t.remboursement.demande.envoyee,
      );
      expect(_lu(tester, _ligne()), contains('demandé'));
    });

    testWidgets('hors ligne : pas de bouton, la phrase dit quand', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement();
      await ouvrirPaiements(tester, serveur, horsLigne: true);
      await toucher(tester, _ligne());
      await tester.pumpAndSettle();
      await toucher(tester, find.byKey(ClesRemboursement.demander));
      await tester.pumpAndSettle();
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.pumpAndSettle();
      expect(
        texteDe(tester, ClesDemandeRemboursement.phrase),
        t.remboursement.demande.horsLigne,
      );
      expect(find.byKey(ClesDemandeRemboursement.envoyer), findsNothing);
    });

    testWidgets('telephone, clavier ouvert : le message et le bouton restent '
        'a l ecran', (WidgetTester tester) async {
      const Size telephone = Size(390, 844);
      const double clavier = 336;
      await ouvrirDemande(
        tester,
        ServeurRemboursement(prevision: prevoir('hors_delai')),
        taille: telephone,
      );
      await tester.tap(find.byKey(ClesDemandeRemboursement.mot));
      tester.view.viewInsets = const FakeViewPadding(bottom: clavier);
      await tester.pumpAndSettle();
      final double bas = telephone.height - clavier;
      final Rect bouton = tester.getRect(
        find.byKey(ClesDemandeRemboursement.envoyer),
      );
      expect(bouton.bottom, lessThanOrEqualTo(bas));
      final Rect champ = tester.getRect(
        find.byKey(ClesDemandeRemboursement.mot),
      );
      expect(champ.top, greaterThan(0));
      expect(champ.top, lessThan(bouton.top));
      // Le bouton se touche vraiment.
      await tester.tap(find.byKey(ClesDemandeRemboursement.envoyer));
      await tester.pumpAndSettle();
      expect(find.text(t.remboursement.demande.mot.requis), findsOneWidget);
    });
  });
}
