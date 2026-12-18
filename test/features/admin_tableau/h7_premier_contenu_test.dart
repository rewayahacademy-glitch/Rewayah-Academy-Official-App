// H7 (17/12/2026, directeur : « les pages se chargent tres difficilement
// [...] surtout la page d'accueil ») : le tableau de bord montre ses chiffres
// avant de lancer les lectures secondaires, et les compteurs de la barre
// attendent ce premier contenu ([attendrePremierContenu]).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart';
import 'package:rewayah_academy/core/candidature/attentes_recrutement.dart';
import 'package:rewayah_academy/core/candidature/port_prevenir_candidats.dart';
import 'package:rewayah_academy/core/dossier/service_validation.dart';
import 'package:rewayah_academy/core/fluidite/premier_contenu.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/features/admin_tableau/bento_vivant.dart';
import 'package:rewayah_academy/features/admin_tableau/tableau_de_bord_page.dart';
import 'package:rewayah_academy/features/com_messages/non_lus_messages.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../../support/harnais.dart';

/// Compte les lectures des compteurs de la barre.
class _CompteursComptes implements PortCompteurs {
  _CompteursComptes(this.appels);

  final List<String> appels;

  @override
  Future<CompteursGestion> lire() {
    appels.add('compteurs');
    return Future<CompteursGestion>.value(const CompteursGestion());
  }
}

