// PERF-C (directeur, 29/11/2026 : « il faut penser performance ») : la liste
// des conversations se lit par pages de 50 (`com_lister_fils_resume`, PERF-S
// #767) au lieu de tous les messages de tous les fils. Le pied de liste
// (`PiedDeListe`) dit la tranche ; le total n'est dit qu'a la derniere page,
// le serveur ne le rendant pas. Un port sans pages garde la liste entiere.
//
// Captures R3 (jamais sans CAPTURE_DIR) : la page Messages, premiere et
// derniere page de la liste, 390 et 1440.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/veille_messages.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/recherche/modeles_recherche.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/pied_de_liste.dart';
import 'package:rewayah_academy/features/admin_tableau/dernier_non_lu.dart';
import 'package:rewayah_academy/features/com_messages/liste_fils.dart';
import 'package:rewayah_academy/features/com_messages/messages_page.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';
import 'package:rewayah_academy/features/com_messages/recherche_fils.dart';
import 'package:rewayah_academy/features/recherche/domaines/finance_communications/moteur_fils.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import 'support_messages.dart';

/// Le port des tests, qui sait lire la liste par pages et compte ses
/// lectures.
class _PortParPages extends FauxMessagesMetier implements PortPagesFils {
  _PortParPages(int nombre)
    : super(
        fils: <FilMetier>[
          for (int i = 0; i < nombre; i++)
            filSimple(
              id: 'fil-${i.toString().padLeft(3, '0')}',
              texte: 'Message $i',
            ),
        ],
      );

  /// Les curseurs demandes, dans l'ordre (`null` : premiere page).
  final List<CurseurFils?> pages = <CurseurFils?>[];

  @override
  Future<PageFils> pageFils({CurseurFils? apres}) async {
    pages.add(apres);
    final List<ResumeFil> tous = await fils();
    final int debut = apres == null ? 0 : int.parse(apres.id.substring(4)) + 1;
    final int fin = (debut + PortPagesFils.taillePage).clamp(0, tous.length);
    final List<ResumeFil> page = tous.sublist(debut, fin);
    return PageFils(
      fils: page,
      suivante: fin < tous.length
          ? CurseurFils(activite: 'a$fin', id: page.last.id)
          : null,
    );
  }
}

/// PERF-C (coordinateur, 30/11/2026) : 600 conversations, comme la direction
/// en production (598 le 30/11). L'activite recule d'une heure par fil ; un
/// seul fil non lu (position [nonLu]) et un seul nouveau (position
/// [nouveau]). Compte les pages lues et les lectures des non-lus.
class _Port600 extends FauxMessagesMetier
    implements PortPagesFils, LectureNonLus {
  /// La position du seul fil non lu.
  static const int nonLu = 580;

  /// La position du seul fil nouveau.
  static const int nouveau = 60;

  final DateTime maintenant = DateTime.now();

  /// Les curseurs demandes, dans l'ordre (`null` : premiere page).
  final List<CurseurFils?> pages = <CurseurFils?>[];
  int lecturesNonLus = 0;

  static String idDe(int i) => 'fil-${i.toString().padLeft(3, '0')}';

  DateTime activite(int i) => maintenant.subtract(Duration(hours: i));

  late final List<ResumeFil> _tous = <ResumeFil>[
    for (int i = 0; i < 600; i++)
      ResumeFil(
        id: idDe(i),
        objet: ObjetLie(
          type: TypeObjetLie.classe,
          id: 'an-nour',
          libelle: 'Classe An-Nour',
        ),
        interlocuteurs: <Participant>[
          Participant(id: 'autre-$i', nomAffiche: 'Personne $i'),
        ],
        apercu: 'Message $i',
        dernierMessageLe: activite(i),
        attention: i == nonLu
            ? const IndicateurAttention(
                nonLus: 1,
                niveau: NiveauAttention.aLire,
              )
            : IndicateurAttention.aucun,
        nouveau: i == nouveau,
      ),
  ];

  @override
  Future<List<ResumeFil>> fils() async => (await pageFils()).fils;

  @override
  Future<PageFils> pageFils({CurseurFils? apres}) async {
    pages.add(apres);
    final int debut = apres == null ? 0 : int.parse(apres.id.substring(4)) + 1;
    final int fin = (debut + PortPagesFils.taillePage).clamp(0, _tous.length);
    final List<ResumeFil> page = _tous.sublist(debut, fin);
    return PageFils(
      fils: page,
      suivante: fin < _tous.length
          ? CurseurFils(
              activite: activite(fin - 1).toUtc().toIso8601String(),
              id: page.last.id,
            )
          : null,
    );
  }

  @override
  Future<List<NonLusFil>> nonLus() async {
    lecturesNonLus += 1;
    return <NonLusFil>[
      NonLusFil(
        filId: idDe(nonLu),
        type: TypeObjetLie.classe,
        objetId: 'an-nour',
        nonLus: 1,
      ),
    ];
  }
}

