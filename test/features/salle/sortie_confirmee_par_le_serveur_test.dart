// Personne ne sort d'un cours a cause d'une heure fausse : quand l'heure de la
// coupure est passee sur cet appareil, le serveur est relu avant de quitter la
// salle. S'il dit que la salle reste ouverte, la personne reste ; s'il la dit
// fermee, elle se quitte ; s'il se tait, elle ne se quitte que lien perdu.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/fermeture_salle.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/pilote_fin_seance.dart';
import 'package:rewayah_academy/features/salle/seance_vivante.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;

import '../../support/harnais.dart' show FauxMoteurFermeture, FauxServiceVideo;

final DateTime _fin = DateTime.utc(2026, 12, 3, 18);
final DateTime _coupure = _fin.add(const Duration(minutes: 15));

final AccesSalle _acces = AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: 'student',
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: true,
    peutRecevoir: true,
    invisible: false,
    peutModerer: false,
  ),
  expireLe: _coupure,
  finPrevueUtc: _fin,
  coupureUtc: _coupure,
);

class _Video extends FauxServiceVideo implements VerificationSalle {
  _Video(this.reponse) : super(acces0: _acces);

  Future<int?> Function() reponse;
  int verifications = 0;

  @override
  Future<int?> verifierSalle(AccesSalle acces) {
    verifications++;
    return reponse();
  }
}

class _Muette implements JoueurCloche {
  @override
  Future<bool> sonner() async => true;
}

Future<AncreServeur?> _sansAncre(Ref _) async => null;

void main() {
  late DateTime maintenant;

  /// L'eleve, une seconde avant la sortie locale.
  ({PiloteFinSeance pilote, FauxMoteurFermeture moteur}) monter(_Video video) {
    maintenant = _coupure.add(margeCoupureLocale - const Duration(seconds: 1));
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        serviceVideoProvider.overrideWithValue(video),
        horlogeChronoProvider.overrideWithValue(() => maintenant),
        heureServeurConnueProvider.overrideWithValue(true),
        ancreServeurMesureeProvider.overrideWith(_sansAncre),
        joueurClocheProvider.overrideWithValue(_Muette()),
        memoireClochesProvider.overrideWithValue(
          MemoireClochesAppareil(
            lire: (String _) => null,
            ecrire: (String _, String _) {},
          ),
        ),
      ],
    );
    final FauxMoteurFermeture moteur = FauxMoteurFermeture();
    final PiloteFinSeance pilote = creerPiloteFinSeance(
      seanceId: 's1',
      acces: _acces,
      moteur: moteur,
      lire: c.read,
    );
    addTearDown(() {
      pilote.dispose();
      c.dispose();
    });
    return (pilote: pilote, moteur: moteur);
  }

  Future<void> avancer(WidgetTester tester, Duration d) async {
    maintenant = maintenant.add(d);
    await tester.pump(d);
    await tester.pump();
  }

  testWidgets('le serveur dit la salle encore ouverte vingt minutes : personne '
      'ne sort, et « La salle se ferme » disparait ; a la vraie heure, le '
      'serveur est relu et la salle se quitte', (WidgetTester tester) async {
    final _Video video = _Video(() async => 20 * 60);
    final (:PiloteFinSeance pilote, :FauxMoteurFermeture moteur) = monter(
      video,
    );
    expect(pilote.affiche, AfficheFinSeance.coupure);
    await avancer(tester, const Duration(seconds: 1));
    expect(video.verifications, 1);
    expect(moteur.fermeturesLocales, 0);
    expect(pilote.affiche, isNot(AfficheFinSeance.coupure));
    await avancer(tester, const Duration(minutes: 10));
    expect(moteur.fermeturesLocales, 0);
    expect(video.verifications, 1);

    video.reponse = () async => throw const FinDefinitiveSalle('terminee');
    await avancer(tester, const Duration(minutes: 10) + margeCoupureLocale);
    expect(video.verifications, 2);
    expect(moteur.fermeturesLocales, 1);
    pilote.liberer();
  });

  testWidgets('« La seance est finie » dite trop tot par un appareil en '
      'avance revient a la vraie heure, et pour sa duree normale', (
    WidgetTester tester,
  ) async {
    final (:PiloteFinSeance pilote, moteur: _) = monter(
      _Video(() async => null),
    );
    final DateTime fin = pilote.fin!.finPrevueUtc;
    maintenant = fin.add(const Duration(minutes: 9));
    pilote.evaluer();
    expect(pilote.affiche, AfficheFinSeance.finie);
    // L'heure du serveur arrive : il reste dix minutes.
    maintenant = fin.subtract(const Duration(minutes: 10));
    pilote.evaluer();
    expect(pilote.affiche, AfficheFinSeance.rien);
    await avancer(tester, const Duration(minutes: 10, seconds: 1));
    expect(pilote.affiche, AfficheFinSeance.finie);
    // Sa duree normale, pas les neuf minutes d'avance de l'appareil.
    await avancer(tester, const Duration(minutes: 2));
    expect(pilote.affiche, AfficheFinSeance.rien);
    pilote.liberer();
  });

  testWidgets('le serveur dit la salle fermee pour de bon : elle se quitte', (
    WidgetTester tester,
  ) async {
    final (:PiloteFinSeance pilote, :FauxMoteurFermeture moteur) = monter(
      _Video(() async => throw const FinDefinitiveSalle('terminee')),
    );
    await avancer(tester, const Duration(seconds: 1));
    expect(moteur.fermeturesLocales, 1);
    pilote.liberer();
  });

  // Aujourd'hui, personne ne sort de lui-meme : seul le serveur coupe. Son
  // silence ne doit donc faire sortir personne tant que le lien tient.
  for (final (String cas, Future<int?> Function() reponse)
      in <(String, Future<int?> Function())>[
        ('ne repond jamais', () => Completer<int?>().future),
        ('est en panne', () async => throw StateError('panne fictive')),
        ('ne dit pas le temps', () async => null),
      ]) {
    testWidgets('le serveur $cas : on reste tant que le lien tient, on sort '
        'quand il est perdu', (WidgetTester tester) async {
      final _Video video = _Video(reponse);
      final (:PiloteFinSeance pilote, :FauxMoteurFermeture moteur) = monter(
        video,
      );
      moteur.poser(EtatSalle.connecte);
      await avancer(tester, const Duration(seconds: 1));
      for (int i = 0; i < 10; i++) {
        await avancer(tester, const Duration(minutes: 1));
      }
      expect(moteur.fermeturesLocales, 0);
      // Le recul de la veille de fermeture : 0, 30 s, 1 min 30, 3 min 30,
      // 7 min 30.
      expect(video.verifications, 5);
      for (int i = 0; i < 60; i++) {
        await avancer(tester, const Duration(minutes: 1));
      }
      // Puis plus du tout ; le serveur ferme lui-meme.
      expect(video.verifications, VeilleFermeture.demandesSansReponseMax);
      expect(moteur.fermeturesLocales, 0);

      moteur.poser(EtatSalle.reconnexion);
      await avancer(tester, const Duration(minutes: 1));
      await avancer(tester, const Duration(minutes: 1));
      expect(moteur.fermeturesLocales, 1);
      await avancer(tester, const Duration(minutes: 5));
      expect(moteur.fermeturesLocales, 1);
      pilote.liberer();
    });
  }
}
