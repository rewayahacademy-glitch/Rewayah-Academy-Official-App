// L'application installee sur Android demande au telephone ce que le navigateur
// faisait sur le web (directeur, 23/12/2026 : « l'app installee n'ouvre pas
// whatsapp, contrairement a la PWA ») : ouvrir un lien, garder l'ecran allume,
// partager une image, dire le fuseau. Ici, ce que Dart demande et ce qu'il fait
// d'un refus ; ce que `MainActivity.kt` en fait se prouve sur un telephone.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/candidature/fuseau_appareil_memoire.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet_memoire.dart';
import 'package:rewayah_academy/core/partage_offre/partage_appareil_memoire.dart';
import 'package:rewayah_academy/core/partage_offre/port_partage_offre.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ouvreur_onglet_memoire.dart';
import 'package:rewayah_academy/core/telephone/telephone_android.dart';
import 'package:rewayah_academy/core/video/ecran_eveille.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final TestDefaultBinaryMessenger messager =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final List<MethodCall> demandes = <MethodCall>[];
  final List<String> copies = <String>[];
  late Object? Function(MethodCall) telephone;

  setUp(() {
    demandes.clear();
    copies.clear();
    telephone = (MethodCall _) => true;
    TelephoneAndroid.pourEssai = true;
    messager
      ..setMockMethodCallHandler(TelephoneAndroid.canal, (MethodCall a) async {
        demandes.add(a);
        return telephone(a);
      })
      ..setMockMethodCallHandler(SystemChannels.platform, (MethodCall a) async {
        if (a.method == 'Clipboard.setData') {
          copies.add((a.arguments as Map<Object?, Object?>)['text']! as String);
        }
        return null;
      });
  });
  tearDown(() {
    TelephoneAndroid.pourEssai = null;
    messager
      ..setMockMethodCallHandler(TelephoneAndroid.canal, null)
      ..setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> ouvrirConversation({bool professionnel = true}) async {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        systemeAppareilProvider.overrideWithValue(SystemeAppareil.android),
      ],
    );
    addTearDown(c.dispose);
    await c.read(ouvreurWhatsappProvider)(
      '+224 620 00 00 00',
      texte: 'Assalamou alaykum',
      professionnel: professionnel,
    );
  }

  test('WhatsApp : le telephone recoit la meme adresse que le navigateur, et '
      "rien n'est copie", () async {
    await ouvrirConversation();
    expect(demandes.single.method, 'ouvrir');
    final String adresse = demandes.single.arguments as String;
    expect(adresse, startsWith('intent://send/?phone=224620000000&text='));
    expect(adresse, contains('scheme=whatsapp;'));
    expect(adresse, contains('package=$paquetWhatsappBusiness;'));
    expect(adresse, contains('S.browser_fallback_url=https%3A%2F%2Fwa.me'));
    expect(copies, isEmpty);
  });

  test(
    "WhatsApp d'une famille : Android choisit, aucun paquet impose",
    () async {
      await ouvrirConversation(professionnel: false);
      expect(demandes.single.arguments, isNot(contains('package=')));
    },
  );

  test("WhatsApp : si rien ne s'ouvre, le lien wa.me est copie", () async {
    telephone = (MethodCall _) => false;
    await ouvrirConversation();
    expect(copies.last, startsWith('https://wa.me/224620000000'));
  });

  test("un lien s'ouvre ; refuse, il est copie", () async {
    final Uri lien = Uri.parse('https://exemple.test/piece.pdf');
    expect(await ouvrirDansUnOnglet(lien), isTrue);
    expect(copies, isEmpty);
    telephone = (MethodCall _) => throw PlatformException(code: 'panne');
    expect(await ouvrirDansUnOnglet(lien), isFalse);
    expect(copies.single, lien.toString());
  });

  test('« Ouvrir » est propose sur Android, pas ailleurs hors du web', () {
    expect(ouvreurOngletNatif(), isNotNull);
    expect(ouvreurOngletNatif()!(Uri.parse('https://exemple.test')), isTrue);
    TelephoneAndroid.pourEssai = false;
    expect(ouvreurOngletNatif(), isNull);
    expect(partageAppareil().niveau, NiveauPartage.aucun);
  });

  test(
    "pendant un cours, l'ecran reste allume ; apres, il est rendu",
    () async {
      final EcranEveille ecran = EcranEveille.dePlateforme()..tenir();
      await pumpEventQueue();
      expect(ecran.actif, isTrue);
      ecran.rendre();
      await pumpEventQueue();
      expect(demandes.map((MethodCall a) => (a.method, a.arguments)), <Object>[
        ('garderAllume', true),
        ('garderAllume', false),
      ]);
    },
  );

  test("le partage emporte l'image, le texte et le lien", () async {
    final PortPartageOffre port = partageAppareil();
    Future<IssuePartage> partager() => port.partager(
      png: Uint8List.fromList(<int>[1, 2, 3]),
      nomFichier: 'carte.png',
      titre: 'Rewayah Academy',
      texte: 'Une phrase.',
      lien: Uri.parse('https://exemple.test/fr'),
    );
    expect(port.niveau, NiveauPartage.image);
    expect(await partager(), IssuePartage.partage);
    final Map<Object?, Object?> envoi =
        demandes.single.arguments as Map<Object?, Object?>;
    expect(envoi['nom'], 'carte.png');
    expect(envoi['texte'], 'Une phrase.\nhttps://exemple.test/fr');
    expect(envoi['png'], <int>[1, 2, 3]);
    telephone = (MethodCall _) => false;
    await expectLater(partager(), throwsA(isA<PartageImpossible>()));
  });

  test("le fuseau du telephone est lu au demarrage ; un decalage n'en est pas "
      'un', () async {
    telephone = (MethodCall _) => 'Africa/Conakry';
    await chargerFuseauAppareil();
    expect(fuseauIanaAppareil(), 'Africa/Conakry');
    telephone = (MethodCall _) => 'GMT+03:00';
    await chargerFuseauAppareil();
    expect(fuseauIanaAppareil(), isNull);
  });

  test('Kotlin et Dart portent les memes noms', () {
    const String racine = 'android/app/src/main';
    final String kotlin = File(
      '$racine/kotlin/com/rewayahacademy/rewayah_academy/MainActivity.kt',
    ).readAsStringSync();
    final String manifeste = File('$racine/AndroidManifest.xml')
        .readAsStringSync();
    expect(kotlin, contains('"${TelephoneAndroid.canal.name}"'));
    for (final String geste in <String>[
      'ouvrir',
      'garderAllume',
      'fuseau',
      'partager',
    ]) {
      expect(kotlin, contains('"$geste" ->'));
    }
    expect(kotlin, contains(r'"$packageName.partage"'));
    expect(manifeste, contains(r'"${applicationId}.partage"'));
    expect(manifeste, contains('android:name="$paquetWhatsappBusiness"'));
  });
}
