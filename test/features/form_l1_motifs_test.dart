// FORM-L1-7-13 : motifs en puces, phrases-types, valeurs proposees.
//
//   * le motif choisi part TEL QUEL (meme chaine, meme RPC) ;
//   * « Autre » ouvre la saisie libre et exige un texte ;
//   * aucun bouton grise : presse trop tot, il dit ce qui manque ;
//   * les puces d'une meme ligne ont la meme hauteur et ne debordent jamais,
//     y compris a 320 px en texte x2 (K-54) ;
//   * L13 : valeur proposee ecrite telle quelle, saisie libre bornee.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/config_edition.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/formulaires/motifs_proposes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/choix_nombre.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/core/widgets/selecteur_motif.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/demo/dossier_classe_demo.dart'
    show DossierClasseDemo;

import '../support/gestion_eleves/faux_capacites.dart';
import '../support/harnais.dart';
import 'support_form_l2.dart';

Future<void> _presser(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void _fenetre(WidgetTester tester, Size taille) {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Un hote qui permet d'agrandir le texte.
Widget _hoteTexte(Widget enfant, {double echelle = 1}) => hote(
  Builder(
    builder: (BuildContext context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(echelle)),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: enfant,
        ),
      ),
    ),
  ),
);

/// CL-E3 : le dossier des classes du faux service ; retient les motifs de
/// fermeture (`fermer_classe`).
class _Dossier extends DossierClasseDemo {
  _Dossier(super.classes);

  final List<String> fermetures = <String>[];

