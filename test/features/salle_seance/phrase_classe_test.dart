// « Ecrire a la classe » : l'enseignant envoie, tous lisent, personne ne repond.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/mouvement/mouvement.dart';
import 'package:rewayah_academy/core/phrase_classe/port_phrase_classe.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle_seance/phrase_classe.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../../support/harnais.dart';
import '../../support/salle_chrono.dart';
import '../../support/scene_salle.dart' show commandesVisibles, ramenerCommandes;
import 'changer_camera_2_test.dart' show ouvrirMenuPlus;

class _Port implements PortPhraseClasse {
  _Port({this.peutEcrire = false});

  PhraseClasse? phrase;
  final bool peutEcrire;
  Object? echec;
  final List<({String texte, String cle})> envois =
      <({String texte, String cle})>[];
  int lectures = 0;

  EtatPhraseClasse get _etat =>
      EtatPhraseClasse(phrase: phrase, peutEcrire: peutEcrire);

  void poser(String texte) => phrase = PhraseClasse(
    id: 'p-$texte',
    texte: texte,
    envoyeeLe: DateTime.utc(2026, 12, 23, 14, 32),
  );

  @override
  Future<EtatPhraseClasse> lire(String seanceId) async {
    lectures++;
    return _etat;
  }

  @override
  Future<EtatPhraseClasse> envoyer(
    String seanceId, {
    required String texte,
    required String cle,
  }) async {
    envois.add((texte: texte, cle: cle));
    if (echec case final Object e) {
      // ignore: only_throw_errors, l'essai choisit l'echec.
      throw e;
    }
    poser(texte);
    return _etat;
  }

  @override
  Future<EtatPhraseClasse> retirer(String seanceId, String phraseId) async {
    if (echec case final Object e) {
      // ignore: only_throw_errors, l'essai choisit l'echec.
      throw e;
    }
    if (phrase?.id == phraseId) phrase = null;
    return _etat;
  }
}

const ValueKey<String> _bouton = ValueKey<String>('bouton-ecrire-classe');

Future<FauxMoteurSalle> _salle(
  WidgetTester tester,
  _Port port, {
  String role = 'teacher',
  Size taille = const Size(390, 844),
  double echelle = 1,
}) async {
  final FauxMoteurSalle moteur = await monterSalleChrono(
    tester,
    role: role,
    taille: taille,
    echelleTexte: echelle,
    autres: <Override>[portPhraseClasseProvider.overrideWithValue(port)],
  );
  await tester.pumpAndSettle();
  return moteur;
}

/// Ouvre « Plus », puis la feuille.
Future<void> _ouvrirFeuille(WidgetTester tester) async {
  await ouvrirMenuPlus(tester);
  await tester.tap(find.byKey(_bouton));
  await tester.pumpAndSettle();
}

