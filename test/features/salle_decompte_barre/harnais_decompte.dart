// La vraie page `/salle` (`SallePage`, faux moteur, la page 42 du Coran
// presentee a la classe), a un instant choisi de la fin de la seance, pour le
// test de la barre et ses captures. Donnees fictives.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/ile_liquide.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider;
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart'
    show ZoneChrono;

import '../../support/harnais.dart' show FauxMoteurSalle;
import '../../support/salle_chrono.dart';

class _Cloche implements JoueurCloche {
  const _Cloche();

  @override
  Future<bool> sonner() async => true;
}

/// La fin prevue de la seance fictive.
final DateTime finDecompte = DateTime.utc(2026, 12, 3, 18);

/// L'heure de la coupure (fin prevue + 15 min).
final DateTime coupureDecompte = finDecompte.add(const Duration(minutes: 15));

final DateTime instantDecompte = coupureDecompte.subtract(
  const Duration(seconds: 6),
);

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
    peutModerer: role == 'teacher',
  ),
  expireLe: coupureDecompte,
  finPrevueUtc: finDecompte,
  coupureUtc: coupureDecompte,
);

/// Monte la vraie salle de [role] (`teacher`, `student`), cinq minutes avant
/// la fin prevue (la barre repliee), ou a [arrivee] (qui entre, ou recharge,
/// plus tard) ; rend le moteur et le reglage de l'horloge.
Future<(FauxMoteurSalle, void Function(DateTime))> monterSalleDecompte(
  WidgetTester tester,
  String role, {
  Size cadre = const Size(390, 844),
  double densite = 3,
  double echelleTexte = 1,
  bool page = true,
  DateTime? arrivee,
}) async {
  DateTime maintenant =
      arrivee ?? finDecompte.subtract(const Duration(minutes: 5));
  final FauxMoteurSalle moteur = await monterSalleChrono(
    tester,
    role: role,
    taille: cadre,
    densite: densite,
    echelleTexte: echelleTexte,
    page: page,
    moderer: role == 'teacher',
    acces: _acces(role),
    // Les bornes du chrono finissent a la fin prevue.
    maintenant: finDecompte.subtract(const Duration(minutes: 38)),
    horloge: () => maintenant,
    autres: <Override>[
      heureServeurConnueProvider.overrideWithValue(true),
      joueurClocheProvider.overrideWithValue(const _Cloche()),
      memoireClochesProvider.overrideWithValue(
        MemoireClochesAppareil(
          lire: (String _) => null,
          ecrire: (String _, String _) {},
        ),
      ),
    ],
  );
  return (moteur, (DateTime d) => maintenant = d);
}

/// Avance l'horloge jusqu'a [instant] et laisse la barre prendre sa forme.
Future<void> allerA(
  WidgetTester tester,
  void Function(DateTime) regler,
  DateTime depuis,
  DateTime instant,
) async {
  regler(instant);
  await tester.pump(instant.difference(depuis));
  await tester.pump();
  // Le ressort de l'ile et le masquage des commandes se jouent.
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 1));
}

/// La capsule de la barre du haut (la Dynamique chrono).
Finder capsuleBarre() => find.descendant(
  of: find.byType(ZoneChrono),
  matching: find.byWidgetPredicate(
    (Widget w) => w is IleLiquide && w.key != null,
  ),
);
