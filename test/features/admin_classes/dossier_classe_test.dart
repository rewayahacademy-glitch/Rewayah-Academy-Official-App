// CL-E3 : le dossier d'une classe et les pages de geste (etude des classes,
// §4.3 ; maquette `classes.html`, ecrans « Dossier » et « Geste »). Ce que le
// test tient :
//   - le dossier lit `dossier_classe` : l'en-tete, les faits, les signaux avec
//     le geste de chacun, les eleves et leurs presences, l'enseignant, les
//     seances, le journal ; les cinq etats ; les droits (un bouton de geste
//     n'existe que si le serveur le permet) ;
//   - chaque geste est une PAGE : champs, apercu, motif, confirmation, une cle
//     d'idempotence par ouverture (la meme au rejeu), la phrase vraie d'un
//     refus, l'attente d'un geste sensible ;
//   - « Creer une classe » et « Placer un eleve » (moteur inverse).
// Donnees de test seulement : aucun nom reel.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/admin/service_plan_classe.dart'
    show etapeClasseProvider;
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/formulaires/motifs_proposes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_gestes_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show languesCoursProvider;
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;
import 'package:rewayah_academy/core/priere/lieu_priere.dart'
    show LectureCreneauPriere;
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart'
    show PortFuseauVu, portFuseauVuProvider;
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart'
    show FuseauVu;
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/admin_classes/dossier_classe_page.dart';
import 'package:rewayah_academy/features/admin_classes/geste/page_geste_classe.dart';
import 'package:rewayah_academy/features/priere_serveur/bloc_priere_classe.dart'
    show lectureClassePriereProvider;

import '../../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../../support/garde_interface.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_classes.dart';
import '../../support/gestion_eleves/faux_conseils.dart';
import '../../support/gestion_eleves/faux_dossier_classe.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/harnais.dart';
import '../../support/routes_classes_admin.dart';

class _Fuseaux implements PortFuseauVu {
  @override
  Future<FuseauVu?> lire(String fuseau) async =>
      FuseauVu.lire(<String, Object?>{
        'fuseau': fuseau,
        'decalage_secondes': 3600,
        'prochain_changement': null,
      });
}

class _Enseignants implements PortEnseignantsClasse {
  @override
  Future<List<EnseignantPropose>> pourClasse({
    required TypePublicGroupe public,
  }) async => const <EnseignantPropose>[
    EnseignantPropose(
      id: 'ens-nour',
      libelle: 'Nour Exemple',
      identifiant: 'TEACHER-N',
      genre: GenreEnseignant.homme,
      classesActives: 1,
      creneauxLibres: <Creneau>[
        Creneau(jour: 2, heure: 18, fuseau: 'Europe/Paris'),
      ],
      fuseauIana: 'Europe/Paris',
    ),
  ];
}

LigneClasse _classe({
  String id = 'c1',
  String nom = 'Al-Fajr',
  int effectif = 2,
  List<String> signaux = const <String>[],
  String? enseignant = 'Idrissa Kone',
  PhaseClasse phase = PhaseClasse.active,
  Map<String, int?> mesures = const <String, int?>{},
}) => ligneClasse(
  id,
  nom,
  genre: 'hommes',
  effectif: effectif,
  signaux: signaux,
  enseignant: enseignant,
  phase: phase,
  mesures: mesures,
  langue: 'Français',
  creneaux: const <CreneauLigneClasse>[
    CreneauLigneClasse(jour: 2, heure: 18, duree: 60),
    CreneauLigneClasse(jour: 4, heure: 18, duree: 60),
  ],
);

DossierClasse _dossier({
  LigneClasse? classe,
  DroitsDossierClasse? droits,
  List<SeanceDossierClasse> aReprogrammer = const <SeanceDossierClasse>[],
  List<SeanceDossierClasse> aVenir = const <SeanceDossierClasse>[],
  List<EleveDossierClasse>? eleves,
}) => dossierDeTest(
  classe ?? _classe(),
  eleves:
      eleves ??
      <EleveDossierClasse>[
        eleveDossier('e1', 'Mariam', 'Exemple'),
        eleveDossier('e2', 'Yacine', 'Exemple', presences: <String>[]),
      ],
  aReprogrammer: aReprogrammer,
  aVenir: aVenir,
  droits:
      droits ??
      const DroitsDossierClasse(
        placer: true,
        transferer: true,
        gerer: true,
        voirEleves: true,
      ),
  journal: const <LigneJournalClasse>[
    LigneJournalClasse(
      le: '2026-11-28T10:00:00Z',
      nature: 'changer_enseignant_classe',
      par: 'Direction T.',
      motif: 'Départ de l’enseignant',
    ),
  ],
);

