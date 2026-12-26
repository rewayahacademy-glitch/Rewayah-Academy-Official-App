// Un livre ouvert, ou le Coran : les memes regles, essayees sur les deux vrais
// lecteurs (pilote, 25/12/2026 : « ouvrir n'ecrit rien tant que la personne n'a
// pas tourne ou choisi une page ; et le compte est relu a chaque ouverture du
// livre » ; « reponse tardive : on va a la page si rien n'a ete tourne, sinon la
// languette ; rien ne s'ecrit avant la reponse, ou son echec declare »).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart'
    show VersetCorpus;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/sous_titre_lecture.dart';

import '../../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture;
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart';
import '../../teaching_core/c/goldens/corpus_reference.dart';

const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';

final CorpusReference _corpus = CorpusReference.charger();

/// Un des deux lecteurs.
class _Lecteur {
  const _Lecteur({
    required this.nom,
    required this.ressource,
    required this.ecran,
    required this.place,
    required this.numero,
    required this.montrees,
    required this.rappeler,
  });

  final String nom;
  final String ressource;
  final Widget ecran;

  /// La place a la page [page], lue il y a [age].
  final PlaceLecture Function(int page, Duration age) place;

  /// La page d'une place.
  final int? Function(PlaceLecture? place) numero;

  /// Les pages a l'ecran : une, ou deux cote a cote.
  final Set<int> Function(WidgetTester tester) montrees;

  /// Rappelle la page proposee : dans « Aller a » pour un livre, par le signet
  /// pour le Coran. Ce qu'il faut toucher pour y aller.
  final Future<Finder> Function(WidgetTester tester) rappeler;

  /// La page a l'ecran.
  int montree(WidgetTester tester) => montrees(tester).single;
}

final List<_Lecteur> _lecteurs = <_Lecteur>[
  _Lecteur(
    nom: 'un livre',
    ressource: LivreClasse.priere.ressourceId,
    ecran: LecteurLivrePage(livre: LivreClasse.priere, onRetour: () {}),
    place: (int page, Duration age) {
      final VoletLivre volet = const ReglageLivre()
          .plan(LivreClasse.priere)
          .voletDe(page);
      return PlaceLecture(
        ressource: LivreClasse.priere.ressourceId,
        le: DateTime.now().toUtc().subtract(age),
        endroit: PlaceLivre(
          partie: volet.partie,
          pages: PlaceLivre.pagesDe(LivreClasse.priere, volet),
          page: page,
          lieu: const LieuLivre(1),
        ).garde,
      );
    },
    numero: (PlaceLecture? p) => PlaceLivre.depuis(p?.endroit)?.page,
    montrees: (WidgetTester tester) => <int>{
      for (final PageLivreClasse p in tester.widgetList<PageLivreClasse>(
        find.byType(PageLivreClasse).hitTestable(),
      ))
        p.numero,
    },
    rappeler: (WidgetTester tester) async {
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await _laisser(tester, const Duration(milliseconds: 600));
      return find.byKey(FeuilleAllerALivre.revenirKey);
    },
  ),
  _Lecteur(
    nom: 'le Coran',
    ressource: ressourceCoran,
    ecran: const MushafPage(),
    place: (int page, Duration age) {
      final VersetCorpus premier = _corpus.page(page).versets.first;
      return PlaceLecture(
        ressource: ressourceCoran,
        le: DateTime.now().toUtc().subtract(age),
        sourate: premier.sourate,
        verset: premier.numero,
        page: page,
        zoom: 1,
      );
    },
    numero: (PlaceLecture? p) => p?.page,
    montrees: (WidgetTester tester) => <int>{
      ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
          .read(lectureCoranProvider)
          .page,
    },
    rappeler: (WidgetTester tester) async {
      await tester.tap(find.byKey(MushafPage.signetRepriseKey));
      await _laisser(tester, Duration.zero);
      return _revenir(5);
    },
  ),
];

/// Une session qui change de compte.
class _Session extends SessionFixe {
  _Session(super.profil);

  void passer(String? profil) => state = SessionFixe(profil).build();
}

/// Le serveur : il repond pour qui est connecte au moment de l'appel.
class _Serveur implements PortMaLecture {
  @override
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places = const <PlaceLecture>[],
    String? mode,
    String? bibliotheque,
    String? lecteur,
  }) => _comptes[_session.state.profileId]!.echanger(
    places: places,
    mode: mode,
    bibliotheque: bibliotheque,
    lecteur: lecteur,
  );
}

