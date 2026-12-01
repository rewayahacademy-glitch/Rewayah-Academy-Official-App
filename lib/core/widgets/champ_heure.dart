import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Une heure a choisir d'un toucher dans une liste deroulante, ou a ecrire
/// (« 17 », « 17:00 », « 17 h », chiffres arabes compris).
///
/// VT-STOCK-E (directeur, 01/12/2026 : « J'interdis des formulaires […] avec
/// des dates ou bien des heures interminables. Au lieu d'installer un picker,
/// un simple picker, un drop-down. Tu cliques une fois, tu choisis ou bien tu
/// ecris la date ou bien l'heure. ») : **un seul champ**, jamais une grille
/// d'heures posee sur la page. La liste ne s'ouvre que dans le menu du champ.
///
/// Le champ ne decide rien : il rend l'heure lue (0 a 23) ou `null` quand le
/// texte ne se lit pas comme une heure ; l'ecran dit alors pourquoi.
class ChampHeure extends StatefulWidget {
  /// Cree le champ.
  const ChampHeure({
    required this.libelle,
    required this.valeur,
    required this.onChange,
    required this.libelleHeure,
    super.key,
    this.indice,
    this.erreurIllisible,
    this.heures = const <int>[
      0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, //
      12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
    ],
  });

  /// Le nom du champ (« Heure de debut »).
  final String libelle;

  /// L'heure retenue, ou `null`.
  final int? valeur;

  /// Appele a chaque changement : l'heure lue, ou `null` (texte vide ou
  /// illisible).
  final ValueChanged<int?> onChange;

  /// Comment une heure s'ecrit dans la liste et dans le champ (« 17:00 »).
  final String Function(int heure) libelleHeure;

  /// L'exemple sous le libelle (« Par exemple 17:00 »).
  final String? indice;

  /// La phrase dite sous le champ quand le texte ecrit ne se lit pas comme
  /// une heure (« 25 », « midi ») : ce qu'il faut ecrire.
  final String? erreurIllisible;

  /// Les heures proposees dans la liste.
  final List<int> heures;

  /// La cle du champ, pour les tests.
  static const Key champKey = ValueKey<String>('champ-heure');

  /// Lit une heure ecrite : « 17 », « 17:00 », « 17 h », « 17h30 », « ١٧ ».
  /// `null` quand le texte ne se lit pas comme une heure de 0 a 23.
  static int? lire(String texte) {
    final StringBuffer ascii = StringBuffer();
    for (final int c in texte.trim().runes) {
      // Chiffres arabes (U+0660) et persans (U+06F0) ramenes a 0-9.
      if (c >= 0x0660 && c <= 0x0669) {
        ascii.writeCharCode(0x30 + c - 0x0660);
      } else if (c >= 0x06F0 && c <= 0x06F9) {
        ascii.writeCharCode(0x30 + c - 0x06F0);
      } else {
        ascii.writeCharCode(c);
      }
    }
    final RegExpMatch? m = RegExp(
      r'^(\d{1,2})(?:\s*(?:[:hH.]|\s)\s*(\d{0,2})\s*)?$',
    ).firstMatch(ascii.toString());
    if (m == null) return null;
    final int h = int.parse(m.group(1)!);
    return h >= 0 && h <= 23 ? h : null;
  }

  @override
  State<ChampHeure> createState() => _ChampHeureState();
}

class _ChampHeureState extends State<ChampHeure> {
  late final TextEditingController _texte = TextEditingController(
    text: widget.valeur == null ? '' : widget.libelleHeure(widget.valeur!),
  );

  @override
  void initState() {
    super.initState();
    _texte.addListener(_lu);
  }

  bool _illisible = false;
  final MenuController _menu = MenuController();

  /// Le texte a change : l'heure lue part a l'ecran, seulement si elle
  /// differe de celle qu'il connait (le menu reecrit le texte de l'heure
  /// choisie, qui ne change rien).
  void _lu() {
    final String texte = _texte.text.trim();
    final int? h = ChampHeure.lire(texte);
    final bool illisible = texte.isNotEmpty && h == null;
    if (illisible != _illisible) setState(() => _illisible = illisible);
    // Une heure ecrite en entier (« 17 », « 09 ») ferme la liste : le bouton
    // de la page reste a un toucher.
    if (h != null && RegExp(r'\d{2}').hasMatch(texte) && _menu.isOpen) {
      _menu.close();
    }
    if (h != widget.valeur) widget.onChange(h);
  }

  @override
  void dispose() {
    _texte
      ..removeListener(_lu)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DropdownMenu<int>(
    key: ChampHeure.champKey,
    controller: _texte,
    menuController: _menu,
    initialSelection: widget.valeur,
    requestFocusOnTap: true,
    enableFilter: true,
    keyboardType: TextInputType.datetime,
    expandedInsets: EdgeInsets.zero,
    // Cinq lignes visibles : la liste reste dans son menu, jamais sur la page.
    menuHeight: AppTouchTarget.standard * 5,
    label: Text(widget.libelle),
    helperText: widget.indice,
    errorText: _illisible ? widget.erreurIllisible : null,
    dropdownMenuEntries: <DropdownMenuEntry<int>>[
      for (final int h in widget.heures)
        DropdownMenuEntry<int>(value: h, label: widget.libelleHeure(h)),
    ],
    onSelected: (int? h) {
      if (h != null && h != widget.valeur) widget.onChange(h);
    },
  );
}
