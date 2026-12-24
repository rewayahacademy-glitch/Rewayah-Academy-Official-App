// « Mon contrat » et la page de la direction : ce qui manque se dit au bon
// endroit, on ne signe que ce qui a ete ouvert, et la mise en vigueur ne part
// qu'une fois nommee.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/contrats/contrats.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/profil/service_acceptations.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/features/contrats/contrat_page.dart';
import 'package:rewayah_academy/features/contrats/contrat_signe.dart';
import 'package:rewayah_academy/features/contrats/contrats_direction_page.dart';
import 'package:rewayah_academy/features/contrats/identite_papiers.dart';
import 'package:rewayah_academy/features/contrats/ligne_contrat.dart';
import 'package:rewayah_academy/features/contrats/texte_contrat.dart';
import 'package:rewayah_academy/features/documents_attestes/section_attestes.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/carte_membre.dart' show FauxEnregistrement;
import '../../support/contrats.dart';
import '../../support/documents_attestes.dart';
import '../../support/harnais.dart';
import '../../support/hote_selection.dart' show toutCopier;

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(cible);
  await _attendre(tester);
}

Future<void> _monter(
  WidgetTester tester,
  Widget page, {
  List<Override> surcharges = const <Override>[],
  Size taille = const Size(390, 3200),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/',
      avis: true,
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Scaffold(body: page),
        ),
        GoRoute(
          path: '/admin/membres/:id/carte',
          builder: (BuildContext _, GoRouterState e) =>
              Text('carte ${e.pathParameters['id']}'),
        ),
      ],
      surcharges: <Override>[
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        ...surcharges,
      ],
    ),
  );
  await _attendre(tester);
}

Future<void> _contrat(
  WidgetTester tester,
  FauxPortContrats port, {
  List<Acceptation> avant = const <Acceptation>[],
  Size taille = const Size(390, 3200),
}) => _monter(
  tester,
  ContratPage(onRetour: () {}),
  taille: taille,
  surcharges: <Override>[
    portContratsProvider.overrideWithValue(port),
    acceptationsProvider.overrideWith((_) async => avant),
  ],
);

/// Ouvre un texte, puis referme la lecture.
Future<void> _ouvrirPiece(WidgetTester tester, PieceContrat p) async {
  await _toucher(tester, find.byKey(ClesContrat.piece(p)));
  expect(find.byType(TexteContrat), findsOneWidget);
  await tester.binding.handlePopRoute();
  await _attendre(tester);
}

/// Ouvre chaque texte de la page, le contrat et ses annexes.
Future<void> _lire(WidgetTester tester) async {
  for (final PieceContrat p in PieceContrat.values) {
    if (find.byKey(ClesContrat.piece(p)).evaluate().isEmpty) continue;
    await _ouvrirPiece(tester, p);
  }
}

