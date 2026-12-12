// L'ajout d'un profil eleve (lot B, sous-paquet 2), sur le VRAI routeur.
//
// Chaque parcours part de la navigation (onglet Foyer de la barre basse, puis
// « Ajouter un profil eleve ») et TOUCHE les cartes, les champs et les
// boutons : un `routeur.go` seul ne prouve pas qu'un ecran est atteignable
// (registre, section 5 bis). Le port de creation reel (`CreationProfilEleve
// Appairage`, contrat K3) tourne sur un faux service d'appairage ; le double
// du port sert seulement a tenir un envoi ouvert (double soumission).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/capacites/port_profil_eleve_titulaire.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/port_creation_profil_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/identite/question_nom.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/point_rappel.dart';
import 'package:rewayah_academy/features/appareils/ajouter_enfant_page.dart';
import 'package:rewayah_academy/features/compte/donnees_compte.dart'
    show identiteTitulaireProvider;
import 'package:rewayah_academy/features/foyer/creer_mon_profil_page.dart';
import 'package:rewayah_academy/features/foyer/formulaire_profil_eleve.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import '../../fixtures/tuteur/faux_capacites.dart';
import '../../fixtures/tuteur/faux_creation_profil_eleve.dart';
import '../../fixtures/tuteur/foyers.dart';
import '../../parcours/faux_service_offres.dart';
import '../../router/support_routeur.dart';
import '../../support/annonces.dart';
import '../../support/harnais.dart';
import '../../support/hors_ligne_une_fois.dart';

/// Un service d'appairage ou la creation ajoute vraiment un eleve au foyer :
/// la relecture qui suit le montre, comme le ferait `profils_du_foyer_v`.
class _AppairageCreant extends FauxServiceAppairage {
  _AppairageCreant() {
    elevesRendus = List<EleveDuFoyer>.of(FoyersFictifs.foyerA);
  }

  /// Ce que la creation jette APRES avoir ecrit (reponse perdue).
  Object? jeterApresEcriture;

  int _suivant = 0;

  @override
  Future<void> creerEnfant({
    required String prenom,
    required String nom,
    required int age,
    String? niveau,
    String? genre,
  }) async {
    await super.creerEnfant(prenom: prenom, nom: nom, age: age, genre: genre);
    _suivant++;
    elevesRendus = <EleveDuFoyer>[
      ...elevesRendus,
      EleveDuFoyer(
        id: 'foyer-a-nouveau-$_suivant',
        prenom: prenom,
        identifiantImmuable: 'STUD-FA-10000$_suivant',
        mode: InterfaceMode.standard,
        camera: CameraPolicy.forbidden,
      ),
    ];
    final Object? erreur = jeterApresEcriture;
    if (erreur != null) {
      // ignore: only_throw_errors
      throw erreur;
    }
  }
}

Future<GoRouter> _monter(
  WidgetTester tester, {
  required ServiceAppairage appairage,
  List<Override> autres = const <Override>[],
  Size taille = const Size(390, 844),
  FausseSourceSession? source,
  FauxServiceOffres? offres,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          source ?? FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: appairage,
          offres: offres,
        ),
        horlogeFoyerProvider.overrideWithValue(() => DateTime(2026, 9, 24, 12)),
        ...autres,
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.tuteurAccueil);
  await stabiliser(tester);
  return routeur;
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
}

/// Onglet Foyer de la barre basse, puis « Ajouter un profil eleve ».
Future<void> _ouvrirAjout(WidgetTester tester, {bool bureau = false}) async {
  if (bureau) {
    GoRouter.of(tester.element(find.byType(NavShell).first))
        .go(Routes.tuteurFoyer);
    await stabiliser(tester);
  } else {
    // ONGLETS-FAMILLE : le Foyer n'est plus dans la barre.
    GoRouter.of(tester.element(find.byType(NavShell).first))
        .go(Routes.tuteurFoyer);
    await stabiliser(tester);
  }
  await _toucher(tester, find.byKey(FoyerPage.ajouterKey));
}

VoidCallback? _action(WidgetTester tester) => tester
    .widget<ActionPrincipale>(find.byKey(FormulaireProfilEleve.actionKey))
    .onPress;

Future<void> _choisirEnfantPuisSuivant(WidgetTester tester) async {
  await _toucher(tester, find.text(t.foyer.ajout.pourQui.enfantTitre));
  await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
}

/// V1-NOMS-DOUBLES : le nom de famille est demande, jamais suppose.
Future<void> _choisirMemeNom(WidgetTester tester) => _toucher(
  tester,
  find.descendant(
    of: find.byKey(FormulaireProfilEleve.nomChoixKey),
    matching: find.textContaining('Le même nom que vous'),
  ),
);

Future<void> _choisirAutreNom(WidgetTester tester) => _toucher(
  tester,
  find.descendant(
    of: find.byKey(FormulaireProfilEleve.nomChoixKey),
    matching: find.text(t.nomsDoubles.autreNom),
  ),
);

