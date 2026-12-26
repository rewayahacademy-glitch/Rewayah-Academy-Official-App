// - la liste des remises actives (les bourses de la politique n'y sont pas) ;
// - depuis la fiche de paiement d'un eleve : la fiche « Accès offert ou prix
// spécial », montant (ou reduction) et raison controles avant envoi, ce qui
// part au serveur (nature, prix du mois ou reduction, mois de fin, raison) ;
// - un prix special est la somme que l'eleve paie (directeur, 24/12/2026) : la
// fiche s'ouvre sur « Prix par mois », meme sans facture, dans la devise de la
// politique de prix ;
// - avant d'accorder, une phrase dit ce que l'eleve paiera ; apres, le message
// dit ce que le serveur a enregistre ;
// - une remise deja active : la fiche dit laquelle et ouvre son retrait, sans
// laisser remplir ce que le serveur refusera ;
// - les refus rendus par le serveur (remise deja active) ;
// - le retrait d'une remise, raison obligatoire ;
// - l'adaptateur Supabase : lecture de `bourses_lister`, parametres et refus.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_tarifs_particuliers.dart';
import 'package:rewayah_academy/core/capacites/tarifs_particuliers_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/tarifs_publics.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/selecteur_mois.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/tarifs_particuliers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/harnais.dart';

const ElevePourPaiement _bilal = ElevePourPaiement(
  profilId: 'e2',
  prenom: 'Bilal',
  nom: 'F1',
  matricule: 'RA-26-4817',
  resteAPayer: Montant(5500, 'USD'),
);

class _Paiements implements PortPaiementsSaisis {
  @override
  Future<List<ElevePourPaiement>> eleves() async => <ElevePourPaiement>[_bilal];

  @override
  Future<PaiementEnregistre> enregistrer({
    required String profilId,
    required Montant montant,
    required String cle,
    String? reference,
  }) => throw UnimplementedError();

  @override
  Future<FacturesEmises> emettreFactures(DateTime mois) async =>
      const FacturesEmises(emises: 0, financees: 0);
}

class _Tarifs implements PortTarifsParticuliers {
  _Tarifs({
    this.remises = const <TarifParticulier>[],
    this.refus,
    this.enregistree,
    this.listeIllisible = false,
    this.coupure = false,
  });

  /// Vrai : l'accord part, sa reponse n'arrive pas.
  final bool coupure;

  /// Vrai : la liste des remises ne se lit pas.
  bool listeIllisible;

  List<TarifParticulier> remises;
  MotifRefusTarif? refus;

  /// La remise que le serveur dit avoir enregistree ; nulle : sa reponse ne le
  /// dit pas.
  final TarifParticulier? enregistree;
  final List<Map<String, Object?>> envois = <Map<String, Object?>>[];

  @override
  Future<List<TarifParticulier>> liste() async {
    if (listeIllisible) throw StateError('coupure');
    return remises;
  }

  @override
  Future<TarifParticulier?> accorder({
    required String profilId,
    required NatureTarif nature,
    required DateTime moisFin,
    required String motif,
    int? pourMille,
    Montant? montant,
  }) async {
    envois.add(<String, Object?>{
      'profil': profilId,
      'nature': nature,
      'moisFin': moisFin,
      'motif': motif,
      'pourMille': pourMille,
      'montant': montant,
    });
    final MotifRefusTarif? r = refus;
    if (r != null) throw RefusTarif(r);
    if (coupure) throw StateError('coupure');
    return enregistree;
  }

  @override
  Future<void> retirer({
    required String profilId,
    required String motif,
  }) async {
    envois.add(<String, Object?>{'retrait': profilId, 'motif': motif});
  }
}

final TarifParticulier _offertYasmine = TarifParticulier(
  profilId: 'e1',
  prenom: 'Yasmine',
  nom: 'F1',
  nature: NatureTarif.accesOffert,
  pourMille: 1000,
  moisFin: DateTime(2027, 1),
  motif: 'Famille aidee',
);

final TarifParticulier _bourseOmar = TarifParticulier(
  profilId: 'e4',
  prenom: 'Omar',
  nature: NatureTarif.bourse,
  pourMille: 300,
  moisFin: DateTime(2027, 4),
  motif: 'Bourse de la politique',
);

/// La politique de prix lue par l'application, dans une devise qui n'est ecrite
/// nulle part dans le code : la fiche ne peut que l'avoir lue.
class _Politique implements PortTarifsPublics {
  _Politique({this.echecs = 0, this.attente});

  /// Le nombre de lectures qui echouent avant la premiere reussie.
  int echecs;

  /// La reponse, quand le test la retient.
  final Completer<void>? attente;

  @override
  Future<bool> coursIndividuelOuvert() async => false;

