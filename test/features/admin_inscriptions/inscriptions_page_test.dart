// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : la page Inscriptions et le dossier
// d'une demande, codes contre les ports et leurs faux (aucun serveur).
//
// Ce que le test prouve : la liste et ses files ; la recherche transmise ; les
// etats chargement, vide, erreur ; la selection (case seulement avec une
// operation groupee permise, retiree par un filtre qui change) ; le dossier :
// un seul bouton plein, les gestes selon les capacites, « Accepter et placer »
// avec les classes conseillees, le succes partiel dit ligne par ligne, un
// refus du serveur en une phrase, la decision prise ailleurs ; l'e-mail porte
// le mot « e-mail » ; 390 et 1440, texte x2, LTR et RTL.
//
// Ce que le test ne prouve pas : le serveur (`lister_arrivees`,
// `accepter_et_placer`, `classes_conseillees` ne sont pas installes), ni la
// production.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/admin/sous_liens_coquille.dart';
import 'package:rewayah_academy/core/admission/port_admissions_direction.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart'
    show avisEphemereProvider;
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart'
    show AvisFlottant;
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_effectives.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart'
    show PhaseEleve;
import 'package:rewayah_academy/core/gestion_eleves/port_arrivees.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/format_cours.dart' show ChoixCours;
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/sous_navigation_domaine.dart';
import 'package:rewayah_academy/features/admin_inscriptions/dossier_inscription_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/inscriptions_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/libelles_inscriptions.dart'
    show choixDeLaDemande, libelleVue, phraseCode, phraseRefusAdmission;
import 'package:rewayah_academy/features/admin_inscriptions/panneau_ecrire_groupe.dart';
import 'package:rewayah_academy/features/selection_personnes/barre_choix.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/barre_choix.dart';
import '../../support/gestion_eleves/faux_arrivees.dart';
import '../../support/gestion_eleves/faux_compteurs.dart';
import '../../support/gestion_eleves/faux_conseils.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/harnais.dart' show attendreAvisEchec;
import '../../support/monter_recrutement.dart';

/// Un faux des gestes d'admission existants (accepter, refuser...).
class _PortAdmissions implements PortAdmissionsDirection {
  final List<String> gestes = <String>[];
  Exception? erreurGeste;

  Future<void> _geste(String g) {
    gestes.add(g);
    return erreurGeste == null
        ? Future<void>.value()
        : Future<void>.error(erreurGeste!);
  }

  @override
  Future<PageAdmissions> lister(
    PopulationAdmission population, {
    String? recherche,
    int page = 1,
  }) => throw UnimplementedError('la page lit PortArrivees');

  @override
  Future<void> accepter(DemandeAdmission d, {required String cle}) =>
      _geste('accepter:${d.id}');

  @override
  Future<void> refuser(
    DemandeAdmission d, {
    required String motif,
    required String modele,
    required String cle,
  }) => _geste('refuser:${d.id}:$modele');

  @override
  Future<void> annulerRefus(
    DemandeAdmission d, {
    required String motif,
    required String cle,
  }) => _geste('annulerRefus:${d.id}');

  @override
  Future<void> annulerAcceptation(
    DemandeAdmission d, {
    required String motif,
    required String cle,
  }) => _geste('annulerAcceptation:${d.id}');

  @override
  Future<void> demanderPrecisions(
    DemandeAdmission d, {
    required String message,
    required String cle,
  }) => _geste('precisions:${d.id}');

  @override
  Future<void> contacter(
    DemandeAdmission d, {
    required String sujet,
    required String message,
    required String cle,
  }) => _geste('contacter:${d.id}:$sujet');
}

/// LOT 4 bis : un placement groupe par paquets de 50 ; le premier paquet
/// place tout, le second est refuse en entier ou leve une exception.
class _PlacementParPaquets extends FauxPlacement {
  _PlacementParPaquets({
    this.refusSecond,
    this.erreurSecond,
    this.refusPremier = false,
  });

  final String? refusSecond;
  final Exception? erreurSecond;

  /// LOT 4 quater : vrai, le dernier eleve du premier paquet est refuse.
  final bool refusPremier;
  final List<int> tailles = <int>[];

  @override
  Future<ResultatPlacements> placerPlusieurs(
    List<PlacementEleve> placements, {
    required String motif,
    required String cle,
  }) async {
    tailles.add(placements.length);
    if (tailles.length == 1) {
      final int refuses = refusPremier ? 1 : 0;
      return ResultatPlacements(
        ok: true,
        code: refusPremier ? 'fait_partiel' : 'fait',
        places: placements.length - refuses,
        refuses: refuses,
        lignes: <LignePlacement>[
          for (int i = 0; i < placements.length; i++)
            refusPremier && i == placements.length - 1
                ? LignePlacement(
                    ok: false,
                    code: 'photo_manquante',
                    eleve: placements[i].eleve,
                  )
                : LignePlacement(
                    ok: true,
                    code: 'fait',
                    eleve: placements[i].eleve,
                  ),
        ],
      );
    }
    if (erreurSecond != null) throw erreurSecond!;
    return ResultatPlacements(
      ok: false,
      code: refusSecond!,
      lignes: const <LignePlacement>[],
    );
  }
}

class _Banc {
  _Banc({
    List<LigneArrivee>? lignes,
    this.capacites = capacitesToutes,
    List<Conseil>? classes,
    FauxPlacement? placement,
  }) : arrivees = FauxArrivees(lignes ?? <LigneArrivee>[ligneArriveeDeTest()]),
       placement = placement ?? FauxPlacement(),
       conseils = FauxConseils(classes ?? <Conseil>[conseilClasseDeTest()]),
       admissions = _PortAdmissions();

  final FauxArrivees arrivees;
  final FauxPlacement placement;
  final FauxConseils conseils;
  final _PortAdmissions admissions;
  final CapacitesDirection capacites;

  List<Override> get surcharges => <Override>[
    portArriveesProvider.overrideWithValue(arrivees),
    portPlacementProvider.overrideWithValue(placement),
    portConseilsProvider.overrideWithValue(conseils),
    portAdmissionsDirectionProvider.overrideWithValue(admissions),
    portCompteursProvider.overrideWithValue(
      FauxCompteurs(const CompteursGestion(aDecider: 3, aCompleter: 1)),
    ),
    capacitesDirectionProvider.overrideWith((Ref _) async => capacites),
    // La demande a un numero WhatsApp lisible : jamais le reseau.
  ];
}

Future<void> _monterListe(
  WidgetTester tester,
  _Banc banc, {
  double largeur = 390,
  double hauteur = 3000,
  double echelle = 1,
  TextDirection? direction,
  bool horsLigne = false,
  VueArrivees vue = VueArrivees.aDecider,
  bool avis = false,
}) => monterRecrutement(
  tester,
  chemin: '/admin/inscriptions',
  // Des 600 points le panneau porte deja les pages du domaine : la page ne
  // repete pas sa sous-navigation (comme dans la coquille).
  ecran: (_) => largeur >= 600
      ? SousLiensCoquille(
          chemins: <String>{
            for (final SousLien l in ongletsDuDomaine(
              AdminDomaine.inscriptions,
            ))
              l.chemin,
          },
          child: InscriptionsPage(vue: vue),
        )
      : SousNavigationCoquille(
          domaines: sousLiensAdmin(),
          chemin: RoutesGestionEleves.inscriptionsVue(vue.code),
          child: InscriptionsPage(vue: vue),
        ),
  autres: <String>['/admin/inscriptions/:reference'],
  surcharges: banc.surcharges,
  largeur: largeur,
  hauteur: hauteur,
  echelle: echelle,
  direction: direction,
  horsLigne: horsLigne,
  avis: avis,
);

Future<void> _monterDossier(
  WidgetTester tester,
  _Banc banc, {
  String reference = 'CAND-00001',
  double largeur = 1440,
  double hauteur = 1200,
  double echelle = 1,
  TextDirection? direction,
  bool avis = false,
}) => monterRecrutement(
  tester,
  chemin: '/admin/inscriptions/$reference',
  ecran: (_) => DossierInscriptionPage(reference: reference),
  autres: <String>['/admin/inscriptions'],
  surcharges: banc.surcharges,
  largeur: largeur,
  hauteur: hauteur,
  echelle: echelle,
  direction: direction,
  avis: avis,
);

