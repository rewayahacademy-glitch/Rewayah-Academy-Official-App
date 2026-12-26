// La vraie `/salle`, l'enseignant, son telephone couche, le tableau ouvert ou
// l'ecriture sur la page du Coran.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart';
import 'package:rewayah_academy/core/tc_outils/port_dock_hote.dart'
    show OutilDock;
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle_seance/bande_ecriture.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../support/harnais.dart';
import '../../support/salle_chrono.dart';
import '../../support/scene_salle.dart';

/// Les tailles du lot : largeur, puis encoche et barre du systeme.
const List<(Size, EdgeInsets)> taillesCouchees = <(Size, EdgeInsets)>[
  (Size(568, 320), EdgeInsets.zero),
  (Size(740, 360), EdgeInsets.only(left: 24)),
  (Size(844, 390), EdgeInsets.only(left: 47, right: 47, bottom: 21)),
  (Size(932, 430), EdgeInsets.only(left: 59, right: 59, bottom: 21)),
];

/// Un telephone Android couche dans son navigateur, barre d'adresse affichee.
const List<(Size, EdgeInsets)> taillesCourtes = <(Size, EdgeInsets)>[
  (Size(640, 300), EdgeInsets.zero),
  (Size(740, 280), EdgeInsets.only(left: 24)),
  (Size(568, 256), EdgeInsets.zero),
];

/// Les memes telephones, debout.
const List<(Size, EdgeInsets)> taillesDebout = <(Size, EdgeInsets)>[
  (Size(320, 568), EdgeInsets.zero),
  (Size(360, 740), EdgeInsets.only(top: 24)),
  (Size(390, 844), EdgeInsets.only(top: 47, bottom: 34)),
  (Size(430, 932), EdgeInsets.only(top: 59, bottom: 34)),
];

/// Ce que l'enseignant a devant lui.
enum Surface { tableau, coran, classe }

/// Le reseau est la (le greffon du telephone n'existe pas ici).
final Override _enLigne = horsLigneProvider.overrideWith(
  (Ref ref) => Stream<bool>.value(false),
);

/// Le serveur accepte les gestes de l'enseignant (donner la parole).
class _GestesOuverts implements PortGestesSalle {
  @override
  Future<IssueRecitation> faireReciter(String s, String e) async =>
      IssueRecitation.ouverte;

  @override
  Future<List<EleveSorti>> sortis(String s) async => const <EleveSorti>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Les gestes de la salle montee.
SalleSeance salleMontee(WidgetTester tester) =>
    tester.widget<SalleSeance>(find.byType(SalleSeance));

/// Ouvre la salle couchee avec quatre eleves, sur [surface].
Future<FauxMoteurSalle> ouvrirCouchee(
  WidgetTester tester, {
  required Size taille,
  required Surface surface,
  EdgeInsets zone = EdgeInsets.zero,
  double echelle = 1,
  double densite = 1,
  bool ecrire = true,
  int eleves = 4,
  bool camera = true,
}) async {
  final List<String> prenoms = const <String>[
    'Yasmine', 'Ilyes', 'Mariam', 'Adam', 'Khadija', 'Yusuf', 'Safiya', //
    'Bilal',
  ].take(eleves).toList();
  final FauxMoteurSalle moteur = await monterSalleChrono(
    tester,
    role: 'teacher',
    taille: taille,
    zoneSure: zone,
    echelleTexte: echelle,
    densite: densite,
    page: surface == Surface.coran,
    prenoms: prenoms,
    autres: <Override>[
      portGestesSalleProvider.overrideWithValue(_GestesOuverts()),
      _enLigne,
    ],
  );
  ParticipantSalle p(String id, {bool local = false}) => ParticipantSalle(
    identite: id,
    nom: '',
    role: local ? 'teacher' : 'student',
    estLocal: local,
    micro: false,
    camera: camera || !local,
    parle: false,
    qualite: QualiteLien.bonne,
  );
  moteur.publier(<ParticipantSalle>[
    p('t1', local: true),
    for (int i = 1; i <= prenoms.length; i++) p('e$i'),
  ]);
  await tester.pumpAndSettle();
  if (surface == Surface.tableau) {
    salleMontee(tester).actions.onTableau!();
    await tester.pumpAndSettle();
  }
  if (ecrire && surface != Surface.classe) {
    ProviderScope.containerOf(tester.element(find.byType(SalleSeance)))
        .read(etatOutilsProvider.notifier)
        .choisirOutil(OutilDock.stylet);
    await tester.pumpAndSettle();
  }
  // Rien a ramener quand les commandes ont leur place a cote de la page.
  await ramenerSiBesoin(tester, taille);
  return moteur;
}

/// Rend les commandes si elles se sont effacees devant la page.
Future<void> ramenerSiBesoin(WidgetTester tester, Size taille) async {
  if (find.byType(CommandesMasquables).evaluate().isNotEmpty &&
      !commandesVisibles(tester)) {
    await ramenerCommandes(tester, Offset(4, taille.height / 2));
  }
}

/// Un geste de l'enseignant : « Plus », la carte du trait, les eleves (par
/// « Plus »), le Pointeur (par « Plus »), le temps.
Future<void> toucherCouche(WidgetTester tester, String geste) async {
  Future<void> toucher(Key cle) async {
    await tester.ensureVisible(find.byKey(cle).first);
    // Une image, pas plus : au repos, les commandes s'effacent.
    await tester.pump();
    await tester.tap(find.byKey(cle).first);
    await tester.pumpAndSettle();
  }

  switch (geste) {
    case 'trait':
      await toucher(BandeEcriture.cleTrait);
    case 'temps':
      // Depliee cinq secondes : attendre que tout s'arrete la verrait repliee.
      await tester.ensureVisible(find.byKey(DynamiqueChrono.cleDeplier).first);
      await tester.pump();
      await tester.tap(find.byKey(DynamiqueChrono.cleDeplier).first);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    default:
      await toucher(BarreCommandesTelephone.clePlus);
      if (geste == 'eleves') await toucher(BarreCommandesTelephone.cleEleves);
      if (geste == 'pointeur') {
        await toucher(BarreCommandesTelephone.clePointeur);
      }
  }
}

/// L'eleve, son telephone couche, devant ce que l'enseignant a ouvert : pour le
/// tableau, les paquets que la vraie salle de l'enseignant a emis.
Future<void> ouvrirEleveCouche(
  WidgetTester tester, {
  required Size taille,
  required Surface surface,
  EdgeInsets zone = EdgeInsets.zero,
  double densite = 1,
}) async {
  final List<PaquetDonnees> paquets = <PaquetDonnees>[];
  if (surface == Surface.tableau) {
    final FauxMoteurSalle enseignant = await ouvrirCouchee(
      tester,
      taille: taille,
      zone: zone,
      surface: surface,
    );
    paquets.addAll(enseignant.donneesPubliees);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }
  final FauxMoteurSalle moteur = await monterSalleChrono(
    tester,
    role: 'student',
    taille: taille,
    zoneSure: zone,
    densite: densite,
    page: surface == Surface.coran,
    autres: <Override>[_enLigne],
  );
  for (final PaquetDonnees p in paquets) {
    moteur.recevoirDonnees(
      PaquetDonnees(
        sujet: p.sujet,
        charge: p.charge,
        fiable: p.fiable,
        emetteurIdentite: 't1',
      ),
    );
  }
  await tester.pumpAndSettle();
  if (!commandesVisibles(tester)) {
    await ramenerCommandes(tester, Offset(4, taille.height / 2));
  }
}
