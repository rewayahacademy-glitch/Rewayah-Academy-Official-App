// L'accueil de l'enfant avant son premier cours (01/01/2027) : ses cours de la
// semaine, son livre et son jeu, chacun seulement si le serveur le dit ; et
// l'entree fermee, sans un mot d'argent. Prenoms inventes.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncValue, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart'
    show BandeauAccesEnfant, accesAppelantProvider;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart'
    show accesLivreClasseProvider;
import 'package:rewayah_academy/features/tc_catalogue/routes_tc_b.dart'
    show RoutesTcB;

import '../../router/support_routeur.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/progression_factice.dart';

Future<void> _monter(
  WidgetTester tester, {
  required int rang,
  bool livreOuvert = true,
  bool dejaEuCours = false,
  bool entreeFermee = false,
  String? cohorte = 'enfant_6_9',
  MoisDeCours? mois,
  Duration dans = const Duration(minutes: 5),
  bool horsLigne = false,
}) async {
  final SessionState session = sessionActive(AppRole.student);
  final DateTime maintenant = DateTime.now();
  await monterRouteur(
    tester,
    Routes.eleve,
    source: FausseSourceSession(session),
    taille: const Size(390, 1400),
    planFil: planFilPour(session),
    surcharges: <Override>[
      maProgressionProvider(session.profileId!).overrideWith(
        (Ref _) async => progressionFactice(
          validees: 0,
          rang: rang,
          page: null,
          cohorte: cohorte,
        ),
      ),
      historiqueSeancesProvider.overrideWith(
        (Ref _, String _) async => mois != null
            // Le refus du serveur a l'enfant de 6 a 9 ans.
            ? null
            : HistoriqueSeances(
                seances: <SeancePassee>[
                  if (dejaEuCours)
                    SeancePassee(
                      seanceId: 's0',
                      debut: maintenant.subtract(const Duration(days: 3)),
                      presence: PresencePoint.presente,
                      reponse: ReponsePoint.aRenforcer,
                    ),
                ],
              ),
      ),
      moisDeCoursProvider.overrideWith((Ref _, CleMoisDeCours cle) async {
        expect(mois, isNotNull, reason: 'le mois ne se lit qu apres un refus');
        expect(cle.eleveId, session.profileId);
        return mois!;
      }),
      if (horsLigne)
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
      accesLivreClasseProvider.overrideWith(
        (Ref _, LivreClasse _) async => livreOuvert,
      ),
      accesAppelantProvider.overrideWithValue(
        AsyncValue<AccesBeneficiaire?>.data(
          AccesBeneficiaire(
            eleveId: session.profileId!,
            prenom: 'Amina',
            etatAffiche: EtatAccesAffiche.sansEcheance,
            seancesPayantesOuvertes: !entreeFermee,
          ),
        ),
      ),
      seancesProvider.overrideWith(
        (Ref _) async => <Seance>[
          for (final int jours in const <int>[0, 2, 4, 9])
            Seance(
              id: 's$jours',
              debut: maintenant.add(Duration(days: jours) + dans),
              fin: maintenant.add(Duration(days: jours, minutes: 45) + dans),
              statut: StatutSeance.planifiee,
              eleveId: session.profileId!,
              elevePrenom: 'Amina',
              eleveIdentifiant: 'RA-26-0001',
              enseignantId: 't1',
              enseignantPrenom: 'Salma',
              enseignantIdentifiant: 'RA-26-0002',
              groupeId: 'g1',
            ),
        ],
      ),
    ],
  );
  await stabiliser(tester);
}

/// Un cours fini d'il y a [jours] jours.
CoursFini _fini(int jours, StatutSeance statut) {
  final DateTime debut = DateTime.now().subtract(Duration(days: jours));
  return CoursFini(
    seance: Seance(
      id: 'f$jours',
      debut: debut,
      fin: debut.add(const Duration(minutes: 45)),
      statut: statut,
      eleveId: 'p-student',
      elevePrenom: 'Amina',
      eleveIdentifiant: 'RA-26-0001',
      enseignantId: 't1',
      enseignantPrenom: 'Salma',
      enseignantIdentifiant: 'RA-26-0002',
      groupeId: 'g1',
    ),
  );
}

