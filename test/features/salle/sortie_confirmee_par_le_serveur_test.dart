// Personne ne sort d'un cours a cause d'une heure fausse : quand l'heure de la
// coupure est passee sur cet appareil, le serveur est relu avant de quitter la
// salle. S'il dit que la salle reste ouverte, la personne reste ; s'il la dit
// fermee, ou s'il ne repond pas (reseau coupe), la salle se quitte.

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

  testWidgets('le serveur dit la salle fermee : la salle se quitte', (
    WidgetTester tester,
  ) async {
    final (:PiloteFinSeance pilote, :FauxMoteurFermeture moteur) = monter(
      _Video(() async => null),
    );
    await avancer(tester, const Duration(seconds: 1));
    expect(moteur.fermeturesLocales, 1);
    pilote.liberer();
  });

  testWidgets('le reseau est coupe : la salle se quitte apres une courte '
      'attente, une seule fois', (WidgetTester tester) async {
    final (:PiloteFinSeance pilote, :FauxMoteurFermeture moteur) = monter(
      _Video(() => Completer<int?>().future),
    );
    await avancer(tester, const Duration(seconds: 1));
    expect(moteur.fermeturesLocales, 0);
    await avancer(tester, const Duration(seconds: 20));
    expect(moteur.fermeturesLocales, 1);
    await avancer(tester, const Duration(minutes: 5));
    expect(moteur.fermeturesLocales, 1);
    pilote.liberer();
  });
}