void main() {
  group('PremierContenu', () {
    test('sans demande, rien n attend', () async {
      final PremierContenu passage = PremierContenu();
      expect(passage.prioritaire, isFalse);
      await passage.libre;
    });

    test('une demande retient les lectures jusqu a la liberation', () async {
      final PremierContenu passage = PremierContenu()..demander();
      var parti = false;
      unawaited(passage.libre.then((_) => parti = true));
      await Future<void>.delayed(Duration.zero);
      expect(parti, isFalse);
      passage.liberer();
      await Future<void>.delayed(Duration.zero);
      expect(parti, isTrue);
      expect(passage.prioritaire, isFalse);
    });

    test('une lecture remplacee pendant l attente n appelle rien', () async {
      final ProviderContainer conteneur = ProviderContainer();
      addTearDown(conteneur.dispose);
      final PremierContenu passage = conteneur.read(premierContenuProvider)
        ..demander();
      var appels = 0;
      final FutureProvider<int> lecture = FutureProvider<int>((Ref ref) async {
        await attendrePremierContenu(ref);
        appels++;
        return appels;
      });
      final ProviderSubscription<AsyncValue<int>> abonnement = conteneur.listen(
        lecture,
        (_, _) {},
      );
      addTearDown(abonnement.close);
      await Future<void>.delayed(Duration.zero);
      // Relancee pendant l'attente : la premiere lecture est remplacee.
      conteneur.invalidate(lecture);
      conteneur.read(lecture);
      await Future<void>.delayed(Duration.zero);
      passage.liberer();
      await conteneur.read(lecture.future);
      await Future<void>.delayed(Duration.zero);
      expect(appels, 1);
    });
  });

  testWidgets('les lectures secondaires partent apres les chiffres', (
    WidgetTester tester,
  ) async {
    final Completer<IndicateursAdmin> chiffres = Completer<IndicateursAdmin>();
    final List<String> appels = <String>[];
    await tester.pumpWidget(
      hote(
        TableauDeBordPage(horloge: () => DateTime(2026, 9, 8, 17)),
        surcharges: <Override>[
          serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
          indicateursProvider.overrideWith((Ref _) {
            appels.add('indicateurs');
            return chiffres.future;
          }),
          dossiersAValiderProvider.overrideWith((Ref _) {
            appels.add('dossiers');
            return Future<List<DossierAValider>>.value(
              const <DossierAValider>[],
            );
          }),
          attentesRecrutementProvider.overrideWith((Ref _) {
            appels.add('recrutement');
            return Future<AttentesRecrutement>.error(StateError('absent'));
          }),
          etatFileCourrielsProvider.overrideWith((Ref _) {
            appels.add('courriels');
            return Future<EtatFileCourriels>.error(StateError('absent'));
          }),
          nonLusFilsProvider.overrideWith((Ref _) {
            appels.add('messages');
            return Future<List<NonLusFil>>.value(const <NonLusFil>[]);
          }),
          portCompteursProvider.overrideWithValue(_CompteursComptes(appels)),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();

    // Avant les chiffres : la seule lecture de la page est la leur.
    expect(appels, <String>['indicateurs']);
    expect(find.byType(BentoVivant), findsNothing);

    chiffres.complete(
      // H10-BIS : un dossier attend, la file de la case se lit.
      const IndicateursAdmin(
        dossiersAValider: 1,
        rapportsManquants: 0,
        incidents24h: 0,
        comptesEchus: 0,
      ),
    );
    // L'image des chiffres : la grille s'affiche ; les autres lectures ne
    // partent qu'a la fin de cette image.
    for (var i = 0; i < 4 && find.byType(BentoVivant).evaluate().isEmpty; i++) {
      await tester.pump();
    }
    expect(find.byType(BentoVivant), findsOneWidget);
    expect(appels.first, 'indicateurs');

    // Trois secondes : bien avant la relecture de la minute des compteurs.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    // Apres cette image, chaque lecture secondaire part une fois.
    expect(appels.toSet(), <String>{
      'indicateurs',
      'dossiers',
      'recrutement',
      'courriels',
      'messages',
      'compteurs',
    });
    for (final String nom in appels.toSet()) {
      expect(
        appels.where((String a) => a == nom).length,
        1,
        reason: '$nom lu une seule fois',
      );
    }
  });

  // Pilote, 18/12/2026 : la lecture des chiffres n'a pas de delai de reponse.
  // Si elle ne repond jamais, la cloche, les messages et les compteurs ne sont
  // pas retenus indefiniment : ils partent apres trois secondes.
  testWidgets(
    'chiffres sans reponse : les lectures secondaires partent apres 3 s',
    (WidgetTester tester) async {
      final Completer<IndicateursAdmin> jamais = Completer<IndicateursAdmin>();
      final List<String> appels = <String>[];
      await tester.pumpWidget(
        hote(
          TableauDeBordPage(horloge: () => DateTime(2026, 9, 8, 17)),
          surcharges: <Override>[
            serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
            indicateursProvider.overrideWith((Ref _) {
              appels.add('indicateurs');
              return jamais.future;
            }),
            dossiersAValiderProvider.overrideWith((Ref _) {
              appels.add('dossiers');
              return Future<List<DossierAValider>>.value(
                const <DossierAValider>[],
              );
            }),
            attentesRecrutementProvider.overrideWith((Ref _) {
              appels.add('recrutement');
              return Future<AttentesRecrutement>.error(StateError('absent'));
            }),
            etatFileCourrielsProvider.overrideWith((Ref _) {
              appels.add('courriels');
              return Future<EtatFileCourriels>.error(StateError('absent'));
            }),
            nonLusFilsProvider.overrideWith((Ref _) {
              appels.add('messages');
              return Future<List<NonLusFil>>.value(const <NonLusFil>[]);
            }),
            portCompteursProvider.overrideWithValue(_CompteursComptes(appels)),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      // Deux secondes sans chiffres : rien d'autre n'est encore parti.
      expect(appels, <String>['indicateurs']);

      await tester.pump(const Duration(seconds: 1, milliseconds: 100));
      await tester.pump();
      await tester.pump();
      // H10-BIS : la file des dossiers ne se lit que quand le compteur dit
      // qu'un dossier attend ; sans chiffres, elle ne part pas.
      expect(appels.toSet(), <String>{
        'indicateurs',
        'recrutement',
        'courriels',
        'messages',
        'compteurs',
      });
    },
  );
  // H10 (18/12/2026) : « Demandes à trancher » porte le nombre de la page
  // qu'elle ouvre. Cette lecture, deja faite par la barre, ne passe pas avant
  // les chiffres : la page ne la demande qu'apres leur image, une fois.
  testWidgets('H10 : le nombre « a traiter » part apres les chiffres, une '
      'fois', (WidgetTester tester) async {
    final Completer<IndicateursAdmin> chiffres = Completer<IndicateursAdmin>();
    final List<String> appels = <String>[];
    await tester.pumpWidget(
      hote(
        TableauDeBordPage(horloge: () => DateTime(2026, 9, 8, 17)),
        surcharges: <Override>[
          serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
          capacitesDirectionProvider.overrideWith(
            (Ref _) async =>
                const CapacitesDirection(codes: <String>{'classes.voir'}),
          ),
          indicateursProvider.overrideWith((Ref _) {
            appels.add('indicateurs');
            return chiffres.future;
          }),
          dossiersAValiderProvider.overrideWith(
            (Ref _) async => const <DossierAValider>[],
          ),
          attentesRecrutementProvider.overrideWith(
            (Ref _) => Future<AttentesRecrutement>.error(StateError('absent')),
          ),
          etatFileCourrielsProvider.overrideWith(
            (Ref _) => Future<EtatFileCourriels>.error(StateError('absent')),
          ),
          nonLusFilsProvider.overrideWith((Ref _) async => const <NonLusFil>[]),
          portCompteursProvider.overrideWithValue(_CompteursComptes(appels)),
          nombreDemandesCreneauxATraiterProvider.overrideWith((Ref _) async {
            appels.add('a_traiter');
            return 2;
          }),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(appels, <String>['indicateurs']);

    chiffres.complete(
      const IndicateursAdmin(
        dossiersAValider: 0,
        rapportsManquants: 0,
        incidents24h: 0,
        comptesEchus: 0,
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(appels.first, 'indicateurs');
    expect(appels.where((String a) => a == 'a_traiter').length, 1);
    expect(
      find.descendant(
        of: find.byKey(BentoVivant.cleDemandes),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
  });
}
