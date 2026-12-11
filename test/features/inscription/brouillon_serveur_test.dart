// R-03 : les reponses de l'inscription gardees cote serveur.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/features/inscription/brouillon_inscription.dart';
import 'package:rewayah_academy/features/inscription/brouillon_persistant.dart';
import 'package:rewayah_academy/features/inscription/brouillon_serveur.dart';

class _Faux implements PortBrouillonServeur {
  _Faux([this.garde]);
  BrouillonInscription? garde;
  int ecritures = 0;
  @override
  Future<void> ecrire(BrouillonInscription b) async {
    ecritures++;
    garde = brouillonVide(b) ? null : b;
  }

  @override
  Future<BrouillonInscription?> lire() async => garde;
}

ProviderContainer _conteneur(PortBrouillonServeur port) {
  final ProviderContainer c = ProviderContainer(
    overrides: <Override>[portBrouillonServeurProvider.overrideWithValue(port)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('une saisie part vers le serveur, le profil cree l\'efface', () async {
    final _Faux port = _Faux();
    final ProviderContainer c = _conteneur(port);
    c.read(brouillonInscriptionProvider.notifier)
      ..choisirUsage(UsageInscription.moi)
      ..saisirIdentite(prenom: 'Amina', nom: 'Diallo');
    await Future<void>.delayed(Duration.zero);
    expect(port.garde?.prenom, 'Amina');
    c.read(brouillonInscriptionProvider.notifier).noterProfilCree();
    await Future<void>.delayed(Duration.zero);
    expect(port.garde, isNull);
  });

  test(
    'sans rien sur l\'appareil, on reprend les reponses du serveur',
    () async {
      final _Faux port = _Faux(
        const BrouillonInscription(
          usage: UsageInscription.moi,
          prenom: 'Amina',
          nom: 'Diallo',
        ),
      );
      final ProviderContainer c = _conteneur(port);
      expect(c.read(brouillonInscriptionProvider).prenom, isEmpty);
      await Future<void>.delayed(Duration.zero);
      final BrouillonInscription b = c.read(brouillonInscriptionProvider);
      expect(b.usage, UsageInscription.moi);
      expect(b.prenom, 'Amina');
    },
  );

  test('le brouillon relu du JSON ignore un contenu vide ou etranger', () {
    expect(brouillonDepuisJson(null), isNull);
    expect(brouillonDepuisJson(<String, Object?>{'usage': 'inconnu'}), isNull);
    expect(
      brouillonDepuisJson(<String, Object?>{'prenom': 'Amina'})?.prenom,
      'Amina',
    );
  });
}
