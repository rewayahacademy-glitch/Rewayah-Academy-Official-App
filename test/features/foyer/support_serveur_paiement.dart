// Un serveur de paiement en memoire, au niveau de ses appels : l'adaptateur de
// l'application (`RechargeFoyerSupabase`) est le vrai, l'ecran et le routeur
// aussi. Il refuse comme en production : un montant qu'il ne propose plus fait
// tomber toute la verification (22023, « montant non propose »).
//
// Un profil doit decembre ([ProfilServeur.du]) ; une fois decembre paye, le
// serveur propose le mois suivant ([ProfilServeur.suivant], janvier), ou rien.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/capacites/recharge_foyer_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/bloc_asynchrone.dart'
    show relanceBornee;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';
import '../../support/sens_et_echelle.dart';

/// Un foyer d'un enfant dont l'acces est offert : ses finances telles que le
/// serveur les rend, facture d'octobre a 0 $ ; sans [facture], un acces expire
/// sans aucune somme due. [profils] : le nombre d'eleves du foyer, dont ceux que
/// le serveur rend sans finances.
class FinancesAccesOffert extends PaiementsFoyerFinanceDemo {
  /// Cree les finances.
  const FinancesAccesOffert({this.profils = 1, this.facture = true})
    : super(JeuFoyerFinance.unProfil);

  final int profils;
  final bool facture;