Future<void> _remplir(
  WidgetTester tester, {
  String prenom = 'Nouvel eleve',
  String nom = 'Fictif',
  String age = '9',
}) async {
  await tester.enterText(find.byKey(FormulaireProfilEleve.prenomKey), prenom);
  await tester.enterText(find.byKey(FormulaireProfilEleve.nomKey), nom);
  await _toucher(
    tester,
    find.byKey(FormulaireProfilEleve.ageChoixKey(int.parse(age))),
  );
  // MINEUR-FANTOME B (07/11/2026) : le genre est obligatoire.
  await _toucher(
    tester,
    find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.homme)),
  );
  await stabiliser(tester);
}

void main() {
  group('Ajout : atteint et mene depuis la navigation', () {
    testWidgets(
      'Foyer -> « Ajouter un profil eleve » -> pour qui -> identite -> '
      'creation -> fiche du nouveau profil',
      (WidgetTester tester) async {
        final _AppairageCreant service = _AppairageCreant();
        final GoRouter routeur = await _monter(tester, appairage: service);
        await _ouvrirAjout(tester);

        expect(lieu(routeur), Routes.tuteurAjouterEnfant);
        expect(find.byType(AjouterEnfantPage), findsOneWidget);
        expect(find.text(t.foyer.ajout.pourQui.question), findsOneWidget);
        expect(find.text(t.commun.etape.sur(n: 1, total: 2)), findsOne);
        // Aucune presélection : le bouton attend un choix.
        expect(_action(tester), isNull);

        await _choisirEnfantPuisSuivant(tester);
        expect(find.text(t.foyer.ajout.identite.question), findsOneWidget);
        expect(find.text(t.commun.etape.sur(n: 2, total: 2)), findsOne);

        await _remplir(tester, prenom: '  Nouvel eleve ', nom: ' Fictif ');
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

        // Un seul envoi, nettoye des espaces ; la relecture du foyer designe
        // le profil cree et son Parcours s'ouvre (NIV1 : questions, puis
        // horaires), plus sa fiche.
        expect(service.enfantsCrees, hasLength(1));
        expect(service.enfantsCrees.single.prenom, 'Nouvel eleve');
        expect(service.enfantsCrees.single.nom, 'Fictif');
        expect(service.enfantsCrees.single.age, 9);
        expect(lieu(routeur), Routes.parcoursPour('foyer-a-nouveau-1'));
        expect(find.byType(ParcoursOffresPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'proche adulte absent (F2, EA-5) ; « Moi-meme » est un choix qui ouvre '
      '« Créer mon profil élève » (PROFIL-ADULTE-PLACE)',
      (WidgetTester tester) async {
        final GoRouter routeur = await _monter(
          tester,
          appairage: _AppairageCreant(),
        );
        await _ouvrirAjout(tester);

        // Les cles « procheTitre » et « procheDescription » sont retirees de
        // l'i18n (EA-5c) : le texte ne peut plus revenir a l'ecran.
        expect(find.text('Un proche adulte'), findsNothing);
        // Directeur, 08/11/2026 : « Moi-meme » est LA place de la demarche
        // de l'adulte, un choix du groupe, jamais une carte a part.
        expect(
          find.descendant(
            of: find.byKey(FormulaireProfilEleve.choixKey),
            matching: find.text(t.foyer.ajout.pourQui.moiTitre),
          ),
          findsOneWidget,
        );
        expect(find.text(t.foyer.monProfil.intro), findsOneWidget);
        expect(find.text(t.foyer.ajout.pourQui.indisponible), findsNothing);

        await _toucher(tester, find.text(t.foyer.ajout.pourQui.moiTitre));
        expect(_action(tester), isNotNull);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
        // Le parcours de « Créer mon profil élève », pas l'identite d'un
        // enfant.
        expect(lieu(routeur), Routes.tuteurAjouterPourMoi);
        expect(find.byType(CreerMonProfilPage), findsOneWidget);
        expect(find.text(t.foyer.ajout.identite.question), findsNothing);
      },
    );

    // Garde-cap, 08/11/2026 : « Moi-meme » est toujours propose. Un tuteur
    // qui a DEJA son profil eleve voit qu'il l'a, jamais un second formulaire
    // ni une erreur.
    testWidgets('« Moi-meme » quand le profil eleve existe deja : '
        '« Vous avez deja votre profil eleve », rien a creer', (
      WidgetTester tester,
    ) async {
      final FauxProfilEleveTitulaire titulaire = FauxProfilEleveTitulaire()
        ..present = true;
      final GoRouter routeur = await _monter(
        tester,
        appairage: _AppairageCreant(),
        autres: <Override>[
          portProfilEleveTitulaireProvider.overrideWithValue(titulaire),
        ],
      );
      await _ouvrirAjout(tester);
      await _toucher(tester, find.text(t.foyer.ajout.pourQui.moiTitre));
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(lieu(routeur), Routes.tuteurAjouterPourMoi);
      expect(find.byKey(CreerMonProfilPage.dejaKey), findsOneWidget);
      expect(find.text(t.foyer.monProfil.dejaTitre), findsOneWidget);
      expect(find.byKey(CreerMonProfilPage.creerKey), findsNothing);
      expect(find.text(t.foyer.ajout.identite.question), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('retour : identite -> pour qui sans perte, puis Foyer', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        appairage: _AppairageCreant(),
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);

      await _toucher(tester, find.byType(DisqueRetour));
      expect(find.text(t.foyer.ajout.pourQui.question), findsOneWidget);
      // Le choix est garde : « Suivant » est actif.
      expect(_action(tester), isNotNull);

      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(find.text('Nouvel eleve'), findsOneWidget);
      expect(find.text('Fictif'), findsOneWidget);

      await _toucher(tester, find.byType(DisqueRetour));
      await _toucher(tester, find.byType(DisqueRetour));
      expect(lieu(routeur), Routes.tuteurFoyer);
      expect(find.byType(FoyerPage), findsOneWidget);
    });
  });

  group('Ajout : erreurs sous les champs', () {
    // Directeur, 08/11/2026 : « les champs obligatoires doivent avoir une
    // étoile rouge ou point ». La marque partagee (point d'alerte de
    // TitreChamp) sur les quatre champs de « Qui est l'eleve ? », et le
    // lecteur d'ecran dit « champ obligatoire ».
    testWidgets('qui est l eleve : prenom, nom, age et genre portent la '
        'marque des champs obligatoires, lue par le lecteur d ecran', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      await _monter(tester, appairage: _AppairageCreant());
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      expect(find.byType(PointRappel), findsNWidgets(4));
      for (final String champ in <String>[
        t.foyer.ajout.identite.prenom,
        t.foyer.ajout.identite.nom,
      ]) {
        expect(
          find.bySemanticsLabel(
            RegExp(RegExp.escape(t.formulaire.champObligatoire(champ: champ))),
          ),
          findsOneWidget,
        );
      }
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(t.formulaire.obligatoire))),
        findsWidgets,
      );
      semantique.dispose();
    });

    testWidgets('champs vides : trois erreurs, aucun envoi', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(tester, appairage: service);
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);

      // Avant toute tentative, aucune erreur n'accuse la personne.
      expect(find.text(t.foyer.ajout.erreurs.prenomRequis), findsNothing);

      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(find.text(t.foyer.ajout.erreurs.prenomRequis), findsOneWidget);
      expect(find.text(t.foyer.ajout.erreurs.nomRequis), findsOneWidget);
      expect(find.text(t.foyer.ajout.erreurs.ageRequis), findsOneWidget);
      expect(service.enfantsCrees, isEmpty);
    });

    testWidgets(
      'FORM-L6 : l age se choisit dans les bornes (6 a 17, MINEUR-FANTOME), il ne se '
      'tape pas ; sans choix, l erreur dit quoi faire',
      (WidgetTester tester) async {
        final _AppairageCreant service = _AppairageCreant();
        await _monter(tester, appairage: service);
        await _ouvrirAjout(tester);
        await _choisirEnfantPuisSuivant(tester);

        // Aucun champ de saisie pour l'age : une puce par age des bornes.
        expect(
          find.descendant(
            of: find.byKey(FormulaireProfilEleve.ageKey),
            matching: find.byType(TextField),
          ),
          findsNothing,
        );
        for (int age = 6; age <= 17; age++) {
          expect(
            find.byKey(FormulaireProfilEleve.ageChoixKey(age)),
            findsOneWidget,
            reason: 'puce $age',
          );
        }
        expect(find.byKey(FormulaireProfilEleve.ageChoixKey(5)), findsNothing);
        expect(find.byKey(FormulaireProfilEleve.ageChoixKey(3)), findsNothing);
        expect(
          find.text(
            LibellesGroupe.insecable(t.foyer.ajout.identite.ageAide(min: 6)),
          ),
          findsOneWidget,
        );
        // MINEUR-FANTOME (06/11/2026) : 18 ans et plus ne se choisissent pas.
        expect(find.byKey(FormulaireProfilEleve.ageChoixKey(18)), findsNothing);
        expect(find.byKey(FormulaireProfilEleve.ageChoixKey(19)), findsNothing);

        await tester.enterText(
          find.byKey(FormulaireProfilEleve.prenomKey),
          'Aya',
        );
        await tester.enterText(find.byKey(FormulaireProfilEleve.nomKey), 'Ba');
        // SANS-BARRE-FIXE : l'action suit le contenu, dans le fil de la page
        // (PLAN-TROIS-SALLES §2.2). Le champ saisi ramene d'abord son curseur
        // dans la vue ; ensuite seulement on fait venir l'action.
        await stabiliser(tester);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
        expect(find.text(t.foyer.ajout.erreurs.ageRequis), findsOneWidget);
        expect(service.enfantsCrees, isEmpty);

        // Choisir une puce leve l'erreur et part tel quel.
        await _toucher(
          tester,
          find.byKey(FormulaireProfilEleve.ageChoixKey(17)),
        );
        expect(find.text(t.foyer.ajout.erreurs.ageRequis), findsNothing);
        await _toucher(
          tester,
          find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.femme)),
        );
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
        expect(service.enfantsCrees.single.age, 17);
      },
    );

    testWidgets('V1-NOMS-DOUBLES : le nom de famille est demande, jamais '
        'prerempli : aucune carte choisie, le nom ne part pas sans choix', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(
        tester,
        appairage: service,
        autres: <Override>[
          identiteTitulaireProvider.overrideWith(
            (Ref _) async => const IdentiteTitulaire(
              prenom: 'Awa',
              nom: ' Diallo ',
              methodeConnexion: MethodeConnexion.lienCourriel,
            ),
          ),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);

      // Aucune carte n'est choisie d'avance et aucun champ de nom n'est
      // prerempli : le nom du titulaire est PROPOSE.
      expect(find.byKey(FormulaireProfilEleve.nomChoixKey), findsOneWidget);
      expect(find.byKey(FormulaireProfilEleve.nomKey), findsNothing);
      expect(find.textContaining('Le même nom que vous'), findsOneWidget);
      await tester.enterText(
        find.byKey(FormulaireProfilEleve.prenomKey),
        'Aya',
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.ageChoixKey(7)));
      await _toucher(
        tester,
        find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.homme)),
      );
      // Sans choix du nom, rien ne part.
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees, isEmpty);
      expect(find.text(t.foyer.ajout.erreurs.nomRequis), findsWidgets);
      // « Le meme nom que vous » : le nom du titulaire, retire de ses espaces.
      await _choisirMemeNom(tester);
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees.single.nom, 'Diallo');
      expect(service.enfantsCrees.single.age, 7);
    });

    testWidgets('V1-NOMS-DOUBLES : « un autre nom » ouvre le champ, et le nom '
        'ecrit part tel quel', (WidgetTester tester) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(
        tester,
        appairage: service,
        autres: <Override>[
          identiteTitulaireProvider.overrideWith(
            (Ref _) async => const IdentiteTitulaire(
              prenom: 'Awa',
              nom: 'Diallo',
              methodeConnexion: MethodeConnexion.lienCourriel,
            ),
          ),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _choisirAutreNom(tester);
      expect(find.byKey(FormulaireProfilEleve.nomKey), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(FormulaireProfilEleve.nomKey))
            .controller!
            .text,
        isEmpty,
      );
      await tester.enterText(
        find.byKey(FormulaireProfilEleve.nomKey),
        'Ndiaye',
      );
      await tester.enterText(
        find.byKey(FormulaireProfilEleve.prenomKey),
        'Aya',
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.ageChoixKey(7)));
      await _toucher(
        tester,
        find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.homme)),
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees.single.nom, 'Ndiaye');
    });

    testWidgets('V1-NOMS-DOUBLES : le nom de famille deja dans le prenom est '
        'signale avant l\'envoi, jamais corrige seul', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(
        tester,
        appairage: service,
        autres: <Override>[
          identiteTitulaireProvider.overrideWith(
            (Ref _) async => const IdentiteTitulaire(
              prenom: 'Awa',
              nom: 'Diallo',
              methodeConnexion: MethodeConnexion.lienCourriel,
            ),
          ),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _choisirMemeNom(tester);
      await tester.enterText(
        find.byKey(FormulaireProfilEleve.prenomKey),
        'Aya Diallo',
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.ageChoixKey(7)));
      await _toucher(
        tester,
        find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.homme)),
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      // La question est posee, rien n'est parti, rien n'est change.
      expect(service.enfantsCrees, isEmpty);
      expect(find.byKey(QuestionNom.cleQuestion), findsOneWidget);
      expect(find.text('Oui, prénom seul'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(FormulaireProfilEleve.prenomKey))
            .controller!
            .text,
        'Aya Diallo',
      );
      // « Oui, prenom seul » : le prenom est corrige, le nom reste celui du titulaire.
      await _toucher(tester, find.text('Oui, prénom seul'));
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees.single.prenom, 'Aya');
      expect(service.enfantsCrees.single.nom, 'Diallo');
    });

    testWidgets('V1-NOMS-DOUBLES : « non, c\'est son prenom complet » garde le '
        'prenom tel qu\'ecrit', (WidgetTester tester) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(tester, appairage: service);
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester, prenom: 'Aya Ba', nom: 'Ba');
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees, isEmpty);
      await _toucher(tester, find.text('Non, c\'est son prénom complet'));
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees.single.prenom, 'Aya Ba');
    });

    testWidgets('FORM-L6 : compte illisible, le nom reste vide et le serveur '
        'garde la main', (WidgetTester tester) async {
      await _monter(tester, appairage: _AppairageCreant());
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);

      expect(
        tester
            .widget<TextField>(find.byKey(FormulaireProfilEleve.nomKey))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.text(t.foyer.ajout.identite.nomAide), findsOne);
      expect(find.text(t.foyer.ajout.identite.nomAidePrerempli), findsNothing);
    });
    testWidgets('MINEUR-FANTOME : le titulaire a son propre nom ne part pas, '
        'le lien mene a « Créer mon profil élève »', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant();
      final GoRouter routeur = await _monter(
        tester,
        appairage: service,
        autres: <Override>[
          identiteTitulaireProvider.overrideWith(
            (Ref _) async => const IdentiteTitulaire(
              prenom: 'Amina',
              nom: 'Diallo',
              methodeConnexion: MethodeConnexion.lienCourriel,
            ),
          ),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      // Casse, accent et espaces doubles ne changent rien.
      await tester.enterText(
        find.byKey(FormulaireProfilEleve.prenomKey),
        '  AMÎNA ',
      );
      await _choisirMemeNom(tester);
      await _toucher(tester, find.byKey(FormulaireProfilEleve.ageChoixKey(9)));
      await _toucher(
        tester,
        find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.homme)),
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

      expect(service.enfantsCrees, isEmpty);
      expect(find.text(t.foyer.ajout.refus.titulaire), findsOneWidget);
      await _toucher(tester, find.byKey(FormulaireProfilEleve.monProfilKey));
      expect(lieu(routeur), Routes.tuteurAjouterPourMoi);
    });

    testWidgets('MINEUR-FANTOME : un autre prenom du foyer part normalement', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(
        tester,
        appairage: service,
        autres: <Override>[
          identiteTitulaireProvider.overrideWith(
            (Ref _) async => const IdentiteTitulaire(
              prenom: 'Amina',
              nom: 'Diallo',
              methodeConnexion: MethodeConnexion.lienCourriel,
            ),
          ),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _choisirMemeNom(tester);
      await tester.enterText(
        find.byKey(FormulaireProfilEleve.prenomKey),
        'Yanis',
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.ageChoixKey(9)));
      await _toucher(
        tester,
        find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.homme)),
      );
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
      expect(service.enfantsCrees.single.prenom, 'Yanis');
      expect(find.text(t.foyer.ajout.refus.titulaire), findsNothing);
    });
  });

  group('Ajout : reponses du service', () {
    for (final (String code, String Function() texte) cas
        in <(String, String Function())>[
          (
            'profil du titulaire : ce prenom et ce nom sont ceux du titulaire',
            () => t.foyer.ajout.refus.titulaire,
          ),
          (
            'age adulte : un profil eleve de 18 ans ou plus ne se cree pas ici',
            () => t.foyer.ajout.refus.adulte,
          ),
        ]) {
      testWidgets(
        'MINEUR-FANTOME : refus du serveur « ${cas.$1.split(' :').first} '
        '», le lien vers « Créer mon profil élève »',
        (WidgetTester tester) async {
          final _AppairageCreant service = _AppairageCreant()
            ..erreurAJeter = FunctionException(
              status: 403,
              details: <String, String>{'error': cas.$1},
            );
          await _monter(tester, appairage: service);
          await _ouvrirAjout(tester);
          await _choisirEnfantPuisSuivant(tester);
          await _remplir(tester);
          await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

          expect(find.text(cas.$2()), findsOneWidget);
          expect(
            find.byKey(FormulaireProfilEleve.monProfilKey),
            findsOneWidget,
          );
          // Aucun texte du serveur a l'ecran.
          expect(find.textContaining('titulaire :'), findsNothing);
          expect(find.textContaining('age adulte'), findsNothing);
        },
      );
    }

    testWidgets('dossier non valide : dit la raison, reste sur la page', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant()
        ..erreurAJeter = const FunctionException(
          status: 403,
          details: <String, String>{'error': 'compte tuteur non valide'},
        );
      final GoRouter routeur = await _monter(tester, appairage: service);
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

      expect(find.text(t.foyer.ajout.refus.compteNonValide), findsOneWidget);
      expect(lieu(routeur), Routes.tuteurAjouterEnfant);
      // Aucun texte du serveur a l'ecran.
      expect(find.textContaining('compte tuteur'), findsNothing);
    });

    testWidgets('age refuse par le serveur : erreur sous l age', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant()
        ..erreurAJeter = const FunctionException(
          status: 400,
          details: <String, String>{'error': 'age hors bornes'},
        );
      await _monter(tester, appairage: service);
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

      expect(find.text(t.foyer.ajout.refus.ageHorsBornes), findsOneWidget);
      expect(
        // DUREE-INSECABLE-4 : « 17 ans » insecable a l'ecran.
        find.text(
          LibellesGroupe.insecable(
            t.foyer.ajout.erreurs.ageHorsBornes(min: 6, max: 17),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'reponse perdue, rien de cree : l ecran le dit, « Voir le foyer » y '
      'ramene',
      (WidgetTester tester) async {
        final _AppairageCreant service = _AppairageCreant()
          ..erreurAJeter = const FunctionException(status: 504);
        final GoRouter routeur = await _monter(tester, appairage: service);
        await _ouvrirAjout(tester);
        await _choisirEnfantPuisSuivant(tester);
        await _remplir(tester);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

        expect(find.text(t.foyer.ajout.incertaine.titre), findsOneWidget);
        expect(find.textContaining('DB-FOY'), findsNothing);
        // Aucun nouvel envoi aveugle : le bouton du bas est retenu.
        expect(_action(tester), isNull);

        await _toucher(tester, find.text(t.foyer.ajout.incertaine.voirFoyer));
        expect(lieu(routeur), Routes.tuteurFoyer);
      },
    );

    testWidgets('reponse perdue : « Reessayer quand meme » renvoie une fois', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant()
        ..erreurAJeter = const FunctionException(status: 504);
      final GoRouter routeur = await _monter(tester, appairage: service);
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);
      await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

      service.erreurAJeter = null;
      await _toucher(tester, find.text(t.foyer.ajout.incertaine.reessayer));
      expect(service.enfantsCrees, hasLength(1));
      expect(lieu(routeur), Routes.parcoursPour('foyer-a-nouveau-1'));
    });

    testWidgets(
      'NIV1 : la liste des parcours lue avant la creation est relue, le '
      'Parcours du profil cree le trouve',
      (WidgetTester tester) async {
        final FauxServiceOffres offres = FauxServiceOffres();
        final GoRouter routeur = await _monter(
          tester,
          appairage: _AppairageCreant(),
          offres: offres,
        );
        // La liste est lue (et gardee) avant la creation, sans le profil.
        final ProviderContainer conteneur = ProviderScope.containerOf(
          tester.element(find.byType(MaterialApp)),
        );
        expect(await conteneur.read(parcoursFoyerProvider.future), isEmpty);
        offres.parcoursRendu = const <ParcoursApprenant>[
          ParcoursApprenant(
            eleveId: 'foyer-a-nouveau-1',
            prenom: 'Nouvel eleve',
            diagnostic: StatutDiagnostic.aPlanifier,
            cohorteCode: 'enfant_8_10',
          ),
        ];
        await _ouvrirAjout(tester);
        await _choisirEnfantPuisSuivant(tester);
        await _remplir(tester);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

        expect(lieu(routeur), Routes.parcoursPour('foyer-a-nouveau-1'));
        expect(find.text(t.parcours.introuvableTitre), findsNothing);
        // L'age est connu (tranche posee par le serveur) : il n'est pas
        // redemande.
        expect(
          find.text(t.parcours.ageQuestion(prenom: 'Nouvel eleve')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'reponse perdue mais profil ecrit : la relecture le retrouve, son '
      'Parcours s ouvre',
      (WidgetTester tester) async {
        final _AppairageCreant service = _AppairageCreant()
          ..jeterApresEcriture = Exception('coupure');
        final GoRouter routeur = await _monter(tester, appairage: service);
        await _ouvrirAjout(tester);
        await _choisirEnfantPuisSuivant(tester);
        await _remplir(tester);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

        expect(find.text(t.foyer.ajout.incertaine.titre), findsNothing);
        expect(lieu(routeur), Routes.parcoursPour('foyer-a-nouveau-1'));
      },
    );

    testWidgets('envoi en cours : un seul envoi malgre deux appuis', (
      WidgetTester tester,
    ) async {
      final FauxCreationProfilEleve port = FauxCreationProfilEleve()
        ..attente = Completer<void>();
      await _monter(
        tester,
        appairage: _AppairageCreant(),
        autres: <Override>[
          portCreationProfilEleveProvider.overrideWithValue(port),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);

      await tester.tap(find.byKey(FormulaireProfilEleve.actionKey));
      await tester.pump();
      await tester.tap(find.byKey(FormulaireProfilEleve.actionKey));
      await tester.pump();

      expect(port.envois, hasLength(1));
      expect(
        tester
            .widget<ActionPrincipale>(
              find.byKey(FormulaireProfilEleve.actionKey),
            )
            .enCours,
        isTrue,
      );
      port.attente!.complete();
      await stabiliser(tester);
    });

    testWidgets('envoi en cours : une puce d age touchee dit que le choix est '
        'fige, l annonce et ne change rien (BOUTONS-GRISES-1)', (
      WidgetTester tester,
    ) async {
      final List<String> annonces = ecouterAnnonces(tester);
      final FauxCreationProfilEleve port = FauxCreationProfilEleve()
        ..attente = Completer<void>();
      await _monter(
        tester,
        appairage: _AppairageCreant(),
        autres: <Override>[
          portCreationProfilEleveProvider.overrideWithValue(port),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);

      await tester.tap(find.byKey(FormulaireProfilEleve.actionKey));
      await tester.pump();
      final Finder puce = find.byKey(FormulaireProfilEleve.ageChoixKey(12));
      expect(tester.widget<FilterPill>(puce).onPress, isNotNull);
      await tester.ensureVisible(puce);
      await tester.tap(puce);
      await tester.pump();

      expect(annonces, <String>[t.foyer.ajout.identite.ageFige]);
      expect(tester.widget<FilterPill>(puce).retenue, isFalse);
      expect(
        tester
            .widget<FilterPill>(
              find.byKey(FormulaireProfilEleve.ageChoixKey(9)),
            )
            .retenue,
        isTrue,
      );
      port.attente!.complete();
      await stabiliser(tester);
      expect(port.envois, hasLength(1));
    });
  });

  group('Ajout : etats', () {
    testWidgets('hors ligne : le dit, n envoie rien', (
      WidgetTester tester,
    ) async {
      final _AppairageCreant service = _AppairageCreant();
      await _monter(
        tester,
        appairage: service,
        autres: <Override>[
          horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(true)),
        ],
      );
      await _ouvrirAjout(tester);
      await _choisirEnfantPuisSuivant(tester);
      await _remplir(tester);

      expect(find.text(t.foyer.ajout.horsLigne), findsOneWidget);
      // EA-HL-DOUBLE-1 : la note dit ce qui attend, le bandeau dit le reseau.
      expectHorsLigneUneFois();
      expect(_action(tester), isNull);
      expect(service.enfantsCrees, isEmpty);
    });

    testWidgets(
      'compte pas encore actif : le choix enfant est desactive et explique',
      (WidgetTester tester) async {
        await _monter(
          tester,
          appairage: _AppairageCreant(),
          autres: <Override>[
            porteAjoutProfilProvider.overrideWithValue(PorteAcces.attente),
          ],
        );
        await _ouvrirAjout(tester);

        expect(find.text(t.foyer.ajout.pourQui.enfantAttente), findsOneWidget);
        // « Moi-meme » est expliquee, plus grisee (L4-05).
        expect(find.text(t.foyer.ajout.pourQui.indisponible), findsNothing);
        await _toucher(tester, find.text(t.foyer.ajout.pourQui.enfantTitre));
        expect(_action(tester), isNull);
      },
    );

    // Revue du lot B : une session pas encore lue, illisible ou hors ligne ne
    // se dit jamais « Possible des que votre dossier est valide ».
    for (final (String nom, PorteAcces? porte, Key cle)
        in <(String, PorteAcces?, Key)>[
          (
            'session en chargement : squelette',
            PorteAcces.chargement,
            FormulaireProfilEleve.porteChargementKey,
          ),
          (
            'session illisible : erreur et relecture',
            null,
            FormulaireProfilEleve.porteIllisibleKey,
          ),
          (
            'session hors ligne : hors ligne',
            PorteAcces.horsLigne,
            FormulaireProfilEleve.porteHorsLigneKey,
          ),
        ]) {
      testWidgets('$nom, jamais la raison du dossier en attente', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          appairage: _AppairageCreant(),
          autres: <Override>[porteAjoutProfilProvider.overrideWithValue(porte)],
        );
        await _ouvrirAjout(tester);

        expect(find.byKey(cle), findsOneWidget);
        expect(find.text(t.foyer.ajout.pourQui.enfantAttente), findsNothing);
        expect(find.byKey(FormulaireProfilEleve.choixKey), findsNothing);
        expect(_action(tester), isNull);
        // Le retour reste visible : aucune impasse.
        expect(find.byType(DisqueRetour), findsOneWidget);
      });
    }

    // RECHARGE-1 (03/11/2026) : « Reessayer » n'invalidait qu'un provider
    // qui relisait la session deja en memoire ; il redemande la session.
    testWidgets('session illisible : Reessayer redemande la session', (
      WidgetTester tester,
    ) async {
      final FausseSourceSession source = FausseSourceSession(
        sessionActive(AppRole.guardian),
      );
      await _monter(
        tester,
        appairage: _AppairageCreant(),
        source: source,
        autres: <Override>[porteAjoutProfilProvider.overrideWithValue(null)],
      );
      await _ouvrirAjout(tester);
      expect(
        find.byKey(FormulaireProfilEleve.porteIllisibleKey),
        findsOneWidget,
      );
      final int avant = source.rafraichissements;
      await _toucher(tester, find.text(t.commun.etats.actions.reessayer));
      expect(source.rafraichissements, avant + 1);
    });

    testWidgets('vocabulaire : aucun libelle interdit sur les deux pages', (
      WidgetTester tester,
    ) async {
      await _monter(tester, appairage: _AppairageCreant());
      await _ouvrirAjout(tester);
      final List<String> textes = <String>[];
      void relever() {
        for (final Text texte in tester.widgetList<Text>(find.byType(Text))) {
          if (texte.data != null) {
            textes.add(texte.data!);
          }
        }
      }

      relever();
      await _choisirEnfantPuisSuivant(tester);
      relever();
      expect(textes, isNotEmpty);
      for (final String texte in textes) {
        final String bas = texte.toLowerCase();
        for (final String interdit in <String>[
          'session',
          'cours en cours',
          'ajouter enfant',
          'ajouter un enfant',
          'mode enfant',
          'groupe',
          'db-',
        ]) {
          expect(bas.contains(interdit), isFalse, reason: '« $texte »');
        }
      }
    });
  });

  group('Ajout : bureau', () {
    testWidgets('1440 : colonne centree de largeur de dialogue, atteinte par '
        'la barre laterale', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        appairage: _AppairageCreant(),
        taille: const Size(1440, 900),
      );
      await _ouvrirAjout(tester, bureau: true);
      expect(lieu(routeur), Routes.tuteurAjouterEnfant);

      final Rect colonne = tester.getRect(
        find.byKey(FormulaireProfilEleve.colonneKey),
      );
      final Rect action = tester.getRect(
        find.byKey(FormulaireProfilEleve.actionKey),
      );
      expect(colonne.width, lessThanOrEqualTo(AppPage.largeurDialogue));
      expect(action.width, lessThanOrEqualTo(AppPage.largeurDialogue));
      // Centree : l'action et la colonne partagent le meme axe.
      expect((colonne.center.dx - action.center.dx).abs(), lessThan(1));
      expect(tester.takeException(), isNull);
    });
  });

  group(
    'MINEUR-FANTOME : genre obligatoire et 18 ans (directeur, 07/11/2026)',
    () {
      testWidgets('genre manquant : message, focus sur le champ, aucun envoi ; '
          'le bouton n est jamais grise', (WidgetTester tester) async {
        final _AppairageCreant service = _AppairageCreant();
        await _monter(tester, appairage: service);
        await _ouvrirAjout(tester);
        await _choisirEnfantPuisSuivant(tester);
        await tester.enterText(
          find.byKey(FormulaireProfilEleve.prenomKey),
          'Sami',
        );
        await tester.enterText(find.byKey(FormulaireProfilEleve.nomKey), 'Ba');
        await _toucher(
          tester,
          find.byKey(FormulaireProfilEleve.ageChoixKey(10)),
        );
        expect(_action(tester), isNotNull);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));

        expect(service.enfantsCrees, isEmpty);
        expect(find.text(t.foyer.ajout.erreurs.genreRequis), findsOneWidget);
        final Focus focus = tester.widget<Focus>(
          find
              .descendant(
                of: find.byKey(
                  FormulaireProfilEleve.genreChoixKey(Genre.homme),
                ),
                matching: find.byType(Focus),
              )
              .first,
        );
        expect(focus.focusNode?.hasFocus, isTrue);

        await _toucher(
          tester,
          find.byKey(FormulaireProfilEleve.genreChoixKey(Genre.femme)),
        );
        expect(find.text(t.foyer.ajout.erreurs.genreRequis), findsNothing);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
        expect(service.enfantsCrees.single.genre, 'female');
      });

      testWidgets('aucun genre preselectionne ; « Un garçon » part en male', (
        WidgetTester tester,
      ) async {
        final _AppairageCreant service = _AppairageCreant();
        await _monter(tester, appairage: service);
        await _ouvrirAjout(tester);
        await _choisirEnfantPuisSuivant(tester);
        for (final Genre g in Genre.values) {
          expect(
            tester
                .widget<FilterPill>(
                  find.byKey(FormulaireProfilEleve.genreChoixKey(g)),
                )
                .retenue,
            isFalse,
          );
        }
        await _remplir(tester);
        await _toucher(tester, find.byKey(FormulaireProfilEleve.actionKey));
        expect(service.enfantsCrees.single.genre, 'male');
      });

      testWidgets(
        'sous la grille d age : ni la phrase des 18 ans ni le lien d une autre '
        'demarche (PROFIL-ADULTE-PLACE, directeur 08/11/2026)',
        (WidgetTester tester) async {
          await _monter(tester, appairage: _AppairageCreant());
          await _ouvrirAjout(tester);
          await _choisirEnfantPuisSuivant(tester);
          expect(find.text(t.foyer.ajout.identite.ageAdulte), findsNothing);
          expect(find.text(t.foyer.creerMonProfil), findsNothing);
          expect(
            find.byKey(FormulaireProfilEleve.ageChoixKey(18)),
            findsNothing,
          );
        },
      );
    },
  );
}
