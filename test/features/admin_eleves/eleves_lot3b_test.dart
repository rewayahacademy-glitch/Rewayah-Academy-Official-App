// Donnees de test seulement.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contact_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/format_cours.dart' show ChoixCours;
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_eleves/libelles_eleves.dart';
import 'package:rewayah_academy/features/admin_eleves/volet_eleve.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/monter_recrutement.dart';

/// Six eleves : e0, e1, e2 « A placer » (sans classe ni demande), e3 en
/// classe, e4 avec une demande d'horaire, e5 « A placer » deja relance.
List<LigneEleve> _eleves() => <LigneEleve>[
  for (int i = 0; i < 6; i++)
    LigneEleve(
      id: 'e$i',
      matricule: 'RA-26-${5000 + i}',
      prenom: const <String>[
        'Amine',
        'Salma',
        'Yasmine',
        'Ismael',
        'Maryam',
        'Hamza',
      ][i],
      nom: const <String>['Diop', 'Benali', 'Camara', 'Kone', 'Sow', 'Diop'][i],
      genre: i.isEven ? 'female' : 'male',
      mineur: true,
      photo: true,
      phase: i == 3 ? PhaseEleve.enClasse : PhaseEleve.accepteSansClasse,
      signaux: const <SignalEleve>[],
      classe: i == 3
          ? const ClasseCourte(
              id: 'c0',
              libelle: 'Lecture, mardi 18 h',
              numero: 1,
            )
          : null,
      situation: switch (i) {
        3 => SituationEleve.enClasse,
        4 => SituationEleve.demandes,
        _ => SituationEleve.aPlacer,
      },
      demandeLe: i == 4 ? DateTime(2026, 12, 1) : null,
      famille: MarqueFamille(
        id: 'f$i',
        nom: const <String>[
          'Diop',
          'Benali',
          'Camara',
          'Kone',
          'Sow',
          'Diop',
        ][i],
        membres: 2,
        couleur: i,
      ),
      responsableId: i.isEven ? 'r1' : null,
      responsable: i.isEven ? 'Leila B.' : null,
      relanceLe: i == 5 ? DateTime(2026, 12, 12, 9) : null,
      entreLe: DateTime(2026, 9, 1 + i),
      choixCours: switch (i) {
        0 => ChoixCours.aucun,
        1 => ChoixCours.individuel,
        // Deja en classe : le choix ne se redit pas.
        3 => ChoixCours.classe,
        _ => null,
      },
    ),
];

class _Monte {
  _Monte(this.eleves, this.placement);
  final FauxEleves eleves;
  final FauxPlacement placement;
}

/// Un nom de vue de 60 signes, le plafond du serveur (fictif).
const String _nomLong =
    'Sans classe depuis l’automne, famille à rappeler vendredi 18';

Future<_Monte> _monter(
  WidgetTester tester, {
  double largeur = 1440,
  double hauteur = 900,
  TextDirection? direction,
  FauxPlacement? placement,
}) async {
  final FauxEleves eleves = FauxEleves(eleves: _eleves());
  final FauxPlacement p = placement ?? FauxPlacement();
  await monterRecrutement(
    tester,
    chemin: '/admin/eleves',
    // Comme le routeur de l'application : `?volet=` vient de l'adresse.
    ecran: (GoRouterState etat) =>
        ElevesPage(voletInitial: etat.uri.queryParameters['volet']),
    autres: <String>['/admin/eleves/:eleveId', '/admin/familles/:foyerId'],
    surcharges: <Override>[
      capacitesDirectionProvider.overrideWith(
        (Ref _) => FauxCapacites.toutes().lire(),
      ),
      portContactFamilleProvider.overrideWithValue(FauxContactFamille()),
      portElevesProvider.overrideWithValue(eleves),
      portFamillesProvider.overrideWithValue(FauxFamilles()),
      portPlacementProvider.overrideWithValue(p),
      groupesProvider.overrideWith((Ref _) async => <GroupeAdmin>[]),
    ],
    largeur: largeur,
    hauteur: hauteur,
    direction: direction,
  );
  return _Monte(eleves, p);
}

/// Coche la case de la ligne de l'eleve [id].
Future<void> _cocher(WidgetTester tester, String id) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(ElevesPage.cleLigne(id)),
      matching: find.byType(CaseACocher),
    ),
  );
  await laisser(tester);
}

