// Les lectures d'argent suivent la personne connectee. Sur un appareil partage,
// le solde, les mouvements, les beneficiaires de la recharge ou les revenus lus
// pour une personne ne survivent jamais a sa deconnexion : la personne suivante
// declenche une nouvelle lecture du port, au lieu de recevoir la valeur gardee
// de la precedente. Meme precedent que `monAccesProvider` et
// `identiteTitulaireProvider`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_finance_direction.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/finance/politique_commerciale.dart';
import 'package:rewayah_academy/core/finance/politique_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/features/admin_finance/politiques_commerciales.dart';
import 'package:rewayah_academy/features/admin_finance/vue_globale_finance.dart';
import 'package:rewayah_academy/features/compte/donnees_compte.dart';
import 'package:rewayah_academy/features/foyer/fiche/mouvements_page.dart';
import 'package:rewayah_academy/features/foyer/finances_foyer.dart';
import 'package:rewayah_academy/features/foyer/transactions_foyer.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart' show sansPersonneConnectee;

/// Les paiements du foyer, lectures comptees.
class _Paiements extends PaiementsFoyerFinanceDemo {
  _Paiements() : super(JeuFoyerFinance.unARegulariser);

  int lectures = 0;

  @override
  Future<FinancesFoyer> finances() {
    lectures++;
    return super.finances();
  }

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) {
    lectures++;
    return super.mouvements(profilId, curseur: curseur);
  }

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) {
    lectures++;
    return super.derniersMouvements(limite: limite);
  }

  @override
  Future<PageCurseur<PaiementFoyer>> historique({String? curseur}) {
    lectures++;
    return super.historique(curseur: curseur);
  }

  @override
  Future<SoldesFoyer> soldes() {
    lectures++;
    return super.soldes();
  }
}

/// L'acces des profils du foyer, lectures comptees.
class _Acces extends AccesFoyerFinanceDemo {
  _Acces() : super(JeuFoyerFinance.unARegulariser);

  int lectures = 0;

  @override
  Future<List<AccesBeneficiaire>> acces() {
    lectures++;
    return super.acces();
  }
}

/// La recharge, lectures comptees.
class _Recharge extends RechargeFoyerFinanceDemo {
  _Recharge() : super(JeuFoyerFinance.unARegulariser);

  int lectures = 0;

  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() {
    lectures++;
    return super.beneficiaires();
  }
}

/// Mes finances, lectures comptees.
class _MesFinances implements PortMesFinances {
  int lectures = 0;

  @override
  Future<FinancesProfil?> finances() async {
    lectures++;
    return null;
  }

  @override
  Future<PageCurseur<MouvementProfil>> mouvements({String? curseur}) async {
    lectures++;
    return const PageCurseur<MouvementProfil>.vide();
  }
}

/// Les revenus de l'enseignant, lectures comptees.
class _Revenus extends RevenusEnseignantDemo {
  _Revenus();

  int lectures = 0;

  @override
  Future<RevenusEnseignant> moisEnCours() {
    lectures++;
    return super.moisEnCours();
  }

  @override
  Future<List<LigneReleve>> releve() {
    lectures++;
    return super.releve();
  }
}

/// La vue globale de la direction, lectures comptees.
class _Direction extends FinanceDirectionDemo {
  _Direction();

  int lectures = 0;

  @override
  Future<VueGlobaleFinance> vueGlobale({DateTime? mois}) {
    lectures++;
    return super.vueGlobale(mois: mois);
  }
}

/// Les politiques commerciales, lectures comptees.
class _Politiques extends PolitiquesCommercialesDemo {
  _Politiques();

  int lectures = 0;

  @override
  Future<PolitiqueCommerciale> active() {
    lectures++;
    return super.active();
  }
}

/// La politique vue d'une famille, lectures comptees (TRANSPARENCE).
class _PolitiqueFamille extends PolitiqueFamilleDemo {
  _PolitiqueFamille();

  int lectures = 0;

  @override
  Future<PolitiqueFamille> lire() {
    lectures++;
    return super.lire();
  }
}

