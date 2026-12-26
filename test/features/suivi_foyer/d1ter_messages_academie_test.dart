// La carte « Messages de l'académie », sur ports fictifs.
//
// Ce que le test prouve :
// - l'adaptateur demande une page au serveur et ecarte une ligne illisible, un
// message vide et toute securite d'un enfant, meme si le serveur la rendait ;
// - la carte n'est posee qu'avec au moins un message : rien sans port, rien
// sans message, et jamais en Interface guidee ;
// - elle dit, pour le tuteur, « Messages de l'académie sur <prénom> », la
// nature, la date et le message ; pour l'eleve adulte, « Messages de l'académie
// » ; jamais la note interne (le modele ne la porte pas) ;
// - trois messages a la fois, avec le nombre de tous : ni liste sans fin, ni
// coupe a vingt (directeur, 25/12/2026) ;
// - une lecture en echec le dit, avec « Réessayer » ;
// - la notification dit le prenom, jamais le message ;
// - 320 px a 200 % et 1440 px en sombre, sans debordement.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/suivi/messages_academie_supabase.dart';
import 'package:rewayah_academy/core/suivi/port_messages_academie.dart';
import 'package:rewayah_academy/core/tc_parcours/libelles_parcours.dart';
import 'package:rewayah_academy/core/tc_parcours/student_concern.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/section_header.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/suivi_foyer/carte_messages_academie.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../support/listes_par_pages.dart'
    show pageSuivante, piedDeListe, trancheMontree;

ResumeFamilleSignalement _message({
  String id = 'c-1',
  String message = 'Yasmine gagnerait a relire la sourate avant le cours.',
}) => ResumeFamilleSignalement(
  concernId: id,
  categorie: CategorieSignalement.pedagogique,
  message: message,
  transmisA: CibleTransmission.tuteurDuMineur,
  transmisLeUtc: DateTime.utc(2030, 1, 9, 12),
);

/// [n] messages sur [prenom], numerotes.
List<ResumeFamilleSignalement> _messages(int n, String prenom) =>
    <ResumeFamilleSignalement>[
      for (int i = 1; i <= n; i++)
        _message(id: '$prenom-$i', message: '$prenom $i.'),
    ];

class _Messages implements PortMessagesAcademie {
  _Messages({
    this.messages,
    this.parEleve = const <String, List<ResumeFamilleSignalement>>{},
    this.echec = false,
  });

  final List<ResumeFamilleSignalement>? messages;
  final Map<String, List<ResumeFamilleSignalement>> parEleve;
  final bool echec;

  /// Vrai : l'appareil ne sait lire aucune ligne de la premiere page.
  bool illisible = false;

  /// Chaque page demandee.
  final List<(String?, String?)> lectures = <(String?, String?)>[];

  @override
  Future<PageCurseur<ResumeFamilleSignalement>> page({
    String? eleveId,
    String? curseur,
  }) async {
    lectures.add((eleveId, curseur));
    if (echec) throw StateError('lecture');
    final PageCurseur<ResumeFamilleSignalement> page =
        PageCurseur<ResumeFamilleSignalement>.enMemoire(
          parEleve[eleveId] ??
              messages ??
              <ResumeFamilleSignalement>[_message()],
          curseur: curseur,
          taille: 3,
        );
    return illisible && curseur == null
        ? PageCurseur<ResumeFamilleSignalement>(
            lignes: const <ResumeFamilleSignalement>[],
            total: page.total,
            suivant: page.suivant,
            taille: page.taille,
          )
        : page;
  }
}

/// Les messages a l'ecran.
Finder _ligne(String id) =>
    find.byKey(ValueKey<String>('message-academie-$id'));

