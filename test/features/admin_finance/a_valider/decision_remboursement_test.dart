// La direction decide un remboursement dans « A valider », sur les vrais ecrans
// et les vrais adaptateurs ; le serveur est en memoire et part de vraies
// reponses de la base. Directeur, 24/12/2026 : « Ce qui est paye est
// remboursable : demande avec une raison, validee par la direction, visible par
// l'eleve, la famille et la direction. »

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/personnes_modifiees.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/choice_card_group.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/a_valider_page.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/decision_remboursement.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/formulaire_remboursement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';

import '../../foyer/support_remboursement.dart' show objet, refusBase, simple;
import '../reserve_delegation/support_direction.dart';
import 'support_remboursement_direction.dart';

final Finder _agir = find.byKey(ClesDecisionRemboursement.agir);
final Finder _refuser = find.byKey(ClesDecisionRemboursement.refuser);
final Finder _motifRefus = find.byKey(ClesDecisionRemboursement.motifRefus);
final Finder _etape = find.byKey(ClesDecisionRemboursement.etape);
final Finder _phrase = find.byKey(ClesDecisionRemboursement.phrase);
final Finder _somme = find.byKey(ClesFormulaireRemboursement.somme);
final Finder _motif = find.byKey(ClesFormulaireRemboursement.motif);
final Finder _reference = find.byKey(ClesFormulaireRemboursement.reference);
final Finder _quitte = find.byKey(ClesFormulaireRemboursement.quitte);
final Finder _garde = find.byKey(ClesFormulaireRemboursement.garde);

/// Tout ce que dit la feuille.
String _feuille(WidgetTester tester) =>
    luSous(tester, find.byType(DemandeDecidee));

