// Captures de recette FERMETURE-15 (directeur, 03/12/2026) : « Il faut que le
// chrono et la coupure coincident. Mais avant la coupure, il faut peut-etre
// un compte a rebours ou bien un signal fort pour signaler a l'enseignant que
// c'est bon. Il faut aussi la cloche qui sonne. »
//
// Scenes, a 412 (telephone), 1280 et 1440 (ordinateur), en francais et en
// arabe :
//   cloche       a la fin prevue, chez tous (l'eleve ici) ;
//   cinq         « La salle ferme dans 5 minutes », chez l'enseignant ;
//   (le bandeau et le compte a rebours sous l'en-tete et le chrono : D)
//   compte_ens   la derniere minute, en grand, chez l'enseignant ;
//   compte_eleve la derniere minute, en bandeau, chez l'eleve ;
//   coupe_ens    la salle coupee par le serveur : l'ecran de fin de
//                l'enseignant (cahier de transmission), sans « Retourner dans
//                la salle » ; c'est l'ecran que la vraie salle monte (test
//                « FERMETURE-15 » de `test/features/salle_test.dart`) ;
//   coupe_eleve  la salle coupee par le serveur : « Seance terminee ».
//
// Revue finale du 04/12 :
//   cloche_muette     (6) le son refuse : « Entendre la cloche » ; au
//                     telephone, une seule ligne, le titre seul, le visage
//                     de l'enseignant reste visible (5) ;
//   cloche_guidee,
//   compte_guidee     (7) l'eleve en Interface guidee ;
//   cloche_reduit,
//   compte_ens_reduit (7) « reduire les animations ».
//
// Arbitrage du 04/12 a 04:35 (point 4) :
//   coupure_ens,
//   coupure_eleve     « La salle se ferme. » a la coupure, avant la sortie ;
//   en anglais        cloche, cinq, compte_ens, compte_eleve, coupure_eleve.
//
// Revue adverse finale du 04/12 :
//   (5) a 1280 et 1440 aussi, le bandeau et la carte du compte a rebours ne
//       couvrent ni la carte du contenu de la lecon, ni un texte, ni un
//       visage (place reservee au-dessus du contenu) ;
//   (6) coupe_eleve monte comme la vraie page a la coupure, sans heure ;
//       toute heure de fin dite est 18:00, jamais 18:15 ;
//   (7) theme sombre (`_sombre`), en francais et en arabe : cloche, cinq,
//       compte_eleve, compte_ens, coupure_ens, coupure_eleve, coupe_ens,
//       coupe_eleve.
// L'ile de la salle reduite et l'ecran de fin hors ligne :
// `fermeture_15_salle_reelle_capture_test.dart`.
//
// **Captures de test, pas de la vraie application** : la salle est celle des
// donnees de demonstration (`DonneesSeanceDemo`), sans serveur ; l'horloge
// est figee a l'instant de la scene. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/core/widgets/avatar_nom.dart'
    show AvatarSansImage;
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';
import 'package:rewayah_academy/core/widgets/cadre_visage.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../support/demo/seance_demo.dart';
import 'outil_capture.dart';

class _Cloche implements JoueurCloche {
  _Cloche({this.jouee = true});

  final bool jouee;

  @override
  Future<bool> sonner() async => jouee;
}

void _rien() {}

final DateTime _fin = DateTime.utc(2026, 12, 3, 18);
final BornesChrono _bornes = BornesChrono(
  debutUtc: DateTime.utc(2026, 12, 3, 17),
  finPrevueUtc: _fin,
  depassementMax: const Duration(minutes: 15),
);

const List<(Size, double, String)> _cadres = <(Size, double, String)>[
  (Size(412, 915), 3, '412'),
  (Size(1280, 800), 1, '1280'),
  (Size(1440, 900), 1, '1440'),
];