Future<void> _monter(
  WidgetTester tester, {
  PortMessagesAcademie? port,
  String eleveId = 'e-1',
  String? prenom = 'Yasmine',
  InterfaceMode mode = InterfaceMode.standard,
  Size taille = const Size(1440, 2000),
  double echelle = 1,
  Brightness luminosite = Brightness.light,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portMessagesAcademieProvider.overrideWithValue(port),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(mode, luminosite),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: enfant!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: CarteMessagesAcademie(eleveId: eleveId, prenom: prenom),
            ),
          ),
        ),
      ),
    ),
  );
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final m = t.d1ter.messages;

  group('adaptateur', () {
    test('un message compte plus que sa categorie ; ecartes, le vide et la '
        'securite d un enfant', () {
      final List<ResumeFamilleSignalement> l = messagesAcademieDepuisJson(
        <dynamic>[
          <String, dynamic>{
            'id': 'c-1',
            'categorie': 'presence',
            'family_summary': '  Un message  ',
            'transmis_le': '2030-01-09T12:00:00+00:00',
            'transmis_a': 'tuteur_du_mineur',
          },
          <String, dynamic>{
            'id': 'c-2',
            'categorie': 'securite_enfant',
            'family_summary': 'jamais',
          },
          <String, dynamic>{
            'id': 'c-3',
            'categorie': 'pedagogique',
            'family_summary': '   ',
          },
          <String, dynamic>{'id': 'c-4', 'categorie': 'inconnue'},
          <String, dynamic>{
            'id': 'c-5',
            'categorie': 'inconnue',
            'family_summary': 'Un message',
          },
          'pas une ligne',
        ],
      );
      expect(
        <(String, CategorieSignalement)>[
          for (final ResumeFamilleSignalement r in l)
            (r.concernId, r.categorie),
        ],
        <(String, CategorieSignalement)>[
          ('c-1', CategorieSignalement.presence),
          ('c-5', CategorieSignalement.autre),
        ],
      );
      expect(l.first.message, 'Un message');
      expect(l.first.transmisLeUtc, DateTime.utc(2030, 1, 9, 12));
      expect(messagesAcademieDepuisJson(null), isEmpty);
    });

    test(
      'demande une page au serveur, et rend son total et sa suite',
      () async {
        final List<http.Request> requetes = <http.Request>[];
        final PortMessagesAcademie port = MessagesAcademieSupabase(
          SupabaseClient(
            'https://exemple.supabase.co',
            'cle-anonyme',
            httpClient: MockClient((http.Request r) async {
              requetes.add(r);
              return http.Response(
                jsonEncode(<String, Object?>{
                  'lignes': <Object?>[
                    <String, Object?>{
                      'id': 'c-1',
                      'categorie': 'presence',
                      'family_summary': 'Un message',
                      'transmis_le': '2030-01-09T12:00:00+00:00',
                      'transmis_a': 'tuteur_du_mineur',
                    },
                  ],
                  'total': 25,
                  'suivant': 'la-suite',
                  'taille': 3,
                }),
                200,
                headers: <String, String>{'content-type': 'application/json'},
                request: r,
              );
            }),
          ),
        );
        final PageCurseur<ResumeFamilleSignalement> page = await port.page(
          eleveId: 'e-1',
        );
        expect(page.lignes.single.message, 'Un message');
        expect((page.total, page.suivant, page.taille), (25, 'la-suite', 3));
        await port.page(curseur: page.suivant);
        expect(
          <String>{for (final http.Request r in requetes) r.url.path},
          <String>{'/rest/v1/rpc/messages_academie_page'},
        );
        expect(
          <Object?>[for (final http.Request r in requetes) jsonDecode(r.body)],
          <Object?>[
            <String, Object?>{'p_eleve_id': 'e-1', 'p_curseur': null},
            <String, Object?>{'p_eleve_id': null, 'p_curseur': 'la-suite'},
          ],
        );
      },
    );
  });

  group('carte', () {
    testWidgets('sans port, rien', (WidgetTester tester) async {
      await _monter(tester);
      expect(
        find.byKey(const ValueKey<String>('messages-academie')),
        findsNothing,
      );
    });

    testWidgets('sans message, rien', (WidgetTester tester) async {
      await _monter(
        tester,
        port: _Messages(messages: const <ResumeFamilleSignalement>[]),
      );
      expect(
        find.byKey(const ValueKey<String>('messages-academie')),
        findsNothing,
      );
    });

    testWidgets('en Interface guidee, jamais, et rien n est lu', (
      WidgetTester tester,
    ) async {
      final _Messages port = _Messages();
      await _monter(tester, port: port, mode: InterfaceMode.enfant);
      expect(
        find.byKey(const ValueKey<String>('messages-academie')),
        findsNothing,
      );
      expect(find.textContaining('sourate'), findsNothing);
      expect(port.lectures, isEmpty);
    });

    testWidgets('le tuteur lit le titre, la nature, la date et le message', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Messages());
      expect(find.text(m.titre(prenom: 'Yasmine')), findsOneWidget);
      expect(find.text(m.intro(prenom: 'Yasmine')), findsOneWidget);
      expect(
        find.text(
          libelleCategorieSignalement(CategorieSignalement.pedagogique),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('relire la sourate'), findsOneWidget);
      expect(find.textContaining('Transmis le'), findsOneWidget);
    });

    // LISTES-SANS-FIN, point 4 : vingt lus sans le dire, et le nombre
    // s'arretait a vingt.
    testWidgets('vingt-cinq messages : trois a la fois, jusqu au dernier', (
      WidgetTester tester,
    ) async {
      final _Messages port = _Messages(messages: _messages(25, 'Yasmine'));
      await _monter(tester, port: port);
      expect(
        tester.widget<SectionHeader>(find.byType(SectionHeader)).compteur,
        25,
      );
      expect(_ligne('Yasmine-3'), findsOneWidget);
      expect(_ligne('Yasmine-4'), findsNothing);
      expect(trancheMontree(tester), '1-3 sur 25');
      final double hauteur = tester
          .getSize(find.byType(CarteMessagesAcademie))
          .height;
      for (int page = 2; page <= 9; page++) {
        await tester.tap(pageSuivante);
        await tester.pumpAndSettle();
      }
      expect(_ligne('Yasmine-25'), findsOneWidget);
      expect(_ligne('Yasmine-24'), findsNothing);
      expect(trancheMontree(tester), '25-25 sur 25');
      expect(pageSuivante, findsNothing);
      expect(
        tester.getSize(find.byType(CarteMessagesAcademie)).height,
        lessThanOrEqualTo(hauteur),
      );
    });

    testWidgets('des messages que l appareil ne sait pas lire : la carte reste '
        'et le dit, la suite se lit', (WidgetTester tester) async {
      final _Messages port = _Messages(messages: _messages(7, 'Yasmine'))
        ..illisible = true;
      await _monter(tester, port: port);
      expect(find.text(m.titre(prenom: 'Yasmine')), findsOneWidget);
      expect(find.text(m.echec), findsOneWidget);
      await tester.tap(pageSuivante);
      await tester.pumpAndSettle();
      expect(_ligne('Yasmine-4'), findsOneWidget);
      expect(trancheMontree(tester), '4-6 sur 7');
    });

    testWidgets('trois messages : tous, sans pied', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Messages(messages: _messages(3, 'Yasmine')));
      expect(_ligne('Yasmine-3'), findsOneWidget);
      expect(piedDeListe, findsNothing);
    });

    testWidgets('un autre enfant : ses messages, depuis le premier', (
      WidgetTester tester,
    ) async {
      final _Messages port = _Messages(
        parEleve: <String, List<ResumeFamilleSignalement>>{
          'e-1': _messages(7, 'Yasmine'),
          'e-2': _messages(4, 'Omar'),
        },
      );
      // Les deux enfants deja lus : le second s'affiche sans attendre.
      await _monter(tester, port: port, eleveId: 'e-2', prenom: 'Omar');
      await _monter(tester, port: port);
      await tester.tap(pageSuivante);
      await tester.pumpAndSettle();
      expect(_ligne('Yasmine-4'), findsOneWidget);
      await _monter(tester, port: port, eleveId: 'e-2', prenom: 'Omar');
      await tester.pumpAndSettle();
      expect(find.text(m.titre(prenom: 'Omar')), findsOneWidget);
      expect(_ligne('Omar-1'), findsOneWidget);
      expect(find.textContaining('Yasmine'), findsNothing);
      expect(trancheMontree(tester), '1-3 sur 4');
    });

    testWidgets('l eleve adulte lit « Messages de l académie »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Messages(), prenom: null);
      expect(find.text(m.titreSoi), findsOneWidget);
      expect(find.text(m.introSoi), findsOneWidget);
    });

    testWidgets('une lecture en echec le dit, avec Reessayer', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _Messages(echec: true));
      expect(
        find.byKey(const ValueKey<String>('messages-academie-erreur')),
        findsOneWidget,
      );
      expect(find.text(m.erreur), findsOneWidget);
    });

    for (final (String nom, Size taille, double echelle, Brightness l)
        in <(String, Size, double, Brightness)>[
          ('320 px, texte a 200 %', const Size(320, 3000), 2, Brightness.light),
          ('1440 px, sombre', const Size(1440, 2000), 1, Brightness.dark),
        ]) {
      testWidgets('lisible : $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          port: _Messages(),
          taille: taille,
          echelle: echelle,
          luminosite: l,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(m.titre(prenom: 'Yasmine')), findsOneWidget);
      });
    }
  });

  group('notification', () {
    tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

    test('le prenom, jamais le message', () {
      expect(
        contenuNotificationPour(
          'message_academie_eleve',
          const <String, dynamic>{'prenom': 'Yasmine', 'portee': 'foyer'},
        ).titre,
        t.d1ter.notifications.messageEnfant(prenom: 'Yasmine'),
      );
      expect(
        contenuNotificationPour(
          'message_academie_eleve',
          const <String, dynamic>{'portee': 'soi'},
        ).titre,
        t.d1ter.notifications.messageSoi,
      );
      expect(
        contenuNotificationPour(
          'message_academie_eleve',
          const <String, dynamic>{},
        ).titre,
        t.d1ter.notifications.message,
      );
    });

    test('l adaptateur garde le prenom pour la phrase, rien d autre', () {
      final List<NotificationTuteur> liste = notificationsDepuis(<dynamic>[
        <String, dynamic>{
          'id': 'n-1',
          'evenement': 'message_academie_eleve',
          'params': <String, dynamic>{
            'eleve_id': 'e-1',
            'prenom': 'Yasmine',
            'portee': 'foyer',
          },
          'destination': '/tuteur/suivi',
          'cree_le': '2030-01-09T12:00:00Z',
          'lu_le': null,
        },
      ], titrePour: contenuNotificationPour);
      expect(liste, hasLength(1));
      expect(
        liste.single.titre,
        t.d1ter.notifications.messageEnfant(prenom: 'Yasmine'),
      );
    });

    test('en arabe', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(
        contenuNotificationPour(
          'message_academie_eleve',
          const <String, dynamic>{'prenom': 'Yasmine', 'portee': 'foyer'},
        ).titre,
        // #Ra_staff : l'equipe se nomme ainsi dans toutes les langues, jamais «
        // الإدارة » ; la phrase reste arabe.
        allOf(
          contains('#Ra_staff'),
          contains('كتب إليكم'),
          isNot(contains('الإدارة')),
        ),
      );
    });
  });
}