  @override
  Future<FinancesFoyer> finances() async {
    final FinancesFoyer foyer = DonneesFinanceDemo.finances(jeu);
    final FinancesProfil p = foyer.profils.single;
    final Montant rien = Montant(0, p.mensualite.devise);
    return FinancesFoyer(
      synthese: SyntheseFoyer(
        totalSoldes: rien,
        aPayerCeMois: rien,
        profilsFinances: 1,
        profils: profils,
        paiementsDuMois: 0,
      ),
      profils: <FinancesProfil>[
        FinancesProfil(
          profilId: p.profilId,
          prenom: p.prenom,
          cleAccent: p.cleAccent,
          estAdulte: false,
          classe: p.classe,
          age: p.age,
          etat: facture ? EtatFinancier.finance : EtatFinancier.expire,
          solde: rien,
          periode: facture ? p.periode : null,
          mensualite: rien,
          lignesMensualite: <LigneMensualite>[
            if (facture) ...<LigneMensualite>[
              LigneMensualite(
                nature: NatureLigneMensualite.tarif,
                montant: p.mensualite,
              ),
              LigneMensualite(
                nature: NatureLigneMensualite.accesOffert,
                montant: Montant(-p.mensualite.mineur, p.mensualite.devise),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// La liste des profils a payer, rendue par [lecture].
class ListeAPayer extends RechargeFoyerFinanceDemo {
  /// Cree la liste.
  ListeAPayer(this.lecture);

  /// Un seul eleve, a qui le serveur propose [montants] ; vide : rien a payer.
  ListeAPayer.propose(String profilId, List<Montant> montants)
    : this(
        () async => <BeneficiaireRecharge>[
          BeneficiaireRecharge(
            id: profilId,
            prenom: 'Mariam',
            montantsProposes: montants,
          ),
        ],
      );

  final Future<List<BeneficiaireRecharge>> Function() lecture;

  /// Combien de fois l'application l'a demandee.
  int lectures = 0;

  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() {
    lectures++;
    return lecture();
  }
}

/// Un profil du foyer tel que le serveur le lit maintenant.
class ProfilServeur {
  /// Cree le profil ; [du] et [suivant] en unites mineures.
  ProfilServeur(
    this.id,
    this.prenom, {
    this.du = 0,
    this.suivant = 0,
    this.verse = 0,
    this.accesOffertJusquA,
    this.aVerifier,
  });

  final String id;
  final String prenom;

  /// Le paiement a verifier, comme le serveur l'ecrit ; `null` : la cle est
  /// absente, comme dans la base d'avant les migrations du lot.
  final Map<String, Object?>? aVerifier;

  /// Ce qui est du pour decembre 2026 ; zero : decembre est regle.
  int du;

  /// Le prix du mois suivant (janvier 2027) ; zero : rien n'est propose.
  int suivant;

  /// La part du mois suivant deja versee : le serveur la deduit, et le dit.
  final int verse;

  /// La fin d'un acces offert (`AAAA-MM-JJ`), que le serveur dit.
  final String? accesOffertJusquA;

  /// Le seul montant que le serveur propose, ou zero.
  int get propose => aVerifier != null
      ? 0
      : du > 0
      ? du
      : suivant - verse;

  /// La reponse de `recharge_beneficiaires` pour ce profil.
  Map<String, Object?> json() => <String, Object?>{
    'id': id,
    'prenom': prenom,
    'cleAvatar': null,
    'solde': montantJson(verse),
    'etat': 'en_classe',
    'aVerifier': ?aVerifier,
    'rang': 1,
    'tarif': montantJson(5500),
    'montantSuggere': du > 0 ? montantJson(du) : null,
    // Pendant une verification, rien n'est propose ; le montant suggere reste.
    'montantsProposes': <Object?>[if (propose > 0) montantJson(propose)],
    'formules': <Object?>[
      if (propose > 0)
        <String, Object?>{
          'montant': montantJson(propose),
          'formule': du > 0 ? 'libre' : 'avance',
        },
    ],
    'limite': accesOffertJusquA == null
        ? null
        : <String, Object?>{
            'code': 'acces_offert',
            'jusquA': accesOffertJusquA,
            'maxMois': 0,
          },
    'dette': <String, Object?>{
      'total': montantJson(du),
      'solde': montantJson(0),
      'mois': <Object?>[
        if (du > 0)
          <String, Object?>{
            'mois': '2026-12-01',
            'montant': montantJson(du),
            'apercu': false,
            'lignes': <Object?>[
              <String, Object?>{
                'nature': 'tarif',
                'montant': montantJson(du),
                'rang': null,
              },
            ],
            'prorata': null,
          },
      ],
    },
    'options': <Object?>[
      if (du > 0)
        <String, Object?>{
          'nbMois': 0,
          'formule': 'libre',
          'montant': montantJson(du),
          'dette': montantJson(du),
          'avance': montantJson(0),
          'moisCouverts': null,
          'lignes': <Object?>[],
          'nonAppliquees': <Object?>[],
        }
      else if (suivant > 0)
        <String, Object?>{
          'nbMois': 1,
          'formule': 'avance',
          'montant': montantJson(suivant - verse),
          'dette': montantJson(0),
          'avance': montantJson(suivant - verse),
          'moisCouverts': janvier,
          'lignes': <Object?>[
            <String, Object?>{
              'code': 'prix',
              'montant': montantJson(suivant),
              'nbMois': 1,
            },
            if (verse > 0)
              <String, Object?>{
                'code': 'solde',
                'montant': montantJson(-verse),
              },
          ],
          'nonAppliquees': <Object?>[],
        },
    ],
  };

  static const Map<String, Object?> janvier = <String, Object?>{
    'debut': '2027-01-01',
    'fin': '2027-01-01',
    'nbMois': 1,
  };
}

/// Un montant en dollars, comme le serveur l'ecrit.
Map<String, Object?> montantJson(int mineur) => <String, Object?>{
  'mineur': mineur,
  'devise': 'USD',
};

/// Un paiement a verifier (`aVerifier`) : 40 $ recus au lieu de 55 $.
/// [recu] `null` : la somme recue est inconnue.
Map<String, Object?> aVerifierJson({int? recu = 4000}) => <String, Object?>{
  'reference': 'RWY-TEST-7',
  'depuis': '2026-12-24T10:00:00Z',
  'demande': montantJson(5500),
  'recu': recu == null ? null : montantJson(recu),
};

/// Le serveur : ses profils, ce qu'il a recu, et l'etat de la commande.
class ServeurPaiement {
  ServeurPaiement(this.profils, {this.formulaire = false});

  final List<ProfilServeur> profils;

  /// Vrai : « Payer » rend le formulaire integre de Stripe.
  final bool formulaire;

  /// Le nombre de lectures de la liste des profils.
  int lectures = 0;

  /// Chaque verification recue : le profil et le montant de chaque choix.
  final List<List<(String, int)>> verifications = <List<(String, int)>>[];

  /// Les paiements demandes, et les lectures de la commande.
  int paiements = 0;
  int suivis = 0;

  /// L'etat de la commande, tel que le serveur l'ecrit.
  String etat = 'awaiting_confirmation';

  /// L'objet `verification` de la page de resultat ; `null` : la cle manque.
  Map<String, Object?>? verification;

  /// Le motif d'une commande echouee, en code.
  String? motif;

  /// Non nul : la lecture des profils attend.
  Completer<void>? attente;

  /// Ce que leve la prochaine lecture des profils, ou la verification.
  Object? panneLecture;
  Object? panneVerification;

  /// Non nul : la lecture de la commande attend.
  Completer<void>? attenteSuivi;

  /// Ce que leve la prochaine lecture de la commande.
  Object? panneSuivi;

  /// Ce que leve la fonction de paiement a « Payer ».
  Object? pannePaiement;

  /// Retient la reponse de l'ouverture d'un formulaire.
  Completer<void>? attentePaiement;

  /// Ce que Stripe dit de la session a « verifier » ; un paiement fait se
  /// credite alors, comme sur le serveur. Une erreur : Stripe ne repond pas.
  Object? chezStripe = 'open';

  /// Vrai : le serveur refuse tout, meme ce qu'il propose.
  bool refuseTout = false;

  List<(String, int)> _payes = const <(String, int)>[];

  /// L'adaptateur de l'application, branche sur ce serveur.
  late final RechargeFoyerSupabase port = RechargeFoyerSupabase.avecAppels(
    _rpc,
    _fonction,
    adresseRetour: () =>
        'https://app.test/#/tuteur/foyer/recharge/result?commande='
        '${RechargeFoyerSupabase.marqueCommande}',
    ouvrirPage: (Uri _) {},
  );

  /// Le prestataire a confirme : la commande est creditee, chaque profil paye
  /// ne doit plus ce mois.
  void crediter() {
    etat = 'completed';
    regler(<String>[for (final (String id, int _) in _payes) id]);
  }

  /// [ids] ne doivent plus rien pour decembre (paye ici, ou par un autre
  /// parent sur un autre appareil).
  void regler(Iterable<String> ids) {
    for (final ProfilServeur p in profils) {
      if (ids.contains(p.id)) p.du = 0;
    }
  }

  ProfilServeur _profil(String id) =>
      profils.firstWhere((ProfilServeur p) => p.id == id);

  Future<Object?> _rpc(String fonction, Map<String, dynamic>? p) async {
    switch (fonction) {
      case 'recharge_beneficiaires':
        lectures++;
        // L'etat au moment de la reponse, comme un serveur lent.
        await attente?.future;
        if (panneLecture case final Object e) return Future<Object?>.error(e);
        return <Object?>[for (final ProfilServeur b in profils) b.json()];
      case 'recharge_verifier_montants':
        final List<(String, int)> choix = <(String, int)>[
          for (final Object? c in p!['p_choix'] as List<Object?>)
            ((c! as Map)['profilId'] as String, (c as Map)['mineur'] as int),
        ];
        verifications.add(choix);
        if (panneVerification case final Object e) {
          return Future<Object?>.error(e);
        }
        for (final (String id, int mineur) in choix) {
          if (refuseTout || _profil(id).propose != mineur) {
            throw const PostgrestException(
              message: 'montant non propose',
              code: '22023',
            );
          }
        }
        return <String, Object?>{
          'id': 'recap-${verifications.length}',
          'total': montantJson(
            choix.fold(0, (int s, (String, int) c) => s + c.$2),
          ),
          'lignes': <Object?>[
            for (final (String id, int mineur) in choix)
              <String, Object?>{
                'beneficiaireId': id,
                'prenom': _profil(id).prenom,
                'cleAvatar': null,
                'montant': montantJson(mineur),
                'moisCouverts': _profil(id).du > 0
                    ? null
                    : ProfilServeur.janvier,
                'nbMois': _profil(id).du > 0 ? 0 : 1,
              },
          ],
        };
      case 'recharge_suivre':
        suivis++;
        await attenteSuivi?.future;
        if (panneSuivi case final Object e) return Future<Object?>.error(e);
        return <String, Object?>{
          'commandeId': p!['p_commande'],
          'etat': etat,
          'motif': motif,
          'verification': ?verification,
          'moyen': etat == 'completed' ? 'web_stripe' : null,
          'reference': 'RWY-TEST',
          'date': '2026-12-24T10:00:00+00:00',
          'total': montantJson(
            _payes.fold(0, (int s, (String, int) c) => s + c.$2),
          ),
          'allocations': <Object?>[
            for (final (String id, int mineur) in _payes)
              <String, Object?>{
                'profilId': id,
                'prenom': _profil(id).prenom,
                'montant': montantJson(mineur),
                'nouveauSolde': etat == 'completed' ? montantJson(0) : null,
              },
          ],
        };
    }
    throw StateError('appel imprevu: $fonction');
  }

  Future<Object?> _fonction(Map<String, dynamic> corps) async {
    if (corps.containsKey('recapitulatifId') ||
        corps.containsKey('reprendre')) {
      paiements++;
      await attentePaiement?.future;
      if (pannePaiement case final Object e) return Future<Object?>.error(e);
      _payes = verifications.last;
      return <String, Object?>{
        'commandeId': 'c1',
        if (formulaire) ...<String, Object?>{
          'secretClient': 'cs_test_${paiements}_secret',
          'clePublique': 'pk_test_rewayah',
        },
      };
    }
    if (corps.containsKey('verifier')) {
      final Object? session = chezStripe;
      if (session is Exception) return Future<Object?>.error(session);
      if (session == 'payee') crediter();
      return <String, Object?>{
        'commandeId': corps['verifier'],
        'verifie': true,
        'session': session == 'payee' ? 'complete' : session,
        if (session == 'payee') 'issue': 'credite',
      };
    }
    return <String, Object?>{'chaud': true};
  }
}

/// Les finances du foyer de demonstration, lectures comptees.
class FinancesComptees extends PaiementsFoyerFinanceDemo {
  FinancesComptees([super.jeu = JeuFoyerFinance.tousFinances]);

  int lectures = 0;

  @override
  Future<FinancesFoyer> finances() {
    lectures++;
    return super.finances();
  }
}

/// L'application montee sur son vrai routeur, devant [serveur].
class Paiement {
  Paiement._(this.routeur, this.conteneur, this.reseau);

  final GoRouter routeur;
  final ProviderContainer conteneur;

  /// `true` : le reseau est perdu.
  final StreamController<bool> reseau;

  /// L'adresse courante.
  Uri get lieu => routeur.state.uri;
}

/// Les surcharges de l'application d'une famille devant [serveur] : sa session,
/// ses enfants, ses finances et la vraie recharge ; [horsLigne] dit les coupures
/// du reseau.
List<Override> surchargesPaiement(
  ServeurPaiement serveur, {
  required Stream<bool> Function() horsLigne,
  PortPaiementsFoyer? finances,
  AppRole role = AppRole.guardian,
}) => <Override>[
  ...surchargesRouteur(
    FausseSourceSession(sessionActive(role)),
    appairage: FauxServiceAppairage()
      ..elevesRendus = <EleveDuFoyer>[
        for (final ProfilServeur p in serveur.profils)
          EleveDuFoyer(
            id: p.id,
            prenom: p.prenom,
            identifiantImmuable: 'STUD-${p.id}',
            mode: InterfaceMode.standard,
            camera: CameraPolicy.allowed,
          ),
      ],
  ),
  horsLigneProvider.overrideWith((Ref _) => horsLigne()),
  portPaiementsFoyerProvider.overrideWithValue(
    finances ?? const PaiementsFoyerFinanceDemo(JeuFoyerFinance.tousFinances),
  ),
  portPolitiquesCommercialesProvider.overrideWithValue(
    const PolitiquesCommercialesDemo(),
  ),
  portPolitiqueFamilleProvider.overrideWithValue(const PolitiqueFamilleDemo()),
  portRechargeFoyerProvider.overrideWithValue(serveur.port),
];

/// Monte la famille sur l'application, sans ouvrir Paiement.
Future<Paiement> monterPaiement(
  WidgetTester tester,
  ServeurPaiement serveur, {
  PortPaiementsFoyer? finances,
  Size taille = const Size(412, 3200),
  double echelle = 1,
  TextDirection direction = TextDirection.ltr,
  bool horsLigne = false,
  List<Override> surcharges = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final StreamController<bool> reseau = StreamController<bool>.broadcast();
  addTearDown(reseau.close);
  late GoRouter routeur;
  late ProviderContainer conteneur;
  await tester.pumpWidget(
    ProviderScope(
      retry: relanceBornee,
      overrides: <Override>[
        ...surchargesPaiement(
          serveur,
          finances: finances,
          horsLigne: () async* {
            yield horsLigne;
            yield* reseau.stream;
          },
        ),
        ...surcharges,
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            conteneur = ProviderScope.containerOf(context, listen: false);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              routerConfig: routeur,
              builder: sensEtEchelle(direction: direction, echelle: echelle),
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  return Paiement._(routeur, conteneur, reseau);
}

/// Touche [f], amene a l'ecran.
Future<void> toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f);
  await stabiliser(tester);
}

/// Un morceau de texte a l'ecran, textes riches compris.
Finder texte(String morceau) =>
    find.textContaining(morceau, findRichText: true);
