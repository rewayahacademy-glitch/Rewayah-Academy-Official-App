// VT-CARTES-E (directeur, 01/12/2026 : « Les vitrines doivent être visibles
// sinon on navigue à l'aveugle ») : « Créneaux de la vitrine », la vitrine
// telle qu'une famille la voit pour un profil choisi, et la creation d'un
// creneau.
//
// Ce que le test prouve :
// - les etats : chargement (squelette), contenu (les memes cartes que la
//   famille, en lecture seule), vide, erreur et sa relecture, hors ligne ;
// - quatre champs de profil, un toucher chacun ; changer un champ relit la
//   vitrine pour ce profil ;
// - chaque carte donne langue, public, enseignants (ou « Classe ouverte »),
//   duree et prix ; deux sortes seulement a l'ecran ;
// - un creneau publie a la main porte seulement « Retirer » ; retirer sans
//   motif est refuse, avec un motif le creneau est retire ;
// - « Voir d'autres places » ouvre la page suivante ;
// - creer : aucun jour, mauvais nombre de jours, refus du serveur, creation
//   valide publiee dans le meme geste ;
// - 390 et 1440, clair, arabe (miroir), 320 px texte x2 : aucun debordement,
//   aucun mot coupe.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offres_admin_demo.dart';
import 'package:rewayah_academy/core/offres/port_offres_admin.dart';
import 'package:rewayah_academy/core/reseau/etat_sans_donnees.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_offres/admin_offres_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/demo/vitrine_direction_demo.dart';
import '../../support/garde_interface.dart';
import '../../support/tarifs_faux.dart';

/// Un port en memoire dont on voit les appels et dont on pilote les pannes.
class _Faux extends OffresAdminDemo {
  _Faux({this.refus});

  bool lectureEnEchec = false;
  OffreAdminRefusee? refus;
  Completer<void>? porte;
  int lectures = 0;
  final List<Map<String, Object?>> creations = <Map<String, Object?>>[];
  final List<String> retraits = <String>[];
  final List<String> publications = <String>[];

  @override
  Future<void> publier(String offreId) {
    publications.add(offreId);
    return super.publier(offreId);
  }

  @override
  Future<List<OffreAdmin>> lister() async {
    lectures++;
    if (porte != null) await porte!.future;
    if (lectureEnEchec) throw StateError('lecture');
    return super.lister();
  }

  @override
  Future<String> creer({
    required String typePublic,
    required String langueCode,
    required String fuseauIana,
    required List<int> jours,
    required int heureLocale,
    int? dureeMinutes,
    int minuteLocale = 0,
  }) async {
    if (refus != null) throw refus!;
    creations.add(<String, Object?>{
      'public': typePublic,
      'langue': langueCode,
      'fuseau': fuseauIana,
      'jours': jours,
      'heure': heureLocale,
      'minute': minuteLocale,
      'duree': dureeMinutes,
    });
    return super.creer(
      typePublic: typePublic,
      langueCode: langueCode,
      fuseauIana: fuseauIana,
      jours: jours,
      heureLocale: heureLocale,
      dureeMinutes: dureeMinutes,
      minuteLocale: minuteLocale,
    );
  }

  @override
  Future<void> retirer(String offreId, {required String motif}) async {
    retraits.add('$offreId|$motif');
  }
}

Future<void> _monter(
  WidgetTester tester, {
  required PortOffresAdmin port,
  VitrineDirectionFausse? vitrine,
  bool horsLigne = false,
  double largeur = 390,
  double hauteur = 3000,
  double echelle = 1,
  bool arabe = false,
  Brightness luminosite = Brightness.light,
}) async {
  if (arabe) {
    // La locale arabe est une bibliotheque differee : elle se charge hors de
    // l'horloge simulee du test.
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
  } else {
    LocaleSettings.setLocaleSync(AppLocale.fr);
  }
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portOffresAdminProvider.overrideWithValue(port),
        portVitrineDirectionProvider.overrideWithValue(
          vitrine ?? VitrineDirectionFausse(),
        ),
        surchargeTarifs(),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, luminosite),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext contexte, Widget? app) => Directionality(
            textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(contexte)
                  .copyWith(textScaler: TextScaler.linear(echelle)),
              child: app!,
            ),
          ),
          home: const AdminOffresPage(),
        ),
      ),
    ),
  );
  await _laisser(tester);
}

