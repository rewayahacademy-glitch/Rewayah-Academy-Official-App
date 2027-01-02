// La barre des personnes cochees, la meme sur toutes les listes de la direction
// (directeur, 02/01/2027 : « quand tu coches, rien ne passe. Aucune option ne
// s'active »). Elle est a l'ecran des la premiere case, dit le compte exact,
// propose « Tout cocher » et porte toujours ses actions : les plus courantes en
// boutons, les autres dans un menu. Une action qui ne vaut pas pour tout le
// monde reste proposee ; c'est elle qui dit pour qui elle ne se fera pas.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/liste_imprimee.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/barre_selection.dart';
import '../../core/widgets/menu_actions.dart';
import '../exporter/exporter.dart';
import 'actions_groupees.dart' show annoncerExclues;

/// Une action sur les personnes cochees.
@immutable
class ActionChoix {
  /// Cree l'action.
  const ActionChoix({
    required this.libelle,
    required this.onPress,
    this.cle,
    this.destructive = false,
    this.enCours = false,
  });

  /// Son verbe.
  final String libelle;

  /// Ce qu'elle fait.
  final VoidCallback onPress;

  /// La cle de son bouton, quand elle est un bouton.
  final Key? cle;

  /// Vrai : elle supprime ou ferme. Toujours au menu, en dernier.
  final bool destructive;

  /// Vrai : elle attend le serveur. Elle se montre alors en bouton, avec son
  /// attente.
  final bool enCours;
}

/// « Exporter », la premiere action de toutes les barres : la feuille commune,
/// pour les cochees seulement. Vide tant que le serveur ne sait pas noter
/// l'export. [liste] se lit au toucher ; `null` : la lecture a echoue, et l'a
/// dit.
List<ActionChoix> actionExporter(
  BuildContext context,
  WidgetRef ref, {
  required SujetExport sujet,
  required FutureOr<SourceListe?> Function() liste,
  List<ExclueExport> Function() exclues = _aucune,
  bool enCours = false,
}) => ref.watch(portListeImprimeeProvider) == null
    ? const <ActionChoix>[]
    : <ActionChoix>[
        ActionChoix(
          cle: BarreChoix.cleExporter,
          libelle: t.choisir.actions.exporter,
          enCours: enCours,
          onPress: () async {
            final SourceListe? source = await liste();
            if (source == null || !context.mounted) return;
            final List<ExclueExport> sans = exclues();
            // Tous exclus : la feuille, sans identifiant, prendrait toute la
            // liste. On le dit et on s'arrete.
            if (source.choisis.isEmpty && sans.isNotEmpty) {
              await annoncerExclues(
                context,
                titre: t.choisir.actions.exporter,
                faisables: 0,
                exclues: sans,
              );
              return;
            }
            await ouvrirExporter(
              context,
              ref,
              sujet: sujet,
              ids: <String>[for (final LigneListe l in source.choisis) l.id],
              liste: source,
              exclues: sans,
            );
          },
        ),
      ];

List<ExclueExport> _aucune() => const <ExclueExport>[];

/// La barre.
class BarreChoix extends StatelessWidget {
  /// Cree la barre. [nombre] personnes cochees, dont [surLaPage] parmi celles
  /// qui sont a l'ecran.
  const BarreChoix({
    required this.compte,
    required this.nombre,
    required this.actions,
    required this.onRelacher,
    this.surLaPage,
    this.nombreTout = 0,
    this.onToutCocher,
    this.phrase = '',
    this.cleBarre,
    super.key,
  });

  /// Le compte, en mots (« 3 personnes choisies »).
  final String compte;

  /// Le nombre de personnes cochees.
  final int nombre;

  /// Celles de la page affichee ; `null` : toutes.
  final int? surLaPage;

  /// Le nombre de personnes que « Tout cocher » coche.
  final int nombreTout;

  /// Coche toutes celles qui sont a l'ecran ; `null` : toutes le sont deja.
  final VoidCallback? onToutCocher;

  /// Les actions, de la plus courante a la plus rare.
  final List<ActionChoix> actions;

  /// Relache tout.
  final VoidCallback onRelacher;

  /// Une phrase, quand la barre a quelque chose a dire de plus.
  final String phrase;

  /// La cle de la barre.
  final Key? cleBarre;

  /// La cle du menu des autres actions.
  static const Key cleAutres = ValueKey<String>('barre-choix-autres');

  /// La cle de « Exporter ».
  static const Key cleExporter = ValueKey<String>('barre-choix-exporter');

  /// La cle de « Tout cocher ».
  static const Key cleToutCocher = ValueKey<String>('barre-choix-tout');

  /// A partir de cette largeur, trois boutons tiennent avant le menu.
  static const double _largeurTroisBoutons = 1100;

  @override
  Widget build(BuildContext context) {
    final double largeur = MediaQuery.sizeOf(context).width;
    final bool etroit = largeur < BarreSelection.largeurCoteACote;
    final int places = etroit || MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? 1
        : largeur < _largeurTroisBoutons
        ? 2
        : 3;
    final List<ActionChoix> boutons = <ActionChoix>[
      ...actions.where((ActionChoix a) => !a.destructive).take(places),
    ];
    // Une action en attente se voit : jamais cachee dans un menu ferme.
    boutons.addAll(
      actions.where((ActionChoix a) => a.enCours && !boutons.contains(a)),
    );
    final List<ActionChoix> auMenu = <ActionChoix>[
      for (final bool d in const <bool>[false, true])
        for (final ActionChoix a in actions)
          if (a.destructive == d && !boutons.contains(a)) a,
    ];
    // Un menu d'une seule entree n'est qu'un toucher de plus : elle est un
    // bouton des que la place le permet.
    if (auMenu.length == 1 && (!etroit || boutons.isEmpty)) {
      boutons.add(auMenu.removeLast());
    }
    final int ici = surLaPage ?? nombre;
    return BarreSelection.compacte(
      key: cleBarre,
      titre: ici == nombre
          ? compte
          : t.choisir.dontPage(compte: compte, p: '$ici'),
      phrase: phrase,
      onRelacher: onRelacher,
      croix: true,
      toutCocher: onToutCocher == null
          ? null
          : ActionPrincipale(
              key: cleToutCocher,
              libelle: t.choisir.toutCocher(n: '$nombreTout'),
              niveau: NiveauAction.tertiaire,
              compacte: true,
              pleineLargeur: false,
              encre: AppPalette.of(context).washAccent,
              // Au telephone, il passe sous un compte long : au meme bord.
              affleurant: etroit,
              onPress: onToutCocher!,
            ),
      operations: <Widget>[
        for (final ActionChoix a in boutons)
          ActionPrincipale(
            key: a.cle,
            libelle: a.libelle,
            niveau: a.destructive
                ? NiveauAction.destructive
                : NiveauAction.secondaire,
            compacte: true,
            pleineLargeur: false,
            enCours: a.enCours,
            onPress: a.onPress,
          ),
        if (auMenu.isNotEmpty)
          MenuActions(
            key: cleAutres,
            etiquette: true,
            libelle: etroit
                ? t.commun.listes.actions
                : t.choisir.actions.autres,
            actions: <EntreeAction>[
              for (final ActionChoix a in auMenu)
                EntreeAction(
                  libelle: a.libelle,
                  destructif: a.destructive,
                  onChoix: a.onPress,
                ),
            ],
          ),
      ],
    );
  }
}
