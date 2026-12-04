// CHARGEMENT-CODE-1 (03/12/2026) : une page du Coran qui n'arrive pas dit sa
// vraie cause (K-59 ; LOT-DEPOT-SIMPLE : « jamais « connexion » pour un refus
// du serveur »). Phrases : `REFONTE-ESPACES/chargement-supports/SPEC.md` §3.2
// a §3.4, arbitrages A4, A5, A8, A13.
//
// Les erreurs sont fabriquees par le VRAI chargeur des livres (reponse 403,
// coupure du transport, fichier qui ne correspond pas a son empreinte), puis
// levees par la mise en page : le chemin est celui de l'application, de la
// reponse du serveur jusqu'a la phrase a l'ecran.
//
// Les phrases attendues sont ecrites en clair (francais) : ces tests se
// compilent aussi sur `main`, ou ils echouent, ce qui prouve le defaut.
//
// Ce que ces tests ne prouvent pas : la production (seul le directeur la
// prouve), un vrai reseau, un vrai navigateur.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, SocketException;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show CachingAssetBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show
        AsyncValue,
        Consumer,
        ProviderContainer,
        ProviderSubscription,
        Ref,
        WidgetRef;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/accessibilite/age_eleve.dart';
import 'package:rewayah_academy/core/accessibilite/age_eleve_supabase.dart';
import 'package:rewayah_academy/core/coran/vue_lecteur.dart'
    show CauseEchecPage;
import 'package:rewayah_academy/core/domain/enums.dart'
    show AccountStatus, AppRole, InterfaceMode;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/catalogue_madina15.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/moteur_livres.dart'
    show chargeurLivresProvider, policesLivresProvider;
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/mouvement/attente_apres_echec.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart'
    show causeEchecDe, relireSourcesDeLaPage;
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart'
    show portNavigationCoranProvider;
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/salle_enseignant/page_coran_salle.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_non_arrivee.dart'
    show AttentePageCoran, RegistrePageNonArrivee, phraseCausePage;
import 'package:rewayah_academy/features/tc_mushaf/textes_lecteur_coran.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_focus_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_verset_agrandi.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/mushaf_15l.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

const int _page = 544;

/// Une ressource qu'on va chercher a une adresse (le telechargement reel du
/// chargeur, `http.get`).
RessourceLivre _aAdresse() => RessourceLivre(
  id: 'madina15-test',
  nature: NatureRessource.donnees,
  source: SourceAdresse(
    () async => Uri.parse('https://livres.invalid/madina15.json'),
  ),
  empreinte: 'a' * 64,
  taille: 4,
);

/// L'erreur que le vrai chargeur leve quand le client HTTP repond par
/// [reponse].
Future<Object> _erreurDuChargeur(MockClientHandler reponse) async {
  try {
    await http.runWithClient(
      () => ChargeurLivres(depot: DepotLivresMemoire()).obtenir(_aAdresse()),
      () => MockClient(reponse),
    );
  } on Object catch (erreur) {
    return erreur;
  }
  throw StateError('le chargeur aurait du echouer');
}

/// L'erreur que le vrai chargeur leve pour un fichier du site qui ne
/// correspond pas a son empreinte.
Future<Object> _erreurIntegrite() async {
  try {
    await ChargeurLivres(
      depot: DepotLivresMemoire(),
      lireWeb: (String _) async => Uint8List.fromList(utf8.encode('faux')),
    ).obtenir(
      RessourceLivre(
        id: 'madina15-p541',
        nature: NatureRessource.donnees,
        source: const SourceWeb('livres/madina15-p541.json'),
        empreinte: 'b' * 64,
        taille: 4,
      ),
    );
  } on Object catch (erreur) {
    return erreur;
  }
  throw StateError('le chargeur aurait du refuser le fichier');
}

/// Un client qui rend une reponse en flux, telle quelle (le flux d'un
/// `MockClient.streaming` ne transmet pas sa fin sous l'horloge du test).
class _ClientLent extends http.BaseClient {
  _ClientLent(this.reponse);

  final http.StreamedResponse Function() reponse;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      reponse();
}

late Object _refus;
late Object _coupure;
late Object _integrite;

/// La mise en page de l'application, en panne a la demande, ou retenue.
class _MiseEnPagePilotable extends LayoutMadina15 {
  _MiseEnPagePilotable({this.panne, this.panneComposition})
    : super(chargeur: ChargeurLivres(depot: DepotLivresMemoire()));

  Object? panne;

  /// Ce que la source promet (la composition de Medine) ne se lit pas ; le
  /// texte, lui, arrive.
  Object? panneComposition;

  @override
  Future<DisponibiliteLayout> disponibilite() async {
    final Object? p = panneComposition;
    // ignore: only_throw_errors
    if (p != null) throw p;
    return super.disponibilite();
  }

  int lectures = 0;
  Completer<void>? retenue;

  /// Les lectures de chaque page, et les pages dont la lecture echoue (coupure).
  final Map<int, int> lecturesPar = <int, int>{};
  final Set<int> pannesSur = <int>{};

  @override
  Future<LayoutPage?> layoutDe(int numeroPage) async {
    lectures++;
    lecturesPar[numeroPage] = (lecturesPar[numeroPage] ?? 0) + 1;
    final Completer<void>? r = retenue;
    if (r != null) await r.future;
    // La vraie erreur du chargeur, telle quelle.
    // ignore: only_throw_errors
    if (pannesSur.contains(numeroPage)) throw _coupure;
    final Object? p = panne;
    // Les vraies erreurs du chargeur, telles quelles.
    // ignore: only_throw_errors
    if (p != null) throw p;
    return super.layoutDe(numeroPage);
  }
}

/// Le reseau de l'appareil, que le test coupe et retablit.
final class _Reseau {
  final StreamController<bool> flux = StreamController<bool>.broadcast();
  bool horsLigne = false;

  Override get surcharge => horsLigneProvider.overrideWith((Ref _) async* {
    yield horsLigne;
    yield* flux.stream;
  });

  void poser({required bool horsLigne}) {
    this.horsLigne = horsLigne;
    flux.add(horsLigne);
  }
}

/// Un corpus dont la page est lue mais vide : le texte n'est pas installe.
class _CorpusSansTexte extends CorpusDepuisLayout {
  _CorpusSansTexte() : super(layoutMadina15DesTests());

  @override
  Future<PageCorpus?> page(int numeroPage) async =>
      PageCorpus(numero: numeroPage, versets: const <VersetCorpus>[]);
}

/// Un corpus en panne a la demande, ou retenu : le texte de la page se refuse
/// (`EchecCorpusCoran`) alors que la mise en page est lue.
class _CorpusCapricieux extends CorpusDepuisLayout {
  _CorpusCapricieux() : super(layoutMadina15DesTests());

  bool echoue = true;
  Completer<void>? retenue;
  int lectures = 0;

  @override
  Future<PageCorpus?> page(int numeroPage) async {
    lectures++;
    final Completer<void>? r = retenue;
    if (r != null) await r.future;
    if (echoue) {
      throw const EchecCorpusCoran(
        'page refusee',
        cause: MotifEchecLivre.serveur,
      );
    }
    return super.page(numeroPage);
  }
}

/// Un eleve mineur connu : la route le tutoie.
class _AgeMineur implements PortAgeEleve {
  @override
  AgeEleve ageDeLEleve() => AgeEleve.mineur;
}

/// Un eleve connecte, session deja lue, en Interface guidee ou non.
class _SessionEleve extends SessionControleur {
  _SessionEleve({this.guidee = false});

  final bool guidee;

  @override
  SessionState build() => SessionState(
    resolue: true,
    role: AppRole.student,
    profileId: 'eleve-test',
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
    interfaceMode: guidee ? InterfaceMode.enfant : InterfaceMode.standard,
  );
}

/// Un paquet d'assets sans police declaree : le moteur des livres les charge.
class _PaquetSansPolice extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(
    Uint8List.fromList(utf8.encode(key == 'FontManifest.json' ? '[]' : '')),
  );
}

/// Les polices du moteur des livres : tant que [echoue] est vrai, la
/// preparation echoue ; ensuite elle se fait attendre (reseau lent apres
/// « Reessayer »).
class _PolicesCapricieuses {
  bool echoue = true;

  late final PolicesLivres polices = PolicesLivres(
    chargeur: ChargeurLivres(
      depot: DepotLivresMemoire(),
      lireAsset: (String _) async => Uint8List(4),
      fichiersAppLocaux: false,
    ),
    paquet: _PaquetSansPolice(),
    enregistrer: (String _, Uint8List _) {
      if (echoue) throw StateError('police refusee');
      return Completer<void>().future;
    },
  );
}

/// Monte l'ecran que la route `/eleve/coran` construit (`MushafPage(pourEleve:
/// true)`), avec la session d'un eleve : adulte, mineur ou en Interface guidee.
Future<void> _routeEleve(
  WidgetTester tester, {
  required bool pourEleve,
  bool mineur = false,
  bool guidee = false,
  bool police = true,
  Object? panne,
  Future<String?> Function(String eleveId)? lectureType,
  Size taille = const Size(412, 915),
}) => _monter(
  tester,
  miseEnPage: _MiseEnPagePilotable(panne: panne),
  police: police,
  taille: taille,
  vue: MushafPage(pourEleve: pourEleve),
  autres: <Override>[
    portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
    sourceSessionProvider.overrideWithValue(FausseSourceSession()),
    sessionProvider.overrideWith(() => _SessionEleve(guidee: guidee)),
    if (mineur) portAgeEleveProvider.overrideWithValue(_AgeMineur()),
    // Le vrai chemin de production : `portAgeEleveProvider` reste neutre, et
    // l'age vient de la lecture du serveur.
    if (lectureType != null)
      portLectureAgeEleveProvider.overrideWithValue(
        LectureAgeEleveSupabase.avecLecture(lectureType),
      ),
  ],
);