void main() {
  final d = t.remboursement.direction;
  final v = t.comptable.validation;
  final p = t.admin.finance.pai;

  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
  });
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  Future<void> monter(
    WidgetTester tester,
    ServeurDirection serveur, {
    Widget page = const AValiderBloc(),
    Size fenetre = const Size(390, 3200),
    bool horsLigne = false,
    Stream<bool>? reseau,
    double echelle = 1,
    TextDirection sens = TextDirection.ltr,
  }) async {
    taille(tester, fenetre);
    await tester.pumpWidget(
      hoteDirection(
        page,
        horsLigne: horsLigne,
        reseau: reseau,
        echelle: echelle,
        sens: sens,
        surcharges: serveur.surcharges(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ouvre la seule demande [demande] ; rend le serveur.
  Future<ServeurDirection> ouvrir(
    WidgetTester tester,
    Map<String, dynamic> demande, {
    bool horsLigne = false,
    Stream<bool>? reseau,
    Size fenetre = const Size(390, 3200),
    void Function(ServeurDirection s)? avant,
  }) async {
    final ServeurDirection serveur = ServeurDirection(
      demandes: <Map<String, dynamic>>[demande],
    );
    avant?.call(serveur);
    await monter(
      tester,
      serveur,
      horsLigne: horsLigne,
      reseau: reseau,
      fenetre: fenetre,
    );
    await tester.tap(
      find.byKey(AValiderBloc.cleDemande(demande['id'] as String)),
    );
    await tester.pumpAndSettle();
    return serveur;
  }

  Future<void> toucher(WidgetTester tester, Finder cible) async {
    await tester.ensureVisible(cible);
    await tester.pumpAndSettle();
    await tester.tap(cible);
    await tester.pumpAndSettle();
  }

  /// Le bouton plein, puis « Oui » dans la seconde confirmation.
  Future<void> accepter(WidgetTester tester, {bool aLaMain = false}) async {
    await toucher(tester, _agir);
    await toucher(tester, find.text(aLaMain ? d.boutons.noterOui : p.rembOui));
  }

  group('la liste', () {
    testWidgets(
      'chaque demande dit l’eleve, la raison, qui et ou elle en est ; '
      'ce qui attend un geste est en haut',
      (WidgetTester tester) async {
        final ServeurDirection serveur = ServeurDirection();
        await monter(tester, serveur, fenetre: const Size(390, 4200));
        String carte(int i) => luSous(
          tester,
          find.byKey(
            AValiderBloc.cleDemande(serveur.demandes[i]['id'] as String),
          ),
        );
        expect(carte(autreSansSomme), contains(d.raisons.autre));
        expect(carte(autreSansSomme), contains(d.sommeAChoisir));
        expect(carte(autreSansSomme), contains('Demandée par Titulaire3 ES'));
        expect(carte(annulation), contains(d.raisons.retractation));
        expect(carte(arretAEnvoyer), contains(d.pastilles.aEnvoyer));
        expect(carte(echecBanque), contains(d.pastilles.aRelancer));
        expect(carte(echecBanque), contains(simple(d.origine.direction)));
        expect(carte(departRembourse), contains(d.pastilles.rembourse));
        // Un depart porte le nom du titulaire, qui n'a rien demande.
        expect(carte(departRembourse), contains('Préparée par l\'application'));
        expect(carte(departRembourse), isNot(contains('Titulaire16')));
        expect(carte(refusee), contains('Motif : Le mois est commencé.'));

        double haut(int i) => tester
            .getTopLeft(
              find.byKey(
                AValiderBloc.cleDemande(serveur.demandes[i]['id'] as String),
              ),
            )
            .dy;
        final double decidees = tester.getTopLeft(find.text(v.decidees)).dy;
        for (final int i in <int>[
          autreSansSomme,
          annulation,
          arretAEnvoyer,
          echecBanque,
        ]) {
          expect(haut(i), lessThan(decidees), reason: '$i attend la direction');
        }
        expect(haut(refusee), greaterThan(decidees));
        expect(haut(departRembourse), greaterThan(decidees));
      },
    );

    testWidgets('l’onglet Paiements, ou mene l’avis, montre ce qui attend un '
        'geste', (WidgetTester tester) async {
      final ServeurDirection serveur = ServeurDirection();
      await monter(
        tester,
        serveur,
        page: const PaiementsBloc(),
        fenetre: const Size(390, 6000),
      );
      expect(find.text(d.aTraiter), findsOneWidget);
      expect(
        find.byKey(
          PaiementsBloc.cleDemande(
            serveur.demandes[annulation]['id'] as String,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          PaiementsBloc.cleDemande(serveur.demandes[refusee]['id'] as String),
        ),
        findsNothing,
      );
      // Un remboursement n'est pas un paiement recu a valider.
      expect(find.text(p.enAttente), findsNothing);
    });

    testWidgets('la lecture ratee se dit et se relance ; rien a traiter : '
        'aucune section', (WidgetTester tester) async {
      final ServeurDirection serveur = ServeurDirection(
        demandes: <Map<String, dynamic>>[demandeDirection(refusee)],
      )..echecListe = refusBase('XX000');
      await monter(
        tester,
        serveur,
        page: const PaiementsBloc(),
        fenetre: const Size(390, 6000),
      );
      expect(find.text(d.listeIllisible), findsOneWidget);
      serveur.echecListe = null;
      await toucher(tester, find.text(p.reessayer));
      expect(find.text(d.listeIllisible), findsNothing);
      expect(find.text(d.aTraiter), findsNothing);
    });

    testWidgets('la base d’avant : rien ne change, aucune erreur', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = ServeurDirection()..baseDAvant = true;
      await monter(tester, serveur);
      expect(find.byKey(AValiderBloc.cleVide), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await monter(
        tester,
        serveur,
        page: const PaiementsBloc(),
        fenetre: const Size(390, 6000),
      );
      expect(find.text(d.aTraiter), findsNothing);
      expect(find.text(d.listeIllisible), findsNothing);
    });
  });

  group('avant de decider, la feuille dit', () {
    for (final (
          String nom,
          Map<String, dynamic> Function() demande,
          List<String> Function() dit,
        )
        in <(String, Map<String, dynamic> Function(), List<String> Function())>[
          (
            'annulation',
            () => demandeOuverte(
              'retractation',
              'sort',
              plancher: 4654,
              dansDelai: true,
              refusPossible: false,
              seances: 2,
            ),
            () => <String>[
              d.raisons.retractation,
              d.calcul.suivi,
              d.dansDelai,
              d.classe.sort,
              '${d.seances}\n2',
              '${d.minimum}\n46,54 \$',
            ],
          ),
          (
            'aucun cours',
            () => demandeOuverte(
              'pas_commence',
              'sort',
              conseille: 5500,
              plancher: 5500,
              enClasse: false,
            ),
            () => <String>[
              d.raisons.pasCommence,
              d.calcul.pasCommence,
              d.classe.sortSansClasse,
              '${d.somme.champ}\n55 \$',
            ],
          ),
          (
            'paye deux fois',
            () => demandeOuverte('double', 'reste', conseille: 5500),
            () => <String>[
              d.raisons.enDouble,
              d.calcul.enDouble,
              t.remboursement.demande.classe.reste,
            ],
          ),
          (
            'mauvaise somme',
            () => demandeOuverte('mauvaise_somme', 'reste', conseille: 1500),
            () => <String>[
              d.raisons.mauvaiseSomme,
              d.calcul.mauvaiseSomme,
              '${d.conseille}\n15 \$',
            ],
          ),
          (
            'arret',
            () => demandeOuverte(
              'arret',
              'fin_du_mois',
              conseille: 5500,
              finLe: '2026-12-31',
            ),
            () => <String>[
              d.raisons.arret,
              d.calcul.inutilise,
              d.classe.fin(date: '31 décembre 2026'),
            ],
          ),
          (
            'autre, sans somme prevue',
            () => demandeDirection(autreSansSomme),
            () => <String>[
              d.raisons.autre,
              d.message,
              'Encore',
              d.calcul.libre,
              '${d.reste}\n25 \$',
              d.choix.question,
            ],
          ),
          (
            'l’academie arrete',
            () => demandeOuverte(
              'academie_arrete',
              'choisir',
              conseille: 0,
              dansDelai: true,
              aSaisir: true,
              issues: issues(0),
            ),
            () => <String>[
              d.raisons.academieArrete,
              d.calcul.aSaisir,
              d.somme.champ,
              d.somme.auPlus(max: '55 \$'),
              d.choix.question,
            ],
          ),
          (
            'credit de parrainage',
            () => demandeCas('credit'),
            () => <String>[d.calcul.libre, d.credit(montant: '20 \$')],
          ),
          (
            'depart',
            () => demandeDirection(
              annulation,
              champs: <String, dynamic>{'raison': 'depart'},
              remboursement: <String, dynamic>{
                'origine': 'depart',
                'classe': 'inchangee',
                'plancher': somme(0),
                'dansDelai': false,
              },
            ),
            () => <String>[
              d.raisons.depart,
              d.origine.depart(date: '24 décembre 2026'),
              d.classe.parti,
            ],
          ),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await ouvrir(tester, demande());
        final String lu = _feuille(tester);
        for (final String phrase in dit()) {
          expect(lu, contains(simple(phrase)));
        }
        // Rien n'est annonce comme fait.
        expect(_etape, findsNothing);
      });
    }
  });

  testWidgets('une annulation : la somme ne se choisit pas, rien a refuser ; '
      'accepter fait partir l’argent, puis la feuille dit l’etape du serveur', (
    WidgetTester tester,
  ) async {
    final ServeurDirection serveur = await ouvrir(
      tester,
      demandeDirection(annulation),
    );
    expect(_somme, findsNothing);
    expect(_refuser, findsNothing);
    expect(_feuille(tester), contains(simple(d.refus.interdit)));
    expect(libelleDuPied(tester), 'Rembourser 55 \$');

    await toucher(tester, _agir);
    // La seconde confirmation redit la somme et ce qui suit.
    expect(find.textContaining(d.consequence.sort), findsOneWidget);
    expect(find.textContaining(p.rembSansRetour), findsOneWidget);
    expect(serveur.decisions, isEmpty);
    await toucher(tester, find.text(p.rembOui));

    final Map<String, dynamic> recue = serveur.decisions.single;
    expect(recue..remove('p_cle'), <String, dynamic>{
      'p_demande': serveur.demandes.single['id'],
      'p_decision': 'accepter',
      'p_montant': 5500,
      'p_reste_en_classe': null,
      'p_motif': null,
      'p_reference': null,
    });
    expect(serveur.envois, <String>['envoi-1']);
    expect(luSous(tester, _etape), contains(d.etapes.envoyee));
    expect(_feuille(tester), isNot(contains(d.etapes.remboursee)));
    expect(_feuille(tester), contains('Cours arrêtés le'));
    expect(_agir, findsNothing);
    expect(find.text(v.fermer), findsOneWidget);

    await toucher(tester, find.text(v.fermer));
    // La liste a suivi : la demande n'attend plus.
    expect(find.byKey(AValiderBloc.cleVide), findsOneWidget);
    expect(
      luSous(
        tester,
        find.byKey(
          AValiderBloc.cleDemande(serveur.demandes.single['id'] as String),
        ),
      ),
      contains(d.pastilles.envoye),
    );
  });

  testWidgets('une sortie de classe fait relire les effectifs partout', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, demandeDirection(annulation));
    final ProviderContainer portee = ProviderScope.containerOf(
      tester.element(find.byType(AValiderBloc)),
    );
    final int avant = portee.read(personnesModifieesProvider);
    await accepter(tester);
    expect(portee.read(personnesModifieesProvider), greaterThan(avant));
  });

  testWidgets('un paiement rendu sans toucher a la classe ne fait pas relire '
      'les effectifs', (WidgetTester tester) async {
    await ouvrir(tester, demandeOuverte('double', 'reste', conseille: 5500));
    final ProviderContainer portee = ProviderScope.containerOf(
      tester.element(find.byType(AValiderBloc)),
    );
    final int avant = portee.read(personnesModifieesProvider);
    await accepter(tester);
    expect(luSous(tester, _etape), contains(d.etapes.envoyee));
    expect(portee.read(personnesModifieesProvider), avant);
  });

  group('les deux issues, avec la somme de chacune', () {
    testWidgets('rien n’est choisi d’avance ; paye autrement : la reference, '
        'puis le remboursement est note, rien n’est envoye', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreALaMain),
      );
      expect(
        tester
            .widget<ChoiceCardGroup>(find.byType(ChoiceCardGroup))
            .valeurInitiale,
        isNull,
      );
      expect(luSous(tester, _quitte), contains('Vous rendez 105,77 \$.'));
      final String garde = luSous(tester, _garde);
      expect(garde, contains('Vous rendez 105,77 \$.'));
      expect(garde, contains(simple(d.choix.offert(montant: '50,77 \$'))));
      expect(garde, contains(simple(d.choix.aVenir(montant: '55 \$'))));
      expect(libelleDuPied(tester), 'Noter le remboursement de 105,77 \$');

      // Sans choix ni reference, rien ne part.
      await toucher(tester, _agir);
      expect(
        find.byKey(ClesFormulaireRemboursement.erreurClasse),
        findsOneWidget,
      );
      expect(find.text(d.manque.reference), findsOneWidget);
      expect(serveur.decisions, isEmpty);

      await toucher(tester, _garde);
      await tester.enterText(_reference, ' VIR-9 ');
      await toucher(tester, _agir);
      expect(find.textContaining(d.consequence.garde), findsOneWidget);
      expect(find.textContaining(d.consequence.main), findsOneWidget);
      await toucher(tester, find.text(d.boutons.noterOui));

      final Map<String, dynamic> recue = serveur.decisions.single;
      expect(recue['p_reste_en_classe'], isTrue);
      expect(recue['p_reference'], 'VIR-9');
      expect(recue['p_montant'], 10577);
      expect(serveur.envois, isEmpty);
      expect(
        luSous(tester, _etape),
        contains(simple(d.etapes.rembourseeMain(reference: 'VIR-9'))),
      );
      // La part offerte est celle que le serveur a arretee.
      expect(_feuille(tester), contains('${d.offert}\n50,77 \$'));
      expect(_feuille(tester), contains(d.consequence.garde));
    });

    testWidgets('une autre somme : les chiffres du serveur se retirent, une '
        'phrase dit la regle', (WidgetTester tester) async {
      await ouvrir(tester, demandeDirection(autreALaMain));
      await tester.enterText(_somme, '107');
      await tester.pumpAndSettle();
      final String garde = luSous(tester, _garde);
      expect(garde, contains('Vous rendez 107 \$.'));
      expect(garde, isNot(contains('50,77')));
      expect(garde, isNot(contains('55 \$')));
      expect(garde, contains(simple(d.choix.aVenirDAbord)));
      expect(luSous(tester, _quitte), contains('Vous rendez 107 \$.'));
      expect(libelleDuPied(tester), 'Noter le remboursement de 107 \$');

      // La somme conseillee revient : ses chiffres aussi.
      await tester.enterText(_somme, '105,77');
      await tester.pumpAndSettle();
      expect(luSous(tester, _garde), contains('50,77 \$'));

      // Une somme illisible n'annonce rien.
      await tester.enterText(_somme, 'cent');
      await tester.pumpAndSettle();
      expect(luSous(tester, _garde), isNot(contains('Vous rendez')));
      expect(luSous(tester, _garde), isNot(contains('\$')));
      expect(libelleDuPied(tester), p.rembourser);
    });

    testWidgets('sans mois a venir, la phrase dit que l’academie prend tout a '
        'sa charge', (WidgetTester tester) async {
      await ouvrir(
        tester,
        demandeOuverte(
          'academie_arrete',
          'choisir',
          issues: issues(4654, geste: 4654),
        ),
      );
      await tester.enterText(_somme, '20');
      await tester.pumpAndSettle();
      expect(luSous(tester, _garde), contains(simple(d.choix.offertSomme)));
      expect(luSous(tester, _garde), isNot(contains('46,54')));
    });

    testWidgets('sans classe : reste-t-il inscrit ?', (
      WidgetTester tester,
    ) async {
      await ouvrir(
        tester,
        demandeOuverte(
          'autre',
          'choisir',
          enClasse: false,
          issues: issues(4654),
        ),
      );
      expect(find.text(d.choix.questionSansClasse), findsOneWidget);
      expect(luSous(tester, _quitte), contains(d.choix.quitteSansClasse));
      expect(luSous(tester, _garde), contains(d.choix.gardeSansClasse));
      expect(_feuille(tester), isNot(contains('sa classe')));
    });
  });

  group('la somme et ses bornes', () {
    testWidgets('trop haute, trop basse, illisible : dit sous le champ, rien '
        'ne part', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeOuverte('retractation', 'sort', plancher: 4654),
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: _somme, matching: find.byType(EditableText)),
            )
            .controller
            .text,
        '46,54',
      );
      for (final (String ecrite, String erreur) in <(String, String)>[
        ('60', d.manque.tropHaut(montant: '55 \$')),
        ('40', d.manque.tropBas(montant: '46,54 \$')),
        ('', d.manque.somme),
        ('0', p.erreurMontant),
        ('douze', p.erreurMontant),
      ]) {
        await tester.enterText(_somme, ecrite);
        await toucher(tester, _agir);
        expect(_feuille(tester), contains(simple(erreur)));
      }
      expect(serveur.decisions, isEmpty);
    });

    testWidgets('plus que la somme conseillee : pourquoi, et le motif part', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeOuverte('retractation', 'sort', plancher: 4654),
      );
      expect(_motif, findsNothing);
      await tester.enterText(_somme, '50');
      await tester.pumpAndSettle();
      expect(find.text(d.motif.champ), findsOneWidget);
      expect(find.text(d.motif.prive), findsOneWidget);
      await toucher(tester, _agir);
      expect(find.text(d.manque.motif), findsOneWidget);
      await tester.enterText(_motif, 'Deux seances annulees.');
      await accepter(tester);
      expect(serveur.decisions.single['p_montant'], 5000);
      expect(serveur.decisions.single['p_motif'], 'Deux seances annulees.');
      expect(_feuille(tester), contains('Deux seances annulees.'));
    });

    testWidgets('aucune somme prevue : le champ est vide et le motif demande '
        'd’emblee', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreSansSomme),
      );
      expect(find.text(d.motif.champLibre), findsOneWidget);
      expect(_feuille(tester), isNot(contains(d.conseille)));
      expect(libelleDuPied(tester), p.rembourser);
      await tester.enterText(_somme, '12,50');
      await toucher(tester, _quitte);
      await toucher(tester, _agir);
      expect(find.text(d.manque.mot), findsOneWidget);
      await tester.enterText(_motif, 'Un geste.');
      await accepter(tester);
      expect(serveur.decisions.single['p_montant'], 1250);
      expect(serveur.decisions.single['p_reste_en_classe'], isFalse);
      expect(serveur.decisions.single['p_motif'], 'Un geste.');
    });

    testWidgets('l’academie arrete : aucune somme ne s’affiche, la direction '
        'ecrit la sienne, sans avoir a s’en expliquer', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeOuverte(
          'academie_arrete',
          'choisir',
          conseille: 0,
          aSaisir: true,
          issues: issues(0),
        ),
      );
      final String lu = _feuille(tester);
      expect(lu, isNot(contains(simple(d.conseille))));
      expect(lu, isNot(contains(simple(d.calcul.libre))));
      expect(lu, isNot(contains('\n0 \$')));
      expect(_motif, findsNothing);
      expect(libelleDuPied(tester), p.rembourser);
      // La somme se lit et s'ecrit avant le choix de la classe.
      expect(
        tester.getTopLeft(_somme).dy,
        lessThan(tester.getTopLeft(_quitte).dy),
      );
      await toucher(tester, _agir);
      expect(_feuille(tester), contains(simple(d.manque.somme)));
      expect(_feuille(tester), contains(simple(d.manque.classe)));
      expect(serveur.decisions, isEmpty);

      await tester.enterText(_somme, '30');
      await toucher(tester, _garde);
      expect(_motif, findsNothing);
      await accepter(tester);
      expect(serveur.decisions.single['p_montant'], 3000);
      expect(serveur.decisions.single['p_reste_en_classe'], isTrue);
      expect(serveur.decisions.single['p_motif'], isNull);
    });

    testWidgets('un motif trop long se dit avant de partir', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreSansSomme),
      );
      await tester.enterText(_somme, '10');
      await toucher(tester, _quitte);
      await tester.enterText(_motif, 'a' * 501);
      await toucher(tester, _agir);
      expect(_feuille(tester), contains(simple(d.manque.tropLong(n: 500))));
      expect(serveur.decisions, isEmpty);
    });
  });

  group('refuser', () {
    testWidgets('en deux temps, avec la reponse que la famille lira', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreSansSomme),
      );
      await toucher(tester, _refuser);
      expect(find.text(d.refus.lu), findsOneWidget);
      expect(_somme, findsNothing);
      await toucher(tester, _agir);
      expect(find.text(d.manque.motifRefus), findsOneWidget);
      expect(serveur.decisions, isEmpty);

      // Revenir en arriere rend la decision.
      await toucher(tester, find.text(v.annuler));
      expect(_somme, findsOneWidget);

      await toucher(tester, _refuser);
      await tester.enterText(_motifRefus, 'Le mois est commencé.');
      expect(libelleDuPied(tester), v.confirmerRefus);
      await toucher(tester, _agir);
      final Map<String, dynamic> recue = serveur.decisions.single;
      expect(recue['p_decision'], 'refuser');
      expect(recue['p_motif'], 'Le mois est commencé.');
      expect(recue['p_montant'], isNull);
      expect(luSous(tester, _etape), contains(d.etapes.refusee));
      expect(luSous(tester, _etape), contains('Le mois est commencé.'));
      expect(serveur.envois, isEmpty);
      expect(_agir, findsNothing);
    });

    testWidgets('un depart : la famille ne lit pas ce motif', (
      WidgetTester tester,
    ) async {
      await ouvrir(
        tester,
        demandeDirection(
          annulation,
          champs: <String, dynamic>{
            'raison': 'depart',
            'actions': <String>['accepter', 'refuser'],
          },
          remboursement: <String, dynamic>{
            'origine': 'depart',
            'classe': 'inchangee',
            'refusPossible': true,
            'plancher': somme(0),
          },
        ),
      );
      await toucher(tester, _refuser);
      expect(find.text(d.motif.prive), findsOneWidget);
      expect(find.text(d.refus.lu), findsNothing);
    });

    testWidgets('plus rien a rendre : seul le refus ferme la demande', (
      WidgetTester tester,
    ) async {
      await ouvrir(
        tester,
        demandeOuverte('autre', 'choisir', conseille: 0, reste: 0),
      );
      expect(find.text(d.refus.rienARendre), findsOneWidget);
      expect(find.text(t.remboursement.demande.causes.contestee), findsNothing);
      expect(_somme, findsNothing);
      expect(_agir, findsNothing);
      expect(_refuser, findsOneWidget);
    });
  });

  group('un paiement conteste aupres de la banque', () {
    Map<String, dynamic> demande() => demandeDirection(
      autreSansSomme,
      remboursement: <String, dynamic>{
        'dejaRendu': somme(5500),
        'reste': somme(0),
      },
    );

    testWidgets('la banque retient l’argent : dit, jamais « deja rendu »', (
      WidgetTester tester,
    ) async {
      final Completer<void> lecture = Completer<void>();
      final ServeurDirection serveur =
          ServeurDirection(demandes: <Map<String, dynamic>>[demande()])
            ..prevision = previsionDirection('direction_contestee')
            ..attenteLecture = lecture;
      await monter(tester, serveur);
      await tester.tap(
        find.byKey(AValiderBloc.cleDemande(demande()['id'] as String)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      // Tant que le paiement se relit, rien de faux ne s'affiche.
      for (final String faux in <String>[
        t.remboursement.dejaRendu,
        d.refus.rienARendre,
      ]) {
        expect(_feuille(tester), isNot(contains(simple(faux))));
      }
      lecture.complete();
      await tester.pumpAndSettle();
      expect(
        find.text(t.remboursement.demande.causes.contestee),
        findsOneWidget,
      );
      expect(find.text(d.refus.rienARendre), findsNothing);
      expect(
        _feuille(tester),
        isNot(contains(simple(t.remboursement.dejaRendu))),
      );
      expect(_agir, findsNothing);
      expect(serveur.recus('remboursement_prevoir'), hasLength(1));
    });

    testWidgets('le paiement ne se relit pas : ce que dit la demande', (
      WidgetTester tester,
    ) async {
      await ouvrir(
        tester,
        demande(),
        avant: (ServeurDirection s) => s.echecPrevision = Exception('coupe'),
      );
      expect(find.text(d.refus.rienARendre), findsOneWidget);
      expect(
        _feuille(tester),
        contains(simple('${t.remboursement.dejaRendu}\n55 \$')),
      );
    });
  });

  testWidgets('la personne qui a demande lit sa demande, sans bouton pour '
      'decider', (WidgetTester tester) async {
    await ouvrir(
      tester,
      demandeDirection(
        annulation,
        champs: <String, dynamic>{
          'actions': <String>[],
          'blocages': <String, dynamic>{'accepter': 'auto_paiement'},
        },
      ),
    );
    expect(find.text(v.votreDemandePhrase), findsOneWidget);
    expect(_feuille(tester), isNot(contains(simple(d.refus.interdit))));
    expect(_agir, findsNothing);
    expect(_refuser, findsNothing);
    expect(_somme, findsNothing);
  });

  testWidgets('une raison inconnue de cette version se lit, sans decision', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, demandeOuverte('raison_a_venir', 'sort'));
    expect(find.text(d.raisonInconnue), findsOneWidget);
    expect(_agir, findsNothing);
    expect(_refuser, findsNothing);
  });

  group('un seul geste', () {
    testWidgets('l’attente se voit ; un double appui ne decide qu’une fois', (
      WidgetTester tester,
    ) async {
      final Completer<void> attente = Completer<void>();
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(annulation),
        avant: (ServeurDirection s) => s.attente = attente,
      );
      await toucher(tester, _agir);
      await tester.tap(find.text(p.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<ActionPrincipale>(_agir).enCours, isTrue);
      expect(_etape, findsNothing);
      await tester.tap(_agir, warnIfMissed: false);
      await tester.pump();
      expect(find.text(p.rembOui), findsNothing);
      attente.complete();
      await tester.pumpAndSettle();
      expect(serveur.decisions, hasLength(1));
      expect(serveur.envois, hasLength(1));
    });

    testWidgets('sans reponse : « Verifier » rejoue la meme cle et les memes '
        'choix', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreALaMain),
        avant: (ServeurDirection s) =>
            s.echecDecision = TimeoutException('sans reponse'),
      );
      await toucher(tester, _quitte);
      await tester.enterText(_reference, 'VIR-9');
      await accepter(tester, aLaMain: true);
      expect(phraseDuPied(tester), simple(d.manque.inconnu));
      expect(libelleDuPied(tester), t.remboursement.demande.boutons.verifier);
      expect(_etape, findsNothing);
      // Rien ne change tant que l'issue est inconnue.
      await tester.tap(_garde, warnIfMissed: false);
      await tester.pumpAndSettle();

      serveur.echecDecision = null;
      await toucher(tester, _agir);
      expect(serveur.decisions, hasLength(2));
      expect(serveur.decisions.last, serveur.decisions.first);
      expect(luSous(tester, _etape), contains(d.etapes.remboursee));
    });

    testWidgets('sans reponse, puis sans reseau : « Verifier » reste sous la '
        'phrase qui le nomme', (WidgetTester tester) async {
      final StreamController<bool> reseau = StreamController<bool>()
        ..add(false);
      addTearDown(reseau.close);
      await ouvrir(
        tester,
        demandeDirection(annulation),
        reseau: reseau.stream,
        avant: (ServeurDirection s) =>
            s.echecDecision = TimeoutException('sans reponse'),
      );
      await accepter(tester);
      reseau.add(true);
      await tester.pumpAndSettle();
      expect(phraseDuPied(tester), simple(d.manque.inconnu));
      expect(libelleDuPied(tester), t.remboursement.demande.boutons.verifier);
    });

    testWidgets('la feuille fermee pendant l’attente : l’avis dit l’etape', (
      WidgetTester tester,
    ) async {
      final Completer<void> attente = Completer<void>();
      await ouvrir(
        tester,
        demandeDirection(annulation),
        avant: (ServeurDirection s) => s.attente = attente,
      );
      await toucher(tester, _agir);
      await tester.tap(find.text(p.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      Navigator.of(tester.element(_agir)).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      attente.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final String? avis = ProviderScope.containerOf(
        tester.element(find.byType(AValiderBloc)),
      ).read(avisEphemereProvider);
      expect(avis, contains(d.etapes.envoyee));
      await tester.pumpAndSettle();
    });
  });

  group('l’envoi', () {
    testWidgets('refuse par la banque : la feuille le dit ; relancer garde la '
        'somme, avec une cle et un envoi neufs', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(annulation),
        avant: (ServeurDirection s) =>
            s.suites = <EnvoiServeur>[EnvoiServeur.refuse, EnvoiServeur.envoye],
      );
      await accepter(tester);
      expect(luSous(tester, _etape), contains(d.etapes.echec));
      expect(_feuille(tester), isNot(contains(d.etapes.remboursee)));
      expect(libelleDuPied(tester), d.boutons.relancer);

      await toucher(tester, _agir);
      final Map<String, dynamic> relance = serveur.decisions.last;
      expect(serveur.decisions, hasLength(2));
      expect(relance['p_cle'], isNot(serveur.decisions.first['p_cle']));
      expect(relance..remove('p_cle'), <String, dynamic>{
        'p_demande': serveur.demandes.single['id'],
        'p_decision': 'accepter',
        'p_montant': null,
        'p_reste_en_classe': null,
        'p_motif': null,
        'p_reference': null,
      });
      expect(serveur.envois, <String>['envoi-1', 'envoi-2']);
      expect(luSous(tester, _etape), contains(d.etapes.envoyee));
    });

    testWidgets('sans reponse sure : la demande reste a envoyer, la meme, '
        'jamais « rembourse »', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(annulation),
        avant: (ServeurDirection s) => s.suites = <EnvoiServeur>[
          EnvoiServeur.incertain,
          EnvoiServeur.coupure,
          EnvoiServeur.rembourse,
        ],
      );
      await accepter(tester);
      // Le prestataire n'a pas repondu : la demande le dit, le pied ne le redit
      // pas.
      expect(luSous(tester, _etape), contains(simple(d.etapes.incertain)));
      expect(
        luSous(tester, _etape),
        contains(simple(d.etapes.incertainPhrase)),
      );
      expect(libelleDuPied(tester), simple(d.boutons.verifierEnvoi));
      expect(_phrase, findsNothing);
      await toucher(tester, _agir);
      expect(luSous(tester, _etape), contains(simple(d.etapes.incertain)));
      expect(phraseDuPied(tester), simple(d.manque.verification));
      await toucher(tester, _agir);
      expect(serveur.decisions, hasLength(1));
      expect(serveur.envois, <String>['envoi-1', 'envoi-1', 'envoi-1']);
      expect(luSous(tester, _etape), contains(d.etapes.remboursee));
      expect(_agir, findsNothing);
    });

    for (final (String nom, EnvoiServeur premier, String Function() phrase)
        in <(String, EnvoiServeur, String Function())>[
          ('parti sans etre note', EnvoiServeur.pasNote, () => p.rembErreur),
          (
            'aucune reponse du serveur',
            EnvoiServeur.coupure,
            () => p.rembErreur,
          ),
          (
            'la fonction n’a rien pu faire',
            EnvoiServeur.indisponible,
            () => d.manque.pasParti,
          ),
        ]) {
      testWidgets('$nom : la demande reste a envoyer, jamais « refuse »', (
        WidgetTester tester,
      ) async {
        final ServeurDirection serveur = await ouvrir(
          tester,
          demandeDirection(annulation),
          avant: (ServeurDirection s) =>
              s.suites = <EnvoiServeur>[premier, EnvoiServeur.envoye],
        );
        await accepter(tester);
        expect(luSous(tester, _etape), contains(simple(d.etapes.acceptee)));
        expect(_feuille(tester), isNot(contains(simple(d.etapes.echec))));
        expect(phraseDuPied(tester), simple(phrase()));
        expect(libelleDuPied(tester), simple(d.boutons.envoyer));
        await toucher(tester, _agir);
        expect(serveur.decisions, hasLength(1));
        expect(serveur.envois, <String>['envoi-1', 'envoi-1']);
        expect(luSous(tester, _etape), contains(d.etapes.envoyee));
        expect(_phrase, findsNothing);
      });
    }

    testWidgets(
      'un envoi a verifier, relu dans la liste : la pastille, puis le '
      'meme envoi, sans nouvelle decision',
      (WidgetTester tester) async {
        final Map<String, dynamic> demande = demandeCas('incertain');
        final ServeurDirection serveur = await ouvrir(tester, demande);
        expect(
          luSous(
            tester,
            find.byKey(AValiderBloc.cleDemande(demande['id'] as String)),
          ),
          contains(simple(d.pastilles.aVerifier)),
        );
        expect(luSous(tester, _etape), contains(simple(d.etapes.incertain)));
        expect(_refuser, findsNothing);
        expect(libelleDuPied(tester), simple(d.boutons.verifierEnvoi));
        await toucher(tester, _agir);
        expect(serveur.decisions, isEmpty);
        expect(serveur.envois, <Object?>[
          objet(demande['remboursement'])['remboursementId'],
        ]);
        expect(luSous(tester, _etape), contains(d.etapes.envoyee));
      },
    );

    testWidgets('un envoi a verifier, et la fonction indisponible : jamais dit '
        'comme pas parti', (WidgetTester tester) async {
      await ouvrir(
        tester,
        demandeCas('incertain'),
        avant: (ServeurDirection s) =>
            s.suites = <EnvoiServeur>[EnvoiServeur.indisponible],
      );
      await toucher(tester, _agir);
      expect(phraseDuPied(tester), simple(d.manque.verification));
      expect(luSous(tester, _etape), contains(simple(d.etapes.incertain)));
      expect(libelleDuPied(tester), simple(d.boutons.verifierEnvoi));
    });

    testWidgets('un arret trop loin : le depart qui reste a enregistrer se dit '
        'dans la liste et dans la feuille', (WidgetTester tester) async {
      final Map<String, dynamic> demande = demandeCas('depart_loin');
      await ouvrir(tester, demande);
      expect(
        luSous(
          tester,
          find.byKey(AValiderBloc.cleDemande(demande['id'] as String)),
        ),
        contains(simple(d.depart.aEnregistrer)),
      );
      final String lu = _feuille(tester);
      expect(lu, contains('30 juin 2027'));
      expect(lu, contains(simple(d.depart.phrase)));
    });

    testWidgets('accepte depuis l’application d’avant, sans raison : il se lit '
        'et s’envoie d’ici', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(
          arretAEnvoyer,
          champs: <String, dynamic>{
            'raison': 'non_precisee',
            'demandeur': 'Direction ES',
          },
          remboursement: <String, dynamic>{
            'origine': 'direction',
            'classe': 'inchangee',
            'finLe': null,
          },
        ),
      );
      expect(_feuille(tester), contains(d.raisons.nonPrecisee));
      expect(luSous(tester, _etape), contains(simple(d.etapes.acceptee)));
      await toucher(tester, _agir);
      expect(serveur.decisions, isEmpty);
      expect(serveur.envois, hasLength(1));
      expect(luSous(tester, _etape), contains(d.etapes.envoyee));
    });

    testWidgets('refuse par la banque et deja rendu autrement : rien a '
        'relancer', (WidgetTester tester) async {
      await ouvrir(
        tester,
        demandeDirection(
          echecBanque,
          remboursement: <String, dynamic>{'reste': somme(0)},
        ),
      );
      expect(luSous(tester, _etape), contains(d.etapes.echecSansReste));
      expect(_agir, findsNothing);
    });

    testWidgets('la demande ne se relit pas apres l’envoi : l’etape connue, '
        'sans promettre', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(annulation),
      );
      final Completer<void> envoi = Completer<void>();
      serveur.attenteEnvoi = envoi;
      await toucher(tester, _agir);
      await tester.tap(find.text(p.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      serveur.echecListe = refusBase('XX000');
      envoi.complete();
      await tester.pumpAndSettle();
      expect(luSous(tester, _etape), contains(d.etapes.envoyee));
      expect(_agir, findsNothing);
    });
  });

  group('chaque refus du serveur a sa phrase, rien n’est envoye', () {
    for (final (String code, Object? detail, String Function() phrase)
        in <(String, Object?, String Function())>[
          ('RB001', null, () => d.manque.raison),
          ('RB002', 'delai_passe', () => d.manque.raisonNonApplicable),
          ('RB004', null, () => d.manque.enCours),
          ('RB006', '5000', () => d.manque.tropBas(montant: '50 \$')),
          ('RB007', '2000', () => d.manque.tropHaut(montant: '20 \$')),
          ('RB007', '0', () => d.manque.plusRien),
          ('RB010', null, () => d.manque.demandeEnAttente),
          ('RB011', 'placement_impossible', () => d.manque.sortie),
          ('RB012', null, () => d.manque.classeContraire),
          ('RB013', 'une-demande', () => d.manque.dejaAccorde),
          ('RB014', '5500', () => d.manque.somme),
          ('RV001', null, () => v.refusDemandeur),
          ('22023', null, () => d.manque.tropLong(n: 500)),
          ('P0002', null, () => d.manque.fermee),
          ('42501', null, () => d.manque.acces),
          ('XX000', null, () => d.manque.panne),
          ('PGRST202', null, () => d.manque.indisponible),
        ]) {
      testWidgets('$code ${detail ?? ''}', (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(
          tester,
          demandeOuverte('retractation', 'sort', plancher: 4654),
          avant: (ServeurDirection s) =>
              s.echecDecision = refusBase(code, detail),
        );
        await accepter(tester);
        final String lu = simple(
          <String>[
            _feuille(tester),
            if (_phrase.evaluate().isNotEmpty)
              tester.widget<Text>(_phrase).data!,
          ].join('\n'),
        );
        expect(lu, contains(simple(phrase())));
        expect(lu.toLowerCase(), isNot(contains('connexion')));
        expect(serveur.envois, isEmpty);
        expect(_etape, findsNothing);
      });
    }

    testWidgets('RB003, RB008, RB009, RV002 : sous leur champ', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreALaMain),
      );
      await toucher(tester, _quitte);
      await tester.enterText(_somme, '108');
      await tester.pumpAndSettle();
      await tester.enterText(_motif, 'Un geste.');
      await tester.enterText(_reference, 'VIR-9');
      for (final (String code, String phrase) in <(String, String)>[
        ('RB008', d.manque.classe),
        ('RB009', d.manque.reference),
        ('RV002', d.manque.motif),
        ('RB003', d.manque.motif),
      ]) {
        serveur.echecDecision = refusBase(code);
        await accepter(tester, aLaMain: true);
        expect(_feuille(tester), contains(phrase), reason: code);
      }
    });

    // Un cours donne pendant que la feuille est ouverte : la somme que
    // personne n'a ecrite suit le serveur, et rien ne part sans relecture.
    for (final String code in <String>['RV002', 'RB006', 'RB007']) {
      testWidgets(
        '$code : la somme conseillee a change, elle se relit avant de '
        'partir',
        (WidgetTester tester) async {
          final ServeurDirection serveur = await ouvrir(
            tester,
            demandeOuverte('retractation', 'sort', plancher: 4654),
            avant: (ServeurDirection s) =>
                s.echecDecision = refusBase(code, '4231'),
          );
          serveur.demandes = <Map<String, dynamic>>[
            demandeOuverte(
              'retractation',
              'sort',
              conseille: 4231,
              plancher: 4231,
            ),
          ];
          await accepter(tester);
          expect(phraseDuPied(tester), simple(d.manque.sommeChangee));
          expect(libelleDuPied(tester), 'Rembourser 42,31 \$');
          expect(_motif, findsNothing);
          expect(serveur.envois, isEmpty);

          serveur.echecDecision = null;
          await accepter(tester);
          expect(serveur.decisions.last['p_montant'], 4231);
          // Rien n'avait ete enregistre : la cle reste la meme.
          expect(
            serveur.decisions.last['p_cle'],
            serveur.decisions.first['p_cle'],
          );
        },
      );
    }

    testWidgets(
      'RV002 sur une somme ecrite a la main : elle reste, et le motif '
      'se demande',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(
          tester,
          demandeOuverte('retractation', 'sort', plancher: 4000),
          avant: (ServeurDirection s) => s.echecDecision = refusBase('RV002'),
        );
        serveur.demandes = <Map<String, dynamic>>[
          demandeOuverte(
            'retractation',
            'sort',
            conseille: 4000,
            plancher: 4000,
          ),
        ];
        await tester.enterText(_somme, '45');
        await accepter(tester);
        expect(libelleDuPied(tester), 'Rembourser 45 \$');
        expect(find.text(d.manque.motif), findsOneWidget);
      },
    );

    testWidgets('RB005 : le refus est interdit, la decision revient', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(autreSansSomme),
        avant: (ServeurDirection s) => s.echecDecision = refusBase('RB005'),
      );
      await toucher(tester, _refuser);
      await tester.enterText(_motifRefus, 'Non.');
      await toucher(tester, _agir);
      expect(phraseDuPied(tester), simple(d.refus.interdit));
      expect(_motifRefus, findsNothing);
      expect(_somme, findsOneWidget);
      expect(serveur.envois, isEmpty);
    });

    for (final bool relue in <bool>[true, false]) {
      testWidgets('RB013, demande ${relue ? 'relue' : 'illisible'} : plus rien '
          'ne part de cette feuille', (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(
          tester,
          demandeDirection(autreSansSomme),
          avant: (ServeurDirection s) => s.echecDecision = refusBase('RB013'),
        );
        await tester.enterText(_somme, '10');
        await toucher(tester, _garde);
        await tester.enterText(_motif, 'Un geste.');
        if (!relue) serveur.echecListe = Exception('coupe');
        final int lectures = serveur.recus('finance_validations_lister').length;
        await accepter(tester);
        expect(
          serveur.recus('finance_validations_lister').length,
          greaterThan(lectures),
        );
        expect(phraseDuPied(tester), simple(d.manque.dejaAccorde));
        expect(_agir, findsNothing);
        expect(_refuser, findsNothing);
        expect(serveur.envois, isEmpty);
      });
    }

    testWidgets('RV003 : quelqu’un a deja decide, la feuille montre ou c’en '
        'est', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(annulation),
        avant: (ServeurDirection s) => s.echecDecision = refusBase('RV003'),
      );
      serveur.demandes = <Map<String, dynamic>>[
        demandeDirection(
          annulation,
          champs: <String, dynamic>{
            'etat': 'validee',
            'actions': <String>[],
            'decideur': 'Direction ES',
            'dateDecision': '2026-12-24T12:00:00+00:00',
          },
          remboursement: <String, dynamic>{'etape': 'envoyee'},
        ),
      ];
      await accepter(tester);
      expect(phraseDuPied(tester), simple(d.manque.dejaDecidee));
      expect(luSous(tester, _etape), contains(d.etapes.envoyee));
      expect(_agir, findsNothing);
    });

    testWidgets('la demande a disparu : plus rien a decider', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        demandeDirection(annulation),
        avant: (ServeurDirection s) => s.echecDecision = refusBase('RV003'),
      );
      serveur.demandes = <Map<String, dynamic>>[];
      await accepter(tester);
      expect(phraseDuPied(tester), simple(d.manque.fermee));
      expect(_agir, findsNothing);
    });
  });

  testWidgets('hors ligne : la demande se lit, aucun bouton ne decide', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, demandeDirection(autreSansSomme), horsLigne: true);
    expect(_feuille(tester), contains(d.raisons.autre));
    expect(phraseDuPied(tester), simple(v.horsLigne));
    expect(_agir, findsNothing);
    expect(_refuser, findsNothing);
  });

  testWidgets('telephone : la feuille s’ouvre sur son titre, et l’étape se lit '
      'en haut après la décision', (WidgetTester tester) async {
    final Finder corps = find.byType(DemandeDecidee);
    await ouvrir(
      tester,
      demandeOuverte('autre', 'choisir', conseille: 5500),
      fenetre: telephone,
    );
    expect(descenteDe(tester, corps), 0);
    await toucher(tester, _quitte);
    await toucher(tester, _somme);
    expect(descenteDe(tester, corps), greaterThan(0));
    await accepter(tester);
    expect(find.byKey(ClesDecisionRemboursement.etape), findsOneWidget);
    expect(descenteDe(tester, corps), 0);
  });

  testWidgets('telephone, clavier ouvert : le champ et le bouton restent '
      'au-dessus du clavier', (WidgetTester tester) async {
    await ouvrir(tester, demandeDirection(autreSansSomme), fenetre: telephone);
    await tester.ensureVisible(_motif);
    await tester.pumpAndSettle();
    await tester.tap(_motif);
    tester.view.viewInsets = const FakeViewPadding(bottom: clavierTelephone);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final double bas = telephone.height - clavierTelephone;
    expect(tester.getBottomLeft(_agir).dy, lessThanOrEqualTo(bas));
    expect(tester.getTopLeft(_agir).dy, greaterThan(0));
    expect(tester.getTopLeft(_motif).dy, greaterThan(0));
    expect(tester.getTopLeft(_motif).dy, lessThan(tester.getTopLeft(_agir).dy));
  });

  for (final AppLocale langue in AppLocale.values) {
    testWidgets('320 px, texte x2, ${langue.languageCode} : rien ne deborde', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(
        () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
      );
      final ServeurDirection serveur = ServeurDirection(
        demandes: <Map<String, dynamic>>[demandeDirection(autreALaMain)],
      );
      await monter(
        tester,
        serveur,
        fenetre: const Size(320, 640),
        echelle: 2,
        sens: langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
      );
      final Finder carte = find.byKey(
        AValiderBloc.cleDemande(serveur.demandes.single['id'] as String),
      );
      await tester.ensureVisible(carte);
      await tester.pumpAndSettle();
      await tester.tap(carte);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_reference);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('le decodage garde ce que la base a dit', () {
    final Map<String, dynamic> lue = demandeDirection(autreALaMain);
    final RemboursementAValider r = remboursementLu(lue);
    expect(r.paiementId, '308');
    expect(r.parCarte, isFalse);
    expect(r.refusPossible, isFalse);
    expect(r.peutAccepter, isTrue);
    expect(r.peutRefuser, isFalse);
    expect(r.issues!.geste!.mineur, 5077);
    expect(r.issues!.aVenir!.mineur, 5500);
    expect(objet(lue['remboursement'])['commandeId'], isNull);
  });
}
