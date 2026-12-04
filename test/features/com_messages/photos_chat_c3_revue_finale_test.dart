// C3 PHOTOS DU CHAT, revue adverse finale du 04/12/2026 (PR #814) :
// 2. l'age d'un depot en attente vient de la BASE (`age_s` de
//    `message_image_lire_depot`), par les providers de production
//    (`imagesDuFil`, `SourceImagesPort`, `MessagesMetierSupabase`), sans
//    horloge ni ancre injectees ;
// 3. « Supprimer » dans les 10 minutes : la copie du serveur reste masquee,
//    l'abandon est relance quand le delai du serveur est ecoule ; un echec
//    vrai fait revenir la bulle avec sa phrase et « Supprimer » ;
// 4. la liste des miniatures en echec : chaque photo cherche par ses autres
//    sources (repli, secours du serveur) au lieu du reflet sans fin ; la
//    liste est relue au retour du reseau.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/image_bulle.dart';
import 'package:rewayah_academy/core/communications/libelles_communication_slang.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/fichiers/selecteur_image.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/com_messages/images_du_fil.dart';
import 'package:rewayah_academy/features/com_messages/messages_metier_supabase.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/echec_bulle.dart';
import '../../support/hote_theme.dart';
import '../../support/image_png.dart';
import '../../support/plugin_compression.dart';

const String _fil = '7c500000-0000-4000-8000-0000000000f1';
const String _imageId = '7c500000-0000-4000-8000-0000000000a1';

const ImageMessage _enAttente = ImageMessage(
  id: _imageId,
  largeur: 800,
  hauteur: 600,
  couleurMoyenne: '#a1b2c3',
  etat: EtatImageMessage.enAttente,
);

MessageFil _message({
  String id = 'm-attente',
  ImageMessage? image,
  bool deSoi = true,
}) => MessageFil(
  id: id,
  auteur: deSoi ? 'Vous' : 'Amina',
  texte: '[image]',
  horodatage: '10:04',
  deSoi: deSoi,
  instant: DateTime.utc(2026, 12, 4, 10, 4),
  image: image ?? _enAttente,
);

/// Le fil tel que les ecrans le posent : la source et l'annulation viennent
/// de `imagesDuFil`, donc du port de production.
class _FilDeProduction extends ConsumerWidget {
  const _FilDeProduction(this.messages);

  final List<MessageFil> messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ImagesDuFil images = imagesDuFil(ref, _fil);
    return FilDiscussion(
      messages: messages,
      textes: textesFilCommunication(),
      onEnvoyer: (String _) async {},
      images: images.source,
      onAnnulerImage: images.annuler,
      // L'appareil avance d'un jour : il ne juge jamais l'age d'un depot.
      horloge: () => DateTime.now().add(const Duration(days: 1)),
    );
  }
}