Finder _texte(String s) => find.text('\u2068$s\u2069');

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('telephone : « Plus », une phrase prete, l envoi, la bande', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(peutEcrire: true);
    final FauxMoteurSalle moteur = await _salle(tester, port);
    expect(find.byKey(BandePhraseClasse.cle), findsNothing);
    await _ouvrirFeuille(tester);
    await tester.tap(find.text('Répétez après moi.'));
    await tester.pump();
    await tester.tap(find.byKey(FeuilleEcrireALaClasse.cleEnvoyer));
    await tester.pumpAndSettle();
    expect(port.envois.single.texte, 'Répétez après moi.');
    expect(find.byKey(FeuilleEcrireALaClasse.cleChamp), findsNothing);
    expect(_texte('Répétez après moi.'), findsOneWidget);
    expect(find.byKey(BandePhraseClasse.cleRetirer), findsOneWidget);
    // Le canal de la salle ne porte jamais le texte.
    final PaquetDonnees signal = moteur.donneesPubliees.singleWhere(
      (PaquetDonnees p) => p.sujet == sujetPhraseClasse,
    );
    expect(signal.charge, isEmpty);
    await tester.tap(find.byKey(BandePhraseClasse.cleRetirer));
    await tester.pumpAndSettle();
    expect(find.byKey(BandePhraseClasse.cle), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'l envoi echoue : le texte reste, le second essai a la meme cle',
    (WidgetTester tester) async {
      final _Port port = _Port(peutEcrire: true)..echec = StateError('coupure');
      await _salle(tester, port);
      await _ouvrirFeuille(tester);
      await tester.enterText(
        find.byKey(FeuilleEcrireALaClasse.cleChamp),
        'Bonjour à tous',
      );
      await tester.pump();
      final Finder envoyer = find.byKey(FeuilleEcrireALaClasse.cleEnvoyer);
      await tester.tap(envoyer);
      await tester.pumpAndSettle();
      expect(find.text(t.salle.phraseClasse.echec), findsOneWidget);
      expect(find.text('Bonjour à tous'), findsOneWidget);
      port.echec = null;
      await tester.tap(envoyer);
      await tester.pumpAndSettle();
      expect(port.envois, hasLength(2));
      expect(port.envois.first.cle, port.envois.last.cle);
      expect(find.byKey(FeuilleEcrireALaClasse.cleChamp), findsNothing);
      expect(_texte('Bonjour à tous'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('la seance finit, feuille ouverte : on le dit, on ne propose pas '
      'de reessayer', (WidgetTester tester) async {
    final _Port port = _Port(peutEcrire: true)..echec = const SeanceFermee();
    await _salle(tester, port);
    await _ouvrirFeuille(tester);
    await tester.enterText(
      find.byKey(FeuilleEcrireALaClasse.cleChamp),
      'Bonjour à tous',
    );
    await tester.pump();
    await tester.tap(find.byKey(FeuilleEcrireALaClasse.cleEnvoyer));
    await tester.pumpAndSettle();
    expect(find.text(t.salle.phraseClasse.seanceFinie), findsOneWidget);
    expect(find.text(t.salle.phraseClasse.echec), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('arabe vocalise : la longueur est celle du serveur', (
    WidgetTester tester,
  ) async {
    // 121 lettres portant chacune sa voyelle : 242 caracteres pour le serveur.
    final String vocalise = 'بَ' * 121;
    expect(vocalise.characters.length, 121);
    expect(longueurServeur(vocalise), 242);
    final _Port port = _Port(peutEcrire: true);
    await _salle(tester, port);
    await _ouvrirFeuille(tester);
    await tester.enterText(
      find.byKey(FeuilleEcrireALaClasse.cleChamp),
      vocalise,
    );
    await tester.pump();
    await tester.tap(find.byKey(FeuilleEcrireALaClasse.cleEnvoyer));
    await tester.pump();
    expect(port.envois, isEmpty);
    expect(find.text(t.salle.phraseClasse.tropLongue(max: 200)), findsWidgets);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('trop longue ou vide : rien ne part', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(peutEcrire: true);
    await _salle(tester, port);
    await _ouvrirFeuille(tester);
    final Finder envoyer = find.byKey(FeuilleEcrireALaClasse.cleEnvoyer);
    await tester.tap(envoyer);
    await tester.pump();
    expect(find.text(t.salle.phraseClasse.vide), findsOneWidget);
    await tester.enterText(
      find.byKey(FeuilleEcrireALaClasse.cleChamp),
      'a' * 201,
    );
    await tester.pump();
    await tester.tap(envoyer);
    await tester.pump();
    expect(port.envois, isEmpty);
    expect(find.text(t.salle.phraseClasse.tropLongue(max: 200)), findsWidgets);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('« Plus » touche barre cachee : la barre revient et reste, le toucher '
      'suivant ouvre le menu', (
    WidgetTester tester,
  ) async {
    await _salle(tester, _Port(peutEcrire: true));
    if (!commandesVisibles(tester)) {
      await ramenerCommandes(tester, const Offset(10, 120));
    }
    final Finder plus = find.byKey(TelephonePleinEcran.cleCommandesToucher);
    final Offset ou = tester.getCenter(plus);
    // La barre s'efface au delai, tout a fait.
    for (int i = 0; i < 60 && commandesVisibles(tester); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(Mouvement.moyen * 2);
    expect(commandesVisibles(tester), isFalse);
    await tester.tapAt(ou);
    await tester.pump();
    await tester.pump(AppMouvement.masquageSalle ~/ 4);
    expect(commandesVisibles(tester), isTrue);
    expect(find.byKey(TiroirCommandesTelephone.cle), findsNothing);
    await tester.tapAt(ou);
    await tester.pumpAndSettle();
    expect(find.byKey(_bouton), findsOneWidget);
    // Le menu ouvert retient la barre, bien au-dela du delai.
    await tester.pump(AppMouvement.masquageSalle * 3);
    expect(commandesVisibles(tester), isTrue);
    expect(find.byKey(_bouton), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('ordinateur : le bouton est dans le groupe de la classe', (
    WidgetTester tester,
  ) async {
    await _salle(
      tester,
      _Port(peutEcrire: true),
      taille: const Size(1440, 900),
    );
    expect(find.byKey(_bouton), findsOneWidget);
    await tester.tap(find.byKey(_bouton));
    await tester.pumpAndSettle();
    expect(find.byKey(FeuilleEcrireALaClasse.cleChamp), findsOneWidget);
  });

  testWidgets('le serveur n ouvre pas l ecriture : aucun bouton', (
    WidgetTester tester,
  ) async {
    await _salle(tester, _Port(), taille: const Size(1440, 900));
    expect(find.byKey(_bouton), findsNothing);
  });

  for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
    testWidgets('l eleve lit, sans repondre ni retirer ($taille)', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port()..poser('Ouvrez la page 42.');
      await _salle(tester, port, role: 'student', taille: taille);
      expect(_texte('Ouvrez la page 42.'), findsOneWidget);
      expect(find.byKey(BandePhraseClasse.cleRetirer), findsNothing);
      expect(find.byKey(_bouton), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 px, texte x2 : rien ne deborde', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(peutEcrire: true)
      ..poser('Ouvrez la page 42 et lisez les trois premiers versets.');
    await _salle(tester, port, taille: const Size(320, 640), echelle: 2);
    expect(find.byKey(BandePhraseClasse.cle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