/// Monte le lecteur (`VuePageMushaf`) ou la page de la salle.
Future<void> _monter(
  WidgetTester tester, {
  required PortLayoutMushaf miseEnPage,
  bool salle = false,
  bool police = true,
  bool policeEnAttente = false,
  bool policeParLeMoteur = false,
  _Reseau? reseau,
  Size taille = const Size(412, 915),
  Widget? vue,
  ValueListenable<int>? numeroSalle,
  PortCorpusCoran? corpus,
  bool pourEleve = false,
  bool tutoie = false,
  ChargeurLivres? chargeur,
  List<Override> autres = const <Override>[],
  List<Duration> delaisReprise = const <Duration>[],
  ThemeMode themeMode = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteCapture(
      Scaffold(
        body: SizedBox(
          height: taille.height,
          child: salle
              ? ValueListenableBuilder<int>(
                  valueListenable: numeroSalle ?? ValueNotifier<int>(_page),
                  builder: (BuildContext _, int numero, Widget? _) =>
                      PageCoranSalle(
                        numero: numero,
                        surCarte: true,
                        pourEleve: pourEleve,
                        tutoie: tutoie,
                      ),
                )
              : vue ?? const VuePageMushaf(),
        ),
      ),
      surcharges: <Override>[
        ...surchargesMadina15(
          page: _page,
          layout: miseEnPage,
          policeMushaf: police,
          policeEnAttente: policeEnAttente,
          policeParLeMoteur: policeParLeMoteur,
          corpus: corpus,
          delaisReprise: delaisReprise,
        ),
        (reseau ?? _Reseau()).surcharge,
        ...autres,
        if (chargeur != null)
          chargeurLivresProvider.overrideWithValue(chargeur),
      ],
      themeMode: themeMode,
    ),
  );
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Le texte de [finder] qui contient [extrait], pour un message d'echec.
Finder _contient(String extrait) => find.textContaining(extrait);

/// [f] cherche dans la page [_page] seulement (sa garde d'attente).
Finder _dansPage(Finder f) => find.descendant(
  of: find.byWidgetPredicate(
    (Widget w) => w is AttenteApresEchec && w.identite == _page,
  ),
  matching: f,
);

/// Apres « Reessayer » : le seuil de l'attente (400 ms, l'echec reste), puis le
/// fondu court qui la montre. Reste sous les 20 s de la page.
Future<void> _apresRelance(WidgetTester tester) async {
  await tester.pump(); // l'attente se construit, le seuil part
  await tester.pump(const Duration(milliseconds: 500)); // le seuil passe
  await tester.pump(); // le fondu demarre
  await tester.pump(const Duration(milliseconds: 400)); // le fondu s'acheve
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

const String _phraseReseauDAvant = 'Dès que le réseau revient';
const String _reessayer = 'Réessayer';

void main() {
  setUpAll(() async {
    await chargerPoliceMadina15();
    _refus = await _erreurDuChargeur(
      (http.Request _) async => http.Response('refus', 403),
    );
    _coupure = await _erreurDuChargeur(
      (http.Request _) async => throw http.ClientException('coupure'),
    );
    _integrite = await _erreurIntegrite();
  });

  setUp(() {
    // Les polices sont un etat de processus : un futur ne dans l'horloge d'un
    // test ne doit pas gouverner le suivant.
    oublierPolicesLivres();
    declarerPolicesCoranPretes();
    return LocaleSettings.setLocale(AppLocale.fr);
  });
  tearDown(oublierPolicesLivres);

  group('Le chargeur des livres range chaque echec sous sa vraie cause', () {
    test('un refus du serveur (403) est un refus, jamais le reseau', () {
      expect(_refus, isA<EchecLivre>());
      expect((_refus as EchecLivre).motif.name, 'serveur');
    });

    test('une coupure du transport est le reseau', () {
      expect((_coupure as EchecLivre).motif.name, 'reseau');
    });

    test('un fichier qui ne correspond pas a son empreinte est refuse', () {
      expect((_integrite as EchecLivre).motif.name, 'integrite');
    });

    // Revue du pilote (04/12) : dans le navigateur, un 403 de R2 ou du CDN
    // sans en-tete CORS arrive en ClientException ; l'eleve est en ligne.
    test('navigateur : une ClientException ne prouve pas une coupure', () {
      final http.ClientException e = http.ClientException('Failed to fetch');
      expect(motifEchecDe(e, navigateur: true), MotifEchecLivre.inconnue);
      expect(motifEchecDe(e, navigateur: false), MotifEchecLivre.reseau);
    });

    test('sans cause connue, le reseau seulement si l appareil se sait hors '
        'ligne', () {
      const EchecLivre e = EchecLivre(MotifEchecLivre.inconnue, 'p544');
      expect(causeEchecDe(e), CauseEchecPage.inconnue);
      expect(causeEchecDe(e, horsLigne: true), CauseEchecPage.reseau);
      // Un refus reste un refus, meme hors ligne.
      expect(causeEchecDe(_refus, horsLigne: true), CauseEchecPage.serveur);
    });

    test(
      '511 (portail captif, RFC 6585) est le reseau ; 403 reste un refus',
      () async {
        final Object captif = await _erreurDuChargeur(
          (http.Request _) async => http.Response('', 511),
        );
        expect((captif as EchecLivre).motif, MotifEchecLivre.reseau);
      },
    );

    // Revue du pilote (04/12, point 1) : une requete muette ne garde pas sa
    // place ; « Reessayer » relance vraiment.
    testWidgets('une requete muette echoue a 20 s, sans cause, et la '
        'suivante repart', (WidgetTester tester) async {
      int envois = 0;
      final ChargeurLivres c = ChargeurLivres(depot: DepotLivresMemoire());
      Object? echec;
      await http.runWithClient(
        () async {
          unawaited(
            c
                .obtenir(_aAdresse())
                .then<void>((_) {}, onError: (Object e) => echec = e),
          );
          await tester.pump(const Duration(seconds: 19));
          expect(echec, isNull);
          await tester.pump(const Duration(seconds: 2));
          expect((echec! as EchecLivre).motif, MotifEchecLivre.inconnue);
          unawaited(c.obtenir(_aAdresse()).then<void>((_) {}, onError: (_) {}));
          await tester.pump();
          expect(envois, 2, reason: 'la place en vol est liberee');
          await tester.pump(const Duration(seconds: 21));
        },
        () => MockClient((http.Request _) {
          envois++;
          return Completer<http.Response>().future;
        }),
      );
    });

    testWidgets('un telechargement lent qui avance n est jamais coupe', (
      WidgetTester tester,
    ) async {
      final Uint8List contenu = Uint8List.fromList(utf8.encode('abcdef'));
      final String empreinte =
          await tester.runAsync(() => empreinteSha256(contenu)) ?? '';
      final RessourceLivre r = RessourceLivre(
        id: 'lent',
        nature: NatureRessource.donnees,
        source: SourceAdresse(
          () async => Uri.parse('https://livres.invalid/l'),
        ),
        empreinte: empreinte,
        taille: contenu.length,
      );
      Uint8List? recu;
      await http.runWithClient(
        () async {
          unawaited(
            ChargeurLivres(depot: DepotLivresMemoire())
                .obtenir(r)
                .then((Uint8List o) => recu = o),
          );
          // Trois morceaux, 15 s d'ecart : 45 s en tout, jamais 20 s muettes.
          for (int i = 0; i < 4; i++) {
            await tester.pump(const Duration(seconds: 15));
          }
          // La fin du flux et le controle de l empreinte suivent.
          for (int i = 0; i < 3; i++) {
            await tester.pump(const Duration(seconds: 1));
          }
          expect(recu, contenu);
        },
        () => _ClientLent(() {
          final StreamController<List<int>> flux =
              StreamController<List<int>>();
          unawaited(() async {
            for (int i = 0; i < 3; i++) {
              await Future<void>.delayed(const Duration(seconds: 15));
              flux.add(contenu.sublist(i * 2, i * 2 + 2));
            }
            await flux.close();
          }());
          return http.StreamedResponse(flux.stream, 200);
        }),
      );
    });

    test('une SocketException brute est une coupure prouvee', () {
      expect(
        motifEchecDe(const SocketException('hors ligne')),
        MotifEchecLivre.reseau,
      );
      expect(motifEchecDe(StateError('autre')), MotifEchecLivre.inconnue);
    });
  });

  group('Le lecteur dit une phrase vraie par cause', () {
    testWidgets('reseau : la page n est pas arrivee, le reseau est peut-etre '
        'lent ou coupe, et « Reessayer »', (WidgetTester tester) async {
      await _monter(tester, miseEnPage: _MiseEnPagePilotable(panne: _coupure));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      expect(
        _contient('le réseau est peut-être lent ou coupé'),
        findsOneWidget,
      );
      expect(find.text(_reessayer), findsOneWidget);
      expect(_contient(_phraseReseauDAvant), findsNothing);
    });

    testWidgets('refus du serveur : jamais le reseau de l eleve', (
      WidgetTester tester,
    ) async {
      await _monter(tester, miseEnPage: _MiseEnPagePilotable(panne: _refus));
      expect(
        find.text("La page $_page ne s'ouvre pas pour l'instant"),
        findsOneWidget,
      );
      expect(_contient("Ce n'est pas ton réseau"), findsOneWidget);
      expect(_contient(_phraseReseauDAvant), findsNothing);
      expect(_contient('lent ou coupé'), findsNothing);
      expect(find.text(_reessayer), findsOneWidget);
    });

    testWidgets('integrite : le fichier recu n a pas ete utilise', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _integrite),
      );
      expect(
        find.text("La page $_page n'a pas pu être vérifiée"),
        findsOneWidget,
      );
      expect(_contient("il n'a pas été utilisé"), findsOneWidget);
      expect(_contient(_phraseReseauDAvant), findsNothing);
      expect(find.text(_reessayer), findsOneWidget);
    });

    testWidgets('20 s sans reponse : la page n est pas arrivee, sans cause, '
        'et « Reessayer » relit la page', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..retenue = Completer<void>();
      await _monter(tester, miseEnPage: miseEnPage);
      expect(find.byType(Skeleton), findsWidgets);

      await tester.pump(const Duration(seconds: 19));
      expect(find.text("La page $_page n'est pas arrivée"), findsNothing);

      await tester.pump(const Duration(seconds: 2));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      // Aucune cause : on ne la connait pas (A8).
      expect(find.text('Réessaie.'), findsOneWidget);
      expect(_contient('réseau'), findsNothing);
      expect(_contient('académie'), findsNothing);

      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      await stabiliser(tester);
      expect(find.byType(PageMadina15), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    // Revue finale (04/12, point 3) : le vrai chemin de production. Le port
    // d'age neutre n'est pas touche : l'age vient de la lecture du serveur.
    testWidgets('production : student_type "minor" lu sur le serveur tutoie', (
      WidgetTester tester,
    ) async {
      await _routeEleve(
        tester,
        pourEleve: true,
        police: false,
        lectureType: (String _) async => 'minor',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(_contient('dis-le à ton enseignant'), findsOneWidget);
      expect(_contient('Réessayez'), findsNothing);
    });

    testWidgets('production : "autonomous" lu sur le serveur vouvoie', (
      WidgetTester tester,
    ) async {
      await _routeEleve(
        tester,
        pourEleve: true,
        police: false,
        lectureType: (String _) async => 'autonomous',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(_contient('dites-le à votre enseignant'), findsOneWidget);
      expect(_contient('dis-le à ton'), findsNothing);
    });

    // Revue finale (04/12, point 4) : un echec passager de la lecture de l'age
    // n'est pas garde pour la session.
    testWidgets('un echec passager de la lecture de l age est relu', (
      WidgetTester tester,
    ) async {
      int lectures = 0;
      await _routeEleve(
        tester,
        pourEleve: true,
        police: false,
        lectureType: (String _) async {
          lectures++;
          if (lectures == 1) throw Exception('reseau');
          return 'minor';
        },
      );
      await tester.pump(const Duration(seconds: 5));
      expect(lectures, greaterThan(1));
      expect(_contient('dis-le à ton enseignant'), findsOneWidget);
    });

    test(
      'ageEleveProvider : un echec n est pas garde, une reponse l est',
      () async {
        int lectures = 0;
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            portLectureAgeEleveProvider.overrideWithValue(
              LectureAgeEleveSupabase.avecLecture((String _) async {
                lectures++;
                if (lectures == 1) throw Exception('reseau');
                return 'minor';
              }),
            ),
          ],
        );
        addTearDown(c.dispose);
        final ProviderSubscription<AsyncValue<AgeEleve>> ecoute = c.listen(
          ageEleveProvider('e1'),
          (_, _) {},
        );
        // Un echec passager (Exception) est relu par Riverpod : l'age arrive.
        expect(await c.read(ageEleveProvider('e1').future), AgeEleve.mineur);
        // La reponse du serveur, elle, est gardee : plus aucune lecture.
        expect(await c.read(ageEleveProvider('e1').future), AgeEleve.mineur);
        ecoute.close();
        expect(lectures, 2, reason: 'la reponse du serveur est gardee');
      },
    );

    // Revue finale (04/12, point 2) : l'ecran que la route /eleve/coran
    // construit (`MushafPage(pourEleve: true)`) pose lui-meme le registre de
    // l'eleve : adulte vouvoye, mineur tutoye, jamais la direction ; l'ecran
    // sans `pourEleve` (route de l'enseignant) garde ses phrases.
    group('Route du Coran de l\'eleve : MushafPage', () {
      testWidgets('adulte : police absente, vouvoye, vers l enseignant', (
        WidgetTester tester,
      ) async {
        await _routeEleve(tester, pourEleve: true, police: false);
        expect(_contient('Réessayez'), findsOneWidget);
        expect(_contient('dites-le à votre enseignant'), findsOneWidget);
        expect(_contient('direction'), findsNothing);
      });

      testWidgets('adulte : page refusee, vouvoye, vers l enseignant', (
        WidgetTester tester,
      ) async {
        await _routeEleve(tester, pourEleve: true, panne: _refus);
        expect(_contient('votre enseignant'), findsOneWidget);
        expect(_contient('ton '), findsNothing);
        expect(_contient('Réessaie.'), findsNothing);
      });

      testWidgets('mineur : police absente, tutoye, vers l enseignant', (
        WidgetTester tester,
      ) async {
        await _routeEleve(tester, pourEleve: true, mineur: true, police: false);
        expect(_contient('dis-le à ton enseignant'), findsOneWidget);
        expect(_contient('direction'), findsNothing);
        expect(_contient('Réessayez'), findsNothing);
      });

      testWidgets('mineur : page refusee, tutoye, vers l enseignant', (
        WidgetTester tester,
      ) async {
        await _routeEleve(tester, pourEleve: true, mineur: true, panne: _refus);
        expect(_contient('ton enseignant'), findsOneWidget);
        expect(_contient('votre'), findsNothing);
      });

      testWidgets('adulte en Interface guidee : tutoye, comme l Accueil', (
        WidgetTester tester,
      ) async {
        await _routeEleve(tester, pourEleve: true, guidee: true, police: false);
        expect(_contient('dis-le à ton enseignant'), findsOneWidget);
        expect(_contient('Réessayez'), findsNothing);
      });

      testWidgets('enseignant : police absente, vers la direction', (
        WidgetTester tester,
      ) async {
        await _routeEleve(tester, pourEleve: false, police: false);
        expect(_contient('prévenez la direction'), findsOneWidget);
        expect(_contient('enseignant'), findsNothing);
      });

      test('la route de l eleve construit MushafPage(pourEleve: true)', () {
        final String source = File('lib/core/router/app_router.dart')
            .readAsStringSync();
        final int route = source.indexOf('path: Routes.eleveCoran');
        expect(route, greaterThan(0));
        expect(
          source.substring(route, route + 900),
          contains('MushafPage(pourEleve: true)'),
        );
      });
    });

    // Revue finale (04/12, point 1) : « Reessayer » apres un echec de la
    // police. L'ancienne phrase d'echec ne reste pas a l'ecran : l'attente
    // (squelette) la remplace.
    for (final bool salle in <bool>[false, true]) {
      testWidgets(
        '${salle ? 'salle' : 'lecteur'} : Reessayer apres un echec de '
        'la police remplace la phrase par l attente',
        (WidgetTester tester) async {
          oublierPolicesLivres();
          addTearDown(oublierPolicesLivres);
          final _PolicesCapricieuses capricieuses = _PolicesCapricieuses();
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(),
            salle: salle,
            policeParLeMoteur: true,
            autres: <Override>[
              policesLivresProvider.overrideWithValue(capricieuses.polices),
            ],
          );
          await tester.pump(const Duration(seconds: 1));
          expect(
            _contient("n'a pas pu se charger"),
            findsOneWidget,
            reason: 'la phrase d echec de la police est la',
          );
          capricieuses.echoue = false;
          await tester.tap(find.text(_reessayer));
          await _apresRelance(tester);
          expect(_contient("n'a pas pu se charger"), findsNothing);
          // Point B : le pied de page ne dit pas « composition approchee » (la
          // mise en page est lue, seule la police se recharge).
          expect(_contient('Composition approchée'), findsNothing);
          expect(_contient('pas encore importé'), findsNothing);
          expect(find.text(_reessayer), findsNothing);
          expect(find.byType(Skeleton), findsWidgets);
          // La preparation reste dans sa borne : toujours l'attente, jamais
          // l'ancienne phrase ni une phrase de page.
          await tester.pump(const Duration(seconds: 30));
          expect(_contient("n'a pas pu se charger"), findsNothing);
          expect(_contient("n'est pas arrivée"), findsNothing);
          expect(find.byType(Skeleton), findsWidgets);
          // A la borne de 90 s, la phrase de la police revient.
          await tester.pump(const Duration(seconds: 70));
          expect(_contient("n'a pas pu se charger"), findsOneWidget);
        },
      );
    }

    // Revue finale (04/12, point 2) : « Reessayer » sur une page en echec. La
    // relecture garde l'ancienne erreur avec isLoading : l'ancienne cause ne
    // reste pas a l'ecran, l'attente la remplace et le delai de 20 s se rearme.
    for (final bool salle in <bool>[false, true]) {
      testWidgets('${salle ? 'salle' : 'lecteur'} : Reessayer apres un refus '
          'montre l attente, pas l ancienne cause', (
        WidgetTester tester,
      ) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
          panne: _refus,
        );
        await _monter(tester, miseEnPage: miseEnPage, salle: salle);
        expect(_contient("L'académie a reçu"), findsOneWidget);
        miseEnPage.retenue = Completer<void>();
        await tester.tap(find.text(_reessayer));
        await _apresRelance(tester);
        // La page relancee, et elle seule : dans le lecteur, une page voisine
        // peut entrer dans la fenetre quand la sienne raccourcit.
        expect(_dansPage(_contient("L'académie a reçu")), findsNothing);
        expect(find.byType(Skeleton), findsWidgets);
        if (salle) {
          // Le squelette de la salle (et non seulement un Skeleton quelconque)
          // remplace la phrase d'echec avant que la relecture reponde.
          expect(find.byKey(PageCoranSalle.cleSquelette), findsOneWidget);
          expect(find.byKey(PageCoranSalle.cleIndisponible), findsNothing);
        }
        // Le delai de 20 s est rearme : la page sans cause, apres 20 s.
        await tester.pump(const Duration(seconds: 17));
        expect(find.text("La page $_page n'est pas arrivée"), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      });
    }

    // Revue finale (04/12, point 1) : la page est arrivee, la police se prepare
    // encore (premiere visite sur le web, 466 Ko sans signal d'avancement).
    // Le delai de 20 s ne vaut que pour la page : jamais « La page N n'est pas
    // arrivee » ni « Reessayer » quand c'est la police qui tarde.
    for (final bool eleve in <bool>[false, true]) {
      testWidgets('salle ${eleve ? 'eleve' : 'enseignant'} : police lente, '
          'page arrivee en 2 s, aucune phrase « page non arrivee »', (
        WidgetTester tester,
      ) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..retenue = Completer<void>();
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          salle: true,
          policeEnAttente: true,
          pourEleve: eleve,
        );
        await tester.pump(const Duration(seconds: 2));
        miseEnPage.retenue!.complete();
        miseEnPage.retenue = null;
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(seconds: 30));
        expect(_contient("n'est pas arrivée"), findsNothing);
        expect(find.text(_reessayer), findsNothing);
        expect(find.byType(Skeleton), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }

    // Revue adverse finale (04/12, point 1) : une page deja en echec ne se
    // cache pas derriere l'attente de la police (jusqu'a 90 s).
    for (final bool eleve in <bool>[false, true]) {
      testWidgets('salle ${eleve ? 'eleve' : 'enseignant'} : page refusee '
          'pendant que la police se prepare, la cause se dit tout de suite', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          salle: true,
          policeEnAttente: true,
          pourEleve: eleve,
        );
        expect(_contient("L'académie a reçu"), findsOneWidget);
        expect(find.text(_reessayer), findsOneWidget);
        expect(find.byKey(PageCoranSalle.cleSquelette), findsNothing);
      });
    }

    // Revue du pilote (04/12, point 6) : le rendu focus ne dit plus « page
    // vide » pendant que la page arrive.
    testWidgets('focus : la page qui arrive attend, puis 20 s, puis '
        '« Reessayer »', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..retenue = Completer<void>();
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        vue: const VueFocusClasse(pageFeuilletee: _page),
      );
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.text(t.eleve.coran.absent), findsNothing);

      await tester.pump(const Duration(seconds: 21));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      expect(find.text(_reessayer), findsOneWidget);

      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      await stabiliser(tester);
      expect(find.text("La page $_page n'est pas arrivée"), findsNothing);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    testWidgets('hors ligne : pas de bouton, et la page se rouvre d elle-meme '
        'au retour du reseau', (WidgetTester tester) async {
      final _Reseau reseau = _Reseau()..horsLigne = true;
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        panne: _coupure,
      );
      await _monter(tester, miseEnPage: miseEnPage, reseau: reseau);
      expect(
        find.text("La page $_page n'est pas encore gardée sur cet appareil"),
        findsOneWidget,
      );
      expect(find.text(_reessayer), findsNothing);

      miseEnPage.panne = null;
      reseau.poser(horsLigne: false);
      await stabiliser(tester);
      expect(find.byType(PageMadina15), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    // Revue du pilote (04/12) : une relecture par retour du reseau, a chaque
    // retour, et jamais de boucle.
    testWidgets('deux coupures, deux retours : deux relectures, pas plus', (
      WidgetTester tester,
    ) async {
      final _Reseau reseau = _Reseau()..horsLigne = true;
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        // Une Error : Riverpod ne la relance pas seul, on ne compte que les
        // relectures de l'ecran.
        panne: StateError('coupure'),
      );
      await _monter(tester, miseEnPage: miseEnPage, reseau: reseau);
      // Une relecture relit toutes les sources de la page (RECHARGE-1) : on
      // compare les retours entre eux, pas a un nombre fixe d'appels.
      final List<int> parRetour = <int>[];
      for (int cycle = 1; cycle <= 2; cycle++) {
        final int avant = miseEnPage.lectures;
        reseau.poser(horsLigne: false);
        await stabiliser(tester);
        await tester.pump(const Duration(seconds: 30));
        parRetour.add(miseEnPage.lectures - avant);
        reseau.poser(horsLigne: true);
        await stabiliser(tester);
      }
      expect(parRetour.first, greaterThan(0), reason: 'premier retour');
      expect(parRetour.last, parRetour.first, reason: 'second retour');
      final int fin = miseEnPage.lectures;
      await tester.pump(const Duration(seconds: 30));
      expect(miseEnPage.lectures, fin, reason: 'aucune boucle');
      expect(tester.takeException(), isNull);
    });
  });

  group('La salle', () {
    testWidgets('police : sa phrase seulement quand c est la police qui '
        'manque ; une page refusee dit sa cause', (WidgetTester tester) async {
      // La police manque, la page est la : la phrase de l'ecriture.
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(),
        salle: true,
        police: false,
      );
      expect(find.text(t.salle.coran.indisponible), findsOneWidget);

      // La police est la, la page est refusee : la cause de la page, jamais
      // la phrase de l'ecriture (le defaut de `page_coran_salle.dart`).
      await tester.pumpWidget(const SizedBox());
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _refus),
        salle: true,
      );
      expect(find.text(t.salle.coran.indisponible), findsNothing);
      expect(
        find.text("La page $_page ne s'ouvre pas pour l'instant"),
        findsOneWidget,
      );
      expect(_contient('Le cours continue'), findsOneWidget);
      expect(find.text(_reessayer), findsOneWidget);
      // Celui qui presente la page garde « prevenez la direction ».
      expect(_contient('prévenez la direction'), findsOneWidget);
      expect(_contient('enseignant'), findsNothing);
    });

    // Revue du pilote (04/12, point 5) : sur `main`, ce cas disait la phrase
    // de l'ecriture ; avant ce correctif, « La page N n'est pas arrivee »,
    // alors que le texte etait arrive.
    testWidgets('texte arrive, composition de Medine refusee : la phrase le '
        'dit, avec sa cause', (WidgetTester tester) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panneComposition: _refus),
        salle: true,
      );
      expect(find.byKey(PageCoranSalle.cleIndisponible), findsOneWidget);
      expect(
        find.text('La page $_page est arrivée sans sa composition de Médine'),
        findsOneWidget,
      );
      expect(
        _contient("l'académie n'a pas pu donner la composition"),
        findsOneWidget,
      );
      expect(_contient("n'est pas arrivée"), findsNothing);
      expect(find.text(t.salle.coran.indisponible), findsNothing);
      expect(find.text(_reessayer), findsOneWidget);
    });

    testWidgets('texte arrive, composition coupee par le reseau', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panneComposition: _coupure),
        salle: true,
      );
      expect(
        _contient("la composition n'a pas pu être téléchargée"),
        findsOneWidget,
      );
    });

    // Revue du pilote (04/12, point mineur) : ni « pas arrivee », ni un
    // « Reessayer » qui ne ferait rien.
    testWidgets('texte non installe : la phrase le dit, sans Reessayer', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        // Sans composition de Medine (avec elle, la page se lit dans ses
        // lignes) et sans texte.
        miseEnPage: const LayoutLignesIndisponible(),
        salle: true,
        corpus: _CorpusSansTexte(),
      );
      expect(
        find.text("Le texte de la page $_page n'est pas installé"),
        findsOneWidget,
      );
      expect(_contient("n'est pas arrivée"), findsNothing);
      expect(find.text(_reessayer), findsNothing);
    });

    testWidgets('numero hors de l edition : la phrase le dit, sans '
        'Reessayer', (WidgetTester tester) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(),
        salle: true,
        numeroSalle: ValueNotifier<int>(605),
      );
      expect(
        find.text("La page 605 n'existe pas dans cette édition"),
        findsOneWidget,
      );
      expect(_contient("n'est pas arrivée"), findsNothing);
      expect(find.text(_reessayer), findsNothing);
    });

    // Revue du pilote (04/12, point 2) : l'ancienne page restait sans signe
    // et sans delai.
    testWidgets('page suivante qui ne vient pas : l ancienne reste avec la '
        'barre, puis 20 s, puis la page n est pas arrivee', (
      WidgetTester tester,
    ) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable();
      final ValueNotifier<int> numero = ValueNotifier<int>(_page);
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        salle: true,
        numeroSalle: numero,
      );
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(find.byKey(PageCoranSalle.clePreparation), findsNothing);

      // Une page qui n'est pas une voisine (pas lue en avance), retenue.
      miseEnPage.retenue = Completer<void>();
      numero.value = _page + 4;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(find.byKey(PageCoranSalle.clePreparation), findsOneWidget);
      expect(_contient("n'est pas arrivée"), findsNothing);

      await tester.pump(const Duration(seconds: 20));
      // Le fondu court de l'echec (BasculeEtat) acheve de remplacer la page.
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PageMadina15), findsNothing);
      expect(
        find.text("La page ${_page + 4} n'est pas arrivée"),
        findsOneWidget,
      );
      expect(find.text(_reessayer), findsOneWidget);

      // La page arrive : elle se compose.
      miseEnPage.retenue!.complete();
      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(find.byKey(PageCoranSalle.clePreparation), findsNothing);
    });
  });

  // Revue finale (04/12, point 2) : l'eleve ne previent pas « la direction »,
  // il le dit a son enseignant ; l'enseignant, lui, garde la direction. Le
  // choix vient d'un parametre de la salle (`pourEleve`), jamais d'un role lu
  // par le widget.
  group('La salle, cote eleve', () {
    const String directionVous = 'prévenez la direction';

    testWidgets('refus du serveur : dites-le a votre enseignant', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _refus),
        salle: true,
        pourEleve: true,
      );
      expect(_contient("L'académie a reçu la demande"), findsOneWidget);
      expect(_contient('dites-le à votre enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
      expect(_contient('Le cours continue'), findsOneWidget);
    });

    testWidgets(
      'refus du serveur, Interface guidee : dis-le a ton enseignant',
      (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          salle: true,
          pourEleve: true,
          tutoie: true,
        );
        expect(_contient("Ce n'est pas ton réseau"), findsOneWidget);
        expect(_contient('dis-le à ton enseignant'), findsOneWidget);
        expect(_contient('direction'), findsNothing);
        expect(_contient('votre'), findsNothing);
      },
    );

    testWidgets('integrite : l enseignant, vous puis tu', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _integrite),
        salle: true,
        pourEleve: true,
      );
      expect(_contient('dites-le à votre enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _integrite),
        salle: true,
        pourEleve: true,
        tutoie: true,
      );
      expect(_contient('dis-le à ton enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
    });

    for (final (String nom, Object Function() panne, String vous, String tu)
        in <(String, Object Function(), String, String)>[
          (
            'serveur',
            () => _refus,
            "l'académie n'a pas pu donner la composition",
            "Ce n'est pas ton réseau",
          ),
          (
            'integrite',
            () => _integrite,
            "elle n'a pas été utilisée",
            "elle n'a pas été utilisée",
          ),
          (
            'inconnue',
            () => StateError('autre'),
            'ne s\'affiche pas',
            'ne s\'affiche pas',
          ),
        ]) {
      testWidgets('composition $nom : renvoyee vers l enseignant', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panneComposition: panne()),
          salle: true,
          pourEleve: true,
        );
        expect(_contient(vous), findsOneWidget);
        expect(_contient('dites-le à votre enseignant'), findsOneWidget);
        expect(_contient('direction'), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panneComposition: panne()),
          salle: true,
          pourEleve: true,
          tutoie: true,
        );
        expect(_contient(tu), findsOneWidget);
        expect(_contient('dis-le à ton enseignant'), findsOneWidget);
        expect(_contient('direction'), findsNothing);
      });
      testWidgets('composition $nom : l enseignant garde la direction', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panneComposition: panne()),
          salle: true,
        );
        expect(_contient(directionVous), findsOneWidget);
        expect(_contient('enseignant'), findsNothing);
      });
    }

    testWidgets('texte non installe : dites-le a votre enseignant, sans '
        'Reessayer', (WidgetTester tester) async {
      await _monter(
        tester,
        miseEnPage: const LayoutLignesIndisponible(),
        salle: true,
        corpus: _CorpusSansTexte(),
        pourEleve: true,
      );
      expect(
        find.text("Le texte de la page $_page n'est pas installé"),
        findsOneWidget,
      );
      expect(_contient('Dites-le à votre enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
      expect(find.text(_reessayer), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _monter(
        tester,
        miseEnPage: const LayoutLignesIndisponible(),
        salle: true,
        corpus: _CorpusSansTexte(),
        pourEleve: true,
        tutoie: true,
      );
      expect(_contient('Dis-le à ton enseignant'), findsOneWidget);
    });

    // Les trois langues, par les phrases elles-memes (la langue se charge hors
    // du `FakeAsync` des tests de widget).
    for (final (
          AppLocale langue,
          String eleve,
          String enseignant,
          String interdit,
        )
        in <(AppLocale, String, String, String)>[
          (
            AppLocale.fr,
            'dites-le à votre enseignant',
            'prévenez la direction',
            'direction',
          ),
          (
            AppLocale.en,
            'tell your teacher',
            'tell the management',
            'management',
          ),
          (AppLocale.ar, 'فأخبر معلّمك', 'فأخبر الإدارة', 'الإدارة'),
        ]) {
      test('${langue.languageCode} : l eleve vers son enseignant, '
          'l enseignant vers la direction', () async {
        await LocaleSettings.setLocale(langue);
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        for (final CauseEchecPage cause in <CauseEchecPage>[
          CauseEchecPage.serveur,
          CauseEchecPage.integrite,
        ]) {
          final String pourEleve = phraseCausePage(
            cause,
            RegistrePageNonArrivee.salleEleve,
          );
          final String pourEleveTu = phraseCausePage(
            cause,
            RegistrePageNonArrivee.salleEleveTutoiement,
          );
          final String pourEnseignant = phraseCausePage(
            cause,
            RegistrePageNonArrivee.salle,
          );
          if (langue == AppLocale.fr) {
            expect(pourEleve, contains(eleve));
            expect(pourEleveTu, contains('dis-le à ton enseignant'));
          } else {
            expect(pourEleve, contains(eleve));
            expect(pourEleveTu, contains(eleve));
          }
          expect(pourEleve, isNot(contains(interdit)));
          expect(pourEleveTu, isNot(contains(interdit)));
          expect(pourEnseignant, contains(enseignant));
        }
      });
    }
  });

  // Revue de rework (04/12, points 1 et 2) : la police en echec et le lecteur
  // de l'adulte suivent le meme registre que le reste.
  group('Police en echec et lecteur, par registre', () {
    Future<void> police(
      WidgetTester tester, {
      required bool pourEleve,
      bool tutoie = false,
    }) => _monter(
      tester,
      miseEnPage: _MiseEnPagePilotable(),
      salle: true,
      police: false,
      pourEleve: pourEleve,
      tutoie: tutoie,
    );

    // Revue du 04/12 (3e verification, point 2) : le lecteur de l'eleve lit son
    // registre dans l'enrobage, et « Reessayer » relance les polices.
    Future<void> lecteurPolice(
      WidgetTester tester, {
      required bool pourEleve,
      required bool vouvoiement,
    }) => _monter(
      tester,
      miseEnPage: _MiseEnPagePilotable(),
      police: false,
      vue: TextesLecteurCoran(
        vouvoiement: vouvoiement,
        pourEleve: pourEleve,
        absentDetail: 'absent',
        child: const VuePageMushaf(),
      ),
    );

    testWidgets('lecteur, police : enseignant, prevenez la direction', (
      WidgetTester tester,
    ) async {
      await lecteurPolice(tester, pourEleve: false, vouvoiement: true);
      expect(_contient('prévenez la direction'), findsOneWidget);
      expect(_contient('enseignant'), findsNothing);
    });

    testWidgets('lecteur, police : eleve au vouvoiement', (
      WidgetTester tester,
    ) async {
      await lecteurPolice(tester, pourEleve: true, vouvoiement: true);
      expect(_contient('dites-le à votre enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
    });

    testWidgets('lecteur, police : eleve au tutoiement', (
      WidgetTester tester,
    ) async {
      await lecteurPolice(tester, pourEleve: true, vouvoiement: false);
      expect(_contient('Réessaie'), findsOneWidget);
      expect(_contient('dis-le à ton enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
      expect(_contient('Réessayez'), findsNothing);
    });

    testWidgets('lecteur, police : Reessayer relance les polices', (
      WidgetTester tester,
    ) async {
      await lecteurPolice(tester, pourEleve: true, vouvoiement: true);
      final int avant = PolicesLivres.nombreDeRelances;
      await tester.tap(find.text(_reessayer));
      await tester.pump();
      expect(PolicesLivres.nombreDeRelances, avant + 1);
    });

    testWidgets('police, enseignant : prevenez la direction', (
      WidgetTester tester,
    ) async {
      await police(tester, pourEleve: false);
      expect(_contient('prévenez la direction'), findsOneWidget);
      expect(_contient('enseignant'), findsNothing);
    });

    testWidgets('police, eleve : dites-le a votre enseignant', (
      WidgetTester tester,
    ) async {
      await police(tester, pourEleve: true);
      expect(_contient('dites-le à votre enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
    });

    testWidgets('police, eleve en Interface guidee : dis-le a ton enseignant', (
      WidgetTester tester,
    ) async {
      await police(tester, pourEleve: true, tutoie: true);
      expect(_contient('Réessaie'), findsOneWidget);
      expect(_contient('dis-le à ton enseignant'), findsOneWidget);
      expect(_contient('direction'), findsNothing);
      expect(_contient('Réessayez'), findsNothing);
    });

    for (final (String nom, bool pourEleve, String attendu, String interdit)
        in <(String, bool, String, String)>[
          // Revue adverse finale (04/12, point 8) : tout lecteur qui vouvoie
          // est celui d'un eleve ; le registre « adulte hors eleve », jamais
          // affiche, est retire avec ses phrases.
          ('eleve adulte', true, 'dites-le à votre enseignant', 'direction'),
        ]) {
      testWidgets('lecteur, $nom : refus du serveur', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          vue: TextesLecteurCoran(
            vouvoiement: true,
            pourEleve: pourEleve,
            absentDetail: 'absent',
            child: const VuePageMushaf(),
          ),
        );
        expect(_contient("Ce n'est pas votre réseau"), findsOneWidget);
        expect(_contient(attendu), findsOneWidget);
        expect(_contient(interdit), findsNothing);
      });
    }
  });

  // Revue finale (04/12, point 4) : hors ligne d'abord, comme la page « pas
  // arrivee » et le panneau.
  group('Composition manquante hors ligne', () {
    testWidgets('« Vous etes hors ligne », sans bouton, et la page se relit '
        'seule au retour du reseau', (WidgetTester tester) async {
      final _Reseau reseau = _Reseau()..horsLigne = true;
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        panneComposition: _coupure,
      );
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        salle: true,
        reseau: reseau,
      );
      expect(find.text('Vous êtes hors ligne'), findsOneWidget);
      expect(
        _contient("La page $_page s'affichera d'elle-même"),
        findsOneWidget,
      );
      expect(_contient('lent ou coupé'), findsNothing);
      expect(find.text(_reessayer), findsNothing);

      miseEnPage.panneComposition = null;
      reseau.poser(horsLigne: false);
      await stabiliser(tester);
      expect(find.byType(PageMadina15), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    testWidgets('l eleve en Interface guidee : « Tu es hors ligne »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panneComposition: _coupure),
        salle: true,
        reseau: _Reseau()..horsLigne = true,
        pourEleve: true,
        tutoie: true,
      );
      expect(find.text('Tu es hors ligne'), findsOneWidget);
      expect(find.text(_reessayer), findsNothing);
    });
  });

  // Revue finale (04/12, point 3) : « n'est pas arrivee » seulement apres
  // 20 s sans AUCUN octet recu, comme le transport ; « Reessayer » envoie une
  // nouvelle requete.
  group('Le delai de l ecran suit la progression du telechargement', () {
    final Uint8List contenu = Uint8List.fromList(utf8.encode('abcdef'));

    /// Revue adverse finale (04/12, point 2) : le delai suit les fichiers de
    /// la page attendue. La ressource lente porte la cle de la tranche de mise
    /// en page de la page [page] (meme identite, meme empreinte que le
    /// catalogue) ; le contenu ne la verifie pas, mais le flux ne finit
    /// jamais. Avec [autre], une ressource sans lien avec la page.
    Future<RessourceLivre> lente(
      WidgetTester tester, {
      int page = _page,
      bool autre = false,
    }) async {
      final RessourceLivre tranche =
          livreMadina15.tranches[livreMadina15.indiceDe(page)!];
      final String empreinte = autre
          ? await tester.runAsync(() => empreinteSha256(contenu)) ?? ''
          : tranche.empreinte;
      return RessourceLivre(
        id: autre ? 'lent-ecran' : tranche.id,
        nature: NatureRessource.donnees,
        source: SourceAdresse(
          () async => Uri.parse('https://livres.invalid/lent-ecran'),
        ),
        empreinte: empreinte,
        taille: contenu.length,
      );
    }

    /// Trois morceaux a 15 s d'ecart, puis le silence (le flux ne se ferme pas).
    http.Client clientLent() => _ClientLent(() {
      // Le flux ne se ferme jamais : le silence est voulu.
      // ignore: close_sinks
      final StreamController<List<int>> flux = StreamController<List<int>>();
      unawaited(() async {
        for (int i = 0; i < 3; i++) {
          await Future<void>.delayed(const Duration(seconds: 15));
          if (flux.isClosed) return;
          flux.add(contenu.sublist(i * 2, i * 2 + 2));
        }
      }());
      return http.StreamedResponse(flux.stream, 200);
    });

    testWidgets('lecteur : un telechargement lent qui avance n est jamais dit '
        '« pas arrive » ; 20 s de silence, si', (WidgetTester tester) async {
      final ChargeurLivres c = ChargeurLivres(depot: DepotLivresMemoire());
      final RessourceLivre r = await lente(tester);
      fixerVueCapture(tester, const Size(412, 915), 1);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: AttentePageCoran(
              page: _page,
              attente: const SizedBox(key: ValueKey<String>('attente')),
              onReessayer: () {},
            ),
          ),
          surcharges: <Override>[chargeurLivresProvider.overrideWithValue(c)],
        ),
      );
      await http.runWithClient(() async {
        unawaited(c.obtenir(r).then<void>((_) {}, onError: (_) {}));
        // Un morceau toutes les 15 s : 45 s en tout, jamais 20 s muettes.
        for (int i = 0; i < 3; i++) {
          await tester.pump(const Duration(seconds: 15));
          expect(
            find.text("La page $_page n'est pas arrivée"),
            findsNothing,
            reason: 'morceau ${i + 1} recu',
          );
          expect(find.byKey(const ValueKey<String>('attente')), findsOneWidget);
        }
        // Puis le silence : 19 s, rien ; 21 s, la page n'est pas arrivee.
        await tester.pump(const Duration(seconds: 19));
        expect(find.text("La page $_page n'est pas arrivée"), findsNothing);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
        await tester.pump(const Duration(seconds: 30));
      }, clientLent);
    });

    testWidgets('salle : l ancienne page reste tant que la nouvelle avance', (
      WidgetTester tester,
    ) async {
      final ChargeurLivres c = ChargeurLivres(depot: DepotLivresMemoire());
      final RessourceLivre r = await lente(tester, page: _page + 4);
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable();
      final ValueNotifier<int> numero = ValueNotifier<int>(_page);
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        salle: true,
        numeroSalle: numero,
        chargeur: c,
      );
      expect(find.byType(PageMadina15), findsOneWidget);
      miseEnPage.retenue = Completer<void>();
      numero.value = _page + 4;
      await tester.pump();
      await http.runWithClient(() async {
        unawaited(c.obtenir(r).then<void>((_) {}, onError: (_) {}));
        for (int i = 0; i < 3; i++) {
          await tester.pump(const Duration(seconds: 15));
          expect(_contient("n'est pas arrivée"), findsNothing);
          expect(find.byType(PageMadina15), findsOneWidget);
          expect(find.byKey(PageCoranSalle.clePreparation), findsOneWidget);
        }
        await tester.pump(const Duration(seconds: 19));
        expect(_contient("n'est pas arrivée"), findsNothing);
        await tester.pump(const Duration(seconds: 2));
        expect(
          find.text("La page ${_page + 4} n'est pas arrivée"),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 30));
      }, clientLent);
    });

    // Revue adverse finale (04/12, point 2) : un autre telechargement qui
    // avance (le livre en tache de fond, une police, une voisine) ne repousse
    // pas la phrase de la page bloquee.
    for (final bool salle in <bool>[false, true]) {
      testWidgets('${salle ? 'salle' : 'lecteur'} : page bloquee pendant '
          'qu un autre telechargement avance, la phrase sort a 20 s', (
        WidgetTester tester,
      ) async {
        final ChargeurLivres c = ChargeurLivres(depot: DepotLivresMemoire());
        final RessourceLivre autre = await lente(tester, autre: true);
        final RessourceLivre voisine = await lente(tester, page: _page + 40);
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..retenue = Completer<void>();
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          salle: salle,
          chargeur: c,
        );
        await http.runWithClient(() async {
          unawaited(c.obtenir(autre).then<void>((_) {}, onError: (_) {}));
          unawaited(c.obtenir(voisine).then<void>((_) {}, onError: (_) {}));
          // Des morceaux a 15 s pour les autres fichiers ; rien pour la page.
          await tester.pump(const Duration(seconds: 15));
          expect(_contient("n'est pas arrivée"), findsNothing);
          await tester.pump(const Duration(seconds: 6));
          expect(
            find.text("La page $_page n'est pas arrivée"),
            findsWidgets,
            reason: '20 s sans un octet pour CETTE page',
          );
          await tester.pump(const Duration(seconds: 60));
        }, clientLent);
      });
    }

    testWidgets('« Reessayer » abandonne la requete bloquee : une nouvelle '
        'requete part, sans attendre la premiere', (WidgetTester tester) async {
      int envois = 0;
      final ChargeurLivres c = ChargeurLivres(depot: DepotLivresMemoire());
      final RessourceLivre r = _aAdresse();
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: Consumer(
              builder: (BuildContext _, WidgetRef ref, Widget? _) => TextButton(
                onPressed: () => relireSourcesDeLaPage(ref, _page),
                child: const Text('relire'),
              ),
            ),
          ),
          surcharges: <Override>[chargeurLivresProvider.overrideWithValue(c)],
        ),
      );
      await http.runWithClient(
        () async {
          unawaited(c.obtenir(r).then<void>((_) {}, onError: (_) {}));
          await tester.pump(const Duration(seconds: 5));
          // Sans « Reessayer », la demande se raccroche a la requete en vol.
          unawaited(c.obtenir(r).then<void>((_) {}, onError: (_) {}));
          await tester.pump();
          expect(envois, 1);
          await tester.tap(find.text('relire'));
          await tester.pump();
          unawaited(c.obtenir(r).then<void>((_) {}, onError: (_) {}));
          await tester.pump();
          expect(envois, 2, reason: 'une nouvelle requete part');
          // L'ancienne finit seule (20 s) sans retirer la place de la
          // nouvelle : la requete du meme instant la partage.
          unawaited(c.obtenir(r).then<void>((_) {}, onError: (_) {}));
          await tester.pump();
          expect(envois, 2);
          await tester.pump(const Duration(seconds: 30));
        },
        () => MockClient((http.Request _) {
          envois++;
          return Completer<http.Response>().future;
        }),
      );
    });
  });

  // Revue finale (04/12, point 6) : la lecture agrandie ne reste pas sur un
  // squelette sans fin.
  group('Lecture agrandie', () {
    testWidgets('la page qui arrive attend, puis 20 s, puis « Reessayer »', (
      WidgetTester tester,
    ) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..retenue = Completer<void>();
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        vue: const VueVersetAgrandi(pageFeuilletee: _page),
      );
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.text("La page $_page n'est pas arrivée"), findsNothing);

      await tester.pump(const Duration(seconds: 21));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      expect(find.text(_reessayer), findsOneWidget);

      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      await stabiliser(tester);
      expect(find.text("La page $_page n'est pas arrivée"), findsNothing);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });
  });

  // Revue adverse finale (04/12) : reprise automatique bornee, voisines,
  // pied de page, double page, seuil de l'attente.
  group('Revue finale 04/12 : reprise et relance', () {
    for (final bool salle in <bool>[false, true]) {
      final String ecran = salle ? 'salle' : 'lecteur';
      testWidgets('$ecran : une coupure de 2 s se repare sans appui', (
        WidgetTester tester,
      ) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..pannesSur.add(_page);
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          salle: salle,
          delaisReprise: AppDelais.reprisePage,
        );
        // Pendant la reprise : l'attente, jamais un echec qui va disparaitre.
        expect(find.byType(Skeleton), findsWidgets);
        expect(_contient("L'académie a reçu"), findsNothing);
        expect(find.text(_reessayer), findsNothing);
        await tester.pump(const Duration(seconds: 2));
        expect(_contient("L'académie a reçu"), findsNothing);
        expect(find.text(_reessayer), findsNothing);
        // La coupure finit a 2 s : le deuxieme essai (a 4 s) reussit.
        miseEnPage.pannesSur.clear();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(PageMadina15), findsWidgets);
        expect(find.text(_reessayer), findsNothing);
        expect(miseEnPage.lecturesPar[_page], greaterThanOrEqualTo(3));
      });

      testWidgets('$ecran : temoin, sans reprise la meme coupure reste', (
        WidgetTester tester,
      ) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..pannesSur.add(_page);
        await _monter(tester, miseEnPage: miseEnPage, salle: salle);
        miseEnPage.pannesSur.clear();
        await tester.pump(const Duration(seconds: 6));
        expect(find.byType(PageMadina15), findsNothing);
        expect(find.text(_reessayer), findsWidgets);
      });

      testWidgets('$ecran : la reprise s arrete apres trois essais', (
        WidgetTester tester,
      ) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..pannesSur.add(_page);
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          salle: salle,
          delaisReprise: AppDelais.reprisePage,
        );
        await tester.pump(const Duration(seconds: 13));
        await tester.pump(const Duration(seconds: 1));
        expect(
          miseEnPage.lecturesPar[_page],
          4,
          reason: '1 lecture + 3 essais',
        );
        expect(find.text(_reessayer), findsWidgets);
        await tester.pump(const Duration(seconds: 30));
        expect(miseEnPage.lecturesPar[_page], 4, reason: 'jamais en boucle');
      });

      testWidgets('$ecran : Reessayer apres un refus du TEXTE montre '
          'l attente, pas l ancienne cause', (WidgetTester tester) async {
        final _CorpusCapricieux corpus = _CorpusCapricieux();
        // Sans lignes promises (composition non fidele), le texte vient du
        // corpus seul : son refus est celui de la page.
        await _monter(
          tester,
          miseEnPage: const LayoutLignesIndisponible(),
          salle: salle,
          corpus: corpus,
        );
        expect(_dansPage(_contient("L'académie a reçu")), findsOneWidget);
        corpus.retenue = Completer<void>();
        await tester.tap(find.text(_reessayer).first);
        await _apresRelance(tester);
        expect(_dansPage(_contient("L'académie a reçu")), findsNothing);
        expect(_dansPage(find.byType(Skeleton)), findsWidgets);
      });
    }

    // Revue adverse finale (04/12, point 4) : le statut du refus suit
    // l'echec ; un 4xx (hors 408 et 429) n'est pas repris, il se dit tout de
    // suite avec la phrase du refus ; 5xx, 408 et 429 sont repris.
    test('EchecLivre garde le statut HTTP du refus', () {
      expect((_refus as EchecLivre).statut, 403);
      expect((_coupure as EchecLivre).statut, isNull);
    });

    for (final (int statut, bool repris) in <(int, bool)>[
      (403, false),
      (404, false),
      (408, true),
      (429, true),
      (503, true),
    ]) {
      testWidgets('lecteur : un refus $statut '
          '${repris ? 'est repris trois fois' : 'se dit tout de suite'}', (
        WidgetTester tester,
      ) async {
        final Object refus = (await tester.runAsync(
          () => _erreurDuChargeur(
            (http.Request _) async => http.Response('refus', statut),
          ),
        ))!;
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
          panne: refus,
        );
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          delaisReprise: AppDelais.reprisePage,
        );
        if (!repris) {
          expect(_contient("L'académie a reçu"), findsOneWidget);
          expect(find.text(_reessayer), findsOneWidget);
          expect(_contient('réseau est peut-être'), findsNothing);
        }
        await tester.pump(const Duration(seconds: 13));
        await tester.pump(const Duration(seconds: 1));
        expect(miseEnPage.lecturesPar[_page], repris ? 4 : 1);
        expect(_contient("L'académie a reçu"), findsOneWidget);
        await tester.pump(const Duration(seconds: 30));
      });
    }

    // Revue adverse finale (04/12, point 5) : la police en echec alors que
    // l'appareil est hors ligne : « hors ligne » d'abord, jamais « prevenez
    // la direction ».
    for (final bool salle in <bool>[false, true]) {
      for (final bool eleve in <bool>[false, true]) {
        testWidgets('${salle ? 'salle' : 'lecteur'} '
            '${eleve ? 'eleve' : 'enseignant'} : police en echec hors ligne, '
            'hors ligne d abord', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(),
            salle: salle,
            police: false,
            pourEleve: eleve,
            reseau: _Reseau()..horsLigne = true,
          );
          expect(_contient('quand le réseau reviendra'), findsOneWidget);
          expect(_contient('direction'), findsNothing);
          expect(_contient(t.salle.coran.indisponible), findsNothing);
        });
      }
    }

    testWidgets('salle : une voisine en echec est relue au tour de page, '
        'sans appui', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..pannesSur.add(_page + 1);
      final ValueNotifier<int> numero = ValueNotifier<int>(_page);
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        salle: true,
        numeroSalle: numero,
      );
      expect(miseEnPage.lecturesPar[_page + 1], 1, reason: 'preparee, refusee');
      miseEnPage.pannesSur.clear();
      numero.value = _page + 1;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(miseEnPage.lecturesPar[_page + 1], 2);
      expect(_contient("L'académie a reçu"), findsNothing);
      expect(find.byType(PageMadina15), findsOneWidget);
    });

    testWidgets('salle : au retour au premier plan, une voisine en echec '
        'est relue', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..pannesSur.addAll(<int>{_page - 1, _page + 1});
      await _monter(tester, miseEnPage: miseEnPage, salle: true);
      expect(miseEnPage.lecturesPar[_page + 1], 1);
      miseEnPage.pannesSur.clear();
      // L'application part en arriere-plan (la coupure), puis revient.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(miseEnPage.lecturesPar[_page + 1], 2);
      expect(miseEnPage.lecturesPar[_page - 1], 2);
    });

    // Revue adverse finale (04/12, point 3) : une page en echec en cache ne
    // revient pas avec son ancienne erreur ; « elle s'ouvrira d'elle-meme ».
    for (final String ecran in <String>['salle', 'focus', 'lecteur']) {
      testWidgets('$ecran : hors ligne, page en echec, on tourne, le reseau '
          'revient, on y retourne et elle s ouvre', (
        WidgetTester tester,
      ) async {
        final _Reseau reseau = _Reseau()..horsLigne = true;
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..pannesSur.add(_page);
        final ValueNotifier<int> numero = ValueNotifier<int>(_page);
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          reseau: reseau,
          salle: ecran == 'salle',
          numeroSalle: numero,
          vue: switch (ecran) {
            'focus' => ValueListenableBuilder<int>(
              valueListenable: numero,
              builder: (BuildContext _, int n, Widget? _) =>
                  VueFocusClasse(pageFeuilletee: n),
            ),
            'lecteur' => ValueListenableBuilder<int>(
              valueListenable: numero,
              builder: (BuildContext _, int n, Widget? _) => OuvertureMushaf(
                key: ValueKey<int>(n),
                pageDeDroite: n,
                doublePage: false,
                gouttiere: 0,
              ),
            ),
            _ => null,
          },
        );
        expect(_contient('quand le réseau reviendra'), findsWidgets);
        // On tourne : la page d'avant (une autre tranche du test, lisible).
        numero.value = _page - 2;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // Le reseau revient pendant qu'on est ailleurs.
        miseEnPage.pannesSur.clear();
        reseau.poser(horsLigne: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // On y retourne : la page s'ouvre, sans l'ancienne erreur.
        numero.value = _page;
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(_contient('quand le réseau reviendra'), findsNothing);
        expect(_contient("n'est pas arrivée"), findsNothing);
        expect(find.text(_reessayer), findsNothing);
        expect(miseEnPage.lecturesPar[_page], greaterThanOrEqualTo(2));
        // Le mode focus montre un extrait, pas la page composee.
        if (ecran != 'focus') {
          expect(find.byType(PageMadina15), findsWidgets);
        }
      });
    }

    for (final String ecran in <String>['focus', 'lecteur']) {
      testWidgets('$ecran : en ligne, page en echec en cache, on y revient : '
          'elle est relue a l arrivee', (WidgetTester tester) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
          ..pannesSur.add(_page);
        final ValueNotifier<int> numero = ValueNotifier<int>(_page);
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          vue: ValueListenableBuilder<int>(
            valueListenable: numero,
            builder: (BuildContext _, int n, Widget? _) => ecran == 'focus'
                ? VueFocusClasse(pageFeuilletee: n)
                : OuvertureMushaf(
                    key: ValueKey<int>(n),
                    pageDeDroite: n,
                    doublePage: false,
                    gouttiere: 0,
                  ),
          ),
        );
        expect(find.text(_reessayer), findsOneWidget);
        numero.value = _page - 2;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        miseEnPage.pannesSur.clear();
        numero.value = _page;
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(miseEnPage.lecturesPar[_page], 2);
        expect(find.text(_reessayer), findsNothing);
      });
    }

    testWidgets('moteur : au retour du reseau, une voisine en echec est relue '
        'sans tour de page ni ecran qui la montre', (
      WidgetTester tester,
    ) async {
      final _Reseau reseau = _Reseau()..horsLigne = true;
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..pannesSur.add(_page + 1);
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        reseau: reseau,
        salle: true,
      );
      expect(miseEnPage.lecturesPar[_page + 1], 1, reason: 'preparee, refusee');
      miseEnPage.pannesSur.clear();
      reseau.poser(horsLigne: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(miseEnPage.lecturesPar[_page + 1], 2);
    });

    testWidgets('lecteur a 1280 : Reessayer relance les deux pages de la '
        'double page', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        panne: _refus,
      );
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        taille: const Size(1280, 800),
      );
      expect(find.text(_reessayer), findsNWidgets(2));
      final int avantGauche = miseEnPage.lecturesPar[_page - 1] ?? 0;
      final int avantDroite = miseEnPage.lecturesPar[_page] ?? 0;
      miseEnPage.retenue = Completer<void>();
      await tester.tap(find.text(_reessayer).first);
      await _apresRelance(tester);
      expect(miseEnPage.lecturesPar[_page - 1], greaterThan(avantGauche));
      expect(miseEnPage.lecturesPar[_page], greaterThan(avantDroite));
      expect(find.text(_reessayer), findsNothing);
      expect(_contient("L'académie a reçu"), findsNothing);
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('lecteur : un refus rendu apres un instant ne fait pas '
        'clignoter, l echec reste sous le seuil', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        panne: _refus,
      );
      await _monter(tester, miseEnPage: miseEnPage);
      miseEnPage.retenue = Completer<void>();
      await tester.tap(find.text(_reessayer));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_dansPage(_contient("L'académie a reçu")), findsOneWidget);
      expect(_dansPage(find.byType(Skeleton)), findsNothing);
      // Le refus arrive : la meme phrase, sans avoir montre de vide.
      miseEnPage.retenue!.complete();
      miseEnPage.retenue = null;
      await tester.pump(const Duration(milliseconds: 100));
      expect(_dansPage(_contient("L'académie a reçu")), findsOneWidget);
      expect(_dansPage(find.byType(Skeleton)), findsNothing);
    });

    test('ageEleveProvider : un ecran quitte pendant l echec, l eleve rouvre : '
        'une nouvelle lecture, pas l echec garde', () async {
      int lectures = 0;
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portLectureAgeEleveProvider.overrideWithValue(
            LectureAgeEleveSupabase.avecLecture((String _) async {
              lectures++;
              // Une `Error` n'est pas reprise par Riverpod : l'echec reste.
              if (lectures == 1) throw StateError('lecture refusee');
              return 'minor';
            }),
          ),
        ],
      );
      addTearDown(c.dispose);
      final ProviderSubscription<AsyncValue<AgeEleve>> premiere = c.listen(
        ageEleveProvider('e1'),
        (_, _) {},
      );
      await expectLater(
        c.read(ageEleveProvider('e1').future),
        throwsStateError,
      );
      premiere.close();
      await Future<void>.delayed(Duration.zero);
      // L'eleve rouvre l'ecran : une nouvelle lecture.
      final ProviderSubscription<AsyncValue<AgeEleve>> seconde = c.listen(
        ageEleveProvider('e1'),
        (_, _) {},
      );
      expect(await c.read(ageEleveProvider('e1').future), AgeEleve.mineur);
      seconde.close();
      expect(lectures, 2);
    });
  });

  group('Captures CHARGEMENT-CODE-1', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    final Map<String, Object> pannes = <String, Object>{};
    setUpAll(() {
      pannes
        ..['reseau'] = _coupure
        ..['serveur'] = _refus
        ..['integrite'] = _integrite;
    });

    for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
      final int l = taille.width.toInt();
      for (final String cause in <String>['reseau', 'serveur', 'integrite']) {
        testWidgets('lecteur $cause $l', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(panne: pannes[cause]),
            taille: taille,
          );
          await capturer(tester, 'lecteur-${cause}_$l');
        });
      }
      testWidgets('lecteur sans reponse $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable()..retenue = Completer<void>(),
          taille: taille,
        );
        await tester.pump(const Duration(seconds: 21));
        await capturer(tester, 'lecteur-sans-reponse_$l');
      });
      testWidgets('lecteur hors ligne $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _coupure),
          reseau: _Reseau()..horsLigne = true,
          taille: taille,
        );
        await capturer(tester, 'lecteur-hors-ligne_$l');
      });
      testWidgets('salle serveur $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          salle: true,
          taille: taille,
        );
        await capturer(tester, 'salle-serveur_$l');
      });
      testWidgets('salle police $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(),
          salle: true,
          police: false,
          taille: taille,
        );
        await capturer(tester, 'salle-police_$l');
      });
      // Revue finale (04/12, point 1) : les etats ajoutes depuis les premieres
      // captures.
      testWidgets('salle composition $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panneComposition: _refus),
          salle: true,
          taille: taille,
        );
        await capturer(tester, 'salle-composition-serveur_$l');
      });
      testWidgets('salle composition hors ligne $l', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panneComposition: _coupure),
          salle: true,
          reseau: _Reseau()..horsLigne = true,
          taille: taille,
        );
        await capturer(tester, 'salle-composition-hors-ligne_$l');
      });
      testWidgets('salle page en attente puis perdue $l', (
        WidgetTester tester,
      ) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable();
        final ValueNotifier<int> numero = ValueNotifier<int>(_page);
        await _monter(
          tester,
          miseEnPage: miseEnPage,
          salle: true,
          numeroSalle: numero,
          taille: taille,
        );
        miseEnPage.retenue = Completer<void>();
        numero.value = _page + 4;
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await capturer(tester, 'salle-ancienne-page-et-barre_$l');
        await tester.pump(const Duration(seconds: 20));
        // Le fondu vers la phrase : la capture attend sa fin.
        await _finirFondu(tester);
        await capturer(tester, 'salle-page-non-arrivee_$l');
      });
      testWidgets('salle hors edition $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(),
          salle: true,
          numeroSalle: ValueNotifier<int>(605),
          taille: taille,
        );
        await capturer(tester, 'salle-hors-edition_$l');
      });
      testWidgets('salle texte non installe $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: const LayoutLignesIndisponible(),
          salle: true,
          corpus: _CorpusSansTexte(),
          taille: taille,
        );
        await capturer(tester, 'salle-texte-non-installe_$l');
      });
      testWidgets('focus attente puis perdue $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable()..retenue = Completer<void>(),
          vue: const VueFocusClasse(pageFeuilletee: _page),
          taille: taille,
        );
        await capturer(tester, 'focus-attente_$l');
        await tester.pump(const Duration(seconds: 21));
        // Meme etat, octet pour octet, que `lecture-agrandie-non-arrivee_$l` :
        // seule la lecture agrandie est capturee (le focus est prouve par les
        // tests, et `focus-attente_$l` montre son attente).
      });
      testWidgets('lecture agrandie attente puis perdue $l', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable()..retenue = Completer<void>(),
          vue: const VueVersetAgrandi(pageFeuilletee: _page),
          taille: taille,
        );
        await tester.pump(const Duration(seconds: 21));
        await capturer(tester, 'lecture-agrandie-non-arrivee_$l');
      });
      // Revue finale (04/12, point 2) : l'eleve, vouvoiement puis tutoiement.
      testWidgets('salle eleve serveur $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          salle: true,
          pourEleve: true,
          taille: taille,
        );
        await capturer(tester, 'salle-eleve-serveur_$l');
      });
      testWidgets('salle eleve serveur tutoiement $l', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          salle: true,
          pourEleve: true,
          tutoie: true,
          taille: taille,
        );
        await capturer(tester, 'salle-eleve-serveur-tutoiement_$l');
      });
      // Revue du rework (04/12) : police en echec cote eleve, et lecteur de
      // l'eleve adulte.
      testWidgets('salle eleve police $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(),
          salle: true,
          police: false,
          pourEleve: true,
          taille: taille,
        );
        await capturer(tester, 'salle-eleve-police_$l');
      });
      testWidgets('salle eleve police tutoiement $l', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(),
          salle: true,
          police: false,
          pourEleve: true,
          tutoie: true,
          taille: taille,
        );
        await capturer(tester, 'salle-eleve-police-tutoiement_$l');
      });
      // Revue finale (04/12, point 2) : les captures du lecteur de l'eleve
      // viennent de l'ecran de la vraie route (`MushafPage(pourEleve: true)`).
      testWidgets('lecteur eleve adulte serveur $l', (
        WidgetTester tester,
      ) async {
        await _routeEleve(
          tester,
          pourEleve: true,
          panne: _refus,
          taille: taille,
        );
        await capturer(tester, 'lecteur-eleve-adulte-serveur_$l');
      });
      testWidgets('lecteur eleve mineur serveur $l', (
        WidgetTester tester,
      ) async {
        await _routeEleve(
          tester,
          pourEleve: true,
          mineur: true,
          panne: _refus,
          taille: taille,
        );
        await capturer(tester, 'lecteur-eleve-mineur-serveur_$l');
      });
      // Revue finale (04/12, points 1 et 2) : l'attente qui remplace la phrase
      // d'echec des que « Reessayer » est presse.
      for (final bool salle in <bool>[false, true]) {
        testWidgets('${salle ? 'salle' : 'lecteur'} police relance $l', (
          WidgetTester tester,
        ) async {
          oublierPolicesLivres();
          final _PolicesCapricieuses capricieuses = _PolicesCapricieuses();
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(),
            salle: salle,
            policeParLeMoteur: true,
            taille: taille,
            autres: <Override>[
              policesLivresProvider.overrideWithValue(capricieuses.polices),
            ],
          );
          await tester.pump(const Duration(seconds: 1));
          capricieuses.echoue = false;
          await tester.tap(find.text(_reessayer).first);
          await _apresRelance(tester);
          // Le squelette de la salle est pale sur son fond : la capture serait
          // une surface vide, sans valeur de preuve (l'attente y est prouvee
          // par les tests `cleSquelette`). Seul le lecteur est capture.
          if (!salle) await capturer(tester, 'lecteur-police-relance_$l');
          await tester.pump(const Duration(seconds: 100));
        });
      }
      testWidgets('lecteur page relancee $l', (WidgetTester tester) async {
        final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
          panne: _refus,
        );
        await _monter(tester, miseEnPage: miseEnPage, taille: taille);
        miseEnPage.retenue = Completer<void>();
        await tester.tap(find.text(_reessayer).first);
        await _apresRelance(tester);
        // Meme scenario, octet pour octet, que `relance-attente_1280`.
        if (l != 1280) await capturer(tester, 'lecteur-page-relancee_$l');
      });
      testWidgets('lecteur eleve police $l', (WidgetTester tester) async {
        await _routeEleve(
          tester,
          pourEleve: true,
          police: false,
          taille: taille,
        );
        await capturer(tester, 'lecteur-eleve-police_$l');
      });
      testWidgets('lecteur eleve police tutoiement $l', (
        WidgetTester tester,
      ) async {
        await _routeEleve(
          tester,
          pourEleve: true,
          mineur: true,
          police: false,
          taille: taille,
        );
        await capturer(tester, 'lecteur-eleve-police-tutoiement_$l');
      });
      testWidgets('salle eleve composition $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panneComposition: _refus),
          salle: true,
          pourEleve: true,
          taille: taille,
        );
        await capturer(tester, 'salle-eleve-composition_$l');
      });
      testWidgets('salle eleve texte non installe $l', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          miseEnPage: const LayoutLignesIndisponible(),
          salle: true,
          corpus: _CorpusSansTexte(),
          pourEleve: true,
          taille: taille,
        );
        await capturer(tester, 'salle-eleve-texte-non-installe_$l');
      });
    }

    // Revue finale (04/12, points A, D et F) : l'attente pendant la reprise
    // automatique et apres « Reessayer », a 390, 1280 et 1440 ; la double page
    // relancee a 1280 ; la relance dans la salle ; le sombre.
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final int l = taille.width.toInt();
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String s = theme == ThemeMode.dark ? '_sombre' : '';
        testWidgets('reprise automatique, attente $l$s', (
          WidgetTester tester,
        ) async {
          final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
            ..pannesSur.addAll(<int>{_page - 1, _page});
          await _monter(
            tester,
            miseEnPage: miseEnPage,
            taille: taille,
            delaisReprise: AppDelais.reprisePage,
            themeMode: theme,
          );
          await tester.pump(const Duration(seconds: 2));
          // Revue adverse finale (04/12, point 6) : l'attente de la reprise est
          // le meme squelette, octet pour octet, que `relance-attente` ; sa
          // capture est retiree, l'attente est prouvee par les tests.
          expect(find.byType(AttenteApresEchec), findsWidgets);
          miseEnPage.pannesSur.clear();
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(const Duration(milliseconds: 600));
          await capturer(tester, 'reprise-reparee_$l$s');
        });
        testWidgets('lecteur relance, attente $l$s', (
          WidgetTester tester,
        ) async {
          final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
            panne: _refus,
          );
          await _monter(
            tester,
            miseEnPage: miseEnPage,
            taille: taille,
            themeMode: theme,
          );
          // Meme etat, octet pour octet, que `lecteur-serveur_1280` : pas de
          // seconde capture a 1280 en clair (les autres tailles et le sombre
          // different).
          if (l != 1280 || s.isNotEmpty) {
            await capturer(tester, 'relance-avant_$l$s');
          }
          miseEnPage.retenue = Completer<void>();
          await tester.tap(find.text(_reessayer).first);
          await _apresRelance(tester);
          await capturer(tester, 'relance-attente_$l$s');
        });
        testWidgets('salle relance, attente $l$s', (WidgetTester tester) async {
          final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
            panne: _refus,
          );
          await _monter(
            tester,
            miseEnPage: miseEnPage,
            salle: true,
            taille: taille,
            themeMode: theme,
          );
          // Meme etat, octet pour octet, que `salle-serveur_1280`.
          if (l != 1280 || s.isNotEmpty) {
            await capturer(tester, 'salle-relance-avant_$l$s');
          }
          miseEnPage.retenue = Completer<void>();
          await tester.tap(find.text(_reessayer).first);
          await _apresRelance(tester);
          // L'attente de la salle est le squelette d'une page entiere, pale
          // sur sa surface (PAGES-FLUIDES, deja sur `main`) : sa capture est un
          // aplat sans valeur de preuve. Elle est prouvee par les tests
          // `cleSquelette` ; on capture l'avant et l'arrivee.
          expect(find.byKey(PageCoranSalle.cleSquelette), findsOneWidget);
          miseEnPage
            ..panne = null
            ..retenue!.complete();
          miseEnPage.retenue = null;
          for (int i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          await capturer(tester, 'salle-relance-arrivee_$l$s');
        });
      }
    }

    // Revue adverse finale (04/12, point 6) : les memes etats a l'eleve de
    // l'Interface guidee (tutoiement).
    for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
      final int l = taille.width.toInt();
      for (final String etat in _etatsTutoiement) {
        testWidgets('$etat, eleve tutoye $l', (WidgetTester tester) async {
          await _monterEtat(tester, etat, taille, eleveTutoye: true);
          await capturer(tester, '$etat-eleve-tu_$l');
        });
      }
    }

    group('en arabe', () {
      // La langue se charge hors du `FakeAsync` de `testWidgets`.
      setUp(() => LocaleSettings.setLocale(AppLocale.ar));
      tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
        final int l = taille.width.toInt();
        testWidgets('lecteur serveur arabe $l', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(panne: _refus),
            taille: taille,
          );
          await capturer(tester, 'lecteur-serveur_${l}_ar');
        });
        testWidgets('salle hors ligne arabe $l', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(panne: _coupure),
            salle: true,
            reseau: _Reseau()..horsLigne = true,
            taille: taille,
          );
          await capturer(tester, 'salle-hors-ligne_${l}_ar');
        });
        // Revue adverse finale (04/12, point 6) : l'attente de la relance,
        // squelette sans texte, etait identique au francais ; on capture a la
        // place les etats qui ont une phrase.
        for (final String etat in _etatsArabeEnseignant) {
          testWidgets('$etat arabe $l', (WidgetTester tester) async {
            await _monterEtat(tester, etat, taille);
            await capturer(tester, '$etat-ens_${l}_ar');
          });
        }
        for (final String etat in _etatsArabeEleveTutoye) {
          testWidgets('$etat arabe, eleve tutoye $l', (
            WidgetTester tester,
          ) async {
            await _monterEtat(tester, etat, taille, eleveTutoye: true);
            await capturer(tester, '$etat-eleve-tu_${l}_ar');
          });
        }
      }
    });
  });
}