late _Session _session;
late Map<String, FauxMaLecture> _comptes;
late StockagePreferencesMemoire _appareil;

/// Le compte connecte au depart.
FauxMaLecture get _compte => _comptes['moi']!;

/// Le lecteur est ouvert, ou l'on est revenu a la Bibliotheque.
late ValueNotifier<bool> _ouvert;

/// Un autre onglet est devant : celui du lecteur le garde ouvert, sans le
/// montrer (`StatefulShellRoute.indexedStack`, chez l'eleve).
late ValueNotifier<bool> _derriereUnOnglet;

/// Une reponse depasse les deux secondes que la page attend.
const Duration _tard = Duration(milliseconds: 2600);

/// Bien plus que le temps qu'une page se garde, et parte au compte.
const Duration _longtemps = Duration(seconds: 12);

/// L'application s'ouvre, sans rien d'autre qu'elle ; [avec] : l'enfant qu'un
/// parent a choisi sur son accueil.
Future<void> _lancer(
  WidgetTester tester,
  _Lecteur lecteur, {
  String? avec,
  Size ecran = const Size(390, 844),
}) async {
  fixerVueCapture(tester, ecran, 1);
  _ouvert = ValueNotifier<bool>(false);
  _derriereUnOnglet = ValueNotifier<bool>(false);
  addTearDown(_ouvert.dispose);
  addTearDown(_derriereUnOnglet.dispose);
  await tester.pumpWidget(
    hoteCapture(
      ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[_ouvert, _derriereUnOnglet]),
        builder: (BuildContext _, Widget? _) => Offstage(
          offstage: _derriereUnOnglet.value,
          child: TickerMode(
            enabled: !_derriereUnOnglet.value,
            child: _ouvert.value ? lecteur.ecran : const SizedBox.shrink(),
          ),
        ),
      ),
      surcharges: <Override>[
        sessionProvider.overrideWith(() => _session = _Session('moi')),
        portMaLectureProvider.overrideWithValue(_Serveur()),
        stockageMushafProvider.overrideWithValue(_appareil),
        feuilleEnseignantPermiseProvider.overrideWithValue(false),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        portCorpusCoranProvider.overrideWithValue(FauxCorpusCoran(_corpus)),
        portLayoutMushafProvider.overrideWithValue(
          const LayoutLignesIndisponible(),
        ),
      ],
    ),
  );
  // Elle a lu le carnet, comme en ouvrant la Bibliotheque.
  _conteneur(tester).listen(carnetLectureProvider, (_, _) {});
  if (avec != null) {
    _conteneur(tester).read(selectionEleveProvider.notifier).choisir(avec);
  }
  await _laisser(tester, Duration.zero);
}

