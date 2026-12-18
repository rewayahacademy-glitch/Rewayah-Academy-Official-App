import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/matching/service_matching.dart';
import 'package:rewayah_academy/core/regles/service_regles.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/bento_tile.dart';
import 'package:rewayah_academy/core/widgets/selecteur_motif.dart';
import 'package:rewayah_academy/features/admin_personnes/feuille_regles_eleve.dart';

import '../support/harnais.dart';

/// Une fenetre haute : une demande porte son constat, la feuille de regles de
/// l'eleve et les deux verdicts, et un `ListView` ne construit pas ce qui n'est
/// pas visible. Sans elle, le test mesure la hauteur du viewport.
void _fenetreHaute(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Demande _demande({
  String id = 'req1',
  SorteDemande sorte = SorteDemande.regle,
  String prenom = 'Aissatou',
  CleRegle? cle = CleRegle.dureeSeance,
  int? valeur = 30,
  DateTime? creee,
}) => Demande(
  id: id,
  sorte: sorte,
  sujetId: 'e1',
  sujetPrenom: prenom,
  sujetIdentifiant: 'STUDENT-AD-000001',
  motif: 'Elle decroche apres quarante minutes.',
  roleDemandeur: AppRole.guardian,
  cleRegle: cle,
  valeurDemandee: valeur,
  creeeLe: creee ?? DateTime(2026, 9, 6, 9),
);

/// Les regles d'un eleve : deux au defaut de la plateforme, une surchargee.
FauxServiceRegles _regles() =>
    FauxServiceRegles()
      ..parProfil['e1'] = <RegleProfil>[
        RegleProfil(
          cle: CleRegle.dureeSeance,
          valeurEffective: 45,
          valeurPlateforme: 60,
          surchargeId: 'ovr1',
          motif: 'Enfant de six ans.',
          poseeLe: DateTime(2026, 8, 20),
        ),
        const RegleProfil(
          cle: CleRegle.minimumPayable,
          valeurEffective: 45,
          valeurPlateforme: 45,
        ),
        const RegleProfil(
          cle: CleRegle.pauseEntreCours,
          valeurEffective: 30,
          valeurPlateforme: 30,
        ),
      ];

Future<void> _monter(
  WidgetTester tester, {
  required FauxServiceAdmin admin,
  FauxServiceRegles? regles,
}) async {
  // CY-E1 : la feuille de regles s'ouvre depuis le dossier de l'eleve ; elle
  // se monte seule, pour le sujet de la premiere demande de la file.
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(
          child: FeuilleRegles(
            profilId: admin.file.first.sujetId,
            prenom: admin.file.first.sujetPrenom,
          ),
        ),
      ),
      surcharges: <Override>[
        serviceAdminProvider.overrideWithValue(admin),
        serviceReglesProvider.overrideWithValue(regles ?? _regles()),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('La feuille de regles : la plateforme et l applique, cote a cote', () {
    testWidgets('les deux valeurs sont lisibles sans calcul mental', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await _monter(
        tester,
        admin: FauxServiceAdmin()..file = <Demande>[_demande()],
      );

      // 60 minutes pour la plateforme, 45 pour cette eleve : l'ecart se voit,
      // il ne se deduit pas.
      //
      // La recherche est bornee a la tuile de la duree. Une recherche globale
      // trouverait « Appliquee : 45 min » DEUX fois, la duree de cette eleve et
      // le minimum payable de la plateforme valant tous deux 45 : elle
      // mesurerait alors la page, pas la regle.
      final Finder tuileDuree = find
          .ancestor(
            of: find.text(t.admin.demandes.regleDuree),
            matching: find.byType(BentoTile),
          )
          .first;
      final Finder plateforme = find.descendant(
        of: tuileDuree,
        matching: find.text(
          t.admin.demandes.plateforme(
            valeur: LibellesGroupe.insecable(
              t.admin.demandes.minutes(valeur: '60'),
            ),
          ),
        ),
      );
      final Finder effective = find.descendant(
        of: tuileDuree,
        matching: find.text(
          t.admin.demandes.effective(
            valeur: LibellesGroupe.insecable(
              t.admin.demandes.minutes(valeur: '45'),
            ),
          ),
        ),
      );
      expect(plateforme, findsOneWidget);
      expect(effective, findsOneWidget);

      // « Cote a cote » se mesure : meme ligne, la plateforme a gauche.
      //
      // Les CENTRES, pas les sommets : la valeur surchargee est ecrite dans un
      // style plus gros que celle de la plateforme, donc son sommet est un
      // pixel plus haut alors que les deux sont bien sur la meme ligne.
      expect(tester.getCenter(plateforme).dy, tester.getCenter(effective).dy);
      expect(
        tester.getTopLeft(plateforme).dx,
        lessThan(tester.getTopLeft(effective).dx),
      );
      expect(
        find.text(
          t.admin.demandes.surchargeDepuis(
            date: '20/08/2026',
            motif: 'Enfant de six ans.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('la cloture n est proposee que la ou il y a une surcharge', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await _monter(
        tester,
        admin: FauxServiceAdmin()..file = <Demande>[_demande()],
      );

      // Deux regles affichees, une seule surchargee : un bouton de cloture
      // sur l'autre echouerait apres le geste, et un bouton qui echoue apres
      // le geste coute plus cher qu'un bouton absent. H16-CAISSE (18/12/2026) :
      // la duree minimale payee, rendue par le serveur, ne s'affiche plus.
      expect(find.text(t.admin.demandes.changer), findsNWidgets(2));
      expect(find.text(t.admin.demandes.clore), findsOneWidget);
      expect(find.text(t.admin.demandes.sansSurcharge), findsOneWidget);
      expect(find.text(t.admin.demandes.regleMinimum), findsNothing);
    });

    testWidgets('la mesure inverse : sans aucune surcharge, aucune cloture', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await _monter(
        tester,
        admin: FauxServiceAdmin()..file = <Demande>[_demande()],
        regles: FauxServiceRegles()
          ..parProfil['e1'] = const <RegleProfil>[
            RegleProfil(
              cle: CleRegle.dureeSeance,
              valeurEffective: 60,
              valeurPlateforme: 60,
            ),
          ],
      );

      expect(find.text(t.admin.demandes.changer), findsOneWidget);
      expect(find.text(t.admin.demandes.clore), findsNothing);
    });

    testWidgets('les surcharges closes restent lisibles sous la valeur', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await _monter(
        tester,
        admin: FauxServiceAdmin()..file = <Demande>[_demande()],
        regles: _regles()
          ..historiqueParProfil['e1'] = <SurchargeClose>[
            SurchargeClose(
              id: 'ovr0',
              cle: CleRegle.dureeSeance,
              valeur: 30,
              motif: 'Essai a la rentree.',
              poseeLe: DateTime(2026, 7, 1),
              closeLe: DateTime(2026, 8, 20),
              motifCloture: 'remplacee : Enfant de six ans.',
            ),
          ],
      );

      // Une regle ne se supprime pas : « la seance durait 30 minutes ce
      // jour-la » doit se verifier six mois plus tard.
      expect(find.text(t.admin.demandes.historique), findsOneWidget);
      expect(
        find.text(
          t.admin.demandes.historiqueLigne(
            valeur: LibellesGroupe.insecable(
              t.admin.demandes.minutes(valeur: '30'),
            ),
            debut: '01/07/2026',
            fin: '20/08/2026',
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group('Une regle se change a la volee, sans qu une demande existe', () {
    testWidgets('la pause se pose alors qu aucune demande ne la vise', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      final FauxServiceRegles regles = _regles();

      // La feuille seule, sans aucune demande : c'est exactement le second
      // chemin de l'ADR-017, une demande n'etant que le premier.
      await tester.pumpWidget(
        hote(
          const Scaffold(
            body: FeuilleRegles(profilId: 'e1', prenom: 'Aissatou'),
          ),
          surcharges: <Override>[
            serviceReglesProvider.overrideWithValue(regles),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Le second « Changer » est celui de la pause entre deux cours (la
      // duree minimale payee ne s'affiche plus, H16-CAISSE).
      await tester.tap(find.text(t.admin.demandes.changer).at(1));
      await tester.pumpAndSettle();

      expect(
        find.text(
          t.admin.demandes.poserTitre(
            regle: t.admin.demandes.reglePause,
            prenom: 'Aissatou',
          ),
        ),
        findsOneWidget,
      );

      final Finder poser = find.widgetWithText(
        ActionPrincipale,
        t.admin.demandes.poserEnvoyer,
      );
      // Une regle sans motif ne se relit pas six mois plus tard : la base la
      // refuse, et l'ecran ne fait pas semblant.
      // Jamais grise (K-56) : presse trop tot, il dit ce qui manque.
      expect(tester.widget<ActionPrincipale>(poser).onPress, isNotNull);
      await tester.tap(poser);
      await tester.pumpAndSettle();
      expect(find.text(t.admin.demandes.manqueValeur), findsOneWidget);

      await tester.tap(
        find.text(
          LibellesGroupe.insecable(t.admin.demandes.minutes(valeur: '45')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(poser);
      await tester.pumpAndSettle();
      expect(find.text(t.formulaire.motif.manque), findsOneWidget);
      expect(regles.posees, isEmpty);

      await tester.ensureVisible(find.byKey(SelecteurMotif.cleAutre));
      await tester.tap(find.byKey(SelecteurMotif.cleAutre));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Trajet entre deux cours.',
      );
      await tester.pumpAndSettle();
      await tester.tap(poser);
      await tester.pumpAndSettle();

      expect(regles.posees, hasLength(1));
      expect(regles.posees.single.profilId, 'e1');
      expect(regles.posees.single.cle, CleRegle.pauseEntreCours);
      expect(regles.posees.single.valeur, 45);
      expect(regles.posees.single.motif, 'Trajet entre deux cours.');
    });

    testWidgets('une cloture exige son motif, comme une pose', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      final FauxServiceRegles regles = _regles();

      await tester.pumpWidget(
        hote(
          const Scaffold(
            body: FeuilleRegles(profilId: 'e1', prenom: 'Aissatou'),
          ),
          surcharges: <Override>[
            serviceReglesProvider.overrideWithValue(regles),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.admin.demandes.clore));
      await tester.pumpAndSettle();

      final Finder clore = find.widgetWithText(
        ActionPrincipale,
        t.admin.demandes.cloreEnvoyer,
      );
      expect(tester.widget<ActionPrincipale>(clore).onPress, isNotNull);
      await tester.tap(clore);
      await tester.pumpAndSettle();
      expect(find.text(t.formulaire.motif.manque), findsOneWidget);
      expect(regles.closes, isEmpty);

      // FORM-L1 : le motif propose part tel quel.
      await tester.tap(find.text(t.motifs.cloreSurcharge.termine));
      await tester.pumpAndSettle();
      await tester.tap(clore);
      await tester.pumpAndSettle();

      expect(regles.closes, <String>['ovr1']);
      // La surcharge se clot, elle ne se supprime pas : aucun appel de pose ne
      // l'accompagne.
      expect(regles.posees, isEmpty);
    });
  });
}