/// Les etats a phrase captures en arabe et au tutoiement (revue adverse
/// finale, 04/12, point 6). Une capture identique, octet pour octet, a une
/// autre n'est pas prise : le lecteur sans enrobage tutoie deja (ses
/// captures `lecteur-sans-reponse` et `lecteur-hors-ligne` valent pour
/// l'eleve tutoye) ; « hors edition » ne depend pas du registre ; en arabe,
/// la salle dit la meme phrase a l'enseignant et a l'eleve tutoye pour la
/// page pas arrivee, hors edition et hors ligne (`salle-hors-ligne_*_ar`).
const List<String> _etatsTutoiement = <String>[
  'salle-non-arrivee-20s',
  'salle-composition',
  'salle-texte-non-installe',
  'salle-hors-ligne',
];
const List<String> _etatsArabeEnseignant = <String>[
  'salle-non-arrivee-20s',
  'salle-composition',
  'salle-hors-edition',
  'salle-texte-non-installe',
];
const List<String> _etatsArabeEleveTutoye = <String>[
  'salle-composition',
  'salle-texte-non-installe',
  'lecteur-non-arrivee-20s',
  'lecteur-hors-ligne',
];

/// Monte [etat] ; [eleveTutoye] pose le registre de l'eleve en Interface
/// guidee (salle : `pourEleve` et `tutoie` ; lecteur : l'enrobage de
/// `MushafPage` au tutoiement).
Future<void> _monterEtat(
  WidgetTester tester,
  String etat,
  Size taille, {
  bool eleveTutoye = false,
}) async {
  final Widget lecteur = eleveTutoye
      ? const TextesLecteurCoran(
          pourEleve: true,
          absentDetail: 'absent',
          child: VuePageMushaf(),
        )
      : const VuePageMushaf();
  switch (etat) {
    case 'salle-non-arrivee-20s':
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable();
      final ValueNotifier<int> numero = ValueNotifier<int>(_page);
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        salle: true,
        numeroSalle: numero,
        pourEleve: eleveTutoye,
        tutoie: eleveTutoye,
        taille: taille,
      );
      miseEnPage.retenue = Completer<void>();
      numero.value = _page + 4;
      await tester.pump();
      await tester.pump(const Duration(seconds: 21));
      await _finirFondu(tester);
    case 'lecteur-non-arrivee-20s':
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable()..retenue = Completer<void>(),
        vue: lecteur,
        taille: taille,
      );
      await tester.pump(const Duration(seconds: 21));
      await _finirFondu(tester);
    case 'salle-composition':
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panneComposition: _refus),
        salle: true,
        pourEleve: eleveTutoye,
        tutoie: eleveTutoye,
        taille: taille,
      );
    case 'salle-hors-edition':
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(),
        salle: true,
        numeroSalle: ValueNotifier<int>(605),
        pourEleve: eleveTutoye,
        tutoie: eleveTutoye,
        taille: taille,
      );
    case 'salle-texte-non-installe':
      await _monter(
        tester,
        miseEnPage: const LayoutLignesIndisponible(),
        salle: true,
        corpus: _CorpusSansTexte(),
        pourEleve: eleveTutoye,
        tutoie: eleveTutoye,
        taille: taille,
      );
    case 'salle-hors-ligne':
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _coupure),
        salle: true,
        reseau: _Reseau()..horsLigne = true,
        pourEleve: eleveTutoye,
        tutoie: eleveTutoye,
        taille: taille,
      );
    case 'lecteur-hors-ligne':
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _coupure),
        reseau: _Reseau()..horsLigne = true,
        vue: lecteur,
        taille: taille,
      );
    default:
      throw ArgumentError(etat);
  }
}

/// Laisse finir le fondu de la salle vers son nouvel etat (captures).
Future<void> _finirFondu(WidgetTester tester) async {
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}
