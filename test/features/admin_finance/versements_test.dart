// « Preparer et suivre un versement » (24/12/2026) : la ligne de « Paie des
// enseignants », la liste, la preparation, le virement fait a la main, son
// retour, son annulation. Le serveur est en memoire et partage : deux personnes
// s'y suivent (`faux_ordres.dart`).
//
//   * jamais deux fois : double toucher, reponse perdue, deux personnes ;
//   * un refus dit sa cause, relit, et ne ferme rien ;
//   * regarder n'ecrit pas ; hors ligne, aucun geste ;
//   * 320 en texte double, 390, 1280, 1440, arabe et anglais.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_coordonnees_versement.dart';
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/port_versement_ordres.dart';
import 'package:rewayah_academy/core/capacites/port_versements_paie.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/core/widgets/choice_card_group.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/a_valider_page.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/decision_validation.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/feuille_valider_coordonnees.dart'
    show lienTitulaireDirection;
import 'package:rewayah_academy/features/admin_finance/paiements/paie_wise.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/compte_a_payer.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/detail_versement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/feuille_versements.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/lignes_versement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/phrases_versement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/preparer_versement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/versements/resultat_inconnu.dart';
import 'package:rewayah_academy/features/mfa_controleur/double_verification.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_mfa.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/bidi_donnees.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../../support/versements/faux_ordres.dart';
import '../paiements_recus/faux_versement.dart';

class _Mfa implements PortMfa {
  final List<String> codes = <String>[];

  @override
  Future<SituationMfa> situation() async => const MfaAVerifier('f1');

  @override
  Future<EnrolementTotp> enroler() => throw UnimplementedError();

  @override
  Future<void> verifier({
    required String facteurId,
    required String code,
  }) async => codes.add(code);
}

Future<void> _monter(
  WidgetTester tester,
  PortVersementOrdres port, {
  Size taille = const Size(390, 2600),
  double texte = 1,
  bool horsLigne = false,
  Stream<bool>? reseau,
  PortMfa? mfa,
  TextDirection? sens,
  PortValidationsFinance? validations,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(const SizedBox.shrink());
  // Le sens et l'echelle portent sur toute l'application : la feuille s'ouvre
  // au-dessus de la page.
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  const BlocPaieWise(),
                  if (validations != null) const AValiderBloc(),
                ],
              ),
            ),
          ),
        ),
      ],
      direction: sens,
      echelle: texte,
      avis: true,
      surcharges: <Override>[
        horsLigneProvider.overrideWith(
          (Ref _) => reseau ?? Stream<bool>.value(horsLigne),
        ),
        horlogeFormulairesProvider.overrideWithValue(() => jourVersements),
        portCoordonneesVersementProvider.overrideWithValue(FauxCoordonnees()),
        portVersementsPaieProvider.overrideWithValue(FauxVersements()),
        portVersementOrdresProvider.overrideWithValue(port),
        if (validations != null) ...<Override>[
          portValidationsFinanceProvider.overrideWithValue(validations),
          sansPersonneConnectee(),
        ],
        if (mfa != null) portMfaProvider.overrideWithValue(mfa),
      ],
    ),
  );
  await stabiliser(tester);
}

Future<void> _toucher(WidgetTester tester, Key cle) async {
  final Finder f = find.byKey(cle);
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await stabiliser(tester);
}

Future<void> _saisir(WidgetTester tester, Key cle, String texte) async {
  final Finder f = find.byKey(cle);
  await tester.ensureVisible(f);
  await tester.enterText(f, texte);
  await stabiliser(tester);
}

/// Ouvre la feuille, puis la ligne [cle].
Future<void> _ouvrir(WidgetTester tester, [Key? cle]) async {
  await _toucher(tester, BlocPaieWise.cleSuivre);
  if (cle != null) await _toucher(tester, cle);
}

/// L'avis en haut s'est referme (six secondes).
Future<void> _laisserPasserLAvis(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 7));

Finder _contient(String debut) => find.textContaining(debut);

/// Vrai si la carte [cle] d'un choix est retenue.
bool _retenu(WidgetTester tester, Key cle) => tester
    .widget<RadioChoix>(
      find.descendant(of: find.byKey(cle), matching: find.byType(RadioChoix)),
    )
    .retenue;