void main() {
  late _Paiements paiements;
  late _Recharge recharge;
  late _MesFinances mesFinances;
  late _Revenus revenus;
  late _Direction direction;
  late _Politiques politiques;
  late _PolitiqueFamille politiqueFamille;
  late _Acces accesFoyer;

  setUp(() {
    accesFoyer = _Acces();
    paiements = _Paiements();
    recharge = _Recharge();
    mesFinances = _MesFinances();
    revenus = _Revenus();
    direction = _Direction();
    politiques = _Politiques();
    politiqueFamille = _PolitiqueFamille();
  });

  final List<(String, ProviderListenable<AsyncValue<Object?>>, int Function())>
  cas = <(String, ProviderListenable<AsyncValue<Object?>>, int Function())>[
    ('finances du foyer', financesFoyerProvider, () => paiements.lectures),
    (
      'derniers mouvements du foyer',
      derniersMouvementsFoyerProvider,
      () => paiements.lectures,
    ),
    (
      'mouvements d un profil',
      mouvementsProfilProvider((
        profilId: DonneesFinanceDemo.ibrahimId,
        curseur: null,
      )),
      () => paiements.lectures,
    ),
    (
      'beneficiaires de la recharge',
      beneficiairesRechargeProvider,
      () => recharge.lectures,
    ),
    ('mes finances', mesFinancesProvider, () => mesFinances.lectures),
    ('mes mouvements', mesMouvementsProvider(null), () => mesFinances.lectures),
    (
      'revenus de l enseignant',
      revenusEnseignantProvider,
      () => revenus.lectures,
    ),
    (
      'releve de l enseignant',
      releveEnseignantProvider,
      () => revenus.lectures,
    ),
    (
      'vue globale de la direction',
      vueGlobaleFinanceProvider,
      () => direction.lectures,
    ),
    (
      'politiques commerciales de la direction',
      politiquesCommercialesProvider,
      () => politiques.lectures,
    ),
    ('acces du foyer (Compte)', accesFoyerProvider, () => accesFoyer.lectures),
    (
      'historique des paiements du foyer (Compte)',
      paiementsFoyerProvider(null),
      () => paiements.lectures,
    ),
    ('soldes du foyer (Compte)', soldesFoyerProvider, () => paiements.lectures),
    (
      'politique active (Foyer)',
      politiqueActiveProvider,
      () => politiqueFamille.lectures,
    ),
  ];

  for (final (
        String nom,
        ProviderListenable<AsyncValue<Object?>> lecture,
        int Function() lectures,
      )
      in cas) {
    test('$nom : relue quand la personne connectee change, jamais gardee '
        'de la precedente', () async {
      final ProviderContainer conteneur = ProviderContainer(
        overrides: <Override>[
          demoAuthActiveProvider.overrideWithValue(true),
          sansPersonneConnectee(),
          portPaiementsFoyerProvider.overrideWithValue(paiements),
          portRechargeFoyerProvider.overrideWithValue(recharge),
          portMesFinancesProvider.overrideWithValue(mesFinances),
          portRevenusEnseignantProvider.overrideWithValue(revenus),
          portFinanceDirectionProvider.overrideWithValue(direction),
          portPolitiquesCommercialesProvider.overrideWithValue(politiques),
          portPolitiqueFamilleProvider.overrideWithValue(politiqueFamille),
          portAccesFoyerProvider.overrideWithValue(accesFoyer),
        ],
      );
      addTearDown(conteneur.dispose);
      final ProviderSubscription<AsyncValue<Object?>> abonnement = conteneur
          .listen(lecture, (_, _) {});
      addTearDown(abonnement.close);
      Future<void> poser() async {
        // Laisse la lecture en cours aboutir.
        for (int i = 0; i < 5; i++) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      // Premiere personne : le titulaire du foyer.
      final SessionControleur session = conteneur.read(sessionProvider.notifier)
        ..ouvrirDemo((role: AppRole.guardian, mode: InterfaceMode.standard));
      await poser();
      final int premiere = lectures();
      expect(premiere, greaterThan(0));

      // La meme personne relit la page : la lecture est gardee.
      conteneur.read(lecture);
      await poser();
      expect(lectures(), premiere);

      // Deconnexion, puis une autre personne sur le meme appareil.
      session
        ..fermerDemo()
        ..ouvrirDemo((role: AppRole.teacher, mode: InterfaceMode.standard));
      conteneur.read(lecture);
      await poser();
      expect(lectures(), greaterThan(premiere));
    });
  }
}