// Revue adverse du 04/12 (F) : le chrono de la salle lit les memes bornes
// et la meme horloge que la couche de fin (jamais « 32 min restantes » a
// cote de « 0:42 »).
Widget _salle(RoleSeance role) => SalleSeance(
  vue: DonneesSeanceDemo.vue(
    role,
    EtatDemoSalle.repos,
  ).copyWith(chrono: _bornes),
  local: const EtatLocalSeance(microOuvert: true, cameraAllumee: true),
  actions: const ActionsSeance(onRetour: _rien, onQuitter: _rien),
);

Widget _couche(RoleSeance role) => CoucheFinSeance(
  seanceId: 's1',
  fin: FinDeSalle.depuisBornes(_bornes),
  enseignant: role == RoleSeance.enseignant,
  child: _salle(role),
);

/// Une scene de recette : son nom, son ecran, l'instant de l'horloge apres
/// la fin prevue, et ses conditions.
typedef _Scene = (
  String,
  Widget Function(),
  Duration, {
  bool muette,
  bool guidee,
  bool reduit,
});

const Duration _compte = Duration(minutes: 14, seconds: 18);

final List<_Scene> _scenes = <_Scene>[
  (
    'cloche',
    () => _couche(RoleSeance.eleve),
    Duration.zero,
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'cinq',
    () => _couche(RoleSeance.enseignant),
    const Duration(minutes: 10),
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'compte_ens',
    () => _couche(RoleSeance.enseignant),
    _compte,
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'compte_eleve',
    () => _couche(RoleSeance.eleve),
    _compte,
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'cloche_muette',
    () => _couche(RoleSeance.eleve),
    Duration.zero,
    muette: true,
    guidee: false,
    reduit: false,
  ),
  (
    'cloche_guidee',
    () => _couche(RoleSeance.guidee),
    Duration.zero,
    muette: false,
    guidee: true,
    reduit: false,
  ),
  (
    'compte_guidee',
    () => _couche(RoleSeance.guidee),
    _compte,
    muette: false,
    guidee: true,
    reduit: false,
  ),
  (
    'cloche_reduit',
    () => _couche(RoleSeance.eleve),
    Duration.zero,
    muette: false,
    guidee: false,
    reduit: true,
  ),
  (
    'compte_ens_reduit',
    () => _couche(RoleSeance.enseignant),
    _compte,
    muette: false,
    guidee: false,
    reduit: true,
  ),
  (
    'coupure_ens',
    () => _couche(RoleSeance.enseignant),
    const Duration(minutes: 15, seconds: 2),
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'coupure_eleve',
    () => _couche(RoleSeance.eleve),
    const Duration(minutes: 15, seconds: 2),
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'coupe_ens',
    () => FinSeanceEnseignant(
      vue: DonneesSeanceDemo.vue(RoleSeance.enseignant, EtatDemoSalle.fin)
          .copyWith(
            // Revue adverse finale (6) : l'heure de la fin de la seance
            // (18:00, la cloche), jamais celle de la coupure.
            fin: FinSeance(finA: _fin, cahierACompleter: true),
          ),
      actions: ActionsSeance(onRetour: _rien, onNaviguer: (String _) {}),
      onOuvrirCahier: _rien,
      onRevenirJournee: _rien,
      // Salle close par le serveur : aucun retour dans la salle.
    ),
    const Duration(minutes: 15),
    muette: false,
    guidee: false,
    reduit: false,
  ),
  (
    'coupe_eleve',
    // Revue adverse finale (6) : comme la vraie page a la coupure
    // (`_montrerFin(role, null)`) : aucune heure dite.
    () => const ResultatSeance(issue: IssueSeance.terminee, onRetour: _rien),
    const Duration(minutes: 15),
    muette: false,
    guidee: false,
    reduit: false,
  ),
];

/// Revue adverse finale (7) : le theme sombre, en francais et en arabe.
const Set<String> _scenesSombres = <String>{
  'cloche',
  'cinq',
  'compte_eleve',
  'compte_ens',
  'coupure_ens',
  'coupure_eleve',
  'coupe_ens',
  'coupe_eleve',
};

