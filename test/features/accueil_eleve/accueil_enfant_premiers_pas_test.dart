// L'accueil de l'enfant avant son premier cours (01/01/2027) : ses cours de la
// semaine, son livre et son jeu, chacun seulement si le serveur le dit ; et
// l'entree fermee, sans un mot d'argent. Prenoms inventes.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncValue, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart'
    show BandeauAccesEnfant, accesAppelantProvider;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart'
    show accesLivreClasseProvider;

import '../../router/support_routeur.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/progression_factice.dart';

Future<void> _monter(
  WidgetTester tester, {
  required int rang,
  bool livreOuvert = true,
  bool dejaEuCours = false,
  bool entreeFermee = false,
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
        (Ref _) async =>
            progressionFactice(validees: 0, rang: rang, page: null),
      ),
      historiqueSeancesProvider.overrideWith(
        (Ref _, String _) async => HistoriqueSeances(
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
              debut: maintenant.add(Duration(days: jours, minutes: 5)),
              fin: maintenant.add(Duration(days: jours, minutes: 50)),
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
}