Finder get _pied => find.byKey(EspaceMessagesMetier.clePied);

Finder get _defilement => find
    .descendant(
      of: find.byType(ListeFils),
      matching: find.byWidgetPredicate(
        (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

/// Fait defiler la liste jusqu'a [cible] (les lignes se construisent au fur
/// et a mesure : le pied, en dernier, n'existe qu'une fois atteint).
Future<void> _jusqua(WidgetTester tester, Finder cible) async {
  await tester.scrollUntilVisible(cible, 400, scrollable: _defilement);
  await tester.pumpAndSettle();
}

/// Choisit le filtre [libelle] : sa puce si elle tient, sinon sous « Plus »
/// (la colonne de la liste est etroite).
Future<void> _filtrer(WidgetTester tester, String libelle) async {
  final Finder puce = find.widgetWithText(FilterPill, libelle).hitTestable();
  if (puce.evaluate().isNotEmpty) {
    await tester.tap(puce.first);
  } else {
    await tester.tap(find.text(t.commun.filtres.plus));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libelle).last);
  }
  await tester.pumpAndSettle();
}

/// Le pied, une fois atteint.
Future<PiedDeListe> _lePied(WidgetTester tester) async {
  await _jusqua(tester, _pied);
  return tester.widget<PiedDeListe>(_pied);
}

void main() {
  group('PERF-C : la liste des conversations par pages', () {
    testWidgets('120 conversations : 1-50, puis 51-100, puis 101-120 sur 120', (
      WidgetTester tester,
    ) async {
      final _PortParPages port = _PortParPages(120);
      await monterMessages(tester, port: port);
      expect(port.pages, <CurseurFils?>[null]);
      expect(find.byKey(ListeFils.cleLigne('fil-000')), findsOneWidget);
      final PiedDeListe pied = await _lePied(tester);
      expect((pied.debut, pied.fin, pied.total), (1, 50, null));
      expect(
        find.text(t.commun.listes.trancheOuverte(debut: 1, fin: 50)),
        findsOneWidget,
      );
      expect(pied.onPrecedent, isNull);

      pied.onSuivant!();
      await tester.pumpAndSettle();
      expect(port.pages.last?.id, 'fil-049');
      final PiedDeListe deux = await _lePied(tester);
      expect((deux.debut, deux.fin, deux.total), (51, 100, null));
      expect(find.byKey(ListeFils.cleLigne('fil-000')), findsNothing);
      await _jusqua(tester, find.byKey(ListeFils.cleLigne('fil-099')));

      deux.onSuivant!();
      await tester.pumpAndSettle();
      final PiedDeListe trois = await _lePied(tester);
      expect((trois.debut, trois.fin, trois.total), (101, 120, 120));
      expect(trois.onSuivant, isNull);
      expect(
        find.text(t.commun.listes.tranche(debut: 101, fin: 120, total: 120)),
        findsOneWidget,
      );

      // Revenir en arriere ne relit rien : la page est deja en memoire.
      final int lues = port.pages.length;
      trois.onPrecedent!();
      await tester.pumpAndSettle();
      expect(port.pages.length, lues);
      // La page precedente revient la ou on l'avait laissee ; toute la liste
      // est lue, le total est connu.
      final PiedDeListe retour = await _lePied(tester);
      expect((retour.debut, retour.fin, retour.total), (51, 100, 120));
    });

    testWidgets('une seule page : pas de pied, comme avant', (
      WidgetTester tester,
    ) async {
      final _PortParPages port = _PortParPages(12);
      await monterMessages(tester, port: port);
      await _jusqua(tester, find.byKey(ListeFils.cleLigne('fil-011')));
      expect(_pied, findsNothing);
    });

    testWidgets('un port sans pages rend toute la liste, sans pied', (
      WidgetTester tester,
    ) async {
      final FauxMessagesMetier port = FauxMessagesMetier(
        fils: <FilMetier>[
          for (int i = 0; i < 60; i++)
            filSimple(id: 'fil-${i.toString().padLeft(3, '0')}'),
        ],
      );
      await monterMessages(tester, port: port);
      await _jusqua(tester, find.byKey(ListeFils.cleLigne('fil-059')));
      expect(_pied, findsNothing);
      expect(port.lecturesListe, 1);
    });
  });

  group('PERF-C : 600 conversations, memes donnees affichees', () {
    testWidgets('« Non lus » trouve le fil non lu en position 580, puis la '
        'lecture s arrete', (WidgetTester tester) async {
      final _Port600 port = _Port600();
      await monterMessages(tester, port: port);
      expect(port.pages, hasLength(1));
      await _filtrer(tester, t.com.messages.filtres.nonLus);
      expect(find.byKey(ListeFils.cleLigne('fil-580')), findsOneWidget);
      // Le fil 580 est dans la douzieme page : rien n'est lu au-dela.
      expect(port.pages, hasLength(12));
      expect(port.lecturesNonLus, 1);
      expect(find.text(t.com.messages.filtres.aucunNonLu), findsNothing);
    });

    testWidgets('« Nouveaux » trouve le fil nouveau en position 60, et la '
        'lecture s arrete apres 7 jours d activite', (
      WidgetTester tester,
    ) async {
      final _Port600 port = _Port600();
      await monterMessages(tester, port: port);
      await _filtrer(tester, t.com.messages.filtres.nouveaux);
      expect(find.byKey(ListeFils.cleLigne('fil-060')), findsOneWidget);
      // 7 jours = 168 h : la quatrieme page (150 a 199 h) les depasse.
      expect(port.pages, hasLength(4));
    });

    testWidgets('la recherche trouve le fil en position 590 (toute la liste '
        'est lue, page apres page)', (WidgetTester tester) async {
      final _Port600 port = _Port600();
      await monterMessages(tester, port: port);
      await tester.enterText(find.byKey(ClesRechercheFils.champ), '590');
      await tester.pumpAndSettle();
      expect(find.byKey(ListeFils.cleLigne('fil-590')), findsOneWidget);
      expect(port.pages, hasLength(12));
    });

    testWidgets('un signal des messages pendant une recherche relit la '
        'premiere page sans perdre le fil trouve', (WidgetTester tester) async {
      final _Port600 port = _Port600();
      await monterMessages(tester, port: port);
      await tester.enterText(find.byKey(ClesRechercheFils.champ), '590');
      await tester.pumpAndSettle();
      expect(find.byKey(ListeFils.cleLigne('fil-590')), findsOneWidget);
      final int lues = port.pages.length;
      ProviderScope.containerOf(tester.element(find.byType(ListeFils)))
          .read(etatVeilleMessagesProvider.notifier)
          .relire();
      await tester.pumpAndSettle();
      // La premiere page seule est relue ; le fil 590 reste trouve.
      expect(port.pages.length, lues + 1);
      expect(find.byKey(ListeFils.cleLigne('fil-590')), findsOneWidget);
    });

    testWidgets('« Tous » ne lit que la page montree ; le total n est dit '
        'qu une fois toute la liste lue', (WidgetTester tester) async {
      final _Port600 port = _Port600();
      await monterMessages(tester, port: port);
      final PiedDeListe avant = await _lePied(tester);
      expect((avant.debut, avant.fin, avant.total), (1, 50, null));
      await tester.enterText(find.byKey(ClesRechercheFils.champ), '590');
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(ClesRechercheFils.champ), '');
      await tester.pumpAndSettle();
      final PiedDeListe apres = await _lePied(tester);
      expect((apres.debut, apres.fin, apres.total), (1, 50, 600));
    });

    test('l Accueil : le dernier non lu est le fil 580, trouve sans lire '
        'toute la liste', () async {
      final _Port600 port = _Port600();
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portMessagesMetierProvider.overrideWithValue(port),
        ],
      );
      addTearDown(c.dispose);
      c.listen(dernierNonLuProvider, (_, _) {});
      final (String, String)? dernier = await c.read(
        dernierNonLuProvider.future,
      );
      expect(dernier?.$2, 'Message 580');
      expect(port.pages, hasLength(12));
    });

    test('la recherche generale trouve le fil en position 590', () async {
      final _Port600 port = _Port600();
      final ReponseDomaine reponse = await MoteurFils(messages: port)
          .rechercher(
            requete: 'Personne 590',
            contexte: const ContexteRecherche(
              espace: EspaceRecherche.administration,
            ),
          );
      expect(reponse, isA<ReponseOk>());
      expect(
        (reponse as ReponseOk).elements.map(
          (ResultatRecherche r) => r.reference,
        ),
        contains('fil-590'),
      );
    });
  });

  group('Captures PERF-C (liste par pages)', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1440, 900),
    ]) {
      // 600 conversations : « Non lus » montre le fil 580, lu page apres
      // page jusqu'a lui.
      final String nomNonLus =
          'messages_liste_non_lus_600_'
          '${taille.width.toInt()}x${taille.height.toInt()}';
      testWidgets(nomNonLus, (WidgetTester tester) async {
        final _Port600 port = _Port600();
        await monterMessages(tester, port: port, taille: taille);
        await _filtrer(tester, t.com.messages.filtres.nonLus);
        debugPrint('PNG ${await capturerVue(tester, nomNonLus)}');
      });
      for (final bool derniere in <bool>[false, true]) {
        final String nom =
            'messages_liste_${derniere ? 'derniere_page' : 'premiere_page'}_'
            '${taille.width.toInt()}x${taille.height.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          final _PortParPages port = _PortParPages(73);
          await monterMessages(tester, port: port, taille: taille);
          if (derniere) {
            (await _lePied(tester)).onSuivant!();
            await tester.pumpAndSettle();
          }
          await _jusqua(tester, _pied);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
