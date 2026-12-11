// ENS-PAYS-1 (demande du directeur du 04/10/2026) : le composant du pays ;
// rien s'il n'est pas declare ; jamais deux lettres orphelines a la place d'un
// drapeau. Depuis la decision du 03/12/2026 (21 h 40), il ne s'ecrit plus sous
// les noms : seulement dans le detail d'un profil (pays du fuseau).
// ENS-DRAPEAU-1 (decision Q-5 du 05/10/2026) : le drapeau est une image
// embarquee, la meme sur toutes les plateformes, Windows compris.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/avatar_nom.dart';
import 'package:rewayah_academy/core/widgets/pays_enseignant.dart';
import 'package:rewayah_academy/features/profil_enseignant/declaration_choix.dart';

import '../../capture/outil_capture.dart';
import 'support_ens_pays1.dart';

Future<void> _monter(
  WidgetTester tester,
  EcranPays e, {
  Size taille = const Size(390, 844),
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hotePays(e, theme: theme, echelle: echelle, sens: sens),
  );
  await stabiliser(tester);
  // PROFILS-EFFET (12/11/2026) : la premiere apparition du contenu de
  // l'Accueil famille ne joue PAS de fondu (il ne joue qu'au changement de
  // profil) ; cette attente de `AppMouvement.fonduContenuProfil` est gardee par
  // prudence, duree tiree du jeton : si elle change, le test suit.
  await tester.pump(AppMouvement.fonduContenuProfil);
  await tester.pump(const Duration(milliseconds: 16));
  if (e.toucher != null) {
    await tester.tap(find.text(e.toucher!).first);
    await stabiliser(tester);
  }
}

/// Le chemin de l'image du drapeau a l'ecran (un seul attendu).
String? _imageDuDrapeau(WidgetTester tester) {
  final Iterable<Image> images = tester.widgetList<Image>(find.byType(Image));
  if (images.isEmpty) return null;
  final ImageProvider<Object> source = images.single.image;
  return source is AssetImage ? source.assetName : null;
}

/// Laisse le decodage des images se terminer (il tourne hors du temps
/// simule des tests), puis redessine.
Future<void> _chargerImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final Element e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
}

Widget _seul(Widget enfant, {TextDirection sens = TextDirection.ltr}) =>
    hoteCapture(
      Directionality(
        textDirection: sens,
        child: Scaffold(body: Center(child: enfant)),
      ),
    );

