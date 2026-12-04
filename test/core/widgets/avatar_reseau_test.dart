// FLUIDITE-4 (directeur, 03/12/2026, video de son telephone, carte
// « A regarder ») : l'avatar passait par un cercle vide avant sa photo.
//
// Revue adverse de #829 (pilote, 04/12/2026) : ce test passe par le VRAI
// chemin de l'application, `urlSignee` puis `NetworkImage`, avec un serveur
// HTTP local qui envoie la photo en morceaux, lentement (des
// `ImageChunkEvent`, comme sur le telephone). A aucune image le cercle n'est
// vide : on voit les initiales, ou la photo.
//
// Il n'utilise que l'API publique d'AvatarTile qui existe aussi sur `main`
// (`prenom`, `urlSignee`) : on peut le rejouer contre l'ancien composant
// (contre-epreuve, voir la PR 829).

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';

import '../../support/harnais.dart';

/// Envoie [png] en trois morceaux, 120 ms entre chacun : le telephone sur un
/// reseau lent.
void Function(HttpRequest) _servirEnMorceaux(Uint8List png) =>
    (HttpRequest requete) async {
      // Sans connexion gardee ouverte : le client HTTP ne laisse aucune
      // minuterie d'inactivite derriere lui.
      requete.response.persistentConnection = false;
      requete.response.contentLength = png.length;
      requete.response.headers.contentType = ContentType('image', 'png');
      final int tiers = png.length ~/ 3;
      for (final (int debut, int fin) in <(int, int)>[
        (0, tiers),
        (tiers, 2 * tiers),
        (2 * tiers, png.length),
      ]) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        requete.response.add(png.sublist(debut, fin));
        await requete.response.flush();
      }
      await requete.response.close();
    };

void main() {
  testWidgets(
    'reseau reel, photo envoyee en morceaux : a chaque image, les initiales '
    'ou la photo ; jamais un cercle vide',
    (WidgetTester tester) async {
      // Le binding de test remplace le client HTTP par un faux qui repond
      // 400 : ici, le vrai client parle a un serveur local.
      final HttpOverrides? fauxHttp = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = fauxHttp);

      final Uint8List png = (await tester.runAsync(() async {
        final ui.Image image = await createTestImage(width: 16, height: 16);
        final ByteData? octets = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        return octets!.buffer.asUint8List();
      }))!;
      // Le serveur vit dans le vrai temps (`runAsync`), hors du temps simule
      // du test : ses attentes sont de vraies attentes.
      final HttpServer serveur = (await tester.runAsync(() async {
        final HttpServer s = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        s.listen(_servirEnMorceaux(png));
        return s;
      }))!;
      addTearDown(() => serveur.close(force: true));
      final String url =
          'http://127.0.0.1:${serveur.port}/photos/eleve-12.jpg'
          '?X-Amz-Signature=aa&X-Amz-Expires=300';
      await tester.pumpWidget(
        hote(
          Center(
            child: AvatarTile(prenom: 'Amina Mansour', urlSignee: url),
          ),
        ),
      );

      final List<String> journal = <String>[];
      bool photoPleine = false;
      for (int i = 0; i < 60 && !photoPleine; i++) {
        final bool initiales = find.text('AM').evaluate().isNotEmpty;
        final bool peinte = tester
            .widgetList<RawImage>(find.byType(RawImage))
            .any((RawImage r) => r.image != null);
        journal.add('image $i : initiales $initiales, photo $peinte');
        expect(
          initiales || peinte,
          isTrue,
          reason: 'cercle vide a l image $i\n  ${journal.join('\n  ')}',
        );
        photoPleine = peinte && !initiales;
        // Le reseau et le decodage avancent en vrai temps ; puis une image.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      debugPrint('FLUIDITE-4 reseau :\n  ${journal.join('\n  ')}');
      expect(
        tester
            .widgetList<RawImage>(find.byType(RawImage))
            .any((RawImage r) => r.image != null),
        isTrue,
        reason: 'la photo n est jamais arrivee',
      );
    },
  );
}