/// La liste ET le vrai dossier, comme en production : le dossier s'ouvre par
/// `push` par-dessus la liste, qui reste montee dessous.
Future<void> _monterListeEtDossier(
  WidgetTester tester,
  _Banc banc, {
  required double largeur,
  required double hauteur,
  TextDirection? direction,
}) => monterRecrutement(
  tester,
  chemin: '/admin/inscriptions',
  ecran: (_) => largeur >= 600
      ? SousLiensCoquille(
          chemins: <String>{
            for (final SousLien l in ongletsDuDomaine(
              AdminDomaine.inscriptions,
            ))
              l.chemin,
          },
          child: const InscriptionsPage(vue: VueArrivees.aDecider),
        )
      : SousNavigationCoquille(
          domaines: sousLiensAdmin(),
          chemin: RoutesGestionEleves.inscriptionsVue(
            VueArrivees.aDecider.code,
          ),
          child: const InscriptionsPage(vue: VueArrivees.aDecider),
        ),
  routes: <RouteBase>[
    GoRoute(
      path: '/admin/inscriptions/:reference',
      builder: (BuildContext _, GoRouterState etat) => DossierInscriptionPage(
        reference: etat.pathParameters['reference'] ?? '',
      ),
    ),
  ],
  surcharges: banc.surcharges,
  largeur: largeur,
  hauteur: hauteur,
  direction: direction,
  avis: true,
);

/// Ouvre le dossier par-dessus la liste (comme `InscriptionsPage._ouvrir`)
/// et pose un avis.
Future<void> _dossierEtAvis(WidgetTester tester) async {
  unawaited(
    GoRouter.of(tester.element(find.byType(InscriptionsPage)))
        .push<void>('/admin/inscriptions/CAND-00001'),
  );
  await laisser(tester, fois: 12);
  expect(find.byType(DossierInscriptionPage), findsOneWidget);
  ProviderScope.containerOf(tester.element(find.byType(DossierInscriptionPage)))
      .read(avisEphemereProvider.notifier)
      .dire(t.com.messages.direct.nouveau);
  await laisser(tester, fois: 8);
}

Future<void> _toucher(WidgetTester tester, String cle) async {
  final Finder f = find.byKey(ValueKey<String>(cle));
  // Au telephone, une action de la barre des cases est dans son menu.
  if (cle.startsWith('inscriptions-selection-')) {
    return toucherActionDeLaBarre(
      tester,
      ValueKey<String>(cle),
      cle.endsWith('placer')
          ? t.choisir.actions.classe
          : t.choisir.actions.ecrire,
    );
  }
  await tester.ensureVisible(f);
  await tester.tap(f);
  await laisser(tester);
}

/// Une demande acceptee de [n] eleves sans classe (prenoms inventes).
LigneArrivee _uneDemande(int n) {
  const List<String> prenoms = <String>['Yasmine', 'Adam', 'Sara'];
  return ligneArriveeDeTest(
    vue: 'acceptees',
    apprenants: <ApprenantArrivee>[
      for (int i = 1; i <= n; i++)
        ApprenantArrivee(
          id: 'd1-a$i',
          eleveId: 'e$i',
          phase: PhaseEleve.accepteSansClasse,
          photo: true,
          detail: ApprenantAdmission(
            prenom: i <= prenoms.length ? prenoms[i - 1] : 'Eleve $i',
            titulaire: false,
            age: 9,
            genre: 'female',
            langue: 'fr',
          ),
        ),
    ],
  );
}

/// Trois eleves : deux places, un refuse (photo manquante).
const ResultatPlacements _deuxPlacesUnRefuse = ResultatPlacements(
  ok: true,
  code: 'fait_partiel',
  places: 2,
  refuses: 1,
  lignes: <LignePlacement>[
    LignePlacement(ok: true, code: 'fait', eleve: 'e1'),
    LignePlacement(ok: true, code: 'fait', eleve: 'e2'),
    LignePlacement(ok: false, code: 'photo_manquante', eleve: 'e3'),
  ],
);

/// Monte la file Acceptees avec la couche des avis, retient la demande et
/// lance le placement groupe (captures).
Future<void> _placerGroupeCapture(
  WidgetTester tester,
  LigneArrivee demande,
  ResultatPlacements resultat,
  double largeur,
  double hauteur, {
  TextDirection? direction,
}) async {
  final _Banc banc = _Banc(lignes: <LigneArrivee>[demande]);
  banc.placement.resultat = resultat;
  await _monterListe(
    tester,
    banc,
    largeur: largeur,
    hauteur: hauteur,
    vue: VueArrivees.acceptees,
    direction: direction,
    avis: true,
  );
  await tester.tap(find.byType(CaseACocher).last);
  await laisser(tester);
  await _toucher(tester, 'inscriptions-selection-placer');
  await _toucher(tester, 'groupe-placer');
}