  @override
  Future<Object?> lire() async {
    await attente?.future;
    if (echecs > 0) {
      echecs--;
      throw StateError('coupure');
    }
    return <String, Object?>{
      'courante': <String, Object?>{
        'devise': 'GBP',
        'tarifEnfantMineur': 5500,
        'tarifAdulteMineur': 6500,
      },
    };
  }
}

/// La fiche ouverte depuis « Prix spécial », pour un eleve sans aucune
/// facture : personne ne donne la devise a l'ecran.
Widget _hoteSansFacture(_Tarifs tarifs, _Politique politique) => ProviderScope(
  overrides: <Override>[
    serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    sansPersonneConnectee(),
    portTarifsParticuliersProvider.overrideWithValue(tarifs),
    portTarifsPublicsProvider.overrideWithValue(politique),
  ],
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      home: const Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: FeuilleTarifParticulier(
              profilId: 'e9',
              prenom: 'Mariam',
              natureInitiale: NatureTarif.prixSpecial,
            ),
          ),
        ),
      ),
    ),
  ),
);

Widget _hote(_Tarifs tarifs) => ProviderScope(
  overrides: <Override>[
    serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    sansPersonneConnectee(),
    portPaiementsSaisisProvider.overrideWithValue(_Paiements()),
    portTarifsParticuliersProvider.overrideWithValue(tarifs),
  ],
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      home: const Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: PaiementsBloc(),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _champ(Key cle) =>
    find.descendant(of: find.byKey(cle), matching: find.byType(TextField));

Future<void> _ouvrirTarifBilal(WidgetTester tester) async {
  await _toucher(tester, find.byKey(PaiementsBloc.cleEleve('e2')));
  await _toucher(tester, find.byKey(FeuillePaiement.cleTarif));
}

void main() {
  final p = t.admin.finance.tarifs;

  setUp(() {
    // Ecran assez haut pour la fiche entiere.
  });

  testWidgets('la liste montre les acces offerts et prix speciaux, pas les '
      'bourses de la politique', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _hote(_Tarifs(remises: <TarifParticulier>[_offertYasmine, _bourseOmar])),
    );
    await tester.pumpAndSettle();
    expect(find.text(p.titre), findsOneWidget);
    expect(find.byKey(BlocTarifsParticuliers.cleLigne('e1')), findsOneWidget);
    expect(find.byKey(BlocTarifsParticuliers.cleLigne('e4')), findsNothing);
    expect(find.text(valeurTarif(_offertYasmine)), findsOneWidget);
    expect(find.text('Famille aidee'), findsOneWidget);
  });

  testWidgets('vide : une phrase', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_hote(_Tarifs()));
    await tester.pumpAndSettle();
    expect(find.byKey(BlocTarifsParticuliers.cleVide), findsOneWidget);
  });

  group('un prix special est la somme que l eleve paie (directeur, '
      '24/12/2026)', () {
    testWidgets('la fiche s ouvre sur « Prix par mois » meme sans facture : '
        '« 1 » part pour 1, dans la devise de la politique de prix', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final _Tarifs tarifs = _Tarifs();
      await tester.pumpWidget(_hoteSansFacture(tarifs, _Politique()));
      await tester.pumpAndSettle();
      expect(find.byKey(FeuilleTarifParticulier.cleMontant), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleReduction), findsNothing);
      expect(find.text(p.montant(devise: 'GBP')), findsOneWidget);
      await tester.enterText(_champ(FeuilleTarifParticulier.cleMontant), '1');
      await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Aide');
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      expect(tarifs.envois.single['nature'], NatureTarif.prixSpecial);
      expect(tarifs.envois.single['montant'], const Montant(100, 'GBP'));
      expect(tarifs.envois.single['pourMille'], isNull);
    });

    testWidgets('« Prix par mois » est le premier choix, la reduction porte '
        'son vrai nom et reste possible sans facture', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final _Tarifs tarifs = _Tarifs();
      await tester.pumpWidget(_hoteSansFacture(tarifs, _Politique()));
      await tester.pumpAndSettle();
      expect(p.choixPourcentage, contains('%'));
      expect(
        tester.getCenter(find.text(p.choixMontant)).dx,
        lessThan(tester.getCenter(find.text(p.choixPourcentage)).dx),
      );
      await _toucher(tester, find.text(p.choixPourcentage));
      await tester.enterText(
        _champ(FeuilleTarifParticulier.cleReduction),
        '99',
      );
      await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Aide');
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      expect(tarifs.envois.single['pourMille'], 990);
      expect(tarifs.envois.single['montant'], isNull);
    });

    testWidgets('la devise se lit : rien ne part tant qu elle n est pas lue', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final Completer<void> attente = Completer<void>();
      await tester.pumpWidget(
        _hoteSansFacture(_Tarifs(), _Politique(attente: attente)),
      );
      await tester.pump();
      expect(find.byKey(FeuilleTarifParticulier.cleMontant), findsNothing);
      expect(find.byType(Skeleton), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsNothing);
      attente.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(FeuilleTarifParticulier.cleMontant), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsOneWidget);
    });

    testWidgets('la devise ne se lit pas : la fiche le dit, relit, et '
        'n invente aucune devise', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final _Politique politique = _Politique(echecs: 1);
      await tester.pumpWidget(_hoteSansFacture(_Tarifs(), politique));
      await tester.pumpAndSettle();
      expect(find.text(p.deviseTitre), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleMontant), findsNothing);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsNothing);
      await _toucher(tester, find.text(t.commun.etats.actions.reessayer));
      expect(find.byKey(FeuilleTarifParticulier.cleMontant), findsOneWidget);
      expect(find.text(p.deviseTitre), findsNothing);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsOneWidget);
    });

    for (final AppLocale langue in AppLocale.values) {
      for (final Size taille in const <Size>[
        Size(320, 640),
        Size(390, 844),
        Size(1280, 800),
        Size(1440, 900),
      ]) {
        testWidgets('rien ne deborde a ${taille.width.toInt()}, '
            '${langue.languageCode}', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          tester.view.physicalSize = taille;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(_hoteSansFacture(_Tarifs(), _Politique()));
          await tester.pumpAndSettle();
          expect(
            find.byKey(FeuilleTarifParticulier.cleMontant),
            findsOneWidget,
          );
          await tester.enterText(
            _champ(FeuilleTarifParticulier.cleMontant),
            '42,50',
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('42,50'), findsWidgets);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('une remise est deja active : la fiche dit laquelle et ouvre son '
      'retrait', () {
    final TarifParticulier prixBilal = TarifParticulier(
      profilId: 'e2',
      prenom: 'Bilal',
      nature: NatureTarif.prixSpecial,
      montantMensuel: const Montant(500, 'USD'),
      moisFin: DateTime(2027, 2),
      motif: 'Aide',
    );

    Future<void> ouvrir(WidgetTester tester, _Tarifs tarifs) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_hote(tarifs));
      await tester.pumpAndSettle();
      await _ouvrirTarifBilal(tester);
    }

    Finder dansLaFiche(Finder f) =>
        find.descendant(of: find.byType(FeuilleTarifParticulier), matching: f);

    testWidgets('rien a remplir : la remise, une phrase, « Retirer » ; le '
        'retrait s ouvre et part', (WidgetTester tester) async {
      final _Tarifs tarifs = _Tarifs(remises: <TarifParticulier>[prixBilal]);
      await ouvrir(tester, tarifs);
      expect(dansLaFiche(find.text(valeurTarif(prixBilal))), findsOneWidget);
      expect(find.text(p.dejaPhrase(prenom: 'Bilal')), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleRaison), findsNothing);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsNothing);
      expect(find.text(p.choixOffert), findsNothing);
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleRetirer));
      expect(find.text(p.retirerTitre(prenom: 'Bilal')), findsOneWidget);
      await tester.enterText(
        _champ(FeuilleTarifParticulier.cleRaison),
        'Nouveau prix',
      );
      tarifs.remises = const <TarifParticulier>[];
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      expect(tarifs.envois.single, <String, Object?>{
        'retrait': 'e2',
        'motif': 'Nouveau prix',
      });
      expect(find.text(p.retireTitre), findsOneWidget);
      await _toucher(tester, find.text(t.admin.finance.pai.fermer));
      // La remise n'est plus la : la fiche se remplit de nouveau.
      await _ouvrirTarifBilal(tester);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsOneWidget);
    });

    testWidgets('une bourse de la politique compte aussi, et une remise finie '
        'mais jamais retiree', (WidgetTester tester) async {
      for (final TarifParticulier r in <TarifParticulier>[
        TarifParticulier(
          profilId: 'e2',
          prenom: 'Bilal',
          nature: NatureTarif.bourse,
          pourMille: 300,
          moisFin: DateTime(2027, 4),
          motif: 'Bourse de la politique',
        ),
        TarifParticulier(
          profilId: 'e2',
          prenom: 'Bilal',
          nature: NatureTarif.prixSpecial,
          pourMille: 990,
          moisFin: DateTime(2026, 11),
          motif: 'Fini',
        ),
      ]) {
        await ouvrir(tester, _Tarifs(remises: <TarifParticulier>[r]));
        expect(dansLaFiche(find.text(valeurTarif(r))), findsOneWidget);
        expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsNothing);
        await _toucher(tester, find.text(t.admin.finance.pai.fermer));
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('accordee entre-temps : le refus dit laquelle et ouvre son '
        'retrait', (WidgetTester tester) async {
      final _Tarifs tarifs = _Tarifs(refus: MotifRefusTarif.dejaActive);
      await ouvrir(tester, tarifs);
      await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Aide');
      // Une autre personne de la direction vient d'accorder un prix.
      tarifs.remises = <TarifParticulier>[prixBilal];
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      expect(find.text(p.refusTitre), findsOneWidget);
      expect(find.text(p.refusDejaActive(prenom: 'Bilal')), findsOneWidget);
      expect(dansLaFiche(find.text(valeurTarif(prixBilal))), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleRetirer));
      expect(find.text(p.retirerTitre(prenom: 'Bilal')), findsOneWidget);
    });

    for (final bool coupure in <bool>[false, true]) {
      testWidgets('${coupure ? 'reponse non recue' : 'accordee'}, puis fermee '
          'a cote de la fiche : la liste se relit', (
        WidgetTester tester,
      ) async {
        final _Tarifs tarifs = _Tarifs(coupure: coupure);
        await ouvrir(tester, tarifs);
        await tester.enterText(
          _champ(FeuilleTarifParticulier.cleRaison),
          'Aide',
        );
        await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
        expect(
          find.text(coupure ? p.inconnuTitre : p.faitTitre),
          findsOneWidget,
        );
        tarifs.remises = <TarifParticulier>[prixBilal];
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.byType(FeuilleTarifParticulier), findsNothing);
        expect(
          find.byKey(BlocTarifsParticuliers.cleLigne('e2')),
          findsOneWidget,
        );
      });
    }

    testWidgets('reponse non recue, puis « Fermer » : la liste se relit', (
      WidgetTester tester,
    ) async {
      final _Tarifs tarifs = _Tarifs(coupure: true);
      await ouvrir(tester, tarifs);
      await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Aide');
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      tarifs.remises = <TarifParticulier>[prixBilal];
      await _toucher(tester, find.text(t.admin.finance.pai.fermer));
      expect(find.byKey(BlocTarifsParticuliers.cleLigne('e2')), findsOneWidget);
    });

    testWidgets('la liste ne se lit pas : la fiche se remplit, le serveur '
        'reste juge', (WidgetTester tester) async {
      await ouvrir(tester, _Tarifs(listeIllisible: true));
      expect(find.byKey(FeuilleTarifParticulier.cleRaison), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleEnvoyer), findsOneWidget);
      expect(find.byKey(FeuilleTarifParticulier.cleRetirer), findsNothing);
    });
  });

  group('ce que l eleve paiera se lit avant d accorder, et ce qui est accorde '
      'se lit apres', () {
    // Le mois de fin propose d'office : le mois en cours et les deux suivants.
    String fin() => SelecteurMois.enMots(moisDeFin(DateTime.now())[2]);

    Future<void> ouvrir(WidgetTester tester, _Tarifs tarifs) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_hoteSansFacture(tarifs, _Politique()));
      await tester.pumpAndSettle();
    }

    Future<void> saisir(WidgetTester tester, Key cle, String texte) async {
      await tester.enterText(_champ(cle), texte);
      await tester.pumpAndSettle();
    }

    testWidgets('un prix par mois : la somme saisie, sans promettre le mois de '
        'l entree', (WidgetTester tester) async {
      await ouvrir(tester, _Tarifs());
      expect(find.textContaining('Mariam paiera'), findsNothing);
      await saisir(tester, FeuilleTarifParticulier.cleMontant, '1');
      expect(
        find.text(
          p.apercuMontant(
            prenom: 'Mariam',
            montant: formaterMontant(const Montant(100, 'GBP')),
            mois: fin(),
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(p.apercuEntree), findsOneWidget);
      // La phrase suit la frappe.
      await saisir(tester, FeuilleTarifParticulier.cleMontant, '1,50');
      expect(
        find.text(
          p.apercuMontant(
            prenom: 'Mariam',
            montant: formaterMontant(const Montant(150, 'GBP')),
            mois: fin(),
          ),
        ),
        findsOneWidget,
      );
      // Une saisie qui ne partira pas ne promet rien.
      await saisir(tester, FeuilleTarifParticulier.cleMontant, '0');
      expect(find.textContaining('Mariam paiera'), findsNothing);
      expect(find.text(p.apercuEntree), findsNothing);
    });

    testWidgets('en arabe, le mois se lit avant l annee', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      await ouvrir(tester, _Tarifs());
      await saisir(tester, FeuilleTarifParticulier.cleMontant, '5');
      final RenderParagraph phrase = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(FeuilleTarifParticulier.cleApercu),
          matching: find.byType(RichText),
        ),
      );
      final DateTime mois = moisDeFin(DateTime.now())[2];
      final String texte = phrase.text.toPlainText();
      double gauche(String mot) {
        final int i = texte.indexOf(mot);
        return phrase
            .getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + mot.length),
            )
            .first
            .left;
      }

      expect(
        gauche(t.commun.dates.mois[mois.month - 1]),
        greaterThan(gauche('${mois.year}')),
      );
    });

    testWidgets('une reduction : la part du prix normal, en mots, jamais un '
        'montant', (WidgetTester tester) async {
      await ouvrir(tester, _Tarifs());
      await _toucher(tester, find.text(p.choixPourcentage));
      // « 1 » saisi pour une somme : la phrase dit ce que cela accorde.
      await saisir(tester, FeuilleTarifParticulier.cleReduction, '1');
      expect(
        find.text(
          p.apercuReduction(prenom: 'Mariam', reste: '99', mois: fin()),
        ),
        findsOneWidget,
      );
      await saisir(tester, FeuilleTarifParticulier.cleReduction, '99');
      expect(
        find.text(p.apercuReduction(prenom: 'Mariam', reste: '1', mois: fin())),
        findsOneWidget,
      );
      expect(find.textContaining('£'), findsNothing);
      await saisir(tester, FeuilleTarifParticulier.cleReduction, '100');
      expect(find.textContaining('Mariam paiera'), findsNothing);
    });

    testWidgets('le succes dit le prix que le serveur a enregistre', (
      WidgetTester tester,
    ) async {
      final TarifParticulier enregistree = TarifParticulier(
        profilId: 'e9',
        prenom: 'Mariam',
        nature: NatureTarif.prixSpecial,
        montantMensuel: const Montant(500, 'GBP'),
        moisFin: DateTime(2027, 2),
        motif: 'Aide',
      );
      await ouvrir(tester, _Tarifs(enregistree: enregistree));
      await saisir(tester, FeuilleTarifParticulier.cleMontant, '5');
      await saisir(tester, FeuilleTarifParticulier.cleRaison, 'Aide');
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      expect(find.text(p.faitTitre), findsOneWidget);
      expect(
        find.text(p.faitPhrase(valeur: valeurTarif(enregistree))),
        findsOneWidget,
      );
    });

    testWidgets('le succes dit la reduction accordee, meme si la reponse du '
        'serveur ne la dit pas', (WidgetTester tester) async {
      await ouvrir(tester, _Tarifs());
      await _toucher(tester, find.text(p.choixPourcentage));
      await saisir(tester, FeuilleTarifParticulier.cleReduction, '99');
      await saisir(tester, FeuilleTarifParticulier.cleRaison, 'Aide');
      await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
      expect(find.text(p.faitTitre), findsOneWidget);
      expect(
        find.text(
          p.faitPhrase(
            valeur: valeurTarif(
              TarifParticulier(
                profilId: 'e9',
                prenom: 'Mariam',
                nature: NatureTarif.prixSpecial,
                pourMille: 990,
                moisFin: moisDeFin(DateTime.now())[2],
                motif: 'Aide',
              ),
            ),
          ),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('prix special : montant, puis reduction, et raison controles '
      'avant ce qui part au serveur', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Tarifs tarifs = _Tarifs();
    await tester.pumpWidget(_hote(tarifs));
    await tester.pumpAndSettle();
    await _ouvrirTarifBilal(tester);
    expect(find.text(p.feuilleTitre(prenom: 'Bilal')), findsOneWidget);
    await _toucher(tester, find.text(p.choixPrix));
    // Rien n'est saisi : deux erreurs, rien n'est envoye.
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.erreurMontant), findsOneWidget);
    expect(find.text(p.erreurRaison), findsOneWidget);
    expect(tarifs.envois, isEmpty);
    // La reduction en pourcentage est un autre choix, controle pareil.
    await _toucher(tester, find.text(p.choixPourcentage));
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.erreurReduction), findsOneWidget);
    expect(tarifs.envois, isEmpty);
    await tester.enterText(_champ(FeuilleTarifParticulier.cleReduction), '35');
    await tester.enterText(
      _champ(FeuilleTarifParticulier.cleRaison),
      'Inscrit avant novembre 2026',
    );
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(tarifs.envois, hasLength(1));
    expect(tarifs.envois.single['nature'], NatureTarif.prixSpecial);
    expect(tarifs.envois.single['pourMille'], 350);
    expect(tarifs.envois.single['montant'], isNull);
    expect(tarifs.envois.single['motif'], 'Inscrit avant novembre 2026');
    final DateTime fin = tarifs.envois.single['moisFin']! as DateTime;
    expect(fin.day, 1);
    expect(find.text(p.faitTitre), findsOneWidget);
  });

  testWidgets('prix special en prix par mois : le montant hors taxes part '
      'en unites mineures, dans la devise de l eleve', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Tarifs tarifs = _Tarifs();
    await tester.pumpWidget(_hote(tarifs));
    await tester.pumpAndSettle();
    await _ouvrirTarifBilal(tester);
    await _toucher(tester, find.text(p.choixPrix));
    expect(find.byKey(FeuilleTarifParticulier.cleReduction), findsNothing);
    await tester.enterText(_champ(FeuilleTarifParticulier.cleMontant), '0');
    await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Ancien');
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.erreurMontant), findsOneWidget);
    expect(tarifs.envois, isEmpty);
    await tester.enterText(_champ(FeuilleTarifParticulier.cleMontant), '42,50');
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(tarifs.envois.single['pourMille'], isNull);
    expect(tarifs.envois.single['montant'], const Montant(4250, 'USD'));
    expect(find.text(p.faitTitre), findsOneWidget);
  });

  testWidgets('prix par mois egal ou superieur au prix normal : le refus le '
      'dit', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Tarifs tarifs = _Tarifs(refus: MotifRefusTarif.montantTropHaut);
    await tester.pumpWidget(_hote(tarifs));
    await tester.pumpAndSettle();
    await _ouvrirTarifBilal(tester);
    await _toucher(tester, find.text(p.choixPrix));
    await tester.enterText(_champ(FeuilleTarifParticulier.cleMontant), '55');
    await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Ancien');
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.refusMontant(dePrenom: 'de Bilal')), findsOneWidget);
  });

  testWidgets('un prix qu une carte refuse : le refus dit quoi faire', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Tarifs tarifs = _Tarifs(refus: MotifRefusTarif.montantTropBas);
    await tester.pumpWidget(_hote(tarifs));
    await tester.pumpAndSettle();
    await _ouvrirTarifBilal(tester);
    await _toucher(tester, find.text(p.choixPrix));
    await tester.enterText(_champ(FeuilleTarifParticulier.cleMontant), '0,20');
    await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Aide');
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.refusTitre), findsOneWidget);
    expect(find.text(p.refusTropBas), findsOneWidget);
    expect(p.refusTropBas, contains(p.choixOffert));
    // La phrase se voit sans defiler, meme envoyee depuis le bas de la fiche.
    expect(find.text(p.refusTropBas).hitTestable(), findsOneWidget);
    // La phrase est au-dessus du formulaire, qui garde ce qui est rempli.
    final Finder montant = _champ(FeuilleTarifParticulier.cleMontant);
    expect(
      tester.getBottomLeft(find.text(p.refusTropBas)).dy,
      lessThan(tester.getTopLeft(montant).dy),
    );
    expect(tester.widget<TextField>(montant).controller?.text, '0,20');
    // L'acces offert part sans rien ressaisir.
    tarifs.refus = null;
    await _toucher(tester, find.text(p.choixOffert));
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.refusTropBas), findsNothing);
    expect(find.text(p.faitTitre), findsOneWidget);
  });

  testWidgets('la liste dit un prix par mois en montant', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final TarifParticulier r = TarifParticulier(
      profilId: 'e3',
      prenom: 'Salma',
      nature: NatureTarif.prixSpecial,
      montantMensuel: const Montant(4000, 'USD'),
      moisFin: DateTime(2027, 6),
      motif: 'Inscrite avant novembre 2026',
    );
    await tester.pumpWidget(_hote(_Tarifs(remises: <TarifParticulier>[r])));
    await tester.pumpAndSettle();
    expect(find.text(valeurTarif(r)), findsOneWidget);
    expect(valeurTarif(r), contains('40'));
  });

  testWidgets('acces offert : aucune reduction a saisir ; remise deja active, '
      'le refus le dit', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Tarifs tarifs = _Tarifs(refus: MotifRefusTarif.dejaActive);
    await tester.pumpWidget(_hote(tarifs));
    await tester.pumpAndSettle();
    await _ouvrirTarifBilal(tester);
    expect(find.byKey(FeuilleTarifParticulier.cleReduction), findsNothing);
    expect(find.text(p.offertAide(prenom: 'Bilal')), findsOneWidget);
    await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Aide');
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(tarifs.envois.single['nature'], NatureTarif.accesOffert);
    expect(tarifs.envois.single['pourMille'], isNull);
    expect(find.text(p.refusTitre), findsOneWidget);
    expect(find.text(p.refusDejaActive(prenom: 'Bilal')), findsOneWidget);
  });

  testWidgets('retirer une remise : raison obligatoire', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Tarifs tarifs = _Tarifs(remises: <TarifParticulier>[_offertYasmine]);
    await tester.pumpWidget(_hote(tarifs));
    await tester.pumpAndSettle();
    await _toucher(tester, find.byKey(BlocTarifsParticuliers.cleLigne('e1')));
    expect(find.text(p.retirerTitre(prenom: 'Yasmine')), findsOneWidget);
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(find.text(p.erreurRaison), findsOneWidget);
    expect(tarifs.envois, isEmpty);
    await tester.enterText(_champ(FeuilleTarifParticulier.cleRaison), 'Fin');
    await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
    expect(tarifs.envois.single, <String, Object?>{
      'retrait': 'e1',
      'motif': 'Fin',
    });
    expect(find.text(p.retireTitre), findsOneWidget);
  });

  group('retirer un prix special : ce que la famille garde', () {
    const Map<String, dynamic> avant = <String, dynamic>{
      'profilId': 'e2',
      'prenom': 'Bilal',
      'pourMille': null,
      'montantMensuel': <String, dynamic>{'mineur': 4000, 'devise': 'USD'},
      'moisFin': '2027-06-01',
      'motif': 'Ancien',
      'nature': 'prix_special',
    };
    Map<String, dynamic> avec(Object? retenu) => <String, dynamic>{
      ...avant,
      'prixRetenu': retenu,
    };
    Map<String, dynamic> garde({required bool page, required bool premier}) =>
        avec(<String, dynamic>{
          'montant': <String, dynamic>{'mineur': 4000, 'devise': 'USD'},
          'premierMois': premier,
          'pageOuverte': page,
        });

    /// Ouvre le retrait : la liste affichee ne disait rien, [reponse] est ce
    /// que le serveur dit quand la fiche s'ouvre.
    Future<_Tarifs> ouvrir(
      WidgetTester tester,
      Map<String, dynamic> reponse, {
      bool illisible = false,
    }) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final _Tarifs tarifs = _Tarifs(
        remises: <TarifParticulier>[tarifParticulierJson(avant)],
      );
      await tester.pumpWidget(_hote(tarifs));
      await tester.pumpAndSettle();
      tarifs
        ..remises = <TarifParticulier>[tarifParticulierJson(reponse)]
        ..listeIllisible = illisible;
      await _toucher(tester, find.byKey(BlocTarifsParticuliers.cleLigne('e2')));
      expect(find.text(p.retirerTitre(prenom: 'Bilal')), findsOneWidget);
      return tarifs;
    }

    for (final (String cas, bool page, bool premier, String phrase)
        in <(String, bool, bool, String)>[
          ('page ouverte', true, false, p.gardePage),
          ('page ouverte, premier mois', true, true, p.gardePagePremierMois),
          ('deja paye', false, false, p.gardePaye),
          ('deja paye, premier mois', false, true, p.gardePayePremierMois),
        ]) {
      testWidgets('$cas : une phrase avant le geste, et encore apres', (
        WidgetTester tester,
      ) async {
        await ouvrir(tester, garde(page: page, premier: premier));
        expect(
          tester
              .widget<Text>(find.byKey(FeuilleTarifParticulier.clePrixGarde))
              .data,
          phrase,
        );
        await tester.enterText(
          _champ(FeuilleTarifParticulier.cleRaison),
          'Fin',
        );
        await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
        expect(find.text(p.retireTitre), findsOneWidget);
        expect(find.textContaining(phrase), findsOneWidget);
      });
    }

    for (final (String cas, Map<String, dynamic> reponse, bool illisible)
        in <(String, Map<String, dynamic>, bool)>[
          ('serveur d avant', avant, false),
          ('rien n est garde', avec(null), false),
          ('forme inconnue', avec(<String, dynamic>{'autre': 1}), false),
          ('liste illisible', garde(page: true, premier: false), true),
        ]) {
      testWidgets('$cas : aucune phrase, le retrait marche', (
        WidgetTester tester,
      ) async {
        final _Tarifs tarifs = await ouvrir(
          tester,
          reponse,
          illisible: illisible,
        );
        expect(find.byKey(FeuilleTarifParticulier.clePrixGarde), findsNothing);
        await tester.enterText(
          _champ(FeuilleTarifParticulier.cleRaison),
          'Fin',
        );
        await _toucher(tester, find.byKey(FeuilleTarifParticulier.cleEnvoyer));
        expect(tarifs.envois.single['retrait'], 'e2');
        expect(
          find.text(p.retirerPhrase(dePrenom: deDevant('Bilal'))),
          findsOneWidget,
        );
      });
    }
  });

  group('lectures pures', () {
    test('la reduction saisie : un entier de 1 a 99, en pour mille', () {
      expect(pourMilleDepuisSaisie('35'), 350);
      expect(pourMilleDepuisSaisie(' 5 % '), 50);
      expect(pourMilleDepuisSaisie('0'), isNull);
      expect(pourMilleDepuisSaisie('100'), isNull);
      expect(pourMilleDepuisSaisie('12,5'), isNull);
    });

    test('les mois de fin : le mois courant et les 23 suivants', () {
      final List<DateTime> mois = moisDeFin(DateTime(2026, 11, 2));
      expect(mois.first, DateTime(2026, 11));
      expect(mois.last, DateTime(2028, 10));
      expect(mois, hasLength(24));
    });
  });

  group('adaptateur Supabase', () {
    test('lit bourses_lister et envoie les bons parametres', () async {
      final List<(String, Map<String, dynamic>?)> appels =
          <(String, Map<String, dynamic>?)>[];
      final TarifsParticuliersSupabase port =
          TarifsParticuliersSupabase.avecAppel((
            String f,
            Map<String, dynamic>? params,
          ) async {
            appels.add((f, params));
            if (f == 'bourses_lister') {
              return <Object?>[
                <String, dynamic>{
                  'profilId': 'e1',
                  'prenom': 'Yasmine',
                  'nom': 'F1',
                  'matricule': 'RA-26-1203',
                  'pourMille': 350,
                  'montantMensuel': null,
                  'moisDebut': '2026-11-01',
                  'moisFin': '2027-01-01',
                  'motif': 'Inscrite avant',
                  'nature': 'prix_special',
                },
              ];
            }
            return null;
          });
      final List<TarifParticulier> l = await port.liste();
      expect(l.single.nature, NatureTarif.prixSpecial);
      expect(l.single.pourMille, 350);
      expect(l.single.moisFin, DateTime(2027, 1));
      await port.accorder(
        profilId: 'e2',
        nature: NatureTarif.accesOffert,
        moisFin: DateTime(2027, 3, 15),
        motif: 'Aide',
      );
      expect(appels.last.$1, 'accorder_tarif_particulier');
      expect(appels.last.$2, <String, dynamic>{
        'p_profil': 'e2',
        'p_nature': 'acces_offert',
        'p_pour_mille': null,
        'p_montant_mineur': null,
        'p_mois_fin': '2027-03-01',
        'p_motif': 'Aide',
      });
      await port.accorder(
        profilId: 'e3',
        nature: NatureTarif.prixSpecial,
        moisFin: DateTime(2027, 6),
        motif: 'Ancien',
        montant: const Montant(4000, 'USD'),
      );
      expect(appels.last.$2?['p_montant_mineur'], 4000);
      expect(appels.last.$2?['p_pour_mille'], isNull);
      final TarifParticulier m = tarifParticulierJson(<String, dynamic>{
        'profilId': 'e3',
        'prenom': 'Salma',
        'pourMille': null,
        'montantMensuel': <String, dynamic>{'mineur': 4000, 'devise': 'USD'},
        'moisFin': '2027-06-01',
        'motif': 'Ancien',
        'nature': 'prix_special',
      });
      expect(m.pourMille, isNull);
      expect(m.montantMensuel, const Montant(4000, 'USD'));
    });

    test('accorder rend la remise que le serveur a enregistree ; une reponse '
        'illisible n est pas un echec', () async {
      Object? reponse = <String, dynamic>{
        'profilId': 'e3',
        'prenom': 'Salma',
        'nom': null,
        'matricule': 'RA-26-1203',
        'pourMille': null,
        'montantMensuel': <String, dynamic>{'mineur': 500, 'devise': 'USD'},
        'moisDebut': '2026-12-01',
        'moisFin': '2027-02-01',
        'motif': 'Ancien',
        'nature': 'prix_special',
      };
      final TarifsParticuliersSupabase port =
          TarifsParticuliersSupabase.avecAppel(
            (String _, Map<String, dynamic>? _) async => reponse,
          );
      Future<TarifParticulier?> accorder() => port.accorder(
        profilId: 'e3',
        nature: NatureTarif.prixSpecial,
        moisFin: DateTime(2027, 2),
        motif: 'Ancien',
        montant: const Montant(500, 'USD'),
      );
      final TarifParticulier? r = await accorder();
      expect(r?.montantMensuel, const Montant(500, 'USD'));
      expect(r?.moisFin, DateTime(2027, 2));
      for (final Object? illisible in <Object?>[null, 'ok', <Object?>[]]) {
        reponse = illisible;
        expect(await accorder(), isNull);
      }
    });

    test('un refus du serveur devient RefusTarif', () async {
      Future<Object?> refuse(String code) async =>
          throw PostgrestException(message: 'refus', code: code);
      for (final (String code, MotifRefusTarif motif)
          in <(String, MotifRefusTarif)>[
            ('42501', MotifRefusTarif.droits),
            ('22023', MotifRefusTarif.invalide),
            ('BO002', MotifRefusTarif.dejaActive),
            ('BO003', MotifRefusTarif.montantTropHaut),
            ('BO004', MotifRefusTarif.montantTropBas),
          ]) {
        final TarifsParticuliersSupabase port =
            TarifsParticuliersSupabase.avecAppel(
              (String _, Map<String, dynamic>? _) => refuse(code),
            );
        await expectLater(
          port.retirer(profilId: 'e1', motif: 'Fin'),
          throwsA(
            isA<RefusTarif>().having((RefusTarif r) => r.motif, 'motif', motif),
          ),
        );
      }
    });
  });
}