void main() {
  group('correspondance des pays', () {
    test('chacun des 19 pays de FORM-L8 a son code ISO', () {
      expect(paysProposes, hasLength(19));
      for (final PaysPropose p in paysProposes) {
        final String? code = codeIsoDuPays(p.nom);
        expect(code, isNotNull, reason: p.nom);
        expect(code, matches(RegExp(r'^[A-Z]{2}$')), reason: p.nom);
      }
      expect(codesIsoDesPays.keys.toSet(), <String>{
        for (final PaysPropose p in paysProposes) p.nom,
      });
      expect(codesIsoDesPays.values.toSet(), hasLength(19));
    });

    test('un pays ecrit dans « Autre » retrouve son code, ou n en a pas', () {
      expect(codeIsoDuPays('guinee'), 'GN');
      expect(codeIsoDuPays(' Cote d’Ivoire '), 'CI');
      expect(codeIsoDuPays('etats unis'), 'US');
      expect(codeIsoDuPays('ROYAUME UNI'), 'GB');
      expect(codeIsoDuPays('Comores'), isNull);
      expect(codeIsoDuPays(''), isNull);
      expect(codeIsoDuPays(null), isNull);
    });

    test('chacun des 19 pays a son image de drapeau dans le paquet', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final String code in codesIsoDesPays.values) {
        final ByteData png = await rootBundle.load(cheminDrapeau(code));
        // Signature PNG, puis largeur et hauteur de l'en-tete IHDR : 64 x 48.
        expect(png.getUint32(0), 0x89504E47, reason: code);
        expect(png.getUint32(16), 64, reason: code);
        expect(png.getUint32(20), 48, reason: code);
      }
    });
  });

  group('PaysEnseignant', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    testWidgets('non declare : rien, pas de « inconnu »', (
      WidgetTester tester,
    ) async {
      for (final String? vide in <String?>[null, '', '   ']) {
        await tester.pumpWidget(_seul(PaysEnseignant(pays: vide)));
        expect(find.byKey(PaysEnseignant.ligneKey), findsNothing);
        expect(find.byType(Text), findsNothing);
        expect(find.byType(Image), findsNothing);
      }
      await tester.pumpWidget(
        _seul(
          const AvatarNom.enLigne(prenom: 'Khadija', nom: 'Sayyida Khadija'),
        ),
      );
      expect(find.byKey(PaysEnseignant.ligneKey), findsNothing);
    });

    // DRAPEAUX (decision du directeur du 03/12/2026, 21 h 40) : l'avatar
    // n'ecrit plus jamais de pays ni de drapeau sous le nom.
    testWidgets('AvatarNom n ecrit aucun pays, aucun drapeau', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _seul(const AvatarNom.enLigne(prenom: 'Oumar', nom: 'Sayyid Oumar')),
      );
      expect(find.byType(PaysEnseignant), findsNothing);
      expect(find.byType(Image), findsNothing);
      await tester.pumpWidget(_seul(const AvatarNom.vertical(prenom: 'Oumar')));
      expect(find.byType(PaysEnseignant), findsNothing);
      expect(find.byType(Image), findsNothing);
    });

    // ENS-DRAPEAU-1 : un seul rendu, l'image embarquee, sur TOUTES les
    // plateformes ; Windows (ou les drapeaux emoji ne s'affichent pas) en tete.
    for (final TargetPlatform plateforme in <TargetPlatform>[
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.fuchsia,
    ]) {
      testWidgets('${plateforme.name} : l image du drapeau precede le nom, '
          'jamais de lettres regionales', (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = plateforme;
        await tester.pumpWidget(_seul(const PaysEnseignant(pays: 'Guinée')));
        await _chargerImages(tester);
        expect(find.text('Guinée', findRichText: true), findsOneWidget);
        expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
        expect(_imageDuDrapeau(tester), 'assets/flags/gn.png');
        // L'image est decodee et peinte (pas le repli vide de errorBuilder).
        final RawImage peinte = tester.widget<RawImage>(find.byType(RawImage));
        expect(peinte.image, isNotNull);
        expect(peinte.image!.width, 64);
        expect(
          tester.getCenter(find.byKey(PaysEnseignant.drapeauKey)).dx,
          lessThan(tester.getCenter(find.text('Guinée')).dx),
        );
        expect(
          find.textContaining(
            RegExp('[\u{1F1E6}-\u{1F1FF}]', unicode: true),
            findRichText: true,
          ),
          findsNothing,
        );
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('taille alignee sur la ligne : hauteur du corps, 4:3, '
        'agrandie avec le texte', (WidgetTester tester) async {
      for (final double echelle in <double>[1, 2]) {
        await tester.pumpWidget(
          hoteCapture(
            const Scaffold(
              body: Center(child: PaysEnseignant(pays: 'Mali')),
            ),
            echelleTexte: echelle,
          ),
        );
        final BuildContext ctx = tester.element(find.byType(PaysEnseignant));
        final double corps =
            Theme.of(ctx).textTheme.bodySmall!.fontSize! * echelle;
        final Size image = tester.getSize(find.byType(Image));
        expect(image.height, moreOrLessEquals(corps), reason: 'x$echelle');
        expect(image.width, moreOrLessEquals(corps * 4 / 3));
        // Le drapeau ne depasse pas la hauteur de la ligne de texte.
        final Size texte = tester.getSize(find.text('Mali'));
        expect(image.height, lessThanOrEqualTo(texte.height));
        // Et il est centre sur elle.
        expect(
          tester.getCenter(find.byType(Image)).dy,
          moreOrLessEquals(tester.getCenter(find.text('Mali')).dy, epsilon: 1),
        );
      }
    });

    testWidgets('en arabe, le drapeau passe de l autre cote', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _seul(const PaysEnseignant(pays: 'Guinée'), sens: TextDirection.rtl),
      );
      expect(
        tester.getCenter(find.byKey(PaysEnseignant.drapeauKey)).dx,
        greaterThan(tester.getCenter(find.text('Guinée')).dx),
      );
    });

    testWidgets('pays ecrit a la main mais reconnu : son drapeau', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _seul(const PaysEnseignant(pays: 'cote d’ivoire')),
      );
      expect(_imageDuDrapeau(tester), 'assets/flags/ci.png');
    });

    testWidgets('pays sans image (hors liste) : le nom seul, rien d autre', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await tester.pumpWidget(_seul(const PaysEnseignant(pays: 'Comores')));
      expect(find.text('Comores', findRichText: true), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsNothing);
      expect(find.byType(Image), findsNothing);
      // Aucun autre texte que le nom (ni code, ni lettres).
      expect(find.byType(Text), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('le lecteur d ecran lit « Pays : Guinée », l image est '
        'decorative', (WidgetTester tester) async {
      final SemanticsHandle h = tester.ensureSemantics();
      await tester.pumpWidget(_seul(const PaysEnseignant(pays: 'Guinée')));
      await _chargerImages(tester);
      expect(find.bySemanticsLabel('Pays\u00A0: Guinée'), findsOneWidget);
      final Image image = tester.widget<Image>(find.byType(Image));
      expect(image.excludeFromSemantics, isTrue);
      final SemanticsNode noeud = tester.getSemantics(
        find.byKey(PaysEnseignant.ligneKey),
      );
      expect(noeud.label, 'Pays\u00A0: Guinée');
      // Le noeud du pays n'a aucun enfant : l'image n'en ajoute pas.
      int enfants = 0;
      noeud.visitChildren((SemanticsNode _) {
        enfants++;
        return true;
      });
      expect(enfants, 0);
      h.dispose();
    });
  });

  // DRAPEAUX (decision du directeur du 03/12/2026, 21 h 40) : « aucun
  // drapeau sur un avatar, nulle part » ; le pays du fuseau et son drapeau
  // seulement dans le detail d'un profil. Les ecrans ou ENS-PAYS-1 ecrivait le
  // pays declare sous le nom de l'enseignant n'ecrivent plus rien : la donnee
  // reste au serveur, l'affichage s'en va.
  group('plus aucun pays sous le nom, sur chaque carte recensee', () {
    for (final EcranPays e in ecransPays()) {
      testWidgets('${e.role} / ${e.nom} : ni pays ni drapeau sous le nom', (
        WidgetTester tester,
      ) async {
        await _monter(tester, e);
        tester.takeException();
        expect(find.byType(PaysEnseignant), findsNothing, reason: e.nom);
        expect(find.byKey(PaysEnseignant.drapeauKey), findsNothing);
        final Iterable<Image> drapeaux = tester
            .widgetList<Image>(find.byType(Image))
            .where(
              (Image i) =>
                  i.image is AssetImage &&
                  (i.image as AssetImage).assetName.startsWith('assets/flags/'),
            );
        expect(drapeaux, isEmpty, reason: '${e.nom} : aucun drapeau');
      });
    }
  });
}