GoRouter _routeur(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byKey(ElevesPage.clePage)));

/// L'avis en haut (`avisEphemereProvider`).
String? _avis(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byKey(ElevesPage.clePage)))
        .read(avisEphemereProvider);

void main() {
  final e = t.ge.eleves;

  setUpAll(() async {
    await chargerPolicesDuDepot();
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  for (final double largeur in <double>[390, 1440]) {
    testWidgets('le choix du cours sur la ligne : ${largeur.toInt()}', (
      WidgetTester tester,
    ) async {
      await _monter(tester, largeur: largeur, hauteur: 2400);
      final d = t.choixCours.direction;
      expect(find.text(d.aucun), findsOneWidget);
      expect(find.text(d.individuel), findsOneWidget);
      expect(find.text(d.classe), findsNothing);
      if (dossierCapture != null) {
        await capturerVue(tester, 'choix-eleves-${largeur.toInt()}');
      }
    });
  }

  group('lignes 65/72 : relance groupee des eleves « A placer »', () {
    testWidgets('ouvrir la page n’envoie rien ; le bouton porte son verbe et '
        'n’existe que pour des eleves « A placer »', (tester) async {
      final _Monte m = await _monter(tester);
      expect(m.placement.gestes, isEmpty, reason: 'regarder n’ecrit jamais');
      expect(find.byKey(ElevesPage.cleRelancer), findsNothing);
      await _cocher(tester, 'e0');
      expect(find.byKey(ElevesPage.cleRelancer), findsOneWidget);
      expect(find.text(e.relance.envoyer), findsOneWidget);
      // Un eleve en classe dans la selection : plus de relance possible.
      await _cocher(tester, 'e3');
      expect(find.byKey(ElevesPage.cleRelancer), findsNothing);
      await _cocher(tester, 'e3');
      // Une demande d'horaire en cours : pas « A placer » non plus.
      await _cocher(tester, 'e4');
      expect(find.byKey(ElevesPage.cleRelancer), findsNothing);
      expect(m.placement.gestes, isEmpty);
    });

    testWidgets('« Envoyer les horaires » : un geste serveur pour les eleves '
        'choisis, l’avis en haut le redit, la liste se relit', (tester) async {
      final _Monte m = await _monter(tester);
      await _cocher(tester, 'e0');
      await _cocher(tester, 'e2');
      // La barre nomme ce que la page choisit : des eleves.
      expect(find.text(e.choisis(n: 2)), findsOneWidget);
      final int lectures = m.eleves.appels.length;
      await tester.tap(find.byKey(ElevesPage.cleRelancer));
      await laisser(tester);
      final ({String geste, Map<String, Object?> params}) g =
          m.placement.gestes.single;
      expect(g.geste, 'relancerAPlacer');
      expect(g.params['eleves'], <String>['e0', 'e2']);
      expect(g.params['cle'], isNotEmpty);
      expect(_avis(tester), e.relance.fait(n: '2'));
      // La selection est relachee et la liste relue (la verite sur la ligne).
      expect(find.byKey(ElevesPage.cleRelancer), findsNothing);
      expect(m.eleves.appels.length, greaterThan(lectures));
    });

    testWidgets('un refus du serveur se dit dans l’avis, la selection reste', (
      tester,
    ) async {
      final FauxPlacement p = FauxPlacement()
        ..erreurGeste = const GesteRefuse('parametre_invalide');
      await _monter(tester, placement: p);
      await _cocher(tester, 'e0');
      await tester.tap(find.byKey(ElevesPage.cleRelancer));
      await laisser(tester);
      expect(_avis(tester), startsWith(e.relance.echec(cause: '').trim()));
      expect(find.byKey(ElevesPage.cleRelancer), findsOneWidget);
    });

    test('la phrase de l’avis dit les familles prevenues et pourquoi les '
        'autres ne le sont pas', () {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      expect(
        phraseRelance(
          const ReponseGeste(
            ok: true,
            code: 'fait',
            donnees: <String, Object?>{
              'relances': 1,
              'refus': <Object?>[
                <String, Object?>{'eleve': 'e5', 'code': 'deja_relance'},
                <String, Object?>{'eleve': 'e6', 'code': 'deja_relance'},
              ],
            },
          ),
        ),
        '${e.relance.fait(n: '1')} '
        '${e.relance.nonEnvoyes(n: '2', raisons: e.relance.raison.dejaRelance)}',
      );
      expect(
        phraseRelance(
          const ReponseGeste(
            ok: true,
            code: 'aucune_relance',
            donnees: <String, Object?>{
              'relances': 0,
              'refus': <Object?>[
                <String, Object?>{'eleve': 'e1', 'code': 'famille_injoignable'},
              ],
            },
          ),
        ),
        e.relance.aucune(raisons: e.relance.raison.familleInjoignable),
      );
      // Deux freres relances : une seule famille prevenue ; un eleve sans
      // horaire ouvert dans la vitrine n'est pas relance, et l'avis le dit.
      expect(
        phraseRelance(
          const ReponseGeste(
            ok: true,
            code: 'fait',
            donnees: <String, Object?>{
              'relances': 2,
              'familles': 1,
              'refus': <Object?>[
                <String, Object?>{
                  'eleve': 'e7',
                  'code': 'aucun_horaire_ouvert',
                },
              ],
            },
          ),
        ),
        '${e.relance.fait(n: '1')} '
        '${e.relance.nonEnvoyes(n: '1', raisons: e.relance.raison.aucunHoraireOuvert)}',
      );
    });

    testWidgets('la relance est ecrite sur la ligne et dans l’apercu', (
      tester,
    ) async {
      await _monter(tester);
      final String phrase = e.relance.envoyesLe(
        date: dateInsecable(DateTime(2026, 12, 12, 9)),
      );
      expect(
        find.descendant(
          of: find.byKey(ElevesPage.cleLigne('e5')),
          matching: find.text(phrase),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(ElevesPage.cleLigne('e5')));
      await laisser(tester);
      expect(find.byKey(VoletEleve.cleRelance), findsOneWidget);
    });
  });

  group('ligne 86 : « Qui s’en occupe » et vues enregistrees', () {
    testWidgets('« Qui s’en occupe » filtre au serveur : une personne, ou '
        '« Personne »', (tester) async {
      final _Monte m = await _monter(tester);
      await tester.tap(find.byKey(ElevesPage.cleResponsable));
      await laisser(tester);
      await tester.tap(find.text('Leila B.').last);
      await laisser(tester);
      expect(m.eleves.filtres.last.responsable, 'r1');
      expect(m.eleves.filtres.last.versJson()['responsable'], 'r1');
      expect(find.byKey(ElevesPage.cleLigne('e1')), findsNothing);
      await tester.tap(find.byKey(ElevesPage.cleResponsable));
      await laisser(tester);
      await tester.tap(find.text(e.filtre.responsableAucun).last);
      await laisser(tester);
      expect(m.eleves.filtres.last.responsable, FiltreEleves.aucunResponsable);
      expect(find.byKey(ElevesPage.cleLigne('e1')), findsOneWidget);
      expect(find.byKey(ElevesPage.cleLigne('e0')), findsNothing);
    });

    testWidgets('« Enregistrer cette vue » garde la situation et les '
        'filtres, jamais la recherche ; ouvrir la vue les remet', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      await tester.tap(find.byKey(ElevesPage.cleMesDossiers));
      await laisser(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('eleves-recherche')),
        'Diop',
      );
      await laisser(tester, fois: 6);
      await tester.tap(find.byKey(ElevesPage.cleMesVues));
      await laisser(tester);
      expect(find.text(e.vuesListe.vide), findsOneWidget);
      // Un nom vide : la phrase sous le champ, rien n'est envoye.
      await tester.tap(find.byKey(FeuilleVuesEleves.cleEnregistrer));
      await laisser(tester);
      expect(find.text(e.vuesListe.nomInvalide), findsOneWidget);
      expect(m.eleves.vues, isEmpty);
      await tester.enterText(
        find.byKey(FeuilleVuesEleves.cleNom),
        'Mes suivis',
      );
      await tester.tap(find.byKey(FeuilleVuesEleves.cleEnregistrer));
      await laisser(tester);
      final VueEnregistree v = m.eleves.vues.single;
      expect(v.nom, 'Mes suivis');
      expect(v.requete['vue'], VueEleves.tous.valeurSql);
      expect(
        (v.requete['filtre']! as Map<String, Object?>)['mesDossiers'],
        true,
      );
      expect(v.requete.containsKey('q'), isFalse);
      expect(v.requete.toString().contains('Diop'), isFalse);
      expect(_avis(tester), e.vuesListe.enregistree(nom: 'Mes suivis'));
      expect(find.byKey(FeuilleVuesEleves.cleVue(v.id)), findsOneWidget);
      // Fermer la feuille, tout relacher, puis ouvrir la vue.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await laisser(tester);
      await tester.tap(find.byKey(ElevesPage.cleMesDossiers));
      await laisser(tester);
      expect(m.eleves.filtres.last.mesDossiers, isFalse);
      await tester.tap(find.byKey(ElevesPage.cleMesVues));
      await laisser(tester);
      await tester.tap(find.byKey(FeuilleVuesEleves.cleVue(v.id)));
      await laisser(tester);
      expect(m.eleves.filtres.last.mesDossiers, isTrue);
    });

    testWidgets('« Retirer » une vue la retire et le dit', (tester) async {
      final _Monte m = await _monter(tester);
      await m.eleves.enregistrerVue('Ancienne', <String, Object?>{
        'vue': 'a_placer',
        'tri': 'nom',
        'filtre': <String, Object?>{},
      });
      await tester.tap(find.byKey(ElevesPage.cleMesVues));
      await laisser(tester);
      await tester.tap(find.byKey(FeuilleVuesEleves.cleRetirer('vue-1')));
      await laisser(tester);
      expect(m.eleves.vues, isEmpty);
      expect(_avis(tester), e.vuesListe.retiree(nom: 'Ancienne'));
      expect(find.text(e.vuesListe.vide), findsOneWidget);
    });

    // H11-TER (regle 9) : retirer une vue est un retrait, on attend le
    // serveur, l'attente se voit sur la ligne, un second appui ne part pas.
    testWidgets('« Retirer » attend le serveur : anneau sur la ligne, un seul '
        'envoi', (tester) async {
      final _Monte m = await _monter(tester);
      await m.eleves.enregistrerVue('Ancienne', <String, Object?>{
        'vue': 'a_placer',
        'tri': 'nom',
        'filtre': <String, Object?>{},
      });
      m.eleves.retraitEnAttente = Completer<void>();
      await tester.tap(find.byKey(ElevesPage.cleMesVues));
      await laisser(tester);
      final Finder retirer = find.byKey(FeuilleVuesEleves.cleRetirer('vue-1'));
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
      await tester.tap(retirer);
      await tester.pump();
      expect(find.byKey(LienFleche.cleAttente), findsOneWidget);
      await tester.tap(retirer);
      await tester.pump();
      expect(m.eleves.retraits, 1);
      m.eleves.retraitEnAttente!.complete();
      await laisser(tester);
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
      expect(_avis(tester), e.vuesListe.retiree(nom: 'Ancienne'));
    });

    // Verificateur de #954 : un nom de 60 signes (le plafond du serveur) se
    // lit sur toute la largeur, « Retirer » ne le repete pas, rien ne deborde.
    for (final double largeur in <double>[320, 390, 1440]) {
      testWidgets('un nom de 60 signes a ${largeur.toInt()} : lisible, '
          'aucun debordement', (tester) async {
        const String nom = _nomLong;
        expect(nom.length, 60);
        final _Monte m = await _monter(
          tester,
          largeur: largeur,
          hauteur: largeur < 600 ? 844 : 900,
        );
        await m.eleves.enregistrerVue(nom, <String, Object?>{
          'vue': 'a_placer',
          'tri': 'nom',
          'filtre': <String, Object?>{},
        });
        await tester.ensureVisible(find.byKey(ElevesPage.cleMesVues));
        await laisser(tester);
        await tester.tap(find.byKey(ElevesPage.cleMesVues));
        await laisser(tester);
        expect(tester.takeException(), isNull);
        final Finder lien = find.text(nom);
        expect(lien, findsOneWidget);
        // Le nom prend la largeur de la ligne, jamais une lettre par ligne.
        expect(tester.getSize(lien).width, greaterThan(160));
        final Finder retirer = find.byKey(
          FeuilleVuesEleves.cleRetirer('vue-1'),
        );
        expect(
          find.descendant(
            of: retirer,
            matching: find.text(e.vuesListe.retirerCourt),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: retirer, matching: find.textContaining(nom)),
          findsNothing,
        );
        expect(
          find.bySemanticsLabel(e.vuesListe.retirer(nom: nom)),
          findsOneWidget,
        );
      });
    }

    test('un filtre se relit tel qu’il a ete ecrit', () {
      const FiltreEleves f = FiltreEleves(
        mineur: true,
        signal: 'paiement_retard',
        classe: 'c1',
        mesDossiers: true,
        fuseauAConfirmer: true,
        responsable: FiltreEleves.aucunResponsable,
      );
      expect(FiltreEleves.depuisJson(f.versJson()).versJson(), f.versJson());
    });
  });

  group('le volet dans l’adresse', () {
    testWidgets('toucher une ligne met ?volet=<id> ; fermer le volet le '
        'retire ; le retour arriere (l’adresse sans volet) le ferme', (
      tester,
    ) async {
      await _monter(tester);
      await tester.tap(find.byKey(ElevesPage.cleLigne('e1')));
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsOneWidget);
      expect(
        _routeur(tester)
            .routerDelegate
            .currentConfiguration
            .uri
            .queryParameters['volet'],
        'e1',
      );
      // Fermer (Echap) : l'adresse perd `volet`.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsNothing);
      expect(
        _routeur(tester).routerDelegate.currentConfiguration.uri.queryParameters
            .containsKey('volet'),
        isFalse,
      );
      // Rouvrir, puis l'adresse revient sans volet (retour arriere).
      await tester.tap(find.byKey(ElevesPage.cleLigne('e2')));
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsOneWidget);
      _routeur(tester).go('/admin/eleves');
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Ouvrir le dossier » depuis le volet mene au dossier', (
      tester,
    ) async {
      await _monter(tester);
      await tester.tap(find.byKey(ElevesPage.cleLigne('e1')));
      await laisser(tester);
      await tester.tap(find.byKey(VoletEleve.cleOuvrirDossier));
      await laisser(tester);
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsOneWidget);
    });
  });

  group('captures LOT3B-ELEVES', skip: dossierCapture == null, () {
    for (final double largeur in <double>[320, 390, 1280, 1440]) {
      testWidgets('relance et vues a ${largeur.toInt()}', (tester) async {
        await _monter(
          tester,
          largeur: largeur,
          hauteur: largeur < 600 ? 844 : 900,
        );
        await _cocher(tester, 'e0');
        await _cocher(tester, 'e2');
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_relance_selection_${largeur.toInt()}')}',
        );
        await tester.tap(find.byKey(ElevesPage.cleRelancer));
        await laisser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_relance_avis_${largeur.toInt()}')}',
        );
        await tester.scrollUntilVisible(
          find.byKey(ElevesPage.cleLigne('e5')),
          200,
          scrollable: find
              .byWidgetPredicate(
                (Widget w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await laisser(tester);
        // Toucher la ligne a droite du nom : le centre d'une ligne de
        // telephone porte la puce de la famille, qui ouvre la famille.
        await tester.tapAt(
          tester.getTopLeft(find.byKey(ElevesPage.cleLigne('e5'))) +
              Offset(largeur < 600 ? largeur - 110 : 280, 22),
        );
        await laisser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_volet_relance_${largeur.toInt()}')}',
        );
        if (largeur < 600) {
          // Au telephone, la croix « Fermer » de la feuille du volet.
          await tester.tap(find.byKey(AppBottomSheet.cleFermer).last);
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        }
        await laisser(tester);
        // L'en-tete est sorti de la liste paresseuse : on remonte jusqu'a lui.
        await tester.scrollUntilVisible(
          find.byKey(ElevesPage.cleMesVues),
          -200,
          scrollable: find
              .byWidgetPredicate(
                (Widget w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await laisser(tester);
        await tester.tap(find.byKey(ElevesPage.cleMesVues));
        await laisser(tester);
        await tester.enterText(find.byKey(FeuilleVuesEleves.cleNom), _nomLong);
        await tester.tap(find.byKey(FeuilleVuesEleves.cleEnregistrer));
        await laisser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'lot3b_mes_vues_${largeur.toInt()}')}',
        );
      });
    }
  });
}
