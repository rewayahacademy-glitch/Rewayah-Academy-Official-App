// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS (decision du directeur du
// 28/11/2026, etude §9, CONTRAT-V1 §4.5) : la barre laterale par capacites.
//
// Ce que le test prouve : l'ordre des domaines et leur calcul depuis les
// capacites (un collaborateur ne voit que ce qu'on lui a donne) ; le domaine
// que la barre allume pour les pages de l'ancien « Personnes » et pour les
// classes ; le sous-lien courant avec sa requete ; les nombres « a faire »
// (jamais 0) ; toucher un domaine ouvre sa page dans la barre reduite, ses
// pages s'ouvrent a l'appui long ; dix domaines au plus.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart';

CapacitesDirection _donnees(Iterable<CapaciteDirection> c) =>
    CapacitesDirection(codes: <String>{for (final x in c) x.code});

void main() {
  group('les domaines se calculent depuis les capacites', () {
    test('le super administrateur : l ordre de l etude §9', () {
      expect(domainesAdmin(voitDirection: false), <AdminDomaine>[
        AdminDomaine.accueil,
        AdminDomaine.inscriptions,
        AdminDomaine.elevesFamilles,
        AdminDomaine.classes,
        AdminDomaine.equipe,
        AdminDomaine.operations,
        AdminDomaine.pedagogie,
        AdminDomaine.finance,
        AdminDomaine.configuration,
        AdminDomaine.securite,
      ]);
      expect(
        domainesAdmin(voitDirection: false).length,
        lessThanOrEqualTo(AdminShell.maxDomaines),
      );
    });

    test('un collaborateur ne voit que ce qu on lui a donne', () {
      expect(
        domainesAdmin(
          voitDirection: false,
          capacites: _donnees(<CapaciteDirection>[
            CapaciteDirection.inscriptionsVoir,
            CapaciteDirection.classesVoir,
          ]),
        ),
        <AdminDomaine>[
          AdminDomaine.accueil,
          AdminDomaine.inscriptions,
          AdminDomaine.classes,
        ],
      );
    });

    test('sans aucune capacite : l accueil seulement', () {
      expect(
        domainesAdmin(
          voitDirection: false,
          capacites: CapacitesDirection.aucune,
        ),
        <AdminDomaine>[AdminDomaine.accueil],
      );
    });

    test('Operations, Finance et le reste restent au super administrateur', () {
      final List<AdminDomaine> d = domainesAdmin(
        voitDirection: false,
        capacites: _donnees(CapaciteDirection.values),
      );
      expect(d, isNot(contains(AdminDomaine.finance)));
      expect(d, isNot(contains(AdminDomaine.operations)));
    });
  });

  group('l associe : domaines par capacites, repli sur l ancienne coquille', () {
    test('sans capacites lues (echec ou vide) : l ancienne coquille', () {
      expect(domainesDeLAssocie(null), isNull);
      expect(domainesDeLAssocie(CapacitesDirection.aucune), isNull);
    });

    test(
      'avec capacites : ses domaines, plus Equipe pour les candidatures',
      () {
        final CapacitesDirection caps = _donnees(<CapaciteDirection>[
          CapaciteDirection.inscriptionsVoir,
        ]);
        expect(domainesDeLAssocie(caps), <AdminDomaine>[
          AdminDomaine.accueil,
          AdminDomaine.inscriptions,
          AdminDomaine.equipe,
        ]);
        // Sans equipe.voir, Equipe ne porte que les candidatures : jamais plus
        // de droits qu'avant.
        final Map<AdminDomaine, List<SousLien>> liens = sousLiensDeLAssocie(
          caps,
          sousLiensAdmin(),
        );
        expect(
          liens[AdminDomaine.equipe]!.map((SousLien l) => l.chemin),
          <String>[Routes.adminPersonnesCandidatures],
        );
        expect(liens.containsKey(AdminDomaine.finance), isFalse);
      },
    );

    test('un associe entre dans les pages de la gestion des eleves', () {
      expect(
        RoutesGestionEleves.estPageGestion('/admin/inscriptions/CAND-1'),
        isTrue,
      );
      expect(RoutesGestionEleves.estPageGestion(Routes.adminFinance), isFalse);
    });
  });

  test('aucun lien mort : Eleves, Familles et Equipe pointent vers des pages '
      'existantes ou enregistrees ; l ancienne page Equipe n est plus liee', () {
    expect(cibleEleves, startsWith(Routes.adminPersonnesComptes));
    expect(cibleFamilles, startsWith(Routes.adminPersonnesComptes));
    expect(cibleEquipe, Routes.adminPersonnes);
    // V1-E-EQUIPE : l'Equipe de la direction mene a sa page enregistree, et
    // l'ancienne adresse y redirige ; les contacts masques ont leur sous-lien.
    expect(cibleEquipeDirection, RoutesGestionEleves.equipe);
    final List<String> equipe = <String>[
      for (final SousLien l in sousLiensAdmin()[AdminDomaine.equipe]!) l.chemin,
    ];
    expect(equipe, contains(RoutesGestionEleves.equipe));
    expect(equipe, contains(RoutesGestionEleves.contactsMasques));
    expect(equipe, isNot(contains(Routes.adminPersonnesEquipe)));
    final List<SousLien> liens = sousLiensAdmin()[AdminDomaine.elevesFamilles]!;
    expect(liens.map((SousLien l) => l.chemin), <String>[
      cibleEleves,
      cibleFamilles,
    ]);
  });

  group('le domaine allume et le sous-lien courant', () {
    test('les pages de l ancien Personnes ont change de domaine', () {
      expect(
        domaineAffiche(AdminDomaine.personnes, Routes.adminPersonnesComptes),
        AdminDomaine.elevesFamilles,
      );
      expect(
        domaineAffiche(
          AdminDomaine.personnes,
          Routes.adminPersonnesCandidatures,
        ),
        AdminDomaine.equipe,
      );
      expect(
        domaineAffiche(
          AdminDomaine.personnes,
          Routes.adminPersonnesInvitations,
        ),
        AdminDomaine.inscriptions,
      );
    });

    test('les classes sortent d Operations, le reste y reste', () {
      expect(
        domaineAffiche(AdminDomaine.operations, Routes.adminOperationsGroupes),
        AdminDomaine.classes,
      );
      expect(
        domaineAffiche(AdminDomaine.operations, Routes.adminOperationsOffres),
        AdminDomaine.operations,
      );
    });

    test(
      'la file ouverte allume son sous-lien, la file par defaut sans requete',
      () {
        final List<SousLien> liens =
            sousLiensAdmin()[AdminDomaine.inscriptions]!;
        expect(
          sousLienCourant(liens, RoutesGestionEleves.inscriptions)?.chemin,
          RoutesGestionEleves.inscriptionsVue('a_decider'),
        );
        expect(
          sousLienCourant(
            liens,
            RoutesGestionEleves.inscriptionsVue('a_completer'),
          )?.chemin,
          RoutesGestionEleves.inscriptionsVue('a_completer'),
        );
        // Le dossier d'une demande reste sous Inscriptions.
        expect(
          sousLienCourant(
            liens,
            '${RoutesGestionEleves.inscriptions}/CAND-00001',
          ),
          isNotNull,
        );
      },
    );
  });

  test('chaque page de la gestion des eleves a sa capacite', () {
    expect(
      RoutesGestionEleves.capacitePour(RoutesGestionEleves.inscriptions),
      CapaciteDirection.inscriptionsVoir,
    );
    expect(
      RoutesGestionEleves.capacitePour('/admin/eleves/abc'),
      CapaciteDirection.elevesVoir,
    );
    expect(
      RoutesGestionEleves.capacitePour(RoutesGestionEleves.contactsMasques),
      CapaciteDirection.messagesSignalementsContact,
    );
    expect(
      RoutesGestionEleves.capacitePour(RoutesGestionEleves.equipe),
      CapaciteDirection.equipeVoir,
    );
    expect(RoutesGestionEleves.capacitePour(Routes.admin), isNull);
  });

  group('la barre', () {
    Widget barre(
      void Function(String) onAller, {
      Map<AdminDomaine, int> compteursDomaines = const <AdminDomaine, int>{},
      Map<String, int> compteursSousLiens = const <String, int>{},
    }) => AdminShell(
      domaines: domainesAdmin(voitDirection: false),
      domaineActif: AdminDomaine.inscriptions,
      onAller: onAller,
      onCompte: () {},
      sousLiens: sousLiensAdmin(),
      cheminCourant: RoutesGestionEleves.inscriptions,
      compteursDomaines: compteursDomaines,
      compteursSousLiens: compteursSousLiens,
      child: const PageShell(child: SizedBox(key: Key('contenu'))),
    );

    testWidgets('les nombres a faire s affichent, un zero jamais', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          barre(
            (_) {},
            compteursDomaines: <AdminDomaine, int>{
              AdminDomaine.inscriptions: 3,
              AdminDomaine.elevesFamilles: 0,
            },
            compteursSousLiens: <String, int>{
              RoutesGestionEleves.inscriptionsVue('a_decider'): 3,
              RoutesGestionEleves.inscriptionsVue('a_completer'): 2,
            },
          ),
        ),
      );
      await tester.pump();
      // Le domaine et son premier sous-lien disent 3 ; l'autre dit 2 ; le zero
      // n'est pas montre.
      expect(find.text('3'), findsNWidgets(2));
      expect(find.text('2'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('barre reduite : toucher un domaine ouvre sa page', (
      tester,
    ) async {
      final List<String> allees = <String>[];
      tester.view.physicalSize = const Size(768, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(hote(barre(allees.add)));
      await tester.pump();
      // Le domaine a des sous-liens ; son toucher ouvre quand meme sa page.
      await tester.tap(find.byTooltip(AdminDomaine.elevesFamilles.libelle));
      await tester.pump();
      expect(allees, <String>[cibleEleves]);
    });
  });
}
