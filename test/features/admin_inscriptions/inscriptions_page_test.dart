// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : la page Inscriptions et le dossier
// d'une demande, codes contre les ports et leurs faux (aucun serveur).
//
// Ce que le test prouve : la liste et ses files ; la recherche transmise ; les
// etats chargement, vide, erreur ; la selection (case seulement avec une
// operation groupee permise, retiree par un filtre qui change) ; le dossier :
// un seul bouton plein, les gestes selon les capacites, « Placer » qui ouvre
// la page du placement (jamais une seconde facon de placer ici), un
// refus du serveur en une phrase, la decision prise ailleurs ; l'e-mail porte
// le mot « e-mail » ; 390 et 1440, texte x2, LTR et RTL.
//
// Ce que le test ne prouve pas : le serveur (`lister_arrivees`,
// `placer_eleve`), ni la production.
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
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/format_cours.dart' show ChoixCours;
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/sous_navigation_domaine.dart';
import 'package:rewayah_academy/features/admin_inscriptions/dossier_inscription_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/inscriptions_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/libelles_inscriptions.dart'
    show choixDeLaDemande, libelleVue, phraseRefusAdmission;
import 'package:rewayah_academy/features/admin_inscriptions/panneau_decision.dart';
import 'package:rewayah_academy/features/admin_inscriptions/panneau_ecrire_groupe.dart';
import 'package:rewayah_academy/features/selection_personnes/barre_choix.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/barre_choix.dart';
import '../../support/garde_interface.dart' show verifierUnSeulBoutonPlein;
import '../../support/gestion_eleves/faux_arrivees.dart';
import '../../support/gestion_eleves/faux_compteurs.dart';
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

class _Banc {
  _Banc({
    List<LigneArrivee>? lignes,
    this.capacites = capacitesToutes,
    FauxPlacement? placement,
  }) : arrivees = FauxArrivees(lignes ?? <LigneArrivee>[ligneArriveeDeTest()]),
       placement = placement ?? FauxPlacement(),
       admissions = _PortAdmissions();

  final FauxArrivees arrivees;
  final FauxPlacement placement;
  final _PortAdmissions admissions;
  final CapacitesDirection capacites;

  List<Override> get surcharges => <Override>[
    portArriveesProvider.overrideWithValue(arrivees),
    portPlacementProvider.overrideWithValue(placement),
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
  autres: <String>['/admin/inscriptions', '/admin/eleves/:eleveId/placer'],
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
  if (cle == 'inscriptions-selection-ecrire') {
    return toucherActionDeLaBarre(
      tester,
      ValueKey<String>(cle),
      t.choisir.actions.ecrire,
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
        find.byKey(const ValueKey<String>('decision-accepter')),
        findsOneWidget,
      );
      verifierUnSeulBoutonPlein(tester);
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
    Future<void> retenirPremiere(WidgetTester tester) async {
      await tester.tap(find.byType(CaseACocher).last);
      await laisser(tester);
    }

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

    testWidgets('« Placer Yasmine » ouvre sa page, rien ne part', (
      tester,
    ) async {
      final _Banc banc = _Banc(lignes: <LigneArrivee>[acceptee()]);
      await _monterDossier(tester, banc);
      final Finder bouton = find.byKey(PanneauDecision.clePlacer('e1'));
      expect(bouton, findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await tester.ensureVisible(bouton);
      await tester.tap(bouton);
      await laisser(tester);
      expect(find.text('temoin:/admin/eleves/:eleveId/placer'), findsOneWidget);
      expect(banc.placement.gestes, isEmpty);
      expect(banc.admissions.gestes, isEmpty);
    });

    testWidgets('sans le droit de placer : aucun bouton', (tester) async {
      await _monterDossier(
        tester,
        _Banc(
          lignes: <LigneArrivee>[acceptee()],
          capacites: CapacitesDirection(
            codes: <String>{CapaciteDirection.inscriptionsVoir.code},
          ),
        ),
      );
      expect(find.byKey(PanneauDecision.clePlacer('e1')), findsNothing);
    });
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