void main() {
  final Finder livre = find.text(t.cartesEleve.tonLivre);
  final Finder jeu = find.text(t.cartesEleve.jeuAvec);
  final Finder cours = find.text(t.cartesEleve.tesProchainsCours);

  testWidgets('avant son premier cours, aux lettres : ses cours, son livre, '
      'son jeu', (WidgetTester tester) async {
    await _monter(tester, rang: 0);
    expect(cours, findsOneWidget);
    expect(livre, findsOneWidget);
    expect(jeu, findsOneWidget);
    // Les deux cours de la semaine, jamais celui de dans neuf jours.
    final Iterable<String> heures = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text w) => w.data ?? '')
        .where((String s) => s.contains(t.cartesEleve.separateur))
        .where((String s) => RegExp(r'\d{2}:\d{2}').allMatches(s).length == 2);
    expect(heures, hasLength(1));
  });

  testWidgets('a une autre etape : le livre, sans le jeu des lettres', (
    WidgetTester tester,
  ) async {
    await _monter(tester, rang: 1);
    expect(livre, findsOneWidget);
    expect(jeu, findsNothing);
  });

  testWidgets('un livre ferme ne se propose pas', (WidgetTester tester) async {
    await _monter(tester, rang: 0, livreOuvert: false);
    expect(cours, findsOneWidget);
    expect(livre, findsNothing);
    expect(jeu, findsNothing);
  });

  testWidgets('apres un premier cours, ces lignes laissent la place a la '
      'derniere fois', (WidgetTester tester) async {
    await _monter(tester, rang: 0, dejaEuCours: true);
    expect(find.text(t.cartesEleve.relisVu), findsOneWidget);
    expect(cours, findsNothing);
    expect(livre, findsNothing);
  });

  testWidgets('entree fermee : la phrase de l enfant, pas de Rejoindre, ses '
      'livres', (WidgetTester tester) async {
    await _monter(tester, rang: 0, entreeFermee: true);
    expect(find.byKey(BandeauAccesEnfant.cle), findsOneWidget);
    expect(find.text(t.eleve.accueil.rejoindre), findsNothing);
    expect(livre, findsOneWidget);
    expect(
      find.textContaining(
        RegExp(r'pay|\$|€|solde|factur', caseSensitive: false),
      ),
      findsNothing,
    );
  });

  testWidgets('6 a 9 ans, l historique refuse : ses premiers pas sont la, et '
      'jamais la derniere fois', (WidgetTester tester) async {
    await _monter(
      tester,
      rang: 0,
      mois: const MoisDeCours(cours: <CoursFini>[]),
    );
    expect(cours, findsOneWidget);
    expect(livre, findsOneWidget);
    expect(jeu, findsOneWidget);
    expect(find.text(t.cartesEleve.relisVu), findsNothing);
  });

  testWidgets('6 a 9 ans, un cours deja donne : plus de premiers pas', (
    WidgetTester tester,
  ) async {
    final CoursFini donne = _fini(3, StatutSeance.terminee);
    await _monter(
      tester,
      rang: 0,
      mois: MoisDeCours(
        cours: <CoursFini>[donne],
        premier: donne.seance.debut,
        dernier: donne.seance.debut,
      ),
    );
    expect(cours, findsNothing);
    expect(livre, findsNothing);
  });

  test('un premier cours annule n est pas un cours donne', () {
    MoisDeCours lu(List<CoursFini> cours, DateTime premier) =>
        MoisDeCours(cours: cours, premier: premier);
    final CoursFini annule = _fini(5, StatutSeance.annulee);
    final CoursFini donne = _fini(2, StatutSeance.terminee);
    final DateTime p = annule.seance.debut;
    expect(lu(<CoursFini>[annule], p).aucunCoursDonne, isTrue);
    expect(lu(<CoursFini>[annule, donne], p).aucunCoursDonne, isFalse);
    // Le premier est d'un autre mois : donne, faute de le lire.
    final DateTime avant = p.subtract(const Duration(days: 60));
    expect(lu(<CoursFini>[annule], avant).aucunCoursDonne, isFalse);
    expect(lu(const <CoursFini>[], avant).aucunCoursDonne, isFalse);
  });

  for (final (String cohorte, AgeLivre age) in const <(String, AgeLivre)>[
    ('enfant_10_13', AgeLivre.enfants),
    ('ado_14_17', AgeLivre.adolescents),
    ('adulte_18_plus', AgeLivre.adultes),
  ]) {
    testWidgets('$cohorte : le jeu de son age', (WidgetTester tester) async {
      await _monter(tester, rang: 0, cohorte: cohorte);
      final bool enfant = age == AgeLivre.enfants;
      expect(jeu, enfant ? findsOneWidget : findsNothing);
      expect(
        find.text(t.livresClasse.jeuPoints.titre),
        enfant ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.text(t.livresClasse.jouer));
      await stabiliser(tester);
      expect(
        GoRouter.of(tester.element(find.byType(Scaffold).last))
            .state
            .uri
            .queryParameters[RoutesTcB.parametreAge],
        age.name,
      );
      // La voix du jeu se tait avec lui.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 7));
    });
  }

  testWidgets('un age que le serveur ne dit pas : pas de jeu', (
    WidgetTester tester,
  ) async {
    await _monter(tester, rang: 0, cohorte: null);
    expect(livre, findsOneWidget);
    expect(find.text(t.livresClasse.jouer), findsNothing);
  });

  for (final int minutes in const <int>[4, 12, -3]) {
    testWidgets('hors ligne, cours a $minutes min : l attente se lit sous '
        'Rejoindre', (WidgetTester tester) async {
      await _monter(
        tester,
        rang: 0,
        dans: Duration(minutes: minutes),
        horsLigne: true,
      );
      expect(find.text(t.eleve.accueil.rejoindre), findsOneWidget);
      expect(find.text(t.eleve.accueil.horsLigneDetail), findsOneWidget);
    });
  }

  testWidgets('entree fermee a l heure du cours : rien n invite a entrer', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      rang: 0,
      entreeFermee: true,
      dans: const Duration(minutes: -3),
    );
    expect(find.byKey(BandeauAccesEnfant.cle), findsOneWidget);
    expect(find.text(t.eleve.accueil.coursEnDirect), findsNothing);
    expect(find.text(t.etat.cestLHeure), findsNothing);
    expect(find.text(t.eleve.accueil.prochainCours), findsNothing);
  });
}
