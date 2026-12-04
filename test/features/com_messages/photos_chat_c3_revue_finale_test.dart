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

MessageFil _message({String id = 'm-attente', ImageMessage? image}) =>
    MessageFil(
      id: id,
      auteur: 'Vous',
      texte: '[image]',
      horodatage: '10:04',
      deSoi: true,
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

  setUpAll(() async {
    png = await fabriquerPng(160, 100);
  });

  group('point 2 : l\'age du depot vient de la base, par les providers de '
      'production', () {
    late List<String> rpc;
    late Object ageRendu;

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
    );

    Future<void> monter(WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      await tester.pumpWidget(
        hoteTheme(
          _FilDeProduction(<MessageFil>[_message()]),
          surcharges: <Override>[
            portMessagesMetierProvider.overrideWithValue(port()),
          ],
          defilant: false,
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    setUp(() => rpc = <String>[]);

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

    testWidgets('la base ne rend plus le depot (plus d\'un jour) : « n\'a '
        'pas abouti » et « Supprimer »', (WidgetTester tester) async {
      ageRendu = const PostgrestException(
        message: 'ImageIntentionIndisponible',
        code: '42501',
      );
      await monter(tester);
      expect(find.text(t.com.messages.images.envoiInabouti), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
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

    Finder copieServeur() => find.byKey(const ValueKey<String>('message-srv-1'));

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
      expect(find.text(t.commun.reessayer), findsOne);
      expect(source.listes, 1);
      reseau.etat(true);
      await _laisserCharger(tester);
      reseau.etat(false);
      await _laisserCharger(tester);
      expect(source.listes, 2, reason: 'la liste est relue au retour du reseau');
    });
  });
}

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