Future<void> _laisserCharger(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _attendreMoteur(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

void main() {
  late Uint8List png;
  late Uint8List autre;

  setUpAll(() async {
    png = await fabriquerPng(160, 100);
    autre = await fabriquerPng(40, 40);
  });

  group('point 2 : l\'age du depot vient de la base, par les providers de '
      'production', () {
    late List<String> rpc;
    late Object ageRendu;
    String? etatLu;

    MessagesMetierSupabase port() => MessagesMetierSupabase(
      (String f, Map<String, dynamic> p) async {
        rpc.add(f);
        if (f == 'message_image_lire_depot') {
          expect(p['p_image_id'], _imageId);
          final Object a = ageRendu;
          if (a is PostgrestException) throw a;
          return <String, dynamic>{'image_id': _imageId, 'age_s': a};
        }
        return <String, dynamic>{};
      },
      libelles: const LibellesCommunicationSlang(),
      fonctions: (String f, Map<String, dynamic> corps) async =>
          <String, dynamic>{'images': <Object>[]},
      lireDepot: (String id) async {
        rpc.add('lire_etat');
        final String? e = etatLu;
        return e == null ? null : (etat: e, creeLe: null);
      },
    );

    Future<void> monter(WidgetTester tester, {bool deSoi = true}) async {
      fixerVue(tester, const Size(390, 844));
      await tester.pumpWidget(
        hoteTheme(
          _FilDeProduction(<MessageFil>[_message(deSoi: deSoi)]),
          surcharges: <Override>[
            portMessagesMetierProvider.overrideWithValue(port()),
          ],
          defilant: false,
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    setUp(() {
      rpc = <String>[];
      etatLu = null;
    });

    testWidgets('la base dit 11 min : « n\'a pas abouti » et « Supprimer »', (
      WidgetTester tester,
    ) async {
      ageRendu = 660;
      await monter(tester);
      expect(rpc, contains('message_image_lire_depot'));
      expect(find.text(t.com.messages.images.envoiInabouti), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
    });

    testWidgets('la base dit 1 min : « pas encore arrivee » ; l\'age est '
        'relu a la borne, et la base qui la dit passee fait proposer '
        '« Supprimer »', (WidgetTester tester) async {
      ageRendu = 60;
      await monter(tester);
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
      final int lus = rpc.where((String f) => f.contains('depot')).length;
      ageRendu = 605;
      await tester.pump(const Duration(minutes: 9) + AppDelais.margeAgeDepot);
      await tester.pump();
      await tester.pump();
      expect(
        rpc.where((String f) => f.contains('depot')).length,
        lus + 1,
        reason: 'l\'age est relu a la base, jamais calcule sur l\'appareil',
      );
      expect(find.text(t.com.messages.images.envoiInabouti), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
    });

    testWidgets('la base ne rend plus le depot (plus d\'un jour) : l\'etat '
        'relu dit « en attente », « n\'a pas abouti » et « Supprimer »', (
      WidgetTester tester,
    ) async {
      ageRendu = const PostgrestException(
        message: 'ImageIntentionIndisponible',
        code: '42501',
      );
      etatLu = 'en_attente';
      await monter(tester);
      expect(rpc, contains('lire_etat'));
      expect(find.text(t.com.messages.images.envoiInabouti), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
    });

    // Revue adverse finale 2 du 04/12, point 5 : un depot confirme entre la
    // lecture du fil et celle de l'age n'est jamais lu comme abandonne.
    testWidgets('la base ne rend plus le depot parce qu\'il est confirme : '
        'jamais « n\'a pas abouti » ni « Supprimer »', (
      WidgetTester tester,
    ) async {
      ageRendu = const PostgrestException(
        message: 'ImageIntentionIndisponible',
        code: '42501',
      );
      etatLu = 'confirmee';
      await monter(tester);
      await tester.pump(const Duration(minutes: 30));
      expect(rpc, contains('lire_etat'));
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    testWidgets('etat illisible apres le refus : jamais l\'abandon', (
      WidgetTester tester,
    ) async {
      ageRendu = const PostgrestException(
        message: 'ImageIntentionIndisponible',
        code: '42501',
      );
      await monter(tester);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    testWidgets('message d\'un autre : l\'age du depot n\'est jamais lu', (
      WidgetTester tester,
    ) async {
      ageRendu = 660;
      await monter(tester, deSoi: false);
      await tester.pump(const Duration(minutes: 30));
      expect(rpc, isNot(contains('message_image_lire_depot')));
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    testWidgets('age illisible (panne de la base) : l\'attente seule, '
        'jamais l\'abandon', (WidgetTester tester) async {
      ageRendu = const PostgrestException(message: 'panne', code: '57014');
      await monter(tester);
      await tester.pump(const Duration(hours: 1));
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });
  });

  group('point 3 : « Supprimer » dans les 10 minutes', () {
    Future<_DepotsDifferes> envoyerPuisSupprimer(
      WidgetTester tester,
      List<Future<IssueAbandon> Function()> reponses, {
      Duration? age = const Duration(seconds: 90),
    }) async {
      simulerPluginCompression();
      fixerVue(tester, const Size(390, 844));
      final _DepotsDifferes source = _DepotsDifferes(reponses, age: age);
      Widget fil(List<MessageFil> messages) => hoteTheme(
        FilDiscussion(
          messages: messages,
          textes: textesFilCommunication(),
          onEnvoyer: (String _) async {},
          images: source,
          onEnvoyerImage:
              (String _, String _, ImagePrete _, ProgressionImage p) async {
                p.messageCree('srv-1');
                p.depotCree(_imageId);
                throw const EchecImage(RefusImage.envoiStockage);
              },
          choisirImage: (SourceImage _) async => png,
          deuxChoixPhoto: false,
        ),
        defilant: false,
      );
      await tester.pumpWidget(fil(const <MessageFil>[]));
      await tester.tap(find.byKey(FilDiscussion.cleImage));
      await _attendreMoteur(tester);
      await tester.pumpAndSettle();
      // Le serveur rend sa copie, encore « en attente » (com_fil_json la
      // rend a son auteur).
      await tester.pumpWidget(fil(<MessageFil>[_message(id: 'srv-1')]));
      await tester.pump();
      await choisirActionEchec(tester, t.com.messages.images.supprimerEchec);
      await tester.pump();
      return source;
    }

    Finder copieServeur() =>
        find.byKey(const ValueKey<String>('message-srv-1'));

    testWidgets('le serveur differe (depot_en_cours) : la copie du serveur '
        'reste masquee, l\'abandon repart a la borne et aboutit', (
      WidgetTester tester,
    ) async {
      final _DepotsDifferes source = await envoyerPuisSupprimer(
        tester,
        <Future<IssueAbandon> Function()>[
          () async => throw const EchecImage(RefusImage.depotEnCours),
          () async => IssueAbandon.abandonne,
        ],
      );
      expect(source.abandons, <String>[_imageId]);
      expect(copieServeur(), findsNothing);
      expect(find.text(t.com.messages.images.envoiAttente), findsNothing);
      expect(find.text(t.com.messages.images.abandonEnCours), findsNothing);
      // 90 s au serveur : la relance part 8 min 30 s (et la marge) plus tard.
      await tester.pump(const Duration(minutes: 8));
      expect(source.abandons.length, 1);
      expect(copieServeur(), findsNothing);
      await tester.pump(const Duration(seconds: 30) + AppDelais.margeAgeDepot);
      await tester.pump();
      await tester.pump();
      expect(source.abandons, <String>[_imageId, _imageId]);
      expect(copieServeur(), findsNothing);
    });

    testWidgets('age illisible : la relance part quand meme, une minute plus '
        'tard', (WidgetTester tester) async {
      final _DepotsDifferes source = await envoyerPuisSupprimer(
        tester,
        <Future<IssueAbandon> Function()>[
          () async => throw const EchecImage(RefusImage.depotEnCours),
          () async => IssueAbandon.abandonne,
        ],
        age: null,
      );
      expect(copieServeur(), findsNothing);
      await tester.pump(AppDelais.relectureAgeDepot);
      await tester.pump();
      expect(source.abandons.length, 2);
      expect(copieServeur(), findsNothing);
    });

    testWidgets('un echec vrai : la bulle revient avec sa phrase et '
        '« Supprimer »', (WidgetTester tester) async {
      await envoyerPuisSupprimer(tester, <Future<IssueAbandon> Function()>[
        () async => throw const EchecImage(RefusImage.stockageIndisponible),
      ]);
      expect(copieServeur(), findsOne);
      expect(find.text(t.com.messages.images.abandonServeur), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
    });

    testWidgets('l\'image a ete confirmee entre-temps : elle revient', (
      WidgetTester tester,
    ) async {
      await envoyerPuisSupprimer(tester, <Future<IssueAbandon> Function()>[
        () async => IssueAbandon.confirmee,
      ]);
      expect(copieServeur(), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });
  });

  group('point 4 : la liste des miniatures en echec', () {
    const ImageMessage confirmee = ImageMessage(
      id: _imageId,
      largeur: 800,
      hauteur: 600,
      couleurMoyenne: '#a1b2c3',
    );

    Widget fil(_ListeEnPanne source, List<Override> surcharges) => hoteTheme(
      ProviderScope(
        overrides: surcharges,
        child: FilDiscussion(
          messages: <MessageFil>[_message(id: 'm-photo', image: confirmee)],
          textes: textesFilCommunication(),
          onEnvoyer: (String _) async {},
          images: source,
        ),
      ),
      defilant: false,
    );

    testWidgets('la liste echoue : le secours du serveur est lance et peint, '
        'sans reflet sans fin', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final _ListeEnPanne source = _ListeEnPanne(png);
      await tester.pumpWidget(fil(source, const <Override>[]));
      await _laisserCharger(tester);
      expect(source.listes, 1);
      expect(source.secours, isNotEmpty);
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
      // Revue adverse finale 2 du 04/12, point 7 : l'image est vraiment
      // peinte, avec les octets du secours, et aucune phrase d'echec.
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
      expect(_imagePeinte(png), findsOne);
      expect(
        find.byWidgetPredicate((Widget w) => w is RawImage && w.image != null),
        findsOne,
        reason: 'les octets sont decodes et peints',
      );
    });

    // Contre-epreuve du point 7 : un secours qui rend d'autres octets ne
    // passe pas pour la photo attendue.
    testWidgets('contre-epreuve : d\'autres octets ne passent pas pour la '
        'photo', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final _ListeEnPanne source = _ListeEnPanne(autre);
      await tester.pumpWidget(fil(source, const <Override>[]));
      await _laisserCharger(tester);
      expect(_imagePeinte(png), findsNothing);
      expect(_imagePeinte(autre), findsOne);
    });

    testWidgets('la liste et les secours echouent : la phrase et '
        '« Reessayer », puis la liste est relue au retour du reseau', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      final _Reseau reseau = _Reseau();
      addTearDown(reseau.fermer);
      final _ListeEnPanne source = _ListeEnPanne(png, toutEchoue: true);
      await tester.pumpWidget(
        fil(source, <Override>[
          horsLigneProvider.overrideWith((Ref _) => reseau.horsLigne()),
        ]),
      );
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      expect(_imagePeinte(png), findsNothing);
      expect(find.text(t.commun.reessayer), findsOne);
      expect(source.listes, 1);
      reseau.etat(true);
      await _laisserCharger(tester);
      reseau.etat(false);
      await _laisserCharger(tester);
      expect(
        source.listes,
        2,
        reason: 'la liste est relue au retour du reseau',
      );
    });
  });

  // Revue adverse finale 2 du 04/12, point 1 : « Supprimer » pose d'abord
  // l'intention en base ; l'abandon par la fonction Edge n'est plus qu'une
  // acceleration.
  group('point 1 (revue 2) : l\'intention d\'abandon est posee en base', () {
    late List<String> appels;

    MessagesMetierSupabase port({
      required Object intention,
      Object? annuler,
      String? etatLu,
    }) => MessagesMetierSupabase(
      (String f, Map<String, dynamic> p) async {
        appels.add(f);
        if (f == 'message_image_poser_abandon') {
          expect(p['p_image_id'], _imageId);
          final Object i = intention;
          if (i is PostgrestException) throw i;
          return i;
        }
        return <String, dynamic>{};
      },
      libelles: const LibellesCommunicationSlang(),
      fonctions: (String f, Map<String, dynamic> corps) async {
        appels.add('edge:${corps['action']}');
        final Object? a = annuler;
        if (a is EchecImage) throw a;
        return (a as Map<String, dynamic>?) ??
            <String, dynamic>{'annule': true};
      },
      lireDepot: (String id) async =>
          etatLu == null ? null : (etat: etatLu, creeLe: null),
    );

    setUp(() => appels = <String>[]);

    const Map<String, dynamic> posee = <String, dynamic>{
      'image_id': _imageId,
      'etat': 'en_attente',
      'abandon_demande': true,
    };

    test('intention posee puis retrait accepte : abandonne, l\'intention '
        'part avant la fonction Edge', () async {
      final IssueAbandon issue = await port(intention: posee)
          .abandonnerDepotImage(_imageId);
      expect(issue, IssueAbandon.abandonne);
      expect(appels, <String>['message_image_poser_abandon', 'edge:annuler']);
    });

    test('revue 3, point 1 : la fonction Edge a pose l\'intention (depot '
        'recent) : abandonne, sans relecture', () async {
      final IssueAbandon issue = await port(
        intention: posee,
        annuler: <String, dynamic>{'annule': false, 'abandon_pose': true},
        etatLu: 'confirmee',
      ).abandonnerDepotImage(_imageId);
      expect(issue, IssueAbandon.abandonne);
      expect(appels, <String>['message_image_poser_abandon', 'edge:annuler']);
    });

    test('intention posee, retrait differe sous 10 min : depot_en_cours, le '
        'fil relancera (acceleration)', () async {
      await expectLater(
        port(
          intention: posee,
          annuler: const EchecImage(RefusImage.depotEnCours),
        ).abandonnerDepotImage(_imageId),
        throwsA(
          isA<EchecImage>().having(
            (EchecImage e) => e.refus,
            'refus',
            RefusImage.depotEnCours,
          ),
        ),
      );
    });

    test('intention posee, retrait en panne : abandonne quand meme (la purge '
        'retirera les objets)', () async {
      final IssueAbandon issue = await port(
        intention: posee,
        annuler: const EchecImage(RefusImage.stockageIndisponible),
      ).abandonnerDepotImage(_imageId);
      expect(issue, IssueAbandon.abandonne);
    });

    test(
      'l\'image etait confirmee : elle s\'affiche, rien n\'est retire',
      () async {
        final IssueAbandon issue = await port(
          intention: <String, dynamic>{
            'image_id': _imageId,
            'etat': 'confirmee',
            'abandon_demande': false,
          },
        ).abandonnerDepotImage(_imageId);
        expect(issue, IssueAbandon.confirmee);
        expect(appels, <String>['message_image_poser_abandon']);
      },
    );

    test('deja retiree : le message n\'est plus montre', () async {
      final IssueAbandon issue = await port(
        intention: <String, dynamic>{
          'image_id': _imageId,
          'etat': 'supprimee',
          'abandon_demande': true,
        },
      ).abandonnerDepotImage(_imageId);
      expect(issue, IssueAbandon.retiree);
      expect(appels, <String>['message_image_poser_abandon']);
    });

    test('intention refusee par la base : la cause vraie, jamais la '
        'connexion, et rien n\'est retire', () async {
      await expectLater(
        port(
          intention: const PostgrestException(
            message: 'ImageIntentionIndisponible',
            code: '42501',
          ),
        ).abandonnerDepotImage(_imageId),
        throwsA(
          isA<EchecImage>().having(
            (EchecImage e) => e.refus,
            'refus',
            RefusImage.depotIndisponible,
          ),
        ),
      );
      expect(appels, <String>['message_image_poser_abandon']);
    });

    test('sans la migration (fonction absente) : l\'abandon par la fonction '
        'Edge seul, comme avant', () async {
      final IssueAbandon issue = await port(
        intention: const PostgrestException(
          message: 'Could not find the function',
          code: 'PGRST202',
        ),
      ).abandonnerDepotImage(_imageId);
      expect(issue, IssueAbandon.abandonne);
      expect(appels, <String>['message_image_poser_abandon', 'edge:annuler']);
    });
  });
}

/// Une image peinte depuis les octets [octets] (jamais une adresse). La bulle
/// decode a sa taille (`cacheWidth`) : la `MemoryImage` est dans une
/// `ResizeImage`.
Finder _imagePeinte(Uint8List octets) => find.byWidgetPredicate((Widget w) {
  if (w is! Image) return false;
  ImageProvider<Object> p = w.image;
  if (p is ResizeImage) p = p.imageProvider;
  return p is MemoryImage && listEquals(p.bytes, octets);
});

/// Une source dont l'abandon repond, dans l'ordre, [reponses], et dont la
/// base rend [age] pour le depot.
class _DepotsDifferes implements SourceImagesFil, DepotsEnAttenteFil {
  _DepotsDifferes(this.reponses, {this.age});

  final List<Future<IssueAbandon> Function()> reponses;
  final Duration? age;
  final List<String> abandons = <String>[];

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async =>
      <String, AdresseImage>{};

  @override
  Future<AdresseImage?> image(String imageId) async => null;

  @override
  Future<Duration?> ageDepot(String imageId) async => age;

  @override
  Future<IssueAbandon> abandonnerDepot(String imageId) {
    abandons.add(imageId);
    final int i = abandons.length - 1;
    return reponses[i < reponses.length ? i : reponses.length - 1]();
  }
}

/// Une source dont la liste des miniatures echoue (refus du serveur) ; le
/// secours du serveur rend les octets, ou echoue aussi ([toutEchoue]).
class _ListeEnPanne implements SourceImagesFil, SecoursImagesFil {
  _ListeEnPanne(this.png, {this.toutEchoue = false});

  final Uint8List png;
  final bool toutEchoue;
  int listes = 0;
  final List<String> secours = <String>[];

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async {
    listes++;
    throw const EchecImage(RefusImage.stockageIndisponible);
  }

  @override
  Future<AdresseImage?> image(String imageId) async {
    if (toutEchoue) throw const EchecImage(RefusImage.stockageIndisponible);
    return null;
  }

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) async {
    secours.add(imageId);
    if (toutEchoue) throw const EchecImage(RefusImage.stockageIndisponible);
    return AdresseImage(
      url: 'octets:m:$imageId',
      expireLe: DateTime.utc(2099),
      octets: png,
    );
  }

  @override
  Future<AdresseImage?> octetsImage(String imageId) async {
    if (toutEchoue) throw const EchecImage(RefusImage.stockageIndisponible);
    return null;
  }

  @override
  AdresseImage? miniatureGardee(String imageId) => null;
}

/// Un reseau qui passe hors ligne puis revient, a la demande.
class _Reseau implements ServiceReseau {
  final StreamController<bool> _flux = StreamController<bool>.broadcast();
  bool _hors = false;

  void etat(bool hors) {
    _hors = hors;
    _flux.add(hors);
  }

  Future<void> fermer() => _flux.close();

  @override
  Stream<bool> horsLigne() async* {
    yield _hors;
    yield* _flux.stream;
  }
}