  @override
  Future<ReponseGeste> fermerClasse(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  }) async {
    fermetures.add(motif);
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

class _Configuration implements ServiceConfiguration {
  final List<(String, Object)> ecrits = <(String, Object)>[];

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async =>
      const <ValeurConfig>[];

  @override
  Future<void> ecrire(String cle, Object valeur) async =>
      ecrits.add((cle, valeur));
}

void main() {
  group('SelecteurMotif, seul', () {
    // Contre-epreuve du verificateur (08/10) : sur cde41490, une liste qui
    // devenait vide n'affichait ni puce ni champ.
    testWidgets('une liste qui devient vide ouvre le champ libre seul', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      List<String> motifs = MotifsProposes.retraitEleve();
      late StateSetter changer;
      await tester.pumpWidget(
        _hoteTexte(
          StatefulBuilder(
            builder: (BuildContext _, StateSetter s) {
              changer = s;
              return SelecteurMotif(motifs: motifs, controleur: c);
            },
          ),
        ),
      );
      expect(find.byType(TextField), findsNothing);
      changer(() => motifs = const <String>[]);
      await tester.pumpAndSettle();
      expect(find.byKey(SelecteurMotif.cleAutre), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Texte libre');
      await tester.pumpAndSettle();
      expect(c.text, 'Texte libre');
      // Et la liste qui revient : le texte libre reste, sous « Autre ».
      changer(() => motifs = MotifsProposes.retraitEleve());
      await tester.pumpAndSettle();
      expect(find.byKey(SelecteurMotif.cleAutre), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(c.text, 'Texte libre');
    });

    testWidgets('une puce retenue se relit dans une nouvelle liste', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController(
        text: t.motifs.retraitEleve.transfert,
      );
      addTearDown(c.dispose);
      List<String> motifs = MotifsProposes.retraitEleve();
      late StateSetter changer;
      await tester.pumpWidget(
        _hoteTexte(
          StatefulBuilder(
            builder: (BuildContext _, StateSetter s) {
              changer = s;
              return SelecteurMotif(motifs: motifs, controleur: c);
            },
          ),
        ),
      );
      bool retenue(Key cle) => tester
          .widget<FilterPill>(
            find.descendant(
              of: find.byKey(cle),
              matching: find.byType(FilterPill),
            ),
          )
          .retenue;
      expect(retenue(SelecteurMotif.clePuce(1)), isTrue);
      // La meme phrase passe en tete d'une autre liste.
      changer(
        () => motifs = <String>[
          t.motifs.retraitEleve.transfert,
          t.motifs.retraitEleve.famille,
        ],
      );
      await tester.pumpAndSettle();
      expect(retenue(SelecteurMotif.clePuce(0)), isTrue);
      expect(retenue(SelecteurMotif.clePuce(1)), isFalse);
    });

    testWidgets('focaliser : la premiere puce, ou le champ si « Autre »', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      final GlobalKey<SelecteurMotifEtat> cle = GlobalKey<SelecteurMotifEtat>();
      final FocusNode champ = FocusNode(debugLabel: 'champ-test');
      addTearDown(champ.dispose);
      await tester.pumpWidget(
        _hoteTexte(
          SelecteurMotif(
            key: cle,
            motifs: MotifsProposes.retraitEleve(),
            controleur: c,
            focusNode: champ,
            autofocus: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        SelecteurMotif.focusPremierePuce,
      );
      final Rect puce = tester
          .getRect(find.byKey(SelecteurMotif.clePuce(0)))
          .inflate(1);
      final Rect focus = FocusManager.instance.primaryFocus!.rect;
      expect(
        puce.contains(focus.topLeft) && puce.contains(focus.bottomRight),
        isTrue,
      );
      await tester.tap(find.byKey(SelecteurMotif.cleAutre));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      cle.currentState!.focaliser();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, champ);
    });

    testWidgets('la puce choisie est ecrite telle quelle', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      final List<String> recus = <String>[];
      await tester.pumpWidget(
        _hoteTexte(
          SelecteurMotif(
            motifs: MotifsProposes.retraitEleve(),
            controleur: c,
            onChange: recus.add,
          ),
        ),
      );
      await tester.tap(find.byKey(SelecteurMotif.clePuce(1)));
      await tester.pumpAndSettle();
      expect(c.text, t.motifs.retraitEleve.transfert);
      expect(recus.last, t.motifs.retraitEleve.transfert);
      // Pas de champ libre tant que « Autre » n'est pas retenu.
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('« Autre » ouvre la saisie et exige un texte', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        _hoteTexte(
          SelecteurMotif(
            motifs: MotifsProposes.retraitEleve(),
            controleur: c,
            erreur: t.formulaire.motif.manque,
          ),
        ),
      );
      await tester.tap(find.byKey(SelecteurMotif.clePuce(0)));
      await tester.pumpAndSettle();
      expect(c.text, isNotEmpty);
      // « Autre » efface la puce : le motif est vide tant qu'on n'a rien ecrit.
      await tester.tap(find.byKey(SelecteurMotif.cleAutre));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(c.text, isEmpty);
      expect(find.text(t.formulaire.motif.autreVide), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Demenagement  ');
      await tester.pumpAndSettle();
      expect(c.text, 'Demenagement');
      expect(find.text(t.formulaire.motif.autreVide), findsNothing);
    });

    testWidgets('une valeur deja la est reconnue, une remise a zero relue', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController(
        text: 'Texte ecrit avant',
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        _hoteTexte(
          SelecteurMotif(motifs: MotifsProposes.ajoutEleve(), controleur: c),
        ),
      );
      expect(
        find.widgetWithText(TextField, 'Texte ecrit avant'),
        findsOneWidget,
      );
      c.clear();
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('sans motif propose, le champ libre est seul', (
      WidgetTester tester,
    ) async {
      final TextEditingController c = TextEditingController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        _hoteTexte(
          SelecteurMotif(
            motifs: MotifsProposes.signalement('autre'),
            controleur: c,
          ),
        ),
      );
      expect(find.byType(FilterPill), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    for (final (double largeur, double echelle) in <(double, double)>[
      (390, 1),
      (320, 2),
      (1440, 1),
    ]) {
      testWidgets(
        '$largeur px, texte x$echelle : meme hauteur par ligne, aucun '
        'debordement',
        (WidgetTester tester) async {
          _fenetre(tester, Size(largeur, 2000));
          final TextEditingController c = TextEditingController();
          addTearDown(c.dispose);
          // La liste aux phrases les plus longues.
          final List<String> motifs = MotifsProposes.signalement('pedagogique');
          await tester.pumpWidget(
            _hoteTexte(
              SelecteurMotif(motifs: motifs, controleur: c),
              echelle: echelle,
            ),
          );
          expect(tester.takeException(), isNull);
          final List<Rect> puces = <Rect>[
            for (int i = 0; i < motifs.length; i++)
              tester.getRect(find.byKey(SelecteurMotif.clePuce(i))),
            tester.getRect(find.byKey(SelecteurMotif.cleAutre)),
          ];
          for (final Rect r in puces) {
            expect(r.left, greaterThanOrEqualTo(16 - 0.01));
            expect(r.right, lessThanOrEqualTo(largeur - 16 + 0.01));
            expect(r.height, greaterThanOrEqualTo(48));
          }
          // Meme ligne (meme haut) => meme hauteur.
          for (final Rect a in puces) {
            for (final Rect b in puces) {
              if ((a.top - b.top).abs() < 0.5) {
                expect(a.height, closeTo(b.height, 0.5));
              }
            }
          }
          // « Autre » est la derniere puce.
          expect(
            puces.last.top,
            greaterThanOrEqualTo(puces[puces.length - 2].top),
          );
        },
      );
    }
  });

  group('SelecteurEntier', () {
    testWidgets('« Autre » disparait quand tout l intervalle est propose', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _hoteTexte(
          SelecteurEntier(
            proposees: const <int>[1, 2],
            min: 1,
            max: 2,
            affichage: (int n) => '$n',
            valeurInitiale: 2,
            onChange: (int? _) {},
          ),
        ),
      );
      expect(find.byKey(SelecteurEntier.cleAutre), findsNothing);
      expect(find.byKey(SelecteurEntier.clePuce(2)), findsOneWidget);
    });
  });

  group('Classes : motifs en puces, aucun bouton grise', () {
    Future<void> monter(WidgetTester tester, List<Override> s) async {
      _fenetre(tester, const Size(1440, 1600));
      await tester.pumpWidget(hote(const ClassesPage(), surcharges: s));
      await tester.pumpAndSettle();
    }

    testWidgets('ajouter : la puce part telle quelle vers la meme RPC', (
      WidgetTester tester,
    ) async {
      final FauxGroupesFormL2 groupes = FauxGroupesFormL2();
      await monter(
        tester,
        surchargesFormL2(
          comptes: FauxComptesFormL2(comptesFormL2),
          groupes: groupes,
        ),
      );
      await _presser(tester, find.byType(MenuActions).first);
      await _presser(tester, find.text(t.admin.groupes.actionAjouter).last);
      await _presser(
        tester,
        find.byKey(const ValueKey<String>('personne-e-ines')),
      );

      final Finder envoyer = find.widgetWithText(
        ActionPrincipale,
        t.admin.groupes.ajouterEnvoyer,
      );
      expect(tester.widget<ActionPrincipale>(envoyer).onPress, isNotNull);
      // Sans motif : la raison, rien ne part.
      await _presser(tester, envoyer);
      expect(find.text(t.formulaire.motif.manque), findsOneWidget);
      expect(groupes.ajouts, isEmpty);

      await _presser(tester, find.text(t.motifs.ajoutEleve.attente));
      await _presser(tester, envoyer);
      expect(groupes.ajouts, <(String, String)>[
        ('e-ines', t.motifs.ajoutEleve.attente),
      ]);
    });

    testWidgets('clore : « Autre » vide n aboutit pas, son texte part', (
      WidgetTester tester,
    ) async {
      final FauxGroupesFormL2 groupes = FauxGroupesFormL2();
      final _Dossier dossier = _Dossier(groupes.groupes);
      await monter(tester, <Override>[
        ...surchargesFormL2(
          comptes: FauxComptesFormL2(comptesFormL2),
          groupes: groupes,
          dossier: dossier,
        ),
        // CL-E3 : « Fermer la classe » exige `classes.gerer`.
        capacitesDirectionProvider.overrideWith(
          (Ref _) => FauxCapacites.toutes().lire(),
        ),
      ]);
      await _presser(tester, find.byType(MenuActions).first);
      await _presser(
        tester,
        find.text(t.admin.groupes.dossier.fermer.action).last,
      );
      final Finder envoyer = find.widgetWithText(
        ActionPrincipale,
        t.admin.groupes.dossier.fermer.envoyer,
      );
      expect(tester.widget<ActionPrincipale>(envoyer).onPress, isNotNull);
      for (final String m in MotifsProposes.clotureClasse()) {
        expect(find.text(m), findsOneWidget);
      }
      // La raison de la fermeture, propre au geste.
      await _presser(
        tester,
        find.text(t.admin.groupes.dossier.fermer.natureFin),
      );

      await _presser(tester, find.byKey(SelecteurMotif.cleAutre));
      await _presser(tester, envoyer);
      expect(find.text(t.formulaire.motif.autreVide), findsOneWidget);
      expect(dossier.fermetures, isEmpty);

      await tester.enterText(find.byType(TextField).last, 'Fusion des deux');
      await _presser(tester, envoyer);
      expect(dossier.fermetures, <String>['Fusion des deux']);
    });
  });

  group('L13 : valeurs proposees des reglages entiers', () {
    test('les vingt cles ont une proposition coherente', () {
      // La quatorzieme : le delai de reflexion de la suppression de compte
      // (CPT-SUPPR-EXPORT, `compte.suppression_delai_jours`). La quinzieme :
      // le nombre maximal de Classes par enseignant (decision du directeur du
      // 22/10/2026, `enseignant.classes_max`). Les quatre suivantes : le
      // minimum et les trois maximums d'une classe (REGLAGES-CLASSES,
      // 13/12/2026, `groupe.minimum_lancement`, `groupe.capacite_*`). La
      // vingtieme : les mois payables en une fois (H22, directeur,
      // 18/12/2026, `paiement.mois_max`, de 1 a 12).
      expect(reglagesEntiersProposes, hasLength(20));
      for (final MapEntry<String, ReglageEntierPropose> e
          in reglagesEntiersProposes.entries) {
        // Aucune borne inventee (08/10) : seuls les plafonds a source ecrite
        // restent : C11 (appareils, 2) et le declencheur
        // `app_config_classes_max` (Classes par enseignant, 80).
        expect(e.value.max, switch (e.key) {
          'max_devices_per_student' => 2,
          'enseignant.classes_max' => 80,
          'paiement.mois_max' => 12,
          _ => isNull,
        }, reason: e.key);
        for (final int v in e.value.proposees) {
          expect(v, greaterThanOrEqualTo(0), reason: e.key);
          if (e.value.max case final int max) {
            expect(v, lessThanOrEqualTo(max), reason: e.key);
          }
        }
      }
    });

    Future<void> monter(
      WidgetTester tester,
      _Configuration config, {
      String cle = 'session_duration_minutes',
      int valeur = 60,
    }) async {
      _fenetre(tester, const Size(390, 900));
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: ConfigLigneEntiere(
              titre: 'Duree de seance',
              description: 'Detail',
              cle: cle,
              valeur: valeur,
              affichage: (int n) => '$n min',
              champValeur: 'Valeur',
              envoyer: 'Enregistrer',
              valeurInvalide: 'Entrez un nombre valide.',
              erreurEcriture: (String m) => m,
              onEcrit: () {},
            ),
          ),
          surcharges: <Override>[
            serviceConfigurationProvider.overrideWithValue(config),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await _presser(tester, find.text('Duree de seance'));
    }

    testWidgets('la valeur choisie est ecrite telle quelle', (
      WidgetTester tester,
    ) async {
      final _Configuration config = _Configuration();
      await monter(tester, config);
      // La valeur courante est retenue d'office.
      expect(
        tester
            .widget<FilterPill>(
              find.descendant(
                of: find.byKey(SelecteurEntier.clePuce(60)),
                matching: find.byType(FilterPill),
              ),
            )
            .retenue,
        isTrue,
      );
      await _presser(tester, find.byKey(SelecteurEntier.clePuce(45)));
      await _presser(tester, find.text('Enregistrer').last);
      expect(config.ecrits, <(String, Object)>[
        ('session_duration_minutes', 45),
      ]);
    });

    testWidgets('« Autre » se choisit au pas a pas, jamais au clavier '
        '(17/10), sans plafond sans source ecrite', (
      WidgetTester tester,
    ) async {
      final _Configuration config = _Configuration();
      await monter(tester, config);
      await _presser(tester, find.byKey(SelecteurEntier.cleAutre));
      expect(find.byType(TextField), findsNothing);
      // Le pas a pas part de la valeur courante (60) ; aucun plafond.
      await _presser(tester, find.byKey(ChoixNombre.clePlus));
      await _presser(tester, find.byKey(ChoixNombre.clePlus));
      await _presser(tester, find.text('Enregistrer').last);
      expect(config.ecrits, <(String, Object)>[
        ('session_duration_minutes', 62),
      ]);
    });

    // Valeurs de production hors des anciennes bornes de la branche (seuil
    // <= 30, horizon <= 12, duree payee >= 15, pause >= 15) : elles se
    // relisent dans « Autre » et se reenregistrent telles quelles.
    for (final (String cle, int valeur) in <(String, int)>[
      ('absence_threshold_minutes', 45),
      ('matching_horizon_weeks', 16),
      ('session_paid_minimum_minutes', 10),
      ('break_minutes_between_sessions', 0),
    ]) {
      testWidgets('$cle = $valeur (production) se reenregistre', (
        WidgetTester tester,
      ) async {
        final _Configuration config = _Configuration();
        await monter(tester, config, cle: cle, valeur: valeur);
        expect(
          tester
              .widget<ChoixNombre>(find.byKey(SelecteurEntier.cleChamp))
              .valeur,
          valeur,
        );
        await _presser(tester, find.text('Enregistrer').last);
        expect(config.ecrits, <(String, Object)>[(cle, valeur)]);
      });
    }

    testWidgets('appareils : seul le plafond a source ecrite (C11) refuse', (
      WidgetTester tester,
    ) async {
      final _Configuration config = _Configuration();
      await monter(tester, config, cle: 'max_devices_per_student', valeur: 2);
      await _presser(tester, find.byKey(SelecteurEntier.cleAutre));
      // Au plafond (2), « plus » n'existe pas : on ne peut pas le depasser.
      expect(find.byKey(ChoixNombre.clePlus), findsNothing);
      await _presser(tester, find.byKey(ChoixNombre.cleMoins));
      await _presser(tester, find.byKey(ChoixNombre.cleMoins));
      // A zero, « moins » disparait a son tour.
      expect(find.byKey(ChoixNombre.cleMoins), findsNothing);
      await _presser(tester, find.text('Enregistrer').last);
      expect(config.ecrits, <(String, Object)>[('max_devices_per_student', 0)]);
    });
  });
}