/// Point 4 de 04:35 : au moins un etat en anglais.
const Set<String> _scenesAnglaises = <String>{
  'cloche',
  'cinq',
  'compte_ens',
  'compte_eleve',
  'coupure_eleve',
};

Future<void> _prendre(
  WidgetTester tester,
  String nom,
  Widget ecran,
  Duration apresFin, {
  required Size cadre,
  required double densite,
  bool muette = false,
  bool guidee = false,
  bool reduit = false,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, cadre, densite);
  if (reduit) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final DateTime instant = _fin.add(apresFin);
  await tester.pumpWidget(
    hoteCapture(
      ecran,
      themeMode: theme,
      interfaceMode: guidee ? InterfaceMode.enfant : InterfaceMode.standard,
      surcharges: <Override>[
        horlogeChronoProvider.overrideWithValue(() => instant),
        heureServeurConnueProvider.overrideWithValue(true),
        joueurClocheProvider.overrideWithValue(_Cloche(jouee: !muette)),
        memoireClochesProvider.overrideWithValue(
          MemoireClochesAppareil(
            lire: (String _) => null,
            ecrire: (String _, String _) {},
          ),
        ),
      ],
    ),
  );
  await stabiliser(tester);
  expect(tester.takeException(), isNull);
  if (muette) {
    // Point 6 : le son refuse se voit, et s'offre a l'ecoute.
    expect(find.byKey(CoucheFinSeance.cleEntendreCloche), findsOneWidget);
  }
  _verifierVisages(tester);
  _verifierHeures(tester);
  debugPrint('PNG ${await capturer(tester, nom)}');
  await tester.pumpWidget(const SizedBox());
}

/// Point 5 : la phrase de la fin ne cache aucun visage (cadre video de
/// l'enseignant ou d'un eleve) ; au telephone (arbitrage de 04:35, point 2)
/// puis a 1280 et 1440 (revue adverse finale du 04/12, point 5), aucun cadre
/// n'est recouvert, ni la carte du contenu de la lecon, ni un texte de la
/// salle, compte a rebours de l'enseignant compris.
void _verifierVisages(WidgetTester tester) {
  final Finder bandeau = find.byWidgetPredicate(
    (Widget w) =>
        w.key == CoucheFinSeance.cleFinie ||
        w.key == CoucheFinSeance.cleCompte ||
        w.key == CoucheFinSeance.cleCompteFort ||
        w.key == CoucheFinSeance.cleCoupure ||
        w.key == CoucheFinSeance.cleAvertissement,
  );
  if (bandeau.evaluate().isEmpty) return;
  verifierRienSurLaLecon(tester, bandeau.first);
}

/// Echoue si le bandeau [bandeau] de la fin recouvre un visage (cadre video
/// ou cercle du nom), la carte du contenu de la lecon ou un texte de la
/// salle, a toutes les largeurs.
void verifierRienSurLaLecon(WidgetTester tester, Finder bandeau) {
  final Rect b = tester.getRect(bandeau);
  for (final Element e in find.byType(CadreVisage).evaluate()) {
    final RenderObject? r = e.renderObject;
    if (r is! RenderBox || !r.hasSize || r.size.isEmpty) continue;
    final Rect visage = tester.getRect(
      find.byElementPredicate((Element x) => x == e),
    );
    expect(
      b.overlaps(visage),
      isFalse,
      reason: 'la phrase de fin $b cache le visage $visage',
    );
  }
  // Sans video, le visage est le cercle du nom : jamais sous la phrase.
  for (final Element e
      in find
          .descendant(
            of: find.byType(AvatarSansImage),
            matching: find.byType(AvatarTile),
          )
          .evaluate()) {
    final RenderObject? r = e.renderObject;
    if (r is! RenderBox || !r.hasSize || r.size.isEmpty) continue;
    final Rect cercle = tester.getRect(
      find.byElementPredicate((Element x) => x == e),
    );
    expect(
      b.overlaps(cercle),
      isFalse,
      reason: 'la phrase de fin $b cache le visage $cercle',
    );
  }
  // Arbitrage du 04/12, 05:20 (b), etendu a l'ordinateur (revue adverse
  // finale, point 5) : la phrase de fin ne recouvre aucun texte de la salle,
  // premiere ligne du contenu comprise.
  verifierBandeauSansTexteDessous(tester, bandeau);
}

