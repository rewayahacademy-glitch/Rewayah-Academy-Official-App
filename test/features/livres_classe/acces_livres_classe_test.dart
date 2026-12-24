// Qui voit un livre de classe : la reponse du serveur vaut pour un compte et
// tant qu'un ecran la regarde. Un autre compte sur le meme appareil la
// redemande ; rien du compte d'avant ne lui ouvre un livre (relecture du
// pilote, 24/12/2026).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/livres_en_salle.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/preferences_mushaf.dart'
    show stockageMushafProvider;

import '../../teaching_core/b/faux/faux_ports_b.dart' show ressource;

class _SourcePilotee implements SourceSession {
  _SourcePilotee(this.flux);

  final StreamController<SessionState> flux;

  @override
  Stream<SessionState> etats() => flux.stream;

  @override
  Future<void> rafraichir() async {}
}

/// Le serveur : les livres du compte connecte, ou une panne.
class _Serveur extends CatalogueLocal {
  _Serveur() : super(ressources: const <LibraryResource>[]);

  final Map<String, Set<LivreClasse>> livres = <String, Set<LivreClasse>>{};
  String compte = '';
  bool panne = false;
  int demandes = 0;

  @override
  Future<LibraryResource?> parId(String id) async {
    demandes++;
    if (panne) throw StateError('reseau');
    final Set<LivreClasse> siens = livres[compte] ?? const <LivreClasse>{};
    return siens.contains(LivreClasse.deRessource(id))
        ? ressource(id: id, titre: id)
        : null;
  }
}

void main() {
  late StreamController<SessionState> flux;
  late _Serveur serveur;
  late StockagePreferencesMemoire appareil;
  late ProviderContainer conteneur;

  Future<void> connecter(String? profil) async {
    serveur.compte = profil ?? '';
    flux.add(
      profil == null
          ? const SessionState.deconnecte()
          : SessionState(resolue: true, profileId: profil),
    );
    await pumpEventQueue();
  }

  setUp(() {
    flux = StreamController<SessionState>.broadcast();
    serveur = _Serveur()
      ..livres['compte-a'] = LivreClasse.values.toSet()
      ..livres['compte-b'] = <LivreClasse>{LivreClasse.coran};
    appareil = StockagePreferencesMemoire();
    conteneur = ProviderContainer(
      overrides: [
        sourceSessionProvider.overrideWithValue(_SourcePilotee(flux)),
        portCatalogueProvider.overrideWithValue(serveur),
        stockageMushafProvider.overrideWithValue(appareil),
      ],
    );
    conteneur.listen(sessionProvider, (_, _) {});
  });

  tearDown(() async {
    conteneur.dispose();
    await flux.close();
  });

  test('un autre compte sur le meme appareil redemande au serveur, meme quand '
      'un ecran regardait encore', () async {
    await connecter('compte-a');
    conteneur
      ..listen(accesLivreClasseProvider(LivreClasse.priere), (_, _) {})
      ..listen(livresOuvertsProvider, (_, _) {});
    expect(
      await conteneur.read(accesLivreClasseProvider(LivreClasse.priere).future),
      isTrue,
    );
    expect(
      await conteneur.read(livresOuvertsProvider.future),
      LivreClasse.values,
    );

    await connecter('compte-b');
    expect(
      await conteneur.read(accesLivreClasseProvider(LivreClasse.priere).future),
      isFalse,
    );
    expect(await conteneur.read(livresOuvertsProvider.future), <LivreClasse>[
      LivreClasse.coran,
    ]);
  });

  test('une deconnexion entre les deux ne laisse rien non plus', () async {
    await connecter('compte-a');
    conteneur.listen(accesLivreClasseProvider(LivreClasse.priere), (_, _) {});
    await conteneur.read(accesLivreClasseProvider(LivreClasse.priere).future);
    await connecter(null);
    await connecter('compte-b');
    expect(
      await conteneur.read(accesLivreClasseProvider(LivreClasse.priere).future),
      isFalse,
    );
  });

  test('l ecran ferme, la reponse est oubliee : l ouverture suivante la '
      'redemande', () async {
    await connecter('compte-a');
    Future<bool> ouvrir() async {
      final ProviderSubscription<AsyncValue<bool>> ecran = conteneur.listen(
        accesLivreClasseProvider(LivreClasse.priere),
        (_, _) {},
      );
      final bool oui = await conteneur.read(
        accesLivreClasseProvider(LivreClasse.priere).future,
      );
      ecran.close();
      await pumpEventQueue();
      return oui;
    }

    expect(await ouvrir(), isTrue);
    final int avant = serveur.demandes;
    serveur.livres['compte-a'] = <LivreClasse>{};
    expect(await ouvrir(), isFalse);
    expect(serveur.demandes, avant + 1);
  });

  test('sans reseau, un compte retrouve les livres que LUI avait ouverts, '
      'jamais ceux d un autre', () async {
    await connecter('compte-a');
    await conteneur
        .read(memoireLivresClasseProvider)
        .garderOuvert(LivreClasse.priere, ouvert: true);
    serveur.panne = true;
    conteneur.listen(livresOuvertsProvider, (_, _) {});
    expect(await conteneur.read(livresOuvertsProvider.future), <LivreClasse>[
      LivreClasse.priere,
    ]);
    await connecter('compte-b');
    expect(await conteneur.read(livresOuvertsProvider.future), isEmpty);
  });

  group('un livre rouvert revient aux memes personnes', () {
    test('ce que l appareil a retenu l emporte', () {
      for (final PolitiqueAcces avant in <PolitiqueAcces>[
        PolitiqueAcces.inscrits,
        PolitiqueAcces.groupeAssigne,
        PolitiqueAcces.enseignantSeul,
      ]) {
        expect(accesALaReouverture(avant, classes: 0), avant);
        expect(accesALaReouverture(avant, classes: 3), avant);
      }
    });

    test('sans souvenir : a ses classes s il en a, sinon a tous', () {
      expect(
        accesALaReouverture(null, classes: 2),
        PolitiqueAcces.groupeAssigne,
      );
      expect(accesALaReouverture(null, classes: 0), PolitiqueAcces.inscrits);
    });

    test('le souvenir reste sur l appareil, livre par livre', () async {
      final MemoireLivresClasse memoire = MemoireLivresClasse(appareil, 'a');
      expect(
        await memoire.accesAvantFermeture(LivreClasse.priere, revision: 7),
        isNull,
      );
      await memoire.garderAccesAvantFermeture(
        LivreClasse.priere,
        PolitiqueAcces.groupeAssigne,
        revision: 7,
      );
      expect(
        await MemoireLivresClasse(
          appareil,
          'b',
        ).accesAvantFermeture(LivreClasse.priere, revision: 7),
        PolitiqueAcces.groupeAssigne,
      );
      expect(
        await memoire.accesAvantFermeture(LivreClasse.coran, revision: 7),
        isNull,
      );
    });

    test('un livre change depuis, d un autre appareil : le souvenir ne compte '
        'plus', () async {
      final MemoireLivresClasse memoire = MemoireLivresClasse(appareil, 'a');
      await memoire.garderAccesAvantFermeture(
        LivreClasse.priere,
        PolitiqueAcces.inscrits,
        revision: 7,
      );
      expect(
        await memoire.accesAvantFermeture(LivreClasse.priere, revision: 8),
        isNull,
      );
    });
  });
}
