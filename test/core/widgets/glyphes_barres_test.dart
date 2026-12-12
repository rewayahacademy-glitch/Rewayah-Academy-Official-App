// C5-ICONES (03/12/2026) : une icone, un sens. Deux destinations d'une meme
// barre ne partagent jamais un glyphe, et dans la table `AppIcons` un meme
// glyphe ne porte pas deux entrees, sauf celles nommees dans
// [_glyphesPartages]. Les icones de navigation, Coran compris, sont uniques.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

/// Les glyphes que plusieurs entrees de `AppIcons` partagent, nommes un par
/// un. Un nouvel ajout hors de cette liste echoue : une icone, un sens.
///
/// Synonymes (le meme sens sous deux noms) : acceptes.
/// Sens differents sur un meme glyphe : DETTE ouverte, a separer un jour (en
/// donnant a l'un d'eux un autre glyphe) ; aucun n'est dans une barre de
/// navigation, que le test « navigation » garde unique.
const List<List<String>> _glyphesPartages = <List<String>>[
  // --- Synonymes ---
  <String>['accueil', 'maison'],
  <String>['deplier', 'menuDeroulant', 'suiteEnBas'],
  <String>['replier', 'replierHaut'],
  <String>['tableauDeBord', 'grille'],
  <String>['camera', 'video'],
  <String>['reduire', 'ajusterEcran'],
  <String>['libelleAudio', 'audio'],
  <String>['effacer', 'fermer'],
  <String>['chevron', 'suivant'],
  <String>['lecon', 'livreOuvert'],
  <String>['document', 'noter', 'supports'],
  <String>['retablir', 'revision'],
  <String>['avatarSansPhoto', 'beneficiaire', 'personne', 'profil'],
  // --- Sens differents : dette ---
  <String>['eleves', 'foyer'],
  <String>['momentSoleil', 'themeClair'],
  <String>['enTransit', 'reaffectation'],
  <String>['controleQualite', 'reserve'],
  <String>['messageEnvoye', 'pageOuverte'],
  <String>['avertissement', 'ecartSignale'],
  <String>['autreChoix', 'crayon'],
  <String>['focus', 'objectifs'],
  <String>['observationEnCours', 'oeil'],
  <String>['contractuel', 'studio'],
];

String _cle(List<String> noms) => (noms.toList()..sort()).join(',');

Map<int, List<String>> _glyphesDeLaTable() {
  final String source = File('lib/core/icons/app_icons.dart')
      .readAsStringSync();
  final RegExp entree = RegExp(
    r'static const AppIcon (\w+) = AppIcon\._\(\s*IconData\((0x[0-9a-fA-F]+)',
  );
  final Map<int, List<String>> parGlyphe = <int, List<String>>{};
  for (final RegExpMatch m in entree.allMatches(source)) {
    parGlyphe
        .putIfAbsent(int.parse(m.group(2)!), () => <String>[])
        .add(m.group(1)!);
  }
  return parGlyphe;
}

void _sansDoublon(String barre, List<(String, AppIcon)> entrees) {
  final Map<int, String> vus = <int, String>{};
  for (final (String nom, AppIcon icone) in entrees) {
    final int glyphe = icone.repos.codePoint;
    expect(
      vus.containsKey(glyphe),
      isFalse,
      reason:
          '$barre : « $nom » et « ${vus[glyphe]} » partagent le glyphe '
          '0x${glyphe.toRadixString(16)}',
    );
    vus[glyphe] = nom;
  }
}

void main() {
  group('Glyphes des barres', () {
    for (final AppRole role in AppRole.values) {
      for (final InterfaceMode mode in InterfaceMode.values) {
        for (final bool adulte in <bool>[false, true]) {
          if (adulte && role != AppRole.student) continue;
          test('${role.name} / ${mode.name}${adulte ? ' adulte' : ''}', () {
            _sansDoublon('${role.name} / ${mode.name}', <(String, AppIcon)>[
              for (final Destination d in destinationsPour(
                role: role,
                mode: mode,
                eleveAdulte: adulte,
              ))
                (d.chemin, d.icone),
            ]);
          });
        }
      }
    }

    // Coque de la direction : les domaines ET le bouton Compte du pied
    // (`AppIcons.profil`, « Mon compte », admin_shell.dart). « Equipe » ne
    // reprend donc pas la silhouette.
    //
    // Exception commentee : la pastille « mention » de `badge_non_lu.dart`
    // porte aussi `AppIcons.profil`. Ce n'est pas une destination, elle ne
    // figure dans aucune coque.
    test('direction : les domaines et le bouton Compte du pied', () {
      _sansDoublon('direction', <(String, AppIcon)>[
        for (final AdminDomaine d in AdminDomaine.values) (d.name, d.icone),
        ('compte (pied)', AppIcons.profil),
      ]);
    });

    test('table AppIcons : un glyphe, un sens, sauf les alias declares', () {
      final Set<String> declares = <String>{
        for (final List<String> g in _glyphesPartages) _cle(g),
      };
      final Set<String> reels = <String>{
        for (final List<String> g in _glyphesDeLaTable().values)
          if (g.length > 1) _cle(g),
      };
      expect(
        reels.difference(declares),
        isEmpty,
        reason: 'glyphe partage sans etre declare dans _glyphesPartages',
      );
      expect(
        declares.difference(reels),
        isEmpty,
        reason: "alias declare qui n'existe plus : le retirer de la liste",
      );
    });

    test('navigation : Coran compris, une icone par glyphe', () {
      final Set<AppIcon> icones = <AppIcon>{AppIcons.coran};
      for (final AppRole role in AppRole.values) {
        for (final InterfaceMode mode in InterfaceMode.values) {
          for (final bool adulte in <bool>[false, true]) {
            for (final Destination d in destinationsPour(
              role: role,
              mode: mode,
              eleveAdulte: adulte,
            )) {
              icones.add(d.icone);
            }
          }
        }
      }
      for (final AdminDomaine d in AdminDomaine.values) {
        icones.add(d.icone);
      }
      final Map<int, int> parGlyphe = <int, int>{};
      for (final AppIcon i in icones) {
        parGlyphe.update(
          i.repos.codePoint,
          (int n) => n + 1,
          ifAbsent: () => 1,
        );
      }
      expect(
        <int>[
          for (final MapEntry<int, int> e in parGlyphe.entries)
            if (e.value > 1) e.key,
        ],
        isEmpty,
        reason: 'deux icones de navigation partagent un glyphe',
      );
    });
  });
}