/// Revue adverse finale (6) : la seule heure de fin dite est celle de la fin
/// de la seance (18:00), jamais celle de la coupure (18:15), sur les ecrans
/// de fin (l'heure de la coupure reste dite avant, « La salle ferme a »).
void _verifierHeures(WidgetTester tester) {
  if (find.byType(ResultatSeance).evaluate().isEmpty &&
      find.byType(FinSeanceEnseignant).evaluate().isEmpty) {
    return;
  }
  for (final Element e in find.byType(RichText).evaluate()) {
    final String texte = (e.widget as RichText).text.toPlainText();
    expect(
      texte.contains('18:15') && !texte.contains('18:00'),
      isFalse,
      reason: 'heure de la coupure dite comme heure de fin : « $texte »',
    );
  }
}

/// Echoue si un texte de la salle, hors du bandeau [bandeau], passe sous lui.
void verifierBandeauSansTexteDessous(WidgetTester tester, Finder bandeau) {
  final Rect b = tester.getRect(bandeau);
  // La carte du contenu de la lecon (premiere ligne comprise) : entierement
  // sous le bandeau.
  for (final Element e
      in find.byKey(const ValueKey<String>('zone-support')).evaluate()) {
    final Rect carte = tester.getRect(
      find.byElementPredicate((Element x) => x == e),
    );
    expect(
      b.overlaps(carte),
      isFalse,
      reason: 'la phrase de fin $b recouvre le contenu de la lecon $carte',
    );
  }
  final Finder dedans = find.descendant(
    of: bandeau,
    matching: find.byType(RichText),
  );
  final Set<Element> siens = dedans.evaluate().toSet();
  for (final Element e in find.byType(RichText).evaluate()) {
    if (siens.contains(e)) continue;
    final RenderObject? r = e.renderObject;
    if (r is! RenderBox || !r.attached || !r.hasSize || r.size.isEmpty) {
      continue;
    }
    final Rect texte = tester.getRect(
      find.byElementPredicate((Element x) => x == e),
    );
    expect(
      b.overlaps(texte),
      isFalse,
      reason:
          'la phrase de fin $b recouvre le texte '
          '« ${(e.widget as RichText).text.toPlainText()} » $texte',
    );
  }
}

void main() {
  group('Capture : FERMETURE-15', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final (
            String scene,
            Widget Function() ecran,
            Duration apres,
            :bool muette,
            :bool guidee,
            :bool reduit,
          )
          in _scenes) {
        if (langue == AppLocale.en && !_scenesAnglaises.contains(scene)) {
          continue;
        }
        for (final (Size cadre, double densite, String largeur) in _cadres) {
          for (final ThemeMode theme in <ThemeMode>[
            ThemeMode.light,
            if (langue != AppLocale.en && _scenesSombres.contains(scene))
              ThemeMode.dark,
          ]) {
            final String sombre = theme == ThemeMode.dark ? '_sombre' : '';
            final String nom =
                'fermeture15_${scene}_$largeur${sombre}_${langue.name}';
            testWidgets(nom, (WidgetTester tester) async {
              await tester.runAsync(() => LocaleSettings.setLocale(langue));
              await _prendre(
                tester,
                nom,
                ecran(),
                apres,
                cadre: cadre,
                densite: densite,
                muette: muette,
                guidee: guidee,
                reduit: reduit,
                theme: theme,
              );
            });
          }
        }
      }
    }
  });
}