void main() {
  final i = t.ge.inscriptions;

  group('liste', () {
    testWidgets('une demande : nom, reference, apprenant, etat', (
      tester,
    ) async {
      await _monterListe(tester, _Banc());
      expect(find.text('Famille Exemple'), findsWidgets);
      expect(find.textContaining('CAND-00001'), findsWidgets);
      expect(find.textContaining('Yasmine'), findsWidgets);
      expect(find.text(i.etats.aDecider), findsWidgets);
    });

    group('le choix du cours, dans la liste et au dossier', () {
      LigneArrivee ligne(List<ChoixCours?> choix) => ligneArriveeDeTest(
        apprenants: <ApprenantArrivee>[
          for (final (int n, ChoixCours? c) in choix.indexed)
            ApprenantArrivee(
              id: 'a$n',
              detail: ApprenantAdmission(
                prenom: const <String>['Yasmine', 'Bilal'][n],
                titulaire: false,
                age: 9,
                choixCours: c,
              ),
            ),
        ],
      );
      final d = t.choixCours.direction;

      test('une phrase si tous ont le meme, sinon une par prenom', () {
        expect(
          choixDeLaDemande(ligne(<ChoixCours?>[ChoixCours.aucun])),
          d.aucun,
        );
        expect(
          choixDeLaDemande(
            ligne(<ChoixCours?>[ChoixCours.classe, ChoixCours.classe]),
          ),
          d.classe,
        );
        final String deux = choixDeLaDemande(
          ligne(<ChoixCours?>[ChoixCours.classe, ChoixCours.individuel]),
        );
        expect(deux, contains('Yasmine'));
        expect(deux, contains(d.classe));
        expect(deux, contains(d.individuel));
        expect(choixDeLaDemande(ligne(<ChoixCours?>[null])), isEmpty);
      });

      test('rien quand l eleve est en classe ou parti, ni sur une demande '
          'refusee ou retiree', () {
        LigneArrivee cas(
          ChoixCours choix, {
          PhaseEleve? phase,
          String? issue,
        }) => ligneArriveeDeTest(
          issue: issue ?? 'en_cours',
          apprenants: <ApprenantArrivee>[
            ApprenantArrivee(
              id: 'a0',
              phase: phase,
              detail: ApprenantAdmission(
                prenom: 'Yasmine',
                titulaire: false,
                age: 9,
                choixCours: choix,
              ),
            ),
          ],
        );
        void dit(LigneArrivee l, String? phrase) {
          expect(choixDeLaDemande(l), phrase ?? '');
          expect(
            l.aDemande().apprenants.single.choixCours == null,
            phrase == null,
          );
        }

        for (final ChoixCours c in ChoixCours.values) {
          dit(cas(c, phase: PhaseEleve.enClasse), null);
          dit(cas(c, phase: PhaseEleve.parti), null);
          dit(cas(c, issue: 'refusee'), null);
          dit(cas(c, issue: 'retiree'), null);
        }
        dit(
          cas(ChoixCours.aucun, phase: PhaseEleve.accepteSansClasse),
          d.aucun,
        );
        dit(cas(ChoixCours.classe), d.classe);
      });

      for (final double largeur in <double>[390, 1440]) {
        testWidgets('${largeur.toInt()} : la liste', (tester) async {
          await _monterListe(
            tester,
            _Banc(
              lignes: <LigneArrivee>[
                ligne(<ChoixCours?>[ChoixCours.aucun]),
              ],
            ),
            largeur: largeur,
          );
          expect(tester.takeException(), isNull);
          expect(find.textContaining(d.aucun), findsOneWidget);
        });
      }

      testWidgets('le dossier de la demande', (tester) async {
        await _monterDossier(
          tester,
          _Banc(
            lignes: <LigneArrivee>[
              ligne(<ChoixCours?>[ChoixCours.individuel]),
            ],
          ),
        );
        expect(find.textContaining(d.individuel), findsOneWidget);
      });
    });

    testWidgets('le nombre d une file n est jamais « (n) » dans le texte', (
      tester,
    ) async {
      // Le nombre est une pastille du selecteur ; le rendu avec les vraies
      // polices est dans les captures R3.
      await _monterListe(tester, _Banc(), largeur: 1440, hauteur: 900);
      expect(find.textContaining('('), findsNothing);
    });

    testWidgets('changer de file relit le serveur avec cette file', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      await _monterListe(tester, banc, largeur: 1440, hauteur: 900);
      // Avec la police de test (carres), sept files ne tiennent pas en ligne :
      // le selecteur est alors un menu.
      if (find.text(i.vues.refusees).evaluate().isEmpty) {
        await tester.tap(find.text(i.vues.aDecider).first);
        await laisser(tester);
      }
      await tester.tap(find.text(i.vues.refusees));
      await laisser(tester);
      expect(banc.arrivees.lectures.last.vue, VueArrivees.refusees);
    });

    testWidgets('la recherche part au serveur apres un court delai', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      await _monterListe(tester, banc);
      await tester.enterText(find.byType(TextField).first, 'Zzz');
      await laisser(tester);
      expect(banc.arrivees.lectures.last.recherche, 'Zzz');
      expect(find.text(i.videRecherche), findsOneWidget);
    });

    testWidgets(
      'recherche : la page d\u2019avant reste, le champ aussi, 500 ms',
      (tester) async {
        final _Banc banc = _Banc();
        await _monterListe(tester, banc);
        await laisser(tester);
        final Finder champ = find.byKey(InscriptionsPage.cleRecherche);
        await tester.showKeyboard(champ);
        final Element avant = tester.element(champ);
        final FocusNode? noeud = FocusManager.instance.primaryFocus;
        final int lecturesAvant = banc.arrivees.lectures.length;
        banc.arrivees.retenue = Completer<void>();
        await tester.enterText(champ, 'ab');
        await tester.pump(const Duration(milliseconds: 300));
        expect(banc.arrivees.lectures.length, lecturesAvant);
        await tester.pump(const Duration(milliseconds: 400));
        expect(banc.arrivees.lectures.last.recherche, 'ab');
        expect(find.byType(Skeleton), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('barre-rechargement')),
          findsOneWidget,
        );
        expect(tester.element(champ), same(avant));
        expect(FocusManager.instance.primaryFocus, same(noeud));
        banc.arrivees.retenue!.complete();
        await laisser(tester);
        expect(tester.element(champ), same(avant));
      },
    );

    testWidgets('chargement', (tester) async {
      final _Banc banc = _Banc();
      banc.arrivees.retenue = Completer<void>();
      await _monterListe(tester, banc);
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('vide : la phrase de la file', (tester) async {
      await _monterListe(tester, _Banc(lignes: <LigneArrivee>[]));
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(i.vide.aDecider), findsOneWidget);
    });

    testWidgets('erreur : Reessayer relit', (tester) async {
      final _Banc banc = _Banc();
      banc.arrivees.erreurLecture = Exception('panne');
      await _monterListe(tester, banc);
      expect(find.byType(EtatSysteme), findsOneWidget);
      expect(find.text(i.erreurLecture), findsOneWidget);
      banc.arrivees.erreurLecture = null;
      await tester.tap(find.text(t.commun.etats.actions.reessayer));
      await laisser(tester);
      expect(find.text('Famille Exemple'), findsWidgets);
    });
  });

  group('selection', () {
    testWidgets('sans operation groupee permise, aucune case', (tester) async {
      await _monterListe(
        tester,
        _Banc(
          capacites: CapacitesDirection(
            codes: <String>{CapaciteDirection.inscriptionsVoir.code},
          ),
        ),
        largeur: 1440,
        hauteur: 900,
      );
      expect(find.text('Famille Exemple'), findsWidgets);
      expect(find.byType(Checkbox), findsNothing);
    });
  });

  group('dossier', () {
    testWidgets('une demande a decider : un seul bouton plein, des liens', (
      tester,
    ) async {
      await _monterDossier(tester, _Banc());
      expect(find.text('Yasmine, 9 ans'), findsNothing); // dans les reponses
      expect(
        find.byKey(const ValueKey<String>('decision-accepter-placer')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('decision-accepter')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('decision-precisions')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('decision-ecrire')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('decision-refuser')),
        findsOneWidget,
      );
    });

    testWidgets(
      'sans le droit de decider : la demande se lit, rien ne se decide',
      (tester) async {
        await _monterDossier(
          tester,
          _Banc(
            capacites: CapacitesDirection(
              codes: <String>{
                CapaciteDirection.inscriptionsVoir.code,
                CapaciteDirection.inscriptionsContacter.code,
              },
            ),
          ),
        );
        expect(find.text(i.dossier.lectureSeule), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('decision-accepter')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('decision-refuser')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('decision-ecrire')),
          findsOneWidget,
        );
      },
    );

    testWidgets('accepter appelle le geste existant puis dit ce qui est fait', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      await _monterDossier(tester, banc);
      await _toucher(tester, 'decision-accepter');
      expect(banc.admissions.gestes, <String>['accepter:d1']);
      expect(find.text(i.gestes.fait(nom: 'Famille Exemple')), findsOneWidget);
    });

    testWidgets('accepter et placer : classes conseillees, choix, un geste', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      banc.placement.resultat = const ResultatPlacements(
        ok: true,
        code: 'fait',
        lignes: <LignePlacement>[],
      );
      await _monterDossier(tester, banc);
      await _toucher(tester, 'decision-accepter-placer');
      // La classe conseillee, son score, ses places et ses raisons.
      expect(find.text('Classe du soir'), findsOneWidget);
      expect(
        find.textContaining(t.ge.placement.scoreLigne(n: '87')),
        findsOneWidget,
      );
      expect(
        find.textContaining(t.ge.moteurs.raisons.meme_langue),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('classe-c1')));
      await laisser(tester);
      await _toucher(tester, 'decision-placement-confirmer');
      expect(banc.placement.gestes.single.geste, 'accepterEtPlacer');
      expect(
        (banc.placement.gestes.single.params['placements']! as List<Object?>)
            .single,
        <String, Object?>{'apprenant': 'd1-a1', 'classe': 'c1'},
      );
    });

    testWidgets(
      'succes partiel : l acceptation est faite, la raison est dite',
      (tester) async {
        final _Banc banc = _Banc();
        banc.placement.resultat = const ResultatPlacements(
          ok: true,
          code: 'fait_partiel',
          places: 0,
          refuses: 1,
          lignes: <LignePlacement>[
            LignePlacement(
              ok: false,
              code: 'photo_manquante',
              apprenant: 'd1-a1',
              raisons: <String>['photo_manquante'],
            ),
          ],
        );
        await _monterDossier(tester, banc);
        await _toucher(tester, 'decision-accepter-placer');
        await tester.tap(find.byKey(const ValueKey<String>('classe-c1')));
        await laisser(tester);
        await _toucher(tester, 'decision-placement-confirmer');
        expect(
          find.byKey(const ValueKey<String>('decision-resultat')),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            phraseDuCode(t, 'photo_manquante', const <String, Object?>{}),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('la decision prise ailleurs : le serveur le dit, avec qui', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      banc.placement.erreurGeste = const GesteRefuse(
        'deja_decide',
        <String, Object?>{'par': 'Awa B.', 'le': '2026-11-29T10:00:00Z'},
      );
      await _monterDossier(tester, banc);
      await _toucher(tester, 'decision-accepter-placer');
      await tester.tap(find.byKey(const ValueKey<String>('classe-c1')));
      await laisser(tester);
      await _toucher(tester, 'decision-placement-confirmer');
      expect(find.textContaining('Awa B.'), findsOneWidget);
    });

    testWidgets('l e-mail se nomme « e-mail » (C9)', (tester) async {
      await _monterDossier(tester, _Banc());
      await _toucher(tester, 'decision-ecrire');
      expect(find.text(i.ecrire.envoyer), findsOneWidget);
      expect(i.ecrire.envoyer.contains('mail'), isTrue);
      expect(i.ecrire.titre(nom: 'Famille Exemple').contains('mail'), isTrue);
    });

    testWidgets('la demande n est plus dans la file : phrase et retour', (
      tester,
    ) async {
      await _monterDossier(tester, _Banc(lignes: <LigneArrivee>[]));
      expect(find.text(i.dossier.introuvable), findsOneWidget);
    });
  });

  // La nature d'un retour vient de l'appelant, selon le code rendu ; un refus,
  // meme partiel, ou une decision prise ailleurs n'est jamais montre avec la
  // coche d'une reussite.
  group('LOT 4 : un echec n est jamais une reussite', () {
    LigneArrivee aPlacer() => ligneArriveeDeTest(
      vue: 'acceptees',
      apprenants: <ApprenantArrivee>[
        const ApprenantArrivee(
          id: 'd1-a1',
          eleveId: 'e1',
          phase: PhaseEleve.accepteSansClasse,
          photo: true,
          detail: ApprenantAdmission(
            prenom: 'Yasmine',
            titulaire: false,
            age: 9,
            genre: 'female',
            langue: 'fr',
          ),
        ),
      ],
    );

    Future<void> retenirPremiere(WidgetTester tester) async {
      await tester.tap(find.byType(CaseACocher).last);
      await laisser(tester);
    }

    testWidgets('liste, placer : aucun eleve place est un echec', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[aPlacer()]);
      banc.placement.resultat = const ResultatPlacements(
        ok: false,
        code: 'aucun_place',
        refuses: 1,
        lignes: <LignePlacement>[
          LignePlacement(ok: false, code: 'photo_manquante', eleve: 'e1'),
        ],
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      await _toucher(tester, 'groupe-terminer');
      attendreAvisEchec(
        tester,
        phraseCode('aucun_place', const <String, Object?>{
          'places': 0,
          'refuses': 1,
        }),
      );
    });

    // LOT 4 bis : un refus du geste entier revient en reponse, sans aucune
    // ligne ; l'ecran dit l'erreur, jamais « C'est fait. ».
    testWidgets('liste, placer : un refus du geste entier est une erreur', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[aPlacer()]);
      banc.placement.resultat = const ResultatPlacements(
        ok: false,
        code: 'cle_deja_utilisee',
        lignes: <LignePlacement>[],
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      expect(find.text(phraseCode('cle_deja_utilisee')), findsOneWidget);
      expect(find.text(phraseCode('fait')), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('groupe-resultat')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('groupe-placer')),
        findsOneWidget,
      );
    });

    // Le second s'arrete : les placements du premier restent dits, la raison de
    // l'arret aussi, un echec ; « Fermer » relit la liste.
    LigneArrivee cinquanteEtUn() => ligneArriveeDeTest(
      vue: 'acceptees',
      apprenants: <ApprenantArrivee>[
        for (int i = 1; i <= 51; i++)
          ApprenantArrivee(
            id: 'd1-a$i',
            eleveId: 'e$i',
            phase: PhaseEleve.accepteSansClasse,
            photo: true,
            detail: ApprenantAdmission(
              prenom: 'Eleve $i',
              titulaire: false,
              age: 9,
              genre: 'female',
              langue: 'fr',
            ),
          ),
      ],
    );

    // Un refus du paquet entier dit « Refuse avec le paquet », jamais « Pas
    // envoye » (ses eleves sont partis).
    for (final (
          String nom,
          _PlacementParPaquets Function() faux,
          String raison,
          bool inconnu,
        )
        in <(String, _PlacementParPaquets Function(), String, bool)>[
          (
            'refuse en entier',
            () => _PlacementParPaquets(refusSecond: 'cle_deja_utilisee'),
            phraseCode('cle_deja_utilisee'),
            false,
          ),
          (
            'leve une exception',
            () => _PlacementParPaquets(erreurSecond: Exception('panne')),
            t.admissions.erreur,
            true,
          ),
        ]) {
      testWidgets('liste, placer 51 : le second paquet $nom', (tester) async {
        final _PlacementParPaquets placement = faux();
        final _Banc banc = _Banc(
          lignes: <LigneArrivee>[cinquanteEtUn()],
          placement: placement,
        );
        await _monterListe(
          tester,
          banc,
          largeur: 1440,
          hauteur: 1400,
          vue: VueArrivees.acceptees,
          avis: true,
        );
        await retenirPremiere(tester);
        await _toucher(tester, 'inscriptions-selection-placer');
        await _toucher(tester, 'groupe-placer');
        expect(placement.tailles, <int>[50, 1]);
        // LOT 4 quater : le bilan dit exactement ce qui s'est passe : 50
        // places, 1 non envoye, jamais « Refuses : 0 ».
        final p = t.ge.placement;
        final String bilan = <String>[
          p.arretTete(places: 50),
          if (inconnu)
            p.arretInconnus(inconnus: 1)
          else
            p.arretRefusesPaquet(refusesPaquet: 1),
        ].join(' ');
        final String? lu = tester
            .widget<Text>(find.byKey(const ValueKey<String>('groupe-resultat')))
            .data;
        expect(lu, bilan);
        expect(
          lu,
          isNot(
            contains(
              phraseCode('fait_partiel_groupe', const <String, Object?>{
                'places': 50,
                'refuses': 0,
              }),
            ),
          ),
        );
        expect(lu, isNot(contains('Refusés')));
        // Apres une exception, la phrase generique (« Le geste n'a pas
        // abouti ») affirmerait un echec inconnu : aucune raison n'est dite.
        final String? raisonDite = inconnu
            ? null
            : t.ge.placement.raisonArret(phrase: raison);
        expect(
          find
              .byKey(const ValueKey<String>('groupe-arret'))
              .evaluate()
              .map((Element e) => (e.widget as Text).data)
              .toList(),
          <String?>[?raisonDite],
        );
        // Les placements du premier paquet restent dits.
        expect(
          find.textContaining(phraseCode('fait'), findRichText: true),
          findsNWidgets(50),
        );
        // Le 51e est nomme sur sa ligne : « Refuse avec le paquet » apres
        // un refus du paquet entier, « Resultat inconnu » apres une
        // exception ; jamais « Pas envoye » : il est parti.
        final String cle51 = inconnu
            ? 'groupe-inconnu-e51'
            : 'groupe-refuse-paquet-e51';
        expect(
          tester.widget<Text>(find.byKey(ValueKey<String>(cle51))).data,
          'Eleve 51\u00a0: '
          '${inconnu ? p.resultatInconnu : p.resultatRefusPaquet}',
        );
        expect(
          find.byKey(
            ValueKey<String>(
              inconnu ? 'groupe-refuse-paquet-e51' : 'groupe-inconnu-e51',
            ),
          ),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('groupe-pas-envoye-e51')),
          findsNothing,
        );
        expect(lu, isNot(contains(p.resultatPasEnvoye)));
        expect(find.textContaining(p.resultatPasEnvoye), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('groupe-pas-envoye-e50')),
          findsNothing,
        );
        final int lecturesAvant = banc.arrivees.lectures.length;
        await _toucher(tester, 'groupe-terminer');
        attendreAvisEchec(tester, <String>[bilan, ?raisonDite].join(' '));
        expect(banc.arrivees.lectures.length, greaterThan(lecturesAvant));
      });
    }

    // Les 51 non envoyes (le paquet arrete et celui d'apres) sont comptes et
    // nommes, jamais dits « Refuses : 0 ».
    testWidgets('liste, placer 101 : inconnus et non envoyes, nommes', (
      tester,
    ) async {
      final _PlacementParPaquets placement = _PlacementParPaquets(
        erreurSecond: Exception('panne'),
      );
      final _Banc banc = _Banc(
        lignes: <LigneArrivee>[_uneDemande(101)],
        placement: placement,
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      expect(placement.tailles, <int>[50, 50]);
      final p = t.ge.placement;
      final String bilan =
          '${p.arretTete(places: 50)} ${p.arretInconnus(inconnus: 50)} '
          '${p.arretPasEnvoyes(restants: 1)}';
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('groupe-resultat')))
            .data,
        bilan,
      );
      // Le paquet en cours (e51 a e100) : resultat inconnu ; le suivant
      // (e101) n'est jamais parti.
      for (int i = 51; i <= 100; i++) {
        expect(
          find.byKey(ValueKey<String>('groupe-inconnu-e$i')),
          findsOneWidget,
          reason: 'e$i',
        );
      }
      expect(find.textContaining(p.resultatInconnu), findsNWidgets(50));
      expect(
        find.byKey(const ValueKey<String>('groupe-pas-envoye-e101')),
        findsOneWidget,
      );
      expect(find.textContaining(p.resultatPasEnvoye), findsNWidgets(1));
      // Aucune raison generique : elle affirmerait un echec inconnu.
      expect(find.byKey(const ValueKey<String>('groupe-arret')), findsNothing);
      // A la fermeture, la liste est relue.
      final int lecturesAvant = banc.arrivees.lectures.length;
      await _toucher(tester, 'groupe-terminer');
      attendreAvisEchec(tester, bilan);
      expect(banc.arrivees.lectures.length, greaterThan(lecturesAvant));
    });

    // 101 eleves, le deuxieme paquet refuse en entier. Ses 50 eleves sont «
    // Refuses avec le paquet » ; le 101e, jamais parti, reste « Pas envoye ».
    // Les deux se lisent distinctement, et aucun n'est « Resultat inconnu ».
    testWidgets('liste, placer 101 : refuses avec le paquet et non envoyes, '
        'distincts', (tester) async {
      final _PlacementParPaquets placement = _PlacementParPaquets(
        refusSecond: 'cle_deja_utilisee',
      );
      final _Banc banc = _Banc(
        lignes: <LigneArrivee>[_uneDemande(101)],
        placement: placement,
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      expect(placement.tailles, <int>[50, 50]);
      final p = t.ge.placement;
      final String bilan =
          '${p.arretTete(places: 50)} '
          '${p.arretRefusesPaquet(refusesPaquet: 50)} '
          '${p.arretPasEnvoyes(restants: 1)}';
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('groupe-resultat')))
            .data,
        bilan,
      );
      for (int i = 51; i <= 100; i++) {
        expect(
          find.byKey(ValueKey<String>('groupe-refuse-paquet-e$i')),
          findsOneWidget,
          reason: 'e$i',
        );
      }
      expect(find.textContaining(p.resultatRefusPaquet), findsNWidgets(50));
      expect(
        find.byKey(const ValueKey<String>('groupe-pas-envoye-e101')),
        findsOneWidget,
      );
      expect(find.textContaining(p.resultatPasEnvoye), findsNWidgets(1));
      expect(find.textContaining(p.resultatInconnu), findsNothing);
      await _toucher(tester, 'groupe-terminer');
      attendreAvisEchec(
        tester,
        '$bilan ${p.raisonArret(phrase: phraseCode('cle_deja_utilisee'))}',
      );
    });

    // LOT 4 quater : des refus du premier paquet, puis un arret du second.
    // Le bilan compte les refus reels, puis le non envoye.
    testWidgets('liste, placer 51 : refus et arret ensemble', (tester) async {
      final _PlacementParPaquets placement = _PlacementParPaquets(
        refusPremier: true,
        refusSecond: 'cle_deja_utilisee',
      );
      final _Banc banc = _Banc(
        lignes: <LigneArrivee>[_uneDemande(51)],
        placement: placement,
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      final p = t.ge.placement;
      final String bilan =
          '${p.arretTete(places: 49)} ${p.arretRefuses(refuses: 1)} '
          '${p.arretRefusesPaquet(refusesPaquet: 1)}';
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('groupe-resultat')))
            .data,
        bilan,
      );
      expect(
        find.textContaining(
          p.resultatRefus(phrase: phraseCode('photo_manquante')),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('groupe-refuse-paquet-e51')),
        findsOneWidget,
      );
      expect(find.textContaining(p.resultatInconnu), findsNothing);
      await _toucher(tester, 'groupe-terminer');
      attendreAvisEchec(
        tester,
        '$bilan ${p.raisonArret(phrase: phraseCode('cle_deja_utilisee'))}',
      );
    });

    testWidgets('liste, placer 51 : le retour apres un placement ecrit relit', (
      tester,
    ) async {
      final _PlacementParPaquets placement = _PlacementParPaquets(
        refusSecond: 'cle_deja_utilisee',
      );
      final _Banc banc = _Banc(
        lignes: <LigneArrivee>[cinquanteEtUn()],
        placement: placement,
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      expect(
        find.byKey(const ValueKey<String>('groupe-resultat')),
        findsOneWidget,
      );
      final int lecturesAvant = banc.arrivees.lectures.length;
      await tester.ensureVisible(find.byType(DisqueRetour));
      await laisser(tester);
      await tester.tap(find.byType(DisqueRetour));
      await laisser(tester);
      expect(
        find.byKey(const ValueKey<String>('groupe-resultat')),
        findsNothing,
      );
      expect(banc.arrivees.lectures.length, greaterThan(lecturesAvant));
      // La selection d'avant est retiree : plus de « Placer N eleves ».
      expect(
        find.byKey(const ValueKey<String>('inscriptions-selection-placer')),
        findsNothing,
      );
    });

    testWidgets('liste, placer : le retour sans rien d ecrit garde le choix', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[aPlacer()]);
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      final int lecturesAvant = banc.arrivees.lectures.length;
      await tester.ensureVisible(find.byType(DisqueRetour));
      await laisser(tester);
      await tester.tap(find.byType(DisqueRetour));
      await laisser(tester);
      expect(banc.arrivees.lectures.length, lecturesAvant);
      expect(
        find.byKey(const ValueKey<String>('inscriptions-selection-placer')),
        findsOneWidget,
      );
    });

    // LOT 4 bis : le placement groupe n'accepte aucune demande ; son partiel
    // ne dit pas « La demande est acceptee ».
    testWidgets('liste, placer : le partiel a sa phrase, un echec', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[aPlacer()]);
      banc.placement.resultat = const ResultatPlacements(
        ok: true,
        code: 'fait_partiel',
        places: 1,
        refuses: 1,
        lignes: <LignePlacement>[
          LignePlacement(ok: false, code: 'photo_manquante', eleve: 'e1'),
        ],
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      final String partiel = phraseCode(
        'fait_partiel_groupe',
        const <String, Object?>{'places': 1, 'refuses': 1},
      );
      expect(partiel, isNot(contains('accept')));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('groupe-resultat')))
            .data,
        partiel,
      );
      await _toucher(tester, 'groupe-terminer');
      attendreAvisEchec(tester, partiel);
    });

    // LOT 4 bis : un seul eleve, un seul mot au singulier.
    testWidgets('liste : le bouton et le titre disent « 1 eleve »', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[aPlacer()]);
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
      );
      await retenirPremiere(tester);
      expect(
        find.text(t.ge.inscriptions.selection.titre(n: 1)),
        findsOneWidget,
      );
      expect(t.ge.inscriptions.selection.titre(n: 1), '1 demande choisie');
      // Le meme mot que dans la liste des eleves.
      expect(find.text(t.choisir.actions.classe), findsOneWidget);
      await _toucher(tester, 'inscriptions-selection-placer');
      expect(find.text(t.ge.placement.titreGroupe(n: 1)), findsWidgets);
      expect(t.ge.placement.titreGroupe(n: 1), 'Placer 1 élève');
    });

    testWidgets('liste, ecrire : un envoi non fait est un echec', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      banc.admissions.erreurGeste = Exception('panne');
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        avis: true,
      );
      await retenirPremiere(tester);
      await _toucher(tester, 'inscriptions-selection-ecrire');
      final Finder champs = find.descendant(
        of: find.byType(PanneauEcrireGroupe),
        matching: find.byType(TextField),
      );
      await tester.enterText(champs.at(0), 'Sujet');
      await tester.enterText(champs.at(1), 'Message');
      await _toucher(tester, 'groupe-ecrire');
      await _toucher(tester, 'groupe-terminer');
      attendreAvisEchec(tester, i.ecrire.groupeResultat(ok: '0', ko: '1'));
      // Rien n'est parti : elle reste cochee, et un second essai garde sa cle.
      expect(find.byType(BarreChoix), findsOneWidget);
    });

    testWidgets('dossier : la decision prise ailleurs est un echec', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      banc.admissions.erreurGeste = const GesteAdmissionRefuse(
        RefusGesteAdmission.dejaTraitee,
      );
      await _monterDossier(tester, banc, avis: true);
      await _toucher(tester, 'decision-accepter');
      attendreAvisEchec(
        tester,
        phraseRefusAdmission(RefusGesteAdmission.dejaTraitee),
      );
    });

    testWidgets('dossier : accepter et placer avec un refus est un echec', (
      tester,
    ) async {
      final _Banc banc = _Banc();
      banc.placement.resultat = const ResultatPlacements(
        ok: true,
        code: 'fait_partiel',
        refuses: 1,
        lignes: <LignePlacement>[
          LignePlacement(
            ok: false,
            code: 'photo_manquante',
            apprenant: 'd1-a1',
          ),
        ],
      );
      await _monterDossier(tester, banc, avis: true);
      await _toucher(tester, 'decision-accepter-placer');
      await tester.tap(find.byKey(const ValueKey<String>('classe-c1')));
      await laisser(tester);
      await _toucher(tester, 'decision-placement-confirmer');
      attendreAvisEchec(
        tester,
        phraseCode('fait_partiel', const <String, Object?>{
          'places': 0,
          'refuses': 1,
        }),
      );
    });
  });

  group('dossier, placer', () {
    LigneArrivee acceptee() => ligneArriveeDeTest(
      vue: 'acceptees',
      etape: 'confirmee',
      apprenants: <ApprenantArrivee>[
        const ApprenantArrivee(
          id: 'd1-a1',
          eleveId: 'e1',
          phase: PhaseEleve.accepteSansClasse,
          photo: true,
          detail: ApprenantAdmission(
            prenom: 'Yasmine',
            titulaire: false,
            age: 9,
            genre: 'female',
            langue: 'fr',
          ),
        ),
      ],
    );

    Future<void> placer(WidgetTester tester, _Banc banc) async {
      await _monterDossier(tester, banc, avis: true);
      await _toucher(tester, 'decision-placer');
      final Finder classe = find.byKey(const ValueKey<String>('classe-c1'));
      if (tester.widgetList(classe).isNotEmpty) {
        await tester.tap(classe);
        await laisser(tester);
      }
      await _toucher(tester, 'decision-placement-confirmer');
    }

    testWidgets('un placement fait : un seul geste placerPlusieurs', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[acceptee()]);
      await placer(tester, banc);
      expect(banc.placement.gestes.map((g) => g.geste), <String>[
        'placerPlusieurs',
      ]);
      expect(
        banc.placement.gestes.single.params['placements'],
        <Map<String, Object?>>[
          <String, Object?>{'eleve': 'e1', 'classe': 'c1'},
        ],
      );
    });

    testWidgets('le partiel a sa phrase, sans acceptation, un echec', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[acceptee()]);
      banc.placement.resultat = const ResultatPlacements(
        ok: true,
        code: 'fait_partiel',
        places: 1,
        refuses: 1,
        lignes: <LignePlacement>[
          LignePlacement(ok: false, code: 'photo_manquante', eleve: 'e1'),
        ],
      );
      await placer(tester, banc);
      final String partiel = phraseCode(
        'fait_partiel_groupe',
        const <String, Object?>{'places': 1, 'refuses': 1},
      );
      attendreAvisEchec(tester, partiel);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('decision-resultat')),
            )
            .data,
        partiel,
      );
      expect(
        find.text(
          phraseCode('fait_partiel', const <String, Object?>{
            'places': 1,
            'refuses': 1,
          }),
        ),
        findsNothing,
      );
    });

    // FINITIONS2 : la ligne d'un eleve du resultat vient du gabarit de la
    // langue (`ge.placement.ligneEleve`), jamais d'une chaine en dur : en
    // arabe, ni espace insecable ni deux-points a la francaise, le prenom et le
    // resultat isoles.
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      testWidgets('la ligne d un eleve suit la langue (${langue.name})', (
        tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        final _Banc banc = _Banc(lignes: <LigneArrivee>[acceptee()]);
        banc.placement.resultat = const ResultatPlacements(
          ok: true,
          code: 'fait_partiel',
          places: 1,
          refuses: 1,
          lignes: <LignePlacement>[
            LignePlacement(ok: false, code: 'photo_manquante', eleve: 'e1'),
          ],
        );
        await placer(tester, banc);
        final p = t.ge.placement;
        final String resultat = p.resultatRefus(
          phrase: phraseCode('photo_manquante'),
        );
        final String attendue = p.ligneEleve(
          prenom: 'Yasmine',
          resultat: resultat,
        );
        expect(find.text(attendue), findsOneWidget);
        if (langue == AppLocale.ar) {
          expect(attendue, startsWith('\u2068Yasmine\u2069: \u2068'));
          expect(attendue, isNot(contains('\u00a0')));
        } else {
          expect(attendue, 'Yasmine\u00a0: $resultat');
        }
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('un refus du geste entier est une erreur', (tester) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[acceptee()]);
      banc.placement.resultat = const ResultatPlacements(
        ok: false,
        code: 'motif_requis',
        lignes: <LignePlacement>[],
      );
      await placer(tester, banc);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('decision-erreur')))
            .data,
        phraseCode('motif_requis'),
      );
      expect(
        find.byKey(const ValueKey<String>('decision-resultat')),
        findsNothing,
      );
    });
  });

  // Captures LOT 4 bis (CAPTURE_DIR=docs/current/captures/E2E/LOT4BIS-AVIS),
  // vraies polices : le refus du geste entier, le partiel du placement groupe
  // (3 eleves : 2 places, 1 refuse) en francais, anglais et arabe, et 51
  // eleves dont le second paquet s'arrete.
  group('captures LOT 4 bis', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1280', 1280, 800),
        ]) {
      testWidgets('refus du geste entier $nom', (WidgetTester tester) async {
        await _placerGroupeCapture(
          tester,
          _uneDemande(1),
          const ResultatPlacements(
            ok: false,
            code: 'cle_deja_utilisee',
            lignes: <LignePlacement>[],
          ),
          largeur,
          hauteur,
        );
        await capturerVue(tester, 'lot4bis_01_refus_entier_$nom');
        await tester.pumpWidget(const SizedBox());
      });

      for (final AppLocale langue in <AppLocale>[
        AppLocale.fr,
        AppLocale.en,
        AppLocale.ar,
      ]) {
        testWidgets('partiel du placement groupe ${langue.languageCode} $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _placerGroupeCapture(
            tester,
            _uneDemande(3),
            _deuxPlacesUnRefuse,
            largeur,
            hauteur,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await _toucher(tester, 'groupe-terminer');
          await capturerVue(
            tester,
            'lot4bis_02_partiel_groupe_${langue.languageCode}_$nom',
          );
          await tester.pumpWidget(const SizedBox());
        });
      }

      testWidgets('51 eleves, arret au second paquet $nom', (
        WidgetTester tester,
      ) async {
        final _Banc banc = _Banc(
          lignes: <LigneArrivee>[_uneDemande(51)],
          placement: _PlacementParPaquets(refusSecond: 'cle_deja_utilisee'),
        );
        await _monterListe(
          tester,
          banc,
          largeur: largeur,
          hauteur: hauteur,
          vue: VueArrivees.acceptees,
          avis: true,
        );
        await tester.tap(find.byType(CaseACocher).last);
        await laisser(tester);
        await _toucher(tester, 'inscriptions-selection-placer');
        await _toucher(tester, 'groupe-placer');
        // Le haut du resultat : la phrase du partiel, puis la raison de
        // l'arret, au-dessus des 50 lignes placees.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('groupe-resultat')),
        );
        await laisser(tester);
        await capturerVue(tester, 'lot4bis_05_arret_second_paquet_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  group('captures LOT 4 ter', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1280', 1280, 800),
        ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.ar, AppLocale.fr]) {
        testWidgets('avis ${langue.languageCode} $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _placerGroupeCapture(
            tester,
            _uneDemande(3),
            _deuxPlacesUnRefuse,
            largeur,
            hauteur,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await _toucher(tester, 'groupe-terminer');
          await capturerVue(
            tester,
            'lot4ter_01_avis_${langue.languageCode}_$nom',
          );
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });

  group('captures LOT 4 quater', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1280', 1280, 800),
        ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String l = langue.languageCode;
        final TextDirection sens = langue == AppLocale.ar
            ? TextDirection.rtl
            : TextDirection.ltr;

        testWidgets('bilan d un arret, 51 eleves $l $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final _Banc banc = _Banc(
            lignes: <LigneArrivee>[_uneDemande(51)],
            placement: _PlacementParPaquets(refusSecond: 'cle_deja_utilisee'),
          );
          await _monterListe(
            tester,
            banc,
            largeur: largeur,
            hauteur: hauteur,
            vue: VueArrivees.acceptees,
            direction: sens,
            avis: true,
          );
          await tester.tap(find.byType(CaseACocher).last);
          await laisser(tester);
          await _toucher(tester, 'inscriptions-selection-placer');
          await _toucher(tester, 'groupe-placer');
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('groupe-resultat')),
          );
          await laisser(tester);
          await capturerVue(tester, 'lot4quater_01_bilan_haut_${l}_$nom');
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('groupe-terminer')),
          );
          await laisser(tester);
          await capturerVue(tester, 'lot4quater_02_bilan_bas_${l}_$nom');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('bilan apres une exception, 51 eleves $l $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final _Banc banc = _Banc(
            lignes: <LigneArrivee>[_uneDemande(51)],
            placement: _PlacementParPaquets(erreurSecond: Exception('panne')),
          );
          await _monterListe(
            tester,
            banc,
            largeur: largeur,
            hauteur: hauteur,
            vue: VueArrivees.acceptees,
            direction: sens,
            avis: true,
          );
          await tester.tap(find.byType(CaseACocher).last);
          await laisser(tester);
          await _toucher(tester, 'inscriptions-selection-placer');
          await _toucher(tester, 'groupe-placer');
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('groupe-resultat')),
          );
          await laisser(tester);
          await capturerVue(tester, 'lot4quater_05_inconnu_haut_${l}_$nom');
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('groupe-terminer')),
          );
          await laisser(tester);
          await capturerVue(tester, 'lot4quater_06_inconnu_bas_${l}_$nom');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('sous-navigation, file Acceptees $l $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _monterListe(
            tester,
            _Banc(lignes: <LigneArrivee>[_uneDemande(3)]),
            largeur: largeur,
            hauteur: hauteur,
            vue: VueArrivees.acceptees,
            direction: sens,
          );
          await capturerVue(tester, 'lot4quater_03_sous_navigation_${l}_$nom');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('avis sous la recherche $l $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _placerGroupeCapture(
            tester,
            _uneDemande(3),
            _deuxPlacesUnRefuse,
            largeur,
            hauteur,
            direction: sens,
          );
          await _toucher(tester, 'groupe-terminer');
          await capturerVue(tester, 'lot4quater_04_avis_${l}_$nom');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });

  // LOT 4 ter : au telephone, la sous-navigation du domaine ne dit jamais
  // une autre file que celle qui est ouverte.
  group('sous-navigation du telephone', () {
    Finder dansSousNavigation(String texte) => find.descendant(
      of: find.byType(SousNavigationDomaine),
      matching: find.text(texte),
    );

    for (final VueArrivees vue in <VueArrivees>[
      VueArrivees.acceptees,
      VueArrivees.retirees,
      VueArrivees.toutes,
    ]) {
      testWidgets('${vue.code} : jamais « A decider »', (tester) async {
        await _monterListe(
          tester,
          _Banc(),
          largeur: 390,
          hauteur: 844,
          vue: vue,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('inscriptions-vues')),
            matching: find.text(libelleVue(vue)),
          ),
          findsOneWidget,
        );
        expect(dansSousNavigation(t.ge.barre.aDecider), findsNothing);
      });
    }

    // LOT 4 quater : le selecteur nomme la file ouverte, meme hors de la
    // table du domaine (jamais « Sections de la page »).
    for (final VueArrivees vue in <VueArrivees>[
      VueArrivees.acceptees,
      VueArrivees.retirees,
      VueArrivees.toutes,
    ]) {
      testWidgets('${vue.code} : la sous-navigation nomme la file', (
        tester,
      ) async {
        await _monterListe(
          tester,
          _Banc(),
          largeur: 390,
          hauteur: 844,
          vue: vue,
        );
        expect(dansSousNavigation(libelleVue(vue)), findsOneWidget);
        expect(dansSousNavigation(t.commun.sections.page), findsNothing);
        // Les pages de la table restent, dans leur ordre.
        expect(dansSousNavigation(t.ge.barre.aDecider), findsNothing);
      });
    }

    testWidgets('acceptees a 1280 : le panneau porte la table, rien ajoute', (
      tester,
    ) async {
      await _monterListe(
        tester,
        _Banc(),
        largeur: 1280,
        hauteur: 900,
        vue: VueArrivees.acceptees,
      );
      expect(
        find.descendant(
          of: find.byType(SousNavigationDomaine),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
    });

    testWidgets('a_decider : la sous-navigation dit « A decider »', (
      tester,
    ) async {
      await _monterListe(tester, _Banc(), largeur: 390, hauteur: 844);
      expect(dansSousNavigation(t.ge.barre.aDecider), findsOneWidget);
    });
  });

  // L'avis est toujours en haut de l'ecran, au telephone comme au bureau ; la
  // page ne le fait plus descendre sous ses controles. L'avis vient d'un filtre
  // qui retire la selection.
  group('avis et recherche au telephone', () {
    // Au bureau, l'avis reste dans la bande du haut : il ne couvre pas
    // l'en-tete du tableau (un avis d'echec reste jusqu'a sa fermeture).
    for (final TextDirection sens in TextDirection.values) {
      testWidgets('1280 ${sens.name} : l avis ne couvre pas l en-tete', (
        tester,
      ) async {
        await _placerGroupeCapture(
          tester,
          _uneDemande(3),
          _deuxPlacesUnRefuse,
          1280,
          800,
          direction: sens,
        );
        await _toucher(tester, 'groupe-terminer');
        final Rect avis = tester.getRect(find.byKey(AvisFlottant.clePilule));
        final c = i.colonnes;
        int vus = 0;
        for (final String titre in <String>[
          c.nom,
          c.reference,
          c.type,
          c.recueLe,
          c.etat,
          c.responsable,
        ]) {
          for (final Element e in find.text(titre).evaluate()) {
            vus++;
            final Rect r = tester.getRect(
              find.byElementPredicate((Element x) => x == e),
            );
            expect(
              avis.overlaps(r),
              isFalse,
              reason: '$titre : avis $avis, en-tete $r',
            );
          }
        }
        expect(vus, greaterThanOrEqualTo(6));
      });
    }

    for (final TextDirection sens in TextDirection.values) {
      testWidgets('390 ${sens.name} : l avis est en haut de l ecran', (
        tester,
      ) async {
        await _monterListe(
          tester,
          _Banc(),
          largeur: 390,
          hauteur: 844,
          direction: sens,
          avis: true,
        );
        await tester.tap(find.byType(CaseACocher).last);
        await laisser(tester);
        await _toucher(tester, 'inscriptions-filtre-mes-dossiers');
        final Finder pilule = find.byKey(AvisFlottant.clePilule);
        expect(
          find.descendant(of: pilule, matching: find.text(i.selection.retiree)),
          findsOneWidget,
        );
        final Rect avis = tester.getRect(pilule);
        expect(
          avis.top,
          lessThanOrEqualTo(AppSpacing.sm + 1),
          reason: 'avis $avis',
        );
      });
    }
  });

  // Au telephone, apres un placement par lots, l'avis du resultat est en
  // haut de l'ecran ; la page ne lui garde aucune place : sa fermeture ne
  // deplace aucune ligne (rien ne pousse la page, PE-D8).
  group('avis du placement par lots au telephone', () {
    // Les vraies polices : avec la police de test, chaque lettre est un
    // carre et le panneau de placement deborde a 390.
    setUpAll(chargerPolicesDuDepot);
    for (final TextDirection sens in TextDirection.values) {
      testWidgets(
        '390 ${sens.name} : l avis est en haut, la liste ne bouge pas',
        (tester) async {
          await _placerGroupeCapture(
            tester,
            _uneDemande(3),
            _deuxPlacesUnRefuse,
            390,
            844,
            direction: sens,
          );
          await _toucher(tester, 'groupe-terminer');
          final Rect avis = tester.getRect(find.byKey(AvisFlottant.clePilule));
          expect(
            avis.top,
            lessThanOrEqualTo(AppSpacing.sm + 1),
            reason: 'avis $avis',
          );
          final double avant = tester
              .getRect(find.text('Famille Exemple').first)
              .top;
          await tester.tap(find.byKey(AvisFlottant.cleFermer));
          await laisser(tester);
          expect(find.byKey(AvisFlottant.clePilule), findsNothing);
          expect(tester.getRect(find.text('Famille Exemple').first).top, avant);
        },
      );
    }
  });

  group('largeurs, texte x2, sens', () {
    for (final (String, double, double, TextDirection?) c
        in <(String, double, double, TextDirection?)>[
          ('320 x2', 320, 2, null),
          ('1440', 1440, 1, null),
          ('390 RTL', 390, 1, TextDirection.rtl),
        ]) {
      testWidgets('la liste tient a ${c.$1}', (tester) async {
        await _monterListe(
          tester,
          _Banc(),
          largeur: c.$2,
          hauteur: c.$2 > 1000 ? 900 : 3000,
          echelle: c.$3,
          direction: c.$4,
        );

        expect(find.text('Famille Exemple'), findsWidgets);
      });
      testWidgets('le dossier tient a ${c.$1}', (tester) async {
        await _monterDossier(
          tester,
          _Banc(),
          largeur: c.$2,
          hauteur: 3000,
          echelle: c.$3,
          direction: c.$4,
        );

        expect(
          find.byKey(const ValueKey<String>('decision-accepter')),
          findsOneWidget,
        );
      });
    }
  });

  // En arabe, la ligne d'un eleve ne garde ni l'espace insecable ni les
  // deux-points a la francaise ; le prenom et le resultat sont isoles (U+2068,
  // U+2069).
  group('ligne d un eleve en arabe', () {
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    testWidgets('51 eleves, second paquet refuse : la ligne arabe', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      final _Banc banc = _Banc(
        lignes: <LigneArrivee>[_uneDemande(51)],
        placement: _PlacementParPaquets(refusSecond: 'cle_deja_utilisee'),
      );
      await _monterListe(
        tester,
        banc,
        largeur: 1440,
        hauteur: 1400,
        vue: VueArrivees.acceptees,
        direction: TextDirection.rtl,
        avis: true,
      );
      await tester.tap(find.byType(CaseACocher).last);
      await laisser(tester);
      await _toucher(tester, 'inscriptions-selection-placer');
      await _toucher(tester, 'groupe-placer');
      final String? ligne = tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('groupe-refuse-paquet-e51')),
          )
          .data;
      expect(
        ligne,
        '\u2068Eleve 51\u2069: '
        '\u2068${t.ge.placement.resultatRefusPaquet}\u2069',
      );
      expect(ligne, isNot(contains('\u00a0')));
      expect(ligne, isNot(contains(' :')));
      await tester.pumpWidget(const SizedBox());
    });
  });

  // Captures FINITIONS-MANQUES
  // (CAPTURE_DIR=docs/current/captures/E2E/FINITIONS-MANQUES), vraies polices,
  // fr et ar, 390 et 1280 : 101 eleves, le second paquet refuse en entier ;
  // le bas du bilan montre les derniers « Refuse avec le paquet » puis le
  // seul « Pas envoye ».
  group('captures FINITIONS-MANQUES', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1280', 1280, 800),
        ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String l = langue.languageCode;
        testWidgets('refus du paquet entier, 101 eleves $l $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final _Banc banc = _Banc(
            lignes: <LigneArrivee>[_uneDemande(101)],
            placement: _PlacementParPaquets(refusSecond: 'cle_deja_utilisee'),
          );
          // La ligne de 101 eleves est plus haute que l'ecran du
          // telephone : la selection se fait dans une vue haute, puis la
          // vue reprend sa taille avant les captures.
          await _monterListe(
            tester,
            banc,
            largeur: largeur,
            hauteur: 6000,
            vue: VueArrivees.acceptees,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
            avis: true,
          );
          await tester.tap(find.byType(CaseACocher).last);
          await laisser(tester);
          await _toucher(tester, 'inscriptions-selection-placer');
          await _toucher(tester, 'groupe-placer');
          tester.view.physicalSize = Size(largeur, hauteur);
          await laisser(tester);
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('groupe-resultat')),
          );
          await laisser(tester);
          await capturerVue(tester, 'finitions_paquet_haut_${l}_$nom');
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('groupe-terminer')),
          );
          await laisser(tester);
          await capturerVue(tester, 'finitions_paquet_bas_${l}_$nom');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });

  // Captures FINITIONS2, vraies polices, fr et ar, 390 et 1280 : l'avis apres
  // un placement par lots de 3 eleves (2 places, 1 refuse) puis « Fermer ».
  group('captures FINITIONS2', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    const String etape = String.fromEnvironment(
      'ETAPE_CAPTURE',
      defaultValue: 'apres',
    );

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1280', 1280, 800),
        ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String l = langue.languageCode;
        testWidgets('avis du placement par lots $l $nom', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _placerGroupeCapture(
            tester,
            _uneDemande(3),
            _deuxPlacesUnRefuse,
            largeur,
            hauteur,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await _toucher(tester, 'groupe-terminer');
          await capturerVue(tester, 'finitions2_avis_${etape}_${l}_$nom');
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });

  // Sur le dossier ouvert par-dessus la liste, l'avis est en haut de l'ecran.
  group('MISE-A-JOUR-SILENCIEUSE : avis en haut sur le dossier', () {
    for (final (double, double) taille in const <(double, double)>[
      (390, 844),
      (1440, 900),
    ]) {
      testWidgets('${taille.$1.toInt()} : en haut, jamais sous les controles '
          'de la liste restee dessous', (WidgetTester tester) async {
        await _monterListeEtDossier(
          tester,
          _Banc(),
          largeur: taille.$1,
          hauteur: taille.$2,
        );
        await _dossierEtAvis(tester);
        final Rect avis = tester.getRect(find.byKey(AvisFlottant.clePilule));
        expect(avis.top, lessThanOrEqualTo(AppSpacing.sm + 1), reason: '$avis');
        expect(avis.center.dx, moreOrLessEquals(taille.$1 / 2, epsilon: 1));
      });
    }
  });

  // Captures R3 : l'avis en haut sur le dossier d'une demande, fr et ar, 390 et
  // 1440.
  group('captures MISE-A-JOUR-SILENCIEUSE dossier', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final (double, double) taille in const <(double, double)>[
      (390, 844),
      (1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom =
            'dossier_avis_en_haut_${langue.languageCode}_${taille.$1.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _monterListeEtDossier(
            tester,
            _Banc(),
            largeur: taille.$1,
            hauteur: taille.$2,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await _dossierEtAvis(tester);
          await capturerVue(tester, nom);
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