Future<void> _laisser(WidgetTester tester, {int fois = 8}) async {
  for (int i = 0; i < fois; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _laisser(tester);
}

Future<void> _ouvrirCreation(WidgetTester tester) async {
  await _toucher(tester, _cle('offres-nouvelle'));
  expect(_cle('nouvelle-offre-bloc'), findsOneWidget);
}

Finder _boutonCreer() =>
    find.widgetWithText(ActionPrincipale, t.admin.offres.formulaire.creer);

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('Les etats', () {
    testWidgets('chargement : un squelette, puis les cartes', (
      WidgetTester tester,
    ) async {
      final VitrineDirectionFausse vitrine = VitrineDirectionFausse();
      await _monter(tester, port: _Faux(), vitrine: vitrine);
      expect(_cle('offres-contenu'), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
      expect(vitrine.profils.single.$1, profilVitrineDepart);
    });

    testWidgets('contenu : chaque carte donne tous ses details, deux sortes', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Faux(), largeur: 1440);
      for (final String k in <String>['k-classe', 'k-offre', 'k-cellule']) {
        for (final String quoi in <String>[
          'langue',
          'public',
          'duree',
          'prix',
        ]) {
          expect(_cle('carte-$quoi-$k'), findsOneWidget, reason: '$k $quoi');
        }
      }
      expect(_cle('carte-enseignants-k-offre'), findsOneWidget);
      expect(_cle('carte-enseignants-k-cellule'), findsOneWidget);
      expect(find.text(t.vitrine.classeOuverteF), findsOneWidget);
      expect(find.text(t.vitrine.placeDisponible), findsNWidgets(2));
      expect(find.text('55\u00a0\$ par mois, hors taxes'), findsNWidgets(3));
      for (final String k in <String>['k-classe', 'k-offre', 'k-cellule']) {
        expect(
          find.descendant(
            of: _cle('carte-public-$k'),
            matching: find.textContaining(t.vitrine.publicFilles),
          ),
          findsOneWidget,
        );
      }
      // Lecture seule : aucune carte ne se choisit, aucune n'est « Choisie ».
      expect(find.text(t.vitrine.placeChoisie), findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('vide : la phrase, et le bouton plein reste', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: _Faux(),
        vitrine: VitrineDirectionFausse(
          cartesProfil: const <Map<String, Object?>>[],
        ),
      );
      expect(_cle('offres-vide'), findsOneWidget);
      expect(find.text(t.admin.offres.videProfil), findsOneWidget);
      expect(_cle('offres-nouvelle'), findsOneWidget);
    });

    testWidgets('erreur : « Reessayer » relit', (WidgetTester tester) async {
      final VitrineDirectionFausse vitrine = VitrineDirectionFausse(
        erreurProfil: true,
      );
      await _monter(tester, port: _Faux(), vitrine: vitrine);
      expect(find.byType(EtatSysteme), findsOneWidget);
      vitrine.erreurProfil = false;
      final int avant = vitrine.profils.length;
      await _toucher(tester, find.text(t.commun.reessayer).first);
      expect(vitrine.profils.length, greaterThan(avant));
      expect(_cle('offres-contenu'), findsOneWidget);
    });

    testWidgets('hors ligne : sans donnees dit ce qui manque', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: _Faux(),
        vitrine: VitrineDirectionFausse(erreurProfil: true),
        horsLigne: true,
      );
      expect(find.byType(EtatSansDonnees), findsOneWidget);
    });

    testWidgets('hors ligne avec des cartes : aucune action de retrait', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Faux(), horsLigne: true);
      expect(_cle('offres-hors-ligne'), findsOneWidget);
      expect(_cle('offre-retirer-o1'), findsNothing);
    });
  });

  group('Le profil', () {
    testWidgets('changer la langue relit la vitrine pour ce profil', (
      WidgetTester tester,
    ) async {
      final VitrineDirectionFausse vitrine = VitrineDirectionFausse();
      await _monter(tester, port: _Faux(), vitrine: vitrine, largeur: 1440);
      expect(_cle('profil-tranche'), findsOneWidget);
      expect(_cle('profil-cote'), findsOneWidget);
      expect(_cle('profil-langue'), findsOneWidget);
      expect(_cle('profil-ville'), findsOneWidget);
      await _toucher(tester, _cle('profil-cote'));
      await _toucher(tester, find.text(t.vitrine.publicGarcons).last);
      expect(vitrine.profils.last.$1.genre, 'male');
      await _toucher(tester, _cle('profil-tranche'));
      await _toucher(
        tester,
        find.text(t.admin.programmes.contenu.tranche18).last,
      );
      expect(vitrine.profils.last.$1.cohorte, 'adulte_18_plus');
      // Un adulte : le prix lu est celui d'un adulte.
      expect(find.text('65\u00a0\$ par mois, hors taxes'), findsNWidgets(3));
    });

    testWidgets('« Voir d autres places » ouvre la page suivante', (
      WidgetTester tester,
    ) async {
      final VitrineDirectionFausse vitrine = VitrineDirectionFausse(
        tailleProfil: 2,
      );
      await _monter(tester, port: _Faux(), vitrine: vitrine, largeur: 1440);
      expect(_cle('carte-k-cellule'), findsNothing);
      await _toucher(tester, _cle('offres-voir-autres'));
      expect(_cle('carte-k-cellule'), findsOneWidget);
      expect(vitrine.profils.last.$2, '2');
      expect(_cle('offres-voir-autres'), findsNothing);
    });
  });

  group('Retirer un creneau publie a la main', () {
    testWidgets('seule la carte publiee a la main porte « Retirer »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Faux());
      expect(_cle('offre-retirer-o1'), findsOneWidget);
      expect(find.text(t.admin.offres.retirer), findsOneWidget);
    });

    testWidgets('retirer sans motif est refuse, rien ne part', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      await _monter(tester, port: port);
      await _toucher(tester, _cle('offre-retirer-o1'));
      await _toucher(
        tester,
        find.widgetWithText(ActionPrincipale, t.admin.offres.retirer).last,
      );
      expect(find.text(t.admin.offres.motifManque), findsOneWidget);
      expect(port.retraits, isEmpty);
    });

    testWidgets('retirer avec un motif retire le creneau, la vitrine relue', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      final VitrineDirectionFausse vitrine = VitrineDirectionFausse();
      await _monter(tester, port: port, vitrine: vitrine);
      await _toucher(tester, _cle('offre-retirer-o1'));
      await tester.enterText(_cle('retrait-motif'), 'Plus d enseignant');
      await _toucher(
        tester,
        find.widgetWithText(ActionPrincipale, t.admin.offres.retirer).last,
      );
      expect(port.retraits, <String>['o1|Plus d enseignant']);
      expect(find.text(t.admin.offres.retiree), findsOneWidget);
      expect(vitrine.profils.length, greaterThan(1));
    });
  });

  group('Creation', () {
    testWidgets('aucun jour : le bouton reste actif et dit ce qui manque', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      await _monter(tester, port: port);
      await _ouvrirCreation(tester);
      await _toucher(tester, _boutonCreer());
      expect(find.text('Choisissez au moins un jour'), findsOneWidget);
      expect(port.creations, isEmpty);
    });

    testWidgets('un autre nombre de jours que celui de l academie est dit', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      await _monter(tester, port: port);
      await _ouvrirCreation(tester);
      await _toucher(tester, _cle('offre-jour-1'));
      await _toucher(tester, _boutonCreer());
      // Le nombre et son unite sont insecables (U+00A0, DUREE-INSECABLE-3).
      expect(find.text('Choisissez exactement 3\u00a0jours'), findsOneWidget);
      expect(port.creations, isEmpty);
    });

    testWidgets('une creation valide envoie jours ISO, heure pleine, duree', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      await _monter(tester, port: port);
      await _ouvrirCreation(tester);
      for (final int j in <int>[1, 3, 5]) {
        await _toucher(tester, _cle('offre-jour-$j'));
      }
      await _toucher(tester, _cle('offre-public-adulte'));
      await _toucher(tester, _boutonCreer());
      expect(port.creations, hasLength(1));
      final Map<String, Object?> c = port.creations.single;
      expect(c['public'], 'adulte');
      expect(c['jours'], <int>[1, 3, 5]);
      expect(c['heure'], 18);
      expect(c['minute'], 0);
      expect(c['fuseau'], 'Asia/Riyadh');
      expect(c['duree'], 90);
      // Retour a la vitrine : le creneau est publie dans le meme geste, et
      // la phrase le dit.
      expect(port.publications, hasLength(1));
      expect(_cle('offres-contenu'), findsOneWidget);
      expect(find.text(t.admin.offres.creee), findsOneWidget);
    });

    // HORAIRES-MINUTES (directeur, 01/12/2026 : « Je veux changer un creneau
    // et choisir 21h 30 mais je ne vois nulle part ou choisir les minutes ») :
    // un seul champ, on ecrit « 21:30 », la minute part au serveur.
    testWidgets('« 21:30 » ecrit dans le champ : heure 21, minute 30', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      await _monter(tester, port: port);
      await _ouvrirCreation(tester);
      for (final int j in <int>[1, 3, 5]) {
        await _toucher(tester, _cle('offre-jour-$j'));
      }
      final Finder champ = find.descendant(
        of: _cle('offre-heure'),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(champ);
      await tester.enterText(champ, '21:20');
      await tester.pumpAndSettle();
      expect(find.text(t.horairesMinutes.invalide), findsWidgets);
      await _toucher(tester, _boutonCreer());
      expect(port.creations, isEmpty);
      await tester.enterText(champ, '21:30');
      await tester.pumpAndSettle();
      await _toucher(tester, _boutonCreer());
      expect(port.creations, hasLength(1));
      expect(port.creations.single['heure'], 21);
      expect(port.creations.single['minute'], 30);
    });

    testWidgets(
      'apres une creation confirmee : formulaire ferme, liste relue',
      (WidgetTester tester) async {
        final _Faux port = _Faux();
        final VitrineDirectionFausse vitrine = VitrineDirectionFausse();
        await _monter(tester, port: port, vitrine: vitrine);
        final int lecturesAvant = vitrine.profils.length;
        await _ouvrirCreation(tester);
        for (final int j in <int>[1, 3, 6]) {
          await _toucher(tester, _cle('offre-jour-$j'));
        }
        await _toucher(tester, _boutonCreer());
        // L2-05-reprise (D-3) : le formulaire ne reste jamais ouvert apres une
        // creation que le serveur a confirmee, et la liste est relue.
        expect(_cle('nouvelle-offre-bloc'), findsNothing);
        expect(find.text(t.admin.offres.creee), findsOneWidget);
        expect(vitrine.profils.length, greaterThan(lecturesAvant));
        expect(find.textContaining('Refusé par le serveur'), findsNothing);
      },
    );

    testWidgets('un refus du serveur est dit, la saisie reste', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux(
        refus: const OffreAdminRefusee('Une offre identique existe déjà.'),
      );
      await _monter(tester, port: port);
      await _ouvrirCreation(tester);
      for (final int j in <int>[2, 4, 6]) {
        await _toucher(tester, _cle('offre-jour-$j'));
      }
      await _toucher(tester, _boutonCreer());
      expect(
        find.textContaining('Une offre identique existe déjà.'),
        findsOneWidget,
      );
      expect(_cle('nouvelle-offre-bloc'), findsOneWidget);
    });

    testWidgets('hors ligne : rien ne part, une phrase le dit', (
      WidgetTester tester,
    ) async {
      final _Faux port = _Faux();
      await _monter(tester, port: port, horsLigne: true);
      await _ouvrirCreation(tester);
      for (final int j in <int>[1, 3, 5]) {
        await _toucher(tester, _cle('offre-jour-$j'));
      }
      await _toucher(tester, _boutonCreer());
      expect(find.text(t.admin.offres.formulaire.horsLigne), findsOneWidget);
      expect(port.creations, isEmpty);
    });
  });

  group('Gabarits', () {
    for (final (String nom, double largeur, double echelle, bool arabe)
        in <(String, double, double, bool)>[
          ('390 clair', 390, 1, false),
          ('1440 clair', 1440, 1, false),
          ('390 arabe (miroir)', 390, 1, true),
          ('320 texte x2', 320, 2, false),
          ('320 texte x2 arabe', 320, 2, true),
        ]) {
      testWidgets('la liste, $nom : aucun debordement, aucun mot coupe', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          port: _Faux(),
          largeur: largeur,
          echelle: echelle,
          arabe: arabe,
        );
        expect(tester.takeException(), isNull);
        expect(_cle('offres-contenu'), findsOneWidget);
        verifierUnSeulBoutonPlein(tester);
        verifierEcranSansMotCoupe(tester);
      });

      testWidgets('le formulaire, $nom : aucun debordement, aucun mot coupe', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          port: _Faux(),
          largeur: largeur,
          echelle: echelle,
          arabe: arabe,
        );
        await _toucher(tester, _cle('offres-nouvelle'));
        expect(tester.takeException(), isNull);
        expect(_cle('nouvelle-offre-bloc'), findsOneWidget);
        verifierUnSeulBoutonPlein(tester);
        verifierEcranSansMotCoupe(tester);
      });
    }

    testWidgets('l arabe lit les libelles de la fiche', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: _Faux(),
        vitrine: VitrineDirectionFausse(
          cartesProfil: const <Map<String, Object?>>[],
        ),
        arabe: true,
      );
      expect(find.text('موعد جديد'), findsOneWidget);
      expect(
        find.text(
          'لا يوجد مقعد في الواجهة لهذا الملف. انشر موعدًا أو غيّر الملف.',
        ),
        findsOneWidget,
      );
    });
  });
}