ProviderContainer _conteneur(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

/// Laisse passer [temps], et ce qu'il faut pour que l'ecran suive ; une attente
/// qui tourne n'arrete pas l'essai.
Future<void> _laisser(WidgetTester tester, Duration temps) async {
  await tester.pump(temps);
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _ouvrir(
  WidgetTester tester, [
  Duration attendre = const Duration(milliseconds: 600),
]) async {
  _ouvert.value = true;
  await tester.pump();
  await _laisser(tester, attendre);
}

Future<void> _fermer(WidgetTester tester) async {
  _ouvert.value = false;
  await _laisser(tester, Duration.zero);
}

Future<void> _tourner(WidgetTester tester) async {
  await tester.tap(
    find.bySemanticsLabel(t.eleve.coran.pageSuivante).hitTestable().first,
  );
  await _laisser(tester, Duration.zero);
}

/// Le compte ne repond qu'a [_repondre].
void _faireAttendre() => _compte.attente = Completer<void>();

Future<void> _repondre(WidgetTester tester) async {
  final Completer<void> attente = _compte.attente!;
  _compte.attente = null;
  attente.complete();
  await _laisser(tester, Duration.zero);
}

/// Le parent lit de nouveau pour lui-meme.
void choisirPourSoi(WidgetTester tester) =>
    _conteneur(tester).read(selectionEleveProvider.notifier).effacer();

Finder _revenir(int page) =>
    find.text(t.salle.coranEleve.revenirPage(page: page)).hitTestable();

/// Ce que [profil] a sur l'appareil, tel quel.
Future<String> _disque([String profil = 'moi']) async =>
    await _appareil.lire('lecture.carnet.$profil') ?? '';

void main() {
  // L'en-tete se mesure avec les vraies polices : « Avec Aicha » y tient.
  setUpAll(chargerPolicesDuDepot);
  servirLeTexteDuCoran();
  setUp(() {
    _appareil = StockagePreferencesMemoire();
    _comptes = <String, FauxMaLecture>{
      'moi': FauxMaLecture(),
      'un autre': FauxMaLecture(),
    };
  });

  for (final _Lecteur l in _lecteurs) {
    /// La page que le compte de [qui] garde ; [enfant] : celle de l'enfant.
    int? gardee([String qui = 'moi', String? enfant]) => l.numero(
      (enfant == null ? _comptes[qui]!.moi : _comptes[qui]!.enfants[enfant]!)
          .places[l.ressource],
    );

    /// La personne a lu jusqu'a [page] sur un autre appareil.
    void ailleurs(int page, {Duration age = Duration.zero}) => _compte.moi =
        _compte.moi.avec(places: placesDe(<PlaceLecture>[l.place(page, age)]));

    /// Cet appareil en est a [page], et le compte l'a recu.
    Future<void> ici(int page, Duration age) => carnetSurAppareil(
      _appareil,
      LectureDe(places: placesDe(<PlaceLecture>[l.place(page, age)])),
    );

    group('${l.nom} :', () {
      testWidgets('ouvrir, regarder et fermer n ecrit rien ; la page lue ce '
          'matin sur la tablette reste, meme si le compte repond tard', (
        WidgetTester tester,
      ) async {
        await ici(3, const Duration(days: 2));
        ailleurs(5, age: const Duration(hours: 1));
        _faireAttendre();
        await _lancer(tester, l);
        await _ouvrir(tester, _tard);
        await _laisser(tester, _longtemps);
        await _fermer(tester);
        await _repondre(tester);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, isEmpty);
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('le compte est relu a chaque ouverture : l application est '
          'restee ouverte ici, la tablette est allee plus loin', (
        WidgetTester tester,
      ) async {
        ailleurs(3, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        expect(l.montree(tester), 3);
        await _fermer(tester);

        ailleurs(5);
        await _ouvrir(tester);
        expect(l.montree(tester), 5);
        await _laisser(tester, _longtemps);
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, isEmpty);
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('le compte repond tard, rien n est tourne : on y va, et la '
          'page qu on voyait reste a un geste', (WidgetTester tester) async {
        ailleurs(5, age: const Duration(hours: 1));
        _faireAttendre();
        await _lancer(tester, l);
        await _ouvrir(tester, _tard);
        expect(l.montree(tester), 1);
        await _repondre(tester);
        expect(l.montree(tester), 5);
        expect(_revenir(1), findsOneWidget);
        await _laisser(tester, _longtemps);
        expect(_revenir(1), findsNothing, reason: 'elle s efface seule');
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, isEmpty);
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      for (final int page in <int>[4, 5]) {
        testWidgets(
          'sur une tablette couchee, puis debout : la reponse tardive '
          'mene a la page $page, et personne ne l a tournee',
          (WidgetTester tester) async {
            ailleurs(page, age: const Duration(hours: 1));
            _faireAttendre();
            await _lancer(tester, l, ecran: const Size(1366, 1024));
            await _ouvrir(tester, _tard);
            expect(l.montrees(tester), contains(1));
            await _repondre(tester);
            await _laisser(tester, const Duration(milliseconds: 600));
            expect(l.montrees(tester), contains(page));
            fixerVueCapture(tester, const Size(1024, 1366), 1);
            await _laisser(tester, _longtemps);
            expect(l.montrees(tester), contains(page));
            await _fermer(tester);
            await _laisser(tester, _longtemps);
            expect(_compte.envois, isEmpty);
            expect(gardee(), page);
            expect(tester.takeException(), isNull);
          },
        );
      }

      for (final Duration lue in <Duration>[_longtemps, Duration.zero]) {
        testWidgets(
          'le compte repond tard, une page est deja tournee'
          '${lue == Duration.zero ? ' a l instant' : ''} : on y reste, la page '
          'lue ailleurs se propose, et rien ne l efface',
          (WidgetTester tester) async {
            ailleurs(5, age: const Duration(hours: 1));
            _faireAttendre();
            await _lancer(tester, l);
            await _ouvrir(tester, _tard);
            await _tourner(tester);
            await _laisser(tester, lue);
            await _repondre(tester);
            expect(l.montree(tester), 2);
            expect(_revenir(5), findsOneWidget);
            await _laisser(tester, _longtemps);
            expect(_compte.envois, isEmpty);
            expect(gardee(), 5);

            // On l'a vue, et on reste ici : revenir a l'application n'y emmene pas.
            _derriere(tester);
            _devant(tester);
            await _laisser(tester, const Duration(milliseconds: 600));
            expect(l.montree(tester), 2);

            // La suite se tourne en le sachant : elle se garde.
            await _tourner(tester);
            await _laisser(tester, _longtemps);
            expect(gardee(), 3);
            await _fermer(tester);
            expect(tester.takeException(), isNull);
          },
        );
      }

      testWidgets('un geste y mene', (WidgetTester tester) async {
        ailleurs(5, age: const Duration(hours: 1));
        _faireAttendre();
        await _lancer(tester, l);
        await _ouvrir(tester, _tard);
        await _tourner(tester);
        await _repondre(tester);
        await tester.tap(_revenir(5));
        await _laisser(tester, const Duration(milliseconds: 600));
        expect(l.montree(tester), 5);
        // Elle a servi : la page suivante ne la ramene pas.
        await _tourner(tester);
        expect(_revenir(5), findsNothing);
        expect(_revenir(2), findsNothing);
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 6);
        expect(tester.takeException(), isNull);
      });

      testWidgets('tourner une page et fermer avant la reponse : la page lue '
          'ailleurs reste', (WidgetTester tester) async {
        ailleurs(5, age: const Duration(hours: 1));
        _faireAttendre();
        await _lancer(tester, l);
        await _ouvrir(tester, _tard);
        await _tourner(tester);
        await _fermer(tester);
        await _repondre(tester);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, isEmpty);
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('le compte n a rien de plus recent : la page tournee avant '
          'sa reponse se garde, livre ouvert ou ferme', (
        WidgetTester tester,
      ) async {
        for (final bool fermer in <bool>[false, true]) {
          _appareil = StockagePreferencesMemoire();
          await ici(3, const Duration(days: 2));
          ailleurs(3, age: const Duration(days: 2));
          _compte.appels.clear();
          _faireAttendre();
          await tester.pumpWidget(const SizedBox.shrink());
          await _lancer(tester, l);
          await _ouvrir(tester, _tard);
          await _tourner(tester);
          if (fermer) await _fermer(tester);
          await _laisser(tester, _longtemps);
          expect(_compte.envois, isEmpty);
          await _repondre(tester);
          await _laisser(tester, _longtemps);
          expect(gardee(), 4, reason: 'ferme : $fermer');
          await _fermer(tester);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('sans reseau, la page tournee se garde ici, et part a '
          'l ouverture suivante', (WidgetTester tester) async {
        await ici(3, const Duration(days: 2));
        ailleurs(3, age: const Duration(days: 2));
        _compte.panne = true;
        await _lancer(tester, l);
        await _ouvrir(tester);
        expect(l.montree(tester), 3);
        await _tourner(tester);
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 3);

        _compte.panne = false;
        await _ouvrir(tester);
        expect(l.montree(tester), 4);
        expect(gardee(), 4);
        await _fermer(tester);
        expect(tester.takeException(), isNull);
      });

      // Pilote, 25/12/2026 : « la regle 3 tombe des que le compte echoue une seule
      // fois ». La tablette en est a la page 5 ; ce telephone ne le sait pas.
      testWidgets('la demande echoue, une page se tourne, le reseau revient : '
          'la page lue ailleurs se propose, elle ne s efface pas', (
        WidgetTester tester,
      ) async {
        ailleurs(5, age: const Duration(hours: 1));
        _compte.panne = true;
        await _lancer(tester, l);
        await _ouvrir(tester);
        expect(l.montree(tester), 1);
        await _tourner(tester);
        await _laisser(tester, const Duration(seconds: 4));
        _compte.panne = false;
        await _laisser(tester, const Duration(seconds: 5));
        expect(gardee(), 5);
        expect(l.montree(tester), 2, reason: 'la page ne bouge pas');
        expect(_revenir(5), findsOneWidget);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, isEmpty);

        // La suite se tourne en le sachant : elle se garde.
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 3);
        await _fermer(tester);
        expect(tester.takeException(), isNull);
      });

      for (final bool relance in <bool>[false, true]) {
        testWidgets('lue sans reseau, puis fermee : a l ouverture suivante'
            '${relance ? ', l application relancee' : ''}, elle est la, et la '
            'page lue ailleurs se propose avant tout envoi', (
          WidgetTester tester,
        ) async {
          ailleurs(5, age: const Duration(hours: 1));
          _compte.panne = true;
          await _lancer(tester, l);
          await _ouvrir(tester);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          await _fermer(tester);
          await _laisser(tester, _longtemps);

          _compte.panne = false;
          if (relance) {
            await tester.pumpWidget(const SizedBox.shrink());
            await _lancer(tester, l);
            await _laisser(tester, _longtemps);
            expect(gardee(), 5, reason: 'la Bibliotheque ouverte');
          }
          for (int fois = 0; fois < 2; fois++) {
            await _ouvrir(tester);
            await _laisser(tester, const Duration(milliseconds: 600));
            expect(l.montree(tester), 2);
            expect(_revenir(5), findsOneWidget);
            await _laisser(tester, _longtemps);
            await _fermer(tester);
            await _laisser(tester, _longtemps);
            expect(gardee(), 5);
          }
          expect(_compte.envois, isEmpty);

          await _ouvrir(tester);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          expect(gardee(), 3);
          await _fermer(tester);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('la page lue ailleurs, proposee, reste a un geste quand la '
          'languette s est effacee, meme en revenant a l application', (
        WidgetTester tester,
      ) async {
        ailleurs(5, age: const Duration(hours: 1));
        _compte.panne = true;
        await _lancer(tester, l);
        await _ouvrir(tester);
        await _tourner(tester);
        _compte.panne = false;
        await _laisser(tester, const Duration(seconds: 9));
        expect(_revenir(5), findsOneWidget);
        await _laisser(tester, _longtemps);
        expect(_revenir(5), findsNothing);
        for (int fois = 0; fois < 2; fois++) {
          _derriere(tester);
          await _laisser(tester, Duration.zero);
          _devant(tester);
          await _laisser(tester, const Duration(milliseconds: 600));
          expect(l.montree(tester), 2);
          expect(_revenir(5), findsNothing, reason: 'une fois suffit');
        }
        await tester.tap(await l.rappeler(tester));
        await _laisser(tester, _longtemps);
        expect(l.montree(tester), 5);
        expect(gardee(), 5);
        await _fermer(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('lu a l instant sur la tablette : la page tournee ici '
          'n efface pas celle de la, on le dit', (WidgetTester tester) async {
        ailleurs(2, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 3);
        ailleurs(6);
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(l.montree(tester), 4);
        expect(gardee(), 6);
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 5);
        await _fermer(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('tourner une page et partir aussitot : elle se garde, '
          'ferme, ou passe derriere une autre application', (
        WidgetTester tester,
      ) async {
        ailleurs(3, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        await _tourner(tester);
        await tester.pump(const Duration(milliseconds: 200));
        await _fermer(tester);
        expect(gardee(), 4);

        await _ouvrir(tester);
        await _tourner(tester);
        await tester.pump(const Duration(milliseconds: 200));
        _derriere(tester);
        addTearDown(() => _devant(tester));
        await _laisser(tester, Duration.zero);
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'revenir a l application, rien de lu ailleurs : rien ne bouge, '
        'et rien ne se propose',
        (WidgetTester tester) async {
          ailleurs(2, age: const Duration(days: 2));
          await _lancer(tester, l);
          await _ouvrir(tester);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          expect(gardee(), 3);
          _derriere(tester);
          _devant(tester);
          await _laisser(tester, const Duration(milliseconds: 600));
          expect(l.montree(tester), 3);
          await _tourner(tester);
          for (int page = 1; page < 5; page++) {
            expect(_revenir(page), findsNothing);
          }
          await _fermer(tester);
          expect(gardee(), 4);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('revenir a l application, c est ouvrir de nouveau : la '
          'tablette est allee plus loin entre-temps', (
        WidgetTester tester,
      ) async {
        ailleurs(2, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 3);
        _derriere(tester);
        await _laisser(tester, Duration.zero);
        ailleurs(5);
        final int envois = _compte.envois.length;
        _devant(tester);
        await _laisser(tester, const Duration(milliseconds: 600));
        expect(l.montree(tester), 5);
        await _laisser(tester, _longtemps);
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, hasLength(envois));
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('un autre onglet, puis celui du lecteur, reste ouvert '
          'derriere : c est l ouvrir de nouveau', (WidgetTester tester) async {
        ailleurs(2, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        await _tourner(tester);
        await tester.pump(const Duration(milliseconds: 200));
        _derriereUnOnglet.value = true;
        await _laisser(tester, Duration.zero);
        expect(gardee(), 3, reason: 'la page tournee se garde en partant');

        ailleurs(5);
        final int envois = _compte.envois.length;
        _derriereUnOnglet.value = false;
        await _laisser(tester, const Duration(milliseconds: 600));
        expect(l.montree(tester), 5);
        expect(_revenir(3), findsOneWidget);
        await _laisser(tester, _longtemps);
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(_compte.envois, hasLength(envois));
        expect(gardee(), 5);
        expect(tester.takeException(), isNull);
      });

      for (final bool tournee in <bool>[true, false]) {
        testWidgets('le compte repond pendant qu un autre onglet est devant, '
            '${tournee ? 'une page tournee' : 'rien de tourne'} : la page lue '
            'ailleurs se montre au retour, meme sans reseau', (
          WidgetTester tester,
        ) async {
          ailleurs(2, age: const Duration(days: 2));
          await _lancer(tester, l);
          await _ouvrir(tester);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          expect(gardee(), 3);

          ailleurs(6);
          _faireAttendre();
          if (tournee) {
            await _tourner(tester);
          } else {
            _derriere(tester);
            _devant(tester);
          }
          await _laisser(tester, Duration.zero);
          _derriereUnOnglet.value = true;
          await _laisser(tester, Duration.zero);
          await _repondre(tester);
          await _laisser(tester, _longtemps);
          _compte.panne = true;
          _derriereUnOnglet.value = false;
          await _laisser(tester, const Duration(milliseconds: 600));
          if (tournee) {
            expect(l.montree(tester), 4);
            expect(_revenir(6), findsOneWidget);
          } else {
            expect(l.montree(tester), 6);
            expect(_revenir(3), findsOneWidget);
          }
          // Une seule fois.
          await _laisser(tester, _longtemps);
          _derriereUnOnglet.value = true;
          await _laisser(tester, Duration.zero);
          _derriereUnOnglet.value = false;
          await _laisser(tester, const Duration(milliseconds: 600));
          expect(_revenir(tournee ? 6 : 3), findsNothing);
          await _fermer(tester);
          await _laisser(tester, _longtemps);
          expect(gardee(), 6);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('derriere un autre onglet, le compte repond deux fois : au '
          'retour, la page est la, et celle lue ailleurs se propose', (
        WidgetTester tester,
      ) async {
        await _lancer(tester, l);
        await _ouvrir(tester);
        ailleurs(5, age: const Duration(hours: 1));
        await _tourner(tester);
        // L'onglet part, revient, repart : deux demandes, l'une apres l'autre.
        final Completer<void> une = _compte.attente = Completer<void>();
        final Completer<void> deux = Completer<void>();
        for (final bool parti in <bool>[true, false, true]) {
          _derriereUnOnglet.value = parti;
          await _laisser(tester, Duration.zero);
        }
        _compte.attente = deux;
        une.complete();
        await _laisser(tester, Duration.zero);
        _compte.attente = null;
        deux.complete();
        await _laisser(tester, _longtemps);

        _derriereUnOnglet.value = false;
        await _laisser(tester, Duration.zero);
        expect(l.montree(tester), 2);
        expect(_revenir(5), findsOneWidget);
        await _laisser(tester, _longtemps);
        await _fermer(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 5);
        expect(_compte.envois, isEmpty);
        expect(tester.takeException(), isNull);
      });

      testWidgets('reste sous les yeux pendant qu on lit plus loin ailleurs : '
          'la page qu on y tourne ensuite n efface rien, on le dit', (
        WidgetTester tester,
      ) async {
        ailleurs(2, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 3);

        // La suite sur le telephone ; l'ordinateur montre toujours la 3.
        ailleurs(6);
        await _tourner(tester);
        await _laisser(tester, const Duration(seconds: 8));
        expect(l.montree(tester), 4, reason: 'la page ne bouge pas');
        expect(_revenir(6), findsOneWidget);
        await _laisser(tester, _longtemps);
        expect(gardee(), 6);

        // La suite se tourne en le sachant : elle se garde.
        await _tourner(tester);
        await _laisser(tester, _longtemps);
        expect(gardee(), 5);
        expect(l.montree(tester), 5);
        await _fermer(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'deux pages lues ailleurs, proposees l une apres l autre : la '
        'seconde languette s efface seule, comme la premiere',
        (WidgetTester tester) async {
          ailleurs(2, age: const Duration(days: 2));
          await _lancer(tester, l);
          await _ouvrir(tester);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          for (final int page in <int>[5, 6]) {
            ailleurs(page);
            await _tourner(tester);
            await _laisser(tester, const Duration(seconds: 8));
            expect(_revenir(page), findsOneWidget);
            await _laisser(tester, _longtemps);
            expect(_revenir(page), findsNothing, reason: '$page');
          }
          await _fermer(tester);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('lire d affilee ne demande rien de plus au compte', (
        WidgetTester tester,
      ) async {
        ailleurs(2, age: const Duration(days: 2));
        await _lancer(tester, l);
        await _ouvrir(tester);
        final int avant = _compte.appels.length;
        for (int i = 0; i < 3; i++) {
          await _tourner(tester);
          await _laisser(tester, _longtemps);
        }
        expect(gardee(), 5);
        expect(_compte.appels, hasLength(avant + 6));
        await _fermer(tester);
        expect(tester.takeException(), isNull);
      });

      group('un parent avec son enfant :', () {
        /// [page] : ou en est l'enfant ; `null`, il n'a rien commence.
        void foyer(int? page) => _comptes['moi'] = FauxMaLecture(
          moi: LectureDe(
            places: placesDe(<PlaceLecture>[
              l.place(2, const Duration(days: 3)),
            ]),
          ),
          enfants: <LectureDe>[
            LectureDe(
              id: _aicha,
              prenom: 'Aïcha',
              age: AgeLivre.enfants.name,
              femme: true,
              places: placesDe(<PlaceLecture>[
                if (page != null) l.place(page, const Duration(days: 2)),
              ]),
            ),
          ],
        );

        testWidgets('ouvrir son livre ne change pas la page ou elle en est', (
          WidgetTester tester,
        ) async {
          foyer(3);
          await _lancer(tester, l, avec: _aicha);
          await _ouvrir(tester);
          expect(l.montree(tester), 3);
          await _fermer(tester);
          // Elle lit seule, sur sa tablette.
          final LectureDe elle = _compte.enfants[_aicha]!;
          _compte.enfants[_aicha] = elle.avec(
            places: placesDe(<PlaceLecture>[l.place(5, Duration.zero)]),
          );
          await _ouvrir(tester);
          expect(l.montree(tester), 5);
          await _laisser(tester, _longtemps);
          await _fermer(tester);
          await _laisser(tester, _longtemps);
          expect(_compte.envois, isEmpty);
          expect((gardee(), gardee('moi', _aicha)), (2, 5));
          expect(tester.takeException(), isNull);
        });

        // Pilote, 25/12/2026 : « le meme « Avec … » dans l'en-tete du Coran, au
        // meme endroit et avec le meme composant que dans le livre ».
        for (final Size ecran in const <Size>[
          Size(390, 844),
          Size(740, 360),
          Size(768, 1024),
          Size(1280, 800),
        ]) {
          testWidgets('${ecran.width.toInt()} : l en-tete dit avec qui on lit, '
              'des que le compte la nomme', (WidgetTester tester) async {
            final Finder avec = find
                .textContaining(t.eleve.accueil.avec(prenom: 'Aïcha'))
                .hitTestable();
            foyer(3);
            _faireAttendre();
            await _lancer(tester, l, avec: _aicha, ecran: ecran);
            await _ouvrir(tester, _tard);
            expect(avec, findsNothing);
            await _repondre(tester);
            expect(avec, findsOneWidget);
            expect(
              find.ancestor(
                of: avec,
                matching: find.byType(SousTitreDeLecture),
              ),
              findsOneWidget,
            );
            await _fermer(tester);

            // Pour elle-meme, personne d'autre n'est nomme.
            choisirPourSoi(tester);
            await _ouvrir(tester);
            expect(avec, findsNothing);
            await _fermer(tester);
            expect(tester.takeException(), isNull);
          });
        }

        testWidgets('tant que le compte ne l a pas nommee, rien ne s ecrit : '
            'ni sa place a elle, ni celle du parent', (
          WidgetTester tester,
        ) async {
          foyer(5);
          await ici(2, const Duration(days: 3));
          _compte.panne = true;
          await _lancer(tester, l, avec: _aicha);
          final String avant = await _disque();
          await _ouvrir(tester, _tard);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          await _fermer(tester);
          await _laisser(tester, _longtemps);
          expect(await _disque(), avant);

          // Le reseau revient : la sienne etait plus loin, elle reste.
          _compte.panne = false;
          unawaited(
            _conteneur(tester).read(carnetLectureProvider.notifier).relire(),
          );
          await _laisser(tester, _longtemps);
          expect((gardee(), gardee('moi', _aicha)), (2, 5));
          expect(_compte.envois, isEmpty);
          expect(tester.takeException(), isNull);
        });

        testWidgets(
          'pas encore nommee, le livre se ferme et se rouvre : la page '
          'tournee est la',
          (WidgetTester tester) async {
            foyer(5);
            _compte.panne = true;
            await _lancer(tester, l, avec: _aicha);
            await _ouvrir(tester, _tard);
            await _tourner(tester);
            await _tourner(tester);
            await _laisser(tester, _longtemps);
            await _fermer(tester);
            await _ouvrir(tester, _tard);
            expect(l.montree(tester), 3);

            // Le reseau revient : la sienne, plus loin, se propose.
            _compte.panne = false;
            _derriere(tester);
            _devant(tester);
            await _laisser(tester, const Duration(milliseconds: 600));
            expect(l.montree(tester), 3);
            expect(_revenir(5), findsOneWidget);
            await _fermer(tester);
            await _laisser(tester, _longtemps);
            expect((gardee(), gardee('moi', _aicha)), (2, 5));
            expect(_compte.envois, isEmpty);
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          'le compte la nomme tard, et elle etait plus loin : la page '
          'ne bouge pas sous leurs yeux, la sienne se propose',
          (WidgetTester tester) async {
            foyer(5);
            _faireAttendre();
            await _lancer(tester, l, avec: _aicha);
            await _ouvrir(tester, _tard);
            await _tourner(tester);
            await _repondre(tester);
            expect(l.montree(tester), 2);
            expect(_revenir(5), findsOneWidget);
            await _laisser(tester, _longtemps);
            await _fermer(tester);
            expect((gardee(), gardee('moi', _aicha)), (2, 5));
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets('le compte la nomme tard : ce qu ils viennent de lire est '
            'a elle', (WidgetTester tester) async {
          foyer(null);
          _faireAttendre();
          await _lancer(tester, l, avec: _aicha);
          await _ouvrir(tester, _tard);
          await _tourner(tester);
          await _laisser(tester, _longtemps);
          expect(_compte.envois, isEmpty);
          await _repondre(tester);
          await _laisser(tester, _longtemps);
          expect((gardee(), gardee('moi', _aicha)), (2, 2));
          expect(
            _compte.enfants[_aicha]!.places[l.ressource]!.avecUnParent,
            isTrue,
          );
          expect(_compte.envois.map((EchangeLecture e) => e.lecteur).toSet(), {
            _aicha,
          });
          expect(l.montree(tester), 2, reason: 'la page ne bouge pas');
          await _fermer(tester);
          expect(tester.takeException(), isNull);
        });
      });

      // Relu le 25/12/2026 : six suites sur huit ecrivaient chez l'autre.
      for (final bool pause in <bool>[false, true]) {
        for (final (String quoi, List<String> gestes)
            in <(String, List<String>)>[
              ('sans fermer', <String>['autre', 'attendre', 'fermer']),
              ('puis on ferme', <String>['autre', 'fermer']),
              ('juste apres avoir ferme', <String>['fermer', 'autre']),
              (
                'pendant que le compte repond',
                <String>['retenir', 'autre', 'repondre', 'fermer'],
              ),
            ]) {
          testWidgets('une page tournee, puis un autre compte dans la seconde, '
              '$quoi${pause ? ', un instant apres' : ''} : rien chez lui', (
            WidgetTester tester,
          ) async {
            ailleurs(3, age: const Duration(days: 2));
            await _lancer(tester, l);
            await _ouvrir(tester);
            await _tourner(tester);
            for (final String geste in gestes) {
              if (pause) await tester.pump(const Duration(milliseconds: 60));
              switch (geste) {
                case 'autre':
                  _session.passer('un autre');
                case 'attendre':
                  await _laisser(tester, _longtemps);
                case 'fermer':
                  _ouvert.value = false;
                case 'retenir':
                  _faireAttendre();
                  unawaited(
                    _conteneur(tester)
                        .read(carnetLectureProvider.notifier)
                        .relire(),
                  );
                case 'repondre':
                  await _repondre(tester);
              }
            }
            await _laisser(tester, _longtemps);
            await _laisser(tester, _longtemps);
            expect(_comptes['un autre']!.envois, isEmpty);
            expect(await _disque('un autre'), isNot(contains(l.ressource)));
            expect(gardee(), anyOf(3, 4));
            expect(tester.takeException(), isNull);
          });
        }
      }
    });
  }
}

void _derriere(WidgetTester tester) => tester.binding
  ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
  ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);

void _devant(WidgetTester tester) => tester.binding
  ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
  ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