class _Monture {
  _Monture({
    required this.dossier,
    required this.gestes,
    required this.placement,
  });

  final FauxDossierClasse dossier;
  final FauxGestesClasse gestes;
  final FauxPlacement placement;
}

Future<_Monture> _monter(
  WidgetTester tester, {
  String depart = '/admin/classes/c1',
  double largeur = 1440,
  double hauteur = 1800,
  FauxDossierClasse? dossier,
  CapacitesDirection? capacites,
  bool horsLigne = false,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FauxDossierClasse fd =
      dossier ??
      FauxDossierClasse(
        dossiers: <String, DossierClasse>{'c1': _dossier()},
        conseilles: <EleveConseilleClasse>[
          conseilleDeTest('n1', 'Aya', 'Test'),
          conseilleDeTest(
            'n2',
            'Bilal',
            'Test',
            bande: BandeConseil.neConvientPas,
            possible: false,
            raisons: const <RaisonConseil>[
              RaisonConseil(code: 'genre_incompatible', sens: 'bloque'),
            ],
          ),
        ],
      );
  final _Monture m = _Monture(
    dossier: fd,
    gestes: FauxGestesClasse(),
    placement: FauxPlacement(),
  );
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart,
      routes: routesClassesAdmin(),
      surcharges: <Override>[
        portDossierClasseProvider.overrideWithValue(fd),
        portGestesClasseProvider.overrideWithValue(m.gestes),
        portPlacementProvider.overrideWithValue(m.placement),
        portClassesProvider.overrideWithValue(
          FauxClasses(lignes: <LigneClasse>[_classe()]),
        ),
        portConseilsProvider.overrideWithValue(
          FauxConseils(
            const <Conseil>[],
            enseignants: <Conseil>[
              const Conseil(
                rang: 1,
                score: 90,
                conforme: true,
                bande: BandeConseil.conseille,
                raisons: <RaisonConseil>[
                  RaisonConseil(code: 'meme_langue', sens: 'plus'),
                ],
                cible: CibleEnseignant(
                  id: 'ens-nour',
                  prenom: 'Nour',
                  nom: 'Exemple',
                  classes: 1,
                ),
              ),
              const Conseil(
                rang: 2,
                score: 10,
                conforme: false,
                bande: BandeConseil.neConvientPas,
                raisons: <RaisonConseil>[
                  RaisonConseil(code: 'genre_incompatible', sens: 'bloque'),
                ],
                cible: CibleEnseignant(
                  id: 'ens-sana',
                  prenom: 'Sana',
                  nom: 'Exemple',
                ),
              ),
            ],
          ),
        ),
        capacitesDirectionProvider.overrideWith(
          (Ref _) => capacites ?? FauxCapacites.toutes().lire(),
        ),
        portPartagePedagogiqueProvider.overrideWithValue(
          FauxPartagePedagogique(),
        ),
        sansPersonneConnectee(),
        etapeClasseProvider.overrideWith((Ref ref, String id) async => null),
        lectureClassePriereProvider.overrideWith(
          (Ref ref, String id) async => const <LectureCreneauPriere>[],
        ),
        portFuseauVuProvider.overrideWithValue(_Fuseaux()),
        portEnseignantsClasseProvider.overrideWithValue(_Enseignants()),
        languesCoursProvider.overrideWith(
          (Ref _) async => const <LangueCours>[
            LangueCours(code: 'francais', nom: 'Français'),
            LangueCours(code: 'peul', nom: 'Peul'),
          ],
        ),
        if (horsLigne)
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return m;
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Finder _cle(String k) => find.byKey(ValueKey<String>(k));

void main() {
  final l = t.ge.classes.geste;
  final d = t.ge.classes.dossier;

  group('le dossier', () {
    testWidgets('montre l’en-tete, les signaux et leur geste, les eleves, le '
        'journal ; un seul bouton plein', (WidgetTester tester) async {
      final FauxDossierClasse fd = FauxDossierClasse(
        dossiers: <String, DossierClasse>{
          'c1': _dossier(
            classe: _classe(
              signaux: <String>['seances_a_reprogrammer', 'sous_minimum'],
              mesures: const <String, int?>{'seancesAReprogrammer': 1},
            ),
            aReprogrammer: const <SeanceDossierClasse>[
              SeanceDossierClasse(
                id: 'r1',
                debut: '2026-11-25T17:00:00Z',
                depuis: '2026-11-25T18:00:00Z',
              ),
            ],
          ),
        },
      );
      await _monter(tester, dossier: fd);
      expect(find.byKey(DossierClassePage.clePage), findsOneWidget);
      expect(find.text('Al-Fajr'), findsWidgets);
      expect(find.text(d.signal.titre), findsOneWidget);
      // Chaque signal montre le geste qui le traite.
      expect(_cle('signal-seances_a_reprogrammer'), findsOneWidget);
      expect(_cle('signal-sous_minimum'), findsOneWidget);
      expect(find.byKey(DossierClassePage.clePlacer), findsOneWidget);
      expect(find.textContaining('Mariam', findRichText: true), findsWidgets);
      expect(find.text('Direction T.', findRichText: true), findsNothing);
      expect(find.textContaining('Direction T.'), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans droit de gerer ni de placer : aucun bouton de geste', (
      WidgetTester tester,
    ) async {
      final FauxDossierClasse fd = FauxDossierClasse(
        dossiers: <String, DossierClasse>{
          'c1': _dossier(
            classe: _classe(signaux: <String>['sous_minimum']),
            droits: const DroitsDossierClasse(voirEleves: true),
          ),
        },
      );
      await _monter(tester, dossier: fd);
      expect(find.byKey(DossierClassePage.clePlacer), findsNothing);
      expect(_cle('dossier-fermer'), findsNothing);
      expect(_cle('dossier-regler'), findsNothing);
      expect(_cle('dossier-changer-enseignant'), findsNothing);
      expect(_cle('signal-sous_minimum'), findsNothing);
    });

    testWidgets('chargement : le squelette, pas de contenu', (
      WidgetTester tester,
    ) async {
      final FauxDossierClasse fd = FauxDossierClasse(
        dossiers: <String, DossierClasse>{'c1': _dossier()},
      )..attente = Completer<void>();
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteRoutant(
          depart: '/admin/classes/c1',
          routes: routesClassesAdmin(),
          surcharges: <Override>[
            portDossierClasseProvider.overrideWithValue(fd),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(DossierClassePage.clePlacer), findsNothing);
      expect(find.text(d.erreur), findsNothing);
    });

    testWidgets('erreur : une phrase et « Reessayer » ; classe inconnue : '
        'une phrase et le retour', (WidgetTester tester) async {
      final FauxDossierClasse fd = FauxDossierClasse()
        ..erreur = Exception('muet');
      await _monter(tester, dossier: fd);
      expect(find.text(d.erreur), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsOneWidget);
      fd.erreur = null;
      await _toucher(tester, find.text(t.commun.reessayer));
      expect(find.text(d.introuvable), findsOneWidget);
    });

    testWidgets('classe vide : le dossier le dit, les eleves conseilles '
        'se lisent', (WidgetTester tester) async {
      final FauxDossierClasse fd = FauxDossierClasse(
        dossiers: <String, DossierClasse>{
          'c1': _dossier(
            classe: _classe(effectif: 0, signaux: <String>['vide']),
            eleves: const <EleveDossierClasse>[],
          ),
        },
        conseilles: <EleveConseilleClasse>[
          conseilleDeTest('n1', 'Aya', 'Test'),
        ],
      );
      await _monter(tester, dossier: fd);
      expect(find.text(d.eleves.aucun), findsOneWidget);
      expect(_cle('conseille-placer-n1'), findsOneWidget);
    });

    testWidgets('hors ligne : aucun bouton de geste', (
      WidgetTester tester,
    ) async {
      await _monter(tester, horsLigne: true);
      expect(find.byKey(DossierClassePage.clePlacer), findsNothing);
      expect(_cle('dossier-fermer'), findsNothing);
    });

    for (final double w in <double>[390, 1280, 1440]) {
      testWidgets('sans debordement a $w', (WidgetTester tester) async {
        await _monter(tester, largeur: w, hauteur: 2600);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('arabe de droite a gauche, sombre : aucun debordement', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteRoutant(
          depart: '/admin/classes/c1',
          routes: routesClassesAdmin(),
          direction: TextDirection.rtl,
          themeMode: ThemeMode.dark,
          surcharges: <Override>[
            portDossierClasseProvider.overrideWithValue(
              FauxDossierClasse(
                dossiers: <String, DossierClasse>{'c1': _dossier()},
              ),
            ),
            portGestesClasseProvider.overrideWithValue(FauxGestesClasse()),
            portPartagePedagogiqueProvider.overrideWithValue(
              FauxPartagePedagogique(),
            ),
            sansPersonneConnectee(),
            etapeClasseProvider.overrideWith(
              (Ref ref, String id) async => null,
            ),
            lectureClassePriereProvider.overrideWith(
              (Ref ref, String id) async => const <LectureCreneauPriere>[],
            ),
            capacitesDirectionProvider.overrideWith(
              (Ref _) => FauxCapacites.toutes().lire(),
            ),
            portFuseauVuProvider.overrideWithValue(_Fuseaux()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('les pages de geste', () {
    testWidgets('changer d’enseignant : un candidat qui ne convient pas ne se '
        'choisit pas ; motif obligatoire ; une cle par ouverture, la meme '
        'au rejeu', (WidgetTester tester) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/enseignant',
      );
      expect(find.text(l.enseignant.champ), findsOneWidget);
      // Un enseignant qui ne convient pas : montre, mais pas choisissable.
      await tester.tap(_cle('enseignant-ens-sana'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.enseignant.choisir), findsOneWidget);
      expect(m.gestes.gestes, isEmpty);

      await _toucher(tester, _cle('enseignant-ens-nour'));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      // Le motif manque : rien ne part.
      expect(find.text(l.motifManque), findsOneWidget);
      expect(m.gestes.gestes, isEmpty);

      await _toucher(tester, find.text(l.enseignant.motifDepart));
      // Le serveur ne repond pas : rien n'est confirme.
      m.gestes.erreur = Exception('reseau');
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.byKey(PageGesteClasse.cleErreur), findsOneWidget);
      expect(find.text(l.nonConfirme), findsOneWidget);
      final Object? cle1 = m.gestes.gestes.single.params['cle'];
      // Le rejeu envoie la MEME cle : rien n'est fait deux fois.
      m.gestes.erreur = null;
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(m.gestes.gestes.length, 2);
      expect(m.gestes.gestes.last.params['cle'], cle1);
      expect(m.gestes.gestes.last.geste, 'changerEnseignant');
      expect(m.gestes.gestes.last.params['enseignant'], 'ens-nour');
      expect(m.gestes.gestes.last.params['motif'], l.enseignant.motifDepart);
    });

    testWidgets('un refus du serveur se dit en une phrase vraie, jamais le '
        'code', (WidgetTester tester) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/enseignant',
      );
      m.gestes.refus = const GesteRefuse('chevauchement');
      await _toucher(tester, _cle('enseignant-ens-nour'));
      await _toucher(tester, find.text(l.enseignant.motifDepart));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.refuse), findsOneWidget);
      expect(find.text(t.ge.codes.chevauchement), findsOneWidget);
      expect(find.textContaining('chevauchement'), findsNothing);
    });

    testWidgets('fermer : la nature, le motif et la case « j’ai compris » '
        'sont exiges ; l’attente se voit', (WidgetTester tester) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/fermer',
      );
      final Finder bouton = find.byKey(PageGesteClasse.cleConfirmer);
      await _toucher(tester, bouton);
      expect(find.text(l.fermer.choisir), findsOneWidget);
      await _toucher(tester, _cle('nature-fin'));
      await _toucher(tester, bouton);
      expect(find.text(l.motifManque), findsOneWidget);
      await _toucher(tester, find.text(MotifsProposes.clotureClasse().first));
      await _toucher(tester, bouton);
      expect(find.text(l.comprisManque), findsOneWidget);
      expect(m.gestes.gestes, isEmpty);
      await _toucher(tester, find.byKey(PageGesteClasse.cleCompris));
      // Attente : le bouton montre l'animation, le geste n'est pas double.
      m.gestes.attente = Completer<void>();
      await tester.ensureVisible(bouton);
      await tester.tap(bouton);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.widget<ActionPrincipale>(bouton).enCours, isTrue);
      await tester.tap(bouton, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(m.gestes.gestes.length, 1);
      m.gestes.attente!.complete();
      await tester.pumpAndSettle();
      expect(m.gestes.gestes.single.geste, 'fermer');
      expect(m.gestes.gestes.single.params['nature'], 'fin');
    });

    testWidgets('placer un eleve : les eleves conseilles ; celui que la porte '
        'refuserait ne se choisit pas ; le geste existant place', (
      WidgetTester tester,
    ) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/placer',
      );
      expect(_cle('eleve-n1'), findsOneWidget);
      expect(_cle('eleve-n2'), findsOneWidget);
      expect(
        find.textContaining(t.ge.moteurs.raisons.genre_incompatible),
        findsWidgets,
      );
      // Le premier eleve possible est deja retenu.
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(m.placement.gestes.single.geste, 'placer');
      expect(m.placement.gestes.single.params['eleve'], 'n1');
      expect(m.placement.gestes.single.params['classe'], 'c1');
    });

    testWidgets('regler : seuls les champs changes partent', (
      WidgetTester tester,
    ) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/regler',
      );
      // Rien n'a change : la page le dit, rien ne part.
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.regler.rienAChanger), findsOneWidget);
      expect(m.gestes.gestes, isEmpty);
      await tester.enterText(find.byType(EditableText).first, 'Al-Qamar');
      await tester.pumpAndSettle();
      await _toucher(tester, find.text(l.regler.motifCorrection));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(m.gestes.gestes.single.geste, 'regler');
      expect(m.gestes.gestes.single.params['changements'], <String, Object?>{
        'nom': 'Al-Qamar',
      });
    });

    testWidgets('creneaux : ajouter et retirer partent ensemble, jamais le '
        'dernier creneau', (WidgetTester tester) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/creneaux',
      );
      await _toucher(tester, find.text(l.creneaux.retirer).first);
      await _toucher(tester, find.text(l.creneaux.retirer).last);
      await _toucher(tester, find.text(l.creneaux.motifOrganisation));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.creneaux.dernier), findsOneWidget);
      expect(m.gestes.gestes, isEmpty);
      await _toucher(tester, find.text(l.creneaux.garder).last);
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(m.gestes.gestes.single.geste, 'modifierCreneaux');
      expect(
        (m.gestes.gestes.single.params['operations']! as List<Object?>).length,
        1,
      );
    });

    testWidgets('fixer la date : le motif est facultatif, la date part en '
        'instant', (WidgetTester tester) async {
      final FauxDossierClasse fd = FauxDossierClasse(
        dossiers: <String, DossierClasse>{
          'c1': _dossier(
            aReprogrammer: const <SeanceDossierClasse>[
              SeanceDossierClasse(
                id: 'r1',
                debut: '2026-11-25T17:00:00Z',
                depuis: '2026-11-25T18:00:00Z',
              ),
            ],
          ),
        },
      );
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/date?report=r1',
        dossier: fd,
      );
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(m.gestes.gestes.single.geste, 'fixerDate');
      expect(m.gestes.gestes.single.params['report'], 'r1');
      expect(m.gestes.gestes.single.params['debut'], isA<DateTime>());
      expect(m.gestes.gestes.single.params['motif'], isNull);
    });

    testWidgets('designer un remplacant : un seul circuit, le serveur '
        'revérifie', (WidgetTester tester) async {
      final FauxDossierClasse fd = FauxDossierClasse(
        dossiers: <String, DossierClasse>{
          'c1': _dossier(
            aVenir: const <SeanceDossierClasse>[
              SeanceDossierClasse(
                id: 's1',
                debut: '2027-01-05T17:00:00Z',
                etat: 'teacher_absent',
              ),
            ],
          ),
        },
      );
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/c1/remplacant?seance=s1',
        dossier: fd,
      );
      await _toucher(tester, _cle('remplacant-ens-nour'));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(m.gestes.gestes.single.geste, 'designerRemplacant');
      expect(m.gestes.gestes.single.params['seance'], 's1');
      expect(m.gestes.gestes.single.params['remplacant'], 'ens-nour');
    });

    testWidgets('creer une classe : les champs, l’apercu, puis le geste '
        'creer_classe d’origine « main »', (WidgetTester tester) async {
      final _Monture m = await _monter(
        tester,
        depart: '/admin/classes/nouvelle',
      );
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.creer.choisirLangue), findsOneWidget);
      await _toucher(tester, find.text('Français').first);
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.creer.choisirJour), findsOneWidget);
      await _toucher(tester, _cle('creer-jour-2'));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      expect(find.text(l.creer.choisirEnseignant), findsOneWidget);
      await _toucher(tester, _cle('enseignant-ens-nour'));
      await _toucher(tester, find.text(l.creer.motifFamilles));
      await _toucher(tester, find.byKey(PageGesteClasse.cleConfirmer));
      final GesteRecu g = m.gestes.gestes.single;
      expect(g.geste, 'creer');
      expect(g.params['origine'], 'main');
      final Map<String, Object?> donnees =
          g.params['donnees']! as Map<String, Object?>;
      expect(donnees['langue'], 'francais');
      expect(donnees['enseignant'], 'ens-nour');
      expect(donnees['type_public'], 'enfant');
      expect((donnees['creneaux']! as List<Object?>).length, 1);
    });
  });
}