void main() {
  final v = t.admin.finance.versements;
  final Key ligneO1 = FeuilleVersements.cleOrdre('o1');
  final Key ligneE1 = FeuilleVersements.clePersonne('e1');

  /// Un versement valide par Aicha, commence par [par] s'il est donne.
  OrdreVersement valide({
    String? par,
    PrecedentVersement? precedent,
    DateTime? fichierWiseLe,
    LienTitulaire? lien,
  }) => copie(
    ordre(precedent: precedent, fichierWiseLe: fichierWiseLe, lien: lien),
    etat: par == null
        ? EtatOrdreVersement.valide
        : EtatOrdreVersement.aConfirmer,
    decide: etape('Aicha Essai', jours: 1),
    commence: par == null ? null : etape(par),
  );
  OrdreVersement parti() => copie(
    valide(par: 'Karima Essai'),
    etat: EtatOrdreVersement.parti,
    note: etape('Karima Essai'),
    verseLe: DateTime(2026, 12, 23),
    reference: 'VRT-2026-001',
  );

  group('La ligne', () {
    testWidgets('serveur d avant le lot : absente', (tester) async {
      await _monter(tester, const VersementOrdresIndisponibles());
      expect(find.byKey(BlocPaieWise.cleSuivre), findsNothing);
      expect(find.byKey(BlocPaieWise.cleNoter), findsOneWidget);
    });

    testWidgets('dit combien sont en cours, rien si aucun, et reste la quand '
        'la lecture echoue', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[
          ordre(),
          copie(
            ordre(id: 'o2', enseignantId: 'e2'),
            etat: valide().etat,
          ),
          parti(),
        ],
      );
      s.ordres[2] = copie(
        ordre(id: 'o3', enseignantId: 'e3'),
        etat: EtatOrdreVersement.parti,
      );
      await _monter(tester, FauxOrdres(s));
      expect(find.text(v.enCoursNombre(n: 2)), findsOneWidget);

      await _monter(tester, FauxOrdres(ServeurVersements()));
      expect(find.byKey(BlocPaieWise.cleSuivre), findsOneWidget);
      expect(find.text(v.enCoursNombre(n: 0)), findsNothing);

      await _monter(
        tester,
        FauxOrdres(ServeurVersements())
          ..erreurLecture = TimeoutException('coupe'),
      );
      expect(find.byKey(BlocPaieWise.cleSuivre), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('La liste', () {
    testWidgets('en cours, a verser, deja traites : chacun a sa place, avec '
        'son etat en une phrase', (tester) async {
      final ServeurVersements s = ServeurVersements(
        personnes: <PersonneAVerser>[
          personne(),
          personne(id: 'e4', nom: 'Hawa Essai', centimes: 7000),
          personne(
            id: 'e5',
            nom: 'Leila Essai',
            fichierWiseLe: DateTime(2026, 12, 3),
          ),
          personne(
            id: 'e6',
            nom: 'Rokia Essai',
            refus: <VoieVersement, String?>{
              for (final VoieVersement x in voiesAllumees)
                x: 'versement_beneficiaire_absent',
            },
          ),
        ],
        ordres: <OrdreVersement>[
          ordre(),
          copie(
            ordre(id: 'o2', enseignantId: 'e2', nom: 'Mariam Essai'),
            etat: EtatOrdreVersement.refuse,
            decide: etape('Aicha Essai', motif: 'Mauvais mois'),
          ),
        ],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester);
      // Le mois termine le plus recent est lu d'office.
      expect(port.appels, containsAll(<String>['tableau', 'tableau:11']));
      expect(
        find.text(
          '${prestataireEtMois(s.ordres.first)}. '
          '${v.etat.aValider(par: 'Karima Essai', date: '22 décembre 2026')}',
        ),
        findsOneWidget,
      );
      // Un versement en cours ne se prepare pas une seconde fois.
      expect(find.byKey(ligneO1), findsOneWidget);
      expect(find.byKey(ligneE1), findsNothing);
      expect(find.byKey(FeuilleVersements.clePersonne('e4')), findsOneWidget);
      expect(
        find.text(v.dansFichierWise(date: '3 décembre 2026')),
        findsOneWidget,
      );
      expect(find.text(v.refus.compteAbsent), findsOneWidget);
      expect(find.text(v.traites), findsOneWidget);
      expect(find.byKey(FeuilleVersements.cleOrdre('o2')), findsOneWidget);
      expect(find.text(v.vide(mois: 'novembre 2026')), findsNothing);
      // Regarder n'ecrit rien.
      expect(
        port.appels.where((String a) => !a.startsWith('tableau')),
        isEmpty,
      );
    });

    testWidgets('rien a verser, et rien qui ne puisse se preparer', (
      tester,
    ) async {
      await _monter(tester, FauxOrdres(ServeurVersements()));
      await _ouvrir(tester);
      expect(find.text(v.vide(mois: 'novembre 2026')), findsOneWidget);

      await _monter(
        tester,
        FauxOrdres(
          ServeurVersements(
            voies: const <VoieVersement>[],
            refus: 'versement_voie_eteinte',
          ),
        ),
      );
      await _ouvrir(tester);
      expect(find.text(v.refus.aucuneVoie), findsOneWidget);
      expect(find.text(v.vide(mois: 'novembre 2026')), findsNothing);
    });

    testWidgets('neuf personnes : recherche ; vingt et une : la suite', (
      tester,
    ) async {
      await _monter(
        tester,
        FauxOrdres(
          ServeurVersements(
            personnes: <PersonneAVerser>[
              for (int i = 0; i < 21; i++)
                personne(id: 'e$i', nom: 'Personne ${i + 1}', matricule: null),
              personne(id: 'z', nom: 'Néné Essai', matricule: 'RA-26-0007'),
            ],
          ),
        ),
        taille: const Size(390, 4000),
      );
      await _ouvrir(tester);
      expect(find.byKey(FeuilleVersements.clePersonne('e19')), findsOneWidget);
      expect(find.byKey(FeuilleVersements.clePersonne('z')), findsNothing);
      await _toucher(tester, FeuilleVersements.cleSuite);
      expect(find.byKey(FeuilleVersements.clePersonne('z')), findsOneWidget);
      expect(find.byKey(FeuilleVersements.cleSuite), findsNothing);
      await _saisir(tester, FeuilleVersements.cleRecherche, 'nene');
      expect(find.byKey(FeuilleVersements.clePersonne('z')), findsOneWidget);
      expect(find.byKey(FeuilleVersements.clePersonne('e1')), findsNothing);
      await _saisir(tester, FeuilleVersements.cleRecherche, 'introuvable');
      expect(
        _contient(
          t.commun.selecteurPersonne.aucunResultat(recherche: 'introuvable'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('lecture en echec : une seule erreur, et « Reessayer » relit', (
      tester,
    ) async {
      final FauxOrdres port = FauxOrdres(
        ServeurVersements(ordres: <OrdreVersement>[ordre()]),
      );
      await _monter(tester, port);
      port.erreurLecture = StateError('panne');
      await _ouvrir(tester);
      expect(find.text(t.commun.reessayer), findsOneWidget);
      await tester.tap(find.text(t.commun.reessayer));
      await stabiliser(tester);
      expect(find.byKey(ligneO1), findsOneWidget);
    });
  });

  group('Preparer', () {
    testWidgets('un seul prestataire : deduit ; deux touchers, un seul '
        'versement ; son etat, l avis, le compteur', (tester) async {
      final ServeurVersements s = ServeurVersements(
        voies: const <VoieVersement>[VoieVersement.verto],
        personnes: <PersonneAVerser>[
          personne(refus: <VoieVersement, String?>{VoieVersement.verto: null}),
        ],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      expect(find.text('Verto'), findsOneWidget);
      // Rien a choisir : aucun faux choix.
      expect(find.byType(ChoiceCardGroup), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      port.attente = Completer<void>();
      await tester.tap(find.byKey(PreparerVersement.cleAction));
      await tester.pump();
      await tester.tap(
        find.byKey(PreparerVersement.cleAction),
        warnIfMissed: false,
      );
      await tester.pump();
      port.attente!.complete();
      port.attente = null;
      await stabiliser(tester);
      expect(port.cles, hasLength(1));
      expect(s.ordres, hasLength(1));
      expect(
        find.text(
          v.etat.aValider(par: 'Karima Essai', date: '24 décembre 2026'),
        ),
        findsOneWidget,
      );
      expect(find.text(v.preparer.fait), findsOneWidget);
      // Prepare par moi : je ne peux pas faire le virement.
      expect(find.byKey(DetailVersement.cleCommencer), findsNothing);
      await _toucher(tester, FeuilleVersements.cleRetour);
      expect(find.byKey(ligneE1), findsNothing);
      expect(find.text(v.enCours), findsOneWidget);
      expect(find.text(v.enCoursNombre(n: 1)), findsOneWidget);
      await _laisserPasserLAvis(tester);
    });

    testWidgets('plusieurs prestataires : rien n est choisi d avance ; un '
        'prestataire impossible dit pourquoi', (tester) async {
      final ServeurVersements s = ServeurVersements(
        voies: VoieVersement.values,
        personnes: <PersonneAVerser>[
          personne(
            refus: <VoieVersement, String?>{
              VoieVersement.wise: null,
              VoieVersement.stripe: 'versement_plafond_unitaire',
              VoieVersement.verto: null,
              VoieVersement.payoneer: 'versement_autre_voie',
              VoieVersement.pawapay: 'versement_beneficiaire_absent',
            },
          ),
        ],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      expect(find.byKey(PreparerVersement.cleAction), findsNothing);
      expect(find.text(v.refus.plafondUnitaire), findsOneWidget);
      expect(find.text(v.refus.autreVoie), findsOneWidget);
      expect(
        find.text(v.refus.compteAbsentPawapay(prestataire: 'PawaPay')),
        findsOneWidget,
      );
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.stripe));
      expect(find.byKey(PreparerVersement.cleAction), findsNothing);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      await _toucher(tester, PreparerVersement.cleAction);
      expect(port.appels, contains('preparer:e1:verto:'));
      await _laisserPasserLAvis(tester);
    });

    testWidgets('mois deja dans un fichier Wise : l avertissement, et pourquoi '
        'un autre prestataire', (tester) async {
      final ServeurVersements s = ServeurVersements(
        personnes: <PersonneAVerser>[
          personne(fichierWiseLe: DateTime(2026, 12, 3)),
        ],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      expect(find.byKey(AVerifierVersement.cleFichier), findsOneWidget);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.wise));
      expect(find.byKey(PreparerVersement.cleMotif), findsNothing);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      await _toucher(tester, PreparerVersement.cleAction);
      expect(find.text(v.refus.motif), findsOneWidget);
      expect(port.cles, isEmpty);
      await _saisir(tester, PreparerVersement.cleMotif, ' À sa demande ');
      expect(find.text(v.refus.motif), findsNothing);
      await _toucher(tester, PreparerVersement.cleAction);
      expect(port.appels, contains('preparer:e1:verto:À sa demande'));
      expect(find.text(v.explication), findsOneWidget);
      expect(find.text('À sa demande'), findsOneWidget);
      await _laisserPasserLAvis(tester);
    });

    testWidgets('le pourquoi ecrit pour un autre prestataire ne part pas avec '
        'Wise', (tester) async {
      final FauxOrdres port = FauxOrdres(
        ServeurVersements(
          personnes: <PersonneAVerser>[
            personne(fichierWiseLe: DateTime(2026, 12, 3)),
          ],
        ),
      );
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      await _saisir(tester, PreparerVersement.cleMotif, 'À sa demande');
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.wise));
      await _toucher(tester, PreparerVersement.cleAction);
      expect(port.appels, contains('preparer:e1:wise:'));
      await _laisserPasserLAvis(tester);
    });

    testWidgets('prestataire refuse entre-temps : la cause ; aucun autre ne se '
        'choisit a la place de la personne ; le suivant a sa propre cle', (
      tester,
    ) async {
      const VoieVersement verto = VoieVersement.verto;
      const VoieVersement payoneer = VoieVersement.payoneer;
      final ServeurVersements s = ServeurVersements(
        voies: const <VoieVersement>[verto, payoneer],
        personnes: <PersonneAVerser>[
          personne(
            refus: const <VoieVersement, String?>{verto: null, payoneer: null},
          ),
        ],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      await _toucher(tester, PreparerVersement.cleVoie(verto));
      port.erreurGeste = const RefusVersement('versement_beneficiaire_absent');
      s.personnes[0] = personne(
        refus: const <VoieVersement, String?>{
          verto: 'versement_beneficiaire_absent',
          payoneer: null,
        },
      );
      await _toucher(tester, PreparerVersement.cleAction);
      attendreAvisEchec(tester, v.refus.compteAbsent);
      // Le bouton est au meme endroit : un second toucher ne doit pas payer par
      // un prestataire que personne n'a choisi.
      expect(find.byKey(PreparerVersement.cleAction), findsNothing);
      expect(_retenu(tester, PreparerVersement.cleVoie(verto)), isFalse);
      expect(_retenu(tester, PreparerVersement.cleVoie(payoneer)), isFalse);
      await _toucher(tester, PreparerVersement.cleVoie(payoneer));
      await _toucher(tester, PreparerVersement.cleAction);
      expect(port.appels, contains('preparer:e1:payoneer:'));
      expect(port.cles, hasLength(2));
      expect(port.cles.toSet(), hasLength(2));
      expect(s.ordres, hasLength(1));
      await _laisserPasserLAvis(tester);
    });

    testWidgets('aucun prestataire possible : les raisons, aucun bouton', (
      tester,
    ) async {
      await _monter(
        tester,
        FauxOrdres(
          ServeurVersements(
            personnes: <PersonneAVerser>[
              personne(
                refus: const <VoieVersement, String?>{
                  VoieVersement.wise: 'versement_beneficiaire_a_valider',
                  VoieVersement.verto: 'versement_plafond_unitaire',
                },
              ),
            ],
          ),
        ),
      );
      await _ouvrir(tester);
      expect(find.text(v.aucunPossible), findsOneWidget);
      await _toucher(tester, ligneE1);
      expect(find.text(v.refus.compteAValider), findsOneWidget);
      expect(find.text(v.refus.plafondUnitaire), findsOneWidget);
      expect(find.byKey(PreparerVersement.cleAction), findsNothing);
    });

    testWidgets('deux personnes preparent le meme mois : la seconde voit celui '
        'de la premiere', (tester) async {
      final ServeurVersements s = ServeurVersements(
        personnes: <PersonneAVerser>[personne()],
      );
      final FauxOrdres port = FauxOrdres(s, moi: 'Aicha Essai');
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      // Pendant ce temps, Karima prepare.
      await FauxOrdres(s).preparer(
        enseignantId: 'e1',
        mois: moisVersements,
        voie: VoieVersement.wise,
        cle: 'autre',
      );
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      await _toucher(tester, PreparerVersement.cleAction);
      expect(s.ordres, hasLength(1));
      attendreAvisEchec(tester, v.refus.ordreEnCours);
      expect(
        find.text(
          v.etat.aValider(par: 'Karima Essai', date: '24 décembre 2026'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('reponse perdue : « Verifier » retrouve le versement', (
      tester,
    ) async {
      final ServeurVersements s = ServeurVersements(
        personnes: <PersonneAVerser>[personne()],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      port.reponsePerdue = true;
      await _toucher(tester, PreparerVersement.cleAction);
      expect(find.text(v.inconnu.titre), findsOneWidget);
      expect(find.byKey(PreparerVersement.cleAction), findsNothing);
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(s.ordres, hasLength(1));
      expect(find.byKey(EtatVersement.clePhrase), findsOneWidget);
    });

    testWidgets('coupure avant le serveur : « Verifier » dit que rien n etait '
        'enregistre, et la meme cle repart', (tester) async {
      final ServeurVersements s = ServeurVersements(
        personnes: <PersonneAVerser>[personne()],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneE1);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      port.erreurGeste = TimeoutException('coupe');
      await _toucher(tester, PreparerVersement.cleAction);
      // La relecture echoue d'abord, puis passe.
      port.erreurLecture = TimeoutException('coupe');
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(find.text(v.inconnu.encore), findsOneWidget);
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(find.text(v.inconnu.rien), findsOneWidget);
      await _toucher(tester, PreparerVersement.cleAction);
      expect(port.cles, hasLength(2));
      expect(port.cles.toSet(), hasLength(1));
      expect(s.ordres, hasLength(1));
      await _laisserPasserLAvis(tester);
    });

    testWidgets('hors ligne : la phrase, aucun bouton', (tester) async {
      await _monter(
        tester,
        FauxOrdres(ServeurVersements(personnes: <PersonneAVerser>[personne()])),
        horsLigne: true,
      );
      await _ouvrir(tester, ligneE1);
      await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
      expect(find.byKey(PreparerVersement.cleAction), findsNothing);
      expect(find.text(t.admin.finance.pai.horsLigne), findsOneWidget);
    });
  });

  group('Faire le virement', () {
    testWidgets('pas encore valide : seulement l annuler', (tester) async {
      await _monter(
        tester,
        FauxOrdres(ServeurVersements(ordres: <OrdreVersement>[ordre()])),
      );
      await _ouvrir(tester, ligneO1);
      expect(find.byKey(DetailVersement.cleCommencer), findsNothing);
      expect(find.byKey(DetailVersement.cleEnvoi), findsNothing);
      expect(find.byKey(DetailVersement.cleAnnuler), findsOneWidget);
    });

    testWidgets('de « Faire ce virement » a « Envoye » : le compte se copie, '
        'deux touchers ne notent qu une fois', (tester) async {
      final List<String> copies = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall c) async {
          if (c.method == 'Clipboard.setData') {
            copies.add(
              (c.arguments as Map<Object?, Object?>)['text']! as String,
            );
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final ServeurVersements s = ServeurVersements(
        personnes: <PersonneAVerser>[personne()],
        ordres: <OrdreVersement>[valide()],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      expect(
        find.text(v.etat.valide(par: 'Aicha Essai', date: '23 décembre 2026')),
        findsOneWidget,
      );
      // Le numero entier ne se lit pas avant ce geste.
      expect(_contient('0000911234'), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      await _toucher(tester, DetailVersement.cleCommencer);
      expect(port.appels, contains('commencer:o1:false'));
      expect(_contient('Vous avez commencé ce virement'), findsOneWidget);
      expect(_contient('0000911234'), findsOneWidget);
      await _toucher(tester, BlocCompteAPayer.cleCopier('numero'));
      expect(find.text(t.compte.matriculeCopie), findsOneWidget);
      // A l'ecran, l'adresse porte des coupures invisibles ; copiee, non.
      await _toucher(tester, BlocCompteAPayer.cleCopier('courriel'));
      expect(copies, <String>['0000911234', 'fatou@test.invalid']);
      expect(find.byKey(BlocCompteAPayer.cleCopier('pays')), findsNothing);
      // Le compte entier est la : le masque ne le repete pas.
      expect(_contient('••••1234'), findsNothing);
      // Le pays s'aligne sur les autres valeurs, sans bouton.
      expect(
        tester.getTopLeft(find.text('Sénégal')).dx,
        tester.getTopLeft(find.text('Dakar')).dx,
      );
      // Le virement ne peut pas etre d'avant la validation.
      final ChampDate date = tester.widget(find.byType(ChampDate));
      expect(date.premier, s.ordres.single.decide!.le);
      expect(date.dernier, jourVersements);
      verifierUnSeulBoutonPlein(tester);

      await _toucher(tester, DetailVersement.cleEnvoi);
      expect(find.text(v.refus.reference), findsOneWidget);
      await _saisir(tester, DetailVersement.cleReference, 'VRT 001');
      await _toucher(tester, DetailVersement.cleEnvoi);
      expect(find.text(v.refus.reference), findsOneWidget);
      expect(s.notes, isEmpty);

      await _saisir(tester, DetailVersement.cleReference, ' VRT-2026-001 ');
      port.attente = Completer<void>();
      await tester.tap(find.byKey(DetailVersement.cleEnvoi));
      await tester.pump();
      await tester.tap(
        find.byKey(DetailVersement.cleEnvoi),
        warnIfMissed: false,
      );
      await tester.pump();
      port.attente!.complete();
      port.attente = null;
      await stabiliser(tester);
      expect(port.appels, contains('envoi:o1:VRT-2026-001:24'));
      expect(port.cles, hasLength(1));
      expect(s.notes, <String, int>{'o1': 1});
      expect(
        find.text(v.etat.parti(date: '24 décembre 2026', par: 'Karima Essai')),
        findsOneWidget,
      );
      expect(find.text(v.virement.fait), findsOneWidget);
      expect(find.byKey(DetailVersement.cleEnvoi), findsNothing);
      expect(_contient('0000911234'), findsNothing);
      // La liste suit : plus rien en cours, plus rien a verser.
      await _toucher(tester, FeuilleVersements.cleRetour);
      expect(find.text(v.enCours), findsNothing);
      expect(find.byKey(ligneE1), findsNothing);
      expect(find.text(v.traites), findsOneWidget);
      await _laisserPasserLAvis(tester);
    });

    testWidgets('la reponse de l envoi se perd : « Verifier » lit « Envoye », '
        'rien n est note deux fois', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      port.reponsePerdue = true;
      await _toucher(tester, DetailVersement.cleEnvoi);
      expect(find.text(v.inconnu.titre), findsOneWidget);
      // « Rien n'est encore note » serait faux.
      expect(find.byKey(EtatVersement.clePhrase), findsNothing);
      expect(find.byKey(DetailVersement.cleEnvoi), findsNothing);
      expect(find.byKey(DetailVersement.cleAnnuler), findsNothing);
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(_contient('Envoyé le'), findsOneWidget);
      expect(s.notes, <String, int>{'o1': 1});
    });

    testWidgets('coupure avant le serveur : la saisie reste, la meme cle '
        'repart', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      port.erreurGeste = TimeoutException('coupe');
      await _toucher(tester, DetailVersement.cleEnvoi);
      // Toujours pas de reponse : c'est dit, et on peut verifier encore.
      port.erreurLecture = TimeoutException('coupe');
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(find.text(v.inconnu.encore), findsOneWidget);
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(find.text(v.inconnu.rien), findsOneWidget);
      expect(find.text('VRT-1'), findsOneWidget);
      await _toucher(tester, DetailVersement.cleEnvoi);
      expect(s.notes, <String, int>{'o1': 1});
      expect(port.cles, hasLength(2));
      expect(port.cles.toSet(), hasLength(1));
      await _laisserPasserLAvis(tester);
    });

    testWidgets('refuse au moment de noter : la cause en haut, et pres du '
        'bouton ce qu il faut faire si l argent est parti', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port, taille: const Size(390, 844));
      await _ouvrir(tester, ligneO1);
      await _toucher(tester, DetailVersement.cleVoirCompte);
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      port.erreurGeste = const RefusVersement('versement_plafond_jour');
      await _toucher(tester, DetailVersement.cleEnvoi);
      attendreAvisEchec(tester, v.virement.refuse(cause: v.refus.plafondJour));
      expect(find.text(v.virement.refuseTitre), findsOneWidget);
      // Sous les yeux de la personne qui vient de toucher le bouton, au bas
      // d'un long compte.
      expect(
        find
            .text('${v.refus.plafondJour} ${v.virement.refuseSuite}')
            .hitTestable(),
        findsOneWidget,
      );
      expect(find.byKey(DetailVersement.cleEnvoi), findsOneWidget);
      expect(find.text('VRT-1'), findsOneWidget);
      // Un second essai dont la reponse se perd : « rien n'est note » n'est
      // plus sur, puis devient faux.
      port.reponsePerdue = true;
      await _toucher(tester, DetailVersement.cleEnvoi);
      expect(find.text(v.virement.refuseTitre), findsNothing);
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(_contient('Envoyé le'), findsOneWidget);
      expect(find.text(v.virement.refuseTitre), findsNothing);
      await _toucher(tester, DetailVersement.cleRetour);
      expect(find.text(v.virement.refuseTitre), findsNothing);
      expect(s.notes, <String, int>{'o1': 1});
    });

    testWidgets('refuse, puis la personne pense a annuler ou perd la '
        'connexion : ce qu il faut faire si l argent est parti reste dit', (
      tester,
    ) async {
      final StreamController<bool> coupe = StreamController<bool>()..add(false);
      addTearDown(coupe.close);
      final FauxOrdres port = FauxOrdres(
        ServeurVersements(
          ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
        ),
      );
      await _monter(tester, port, reseau: coupe.stream);
      await _ouvrir(tester, ligneO1);
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      port.erreurGeste = const RefusVersement('versement_plafond_jour');
      await _toucher(tester, DetailVersement.cleEnvoi);
      final Finder carte = find.text(
        '${v.refus.plafondJour} ${v.virement.refuseSuite}',
      );
      await _toucher(tester, DetailVersement.cleAnnuler);
      expect(find.byKey(DetailVersement.cleMotif), findsOneWidget);
      expect(carte, findsOneWidget);
      coupe.add(true);
      await stabiliser(tester);
      expect(find.byKey(DetailVersement.cleMotif), findsNothing);
      expect(find.text(t.admin.finance.pai.horsLigne), findsOneWidget);
      expect(carte, findsOneWidget);
      await _laisserPasserLAvis(tester);
    });

    testWidgets('refuse pendant qu une autre personne reprend le virement : ce '
        'qu il faut faire si l argent est parti reste dit', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      await FauxOrdres(s, moi: 'Aicha Essai').commencer('o1', reprendre: true);
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      port.erreurGeste = const RefusVersement('versement_plafond_jour');
      await _toucher(tester, DetailVersement.cleEnvoi);
      attendreAvisEchec(tester, v.virement.refuse(cause: v.refus.plafondJour));
      // Relu : le virement est maintenant a l'autre personne.
      expect(find.byKey(DetailVersement.cleEnvoi), findsNothing);
      expect(find.text(v.virement.reprendre), findsOneWidget);
      expect(
        find.text('${v.refus.plafondJour} ${v.virement.refuseSuite}'),
        findsOneWidget,
      );
    });

    testWidgets('montant change : « preparez-en un autre » avant le virement, '
        'jamais apres', (tester) async {
      const RefusVersement change = RefusVersement('versement_montant_change');
      final FauxOrdres port = FauxOrdres(
        ServeurVersements(ordres: <OrdreVersement>[valide()]),
      );
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      port.erreurGeste = change;
      await _toucher(tester, DetailVersement.cleCommencer);
      attendreAvisEchec(
        tester,
        '${v.refus.montantChange} ${v.refus.preparerAutre}',
      );
      await _toucher(tester, DetailVersement.cleCommencer);
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      port.erreurGeste = change;
      await _toucher(tester, DetailVersement.cleEnvoi);
      attendreAvisEchec(
        tester,
        v.virement.refuse(cause: v.refus.montantChange),
      );
      expect(_contient(v.refus.preparerAutre), findsNothing);
      expect(
        find.text('${v.refus.montantChange} ${v.virement.refuseSuite}'),
        findsOneWidget,
      );
    });

    testWidgets('une autre personne vient de le noter : c est dit, sans « rien '
        'n est note », et rien n est note deux fois', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      await _monter(tester, FauxOrdres(s));
      await _ouvrir(tester, ligneO1);
      final FauxOrdres aicha = FauxOrdres(s, moi: 'Aicha Essai');
      await aicha.commencer('o1', reprendre: true);
      await aicha.noterEnvoi(
        ordreId: 'o1',
        verseLe: jourVersements,
        reference: 'VRT-9',
        cle: 'autre-appareil',
      );
      await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
      await _toucher(tester, DetailVersement.cleEnvoi);
      attendreAvisEchec(tester, v.refus.dejaParti);
      expect(find.text(v.virement.refuseTitre), findsNothing);
      expect(
        find.text(v.etat.parti(date: '24 décembre 2026', par: 'Aicha Essai')),
        findsOneWidget,
      );
      expect(find.text('VRT-9'), findsOneWidget);
      expect(s.notes, <String, int>{'o1': 1});
    });

    testWidgets('deux personnes : la seconde ne voit pas le compte, et '
        'reprendre se dit', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide()],
      );
      final FauxOrdres aicha = FauxOrdres(s, moi: 'Aicha Essai');
      await _monter(tester, aicha);
      await _ouvrir(tester, ligneO1);
      // Karima commence pendant qu'Aicha regarde.
      await FauxOrdres(s).commencer('o1');
      await _toucher(tester, DetailVersement.cleCommencer);
      attendreAvisEchec(tester, v.refus.dejaPris);
      expect(_contient('Virement commencé par Karima Essai'), findsOneWidget);
      expect(_contient('0000911234'), findsNothing);
      expect(find.byKey(DetailVersement.cleEnvoi), findsNothing);
      expect(find.byKey(DetailVersement.cleAnnuler), findsNothing);
      expect(find.text(v.virement.reprendre), findsOneWidget);
      expect(find.text(v.virement.reprendrePhrase), findsOneWidget);
      await _toucher(tester, DetailVersement.cleCommencer);
      expect(aicha.appels, contains('commencer:o1:true'));
      expect(_contient('Vous avez commencé ce virement'), findsOneWidget);
      expect(_contient('0000911234'), findsOneWidget);
    });

    testWidgets('rouvert par la personne qui l a commence : le compte se relit '
        'sur demande, jamais tout seul', (tester) async {
      final FauxOrdres port = FauxOrdres(
        ServeurVersements(
          ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
        ),
      );
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      expect(_contient('0000911234'), findsNothing);
      expect(
        port.appels.where((String a) => a.startsWith('commencer')),
        isEmpty,
      );
      verifierUnSeulBoutonPlein(tester);
      port.erreurGeste = TimeoutException('coupe');
      await _toucher(tester, DetailVersement.cleVoirCompte);
      attendreAvisEchec(tester, v.virement.compteEchec);
      await _toucher(tester, DetailVersement.cleVoirCompte);
      expect(_contient('0000911234'), findsOneWidget);
    });

    testWidgets(
      'un premier virement revenu, un fichier Wise : a verifier avant '
      'de payer, plus apres',
      (tester) async {
        await _monter(
          tester,
          FauxOrdres(
            ServeurVersements(
              ordres: <OrdreVersement>[
                valide(
                  fichierWiseLe: DateTime(2026, 12, 3),
                  precedent: PrecedentVersement(
                    revenu: true,
                    voie: VoieVersement.payoneer,
                    montant: usd(12000),
                    etape: etape(
                      'Aicha Essai',
                      jours: 3,
                      motif: 'Compte fermé',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await _ouvrir(tester, ligneO1);
        expect(find.byKey(AVerifierVersement.clePrecedent), findsOneWidget);
        expect(find.text(v.precedent.revenuTitre), findsOneWidget);
        expect(find.byKey(AVerifierVersement.cleFichier), findsOneWidget);
        await _toucher(tester, DetailVersement.cleCommencer);
        expect(find.byKey(AVerifierVersement.cleFichier), findsOneWidget);
        await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
        await _toucher(tester, DetailVersement.cleEnvoi);
        expect(_contient('Envoyé le'), findsOneWidget);
        expect(find.byKey(AVerifierVersement.clePrecedent), findsNothing);
        expect(find.byKey(AVerifierVersement.cleFichier), findsNothing);
        await _laisserPasserLAvis(tester);
      },
    );

    testWidgets('compte d un proche : il se dit encore quand le compte entier '
        'est affiche', (tester) async {
      await _monter(
        tester,
        FauxOrdres(
          ServeurVersements(
            ordres: <OrdreVersement>[valide(lien: LienTitulaire.conjoint)],
          ),
        ),
      );
      await _ouvrir(tester, ligneO1);
      final String proche = t.admin.finance.paieWise.compteTiers(
        lien: lienTitulaireDirection(LienTitulaire.conjoint),
      );
      expect(find.text(proche), findsOneWidget);
      await _toucher(tester, DetailVersement.cleCommencer);
      expect(_contient('0000911234'), findsOneWidget);
      expect(find.text(proche), findsOneWidget);
    });

    testWidgets('hors ligne : aucun geste', (tester) async {
      await _monter(
        tester,
        FauxOrdres(ServeurVersements(ordres: <OrdreVersement>[valide()])),
        horsLigne: true,
      );
      await _ouvrir(tester, ligneO1);
      expect(find.byKey(DetailVersement.cleCommencer), findsNothing);
      expect(find.byKey(DetailVersement.cleAnnuler), findsNothing);
      expect(find.text(t.admin.finance.pai.horsLigne), findsOneWidget);
    });

    testWidgets('un prestataire ou un etat que cette version ne connait pas : '
        'en lecture', (tester) async {
      await _monter(
        tester,
        FauxOrdres(
          ServeurVersements(
            ordres: <OrdreVersement>[
              copie(ordre(voie: null), etat: EtatOrdreVersement.valide),
            ],
          ),
        ),
      );
      await _ouvrir(tester, ligneO1);
      expect(find.text(v.etat.inconnu), findsOneWidget);
      expect(find.byKey(DetailVersement.cleCommencer), findsNothing);
      expect(find.byKey(DetailVersement.cleAnnuler), findsNothing);
    });
  });

  group('Le retour et l annulation', () {
    testWidgets(
      '« L argent est revenu » : motif obligatoire, le mois redevient '
      'a verser',
      (tester) async {
        final ServeurVersements s = ServeurVersements(
          ordres: <OrdreVersement>[parti()],
        );
        final FauxOrdres port = FauxOrdres(s);
        await _monter(tester, port);
        await _ouvrir(tester, ligneO1);
        await _toucher(tester, DetailVersement.cleRetour);
        expect(find.text(v.retour.phrase), findsOneWidget);
        await _toucher(tester, DetailVersement.cleConfirmer);
        expect(find.text(v.refus.motif), findsOneWidget);
        expect(
          port.appels.where((String a) => a.startsWith('retour')),
          isEmpty,
        );
        await _saisir(tester, DetailVersement.cleMotif, 'Compte fermé');
        await _toucher(tester, DetailVersement.cleConfirmer);
        expect(port.appels, contains('retour:o1:Compte fermé'));
        expect(
          find.text(
            v.etat.retourne(par: 'Karima Essai', date: '24 décembre 2026'),
          ),
          findsOneWidget,
        );
        expect(
          find.text(t.comptable.validation.motif(motif: 'Compte fermé')),
          findsOneWidget,
        );
        expect(find.byKey(DetailVersement.cleRetour), findsNothing);
        await _toucher(tester, FeuilleVersements.cleRetour);
        expect(find.byKey(ligneE1), findsOneWidget);
        await _laisserPasserLAvis(tester);
      },
    );

    testWidgets('annuler un virement commence : dit quoi faire si l argent est '
        'parti ; « Garder » ne change rien', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      await _toucher(tester, DetailVersement.cleAnnuler);
      expect(find.text(v.annulation.phraseCommence), findsOneWidget);
      await tester.tap(find.text(v.annulation.garder));
      await stabiliser(tester);
      expect(find.byKey(DetailVersement.cleEnvoi), findsOneWidget);
      expect(port.appels.where((String a) => a.startsWith('annuler')), isEmpty);
      await _toucher(tester, DetailVersement.cleAnnuler);
      await _saisir(tester, DetailVersement.cleMotif, 'Doublon');
      await _toucher(tester, DetailVersement.cleConfirmer);
      expect(
        find.text(v.etat.annule(par: 'Karima Essai', date: '24 décembre 2026')),
        findsOneWidget,
      );
      expect(
        find.text(t.comptable.validation.motif(motif: 'Doublon')),
        findsOneWidget,
      );
      expect(find.text(v.annulation.fait), findsOneWidget);
      await _laisserPasserLAvis(tester);
    });

    testWidgets('annulation sans reponse : verifiee, la saisie se referme sur '
        'un versement annule', (tester) async {
      final FauxOrdres port = FauxOrdres(
        ServeurVersements(ordres: <OrdreVersement>[valide()]),
      );
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      await _toucher(tester, DetailVersement.cleAnnuler);
      await _saisir(tester, DetailVersement.cleMotif, 'Doublon');
      port.reponsePerdue = true;
      await _toucher(tester, DetailVersement.cleConfirmer);
      expect(find.text(v.inconnu.titre), findsOneWidget);
      await _toucher(tester, ResultatInconnu.cleVerifier);
      expect(
        find.text(v.etat.annule(par: 'Karima Essai', date: '24 décembre 2026')),
        findsOneWidget,
      );
      expect(find.byKey(DetailVersement.cleMotif), findsNothing);
      expect(find.byKey(DetailVersement.cleConfirmer), findsNothing);
    });

    testWidgets('annulation refusee : l argent vient de partir, le versement '
        'est relu', (tester) async {
      final ServeurVersements s = ServeurVersements(
        ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
      );
      final FauxOrdres port = FauxOrdres(s);
      await _monter(tester, port);
      await _ouvrir(tester, ligneO1);
      await _toucher(tester, DetailVersement.cleAnnuler);
      await FauxOrdres(s).noterEnvoi(
        ordreId: 'o1',
        verseLe: jourVersements,
        reference: 'VRT-1',
        cle: 'autre-appareil',
      );
      await _saisir(tester, DetailVersement.cleMotif, 'Doublon');
      await _toucher(tester, DetailVersement.cleConfirmer);
      attendreAvisEchec(tester, v.refus.nonAnnulable);
      expect(_contient('Envoyé le'), findsOneWidget);
      expect(find.byKey(DetailVersement.cleRetour), findsOneWidget);
    });
  });

  testWidgets('d un bout a l autre, a deux : la ligne, la feuille et « A '
      'valider » changent ensemble ; la paie est notee une fois', (
    tester,
  ) async {
    final ServeurVersements s = ServeurVersements(
      personnes: <PersonneAVerser>[personne()],
    );
    final FauxOrdres port = FauxOrdres(s);
    final FauxValidations validations = FauxValidations(s, moi: 'Karima Essai');
    void connecter(String qui) => validations.moi = port.moi = qui;
    Future<void> fermer() async {
      Navigator.of(tester.element(find.byType(FeuilleVersements))).pop();
      await stabiliser(tester);
      await _laisserPasserLAvis(tester);
      await stabiliser(tester);
    }

    final Key demande = AValiderBloc.cleDemande('n1');
    await _monter(tester, port, validations: validations);
    expect(find.byKey(AValiderBloc.cleVide), findsOneWidget);

    // Karima prepare : la demande attend quelqu'un d'autre.
    await _ouvrir(tester, ligneE1);
    await _toucher(tester, PreparerVersement.cleVoie(VoieVersement.verto));
    await _toucher(tester, PreparerVersement.cleAction);
    await fermer();
    expect(find.text(v.enCoursNombre(n: 1)), findsOneWidget);
    expect(find.byKey(demande), findsOneWidget);
    expect(find.text(t.comptable.validation.votreDemandeTitre), findsOneWidget);

    // Aicha valide ; la feuille se ferme par son bouton.
    connecter('Aicha Essai');
    await _monter(tester, port, validations: validations);
    await _toucher(tester, demande);
    await _toucher(tester, FeuilleDecisionValidation.cleValider);
    expect(find.byKey(AValiderBloc.cleVide), findsOneWidget);
    await tester.tap(find.text(t.comptable.validation.fermer));
    await stabiliser(tester);

    // Karima fait le virement, puis le note.
    connecter('Karima Essai');
    await _monter(tester, port, validations: validations);
    final Key ordreN1 = FeuilleVersements.cleOrdre('n1');
    await _ouvrir(tester, ordreN1);
    await _toucher(tester, DetailVersement.cleCommencer);
    await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
    await _toucher(tester, DetailVersement.cleEnvoi);
    await fermer();
    expect(find.text(v.enCoursNombre(n: 1)), findsNothing);
    expect(
      find.text(v.etat.parti(date: '24 décembre 2026', par: 'Karima Essai')),
      findsOneWidget,
    );
    expect(s.notes, <String, int>{'n1': 1});

    // Le prestataire rend l'argent : le mois redevient a verser.
    await _ouvrir(tester, ordreN1);
    await _toucher(tester, DetailVersement.cleRetour);
    await _saisir(tester, DetailVersement.cleMotif, 'Compte fermé');
    await _toucher(tester, DetailVersement.cleConfirmer);
    await _toucher(tester, FeuilleVersements.cleRetour);
    expect(find.byKey(ligneE1), findsOneWidget);
    await fermer();
    expect(
      find.text(v.etat.retourne(par: 'Karima Essai', date: '24 décembre 2026')),
      findsOneWidget,
    );
  });

  testWidgets('double verification : le code est demande, et le geste rejoue '
      'une fois, pour la comptabilite aussi', (tester) async {
    final ServeurVersements s = ServeurVersements(
      ordres: <OrdreVersement>[valide()],
    );
    final FauxOrdres port = FauxOrdres(s);
    final _Mfa mfa = _Mfa();
    await _monter(tester, port, mfa: mfa);
    await _ouvrir(tester, ligneO1);
    port.erreurGeste = const RefusVersement(RefusVersement.doubleVerification);
    await _toucher(tester, DetailVersement.cleCommencer);
    await _saisir(tester, CleDoubleVerification.champ, '123456');
    await _toucher(tester, CleDoubleVerification.confirmer);
    expect(mfa.codes, <String>['123456']);
    expect(
      port.appels.where((String a) => a == 'commencer:o1:false'),
      hasLength(2),
    );
    expect(_contient('0000911234'), findsOneWidget);
  });

  testWidgets('double verification : la feuille du code se referme sans code, '
      'rien ne se rejoue, la cause est dite et le geste reste', (tester) async {
    final ServeurVersements s = ServeurVersements(
      ordres: <OrdreVersement>[valide()],
    );
    final FauxOrdres port = FauxOrdres(s);
    final _Mfa mfa = _Mfa();
    await _monter(tester, port, mfa: mfa);
    await _ouvrir(tester, ligneO1);
    port.erreurGeste = const RefusVersement(RefusVersement.doubleVerification);
    await _toucher(tester, DetailVersement.cleCommencer);
    Navigator.of(tester.element(find.byKey(CleDoubleVerification.champ))).pop();
    await stabiliser(tester);
    expect(mfa.codes, isEmpty);
    expect(
      port.appels.where((String a) => a == 'commencer:o1:false'),
      hasLength(1),
    );
    expect(find.text(v.refus.doubleVerification), findsWidgets);
    expect(_contient('0000911234'), findsNothing);
    expect(find.byKey(DetailVersement.cleCommencer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la feuille se ferme pendant l envoi : l avis dit le resultat, '
      'la ligne suit', (tester) async {
    final ServeurVersements s = ServeurVersements(
      ordres: <OrdreVersement>[valide(par: 'Karima Essai')],
    );
    final FauxOrdres port = FauxOrdres(s);
    await _monter(tester, port);
    await _ouvrir(tester, ligneO1);
    await _saisir(tester, DetailVersement.cleReference, 'VRT-1');
    port.attente = Completer<void>();
    await tester.tap(find.byKey(DetailVersement.cleEnvoi));
    await tester.pump();
    Navigator.of(tester.element(find.byType(FeuilleVersements))).pop();
    await stabiliser(tester);
    port.attente!.complete();
    port.attente = null;
    await stabiliser(tester);
    expect(find.text(v.virement.fait), findsOneWidget);
    expect(find.text(v.enCoursNombre(n: 1)), findsNothing);
    expect(tester.takeException(), isNull);
    await _laisserPasserLAvis(tester);
  });

  group('Les phrases', () {
    test('chaque refus du serveur a la sienne ; les gardes internes, qu aucun '
        'bouton ne declenche, ont la phrase generale', () {
      const Set<String> internes = <String>{
        'versement_voie_inconnue',
        'versement_cle_deja_utilisee',
        'versement_ordre_fige',
        'versement_beneficiaire_fige',
        'versement_note_incoherente',
        'versement_lie_a_un_ordre',
      };
      final Set<String> cles = clesRefusDuServeur();
      expect(cles, containsAll(internes));
      final Map<String, String> phrases = <String, String>{
        for (final String cle in cles.difference(internes))
          cle: phraseRefusVersement(cle, voie: VoieVersement.verto),
      };
      expect(phrases, hasLength(greaterThan(20)));
      phrases.forEach((String cle, String phrase) {
        expect(phrase, isNot(v.refus.general), reason: cle);
      });
      expect(phraseRefusVersement('versement_inconnu'), v.refus.general);
    });
  });

  group('Garde d interface', () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    final PrecedentVersement revenu = PrecedentVersement(
      revenu: true,
      voie: VoieVersement.payoneer,
      montant: usd(12000),
      etape: etape('Aicha Essai', jours: 3, motif: 'Compte fermé'),
    );
    final List<
      ({String nom, OrdreVersement? o, PersonneAVerser? p, List<Key> gestes})
    >
    scenes =
        <
          ({
            String nom,
            OrdreVersement? o,
            PersonneAVerser? p,
            List<Key> gestes,
          })
        >[
          (
            nom: 'a valider',
            o: ordre(
              motifAutreVoie: 'À sa demande, pour ce mois.',
              fichierWiseLe: DateTime(2026, 12, 3),
            ),
            p: null,
            gestes: const <Key>[],
          ),
          (
            nom: 'commence',
            o: valide(par: 'Karima Essai', lien: LienTitulaire.conjoint),
            p: null,
            gestes: const <Key>[DetailVersement.cleVoirCompte],
          ),
          (
            nom: 'commence par une autre',
            o: valide(par: 'Aicha Essai', precedent: revenu),
            p: null,
            gestes: const <Key>[],
          ),
          (
            nom: 'annuler',
            o: valide(par: 'Karima Essai'),
            p: null,
            gestes: const <Key>[DetailVersement.cleAnnuler],
          ),
          (
            nom: 'revenu',
            o: parti(),
            p: null,
            gestes: const <Key>[DetailVersement.cleRetour],
          ),
          (
            nom: 'a preparer',
            o: null,
            p: personne(fichierWiseLe: DateTime(2026, 12, 3)),
            gestes: <Key>[PreparerVersement.cleVoie(VoieVersement.verto)],
          ),
        ];
    for (final AppLocale langue in AppLocale.values) {
      for (final (double largeur, double texte) in <(double, double)>[
        (320, 2),
        (390, 1),
        (1280, 1),
        (1440, 1),
      ]) {
        testWidgets('${langue.languageCode} $largeur x$texte', (tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final bool arabe = langue == AppLocale.ar;
          Future<void> monterLe(
            ServeurVersements s, {
            PortValidationsFinance? validations,
          }) => _monter(
            tester,
            FauxOrdres(s),
            taille: Size(largeur, 6000),
            texte: texte,
            sens: arabe ? TextDirection.rtl : TextDirection.ltr,
            validations: validations,
          );
          void controler(String ou, Type feuille) {
            expect(tester.takeException(), isNull, reason: ou);
            final Finder f = find.byType(feuille);
            final BuildContext context = tester.element(f);
            expect(
              MediaQuery.textScalerOf(context).scale(1),
              texte,
              reason: ou,
            );
            expect(
              Directionality.of(context) == TextDirection.rtl,
              arabe,
              reason: ou,
            );
            expect(
              motsCoupes(tester, f, traitDUnionPermis: true),
              isEmpty,
              reason: ou,
            );
            // Deux textes d'avant ce lot, bien lus (vus sur les captures) : une
            // parenthese ouverte apres un mot latin se range avec lui.
            final Set<String> lisibles = <String>{
              t.comptable.beneficiaires.recevoir.wise.champ.swift,
              'Fatou Essai (RA-26-4817)',
            };
            expect(
              paragraphesRtlBrouilles(tester)
                  .where((String texte) => !lisibles.contains(texte)),
              isEmpty,
              reason: ou,
            );
            for (final Element e
                in find
                    .descendant(of: f, matching: find.byType(BoutonIcone))
                    .evaluate()) {
              expect(e.size!.shortestSide, greaterThanOrEqualTo(48));
            }
            verifierUnSeulBoutonPlein(tester);
          }

          for (final scene in scenes) {
            await monterLe(
              ServeurVersements(
                ordres: <OrdreVersement>[?scene.o],
                personnes: <PersonneAVerser>[?scene.p],
              ),
            );
            await _ouvrir(tester);
            controler('${scene.nom}, liste', FeuilleVersements);
            await _toucher(tester, scene.o == null ? ligneE1 : ligneO1);
            for (final Key geste in scene.gestes) {
              await _toucher(tester, geste);
            }
            controler(scene.nom, FeuilleVersements);
            // Sans isolat, le masque se lirait « 1234•••• » en arabe.
            if (arabe && scene.nom == 'a valider') {
              expect(find.text('\u2068••••1234\u2069'), findsOneWidget);
            }
          }
          // La meme demande, lue par la personne qui decide.
          final ServeurVersements s = ServeurVersements(
            ordres: <OrdreVersement>[scenes.first.o!],
          );
          await monterLe(s, validations: FauxValidations(s));
          await _toucher(tester, AValiderBloc.cleDemande('o1'));
          controler('decision', FeuilleDecisionValidation);
        });
      }
    }
  });

  test('une fonction absente du serveur reste une capacite, pas une panne', () {
    expect(
      const VersementOrdresIndisponibles().tableau(),
      throwsA(isA<CapaciteIndisponible>()),
    );
  });
}