/// « Ouvrez d'abord ce texte. »
String _aOuvrir(PieceContrat p) => t.contrats.manque.ouvrir(piece: nomPiece(p));

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
  });
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('les articles, leurs titres et leurs listes', () {
    final List<ArticleContrat> a = articlesDe(
      'Une introduction.\n\n1. Un titre\nUne phrase :\n- un ;\n- deux.\n\n'
      '2. Une phrase numerotee et seule.',
    );
    expect(a.map((ArticleContrat x) => x.titre), <String?>[
      null,
      '1. Un titre',
      null,
    ]);
    expect(a[1].lignes.map((({bool puce, String texte}) l) => l.puce), <bool>[
      false,
      true,
      true,
    ]);
    expect(memeNom('  idris   MODELE ', 'Idris Modele'), isTrue);
    expect(memeNom('Idris', 'Idris Modele'), isFalse);
  });

  group('Mon contrat', () {
    testWidgets('signer : chaque manque se dit a sa place, puis la signature '
        'part avec l empreinte lue', (WidgetTester tester) async {
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte l) => contratALireJson(langue: l.name),
      );
      await _contrat(tester, port);
      final m = t.contrats.manque;
      expect(
        find.text(t.contrats.ligne.aSigner(date: '5 janvier 2027')),
        findsOneWidget,
      );
      expect(find.text('Vous êtes indépendant'), findsOneWidget);

      // On ne declare pas lu ce qui n'a pas ete ouvert.
      await _toucher(tester, find.byKey(ClesContrat.lu));
      expect(find.text(_aOuvrir(PieceContrat.contrat)), findsOneWidget);
      // Le contrat seul ne suffit pas : la case parle aussi des annexes.
      await _ouvrirPiece(tester, PieceContrat.contrat);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      expect(find.text(_aOuvrir(PieceContrat.conduite)), findsOneWidget);
      expect(find.textContaining('Texte ouvert'), findsOneWidget);
      await _lire(tester);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      expect(find.textContaining("Ouvrez d'abord"), findsNothing);

      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(find.text(m.cocher), findsOneWidget);
      await _toucher(tester, find.byKey(ClesContrat.religion));
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(find.text(m.nom), findsOneWidget);
      await tester.enterText(find.byKey(ClesContrat.nom), 'Autre Nom');
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(find.textContaining('Ce n\'est pas le nom'), findsOneWidget);
      expect(port.signatures, isEmpty);

      await tester.enterText(find.byKey(ClesContrat.nom), 'idris  modele');
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(port.signatures.single.contrat.empreinte, 'e1-fr');
      expect(port.signatures.single.religion, isTrue);
      expect(port.signatures.single.debutImmediat, isNull);
      expect(find.byKey(ClesContratSigne.carte), findsOneWidget);
      expect(find.text(t.contrats.fait), findsOneWidget);
    });

    testWidgets('copier : le contrat et ses annexes entiers, un avis en haut, '
        'et rien ne compte comme lu', (WidgetTester tester) async {
      String? copie;
      bool refuse = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall appel) async {
          if (appel.method == 'Clipboard.setData') {
            if (refuse) throw PlatformException(code: 'refus');
            copie =
                (appel.arguments as Map<Object?, Object?>)['text']! as String;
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
      final Map<String, Object?> json = contratALireJson();
      await _contrat(tester, FauxPortContrats(lu: (LangueCarte _) => json));
      await _toucher(tester, find.byKey(CopierContrat.cle));
      for (final PieceLue p in EtatContrat.depuis(json).aLire!.pieces) {
        expect(copie, contains(p.texte.trim()));
      }
      expect(find.text(t.contrats.copie), findsOneWidget);
      expect(
        find.textContaining(t.contrats.version(version: '')),
        findsWidgets,
      );
      expect(find.textContaining('Texte ouvert'), findsNothing);
      refuse = true;
      await _toucher(tester, find.byKey(CopierContrat.cle));
      attendreAvisEchec(tester, t.contrats.copieEchec);
    });

    testWidgets('le texte ouvert se choisit d un bout a l autre', (
      WidgetTester tester,
    ) async {
      await _contrat(
        tester,
        FauxPortContrats(lu: (LangueCarte _) => contratALireJson()),
      );
      await _toucher(
        tester,
        find.byKey(ClesContrat.piece(PieceContrat.contrat)),
      );
      final String copie = await toutCopier(tester);
      expect(copie, startsWith('Ce contrat lie'));
      // Chaque paragraphe garde sa ligne, une puce celle de son texte.
      expect(copie, contains('indépendant.\n1. Votre mission\nVous enseignez'));
      expect(copie, contains('\n• remplir le point de fin de séance.\n2. '));
      expect(copie, endsWith('prestataire de services.'));
      expect(find.byKey(CopierContrat.cle), findsNWidgets(2));
    });

    testWidgets('en arabe, le texte ouvert se choisit d un bout a l autre', (
      WidgetTester tester,
    ) async {
      await _contrat(
        tester,
        FauxPortContrats(
          lu: (LangueCarte l) => contratALireJson(
            langue: l.name,
            texte:
                'اتفق الطرفان على ما يلي.\n\n'
                '1. عملك\n- تبدأ الحصة في موعدها.\n- تملأ خلاصة الحصة.\n\n'
                '2. صفتك\nأنت معلّم مستقل.',
          ),
        ),
      );
      await _toucher(tester, find.text('العربية'));
      await _toucher(
        tester,
        find.byKey(ClesContrat.piece(PieceContrat.contrat)),
      );
      // Chaque puce ouvre la ligne de son texte, comme a l'ecran.
      expect(
        await toutCopier(tester),
        'اتفق الطرفان على ما يلي.\n'
        '1. عملك\n• تبدأ الحصة في موعدها.\n• تملأ خلاصة الحصة.\n'
        '2. صفتك\nأنت معلّم مستقل.',
      );
    });

    testWidgets('changer de langue redemande de lire', (
      WidgetTester tester,
    ) async {
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte l) => contratALireJson(langue: l.name),
      );
      await _contrat(tester, port);
      await _lire(tester);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      await _toucher(tester, find.text('العربية'));
      expect(find.text('أنت مستقل'), findsOneWidget);
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(find.text(_aOuvrir(PieceContrat.contrat)), findsOneWidget);
      expect(port.signatures, isEmpty);
    });

    testWidgets('un autre texte arrive pendant la lecture : tout se rouvre', (
      WidgetTester tester,
    ) async {
      String empreinte = 'e1';
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte l) =>
            contratALireJson(langue: l.name, empreinte: empreinte),
      );
      await _contrat(tester, port);
      await _lire(tester);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      empreinte = 'e2';
      ProviderScope.containerOf(tester.element(find.byType(ContratPage)))
          .invalidate(contratProvider);
      await _attendre(tester);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      expect(find.text(_aOuvrir(PieceContrat.contrat)), findsOneWidget);
      expect(find.textContaining('Texte ouvert'), findsNothing);
      expect(port.signatures, isEmpty);
    });

    testWidgets('la famille repond a la question du debut, dans les deux '
        'sens', (WidgetTester tester) async {
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte l) => contratALireJson(langue: l.name, famille: true),
      );
      await _contrat(tester, port);
      await _lire(tester);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      await _toucher(tester, find.byKey(ClesContrat.religion));
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(find.text(t.contrats.manque.debut), findsOneWidget);
      await _toucher(
        tester,
        find.byKey(ClesContrat.debut(sansAttendre: false)),
      );
      await tester.enterText(find.byKey(ClesContrat.nom), 'Amina Exemple');
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(port.signatures.single.debutImmediat, isFalse);
    });

    testWidgets('le texte a change : rien n est signe, il se relit', (
      WidgetTester tester,
    ) async {
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte l) => contratALireJson(langue: l.name),
      );
      await _contrat(tester, port);
      await _lire(tester);
      await _toucher(tester, find.byKey(ClesContrat.lu));
      await _toucher(tester, find.byKey(ClesContrat.religion));
      await tester.enterText(find.byKey(ClesContrat.nom), 'Idris Modele');
      port.refusSignature = const ContratRefuse(RefusContrat.texteChange);
      await _toucher(tester, find.byKey(ClesContrat.signer));
      attendreAvisEchec(tester, t.contrats.echec.texteChange);
      expect(find.byKey(ClesContratSigne.carte), findsNothing);
      // La case ne vaut plus : il faut relire.
      port.refusSignature = null;
      await _toucher(tester, find.byKey(ClesContrat.signer));
      expect(find.text(_aOuvrir(PieceContrat.contrat)), findsOneWidget);
      expect(port.signatures, isEmpty);
    });

    testWidgets('sans nom en lettres latines, la page dit quoi donner', (
      WidgetTester tester,
    ) async {
      String? nom;
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte l) => contratALireJson(langue: l.name, nom: nom),
      );
      await _contrat(tester, port);
      expect(find.byKey(ClesContrat.signer), findsNothing);
      expect(find.text(t.contrats.nom.manque), findsOneWidget);
      await _toucher(tester, find.byKey(ClesContrat.donnerNom));
      await _toucher(tester, find.byKey(ClesIdentite.enregistrer));
      expect(find.text(t.contrats.identite.erreurNom), findsOneWidget);
      await tester.enterText(find.byKey(ClesIdentite.nom), 'Idris Modele');
      await tester.enterText(find.byKey(ClesIdentite.pieceFin), '123456');
      await _toucher(tester, find.byKey(ClesIdentite.enregistrer));
      expect(find.text(t.contrats.identite.erreurPiece), findsOneWidget);
      await tester.enterText(find.byKey(ClesIdentite.pieceFin), '');
      nom = 'Idris Modele';
      await _toucher(tester, find.byKey(ClesIdentite.enregistrer));
      expect(port.donnees.nom, 'Idris Modele');
      expect(port.donnees.pieceFin, isNull);
      expect(find.byKey(ClesContrat.signer), findsOneWidget);
    });

    testWidgets('un contrat signe se relit, et ceux d avant aussi', (
      WidgetTester tester,
    ) async {
      final FauxPortContrats port = FauxPortContrats(
        lu: (LangueCarte _) => <String, Object?>{
          'sorte': 'teacher_service_contract',
          'a_signer': false,
          'signature': contratSigneJson(),
        },
        documents: ContratsPersonne.depuis(<String, Object?>{
          'contrats': <Object?>[
            contratSigneJson(),
            contratSigneJson(
              id: 'c0',
              version: '2026-06-01',
              etat: 'remplace',
              langues: const <String>['fr'],
            ),
          ],
        }),
      );
      await _contrat(tester, port);
      expect(find.text(t.contrats.signe.titre), findsOneWidget);
      expect(
        find.byKey(ClesContratSigne.precedent('2026-06-01')),
        findsOneWidget,
      );
      await _toucher(
        tester,
        find.byKey(ClesContratSigne.piece(PieceContrat.remuneration)),
      );
      expect(find.byType(TexteContrat), findsOneWidget);
    });

    testWidgets(
      'rien a signer : la page le dit et montre les accords d avant',
      (WidgetTester tester) async {
        await _contrat(
          tester,
          FauxPortContrats(),
          avant: <Acceptation>[
            Acceptation(
              sorte: SorteContrat.contratEnseignant,
              version: '2026-10-jur',
              accepteeLe: DateTime(2026, 10, 20),
            ),
          ],
        );
        expect(find.text(t.contrats.rien), findsOneWidget);
        expect(
          find.text(t.enseignant.profil.contratEnseignant),
          findsOneWidget,
        );
      },
    );

    testWidgets('une panne se dit, et se relit', (WidgetTester tester) async {
      final FauxPortContrats port = FauxPortContrats()
        ..refus = const ContratRefuse(RefusContrat.panne);
      await _contrat(tester, port);
      expect(find.text(t.contrats.erreur), findsOneWidget);
      port.refus = null;
      await _toucher(tester, find.text(t.commun.reessayer));
      expect(find.text(t.contrats.rien), findsOneWidget);
    });

    testWidgets('a 1280 la lecture et la signature sont cote a cote', (
      WidgetTester tester,
    ) async {
      await _contrat(
        tester,
        FauxPortContrats(
          lu: (LangueCarte l) => contratALireJson(langue: l.name),
        ),
        taille: const Size(1280, 1600),
      );
      final double gauche = tester
          .getTopLeft(find.byKey(ClesContrat.langue))
          .dx;
      final double droite = tester.getTopLeft(find.byKey(ClesContrat.lu)).dx;
      expect(droite, greaterThan(gauche + 400));
    });
  });

  group('La direction', () {
    Future<void> direction(
      WidgetTester tester,
      FauxPortContratsDirection port,
    ) => _monter(
      tester,
      const ContratsDirectionPage(),
      surcharges: <Override>[
        portContratsDirectionProvider.overrideWithValue(port),
      ],
    );

    testWidgets('lire, signer pour l academie, et voir qui a signe', (
      WidgetTester tester,
    ) async {
      final FauxPortContratsDirection port = FauxPortContratsDirection();
      await direction(tester, port);
      final d = t.contrats.direction;
      expect(find.text(d.prete), findsOneWidget);
      // La famille est deja en vigueur : aucun geste.
      expect(
        find.byKey(ClesContratsDirection.signer(SorteContratComplet.famille)),
        findsNothing,
      );
      expect(find.textContaining(d.attendre), findsOneWidget);

      await _toucher(
        tester,
        find.byKey(
          ClesContratsDirection.piece(
            SorteContratComplet.enseignant,
            PieceContrat.contrat,
          ),
        ),
      );
      expect(find.text(d.lireIntro), findsOneWidget);
      expect(port.gestes, isEmpty);
      await tester.binding.handlePopRoute();
      await _attendre(tester);

      await _toucher(
        tester,
        find.byKey(
          ClesContratsDirection.signer(SorteContratComplet.enseignant),
        ),
      );
      expect(find.text(d.feuille.consequence(n: 2)), findsOneWidget);
      await _toucher(tester, find.byKey(ClesContratsDirection.confirmer));
      expect(find.text(d.feuille.erreurNom), findsOneWidget);
      expect(port.gestes, isEmpty);
      await tester.enterText(
        find.byKey(ClesContratsDirection.nom),
        'Sami Exemple',
      );
      await _toucher(
        tester,
        find.byKey(
          ClesContratsDirection.fonction(FonctionSignataire.representant),
        ),
      );
      await _toucher(tester, find.byKey(ClesContratsDirection.confirmer));
      expect(port.gestes, <(SorteContratComplet, String, FonctionSignataire)>[
        (
          SorteContratComplet.enseignant,
          'Sami Exemple',
          FonctionSignataire.representant,
        ),
      ]);
      expect(find.text(d.fait(n: 2)), findsOneWidget);
    });

    testWidgets('vingt personnes a la fois ; une ligne ouvre ses documents', (
      WidgetTester tester,
    ) async {
      await direction(
        tester,
        FauxPortContratsDirection(contratsDirectionJson(familles: 25)),
      );
      expect(find.byKey(ClesContratsDirection.personne('f1')), findsOneWidget);
      expect(find.byKey(ClesContratsDirection.personne('f0')), findsNothing);
      await _toucher(
        tester,
        find.bySemanticsLabel(t.admin.candidatures.pagination.suivante),
      );
      await _toucher(tester, find.byKey(ClesContratsDirection.personne('f0')));
      expect(find.text('carte f0'), findsOneWidget);
    });

    testWidgets('une panne se dit', (WidgetTester tester) async {
      await direction(
        tester,
        FauxPortContratsDirection()
          ..refus = const ContratRefuse(RefusContrat.panne),
      );
      expect(find.text(t.contrats.direction.erreur), findsOneWidget);
    });
  });

  group('Le Compte', () {
    Future<void> compte(
      WidgetTester tester,
      FauxPortContrats port, {
      bool toujours = false,
    }) => _monter(
      tester,
      Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? _) => Column(
          children: <Widget>[
            ?attenteContrat(context, ref),
            GroupeReglages(
              lignes: <LigneRubrique>[
                const LigneRubrique(libelle: 'autre'),
                ?ligneMonContrat(context, ref, toujours: toujours),
              ],
            ),
          ],
        ),
      ),
      surcharges: <Override>[portContratsProvider.overrideWithValue(port)],
    );

    testWidgets('une signature attendue se voit en tete et sur la ligne', (
      WidgetTester tester,
    ) async {
      await compte(
        tester,
        FauxPortContrats(
          lu: (LangueCarte l) => contratALireJson(langue: l.name),
        ),
      );
      expect(find.byKey(cleAttenteContrat), findsOneWidget);
      expect(
        find.text(t.contrats.ligne.aSigner(date: '5 janvier 2027')),
        findsOneWidget,
      );
    });

    testWidgets('rien a signer, ou une panne : rien ne s ajoute au Compte', (
      WidgetTester tester,
    ) async {
      await compte(tester, FauxPortContrats());
      expect(find.byKey(cleAttenteContrat), findsNothing);
      expect(find.byKey(cleLigneContrat), findsNothing);
      await compte(
        tester,
        FauxPortContrats()..refus = const ContratRefuse(RefusContrat.panne),
        toujours: true,
      );
      expect(find.byKey(cleAttenteContrat), findsNothing);
      expect(find.byKey(cleLigneContrat), findsOneWidget);
    });
  });

  group('Mes documents', () {
    final ContratsPersonne documents = ContratsPersonne.depuis(
      <String, Object?>{
        'contrats': <Object?>[contratSigneJson()],
        'papiers': const <String, Object?>{
          'nom': 'Idris Modele',
          'attestation': true,
          'activite_depuis': '2026-11-01',
          'versements_depuis': null,
        },
      },
    );

    Future<void> section(WidgetTester tester, FauxPortContrats port) => _monter(
      tester,
      const SingleChildScrollView(
        child: SectionDocumentsAttestes(personneId: 'p', demandee: null),
      ),
      surcharges: <Override>[
        portContratsProvider.overrideWithValue(port),
        portDocumentsAttestesProvider.overrideWithValue(
          FauxPortAttestes(const DocumentsPersonne()),
        ),
        portEnregistrementFichierProvider.overrideWithValue(
          FauxEnregistrement(),
        ),
        horlogeFormulairesProvider.overrideWithValue(
          () => DateTime(2026, 12, 22),
        ),
      ],
    );

    testWidgets('l exemplaire du contrat ; sans information donnee, rien a '
        'ajouter', (WidgetTester tester) async {
      final FauxPortContrats port = FauxPortContrats(documents: documents);
      await section(tester, port);
      expect(
        find.byKey(ClesAttestes.contrat('2026-12-22', PieceContrat.contrat)),
        findsOneWidget,
      );
      await _toucher(
        tester,
        find.byKey(ClesAttestes.contrat('2026-12-22', PieceContrat.contrat)),
      );
      expect(find.text(t.contrats.papiers.ajouter), findsNothing);
      await _toucher(tester, find.byKey(ClesAttestes.pdf));
      expect(port.demandes.single.quoi, 'c1 contrat');
      expect(port.demandes.single.champs, isEmpty);
    });

    testWidgets('un releve se cree sur une periode, jamais avant la premiere '
        'seance, avec ce que la personne choisit', (WidgetTester tester) async {
      final FauxPortContrats port = FauxPortContrats(
        documents: documents,
        donnees: const IdentitePapiers(nom: 'Idris Modele', pays: 'GN'),
      );
      await section(tester, port);
      expect(
        find.byKey(ClesAttestes.papier(PapierDemarche.versements)),
        findsNothing,
      );
      await _toucher(
        tester,
        find.byKey(ClesAttestes.papier(PapierDemarche.activite)),
      );
      await _toucher(tester, find.byKey(ClesAttestes.periode(12)));
      await _toucher(tester, find.byKey(ClesAttestes.champ(ChampPapier.pays)));
      await _toucher(tester, find.byKey(ClesAttestes.pdf));
      expect(port.demandes.single.du, DateTime(2026, 11));
      expect(port.demandes.single.au, DateTime(2026, 12));
      expect(port.demandes.single.champs, <ChampPapier>{ChampPapier.pays});
    });
  });
}
